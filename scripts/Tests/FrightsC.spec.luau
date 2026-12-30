--!strict
--[[
	FrightsC.spec
	The frights of family C: BehindYou, LooksIn, HeadInHole, ReadsWithYou (Shared/Fear/Frights). What holds for all of them is asked
	by `Stage.rules`; the rest here is what each one is FOR: where the thing is, that it is seen when it should be and not before, that
	it answers what they do, that it knows its place and is silent elsewhere, that it lets be what it has no room for.

	Location: TestService.Tests.FrightsC.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fear = ReplicatedStorage.Shared.Fear
local BehindYou = require(Fear.Frights.BehindYou) :: any
local HeadInHole = require(Fear.Frights.HeadInHole) :: any
local LooksIn = require(Fear.Frights.LooksIn) :: any
local Stage = require(script.Parent.FrightStage)

local FLOOR = -70

-- A direction on the level, `degrees` to the right of the way north to south (-Z), looking `down` degrees.
local function toward(degrees: number, down: number?): Vector3
	return (CFrame.Angles(0, math.rad(-degrees), 0) * CFrame.Angles(math.rad(-(down or 0)), 0, 0)).LookVector
end

-- The look that goes from `a` to `b` degrees between the seconds `from` and `to`.
local function turning(t: number, from: number, to: number, a: number, b: number): Vector3
	return toward(a + (b - a) * math.clamp((t - from) / (to - from), 0, 1))
end

local function flat(v: Vector3): Vector3
	return v * Vector3.new(1, 0, 1)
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
	-- BehindYou
	--======================================================================
	-- a desk before them (they look along -Z), a candle on it; behind them the passage goes on
	local function atDesk(options: any): any
		local s = Stage.new(options)
		Stage.put(s, "Marks.Paper2.Top", CFrame.new(0, FLOOR + 2.8, -2.6) * CFrame.Angles(0, math.rad(180), 0), Vector3.new(2.6, 0.35, 1.6))
		local flame = Stage.put(s, "Marks.Paper2.PaperCandle.Flame", CFrame.new(0.9, FLOOR + 3.7, -2.9), Vector3.new(0.16, 0.4, 0.15))
		local light = Instance.new("PointLight")
		light.Range, light.Brightness = 7, 1.2
		light.Parent = flame
		return s
	end
	local WAYS: { [string]: (any, number) -> () } = {
		["they turn"] = function(s, time)
			s.look = turning(time, 1, 1.5, 0, 178)
		end,
		["they turn slowly, and look down"] = function(s, time)
			s.look = toward(170 * math.clamp((time - 1) / 2, 0, 1), 25)
		end,
		["they turn and turn back"] = function(s, time)
			s.look = if time < 2.6 then turning(time, 1, 1.5, 0, 178) else turning(time, 2.6, 3.2, 178, 345)
		end,
		["they turn four times"] = function(s, time)
			s.look = toward(178 * math.floor(time / 1.6))
		end,
		["they never turn"] = function() end,
		["they walk off"] = function(s, time)
			-- (past the desk)
			s.walk = if time > 1 and time < 2.5 then 10 else 0
		end,
		["they walk off and look back"] = function(s, time)
			s.walk = if time > 1 and time < 2.2 then 10 else 0
			s.look = turning(time, 2.6, 3, 0, 180)
		end,
		["they walk backward into it"] = function(s, time)
			if time > 1 and time < 1.8 then
				s.feet += Vector3.new(0, 0, 0.06)
			end
		end,
		["they look at the map meanwhile"] = function(s, time)
			s.reading = if time > 2 and time < 4 then "" else nil
			s.look = turning(time, 4.4, 5, 0, 178)
		end,
	}
	for how, each in WAYS do
		for seen = 0, 3 do
			t.test(("BehindYou, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("BehindYou", function(calm: boolean)
					local s = atDesk({ seen = seen, calm = calm, seed = seen + 3 })
					return s, function()
						return BehindYou.begin(s.w)
					end
				end, each, 32)
			end)
		end
	end

	t.test("BehindYou: it stands behind them when the page is down, and not a sound tells of it", function()
		local s = atDesk({})
		s.reading = "A letter"
		local reel = BehindYou.begin(s.w)
		Stage.run(s, reel, 3)
		assert(s.hush[#s.hush] == true, "the place has not gone silent")
		assert(#s.bodies == 0 or not inUse(s), "it came while they were reading")
		s.reading = nil
		Stage.run(s, reel, 1)
		local b = inUse(s)
		assert(b, "nobody has come")
		assert(b.name == "dead_buried")
		assert(b.at.Position.Z > 4 and math.abs(b.at.Position.X) < 2.5, "it is not behind them")
		assert(b.at.LookVector.Z < -0.9, "it has its back to them")
		assert(b.stare == 0 and b.bow > 10, "its head should hang")
		assert(#s.all == 0, "something was heard: " .. (s.all[1] and s.all[1].name or ""))
		Stage.close(s)
	end)

	t.test("BehindYou: it comes when they turn, not before, and is before their eyes a quarter of a second later", function()
		local s = atDesk({})
		local reel = BehindYou.begin(s.w)
		local came, close, hands = nil :: number?, nil :: number?, 0
		Stage.run(s, reel, 6, function(_, time)
			s.look = turning(time, 2, 2.6, 0, 178)
			local b = inUse(s)
			if b then
				local far = (s.Shades.head(b) - s.eye().Position).Magnitude
				if far < 4 and not came then
					came = time
				end
				if far < 1.3 then
					close = close or time
					-- before them, not beside them
					assert((s.Shades.head(b) - s.eye().Position).Unit:Dot(s.look) > 0.96, "its face is not before their eyes")
					hands = math.max(hands, if b.hands.Right and b.hands.Left then b.hands.Right.weight else 0)
				end
			end
		end)
		assert(came and came > 2.4, "it came too early")
		assert(close and close - (came :: number) < 0.35, "it came too slowly")
		assert(hands == 1, "its hands are not there")
		assert(s.said.Blow and s.said.Tear and s.jolts == 1)
		assert(s.said.Breath and s.said.Breath.t > s.said.Blow.t + 1 and (s.said.Breath.where == "left" or s.said.Breath.where == "right"))
		Stage.close(s)
	end)

	t.test("BehindYou: who looks to the side only does not have it on him", function()
		local s = atDesk({})
		local reel = BehindYou.begin(s.w)
		Stage.run(s, reel, 5, function(_, time)
			s.look = turning(time, 1, 1.4, 0, 60)
		end)
		assert(not s.said.Blow and s.near == 0)
		assert(inUse(s), "it went although nobody had seen it")
		Stage.close(s)
	end)

	t.test("BehindYou: who never turns hears a foot behind him, then two, then a breath", function()
		local s = atDesk({})
		local reel = BehindYou.begin(s.w)
		local long = Stage.run(s, reel, 20)
		assert(long < 14)
		local steps = 0
		for _, one in s.all do
			assert(one.name == "BareStep" or one.name == "Breath", one.name)
			if one.name == "BareStep" then
				steps += 1
				assert(one.where.Z > 3, "the step is not behind them")
			end
		end
		assert(steps == 3 and s.said.Breath and s.jolts == 0)
		Stage.close(s)
	end)

	t.test("BehindYou: the second time nobody is behind them; it reads at the desk when they look back", function()
		local s = atDesk({ seen = 1 })
		local reel = BehindYou.begin(s.w)
		Stage.run(s, reel, 1)
		assert(not inUse(s), "it is there before they have turned")
		Stage.run(s, reel, 2, function(_, time)
			s.look = turning(time, 0, 0.5, 0, 180)
		end)
		local b = inUse(s)
		assert(b, "it is not at the desk")
		assert(b.at.Position.Z < -3.4 and b.at.Position.Z > -4.2 and b.at.LookVector.Z > 0.9, "it does not stand behind the desk")
		assert(b.stare == 0 and b.hands.Left and b.hands.Left.at.Z < -2.2 and b.hands.Left.at.Y < FLOOR + 3.3, "its hand is not on the page")
		assert(b.at.Position.Y < FLOOR + 2.3, "it does not crouch")
		assert(#s.all == 0, "something was heard before they looked")
		local face = 0
		Stage.run(s, reel, 1.1, function(_, time)
			s.look = turning(time, 0, 0.4, 180, 360)
			face = math.max(face, b.stare)
		end)
		assert(face == 1 and s.said.BlowSoft, "it has not lifted its face")
		assert((s.Shades.head(b) - s.eye().Position).Magnitude > 2, "it is too near")
		Stage.run(s, reel, 1.2)
		assert(not inUse(s) and s.said.Puff and s.jolts == 0, "it is still there")
		Stage.close(s)
	end)

	t.test("BehindYou: the third time it is always behind them, and never seen", function()
		local s = atDesk({ seen = 2 })
		local reel = BehindYou.begin(s.w)
		local at = 0
		Stage.run(s, reel, 12, function(_, time)
			at = 180 * math.floor(time / 1.5)
			s.look = toward(at)
		end)
		assert(#s.bodies == 0 or not inUse(s))
		local steps = 0
		for _, one in s.all do
			if one.name == "BareStep" then
				steps += 1
			end
		end
		assert(steps >= 6, "it does not go round with them")
		assert(s.said.Breath and s.said.Breath.where == "behind")
		Stage.close(s)
	end)

	t.test("BehindYou: a wall at their back, or a friend, and it does not begin", function()
		local s = Stage.new({ hollows = { { Vector3.new(-4, FLOOR, 3), Vector3.new(4, FLOOR + 9, -40) } } })
		assert(BehindYou.begin(s.w) == nil)
		assert(#s.hush == 0 and #s.bodies == 0)
		Stage.close(s)
		local s2 = atDesk({})
		s2.others = { Vector3.new(0, FLOOR, 5) }
		assert(BehindYou.begin(s2.w) == nil and #s2.hush == 0)
		Stage.close(s2)
	end)

	-- they open a page for `long` seconds; is it this one?
	local function read(s: any, long: number): any
		s.reading = "A letter"
		local said: any = nil
		for _ = 1, math.ceil(long / 0.2) do
			s.t += 0.2
			assert(BehindYou.spot(s.w) == nil, "it began while they were reading")
		end
		s.reading = nil
		for _ = 1, 4 do
			s.t += 0.2
			said = said or BehindYou.spot(s.w)
		end
		return said
	end
	t.test("BehindYou: never the first page; on the first visit surely the second", function()
		local s = Stage.new({ seed = 900 })
		s.w.visit = 901
		assert(BehindYou.spot(s.w) == nil)
		assert(read(s, 5) == nil, "the first page is honest")
		assert(read(s, 0.6) == nil, "clicked away is not read")
		Stage.close(s)
		local s2 = Stage.new({ seed = 901 })
		s2.w.visit = 902
		assert(read(s2, 5) == nil)
		local spot = read(s2, 5)
		assert(spot and spot.key == "page2", "the second page is the one")
		-- and a while later it is nothing any more
		s2.t += 2
		assert(BehindYou.spot(s2.w) == nil)
		Stage.close(s2)
	end)

	t.test("BehindYou: later it may be the second, the third or the fourth", function()
		local which = { 0, 0, 0, 0 }
		for i = 1, 60 do
			local s = Stage.new({ fresh = false, seed = 1000 + i })
			s.w.visit = 1000 + i
			for page = 1, 4 do
				if read(s, 4) then
					which[page] += 1
					break
				end
			end
			Stage.close(s)
		end
		assert(which[1] == 0 and which[2] > 14 and which[3] > 10 and which[4] > 3 and which[2] + which[3] + which[4] == 60, table.concat(which, " "))
	end)

	--======================================================================
	-- the small rooms
	--======================================================================
	-- A passage along X; toward -Z a throat with two timbers over it, and behind it the small room with its chest and its candle.
	-- They stand before the chest. (`deep` studs in from the mark in the hole)
	local function inRoom(options: any, deep: number?): any
		local o = table.clone(options)
		o.hollows = {
			{ Vector3.new(-40, FLOOR, 4), Vector3.new(40, FLOOR + 9, -4) },
			{ Vector3.new(-2.8, FLOOR, -3.9), Vector3.new(2.8, FLOOR + 6, -12) },
			{ Vector3.new(-3, FLOOR, -11.9), Vector3.new(3, FLOOR + 5.9, -16) },
		}
		o.solids = { { Vector3.new(-3, FLOOR + 4.9, -6.8), Vector3.new(3, FLOOR + 6, -7.6) }, { Vector3.new(-3, FLOOR + 4.9, -9.6), Vector3.new(3, FLOOR + 6, -10.4) } }
		for _, x in { -1, 1 } do
			table.insert(o.solids, { Vector3.new(2.4 * x, FLOOR, -6.8), Vector3.new(2.9 * x, FLOOR + 6, -7.6) })
		end
		o.at = Vector3.new(0, FLOOR, -7.6 - (deep or 4.2))
		local s = Stage.new(o)
		for n, x in { [2] = 0, [3] = 30 } :: { [number]: number } do
			Stage.put(s, "Marks.pocket" .. n .. "_hole", CFrame.new(x, FLOOR + 2, -7.6))
			Stage.put(s, "Marks.pocket" .. n, CFrame.new(x, FLOOR + 0.6, -14.3), Vector3.new(2.7, 1.6, 1.7))
		end
		Stage.put(s, "Ways.Stone", CFrame.new(0, FLOOR, 30))
		local candle = Instance.new("Model")
		candle.Name = "Candle"
		local flame = Instance.new("Part")
		flame.Name, flame.Material, flame.Size, flame.CFrame = "Flame", Enum.Material.Neon, Vector3.new(0.16, 0.4, 0.15), CFrame.new(2.3, FLOOR + 0.7, -13.4)
		flame.Anchored = true
		local light = Instance.new("PointLight")
		light.Range, light.Brightness = 7, 1.2
		light.Parent = flame
		flame.Parent = candle
		candle.Parent = s.w.find("Ways")
		s.candle = light
		return s
	end
	local ROOM: { [string]: (any, number) -> () } = {
		["they turn to the hole"] = function(s, time)
			s.look = turning(time, 1.6, 2.1, 0, 180)
		end,
		["they turn, and crouch"] = function(s, time)
			s.look = turning(time, 1.6, 2.1, 0, 180)
			s.crouched = time > 3.4
		end,
		["they are crouched all the time"] = function(s, time)
			s.look = turning(time, 1.6, 2.1, 0, 180)
			s.crouched = true
		end,
		["they never look"] = function() end,
		["they creep out at once"] = function(s, time)
			s.look = turning(time, 0.5, 1, 0, 180)
			s.crouched = time > 0.8
			s.walk = if time > 1 and time < 4 then 5 else 0
		end,
		["they walk at it when it stands there"] = function(s, time)
			s.look = turning(time, 1.6, 2.1, 0, 180)
			s.crouched = time > 4
			s.walk = if time > 4.1 and time < 6 then 5 else 0
		end,
		["they creep out after a while"] = function(s, time)
			s.look = turning(time, 6, 6.5, 0, 180)
			s.crouched = time > 9
			s.walk = if time > 9 and time < 11 then 5 else 0
		end,
	}
	for how, each in ROOM do
		for seen = 0, 3 do
			t.test(("LooksIn, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("LooksIn", function(calm: boolean)
					local s = inRoom({ seen = seen, calm = calm, seed = seen + 5 })
					return s, function()
						return LooksIn.begin(s.w)
					end
				end, each, 36)
			end)
		end
	end

	t.test("LooksIn: a shirt, two hands and no head; then its face comes in under the timber", function()
		local s = inRoom({})
		local reel = LooksIn.begin(s.w)
		Stage.run(s, reel, 2)
		assert(s.hush[1] == true and s.said.ColdAir and s.said.BareStep, "nobody is heard to come")
		s.look = toward(180)
		-- it stands before the hole
		local b = inUse(s)
		assert(b, "nobody is there")
		for _ = 1, 40 do
			if not b.trip then
				break
			end
			Stage.run(s, reel, 0.05)
		end
		Stage.run(s, reel, 0.3)
		local eye = s.eye().Position
		local mark = Vector3.new(0, FLOOR, -7.6)
		assert((flat(b.at.Position) - flat(mark)).Magnitude < 3.1 and b.at.Position.Z > -5.2, "it does not stand 2.9 before the mark")
		assert(b.at.LookVector.Z < -0.97, "it does not look into the hole")
		local head = s.Shades.head(b)
		assert(s.cast(eye, head - eye), "its head is seen under the timber")
		assert(not s.cast(eye, b.at.Position - eye), "its breast is not seen")
		assert(b.bow < 1 and b.stare == 0)
		-- and bends down
		local face, farthest, neck, tilts = 0, 0, false, {}
		Stage.run(s, reel, 2.6, function()
			if b.used then
				local at = s.Shades.head(b)
				if b.stare > 0.99 and not s.cast(s.eye().Position, at - s.eye().Position) then
					face += 1 / 60
					farthest = math.max(farthest, (at - s.eye().Position).Magnitude)
					tilts[#tilts + 1] = b.tilt
				end
			end
			neck = neck or s.said.Neck ~= nil
		end)
		assert(face > 0.6, ("its face is seen for %.2f s only"):format(face))
		assert(farthest < 4.4, ("its face is %.1f off"):format(farthest))
		-- (the made-up bodies bend from the feet, the real ones from the waist: there it is 2.5)
		assert(s.nearest > 1.7 and s.nearest < farthest - 0.9, ("it does not come nearer when the neck cracks: %.1f"):format(s.nearest))
		assert(tilts[1] * tilts[#tilts] < 0, "its face does not fall to the other side")
		assert(neck and b.hands.Right or b.hands.Left, "it does not hold on to the post")
		-- the light goes, and nobody is there
		Stage.run(s, reel, 1.5)
		assert(not inUse(s) and s.said.BlowSoft and s.dims >= 2, "it is still there")
		local off = 0
		Stage.run(s, reel, 6)
		for _, one in s.all do
			if one.name == "BareStep" and one.t > s.said.BlowSoft.t then
				off += 1
				assert(one.where.Z > -5, "its steps go away through the small room")
			end
		end
		assert(off == 5 and s.jolts == 0, "five steps go away: " .. off)
		assert(s.hush[#s.hush] == false)
		Stage.close(s)
	end)

	t.test("LooksIn: to one who is crouched it kneels", function()
		local s = inRoom({})
		s.crouched, s.look = true, toward(180)
		local reel = LooksIn.begin(s.w)
		local low = math.huge
		Stage.run(s, reel, 8, function()
			local b = inUse(s)
			if b and b.stare > 0.99 then
				low = math.min(low, s.Shades.head(b).Y - FLOOR)
			end
		end)
		assert(low < 4, ("its face is %.1f over the floor"):format(low))
		Stage.close(s)
	end)

	t.test("LooksIn: who never looks hears it come and go, and the second time a breath in the room they have left", function()
		local s = inRoom({})
		Stage.run(s, LooksIn.begin(s.w), 30)
		assert(not s.said.BlowSoft and not s.said.Neck and s.said.BareStep.t > 12, "it does not go away again")
		Stage.close(s)

		local s2 = inRoom({ seen = 1 })
		local reel = LooksIn.begin(s2.w)
		Stage.run(s2, reel, 5, function(_, time)
			s2.look = turning(time, 1, 1.5, 0, 180)
		end)
		assert(#s2.bodies == 0 or not inUse(s2), "somebody is seen")
		assert(s2.said.BareStep and not s2.said.BreathIn)
		s2.crouched, s2.walk = true, 5
		Stage.run(s2, reel, 2.2)
		assert(s2.said.BreathIn and s2.said.Puff, "no breath")
		assert(s2.said.BreathIn.where.Z < s2.feet.Z, "the breath is not behind them")
		Stage.close(s2)
	end)

	t.test("LooksIn: the third time it goes past, stands still in the middle, and goes on", function()
		local s = inRoom({ seen = 2 })
		s.look = toward(180)
		local reel = LooksIn.begin(s.w)
		local least, most, stood = math.huge, -math.huge, 0
		Stage.run(s, reel, 12, function(_, time)
			local b = inUse(s)
			if b then
				least, most = math.min(least, b.at.Position.X), math.max(most, b.at.Position.X)
				if not b.trip and time > 1 then
					stood += 1 / 60
				end
				assert(b.stare == 0 and b.bow == 0)
				assert(b.at.Position.Z > -5.5, "it comes in")
			end
		end)
		assert(least < -5 and most > 5, "it does not go from one side to the other")
		assert(stood > 1.5 and s.said.Neck, "it does not stand still")
		assert(not s.said.BlowSoft and s.jolts == 0)
		Stage.close(s)
	end)

	t.test("LooksIn: with nowhere to come from it does not begin, nor for one who is not in there", function()
		local s = inRoom({})
		s.feet = Vector3.new(0, FLOOR, 0)
		assert(LooksIn.begin(s.w) == nil and #s.hush == 0 and #s.bodies == 0)
		Stage.close(s)
		local s2 = Stage.new({ at = Vector3.new(0, FLOOR, -11.8), hollows = { { Vector3.new(-3, FLOOR, 4), Vector3.new(3, FLOOR + 6, -16) } } })
		Stage.put(s2, "Marks.pocket2_hole", CFrame.new(0, FLOOR + 2, -7.6))
		Stage.put(s2, "Marks.pocket2", CFrame.new(0, FLOOR + 0.6, -14.3))
		assert(LooksIn.begin(s2.w) == nil and #s2.hush == 0 and #s2.bodies == 0)
		Stage.close(s2)
	end)

	t.test("LooksIn: never the first small chest; the second surely on the first visit; and only in there", function()
		local s = inRoom({ seed = 41 })
		s.w.visit = 2001
		assert(LooksIn.spot(s.w) == nil, "no chest was opened")
		s.opened = { name = "Pocket3", since = s.t - 1, at = s.feet }
		assert(LooksIn.spot(s.w) == nil, "the first one is honest")
		s.opened = { name = "Lever_lever_ossuary", since = s.t - 1, at = s.feet }
		assert(LooksIn.spot(s.w) == nil)
		s.opened = { name = "Pocket2", since = s.t - 1, at = s.feet }
		local spot = LooksIn.spot(s.w)
		assert(spot and spot.key == "pocket2" and spot.n == 2, "the second one is not")
		s.feet = Vector3.new(0, FLOOR, -4)
		assert(LooksIn.spot(s.w) == nil, "they are out already")
		s.feet = Vector3.new(0, FLOOR, -11.8)
		s.t += 20
		assert(LooksIn.spot(s.w) == nil, "that was long ago")
		Stage.close(s)
	end)

	t.test("LooksIn: chests that were opened while nobody asked count too", function()
		local s = inRoom({ seed = 42 })
		s.w.visit = 2002
		s.w.find("Marks.pocket3"):SetAttribute("Turned", true)
		s.opened = { name = "Pocket2", since = s.t - 1, at = s.feet }
		assert(LooksIn.spot(s.w), "it takes the second for the first")
		Stage.close(s)
	end)

	t.test("the small rooms: near them nothing else that is big is to come", function()
		local s = inRoom({})
		assert(LooksIn.waits(s.w) and HeadInHole.waits(s.w), "not in the small room")
		s.feet = Vector3.new(0, FLOOR, -6.4)
		assert(HeadInHole.waits(s.w), "not in its hole")
		s.feet = Vector3.new(0, FLOOR, 0)
		assert(not LooksIn.waits(s.w) and not HeadInHole.waits(s.w), "in the passage")
		s.feet = Vector3.new(14, FLOOR, 0)
		assert(not HeadInHole.waits(s.w), "farther along the passage")
		Stage.close(s)
	end)

	--======================================================================
	-- HeadInHole
	--======================================================================
	local ROOF = FLOOR + 6
	local HOLE: { [string]: (any, number) -> () } = {
		["they look at it"] = function() end,
		["they are crouched"] = function(s)
			s.crouched = true
		end,
		["they turn to it, and back to the chest"] = function(s, time)
			s.look = if time < 3 then turning(time, 0.2, 0.7, 60, 180) else turning(time, 5.3, 5.8, 180, 2)
		end,
		["they creep at it"] = function(s, time)
			s.crouched = time > 0.2
			s.walk = if time > 0.4 and time < 3 then 5 else 0
		end,
		["they creep out when it hangs there"] = function(s, time)
			s.crouched = time > 2.6
			s.walk = if time > 2.8 and time < 5 then 5 else 0
		end,
		["they creep out after a while"] = function(s, time)
			s.crouched = time > 5
			s.walk = if time > 5 and time < 8 then 5 else 0
		end,
		["they look away for good"] = function(s, time)
			s.look = turning(time, 1.9, 2.3, 180, 10)
		end,
		["they look away, and back"] = function(s, time)
			s.look = if time < 4 then turning(time, 1.9, 2.3, 180, 10) else turning(time, 4.5, 4.9, 10, 180)
		end,
		["they go out backwards"] = function(s, time)
			s.look = turning(time, 0.5, 0.9, 180, 0)
			if time > 1.5 and time < 4 then
				s.feet += Vector3.new(0, 0, 4 / 60)
			end
		end,
		["they never look"] = function(s)
			s.look = toward(0)
		end,
	}
	for how, each in HOLE do
		-- (the fourth time is one of the three: two ways are enough)
		for seen = 0, if how == "they look at it" or how == "they creep out after a while" then 3 else 2 do
			t.test(("HeadInHole, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("HeadInHole", function(calm: boolean)
					local s = inRoom({ seen = seen, calm = calm, seed = seen + 5, look = toward(180) })
					return s, function()
						return HeadInHole.begin(s.w)
					end
				end, each, 22)
			end)
		end
	end

	local function hairOf(s: any): (number, number, number) -- how many, and between which heights over the floor it hangs
		local many, low, high = 0, math.huge, -math.huge
		for _, p in s.root:GetDescendants() do
			if p.Name == "Strand" then
				many += 1
				low, high = math.min(low, p.Position.Y - p.Size.Y / 2 - FLOOR), math.max(high, p.Position.Y + p.Size.Y / 2 - FLOOR)
			end
		end
		return many, low, high
	end

	t.test("HeadInHole: first the hair, then a head the wrong way up that turns its face to them; then it is before their eyes", function()
		local s = inRoom({ look = toward(180) })
		local reel = HeadInHole.begin(s.w)
		Stage.run(s, reel, 1.2)
		local many, low, high = hairOf(s)
		assert(s.hush[1] == true and s.said.Crumbs and s.crumbs > 4, "no earth falls")
		assert(many > 30 and low < 5.4 and high > 6, ("no hair comes out of the roof: %d, %.1f to %.1f"):format(many, low, high))
		assert(not inUse(s), "somebody is there before his hair")
		-- head first, the wrong way up, its eyes as high as a child's
		Stage.run(s, reel, 1.75)
		local b = inUse(s)
		assert(b and b.name == "dead_buried" and b.real, "nobody hangs there")
		local head = s.Shades.head(b)
		assert(b.real.UpVector.Y < -0.98 and math.abs(head.Y - FLOOR - 3.4) < 0.1, "it does not hang")
		assert(math.abs(head.X) < 0.1 and math.abs(head.Z + 5.3) < 0.1, "it does not hang behind the hole")
		assert(not s.cast(s.eye().Position, head - s.eye().Position), "they do not see it")
		assert(b.stare == 0 and math.abs(b.real.LookVector.Z) < 0.4, "it looks at them already")
		many, low, high = hairOf(s)
		assert(low < 2.4 and high < 3.7, "its hair does not hang from its head")
		-- its face
		Stage.run(s, reel, 0.35)
		assert(s.said.Neck and b.stare == 1 and not s.said.Cry, "it does not turn its face to them")
		-- black, and there it is
		local dark, shown, off = 0, 0, 0
		Stage.run(s, reel, 1.15, function()
			local share = s.w.dark.share()
			dark += if share < 0.12 then 1 / 60 else 0
			if b.used and share > 0.3 and not s.said.Whoosh then
				local to = s.Shades.head(b) - s.eye().Position
				if to.Magnitude < 2 then
					shown += 1 / 60
					off = math.max(off, math.deg(s.look:Angle(to.Unit)))
					assert(b.real.LookVector.Z < -0.9, "its breast is not toward them")
				end
			end
		end)
		assert(dark > 0.12 and dark < 0.5, ("it is dark for %.2f s"):format(dark))
		assert(shown > 0.25, ("it is before them for %.2f s only"):format(shown))
		assert(off < 22, ("it hangs %.0f degrees from the middle of what they see"):format(off))
		assert(s.nearest > 1.1 and s.nearest < 1.5 and s.said.Cry and s.said.Blow and s.jolts == 1)
		-- torn up, and away over their heads
		assert(not inUse(s) and hairOf(s) == 0, "it is still there")
		s.all = {}
		Stage.run(s, reel, 6)
		local last = 9
		local scrapes = 0
		for _, one in s.all do
			if one.name == "Scratch" then
				scrapes += 1
				assert(one.where.Y > ROOF and one.share < last, "it does not go away over the roof")
				last = one.share
			end
		end
		assert(scrapes == 4 and s.hush[#s.hush] == false)
		Stage.close(s)
	end)

	t.test("HeadInHole: who looks away has time: it waits, and turns its face to them when they look again", function()
		local s = inRoom({ look = toward(180) })
		local reel = HeadInHole.begin(s.w)
		Stage.run(s, reel, 2)
		s.look = toward(0)
		Stage.run(s, reel, 5)
		local b = inUse(s)
		assert(b and b.stare == 0 and not s.said.Neck and not s.said.Cry, "it does not wait")
		assert(s.said.Grains.t > s.t - 2, "nothing calls them")
		s.look = toward(180)
		Stage.run(s, reel, 0.2)
		assert(s.said.Neck and b.stare > 0.9 and not s.said.Cry)
		Stage.run(s, reel, 0.9)
		assert(s.said.Cry and s.jolts == 1)
		Stage.close(s)

		-- and for good: nothing but the earth
		local s2 = inRoom({ look = toward(180) })
		local reel2 = HeadInHole.begin(s2.w)
		Stage.run(s2, reel2, 2)
		s2.look = toward(0)
		Stage.run(s2, reel2, 12)
		assert(not inUse(s2) and not s2.said.Neck and not s2.said.Cry and s2.said.Breath and s2.said.Scratch and s2.jolts == 0)
		Stage.close(s2)
	end)

	t.test("HeadInHole: who creeps at the hair meets it at once; who backs into it never", function()
		local s = inRoom({ look = toward(180) })
		local reel = HeadInHole.begin(s.w)
		s.crouched, s.walk = true, 5
		Stage.run(s, reel, 2)
		assert(s.said.Cry and not s.said.Neck and s.nearest > 1.05, "it waits for its hour")
		Stage.close(s)

		local s2 = inRoom({ look = toward(180) })
		local reel2 = HeadInHole.begin(s2.w)
		Stage.run(s2, reel2, 2)
		s2.look = toward(0)
		Stage.run(s2, reel2, 4, function()
			s2.feet += Vector3.new(0, 0, 4 / 60)
		end)
		assert(not s2.said.Cry and s2.near < 0.3 and s2.jolts == 0, "they are hit in the back")
		Stage.close(s2)
	end)

	t.test("HeadInHole: with less motion it stays where it hangs", function()
		local s = inRoom({ calm = true, look = toward(180) })
		Stage.run(s, HeadInHole.begin(s.w), 16)
		assert(s.said.Neck and s.said.CrySoft and not s.said.Cry and not s.said.Blow, "it comes")
		assert(s.nearest > 5 and s.jolts == 0 and s.kicks == 0, ("it is %.1f off"):format(s.nearest))
		Stage.close(s)
	end)

	t.test("HeadInHole: the second time only the hair, that is drawn up before their eyes", function()
		local s = inRoom({ seen = 1, look = toward(180) })
		local reel = HeadInHole.begin(s.w)
		Stage.run(s, reel, 6)
		local many, low = hairOf(s)
		assert(#s.bodies == 0 and many > 30 and low < 4.6, "no hair hangs there")
		assert(s.said.Neck and not s.said.Whoosh, "it does not stir")
		s.crouched, s.walk = true, 5
		Stage.run(s, reel, 1)
		assert(s.said.Whoosh, "it lets itself be touched")
		s.walk = 0
		Stage.run(s, reel, 1)
		assert(hairOf(s) == 0 and s.said.BreathIn and s.said.BreathIn.where.Y > ROOF, "nobody breathes over the roof")
		assert(s.jolts == 0 and not s.said.Cry)
		Stage.close(s)
	end)

	t.test("HeadInHole: the third time it goes over their heads and hangs behind them", function()
		local s = inRoom({ seen = 2, look = toward(180) })
		local reel = HeadInHole.begin(s.w)
		Stage.run(s, reel, 1.9)
		assert(hairOf(s) > 30 and not inUse(s))
		local over = {}
		Stage.run(s, reel, 1.8)
		assert(hairOf(s) == 0 and not inUse(s), "the hair is still there")
		for _, one in s.all do
			if one.name == "Scratch" then
				table.insert(over, one.where.Z)
			end
		end
		assert(#over == 3 and over[1] > over[2] and over[2] > over[3] and over[3] < s.feet.Z, "nothing goes over them to the chest")
		Stage.run(s, reel, 1.4)
		local b = inUse(s)
		assert(b and s.said.Neck.where.Z < s.feet.Z - 2 and hairOf(s) > 30, "nobody hangs behind them")
		assert(b.real.LookVector.Z > 0.98 and b.real.UpVector.Y < -0.98 and not s.said.Cry, "it does not look at their back")
		assert(math.abs(s.Shades.head(b).Y - s.eye().Position.Y) < 0.3, "its face is not where their eyes will be")
		local far = s.nearest
		assert(far > 2.4)
		s.look = toward(4)
		Stage.run(s, reel, 0.6)
		assert(s.said.Cry and s.nearest < 1.6 and s.jolts == 1, "it does not swing to them")
		Stage.run(s, reel, 0.3)
		assert(not inUse(s) and s.w.dark.share() < 0.12, "it is seen to go")
		Stage.close(s)

		-- they creep out and never turn round
		local s2 = inRoom({ seen = 2, look = toward(180) })
		local reel2 = HeadInHole.begin(s2.w)
		Stage.run(s2, reel2, 6)
		s2.crouched, s2.walk = true, 5
		Stage.run(s2, reel2, 2.5)
		assert(not s2.said.Cry and s2.said.BreathIn and s2.said.BreathIn.where.Z < s2.said.BreathIn.t and s2.said.BreathIn.where.Z < s2.feet.Z, "no breath where they stood")
		assert(not inUse(s2) and hairOf(s2) == 0)
		Stage.close(s2)
	end)

	t.test("HeadInHole: with no earth over the hole it does not begin, nor for one who is not in there", function()
		local s = inRoom({ look = toward(180) })
		s.feet = Vector3.new(0, FLOOR, 0)
		assert(HeadInHole.begin(s.w) == nil and #s.hush == 0 and #s.bodies == 0 and hairOf(s) == 0)
		Stage.close(s)
		local s2 = Stage.new({ at = Vector3.new(0, FLOOR, -11.8), look = toward(180), hollows = { { Vector3.new(-3, FLOOR, 4), Vector3.new(3, FLOOR + 9, -16) } } })
		Stage.put(s2, "Marks.pocket2_hole", CFrame.new(0, FLOOR + 2, -7.6))
		Stage.put(s2, "Marks.pocket2", CFrame.new(0, FLOOR + 0.6, -14.3))
		assert(HeadInHole.begin(s2.w) == nil and #s2.hush == 0 and #s2.bodies == 0 and hairOf(s2) == 0)
		Stage.close(s2)
	end)

	t.test("HeadInHole: never the first small chest, and only when they turn to go out", function()
		local s = inRoom({ seed = 51, look = toward(180) })
		s.w.visit = 3001
		assert(HeadInHole.spot(s.w) == nil, "no chest was opened")
		s.opened = { name = "Pocket3", since = s.t - 1, at = s.feet }
		assert(HeadInHole.spot(s.w) == nil, "the first one is honest")
		s.opened = { name = "Pocket2", since = s.t - 1, at = s.feet }
		s.look = toward(0)
		assert(HeadInHole.spot(s.w) == nil, "they still look into the chest")
		s.look = toward(170)
		local spot = HeadInHole.spot(s.w)
		assert(spot and spot.key == "pocket2" and spot.n == 2, "the second one is not")
		s.feet = Vector3.new(0, FLOOR, -5)
		assert(HeadInHole.spot(s.w) == nil, "they are out already")
		s.feet = Vector3.new(0, FLOOR, -11.8)
		s.t += 60
		assert(HeadInHole.spot(s.w) == nil, "that was long ago")
		Stage.close(s)
	end)
end
