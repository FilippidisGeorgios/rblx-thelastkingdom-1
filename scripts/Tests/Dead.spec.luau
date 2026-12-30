--!strict
--[[
	Dead.spec (2026-12-30)
	How many of the dead an area sends, counted over everything in it that calls them: seven for one player, ten for eight, and
	between the two for a party in between (the developer: "few zombies, 7 to 10 in each area, and the rest is the main boss").
	None of them shoots, all of them exist, and none is met before its area (configs/Difficulty.Areas.Unlocks).

	Location: TestService.Tests.Dead.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Config = ReplicatedStorage.Config
local Encounters: any = require(Config.Encounters)
local Works: any = require(Config.Works)
local Forest: any = require(Config.Forest)
local Catacombs: any = require(Config.Catacombs)
local PestHouse: any = require(Config.PestHouse)
local Maze: any = require(Config.CatacombsMaze)
local Trials: any = require(Config.Trials)
local Enemies: any = require(Config.Enemies)
local Difficulty: any = require(Config.Difficulty)
local Castle: any = require(Config.Castle)
local Yards: any = require(Config.Yards)

type Group = { id: string, count: number, full: number? }

local LEAST, MOST = 7, 10

-- Every group that area `n` sends.
local function sentBy(n: number): { Group }
	local out: { Group } = {}
	local function add(id: string, g: any)
		table.insert(out, { id = id, count = g.count, full = g.full })
	end
	local function all(list: { any })
		for _, part in list do
			for _, g in part.groups do
				add(g.id or g.enemyId, g)
			end
		end
	end
	-- (an area whose trial calls its own dead has no waves beside them: World/AreaWaveService)
	if Encounters["area_" .. n] and not (Trials[n] and Trials[n].ownsWaves) then
		all(Encounters["area_" .. n].waves)
	end
	if n == 1 and Trials[1] then
		add(PestHouse.Sleepers.Id, PestHouse.Sleepers.Many)
	elseif n == 2 then
		-- (the Drowned Yards: one of them is there for the first showing)
		add(Yards.Showing.Unit, { count = 1 })
		for _, g in Yards.Dead do
			add(g.id, g)
		end
	elseif n == 4 then
		add("undead_crawler", Catacombs.Crawlers.Many)
	elseif n == 5 then
		all(Works.Ram.Surges)
	elseif n == 6 then
		for _, g in Forest.Rise do
			add("undead_shambler", g)
		end
	elseif n == 7 then
		all(Works.Home.Surges)
	elseif n == 8 then
		all(Works.Breach.Surges)
	end
	for _, deed in (Trials[n] and Trials[n].deeds) or {} do
		if deed.crawlers then
			add("undead_crawler", deed.crawlers)
		end
	end
	return out
end

local function total(n: number, players: number): number
	local sum = 0
	for _, g in sentBy(n) do
		sum += Scaling.many(g, players)
	end
	return sum
end

return function(t: any)
	t.test("how many: `count` for one, `full` for eight, a straight line between, never fewer for more", function()
		local g = { count = 2, full = 5 }
		assert(Scaling.many(g, 1) == 2 and Scaling.many(g, 8) == 5, "the two ends")
		assert(Scaling.many(g, 12) == 5 and Scaling.many(g, 0) == 2, "and nothing beyond them")
		assert(Scaling.many({ count = 3 }, 8) == 3, "none written: as many as for one")
		local last = 0
		for n = 1, 8 do
			local now = Scaling.many(g, n)
			assert(now >= last, "fewer for " .. n)
			last = now
		end
	end)

	for n = 1, 8 do
		if Castle.Joined[n] then
			continue -- (one place with the one before it)
		end
		t.test(("area %d sends seven to ten, whatever the party"):format(n), function()
			assert(total(n, 1) >= LEAST, "alone only " .. total(n, 1))
			assert(total(n, 1) < total(n, 8), "eight meet no more than one")
			assert(total(n, 1) < total(n, 4) and total(n, 4) < total(n, 8), "four must feel that they are four")
			for players = 1, 8 do
				local sum = total(n, players)
				assert(sum <= MOST, ("%d for a party of %d"):format(sum, players))
			end
		end)
	end

	t.test("neither depth nor Danger adds a body", function()
		Scaling.setRunDanger(100)
		local hard = total(5, 4)
		local params = Scaling.combine(Scaling.forPlayers(4), Scaling.forArea(8))
		Scaling.setRunDanger(0)
		assert(hard == total(5, 4) and params.enemyCountMult == 1)
	end)

	t.test("every one of them exists, none of them shoots, none comes before its area", function()
		local met: { [string]: boolean } = {}
		for n = 1, 8 do
			for _, id in Difficulty.Areas[n].Unlocks do
				assert(Enemies[id], "area " .. n .. " unlocks " .. id .. ", which does not exist")
				met[id] = true
			end
			for _, g in sentBy(n) do
				assert(Enemies[g.id], "area " .. n .. " sends " .. g.id .. ", which does not exist")
				assert(Enemies[g.id].Ranged == nil, g.id .. " shoots: the developer wants no archers of the dead")
				assert(met[g.id], g.id .. " comes in area " .. n .. ", before it is unlocked")
			end
		end
		for id, unit in Enemies do
			assert(type(unit) ~= "table" or unit.Faction ~= "Enemies" or unit.Ranged == nil, id .. " shoots")
		end
	end)

	t.test("a mark for every one of them in the Drowned Yards", function()
		for i, g in Yards.Dead do
			assert(g.Marks[2] - g.Marks[1] + 1 >= g.full, "too few marks for step " .. i)
		end
		assert(Yards.Dead[2].Marks[1] == Yards.Dead[1].Marks[2] + 1 and Yards.Floats[Yards.Showing.Float], "and a float for the first showing")
	end)

	t.test("a niche for every crawler, a rise for every fire", function()
		local nests = 0
		for _, f in Maze.Features do
			if f.kind == "nest" then
				nests += 1
			end
		end
		assert(nests >= Catacombs.Crawlers.Many.full, "only " .. nests .. " niches")
		assert(#Forest.Rise == #Forest.Fires)
	end)

	t.test("a hunter's speeds: a copy, as much quicker as the run's Danger says", function()
		local speeds = { Walk = 8, List = { 10, 12 } }
		assert(Scaling.paced(speeds).Walk == 8, "without Danger as written")
		Scaling.setRunDanger(100)
		local quick = Scaling.paced(speeds)
		Scaling.setRunDanger(0)
		local by = 1 + Difficulty.Danger.AtFull.Hunter
		assert(math.abs(quick.Walk - 8 * by) < 1e-6 and math.abs(quick.List[2] - 12 * by) < 1e-6, "quicker by its share")
		assert(speeds.Walk == 8 and speeds.List[2] == 12, "and the written ones stay")
		-- even then a running body gets away from both hunters
		assert(Catacombs.Doctor.Speeds.Hunt * by < 24 * 0.85 and Forest.Huntsman.Speeds.Stalk[4] * by < 16)
	end)
end
