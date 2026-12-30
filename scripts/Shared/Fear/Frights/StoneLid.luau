--!strict
--[[
	Frights.StoneLid (2026-12-30)
	THE STONE LID. Two stone tombs stand in the Catacombs, a candle burning on the lid of each. Whoever stays before one of them for three
	seconds, or comes back to it, or takes a photograph from its lid, is heard by him who lies in it. More than his arms is never seen.

	THE FIRST TIME: THE FIFTH TAP.
	    0.00     something knocks from inside. 1.0: twice more
	    2.00     stone on stone: the lid goes back by a hand's breadth, and stops
	    2.90     and on, in two pulls, to the wall. On their side a black gap is open. The candle has ridden with it
	    4.10     a breath goes in down there: the flame leans over to the gap and is drawn out. The place is silent
	    4.60     a grey hand comes up out of the black, stands there, and lies down over the edge, toward them
	    +1.50    its fingers tap on the stone, as somebody does who waits: one, two, three, four
	    +2.90    instead of the fifth it shoots out at them, as far as an arm goes, and shuts on nothing
	    +3.40    it is gone, and the lid is drawn shut with one blow. A while later one knock, down there
	  It waits until they look before it shoots. Whoever stands far off, or has asked for less motion, sees it go in again.

	THE SECOND TIME: HE LIFTS IT. The lid rises by a finger and falls. It rises again, and out of the slit eight fingers come and hook
	    over its edge. He pushes, he pushes again, it trembles, the slit is as high as a head and black. Then his arms give way.

	THE THIRD TIME: HE TAKES THE LIGHT. The lid is pushed toward them, a jerk, and another. Behind it a hand comes up, feels its way over
	    the stone to the candle, takes it, carries it back over the edge and down: the wall is lit from below, until that is over too.
	    The lid is drawn shut. No candle stands on it. Whoever comes too near to him makes him snatch it.

	THE FOURTH TIME: IN THE DARK. The light goes. Stone slides, a palm slaps down, and another. The light comes back: the tomb is open, and
	    two arms lie out over its edge. They pull. Dark; the lid falls shut. And behind them somebody walks, barefoot.

	Whoever goes away hears it shut behind him. What is out burns again, and what is gone stands there again, when they have looked away.
	With less motion nothing is thrown and nothing falls, and the fourth is as the first.

	Location: ReplicatedStorage.Shared.Fear.Frights.StoneLid
]]

local Workspace = game:GetService("Workspace")

local Fear = script.Parent.Parent
local Arms = require(Fear.Arms)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local StoneLid = {}

local UP = Vector3.yAxis
local WHO = "dead_buried"
local MARKS = { "Marks.picture_a", "Marks.picture_b" } -- on the lids of the two tombs
local RIM = 0.22 -- studs: so thick is the stone round what is hollow
local EDGE, WIDE = -1.8, 3.33 -- where the lid's far edge lies, and how wide it is
local OPEN = 1.02 -- so far the lid goes back to the wall
local PUSHED = 0.85 -- and so far toward them
local STAY, NEAR = 3, 5 -- seconds they stand so near before it (studs from its side)
local BACK = 9 -- so far they went: when they are near again they have come a second time
local GONE = 11 -- and so far off they are gone
local TWIST = math.rad(35) -- so far a forearm turns its palm
local REACH = 1.88 -- studs from his shoulder to his palm, at the most

--==========================================================================
-- THE TOMBS
--==========================================================================
-- Everything about a tomb is said in its own space (`top`): X goes to the side where they can stand, Y up from the upper side of the
-- stone, Z along it. The hollow is seen from X 0.5 to 1.3 when the lid is back; the candle stands at -0.4, 0.88, 2.2.
type Tomb = {
	path: string,
	stone: BasePart,
	lid: BasePart,
	candle: { BasePart },
	flame: BasePart?,
	light: Light?,
	top: CFrame,
	half: Vector3,
}

local CANDLE = Vector3.new(-0.4, 0.88, 2.2)

local found: { [string]: Tomb } = {}

