--!strict
--[[
	Frights.Cell (2026-12-30)
	THE ONE IN THE CELL. Whoever pulls the lever in the hall of the cells has the bars of one at his side, and it is dark behind them. The
	iron of the lever has come to rest. Then bare feet run, in there; and something leaps upon the bars with its whole body.

	    0.50     (after the pull: the lever's own iron stop) silence
	    0.85     bare feet: it comes out of the dark at the back of the cell, eight studs in less than half a second
	    1.27     it strikes: the iron, a cry, the picture thrown away from it. His flame sinks, and stays sunk as long as it is there: the
	             bars are black, and what hangs behind them is pale.
	    -        and there it hangs, high over him: both hands round the bars, its feet on the iron that lies across them. It throws
	             itself back and against them, twice. It is not looking at him yet.
	    LOOK     whoever turns to it: its head comes round, and for a quarter of a second it only looks. Then one arm shoots out to him
	             through the bars, up to the shoulder, and it tears at the iron with the other.
	    +1.65    the third time the grille springs out of its bed, its foot foremost, with the whole of it on the iron: over him. It holds.
	             It falls shut.
	    +2.55    it slides down the bars until it sits on its heels; and the hand that clawed turns over, and lies open. It begs.
	    +6.6     the light goes out for a breath. Where it sat lie the bones that lay at the back of the cell.

	Nothing of it comes through the bars but that arm. WHOEVER GOES UP TO IT: before he is there it is snatched back into the dark, its
	arms still out to him, its feet off the ground, as if something in there had it by the spine; its face is the last of it. Whoever
	runs off, or never looks, has only heard it. In each of these the bones lie at the bars when he looks again, and stay there for this
	visit (but not where he has gone to the bars and looks in).

	THE SECOND TIME nothing runs. It has been standing at the bars all the while, quite still, and has watched him pull. Whoever sees it
	sees his flame sink, and its face not sink with it, and its head go slowly to one side; then it is dark for a breath, and it has
	never been there. (Who does not turn hears it shift its hands.)
	THE THIRD TIME there are the feet and the blow: the iron springs out, and stays out, as if somebody hung on it, and is torn at, and
	something breathes; and nobody is there. It falls shut. Then the feet go away again.
	THE FOURTH TIME somebody knocks on the iron, three times, politely.

	For somebody who has asked for less motion: the grille stands still, it hangs there without throwing itself about, nothing is thrown,
	the flame sinks slowly, and it goes back into the dark on its own feet, its face to him.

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
local TEARS = 2.05 -- and tears at the bars
local BLOWS = { 0.5, 0.94, 1.38 } -- at these moments
local SPRINGS = 0.36 -- the last time the grille springs out by so much (the sine of its angle), and falls shut
local HOLDS = 0.6 -- seconds after that
local LEANS = 0.2 -- (by so much when nobody hangs on it)
local BEGS = 4 -- and holds its hand out

local SUNK, SINKS = 0.35, 0.24 -- of his flame: as long as it is there, and while it claws
local LONGEST = 34 -- seconds
local LIGHT = Color3.fromRGB(196, 200, 190) -- on its face, and on the hand that comes out (pale: the flame does not do this)
local BLACK, BLACKER = Color3.new(0, 0, 0), 0.85 -- the iron goes black as the flame sinks: so it is the paler thing behind it

local flat = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

type Place = {
	grille: BasePart,
	home: CFrame,
	color: Color3,
	face: Vector3, -- the gap its face comes to: in the plane of the bars, on the floor
	out: Vector3, -- out of the cell
	right: Vector3, -- to the right hand of whoever looks out of it
	gap: number, -- studs from bar to bar
	deep: number, -- studs behind the bars that are free
}

-- How it holds itself at the bars, in studs over the floor: its feet (on the floor, or on the iron that lies across the bars), its head,
-- its hands; how far its feet are behind the iron; how far its back is bent (degrees).
type Pose = { feet: number, head: number, right: number, left: number, back: number, bow: number }
local HANGS: Pose = { feet = 3.45, head = 5.75, right = 7.4, left = 5.2, back = 1, bow = 20 }
local STANDS: Pose = { feet = 0, head = 4.6, right = 3.75, left = 3.55, back = 0.7, bow = 5 }
local SITS: Pose = { feet = 0, head = 3, right = 2.5, left = 3.35, back = 1.3, bow = 26 }

--==========================================================================
-- THE PLACE
--==========================================================================
local grilles: { BasePart } = {}
local lever: Instance? = nil

-- The bars nearest to `from` (they are shut in on the other side).
local function cellNear(w: Fright.World, from: Vector3): Place?
	if #grilles == 0 or not grilles[1]:IsDescendantOf(Workspace) then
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
		color = grille.Color,
		face = face,
		out = out,
		right = right,
		gap = gap,
		deep = math.min(DEEP, if back then back.far - 0.6 else DEEP),
	}
end

local function theLever(w: Fright.World): PVInstance?
	if not (lever and lever:IsDescendantOf(Workspace)) then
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
	gave: number, -- 0 as it always stood .. 1 it has sprung out, its foot foremost
	wide: number, -- (by so much: the sine of its angle)
	falls: number?, -- seconds since it falls shut
	black: number, -- 0 as it always was .. 1 as black as it goes; and whither that goes, how fast
	blacks: number,
	quick: number,
}

local function newIron(cell: Place): Iron
	return { cell = cell, since = 9, hard = 0, off = Vector3.zero, gave = 0, wide = 0, falls = nil, black = 0, blacks = 0, quick = 40 }
end

-- Whither the grille has turned about its upper edge, and whoever hangs on it with it.
local function turnOf(iron: Iron): CFrame
	if iron.gave < 1e-3 then
		return CFrame.identity
	end
	local top = iron.cell.face + UP * HIGH
	return CFrame.new(top) * CFrame.fromAxisAngle(iron.cell.right, math.asin(iron.wide * iron.gave)) * CFrame.new(-top)
end
local function strikes(iron: Iron, hard: number)
	iron.since, iron.hard = 0, hard
end
local function trembles(w: Fright.World, iron: Iron, dt: number)
	iron.since += dt
	local t, cell = iron.since, iron.cell
	iron.black += (iron.blacks - iron.black) * (1 - math.exp(-dt * iron.quick))
	cell.grille.Color = cell.color:Lerp(BLACK, BLACKER * iron.black)
	if w.calm then
		return
	end
	iron.off = if t > 1.4 then Vector3.zero else cell.out * (iron.hard * math.exp(-t * 4.2) * math.sin(t * 74))
	local falls = iron.falls
	if falls then
		iron.falls = falls + dt
		iron.gave = math.max(0, 1 - ((falls + dt) / 0.3) ^ 2)
		if iron.gave <= 0 then
			iron.falls, iron.wide = nil, 0
			strikes(iron, 0.1)
			w.say("Iron", cell.face + UP * 2, 0.8, 0.94)
			w.rumble(0.6)
		end
	elseif iron.wide > 0 then
		iron.gave += (1 - iron.gave) * (1 - math.exp(-dt * 22))
	end
	cell.grille.CFrame = turnOf(iron) * cell.home + iron.off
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

-- The blow itself, for ears and hands. (`cry`: somebody hangs there, and his flame stays sunk until it is gone; else for `lasts`.)
local function blow(w: Fright.World, cell: Place, iron: Iron, cry: boolean, lasts: number?)
	local at = cell.face + UP * 4.4
	w.say("Iron", at)
	if cry then
		w.say("Cry", at)
		w.dark.dim(SUNK, LONGEST, 0.9, 0)
		iron.blacks, iron.quick = 1, if w.calm then 5 else 40
	else
		w.say("BodyDown", at, 0.6)
		w.dark.dim(0.5, lasts or 0.12, 0.5)
	end
	strikes(iron, 0.14)
	w.shades.crumbs(cell.face + cell.out * 0.5 + UP * 6.6, 9, cell.out, 0.5)
	-- away from where it comes from
	Fright.strike(w, 1.2, if cell.out:Dot(w.eye().RightVector) < 0 then 2.4 else -2.4, 1)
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
	turn: CFrame, -- (how far it had swung out with the iron, a picture ago)
	t: number,
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function newHeld(s: any, pose: Pose): Held
	return { s = s, arm = { s = s, out = Vector3.zAxis }, pose = table.clone(pose), to = pose, quick = 9, knees = 0.2, leans = 0, aside = 0, swing = 0, reach = 0, begs = 0, stare = 0, tilt = 0, turn = CFrame.identity, t = 0 }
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
		local away = cell.face + UP * p.head + out * 0.1 + iron.off - h.turn:Inverse() * w.shades.head(s)
		h.knees = math.clamp(h.knees - away.Y * math.min(1, dt * 14), -0.1, 2.6)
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
			local eye = turnOf(iron):Inverse() * w.eye().Position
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
	-- and all of it with the iron, wherever that has swung
	local turn = turnOf(iron)
	h.turn = turn
	if iron.gave >= 1e-3 then
		s.real = turn * s.real
		for _, hand in s.hands do
			hand.at = turn * hand.at
			hand.fingers, hand.palm = turn:VectorToWorldSpace(hand.fingers), turn:VectorToWorldSpace(hand.palm)
		end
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
	local sunk = false -- his flame
	local far = 0 -- how far he was from the bars a picture ago, and how fast that grows less
	local comes = 0
	-- his flame comes up again
	local function rises(within: number)
		if sunk then
			sunk = false
			w.dark.lift(within)
			iron.blacks, iron.quick = 0, 3 / within
		end
	end
	r:always(function()
		cell.grille.CFrame, cell.grille.Color = cell.home, cell.color
		if glow then
			glow.off(0.05)
		end
		if s.used then
			w.shades.away(s)
		end
		rises(0.9)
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
		iron.wide, iron.gave, iron.falls = 0, 0, nil
		rises(1.4)
		r:during(0, 1.4, function(_, _, dt)
			trembles(w, iron, dt)
		end)
		r:ends(1.4)
	end
	-- he looks: the light goes, and with the light, it
	local function goesOut()
		r:cut()
		light(0.05)
		rises(1.1)
		w.dark.out(0.36, 0.7)
		w.say("BreathIn", cell.face + UP * 2.6, 1, 0.8)
		r:during(0, 0.12, function(_, _, dt)
			holds(w, h, cell, iron, dt)
		end)
		r:at(0.14, function()
			w.shades.away(s)
			cell.grille.CFrame, cell.grille.Color = cell.home, cell.color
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
		-- (and nothing is to be heard for a while)
		r:at(1.8, function() end)
	end
	-- he comes up to it: something has it by the spine, and it is gone into the dark behind it, its arms still out to him
	local function snatched()
		r:cut()
		w.say(if w.calm then "Breath" else "Whoosh", cell.face + UP * 4 - cell.out, 0.8, 1.15)
		local from = s.at.Position
		local floor = cell.face.Y + s.sole
		local range = if glow then glow.light.Range else 0
		local gone = 0
		if iron.wide > 0 then
			iron.falls = iron.falls or 0
		end
		r:during(0, 4, function(_, t, dt)
			trembles(w, iron, dt)
			if not s.used then
				return
			end
			-- (it does not touch the ground; with less motion it lets go, and walks backwards)
			if w.calm then
				-- (and never lets him come nearer than he may)
				local his = ((cell.face - w.eye().Position) * flat).Magnitude
				gone = math.max(gone + dt * 4.6 * smooth(t / 0.5), CLOSE + 0.8 - his)
			else
				gone = 2 * t + 20 * t * t
			end
			local at = from - cell.out * gone
			at = Vector3.new(at.X, from.Y + (floor - from.Y) * smooth(gone / (if w.calm then 1.6 else cell.deep)), at.Z)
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
			if glow then
				-- (the light goes with its face, as long as there is any)
				glow.point.WorldPosition = w.shades.head(s) + cell.out * 1.1 + UP * 0.2
				glow.light.Range = range * (1.25 - 0.75 * math.min(1, gone / cell.deep))
			end
			if gone > cell.deep - 0.8 then
				light(0.05)
				w.shades.away(s)
			end
		end)
		r:when(0.4, 4, function()
			return not s.used
		end, function()
			r:cut()
			rises(1.4)
			r:during(0, 1.5, function(_, _, dt)
				trembles(w, iron, dt)
			end)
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
				s.bow = 14 + (HANGS.bow - 14) * k
				-- (its knees drawn up)
				h.knees = 0.2 + 2 * k
				s.motion.style.crouch = h.knees / s.motion.scale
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
		local his = ((cell.face - eye.Position) * flat).Magnitude
		comes += (math.clamp((far - his) / math.max(dt, 1e-3), 0, 26) - comes) * math.min(1, dt * 16)
		far = his
		-- (its face comes nearer with the iron it hangs on)
		local now = his - iron.wide * iron.gave * (HIGH - h.pose.head)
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
			-- it only looks; his flame sinks, and its face does not sink with it
			if not looked and seen > 0.1 then
				looked = true
				since = 0
				sunk = w.dark.dim(SUNK, LONGEST, 0.9, 1.6)
				iron.blacks, iron.quick = 1, 1.9
				glow = w.shades.glow(cell.face + cell.out * 0.7 + UP * STANDS.head, LIGHT, 0, 1.6, false)
			end
			if looked then
				if glow then
					glow.light.Range = 2.6 * smooth(since / 1.6)
				end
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
				blow(w, cell, iron, true)
				sunk = true
				glow = w.shades.glow(cell.face + cell.out * 0.7 + UP * HANGS.head, LIGHT, 2.8, 2.3, false)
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
				w.dark.dim(SINKS, TEARS + 0.4, 1.3, 0.2)
			end
		elseif phase == "claws" then
			h.reach = math.min(1, h.reach + dt / (if w.calm then 0.5 else 0.11))
			h.swing = if w.calm then 0 else 0.7 * thrown(since, BLOWS)
			for i, at in BLOWS do
				if not w.calm and past(at, dt) then
					strikes(iron, 0.09)
					w.say("Iron", cell.face + UP * 5, if i == 3 then 1 else 0.45, 1.08)
					if i == 3 then
						-- the grille springs out of its bed, with it on it (as far as he leaves room for it)
						iron.wide = math.clamp((his - CLOSE - 0.9) / (HIGH - h.pose.head), 0.03, SPRINGS)
						w.say("Hinge", cell.face + UP * 1, 1, 0.8)
						w.shades.crumbs(cell.face + cell.out * 0.5 + UP * 6.6, 12, cell.out, 0.5)
						Fright.strike(w, 2.6, 0, 1)
					end
				end
			end
			if iron.wide > 0 and not iron.falls and since > BLOWS[3] + HOLDS then
				iron.falls = 0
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
			-- close before its brow; a little farther when the hand comes out, and over the one that lies open
			local k = smooth(h.reach)
			glow.point.WorldPosition = turnOf(iron) * (cell.face - cell.right * 0.35 + cell.out * (0.8 + 0.3 * k) + UP * (h.pose.head + 0.1))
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
			blow(w, cell, iron, false, 1.9)
			-- out it springs, as if a whole body hung on it; and there it stays, and is torn at; and there is none
			local his = ((cell.face - w.eye().Position) * flat).Magnitude
			iron.wide = math.clamp((his - CLOSE) / HIGH, 0.03, LEANS)
		end)
		for _, at in { 0.7, 1.25 } do
			r:at(wait + run + at, function()
				if not w.calm then
					strikes(iron, 0.1)
					w.say("Iron", cell.face + UP * 5, 0.4, 1.1)
				end
			end)
		end
		r:at(wait + run + 1.5, function()
			w.say("Breath", cell.face + UP * 5 + cell.out * 1.2)
		end)
		r:at(wait + run + 1.9, function()
			iron.falls = 0
		end)
		-- and away again, slower
		for i = 0, 4 do
			r:at(wait + run + 2.8 + 0.34 * i, function()
				w.say("BareStep", cell.face - cell.out * (1 + 1.6 * i), 0.7 - 0.12 * i, 0.95)
			end)
		end
		long = wait + run + 5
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
