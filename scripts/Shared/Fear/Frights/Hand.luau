--!strict
--[[
	Frights.Hand (2026-12-30)
	THE HAND. He walks, and before him, close beside his way, the earth moves a little. When he is all but there an arm breaks out of it,
	straight up, the hand wide open. It takes him by the foot. He stumbles, and is past it.

	    0.00   clods roll, the ground cracks, at the edge of his light
	    ~0.4   it breaks open, before his feet (where he goes, and not where he looked): an arm, as far as it goes. The flame sinks.
	    ~1.0   it falls on his foot: he stumbles over it
	           It stands up again and grasps after him, up, open, down, shut, until he has looked at it (or for two seconds);
	           then it is drawn under: a pull, and only the hand stands out; another, and its fingers hold on to the edge; and they slip.

	WHOEVER STOPS at the first sound: the earth stirs once more, nearer, and there it breaks out, before his eyes.
	WHOEVER TURNS AWAY from the first sound sees nothing: the earth has moved, that is all.

	THE SECOND TIME there is no sound before it and nothing to be seen: his foot is held for a moment. He turns round, and there it is, a
	few steps back, and grasps. And while he stands and looks at it, another breaks out right before him.
	THE THIRD TIME (below the ground) it is there already: at the edge of his light an arm stands out of the earth, limp at the wrist, like
	something long dead. Whoever comes near is taken by the foot. Whoever stops and looks: his flame sinks, the hand is lifted, turns its
	palm to him and opens. Whoever looks away does not find it again.
	THE FOURTH TIME there is no hand. Something strikes the ground from below, just where he stands, wherever he goes.

	For somebody who has asked for less motion: the picture is not thrown, he does not stumble, and it comes out slowly.

	It slows nobody and holds nobody. Never near a place where the real ones come out of the earth (`Marks.nest…`, `Marks.Rise…`).

	Location: ReplicatedStorage.Shared.Fear.Frights.Hand
]]

local Fear = script.Parent.Parent
local Arms = require(Fear.Arms)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local Hand = {}

local BODY = "dead_buried"
local UP = Vector3.yAxis
local flat = Vector3.new(1, 0, 1)
local LIGHT = Color3.fromRGB(190, 190, 166) -- (pale: a hand in a warm light is alive, and in a blue one it is a glove. Seen in Studio, 30 Dec)

local BESIDE = 1.15 -- studs its hole is beside his way
local REACH = 2.3 -- studs from the hole to his feet: so near it takes him
local AHEAD = 0.6 -- seconds before he is there it breaks out: time to see it, and none to stop
local STIRS = 0.4 -- and so long before that the earth moves
local FARTHEST = 22 -- studs
local UNDER = 2.7 -- nearer than this it stands below his picture
local BEFORE = 5.4 -- studs before somebody who stands
local DARKNESS = 12.5 -- studs: farther than the flame shows anything below the ground
local LOOKS = 1.2 -- seconds he has looked at one that seems long dead

--==========================================================================
-- THE GROUND
--==========================================================================
type Place = { at: Vector3, normal: Vector3 }

-- Is it earth that was met, and not the stone or the wood that lies on it?
local function earth(hit: Sense.Hit?): boolean
	local thing = if hit then hit.thing else nil
	return thing ~= nil and thing:IsA("Terrain")
end

-- Soft, all but level ground under `from`, nobody near it, no grave of the real ones either; `seen`: and he can see it.
local function place(w: Fright.World, from: Vector3, seen: boolean): Place?
	local hit = w.cast(Vector3.new(from.X, w.feet().Y + 3.4, from.Z), UP * -5)
	if not (hit and earth(hit) and hit.normal.Y > 0.7) then
		return nil
	end
	local eye = w.eye().Position
	if seen and w.cast(eye, hit.at + UP * 0.8 - eye) then
		return nil
	end
	for _, p in w.others() do
		if ((p - hit.at) * flat).Magnitude < 5 then
			return nil
		end
	end
	local marks = w.find("Marks")
	for i = 1, if marks then 26 else 0 do
		local m = (marks :: Instance):FindFirstChild("nest" .. i) or (marks :: Instance):FindFirstChild("Rise" .. i)
		if m and m:IsA("PVInstance") and ((m:GetPivot().Position - hit.at) * flat).Magnitude < 6 then
			return nil
		end
	end
	return { at = hit.at, normal = hit.normal }
