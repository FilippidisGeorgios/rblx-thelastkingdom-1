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
local FallingSkull = require(Fear.Frights.FallingSkull) :: any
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
end
