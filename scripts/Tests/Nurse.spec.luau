--!strict
--[[
	Nurse.spec
	What the Nurse of the Pest House decides (Server/Domain/NurseBrain), played in the real house (configs/PestHouse,
	Shared/World/PestPlan) with people made of numbers: each state and each way out of it, and the laws that hold in all of them. She is in no
	ring of light and goes through none, she goes through no wall, she takes nobody before the step back in the corridor, and nobody who
	has fire.

	Location: TestService.Tests.Nurse.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PestPlan = require(ReplicatedStorage.Shared.World.PestPlan)
local NurseBrain = require(ServerScriptService.Server.Domain.NurseBrain)
local House: any = require(ReplicatedStorage.Config.PestHouse)

local V = Vector3.new
local N = House.Nurse
local TICK = 0.1

local function apart(a: Vector3, b: Vector3): number
	return V(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- the same chances every time
local function dice(seed: number): () -> number
	local n = seed
	return function(): number
		n = (n * 16807) % 2147483647
		return n / 2147483647
	end
end

type Body = { id: any, at: Vector3, look: Vector3, lit: boolean, alive: boolean }

--[[
	A small house to play in: her brain, the people, the fires that burn. `run(seconds, each)` lets time pass; `each(now)` moves the people.
	After every step the laws are asked.
]]
local function stage(seed: number?, pace: number?)
	local S = {
		brain = NurseBrain.new(House, dice(seed or 7), pace),
		people = {} :: { Body },
		fires = {} :: { PestPlan.Ring },
		now = 0,
		front = nil :: number?,
		next = House.Fires[1].at :: Vector3?,
		log = {} :: { { kind: string, id: any?, now: number } },
		strict = true, -- ask the laws
	}
	function S.add(id: any, at: Vector3, lit: boolean?): Body
		local b: Body = { id = id, at = at, look = V(0, 0, -1), lit = lit == true, alive = true }
		table.insert(S.people, b)
		return b
	end
	function S.rings(): { PestPlan.Ring }
		local out: { PestPlan.Ring } = {}
		for _, b in S.people do
			if b.alive and b.lit then
				table.insert(out, { at = b.at, r = House.Torch.Ring })
			end
		end
		for _, f in S.fires do
			table.insert(out, f)
		end
		return out
	end
	function S.sight(): any
		local living = {}
		for _, b in S.people do
			if b.alive then
				table.insert(living, { id = b.id, at = b.at, look = b.look, lit = b.lit })
			end
		end
		return { people = living, rings = S.rings(), fires = S.fires, next = S.next, front = S.front }
	end
	function S.count(kind: string): number
		local n = 0
		for _, e in S.log do
			if e.kind == kind then
				n += 1
			end
		end
		return n
	end
	function S.run(seconds: number, each: ((now: number) -> ())?): any
		local till = S.now + seconds
		while S.now < till - 1e-6 do
			S.now += TICK
			if each then
				each(S.now)
			end
			local brain = S.brain
			local was, wasHere, state = brain.at, brain.here, brain.state
			local sight = S.sight()
			local events = brain:step(S.now, TICK, sight)
			for _, e in events do
				table.insert(S.log, { kind = e.kind, id = e.id, now = S.now })
				if e.kind == "take" then
					assert(brain.gesture, "nobody is taken before the step back")
					for _, b in S.people do
						if b.id == e.id then
							assert(not PestPlan.inRing(b.at.X, b.at.Z, sight.rings), "whoever has fire is not taken")
							assert(House.isDark(b.at), "nobody is taken where she cannot come")
							assert(apart(b.at, brain.at) <= N.Reach + 0.05, "a touch is a touch")
							b.alive = false
						end
					end
					brain:caught(S.now, e.id)
				end
			end
			if S.strict and brain.here then
				local at = brain.at
				assert(at.X == at.X and at.Z == at.Z, "she is somewhere")
				if brain.state ~= "Scene" and brain.state ~= "Leave" then
					for _, ring in sight.rings do
						local into = ring.r - apart(at, ring.at)
						assert(into <= N.Burn + 0.01 or S.now < brain.thrown, ("%s: she stands %.2f inside a ring"):format(brain.state, into))
					end
				end
				if wasHere and brain.state == state then
					local far = apart(at, was)
					local most = math.max(House.Corridor.Back, House.Gust.Haste) * (pace or 1) * TICK + 0.05
					assert(far <= most, ("%s: %.2f in one step"):format(state, far))
					if far > 0.05 and brain.state ~= "Scene" and brain.state ~= "Leave" then
						assert(
							brain.plan:sees(was.X, was.Z, at.X, at.Z) and brain.plan:near(at.X, at.Z, 1.2) ~= nil,
							("%s: through a wall at %.1f %.1f"):format(state, at.X, at.Z)
						)
					end
				end
			end
		end
		return S.brain
	end
	-- the corridor is behind them: she may go where she likes
	function S.free(at: Vector3?): any
		local brain = S.brain
		brain.gesture = true
		brain.state = "Far"
		brain.here = true
		brain.at = at or V(-139.5, House.Floor, -184)
		brain.till = math.huge
		return brain
	end
	return S
end

-- somebody who goes along a way at a speed (and stands at its end)
local function walker(b: Body, plan: any, stops: { Vector3 }, speed: number): (now: number) -> ()
	local way: { Vector3 } = {}
	local from = b.at
	for _, stop in stops do
		local part = plan:way(from.X, from.Z, stop.X, stop.Z)
		assert(part, ("no way to %.0f %.0f"):format(stop.X, stop.Z))
		for _, p in part :: { Vector3 } do
			table.insert(way, p)
		end
		from = stop
	end
	return function(_: number)
		local left = speed * TICK
		while left > 0 and #way > 0 do
			local to = V(way[1].X - b.at.X, 0, way[1].Z - b.at.Z)
			if to.Magnitude > 0.01 then
				b.look = to.Unit
			end
			if to.Magnitude <= left then
				left -= to.Magnitude
				b.at = way[1]
				table.remove(way, 1)
			else
				b.at += to.Unit * left
				left = 0
			end
		end
	end
end

return function(t: any)
	local people = PestPlan.new(House, 1) -- the ways of a living body

	--======================================================================
	-- THE CORRIDOR
	--======================================================================
	-- the dark comes from pair to pair, as Trial/PestHouse makes it, and stops before a torch
	local function darkness(S: any, body: Body?): (now: number) -> ()
		local dusk = NurseBrain.dusk(House)
		return function(now: number)
			if S.brain.state == "Wait" then
				S.brain:enter()
			end
			if S.brain.state == "Scene" then
				dusk:step(now, if body and body.lit then body.at.X else nil)
				S.front = dusk.front
			end
		end
	end

	t.test("the dark: the farthest pair at once, a moment alone, then one after the other, and it stops before a torch", function()
		local C, pairsAt = House.Corridor, House.Pairs
		local dusk = NurseBrain.dusk(House)
		assert(dusk.front == nil)
		assert(dusk:step(0, -25) == #pairsAt and dusk.front == pairsAt[#pairsAt], "the farthest first")
		assert(dusk:step(C.First - 0.05, -25) == nil, "alone for a moment")
		assert(dusk:step(C.First, -25) == #pairsAt - 1)
		assert(dusk:step(C.First + C.Every - 0.05, -25) == nil)
		local now = C.First
		for _ = 1, 40 do
			now += C.Every
			dusk:step(now, -25)
		end
		local front = dusk.front :: number
		assert(front < -25 - House.Torch.Ring, "what burns in the ring burns on")
		assert(pairsAt[dusk.pair - 1] >= -25 - House.Torch.Ring, "and everything before it is dark")
		-- he goes back: the dark comes after him; his torch goes out: it takes all of them
		now += C.Every
		assert(dusk:step(now, 10) ~= nil)
		for _ = 1, 40 do
			now += C.Every
			dusk:step(now, nil)
		end
		assert(dusk.pair == 1 and dusk.front == pairsAt[1])
	end)

	t.test("before the corridor she is not there, whatever they do", function()
		local S = stage()
		S.add("a", V(-120, 2.3, -160), false)
		local brain = S.run(30)
		assert(brain.state == "Wait" and not brain.here and #S.log == 0)
	end)

	t.test("the corridor: she comes with the dark, stops twenty off, and goes back when they come forward", function()
		local S = stage()
		local a = S.add("a", V(-25, 2.3, -103), true)
		local brain = S.run(0.1, darkness(S, a))
		assert(brain.here and apart(brain.at, House.Corridor.Corner) < 3, "she begins at the far end")
		local dark = darkness(S, a)
		S.brain.state = "Wait"
		S.run(11, dark)
		assert(S.count("stopped") == 1, "she has stopped before the torch")
		local gap = a.at.X - brain.at.X
		assert(math.abs(gap - House.Corridor.Stop) < 1.5, ("she stands %.1f off"):format(gap))
		assert(brain.face.X > 0.99, "and looks at them")
		assert(not brain.gesture and S.count("gesture") == 0, "nothing has happened yet")

		-- a step forward
		local x = brain.at.X
		S.run(0.6, function(now)
			dark(now)
			a.at -= V(16 * TICK, 0, 0)
		end)
		assert(brain.at.X < x - 5, "she goes back with them")
		assert(brain.gesture and S.count("gesture") == 1, "and that is the gesture")
		S.run(0.8, dark)
		assert(math.abs((a.at.X - brain.at.X) - House.Corridor.Stop) < 2.5, "still twenty")

		-- and on, to the end and round the corner
		S.run(9, function(now)
			dark(now)
			a.at = V(math.max(a.at.X - 16 * TICK, -130), 2.3, -103)
			if brain.state == "Scene" and brain.here then
				local g = a.at.X - brain.at.X
				assert(g > House.Torch.Ring + 1 and g < 28, ("the distance stays: %.1f"):format(g))
			end
		end)
		assert(S.count("corner") == 1 and brain.state == "Gone" and not brain.here, "round the corner, and gone: " .. brain.state)
	end)

	t.test("the corridor: whoever only stands is not taken; she comes a step nearer, and no nearer than that", function()
		local S = stage()
		local a = S.add("a", V(-25, 2.3, -103), true)
		local brain = S.run(60, darkness(S, a))
		assert(brain.state == "Scene" and brain.here and a.alive)
		local gap = a.at.X - brain.at.X
		assert(gap < House.Corridor.Stop - 2 and gap >= House.Corridor.Nearest - 0.6, ("she stands %.1f off"):format(gap))
		assert(S.count("gesture") == 0)
	end)

	t.test("the corridor: whoever runs at her does not get her into his ring", function()
		for _, speed in { 16, 24 } do
			local S = stage()
			local a = S.add("a", V(-25, 2.3, -103), true)
			local dark = darkness(S, a)
			S.run(10, dark)
			S.run(6, function(now)
				dark(now)
				a.at = V(math.max(a.at.X - speed * TICK, -132), 2.3, -103)
				if S.brain.state == "Scene" then
					local g = a.at.X - S.brain.at.X
					assert(g >= House.Torch.Ring + 0.9 or S.brain.at.X <= House.Corridor.Corner.X + 0.1, ("%d: %.1f"):format(speed, g))
				end
			end)
			assert(S.count("gesture") == 1 and S.count("take") == 0)
		end
	end)

	t.test("the corridor: they go back, she follows slowly and stays off", function()
		local S = stage()
		local a = S.add("a", V(-60, 2.3, -103), true)
		local dark = darkness(S, a)
		S.run(10, dark)
		local x = S.brain.at.X
		S.run(2, function(now)
			dark(now)
			a.at += V(16 * TICK, 0, 0)
		end)
		assert(S.brain.at.X > x and S.brain.at.X < x + 9, ("she has come %.1f"):format(S.brain.at.X - x))
		assert(S.count("gesture") == 0, "that was no step forward")
	end)

	t.test("the corridor: whoever comes without fire is waited for at arm's length, and not taken", function()
		local S = stage()
		local a = S.add("a", V(-25, 2.3, -103), false)
		S.run(30, darkness(S, a))
		assert(a.alive and S.count("take") == 0)
		assert(a.at.X - S.brain.at.X >= N.Least - 0.5)
	end)

	t.test("the corridor: nobody is in it; she waits in the dark and nothing breaks", function()
		local S = stage()
		S.run(20, darkness(S, nil))
		assert(S.brain.state == "Scene" and S.brain.here)
	end)

	--======================================================================
	-- THE LAWS, IN THE WHOLE HOUSE
	--======================================================================
	t.test("she goes from one dark place to another and comes no nearer than she may", function()
		local S = stage()
		local a = S.add("a", V(-139.5, 2.3, -118), true)
		local brain = S.free(V(-97, 2.3, -206))
		local least, went, was = math.huge, 0, brain.at
		S.run(40, function(_)
			least = math.min(least, apart(a.at, brain.at))
			went += apart(brain.at, was)
			was = brain.at
		end)
		assert(brain.state == "Far")
		assert(least >= N.Keep - 6, ("she came to %.1f"):format(least))
		-- (she stands a while where she has come up, and what is far round the walls she does not walk)
		assert(went > 40, ("and does not only stand: %.0f"):format(went))
	end)

	t.test("she stands at the edge of the light, looks at them, and goes away again", function()
		local stood, off, seconds = 0, {}, {}
		for seed = 1, 12 do
			local S = stage(seed * 91)
			local a = S.add("a", V(-139.5, 2.3, -150), true)
			local brain = S.free(V(-139.5, 2.3, -186))
			brain.till = 0
			local began: number? = nil
			S.run(45, function(now)
				if brain.state == "Edge" and brain.standing then
					local far = apart(a.at, brain.at)
					assert(far >= N.Edge.Near - 0.6 and far <= N.Edge.Far + 5.5, ("%.1f off"):format(far))
					if not began then
						began = now
						stood += 1
						table.insert(off, far)
					end
					assert(now - (began :: number) <= N.Edge.Stand[2] + 0.3, "not for ever")
					if now - (began :: number) > 1.2 then
						local to = V(a.at.X - brain.at.X, 0, a.at.Z - brain.at.Z).Unit
						assert(brain.face:Dot(to) > 0.98, "she looks at them")
					end
				elseif began then
					table.insert(seconds, now - began)
					began = nil
				end
			end)
			assert(S.count("take") == 0)
		end
		assert(stood >= 18, ("%d times in twelve plays of 45 seconds"):format(stood))
	end)

	t.test("a step forward is a step of hers back, and she is never in the ring", function()
		for seed = 1, 6 do
			local S = stage(seed)
			local a = S.add("a", V(-139.5, 2.3, -150), true)
			local brain = S.free(V(-139.5, 2.3, -164))
			brain.state, brain.target, brain.standing, brain.till = "Edge", "a", true, 100
			-- he walks at her
			S.run(3, function(_)
				local to = V(brain.at.X - a.at.X, 0, brain.at.Z - a.at.Z)
				if brain.here and to.Magnitude > 1 then
					local there = a.at + to.Unit * 10 * TICK
					if people:isFree(there.X, there.Z) then
						a.at = there
					end
				end
			end)
			if brain.here then
				assert(apart(a.at, brain.at) >= House.Torch.Ring - 0.1)
			else
				assert(S.count("burnt") == 1, "she was driven into a corner: burnt")
			end
		end
	end)

	t.test("driven into a corner she shrieks and is gone, and comes back far from everybody", function()
		local S = stage()
		-- the south-west corner of the cold room: walls on two sides
		local a = S.add("a", V(80, 2.3, -128), true)
		local brain = S.free(V(68, 2.3, -121))
		brain.state, brain.target, brain.standing, brain.till = "Edge", "a", true, 100
		S.run(6, function(_)
			local to = V(66 - a.at.X, 0, -112 - a.at.Z)
			if to.Magnitude > 2 and brain.here then
				a.at += to.Unit * 22 * TICK
			end
		end)
		assert(S.count("burnt") == 1, "burnt back")
		assert(brain.state == "Gone" and not brain.here)
		local at = S.now
		S.run(30, function(now)
			if brain.here and S.count("back") == 1 and at > 0 then
				assert(now - at >= N.Gone.Burnt - 6.5, "not at once")
				assert(apart(brain.at, a.at) >= N.Again - 2, "and not near")
				at = -1
			end
		end)
		assert(S.count("back") == 1)
	end)

	t.test("a flame that is lit over her throws her back or burns her: a second later she is in no ring", function()
		local at = House.Fires[2].at
		for _, from in { V(-28, 2.3, -187), V(-50, 2.3, -150), V(-35, 2.3, -174), V(-16, 2.3, -172), V(-26, 2.3, -162) } do
			local S = stage()
			S.add("a", V(at.X + 3, 2.3, at.Z), true)
			local brain = S.free(from)
			brain.till = math.huge
			table.insert(S.fires, { at = at, r = House.Fire.Ring })
			S.strict = false
			S.run(1)
			S.strict = true
			S.run(20)
			assert(not brain.here or apart(brain.at, at) >= House.Fire.Ring - 0.1)
		end
	end)

	t.test("a fever fire catches: she is gone for so long; near it, it caught her too", function()
		local S = stage()
		S.add("a", V(-121, 2.3, -200), true)
		local brain = S.free(V(-121, 2.3, -186))
		assert(brain:fired(0, House.Fires[1].at) == true, "she was near: she cries out")
		assert(brain.state == "Gone" and not brain.here)
		table.insert(S.fires, { at = House.Fires[1].at, r = House.Fire.Ring })
		S.run(N.Gone.Fire - 0.5)
		assert(not brain.here)
		S.run(4)
		assert(brain.here and S.count("back") == 1)

		local T = stage()
		T.add("a", V(-35, 2.3, -168), true)
		local other = T.free(V(-139.5, 2.3, -130))
		assert(other:fired(0, House.Fires[2].at) == false, "far off she only goes")
	end)

	--======================================================================
	-- WITHOUT FIRE
	--======================================================================
	t.test("whoever has no fire for four seconds is come for, and she is quicker and quicker", function()
		local S = stage()
		local a = S.add("a", V(-139.5, 2.3, -190), false)
		a.look = V(0, 0, 1) -- (he has her before his eyes: she comes the whole way)
		local brain = S.free(V(-139.5, 2.3, -126))
		S.run(N.Dark - 0.2)
		assert(brain.state == "Far", "not yet")
		S.run(0.4)
		assert(brain.state == "Come")
		local first = brain.speed
		S.run(N.Grow + 0.2)
		assert(brain.speed > first + 4 and brain.speed <= N.Speeds.Come + 0.1, ("%.1f, then %.1f"):format(first, brain.speed))
		S.run(6)
		assert(not a.alive and S.count("take") == 1, "and she has him")
		assert(brain.state == "Gone" and not brain.here)
	end)

	t.test("a touch is a touch: whoever walks into her without fire is hers, however short a time it is out", function()
		for _, state in { "Far", "Edge" } do
			local S = stage(3)
			local a = S.add("a", V(-130, 2.3, -160), true)
			a.look = V(0, 0, 1)
			local brain = S.free(V(-130, 2.3, -140))
			brain.state = state
			brain.target, brain.standing, brain.till = "a", state == "Edge", math.huge
			S.run(1)
			assert(a.alive and brain.state == state)
			-- a second without it, and straight at her
			a.lit = false
			S.run(3.4, function(_)
				local to = V(brain.at.X - a.at.X, 0, brain.at.Z - a.at.Z)
				if a.alive and to.Magnitude > 0.5 then
					a.at += to.Unit * math.min(24 * TICK, to.Magnitude)
				end
			end)
			assert(not a.alive and S.count("take") == 1, state .. ": he goes through her")
		end
		-- with it he does not get so near
		local S = stage(3)
		local a = S.add("a", V(-130, 2.3, -160), true)
		S.free(V(-130, 2.3, -140))
		S.run(3, function(_)
			a.at += V(0, 0, 16 * TICK) * (if a.at.Z < -130 then 1 else 0)
		end)
		assert(a.alive)
	end)

	t.test("far from him and out of his sight she is nearer a breath later, and never before his eyes", function()
		for seed = 1, 6 do
			local S = stage(seed * 31)
			local a = S.add("a", V(-139.5, 2.3, -190), false)
			a.look = V(math.sin(seed), 0, math.cos(seed))
			-- (she is in the linen room, at the other end of the house)
			local brain = S.free(V(-14, 2.3, -120))
			local gone, back, out, was = 0, 0, 0, true
			S.run(14, function(now)
				if not brain.here and a.alive then
					gone += TICK
				elseif not was then
					back = now
					local far = apart(brain.at, a.at)
					assert(far > 20 and far < N.Skip.Near[2] + 30, ("she is %.0f off"):format(far))
					local to = V(brain.at.X - a.at.X, 0, brain.at.Z - a.at.Z).Unit
					assert(to:Dot(a.look) < 0.45 or not brain.plan:sees(a.at.X, a.at.Z, brain.at.X, brain.at.Z), "behind something, or behind him")
				end
				was = brain.here or not a.alive
				if not a.alive and out == 0 then
					out = now
				end
			end)
			assert(gone > 0 and back > 0, "she was gone, and is there")
			assert(out > math.max(back, N.Dark) + 0.8 and out < 12, ("he is taken after %.1f seconds of dark"):format(out))
		end
	end)

	t.test("he who runs from her is caught late, and not at all if he finds fire", function()
		local S = stage()
		local a = S.add("a", V(-139.5, 2.3, -190), false)
		local brain = S.free(V(-139.5, 2.3, -160))
		S.run(N.Dark + 1.6)
		assert(brain.state == "Come" and a.alive)
		a.lit = true
		S.run(0.3)
		assert(brain.state ~= "Come", "fire again: she stops, " .. brain.state)
		S.run(10)
		assert(a.alive and S.count("take") == 0)
	end)

	t.test("a ring that is not his own counts for him: friends", function()
		local S = stage()
		local a = S.add("a", V(-139.5, 2.3, -190), false)
		local b = S.add("b", V(-139.5, 2.3, -184), true)
		local brain = S.free(V(-139.5, 2.3, -150))
		brain.till = 0
		S.run(40)
		assert(a.alive and b.alive and S.count("take") == 0 and brain.state ~= "Come")
	end)

	t.test("two rings that overlap leave no way between them", function()
		local S = stage()
		-- side by side across the men's hall, from wall to wall
		S.add("a", V(-146.5, 2.3, -160), true)
		S.add("b", V(-132.5, 2.3, -160), true)
		local b = S.people[2]
		local c = S.add("c", V(-139.5, 2.3, -125), false)
		local brain = S.free(V(-139.5, 2.3, -190))
		S.run(14, function(_)
			assert(brain.at.Z < -160 or brain.at.X > -120, "not between them, and there is no other way")
		end)
		assert(c.alive, "he stands behind his friends' light")
		b.at = V(-132.5, 2.3, -128)
		b.lit = false
		S.run(14)
		assert(not c.alive or not b.alive, "one of them goes away with his torch: she comes through")
	end)

	t.test("behind a wall she does not reach him: the bed, the sheet and the shelf are in her way too", function()
		local S = stage()
		-- he stands in the linen room, she on the other side of the wall, in the ward
		local a = S.add("a", V(-71.5, 2.3, -170), false)
		local brain = S.free(V(-77, 2.3, -170))
		brain.at = (brain.plan:near(-77, -170, 8) :: Vector3)
		local taken: number? = nil
		S.run(26, function(now)
			if not a.alive and not taken then
				taken = now
			end
		end)
		assert(not a.alive, "she comes round to him")
		assert((taken :: number) > N.Dark + 4, ("not through the wall: %.1f"):format(taken :: number))
	end)

	t.test("in the washing room and in the yard nobody is hers", function()
		for _, at in { V(5, 2.3, -98), V(0, 2, -78) } do
			local S = stage()
			local a = S.add("a", at, false)
			local brain = S.free(V(-139.5, 2.3, -130))
			S.run(30)
			assert(a.alive and brain.state ~= "Come")
		end
	end)

	t.test("nobody is alive, nobody is there: she goes about and nothing breaks", function()
		local S = stage()
		local a = S.add("a", V(-139.5, 2.3, -190), false)
		a.alive = false
		local brain = S.free(V(-139.5, 2.3, -130))
		brain.till = 0
		S.run(40)
		assert(brain.here and brain.state == "Far" and S.count("take") == 0)
	end)

	t.test("he dies while she comes, he leaves the house while she comes: she goes away again", function()
		for _, how in { "dead", "out" } do
			local S = stage()
			local a = S.add("a", V(-139.5, 2.3, -190), false)
			local brain = S.free(V(-139.5, 2.3, -126))
			S.run(N.Dark + 1)
			assert(brain.state == "Come")
			if how == "dead" then
				a.alive = false
			else
				a.at = V(0, 2, -78)
			end
			S.run(0.4)
			assert(brain.state == "Far", how .. ": " .. brain.state)
		end
	end)

	t.test("before the gesture she takes nobody, however long he stands in the dark before her", function()
		local S = stage()
		local a = S.add("a", V(-139.5, 2.3, -190), false)
		local brain = S.free(V(-139.5, 2.3, -170))
		brain.gesture = false
		S.run(30)
		assert(a.alive and S.count("take") == 0)
		assert(apart(brain.at, a.at) >= N.Least - 1, ("she stands %.1f off"):format(apart(brain.at, a.at)))
	end)

	t.test("one who runs through the house with his flame is never taken, and she is never in his light", function()
		for seed = 1, 3 do
			local S = stage(seed * 13)
			local a = S.add("a", V(-137, 2.3, -112), true)
			local brain = S.free(V(-97, 2.3, -206))
			brain.till = 0
			local step = walker(a, people, { V(-121, 2.3, -200), V(-72, 2.3, -122), V(-35, 2.3, -163), V(6, 2.3, -206), V(46, 2.3, -117.5) }, 24)
			S.run(24, step)
			assert(a.alive and S.count("take") == 0)
		end
	end)

	t.test("one who only stands with his flame until it is out has four seconds, and then she comes", function()
		local S = stage()
		local a = S.add("a", V(-139.5, 2.3, -150), true)
		local brain = S.free(V(-139.5, 2.3, -186))
		brain.till = 0
		S.run(25)
		assert(a.alive)
		a.lit = false
		local out = S.now
		local taken = 0
		S.run(16, function(now)
			if not a.alive and taken == 0 then
				taken = now - out
			end
		end)
		assert(taken > N.Dark, ("he had %.1f seconds"):format(taken))
	end)

	--======================================================================
	-- THE GUST
	--======================================================================
	local STAR: Vector3
	for _, c in House.Candles do
		if c.id == House.Gust.Star then
			STAR = c.at
		end
	end
	local THIRD = V(47, 2.3, -117.5)
	local BY_STAR = V(143.4, 2.3, -198.4)

	t.test("the dark run: whoever goes on is not taken, walking or running, and at the star she is behind him", function()
		for _, speed in { 8, 12, 16, 24 } do
			local S = stage()
			local a = S.add("a", THIRD, false)
			local brain = S.brain
			brain.gesture, brain.state = true, "Far"
			brain:gust(0, STAR, S.sight())
			assert(brain.here and apart(brain.at, a.at) > 24, "she stands far behind him")
			local function toStar(at: Vector3): number
				return PestPlan.long(at, people:way(at.X, at.Z, BY_STAR.X, BY_STAR.Z) :: { Vector3 })
			end
			assert(toStar(brain.at) > toStar(a.at) + 12, "and not before him")
			local step = walker(a, people, { BY_STAR }, speed)
			local arrived: number? = nil
			local least = math.huge
			S.run(PestPlan.long(a.at, people:way(a.at.X, a.at.Z, BY_STAR.X, BY_STAR.Z) :: { Vector3 }) / speed + 2.4, function(now)
				step(now)
				if apart(a.at, BY_STAR) < 0.1 and not arrived then
					arrived = now
				end
				if not arrived then
					least = math.min(least, apart(a.at, brain.at))
				end
			end)
			assert(a.alive, ("at %d a second he gets there"):format(speed))
			assert(arrived, "he is there, and has two seconds and more to light his torch")
			assert(least > 7, ("at %d she comes no nearer than %.1f on the way"):format(speed, least))
		end
	end)

	t.test("the dark run: whoever stands is taken, but not at once", function()
		local S = stage()
		local a = S.add("a", THIRD, false)
		local brain = S.brain
		brain.gesture, brain.state = true, "Far"
		brain:gust(0, STAR, S.sight())
		local taken = 0
		S.run(20, function(now)
			if not a.alive and taken == 0 then
				taken = now
			end
		end)
		assert(not a.alive, "she has him")
		assert(taken > 5 and taken < 14, ("after %.1f seconds"):format(taken))
	end)

	t.test("the dark run: fire at the star, and she stands at the edge of it; the last fire ends her", function()
		local S = stage()
		local a = S.add("a", THIRD, false)
		local brain = S.brain
		brain.gesture, brain.state = true, "Far"
		brain:gust(0, STAR, S.sight())
		local step = walker(a, people, { BY_STAR }, 16)
		S.run(12, function(now)
			step(now)
			if apart(a.at, BY_STAR) < 0.1 and not a.lit then
				a.lit = true
			end
		end)
		assert(a.alive and a.lit)
		assert(brain.here and brain.state == "Edge", brain.state)
		assert(apart(brain.at, a.at) < 30, ("she is near: %.1f"):format(apart(brain.at, a.at)))
		brain:finish(S.now)
		S.run(60)
		assert(brain.state == "Gone" and not brain.here and S.count("back") == 0, "she does not come any more")
	end)

	t.test("the dark run with a friend: she is behind the last of them", function()
		local S = stage()
		local a = S.add("a", THIRD, false)
		local b = S.add("b", V(40, 2.3, -120), false)
		local brain = S.brain
		brain.gesture, brain.state = true, "Far"
		brain:gust(0, STAR, S.sight())
		local one, two = walker(a, people, { BY_STAR }, 24), walker(b, people, { V(141.4, 2.3, -196.8) }, 14)
		S.run(16, function(now)
			one(now)
			two(now)
			if apart(a.at, BY_STAR) < 0.1 then
				a.lit = true
			end
		end)
		assert(a.alive and b.alive)
	end)

	--======================================================================
	-- THE FIRES THAT BURN CUT THE HOUSE
	--======================================================================
	-- a fever fire has caught: its ring is there for good, and she is told
	local function light(S: any, i: number)
		local at = House.Fires[i].at
		table.insert(S.fires, { at = at, r = House.Fire.Ring })
		S.brain:fired(S.now, at)
	end

	t.test("behind a burning fire she is no use to anybody: she comes up where they are", function()
		for seed = 1, 16 do
			-- the first fire burns, and he has gone on with his flame; she was sent off, and may come back anywhere
			local S = stage(seed)
			local a = S.add("a", V(-17, House.Floor, -143), true)
			local brain = S.free(V(-84, House.Floor, -103))
			light(S, 1)
			S.run(N.Gone.Fire + 6)
			local near = 0
			S.run(20, function(_)
				a.lit = true
				if brain.here then
					assert(brain.plan:way(brain.at.X, brain.at.Z, a.at.X, a.at.Z, S.fires), ("seed %d: she is behind the fire, at %.2f %.2f, %s"):format(seed, brain.at.X, brain.at.Z, brain.state))
					near += if apart(brain.at, a.at) < 60 then 1 else 0
				end
			end)
			assert(near > 60, ("seed %d: she is not about: %d"):format(seed, near))
		end
	end)

	t.test("he goes on past the fire he has lit, and she is on his side again", function()
		local S = stage(3)
		local a = S.add("a", V(-139.5, House.Floor, -130), true)
		local brain = S.free(V(-139.5, House.Floor, -184))
		light(S, 1)
		S.run(N.Gone.Fire + 3)
		local go = walker(a, PestPlan.new(House, 1, { shut = { wash = true } }), { V(-17, House.Floor, -143) }, 16)
		S.run(14, go)
		S.run(8)
		assert(brain.here and brain.plan:way(brain.at.X, brain.at.Z, a.at.X, a.at.Z, S.fires), "she stays behind it")
	end)

	t.test("whose flame is out beyond a burning fire is not forgotten", function()
		for seed = 1, 6 do
			local S = stage(seed)
			local a = S.add("a", V(-17, House.Floor, -143), false)
			light(S, 1)
			S.free(V(-46, House.Floor, -103)) -- one wall between them, and no way
			S.run(24)
			assert(not a.alive, ("seed %d: he stands in the dark for good"):format(seed))
		end
	end)

	t.test("friends on both sides of a fire: she is where the one without fire is", function()
		local S = stage(5)
		local a = S.add("a", V(-139.5, House.Floor, -150), true)
		local b = S.add("b", V(-17, House.Floor, -143), false)
		light(S, 1)
		S.free(V(-139.5, House.Floor, -125))
		S.run(30)
		assert(a.alive and not b.alive)
	end)

	t.test("the wind takes a fire: what it had shut is open again", function()
		local S = stage(6)
		S.add("a", V(-17, House.Floor, -143), true)
		S.free(V(-46, House.Floor, -103))
		light(S, 1)
		S.run(N.Gone.Fire + 3)
		local brain = S.brain
		assert(brain.sides and brain:parted(V(-46, 0, -103), brain.plan:sideOf(brain.sides, -17, -143)))
		table.clear(S.fires)
		S.run(1)
		assert(brain.sides == nil and not brain:parted(V(-46, 0, -103), 1), "she goes round a fire that is out")
	end)

	t.test("a friend's light in a doorway is no such fire: she does not get round it, and is not lost for good either", function()
		-- (he is in the washing room's end of the corridor without fire, his friend stands between with a torch)
		local S = stage(4)
		local a = S.add("a", V(-24, House.Floor, -103), false)
		local b = S.add("b", V(-37, House.Floor, -103), true)
		S.free(V(-84, House.Floor, -103))
		S.run(20)
		assert(a.alive, "his friend's light does not shut the way")
		b.lit = false
		S.run(16)
		assert(not a.alive or not b.alive, "and when it is out she does not come")
	end)

	--======================================================================
	-- HARDER
	--======================================================================
	t.test("in the hardest run she comes a tenth quicker, and only that", function()
		local S = stage(7, 1.1)
		local a = S.add("a", V(-139.5, 2.3, -210), false)
		a.look = V(0, 0, 1) -- (he has her before his eyes the whole way: she has to come all of it)
		local brain = S.free(V(-139.5, 2.3, -122))
		local most = 0
		S.run(12, function(_)
			if brain.state == "Come" then
				most = math.max(most, brain.speed)
			end
		end)
		assert(math.abs(most - N.Speeds.Come * 1.1) < 0.3, ("%.1f"):format(most))
		assert(not a.alive)
	end)
end