end

--==========================================================================
-- THE ARM
--==========================================================================
type One = {
	at: Vector3, -- its hole
	b: Arms.Breach,
	a: Arms.Arm?, -- (nil: only the earth has moved)
	phase: string,
	since: number, -- seconds of this phase
	seen: number, -- seconds he has looked at it
	away: number, -- and since when he has not
	least: number, -- seconds the earth moves before it breaks out for somebody who walks onto it
	fuse: number?, -- it breaks out so long after the earth has moved, wherever he is
	lean: Vector3,
	wrist: Vector3, -- from its shoulder
	v: Vector3,
	grip: number,
	glow: any,
	bright: number,
}

local function toHim(w: Fright.World, at: Vector3): (Vector3, number)
	local d = (w.feet() - at) * flat
	return if d.Magnitude > 0.05 then d.Unit else Vector3.zAxis, d.Magnitude
end

local function go(one: One, phase: string)
	one.phase, one.since = phase, 0
	if phase == "grasps" then
		one.seen = 0 -- (what he has seen before he was past it does not count: he is to turn round to it)
	end
end

-- A body under its hole, of which only the arm will be seen. False: there is none free.
local function lie(w: Fright.World, one: One): boolean
	local side = if w.random:NextNumber() < 0.5 then "Right" else "Left"
	local a = Arms.new(w, BODY, one.at, UP, w.eye().Position, -(toHim(w, one.at)), side)
	if a then
		a.turn = 90
		Arms.bare(a, { side .. "UpperArm", side .. "LowerArm", side .. "Hand" })
	end
	one.a = a
	return a ~= nil
end

--[[
	One picture of the arm: its wrist on the way to `to`, its fingers to `want`; `quick`: how hard it is thrown there. The one it belongs
	to lies with his head away from him, and turns as he goes round: so a hand that is held up shows him its palm.
]]
local function draw(w: Fright.World, one: One, a: Arms.Arm, dt: number, to: Vector3, want: Vector3, grip: number, quick: number)
	local way = toHim(w, one.at)
	a.spine = -way
	Arms.place(a)
	local shoulder = Arms.shoulder(a, a.side)
	-- (a spring without a swing)
	local d = one.wrist - (to - shoulder)
	local e = math.exp(-quick * dt)
	local k = (one.v + d * quick) * dt
	one.v = (one.v - k * quick) * e
	one.wrist = to - shoulder + (d + k) * e
	one.grip += (grip - one.grip) * (1 - math.exp(-dt * 18))
	Arms.lead(a, a.side, shoulder + one.wrist, want, one.grip, UP * 0.3 - way)
	-- (a light of its own that shows it when the flame has sunk, and the earth it stands in: with one so small that it lit nothing else the hand
	-- was a grey spot in the black, seen in Studio on 30 Dec)
	local bright = if w.dark.share() > 0.9 then 1.3 else 2.2
	if one.glow and one.bright ~= bright then
		one.glow.off(0.12)
		one.glow = nil
	end
	one.bright = bright
	one.glow = one.glow or w.shades.glow(one.at, LIGHT, 0, bright, false)
	local palm = a.s.hands[a.side]
	local lit = palm.at + palm.fingers * 0.3 + (way + UP) * 0.7
	one.glow.point.WorldPosition = lit
	one.glow.light.Range = math.clamp((lit.Y - (w.ground(lit) or one.at.Y)) * 1.8, 0, 3.4)
end

local function drop(w: Fright.World, one: One)
	if one.glow then
		one.glow.off(0.1)
		one.glow = nil
	end
	if one.a then
		Arms.away(w, one.a)
		one.a = nil
	end
end

local function breaks(w: Fright.World, one: One)
	if not lie(w, one) then
		go(one, "shuts")
		return
	end
	w.say("EarthBreaks", one.at)
	w.say("BreathIn", one.at, 1, 1.15)
	w.shades.crumbs(one.at + UP * 0.3, 12, UP, 0.05, 40)
	if w.dark.share() > 0.9 then
		w.dark.dim(0.35, 2, 0.9, if w.calm then 0.4 else 0.05)
	end
	go(one, "up")
