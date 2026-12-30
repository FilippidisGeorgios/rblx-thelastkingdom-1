--!strict
--[[
	FrightsG.spec
	The frights of family G, the first half of the King's Wood: FeetBehind, FallingSkull, BehindTree, Scarecrow (Shared/Fear/Frights). What holds
	for all of them is asked by `Stage.rules`; the rest here is what each one is FOR: where the thing is, that it is seen when it should be and not before, that
	it answers what they do, that it knows its place and is silent elsewhere, that it lets be what it has no room for.

	Location: TestService.Tests.FrightsG.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fear = ReplicatedStorage.Shared.Fear
local FeetBehind = require(Fear.Frights.FeetBehind) :: any
local BehindTree = require(Fear.Frights.BehindTree) :: any
local FallingSkull = require(Fear.Frights.FallingSkull) :: any
local Scarecrow = require(Fear.Frights.Scarecrow) :: any
local Reel = require(Fear.Reel) :: any
local Stage = require(script.Parent.FrightStage)

local FLOOR = -70
local LEVEL = Vector3.new(1, 0, 1)

-- The open wood: 80 studs wide, 40 high, 140 long. They walk along -Z.
local function wood(options: any): any
	options.area = "wood"
	options.hollows = { { Vector3.new(-40, FLOOR, 70), Vector3.new(40, FLOOR + 40, -70) } }
	return Stage.new(options)
end

-- A direction on the level, `degrees` to the right of -Z, looking `down` degrees.
local function toward(degrees: number, down: number?): Vector3
	return (CFrame.Angles(0, math.rad(-degrees), 0) * CFrame.Angles(math.rad(-(down or 0)), 0, 0)).LookVector
end

local function lookAt(s: any, at: Vector3)
	s.look = (at - s.eye().Position).Unit
end

local function inUse(s: any): any
	for _, b in s.bodies do
		if b.used then
			return b
		end
	end
	return nil
end

return function(t: any)
	--======================================================================
	-- FeetBehind
	--======================================================================
	-- The great trunk lies along their way, ten studs to their left; under it 3.7 studs are free. They come from +Z.
	local TRUNK = Vector3.new(-10, FLOOR + 7.1, 0)
	local THICK = 3.4
	local function trunk(options: any): any
		local up = options.up or 7.1
		local solids = options.solids or {}
		table.insert(solids, { Vector3.new(TRUNK.X - THICK, FLOOR + up - THICK, 20.9), Vector3.new(TRUNK.X + THICK, FLOOR + up + THICK, -20.9) })
		options.solids = solids
		options.at = options.at or Vector3.new(0, FLOOR, 29)
		options.walk = options.walk or 16
		local s = wood(options)
		local lies = CFrame.new(TRUNK.X, FLOOR + up, 0) * CFrame.Angles(math.rad(90), 0, 0)
		local size = Vector3.new(5.04, 41.8, 5.04)
		Stage.put(s, "Places.Hollow.FallenTrunk", lies, size)
		-- (it is three parts of one name)
		for i = 1, 2 do
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery = true, false, false
			p.Name, p.Size, p.CFrame = "FallenTrunk", size, lies * CFrame.Angles(0, math.rad(30 * i), 0)
			p.Parent = s.root.Places.Hollow
		end
		return s
	end
	local function begin(s: any): any
		return FeetBehind.begin(s.w, FeetBehind.spot(s.w))
	end
	local function shins(b: any): Vector3
		return b.at.Position - Vector3.new(0, 2, 0)
	end
	-- They walk along it, stand still and look at the legs; `low`: and crouch.
	local function watches(low: number?, away: number?): (any, number) -> ()
		return function(s, time)
			s.walk = if time < 1.15 then 16 else 0
			s.crouched = low ~= nil and time > low
			local b = inUse(s)
			if away and time > away then
				s.look = toward(100)
			elseif time > 1.2 and b and time < 5.4 then
				lookAt(s, shins(b))
			end
		end
	end
	local WAYS: { [string]: (any, number) -> () } = {
		["they walk by"] = function() end,
		["they run by"] = function(s)
			s.walk = 24
		end,
		["they stand and look"] = watches(),
		["they crouch"] = watches(2.4),
		["they crouch far from it"] = watches(1.6),
		["they look, and look away"] = watches(nil, 4),
		["they look away when it lies there"] = watches(2.4, 4.6),
		["they stand and look elsewhere"] = function(s, time)
			s.walk = if time < 1.5 then 16 else 0
		end,
		["they turn back"] = function(s, time)
			s.walk = 16
			s.look = if time < 1.4 then toward(0) else toward(180)
		end,
		["they go toward it"] = function(s, time)
			s.walk = if time < 1.2 then 16 elseif time < 2.6 then 5 else 0
			local b = inUse(s)
			if time > 1.2 and b then
				lookAt(s, shins(b))
			end
		end,
		["they look at it, up, and round"] = function(s, time)
			watches()(s, time)
			if time > 6 then
				s.look = if time < 8 then toward(-90, -35) else toward(90)
			end
		end,
		["they go on again"] = function(s, time)
			watches()(s, time)
			if time > 3 then
				s.look, s.walk = toward(0), 12
			end
		end,
	}
	for how, each in WAYS do
		for seen = 0, 3 do
			t.test(("FeetBehind, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("FeetBehind", function(calm)
					local s = trunk({ seen = seen, calm = calm })
					return s, function()
						return begin(s)
					end
				end, each, 30)
			end)
		end
	end

	t.test("FeetBehind: they go with them behind the trunk, a little ahead, as fast as they are, and stand when they stand", function()
		local s = trunk({})
		local reel = begin(s)
		local ahead, behindIt, stopped = {}, true, nil :: number?
		local last = nil :: Vector3?
		Stage.run(s, reel, 2.6, function(_, time)
			s.walk = if time < 1.5 then 16 else 0
			local b = inUse(s)
			if b then
				behindIt = behindIt and b.at.X < TRUNK.X - THICK - 0.5 and math.abs(b.at.Y - b.sole - FLOOR) < 0.05
				if time > 0.9 and time < 1.5 then
					table.insert(ahead, s.feet.Z - b.at.Z)
				end
				if time > 1.5 and last and (b.at.Position - last).Magnitude < 1e-3 then
					stopped = stopped or time
				end
				last = b.at.Position
			end
		end)
		assert(behindIt, "it is not on the other side, or not on the ground")
		for _, d in ahead do
			assert(d > 4 and d < 16, ("the feet are %.1f studs ahead of them"):format(d))
		end
		assert(stopped, "it does not stop")
		assert(stopped > 1.6 and stopped < 2.3, ("it stands %.2f s after them"):format(stopped - 1.5))
		assert(s.said.BareStep, "one does not hear it go")
		Stage.close(s)
	end)

	t.test("FeetBehind: when they stand it comes back until it is just opposite, and turns its toes to them", function()
		local s = trunk({})
		local reel = begin(s)
		local b: any = nil
		Stage.run(s, reel, 5, function(_, time)
			s.walk = if time < 1.5 then 16 else 0
			b = inUse(s) or b
		end)
		assert(b.used, "it is not there any more")
		assert(math.abs(b.at.Z - s.feet.Z) < 3, ("it stands %.1f studs beside them"):format(b.at.Z - s.feet.Z))
		assert(b.at.LookVector:Dot(((s.feet - b.at.Position) * LEVEL).Unit) > 0.95, "its toes are not toward them")
		Stage.close(s)
	end)

	t.test("FeetBehind, the first time: it falls on its hands under the trunk, looks, and is at their eyes; then nobody", function()
		local s = trunk({})
		local reel = begin(s)
		local under, looked, came, dark = nil :: number?, 0, nil :: number?, nil :: number?
		local over = Stage.run(s, reel, 30, function(_, time)
			watches(2.4)(s, time)
			local b = inUse(s)
			if b then
				local head = s.Shades.head(b)
				if head.Y < FLOOR + 3.7 and not came then
					under = under or time
					looked += if b.stare > 0.9 then 1 / 60 else 0
				end
				if (head - s.eye().Position).Magnitude < 1.4 then
					came = came or time
				end
			end
			if s.w.dark.share() < 0.05 then
				dark = dark or time
			end
		end)
		assert(under, "its face never came under the trunk")
		assert(looked > 1, ("it looks at them for only %.1f s before it comes"):format(looked))
		assert(came and came > under + 1.5, "it never came to their eyes")
		assert(dark and dark - came < 0.35, "it is not dark when it has come")
		assert(over < 30 and not inUse(s), "somebody is still there")
		assert(s.nearestName == "dead_buried" and s.near < 0.5)
		Stage.close(s)
	end)

	t.test("FeetBehind: whoever turns from it when it lies there finds nobody", function()
		local s = trunk({})
		local reel = begin(s)
		local came = false
		Stage.run(s, reel, 30, function(_, time)
			watches(2.4, 4.6)(s, time)
			local b = inUse(s)
			came = came or (b ~= nil and (s.Shades.head(b) - s.eye().Position).Magnitude < 3)
		end)
		assert(not came, "it came all the same")
		assert(not s.said.Cry and not inUse(s))
		Stage.close(s)
	end)

	t.test("FeetBehind, the second time: it never takes a step, and stands on their side when the light comes back", function()
		local s = trunk({ seen = 1 })
		local reel = begin(s)
		local first, near, lifted = nil :: Vector3?, nil :: number?, false
		Stage.run(s, reel, 30, function(_, time)
			watches()(s, time)
			local b = inUse(s)
			if b then
				first = first or b.at.Position
				if b.at.X > TRUNK.X then
					near = near or (b.at.Position - s.feet).Magnitude
					assert(s.w.dark.share() < 0.2, "it stands there in their light")
					lifted = lifted or b.stare > 0.9
				elseif not near then
					assert((b.at.Position - (first :: Vector3)).Magnitude < 0.01, "it went")
				end
			end
		end)
		assert(near and near > 3 and near < 7, "it never stood on their side: " .. tostring(near))
		assert(lifted, "it never lifted its head")
		Stage.close(s)
	end)

	t.test("FeetBehind, the third time: it goes up, and hangs over the edge with its head down", function()
		local s = trunk({ seen = 2 })
		local reel = begin(s)
		local hangs = false
		Stage.run(s, reel, 30, function(_, time)
			watches()(s, time)
			if time > 5.6 then
				s.look = toward(-90, -5)
			end
			local b = inUse(s)
			if b and b.real then
				local head = s.Shades.head(b)
				local feet = (b.real * CFrame.new(0, -3, 0)).Position
				hangs = hangs or (feet.Y > head.Y + 1 and head.X > TRUNK.X + THICK - 1 and head.Y > FLOOR + 3 and head.Y < FLOOR + 12)
			end
		end)
		assert(hangs, "nobody hung over the trunk")
		assert(s.said.KnockWood and s.crumbs > 0, "nothing is heard or falls from the trunk")
		assert(s.nearest > 4, ("it came to %.1f studs"):format(s.nearest))
		Stage.close(s)
	end)

	t.test("FeetBehind, the fourth time: the steps are behind them, and whoever turns round finds it there", function()
		local s = trunk({ seen = 3 })
		local reel = begin(s)
		local behind = false
		Stage.run(s, reel, 30, function(_, time)
			watches()(s, time)
			if time > 7.6 then
				s.look = toward(-90 + 180 * math.clamp((time - 7.6) / 0.4, 0, 1))
			end
			local b = inUse(s)
			behind = behind or (b ~= nil and b.at.X > s.feet.X + 3 and s.look.X > 0.9)
		end)
		assert(behind, "nobody stood behind them")
		Stage.close(s)
	end)

	t.test("FeetBehind: whoever walks on finds nobody at the end of the trunk; two steps come after them", function()
		local s = trunk({})
		local reel = begin(s)
		local seenAtEnd = false
		Stage.run(s, reel, 30, function()
			if s.feet.Z < -24 then
				s.walk = 4
				local b = inUse(s)
				if b and b.at.Position.Z > s.feet.Z + 3 then
					seenAtEnd = seenAtEnd or s.look:Dot((b.at.Position - s.feet).Unit) > 0.6
				end
			end
		end)
		local n = #s.all
		assert(not seenAtEnd and not inUse(s))
		assert(n > 2 and s.all[n].name == "BareStep" and s.all[n].where.Z > s.feet.Z, "no steps behind them")
		Stage.close(s)
	end)

	t.test("FeetBehind: it knows its trunk, and is silent everywhere else", function()
		local function asked(options: any, others: { Vector3 }?): any
			local s = trunk(options)
			s.others = others or {}
			local found = FeetBehind.spot(s.w)
			Stage.close(s)
			return found
		end
		local found = asked({})
		assert(found and type(found.key) == "string", "not where they go along it")
		assert(asked({ at = Vector3.new(0, FLOOR, -29), look = toward(180) }), "not from the other end")
		assert(asked({ at = Vector3.new(-19.5, FLOOR, 25) }), "not on the trunk's other side")
		assert(not asked({ walk = 0 }), "they stand")
		assert(not asked({ look = toward(90) }), "they look elsewhere")
		assert(not asked({ at = Vector3.new(8, FLOOR, 29) }), "too far beside it")
		assert(not asked({ at = Vector3.new(0, FLOOR, 60) }), "too long before it")
		assert(not asked({ at = Vector3.new(0, FLOOR, -4) }), "it is nearly over")
		assert(not asked({}, { Vector3.new(-16, FLOOR, 4) }), "a friend is on the other side")
		assert(asked({}, { Vector3.new(2, FLOOR, 33) }), "a friend beside them does not matter")
		local bare = wood({ walk = 16 })
		assert(not FeetBehind.spot(bare.w) and not FeetBehind.waits(bare.w), "there is no trunk")
		Stage.close(bare)
		local s = trunk({})
		assert(FeetBehind.waits(s.w), "it does not wait")
		Stage.close(s)
	end)

	t.test("FeetBehind: no room, and nothing is touched", function()
		for why, options in
			{
				["the trunk lies on the ground"] = { up = 4.4 },
				["a rock where it would stand"] = { solids = { { Vector3.new(-16, FLOOR, 7), Vector3.new(-13.5, FLOOR + 3, 1) } } },
			} :: { [string]: any }
		do
			local s = trunk(options)
			local reel = begin(s)
			assert(reel == nil, why)
			assert(#s.bodies == 0 or not inUse(s), why)
			assert(#s.glows == 0 and #s.all == 0 and #s.hush == 0, why)
			Stage.close(s)
		end
	end)

	t.test("FeetBehind, less motion: it lies down, looks and is gone; nothing comes at them", function()
		local s = trunk({ calm = true })
		local reel = begin(s)
		local under = false
		Stage.run(s, reel, 30, function(_, time)
			watches(2.4)(s, time)
			local b = inUse(s)
			under = under or (b ~= nil and s.Shades.head(b).Y < FLOOR + 3.7)
		end)
		assert(under and s.nearest > 5 and s.jolts == 0, ("%.1f studs"):format(s.nearest))
		Stage.close(s)
	end)

	--======================================================================
	-- FallingSkull
	--======================================================================
	-- The one copy of a thing that is in the world just now (the others wait under the earth).
	local function shown(s: any, name: string): BasePart?
		for _, c in s.copies do
			local p = if c.Parent and c.Name == name then c:FindFirstChildWhichIsA("BasePart", true) else nil
			if p and p.Position.Y > FLOOR - 5 then
				return p
			end
		end
		return nil
	end
	local function before(s: any, at: Vector3): number
		return s.look:Dot((at - s.eye().Position).Unit)
	end
	local function skullWood(options: any): any
		options.walk = options.walk or 16
		options.at = options.at or Vector3.new(0, FLOOR, 40)
		return wood(options)
	end
	-- They turn round, not in one picture.
	local function turns(s: any, time: number, from: number, degrees: number, first: number?)
		s.look = toward((first or 0) + degrees * math.clamp((time - from) / 0.4, 0, 1))
	end
	local SKULL_WAYS: { [string]: (any, number) -> () } = {
		["they walk on"] = function() end,
		["they run"] = function(s)
			s.walk = 24
		end,
		["they stand still when it comes"] = function(s, time)
			s.walk = if time < 1 then 16 else 0
		end,
		["they turn away"] = function(s, time)
			s.walk = if time < 1 then 16 else 0
			turns(s, time, 1.2, 130)
		end,
		["they turn round late"] = function(s, time)
			s.walk = if time < 1.6 then 16 else 0
			turns(s, time, 3.4, 180)
		end,
		["they stand before it a long time"] = function(s, time)
			s.walk = if time < 0.35 then 16 else 0
		end,
		["they go another way"] = function(s, time)
			turns(s, time, 0.3, 90)
			s.walk = 20
		end,
	}
	for how, each in SKULL_WAYS do
		for seen = 0, 3 do
			t.test(("FallingSkull, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("FallingSkull", function(calm)
					local s = skullWood({ seen = seen, calm = calm })
					return s, function()
						return FallingSkull.begin(s.w)
					end
				end, each, 24)
			end)
		end
	end

	t.test("FallingSkull, the first time: a branch, then it hangs before their eyes, goes into the dark, comes back and stays", function()
		for _, speed in { 0, 16, 24 } do
			local s = skullWood({ walk = speed })
			local reel = FallingSkull.begin(s.w)
			local fell, away, back, nearest = nil :: number?, 0, nil :: number?, math.huge
			local over = Stage.run(s, reel, 24, function(_, time)
				local p = shown(s, "StagSkull")
				if p then
					local far = (p.Position - s.eye().Position).Magnitude
					nearest = math.min(nearest, far)
					if far < 4 and before(s, p.Position) > 0.8 then
						fell = fell or time
						back = if away > 7 then back or time else back
					end
					away = math.max(away, if fell and not back then far else 0)
				end
			end)
			assert(s.all[1].name == "Creak" and s.crumbs > 0, "no branch creaks before")
			assert(fell and fell > 0.5 and fell < 1, "it did not fall before their eyes: " .. tostring(fell))
			assert(away > 7 and away < 10, ("it went %.1f studs away"):format(away))
			assert(back and back > fell + 1.2 and back < fell + 2.4, "it did not come back: " .. tostring(back))
			assert(nearest > 1.7, ("at a speed of %d it was %.2f studs before their eyes"):format(speed, nearest))
			assert(over < 24 and not shown(s, "StagSkull") and not shown(s, "Rope"), "it is still there")
			assert(s.said.Cry and s.said.KnockWood and s.said.Neck)
			Stage.close(s)
		end
	end)

	t.test("FallingSkull: whoever turns from it finds nothing there", function()
		local s = skullWood({})
		local reel = FallingSkull.begin(s.w)
		local again = false
		Stage.run(s, reel, 24, function(_, time)
			s.walk = if time < 0.9 then 16 else 0
			turns(s, time, 1, 150)
			if time > 3.4 then
				turns(s, time, 3.4, -150, 150)
				again = again or shown(s, "StagSkull") ~= nil
			end
		end)
		assert(not again, "it still hangs there")
		Stage.close(s)
	end)

	t.test("FallingSkull, the second time: only a rope; the skull falls behind them, and waits until they turn", function()
		for _, stands in { false, true } do
			local s = skullWood({ seen = 1 })
			local reel = FallingSkull.begin(s.w)
			local rope, behind, close = false, nil :: number?, math.huge
			local held = 0
			Stage.run(s, reel, 24, function(_, time)
				local r, p = shown(s, "Rope"), shown(s, "StagSkull")
				if stands then
					s.walk = if time < 0.4 then 16 else 0
				else
					s.walk = if time < 2 then 16 else 0
				end
				if not p and r and not behind then
					rope = rope or before(s, r.Position) > 0.6
				elseif p and not behind then
					behind = time
					assert(before(s, p.Position) < 0, "it fell before their eyes")
				end
				if behind and time > behind + 1.2 then
					held += if p and time < behind + 1.25 then 1 else 0
					turns(s, time, behind + 1.2, 180)
					if p and s.look.Z > 0.9 then
						close = math.min(close, (p.Position - s.eye().Position).Magnitude)
					end
				end
			end)
			assert(rope, "no rope hung before them")
			assert(behind, "nothing fell")
			assert(held > 0, "it did not wait")
			assert(close < 3 and close > 1.7, ("whoever turns has it %.1f studs before the face"):format(close))
			Stage.close(s)
		end
	end)

	t.test("FallingSkull, the third time: it stands on the way, is dragged off, and comes back through the air", function()
		local s = skullWood({ seen = 2 })
		local reel = FallingSkull.begin(s.w)
		local stood, dragged, came = nil :: Vector3?, 0, nil :: number?
		local face = -1
		Stage.run(s, reel, 24, function(_, time)
			s.walk = if time < 0.9 then 16 else 0
			local p = shown(s, "StagSkull")
			if p then
				if p.Position.Y < FLOOR + 3 then
					stood = stood or p.Position
					dragged = math.max(dragged, ((p.Position - (stood :: Vector3)) * LEVEL).Magnitude)
				elseif (p.Position - s.eye().Position).Magnitude < 3 then
					came = came or time
					face = math.max(face, p.CFrame.LookVector:Dot((s.eye().Position - p.Position).Unit))
				end
			end
		end)
		assert(stood and math.abs((stood :: Vector3).X) < 1.5, "it did not stand on their way")
		assert(dragged > 11, ("it was dragged %.1f studs"):format(dragged))
		assert(came, "it did not come back")
		assert(face > 0.8, "its face was not toward them")
		assert(s.said.Drag and s.said.Whoosh and s.said.Cry)
		Stage.close(s)
	end)

	t.test("FallingSkull, the third time, with trees beside the way: it goes off where nothing stands, or falls as the first time", function()
		-- a wall of trunks on both sides: no way off
		local s = skullWood({ seen = 2, solids = { { Vector3.new(-9, FLOOR, 60), Vector3.new(-6, FLOOR + 30, -60) }, { Vector3.new(6, FLOOR, 60), Vector3.new(9, FLOOR + 30, -60) } } })
		local reel = FallingSkull.begin(s.w)
		local low = false
		Stage.run(s, reel, 24, function()
			local p = shown(s, "StagSkull")
			low = low or (p ~= nil and p.Position.Y < FLOOR + 3)
		end)
		assert(s.said.Creak and s.said.Cry and not low, "it was put where it cannot be dragged off")
		Stage.close(s)
		-- only on one side: then to the other
		for side = -1, 1, 2 do
			local one = skullWood({ seen = 2, solids = { { Vector3.new(if side < 0 then -9 else 6, FLOOR, 60), Vector3.new(if side < 0 then -6 else 9, FLOOR + 30, -60) } } })
			local r = FallingSkull.begin(one.w)
			Stage.run(one, r, 4, function()
				local p = shown(one, "StagSkull")
				assert(not p or p.Position.X * side < 5.6, "it went through the trunk")
			end)
			Stage.close(one)
		end
	end)

	t.test("FallingSkull, the fourth time: nothing comes before them; far behind them something hangs", function()
		local s = skullWood({ seen = 3 })
		local reel = FallingSkull.begin(s.w)
		local nearest, seen = math.huge, false
		Stage.run(s, reel, 24, function(_, time)
			s.walk = if time < 3 then 10 else 0
			if time > 5 then
				turns(s, time, 5, 180)
			end
			local p = shown(s, "StagSkull")
			if p then
				nearest = math.min(nearest, (p.Position - s.eye().Position).Magnitude)
				seen = seen or before(s, p.Position) > 0.9
				assert(time > 5 or before(s, p.Position) < 0, "it is before them")
			end
		end)
		assert(seen and nearest > 8, ("%.1f studs"):format(nearest))
		assert(s.jolts == 0 and not s.said.Cry)
		Stage.close(s)
	end)

	t.test("FallingSkull, less motion: it is let down slowly, far from their face, and never comes at them", function()
		for seen = 0, 3 do
			local s = skullWood({ seen = seen, calm = true })
			local reel = FallingSkull.begin(s.w)
			local last, fastest = nil :: Vector3?, 0
			Stage.run(s, reel, 24, function(_, time)
				s.walk = if time < 0.6 then 16 else 0
				if seen == 1 or seen == 3 then
					turns(s, time, 7, 180)
				end
				local p = shown(s, "StagSkull")
				if p then
					assert(p.Position.Y < FLOOR + 3 or (p.Position - s.eye().Position).Magnitude > 4.5, "it is before their face")
					if last and seen == 0 and s.walk == 0 then
						fastest = math.max(fastest, (p.Position - last).Magnitude * 60)
					end
				end
				last = if p then p.Position else nil
			end)
			assert(fastest < 30, ("it moves at %.0f studs a second"):format(fastest))
			assert(not s.said.Cry, "it cries")
			Stage.close(s)
		end
	end)

	t.test("FallingSkull: no room, and nothing is touched", function()
		for why, options in
			{
				["a trunk before them"] = { solids = { { Vector3.new(-1, FLOOR, 34), Vector3.new(1, FLOOR + 30, 32) } } },
				["a roof over the way"] = { solids = { { Vector3.new(-10, FLOOR + 9, 50), Vector3.new(10, FLOOR + 10, 0) } } },
			} :: { [string]: any }
		do
			for seen = 0, 3 do
				options.seen = seen
				local s = skullWood(options)
				assert(FallingSkull.begin(s.w) == nil, why)
				assert(#s.copies == 0 and #s.all == 0 and #s.hush == 0 and #s.glows == 0, why)
				Stage.close(s)
			end
		end
	end)

	--======================================================================
	-- BehindTree
	--======================================================================
	-- An oak beside their way, on the left, sixteen studs ahead; they walk along -Z. (A trunk of the place is a part that lies along its
	-- X, half a stud of it in the ground.)
	local function oak(options: any): any
		local trees = options.trees or { { at = Vector3.new(-5.5, FLOOR, 0) } }
		local solids = table.clone(options.solids or {})
		for _, tree in trees do
			-- (a box that is nowhere wider than the round trunk)
			local wide = (tree.thick or 2.4) / 2 * 0.75
			table.insert(solids, { tree.at - Vector3.new(wide, 0, wide), tree.at + Vector3.new(wide, tree.high or 14, wide) })
		end
		local s = wood({
			seen = options.seen, calm = options.calm, seed = options.seed, solids = solids, at = options.at or Vector3.new(0, FLOOR, 16),
			walk = options.walk or 16, look = options.look,
		})
		for i, tree in trees do
			local high, thick = tree.high or 14, tree.thick or 2.4
			local stem = CFrame.new(tree.at + Vector3.new(0, high / 2 - 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
			local p = Stage.put(s, ("MeshTrees.Tree%d.Trunk"):format(i), stem, Vector3.new(high, thick, thick))
			p.Parent:SetAttribute("Look", tree.look or "Oak3")
		end
		return s
	end
	local OAK = Vector3.new(-5.5, FLOOR, 0)
	-- (nobody turns round in one picture)
	local function turnTo(s: any, at: Vector3, time: number, from: number)
		if time >= from then
			s.look = s.look:Lerp((at - s.eye().Position).Unit, math.clamp((time - from) / 0.35, 0.02, 1)).Unit
		end
	end
	local TREE_WAYS: { [string]: (any, number) -> () } = {
		["they walk on"] = function() end,
		["they run"] = function(s)
			s.walk = 24
		end,
		["they stand and look at it"] = function(s, time)
			s.walk = if time < 0.2 then 16 else 0
			turnTo(s, OAK + Vector3.new(0, 5, 0), time, 0.5)
		end,
		["they stand near it"] = function(s, time)
			s.walk = if time < 0.45 then 16 else 0
			turnTo(s, OAK + Vector3.new(0, 5, 0), time, 0.3)
		end,
		["they stand and look elsewhere"] = function(s, time)
			s.walk = if time < 0.4 then 16 else 0
			turnTo(s, Vector3.new(20, FLOOR + 5, -4), time, 0.6)
		end,
		["they look at it, and round"] = function(s, time)
			s.walk = if time < 0.35 then 16 else 0
			turnTo(s, if time < 2.6 then OAK + Vector3.new(0, 5, 0) else Vector3.new(10, FLOOR + 5, 40), time, if time < 2.6 then 0.4 else 2.6)
		end,
		["they turn round when they are past"] = function(s, time)
			s.walk = if time < 1.7 then 16 else 0
			turnTo(s, OAK + Vector3.new(0, 5, 0), time, 1.7)
		end,
		["they walk into it"] = function(s, time)
			turnTo(s, OAK + Vector3.new(0, 4.6, 0), time, 0.1)
			s.walk = if time < 3 then 16 else 0
		end,
		["they run into its arm"] = function(s, time)
			turnTo(s, OAK + Vector3.new(3, 4.6, 0), time, 0.1)
			s.walk = if time < 3 then 24 else 0
		end,
		["they walk slowly up to it"] = function(s, time)
			turnTo(s, OAK + Vector3.new(0, 4.6, 0), time, 0.3)
			s.walk = if time < 6 then 4 else 0
		end,
		["they crouch before it"] = function(s, time)
			s.walk = if time < 0.4 then 16 else 0
			s.crouched = time > 0.5
			turnTo(s, OAK + Vector3.new(0, 4, 0), time, 0.4)
		end,
	}
	-- Nobody comes and nobody goes before their eyes: only when it is dark, or behind something, or out of the picture.
	local function magic(s: any): () -> string?
		local was: { [any]: Vector3? } = {}
		return function(): string?
			local dark = s.w.dark.share() < 0.2
			for _, b in s.bodies do
				local head = if b.used then s.Shades.head(b) else nil
				local before: Vector3? = was[b]
				local at = if (head ~= nil) ~= (before ~= nil) then head or before else nil
				was[b] = head :: any
				if at and not dark then
					local to = at - s.eye().Position
					local off = math.deg(math.acos(math.clamp((to * LEVEL).Unit:Dot((s.look * LEVEL).Unit), -1, 1)))
					if off < 58 and not s.cast(s.eye().Position, to) then
						return ("%s %s before their eyes, %.1f studs from them, %.0f degrees aside"):format(b.name, if head then "came" else "went", to.Magnitude, off)
					end
				end
			end
			return nil
		end
	end
	for how, each in TREE_WAYS do
		for seen = 0, 3 do
			t.test(("BehindTree, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("BehindTree", function(calm)
					local s = oak({ seen = seen, calm = calm })
					return s, function()
						return BehindTree.begin(s.w)
					end
				end, each, 24)
				local s = oak({ seen = seen })
				local reel = BehindTree.begin(s.w)
				local ask = magic(s)
				ask()
				Stage.run(s, reel, 24, function(_, time)
					if time > 0 then
						local why = ask()
						assert(not why, tostring(why))
					end
					each(s, time)
				end)
				Stage.close(s)
			end)
		end
	end

	-- From where they are the trunk hides it.
	local function hidden(s: any, at: Vector3): boolean
		return s.cast(s.eye().Position, at - s.eye().Position) ~= nil
	end

	t.test("BehindTree, the first time: whoever walks on has it lean out over the way, and then somebody behind them", function()
		for _, speed in { 16, 24 } do
			local s = oak({ walk = speed })
			local reel = BehindTree.begin(s.w)
			local first, farthest, hand = nil :: Vector3?, 0, false
			local steps, alone = 0, true -- (the steps that come after them, until it breathes)
			Stage.run(s, reel, 24, function()
				s.walk = speed
				local b = inUse(s)
				if b then
					local head = s.Shades.head(b)
					first = first or head
					if s.feet.Z > 0 then
						farthest = math.max(farthest, head.X - OAK.X)
						hand = hand or (b.hands.Left ~= nil and b.hands.Left.weight == 1 and (b.hands.Left.at - s.eye().Position).Magnitude < (head - s.eye().Position).Magnitude)
					elseif s.feet.Z < -6 then
						alone = alone and s.look:Dot((head - s.eye().Position).Unit) < 0
					end
				end
			end)
			for _, one in s.all do
				steps += if one.name == "BareStep" and one.t < s.said.Breath.t then 1 else 0
			end
			assert(first and first.X > OAK.X + 1, "its face is not on the side of the way at first")
			assert(farthest > 2.8, ("it leans out only %.1f studs"):format(farthest))
			assert(hand, "no hand is stretched out to them")
			assert(steps == 4 and s.said.Breath and s.said.Breath.where == "behind", "nobody runs up behind them")
			assert(alone, "somebody is before them when they are past")
			assert(s.nearest > 2, ("it came to %.1f studs"):format(s.nearest))
			Stage.close(s)
		end
	end)

	t.test("BehindTree, the first time: whoever turns round when they are past sees it back at the tree, on the other side", function()
		local s = oak({})
		local reel = BehindTree.begin(s.w)
		local seen, laid = 0, 0
		Stage.run(s, reel, 24, function(_, time)
			TREE_WAYS["they turn round when they are past"](s, time)
			local b = inUse(s)
			if b and time > 2.1 then
				local head = s.Shades.head(b)
				if not hidden(s, head) then
					seen += 1 / 60
					laid = math.max(laid, math.abs(b.tilt))
					assert(((head - OAK) * LEVEL).Magnitude < 4, "it is not at its tree")
				end
			end
		end)
		assert(seen > 0.8 and seen < 3, ("they see it for %.1f s"):format(seen))
		assert(laid > 25, "it does not lay its head over")
		assert(not inUse(s))
		Stage.close(s)
	end)

	t.test("BehindTree, the first time: whoever stands still sees it draw back, two hands, the face on the other side; and then it looks round them", function()
		local s = oak({})
		local reel = BehindTree.begin(s.w)
		local sides: { number } = {}
		local held, back, gone = 0, 0, 0
		local round = {} -- how far aside its face is when it is at them, and its hand (degrees)
		Stage.run(s, reel, 24, function(_, time)
			TREE_WAYS["they stand and look at it"](s, time)
			local b = inUse(s)
			local head = if b then s.Shades.head(b) else OAK
			local to = head - s.eye().Position
			if b and to.Magnitude < 5 then
				local _, hand = next(b.hands)
				table.insert(round, { math.deg(s.look:Angle(to)), math.deg(s.look:Angle(hand.at - s.eye().Position)) })
			elseif b then
				if s.said.Breath and s.t > s.said.Breath.t + 0.9 then
					assert(hidden(s, head), "it is still at the tree")
					gone += 1 / 60
				end
				local right = s.look:Cross(Vector3.yAxis)
				local side = math.sign((head - OAK):Dot(right))
				if not hidden(s, head) then
					if sides[#sides] ~= side then
						table.insert(sides, side)
					end
				else
					back += 1 / 60
					local two = b.hands.Left and b.hands.Right and b.hands.Left.weight > 0.9 and b.hands.Right.weight > 0.9
					held += if two and not hidden(s, b.hands.Left.at) and not hidden(s, b.hands.Right.at) then 1 / 60 else 0
				end
			end
		end)
		assert(#sides == 2 and sides[1] == -sides[2], "it does not look out on the one side and then on the other: " .. table.concat(sides, " "))
		assert(back > 1.5, "it does not hide")
		assert(held > 0.5, ("both its hands are to be seen for %.1f s"):format(held))
		assert(gone > 0.8, ("the tree is only a tree for %.1f s"):format(gone))
		assert(#round > 30 and round[1][1] > 70 and round[#round][1] < 40, "its face does not come round them")
		assert(round[1][2] < round[1][1] - 10, "its hand does not come first")
		assert(s.nearest > 2 and s.nearest < 3 and s.jolts == 1)
		Stage.close(s)

		-- a trunk on that side of them, and it is on the other; on both, and nobody comes
		local near = { { Vector3.new(-3.6, FLOOR, 11), Vector3.new(-1.6, FLOOR + 12, 14) }, { Vector3.new(1.6, FLOOR, 8), Vector3.new(3.6, FLOOR + 12, 14) } }
		for _, solids in { { near[1] }, { near[2] }, near } do
			local one = oak({ at = Vector3.new(0, FLOOR, 12.8), solids = solids })
			Stage.run(one, BehindTree.begin(one.w), 24, function(_, time)
				one.walk = 0
				turnTo(one, OAK + Vector3.new(0, 5, 0), time, 0.2)
			end)
			assert(one.said.Creak and one.jolts == 2 - #solids, ("a trunk on %d sides of them: %d times it came"):format(#solids, one.jolts))
			Stage.close(one)
		end
	end)

	t.test("BehindTree: whoever goes to look behind the trunk meets its face, and then it is dark, and nobody is there", function()
		for _, seen in { 0, 1, 3 } do
			local s = oak({ seen = seen })
			local reel = BehindTree.begin(s.w)
			local dark = false
			Stage.run(s, reel, 24, function(_, time)
				TREE_WAYS["they walk slowly up to it"](s, time)
				if s.w.dark.share() < 0.05 then
					dark = true
				end
			end)
			assert(s.said.CrySoft and dark and s.said.Leaves, "nothing is there")
			assert(s.nearest < 4.5 and s.nearest > 1.2, ("its face was %.1f studs from theirs"):format(s.nearest))
			assert(s.jolts == 1)
			Stage.close(s)
		end
	end)

	t.test("BehindTree, the second time: it stands there open and still, and its head comes to them", function()
		local s = oak({ seen = 1 })
		local reel = BehindTree.begin(s.w)
		local b = inUse(s)
		assert(b and b.name == "dead_burned" and not hidden(s, s.Shades.head(b)), "it is not before the trunk")
		assert(b.stare < 0.05 and b.bow > 8, "it looks at them at once")
		assert(b.real.LookVector:Dot(Vector3.new(1, 0, 0)) > 0.4, "its back is not to the tree")
		local woke = nil :: number?
		Stage.run(s, reel, 1, function()
			if b.used and b.stare > 0.95 then
				woke = woke or ((s.feet - OAK) * LEVEL).Magnitude
			end
		end)
		assert(woke and woke > 6 and woke < 14, "its head does not come to them: " .. tostring(woke))
		Stage.close(s)
	end)

	t.test("BehindTree, the second time: it points past whoever stands; when they have looked there, there is only a tree", function()
		for _, looks in { true, false } do
			local s = oak({ seen = 1 })
			local reel = BehindTree.begin(s.w)
			local arm, turned = 0, nil :: number?
			Stage.run(s, reel, 24, function(_, time)
				s.walk = if time < 0.35 then 16 else 0
				local b = inUse(s)
				if b and b.hands.Left then
					for _, hand in b.hands do
						arm = math.max(arm, ((hand.at - OAK) * LEVEL).Magnitude)
					end
				end
				if looks and arm > 3.4 then
					turned = turned or time + 0.6
				end
				if turned and time > turned then
					turnTo(s, if time < turned + 1 then Vector3.new(6, FLOOR + 5, 60) else OAK + Vector3.new(0, 5, 0), time, if time < turned + 1 then turned else turned + 1)
					assert(time < turned + 0.6 or not inUse(s), "it still stands there")
				else
					turnTo(s, OAK + Vector3.new(0, 5, 0), time, 0.4)
				end
			end)
			assert(arm > 3.4, ("its arm goes %.1f studs from the tree"):format(arm))
			assert((s.said.Breath ~= nil) == not looks, "whoever does not look must hear it come, and only they")
			assert(s.nearest > 4 and s.jolts == 0)
			Stage.close(s)
		end
	end)

	t.test("BehindTree, the third time: it comes down the trunk with its head first, turns its face the right way up, and lets go", function()
		for _, low in { false, true } do
			local s = oak({ seen = 2 })
			local reel = BehindTree.begin(s.w)
			local top, was, pulls, lowest, turned = nil :: number?, math.huge, 0, math.huge, false
			Stage.run(s, reel, 24, function(_, time)
				TREE_WAYS[if low then "they crouch before it" else "they stand near it"](s, time)
				local b = inUse(s)
				if b then
					local head = s.Shades.head(b)
					top = top or head.Y
					assert(b.real.UpVector.Y < -0.7, "its head is not down")
					assert(head.Y < was + 0.4, "it goes up again")
					pulls += if head.Y < was - 0.02 then 1 else 0
					was, lowest = head.Y, math.min(lowest, head.Y)
					turned = turned or b.tilt > 170
				end
			end)
			assert(top and top - s.eye().Position.Y > 3, "it does not begin over them")
			assert(math.abs(lowest - s.eye().Position.Y) < 1.2, ("its face ends %.1f studs over theirs"):format(lowest - s.eye().Position.Y))
			assert(pulls > 8 and turned, "it does not turn its face up")
			assert(s.said.Nails and s.crumbs > 0 and s.said.Neck and s.said.CrySoft and s.said.BodyDown)
			assert(s.said.BodyDown.t > s.said.CrySoft.t)
			Stage.close(s)
		end
	end)

	t.test("BehindTree, the third time: whoever is past hears it fall behind them; whoever runs by close to it has its face over them first", function()
		for aside, cries in { [10.5] = false, [5.5] = true } do
			local s = oak({ seen = 2, trees = { { at = Vector3.new(-aside, FLOOR, 0) } } })
			local reel = BehindTree.begin(s.w)
			Stage.run(s, reel, 24, function()
				s.walk = 24
			end)
			assert(s.said.BodyDown and s.said.BodyDown.where.Z > s.feet.Z + 5, "nothing falls behind them")
			assert((s.said.CrySoft ~= nil) == cries, ("%.1f studs beside it: %s"):format(aside, if cries then "it does not cry" else "it cries"))
			assert(s.nearest > 2.5)
			Stage.close(s)
		end
	end)

	t.test("BehindTree, the fourth time: three of them, one over the other, one after the other", function()
		local s = oak({ seen = 3, walk = 5 })
		local reel = BehindTree.begin(s.w)
		local came: { [string]: number } = {}
		local heights: { [string]: number } = {}
		Stage.run(s, reel, 1.4, function(_, time)
			s.walk = 5.5
			for _, b in s.bodies do
				local head = s.Shades.head(b)
				if b.used and not hidden(s, head) and not came[b.name] then
					came[b.name], heights[b.name] = time, head.Y
				end
			end
		end)
		assert(came.dead_buried and came.dead_guard and came.dead_burned, "not all three look out")
		assert(came.dead_buried < came.dead_guard and came.dead_guard < came.dead_burned, "they come all at once")
		assert(heights.dead_buried < heights.dead_guard - 1 and heights.dead_guard < heights.dead_burned - 1, "they are not one over the other")
		Stage.close(s)
	end)

	t.test("BehindTree: which trunk: a thick one beside the way, never the same twice; and where there is none nothing is touched", function()
		local function asked(options: any, seen: number?): (boolean, any)
			options.seen = seen or 0
			local s = oak(options)
			local reel = BehindTree.begin(s.w)
			local at = if reel then s.Shades.head(inUse(s)) else nil
			if reel then
				Reel.stop(reel)
			else
				assert(not inUse(s) and #s.glows == 0 and #s.all == 0 and #s.hush == 0, "it touched something")
			end
			Stage.close(s)
			return reel ~= nil, at
		end
		local near = Vector3.new(-5.5, FLOOR, 0)
		assert(asked({}), "not at a good tree")
		assert(not asked({ trees = {} }), "without a tree")
		assert(not asked({ trees = { { at = near, thick = 1 } } }), "behind a thin one")
		assert(not asked({ trees = { { at = near, look = "Fir2" } } }), "behind one with branches down to the ground")
		assert(asked({ trees = { { at = near, look = "Fir1" } } }), "not behind a bare fir")
		assert(not asked({ trees = { { at = Vector3.new(-1, FLOOR, 0) } } }), "on their way")
		assert(not asked({ trees = { { at = Vector3.new(-20, FLOOR, 0) } } }), "far beside it")
		assert(not asked({ trees = { { at = Vector3.new(-5.5, FLOOR, 12) } } }), "too near")
		assert(not asked({ trees = { { at = Vector3.new(-5.5, FLOOR, 40) } } }), "behind them")
		assert(not asked({ trees = { { at = near, high = 8 } } }, 2), "down a low one")
		assert(not asked({ solids = { { Vector3.new(-12, FLOOR, 8), Vector3.new(-1.2, FLOOR + 12, 7) } } }), "behind a wall")
		-- the better of two; on either side of the way it looks out over the way
		local _, left = asked({ trees = { { at = Vector3.new(-5.5, FLOOR, 0) }, { at = Vector3.new(9, FLOOR, -6) } } })
		assert(left.X < 0 and left.X > -5.5, "not at the nearer one, on the side of the way")
		local _, right = asked({ trees = { { at = Vector3.new(-10, FLOOR, -6) }, { at = Vector3.new(5.5, FLOOR, 0) } } })
		assert(right.X > 0 and right.X < 5.5, "not at the nearer one, on the side of the way")
		-- the same place again: another tree, or none
		local s = oak({ trees = { { at = Vector3.new(-5.5, FLOOR, 0) }, { at = Vector3.new(6, FLOOR, -1) } } })
		local heads = {}
		for i = 1, 3 do
			local reel = BehindTree.begin(s.w)
			assert(reel, "nothing the " .. i .. "th time")
			table.insert(heads, s.Shades.head(inUse(s)).X)
			Reel.stop(reel)
		end
		assert(heads[1] * heads[2] < 0 and heads[2] * heads[3] < 0, "the same tree twice")
		Stage.close(s)
	end)

	t.test("BehindTree, less motion: nothing comes at their face", function()
		for seen = 0, 3 do
			for _, how in { "they walk into it", "they stand near it", "they walk on", "they run into its arm" } do
				local s = oak({ seen = seen, calm = true })
				local reel = BehindTree.begin(s.w)
				local was: { [any]: Vector3 } = {}
				local fastest = 0
				Stage.run(s, reel, 24, function(_, time)
					TREE_WAYS[how](s, time)
					for _, b in s.bodies do
						local head = if b.used then s.Shades.head(b) else nil
						if head and was[b] and (head - s.eye().Position).Magnitude < 5 then
							fastest = math.max(fastest, ((head - was[b]).Magnitude * 60))
						end
						was[b] = head :: any
					end
				end)
				assert(fastest < 26, ("seen %d, %s: a face goes at %.0f studs a second before theirs"):format(seen, how, fastest))
				Stage.close(s)
			end
		end
	end)

	--======================================================================
	-- Scarecrow
	--======================================================================
	do
		-- The fire of the orchard, and where the scarecrow stands beside it. They come from +Z, and at first they look the other way.
		local PAN, CROW = Vector3.new(6, FLOOR + 5.4, -6), Vector3.new(-6, FLOOR, -2)
		local UNDER = -300
		local function orchard(options: any): any
			options.at = options.at or Vector3.new(0, FLOOR, 18)
			options.look = options.look or toward(180)
			local s = wood(options)
			s.w.visit = options.visit or 1
			if options.fire ~= false then
				Stage.put(s, "Marks.Fire_orchard", CFrame.new(PAN), Vector3.one)
			end
			return s
		end
		local function fire(s: any, what: string)
			s.root.Marks.Fire_orchard:SetAttribute(what, true)
		end
		local function piece(s: any, name: string): any
			local copy = s.copies[#s.copies]
			return copy and copy:FindFirstChild("Scarecrow_" .. name)
		end
		local function at(s: any, name: string): Vector3
			return piece(s, name).Position
		end
		-- whither its two holes look; and are they there?
		local function face(s: any): Vector3
			local sum, n = Vector3.zero, 0
			for _, p in s.copies[#s.copies]:GetChildren() do
				if p.Name == "Hole" then
					sum, n = sum + p.Position, n + 1
				end
			end
			return (sum / n - at(s, "Head")).Unit
		end
		local function open(s: any): boolean
			return s.copies[#s.copies]:FindFirstChild("Hole").Transparency < 0.5
		end
		-- how straight it looks at a place: 1
		local function looksAt(s: any, place: Vector3): number
			return face(s):Dot((place - at(s, "Head")).Unit)
		end
		local function inView(s: any, place: Vector3): boolean
			local to = place - s.eye().Position
			return to.Magnitude < 42 and s.eye().LookVector:Dot(to.Unit) > math.cos(math.rad(52))
		end
		local function hand(s: any, name: string?)
			s.hand = if name then (s.hand or { name = name, since = s.t, at = PAN }) else nil
		end
		-- They stand so far from it, and look at it from the time `from` on.
		local function near(s: any, far: number)
			s.feet = CROW + Vector3.new(far * 0.5, 0, far * 0.866)
		end
		-- (the thread never ends by itself: here it is taken away after so many seconds, as when they leave the wood)
		local function visit(s: any, seconds: number): any
			local inner = Scarecrow.begin(s.w)
			local outer = Reel.new()
			outer:always(function()
				Reel.stop(inner)
			end)
			outer:during(0, seconds, function(_, _, dt)
				Reel.step(inner, dt)
			end)
			return outer
		end

		local CROW_WAYS: { [string]: (any, number) -> () } = {
			["they look at it, and away, again and again"] = function(s, time)
				lookAt(s, if time > 1 and (time * 0.7) % 2 < 1.2 then CROW + Vector3.new(0, 5, 0) else s.eye().Position + toward(150))
			end,
			["they light the fire"] = function(s, time)
				lookAt(s, if time < 1 then s.eye().Position + toward(180) else CROW + Vector3.new(3, 5, -1))
				hand(s, if time > 2 and time < 5 then "FirePrompt_orchard" else nil)
				if time > 5 then
					fire(s, "Catches")
				end
				if time > 7 then
					fire(s, "Burns")
				end
				if time > 11 then
					s.look = toward(180)
				end
			end,
			["they go up to it and stand"] = function(s, time)
				lookAt(s, CROW + Vector3.new(0, if time < 1 then 5 else 4.4, if time < 1 then 60 else 0))
				s.walk = if time > 1 and (s.feet - CROW).Magnitude > 7 then 9 else 0
			end,
			["they run into it"] = function(s, time)
				if time < 1 or (s.feet - CROW).Magnitude > 1.5 then
					lookAt(s, CROW + Vector3.new(0, if time < 1 then 5 else 4.4, if time < 1 then 60 else 0))
				end
				s.walk = if time > 1 and time < 6 then 20 else 0
			end,
			["they go up to it, turn round and go"] = function(s, time)
				if time < 4.4 then
					lookAt(s, CROW + Vector3.new(0, if time < 1 then 5 else 4.4, if time < 1 then 60 else 0))
				else
					s.look = toward(if time < 9 then 190 else 0)
				end
				s.walk = if time > 1 and (time > 4.6 or (s.feet - CROW).Magnitude > 7) and time < 6.5 then 9 else 0
			end,
		}
		for number = 1, 3 do
			for how, each in CROW_WAYS do
				t.test(("Scarecrow, visit %d: the rules, %s"):format(number, how), function()
					Stage.rules("Scarecrow", function(calm)
						local s = orchard({ visit = number, calm = calm })
						return s, function()
							return visit(s, 14)
						end
					end, each, 14.1)
				end)
			end
		end

		t.test("Scarecrow: it is set up while they do not see the place, when there is a fire and ground under it; without the thing nothing is touched", function()
			local s = orchard({ fire = false })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			assert(at(s, "Coat").Y < UNDER and at(s, "Head").Y < UNDER, "it stands somewhere without a fire")
			Stage.put(s, "Marks.Fire_orchard", CFrame.new(PAN), Vector3.one)
			lookAt(s, CROW + Vector3.new(0, 5, 0))
			Stage.run(s, reel, 3)
			assert(at(s, "Coat").Y < UNDER and at(s, "Head").Y < UNDER and #s.glows == 0, "it has come up before their eyes")
			s.look = toward(180)
			Stage.run(s, reel, 1)
			assert(((at(s, "Wood") - CROW) * LEVEL).Magnitude < 0.6 and at(s, "Head").Y > FLOOR + 6, "it does not stand there")
			assert(#s.glows == 1 and not open(s) and face(s).Y < -0.4, "it is not a common scarecrow whose head hangs")
			Reel.stop(reel)
			assert(not s.copies[1].Parent and not s.glows[1].on, "it is still there")
			Stage.close(s)
			for _, without in { "all of it", "Scarecrow_Thread", "Scarecrow_Rope" } do
				local s2 = orchard({})
				if without == "all of it" then
					s2.w.thing = function()
						return nil
					end
				else
					s2.w.thing("Scarecrow"):FindFirstChild(without):Destroy()
				end
				assert(not Scarecrow.begin(s2.w), "without " .. without)
				assert(not (s2.copies[1] and s2.copies[1].Parent) and #s2.glows == 0 and #s2.all == 0, "it left something behind, without " .. without)
				Stage.close(s2)
			end
		end)

		t.test("Scarecrow, the first visit: it never stirs before their eyes; and whenever they have looked away it looks at them, with two holes", function()
			for _, by in { 0, 5 } do -- (farther than the fog they see nothing)
				local s = orchard({})
				local reel = Scarecrow.begin(s.w)
				Stage.run(s, reel, 1)
				lookAt(s, CROW + Vector3.new(0, 5, 0))
				Stage.run(s, reel, 1.5)
				assert(not open(s) and face(s).Y < -0.4, "it looks at them before they have looked away")
				for i = 1, 4 do
					s.look = toward(170)
					s.walk = by
					Stage.run(s, reel, 1)
					s.walk = 0
					lookAt(s, CROW + Vector3.new(0, 5, 0))
					local was: CFrame? = nil
					Stage.run(s, reel, 1.2, function()
						assert(not was or was == piece(s, "Head").CFrame, "its head has turned before their eyes")
						was = piece(s, "Head").CFrame
					end)
					assert(open(s) and looksAt(s, s.eye().Position) > 0.985, ("the %d. time it does not look at them (%.3f)"):format(i, looksAt(s, s.eye().Position)))
				end
				assert(piece(s, "Wood").Transparency == 0 and not inUse(s), "somebody stands in it")
				assert(#s.louds == 0 and s.jolts == 0 and s.dims == 0, "it is not quiet")
				Stage.close(s)
			end
		end)

		t.test("Scarecrow: a trunk before the middle of it does not hide it", function()
			local s = orchard({ solids = { { Vector3.new(-4.2, FLOOR, 7.6), Vector3.new(-3.6, FLOOR + 14, 8.2) } } })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			lookAt(s, CROW + Vector3.new(0, 5, 0))
			Stage.run(s, reel, 1)
			-- (they go sideways, and the thin trunk goes over its face)
			local was, covered = piece(s, "Head").CFrame, 0
			for i = 0, 40 do
				s.feet = Vector3.new(-6 + i * 0.12, FLOOR, 18)
				lookAt(s, CROW + Vector3.new(0, 5, 0))
				covered += if s.cast(s.eye().Position, at(s, "Head") - s.eye().Position) then 1 else 0
				Stage.run(s, reel, 0.1)
				assert(was == piece(s, "Head").CFrame, "its head has turned behind a thin trunk")
			end
			assert(covered > 3, "the trunk was never before it")
			Stage.close(s)
		end)

		t.test("Scarecrow, the first visit: he is about, and it looks at him; else at a friend; else at them", function()
			local s = orchard({})
			local reel = Scarecrow.begin(s.w)
			local function again()
				s.look = toward(180)
				Stage.run(s, reel, 1)
				lookAt(s, CROW + Vector3.new(0, 5, 0))
				Stage.run(s, reel, 0.8)
			end
			Stage.run(s, reel, 1)
			lookAt(s, CROW + Vector3.new(0, 5, 0))
			Stage.run(s, reel, 1)
			s.others = { Vector3.new(-20, FLOOR, 20), Vector3.new(30, FLOOR, 30) }
			again()
			assert(looksAt(s, s.eye().Position) > 0.98, "the first time it does not look at them")
			again()
			assert(looksAt(s, s.others[1] + Vector3.new(0, 4.6, 0)) > 0.98, "it does not look at the friend who is nearer to it")
			s.hunterAt = Vector3.new(20, FLOOR + 3, -30)
			again()
			assert(looksAt(s, s.hunterAt + Vector3.new(0, 3, 0)) > 0.98, "it does not look at him")
			s.hunterAt = Vector3.new(20, FLOOR + 3, -69)
			s.others = {}
			again()
			assert(looksAt(s, s.eye().Position) > 0.98, "he is far, and it does not look at them")
			Stage.close(s)
		end)

		t.test("Scarecrow: their hand is at the fire, and it turns before their eyes: past them, or to him; once, and at nothing else", function()
			for _, about in { false, true } do
				local s = orchard({ at = Vector3.new(3, FLOOR, 0) })
				local reel = Scarecrow.begin(s.w)
				if about then
					s.hunterAt = Vector3.new(14, FLOOR + 3, 22)
				end
				Stage.run(s, reel, 1)
				lookAt(s, CROW + Vector3.new(4, 5, -1))
				hand(s, "Lever")
				Stage.run(s, reel, 2)
				assert(face(s).Y < -0.4 and #s.all == 0, "it turns for a hand at something else")
				hand(s, nil)
				hand(s, "FirePrompt_orchard")
				local since = s.t
				Stage.run(s, reel, 1.1)
				assert(face(s).Y < -0.4 and not open(s), "it turns too soon")
				Stage.run(s, reel, 1)
				assert(s.said.Rope and s.said.Rope.t - since > 1.15 and s.said.Rope.t - since < 1.4, "no rope")
				local eye = s.eye().Position
				local to = if about then s.hunterAt + Vector3.new(0, 3, 0) else eye + ((eye - CROW) * LEVEL).Unit * 9 + Vector3.new(0, 2.5, 0)
				assert(open(s) and looksAt(s, to) > 0.985, ("it does not look there: %.3f"):format(looksAt(s, to)))
				local is = piece(s, "Head").CFrame
				hand(s, nil)
				Stage.run(s, reel, 0.5)
				hand(s, "FirePrompt_orchard")
				Stage.run(s, reel, 3)
				assert(piece(s, "Head").CFrame == is and s.jolts == 0, "it turns again")
				Stage.close(s)
			end
		end)

		t.test("Scarecrow: a second after the fire burns its head falls, rolls to them and looks at them; pole and coat go when nobody is near", function()
			local s = orchard({ at = Vector3.new(4, FLOOR, 8) })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			lookAt(s, CROW + Vector3.new(2, 4, 0))
			Stage.run(s, reel, 1)
			fire(s, "Burns")
			Stage.run(s, reel, 0.9)
			assert(at(s, "Head").Y > FLOOR + 6, "it falls too soon")
			local far, was = ((at(s, "Head") - s.feet) * LEVEL).Magnitude, at(s, "Head")
			local fastest = 0
			Stage.run(s, reel, 3, function()
				fastest = math.max(fastest, (at(s, "Head") - was).Magnitude * 60)
				was = at(s, "Head")
			end)
			local lies = at(s, "Head")
			assert(fastest < 40, ("its head goes at %.0f studs a second"):format(fastest))
			assert(math.abs(lies.Y - FLOOR - 0.68) < 0.05, "its head does not lie on the ground")
			assert(((lies - s.feet) * LEVEL).Magnitude < far - 4 and ((lies - s.feet) * LEVEL).Magnitude > 2.5, "it has not rolled to them")
			assert(looksAt(s, s.eye().Position) > 0.98 and open(s), "it does not look at them")
			assert(s.said.KnockDull and (at(s, "Hat") - lies).Magnitude > 1.5 and at(s, "Hat").Y < FLOOR + 2.2, "its hat is still on it")
			assert(at(s, "Coat").Y > FLOOR + 3, "its coat is gone before their eyes")
			-- they go round it, and look back
			s.look = toward(180)
			s.feet = Vector3.new(-14, FLOOR, 10)
			Stage.run(s, reel, 0.8)
			lookAt(s, lies)
			Stage.run(s, reel, 0.5)
			assert(looksAt(s, s.eye().Position) > 0.98 and (at(s, "Head") - lies).Magnitude < 0.05, "it does not look at them any more")
			-- they go away, and come back
			s.look = toward(180)
			Stage.run(s, reel, 1)
			assert(at(s, "Coat").Y > FLOOR + 3, "its coat is gone while they are near")
			s.feet = Vector3.new(0, FLOOR, 64)
			Stage.run(s, reel, 1)
			assert(at(s, "Coat").Y < UNDER and at(s, "Wood").Y < UNDER, "its coat is still there")
			s.feet = Vector3.new(4, FLOOR, 8)
			lookAt(s, lies)
			Stage.run(s, reel, 0.5)
			assert((at(s, "Head") - lies).Magnitude < 0.05 and at(s, "Hat").Y > FLOOR and #s.louds == 0, "its head is not there any more")
			Stage.close(s)
		end)

		t.test("Scarecrow, the second visit: it has feet, and all of it turns to them; from afar it has its pole", function()
			local s = orchard({ visit = 2 })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			local b = inUse(s)
			assert(b and b.name == "dead_buried" and not b.looks, "nobody stands in it")
			assert(piece(s, "Wood").Transparency == 1 and at(s, "Coat").Y < FLOOR + 3, "it has its pole")
			local toFire = b.at.LookVector
			lookAt(s, CROW + Vector3.new(0, 4, 0))
			Stage.run(s, reel, 1, function()
				assert(b.at.LookVector == toFire, "it has turned before their eyes")
			end)
			assert(toFire:Dot(((PAN - CROW) * LEVEL).Unit) > 0.99 and not open(s), "it is no scarecrow that looks at the fire")
			for _, place in { Vector3.new(-24, FLOOR, 4), Vector3.new(-10, FLOOR, -24), Vector3.new(16, FLOOR, 14) } do
				s.look = ((place - CROW) * LEVEL).Unit
				s.feet = place
				Stage.run(s, reel, 1)
				lookAt(s, CROW + Vector3.new(0, 4, 0))
				Stage.run(s, reel, 0.5)
				assert(b.at.LookVector:Dot(((s.feet - CROW) * LEVEL).Unit) > 0.99, "its feet are not turned to them")
				assert(looksAt(s, s.eye().Position) > 0.98 and open(s), "it does not look at them")
				assert(((b.at.Position - at(s, "Coat")) * LEVEL).Magnitude < 0.5, "it does not stand in its coat")
			end
			s.look = toward(180)
			s.feet = Vector3.new(0, FLOOR, 60)
			Stage.run(s, reel, 1)
			assert(not inUse(s) and piece(s, "Wood").Transparency == 0, "it stands there although nobody can see it")
			s.feet = Vector3.new(0, FLOOR, 18)
			Stage.run(s, reel, 1)
			assert(inUse(s) and piece(s, "Wood").Transparency == 1, "it has not come back")
			assert(#s.louds == 0, "it is loud before they go up to it")
			Stage.close(s)
		end)

		t.test("Scarecrow, the second visit: they go up to it; the sack falls, another head looks, it comes; and there stands a scarecrow", function()
			local s = orchard({ visit = 2 })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			near(s, 8)
			lookAt(s, CROW + Vector3.new(0, 4.4, 0))
			local since = s.t
			local bare: number?, low = nil, 1
			Stage.run(s, reel, 9, function()
				local b = inUse(s)
				if b and b.stare == 1 and not bare then
					bare = s.t - since
				end
				low = math.min(low, s.w.dark.share())
			end)
			assert(#s.louds == 1 and s.louds[1].over and s.louds[1].name == "scarecrow", "it does not come")
			assert(bare and bare > 1 and bare < 2.4, "the sack does not come off")
			assert(s.said.Rope.t < s.said.KnockDull.t and s.said.KnockDull.t < s.said.BreathIn.t and s.said.BreathIn.t < s.said.Cry.t, "one thing before the other")
			assert(s.said.Cry.t - since - (bare :: number) > 1.5, "it comes too soon: they have not seen what it is")
			assert(s.nearest > 1.4 and s.nearest < 2.6 and s.jolts == 1 and low < 0.05, ("it came to %.1f studs"):format(s.nearest))
			assert(not inUse(s) and piece(s, "Wood").Transparency == 0 and at(s, "Coat").Y > FLOOR + 3.7, "it is no scarecrow again")
			assert(not open(s) and face(s).Y < -0.4 and at(s, "Head").Y > FLOOR + 6, "its head does not hang")
			assert((piece(s, "Coat").Size - s.w.thing("Scarecrow").Scarecrow_Coat.Size).Magnitude < 1e-3, "its coat is still full")
			assert(s.hush[1] == true and s.hush[#s.hush] == false, "the wood is still silent")
			-- and that is all: it only looks from now on
			s.look = toward(180)
			Stage.run(s, reel, 1)
			lookAt(s, CROW + Vector3.new(0, 4.4, 0))
			Stage.run(s, reel, 4)
			assert(#s.louds == 1 and not inUse(s) and looksAt(s, s.eye().Position) > 0.98, "it comes again")
			Stage.close(s)
		end)

		t.test("Scarecrow, the second visit: whoever walks right up to it has it at once", function()
			for _, speed in { 9, 16, 24 } do
				local s = orchard({ visit = 2 })
				local reel = Scarecrow.begin(s.w)
				Stage.run(s, reel, 1)
				Stage.run(s, reel, 6, function()
					if ((s.feet - CROW) * LEVEL).Magnitude > 1.5 then
						lookAt(s, CROW + Vector3.new(0, 5, 0))
						s.walk = speed
					else
						s.walk = 0
					end
				end)
				assert(#s.louds == 1 and s.louds[1].over and s.said.Cry and s.jolts == 1, ("at %d studs a second nothing comes"):format(speed))
				assert(s.near < 0.4 and not inUse(s) and piece(s, "Wood").Transparency == 0, "it is not over")
				Stage.close(s)
			end
		end)

		t.test("Scarecrow, the second visit: not with a page before them or a hand at something; and when it may not, the light fails and it is a scarecrow", function()
			for _, why in { "page", "hand", "not now" } do
				local s = orchard({ visit = 2 })
				local reel = Scarecrow.begin(s.w)
				Stage.run(s, reel, 1)
				near(s, 6.6)
				lookAt(s, CROW + Vector3.new(0, 4.4, 0))
				s.reading = if why == "page" then "scroll" else nil
				hand(s, if why == "hand" then "Lever" else nil)
				s.allowLoud = why ~= "not now"
				Stage.run(s, reel, 3)
				assert(#s.louds == 0 and inUse(s) and #s.all == 0, "it comes all the same: " .. why)
				if why == "not now" then
					near(s, 3.6)
					Stage.run(s, reel, 0.05)
					assert(s.dims == 1 and s.w.dark.share() < 0.4, "the light does not fail")
					Stage.run(s, reel, 1.5)
					assert(not inUse(s) and piece(s, "Wood").Transparency == 0 and at(s, "Head").Y > FLOOR + 6 and s.dims == 1, "it is no scarecrow")
				else
					s.reading = nil
					hand(s, nil)
					Stage.run(s, reel, 1)
					assert(#s.louds == 1, "it does not come when they look up")
				end
				Stage.close(s)
			end
		end)

		t.test("Scarecrow, the second visit: they turn from it, and it comes after them; behind them lies the sack, nobody else", function()
			local s = orchard({ visit = 2 })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			near(s, 6.6)
			lookAt(s, CROW + Vector3.new(0, 4.4, 0))
			Stage.run(s, reel, 2.6)
			local b = inUse(s)
			assert(b and b.stare == 1, "the sack is not off yet")
			s.look = ((s.feet - CROW) * LEVEL).Unit
			s.walk = 9
			local turned = s.t
			local steps, last = 0, 0
			local was: Vector3? = nil
			Stage.run(s, reel, 4, function(_, time)
				s.walk = if time < 1.6 then 9 else 0
				if was and (at(s, "Head") - was).Magnitude > 0.2 then
					assert(not inView(s, at(s, "Head")) and not inView(s, was), "the sack goes before their eyes")
				end
				was = at(s, "Head")
			end)
			for _, one in s.all do
				if one.name == "BareStep" then
					local far = (one.where - s.feet).Magnitude
					assert(steps == 0 or far < last + 1, "the steps do not come nearer")
					steps, last = steps + 1, far
				end
			end
			assert(steps == 6 and s.said.Breath.where == "behind" and s.said.Breath.t > turned + 1, "nobody comes after them")
			assert(not inUse(s) and at(s, "Coat").Y < UNDER and at(s, "Wood").Y < UNDER and s.jolts == 0 and not s.said.Cry, "somebody still stands there")
			lookAt(s, at(s, "Head"))
			Stage.run(s, reel, 0.3)
			assert((at(s, "Head") - s.feet).Magnitude < 9 and math.abs(at(s, "Head").Y - FLOOR - 0.68) < 0.05, "the sack does not lie behind them")
			assert(looksAt(s, s.eye().Position) > 0.98 and at(s, "Hat").Y < FLOOR + 2.2, "it does not look at them")
			assert(s.hush[#s.hush] == false and s.louds[1].over, "it is not over")
			Stage.close(s)
		end)

		t.test("Scarecrow, the second visit: broken off at any moment it stands there as before, with its sack or without; and when they look away it goes, or its head falls when the fire burns", function()
			for i = 1, 11 do
				local s = orchard({ visit = 2 })
				local reel = Scarecrow.begin(s.w)
				Stage.run(s, reel, 1)
				near(s, 6.6)
				lookAt(s, CROW + Vector3.new(0, 4.4, 0))
				Stage.run(s, reel, 0.45 + 0.42 * i)
				local loud = s.louds[1]
				assert(loud and not loud.over, "it does not run any more")
				s.allowLoud = false
				Reel.stop(loud.reel)
				local b = inUse(s)
				if i > 6 then
					-- (the dark has been there)
					assert(not b and piece(s, "Wood").Transparency == 0 and at(s, "Head").Y > FLOOR + 6 and s.hush[#s.hush] == false, "it is no scarecrow")
					Reel.stop(reel)
					Stage.close(s)
					continue
				end
				assert(b and not b.real and s.hush[#s.hush] == false, "it is not as it was")
				assert(((b.at.Position - CROW) * LEVEL).Magnitude < 0.1 and ((at(s, "Coat") - CROW) * LEVEL).Magnitude < 0.6, "it stands elsewhere")
				Stage.run(s, reel, 1)
				local head = at(s, "Head").Y - FLOOR
				local loose = math.abs(head - 0.68) < 0.05
				assert((loose and b.stare == 1) or (math.abs(head - 5.2) < 0.4 and b.stare == 0), ("its head hangs in the air at %.1f"):format(head))
				assert(inUse(s) == b, "it goes before their eyes")
				if loose then
					s.look = toward(60)
					Stage.run(s, reel, 1)
					assert(not inUse(s) and at(s, "Coat").Y < UNDER and s.said.BareStep, "it still stands there")
				else
					fire(s, "Burns")
					Stage.run(s, reel, 5)
					assert(math.abs(at(s, "Head").Y - FLOOR - 0.68) < 0.05 and b.stare == 1, "its head does not fall")
				end
				Reel.stop(reel)
				assert(not s.copies[1].Parent and not inUse(s), "it is still there")
				Stage.close(s)
			end
		end)

		t.test("Scarecrow, the second visit: it burns, the sack falls, and when they look elsewhere whoever stood there goes away", function()
			local s = orchard({ visit = 2, at = Vector3.new(4, FLOOR, 12) })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			lookAt(s, CROW + Vector3.new(0, 4.4, 0))
			fire(s, "Burns")
			Stage.run(s, reel, 5)
			local b = inUse(s)
			assert(b and b.stare == 1 and at(s, "Head").Y < FLOOR + 1 and at(s, "Coat").Y > FLOOR + 2, "it does not stand there without its sack")
			assert(not s.said.BareStep, "it goes before their eyes")
			s.look = toward(180)
			Stage.run(s, reel, 2.6)
			assert(not inUse(s) and at(s, "Coat").Y < UNDER, "it still stands there")
			local steps = 0
			for _, one in s.all do
				steps += if one.name == "BareStep" then 1 else 0
			end
			assert(steps == 5 and #s.louds == 0, "nobody goes")
			Stage.close(s)
		end)

		t.test("Scarecrow, the third visit: its head lies in the basket and turns round to them; it burns with the wood and looks until it falls in", function()
			local s = orchard({ visit = 3, at = Vector3.new(8, FLOOR, 1) })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			assert((at(s, "Head") - PAN).Magnitude < 1.2 and at(s, "Coat").Y > FLOOR + 3.7 and piece(s, "Wood").Transparency == 0, "its head is not in the basket")
			assert((at(s, "Hat") - at(s, "Coat")).Magnitude < 4, "its hat does not hang on its pole")
			lookAt(s, PAN)
			Stage.run(s, reel, 1)
			assert(looksAt(s, s.eye().Position) < 0.3, "its face is to them already")
			hand(s, "FirePrompt_orchard")
			Stage.run(s, reel, 1.1)
			assert(#s.all == 0, "it turns too soon")
			Stage.run(s, reel, 1)
			assert(s.said.Rope and s.said.BreathIn and looksAt(s, s.eye().Position) > 0.98 and (at(s, "Head") - PAN).Magnitude < 1.6, "it does not turn round to them")
			hand(s, nil)
			fire(s, "Catches")
			local head = piece(s, "Head")
			local pale = head.Color
			Stage.run(s, reel, 2.5)
			local hole = s.copies[1]:FindFirstChild("Hole")
			assert(hole.Material == Enum.Material.Neon and hole.Color.R > 0.9 and head.Color.R < pale.R, "it does not burn")
			assert(looksAt(s, s.eye().Position) > 0.98, "it does not look at them while it burns")
			Stage.run(s, reel, 2.6)
			assert(at(s, "Head").Y < UNDER and hole.Position.Y < UNDER and s.crumbs > 0, "it is still there")
			assert(at(s, "Coat").Y > FLOOR + 3.7 and at(s, "Hat").Y > FLOOR + 5 and s.jolts == 0 and not inUse(s), "its coat is gone too")
			s.look = toward(180)
			s.feet = Vector3.new(0, FLOOR, 64)
			Stage.run(s, reel, 1)
			assert(at(s, "Coat").Y < UNDER and at(s, "Hat").Y < UNDER, "its coat is still there")
			Stage.close(s)
		end)

		t.test("Scarecrow: the fire has burned for long, and only its head is there, that looks at them; the third time nothing", function()
			for number = 1, 3 do
				local s = orchard({ visit = number, at = Vector3.new(4, FLOOR, 10) })
				fire(s, "Burns")
				local reel = Scarecrow.begin(s.w)
				Stage.run(s, reel, 1)
				if number == 3 then
					assert(reel.over and not s.copies[1].Parent and #s.glows == 0, "something is there")
				else
					lookAt(s, at(s, "Head"))
					Stage.run(s, reel, 2)
					assert(math.abs(at(s, "Head").Y - FLOOR - 0.68) < 0.05 and looksAt(s, s.eye().Position) > 0.98 and open(s), "no head that looks at them")
					assert(at(s, "Hat").Y < FLOOR + 2.2 and at(s, "Coat").Y < UNDER and not inUse(s) and #s.glows == 0 and #s.all == 0, "more than that is there")
				end
				Stage.close(s)
			end
		end)

		t.test("Scarecrow, less motion: its head turns slowly, and what stands in the coat does not leap", function()
			local s = orchard({ visit = 2, calm = true })
			local reel = Scarecrow.begin(s.w)
			Stage.run(s, reel, 1)
			near(s, 6.6)
			lookAt(s, CROW + Vector3.new(0, 4.4, 0))
			Stage.run(s, reel, 9)
			assert(#s.louds == 1 and s.louds[1].over and s.nearest > 5.5 and not s.said.Cry and s.jolts == 0, "it leaps")
			assert(not inUse(s) and piece(s, "Wood").Transparency == 0 and s.dims == 1, "it is no scarecrow again")
			Stage.close(s)
			for number = 1, 3, 2 do
				local s2 = orchard({ visit = number, calm = true, at = Vector3.new(4, FLOOR, 4) })
				local reel2 = Scarecrow.begin(s2.w)
				Stage.run(s2, reel2, 1)
				lookAt(s2, PAN)
				hand(s2, "FirePrompt_orchard")
				local was, most = face(s2), 0
				Stage.run(s2, reel2, 4, function()
					most = math.max(most, math.deg(math.acos(math.clamp(face(s2):Dot(was), -1, 1))) * 60)
					was = face(s2)
				end)
				assert(most > 20 and most < 260, ("visit %d: it turns at %.0f degrees a second"):format(number, most))
				Stage.close(s2)
			end
		end)
	end
end