local function tombAt(w: Fright.World, path: string): Tomb?
	local have = found[path]
	if have and have.lid.Parent and have.stone.Parent then
		return have
	end
	found[path] = nil
	local mark = w.find(path)
	if not (mark and mark:IsA("BasePart")) or (mark.Position - w.feet()).Magnitude > 14 then
		return nil
	end
	local halls = w.find("Halls")
	local stone: BasePart?, lid: BasePart?, flame: BasePart? = nil, nil, nil
	local candle: { BasePart } = {}
	for _, m in if halls then halls:GetChildren() else {} do
		if m.Name == "Tomb" or m.Name == "Candle" then
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and (p.Position - mark.Position).Magnitude < 4 then
					if p.Name == "Tomb_Stone" then
						stone = p
					elseif p.Name == "TombLid_Stone" then
						lid = p
					elseif m.Name == "Candle" then
						table.insert(candle, p)
						flame = if p.Name == "Flame" then p else flame
					end
				end
			end
		end
	end
	if not (stone and lid) then
		return nil
	end
	local half = stone.Size / 2
	local out = stone.CFrame.RightVector * (if stone.CFrame.RightVector:Dot(mark.CFrame.LookVector) < 0 then -1 else 1)
	local t: Tomb = {
		path = path,
		stone = stone,
		lid = lid,
		candle = candle,
		flame = flame,
		light = if flame then flame:FindFirstChildWhichIsA("Light") else nil,
		top = CFrame.fromMatrix(stone.Position + UP * half.Y, out, UP),
		half = half,
	}
	found[path] = t
	return t
end

-- How far they stand from its free side (studs; nil: beside it, or behind), and where along it.
local function before(t: Tomb, p: Vector3): (number?, number)
	local q = t.top:PointToObjectSpace(p)
	return if q.X > t.half.X and math.abs(q.Z) < t.half.Z + 0.8 then q.X - t.half.X else nil, q.Z
end

--==========================================================================
-- WHAT LIES ON IT, AND WHO LIES IN IT
--==========================================================================
type Set = {
	w: Fright.World,
	r: Reel.Reel,
	t: Tomb,
	arm: Arms.Arm,
	z: number, -- where along it they look
	was: { [BasePart]: CFrame }, -- as it lay
	shine: { [BasePart]: number }, -- what glows with the flame
	black: Part, -- what is under the lid: nothing
	slid: number, -- studs the lid has gone to the wall (under 0: toward them)
	skew: number, -- degrees: one end of it goes before the other
	lift: number, -- degrees its near side is up
	hop: number, -- studs the candle has jumped
	lean: number, -- degrees the flame leans to them
	taken: Vector3?, -- the candle is in his hand: so far from where it stood
	out: boolean, -- it does not burn
}

local function at(s: Set, x: number, y: number, z: number): Vector3
	return s.t.top * Vector3.new(x, y, z)
end

-- Lays the lid and what stands on it as `s` says.
local function lay(s: Set)
	local top = s.t.top
	local edge = CFrame.new(EDGE, 0, 0)
	local moved = top * CFrame.new(-s.slid, 0, 0) * CFrame.Angles(0, math.rad(s.skew), 0) * edge * CFrame.Angles(0, 0, math.rad(s.lift)) * edge:Inverse() * top:Inverse()
	s.t.lid.CFrame = moved * s.was[s.t.lid]
	for _, p in s.t.candle do
		local c = if s.taken then s.was[p] + top:VectorToWorldSpace(s.taken) else moved * s.was[p] + UP * s.hop
		if p == s.t.flame and s.lean ~= 0 then
			local foot = CFrame.new(c.Position - UP * p.Size.Y / 2)
			c = foot * CFrame.fromAxisAngle(top.LookVector, math.rad(s.lean)) * foot:Inverse() * c
		end
		p.CFrame = c
	end
end

-- The candle goes out.
local function out(s: Set, seconds: number)
	local light = s.t.light
	if light and not s.out then
		s.out = true
		s.w.dark.one(light, 0, 60, 0.8, seconds)
		for p in s.shine do
			p.Transparency = 1
		end
	end
end

