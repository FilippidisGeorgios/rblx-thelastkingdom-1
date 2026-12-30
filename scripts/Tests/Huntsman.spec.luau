--!strict
--[[
	Huntsman.spec
	Where the Huntsman of the King's Wood may come from and stand (Server/Domain/HuntsmanWays), how he stands when somebody looks
	(configs/Forest.Huntsman.Stills), whom an eye has before it (Shared/World/Sight), and what his mind does when he is to be gentle
	(Server/Domain/HuntsmanBrain). All of it plain reckoning, with a made-up wood.

	Location: TestService.Tests.Huntsman.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Sight = require(ReplicatedStorage.Shared.World.Sight)
local HuntsmanBrain = require(ServerScriptService.Server.Domain.HuntsmanBrain)
local Ways = require(ServerScriptService.Server.Domain.HuntsmanWays)
local Cfg: any = require(ReplicatedStorage.Config.Forest)

local H = Cfg.Huntsman
local V = Vector3.new

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

-- a wood with round trunks { x, z, radius } on level ground (y 2)
local function wood(trunks: { { number } }): Ways.World
	return {
		ground = function(_: number, _: number, _: number): number?
			return 2
		end,
		free = function(from: Vector3, to: Vector3): boolean
			local d = flat(to - from)
			for _, t in trunks do
				local c = V(t[1], 0, t[2])
				local k = math.clamp(flat(c - from):Dot(d) / math.max(d:Dot(d), 1e-6), 0, 1)
				if (flat(from) + d * k - c).Magnitude < t[3] then
					return false
				end
			end
			return true
		end,
		seen = function(_: Vector3): boolean
			return false
		end,
	}
end

return function(t: any)
	--======================================================================
	-- WHO HAS HIM BEFORE THEIR EYES
	--======================================================================
	t.test("an eye has him as far as the widest picture shows any of him", function()
		local eye, look = V(0, 7, 0), V(0, 0, -1)
		local function at(degrees: number, far: number): Vector3
			local a = math.rad(degrees)
			return V(math.sin(a) * far, 2, -math.cos(a) * far)
		end
		assert(Sight.has(H.See, eye, look, at(61, 40)), "at the edge of a phone's picture")
		assert(not Sight.has(H.See, eye, look, at(75, 40)), "outside of every picture")
		-- near, an arm of his is in the picture long before the middle of him is
		assert(Sight.has(H.See, eye, look, at(75, 6)), "his arm at six studs")
		assert(not Sight.has(H.See, eye, look, at(130, 6)), "behind your shoulder")
		-- straight down at your own feet you have nobody before you but whoever stands there
		assert(Sight.has(H.See, eye, V(0, -1, -0.01), at(0, 20)), "looking down is still looking that way")
	end)

	--======================================================================
	-- THE LANE BEHIND SOMEBODY WHOSE HANDS ARE FULL
	--======================================================================
	t.test("he finds a free lane behind them, and it is behind them", function()
		local fire, stand = V(0, 7, 0), V(0, 2, 4)
		local far = 30
		local from = Ways.behind(wood({}), stand, fire, far, H.Behind)
		assert(from, "an open wood has a lane")
		assert(math.abs(flat(from :: Vector3 - stand).Magnitude - far) < 0.1, "so far off")
		assert(flat(from :: Vector3 - stand).Unit:Dot(V(0, 0, 1)) > math.cos(math.rad(H.Behind.Side + 0.5)), "behind")
	end)

	t.test("a trunk in the way: another lane; trunks everywhere: none", function()
		local fire, stand = V(0, 7, 0), V(0, 2, 4)
		local world = wood({ { 0, 20, 1.2 } })
		local from = Ways.behind(world, stand, fire, 30, H.Behind) :: Vector3
		assert(from, "round the trunk")
		for _, side in { -H.Behind.Wide, 0, H.Behind.Wide } do
			local way = flat(from - stand).Unit
			local off = V(-way.Z, 0, way.X) * side
			assert(world.free(from + off + V(0, 3, 0), stand + off + way * H.Behind.Over + V(0, 3, 0)), "he brushes the trunk")
		end
		local thick = {}
		for i = 0, 71 do
			local a = i / 72 * 2 * math.pi
			table.insert(thick, { math.sin(a) * 15, 4 + math.cos(a) * 15, 1 })
		end
		assert(Ways.behind(wood(thick), stand, fire, 30, H.Behind) == nil, "a wall of trunks")
	end)

	t.test("he is not put where somebody looks, nor up a bank", function()
		local fire, stand = V(0, 7, 0), V(0, 2, 4)
		local world = wood({})
		world.seen = function(p: Vector3): boolean
			return p.X > -2 -- a friend looks at all of it but the left
		end
		local from = Ways.behind(world, stand, fire, 30, H.Behind) :: Vector3
		assert(from and from.X <= -2, "where nobody looks")
		world = wood({})
		world.ground = function(): number?
			return 12
		end
		assert(Ways.behind(world, stand, fire, 30, H.Behind) == nil, "ten studs higher is no lane")
	end)

	--======================================================================
	-- HALF BEHIND A TRUNK
	--======================================================================
	t.test("half behind a trunk: one shoulder looks out, the rest is hidden", function()
		local prey, him = V(0, 2, 0), V(1, 2, -24)
		local trunks = { { at = V(-2, 2, -22), radius = 1.3 }, { at = V(3, 2, -23), radius = 0.5 }, { at = V(20, 2, -20), radius = 2 } }
		local spot = Ways.peek(trunks, prey, him, H.Peek)
		assert(spot and spot.trunk == trunks[1], "the thick one that is near him")
		local p = (spot :: any).at :: Vector3
		-- seen from the prey: his middle at the very edge of the trunk
		local toTrunk, toHim = flat(trunks[1].at - prey), flat(p - prey)
		local beside = math.abs(toHim:Cross(toTrunk.Unit).Y)
		assert(math.abs(beside - 1.3) < 0.25, "beside the edge: " .. beside)
		assert(toHim.Magnitude > toTrunk.Magnitude + 0.5, "behind it, not before it")
		assert(Ways.peek({ trunks[2] }, prey, him, H.Peek) == nil, "a thin one hides nobody")
		assert(Ways.peek({ trunks[3] }, prey, him, H.Peek) == nil, "one far off is no help")
	end)

	--======================================================================
	-- ROUND A FIRE'S LIGHT
	--======================================================================
	t.test("he goes round a fire's light, and out of one that begins to burn over him", function()
		local ring = Cfg.Fire.Glow + 1
		local glows = { V(0, 7, 0) }
		-- the way to them leads through the light: he goes round
		local at, goal = V(-40, 2, 1), V(40, 2, 0)
		local least, steps = math.huge, 0
		while flat(goal - at).Magnitude > 2 and steps < 400 do
			local nextAt = Ways.step(at, flat(goal - at).Unit, 1, goal, glows, ring)
			assert(nextAt, "he stands at " .. tostring(at))
			at = nextAt :: Vector3
			least = math.min(least, flat(at).Magnitude)
			steps += 1
		end
		assert(steps < 130, "he never got there: " .. steps)
		assert(least > ring - 0.1, "through the light: " .. least)
		-- it caught while he stood in it: he can walk out, and only out
		at = V(5, 2, 0)
		for _ = 1, 30 do
			local nextAt = Ways.step(at, V(-1, 0, 0), 1, V(-40, 2, 0), glows, ring) or at
			assert(flat(nextAt).Magnitude >= flat(at).Magnitude - 0.01, "deeper in")
			at = nextAt
		end
		assert(flat(at).Magnitude > ring - 1.1, "still in the light: " .. flat(at).Magnitude)
		-- they stand in the light themselves: he waits at its edge
		assert(Ways.step(V(ring + 0.2, 2, 0), V(-1, 0, 0), 1, V(3, 2, 0), glows, ring) == nil, "he waits")
	end)

	--======================================================================
	-- HOW HE STANDS
	--======================================================================
	t.test("nearer, and otherwise: there is a still for every distance, never the same twice running", function()
		local random = Random.new(4)
		local last: string? = nil
		local used: { [string]: boolean } = {}
		local seen: { [string]: number } = {}
		for i = 1, 600 do
			local far = random:NextNumber(3, 60)
			local row = Ways.still(H.Stills, far, last, used, random:NextNumber(), false)
			assert(row, "nothing for " .. far)
			assert(row.name ~= last, "the same twice: " .. row.name)
			assert(far >= row.from - 0.01 and far <= row.to + 0.01, row.name .. " at " .. far)
			assert(not (row.once and used[row.name]), row.name .. " a second time")
			assert(row.name ~= "peek", "half behind a trunk needs a trunk")
			used[row.name] = true
			seen[row.name] = (seen[row.name] or 0) + 1
			last = row.name
			if i == 300 then
				assert(seen.back == 1, "his back, once")
			end
		end
		for _, row in H.Stills do
			assert(row.trunk or seen[row.name], row.name .. " never came")
		end
		-- (with a trunk at hand it is the trunk)
		assert(Ways.still(H.Stills, 24, "post", used, 0, true).name == "peek")
	end)

	t.test("the numbers of the stills are whole", function()
		local names: { [string]: boolean } = {}
		local nearest, farthest = math.huge, 0
		for _, row in H.Stills do
			assert(type(row.name) == "string" and not names[row.name], "two of one name")
			names[row.name] = true
			assert(row.from < row.to and row.weight > 0, row.name)
			assert(row.crouch >= 0 and row.crouch <= 2 and math.abs(row.pitch) <= 80, row.name)
			nearest, farthest = math.min(nearest, row.from), math.max(farthest, row.to)
		end
		assert(nearest == 0 and farthest > H.See.Reach, "from your face to the edge of sight")
	end)

	--======================================================================
	-- HIS MIND, WHEN HE IS TO BE GENTLE
	--======================================================================
	local function awake(): any
		local brain = HuntsmanBrain.new(H, { V(200, 2, 0), V(-200, 2, 0) })
		brain.away = 0
		return brain
	end
	local HERE = V(0, 2, 0)
	local function one(at: Vector3, safe: boolean?, id: string?): { any }
		return { { id = id or "p1", at = at, safe = safe == true } }
	end

	t.test("gentle: he comes as near as he may, takes nobody, and it ends", function()
		local brain = awake()
		brain:gentle(9.5, 8, 1, "p1")
		local here, you = HERE, V(0, 2, -30)
		local now = 1
		for _ = 1, 60 do
			now += 0.1
			local a = brain:update(0.1, now, here, false, one(you))
			assert(a.take == nil, "taken")
			if a.goal then
				here += (a.goal - here).Unit * a.speed * 0.1
			end
		end
		local left = (you - here).Magnitude
		assert(left > 8.5 and left < 10.5, "he stands at " .. left)
		-- even walked into, while it lasts
		assert(brain:update(0.1, now, you + V(0, 0, 1), false, one(you)).take == nil, "walked into")
		-- and then he is what he was
		now = 9.2
		assert(brain:update(0.1, now, you + V(0, 0, 1), false, one(you)).take == "p1", "and then he is himself")
	end)

	t.test("gentle: he goes for the one whose hands are full, though another is nearer", function()
		local brain = awake()
		brain:gentle(9.5, 8, 1, "far")
		local who = { { id = "near", at = V(6, 2, 0), safe = false }, { id = "far", at = V(0, 2, -30), safe = false } }
		assert(brain:update(0.1, 1.5, HERE, false, who).goal == who[2].at, "the wrong one")
	end)

	t.test("he waits to be seen, and is gone when nobody looks", function()
		local brain = awake()
		brain:waitSeen(40, 1)
		local a: any = brain:update(0.1, 5, HERE, false, one(V(0, 2, -14)))
		assert(a.goal == nil and a.take == nil, "he stands until somebody has looked")
		a = brain:update(0.1, 6, HERE, true, one(V(0, 2, -14)))
		assert(a.state == "Still", "seen")
		a = brain:update(0.1, 7, HERE, false, one(V(0, 2, -14)))
		assert(a.goal ~= nil, "and then he comes")
		-- nobody ever looks: he does not stand there for ever
		brain = awake()
		brain:waitSeen(40, 1)
		assert(brain:update(0.1, 42, HERE, false, one(V(0, 2, -14))).goal ~= nil, "too long")
		-- gone
		brain:vanish(HERE, one(V(0, 2, -14)), 8)
		a = brain:update(0.1, 43, HERE, false, one(V(0, 2, -14)))
		assert(a.state == "Away" and a.goal and a.gone, "he is somewhere else in one moment")
	end)

	t.test("called back before his time is up, he is here and himself", function()
		local brain = awake()
		brain:vanish(HERE, one(V(0, 2, -14)), 30)
		assert((brain:update(0.1, 2, HERE, false, one(V(0, 2, -14))) :: any).state == "Away")
		brain:back()
		local a: any = brain:update(0.1, 3, HERE, false, one(V(0, 2, -14)))
		assert(a.state ~= "Away" and not a.gone and a.goal == V(0, 2, -14), "he is after them again")
		-- it takes nothing from one who is not away
		brain = awake()
		brain:waitSeen(40, 1)
		brain:back()
		a = brain:update(0.1, 5, HERE, false, one(V(0, 2, -14)))
		assert(a.goal == nil and a.take == nil, "he still waits to be seen")
	end)

	t.test("somebody looks at him while he should be gone: he stands", function()
		local brain = awake()
		brain:vanish(HERE, one(V(0, 2, -14)), 8)
		local a: any = brain:update(0.1, 2, HERE, true, one(V(0, 2, -14)))
		assert(a.goal == nil and a.speed == 0, "he moves before their eyes")
		-- and the time he is gone begins when he is gone
		for i = 1, 100 do
			a = brain:update(0.1, 2 + i * 0.1, HERE, true, one(V(0, 2, -14)))
		end
		a = brain:update(0.1, 13, HERE, false, one(V(0, 2, -14)))
		assert(a.state == "Away" and a.gone, "gone at last")
	end)
end