end

--==========================================================================
-- WHAT IT DOES
--==========================================================================
-- One picture of it.
local function step(w: Fright.World, one: One, dt: number)
	one.since += dt
	local at, phase, since, a = one.at, one.phase, one.since, one.a
	local way, far = toHim(w, at)
	-- (told at the one picture in which second `s` of this phase begins)
	local function strikes(s: number): boolean
		return since >= s and since - dt < s
	end
	if Fright.sees(w, at + UP * 0.9, 50) then
		one.seen, one.away = one.seen + dt, 0
	else
		one.away += dt
	end

	if phase == "stirs" then
		if since == dt then
			w.say(if w.area == "wood" then "Leaves" else "Grains", at, 1, 0.8)
			w.shades.crumbs(at + UP * 0.15, 3, UP, 0.3, 30)
		end
		Arms.widen(one.b, 0, 0.7 * math.min(1, since / STIRS))
		if since > (one.fuse or 99) or (since > one.least and far < REACH + w.speed() * AHEAD) then
			breaks(w, one)
		elseif since > 4 then
			go(one, "shuts")
		end
	elseif phase == "shuts" or not a then
		-- the earth falls over it
		if one.a then
			w.say("Crumbs", at)
			w.shades.crumbs(at + UP * 0.2, 5, UP, 0.12, 40)
			drop(w, one)
		end
		Arms.widen(one.b, math.max(0, 1 - since / 0.25), math.max(0, 1 - since / 0.25))
		if since > 0.25 then
			Arms.shut(one.b)
			go(one, "over")
		end
	elseif phase == "still" then
		-- it hangs over his way, limp at the wrist. Whoever stands and looks: his flame sinks, its joints crack, it is lifted, its palm turns to
		-- him, and its fingers open
		a.deep = 0.1
		local k = Arms.smooth((one.seen - LOOKS) / 1.1)
		local hangs, points = at + UP * 1.5 + one.lean * 0.7 + way * 0.2, at + UP * 0.6 + one.lean * 3 + way * 0.6
		draw(w, one, a, dt, hangs:Lerp(at + UP * 2 + way * 0.35, k), points:Lerp(at + UP * 6 + way * 2.4, k), 0.1 - 1.1 * k, 12)
		for i, s in { 0, 0.3, 0.52, 0.86 } do
			if one.away == 0 and one.seen >= LOOKS + s and one.seen - dt < LOOKS + s then
				w.say("Neck", at + UP * 1.6, 0.5 + 0.12 * i, 1.1 - 0.06 * i)
				if i == 1 then
					w.dark.dim(0.4, 2.4, 0.9, 0.8)
				end
			end
		end
		if far < REACH + w.speed() * 0.12 then
			w.say("BreathIn", at, 1, 1.15)
			if w.dark.share() > 0.9 then
				w.dark.dim(0.35, 1.6, 0.9, if w.calm then 0.4 else 0.05)
			end
			go(one, "falls")
		elseif one.seen > LOOKS + 1.7 then
			go(one, "goes")
		elseif since > 14 or (since > 1 and one.away > 0.35) then
			go(one, "shuts")
		end
	elseif phase == "up" then
		local out = math.min(1, since / (if w.calm then 0.5 else 0.08))
		a.deep = 1.9 * (1 - out)
		Arms.widen(one.b, out, 1)
		local shakes = Vector3.new(math.noise(since * 6, 1), 0, math.noise(since * 6, 2)) * 0.5
		draw(w, one, a, dt, at + UP * 3 + way * 0.25 + shakes, at + UP * 6 + way * 1.5, -1, 45)
		if out == 1 and far < REACH then
			go(one, "falls")
		elseif out == 1 and since > (if w.speed() > 1 then 1.1 else 0.4) then
			go(one, "grasps")
		end
	elseif phase == "falls" then
		-- on his foot
		local foot = at + way * math.min(far, 1.5)
		foot = Vector3.new(foot.X, w.ground(foot) or at.Y, foot.Z)
		draw(w, one, a, dt, foot + UP * 0.35, foot + way * 2, if since > 0.1 then 0.5 else -1, 34)
		if strikes(0.12) then
			w.shades.crumbs(foot + UP * 0.2, 4, UP, nil, 30)
			w.say("BlowSoft", w.feet(), 0.9, 0.62)
			Fright.strike(w, -5, w.random:NextNumber(-3, 3), 0.9)
			if not w.calm then
				w.kick(UP * -0.5, 0.18)
			end
		elseif since > 0.3 then
			go(one, "grasps")
		end
	elseif phase == "grasps" then
		-- it comes down on nothing, and shuts; up again, wide open; and again
		a.deep = 0
		local k = (since + 0.48) % 0.78
		if k < dt then
			one.lean = Vector3.new(w.random:NextNumber(-0.45, 0.45), 0, w.random:NextNumber(-0.45, 0.45))
		end
		if k < 0.48 then
			draw(w, one, a, dt, at + UP * 1.8 + way * 0.35 + one.lean, at + UP * 6 + way * 2, -1, 15)
		else
			draw(w, one, a, dt, at + UP * 1.35 + way * 0.95 + one.lean, at + UP * 1.2 + way * 4, 0.45, 24)
		end
		if strikes(0.1) then
			w.say("CrySoft", at - UP * 2, 0.8, 0.7)
		elseif since > 0.6 and (one.seen > 1.5 or since > 2.4) then
			go(one, "goes")
		end
	elseif phase == "goes" then
		-- drawn under: a pull, and only the hand stands out, wide open; another, and its fingers hold on to the edge; and they slip
		local pull = if since < 0.45 then 1 elseif since < 1.05 then 2 else 3
		a.deep += ((if pull == 1 then 1.05 elseif pull == 2 then 1.3 else 2.6) - a.deep) * (1 - math.exp(-dt * 20))
		if pull == 1 then
			draw(w, one, a, dt, at + UP * 2 + way * 0.2, at + UP * 5 + way * 1.5, -1, 30)
		else
			local edge = at + way * 0.5 + UP * 0.2
			draw(w, one, a, dt, if pull == 2 then edge else at - UP * 1.6, edge + way * 2 - UP, if pull == 2 then 0.1 else 1, 30)
		end
		if since == dt or strikes(0.45) or strikes(1.05) then
			w.say(if pull == 1 then "Drag" else "Scratch", at, 0.8, 0.9)
			w.shades.crumbs(at + way * 0.5 + UP * 0.1, 3, UP - way, 0.2, 30)
		elseif since > 1.2 then
			go(one, "shuts")
		end
	end
