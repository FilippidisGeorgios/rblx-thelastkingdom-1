--!strict
--[[
	Frights.Scarecrow (2026-12-30)
	THE SCARECROW KNOWS. In the old orchard, beside the watch-fire, stands the scarecrow of the garden (area 3): a sack that is sewn shut,
	under a hat, and its head hangs. Nobody ever sees it stir, but at the fire. (A thread: it lasts as long as the visit.)

	THE FIRST VISIT it only looks.
	    they see it         a sack, sewn up, its head hangs
	    they look away      and back: its head is up, there are two holes in the sack, and they look at them. So each time; the nearer they
	                        are, the more it lays its head aside. (With friends about it looks at one of them, on every screen)
	    HE is about         it does not look at them any more. Whoever looks where it looks has him
	    their hand is at    after 1.2 seconds its head comes up and round before their eyes, a rope creaks: it looks past them, at what
	    the orchard's fire  stands behind them. (At the first fire of the wood that is he: Trial/Huntsman)
	    it burns            a second later its head falls off, knocks on the ground and rolls to them. It was only a scarecrow
	    they come again     pole and coat are gone. The head lies there still, and looks at them

	THE SECOND VISIT it has no pole. It stands on two bare feet, and is a head smaller; and whenever they have looked away, all of it has turned
	to them.
	    they go up to it    it lifts its head; the sack falls off, and rolls before them; and there is another head, that looks at them
	                        too. Then it comes, coat and all. Black. There stands a scarecrow on its pole, and its head hangs. (Whoever
	                        walks right up to it has it at once)
	    they turn and go    bare feet run after them. Nobody; but the sack stands close behind them, and looks
	    they stay away      it burns, the sack falls; and as soon as they look elsewhere: steps, and the coat is gone

	THE THIRD VISIT there is only a hat on its pole. The head lies in the iron basket of the fire, on the wood that they have come to light; and
	when their hand is at it, it turns round. It burns with the wood: fire stands in its two holes, and they look at them until it falls in.

	With "less motion" its head turns slowly, and what is in the coat does not leap: the light sinks over it.

	Location: ReplicatedStorage.Shared.Fear.Frights.Scarecrow
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Scarecrow = {}

local UP, LEVEL = Vector3.yAxis, Vector3.new(1, 0, 1)
local PARK = CFrame.new(0, -320, 0)
local WARM = Color3.fromRGB(255, 176, 104)
local HOLE, EMBER, CHAR = Color3.fromRGB(8, 6, 5), Color3.fromRGB(255, 132, 34), Color3.fromRGB(20, 16, 13)
-- years in the rain have taken the brown out of it. (In the colours of the garden's one the light of a lantern made a terracotta toy of it)
local FADED: { [string]: Color3 } = {
	Wood = Color3.fromRGB(84, 80, 76),
	Coat = Color3.fromRGB(54, 54, 54),
	Hat = Color3.fromRGB(72, 70, 66),
	Head = Color3.fromRGB(122, 118, 110),
	Straw = Color3.fromRGB(104, 98, 84),
	Rope = Color3.fromRGB(80, 76, 70),
}

-- where (studs from the mark of the orchard's fire)
local FIRE, PROMPT = "Marks.Fire_orchard", "FirePrompt_orchard"
local STANDS = Vector3.new(-12, 0, 4) -- (beside the basket for whoever comes from the bend, not behind it)
local BASKET = Vector3.new(0, 0.75, 0)

-- how far
local FOG = 44 -- nobody sees farther
local KNOWS = 55 -- he is so near it: it looks at him
local NEAR, AT = 10, 4.6 -- they have gone up to it; and right up to it
local GONE = 58 -- they are so far away: what is left of it goes

-- seconds
local AWAY = 0.35 -- out of their sight so long, and it is otherwise
local HAND = 1.2 -- their hand is at the fire so long
local TIPS, FALLS, ROLLS = 0.3, 0.42, 1.5 -- its head comes off
local LOOSE = TIPS + FALLS + ROLLS

-- the scarecrow
local HANGS, NODS = math.rad(-40), math.rad(-14) -- its head, when it is only a scarecrow; and with somebody in it
local BALL = 0.68 -- half the thickness of the sack
local LIGHT = CFrame.new(0, 4.6, -4) -- its own small light, or nobody would find it in this fog
local HOLES = { CFrame.new(-0.27, 0.1, -0.56), CFrame.new(0.27, 0.05, -0.56) }
local REST, HEAD, CLOTH = { "Wood", "Coat", "Straw", "Rope" }, { "Head", "Hat", "Thread" }, { "Coat", "Straw", "Rope" }

-- and who is in it
local BODY = "dead_buried" -- bare feet
local LOW = 1.17 -- on them it stands so much lower
local STRAIGHT = -20 -- (it was buried stooping: so far must its back be bent to stand like a pole)
local FULL = Vector3.new(1.14, 1, 1.35) -- it fills the coat
local SKULL = Vector3.new(0.1, 2.76, -0.32) -- from its hips to the middle of its head, when it looks at them
local SIDES: { [string]: number } = { Left = -1, Right = 1 }

type Figure = {
	copy: PVInstance,
	parts: { [string]: BasePart },
	sizes: { [string]: Vector3 },
	rel: { [string]: CFrame }, -- each piece from its foot; those of the head from the middle of the head (both look along -Z)
	neck: Vector3, -- from its foot
	up: number, -- from there to the middle of its head
	holes: { BasePart },
}
type Scene = {
	w: Fright.World,
	r: Reel.Reel,
	f: Figure,
	fire: BasePart,
	base: CFrame, -- its foot, and whither it looks
	low: number,
	story: number,
	yaw: number, -- how its head is turned on its neck (radians): round, up, to one side
	nod: number,
	laid: number,
	told: boolean, -- it has looked past them
	off: CFrame?, -- its head is off, and lies there
	hat: CFrame?, -- and its hat there
	glow: any,
	body: any, -- who stands in the coat
	busy: boolean, -- a loud moment has it
	loud: Reel.Reel?, -- that one
	goes: ((c: Scene) -> ())?, -- what comes after that
}

--==========================================================================
-- THE THING ITSELF
--==========================================================================
local function level(v: Vector3): Vector3
	local flat = v * LEVEL
	return if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
end

-- One like that of the garden; and two holes, that one does not have.
local function make(w: Fright.World): Figure?
	local thing = w.thing("Scarecrow")
	local copy = if thing then w.shades.copy(thing) else nil
	if not copy then
		return nil
	end
	local f: Figure = { copy = copy, parts = {}, sizes = {}, rel = {}, neck = Vector3.zero, up = 0, holes = {} }
	for _, p in copy:GetChildren() do
		local name = string.match(p.Name, "^Scarecrow_(%a+)$")
		if name and p:IsA("BasePart") then
			f.parts[name], f.sizes[name] = p, p.Size
			p.Color = FADED[name] or p.Color
		end
	end
	for _, list in { REST, HEAD } do
		for _, name in list do
			if not f.parts[name] then
				w.shades.drop(copy)
				return nil
			end
		end
	end
	-- its front is where the seam is
	local wood, head = f.parts.Wood, f.parts.Head
	local front = level(head.CFrame.LookVector)
	if front:Dot(f.parts.Thread.Position - head.Position) < 0 then
		front = -front
	end
	local under = wood.Position - UP * (wood.Size.Y / 2 - 0.8) -- (its pole stands so deep in the ground)
	local foot, middle = CFrame.lookAt(under, under + front), CFrame.lookAt(head.Position, head.Position + front)
	f.up = head.Size.Y * 0.42
	f.neck = foot:PointToObjectSpace(head.Position) - UP * f.up
	for _, name in REST do
		f.rel[name] = foot:ToObjectSpace(f.parts[name].CFrame)
	end
	for _, name in HEAD do
		f.rel[name] = middle:ToObjectSpace(f.parts[name].CFrame)
	end
	for i in HOLES do
		local hole = Instance.new("Part")
		hole.Name = "Hole"
		hole.Anchored, hole.CanCollide, hole.CanQuery, hole.CanTouch, hole.CastShadow = true, false, false, false, false
		hole.Size = if i == 1 then Vector3.new(0.3, 0.36, 0.2) else Vector3.new(0.26, 0.42, 0.2)
		hole.Color, hole.Material, hole.Transparency = HOLE, Enum.Material.Fabric, 1
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = hole
		hole.Parent = copy
		table.insert(f.holes, hole)
	end
	return f
end

-- Its head: the middle of it at `at`, its face along -Z. (`hat`: the hat has gone its own way.)
local function headAt(f: Figure, at: CFrame, hat: CFrame?)
	for _, name in HEAD do
		f.parts[name].CFrame = (if name == "Hat" and hat then hat else at) * f.rel[name]
	end
	for i, hole in f.holes do
		hole.CFrame = at * HOLES[i]
	end
end

local function restAt(f: Figure, at: CFrame)
	for _, name in REST do
		f.parts[name].CFrame = at * f.rel[name]
	end
end

local function holes(c: Scene, open: boolean)
	for _, hole in c.f.holes do
		hole.Transparency = if open then 0 else 1
	end
end

local function neckOf(c: Scene): Vector3
	return c.f.neck - UP * c.low + (if c.low > 0 then Vector3.new(0, 0, -0.12) else Vector3.zero)
end
local function onNeck(c: Scene): CFrame
	return c.base * CFrame.new(neckOf(c)) * CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(c.nod, 0, c.laid) * CFrame.new(0, c.f.up, 0)
end

-- How a head must turn to look at `at`: round, and up.
local function aim(from: CFrame, at: Vector3): (number, number)
	local to = from:PointToObjectSpace(at)
	return math.atan2(-to.X, -to.Z), math.atan2(to.Y, (to * LEVEL).Magnitude)
end
-- `k` of the way from one turn to another, the short way round
local function between(a: number, b: number, k: number): number
	return a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * k
end

local function far(c: Scene): number
	return ((c.base.Position - c.w.eye().Position) * LEVEL).Magnitude
end

-- Do they see what is at `at`, or so many studs to either side of it? (A trunk before the middle of it does not hide it.)
local function sees(c: Scene, at: Vector3, wide: number): boolean
	local w, to = c.w, at - c.w.eye().Position
	if to.Magnitude > FOG then
		return false
	end
	local side = UP:Cross(level(to)) * wide * 0.9
	return Fright.sees(w, at, 58) or Fright.sees(w, at + side, 58) or Fright.sees(w, at - side, 58)
end

local function nobody(c: Scene)
	if c.body then
		c.w.shades.away(c.body)
		c.body = nil
	end
end

-- Somebody is in it, or (nil) nobody: then it has its pole.
local function wears(c: Scene, s: any)
	local f = c.f
	nobody(c)
	c.body, c.low = s, if s then LOW else 0
	f.parts.Wood.Transparency = if s then 1 else 0
	for _, name in CLOTH do
		f.parts[name].Size = f.sizes[name] * (if s then FULL else Vector3.one)
	end
	restAt(f, c.base * CFrame.new(0, -c.low, 0))
end

-- It is only a scarecrow: on its pole, and its head hangs.
local function onlyThat(c: Scene)
	c.story, c.off, c.hat, c.yaw, c.nod, c.laid = 0, nil, nil, 0, HANGS, 0
	wears(c, nil)
	holes(c, false)
	headAt(c.f, onNeck(c))
end

local function lit(c: Scene)
	c.glow = c.glow or c.w.shades.glow((c.base * LIGHT).Position, WARM, 10, 1.5, not c.w.calm)
end
local function dull(c: Scene, seconds: number)
	if c.glow then
		c.glow.off(seconds)
		c.glow = nil
	end
end

--==========================================================================
-- WHOM IT LOOKS AT
--==========================================================================
local function him(c: Scene): Vector3?
	local at = c.w.hunter()
	return if at and (at - c.base.Position).Magnitude < KNOWS then at + UP * 3 else nil
end

local function whom(c: Scene): Vector3
	local at = him(c)
	if at then
		return at
	end
	local near, friend = math.huge, c.w.eye().Position
	for _, one in c.w.others() do
		local d = (one - c.base.Position).Magnitude
		if d < near then
			near, friend = d, one + UP * 4.6
		end
	end
	return friend
end

local function neckFrame(c: Scene): CFrame
	return c.base * CFrame.new(neckOf(c) + UP * c.f.up)
end

-- It stands like that: coat, light, and the one who is in it, with its hands before it.
local function turnTo(c: Scene, base: CFrame)
	c.base = base
	restAt(c.f, base * CFrame.new(0, -c.low, 0))
	if c.glow then
		c.glow.point.WorldPosition = (base * LIGHT).Position
	end
	local s = c.body
	s.at = base + UP * s.sole
	for name, side in SIDES do
		s.hands[name] = { at = (s.at * CFrame.new(side * 0.2, -0.25, -0.12)).Position, fingers = -UP, palm = s.at.RightVector * -side, weight = 1 }
	end
end

--==========================================================================
-- ITS HEAD COMES OFF
--==========================================================================
local function layAt(c: Scene, at: Vector3)
	c.off = CFrame.lookAt(at, c.w.eye().Position) * CFrame.Angles(0, 0, math.rad(26))
	headAt(c.f, c.off :: CFrame, c.hat)
end

-- It tips forward, falls, and rolls to them. What is answered shows it, `t` seconds after; and what comes to lie where is written down.
local function loose(c: Scene): (t: number) -> ()
	local w, f, foot, eye = c.w, c.f, c.base.Position, c.w.eye().Position
	local dir = level(eye - foot)
	local axis = UP:Cross(dir)
	local from, neck = onNeck(c), (c.base * CFrame.new(neckOf(c))).Position
	local function tipped(k: number): CFrame
		return CFrame.new(neck + dir * 0.5 * k) * CFrame.fromAxisAngle(axis, math.rad(80) * k) * CFrame.new(-neck) * from
	end
	local function floor(at: Vector3, over: number): Vector3
		return Vector3.new(at.X, (w.ground(at + UP * 2) or foot.Y) + over, at.Z)
	end
	local on = math.clamp(far(c) - 5, 0.4, 5)
	local top, hits, rest = tipped(1), floor(foot + dir * 1.6, BALL), floor(foot + dir * (1.6 + on), BALL)
	local lies = CFrame.lookAt(rest, eye) * CFrame.Angles(0, 0, math.rad(26))
	local hat = c.base - foot + floor(foot + dir * 1.1 + axis * 1.7, 0.2) - UP * f.rel.Hat.Position.Y
	c.off, c.hat = lies, hat
	holes(c, true)
	local knocks = 0
	return function(t: number)
		if t < TIPS then
			headAt(f, tipped((t / TIPS) ^ 2))
			return
		end
		local k, u = math.min(1, (t - TIPS) / FALLS), math.clamp((t - TIPS - FALLS) / ROLLS, 0, 1)
		-- (it rolls on so far, and has turned so much, that its face is to them when it lies)
		local left = (1 - u) ^ 2
		local turned = CFrame.fromAxisAngle(axis, -on * left / BALL) * lies.Rotation
		local at: CFrame
		if k < 1 then
			local p = top.Position:Lerp(hits, k)
			at = CFrame.new(p.X, top.Position.Y + (hits.Y - top.Position.Y) * k * k, p.Z) * top.Rotation:Lerp(turned, k)
		else
			at = CFrame.new(rest:Lerp(hits, left) + UP * 0.4 * math.max(0, math.sin(u * 4 * math.pi)) * math.max(0, 1 - u * 4)) * turned
		end
		headAt(f, at, top:Lerp(hat, math.min(1, k * k * 1.2)))
		if (k >= 1 and knocks == 0) or (u > 0.25 and knocks == 1) then
			knocks += 1
			w.say("KnockDull", at.Position, if knocks == 1 then 1 else 0.45)
			w.say("Leaves", at.Position, 0.6)
		end
	end
end

--==========================================================================
-- THE QUIET WORK
--==========================================================================
local stands: (c: Scene) -> ()

-- Only its head is left, on the ground (`rest`: the coat is still there). It looks at them whenever they look back.
local function lies(c: Scene, rest: boolean)
	local r, w = c.r, c.w
	r:cut()
	local out, coat = 0, 0
	r:during(0, math.huge, function(_, _, dt)
		if c.glow and c.fire:GetAttribute("Burns") then
			dull(c, 2)
		end
		if rest then
			coat = if sees(c, c.base.Position + UP * 4.5, 3.2) then 0 else coat + dt
			if coat > 0.5 and (c.body or far(c) > GONE) then
				rest = false
				restAt(c.f, PARK)
				headAt(c.f, c.off or PARK, if c.off then c.hat else nil)
				if c.body then
					-- (whoever stood in it goes, through the gap in the orchard's wall)
					nobody(c)
					for i = 1, 5 do
						r:at(r.t + 0.02 + 0.28 * i, function()
							w.say("BareStep", c.base.Position + Vector3.new(1, 0, 2.6) * i, 1.2 - 0.15 * i)
						end)
					end
				end
			end
		end
		local off = c.off
		if off then
			out = if sees(c, off.Position, 0.8) then 0 else out + dt
			if out > AWAY then
				out = 0
				layAt(c, off.Position)
			end
		end
	end)
end
local function lie(c: Scene)
	lies(c, false)
end
local function lieBefore(c: Scene)
	lies(c, true)
end

-- The fire has burned for a second.
local function falls(c: Scene)
	local r = c.r
	r:cut()
	if c.body then
		c.body.stare = 1
	end
	local show = loose(c)
	r:at(0, function()
		c.w.say("Rope", onNeck(c).Position, 0.6, 1.1)
	end)
	r:during(0, LOOSE, function(_, t)
		show(t)
	end)
	r:at(LOOSE, function()
		lieBefore(c)
	end)
end

-- Their hand is at the fire: before their eyes it looks past them, at what is behind them.
local function past(c: Scene)
	local w, r = c.w, c.r
	c.told = true
	r:cut()
	local yaw, nod, laid = c.yaw, c.nod, c.laid
	r:at(0, function()
		w.say("Rope", onNeck(c).Position, 0.5, 0.9)
		holes(c, true) -- (its head hangs so low that the hat hides it; or they are there already)
	end)
	local long = if w.calm then 1.4 else 0.6
	r:during(0, long, function(p)
		local eye = w.eye().Position
		local k, y, n = Fright.ease(p), aim(neckFrame(c), him(c) or eye + level(eye - c.base.Position) * 9 + UP * 2.5)
		c.yaw, c.nod, c.laid = between(yaw, y, k), nod + (n - nod) * k, laid * (1 - k)
		headAt(c.f, onNeck(c))
	end)
	r:at(long, function()
		stands(c)
	end)
end

--==========================================================================
-- THE THIRD VISIT: in the basket
--==========================================================================
local function inBasket(c: Scene, at: Vector3, yaw: number, nod: number)
	c.yaw, c.off = yaw, CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(nod, 0, 0)
	headAt(c.f, c.off :: CFrame, c.hat)
end

-- Where its face is between two of the ten bars, for them.
local function atBars(c: Scene): Vector3
	local middle, eye = c.fire.Position + BASKET, c.w.eye().Position
	local a = (math.floor(math.atan2(eye.Z - middle.Z, eye.X - middle.X) / math.rad(36)) + 0.5) * math.rad(36)
	local gap = middle + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.75
	return gap + level(gap - eye) * 0.9
end

-- Their hand is at the wood it lies on: it turns round to them.
local function turnsRound(c: Scene)
	local w, r = c.w, c.r
	c.told = true
	r:cut()
	local yaw, from, at = c.yaw, (c.off :: CFrame).Position, atBars(c)
	r:at(0, function()
		w.say("Rope", at, 0.6, 1)
	end)
	local long = if w.calm then 1.4 else 0.55
	r:at(long * 0.6, function()
		w.say("BreathIn", at, 1.5)
		w.rumble(0.35)
		dull(c, 0.6)
		c.glow = w.shades.glow(at + level(w.eye().Position - at) * 2.6 - UP * 1.2, WARM, 6, 1, not w.calm)
	end)
	r:during(0, long, function(p)
		local k, y, n = Fright.ease(p), aim(CFrame.new(at), w.eye().Position)
		inBasket(c, from:Lerp(at, k), between(yaw, y, k), HANGS * 0.6 * (1 - k) + n * k)
	end)
	r:at(long, function()
		stands(c)
	end)
end

-- The wood has caught, and it with it. It looks at them as long as it can.
local function burnsUp(c: Scene)
	local w, r, f = c.w, c.r, c.f
	r:cut()
	local at, sack = (c.off :: CFrame).Position, f.parts.Head.Color
	r:during(0, 4.4, function(_, t)
		local k = Fright.ease(math.clamp((t - 0.4) / 1.4, 0, 1))
		for _, hole in f.holes do
			hole.Color, hole.Material = HOLE:Lerp(EMBER, k), if k > 0.02 then Enum.Material.Neon else Enum.Material.Fabric
		end
		f.parts.Head.Color = sack:Lerp(CHAR, math.clamp((t - 0.8) / 2.4, 0, 1))
		inBasket(c, at:Lerp(c.fire.Position - UP * 0.35, math.clamp((t - 2.8) / 1.6, 0, 1) ^ 2), aim(CFrame.new(at), w.eye().Position))
	end)
	r:at(4.4, function()
		headAt(f, PARK, c.hat)
		c.off = nil
		w.shades.crumbs(c.fire.Position, 5)
		lieBefore(c)
	end)
end

--==========================================================================
-- THE SECOND VISIT: they have gone up to it
--==========================================================================
local function comes(c: Scene): Reel.Reel
	local w, f, s, base = c.w, c.f, c.body, c.base
	local r = Reel.new()
	local yaw, nod, stood, coat = c.yaw, c.nod, s.at :: CFrame, base * CFrame.new(0, -c.low, 0)

	r:always(function()
		c.busy = false
		w.hush(false)
		if c.body then
			-- (broken off: it stands there as before, with its sack or without it, until they look elsewhere)
			s.real, s.open, s.bow, s.tilt, s.stare = nil, nil, STRAIGHT, 0, if c.off then 1 else 0
			turnTo(c, base)
			headAt(f, c.off or onNeck(c), c.hat)
		end
		c.goes = c.goes or (if c.off then lieBefore else stands)
	end)

	-- `l`: 0 it stands there .. 1 it is before their eyes, coat and all
	local function show(l: number)
		local look, head = w.eye(), stood * SKULL
		local eye = look.Position
		local to = -((head - eye).Unit * 0.4 + look.LookVector * 0.6).Unit -- (to the middle of their picture, more or less)
		local way = level(stood.LookVector:Lerp(to, l))
		local turn = CFrame.lookAt(Vector3.zero, way) * CFrame.Angles(math.rad(-24) * l, 0, 0)
		local real = CFrame.new(head:Lerp(eye - to * 1.85, l) - turn * SKULL) * turn
		s.real = real
		restAt(f, real * stood:Inverse() * coat)
		for name, side in SIDES do
			s.hands[name] = {
				at = (real * CFrame.new(side * 0.2, -0.25, -0.12)).Position:Lerp(eye - UP * 0.55 - to * 1.5 + way:Cross(UP) * side * 0.8, l),
				fingers = (UP * (2 * l - 1) + to * 0.6).Unit,
				palm = way,
				weight = 1,
			}
		end
		s.open = { Left = -l, Right = -l }
		if c.glow then
			-- (and its face is lit from below)
			c.glow.point.WorldPosition = (stood * LIGHT):Lerp(CFrame.new(eye - to * 0.9 - UP * 1.6), l).Position
		end
	end

	-- the light goes; and there stands a scarecrow on its pole, and its head hangs
	local over = false
	local function black(at: number)
		r:at(at, function()
			over = true
			w.dark.dim(0, 0.45, 1.1, if w.calm then 0.7 else 0.04)
			dull(c, if w.calm then 0.6 else 0.02)
		end)
		r:at(at + (if w.calm then 0.72 else 0.07), function()
			c.goes = stands
			onlyThat(c)
		end)
		r:at(at + (if w.calm then 1.3 else 0.6), function()
			lit(c)
		end)
		r:at(at + 2.8, function() end) -- (so long the wood is silent)
	end

	-- they have turned from it: it comes after them
	local function after()
		r:cut()
		nobody(c)
		restAt(f, PARK)
		headAt(f, c.off or PARK, c.hat)
		c.goes = lie
		for i = 1, 6 do
			r:at(0.1 + 0.15 * i, function()
				w.say("BareStep", base.Position:Lerp(w.feet() - level(w.eye().LookVector) * 3, i / 6), 0.6 + 0.1 * i)
			end)
		end
		r:at(1.15, function()
			-- (whoever it was has carried the head after them, and sets it down)
			local at, off = w.feet() - level(w.eye().LookVector) * 5, c.off
			local y = w.ground(at + UP * 2)
			at = Vector3.new(at.X, (y or 0) + BALL, at.Z)
			if y and off and not sees(c, at, 1) and not sees(c, off.Position, 1) then
				layAt(c, at)
			end
			w.say("KnockDull", at, 0.8)
		end)
		r:at(1.6, function()
			w.say("Breath", "behind", 1.3)
		end)
		r:at(3, function() end)
	end

	-- it is before their eyes
	local function leaps(at: number)
		r:at(at, function()
			w.say("Cry", stood * SKULL, 0.9)
		end)
		r:at(at + 0.08, function()
			Fright.strike(w, 2.4, 2.6, 1)
		end)
		r:during(at, at + 0.26, function(_, t)
			if c.body then
				show(math.min(1, t / 0.14))
			end
		end)
		black(at + 0.26)
	end

	-- `fn` from one second to another, as long as they look. (Whoever walks right up to it has it at once; the sack is off.)
	local away = 0
	local function look(from: number, to: number, fn: (t: number) -> ())
		r:during(from, to, function(_, t, dt)
			fn(t)
			away = if over or sees(c, base.Position + UP * 4, 1.5) then 0 else away + dt
			if over then
				return
			elseif away > 0.3 and c.off then
				after()
			elseif far(c) < AT then
				r:cut()
				if w.calm then
					black(0)
				else
					holes(c, true)
					layAt(c, base.Position + UP * BALL + base.RightVector * 1.6)
					s.stare = 1
					leaps(0.06)
				end
			end
		end)
	end

	r:at(0, function()
		w.hush(true)
		w.say("Rope", onNeck(c).Position, 0.6, 1)
		holes(c, true)
	end)
	look(0, 0.4, function(t)
		local k, y, n = Fright.ease(t / 0.4), aim(neckFrame(c), w.eye().Position)
		c.yaw, c.nod, c.laid = between(yaw, y, k), nod + (n - nod) * k, math.rad(14) * k
		headAt(f, onNeck(c))
	end)
	local falling: ((t: number) -> ())? = nil
	look(0.95, 0.95 + LOOSE, function(t)
		falling = falling or loose(c);
		(falling :: any)(t)
		s.stare, s.tilt = 1, 12
	end)
	r:at(2.2, function()
		w.say("BreathIn", stood * SKULL, 1.6)
	end)
	-- (it bends to them)
	look(1.7, 2.95, function(t)
		s.bow, s.tilt = STRAIGHT * (1 - Fright.ease(t / 1.25)), 12 + 8 * t
	end)
	if w.calm then
		look(2.95, 3.3, function() end)
		black(3.25)
	else
		leaps(2.95)
	end
	return r
end

--==========================================================================
-- IT STANDS THERE
--==========================================================================
function stands(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	local basket = c.story == 2
	local seen, met, out, near, hand, burns, wait, idle, creak, creaks = 0, 0, 0, 0, 0, 0, 0, 0, 8, 0
	local looked = false
	r:during(0, math.huge, function(_, _, dt)
		if c.busy then
			return
		end
		local goes = c.goes
		if goes then
			c.goes = nil
			goes(c)
			return
		end
		-- the fire
		if c.fire:GetAttribute("Burns") or (basket and c.fire:GetAttribute("Catches")) then
			burns += dt
			if basket then
				burnsUp(c)
				return
			elseif burns > 1 then
				falls(c)
				return
			end
		end
		local holds = w.hold()
		hand = if holds and holds.name == PROMPT then hand + dt else 0
		if hand > HAND and not c.told then
			if basket then
				turnsRound(c)
			else
				past(c)
			end
			return
		end

		local d = far(c)
		if d > FOG + 12 then
			if c.body then
				wears(c, nil) -- (others need them)
				headAt(c.f, onNeck(c))
			end
			return
		end
		creak += dt
		wait -= dt
		local at = (if basket then c.off :: CFrame else onNeck(c)).Position
		if sees(c, at, 0.8) then
			seen += dt
			met += if looked then dt else 0
			out = 0
			-- they have gone up to it, and see what stands under the coat
			near = if c.body and d < NEAR and not w.page() and not holds and Fright.sees(w, c.base.Position + UP * 3.4, 40) then near + dt else 0
			if near > (if d < 7 then 0 else 0.4) and wait <= 0 then
				wait = 1
				local loud = comes(c)
				if w.loud("scarecrow", loud) then
					c.busy, c.loud = true, loud
					return
				end
			end
			if c.body and d < 4 and w.dark.dim(0, 0.2, 0.9, if w.calm then 0.7 else 0.05) then
				-- (not now: the light fails them for a breath, and it is only a scarecrow)
				r:cut()
				r:at(if w.calm then 0.72 else 0.1, function()
					onlyThat(c)
					stands(c)
				end)
			end
			return
		end
		out += dt
		idle -= dt
		if out < AWAY or idle > 0 then
			return
		end
		idle = 0.1
		if c.story == 1 and not sees(c, c.base.Position + UP * 3.4, 3.2) then
			local foot = c.base.Position
			if not c.body then
				local s = w.shades.body(BODY)
				if s then
					w.shades.put(s, foot, foot + c.base.LookVector, "living_king", 1) -- (straight as a pole, and as still)
					s.looks, s.bow = false, STRAIGHT
					wears(c, s)
					c.nod = if looked then c.nod else NODS
				end
			end
			if c.body then
				-- (whatever has feet can turn)
				turnTo(c, if seen > 0.4 then CFrame.lookAt(foot, foot + level(w.eye().Position - foot)) else c.base)
				headAt(c.f, onNeck(c))
			end
		end
		-- (it is only a scarecrow until they have seen it once)
		if basket then
			if c.told then
				local bars = atBars(c)
				inBasket(c, bars, aim(CFrame.new(bars), w.eye().Position))
			end
		elseif seen > 0.4 then
			local was = c.yaw
			c.yaw, c.nod = aim(neckFrame(c), if met > 0.3 then whom(c) else w.eye().Position)
			c.laid = math.rad(math.clamp(24 - d, 0, 18)) * (if creaks % 2 == 0 then 1 else -1)
			looked = true
			holes(c, true)
			headAt(c.f, onNeck(c))
			if math.abs(math.sin((c.yaw - was) / 2)) > 0.12 and creak > 8 and d < 26 and creaks < 4 then
				creak = 0
				creaks += 1
				w.say("Rope", at, 0.4, 0.9)
			end
		end
	end)
end

--==========================================================================
function Scarecrow.begin(w: Fright.World): Reel.Reel?
	local r = Reel.new()
	local made: Figure? = nil
	local c: Scene? = nil
	r:always(function()
		if c then
			if c.loud then
				Reel.stop(c.loud)
			end
			nobody(c)
			dull(c, 0.3)
		end
		if made then
			w.shades.drop(made.copy)
		end
	end)
	local f = make(w)
	if not f then
		return nil
	end
	made = f
	headAt(f, PARK)
	restAt(f, PARK)

	-- it is set up when they do not see it, and as soon as the ground is there that it stands on
	local wait = 0
	r:during(0, math.huge, function(_, _, dt)
		wait -= dt
		if wait > 0 then
			return
		end
		wait = 0.4
		local fire = w.find(FIRE)
		if not fire or not fire:IsA("BasePart") then
			return
		end
		local at = fire.Position + STANDS
		local d = ((at - w.eye().Position) * LEVEL).Magnitude
		local y = if d < 130 then w.ground(at) else nil
		if not y then
			return
		end
		at = Vector3.new(at.X, y, at.Z)
		local one: Scene = {
			w = w, r = r, f = f, fire = fire, base = CFrame.lookAt(at, Vector3.new(fire.Position.X, y, fire.Position.Z)), low = 0,
			story = (w.visit - 1) % 3, yaw = 0, nod = HANGS, laid = 0, told = false, off = nil, hat = nil, glow = nil, body = nil, busy = false, loud = nil, goes = nil,
		}
		if sees(one, at + UP * 4.5, 3.2) or (one.story == 2 and sees(one, fire.Position + BASKET, 1.5)) then
			return
		end
		c = one
		if fire:GetAttribute("Burns") then
			-- (it has burned for long: the head is what is left)
			if one.story == 2 then
				r:ends(0)
				return
			end
			local lay = (one.base * CFrame.new(0, 0, -3.4)).Position
			one.off = CFrame.new(lay.X, (w.ground(lay + UP * 2) or y) + BALL, lay.Z)
			one.hat = one.base * CFrame.new(1.7, 0.2 - f.rel.Hat.Position.Y, 0)
			holes(one, true)
			headAt(f, one.off :: CFrame, one.hat)
			lie(one)
			return
		end
		restAt(f, one.base)
		if one.story == 2 then
			-- its face is turned to where it has come from; and there hangs its hat, with nothing under it
			one.hat = one.base * CFrame.new(f.neck + UP * 0.2) * CFrame.Angles(math.rad(-14), 0, math.rad(8))
			holes(one, true)
			inBasket(one, fire.Position + BASKET, math.atan2(-STANDS.X, -STANDS.Z), HANGS * 0.6)
		else
			headAt(f, onNeck(one))
		end
		lit(one)
		stands(one)
	end)
	return r
end

return Scarecrow :: Fright.Module
