--!strict
--[[
	Frights.Cell (2026-12-30)
	THE ONE IN THE CELL. Whoever pulls the lever in the hall of the cells has the bars of one at his side, and it is dark behind them. The
	iron of the lever has come to rest. Then bare feet run, in there; and something leaps upon the bars with its whole body.

	    0.50     (after the pull: the lever's own iron stop) silence
	    0.85     bare feet: it comes out of the dark at the back of the cell, eight studs in less than half a second
	    1.27     it strikes: the iron, a cry, the picture thrown away from it, half of the light for a moment; the whole grille leaps
	    -        and there it hangs, high over him: both hands round the bars, its feet on the iron that lies across them. It throws
	             itself back and against them, twice. It is not looking at him yet.
	    LOOK     whoever turns to it: its head comes round, and for a quarter of a second it only looks. Then one arm shoots out to him
	             through the bars, up to the shoulder, and it tears at the iron with the other.
	    +1.5     the third time the grille gives, by a hand's breadth. That is all. It slides down the bars until it sits on its heels;
	             and the hand that clawed turns over, and lies open. It begs.
	    +5.5     the light goes out for a breath. Where it sat lie the bones that lay at the back of the cell.

	Nothing of it leaves the cell but that arm. WHOEVER GOES UP TO IT: before he is there it is snatched back into the dark, its arms still
	out to him, as if something in there had it by the spine. Whoever runs off, or never looks, has only heard it. In each of these the
	bones lie at the bars when he looks again, and stay there for this visit (but not where he has gone to the bars and looks in).

	THE SECOND TIME nothing runs. It has been standing at the bars all the while, quite still, and has watched him pull. Whoever sees it
	sees its head go slowly to one side; the light sinks, and it has never been there. (Who does not turn hears it shift its hands.)
	THE THIRD TIME there are the feet and the blow: the iron leaps, dust falls, and nobody is behind it. Then the feet go away again.
	THE FOURTH TIME somebody knocks on the iron, three times, politely.

	For somebody who has asked for less motion: the grille stands still, it hangs there without throwing itself about, nothing is thrown,
	and it goes back into the dark on its own feet, its face to him.

	A FRIEND: it follows the lever's own clock (`At`), not the hand that pulled it, and it stands in the same gap for everybody: whoever
	is within 25 studs has it at the same moment.

	Location: ReplicatedStorage.Shared.Fear.Frights.Cell
]]

local Workspace = game:GetService("Workspace")

local Fear = script.Parent.Parent
local Arms = require(Fear.Arms)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local Cell = {}

local LEVER = "Marks.lever_gaol"
local STOP = 0.5 -- the lever strikes its iron so long after it was let go (Client/Controllers/FixtureMotion)
local SILENCE = 0.35
local LATE = 2.4 -- so long after the pull it may still begin
local NEAR = 25 -- studs round the lever
local WAITS = 16 -- and so near to it nothing else big is to come before it is pulled

local RUN = 19 -- studs a second
local LEAP = 3.4 -- studs before the bars its feet leave the ground
local DEEP = 8.4 -- it comes from so far behind the bars, if the cell is as deep
local BAR = 0.088 -- from bar to bar, as a share of the whole grille
local HIGH = 9.6 -- the grille turns about its upper edge, so high over the floor
local CLOSE, SOON = 3.4, 0.36 -- it is gone before he is nearer than so (and so many seconds before that, as fast as he comes)
local LOOKS = 0.27 -- seconds it only looks
local TEARS = 1.55 -- and tears at the bars
local BEGS = 4 -- and holds its hand out

local LIGHT = Color3.fromRGB(255, 206, 150)

local flat = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

type Place = {
	grille: BasePart,
	home: CFrame,
	face: Vector3, -- the gap its face comes to: in the plane of the bars, on the floor
	out: Vector3, -- out of the cell
	right: Vector3, -- to the right hand of whoever looks out of it
	gap: number, -- studs from bar to bar
	deep: number, -- studs behind the bars that are free
}

-- How it holds itself at the bars, in studs over the floor: its feet (on the floor, or on the iron that lies across the bars), its head,
-- its hands; how far its feet are behind the iron; how far its back is bent (degrees).
type Pose = { feet: number, head: number, right: number, left: number, back: number, bow: number }
local HANGS: Pose = { feet = 1.45, head = 5.5, right = 6.05, left = 5, back = 0.35, bow = 0 }
local STANDS: Pose = { feet = 0, head = 4.6, right = 3.75, left = 3.55, back = 0.7, bow = 5 }
local SITS: Pose = { feet = 0, head = 3, right = 2.5, left = 3.35, back = 1.3, bow = 26 }

--==========================================================================
-- THE PLACE
--==========================================================================
local grilles: { BasePart } = {}
local lever: Instance? = nil

-- The bars nearest to `from` (they are shut in on the other side).
local function cellNear(w: Fright.World, from: Vector3): Place?
	if #grilles == 0 or not grilles[1].Parent then
		grilles = {}
		local halls = w.find("Halls")
		local all: { Instance } = if halls then halls:GetChildren() else {}
		for _, g in all do
			if g.Name == "Grille_Iron" and g:IsA("BasePart") then
				table.insert(grilles, g)
			end
		end
	end
	local grille: BasePart? = nil
	local far = 14
	for _, g in grilles do
		local d = ((g.Position - from) * flat).Magnitude
		if d < far then
			grille, far = g, d
		end
	end
	if not grille then
		return nil
	end
	local middle = grille.Position
	local out = Sense.level(grille.CFrame.LookVector)
	if out:Dot(from - middle) < 0 then
		out = -out
	end
	local right = out:Cross(UP)
	local floor = w.ground(middle - out * 1.4)
	if not floor then
		return nil
	end
	-- (a bar stands in the very middle: the gap beside it)
	local gap = grille.Size.X * BAR
	local face = Vector3.new(middle.X, floor, middle.Z) + right * (gap / 2)
	local back = w.cast(face - out * 0.7 + UP * 2.4, out * -(DEEP + 2))
	return {
		grille = grille,
		home = grille.CFrame,
		face = face,
		out = out,
		right = right,
		gap = gap,
		deep = math.min(DEEP, if back then back.far - 0.6 else DEEP),
	}
end

local function theLever(w: Fright.World): PVInstance?
	if not (lever and lever.Parent) then
		lever = w.find(LEVER)
	end
	return if lever and lever:IsA("PVInstance") then lever else nil
end

function Cell.spot(w: Fright.World): any?
	local l = theLever(w)
	local at = if l and l:GetAttribute("Turned") then l:GetAttribute("At") else nil
	if not (l and type(at) == "number") then
		return nil
	end
	local since = Workspace:GetServerTimeNow() - at
	local from = l:GetPivot().Position
	if since < 0 or since > LATE or ((from - w.feet()) * flat).Magnitude > NEAR then
		return nil
	end
	local cell = cellNear(w, from)
	return if cell then { key = "gaol", cell = cell, since = since } else nil
end

function Cell.waits(w: Fright.World): boolean
	local l = theLever(w)
	return l ~= nil and not l:GetAttribute("Turned") and ((l:GetPivot().Position - w.feet()) * flat).Magnitude < WAITS
end

--==========================================================================
-- WHAT ALL OF THEM SHARE
--==========================================================================
-- The grille leaps in its hinges and comes to rest. One of these for a reel.
type Iron = {
	cell: Place,
	since: number, -- seconds since the last blow, and how hard it was
	hard: number,
	off: Vector3, -- how far the bars are from their place just now
	gave: number, -- 0 as it always stood .. 1 its foot has come out
	gives: number, -- (and whither that goes)
}

local function newIron(cell: Place): Iron
	return { cell = cell, since = 9, hard = 0, off = Vector3.zero, gave = 0, gives = 0 }
end
local function strikes(iron: Iron, hard: number)
	iron.since, iron.hard = 0, hard
end
local function trembles(w: Fright.World, iron: Iron, dt: number)
	iron.since += dt
	local t, cell = iron.since, iron.cell
	if w.calm then
		return
	end
	iron.off = if t > 1.4 then Vector3.zero else cell.out * (iron.hard * math.exp(-t * 4.2) * math.sin(t * 74))
	iron.gave += (iron.gives - iron.gave) * (1 - math.exp(-dt * 30))
	local top = cell.face + UP * HIGH
	cell.grille.CFrame = CFrame.new(top) * CFrame.fromAxisAngle(cell.right, math.rad(1.7) * iron.gave) * CFrame.new(-top) * cell.home + iron.off
end

-- The bones that lie at the back of the cell lie at the bars. (Only where nobody sees it happen.)
local function bonesToTheBars(w: Fright.World, cell: Place)
	local folder = w.find("Bones")
	local all: { Instance } = if folder then folder:GetChildren() else {}
	local bones: BasePart? = nil
	local far = 7
	for _, b in all do
		if b.Name == "Skeleton" and b:IsA("BasePart") then
			local to = (b.Position - cell.face) * flat
			if to.Magnitude < far and to:Dot(cell.out) < 0 then
				bones, far = b, to.Magnitude
			end
		end
	end
	if bones then
		local at = cell.face - cell.out * (bones.Size.Y / 2 + 0.25) + UP * 0.45
		bones.CFrame = CFrame.lookAt(at, at + cell.out) * CFrame.Angles(math.rad(-90), 0, 0)
	end
end

-- Feet on the bare earth in there, from `a` to `b` studs behind the bars.
local function feet(w: Fright.World, r: Reel.Reel, cell: Place, at: number, a: number, b: number)
	local n = math.max(2, math.floor(math.abs(a - b) / 2.6 + 0.5))
	for i = 0, n - 1 do
		r:at(at + math.abs(a - b) / RUN * i / n, function()
			w.say("BareStep", cell.face - cell.out * (a + (b - a) * i / n), 1, 1.1)
		end)
	end
end

-- The blow itself, for ears and hands. Answers when the light went (it may not sink again within a second).
local function blow(w: Fright.World, cell: Place, iron: Iron, cry: boolean): number
	local at = cell.face + UP * 4.4
	w.say("Iron", at)
	if cry then
		w.say("Cry", at)
	else
		w.say("BodyDown", at, 0.6)
	end
	strikes(iron, 0.14)
	w.dark.dim(0.5, 0.12, 0.35)
	w.shades.crumbs(cell.face + cell.out * 0.5 + UP * 6.6, 9, cell.out, 0.5)
	-- away from where it comes from
	Fright.strike(w, 1.2, if cell.out:Dot(w.eye().RightVector) < 0 then 2.4 else -2.4, 1)
	return w.now()
end

--==========================================================================
-- THE BODY AT THE BARS
--==========================================================================
type Held = {
	s: any,
	arm: any, -- (the same body, as Fear/Arms knows one)
	pose: Pose, -- how it holds itself just now
	to: Pose, -- and will
	quick: number, -- how fast it goes there
	knees: number, -- studs its hips are lower than they need be
	leans: number, -- how far it leans back from its feet (radians), and is drawn beside them (studs): so its face is in the gap
	aside: number,
	swing: number, -- 0 against the bars .. 1 thrown back from them, hanging by its hands
	reach: number, -- how far its right arm is through the bars
	begs: number, -- 0 that hand claws, 1 it lies open
	stare: number, -- how much its face is turned to him
	tilt: number,
	t: number,
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function newHeld(s: any, pose: Pose): Held
	return { s = s, arm = { s = s, out = Vector3.zAxis }, pose = table.clone(pose), to = pose, quick = 9, knees = 0.2, leans = 0, aside = 0, swing = 0, reach = 0, begs = 0, stare = 0, tilt = 0, t = 0 }
end

-- It throws itself back, and is there again at each of `blows` (seconds): how far it is thrown back at `t`.
local function thrown(t: number, blows: { number }): number
	for _, at in blows do
		local k = (t - (at - 0.26)) / 0.26
		if k > 0 and k < 1 then
			return if k < 0.62 then smooth(k / 0.62) else 1 - ((k - 0.62) / 0.38) ^ 2
		end
	end
	return 0
end

-- One picture of it: its face in its gap, a hand round the bar on each side, or one of them out to him.
local function holds(w: Fright.World, h: Held, cell: Place, iron: Iron, dt: number)
	h.t += dt
	local s, t, out, right = h.s, h.t, cell.out, cell.right
	local p, to = h.pose :: any, h.to :: any
	local k = 1 - math.exp(-dt * h.quick)
	for name in p do
		p[name] += (to[name] - p[name]) * k
	end
	-- where its feet stand (on whatever is there: they are put there, not walked), its right shoulder turned into the gap
	local reach = smooth(h.reach)
	local stands = cell.face - out * p.back + UP * (p.feet + s.sole)
	s.at = CFrame.lookAt(stands, stands + out) * CFrame.Angles(0, math.rad(30 * reach), 0)
	s.motion.last = nil
	s.bow, s.stare, s.tilt = p.bow, h.stare, h.tilt
	-- its face in the gap: it bends its knees, and leans over its feet
	if h.swing < 0.05 and s.real then
		local away = cell.face + UP * p.head + out * 0.1 + iron.off - w.shades.head(s)
		h.knees = math.clamp(h.knees - away.Y * math.min(1, dt * 14), -0.1, 1.6)
		h.leans = math.clamp(h.leans - away:Dot(out) / math.max(1.5, p.head - p.feet) * math.min(1, dt * 18), -0.35, 0.35)
		h.aside += away:Dot(right) * math.min(1, dt * 24)
	end
	s.motion.style.crouch = h.knees / s.motion.scale
	-- (thrown back, it hangs by its hands)
	local foot = s.at.Position + right * h.aside - UP * s.sole
	s.real = CFrame.new(foot) * CFrame.fromAxisAngle(right, h.leans + math.rad(13) * h.swing) * CFrame.new(-foot) * (s.at + right * h.aside)
	s.open = s.open or {}
	for _, side in { "Right", "Left" } do
		local way = if side == "Right" then right else -right
		-- round the bar next but one to its face: the wrist beside the iron, the fingers before it
		local bar = cell.face + way * (cell.gap * 1.5) + UP * (if side == "Right" then p.right else p.left) + iron.off
		local fingers = (out + way * 0.5).Unit
		local palm = (-way + fingers * way:Dot(fingers)).Unit
		local at = bar - fingers * 0.05 - palm * 0.16
		local elbow = Vector3.new(if side == "Right" then 0.7 else -0.7, -1, 0.2)
		local grip = 0.9
		if side == "Right" and reach > 0 then
			-- through the gap between: it claws from side to side; then it only lies there, open, and shakes a little
			local gone = smooth(h.begs)
			local wild = (1 - gone) * (if w.calm then 0.25 else 1)
			local eye = w.eye().Position
			local shoulder = Arms.shoulder(h.arm, side)
			local aim = eye - UP * (1.3 + 1.4 * gone) - shoulder
			aim = Fright.turned(aim.Unit, 40 * math.sin(t * 10) * wild) + UP * (0.25 * math.sin(t * 6.3) * wild)
			aim = (aim + (right * math.noise(t * 3.1, 5) + UP * math.noise(t * 3.7, 9)) * (0.09 * gone * (if w.calm then 0 else 1))).Unit
			local shuts = if math.cos(t * 10) > 0.75 then 0.5 else -1
			-- (farther than it has arm: it is stretched as far as it goes)
			Arms.lead(h.arm, side, shoulder + aim * 9, eye - UP * 1.3, shuts)
			local claws = s.hands[side]
			-- to beg it turns its palm up, by the thumb's side
			local turn = math.rad(180 * gone - 90)
			local up = right * -math.cos(turn) + UP * math.sin(turn)
			local lies = claws.fingers:Lerp((aim - UP * 0.12).Unit, gone).Unit
			local turned = claws.palm:Lerp(up, math.min(1, gone * 3))
			fingers = fingers:Lerp(lies, reach).Unit
			palm = palm:Lerp((turned - lies * turned:Dot(lies)).Unit, reach)
			palm = (palm - fingers * palm:Dot(fingers)).Unit
			at = at:Lerp(claws.at, reach)
			elbow = elbow:Lerp(claws.elbow, reach)
			grip += (shuts + (-0.1 - shuts) * gone - grip) * reach
		end
		s.hands[side] = { at = at, fingers = fingers, palm = palm, elbow = elbow, weight = 1 }
		s.open[side] = grip
	end
end

-- Stands it on its feet behind the bars, `deep` studs in.
local function putIn(w: Fright.World, s: any, cell: Place, deep: number)
	local at = cell.face - cell.out * deep
	w.shades.put(s, Vector3.new(at.X, w.ground(at + UP * 2) or cell.face.Y, at.Z), cell.face + cell.out * 9, "undead_shambler", 2)
	s.motion.style = table.clone(s.motion.style) -- (its knees are bent by hand)
	s.looks = false
end

--==========================================================================
-- THE FIRST TIME, AND THE SECOND
--==========================================================================
local function somebody(w: Fright.World, r: Reel.Reel, cell: Place, s: any, wait: number, stands: boolean)
	local iron = newIron(cell)
	local h = newHeld(s, if stands then STANDS else HANGS)
	local glow: any = nil
	local phase: string, since = "waits", 0
	local seen, unseen, looked = 0, 0, false
	local struck = -9 -- when the light went last
	local far = 0 -- how far he was from the bars a picture ago, and how fast that grows less
	local comes = 0
	r:always(function()
		cell.grille.CFrame = cell.home
		if glow then
			glow.off(0.05)
		end
		if s.used then
			w.shades.away(s)
		end
		w.hush(false)
	end)
	local function go(to: string)
		phase, since = to, 0
	end
	local function past(at: number, dt: number): boolean
		return since >= at and since - dt < at
	end
	local function light(to: number)
		if glow then
			glow.off(to)
			glow = nil
		end
	end
	-- nobody looks: it is gone, and the bones lie where it was
	local function leaves()
		r:cut()
		light(0.2)
		w.shades.away(s)
		bonesToTheBars(w, cell)
		cell.grille.CFrame = cell.home
		r:ends(0.8)
	end
	-- he looks: the light goes, and with the light, it
	local function goesOut()
		r:cut()
		light(0.05)
		w.dark.out(0.36, 0.7)
		w.say("BreathIn", cell.face + UP * 2.6, 1, 0.8)
		r:during(0, 0.12, function(_, _, dt)
			holds(w, h, cell, iron, dt)
		end)
		r:at(0.14, function()
			w.shades.away(s)
			cell.grille.CFrame = cell.home
			if not stands then
				bonesToTheBars(w, cell)
				w.say("KnockDull", cell.face + UP * 0.6, 0.5, 1.4)
			end
		end)
		if not stands then
			for i = 1, 3 do
				r:at(0.14 + 0.09 * i, function()
					w.say("Tick", cell.face + UP * 0.4, 0.7, 0.7 + 0.12 * i)
				end)
			end
		end
		r:ends(1.8)
	end
	-- he comes up to it: something has it by the spine, and it is gone into the dark behind it, its arms still out to him
	local function snatched()
		r:cut()
		light(0.1)
		w.say(if w.calm then "Breath" else "Whoosh", cell.face + UP * 4 - cell.out, 0.8, 1.15)
		if w.now() - struck > 1.3 then
			w.dark.dim(0.35, 0.2, 0.9, 0.42)
		end
		local from = s.at.Position
		local floor = cell.face.Y + s.sole
		local gone = 0
		r:during(0, 4, function(_, t, dt)
			if not s.used then
				return
			end
			trembles(w, iron, dt)
			-- (with less motion it lets go, and walks backwards)
			gone = if w.calm then gone + dt * 4.6 * smooth(t / 0.5) else 3 * t + 26 * t * t
			local at = from - cell.out * gone
			at = Vector3.new(at.X, from.Y + (floor - from.Y) * smooth(gone / 1.6), at.Z)
			s.at = CFrame.lookAt(at, at + cell.out)
			s.real = nil
			s.motion.style.crouch = math.max(0.2, s.motion.style.crouch - dt * 3)
			s.bow, s.stare = 16, 1
			local arms = if w.calm then 1 - smooth(t / 0.6) else 1
			for _, side in { "Right", "Left" } do
				local way = if side == "Right" then cell.right else -cell.right
				Arms.lead(h.arm, side, Arms.shoulder(h.arm, side) + (cell.out + way * 0.12 + UP * 0.15) * 9, w.eye().Position, -0.8 * arms)
				s.hands[side].weight = arms
			end
			if gone > cell.deep - 0.8 then
				w.shades.away(s)
				cell.grille.CFrame = cell.home
			end
		end)
		r:when(0.4, 4, function()
			return not s.used
		end, function()
			r:cut()
			r:at(0.9, function()
				w.say("Breath", cell.face + UP * 3 - cell.out * cell.deep, 1, 0.85)
			end)
			r:ends(1.6)
		end)
	end

	r:at(0, function()
		w.hush(true)
	end)
	if stands then
		putIn(w, s, cell, STANDS.back)
		h.stare = 1
		phase = "stands"
	else
		r:at(wait, function()
			if ((cell.face - w.eye().Position) * flat).Magnitude < CLOSE + 1.4 then
				go("nobody") -- (he is at the bars already: the iron leaps before his face, and there is nobody)
				return
			end
			putIn(w, s, cell, cell.deep)
			go("runs")
			local a = cell.face - cell.out * HANGS.back
			w.shades.go(s, { s.at.Position - UP * s.sole, Vector3.new(a.X, cell.face.Y, a.Z) }, RUN, true, function()
				if phase == "runs" then
					go("hangs")
				end
			end)
		end)
		feet(w, r, cell, wait, cell.deep, 1)
	end
	r:during(0, 34, function(_, _, dt)
		if phase == "waits" then
			return
		end
		since += dt
		trembles(w, iron, dt)
		if phase == "nobody" then
			local run = (cell.deep - 1) / RUN
			if past(run, dt) then
				blow(w, cell, iron, false)
			elseif since > run + 2 then
				r:cut()
				r:ends(0)
			end
			return
		end
		local eye = w.eye()
		local head = w.shades.head(s)
		if phase == "runs" then
			-- the last of it is a leap, its arms before it
			local left = (cell.face - s.at.Position):Dot(cell.out) - HANGS.back
			local k = smooth(1 - left / LEAP)
			if k > 0 then
				s.real = s.at + UP * (HANGS.feet * k)
				s.bow = 14 * (1 - k)
				s.open = s.open or {}
				for _, side in { "Right", "Left" } do
					local way = if side == "Right" then cell.right else -cell.right
					local bar = cell.face + way * (cell.gap * 1.5) + UP * (if side == "Right" then HANGS.right else HANGS.left) - cell.out * 0.1
					s.hands[side] = { at = bar, fingers = (cell.out + UP * 0.5).Unit, palm = (cell.out - UP * 0.2).Unit, weight = smooth(k * 1.5) }
					s.open[side] = -0.9
				end
			end
			return
		end
		local now = ((cell.face - eye.Position) * flat).Magnitude
		comes += (math.clamp((far - now) / math.max(dt, 1e-3), 0, 26) - comes) * math.min(1, dt * 16)
		far = now
		local struckNow = phase == "hangs" and since <= 0.1
		if now < CLOSE + SOON * comes and not struckNow then
			snatched()
			return
		end
		local sees = Fright.sees(w, head, 48)
		seen = if sees then seen + dt else 0
		unseen = if Fright.unseen(w, head) then unseen + dt else 0
		if looked and unseen > 0.5 then
			leaves()
			return
		end
		if phase == "stands" then
			-- it only looks
			if not looked and seen > 0.1 then
				looked = true
				since = 0
			end
			if looked then
				h.tilt = -27 * smooth((since - 0.7) / 1.5)
				if since > 2.5 then
					if w.calm then
						snatched()
					else
						goesOut()
					end
					return
				end
			elseif past(2.6, dt) or past(6, dt) then
				w.say("Iron", cell.face + UP * 3.6, 0.12, 1.2)
			elseif since > 9.5 and unseen > 0.5 then
				w.shades.away(s)
				r:cut()
				r:ends(0)
				return
			end
		elseif phase == "hangs" then
			if since <= dt then
				struck = blow(w, cell, iron, true)
				glow = w.shades.glow(cell.face + cell.out * 1.2 + UP * 3.4, LIGHT, 7, 1.4, true)
			end
			local blows = { 0.62, 1.1 }
			h.swing = if w.calm then 0 else thrown(since, blows)
			for _, at in blows do
				if not w.calm and past(at, dt) then
					strikes(iron, 0.08)
					w.say("Iron", cell.face + UP * 5, 0.4, 1.1)
				end
			end
			if past(2, dt) then
				w.say("Breath", cell.face + UP * 5 + cell.out * 0.4)
			end
			if seen > 0.12 and since > 0.35 and h.swing < 0.05 then
				looked = true
				go("looks")
			elseif since > 4.4 and unseen > 0.5 then
				leaves()
				return
			end
		elseif phase == "looks" then
			h.stare = smooth(since / 0.12)
			if since > LOOKS then
				go("claws")
				local at = cell.face + UP * 4.8 + cell.out * 0.5
				w.say("Cry", at)
				w.say("Whoosh", at, 0.7)
				w.say("Iron", at, 0.8, 1.06)
				strikes(iron, 0.12)
				Fright.strike(w, 2.4, w.random:NextNumber(-1.5, 1.5), 1)
			end
		elseif phase == "claws" then
			h.reach = math.min(1, h.reach + dt / (if w.calm then 0.5 else 0.11))
			local blows = { 0.5, 0.94, 1.38 }
			h.swing = if w.calm then 0 else 0.7 * thrown(since, blows)
			for i, at in blows do
				if not w.calm and past(at, dt) then
					strikes(iron, 0.09)
					w.say("Iron", cell.face + UP * 5, 0.45, 1.08)
					if i == 3 then
						iron.gives = 1
						w.say("Hinge", cell.face + UP * 1, 0.9, 0.7)
						w.shades.crumbs(cell.face + cell.out * 0.5 + UP * 6.6, 8, cell.out, 0.4)
					end
				end
			end
			if since > TEARS + 0.25 then
				go("begs")
				h.to, h.quick = SITS, 4.2
				w.say("Drag", cell.face + UP * 2.4, 0.7, 1.2)
			end
		elseif phase == "begs" then
			h.swing = 0
			h.begs = math.clamp((since - 0.5) / 0.8, 0, 1)
			h.tilt = -16 * smooth((since - 0.7) / 1.2)
			if past(1.6, dt) then
				w.say("CrySoft", cell.face + UP * 2.8 + cell.out * 0.3, 0.8, 0.86)
			end
			if since > BEGS then
				if w.calm then
					snatched()
				else
					goesOut()
				end
				return
			end
		end
		holds(w, h, cell, iron, dt)
		if glow then
			-- from under its jaw; before the hand that comes out; over the one that lies open
			local k = smooth(h.reach)
			glow.point.WorldPosition = cell.face + cell.out * (1.2 + 1.5 * k - 0.5 * h.begs) + UP * (h.pose.head - 2 + 0.3 * k + 2 * smooth(h.begs))
		end
	end)
end

--==========================================================================
-- THE THIRD TIME, AND THE FOURTH: NOBODY
--==========================================================================
local function nobody(w: Fright.World, r: Reel.Reel, cell: Place, wait: number, knocks: boolean)
	local iron = newIron(cell)
	r:always(function()
		cell.grille.CFrame = cell.home
		w.hush(false)
	end)
	r:at(0, function()
		w.hush(true)
	end)
	local long
	if knocks then
		for i = 0, 2 do
			r:at(wait + 0.4 + 0.75 * i, function()
				w.say("Iron", cell.face + UP * 3.4, 0.16, 1.25)
				strikes(iron, 0.018)
			end)
		end
		long = wait + 3.6
	else
		local run = (cell.deep - 1) / RUN
		feet(w, r, cell, wait, cell.deep, 1)
		r:at(wait + run, function()
			blow(w, cell, iron, false)
		end)
		-- and away again, slower
		for i = 0, 4 do
			r:at(wait + run + 2.3 + 0.34 * i, function()
				w.say("BareStep", cell.face - cell.out * (1 + 1.6 * i), 0.7 - 0.12 * i, 0.95)
			end)
		end
		long = wait + run + 4.6
	end
	r:during(0, long, function(_, _, dt)
		trembles(w, iron, dt)
	end)
	r:ends(long + 0.4)
end

--==========================================================================
function Cell.begin(w: Fright.World, spot: any?): Reel.Reel?
	local eye = w.eye().Position
	local cell: Place? = if spot then spot.cell else cellNear(w, eye)
	if not cell or cell.deep < 4 or ((cell.face - eye) * flat).Magnitude < CLOSE + 1.4 then
		return nil
	end
	local wait = math.max(0.1, STOP + SILENCE - (if spot then spot.since else STOP))
	local which = w.seen % 4
	local r = Reel.new()
	if which <= 1 then
		if which == 1 and not Fright.unseen(w, cell.face + UP * STANDS.head) then
			return nil -- (it cannot have been standing there all the while)
		end
		local s = w.shades.body("dead_starved")
		if not s then
			return nil
		end
		somebody(w, r, cell, s, wait, which == 1)
	else
		nobody(w, r, cell, wait, which == 3)
	end
	return r
end

return Cell :: Fright.Module