end

--==========================================================================
-- THE FOUR TIMES
--==========================================================================
-- The fourth: from below, just where he stands.
local function strikes(w: Fright.World, r: Reel.Reel)
	for i, t in { 0, 0.95, 1.6, 2.1 } do
		r:at(t, function()
			local feet = w.feet()
			local ground = w.cast(feet + UP, UP * -3)
			if not (ground and earth(ground)) then
				return
			end
			w.say("BlowSoft", feet - UP * 2, 0.55 + 0.12 * i, 0.5)
			for _ = 1, 3 do
				w.shades.crumbs(ground.at + Vector3.new(w.random:NextNumber(-1.4, 1.4), 0.1, w.random:NextNumber(-1.4, 1.4)) + w.around.way * 1.6, 2, UP, 0.3, 20)
			end
			w.rumble(0.2 + 0.1 * i)
			if not w.calm then
				w.kick(UP * 0.1, 0.06)
			end
		end)
	end
	r:at(3.1, function()
		w.say("Scratch", w.feet() - UP, 0.9, 0.8)
	end)
	r:ends(4.4)
end

function Hand.begin(w: Fright.World): Reel.Reel?
	local r = Reel.new()
	local time = w.seen % 4
	if time == 3 then
		strikes(w, r)
		return r
	end

	local ones: { One } = {}
	r:always(function()
		for _, one in ones do
			drop(w, one)
			Arms.shut(one.b)
		end
	end)
	local function add(p: Place, phase: string, fuse: number?): One
		local one: One = {
			at = p.at, b = Arms.breach(w, p.at, p.normal), a = nil, phase = phase, since = 0, seen = 0, away = 0, least = 99, fuse = fuse,
			lean = Vector3.zero, wrist = -UP, v = Vector3.zero, grip = 0, glow = nil, bright = 0,
		}
		table.insert(ones, one)
		return one
	end
	-- Beside his way, on this side or on the other.
	local side = Fright.side(w)
	local function before(way: Vector3, far: number, beside: number): Place?
		local on = w.feet() + way * far
		local off = way:Cross(UP) * beside * side
		return place(w, on + off, true) or place(w, on - off, true)
	end

	local way = w.around.way
	local p: Place? = nil
	if time == 1 then
		p = place(w, w.feet() - way * 0.6, false)
	elseif time == 2 and w.area == "tombs" and w.around.ahead > DARKNESS + 1.5 then
		p = before(way, DARKNESS, BESIDE)
	end
	local first: One
	if p then
		first = add(p, if time == 1 then "falls" else "still")
		if not lie(w, first) then
			r:stop()
			return nil
		end
		Arms.widen(first.b, 1, 1)
		first.lean = ((w.feet() + way * DARKNESS - p.at) * flat).Unit
		if time == 1 then
			(first.a :: Arms.Arm).deep = 0
			w.say("EarthBreaks", p.at, 0.7)
			w.shades.crumbs(p.at + UP * 0.3, 8, UP, 0.05, 40)
			w.dark.dim(0.45, 3, 0.9, if w.calm then 0.4 else 0.05)
		end
	else
		-- (where he would be past it before he has seen it there is no room for it; nor before somebody who stands)
		local speed = w.speed()
		local least = math.max(4.5, UNDER + speed * 0.42)
		local far = math.min(REACH + speed * (AHEAD + STIRS), FARTHEST, w.around.ahead - 1.6)
		p = if far > least then before(way, far, BESIDE) else nil
		if not p then
			far *= 0.75
			p = if far > least then before(way, far, BESIDE) else nil
		end
		if not p then
			return nil
		end
		first = add(p, "stirs")
		first.least = math.clamp((far - REACH) / speed - AHEAD, 0.08, STIRS * 0.7)
	end
	local from = w.feet()

	-- It is to break out where he goes, and that is not always where he looked when the earth moved: then it is another hole.
	local function onHisWay()
		local went = (w.feet() - from) * flat
		local to = (first.at - w.feet()) * flat
		if went.Magnitude < 0.8 or went.Unit:Dot(to) < 2 then
			return -- (he has stopped, or goes another way: he hears it, and that is all)
		end
		if (to - went.Unit * went.Unit:Dot(to)).Magnitude > BESIDE + 0.45 then
			local q = before(went.Unit, math.min(REACH + w.speed() * AHEAD, to.Magnitude), BESIDE)
			if q then
				Arms.shut(first.b)
				first.at, first.b = q.at, Arms.breach(w, q.at, q.normal)
			end
		end
	end

	-- whoever stands: another, right before him; `stood`: for how long he has
	local stood = 0
	r:during(0, 60, function(_, _, dt)
		stood = if w.speed() < 1 then stood + dt else 0
		if first.phase == "stirs" and first.since < first.least and first.since + dt >= first.least then
			onHisWay()
		end
		if #ones == 1 then
			local other: Place? = nil
			if first.phase == "stirs" and stood > 0.5 then
				other = before(way, BEFORE, BESIDE)
				go(first, "shuts")
			elseif time == 1 and first.phase == "grasps" and first.seen > 0.45 and stood > 0.2 then
				local back, far = toHim(w, first.at)
				other = if far > BEFORE + 1.2 then before(-back, BEFORE - 0.5, 0.6) else nil
			end
			if other then
				add(other, "stirs", if time == 1 then 0.12 else 0.55)
			end
		end
		local left = false
		for _, one in ones do
			if one.phase ~= "over" then
				step(w, one, dt)
				left = true
			end
		end
		if not left then
			r:cut()
		end
	end)
	return r
end

return Hand :: Fright.Module
