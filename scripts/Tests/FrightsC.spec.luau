--!strict
--[[
	FrightsC.spec
	The frights of family C: BehindYou, LooksIn, HeadInHole, ReadsWithYou (Shared/Fear/Frights). What holds for all of them is asked
	by `Stage.rules`; the rest here is what each one is FOR: where the thing is, that it is seen when it should be and not before, that
	it answers what they do, that it knows its place and is silent elsewhere, that it lets be what it has no room for.

	Location: TestService.Tests.FrightsC.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Fear = ReplicatedStorage.Shared.Fear
local BehindYou = require(Fear.Frights.BehindYou) :: any
local HeadInHole = require(Fear.Frights.HeadInHole) :: any
local LooksIn = require(Fear.Frights.LooksIn) :: any
local ReadsWithYou = require(Fear.Frights.ReadsWithYou) :: any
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

	--======================================================================
	-- ReadsWithYou
	--======================================================================
	-- a hall and a pier in it, the map on the pier's face; they stand before it and hold it before their eyes
	local HALF = 2.05 -- of the pier's breadth
	local function atMap(options: any): any
		options.hollows = { { Vector3.new(-16, FLOOR, 16), Vector3.new(18, FLOOR + 12, -16) } }
		options.solids = options.solids or { { Vector3.new(-4.1, FLOOR, HALF), Vector3.new(-0.04, FLOOR + 12, -HALF) } }
		options.at = options.at or Vector3.new(4.5, FLOOR, 0)
		options.look = options.look or toward(270)
		local s = Stage.new(options)
		Stage.put(s, "Marks.map", CFrame.lookAt(Vector3.new(0, FLOOR + 5, 0), Vector3.new(1, FLOOR + 5, 0)), Vector3.new(3.5, 2.62, 0.02))
		for i, name in { "lever_ossuary", "lever_study", "lever_gaol" } do
			Stage.put(s, "Marks." .. name, CFrame.new(-60, FLOOR + 3, 10 * i))
		end
		s.reading = ""
		return s
	end

	-- the places on the sheet (it is 1066 by 800), and where the arm comes from
	local PLACES: { [string]: Vector2 } = {
		lever_ossuary = Vector2.new(454, 133),
		lever_study = Vector2.new(454, 414),
		lever_gaol = Vector2.new(796, 587),
		gate = Vector2.new(179, 508),
		here = Vector2.new(707, 238),
	}
	local ELBOW = Vector2.new(1060, 880)

	-- What lies upon the sheet, as numbers: for every shadow its place, its turn, its strips.
	local function shadowsOf(s: any): { any }
		local layer = s.sheet and s.sheet:FindFirstChild("ShadowOnMap")
		local all = {}
		for _, box in if layer and layer.Visible then layer:GetChildren() else {} do
			if box.Visible then
				local one = { x = box.Position.X.Offset, y = box.Position.Y.Offset, turn = math.rad(-box.Rotation), strips = {} :: { any }, scale = 1 }
				for _, d in box:GetChildren() do
					if d:IsA("UIScale") then
						one.scale = d.Scale
					elseif d.Visible then
						local keys = d:FindFirstChildOfClass("UIGradient").Transparency.Keypoints
						assert(#keys <= 20 and keys[1].Time == 0 and keys[#keys].Time == 1, "Roblox does not take such a gradient")
						for i = 2, #keys do
							assert(keys[i].Time > keys[i - 1].Time, "its points are not in their order")
						end
						table.insert(one.strips, { d.Position.X.Offset, d.Position.Y.Offset, d.Size.X.Offset, d.Size.Y.Offset, keys })
					end
				end
				table.insert(all, one)
			end
		end
		return all
	end
	-- How dark it is at a point of the sheet (0 to 1).
	local function darkAt(all: { any }, at: Vector2): number
		local light = 1
		for _, one in all do
			local x, y, c, n = at.X - one.x, at.Y - one.y, math.cos(one.turn), math.sin(one.turn)
			local u, v = (x * c - y * n) / one.scale + 100, (x * n + y * c) / one.scale + 100
			for _, p in one.strips do
				if v >= p[2] and v < p[2] + p[4] and u >= p[1] and u <= p[1] + p[3] then
					local k = (u - p[1]) / p[3]
					for i = 2, #p[5] do
						local a, b = p[5][i - 1], p[5][i]
						if k <= b.Time then
							light *= a.Value + (b.Value - a.Value) * (k - a.Time) / math.max(1e-6, b.Time - a.Time)
							break
						end
					end
					break
				end
			end
		end
		return 1 - light
	end
	-- The place the finger rests on: it is dark on this side of it, and light beyond.
	local function pointsAt(s: any): string?
		local all = shadowsOf(s)
		for name, at in PLACES do
			local way = (ELBOW - at).Unit
			if darkAt(all, at + way * 22) > 0.2 and darkAt(all, at - way * 16) < 0.05 then
				return name
			end
		end
		return nil
	end
	-- The darkest point of the sheet, and how much of it lies in shadow.
	local function cover(s: any): (number, number)
		local all = shadowsOf(s)
		local most, many, of = 0, 0, 0
		for x = 13, 1066, 26 do
			for y = 12, 800, 25 do
				local dark = darkAt(all, Vector2.new(x, y))
				most, of = math.max(most, dark), of + 1
				many += if dark > 0.1 then 1 else 0
			end
		end
		return most, many / of
	end

	local READING: { [string]: (any, number) -> () } = {
		["they read on"] = function() end,
	}
	for _, at in { 0.4, 2.4, 4.5, 6.4 } do
		READING[("they put it down after %.1f s"):format(at)] = function(s, time)
			s.reading = if time < at then "" else nil
		end
	end
	for how, does in READING do
		for _, seen in { 0, 2, 4 } do
			t.test(("ReadsWithYou, time %d, when %s"):format(seen + 1, how), function()
				Stage.rules("ReadsWithYou", function(calm: boolean)
					local s = atMap({ calm = calm, seen = seen, seed = 60 + seen })
					return s, function()
						return ReadsWithYou.begin(s.w, if seen > 2 then { which = 2, late = true } else nil)
					end
				end, does, 14)
			end)
		end
	end

	-- the second time: they put it down after two seconds, and then
	local AFTER: { [string]: (any, number) -> () } = {
		["they look on"] = function() end,
		["they turn away for good"] = function(s, time)
			s.look = turning(time, 2, 2.3, 270, 90)
		end,
		["they turn away, and look round"] = function(s, time)
			s.look = if time < 4.5 then turning(time, 2, 2.3, 270, 90) else turning(time, 4.5, 5, 90, 270)
		end,
		["they walk at it"] = function(s, time)
			local b = inUse(s)
			if time > 2.3 and b then
				s.look = flat(b.at.Position - s.feet).Unit
			end
			s.walk = if time > 2.3 then 14 else 0
		end,
		["they walk past it"] = function(s, time)
			s.look = if time > 2.1 then toward(312) else toward(270)
			s.walk = if time > 2.1 then 11 else 0
		end,
		["they walk off backwards"] = function(s, time)
			s.feet = Vector3.new(4.5 + 6 * math.clamp(time - 2, 0, 1.5), FLOOR, 0)
		end,
	}
	for how, does in AFTER do
		for _, open in { true, false } do
			t.test(("ReadsWithYou, time 2, %s, and %s"):format(if open then "begun while they read" else "begun when it is down", how), function()
				Stage.rules("ReadsWithYou", function(calm: boolean)
					local s = atMap({ calm = calm, seen = 1, seed = 70 })
					s.reading = if open then "" else nil
					return s, function()
						return ReadsWithYou.begin(s.w)
					end
				end, function(s, time)
					s.reading = if open and time < 2 then "" else nil
					does(s, if open then time else time + 2)
				end, 16)
			end)
		end
	end

	t.test("ReadsWithYou: a head leans in from the right, and its finger rests on a lever that nobody has pulled", function()
		local pointed = {}
		for seed = 1, 12 do
			local s = atMap({ seed = seed })
			s.root.Marks.lever_study:SetAttribute("Turned", true)
			local reel = ReadsWithYou.begin(s.w)
			Stage.run(s, reel, 1.6)
			assert(s.said.Breath and s.said.Breath.where == "right" and #shadowsOf(s) == 0, "it is there before the breath")
			Stage.run(s, reel, 1.7)
			assert(darkAt(shadowsOf(s), Vector2.new(930, 170)) > 0.25, "no head is over the sheet")
			assert(darkAt(shadowsOf(s), Vector2.new(560, 170)) == 0)
			Stage.run(s, reel, 1.7)
			local at = pointsAt(s)
			assert(at and s.said.Tick, "it points at nothing")
			pointed[at] = (pointed[at] or 0) + 1
			Stage.close(s)
		end
		assert(pointed.lever_ossuary and not pointed.lever_study and not pointed.gate and not pointed.here, "it points wrong")
	end)

	t.test("ReadsWithYou: one lever is left: that one; none: the gate; nobody knows of any: no hand", function()
		for _, last in { "lever_ossuary", "lever_study", "lever_gaol", "gate" } do
			local s = atMap({})
			for _, lever in s.root.Marks:GetChildren() do
				lever:SetAttribute("Turned", lever.Name ~= last)
			end
			local reel = ReadsWithYou.begin(s.w)
			Stage.run(s, reel, 5)
			assert(pointsAt(s) == last, ("it points at %s, not at %s"):format(tostring(pointsAt(s)), last))
			Stage.close(s)
		end
		local s = atMap({})
		s.root.Marks.lever_gaol:Destroy()
		s.root.Marks.lever_study:SetAttribute("Turned", true)
		s.root.Marks.lever_ossuary:SetAttribute("Turned", true)
		local reel = ReadsWithYou.begin(s.w)
		Stage.run(s, reel, 5)
		assert(#shadowsOf(s) == 1 and not s.said.Tick, "it says what nobody knows")
		Stage.close(s)
	end)

	t.test("ReadsWithYou: it turns its face to them and opens its mouth, and the map can be read all the time", function()
		for _, seen in { 0, 2 } do
			local s = atMap({ seen = seen, seed = 3 })
			s.root.Marks.lever_study:SetAttribute("Turned", true)
			s.root.Marks.lever_gaol:SetAttribute("Turned", true)
			local reel = ReadsWithYou.begin(s.w)
			local time, darkest, widest = 0, 0, 0
			while Stage.run(s, reel, 0.5) == math.huge do
				time += 0.5
				local dark, wide = cover(s)
				darkest, widest = math.max(darkest, dark), math.max(widest, wide)
				if seen == 0 and time == 6.5 then
					-- (between its lips there is light, and under them its chin)
					local all, holes = shadowsOf(s), 0
					for y = 200, 380, 4 do
						holes += if darkAt(all, Vector2.new(905, y)) < 0.05 and darkAt(all, Vector2.new(905, y + 60)) > 0.2 then 1 else 0
					end
					assert(s.said.Neck and s.said.BreathIn and holes > 2, "its mouth is shut")
				end
			end
			assert(darkest > 0.3 and darkest < 0.45, ("it is %.2f dark"):format(darkest))
			assert(widest > 0.1 and widest < 0.34, ("it lies over %.2f of the sheet"):format(widest))
			assert(time > 7 and time < 10 and s.said.BareStep.where == "behind")
			Stage.close(s)
		end
	end)

	t.test("ReadsWithYou: who puts the map down finds nobody, and the light comes again", function()
		local s = atMap({})
		local reel = ReadsWithYou.begin(s.w)
		Stage.run(s, reel, 5)
		assert(#shadowsOf(s) == 2 and s.w.dark.share() < 0.6 and s.hush[#s.hush] == true)
		s.reading, s.all = nil, {}
		Stage.run(s, reel, 0.3)
		assert(#shadowsOf(s) == 0 and s.hush[#s.hush] == false, "it is there still")
		assert(Stage.run(s, reel, 2) < 1.5, "it does not end")
		Stage.run(s, nil, 1.3)
		assert(s.w.dark.share() > 0.99, "the light does not come")
		assert(#s.all == 0 and #s.bodies == 0 and not s.sheet:FindFirstChild("ShadowOnMap"))
		Stage.close(s)
	end)

	t.test("ReadsWithYou: the third time the finger lies there already, and goes to where they stand", function()
		local s = atMap({ seen = 2 })
		s.root.Marks.lever_ossuary:SetAttribute("Turned", true)
		s.root.Marks.lever_gaol:SetAttribute("Turned", true)
		local reel = ReadsWithYou.begin(s.w)
		Stage.run(s, reel, 0.05)
		assert(pointsAt(s) == "lever_study", "it does not lie there")
		Stage.run(s, reel, 4.3)
		assert(pointsAt(s) == "here", "it does not come to them")
		-- the open hand reaches beyond the place, and then it is a fist upon it
		Stage.run(s, reel, 2.1)
		local beyond = PLACES.here - (ELBOW - PLACES.here).Unit * 110
		assert(darkAt(shadowsOf(s), beyond) > 0.2, "it does not open over them")
		Stage.run(s, reel, 0.8)
		assert(darkAt(shadowsOf(s), beyond) < 0.05 and darkAt(shadowsOf(s), PLACES.here) > 0.2 and s.said.Neck, "it does not clench")
		Stage.close(s)

		-- they are looking at the sheet already: it grows out of it
		local s2 = atMap({ seen = 2 })
		local reel2 = ReadsWithYou.begin(s2.w, { which = 2, late = true })
		Stage.run(s2, reel2, 0.1)
		assert(cover(s2) < 0.05, "it leaps upon the sheet")
		Stage.run(s2, reel2, 1.4)
		assert(cover(s2) > 0.3 and pointsAt(s2))
		Stage.close(s2)
	end)

	t.test("ReadsWithYou: when the map goes down half of somebody stands at the nearer corner of the pier, and goes when it was seen", function()
		for _, aside in { -1.1, 1.1 } do
			for _, before in { 2.6, 4.5, 8 } do
				local s = atMap({ seen = 1, at = Vector3.new(before, FLOOR, aside) })
				local reel = ReadsWithYou.begin(s.w)
				Stage.run(s, reel, 3)
				assert(not inUse(s) and s.said.Breath and s.said.Breath.where == "left" and s.dims == 0, "it is there while they read")
				s.reading = nil
				Stage.run(s, reel, 0.1)
				local b = inUse(s)
				assert(b, "nobody is there when the sheet goes down")
				local head = s.Shades.head(b)
				local to = head - s.eye().Position
				assert(head.Z * aside > 0 and math.abs(head.Z) > HALF, "it stands at the farther corner")
				assert(not s.cast(s.eye().Position, to), "they do not see its face")
				assert(math.deg(s.look:Angle(to.Unit)) < 45 and to.Magnitude > 2.2, "it is not in the picture")
				assert(s.cast(s.eye().Position, to - Vector3.new(0, 0, math.sign(aside) * 1.6)), "nothing hides the other half of it")
				assert(b.at.LookVector:Dot(-flat(to).Unit) > 0.98 and b.stare == 1, "it does not look at them")
				Stage.run(s, reel, 0.5)
				assert(inUse(s) and not s.said.BlowSoft, "it goes before they have seen it")
				Stage.run(s, reel, 0.8)
				assert(not inUse(s) and s.said.BlowSoft and s.w.dark.share() < 0.6, "it stays")
				Stage.run(s, reel, 2.2)
				assert(s.said.ScratchOne and s.said.ScratchOne.where.Z * aside < 0, "nothing is heard on the other side")
				Stage.close(s)
			end
		end
	end)

	t.test("ReadsWithYou: who comes toward it finds nobody; who has turned away hears nothing until they look round", function()
		local s = atMap({ seen = 1, at = Vector3.new(4.5, FLOOR, 1.1) })
		local reel = ReadsWithYou.begin(s.w)
		Stage.run(s, reel, 1)
		s.reading, s.walk = nil, 14
		s.look = toward(250)
		local long = Stage.run(s, reel, 4)
		assert(long < 4 and s.said.BlowSoft and not inUse(s), ("it is over after %.2f s"):format(long))
		assert(s.t - s.said.BlowSoft.t > long - 0.5, ("it waits for them: %.2f s"):format(long - (s.t - s.said.BlowSoft.t)))
		assert(s.nearest > 1.6, ("it waits until they are %.1f from it"):format(s.nearest))
		Stage.close(s)

		local s2 = atMap({ seen = 1 })
		local reel2 = ReadsWithYou.begin(s2.w)
		Stage.run(s2, reel2, 1)
		s2.reading, s2.look, s2.all = nil, toward(90), {}
		Stage.run(s2, reel2, 5)
		assert(inUse(s2) and not s2.said.BlowSoft and s2.dims == 0, "it does not wait")
		s2.look = toward(270)
		Stage.run(s2, reel2, 1.2)
		assert(not inUse(s2) and s2.said.BlowSoft and s2.dims == 1)
		Stage.close(s2)

		local s3 = atMap({ seen = 1 })
		local reel3 = ReadsWithYou.begin(s3.w)
		Stage.run(s3, reel3, 1)
		s3.reading, s3.look = nil, toward(90)
		Stage.run(s3, reel3, 8.5)
		assert(not inUse(s3) and not s3.said.BlowSoft and s3.dims == 0, "it goes with a noise that nobody asked for")
		Stage.close(s3)
	end)

	t.test("ReadsWithYou: if the map is down already it comes in a breath of dark", function()
		local s = atMap({ seen = 1 })
		s.reading = nil
		local reel = ReadsWithYou.begin(s.w)
		local lit = 1
		Stage.run(s, reel, 0.4, function()
			if not inUse(s) then
				lit = s.w.dark.share()
			end
		end)
		assert(inUse(s) and lit < 0.12, ("it comes while it is %.2f light"):format(lit))
		Stage.run(s, reel, 0.4)
		assert(s.w.dark.share() > 0.5 and inUse(s), "they do not see it")
		Stage.close(s)
	end)

	t.test("ReadsWithYou: without a pier, too far from it or too near, beside a friend, or with no map it lets it be", function()
		local function none(why: string, options: any, with: ((s: any) -> ())?)
			for _, open in { true, false } do
				options.seen = 1
				local s = atMap(table.clone(options))
				s.reading = if open then "" else nil
				if with then
					with(s)
				end
				assert(ReadsWithYou.begin(s.w) == nil, "it comes " .. why)
				assert(#s.hush == 0 and #s.bodies == 0 and #s.all == 0 and s.dims == 0, "it has touched something " .. why)
				Stage.close(s)
			end
		end
		none("on a wall", { solids = { { Vector3.new(-4.1, FLOOR, 16), Vector3.new(-0.04, FLOOR + 12, -16) } } })
		none("far from it", { at = Vector3.new(11, FLOOR, 0) })
		none("too near", { at = Vector3.new(1.8, FLOOR, 0) })
		none("where friends stand", {}, function(s)
			s.others = { Vector3.new(-1.5, FLOOR + 3, 3), Vector3.new(-1.5, FLOOR + 3, -3) }
		end)
		none("without the map", {}, function(s)
			s.root.Marks.map:Destroy()
		end)
		-- and nothing falls upon a sheet they do not hold
		local s = atMap({})
		s.reading = nil
		assert(ReadsWithYou.begin(s.w) == nil and #s.hush == 0)
		Stage.close(s)
	end)

	t.test("ReadsWithYou: the first look at the map is honest, and so is one soon after another", function()
		local s = atMap({ seed = 61 })
		s.w.visit = 4001
		-- asked five times a second, as in the game: what comes in `seconds`
		local function ask(open: boolean, seconds: number): any
			s.reading = if open then "" else nil
			for _ = 1, math.round(seconds * 5) do
				s.t += 0.2
				local spot = ReadsWithYou.spot(s.w)
				if spot then
					return spot
				end
			end
			return nil
		end
		assert(not ask(false, 2) and not ask(true, 6), "the first look is not honest")
		assert(not ask(false, 10) and not ask(true, 6), "one follows at the heels of another")
		assert(not ask(false, 30))
		local spot = ask(true, 6)
		assert(spot and spot.key == "map2" and spot.which == 0 and not spot.late, "the second look is honest too")
		assert(not ask(true, 6) and not ask(false, 60), "it comes when no map was opened")
		-- another sheet than the map
		s.reading = "a letter"
		for _ = 1, 20 do
			s.t += 0.2
			assert(ReadsWithYou.spot(s.w) == nil, "it reads letters too")
		end
		-- the finger; and if nobody asked while it was opened it is told so
		assert(not ask(false, 2))
		s.w.seen = 2
		s.t += 1.2
		spot = ask(true, 0.2)
		assert(spot and spot.key == "map3" and spot.which == 2 and spot.late, "it does not know that it is late")
		Stage.close(s)
	end)

	t.test("ReadsWithYou: behind the pier it stands only when they have read, and at the moment its row lets it", function()
		local s = atMap({ seen = 1, seed = 62 })
		s.w.visit = 4002
		local opened = 0
		local function look(seconds: number): (any, number)
			s.t += 50
			s.reading = nil
			ReadsWithYou.spot(s.w)
			s.reading, opened = "", s.t
			for _ = 1, math.round((seconds + 1) * 5) do
				s.t += 0.2
				s.reading = if s.t - opened <= seconds then "" else nil
				local spot = ReadsWithYou.spot(s.w)
				if spot then
					return spot, s.t - opened
				end
			end
			return nil, 0
		end
		assert(look(4) == nil, "the first look")
		assert(look(1.6) == nil, "they have hardly looked at it")
		local spot, when = look(5)
		local through = Config.get("Frights").Areas.tombs.Kinds.reads.Through
		assert(spot and spot.which == 1 and spot.key == "map3")
		if table.find(through, "panel") then
			assert(s.reading == "" and when >= 2.5 and when < 3, ("it asks after %.1f s"):format(when))
		else
			assert(s.reading == nil and when > 5 and when < 5.5, ("it asks after %.1f s"):format(when))
		end
		Stage.close(s)
	end)
end
