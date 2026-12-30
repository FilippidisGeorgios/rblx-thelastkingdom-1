--!strict
--[[
	FrightsH.spec
	The frights of family H, the wood, second half: WatchTrees, SomebodyHome, TiredEyes, Crowns (Shared/Fear/Frights). What holds for
	all of them is asked by `Stage.rules`; the rest here is what each one is FOR: that the wood looks back when a fire catches and is
	afraid of him; that somebody knocks in an empty shed and nobody is there; that eyes that have held him too long shut only when the
	server lets him go; that a tree shakes where he really passes, and never where he is not.

	Location: TestService.Tests.FrightsH.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Fear = ReplicatedStorage.Shared.Fear
local Dark = require(Fear.Dark)
local Reel = require(Fear.Reel)
local Crowns = require(Fear.Frights.Crowns) :: any
local SomebodyHome = require(Fear.Frights.SomebodyHome) :: any
local TiredEyes = require(Fear.Frights.TiredEyes) :: any
local WatchTrees = require(Fear.Frights.WatchTrees) :: any
local Sight = require(ReplicatedStorage.Shared.World.Sight)
local HuntsmanBrain = require(ServerScriptService.Server.Domain.HuntsmanBrain) :: any
local Pace = require(ServerScriptService.Server.Domain.Pace)
local Forest: any = require(ReplicatedStorage.Config.Forest)
local Stage = require(script.Parent.FrightStage)

local FLOOR = 2 -- the ground of the wood

-- A direction on the level, `degrees` to the right of -Z.
local function toward(degrees: number): Vector3
	return (CFrame.Angles(0, math.rad(-degrees), 0)).LookVector
end

local function flat(v: Vector3): Vector3
	return v * Vector3.new(1, 0, 1)
end

-- A wide hollow under the open sky, as the wood is.
local function wood(options: any?): any
	local o: any = options or {}
	o.area = "wood"
	o.at = o.at or Vector3.new(0, FLOOR, 0)
	o.hollows = o.hollows or { { Vector3.new(-90, FLOOR, -90), Vector3.new(90, 60, 90) } }
	return Stage.new(o)
end

local function standing(s: any): { any }
	local all = {}
	for _, b in s.bodies do
		if b.used then
			table.insert(all, b)
		end
	end
	return all
end

-- Somebody who does one thing after the other: goes to a place (and looks where they go), stands, looks at something. What they are
-- at is kept with the stage, for `Stage.rules` makes many of them.
type Deed = (s: any, since: number) -> boolean -- true: that is done
local function go(x: number, z: number, speed: number?): Deed
	return function(s)
		local d = Vector3.new(x, 0, z) - flat(s.feet)
		if d.Magnitude < 0.4 then
			s.walk = 0
			return true
		end
		s.look, s.walk = d.Unit, speed or 9
		return false
	end
end
local function stand(seconds: number): Deed
	return function(_, since)
		return since >= seconds
	end
end
local function lookAt(at: Vector3): Deed
	return function(s)
		s.look = (at - s.eye().Position).Unit
		return true
	end
end
local function look(x: number, y: number, z: number): Deed
	return lookAt(Vector3.new(x, y, z))
end
local function till(most: number, test: (s: any) -> boolean): Deed
	return function(s, since)
		return since >= most or test(s)
	end
end
local function doing(deeds: { Deed }): (any, number) -> ()
	return function(s, time)
		local plan = s.plan
		if not plan then
			plan = { at = 1, from = time }
			s.plan = plan
		end
		while deeds[plan.at] and deeds[plan.at](s, time - plan.from) do
			plan.at += 1
			plan.from = time
		end
	end
end

return function(t: any)
	--======================================================================
	-- WatchTrees
	--======================================================================
	local FIRE = Vector3.new(0, 7.4, -7)
	local function atFire(options: any?): any
		local s = wood(options)
		local mark = Stage.put(s, "Marks.Fire_orchard", CFrame.new(FIRE))
		mark:SetAttribute("Catches", true)
		s.mark = mark
		return s
	end
	-- (as the server does it: it catches for five seconds, and then it burns)
	local function burning(each: ((any, number) -> ())?): (any, number) -> ()
		return function(s: any, time: number)
			if time >= 5 and s.mark:GetAttribute("Catches") then
				s.mark:SetAttribute("Catches", nil)
				s.mark:SetAttribute("Burns", true)
			end
			if each then
				each(s, time)
			end
		end
	end
	-- the pairs that are open just now: where each of them is (of a head that is turned aside only one eye may be seen)
	local function openEyes(s: any): { Vector3 }
		local ones: { BasePart } = {}
		for _, d in s.root:GetChildren() do
			if d.Name == "Eye" then
				table.insert(ones, d)
			end
		end
		local all = {}
		for i = 1, #ones - 1, 2 do
			if math.min(ones[i].Transparency, ones[i + 1].Transparency) < 0.5 then
				table.insert(all, (ones[i].Position + ones[i + 1].Position) / 2)
			end
		end
		return all
	end
	local function nearestEyes(s: any): number
		local least = math.huge
		for _, at in openEyes(s) do
			least = math.min(least, flat(at - s.feet).Magnitude)
		end
		return least
	end

	local DOES: { [string]: ((any, number) -> ())? } = {
		["they stand still"] = nil,
		["they look about"] = function(s, time)
			s.look = toward(time * 75)
		end,
		["they turn to and fro"] = function(s, time)
			s.look = toward(if time % 1.6 < 0.8 then 0 else 150)
		end,
		["they run off"] = function(s, time)
			s.look = toward(160)
			s.walk = if time > 2 then 16 else 0
		end,
	}
	for _, how in { "they stand still", "they look about", "they turn to and fro", "they run off" } do
		for seen = 0, 3 do
			for _, near in { true, false } do
				t.test(("WatchTrees, seen %d times: the rules, %s, he is %s"):format(seen, how, if near then "near" else "away"), function()
					Stage.rules("WatchTrees", function(calm)
						local s = atFire({ calm = calm, seen = seen, seed = seen * 3 + 5 })
						if near then
							s.hunterAt, s.hunterFar = Vector3.new(42, FLOOR, -20), 45
						end
						return s, function()
							return WatchTrees.begin(s.w, WatchTrees.spot(s.w))
						end
					end, burning(DOES[how]), 10)
				end)
			end
		end
	end

	t.test("WatchTrees comes at a fire that is catching, and nowhere else", function()
		local s = atFire()
		local spot = WatchTrees.spot(s.w)
		assert(spot and spot.key == "Fire_orchard", "it does not know its fire")
		s.feet = Vector3.new(0, FLOOR, 20)
		assert(WatchTrees.spot(s.w) == nil, "from so far off")
		s.feet = Vector3.new(0, FLOOR, 0)
		s.mark:SetAttribute("Catches", nil)
		assert(WatchTrees.spot(s.w) == nil, "a fire that only stands there")
		s.mark:SetAttribute("Burns", true)
		assert(WatchTrees.spot(s.w) == nil, "a fire that burns")
		Stage.close(s)
	end)

	t.test("WatchTrees: where he is himself there are no eyes", function()
		local s = atFire()
		s.hunterAt, s.hunterFar = FIRE + Vector3.new(14, -5.4, 0), 16
		assert(WatchTrees.spot(s.w) == nil, "he stands at the fire")
		-- (and he comes while they look: those near him go out)
		s.hunterAt, s.hunterFar = Vector3.new(60, FLOOR, -7), 60
		local reel = WatchTrees.begin(s.w, WatchTrees.spot(s.w))
		Stage.run(s, reel, 5.6, burning(function(_, time)
			s.hunterAt = Vector3.new(60 - math.max(0, time - 1.5) * 20, FLOOR, -7)
			for _, at in openEyes(s) do
				-- (0.3 s: a lid needs its time)
				if time > 2 then
					assert(flat(at - (s.hunterAt + Vector3.new(6, 0, 0))).Magnitude > 10, "one that is not afraid of him")
				end
			end
		end))
		Stage.close(s)
	end)

	t.test("WatchTrees without a fire, and in a hollow without ground: it lets be", function()
		local s = wood()
		local n = #s.root:GetDescendants()
		assert(WatchTrees.spot(s.w) == nil and WatchTrees.begin(s.w) == nil, "there is no fire")
		assert(#s.root:GetDescendants() == n and #s.all == 0, "it has touched something")
		Stage.close(s)
	end)

	t.test("WatchTrees, the first time: more and more, far off; one gets up; and then they run from him", function()
		local s = atFire({ seed = 3 })
		s.hunterAt, s.hunterFar = Vector3.new(42, FLOOR, -20), 45
		local reel = WatchTrees.begin(s.w, WatchTrees.spot(s.w))
		local first, most, up, turned = nil :: number?, 0, false, false
		Stage.run(s, reel, 7, burning(function(_, time)
			local n = #openEyes(s)
			if n > 0 and not first then
				first = time
			end
			most = math.max(most, n)
			assert(nearestEyes(s) > 12, "one is too near") -- (a head that is bent forward is before its feet)
			for _, b in standing(s) do
				assert(flat(b.at.Position - s.feet).Magnitude > 13.5, "a body so near")
				if time > 2 and time < 2.9 and b.bow < 5 then
					up = true
				end
				if time > 3.15 and time < 3.3 then
					turned = turned or b.at.LookVector:Dot(flat(s.hunterAt - b.at.Position).Unit) > 0.8
				end
			end
			if time > 1 and time < 1.4 then
				assert(n <= 4, "they come all at once")
			elseif time > 4.3 then
				assert(n == 0, "some are still there, and he is coming")
			end
		end))
		assert(first and first > 0.4 and first < 0.8, "the first pair opened at " .. tostring(first))
		assert(most >= 14, ("only %d pairs"):format(most))
		assert(up, "nobody got up")
		assert(turned, "no head turned to him")
		assert(s.dims == 0 and s.jolts == 0, "the first time the light does not fail")
		Stage.close(s)
	end)

	t.test("WatchTrees, the first time, he is away: all four get up and stay until it burns", function()
		local s = atFire({ seed = 3 })
		local reel = WatchTrees.begin(s.w, WatchTrees.spot(s.w))
		local low = 0
		Stage.run(s, reel, 7, burning(function(_, time)
			if time > 1.5 and time < 1.6 then
				for _, b in standing(s) do
					if b.bow > 40 then
						low += 1
					end
				end
			elseif time > 4.75 and time < 4.95 then
				assert(#standing(s) >= 3, "they are gone already")
				for _, b in standing(s) do
					assert(b.bow < 6 and not b.trip, "one still crouches, or runs")
				end
			end
		end))
		assert(low > 0, "nobody crouched")
		assert(#standing(s) == 0 and #openEyes(s) == 0, "the light has not driven them off")
		Stage.close(s)
	end)

	t.test("WatchTrees, the second time: whatever is let out of sight is nearer when they look again", function()
		local s = atFire({ seed = 4, seen = 1 })
		local reel = WatchTrees.begin(s.w, WatchTrees.spot(s.w))
		local far = {}
		Stage.run(s, reel, 3.05, burning(function(_, time)
			s.look = toward(if time % 0.8 < 0.4 then 0 else 180)
			local at = nearestEyes(s)
			assert(at > 13.5, "one is too near while there is light")
			if at < math.huge then
				table.insert(far, at)
			end
		end))
		assert(far[#far] < far[1] - 1.5, ("they stay where they are: %.1f, then %.1f"):format(far[1], far[#far]))
		Stage.close(s)
	end)

	t.test("WatchTrees, the second time: black, and when it burns they stand there; then nobody", function()
		local s = atFire({ seed = 4, seen = 1 })
		local reel = WatchTrees.begin(s.w, WatchTrees.spot(s.w))
		local lit, before, face = 0, 0, math.huge
		Stage.run(s, reel, 9, burning(function(_, time)
			local share = Dark.share()
			local all = standing(s)
			for _, b in all do
				local at = (s.Shades.head(b) - s.eye().Position).Magnitude
				if share > 0.5 then
					lit = math.max(lit, #all)
					if b.name == "dead_guard" then
						face = math.min(face, at)
						assert(s.eye().LookVector:Dot((s.Shades.head(b) - s.eye().Position).Unit) > 0.9, "its face is not before theirs")
					end
				end
				if time < 5 then
					before = math.max(before, share)
				end
			end
			if time > 5.75 then
				assert(#all == 0, "somebody is still there")
			end
		end))
		assert(before < 0.1, "they were seen coming")
		assert(lit >= 3, ("only %d stood there"):format(lit))
		assert(face < 1.4, "its face did not come near")
		assert(s.jolts > 0 and s.said.Cry and s.said.Blow, "it does not strike")
		Stage.close(s)
	end)

	t.test("WatchTrees, the third time: nothing, nothing; then a whole ring, which comes, and nobody", function()
		local s = atFire({ seed = 4, seen = 2 })
		local reel = WatchTrees.begin(s.w, WatchTrees.spot(s.w))
		local ring, sides, near = 0, {}, math.huge
		Stage.run(s, reel, 9, burning(function(_, time)
			local eyes = openEyes(s)
			if time < 2.6 then
				assert(#eyes == 0, "an eye, too soon")
			elseif time > 3.2 and time < 3.4 then
				ring = math.max(ring, #eyes)
				for _, at in eyes do
					local d = at - s.feet
					sides[math.floor((math.deg(math.atan2(d.X, d.Z)) + 180) / 90)] = true
				end
			elseif time > 5.15 then
				assert(#eyes == 0 and #standing(s) == 0, "somebody is still there")
			end
			near = math.min(near, nearestEyes(s))
			assert(Dark.share() < 0.12 or nearestEyes(s) > 9, "the ring is close, and it is light")
		end))
		assert(ring >= 14, ("a ring of %d"):format(ring))
		assert(sides[0] and sides[1] and sides[2] and sides[3], "it is not closed")
		assert(near < 6, ("it has not come: %.1f"):format(near))
		assert(s.said.Breath, "nobody breathes")
		Stage.close(s)
	end)

	t.test("WatchTrees, less motion: no light fails, nobody comes near", function()
		for seen = 1, 2 do
			local s = atFire({ seed = 4, seen = seen, calm = true })
			local reel = WatchTrees.begin(s.w, WatchTrees.spot(s.w))
			Stage.run(s, reel, 9, burning(function()
				assert(nearestEyes(s) > 13.5, "they come")
			end))
			assert(s.dims == 0, "the light fails")
			assert(#standing(s) == 0 and s.nearest > 13, "a body")
			Stage.close(s)
		end
	end)

	t.test("WatchTrees: a fire that never burns, and one that burns at once", function()
		for seen = 0, 2 do
			local s = atFire({ seen = seen })
			local long = Stage.run(s, WatchTrees.begin(s.w, WatchTrees.spot(s.w)), 12)
			assert(long < 11, "it waits for ever")
			Stage.close(s)
			for _, when in { 0.1, 1.3, 3.6, 4.45 } do
				local s2 = atFire({ seen = seen })
				local over = Stage.run(s2, WatchTrees.begin(s2.w, WatchTrees.spot(s2.w)), 12, function(_, time)
					if time >= when then
						s2.mark:SetAttribute("Catches", nil)
					end
				end)
				assert(over < when + 3.5, "it goes on although it burns")
				assert(#standing(s2) == 0 and #openEyes(s2) == 0 and #s2.refused == 0, "something is left")
				Stage.close(s2)
			end
		end
	end)

	--======================================================================
	-- SomebodyHome
	--======================================================================
	-- The shed stands in the middle, its doorway toward -Z; they come from behind it, as in the orchard.
	local function box(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number): { Vector3 }
		return { Vector3.new(x1, FLOOR + y1, z1), Vector3.new(x2, FLOOR + y2, z2) }
	end
	local BOARDS = {
		box(-3.75, 0, -3.25, -3.25, 6, 3.25), -- its two sides
		box(3.25, 0, -3.25, 3.75, 6, 3.25),
		box(-3.75, 0, 2.75, 3.75, 6, 3.25), -- its back
		box(-3.75, 0, -3.25, -2.1, 6, -2.75), -- two posts, and the timber over them
		box(2.1, 0, -3.25, 3.75, 6, -2.75),
		box(-2.1, 5.2, -3.25, 2.1, 6, -2.75),
		box(-3.9, 6, -3.4, 3.9, 6.4, 3.4),
	}
	local function shed(options: any?): any
		local o: any = options or {}
		o.at = o.at or Vector3.new(3, FLOOR, 25)
		o.solids = BOARDS
		local s = wood(o)
		Stage.put(s, "Places.Orchard.OrchardShed.Floor", CFrame.new(0, FLOOR + 0.2, 0), Vector3.new(7, 0.4, 6))
		return s
	end
	local function atHome(s: any): any
		return SomebodyHome.begin(s.w, SomebodyHome.spot(s.w))
	end
	local function inShed(p: Vector3): boolean
		return math.abs(p.X) < 3.3 and math.abs(p.Z) < 3
	end
	local function lit(s: any): boolean
		for _, g in s.glows do
			if g.on then
				return true
			end
		end
		return false
	end
	-- how many of one sound there were, and where the last ones came from
	local function heard(s: any, name: string, since: number?): { any }
		local all = {}
		for _, one in s.all do
			if one.name == name and one.t >= (since or 0) then
				table.insert(all, one)
			end
		end
		return all
	end
	local function light(s: any, dark_: { [any]: boolean }?): number -- of the lines between the boards: how many of them are bright
		local n = 0
		for _, d in s.root:GetChildren() do
			if d.Name == "Gap" then
				if d.Transparency < 0.5 then
					n += 1
				elseif dark_ then
					dark_[d] = true
				end
			end
		end
		return n
	end
	local dark = function(s: any): boolean
		return not lit(s)
	end
	local WICK = Vector3.new(0.9, FLOOR + 1, 2.4)
	local DOORWAY = Vector3.new(0, FLOOR + 4.8, -3.4)
	local ROUND = { go(5.8, 9), look(0, FLOOR + 3, 3), till(12, dark), stand(0.6), go(6.6, 1), go(6, -6), go(0, -5.6), go(0.8, 0.6) }
	local function after(first: { Deed }, more: { Deed }): { Deed }
		local all = table.clone(first)
		for _, d in more do
			table.insert(all, d)
		end
		return all
	end
	-- what they may do, and how it goes with each of the four times
	local VISITS: { { any } } = {
		{ "they go in, and look out of the doorway, and go", { 0, 1, 2, 3 }, doing(after(ROUND, {
			lookAt(WICK), stand(2.4), lookAt(DOORWAY), stand(12), go(0, -5), go(-2, -7.5), lookAt(Vector3.new(0, FLOOR + 4, 0)), stand(8), go(-8, -20),
		})) },
		{ "they go in, and never turn round", { 0, 1, 2 }, doing(after(ROUND, { lookAt(WICK), stand(40) })) },
		{ "they turn to and fro in there", { 0, 1, 2 }, doing(after(ROUND, { function(s, since)
			s.look = toward(since * 170)
			return since > 14
		end, go(0, -5), go(0, -9), lookAt(Vector3.new(0, FLOOR + 4, 0)), stand(20) })) },
		{ "they run in, and out again", { 0, 1, 2 }, doing({ go(6, 4, 17), go(5, -5.5, 17), go(0, -5, 17), go(0, 1, 17), stand(0.3), go(0, -6, 17), go(9, -12, 17), go(30, 20, 17), stand(20) }) },
		{ "they go by", { 0, 1 }, doing({ go(8, 6), go(12, -2), go(20, -30), stand(20) }) },
		{ "they look at it from the way", { 0, 1 }, doing({ go(6, 14), look(0, FLOOR + 3, 3), stand(60) }) },
		{ "they stand close at the doorway and do not go in", { 0, 1 }, doing(after({ go(7, 4), go(6, -7), go(0, -5) }, { lookAt(Vector3.new(0, FLOOR + 4, 0)), stand(60) })) },
	}
	for _, visit in VISITS do
		for _, seen in visit[2] do
			t.test(("SomebodyHome, seen %d times: the rules, %s"):format(seen, visit[1]), function()
				Stage.rules("SomebodyHome", function(calm)
					local s = shed({ calm = calm, seen = seen, seed = seen * 7 + 2, at = if seen == 2 then Vector3.new(0.8, FLOOR, 0.6) else nil })
					return s, function()
						return atHome(s)
					end
				end, visit[3], 62)
			end)
		end
	end

	t.test("SomebodyHome comes at the shed, and nowhere else", function()
		local s = shed()
		local spot = SomebodyHome.spot(s.w)
		assert(spot and spot.key == "home", "it does not know its shed")
		s.feet = Vector3.new(3, FLOOR, 38)
		assert(SomebodyHome.spot(s.w) == nil and SomebodyHome.waits(s.w), "from far off it only waits")
		s.feet = Vector3.new(3, FLOOR, 70)
		assert(not SomebodyHome.waits(s.w), "it waits for somebody who is not there")
		s.feet = Vector3.new(3, FLOOR, 12)
		s.w.seen = 2
		assert(SomebodyHome.spot(s.w) == nil, "on the roof it comes only when they are inside")
		s.feet = Vector3.new(0.5, FLOOR, 0)
		assert(SomebodyHome.spot(s.w), "they are inside")
		s.w.seen = 0
		s.others = { Vector3.new(-1, FLOOR, 1) }
		assert(atHome(s) == nil, "a friend stands in there")
		assert(#s.all == 0 and #standing(s) == 0, "it has touched something")
		Stage.close(s)
		-- (the place has not come yet, or there is none)
		local empty = wood()
		local n = #empty.root:GetDescendants()
		assert(SomebodyHome.spot(empty.w) == nil and not SomebodyHome.waits(empty.w) and SomebodyHome.begin(empty.w) == nil, "there is no shed")
		assert(#empty.root:GetDescendants() == n, "it has touched something")
		Stage.close(empty)
	end)

	t.test("SomebodyHome, the first time: light between the boards, and somebody passes behind it; three knocks, dark", function()
		local s = shed({ seed = 3 })
		local reel = atHome(s)
		local most, walked = 0, 0
		local hidden: { [any]: boolean } = {}
		local was: Vector3? = nil
		Stage.run(s, reel, 14, function(_, time)
			doing({ go(5.8, 9), look(0, FLOOR + 3, 3), stand(60) })(s, time)
			local all = standing(s)
			if #heard(s, "KnockWood") == 0 and time > 0.5 then
				assert(lit(s) and #all == 1, "nobody is at home")
				local at = all[1].at.Position
				assert(inShed(at), "he goes through the wall")
				if was then
					walked += flat(at - was).Magnitude
				end
				was = at
				most = math.max(most, light(s, hidden))
				assert(light(s) > most / 2, "all the light goes")
			end
			if #heard(s, "KnockWood") >= 3 and s.t - heard(s, "KnockWood")[3].t > 0.25 then
				assert(dark(s) and light(s) == 0 and #all == 0, "the light is out, and somebody is still there")
			end
		end)
		local passed = 0
		for _ in hidden do
			passed += 1
		end
		assert(most >= 9 and passed >= 3, ("he passes behind %d of %d lines"):format(passed, most))
		assert(walked > 3, ("he does not walk about: %.1f"):format(walked))
		local knocks = heard(s, "KnockWood")
		assert(#knocks == 3, ("%d knocks"):format(#knocks))
		for i, one in knocks do
			assert(one.where.Z > 2 and one.where.Z < 3.3 and math.abs(one.where.X) < 3.3, "it does not knock on their side")
			assert(i == 1 or math.abs(one.t - knocks[i - 1].t - 0.6) < 0.05, "it does not knock in time")
		end
		Stage.close(s)
	end)

	t.test("SomebodyHome: behind the boards it goes with them, and stands still when they do, one step too late", function()
		local s = shed({ seed = 3 })
		local steps, stood = 0, nil :: number?
		local plan = doing({ go(5.8, 9), look(0, FLOOR + 3, 3), till(12, dark), stand(0.5), function()
			stood = nil
			return true
		end, go(5.6, 2), go(5.4, -2.6), function()
			stood = s.t
			return true
		end, stand(30) })
		s.w.onStep(function()
			steps += 1
		end)
		local reel = atHome(s)
		Stage.run(s, reel, 17, plan)
		local feet = heard(s, "BareStep")
		assert(#feet >= 3 and #feet <= steps + 1, ("%d steps with theirs"):format(#feet))
		for _, one in feet do
			assert(inShed(one.where), "a step that is not in the shed")
			assert(one.share <= 0.6, "so loud")
		end
		local late = 0
		for _, one in feet do
			if one.t > (stood :: number) + 0.15 then
				late += 1
			end
		end
		assert(late == 1, ("%d steps after theirs"):format(late))
		Stage.close(s)
	end)

	-- (inside from the first moment: `begin` finds them there)
	local INSIDE = Vector3.new(0.8, FLOOR, 0.6)
	local function seesHead(s: any, b: any): boolean
		local eye = s.eye().Position
		local d = s.Shades.head(b) - eye
		return s.eye().LookVector:Dot(d.Unit) > 0.6 and s.cast(eye, d * 0.98) == nil
	end

	t.test("SomebodyHome, the first time, inside: from outside it knocks beside them, goes to the doorway, and looks round it", function()
		local s = shed({ at = INSIDE, look = Vector3.new(0, 0, 1) })
		local reel = atHome(s)
		local plan = doing({ lookAt(WICK), stand(6.4), lookAt(DOORWAY), stand(60) })
		local came, hidden, seen, away = nil :: number?, 0, 0, nil :: number?
		Stage.run(s, reel, 16, function(_, time)
			plan(s, time)
			local b = standing(s)[1]
			if time < 7.9 then
				assert(not b, "somebody is there already")
			end
			if b then
				came = came or time
				local at = time - (came :: number)
				assert(not inShed(s.Shades.head(b)) and s.Shades.head(b).Z < -3, "it comes in")
				if at < 0.9 then
					assert(not seesHead(s, b), "its face comes with its hand")
					hidden += 1
				elseif at > 2.5 and at < 2.9 and seesHead(s, b) then
					seen += 1
				end
				assert(b.hands.Right or b.hands.Left, "it holds on to nothing")
			elseif came and not away then
				away = time
			end
			assert(Dark.share() > 0.6, "the light goes")
		end)
		assert(came and hidden > 20 and seen > 10, ("nobody looked round the post: %s, %d, %d"):format(tostring(came), hidden, seen))
		assert(away and away - came < 3.6, "it does not go")
		local knocks, scrape = heard(s, "KnockWood"), heard(s, "Nails")
		assert(#knocks == 3 and knocks[1].where.Z > 3.2, "it does not knock from outside")
		assert(math.abs(knocks[1].where.X - INSIDE.X) < 0.4, "not beside them")
		assert(#scrape > 10, "no nails")
		for i = 2, #scrape do
			assert(scrape[i].where.Z < scrape[i - 1].where.Z, "the nails do not come nearer to the doorway")
		end
		assert(scrape[1].where.Z > 2 and scrape[#scrape].where.Z < -3 and math.abs(scrape[1].where.X) > 3.4, "the nails are not on the wall")
		assert(s.crumbs == 0, "clods out of a wooden wall")
		assert(s.nearest > 2.4, "it comes too near")
		Stage.close(s)
	end)

	t.test("SomebodyHome, the first time: they step out, and nobody; and behind them somebody is at home again", function()
		for _, calm in { false, true } do
			local s = shed({ at = INSIDE, look = Vector3.new(0, 0, -1), calm = calm })
			local reel = atHome(s)
			local out, back, looked, black, turned = nil :: number?, nil :: number?, nil :: number?, nil :: number?, false
			local plan = doing({ stand(1), go(0, -5), go(-1.5, -8), function()
				out = s.t
				return true
			end, till(6, function()
				return #heard(s, "KnockWood") >= 2
			end), lookAt(Vector3.new(0, FLOOR + 4.4, 0)), function()
				looked = s.t
				return true
			end, stand(60) })
			local long = Stage.run(s, reel, 20, function(_, time)
				plan(s, time)
				local b = standing(s)[1]
				if s.feet.Z > -4 then
					assert(not b, "somebody is there while they go out")
				end
				if b then
					back = back or s.t
					assert(inShed(b.at.Position), "he is not in the shed")
					if not looked then
						assert(lit(s), "it is dark in there")
						assert(b.stare == 0 and b.at.LookVector:Dot(flat(s.feet - b.at.Position).Unit) < 0.3, "he looks at them already")
					elseif b.stare > 0.95 then
						turned = true
					end
				end
				if Dark.share() < (if calm then 0.3 else 0.1) and not black then
					black = s.t
				end
				if black and s.t > black + 1 and s.t < black + 6 then
					assert(not b and dark(s), "he is still there")
				end
			end)
			assert(back and out and back > out - 0.6, "nobody came home")
			assert(turned, "his head does not turn")
			assert(black and looked and black - looked < (if calm then 3.2 else 2), "the light did not fail in time")
			assert(long < 20 and #heard(s, "BareStep") >= 5, "nobody ran")
			assert(calm or s.jolts > 0, "it does not strike")
			Stage.close(s)
		end
	end)

	t.test("SomebodyHome, the first time: they never look back, and it goes out by itself", function()
		local s = shed({ at = INSIDE, look = Vector3.new(0, 0, -1) })
		local reel = atHome(s)
		local long = Stage.run(s, reel, 30, doing({ stand(1), go(0, -5), go(-1, -16), stand(60) }))
		assert(long < 14, "it burns for ever")
		assert(#heard(s, "KnockWood") >= 3 and s.dims == 0 and s.jolts == 0, "it does something although they do not look")
		assert(dark(s) and #standing(s) == 0, "somebody is still at home")
		Stage.close(s)
	end)

	t.test("SomebodyHome, the second time: nobody; they turn to go, and it stands in the doorway", function()
		local s = shed({ at = INSIDE, look = Vector3.new(0, 0, 1), seen = 1 })
		local reel = atHome(s)
		local came, looked, tilted, black = nil :: number?, nil :: number?, false, nil :: number?
		local plan = doing({ lookAt(WICK), stand(3.2), lookAt(Vector3.new(0, FLOOR + 4.8, -3)), function()
			looked = s.t
			return true
		end, stand(60) })
		Stage.run(s, reel, 12, function(_, time)
			plan(s, time)
			local b = standing(s)[1]
			if b then
				if not came then
					came = s.t
					assert(not looked, "it comes before their eyes")
				end
				local head = s.Shades.head(b)
				assert(head.Z < (if looked and s.t > looked + 0.9 then -2.3 else -3) and math.abs(head.X) < 1.2, "it does not stand in the doorway")
				assert(b.hands.Right and b.hands.Left, "it does not hold on to the posts")
				tilted = tilted or b.tilt ~= 0
			end
			if Dark.share() < 0.1 then
				black = black or s.t
			end
			if black and Dark.share() > 0.5 then
				assert(not b, "it still stands there")
			end
			assert(looked or #heard(s, "KnockWood") == 0, "it knocks, and they look into the corner")
		end)
		assert(came and looked and tilted and black, "it did not come")
		assert(black - looked < 1.6 and black - looked > 0.8, "the light fails too soon, or too late")
		local knocks = heard(s, "KnockWood", black)
		assert(#knocks == 3 and knocks[1].where.Z < -2.7 and knocks[1].share < 0.8, "it is not polite")
		Stage.close(s)
	end)

	t.test("SomebodyHome, the second time: they do not take their eyes off the doorway: then the light does", function()
		local s = shed({ at = INSIDE, look = Vector3.new(0, 0, -1), seen = 1 })
		local reel = atHome(s)
		local came = nil :: number?
		Stage.run(s, reel, 14, function()
			if standing(s)[1] and not came then
				came = Dark.share()
			end
		end)
		assert(came and came < 0.15, "it appears before their eyes: " .. tostring(came))
		Stage.close(s)
	end)

	t.test("SomebodyHome, the third time: over the roof from the back to the doorway, and there it looks in, the wrong way up", function()
		for _, calm in { false, true } do
			local s = shed({ at = INSIDE, look = Vector3.new(0, 0, 1), seen = 2, calm = calm })
			local reel = atHome(s)
			local plan = doing({ stand(5.4), lookAt(DOORWAY), stand(60) })
			local came, seen, low, black = nil :: number?, nil :: number?, math.huge, nil :: number?
			local long = Stage.run(s, reel, 20, function(_, time)
				plan(s, time)
				local b = standing(s)[1]
				if b then
					came = came or s.t
					assert(b.real and b.real.UpVector.Y < -0.99, "it stands on its feet")
					local head = s.Shades.head(b)
					assert(head.Z < -3.2 and math.abs(head.X) < 0.8, "it does not hang in the doorway")
					low = math.min(low, head.Y)
					if seesHead(s, b) then
						seen = seen or s.t
					end
					if not seen then
						assert(s.t - came < 2.4, "it does not come down")
					end
				end
				if Dark.share() < (if calm then 0.3 else 0.1) then
					black = black or s.t
				end
				if black and Dark.share() > 0.6 then
					assert(not b, "it still hangs there")
				end
			end)
			assert(came and seen and black, "nobody came down")
			assert(seen - came > 0.7, "its head comes before its hands")
			assert(math.abs(low - s.eye().Position.Y) < 1.3, ("its face is not before theirs: %.1f"):format(low - s.eye().Position.Y))
			assert(long < 18, "it does not go")
			local feet = heard(s, "BareStep")
			assert(#feet >= 14, "it does not go over the roof")
			for i, one in feet do
				assert(one.where.Y > FLOOR + 5.5, "it is not on the roof")
				if i > 1 and i <= 9 then
					assert(one.where.Z < feet[i - 1].where.Z, "it does not go toward the doorway")
				end
			end
			assert(#heard(s, "KnockWood") == 0, "it knocks")
			Stage.close(s)
		end
	end)

	t.test("SomebodyHome: they go on without looking in, and it knocks once behind them", function()
		for seen = 0, 1 do
			-- (at once, or after they have stood there until it has given them up)
			for _, waits in { 1.5, 27 } do
				local s = shed({ seen = seen })
				local reel = atHome(s)
				local gone = nil :: number?
				local plan = doing({ go(5.8, 7), till(12, dark), stand(waits), function()
					gone = s.t
					return true
				end, go(24, 14), go(60, 20), stand(60) })
				local at = nil :: Vector3?
				local long = Stage.run(s, reel, 70, function(_, time)
					plan(s, time)
					if gone and #heard(s, "KnockWood", gone) == 1 then
						at = at or s.feet
					end
				end)
				assert(long < 70, "it waits for ever")
				local rest = heard(s, "KnockWood", gone)
				assert(#rest == 1 and at, ("%d knocks behind them"):format(#rest))
				local far = Vector3.new(math.max(at.X - 3.5, 0), 0, math.max(at.Z - 3, 0)).Magnitude
				assert(far > 10.5 and far < 13, ("it knocks when they are %.1f studs away"):format(far))
				assert(math.abs(rest[1].where.X) <= 3.6 and math.abs(rest[1].where.Z) <= 3.1, "it knocks somewhere else")
				Stage.close(s)
			end
		end
	end)

	t.test("SomebodyHome: they come back for the knock, and all is still to come", function()
		local s = shed()
		local reel = atHome(s)
		Stage.run(s, reel, 40, doing({ go(5.8, 7), till(12, dark), go(16, 7), lookAt(Vector3.new(0, FLOOR + 4, 0)), stand(0.5), go(6, -6), go(0, -5), go(0.8, 0.6), stand(60) }))
		local knocks = heard(s, "KnockWood")
		assert(#knocks == 7, ("%d knocks"):format(#knocks)) -- three from inside, the one behind them, three from outside
		assert(#heard(s, "Nails") > 10, "nothing comes along the wall")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("SomebodyHome: a friend goes in while it waits for them, and nobody stands in him", function()
		local s = shed({ at = INSIDE, look = Vector3.new(0, 0, -1) })
		local reel = atHome(s)
		Stage.run(s, reel, 24, function(_, time)
			doing({ stand(1), go(0, -5), go(-1.5, -8), lookAt(Vector3.new(0, FLOOR + 4, 0)), stand(60) })(s, time)
			if s.feet.Z < -4 then
				s.others = { Vector3.new(-0.7, FLOOR, 1) }
			end
			assert(#standing(s) == 0, "somebody stands where his friend is")
		end)
		Stage.close(s)
		for seen = 1, 2 do
			local s2 = shed({ at = INSIDE, look = Vector3.new(0, 0, 1), seen = seen })
			local reel2 = atHome(s2)
			s2.others = { Vector3.new(0, FLOOR, -4.4) }
			local long = Stage.run(s2, reel2, 40, function()
				assert(#standing(s2) == 0, "it stands in his friend")
			end)
			assert(seen == 1 or long < 40, "it waits for ever")
			Reel.stop(reel2)
			Stage.close(s2)
		end
	end)

	t.test("SomebodyHome, the hut: nothing at all; and when they are ten studs away, one knock", function()
		local s = shed({ rows = { Hut = true }, at = Vector3.new(44, FLOOR, 2) })
		Stage.put(s, "Places.CharcoalCamp.BurnersHut.Floor", CFrame.new(40, FLOOR + 0.2, 0), Vector3.new(8, 0.4, 7))
		s.w.visit = 41 -- (one of its own: what another test has played does not count)
		assert(SomebodyHome.spot(s.w) == nil, "they have never been to the shed")
		-- the shed is played, in the same visit
		s.w.rows, s.feet = nil, Vector3.new(3, FLOOR, 20)
		Reel.stop(atHome(s))
		s.w.rows = { Hut = true }
		s.feet = Vector3.new(60, FLOOR, 0)
		assert(SomebodyHome.spot(s.w) == nil, "they have not been at the hut")
		s.feet = Vector3.new(42, FLOOR, 1)
		assert(SomebodyHome.spot(s.w) == nil, "they are in it")
		s.feet, s.look = Vector3.new(55, FLOOR, 0), Vector3.new(-1, 0, 0)
		assert(SomebodyHome.spot(s.w) == nil, "they look at it")
		s.look = Vector3.new(1, 0, 0)
		local spot = SomebodyHome.spot(s.w)
		assert(spot and spot.key == "hut", "they go away from it, and it is silent")
		local n = #s.all
		local long = Stage.run(s, SomebodyHome.begin(s.w, spot), 5)
		assert(long < 3 and #s.all == n + 1 and s.said.KnockWood.where.X == 44, "one knock, from the hut")
		assert(SomebodyHome.spot(s.w) == nil, "and again")
		Stage.close(s)
	end)

	--======================================================================
	-- He, for the two that are about him
	--======================================================================
	--[[
		He as the game moves him. The server: his own mind (HuntsmanBrain) asks a little less than ten times a second whether they have
		him before them, and his legs are his own (Pace); what it says comes to them `late` seconds later, and what they look at comes to
		it as late. Their screen (HuntsmanController): whoever is before their eyes stands; when he is let go he is off the picture
		(`him.till`), and is stood anew where he has come to. `at`: his feet. `friend(time)`: somebody else has him before them.
		`safe`: they stand in a fire's light.
	]]
	local HIS = { "HumanoidRootPart", "Head" } -- (he goes about: that is no thing of the place that was moved)
	local function huntsman(s: any, at: Vector3, options: any?): any
		local o: any = options or {}
		local late = o.late or 0
		local H = Forest.Huntsman
		local model = Instance.new("Model")
		model.Name = "TheHuntsman"
		local parts: { [string]: Part } = {}
		for name, up in { HumanoidRootPart = 4, Head = if o.low then 2.4 else 6.9 } :: { [string]: number } do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery = name, Vector3.one, true, false, false
			p.CFrame = CFrame.lookAt(at + Vector3.new(0, up, 0), Vector3.new(s.feet.X, at.Y + up, s.feet.Z))
			p.Parent = model
			parts[name] = p
		end
		model.PrimaryPart = parts.HumanoidRootPart
		model:SetAttribute("Hunter", true)
		model:SetAttribute("Move", 0)
		model.Parent = s.root
		local him: any = { model = model, at = at, pace = 0, gutters = 0, drawn = CFrame.lookAt(at + Vector3.new(0, 4, 0), s.feet + Vector3.new(0, at.Y + 4 - s.feet.Y, 0)) }
		s.hunter, s.hunterAt, s.hunterFar = model, at, flat(at - s.feet).Magnitude
		local brain = HuntsmanBrain.new(H, H.Hides)
		brain.state, brain.away = "Still", 0
		him.brain = brain
		local news: { any } = {}
		local looks: { any } = {}
		local nextTick = 0
		-- Told at every picture, before it.
		him.step = function(time: number)
			table.insert(looks, { t = time, eye = s.eye(), feet = s.feet })
			while looks[2] and looks[2].t <= time - late do
				table.remove(looks, 1)
			end
			if time >= nextTick then
				nextTick = time + 0.108
				local see = looks[1]
				local watched = HuntsmanBrain.inView(H.See, see.eye.Position, see.eye.LookVector, him.at)
				watched = watched or (o.friend ~= nil and o.friend(time))
				local action = brain:update(0.1, time, him.at, watched, { { id = "1", at = see.feet, safe = o.safe == true } })
				him.gutters += if action.gutter then 1 else 0
				local frozen, move = watched or action.state == "Still", 0
				if action.goal then
					him.pace = Pace.next(him.pace, action.speed, 0.1)
					local to = flat(action.goal - him.at)
					him.at += to.Unit * math.min(him.pace * 0.1, to.Magnitude)
					frozen, move = false, action.speed
				else
					him.pace = 0
				end
				table.insert(news, { t = time + late, at = him.at, face = see.feet, frozen = frozen, gutters = him.gutters, move = move })
			end
			while news[1] and news[1].t <= time do
				local one = table.remove(news, 1) :: any
				local up = one.at + Vector3.new(0, 4, 0)
				him.drawn = CFrame.lookAt(up, Vector3.new(one.face.X, up.Y, one.face.Z))
				model:SetAttribute("Frozen", if one.frozen then true else nil)
				model:SetAttribute("Move", one.move)
				if one.gutters > (model:GetAttribute("Gutter") or 0) then
					model:SetAttribute("Gutter", one.gutters)
					him.till = time + H.Gutter.Seconds + H.Screen.Dark
				end
				s.hunterAt, s.hunterFar = one.at, flat(one.at - s.feet).Magnitude
			end
			local eye = s.eye()
			local back = him.till and time >= him.till
			if back or not (him.till or Sight.has(H.See, eye.Position, eye.LookVector, model:GetPivot().Position)) then
				him.till = nil
				model:PivotTo(him.drawn)
			end
			parts.Head.LocalTransparencyModifier = if him.till then 1 else 0
		end
		return him
	end

	--======================================================================
	-- TiredEyes
	--======================================================================
	-- how often the lids sank, and how deep each time: the lowest points
	local function sinkings(covers: { number }): { number }
		local all, most = {}, 0
		for _, c in covers do
			most = math.max(most, c)
			if c < 0.12 then
				if most > 0.25 then
					table.insert(all, most)
				end
				most = 0
			end
		end
		return all
	end
	local STARES: { [string]: { any } } = {
		["they look at him"] = { nil, nil },
		["they look away now and then"] = { function(s: any, time: number)
			s.look = toward(if time % 5 > 4.2 then 150 else 0)
		end, nil },
		["they turn to and fro"] = { function(s: any, time: number)
			s.look = toward(if time % 1.4 < 0.8 then 0 else 120)
		end, nil },
		["they walk away from him, and look back"] = { function(s: any, time: number)
			s.look = toward(if time % 6 > 5 then 180 else 0)
			s.walk = if time % 6 > 5 then 14 else 0
		end, nil },
		["a friend looks at him too"] = { function(s: any, time: number)
			s.look = toward(if time % 9 < 5.5 then 180 else 0)
		end, function()
			return true
		end },
	}
	for how, does in STARES do
		for seen = 0, 3 do
			t.test(("TiredEyes, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("TiredEyes", function(calm)
					local s = wood({ calm = calm, seen = seen })
					s.him = huntsman(s, Vector3.new(0, FLOOR, -26), { late = 0.1, friend = does[2] })
					return s, function()
						local reel = TiredEyes.begin(s.w)
						reel:ends(17)
						return reel
					end
				end, function(s, time)
					if does[1] then
						does[1](s, time)
					end
					s.him.step(time)
				end, 18, HIS)
			end)
		end
	end

	t.test("TiredEyes: nobody ever sees that he is off the picture, however late the server's word comes; and never long is it black", function()
		for _, late in { 0, 0.07, 0.16, 0.3 } do
			for _, how in { "stares", "glances", "a friend" } do
				local s = wood()
				local him = huntsman(s, Vector3.new(0, FLOOR, -34), { late = late, friend = if how == "a friend" then function()
					return true
				end else nil })
				local reel = TiredEyes.begin(s.w)
				local black, most, blind, since, there = 0, 0, 0, 0, 0
				Stage.run(s, reel, 34, function(_, time)
					if how == "glances" then
						s.look = toward(if time % 6.5 > 6.1 then 100 else 0)
					elseif how == "a friend" then
						s.look = toward(if time % 8 > 2 then 0 else 170)
					end
					-- (what the last picture showed: he is moved after it)
					if s.lids > 0.9 then
						black += 1 / 60
						most = math.max(most, black)
					else
						black = 0
					end
					local eye = s.eye()
					local off = him.till and Sight.has(Forest.Huntsman.See, eye.Position, eye.LookVector, him.model:GetPivot().Position)
					since = if off then since + 1 / 60 else 0
					-- (the lids need a twelfth of a second, and a tenth more of somebody who turns to him just then)
					if since > 0.2 then
						blind += 1
						assert(s.lids > 0.95, ("late by %.2f, %s: he is gone before their eyes, the lids are at %.2f"):format(late, how, s.lids))
					end
					there = if s.lids > 0.9 and not him.till then there + 1 / 60 else 0
					assert(there < 0.25, ("late by %.2f, %s: he is there, and they are shut"):format(late, how))
					him.step(time)
				end)
				assert(him.gutters >= 2 and blind > 40, ("late by %.2f, %s: %d breaths, %d pictures without him"):format(late, how, him.gutters, blind))
				assert(most < 1.25, ("late by %.2f, %s: black for %.2f s"):format(late, how, most))
				Reel.stop(reel)
				Stage.close(s)
			end
		end
	end)

	t.test("TiredEyes: shut only when the server lets him go, and then he is nearer", function()
		local s = wood()
		local him = huntsman(s, Vector3.new(0, FLOOR, -26), { late = 0.1 })
		local reel = TiredEyes.begin(s.w)
		local covers: { number }, shut, opened, near = {}, nil :: number?, nil :: number?, 0
		local began = s.t
		Stage.run(s, reel, 11.5, function(_, time)
			him.step(time)
			table.insert(covers, s.lids)
			if s.lids > 0.9 and not shut then
				shut = time
				assert((him.model:GetAttribute("Gutter") or 0) == 1, ("shut at %.1f, and the server has said nothing"):format(time))
				near = s.hunterFar
			elseif shut and not opened and s.lids < 0.5 then
				opened = time
			end
		end)
		local deep = sinkings(covers)
		assert(#deep == 3, ("they sank %d times"):format(#deep))
		assert(deep[1] > 0.3 and deep[1] < 0.45 and deep[2] > 0.7 and deep[2] < 0.8 and deep[3] > 0.99, ("they sank by %.2f, %.2f, %.2f"):format(deep[1], deep[2], deep[3]))
		assert(shut and opened and opened - shut > 0.9 and opened - shut < 1.9, "they do not open again in time")
		assert(26 - s.hunterFar > 3, ("he is no nearer: %.1f"):format(s.hunterFar))
		assert(near > 25.5, "he had walked before they were shut")
		assert(s.said.Breath and s.said.BreathIn and s.jolts == 3, "they do not start")
		local cry = heard(s, "CrySoft")
		assert(#cry == 1 and cry[1].t - began >= (opened :: number) - 0.1, "the cry does not come with his face")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("TiredEyes: the second time in one night one sinking comes before it, the third time none", function()
		local s = wood()
		local him = huntsman(s, Vector3.new(0, FLOOR, -38), {})
		local reel = TiredEyes.begin(s.w)
		local covers: { number }, counts, n, open = {}, {}, 0, true
		Stage.run(s, reel, 40, function(_, time)
			him.step(time)
			if open then
				table.insert(covers, s.lids)
			end
			if s.lids > 0.99 and open then
				n += 1
				counts[n] = #sinkings(covers)
				covers, open = {}, false
			elseif s.lids == 0 then
				open = true
			end
		end)
		assert(n >= 4 and counts[1] == 2 and counts[2] == 1 and counts[3] == 0 and counts[4] == 0, ("%d times shut; before each: %s"):format(n, table.concat(counts, ", ")))
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("TiredEyes: they look away, and their eyes are open at once", function()
		for _, at in { 4, 5.6, 7.3, 7.9 } do
			local s = wood()
			local him = huntsman(s, Vector3.new(0, FLOOR, -26), {})
			local reel = TiredEyes.begin(s.w)
			local before = 0
			Stage.run(s, reel, at + 1.2, function(_, time)
				if time >= at then
					s.look = toward(170)
				else
					before = s.lids
				end
				him.step(time)
				if time > at + 0.2 then
					assert(s.lids == 0, ("away since %.2f s, and the lids are at %.2f"):format(time - at, s.lids))
				end
			end)
			assert(before > 0.2, ("at %.1f they were open anyway"):format(at))
			assert(s.hush[#s.hush] ~= true, "the wood is still silent")
			Reel.stop(reel)
			Stage.close(s)
		end
	end)

	t.test("TiredEyes: nobody before them, or not to be feared: nothing happens at all", function()
		local cases: { [string]: any } = {
			["he stands behind them"] = { at = Vector3.new(0, FLOOR, 26) },
			["he is too far off"] = { at = Vector3.new(0, FLOOR, -60), friend = function()
				return true
			end },
			["a trunk stands between"] = { at = Vector3.new(0, FLOOR, -26), solids = { { Vector3.new(-3, FLOOR, -12), Vector3.new(3, 40, -10) } }, friend = function(time: number)
				return time % 5 < 4
			end },
			["there is nobody"] = {},
		}
		for name, case in cases do
			local s = wood({ solids = case.solids })
			local him = if case.at then huntsman(s, case.at, { friend = case.friend }) else nil
			local reel = TiredEyes.begin(s.w)
			Stage.run(s, reel, 12, function(_, time)
				if him and case.solids then
					him.at = case.at -- (the made-up trunk is nothing to him: he is kept behind it)
				end
				if him then
					him.step(time)
				end
				if name == "he stands behind them" then
					him.at = case.at
				end
			end)
			assert(s.mostLids == 0 and #s.all == 0 and #s.hush == 0, name .. ", and their eyes close")
			Reel.stop(reel)
			Stage.close(s)
		end
	end)

	t.test("TiredEyes: in a fire's light, and when he has gone away, the breath does not come and no lid sinks for it", function()
		local s = wood({ at = Vector3.new(-96, FLOOR, -1262), hollows = { { Vector3.new(-200, FLOOR, -1400), Vector3.new(60, 60, -1150) } }, facts = { fires = 1 } })
		local fire = Stage.put(s, "Marks.Fire_orchard", CFrame.new(-96, 7, -1268))
		fire:SetAttribute("Burns", true)
		local him = huntsman(s, Vector3.new(-96, FLOOR, -1290), { safe = true })
		local reel = TiredEyes.begin(s.w)
		Stage.run(s, reel, 14, function(_, time)
			him.step(time)
		end)
		assert(s.mostLids == 0 and him.gutters == 0, "their eyes close in the firelight")
		Reel.stop(reel)
		Stage.close(s)
		-- he stands where he goes when he has gone away
		local hide = Forest.Huntsman.Hides[1]
		local s2 = wood({ at = hide * Vector3.new(1, 0, 1) + Vector3.new(0, FLOOR, 20), hollows = { { Vector3.new(-100, FLOOR, -1400), Vector3.new(160, 60, -1150) } } })
		local him2 = huntsman(s2, hide * Vector3.new(1, 0, 1) + Vector3.new(0, FLOOR, 0), {})
		him2.model:SetAttribute("Frozen", true)
		local reel2 = TiredEyes.begin(s2.w)
		Stage.run(s2, reel2, 14)
		assert(s2.mostLids == 0, "their eyes close, and he is not to come")
		Reel.stop(reel2)
		Stage.close(s2)
	end)

	t.test("TiredEyes: the breath that does not come: the lids are not shut, and come up again", function()
		local s = wood()
		huntsman(s, Vector3.new(0, FLOOR, -26), {}).model:SetAttribute("Frozen", true)
		local reel = TiredEyes.begin(s.w)
		Stage.run(s, reel, 14, function(_, time)
			assert(time < 10 or s.lids == 0, "they are still half shut")
		end)
		assert(s.mostLids > 0.7 and s.mostLids < 0.86, ("shut by %.2f, and the server has said nothing"):format(s.mostLids))
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("TiredEyes: he is as near as he may come: a blink, and he stands", function()
		local s = wood()
		local him = huntsman(s, Vector3.new(0, FLOOR, -8), {})
		local reel = TiredEyes.begin(s.w)
		local shut = 0
		Stage.run(s, reel, 10.5, function(_, time)
			him.step(time)
			shut += if s.lids > 0.9 then 1 / 60 else 0
		end)
		assert(him.gutters == 1 and math.abs(s.hunterFar - 8) < 0.1, "he walked")
		assert(shut > 0.8 and shut < 1.2, ("shut for %.2f s"):format(shut))
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("TiredEyes: he crouches, and it is his face that is in the slit: they start at once", function()
		local after: { [string]: number } = {}
		for _, low in { false, true } do
			local s = wood()
			local him = huntsman(s, Vector3.new(0, FLOOR, -20), { low = low })
			local reel = TiredEyes.begin(s.w)
			local open = 0
			Stage.run(s, reel, 10.5, function(_, time)
				him.step(time)
				open = if him.gutters == 1 and s.lids > 0.97 then s.t else open
			end)
			local gasps = heard(s, "BreathIn", open)
			assert(#gasps == 1, "they do not start")
			after[tostring(low)] = gasps[1].t - open
			Reel.stop(reel)
			Stage.close(s)
		end
		assert(after["true"] < 0.4 and after["false"] > 0.6, ("%.2f and %.2f s"):format(after["true"], after["false"]))
	end)

	t.test("TiredEyes: a friend has held him, and they look up in the last moment: no sinking, one blink", function()
		local s = wood({ look = Vector3.new(0, 0, 1) })
		local him = huntsman(s, Vector3.new(0, FLOOR, -26), { friend = function()
			return true
		end })
		local reel = TiredEyes.begin(s.w)
		local before = 0
		Stage.run(s, reel, 9.5, function(_, time)
			if time > 7 then
				s.look = Vector3.new(0, 0, -1)
			end
			him.step(time)
			if him.gutters == 0 then
				before = math.max(before, s.lids)
			end
		end)
		assert(him.gutters == 1 and before == 0 and s.mostLids > 0.99, ("%d, %.2f before, %.2f"):format(him.gutters, before, s.mostLids))
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("TiredEyes, less motion: only the edges, and slowly", function()
		local s = wood({ calm = true })
		local him = huntsman(s, Vector3.new(0, FLOOR, -34), { late = 0.1 })
		local reel = TiredEyes.begin(s.w)
		local was = 0
		Stage.run(s, reel, 30, function(_, time)
			him.step(time)
			assert(math.abs(s.lids - was) < 0.01, "they jump")
			was = s.lids
		end)
		assert(him.gutters >= 3 and s.mostLids > 0.2 and s.mostLids < 0.36, ("%d, %.2f"):format(him.gutters, s.mostLids))
		assert(s.jolts == 0 and s.rumbles == 0, "the picture is thrown")
		Reel.stop(reel)
		Stage.close(s)
	end)

	--======================================================================
	-- Crowns
	--======================================================================
	-- A tree as the wood has it: its true trunk is unseen, what is seen of it is there for the eye only. (`Height` is not its height.)
	local function plant(s: any, x: number, z: number, high: number?): any
		local folder = s.root:FindFirstChild("MeshTrees")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "MeshTrees"
			folder.Parent = s.root
		end
		local foot, h = Vector3.new(x, FLOOR, z), high or 38
		local model = Instance.new("Model")
		model.Name = "Tree"
		model:SetAttribute("Height", 11)
		model:SetAttribute("Family", "Oak")
		local tree: any = { foot = foot, high = h, model = model }
		local made: { [string]: { size: Vector3, at: CFrame } } = {
			Trunk = { size = Vector3.new(14, 1.9, 1.9), at = CFrame.new(foot + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90)) },
			Bark = { size = Vector3.new(1.9, h - 8, 1.9), at = CFrame.new(foot + Vector3.new(0, (h - 8) / 2, 0)) * CFrame.Angles(0, 0.7, 0) },
			Leaves = { size = Vector3.new(12, 16, 12), at = CFrame.new(foot + Vector3.new(0, h - 8, 0)) },
		}
		for name, what in made do
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Anchored, p.CanCollide, p.CanQuery = name, what.size, what.at, true, false, false
			p.Transparency = if name == "Trunk" then 1 else 0
			p.Parent = model
			tree[name] = p
			tree[name .. "Was"] = p.CFrame
		end
		model.Parent = folder
		return tree
	end
	-- how far its top is from where it belongs, in degrees about its foot; + to the right of their picture
	local function leans(s: any, tree: any): number
		local top = Vector3.new(0, tree.high, 0)
		local now = (tree.Leaves.CFrame * tree.LeavesWas:Inverse()) * (tree.foot + top)
		local right = flat(tree.foot - s.feet).Unit:Cross(Vector3.yAxis)
		return math.deg(math.atan2((now - tree.foot):Dot(right), (now - tree.foot).Y))
	end
	local function atRest(tree: any): boolean
		return tree.Leaves.CFrame == tree.LeavesWas and tree.Bark.CFrame == tree.BarkWas
	end
	-- He, led by hand: `way(time)` says where he is, and whether he walks, stands, or is held ("held").
	local function led(s: any, way: (number) -> (Vector3, string)): (any, number) -> ()
		local model = Instance.new("Model")
		model.Name = "TheHuntsman"
		local p = Instance.new("Part")
		p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery, p.Parent = "HumanoidRootPart", Vector3.one, true, false, false, model
		model.PrimaryPart = p
		model.Parent = s.root
		s.hunter = model
		local function put(_: any, time: number)
			local at, how = way(time)
			model:PivotTo(CFrame.new(at + Vector3.new(0, 4, 0)))
			model:SetAttribute("Move", if how == "stands" then 0 else 8.5)
			model:SetAttribute("Frozen", if how == "held" then true else nil)
			s.hunterAt, s.hunterFar = at, flat(at - s.feet).Magnitude
		end
		put(nil, 0)
		return put
	end
	-- Round them, `far` studs off, `speed` studs a second; and trees all along that way, and others farther out, where he never is.
	local function round(s: any, far: number, speed: number, trees: number): ({ any }, (number) -> Vector3)
		local all = {}
		for i = 1, trees do
			local a = i / trees * 2 * math.pi
			table.insert(all, plant(s, math.sin(a) * (far + 5), -math.cos(a) * (far + 5)))
		end
		return all, function(time)
			local a = time * speed / far
			return Vector3.new(math.sin(a) * far, FLOOR, -math.cos(a) * far)
		end
	end
	-- which trees began to move, when, and how far from him
	local function watch(s: any, trees: { any }): ((number) -> (), { any })
		local moving: { [any]: any }, began = {}, {}
		return function(time)
			for _, tree in trees do
				assert(tree.Trunk.CFrame == tree.TrunkWas, "its true trunk was moved")
				if atRest(tree) then
					moving[tree] = nil
				else
					local one = moving[tree]
					if not one then
						one = { t = time, far = flat(tree.foot - s.hunterAt).Magnitude, most = 0 }
						moving[tree] = one
						table.insert(began, one)
					end
					one.most, one.till = math.max(one.most, math.abs(leans(s, tree))), time
				end
			end
		end, began
	end

	local WALKS: { [string]: ((any, number) -> ())? } = {
		["they look away"] = function(s)
			s.look = Vector3.new(0, 0, 1)
		end,
		["they look at him"] = nil,
		["they turn to and fro"] = function(s, time)
			s.look = toward(if time % 4 < 2.6 then 180 else 0)
		end,
		["they walk from him, and look back"] = function(s, time)
			s.look = toward(if time % 6 < 4.5 then 180 else 0)
			s.walk = if time % 6 < 4.5 then 9 else 0
		end,
	}
	for how, does in WALKS do
		for seen = 0, 3 do
			t.test(("Crowns, seen %d times: the rules, %s"):format(seen, how), function()
				Stage.rules("Crowns", function(calm)
					local s = wood({ calm = calm, seen = seen, facts = { fires = seen } })
					for i = 1, 6 do
						plant(s, if i % 2 == 0 then 6 else -5, -84 + i * 9, 20 + i * 6)
					end
					s.him = huntsman(s, Vector3.new(0, FLOOR, -84), { late = 0.1 })
					return s, function()
						local reel = Crowns.begin(s.w)
						reel:ends(17)
						return reel
					end
				end, function(s, time)
					if does then
						does(s, time)
					end
					s.him.step(time)
				end, 18, HIS)
			end)
		end
	end

	t.test("Crowns: the trees he comes past, one a second at most, five in a row, and then twenty seconds none", function()
		for _, fires in { 0, 3 } do
			local s = wood({ facts = { fires = fires } })
			local trees, way = round(s, 50, 10, 40)
			local apart = {}
			for i = 1, 12 do
				local a = i / 12 * 2 * math.pi
				table.insert(apart, plant(s, math.sin(a) * 72, -math.cos(a) * 72))
			end
			local step = led(s, function(time)
				return way(time), "walks"
			end)
			local see, began = watch(s, trees)
			local reel = Crowns.begin(s.w)
			local rest = if fires == 3 then 4 else 20
			Stage.run(s, reel, 34, function(_, time)
				step(nil, time)
				see(time)
				for _, tree in apart do
					assert(atRest(tree), "a tree where he is not")
				end
			end)
			assert(#began >= 7, ("only %d"):format(#began))
			for i, one in began do
				assert(one.far < 11.5, ("he was %.1f studs from it"):format(one.far))
				local before = began[i - 1]
				if before then
					local since = one.t - before.t
					assert(since > 0.95, ("%.2f s after the last"):format(since))
					if (i - 1) % 5 == 0 then
						assert(since > rest - 0.1 and since < rest + 2, ("%d fires: %.1f s after five"):format(fires, since))
					else
						assert(since < 3, ("the row is torn: %.1f s"):format(since))
					end
				end
				if one.till and one.t < 28 then
					assert(one.till - one.t > 4 and one.till - one.t < 4.6, ("it swings for %.1f s"):format(one.till - one.t))
					local least, most = if fires == 3 then 3.4 else 2.2, if fires == 3 then 4.8 else 3
					assert(one.most > least and one.most < most, ("%d fires: %.2f degrees"):format(fires, one.most))
				end
			end
			assert(#heard(s, "Branch") == #began, "not a crack for each")
			Reel.stop(reel)
			for _, tree in trees do
				assert(atRest(tree), "not put back")
			end
			Stage.close(s)
		end
	end)

	t.test("Crowns: none where he stands, is held, is too near or too far, leaps, or there are no trees", function()
		local cases: { [string]: any } = {
			["he stands"] = { far = 50, does = "stands" },
			["somebody has him before them"] = { far = 50, does = "held" },
			["too near"] = { far = 17, does = "walks" },
			["too far"] = { far = 84, does = "walks" },
			["he leaps"] = { far = 50, does = "walks", leaps = true },
			["no trees"] = { far = 50, does = "walks", trees = 0 },
		}
		for how, case in cases do
			local s = wood()
			local trees, way = round(s, case.far, 9, case.trees or 40)
			local step = led(s, function(time)
				return way(if case.leaps then math.floor(time / 0.25) * 1.4 else time), case.does
			end)
			local see, began = watch(s, trees)
			local reel = Crowns.begin(s.w)
			Stage.run(s, reel, 9, function(_, time)
				step(nil, time)
				see(time)
			end)
			assert(#began == 0 and #s.all == 0, ("%s: %d trees, %d sounds"):format(how, #began, #s.all))
			Reel.stop(reel)
			Stage.close(s)
		end
	end)

	t.test("Crowns: it goes aside in their picture, away from where he passes, and still swings when they turn round", function()
		for _, side in { -1, 1 } do
			local s = wood()
			local tree = plant(s, 0, -44)
			-- (he comes toward them and passes it on one side)
			local step = led(s, function(time)
				return Vector3.new(side * 5, FLOOR, -60 + time * 8.5), "walks"
			end)
			local reel = Crowns.begin(s.w)
			local first, cracked, late, most = nil :: number?, nil :: number?, 0, 0
			Stage.run(s, reel, 8, function(_, time)
				step(nil, time)
				local now = leans(s, tree)
				if not cracked and s.said.Branch then
					cracked = time
					local on = s.hunterAt.Z - tree.foot.Z
					assert(on > -4 and on < 1, ("he is %.1f studs past it"):format(on))
				end
				if cracked then
					if not first and math.abs(now) > 1.8 then
						first = math.sign(now)
					end
					most = math.max(most, math.abs(now))
					if time - cracked > 1.4 and time - cracked < 2.4 then
						late = math.max(late, math.abs(now))
					end
				end
			end)
			assert(first == -side, "it goes toward him")
			assert(late > 0.35 and late < most * 0.5, ("%.2f degrees after two seconds, %.2f at first"):format(late, most))
			assert(atRest(tree), "it does not stand as it stood")
			-- the crack: from its side, and near enough to be heard
			local at = heard(s, "Branch")[1].where
			assert(flat(at).Unit:Dot(flat(tree.foot).Unit) > 0.999 and flat(at).Magnitude < 24, "it cracks elsewhere")
			Reel.stop(reel)
			Stage.close(s)
		end
	end)

	-- He walks past a tree, is held for `long` seconds, and walks on; and half a second later he is held again (`again`).
	local function holding(seen: number, long: number, again: number?): (any, any, any, any)
		local s = wood({ seen = seen })
		local tree = plant(s, 5, -40)
		local walked, was = 0, 0
		local step = led(s, function(time)
			local after = time - 2 - long
			local held = time > 2 and (after < 0 or (after > 0.5 and after < 0.5 + (again or 0)))
			walked += if held then 0 else (time - was) * 8.5
			was = time
			return Vector3.new(0, FLOOR, -56 + walked), if held then "held" else "walks"
		end)
		return s, tree, step, Crowns.begin(s.w)
	end
	t.test("Crowns: he has hold of it: it creaks, stays bent as long as they look, and springs back when they do not", function()
		local s, tree, step, reel = holding(1, 5)
		local bent = {}
		Stage.run(s, reel, 14, function(_, time)
			step(nil, time)
			if time > 5.6 and time < 6.9 then
				table.insert(bent, leans(s, tree))
			end
		end)
		local creak, cracks = heard(s, "Creak"), heard(s, "Branch")
		assert(#creak == 1 and #cracks == 2, ("%d creaks, %d cracks"):format(#creak, #cracks))
		local began = s.t - 14
		assert(math.abs(creak[1].t - began - 3.25) < 0.3, ("the creak at %.2f"):format(creak[1].t - began))
		assert(math.abs(cracks[2].t - began - 7.1) < 0.2, ("it springs back at %.2f"):format(cracks[2].t - began))
		for _, now in bent do
			assert(now > 2.8 and now < 3.7, ("%.2f degrees while he holds it"):format(now))
		end
		assert(atRest(tree), "it stays bent")
		Reel.stop(reel)
		Stage.close(s)

		-- the first time nobody knows yet what the trees tell: it only comes to rest
		s, tree, step, reel = holding(0, 6)
		Stage.run(s, reel, 7.5, step)
		assert(#heard(s, "Creak") == 0 and atRest(tree), "the first time")
		Reel.stop(reel)
		Stage.close(s)

		-- the one that stands beside him, not the one he passed last
		s, tree, step, reel = holding(1, 5)
		local beside, bends = plant(s, -1, -34.6), 0
		Stage.run(s, reel, 10, function(_, time)
			step(nil, time)
			if time > 6.3 and time < 6.8 then
				assert(atRest(tree), "it is the one he passed")
				bends = math.abs(leans(s, beside))
			end
		end)
		assert(#heard(s, "Creak") == 1 and bends > 2.8, "it is not the one beside him")
		assert(#heard(s, "Branch") == 2, "he has let it go, and as he leaves it it cracks again")
		Reel.stop(reel)
		Stage.close(s)

		-- once in a row: they look away for a moment, and he does not do it again
		s, tree, step, reel = holding(1, 5, 4)
		Stage.run(s, reel, 14, step)
		assert(#heard(s, "Creak") == 1 and #heard(s, "Branch") == 2 and atRest(tree), "again and again")
		Reel.stop(reel)
		Stage.close(s)

		-- they look away before he has laid his hand on it
		s, tree, step, reel = holding(1, 1)
		Stage.run(s, reel, 9, step)
		assert(#heard(s, "Creak") == 0 and #heard(s, "Branch") == 1, "a short look")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("Crowns: he is gone, and the tree he held goes back without a sound", function()
		local s, tree, step, reel = holding(1, 60)
		Stage.run(s, reel, 12, function(_, time)
			step(nil, time)
			if time > 6 then
				s.hunter, s.hunterAt, s.hunterFar = nil, nil, 999
			end
		end)
		assert(#heard(s, "Creak") == 1 and #heard(s, "Branch") == 1 and atRest(tree), "it cracks, or stays bent")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("Crowns: whoever knows of it must look up: far off every other row is silent, but not on the way out", function()
		local cases = {
			{ seen = 2, fires = 0, far = 50, cracks = false },
			{ seen = 2, fires = 0, far = 34, cracks = true },
			{ seen = 2, fires = 3, far = 50, cracks = true },
			{ seen = 1, fires = 0, far = 50, cracks = true },
		}
		for _, case in cases do
			local s = wood({ seen = case.seen, facts = { fires = case.fires } })
			local trees, way = round(s, case.far, 10, 30)
			local step = led(s, function(time)
				return way(time), "walks"
			end)
			local see, began = watch(s, trees)
			local reel = Crowns.begin(s.w)
			Stage.run(s, reel, 5, function(_, time)
				step(nil, time)
				see(time)
			end)
			assert(#began >= 2, "no tree moves")
			local n = #heard(s, "Branch")
			assert((n > 0) == case.cracks, ("seen %d, %d fires, %d studs: %d cracks"):format(case.seen, case.fires, case.far, n))
			Reel.stop(reel)
			Stage.close(s)
		end
	end)

	t.test("Crowns: the trees come to this screen while they walk", function()
		local s = wood()
		local step = led(s, function(time)
			return Vector3.new(0, FLOOR, -70 + time * 6), "walks"
		end)
		local reel = Crowns.begin(s.w)
		local tree
		Stage.run(s, reel, 8, function(_, time)
			step(nil, time)
			if time > 1 and not tree then
				tree = plant(s, 4, -30)
			end
		end)
		assert(#heard(s, "Branch") == 1 and not atRest(tree), "it does not know it")
		Reel.stop(reel)
		assert(atRest(tree), "broken off, and it leans")
		Stage.close(s)
	end)

	t.test("Crowns, less motion: one slow bow, and up again", function()
		local s = wood({ calm = true })
		local tree = plant(s, 0, -44)
		local step = led(s, function(time)
			return Vector3.new(5, FLOOR, -60 + time * 8.5), "walks"
		end)
		local reel = Crowns.begin(s.w)
		local was, turns, way, most = 0, 0, 0, 0
		Stage.run(s, reel, 8, function(_, time)
			step(nil, time)
			local now = leans(s, tree)
			assert(math.abs(now - was) < 2.6 / 60, ("%.1f degrees a second"):format(math.abs(now - was) * 60))
			local to = math.sign(now - was)
			if to ~= 0 and to ~= way and math.abs(now - was) > 1e-3 then
				turns += 1
				way = to
			end
			most = math.max(most, math.abs(now))
			was = now
		end)
		assert(turns == 2 and most > 1.2 and most < 2.2 and atRest(tree), ("%d ways, %.2f degrees"):format(turns, most))
		Reel.stop(reel)
		Stage.close(s)
	end)
end
