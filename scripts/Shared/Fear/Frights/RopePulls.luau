--!strict
--[[
	Frights.RopePulls (2026-12-30)
	THE ROPE PULLS BACK. Three bell ropes hang in the Catacombs. Whoever pulls one feels it go up again out of their hands; and this once it
	does not stop where it should.

	THE FIRST TIME: HE COMES OUT ALONG IT (the rope of their own pull is on its way up when it begins).
	    0.05     it goes on: hauled up over the wood in two pulls. The grip knocks against the wood up there; it is silent
	    1.15     it is let go: its whole length comes down at once, is taut at a blow, and swings
	    2.30     as it swings back the wall beside it breaks open, and a grey hand shuts on the grip. It hangs dead still
	    2.80     it is jerked to the hole; and by it he hauls himself out of the earth: his shoulders, his face to them, a hand on the wall
	    3.82     once more: he hangs out of the wall to the waist, and the free hand reaches for them. He cries
	    4.45     dark. Something heavy falls back into the wall. 5.2: the light: the rope swings, there is no hole

	ANOTHER TIME: SOMEBODY HOLDS IT. They come, their light has not come so far yet, and wood creaks before them.
	    -        the rope stands aslant, taut, trembling. Nobody is there
	    0.00     (they are near it, or have looked at it for two seconds) it is drawn down, slowly, and stops
	    1.00     their light goes; and comes back slowly. In it stands one who has the rope in his hand, his face to them
	    2.85     it is dark, for a quarter of a second. Nobody. The rope swings loose
	    3.10     bare feet run at them, and past; a breath behind them

	THE THIRD TIME: THE RINGER.
	    0.05     hauled up in two pulls. 1.1: dark; the rope runs, and down there two bare feet are set down
	    1.70     the light: a dead man stands at the rope, both hands on it. He draws it down with his whole back, as they did; he lets it go
	             up; he draws again. No bell is heard. He does not see them
	    3.50     he stops in the middle of it, and his face is turned to them
	    4.20     dark, a quarter of a second. The rope swings, and nobody stands there. A breath beside them

	THE OTHER TIMES: IT IS PULLED BACK.
	    0.05     hauled up, hand over hand, three times; up there it knocks twice, as if somebody tried it. 2.3: it is let go
	    3.42     the hand out of the wall has it, and gives it three tugs, as they gave it: nearer to the hole every time
	    5.30     the hand springs open, the arm goes in. The hole stays open, black, and nothing is in it
	    5.90 ..  whoever looks into it for a while: his face is in it. He cries, and the earth falls shut before him

	No bell ever sounds in it: a bell means that the Doctor goes there. Whoever lays a hand on the rope, or pulls it, has the true one at
	once; whoever goes up to him has the dark at once. With less motion there is only the last one, without its face: the light stays,
	nothing is thrown, the rope goes up and comes down softly, and the hand comes slowly.

	HOW IT MOVES. The true rope is not touched (Client/Controllers/FixtureController moves it after a pull): it is made unseen, and one of
	five pieces hangs in its place, a line of six points with weight, which hangs, falls and swings by itself and has a grip that does not
	bend. What is hauled up goes over the wood and is not there any more.

	Location: ReplicatedStorage.Shared.Fear.Frights.RopePulls
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Fear = script.Parent.Parent
local Arms = require(Fear.Arms)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)
local FixtureMotion = require(ReplicatedStorage.Shared.Anim.FixtureMotion)

local RopePulls = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHO = "dead_buried"
local KEYS = { "bell1", "bell2", "bell3" }
local REACH = 9 -- studs: from so far a rope is pulled
local FIRST, LAST = 12.5, 22 -- studs: so far off they are when somebody takes hold of it before them
local HOLE, BESIDE = -0.3, 1.3 -- studs over the middle of the grip, and beside it: there the wall breaks (low: a bell hangs before it)
local UPPER = { "Head", "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" }
local SIGN: { [string]: number } = { Right = 1, Left = -1 }

--==========================================================================
-- THE THREE ROPES
--==========================================================================
type Rope = {
	key: string,
	pull: Instance, -- the server writes on it when it was pulled (At)
	cord: BasePart,
	grip: BasePart,
	top: Vector3, -- where it comes over the wood
	out: Vector3, -- from the wall behind it to the room
	full: number, -- studs of it that hang down
	low: number, -- where its grip begins and ends, from the rope's end
	high: number,
}

local found: { [string]: Rope } = {}

-- Seconds since somebody pulled it (nil: nobody has).
local function pulled(pull: Instance): number?
	local at = pull:GetAttribute("At")
	return if type(at) == "number" then Workspace:GetServerTimeNow() - at else nil
end

-- (what is far away is not in the place: it is taken out, and comes again)
local function isThere(rope: Rope): boolean
	return rope.cord:IsDescendantOf(Workspace) and rope.grip:IsDescendantOf(Workspace)
end

local function ropeAt(w: Fright.World, key: string): Rope?
	local have = found[key]
	if have and isThere(have) then
		return have
	end
	found[key] = nil
	local pull = w.find("Marks." .. key .. ".Pull")
	local line = if pull then pull:FindFirstChild("Rope") else nil
	local cord = if line then line:FindFirstChild("BellRope_Rope") else nil
	local grip = if line then line:FindFirstChild("BellRope_Wool") else nil
	if not (pull and cord and grip and cord:IsA("BasePart") and grip:IsA("BasePart")) then
		return nil
	end
	-- (if it is still moving after a pull: how it hangs when it does not)
	local hinge, since = pull:GetAttribute("Hinge"), pulled(pull)
	local back = CFrame.identity
	if typeof(hinge) == "CFrame" and since then
		local down, sway = FixtureMotion.rope(since)
		back = hinge * (hinge * CFrame.new(0, -down, 0) * CFrame.Angles(math.rad(sway * 0.4), 0, math.rad(sway))):Inverse()
	end
	local hangs, middle = back * cord.CFrame, (back * grip.CFrame).Position
	local full, half = cord.Size.Y, grip.Size.Y / 2
	local ends = hangs.Position - UP * full / 2
	local low = middle.Y - half - ends.Y
	local rope: Rope = {
		key = key,
		pull = pull,
		cord = cord,
		grip = grip,
		top = hangs.Position + UP * full / 2,
		out = Sense.level(-hangs.RightVector),
		full = full,
		low = low,
		high = low + half * 2,
	}
	if low < 0.1 or rope.high > full - 0.3 then
		return nil
	end
	found[key] = rope
	return rope
end

-- The middle of its grip, as it hangs.
local function gripOf(rope: Rope): Vector3
	return rope.top - UP * (rope.full - (rope.low + rope.high) / 2)
end

--==========================================================================
-- HOW IT HANGS, FALLS AND SWINGS
--==========================================================================
type Set = {
	w: Fright.World,
	r: Reel.Reel,
	rope: Rope,
	cords: { BasePart }, -- its five pieces, from the wood down
	wool: BasePart?, -- and the grip
	p: { Vector3 }, -- its points: 1 on the wood, 4 and 5 the ends of the grip, 6 its own end
	was: { Vector3 }, -- where they were a step ago
	long: number, -- studs of it that hang down
	held: Vector3?, -- somebody holds the grip, and there
	weight: number, -- studs a second, every second
	drag: number,
	left: number, -- seconds that are not reckoned yet
	shiver: number, -- studs it trembles
	back: number, -- 0..1: so far it hangs again as it hung
	side: Vector3, -- along the wall, to where they stand
	arm: Arms.Arm?,
	hole: Arms.Breach?,
}

local STEP = 1 / 120
local SWINGS, FALLS = 60, 170 -- (it swings as slowly as the true one does after a pull; and what is let go falls like a thing with weight)
local WALL = 1.05 -- studs behind it: there it touches the wall

local function reckon(s: Set, dt: number)
	local rope, p, was = s.rope, s.p, s.was
	local half = (rope.high - rope.low) / 2
	s.left = math.min(s.left + dt, 0.1)
	while s.left >= STEP do
		s.left -= STEP
		local keeps = math.exp(-s.drag * STEP)
		for i = 2, 6 do
			local now = p[i]
			p[i] = now + (now - was[i]) * keeps - UP * s.weight * STEP * STEP
			was[i] = now
		end
		local held = s.held
		if held then
			s.long = (held - rope.top).Magnitude + rope.low + half -- (who holds it draws it taut)
		end
		local piece = math.max(0.01, (s.long - rope.high) / 3)
		for _ = 1, 8 do
			if held then
				local up = (rope.top - held).Unit
				p[4], p[5] = held + up * half, held - up * half
			end
			for i = 1, 5 do
				local long = if i <= 3 then piece elseif i == 4 then half * 2 else rope.low
				local way = p[i + 1] - p[i]
				local far = way.Magnitude
				-- (a rope does not push: only the grip keeps its length)
				if far > 1e-4 and (far > long or i == 4) then
					local a = if i == 1 or (held and i >= 4) then 0 elseif i == 4 or i == 5 then 0.4 else 1
					local b = if held and (i == 3 or i == 4) then 0 elseif i == 3 or i == 4 then 0.4 else 1
					if a + b > 0 then
						local pull = way * ((far - long) / far / (a + b))
						p[i] += pull * a
						p[i + 1] -= pull * b
					end
				end
			end
		end
		for i = 2, 6 do
			local deep = (p[i] - rope.top):Dot(rope.out)
			if deep < -WALL then
				p[i] += rope.out * (-WALL - deep)
			end
		end
	end
end

local function lay(s: Set)
	local rope, now = s.rope, s.w.now()
	local down = { 0, (rope.full - rope.high) / 3, (rope.full - rope.high) / 1.5, rope.full - rope.high, rope.full - rope.low, rope.full }
	local at: { Vector3 } = {}
	for i, p in s.p do
		if s.shiver > 0 and i > 1 and i < 5 then
			p += s.side * s.shiver * math.sin(now * 74 + i * 1.7) * (if i == 4 then 0.4 else 1)
		end
		at[i] = p:Lerp(rope.top - UP * down[i], s.back)
	end
	local function piece(part: BasePart, a: Vector3, b: Vector3, long: number?)
		local way = a - b
		local y = if way.Magnitude > 0.02 then way.Unit else UP
		local x = -rope.out + y * rope.out:Dot(y)
		if long and math.abs(part.Size.Y - long) > 0.01 then
			part.Size = Vector3.new(part.Size.X, long, part.Size.Z)
		end
		part.CFrame = CFrame.fromMatrix((a + b) / 2, x.Unit, y)
	end
	for i, c in s.cords do
		piece(c, at[i], at[i + 1], (at[i] - at[i + 1]).Magnitude + 0.03)
	end
	if s.wool then
		piece(s.wool, at[4], at[5])
	end
end

-- Pushes it: so many studs a second at its end, less farther up.
local function push(s: Set, v: Vector3)
	for i = 2, 6 do
		s.was[i] -= v * STEP * (i - 1) / 5
	end
end

local function middle(s: Set): Vector3
	return (s.p[4] + s.p[5]) / 2
end

local function setUp(w: Fright.World, rope: Rope): Set?
	local r = Reel.new()
	local s: Set = {
		w = w, r = r, rope = rope,
		cords = {}, wool = nil,
		p = {}, was = {},
		long = rope.full, held = nil, weight = SWINGS, drag = 0.25, left = 0, shiver = 0, back = 0,
		side = rope.out:Cross(UP),
		arm = nil, hole = nil,
	}
	local true_ = { [rope.cord] = rope.cord.Transparency, [rope.grip] = rope.grip.Transparency }
	r:always(function()
		for part, was in true_ do
			part.Transparency = was
		end
		for _, c in s.cords do
			w.shades.drop(c)
		end
		w.shades.drop(s.wool)
		if s.arm then
			Arms.away(w, s.arm)
		end
		if s.hole then
			Arms.shut(s.hole)
		end
		w.hush(false)
	end)
	for i = 1, 5 do
		local c = w.shades.copy(rope.cord)
		if c and c:IsA("BasePart") then
			s.cords[i] = c
		end
	end
	local wool = w.shades.copy(rope.grip)
	s.wool = if wool and wool:IsA("BasePart") then wool else nil
	if #s.cords < 5 or not s.wool then
		r:stop()
		return nil
	end
	-- it goes on from where the true one is just now
	local high = rope.cord.CFrame * Vector3.new(0, rope.full / 2, 0)
	local ends = rope.cord.CFrame * Vector3.new(0, -rope.full / 2, 0)
	for i, up in { rope.full, rope.high + (rope.full - rope.high) / 1.5, rope.high + (rope.full - rope.high) / 3, rope.high, rope.low, 0 } do
		s.p[i] = if i == 1 then rope.top else ends:Lerp(high, up / rope.full)
		s.was[i] = s.p[i]
	end
	rope.cord.Transparency, rope.grip.Transparency = 1, 1
	if (w.eye().Position - gripOf(rope)):Dot(s.side) < 0 then
		s.side = -s.side
	end
	lay(s)
	return s
end

-- What goes on at every picture. A hand on the rope, or a pull of anybody: the true one is back (in the blink of a light, if there may be one).
local function every(s: Set)
	local w, r, pull = s.w, s.r, s.rope.pull
	local before = pull:GetAttribute("At")
	r:during(0, 90, function(_, _, dt)
		local hand = w.hold()
		if (hand and hand.name == "Rope_" .. s.rope.key) or pull:GetAttribute("At") ~= before then
			if w.calm or w.dark.share() < 0.9 or not w.dark.out(0.12, 0.5) then
				r:stop()
				return
			end
			r:cut()
			r:at(0.06, function()
				r:stop()
			end)
			return
		end
		reckon(s, dt)
		lay(s)
	end)
end

--==========================================================================
-- WHAT IS DONE WITH IT
--==========================================================================
-- Hauled up (or drawn down) until `to` studs of it hang there: a quick start, a hard stop.
local function haul(s: Set, at: number, seconds: number, to: number, share: number)
	local w, top = s.w, s.rope.top
	local from = to
	s.r:at(at, function()
		from = s.long
		w.say("Rope", top, share)
		w.say("Creak", top, share * 0.7)
	end)
	s.r:during(at, at + seconds, function(k)
		s.long = from + (to - from) * (1 - (1 - k) * (1 - k))
	end)
	s.r:at(at + seconds, function()
		w.shades.crumbs(top - UP * 0.2, 3)
	end)
end

-- Its grip against the wood, up there.
local function knock(s: Set, share: number)
	s.w.say("KnockWood", s.rope.top, share)
	s.w.shades.crumbs(s.rope.top - UP * 0.2, 4)
end

-- Whoever holds it up there lets go: it comes down, is taut at a blow, and swings by `v`.
local function letGo(s: Set, at: number, v: Vector3)
	local w, r, calm = s.w, s.r, s.w.calm
	if calm then
		haul(s, at, 0.9, s.rope.full, 0.5)
		return
	end
	r:at(at, function()
		s.shiver = 0
		s.weight, s.long = FALLS, s.rope.full
		push(s, UP * -7)
		w.say("Whoosh", s.rope.top - UP * 2, 0.6)
	end)
	r:at(at + 0.24, function()
		s.weight = SWINGS
		push(s, v)
		w.say("Rope", s.rope.top, 0.9)
		w.say("KnockDull", s.rope.top, 0.8)
		w.shades.crumbs(s.rope.top - UP * 0.2, 9)
		Fright.strike(w, -1.2, 0.8, 0.5)
	end)
end

-- It swings less and less, and hangs as it hung. Then it is over.
local function settles(s: Set, at: number)
	s.r:during(at, at + 1.3, function(k)
		s.drag = 0.25 + 2.4 * k
	end)
	s.r:during(at + 0.8, at + 1.9, function(k)
		s.back = Fright.ease(k)
	end)
	s.r:ends(at + 1.95)
end

--==========================================================================
-- WHO HAS IT
--==========================================================================
-- Shuts a hand of his round the rope at `at`; `f`: whither his forearm points.
local function grasp(a: Arms.Arm, side: string, at: Vector3, f: Vector3, grip: number)
	local right = f:Cross(UP)
	right = if right.Magnitude > 0.05 then right.Unit else Vector3.zero
	Arms.lead(a, side, at - f * 0.24 + right * SIGN[side] * 0.1, at + f * 4, grip)
end

-- One of them waits in the earth behind `mouth`, and nothing is seen of him. Nil: there is none.
local function waits(s: Set, mouth: Vector3, out: Vector3): Arms.Arm?
	local a = Arms.new(s.w, WHO, mouth, out, s.w.eye().Position)
	if a then
		s.arm = a
		a.turn = 0 -- (his chest is behind his arm: so his palm stands upright, as a hand does that shuts on a rope)
		Arms.bare(a, { "none" })
	end
	return a
end

--[[
	He waits beside the rope, on the side where they stand (straight behind it the rope would hide his arm), or on the other if that is
	too near them. Nil: there is no wall to come out of, or he is not there.
]]
local function behindIt(s: Set): Arms.Arm?
	local w, rope = s.w, s.rope
	for _, side in { s.side, -s.side } do
		local hit = w.cast(gripOf(rope) + UP * HOLE + side * BESIDE, -rope.out * 2.4)
		if hit and (hit.at - w.eye().Position).Magnitude > 3.2 then
			s.side = side
			local a = waits(s, hit.at, Sense.level(hit.normal))
			if a then
				s.hole = Arms.breach(w, hit.at, hit.normal)
				Arms.bare(a, { a.side .. "UpperArm", a.side .. "LowerArm", a.side .. "Hand" })
			end
			return a
		end
	end
	return nil
end

-- One picture of his arm: 0 it is in the earth .. 1 its hand is at `at`. `least` 0..1: so far the hole stays open whatever he does.
local function reach(s: Set, a: Arms.Arm, k: number, at: Vector3, grip: number, least: number?)
	local way = at - a.mouth
	-- (his arm is all but straight, and what he draws to him he draws with his back)
	a.deep = math.max(1.6 - 1.7 * k, 1.75 - way.Magnitude)
	Arms.place(a)
	grasp(a, a.side, (a.mouth - a.out * 0.9):Lerp(at, k), if way.Magnitude > 0.1 then way.Unit else a.out, grip)
	if s.hole then
		Arms.widen(s.hole, 0.9 * math.clamp(k * 2.5, least or 0, 1), math.clamp(k * 4, least or 0, 1))
	end
end

-- The wall breaks at `at` and his hand has the grip. From then on `each` is asked at every picture, with the seconds since.
local function catches(s: Set, a: Arms.Arm, at: number, each: (t: number, took: Vector3) -> ())
	local w, r, calm = s.w, s.r, s.w.calm
	local quick = if calm then 0.7 else 0.12
	local took = gripOf(s.rope) + s.side * 0.4 + UP * 0.05
	r:at(at, function()
		w.say("EarthBreaks", a.mouth, 1)
		w.shades.crumbs(a.mouth + a.out * 0.5, if calm then 5 else 14, a.out)
		if not calm then
			w.say("BreathIn", a.mouth, 0.9)
			Fright.strike(w, 1.6, 2.2, 1)
		end
	end)
	r:during(at, at + 30, function(_, t)
		local k = math.clamp(t / quick, 0, 1)
		if k == 1 then
			each(t - quick, took)
			return
		end
		-- (it comes to where the rope is, and takes it along)
		local fist = middle(s):Lerp(took, k * k)
		reach(s, a, k, fist, -0.8 + 1.3 * k * k * k)
		if k > 0.6 then
			s.held = fist
		end
	end)
	r:at(at + quick, function()
		w.say("KnockDull", took, 1)
		w.say("Rope", s.rope.top, 0.7)
	end)
	r:during(at + quick, at + quick + 0.5, function(k)
		s.shiver = if calm then 0 else 0.05 - 0.036 * k
	end)
end

--[[
	He stands beside the rope and they see both: which way from it, for one who stands `far` studs from it. `angles`: degrees from the way
	to them, the best first. Not in the wall, and not in the bell that hangs before it.
]]
local function beside(s: Set, far: number, angles: { number }): Vector3
	local w, rope = s.w, s.rope
	local hangs = gripOf(rope)
	local toThem = Sense.level(w.eye().Position - hangs)
	local bell = w.find("Marks." .. rope.key .. ".Toll.Swing.Bell_Bronze")
	for _, angle in angles do
		for _, turn in { angle, -angle } do
			local way = CFrame.Angles(0, math.rad(turn), 0) * toThem
			if way:Dot(rope.out) * far > -0.5 and not w.cast(hangs, way * (far + 0.6)) then
				if not (bell and bell:IsA("BasePart")) or ((hangs + way * far - bell.Position) * FLAT).Magnitude > 1.5 then
					return way
				end
			end
		end
	end
	return toThem
end

-- He stands at `at` (on the ground under it), whole, turned to `toward`.
local function stands(s: Set, a: Arms.Arm, at: Vector3, toward: Vector3)
	Arms.bare(a, nil)
	a.s.real = nil
	s.w.shades.put(a.s, Vector3.new(at.X, s.w.ground(at) or at.Y - 3.6, at.Z), toward, "undead_shambler", 2)
end

-- He is there until second `to`, or until they come too near him. Then it is dark for `dark` seconds, the rope is loose and flies off by `v`,
-- and he is not there any more; and then `more`.
local function untilDark(s: Set, a: Arms.Arm, from: number, to: number, dark: number, back: number, v: Vector3, more: () -> ())
	local w, r = s.w, s.r
	local function goes()
		r:cut()
		every(s)
		r:at(0.01, function()
			w.dark.out(dark, back)
		end)
		r:at(0.07, function()
			Arms.away(w, a)
			if s.hole then
				Arms.shut(s.hole)
			end
			s.held, s.shiver = nil, 0
			push(s, v)
		end)
		r:at(dark + 1.7, function()
			w.hush(false)
		end)
		settles(s, dark + 1)
		more()
	end
	r:when(from, to, function()
		local at = if a.s.real then a.mouth + a.out else a.s.at.Position
		return ((w.eye().Position - at) * FLAT).Magnitude < 2.3
	end, goes, goes)
end

-- Hauled up in two pulls: there it knocks against the wood, and it is silent.
local function hauledUp(s: Set)
	local least = s.rope.high + 0.06
	haul(s, 0.05, 0.3, (s.rope.full + least) / 2, 0.7)
	haul(s, 0.45, 0.28, least, 0.8)
	s.r:at(0.75, function()
		knock(s, 0.8)
		s.w.hush(true)
	end)
end

--==========================================================================
-- THE FIRST TIME: HE COMES OUT ALONG IT
--==========================================================================
local function comesOut(s: Set)
	local w, r = s.w, s.r
	every(s)
	hauledUp(s)
	letGo(s, 1.15, s.side * -5 + s.rope.out)
	local a = behindIt(s)
	if not a then
		settles(s, 2.8)
		return
	end
	local second = if a.side == "Right" then "Left" else "Right"
	local leans = a.mouth + s.side * 0.9 + a.out * 0.1 -- there his other hand lies on the wall
	local out = false
	catches(s, a, 2.3, function(t, took)
		local eye = w.eye().Position
		local far = math.clamp(((eye - a.mouth) * FLAT).Magnitude - 3.2, 0, 1) -- (to one who stands near he does not come so far)
		local one, hand, two = Arms.smooth((t - 0.66) / 0.17), Arms.smooth((t - 0.72) / 0.16), Arms.smooth((t - 1.4) / 0.2)
		-- he draws himself together: the rope is jerked to the hole; and then he comes out of it
		local braced = Arms.smooth((t - 0.5) / 0.12) * (1 - one)
		a.come = 0.62 * one + 0.38 * two * far
		a.deep = 0.16 + 0.75 * braced - 0.46 * one - 0.4 * two * far
		a.s.tilt = 20 * Arms.smooth((t - 0.95) / 0.35) * (1 - two) + math.noise(t * 9, 3.7) * 40 * two
		a.faces = Sense.level(eye - a.mouth)
		Arms.place(a)
		if one > 0.4 and not out then
			out = true
			Arms.bare(a, UPPER)
		end
		if s.hole then
			Arms.widen(s.hole, 0.9 + 0.75 * one + 0.2 * two, 1)
		end
		local fist = took + (a.mouth - took) * 0.42 * braced - s.side * 0.4 * one + UP * (0.15 * one - 0.2 * two)
		s.held = fist
		grasp(a, a.side, fist, Sense.level(fist - Arms.shoulder(a, a.side)), 0.85)
		-- the other hand: on the wall; and then it wants them
		local shoulder = Arms.shoulder(a, second)
		local to = eye - UP * 0.5 - shoulder
		local wants = shoulder + to.Unit * math.clamp(to.Magnitude - 1.7, 0.6, 1.62)
		local at = (a.mouth - a.out * 0.5):Lerp(leans, hand):Lerp(wants, two)
		Arms.lead(a, second, at, (leans + s.side * 2 + UP * 0.8 - a.out * 0.4):Lerp(eye, two), -0.75)
	end)
	for i, t in { 3.08, 3.82 } do
		r:at(t, function()
			w.say("EarthBreaks", a.mouth, 1)
			w.say("Rope", s.rope.top, 0.6)
			w.shades.crumbs(a.mouth + a.out * 0.6, 12, a.out)
			if i == 2 then
				w.say("Cry", a.mouth + a.out, 1)
			end
			Fright.strike(w, -1.4 * i, 1.4, 0.5 * i)
		end)
	end
	r:at(3.28, function()
		w.say("BareStep", leans, 1)
	end)
	untilDark(s, a, 3.3, 4.45, 0.7, 0.35, s.side * -7 + s.rope.out * 2, function()
		r:at(0.1, function()
			w.say("BodyDown", a.mouth - a.out * 2, 0.7)
			w.shades.crumbs(a.mouth + a.out * 0.6, 14, a.out)
		end)
	end)
end

--==========================================================================
-- AS THEY COME: SOMEBODY HOLDS IT
--==========================================================================
local function somebodyHolds(s: Set)
	local w, r, rope = s.w, s.r, s.rope
	local hangs = gripOf(rope)
	local way = beside(s, 2.1, { 55, 75, 35 })
	local at = rope.top + way * 1.4 - UP * math.sqrt((rope.top.Y - hangs.Y) ^ 2 - 1.96)
	local a = waits(s, hangs - rope.out * 4, rope.out)
	local since: number? = nil -- they look at it
	local function far(): number
		return ((at - w.eye().Position) * FLAT).Magnitude
	end
	every(s)
	r:at(0.1, function()
		w.say("Rope", rope.top, 0.6)
		w.say("Creak", at, 0.7)
	end)
	r:during(0, 1.2, function(k)
		s.held = hangs:Lerp(at, Fright.ease(k))
		s.shiver = 0.014 * k
	end)
	-- (they go away again, or never come: it lets go)
	local function lets()
		r:cut()
		every(s)
		s.held, s.shiver = nil, 0
		settles(s, 0.6)
	end
	r:when(0.6, 40, function()
		return far() > LAST + 6
	end, lets, lets)
	r:when(1.2, 41, function()
		since = if far() < 14 and Fright.sees(w, at, 24) then since or w.now() else nil
		return since ~= nil and (far() < 8 or w.now() - since > 2)
	end, function()
		if not a then
			lets()
			return
		end
		r:cut()
		every(s)
		-- it is drawn down, slowly
		r:at(0.05, function()
			w.hush(true)
			s.shiver = 0
			w.say("Creak", rope.top, 0.8)
		end)
		r:during(0.05, 0.85, function(k)
			s.held = at - UP * 0.5 * Fright.ease(k)
		end)
		local toThem = Sense.level(w.eye().Position - hangs)
		local side = if way:Dot(toThem:Cross(UP)) < 0 then "Right" else "Left"
		r:at(1, function()
			w.dark.out(0.3, 1.35)
		end)
		r:at(1.06, function()
			stands(s, a, hangs + way * 2.1, w.eye().Position)
			a.s.looks, a.s.stare = true, 1
			w.say("BreathIn", at, 0.8)
		end)
		r:during(1.06, 3, function(_, t)
			local grip = s.held or at
			grasp(a, side, grip, Sense.level(grip - Arms.shoulder(a, side)), 0.85)
			a.s.tilt = -16 * SIGN[side] * Arms.smooth((t - 1) / 0.6)
		end)
		untilDark(s, a, 1.8, 2.85, 0.25, 0.1, way * -3, function()
			-- bare feet from there to them, quick, and past; and then he stands behind them
			w.say("Whoosh", at, 0.7)
			for i = 1, 4 do
				r:at(0.1 + 0.17 * i, function()
					w.say("BareStep", at:Lerp(w.feet(), i / 4.4), 0.6 + 0.1 * i)
				end)
			end
			r:at(0.95, function()
				w.say("ColdAir", w.eye().Position, 0.7)
			end)
			r:at(1.07, function()
				w.say("BareStep", "behind", 0.8)
			end)
			r:at(1.9, function()
				w.say("Breath", "behind", 0.9)
			end)
		end)
	end)
end

--==========================================================================
-- THE THIRD TIME: THE RINGER
--==========================================================================
local function ringer(s: Set)
	local w, r, rope = s.w, s.r, s.rope
	local hangs = gripOf(rope)
	local way = beside(s, 1.3, { 80, 100, 62, 40 })
	every(s)
	hauledUp(s)
	local a = waits(s, hangs - rope.out * 4, rope.out)
	if not a then
		letGo(s, 1.15, s.side * -5 + rope.out)
		settles(s, 2.8)
		return
	end
	r:at(1.1, function()
		w.dark.out(0.6, 0.12)
		w.say("Rope", rope.top, 0.7)
	end)
	r:at(1.16, function()
		-- (in profile: they see his hands on it)
		s.held = hangs + UP * 1.35
		stands(s, a, hangs + way * 1.3, hangs + Sense.level(w.eye().Position - hangs) * 0.5)
		a.s.looks, a.s.stare = false, 0
	end)
	for i = 1, 2 do
		r:at(1.05 + 0.2 * i, function()
			w.say("BareStep", hangs - UP * 3, 0.8)
		end)
	end
	-- down, up; and half down again. Then he knows of them
	r:during(1.16, 4.4, function(_, t)
		local down = Arms.smooth((t - 0.7) / 0.7) - Arms.smooth((t - 1.55) / 0.4) + 0.5 * Arms.smooth((t - 2.05) / 0.25)
		local grip = hangs + UP * (1.35 - 1.75 * down) + way * 0.2 * down
		s.held = grip
		a.s.bow = 26 * down
		a.s.stare = Arms.smooth((t - 2.35) / 0.16)
		a.s.tilt = 14 * Arms.smooth((t - 2.6) / 0.4)
		for side, sign in SIGN do
			grasp(a, side, grip + UP * 0.29 * sign, Sense.level(grip - Arms.shoulder(a, side)), 0.85)
		end
	end)
	for i, t in { 1.86, 3.2 } do
		r:at(t, function()
			w.say("Rope", rope.top, 0.5 + 0.1 * i)
			w.say("Creak", rope.top, 0.5)
		end)
	end
	r:at(3.51, function()
		w.say("Neck", hangs + way * 1.3 + UP * 1.6, 1)
		Fright.strike(w, 1.2, 1.4, 0.8)
	end)
	untilDark(s, a, 2.5, 4.2, 0.25, 0.1, way * -3, function()
		r:at(0.95, function()
			w.say("Breath", if w.random:NextNumber() < 0.5 then "left" else "right", 0.9)
		end)
	end)
end

--==========================================================================
-- THE OTHER TIMES, AND WITH LESS MOTION: IT IS PULLED BACK
--==========================================================================
-- He is in the hole, both hands on the wall beside it, his face to them; and the earth falls shut before him.
local function inTheHole(s: Set, a: Arms.Arm)
	local w, r, mouth = s.w, s.r, a.mouth
	r:cut()
	every(s)
	Arms.bare(a, UPPER)
	r:during(0, 0.75, function(_, t)
		local k = Arms.smooth(t / 0.11) - Arms.smooth((t - 0.6) / 0.12)
		a.come, a.deep = k, 1.9 - 2.4 * k
		a.faces = Sense.level(w.eye().Position - mouth)
		a.s.tilt = math.noise(t * 9, 3.7) * 40
		Arms.place(a)
		for side, sign in SIGN do
			local along = a.out:Cross(UP) * sign
			local on = mouth + along * 1.05 + UP * 0.15 + a.out * 0.1
			Arms.lead(a, side, (mouth - a.out * 0.6):Lerp(on, k), on + along * 2 + UP - a.out * 0.4, -0.75)
		end
		if s.hole then
			Arms.widen(s.hole, (0.9 + 0.7 * k) * (1 - Arms.smooth((t - 0.64) / 0.1)), 1)
		end
	end)
	r:at(0.03, function()
		w.say("Cry", mouth, 1)
		w.shades.crumbs(mouth + a.out * 0.4, 14, a.out)
		Fright.strike(w, -2.4, 2, 1)
	end)
	r:at(0.66, function()
		w.say("EarthBreaks", mouth, 1)
		w.shades.crumbs(mouth + a.out * 0.4, 14, a.out)
	end)
	r:at(0.75, function()
		Arms.away(w, a)
		if s.hole then
			Arms.shut(s.hole)
		end
	end)
	r:at(1.6, function()
		w.hush(false)
	end)
	settles(s, 0.6)
end

local function pullsBack(s: Set)
	local w, r, rope, calm = s.w, s.r, s.rope, s.w.calm
	local least = rope.high + 0.06
	every(s)
	-- out of their hands
	for i = 1, 3 do
		haul(s, 0.45 * i - 0.4, 0.32, rope.full + (least - rope.full) * i / 3, 0.5 + 0.1 * i)
	end
	r:at(1.27, function()
		w.hush(true)
		knock(s, 0.8)
	end)
	for i, t in { 1.6, 1.9 } do
		r:during(t, t + 0.18, function(k)
			s.long = least + (if calm then 0.1 else 0.32) * math.sin(k * math.pi)
		end)
		r:at(t + 0.18, function()
			knock(s, 0.6 - 0.15 * i)
		end)
	end
	letGo(s, 2.3, s.side * -5 + rope.out)
	local a = behindIt(s)
	if not a then
		settles(s, 4)
		return
	end
	-- and as it swings back
	local away = (a.mouth - gripOf(rope)) * 0.5 - UP * 0.35 -- whither he draws it
	local tugs = 0
	local last = gripOf(rope)
	catches(s, a, 3.42, function(t, took)
		if t < 1.75 then
			local far = 0
			for i, from in { 0.55, 0.9, 1.25 } do
				-- (a jerk, and a little of it is lost again)
				far += (Arms.smooth((t - from) / 0.1) - 0.3 * Arms.smooth((t - from - 0.12) / 0.16)) / 2.1
				if t > from and tugs < i then
					tugs = i
					w.say("Rope", rope.top, 0.5 + 0.1 * i)
					w.say("Creak", rope.top, 0.4)
					w.shades.crumbs(rope.top - UP * 0.2, 4)
				end
			end
			last = took + away * far * (if calm then 0.6 else 1)
			s.held = last
			reach(s, a, 1, last, 0.85)
			return
		end
		if s.held then
			-- the hand springs open
			s.held, s.shiver = nil, 0
			w.say("Crumbs", a.mouth, 1)
			if not calm then
				push(s, rope.out * 3.4 - s.side * 2)
				w.say("Whoosh", last, 0.4)
			end
		end
		local k = math.clamp(1 - (t - 1.91) / (if calm then 0.8 else 0.2), 0, 1)
		reach(s, a, k * k, last, -0.9, if calm then 0 else 1)
	end)
	if calm then
		settles(s, 6)
		return
	end
	-- and the hole stays open. Whoever looks into it
	local since: number? = nil
	r:when(5.9, 9.5, function()
		local far = (w.eye().Position - a.mouth).Magnitude
		since = if far > 2.8 and Fright.sees(w, a.mouth, 17) then since or w.now() else nil
		return since ~= nil and w.now() - since > 0.75
	end, function()
		inTheHole(s, a)
	end, function()
		r:cut()
		every(s)
		r:during(0, 0.2, function(k)
			reach(s, a, 0, last, -0.9, 1 - k)
		end)
		r:at(0.05, function()
			w.say("Crumbs", a.mouth, 1)
			w.shades.crumbs(a.mouth + a.out * 0.4, 8, a.out)
			w.hush(false)
		end)
		settles(s, 0.1)
	end)
end

--==========================================================================
-- WHEN, AND WHICH
--==========================================================================
local ENDINGS = { comesOut, pullsBack, ringer, pullsBack }

--[[
	They have pulled one just now, and it is going up again; or (the second time) they come toward one from so far that their light does
	not show it yet.
]]
function RopePulls.spot(w: Fright.World): any?
	local eye = w.eye()
	local last = w.opened()
	for _, key in KEYS do
		local rope = ropeAt(w, key)
		if not rope then
			continue
		end
		local grip = gripOf(rope)
		local far = ((grip - eye.Position) * FLAT).Magnitude
		if far < REACH then
			local since = if last and last.name == "Rope_" .. key then w.now() - last.since else math.huge
			local moved = pulled(rope.pull) or since
			if since < 2 and moved > 0.3 and moved < 1.4 and not w.hold() and Fright.sees(w, grip, 46) then
				return { key = key, rope = rope }
			end
		elseif w.seen % 4 == 1 and not w.calm and far > FIRST and far < LAST and Fright.sees(w, grip, 34) then
			return { key = key, rope = rope, comes = true }
		end
	end
	return nil
end

function RopePulls.begin(w: Fright.World, spot: any?): Reel.Reel?
	local rope: Rope? = if spot then spot.rope else nil
	local comes = if spot then spot.comes == true else w.seen % 4 == 1 and not w.calm
	if not spot then
		-- (told to begin, and not where: the nearest one that is seen)
		local best = LAST
		for _, key in KEYS do
			local one = ropeAt(w, key)
			local far = if one then (gripOf(one) - w.eye().Position).Magnitude else math.huge
			if one and far < best and Fright.sees(w, gripOf(one), 60) then
				rope, best = one, far
			end
		end
	end
	if not (rope and isThere(rope)) then
		return nil
	end
	local s = setUp(w, rope)
	if not s then
		return nil
	end
	if comes then
		somebodyHolds(s)
	else
		ENDINGS[if w.calm then 2 else w.seen % 4 + 1](s)
	end
	return s.r
end

return RopePulls
