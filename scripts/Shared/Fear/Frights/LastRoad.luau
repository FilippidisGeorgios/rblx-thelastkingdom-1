--!strict
--[[
	Frights.LastRoad (2026-12-30)
	THE LAST ROAD. Three fires burn, the gate is up, and it is a hundred and twenty studs away. A branch breaks behind them, he stands
	there, and now he comes (Server/World/Trial/Huntsman.lastRoad: his steps, the branches, all of that is true). One word: "Run."

	And the wood looks on. Amber eyes, in pairs, low between the trunks, open on both sides of the road as they come to them, and go out
	behind them: for he comes there, and whatever these are, they are afraid of him (Frights/WatchTrees). So the road to the gate can be
	seen, by two rows of eyes; and whoever looks back sees them go out, one pair after another, nearer and nearer.

	THE SECOND TIME some of them do not stay where they are. They get up and run along beside the road, as fast as the player does, in and
	out of the trunks: they run from him too. He gains, and they are not there any more.

	Told by the server, to everybody in the wood at the same moment (configs/Frights: `Told`). Each sees the eyes of their own road. It ends
	where the wood ends: with the visit, everything that is put here is gone in the same moment.

	Location: ReplicatedStorage.Shared.Fear.Frights.LastRoad
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fear = script.Parent.Parent
local Config = require(ReplicatedStorage.Shared.Config)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local LastRoad = {}

local EVERY = 9 -- studs of the road from one pair to the next, now left, now right
local FROM = 15 -- studs before them where the first may be
local OPENS = 40 -- so far before them they open (a glint is seen 48 studs)
local BEHIND = 5 -- so far behind them they are shut
local SCARED = 18 -- studs from him: they go out
local ASIDE = { 9, 13 } -- studs beside the middle of the road
local LOW, TALL = { 1.5, 2.6 }, { 4.7, 5.3 } -- studs over the ground: a beast; something that stands
local ON_IT = 17 -- studs from the road: whoever is farther off goes straight on through the trees
local LONGEST = 45

local AMBER = Color3.fromRGB(214, 128, 52) -- (brighter than this, Neon is no longer amber but yellow-green)
local TAG, KIND = "TLK_Glint", "beast"
local GAP, EYE = 0.44, Vector3.new(0.24, 0.13, 0.08)

type Pair = {
	along: number, -- studs of the road
	aside: number, -- beside it: left is less than nothing
	high: number,
	at: Vector3, -- between the eyes
	eyes: { BasePart },
	open: boolean,
	over: boolean,
	lid: number, -- 0 shut .. 1 open
	blink: number,
	runs: number?, -- it runs along: so far before the player
	phase: number,
}

local function level(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- The road from where they are to its end: its corners.
local function roadFrom(feet: Vector3, way: { Vector3 }): { Vector3 }
	local best, least, piece = way[1], math.huge, 1
	for i = 1, #way - 1 do
		local a, b = way[i], way[i + 1]
		local ab = level(b - a)
		local k = math.clamp(level(feet - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local p = a:Lerp(b, k)
		local far = level(feet - p).Magnitude
		if far < least then
			best, least, piece = p, far, i
		end
	end
	local out = { feet }
	if least <= ON_IT then
		if least > 3 then
			table.insert(out, best + level(way[piece + 1] - best).Unit * math.min(8, level(way[piece + 1] - best).Magnitude * 0.5))
		end
		for i = piece + 1, #way do
			table.insert(out, way[i])
		end
	else
		table.insert(out, way[#way])
	end
	return out
end

local function measured(points: { Vector3 }): { number }
	local long = { 0 }
	for i = 2, #points do
		long[i] = long[i - 1] + level(points[i] - points[i - 1]).Magnitude
	end
	return long
end

-- The point so many studs along, and whither the road goes there.
local function pointAt(points: { Vector3 }, long: { number }, s: number): (Vector3, Vector3)
	for i = 2, #points do
		if s <= long[i] or i == #points then
			local whole = math.max(long[i] - long[i - 1], 1e-3)
			local way = level(points[i] - points[i - 1])
			return points[i - 1]:Lerp(points[i], (s - long[i - 1]) / whole), if way.Magnitude > 1e-3 then way.Unit else -Vector3.zAxis
		end
	end
	return points[1], -Vector3.zAxis
end

-- How far along are they?
local function alongOf(points: { Vector3 }, long: { number }, feet: Vector3): number
	local best, least = 0, math.huge
	for i = 1, #points - 1 do
		local ab = level(points[i + 1] - points[i])
		local k = math.clamp(level(feet - points[i]):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local far = level(feet - points[i]:Lerp(points[i + 1], k)).Magnitude
		if far < least then
			best, least = long[i] + ab.Magnitude * k, far
		end
	end
	return best
end

local function eyePart(w: Fright.World): Part
	local e = Instance.new("Part")
	e.Name = "Eye"
	e.Anchored = true
	e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow = false, false, false, false
	e.Material = Enum.Material.Neon
	e.Color = AMBER
	e.Transparency = 1
	e.Size = EYE
	local mesh = Instance.new("SpecialMesh") -- (a ball is always round: a flat one is a mesh)
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = e
	e:SetAttribute("Glint", KIND)
	e:SetAttribute("GlintShut", true)
	e.Parent = w.shades.folder()
	e:AddTag(TAG)
	return e
end

function LastRoad.begin(w: Fright.World): Reel.Reel?
	local road = Config.get("Forest").Huntsman.Road
	local points = roadFrom(w.feet(), road.Way)
	local long = measured(points)
	local whole = long[#long]
	if whole < FROM + EVERY then
		return nil
	end

	local r = Reel.new()
	local pairs_: { Pair } = {}
	r:always(function()
		for _, p in pairs_ do
			for _, e in p.eyes do
				e:Destroy()
			end
		end
	end)

	local function add(along: number, aside: number, high: number, runs: number?): Pair?
		local mid, way = pointAt(points, long, along)
		local across = Vector3.new(-way.Z, 0, way.X)
		-- a little nearer or farther, until nothing hides it from somebody who comes along the road
		for _, off in { 0, 1.6, -1.6, 3.2 } do
			local at = mid + across * (aside + math.sign(aside) * off)
			local floor = w.ground(at + Vector3.new(0, 4, 0))
			if floor then
				local eyes = Vector3.new(at.X, floor + high, at.Z)
				local from = pointAt(points, long, math.max(0, along - 16)) + Vector3.new(0, 4.6, 0)
				if runs or not w.cast(from, eyes - from) then
					local p: Pair = { along = along, aside = aside, high = high, at = eyes, eyes = { eyePart(w), eyePart(w) }, open = false, over = false, lid = 0, blink = w.now() + w.random:NextNumber(0.8, 3), runs = runs, phase = w.random:NextNumber(0, 6) }
					table.insert(pairs_, p)
					return p
				end
			end
		end
		return nil
	end

	-- both sides of the road, one after another; the last before the gate stand
	local side = Fright.side(w)
	local s = FROM
	while s < whole - 2 do
		side = -side
		local tall = whole - s < 26
		local range = if tall then TALL else LOW
		add(s, side * w.random:NextNumber(ASIDE[1], ASIDE[2]), w.random:NextNumber(range[1], range[2]))
		s += EVERY * w.random:NextNumber(0.75, 1.25)
	end
	if #pairs_ == 0 then
		return nil
	end
	-- the second time: four that run along
	if w.seen > 0 then
		for i, before in { 9, 3, 13, 6 } do
			add(math.min(before, whole - 1), (if i % 2 == 0 then 1 else -1) * w.random:NextNumber(11, 15), w.random:NextNumber(2.2, 3.2), before)
		end
	end

	local heard, last = 0, w.now()
	local function rustle(at: Vector3)
		local now = w.now()
		if now - heard > 0.55 then
			heard = now
			w.say(if w.random:NextNumber() < 0.35 then "Twig" else "Leaves", at, 0.8)
		end
	end

	r:at(0.25, function()
		w.word("Run.", 1.3)
		w.rumble(0.5)
	end)
	r:during(0.1, LONGEST, function()
		local now = w.now()
		local dt = math.min(now - last, 0.1)
		last = now
		local here = alongOf(points, long, w.feet())
		local him = w.hunter()
		local eye = w.eye().Position
		for _, p in pairs_ do
			if p.over and p.lid <= 0 then
				continue
			end
			local runs = p.runs
			if runs then
				-- beside the road, as fast as they are, up and down as something does that gallops
				p.along += (math.min(here + runs, whole) - p.along) * (1 - math.exp(-dt * 5))
				local mid, way = pointAt(points, long, p.along)
				local at = mid + Vector3.new(-way.Z, 0, way.X) * (p.aside + math.sin(now * 0.9 + p.phase) * 1.4)
				local floor = w.ground(at + Vector3.new(0, 4, 0)) or p.at.Y - p.high
				p.at = Vector3.new(at.X, floor + p.high + math.abs(math.sin(now * 8 + p.phase)) * 0.7, at.Z)
			end
			local near = p.along - here
			if not p.open and not p.over and near < OPENS then
				p.open = true
				rustle(p.at)
			end
			if p.open and (near < -BEHIND or (him ~= nil and level(him - p.at).Magnitude < SCARED) or (runs ~= nil and here > whole * 0.7)) then
				p.open, p.over = false, true
			end
			if now > p.blink + 0.13 then
				p.blink = now + w.random:NextNumber(1.4, 4)
			end
			local want = if p.open and now < p.blink then 1 else 0
			p.lid += math.clamp(want - p.lid, -dt * 14, dt * 9)
			-- they look at whoever comes
			local to = level(eye - p.at)
			local look = if to.Magnitude > 0.1 then to.Unit else Vector3.zAxis
			local frame = CFrame.lookAt(p.at, p.at + look)
			for i, e in p.eyes do
				e.Size = Vector3.new(EYE.X, math.max(0.02, EYE.Y * p.lid), EYE.Z)
				e.CFrame = frame * CFrame.new((i - 1.5) * GAP, 0, 0)
				e.Transparency = if p.lid > 0.05 then 0 else 1
				local shut = p.lid < 0.5
				if (e:GetAttribute("GlintShut") == true) ~= shut then
					e:SetAttribute("GlintShut", if shut then true else nil)
				end
			end
		end
	end)
	r:ends(LONGEST)
	return r
end

return LastRoad