local function setUp(w: Fright.World, t: Tomb, z: number): Set?
	local arm = Arms.new(w, WHO, t.top * Vector3.new(0.7, -1.2, z), t.top.RightVector, w.eye().Position)
	if not arm then
		return nil
	end
	local r = Reel.new()
	local black = Instance.new("Part")
	local s: Set = {
		w = w,
		r = r,
		t = t,
		arm = arm,
		z = z,
		was = { [t.lid] = t.lid.CFrame },
		shine = {},
		black = black,
		slid = 0,
		skew = 0,
		lift = 0,
		hop = 0,
		lean = 0,
		taken = nil,
		out = false,
	}
	for _, p in t.candle do
		s.was[p] = p.CFrame
		if p ~= t.flame and p.Material == Enum.Material.Neon then
			s.shine[p] = p.Transparency
		end
	end
	r:always(function()
		for p, was in s.was do
			p.CFrame = was
		end
		for p, was in s.shine do
			p.Transparency = was
		end
		if s.out and t.light then
			w.dark.one(t.light, 0, 0, 0.8)
		end
		w.hush(false)
		black:Destroy()
		Arms.away(w, arm)
	end)
	arm.deep, arm.bow, arm.faces = 0, 0, t.top.RightVector
	arm.s.k = 0.95 -- (Walkers.lead: no hand goes farther than twice that)
	Arms.bare(arm, {})
	black.Name = "Black"
	black.Anchored, black.CanCollide, black.CanQuery, black.CanTouch, black.CastShadow = true, false, false, false, false
	black.Material = Enum.Material.Neon -- (black Neon is black in any light: a hole)
	black.Color = Color3.new()
	black.Size = Vector3.new((t.half.X - RIM) * 2, 0.02, (t.half.Z - RIM) * 2)
	black.CFrame = t.top * CFrame.new(0, 0.012, 0)
	black.Parent = w.shades.folder()
	return s
end

-- He stands in it. (x, y, z): where the shoulder of the arm is that he uses, or (`both`) the middle between the two.
local function stand(s: Set, x: number, y: number, z: number, both: boolean?)
	local a = s.arm
	a.mouth = at(s, x, y, z)
	a.come = if both then 1 else 0
	Arms.place(a)
end

--[[
	A hand of his: its palm at (x, y, z), the fingers `rise` degrees up from level, away from him, and the palm under them (`palm` -1:
	over them), as far as an arm can do that; `grip`: -1 spread .. 1 a fist; `elbow`: which way that points.
]]
local function hand(s: Set, side: string, x: number, y: number, z: number, rise: number, grip: number, elbow: Vector3, palm: number?)
	local top, e = s.t.top, math.rad(rise)
	local to = top * Vector3.new(x, y, z)
	Arms.lead(s.arm, side, to, to + top:VectorToWorldSpace(Vector3.new(math.cos(e), math.sin(e), 0)) * 2, grip, top:VectorToWorldSpace(elbow))
	local h, from = s.arm.s.hands[side], Arms.shoulder(s.arm, side)
	h.at = from + (to - from).Unit * math.min((to - from).Magnitude, REACH)
	local wish = top:VectorToWorldSpace(Vector3.new(math.sin(e), -math.cos(e), 0) * (palm or 1))
	wish -= h.fingers * wish:Dot(h.fingers)
	local turn = math.acos(math.clamp(h.palm:Dot(wish.Unit), -1, 1))
	if turn > 0.02 then
		h.palm = CFrame.fromAxisAngle(h.palm:Cross(wish).Unit, math.min(turn, TWIST)):VectorToWorldSpace(h.palm)
	end
end

-- Where a hand is `t` seconds into its way: from one stay to the next, slow, quick, slow.
type Stay = { number } -- { second, x, y, z, rise, grip }
local function along(way: { Stay }, t: number): (number, number, number, number, number)
	local a, b = way[1], way[1]
	for _, one in way do
		b = one
		if one[1] > t then
			break
		end
		a = one
	end
	local k = if b[1] > a[1] then Arms.smooth((t - a[1]) / (b[1] - a[1])) else 1
	local function mix(i: number): number
		return a[i] + (b[i] - a[i]) * k
	end
	return mix(2), mix(3), mix(4), mix(5), mix(6)
