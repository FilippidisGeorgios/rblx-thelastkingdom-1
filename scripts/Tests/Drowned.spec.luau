--!strict
--[[
	The Drowned One: what it decides (Server/Domain/DrownedBrain) and how high the water stands (Shared/World/Lake).
	Run: see Tests/TestRunner, or `node tools/luau/specs.js world Drowned`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Lake = require(ReplicatedStorage.Shared.World.Lake)
local DrownedBrain = require(ServerScriptService.Server.Domain.DrownedBrain)

local cfg = Config.get("Yards")
local D = cfg.Drowned
local WATER = { wet = cfg.wet, X0 = cfg.Lake.X0, X1 = cfg.Lake.X1, Z0 = cfg.Lake.Z0, Z1 = cfg.Lake.Z1 }

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

local function facts(over: any?): any
	local f = { swimmers = {}, dry = {}, riders = {}, wheel = nil } :: any
	for k, value in over or {} do
		f[k] = value
	end
	return f
end

-- Moves a point as the world does: straight to the goal, gathering speed. `each(now, here, action)` may change the facts.
local function swim(brain: any, from: Vector3, seconds: number, f: any, each: ((number, Vector3, any) -> any)?): (Vector3, { string }, number)
	local here, pace, now = from, 0, 100
	local seen: { string } = {}
	local dt = 0.05
	while now < 100 + seconds do
		local action = brain:update(now, here, f)
		if seen[#seen] ~= action.state then
			table.insert(seen, action.state)
		end
		if each and each(now, here, action) == false then
			break
		end
		if action.goal then
			local to = Vector3.new(action.goal.X - here.X, 0, action.goal.Z - here.Z)
			pace = math.min(action.speed, pace + D.Gather * dt)
			if to.Magnitude > 0.01 then
				here += to.Unit * math.min(pace * dt, to.Magnitude)
			end
		else
			pace = 0
		end
		now += dt
	end
	return here, seen, now - 100
end

return function(t: any)
	t.test("the height of the water goes evenly from one step to the next, and stays there", function()
		assert(Lake.between(12, 7, 100, 10, 90) == 12)
		assert(Lake.between(12, 7, 100, 10, 105) == 9.5)
		assert(Lake.between(12, 7, 100, 10, 130) == 7)
		assert(Lake.between(12, 7, 100, 0, 90) == 7, "no time at all: at once")
	end)

	t.test("who is in the water: low enough, and where the lake is", function()
		assert(Lake.has(Vector3.new(0, 12.5, -300), 12))
		assert(not Lake.has(Vector3.new(0, 15.6, -300), 12), "on a float: dry")
		assert(not Lake.has(Vector3.new(150, 4.6, -250), 12), "in the court behind the dam: dry")
		assert(not Lake.has(Vector3.new(0, 4.6, -300), 0), "the lake is let out")
		assert(not Lake.has(Vector3.new(0, 4.6, -300), nil))
		assert(not Lake.has(Vector3.new(0, 12, -100), 12), "in the first area")
	end)

	t.test("wandering it keeps far from whoever is dry, and somewhere they can see it", function()
		for seed = 1, 6 do
			local brain = DrownedBrain.new(D, WATER, false, seed)
			local me = v(20, -412)
			local near, far = math.huge, 0
			swim(brain, v(-40, -300), 150, facts({ dry = { me } }), function(now, here)
				if now > 130 then
					near = math.min(near, (here - me).Magnitude)
					far = math.max(far, (here - me).Magnitude)
				end
				return true
			end)
			assert(near > D.Shy * 0.72, ("seed %d: %.0f from somebody dry"):format(seed, near))
			assert(far < D.Leash + 70, ("seed %d: %.0f away"):format(seed, far))
		end
	end)

	t.test("it is always where there is water: never in the court, never beyond the walls", function()
		for seed = 1, 4 do
			local brain = DrownedBrain.new(D, WATER, true, seed)
			swim(brain, v(100, -300), 90, facts({ dry = { v(150, -260) } }), function(_, here)
				assert(cfg.wet(here.X, here.Z), ("seed %d: at %.0f, %.0f"):format(seed, here.X, here.Z))
				return true
			end)
		end
	end)

	t.test("somebody falls in: it knows after a moment, comes faster than anything, and has them", function()
		local brain = DrownedBrain.new(D, WATER, false, 1)
		local me = v(20, -412)
		local f = facts({ swimmers = { { id = "a", at = me, since = 0, free = true } } })
		local taken
		local _, seen, long = swim(brain, v(20, -412 + 70), 10, f, function(now, _, action)
			f.swimmers[1].since = now - 100
			taken = action.take
			return taken == nil
		end)
		assert(taken == "a")
		assert(seen[#seen] == "Hold" and table.find(seen, "Hunt"))
		-- out of the water in 1.1 s (fall, climb): there must be time for it, but not for a swim across the lake
		assert(long > 2 and long < 3.4, ("%.2f s from 70 away"):format(long))
	end)

	t.test("whoever has climbed out in time is left alone", function()
		local brain = DrownedBrain.new(D, WATER, false, 1)
		local me = v(20, -412)
		local f = facts({ swimmers = { { id = "a", at = me, since = 0, free = true } } })
		local nearest = math.huge
		swim(brain, v(20, -350), 14, f, function(now, here, action)
			assert(action.take == nil)
			if now < 101.1 then
				f.swimmers[1].since = now - 100
			else
				f.swimmers, f.dry = {}, { me }
				nearest = math.min(nearest, (here - me).Magnitude)
			end
			return true
		end)
		assert(nearest > 8, ("%.0f from them"):format(nearest))
	end)

	t.test("after it has had somebody it is gone for a while, whoever swims", function()
		local brain = DrownedBrain.new(D, WATER, false, 1)
		local me = v(20, -412)
		local f = facts({ swimmers = { { id = "a", at = me, since = 5, free = true }, { id = "b", at = me + v(20, 0), since = 5, free = true } } })
		local got: { string } = {}
		local times: { number } = {}
		swim(brain, v(20, -400), 40, f, function(now, _, action)
			if action.take then
				table.insert(got, action.take)
				table.insert(times, now)
				table.remove(f.swimmers, if action.take == "a" then 1 else 2)
			end
			return true
		end)
		assert(#got == 2 and got[1] == "a" and got[2] == "b")
		assert(times[2] - times[1] >= D.Away, ("only %.1f s between two"):format(times[2] - times[1]))
	end)

	t.test("somebody who may not be taken now (a scene, the first seconds after waking) is not hunted", function()
		local brain = DrownedBrain.new(D, WATER, false, 1)
		local _, seen = swim(brain, v(20, -400), 4, facts({ swimmers = { { id = "a", at = v(20, -412), since = 5, free = false } } }))
		assert(not table.find(seen, "Hunt") and not table.find(seen, "Hold"))
	end)

	t.test("something falls in: it comes, goes round the place, and goes away again", function()
		local brain = DrownedBrain.new(D, WATER, false, 2)
		local at = v(119, -317)
		brain:splash(100, at)
		local here, seen = swim(brain, v(40, -330), 20, facts({ dry = { v(150, -268) } }))
		assert(seen[1] == "Come" and seen[2] == "Search", table.concat(seen, " "))
		assert(seen[3] == "Off" or seen[3] == "Roam", table.concat(seen, " "))
		assert((here - at).Magnitude > 20)
	end)

	t.test("whoever stands long on what floats is struck from below; whoever goes on is not", function()
		local function stand(seconds: number): (string?, number, { string })
			local brain = DrownedBrain.new(D, WATER, false, 3)
			local me = v(10, -413)
			local f = facts({ dry = { me }, riders = { { float = "Float7", at = me, since = 0 } } })
			local struck, when = nil, 0
			local _, seen = swim(brain, v(60, -340), 12, f, function(now, _, action)
				if now - 100 < seconds then
					f.riders[1].since = now - 100
				else
					f.riders = {}
				end
				if action.knock then
					struck, when = action.knock, now - 100
				end
				return struck == nil
			end)
			return struck, when, seen
		end
		local struck, when = stand(20)
		assert(struck == "Float7" and when >= D.Knock and when < cfg.Float.Bears, ("struck at %.1f"):format(when))
		assert(stand(2) == nil, "two seconds: nothing comes")
		assert(stand(3.4) == nil, "it has come, and nobody is there any more")
	end)

	t.test("after its blow whoever fell has time to climb out", function()
		local brain = DrownedBrain.new(D, WATER, false, 3)
		local me = v(10, -413)
		local f = facts({ riders = { { float = "Float7", at = me, since = 5 } } })
		local struckAt, takenAt = nil :: number?, nil :: number?
		swim(brain, me + v(3, 0), 12, f, function(now, _, action)
			if action.knock then
				struckAt = now
				f.riders = {}
				f.swimmers = { { id = "a", at = me, since = 0, free = true } }
			end
			if struckAt then
				if f.swimmers[1] then
					f.swimmers[1].since = now - struckAt
				end
				takenAt = if action.take then now else nil
			end
			return takenAt == nil
		end)
		assert(struckAt and takenAt and takenAt - struckAt >= D.Rest, "taken too soon")
		assert((takenAt :: number) - (struckAt :: number) < 8, "and it does come back")
	end)

	t.test("the wheel: it comes, goes round, lies still before each wave, and then turns away", function()
		local brain = DrownedBrain.new(D, WATER, false, 4)
		local wheel = v(-164, -360)
		local waves: { number } = {}
		local lastRear = 0
		local _, seen = swim(brain, v(-60, -330), 30, facts({ dry = { wheel }, wheel = { at = wheel, hands = 1 } }), function(now, here, action)
			if action.state == "Rear" and (lastRear == 0 or now - lastRear > 2) then
				lastRear = now
				assert((here - wheel).Magnitude < D.Wheel.Ring + 6)
			end
			if action.wave then
				table.insert(waves, now)
				assert(now - lastRear >= D.Wheel.Rear - 0.01, "no warning before the wave")
				lastRear = 0
			end
			assert(cfg.wet(here.X, here.Z))
			return true
		end)
		assert(seen[1] == "Come" and seen[2] == "Circle" and seen[3] == "Rear" and seen[4] == "Wave" and seen[5] == "Turn", table.concat(seen, " "))
		assert(#waves >= 3 and #waves <= 6, ("%d waves in 30 s"):format(#waves))
		for i = 2, #waves do
			assert(waves[i] - waves[i - 1] >= D.Rest + D.Wheel.Rear, "two waves too near each other")
		end
	end)

	t.test("nobody turns any more: it forgets the wheel", function()
		local brain = DrownedBrain.new(D, WATER, false, 4)
		local wheel = v(-164, -360)
		local f = facts({ dry = { wheel }, wheel = { at = wheel, hands = 1 } })
		local _, seen = swim(brain, v(-140, -350), 14, f, function(now)
			f.wheel.hands = if now < 103 then 1 else 0
			return true
		end)
		assert(seen[#seen] == "Roam" or seen[#seen] == "Off", table.concat(seen, " "))
	end)

	t.test("a barrel or an arrow draws it off, from the wheel too, and not again at once", function()
		local brain = DrownedBrain.new(D, WATER, false, 5)
		local wheel, barrel = v(-164, -360), v(-100, -330)
		local f = facts({ dry = { wheel }, wheel = { at = wheel, hands = 1 } })
		local longest = 0
		swim(brain, v(-150, -350), 12, f, function(now, here, action)
			if math.abs(now - 102) < 0.02 then
				assert(brain:lure(now, here, barrel))
			elseif math.abs(now - 104) < 0.02 then
				assert(not brain:lure(now, here, barrel), "twice within a breath")
			end
			if now > 102.1 and now < 102 + D.Lure.Seconds - 0.1 then
				assert(action.state == "Lured", action.state)
				longest = math.max(longest, (here - wheel).Magnitude)
			end
			return true
		end)
		assert(longest > 45, ("only %.0f from the wheel"):format(longest))
	end)

	t.test("however far off the barrel fell: it gets there, stays a while, and goes about its business again", function()
		local brain = DrownedBrain.new(D, WATER, false, 5)
		local from, barrel = v(80, -334), v(-70, -340)
		local found: number?, left: number? = nil, nil
		assert((from - barrel).Magnitude < D.Lure.Within and (from - barrel).Magnitude > 140)
		assert(brain:lure(100, from, barrel))
		swim(brain, from, 30, facts({ dry = { v(-164, -360) } }), function(now, here, action)
			if not found and (here - barrel).Magnitude < 5 then
				found = now
			end
			if found and not left and action.state ~= "Lured" then
				left = now
			end
			return true
		end)
		assert(found, "it never came there")
		assert(left and left - (found :: number) > D.Lure.Seconds - 1, "it did not stay")
		assert((left :: number) - (found :: number) < D.Lure.Seconds + 1.5, "it stays for ever")
	end)

	t.test("a splash that it hears from afar: it goes to the very place, then round it, then leaves it", function()
		local brain = DrownedBrain.new(D, WATER, false, 5)
		local from, at = v(100, -358), v(-131, -368)
		brain:splash(100, at)
		local least, states = math.huge, {}
		swim(brain, from, 26, facts({}), function(_, here, action)
			least = math.min(least, (here - at).Magnitude)
			states[action.state] = true
			return true
		end)
		assert(least < 5, ("no nearer than %.1f"):format(least))
		assert(states.Come and states.Search and states.Roam, "it does not come, look and leave")
	end)

	t.test("but nothing draws it from somebody who swims", function()
		local brain = DrownedBrain.new(D, WATER, false, 5)
		local f = facts({ swimmers = { { id = "a", at = v(0, -400), since = 3, free = true } } })
		assert(brain:lure(100, v(0, -340), v(60, -340)))
		assert(brain:update(100.1, v(0, -340), f).state == "Hunt")
	end)
end
