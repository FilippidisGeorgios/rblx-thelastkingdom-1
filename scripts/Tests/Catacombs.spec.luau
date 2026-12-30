--!strict
--[[
	Catacombs.spec
	The plan of the Catacombs: everything can be walked to, the way out lies behind the gate, the way is short, no way must be
	crawled. Noise carries along passages and not through earth; a crouched step is heard from five studs and not from six. The
	Doctor goes to what he hears, passes one who stands still by the wall, takes whom he touches, and hunts after the last lever.

	Location: TestService.Tests.Catacombs.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CatacombMaze = require(ServerScriptService.Server.Domain.CatacombMaze)
local Hearing = require(ServerScriptService.Server.Domain.Hearing)
local DoctorBrain = require(ServerScriptService.Server.Domain.DoctorBrain)
local Plan: any = require(ReplicatedStorage.Config.CatacombsMaze)
local Cfg: any = require(ReplicatedStorage.Config.Catacombs)
local Danger: any = require(ReplicatedStorage.Config.Difficulty).Danger

local D = Cfg.Doctor
local N = Cfg.Noise
local START = { c = Plan.Start[1], r = Plan.Start[2] }
local EXIT = { c = Plan.Exit[1], r = Plan.Exit[2] }

local function fresh()
	return CatacombMaze.new(Plan, Cfg.Layout)
end

local function features(kind: string): { any }
	local out = {}
	for _, f in Plan.Features do
		if f.kind == kind then
			table.insert(out, f)
		end
	end
	return out
end

-- a brain whose dice always say 0.5, on a round of two stops
local function newBrain(stops: any?)
	return DoctorBrain.new(D, N, stops or { { c = 9, r = 4 }, { c = 5, r = 6 } }, { c = 5, r = 6 }, function()
		return 0.5
	end)
end

return function(t: any)
	t.test("the plan has the size it says, and every cell of it can be walked to with the gate open", function()
		local maze = fresh()
		assert(#Plan.Cells == Plan.Rows, "a row of digits for every row")
		maze:setShut("gate", false)
		local used = 0
		for r = 0, Plan.Rows - 1 do
			for c = 0, Plan.Cols - 1 do
				if maze:used(c, r) then
					used += 1
				end
			end
		end
		local n = maze:reachable(START, false)
		assert(n == used, ("%d of %d cells reached upright"):format(n, used))
		assert(used >= 45 and used <= 80, ("%d cells: a short place"):format(used))
		assert(next(Plan.Low) == nil, "no way has to be crawled")
	end)

	t.test("the way out lies behind the gate, and nothing else does", function()
		local maze = fresh()
		assert(maze:isShut("gate"), "it starts shut")
		assert(maze:path(START, EXIT, true) == nil, "no way out while it is shut")
		for _, f in Plan.Features do
			if f.kind ~= "nest" then
				assert(maze:path(START, { c = f.c, r = f.r }, false) ~= nil, f.id .. " cannot be reached while the gate is shut")
			end
		end
		maze:setShut("gate", false)
		assert(maze:path(START, EXIT, false) ~= nil, "and a way out when it is open")
	end)

	t.test("the hall with the map is the first place: straight on from the stair", function()
		local maze = fresh()
		local map = features("map")[1]
		assert(map and maze:hallAt(map.c, map.r) == "centre", "the map hangs in the centre")
		local path = maze:path(START, { c = map.c, r = map.r }, false)
		assert(path and #path <= 6, "within five steps of the stair")
		for _, step in path :: any do
			local hall = maze:hallAt(step.c, step.r)
			assert(hall == nil or hall == "centre" or hall == "start", "no other room before it: " .. tostring(hall))
		end
	end)

	t.test("three levers, each in a room of its own; the whole errand is under a mile of walking", function()
		local maze = fresh()
		local levers = features("lever")
		assert(#levers == Cfg.Errand.Levers)
		local rooms = {}
		local at = START
		local cells = 0
		for _, f in levers do
			local hall = maze:hallAt(f.c, f.r)
			assert(hall and not rooms[hall], "a room of its own")
			rooms[hall] = true
			cells += #(maze:path(at, { c = f.c, r = f.r }, false) :: any)
			at = { c = f.c, r = f.r }
		end
		maze:setShut("gate", false)
		cells += #(maze:path(at, EXIT, false) :: any)
		-- crouched all the way (8 studs a second)
		local minutes = cells * maze.pitch / 8 / 60
		assert(minutes < 4, ("%.1f minutes crouched"):format(minutes))
	end)

	t.test("noise goes along the passages, and the shut gate stops it", function()
		local maze = fresh()
		local a = { c = 9, r = 1 }
		assert(maze:reach(START, a, true), "there is a way")
		assert(Hearing.hears(maze, { c = START.c, r = START.r, loudness = N.Bell, kind = "bell" }, a), "a bell is heard everywhere")
		assert(not Hearing.hears(maze, { c = EXIT.c, r = EXIT.r, loudness = N.Bell, kind = "bell" }, a), "but not through the gate")
		local far = Hearing.distance(maze, { c = START.c, r = START.r, loudness = 1, kind = "step" }, { c = 5, r = 0 })
		assert(far and far > N.StepRun, "running by the stair is not heard among the bones")
	end)

	t.test("a crouched step: heard from five studs, not from six; still: never", function()
		assert(Hearing.footstep(N, 8, true, false) == N.StepCrouch)
		assert(Hearing.footstep(N, 0, true, false) == 0, "a body that is still makes nothing")
		assert(Hearing.footstep(N, 16, false, false) == N.StepWalk)
		assert(Hearing.footstep(N, 24, false, false) == N.StepRun)
		assert(Hearing.besideHim(N, 4.9) and not Hearing.besideHim(N, 6), "five studs, straight")
	end)

	t.test("what was loud where HE stood wins over what was loud where it was made", function()
		local m = Hearing.newMemory(8)
		assert(Hearing.hear(m, { c = 1, r = 1, loudness = 5, heard = 60, kind = "step", source = "a" }, 0))
		assert(not Hearing.hear(m, { c = 9, r = 9, loudness = 64, heard = 3, kind = "step", source = "b" }, 1), "far running does not call him off one beside him")
		assert((Hearing.recall(m, 2) :: any).c == 1)
	end)

	t.test("he walks his round, and goes to what he hears", function()
		local b = newBrain()
		local a = b:update(0.1, 0, { c = 7, r = 4 }, {})
		assert(a.state == "Prowl" and a.walk and a.speed == D.Speeds.Prowl)
		b:hear({ c = 11, r = 1, loudness = N.Lever, heard = 40, kind = "lever" }, 1)
		a = b:update(0.1, 1, { c = 7, r = 4 }, {})
		assert(a.state == "Investigate" and a.walk and a.walk.c == 11 and a.speed == D.Speeds.Investigate)
		assert(a.at == nil, "to the middle of the passage, not to a spot")
	end)

	t.test("steps close by are chased to the very spot; when they stop, only to the middle", function()
		local b = newBrain()
		b:hear({ c = 8, r = 4, loudness = N.StepWalk, heard = 20, kind = "step", source = "1", x = 10, z = 20 }, 0)
		local a = b:update(0.1, 0, { c = 7, r = 4 }, {}, false)
		assert(a.state == "Chase" and a.at and a.at.x == 10 and a.speed == D.Speeds.Chase)
		a = b:update(0.1, 1.5, { c = 7, r = 4 }, {}, false)
		assert(a.state == "Chase" and a.at == nil, "a second and a half later he has lost the spot")
		a = b:update(0.1, 2, { c = 8, r = 4 }, {}, true)
		assert(a.state == "Search" and a.walk == nil, "nothing there: he stands and listens")
		a = b:update(D.SearchSeconds + 0.1, 8, { c = 8, r = 4 }, {}, true)
		assert(a.state == "Prowl", "and goes on")
	end)

	t.test("one who stands still by the wall is passed; one in the middle is not", function()
		-- a body stands with its back to the wall: half a passage, less the body and the unevenness of the wall
		local byTheWall = Cfg.Layout.HalfWidth - 1.1
		assert(byTheWall > D.KillReach, ("%.1f studs from the middle, his reach %.1f"):format(byTheWall, D.KillReach))
		local b = newBrain()
		local a = b:update(0.1, 0, { c = 7, r = 4 }, { { id = "1", distance = byTheWall } })
		assert(a.catch == nil and a.state ~= "Hold")
	end)

	t.test("a touch is the end: one catch, then he stands over them, then he goes home", function()
		local b = newBrain()
		local a = b:update(0.1, 0, { c = 7, r = 4 }, { { id = "2", distance = 9 }, { id = "1", distance = D.KillReach - 0.2 } })
		assert(a.catch == "1" and a.state == "Hold" and a.walk == nil)
		b:hear({ c = 11, r = 1, loudness = N.Bell, heard = 300, kind = "bell" }, 0.2)
		a = b:update(0.1, 0.2, { c = 7, r = 4 }, { { id = "1", distance = 1 } })
		assert(a.catch == nil and a.state == "Hold", "nobody else in the same breath, and he hears nothing")
		a = b:update(D.HoldSeconds, 4, { c = 7, r = 4 }, {})
		assert(a.state == "Prowl" and a.walk and a.walk.c == 5 and a.walk.r == 6, "home")
	end)

	t.test("he comes and he goes: the longer he is alone the surer he comes; after a while about them he goes far away", function()
		local P = D.Pull
		local b = newBrain()
		local toThem, away = { c = 9, r = 3 }, { c = 2, r = 6 }
		b.lure = function()
			return toThem
		end
		b.away = function()
			return away
		end
		-- (the dice say 0.5)
		assert(b:drawn(0) < 0.5 and b:nextStop(0) ~= toThem, "just begun he walks his own round")
		b:company(nil, P.Lonely)
		assert(math.abs(b:drawn(0) - P.Most) < 1e-6 and b:nextStop(0) == toThem, "long alone, he comes")
		b:company(P.Near - 1, 1)
		assert(b.alone == 0 and b:nextStop(0) ~= toThem, "and once he has been near he does not come again at once")
		b:company(P.Near - 1, P.Enough)
		assert(b:nextStop(0) == away and b:nextStop(0) ~= away, "long enough about them he goes as far as he can, once")
		b:company(P.Near - 1, P.Enough - 2)
		b:company(P.Near + 40, 60)
		assert(b.among == 0, "what was long ago is forgotten")
		-- the hunt knows no rest
		b:company(P.Near - 1, P.Enough + 5)
		b:hunt(30, 0)
		assert(b:drawn(1) == 1 and b:nextStop(1) == toThem, "after the last lever every way of his leads to them")
	end)

	t.test("after the last lever he hunts: faster, and it ends", function()
		local b = newBrain()
		b:hunt(Cfg.Errand.HuntSeconds, 0)
		b:hear({ c = 6, r = 5, loudness = N.Lever, heard = 90, kind = "lever" }, 0)
		local a = b:update(0.1, 0, { c = 9, r = 4 }, {})
		assert(a.speed == D.Speeds.Hunt, "at his fastest")
		-- (2026-12-28, the developer: 15 to 20% faster. Until then somebody who walked could stroll away from him)
		assert(D.Speeds.Hunt > 16 and D.Speeds.Hunt < 24 * 0.8, "faster than somebody who walks, a good way slower than one who runs")
		assert(D.Speeds.Chase < 16, "but outside the hunt a walk still keeps you before him")
		local hard = 1 + Danger.AtFull.Hunter * Danger.Mode.Hard / Danger.Max
		assert(D.Speeds.Chase * hard < 16, "on Hard too, for a party of new players")
		assert(b:hunting(Cfg.Errand.HuntSeconds - 1) and not b:hunting(Cfg.Errand.HuntSeconds + 1))
	end)

	t.test("the developer's numbers of 2026-12-27", function()
		assert(math.abs(Cfg.Lantern.Brightness / 2.1 - 0.8) < 0.01, "the lantern gives a fifth less (its reach: LanternLight.spec)")
		assert(Cfg.Crawlers.Many.count <= 7, "few of the dead")
		assert(D.KillReach <= 3.5, "a small body, not a wide circle")
		for _, page in Cfg.Pages do
			assert(#page.lines <= 4, page.title .. " is too long")
			for _, line in page.lines do
				assert(#line <= 44, page.title .. ": a long line")
			end
		end
	end)
end