end

local function knock(s: Set, share: number)
	s.w.say("KnockDull", at(s, 0.4, -0.4, s.z), share)
end

-- Dust out of the joint, along their side of it.
local function dust(s: Set, many: number)
	for i = -1, 1 do
		s.w.shades.crumbs(at(s, s.t.half.X + 0.05, 0.05, s.z + i * 1.1), many, s.t.top.RightVector, 0.12, 6)
	end
end

-- Stone on stone, for so many seconds.
local function grinds(s: Set, share: number, seconds: number)
	s.w.say("StoneSlide", s.t.lid, share).stop(seconds)
	s.w.rumble(0.3)
end

-- It is shut. What is out burns again, and what is gone stands there again, when they look away.
local function over(s: Set, last: number?)
	local w, r = s.w, s.r
	r:cut()
	w.hush(false)
	if last then
		r:at(last, function()
			knock(s, 0.5)
		end)
	end
	local candle = s.t.top * CANDLE
	local function burns()
		r:stop()
	end
	r:when((last or 0) + 0.6, 14, function()
		return not s.out or Fright.unseen(w, candle)
	end, burns, burns)
end

-- The hands are gone, and the lid is drawn, or falls, to where it lay: with one blow, or (less motion) in its own time.
local function shut(s: Set)
	local w, r, body = s.w, s.r, s.arm.s
	local slid, skew, lift = s.slid, s.skew, s.lift
	local long = if w.calm then 0.8 elseif lift > 0 then 0.17 else 0.24
	local from: { [string]: Vector3 } = {}
	for side, h in body.hands do
		from[side] = h.at
	end
	r:cut()
	if slid ~= 0 then
		grinds(s, 0.6, 0.15)
	end
	r:during(0, long * 0.6, function(k)
		for side, was in from do
			body.hands[side].at = was:Lerp(at(s, 0.5, -1.5, s.z), k)
		end
	end)
	r:at(long * 0.62, function()
		Arms.bare(s.arm, {})
	end)
	r:during(0, long, function(k)
		local left = if w.calm then 1 - Fright.ease(k) else 1 - k * k
		s.slid, s.skew, s.lift = slid * left, skew * left, lift * left
		lay(s)
	end)
	r:at(long, function()
		w.say("StoneShut", s.t.lid, if w.calm then 0.4 else 0.85)
		dust(s, if w.calm then 1 else 3)
		if w.calm then
			over(s)
			return
		end
		knock(s, 1.1)
		Fright.strike(w, 1.5, 0.5)
		if lift > 0 then
			out(s, 0)
			r:during(long, long + 0.24, function(k)
				s.hop = 0.6 * k * (1 - k)
				lay(s)
			end)
		end
		r:at(long + 0.26, function()
			over(s, 1.6)
		end)
	end)
end

-- Whoever goes away hears it shut behind him.
local function unlessGone(s: Set, seconds: number)
	s.r:when(0, seconds, function()
		return ((s.w.eye().Position - s.t.top.Position) * Vector3.new(1, 0, 1)).Magnitude > GONE
	end, function()
		shut(s)
	end)
end

--==========================================================================
-- THE FIRST TIME: THE FIFTH TAP
--==========================================================================
local COMES: { Stay } = { -- (its z: from where they look)
	{ 0, 0.9, -0.8, 0, 88, -0.2 },
	{ 0.45, 0.92, 0.5, 0, 92, -0.85 }, -- a hand
	{ 0.75, 0.92, 0.55, 0, 86, -0.9 },
	{ 1.2, 0.95, 1.3, 0, 94, -0.7 }, -- and all of the arm
	{ 1.5, 0.98, 1.32, 0, 86, -0.85 },
	{ 1.74, 1.9, -0.02, 0, -50, -0.1 }, -- it lies down over the edge
	{ 2.05, 1.88, -0.1, 0, -66, 0.15 },
}
local TAPS = { 2.4, 2.63, 2.86, 3.09 }

