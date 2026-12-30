--!strict
--[[
	FrightsG.spec
	The frights of family G, the first half of the King's Wood: FeetBehind, FallingSkull (Shared/Fear/Frights). What holds for all of them is asked
	by `Stage.rules`; the rest here is what each one is FOR: where the thing is, that it is seen when it should be and not before, that
	it answers what they do, that it knows its place and is silent elsewhere, that it lets be what it has no room for.

	Location: TestService.Tests.FrightsG.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fear = ReplicatedStorage.Shared.Fear
local FeetBehind = require(Fear.Frights.FeetBehind) :: any
local BehindTree = require(Fear.Frights.BehindTree) :: any
local FallingSkull = require(Fear.Frights.FallingSkull) :: any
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
		local was: { [any]: Vector3 } = {}
		return function(): string?
			local dark = s.w.dark.share() < 0.2
			for _, b in s.bodies do
				local head = if b.used then s.Shades.head(b) else nil
				local at = if (head ~= nil) ~= (was[b] ~= nil) then head or was[b] else nil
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
			local steps, alone = 0, true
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
				steps += if one.name == "BareStep" then 1 else 0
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

	t.test("BehindTree, the first time: whoever stands still sees it draw back, two hands, and the face on the other side", function()
		local s = oak({})
		local reel = BehindTree.begin(s.w)
		local sides: { number } = {}
		local held, back = 0, 0
		Stage.run(s, reel, 24, function(_, time)
			TREE_WAYS["they stand and look at it"](s, time)
			local b = inUse(s)
			if b then
				local head = s.Shades.head(b)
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
		assert(s.nearest > 6 and s.jolts == 0, "it came at them")
		assert(not s.said.BareStep, "somebody runs up behind one who stands before it")
		Stage.close(s)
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
		local woke = nil :: number?
		Stage.run(s, reel, 1, function()
			if b.stare > 0.95 then
				woke = woke or ((s.feet - OAK) * LEVEL).Magnitude
			end
		end)
		assert(woke and woke > 6 and woke < 14, "its head does not come to them: " .. tostring(woke))
		assert(b.real.LookVector:Dot(Vector3.new(1, 0, 0)) > 0.4, "its back is not to the tree")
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

	t.test("BehindTree, the third time: whoever is past hears it fall behind them", function()
		local s = oak({ seen = 2 })
		local reel = BehindTree.begin(s.w)
		Stage.run(s, reel, 24, function()
			s.walk = 24
		end)
		assert(s.said.BodyDown and s.said.BodyDown.where.Z > s.feet.Z + 5, "nothing falls behind them")
		assert(s.nearest > 2.5 and not s.said.CrySoft)
		Stage.close(s)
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
end
