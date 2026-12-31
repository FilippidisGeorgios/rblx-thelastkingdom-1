--!strict
--[[
	Overseer.spec (TestService.Tests): what the Overseer of the Great Pit does next (Server/Domain/OverseerBrain).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Config = require(ReplicatedStorage.Shared.Config)
local Lamp = require(ReplicatedStorage.Shared.World.Lamp)
local Track = require(ReplicatedStorage.Shared.World.Track)
local OverseerBrain = require(ServerScriptService.Server.Domain.OverseerBrain)

local P = Config.get("Pit")
local road, shape = Track.spiral(P), Track.shape(P)

local function dice(seed: number): () -> number
	local r = Random.new(seed)
	return function()
		return r:NextNumber()
	end
end

-- He is let go at t = 100, with the cart at `cart`.
local function awake(cart: number, seed: number?): any
	local brain = OverseerBrain.new(P, road, shape, dice(seed or 1))
	brain:begin(100, cart)
	return brain
end

-- Runs from `from` for `seconds`, ten times a second; `told(now)` says how things stand, `on(now, act, brain)` hears what he does.
local function run(brain: any, from: number, seconds: number, told: (number) -> any, on: ((number, any, any) -> ())?)
	for i = 0, math.floor(seconds * 10) do
		local now = from + i * 0.1
		local act = brain:update(now, told(now))
		if on then
			on(now, act, brain)
		end
	end
end

local function soul(id: string, degrees: number, stone: boolean): any
	local s = road:sAt(degrees)
	return { id = id, at = road:at(s).Position + Vector3.new(0, 3, 0), s = s, stone = stone }
end

return function(t: any)
	t.test("before the showing he stands with his back to the gate, whatever happens", function()
		local brain = OverseerBrain.new(P, road, shape, dice(1))
		run(brain, 50, 30, function()
			return { cart = 13, stretch = 1, souls = { soul("a", 180, false) } }
		end, function(_, act)
			assert(act.state == nil, "he moves")
		end)
		assert(brain.state.mode == "Still", brain.state.mode)
		local gate = Lamp.azimuth(P, Vector3.new(-153, 0, -980))
		assert(math.abs(Lamp.wrap(brain.state.yaw - gate)) > 2.4, "he looks at the gate")
	end)

	t.test("the showing: the light is on the dead man when it was meant to be, and nowhere near the gate until then", function()
		local brain = OverseerBrain.new(P, road, shape, dice(1))
		local at = road:at(P.Showing.Walks).Position
		local st = brain:show(100, at, P.Showing.Before, 13)
		local pose = Lamp.pose(P, road, st, 100 + P.Showing.Before, 2)
		assert(math.abs(Lamp.wrap(pose.yaw - Lamp.azimuth(P, at))) < 0.05, ("off by %.2f"):format(Lamp.wrap(pose.yaw - Lamp.azimuth(P, at))))
		assert(st.spin and st.spin < 0 and st.spin > -1.2, "he spins like a top")
		local cart = road:at(13).Position + Vector3.new(0, 3, 0)
		for k = 0, 20 do
			assert(not Lamp.lights(P, Lamp.pose(P, road, st, 100 + (P.Showing.Before - 0.4) * k / 20, 2), cart), "it is on the cart already")
		end
	end)

	t.test("nobody is stone: he only goes round, and never cheats on the first stretch", function()
		local brain = awake(100)
		run(brain, 100, 40, function(now)
			brain:stirs(now)
			return { cart = 100, stretch = 1, souls = { soul("a", 210, false) } }
		end, function(_, act)
			assert(act.state == nil, "he does something else")
		end)
	end)

	t.test("on the second stretch he stops now and then and looks back; the light is never on them twice within 1.7 s", function()
		for seed = 1, 6 do
			local cart = road:sAt(330)
			local brain = awake(cart, seed)
			local at = road:at(cart).Position + Vector3.new(0, 3, 0)
			local halts, last, lit = 0, nil :: number?, false
			run(brain, 100, 150, function(now)
				brain:stirs(now)
				return { cart = cart, stretch = 2, souls = { soul("a", 330, false) } }
			end, function(now, act)
				if act.state and act.state.mode == "Halt" then
					halts += 1
					-- (one hears it well before it comes back)
					assert(not Lamp.lights(P, Lamp.pose(P, road, act.state, now, at.Y - 3), at), "he stops with the light on them")
				end
				local is = Lamp.lights(P, Lamp.pose(P, road, brain.state, now, at.Y - 3), at)
				if is and not lit and last then
					assert(now - (last :: number) > 1.7, ("seed %d: again after %.1f s"):format(seed, now - (last :: number)))
				end
				if is then
					last = now
				end
				lit = is
			end)
			assert(halts >= 3 and halts <= 16, ("seed %d: %d stops in two and a half minutes"):format(seed, halts))
		end
	end)

	t.test("somebody is stone: he comes, and takes them, and goes home", function()
		local brain = awake(300)
		local modes, taken = {}, nil :: string?
		local stone = true
		run(brain, 100, 40, function(now)
			return { cart = 300, stretch = 2, souls = if stone then { soul("a", 330, now > 103) } else {} }
		end, function(now, act)
			if act.state then
				table.insert(modes, act.state.mode)
			end
			if act.take then
				assert(taken == nil, "twice")
				taken = act.take
				assert(now - 103 > P.Lamp.Quickest and now - 103 < 8, ("after %.1f s"):format(now - 103))
				stone = false
			end
		end)
		assert(taken == "a", "he does not take them")
		assert(table.concat(modes, " "):find("^Round? ?Fetch Take Back Round") or table.concat(modes, " "):find("Fetch Take Back Round"), table.concat(modes, " "))
	end)

	t.test("whoever is free again in time is not taken: he searches the ledge, and goes home", function()
		local brain = awake(300)
		local modes = {}
		run(brain, 100, 40, function(now)
			brain:stirs(now)
			return { cart = 300, stretch = 1, souls = { soul("a", 330, now > 103 and now < 107.4) } }
		end, function(_, act)
			assert(act.take == nil, "he takes them all the same")
			if act.state then
				table.insert(modes, act.state.mode)
			end
		end)
		assert(table.concat(modes, " "):find("Fetch Search Back Round"), table.concat(modes, " "))
	end)

	t.test("free again before his lamp is there: he turns back half way", function()
		local brain = awake(300)
		local modes = {}
		run(brain, 100, 20, function(now)
			brain:stirs(now)
			return { cart = 300, stretch = 1, souls = { soul("a", 330, now > 103 and now < 104.6) } }
		end, function(_, act)
			if act.state then
				table.insert(modes, act.state.mode)
			end
		end)
		assert(table.concat(modes, " "):find("Fetch Back Round"), table.concat(modes, " "))
	end)

	t.test("one is freed, the other beside them is not: he takes the other", function()
		local brain = awake(300)
		local taken = nil :: string?
		run(brain, 100, 30, function(now)
			return {
				cart = 300,
				stretch = 1,
				souls = if taken then {} else { soul("a", 330, now > 103 and now < 106), soul("b", 338, now > 103.5) },
			}
		end, function(_, act)
			taken = taken or act.take
		end)
		assert(taken == "b", tostring(taken))
	end)

	t.test("at the very top his mast is too short: he comes, reaches, searches, and takes nobody", function()
		local brain = awake(20)
		local searched = false
		run(brain, 100, 30, function(now)
			return { cart = 20, stretch = 1, souls = { soul("a", 160, now > 102 and now < 114) } }
		end, function(_, act)
			assert(act.take == nil, "he takes them")
			searched = searched or (act.state ~= nil and act.state.mode == "Search")
		end)
		assert(searched, "he did not even look")
	end)

	t.test("a noise draws the light, for as long as it lasts and three seconds more", function()
		local brain = awake(150)
		local at = road:at(road:sAt(245)).Position
		local first, left = nil :: number?, nil :: number?
		run(brain, 100, 25, function(now)
			if now > 104 and now < 110 then
				brain:noise(at, now)
			end
			return { cart = 150, stretch = 1, souls = { soul("a", 240, false) } }
		end, function(now, act)
			if act.state and act.state.mode == "Point" then
				assert(not first, "again and again")
				first = now
			elseif act.state and first and not left then
				left = now
			end
		end)
		assert(first and left, "he does not hear it")
		assert((left :: number) > 112.5 and (left :: number) < 114, ("he turns away at %.1f"):format(left :: number))
		local p = Lamp.pose(P, road, { mode = "Point", t = 0, yaw = 1, to = Lamp.azimuth(P, at), from = Lamp.home(P), lamp = Lamp.home(P) }, 2, -6)
		assert(math.abs(Lamp.wrap(p.yaw - Lamp.azimuth(P, at))) < 0.01, "he looks elsewhere")
	end)

	t.test("a stone soul counts more than any noise", function()
		local brain = awake(150)
		local fetched = false
		run(brain, 100, 12, function(now)
			brain:noise(road:at(400).Position, now)
			return { cart = 150, stretch = 1, souls = { soul("a", 240, now > 106) } }
		end, function(now, act)
			if act.state and act.state.mode == "Fetch" then
				fetched = true
				assert(now < 106.3, "he lingers")
			end
		end)
		assert(fetched, "he does not come")
	end)

	t.test("when nothing moves for long he comes and looks where they are", function()
		local brain = awake(150)
		local said, count = false, 0
		run(brain, 100, 110, function()
			return { cart = 150, stretch = 1, souls = { soul("a", 241, false) } }
		end, function(now, act)
			assert(act.take == nil, "he takes somebody who is not stone")
			if act.say == "Looks" then
				said = true
				count += 1
				assert(now - 100 > P.Lamp.Bored, "too soon")
			end
		end)
		assert(said and count <= 3, ("%d times"):format(count))
	end)

	t.test("a rock comes down: the light stays on it, and then he comes to see who did it", function()
		local brain = awake(600)
		local at = road:at(road:sAt(621)).Position
		brain:noise(at, 101)
		brain:looks()
		local pointed, came, said = nil :: number?, nil :: number?, false
		run(brain, 101, 14, function()
			return { cart = 600, stretch = 3, souls = { soul("a", 600, false) } }
		end, function(now, act)
			if act.state and act.state.mode == "Point" then
				pointed = now
			elseif act.state and act.state.mode == "Fetch" then
				came = came or now
				said = said or act.say == "Looks"
			end
			assert(act.take == nil, "he takes somebody who is not stone")
		end)
		assert(pointed and came and said, "he does not come")
		assert(came - pointed >= P.Lamp.Point.Stay, ("he comes %.1f s after it"):format(came - pointed))
	end)

	t.test("whoever turns to stone again under his lamp has less time; and he had to come first", function()
		local brain = awake(600)
		local free, again = nil :: number?, nil :: number?
		local first, second = nil :: number?, nil :: number?
		run(brain, 101, 30, function(now)
			-- stone at 103, out of it when his lamp is nearly there; stone again as soon as he looks for them
			if not free and now > 107.4 then
				free = now
			end
			if free and not again and brain.state.mode == "Search" and now - brain.state.t > 1 then
				again = now
			end
			return { cart = 600, stretch = 3, souls = { soul("a", 560, (now > 103 and not free) or again ~= nil) } }
		end, function(now, act)
			if act.state and act.state.mode == "Fetch" and not second then
				if first then
					assert(act.state.there, "he does not know that he is there")
				else
					first = now
					assert(not act.state.there, "he is there before he has come")
				end
			end
			if act.take then
				second = second or now
			end
		end)
		assert(first and again and second, "he never has them")
		assert(second - again < P.Lamp.There + 0.4, ("it takes him %.1f s"):format(second - again))
		assert(P.Stone.Presses / 7 > P.Lamp.There, "seven presses a second are enough under his lamp")
		assert(P.Stone.Presses / 5 < P.Lamp.Quickest, "five presses a second are too few when he has to come")
	end)

	t.test("after the blast he goes round twice as fast, in red, and kneels at the mouth when they are in", function()
		local brain = awake(740)
		local st = brain:turnsRed(105, 740)
		assert(st.red and math.abs(st.spin or 0) > 1.6, "not red, or slow")
		brain:kneel()
		local act = brain:update(106, { cart = 740, stretch = 3, souls = { soul("a", 720, false) } })
		assert(act.state and act.state.mode == "Kneel" and act.state.red, "he does not kneel")
		run(brain, 106, 20, function()
			return { cart = 740, stretch = 3, souls = { soul("a", 720, true) } }
		end, function(_, later)
			assert(later.state == nil and later.take == nil, "he gets up again")
		end)
		assert(brain:ride(130, 740).mode == "Ride" and brain:gone(150, 740).mode == "Gone", "the end")
	end)

	t.test("whatever happens, the lamp and his feet never jump", function()
		for seed = 1, 4 do
			local r = Random.new(seed)
			local cart = 160
			local brain = awake(cart, seed)
			local stoneFrom, stoneTill = 0, 0
			local last: any = nil
			run(brain, 100, 170, function(now)
				if r:NextNumber() < 0.004 then
					brain:noise(road:at(r:NextNumber() * 700).Position, now)
				end
				if now > stoneTill + 6 and r:NextNumber() < 0.01 then
					stoneFrom, stoneTill = now, now + 2 + r:NextNumber() * 7
				end
				cart = math.min(700, cart + 0.6)
				brain:stirs(now)
				return {
					cart = cart,
					stretch = if cart < 180 then 1 elseif cart < 440 then 2 else 3,
					souls = { soul("a", road:degAt(cart), now >= stoneFrom and now < stoneTill) },
				}
			end, function(now)
				local p = Lamp.pose(P, road, brain.state, now, road:at(cart).Position.Y)
				if last then
					assert((p.lamp - last.lamp).Magnitude < 5.4, ("seed %d: the lamp jumps %.1f in %s"):format(seed, (p.lamp - last.lamp).Magnitude, brain.state.mode))
					assert((p.feet - last.feet).Magnitude < 2.2, ("seed %d: he jumps %.1f in %s"):format(seed, (p.feet - last.feet).Magnitude, brain.state.mode))
				end
				last = p
			end)
		end
	end)
end