local function lunge(s: Set)
	local w, r, side = s.w, s.r, s.arm.side
	r:cut()
	w.say("Blow", at(s, 1.4, 0, s.z), 0.9)
	w.say("Whoosh", at(s, 1.8, 0.6, s.z), 1)
	Fright.strike(w, 1.6, -0.6)
	r:during(0, 0.5, function(_, t)
		local back = Arms.smooth((t - 0.32) / 0.18)
		local far = math.min(1, t / 0.12)
		local from = Vector3.new(0.95 + 0.13 * far * (1 - back), -0.55 + 0.25 * far - 0.8 * back, s.z)
		stand(s, from.X, from.Y, from.Z)
		-- (not quite at their eyes, and open: end on, a hand is a dark knot that nobody knows for one)
		local way = ((s.t.top:PointToObjectSpace(w.eye().Position) - from).Unit + UP * 0.2).Unit
		local palm = Vector3.new(1.88, -0.1, s.z):Lerp(from + way * REACH, math.sin(far * math.pi / 2)):Lerp(Vector3.new(0.95, -0.9, s.z), back)
		hand(s, side, palm.X, palm.Y, palm.Z, -66 + 146 * far, if t < 0.3 then -1 else 1, Vector3.new(0.2, -1, 0.4))
	end)
	r:at(0.5, function()
		shut(s)
	end)
end

local function fifthTap(s: Set)
	local w, r, a = s.w, s.r, s.arm
	local z, side = s.z, a.side
	unlessGone(s, 13)
	for i, one in { 0, 1, 1.26 } do
		r:at(one, function()
			knock(s, 0.6 + 0.2 * i)
			w.say("Grains", at(s, s.t.half.X, 0, z), 0.8)
		end)
	end
	-- it comes loose, it stops; and all of it
	r:at(2, function()
		grinds(s, 0.65, 0.3)
		dust(s, 3)
	end)
	r:during(2, 2.2, function(k)
		s.slid, s.skew = 0.24 * (1 - (1 - k) ^ 2), 1.6 * k
		lay(s)
	end)
	r:at(2.9, function()
		grinds(s, 0.75, 1.1)
	end)
	r:during(2.9, 3.95, function(k)
		local e = 0.55 * Arms.smooth(k / 0.45) + 0.45 * Arms.smooth((k - 0.55) / 0.45)
		s.slid, s.skew = 0.24 + (OPEN - 0.24) * e, 1.6 - 3.6 * e
		lay(s)
	end)
	r:at(4.1, function()
		w.say("BreathIn", at(s, 0.9, 0, z), 1.3)
		w.say("ColdAir", at(s, 0.9, 0, z), 0.7)
	end)
	r:during(4.1, 4.45, function(k)
		s.lean = 75 * k * k
		lay(s)
	end)
	r:at(4.36, function()
		out(s, 0.1)
		w.hush(true)
		Arms.bare(a, { side .. "UpperArm", side .. "LowerArm", side .. "Hand" })
	end)

	-- the hand
	r:during(4.6, 13, function(_, t)
		local x, y, _, rise, grip = along(COMES, t)
		local tap = 0
		for _, one in TAPS do
			tap = if t > one - 0.13 and t < one then math.sin((t - one + 0.13) / 0.13 * math.pi) else tap
		end
		local lies = Arms.smooth((t - 1.5) / 0.24)
		stand(s, 0.95, -1.05 + 0.5 * Arms.smooth(t / 1.2), z)
		hand(s, side, x, y + 0.04 * tap, z, rise + 26 * tap, grip - 0.5 * tap, Vector3.new(0, 1.6 * lies - 0.4, if side == "Right" then 1 else -1))
	end)
	r:at(6.32, function()
		w.say("BareStep", at(s, 1.4, 0, z), 0.9)
		w.shades.crumbs(at(s, 1.5, 0, z), 3, s.t.top.RightVector, 0.05, 6)
	end)
	for i, one in TAPS do
		r:at(4.6 + one, function()
			w.say("Tick", at(s, 1.5, 0, z), 1.2, 1 - 0.04 * i)
		end)
	end
	-- no fifth
	r:when(8.4, 13, function()
		return Fright.sees(w, at(s, 1.6, 0.3, z), 34)
	end, function()
		local near = before(s.t, w.feet())
		if w.calm or not near or near > 6.5 then
			shut(s)
		else
			lunge(s)
		end
	end, function()
		shut(s)
	end)
end

--==========================================================================
-- THE SECOND TIME: HE LIFTS IT
--==========================================================================
-- Both his hands under the lid's edge, wherever it is, the fingers up before it; `far` 0..1: so far each has come out of the slit.
local function hooks(s: Set, far: { [string]: number })
	local turn = math.rad(s.lift)
	local c, n = math.cos(turn), math.sin(turn)
	local x, y = EDGE + WIDE * c, WIDE * n -- (the lower edge)
	stand(s, 0.35, math.clamp(y - 1.1, -1, -0.28), s.z, true)
	for side, k in far do
		local i, sign = 1 - k, if side == "Right" then 1 else -1
		hand(s, side, x + 0.17 * c - 0.15 * n - 0.75 * i, y + 0.17 * n + 0.15 * c - 0.8 * i, s.z + 0.66 * sign, 90 + s.lift - 70 * i, 0.35 - 0.8 * i, Vector3.new(0.3, -1, 0.1 * sign), -1)
	end
end

local function lifts(s: Set)
	local w, r = s.w, s.r
	unlessGone(s, 12)
	r:at(0, function()
		knock(s, 1)
	end)
	-- by a finger; and it falls
	r:at(1.2, function()
		grinds(s, 0.4, 0.25)
	end)
	r:during(1.2, 1.62, function(_, t)
		s.lift = 2.4 * (if t < 0.3 then Arms.smooth(t / 0.3) else math.max(0, 1 - ((t - 0.3) / 0.12) ^ 2))
		lay(s)
	end)
	r:at(1.62, function()
		s.lift = 0
		lay(s)
		w.say("StoneShut", s.t.lid, 0.45)
		knock(s, 0.8)
		dust(s, 3)
	end)
	r:at(2.7, function()
		w.say("BreathIn", at(s, 1.2, 0, s.z), 1.4)
		w.hush(true)
		Arms.bare(s.arm, { "Right", "Left" })
	end)
	for _, one in { 3.1, 4.6, 5.5 } do
		r:at(one, function()
			grinds(s, 0.5, 0.5)
			dust(s, 2)
		end)
	end
	r:at(5, function()
		w.say("Breath", at(s, 1.2, 0.2, s.z), 0.9)
	end)
	r:during(3.1, 12, function(_, t)
		local up = 7 * Arms.smooth(t / 0.9) + 4 * Arms.smooth((t - 1.5) / 0.35) + 6 * Arms.smooth((t - 2.4) / 0.4)
		s.lift = up + 0.05 * math.min(t, 3) * (math.sin(t * 47) + math.sin(t * 31))
		s.lean = 6 * math.sin(t * 23)
		lay(s)
		hooks(s, { Right = Arms.smooth((t - 0.55) / 0.35), Left = Arms.smooth((t - 0.85) / 0.35) })
	end)
	-- his arms give way
	local function falls()
		shut(s)
	end
	r:when(6.5, 11, function()
		return Fright.sees(w, at(s, 1.6, 0.4, s.z), 40)
	end, falls, falls)
end

--==========================================================================
-- THE THIRD TIME: HE TAKES THE LIGHT
--==========================================================================
local FEELS: { Stay } = {
	{ 0, -1.3, -0.8, 1.9, 85, -0.3 },
	{ 0.45, -1.25, 0.5, 1.9, 88, -0.8 },
	{ 0.85, -1.2, 0.55, 1.9, 84, -0.8 },
	{ 1.05, -0.95, 0.86, 1.8, -4, 0 },
	{ 1.6, -0.95, 0.86, 1.8, -4, 0.2 },
	{ 1.82, -0.6, 0.88, 1.75, -4, -0.2 },
	{ 2.3, -0.6, 0.88, 1.75, -4, 0.1 },
	{ 2.52, -0.33, 0.94, 2.1, 4, -0.5 },
	{ 2.95, -0.33, 0.94, 2.1, 4, -0.5 },
	{ 3.12, -0.27, 0.92, 2.1, 6, 0.45 }, -- (it has it)
	{ 3.4, -0.27, 0.92, 2.1, 6, 0.45 },
	{ 3.85, -0.62, 1.3, 2.05, 20, 0.45 },
	{ 4.3, -1.3, 1, 2, 30, 0.45 },
	{ 4.8, -1.4, 0.1, 2, 50, 0.45 },
	{ 5.6, -1.4, -0.7, 2, 60, 0.45 },
}
local HAS, DOWN = 3.12, 5.6

local function takesLight(s: Set)
	local w, r, a = s.w, s.r, s.arm
	a.side = "Right" -- (toward the end where the candle stands)
	unlessGone(s, 14)
	r:at(0, function()
		w.say("Scratch", at(s, -1.4, 0, 1.6), 0.9)
	end)
	for i, one in { 1.5, 2.3 } do
		r:at(one, function()
			grinds(s, 0.75, 0.3)
			dust(s, 3)
		end)
		r:during(one, one + 0.24, function(k)
			local e = 1 - (1 - k) ^ 2
			s.slid = -(if i == 1 then 0.3 * e else 0.3 + (PUSHED - 0.3) * e)
			s.skew = 1.4 * (if i == 1 then e else 1 - 2 * e)
			lay(s)
		end)
	end
	r:during(1.5, 3.6, function(_, t)
		s.lean = -26 * math.exp(-2.2 * (t % 0.8)) * math.cos(t * 17)
		lay(s)
	end)
	r:at(3.2, function()
		w.hush(true)
		Arms.bare(a, { "Right" })
	end)
	for t, share in { [4.65] = 0.6, [5.42] = 0.6, [6.12] = 0.35 } do
		r:at(t, function()
			w.say("BareStep", at(s, -0.6, 0.6, 1.8), share)
		end)
	end
	-- (`own`: his own seconds: when they come too near he does it all at once)
	local own = 0
	r:during(3.6, 15, function(_, _, dt)
		local near = before(s.t, w.feet())
		own += dt * (if near and near < 1.7 and own < DOWN - 0.8 then 3.4 else 1)
		local x, y, z, rise, grip = along(FEELS, own)
		stand(s, -1.15, 0.02 - 0.9 * Arms.smooth((own - 4.3) / 1), 1.6)
		hand(s, "Right", x, y, z, rise, grip, Vector3.new(-1, 0.9, 0))
		if own > HAS then
			s.taken = Vector3.new(x - PUSHED + 0.27 + PUSHED * 2, y - 0.92, z - 2.1)
			s.lean = -60 * Arms.smooth((own - 3.5) / 0.5) * (1 - Arms.smooth((own - 4.6) / 0.4))
			lay(s)
		end
		if own > 5.1 and not s.out then
			w.say("Puff", at(s, -1.4, 0.2, 2), 1)
			out(s, 0.35)
		end
	end)
	r:when(3.6, 15, function()
		return own > DOWN + 0.5
	end, function()
		shut(s)
	end)
end

--==========================================================================
-- THE FOURTH TIME: IN THE DARK
--==========================================================================
local function inTheDark(s: Set)
	local w, r = s.w, s.r
	r:at(0, function()
		knock(s, 1)
		w.dark.dim(0.45, 1.2, 0.3, 0.7)
	end)
	r:at(1.2, function()
		if not w.dark.out(1.1, 0.16) then
			over(s)
			return
		end
		w.hush(true)
		grinds(s, 0.85, 0.5)
		s.slid, s.skew = OPEN, -2
		lay(s)
		Arms.bare(s.arm, { "Right", "Left" })
	end)
	r:at(1.8, function()
		w.say("BareStep", at(s, 1.5, 0, s.z - 0.6), 1)
	end)
	r:at(2, function()
		w.say("BareStep", at(s, 1.5, 0, s.z + 0.6), 1.1)
		w.say("Breath", at(s, 1, 0.2, s.z), 1)
	end)
	r:during(1.25, 4.05, function(_, t)
		local pull = Arms.smooth((t - 1.9) / 0.7)
		stand(s, 0.6 + 0.2 * pull, -0.95 + 0.5 * pull, s.z, true)
		for side, sign in { Right = 1, Left = -1 } do
			local shake = 0.02 * pull * math.sin(t * 43 + sign)
			hand(s, side, 1.34, 0.16 + shake, s.z + 0.62 * sign, -26, 0.15 + 0.4 * Arms.smooth((t - 1.5) / 0.15), Vector3.new(-0.8, -0.4 + 1.6 * pull, 0.75 * sign))
		end
	end)
	r:at(2.75, function()
		w.say("ScratchOne", at(s, 1.5, 0, s.z), 1.4)
	end)
	r:at(3.1, function()
		w.say("BreathIn", at(s, 1, 0.2, s.z), 1.4)
		grinds(s, 0.35, 0.6)
	end)
	r:at(4, function()
		w.dark.out(0.95, 0.3)
		out(s, 0)
	end)
	r:at(4.1, function()
		Arms.bare(s.arm, {})
		s.slid, s.skew = 0, 0
		lay(s)
		w.say("StoneShut", s.t.lid, 0.85)
		dust(s, 6)
		Fright.strike(w, 1.4, 0.4)
	end)
	-- and he is out
	for i, one in { 4.75, 5.15, 5.6 } do
		r:at(one, function()
			w.say("BareStep", "behind", 0.6 + 0.12 * i)
		end)
	end
	r:at(6.3, function()
		w.say("Breath", "behind", 0.9)
	end)
	r:at(7.2, function()
		over(s)
	end)
end

--==========================================================================
-- WHEN
--==========================================================================
local ENDINGS = { fifthTap, lifts, takesLight, inTheDark }

local stood = { path = "", visit = 0, since = 0, times = 0, left = true, picture = false }

-- A photograph lies on it (now and then one is dealt there): nothing stirs before it is taken.
local function pictureOn(t: Tomb): boolean
	for place = 1, 2 do
		local model = Workspace:FindFirstChild("TLK_AlbumPicture" .. place)
		if model and model:IsA("Model") and (model:GetPivot().Position - t.top.Position).Magnitude < 3 then
			return true
		end
	end
	return false
end

function StoneLid.spot(w: Fright.World): any?
	for _, path in MARKS do
		local t = tombAt(w, path)
		if not t or (w.feet() - t.top.Position).Magnitude > 14 then
			continue
		end
		if stood.path ~= path or stood.visit ~= w.visit then
			stood = { path = path, visit = w.visit, since = 0, times = 0, left = true, picture = false }
		end
		local now = w.now()
		local near = before(t, w.feet())
		if not near or near > NEAR or not Fright.sees(w, t.top * Vector3.new(t.half.X + 0.1, 0.3, 0), 48) then
			stood.since = now
			stood.left = stood.left or (w.feet() - t.top.Position).Magnitude > BACK
			return nil
		end
		if stood.left then
			stood.left, stood.since = false, now
			stood.times += 1
		end
		if pictureOn(t) then
			stood.picture = true
			return nil
		end
		return if now - stood.since >= (if stood.picture or stood.times > 1 then 0.8 else STAY) then { key = path, tomb = t } else nil
	end
	return nil
end

function StoneLid.begin(w: Fright.World, spot: any?): Reel.Reel?
	local t: Tomb? = if spot then spot.tomb else tombAt(w, MARKS[1]) or tombAt(w, MARKS[2])
	if not (t and t.lid.Parent) then
		return nil
	end
	local near, z = before(t, w.feet())
	if not near then
		return nil
	end
	-- (where along it they look: there it happens)
	local look = t.top:VectorToObjectSpace(w.eye().LookVector)
	if look.X < -0.25 then
		z -= look.Z / look.X * (near + 0.4)
	end
	local s = setUp(w, t, math.clamp(z, -1.9, 1.9))
	if not s then
		return nil
	end
	local which = w.seen % 4 + 1
	ENDINGS[if w.calm and which == 4 then 1 else which](s)
	return s.r
end

return StoneLid
