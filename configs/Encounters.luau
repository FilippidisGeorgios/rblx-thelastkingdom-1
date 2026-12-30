--!strict
--[[
	Config: Encounters
	Data-driven ENCOUNTER definitions — the structured battles the Wave System runs.
	The Mission System decides WHEN to start one (a Clear objective's `encounterId`);
	this data decides WHAT it is. Level design adds encounters here, no code needed.

	Each encounter has named spawn points and one or more waves; a wave is spawn
	groups (N of an enemy at a point). Waves are Sequential by default (next starts
	when the previous clears) or Parallel.

	Schema: see `ReplicatedStorage.Shared.Wave.Types` (EncounterDef / WaveDef / SpawnGroup).
	Read via: Config.get("Encounters"). Positions/counts are PROVISIONAL placeholders.
]]

--==========================================================================
-- THE CASTLE, ROOM BY ROOM
--
-- One encounter per chamber, started when a player walks in (AreaWaveService)
-- and NOT tied to that room's puzzle. The waves are pressure; the barricade,
-- the winch and the rest are the lock. You can leave the moment the lock is
-- open, whether or not the room is empty.
--
-- TWO RULES THESE OBEY:
--
--   1. `configs/Difficulty.Areas[n].Unlocks` is the single source of truth for
--      which enemies exist yet. Nothing here may introduce a type earlier than
--      that table says.
--
--   2. SEVEN TO TEN OF THE DEAD IN AN AREA (2026-12-30, the developer: "few
--      zombies, 7 to 10 in each area, and the rest is the main boss").
--      `count` is what one player meets, `full` what eight meet; a party in
--      between gets what lies between (Shared/Scaling.many). Nothing multiplies
--      them any more: depth and danger make a body harder, never more of them.
--      Tests/Dead.spec adds every area up.
--
-- `rest`: seconds between a wave that is down and the next. So few come that the
-- ropes and the winch would outlast them: the quiet between is part of the room.
--
-- Reference for tuning: a shambler is 60hp and dies to three hits of the
-- starter sword; a runner is 40hp and dies to two.
--==========================================================================
local function chamber(index: number, rest: number, waves: { any })
	return {
		id = ("area_%d"):format(index),
		mode = "Sequential",
		restBetweenWaves = rest,
		spawnPoints = {
			north = ("Battleground.Chamber%d.Spawns.North"):format(index),
			east = ("Battleground.Chamber%d.Spawns.East"):format(index),
			west = ("Battleground.Chamber%d.Spawns.West"):format(index),
		},
		waves = waves,
	}
end

local Encounters = {
	--======================================================================
	-- 1 — Outer Ward. Shamblers only: seven of them for one player, ten for
	-- eight, in three waves, while three ropes are still uncut.
	--======================================================================
	area_1 = chamber(1, 8, {
		{ id = "w1", groups = { { enemyId = "undead_shambler", count = 2, full = 4, spawnPoint = "north", spread = 8 } } },
		{
			id = "w2",
			groups = {
				{ enemyId = "undead_shambler", count = 1, full = 2, spawnPoint = "east", spread = 8 },
				{ enemyId = "undead_shambler", count = 1, spawnPoint = "west", spread = 6 },
			},
		},
		{
			id = "w3",
			groups = {
				{ enemyId = "undead_shambler", count = 2, spawnPoint = "north", spread = 10 },
				{ enemyId = "undead_shambler", count = 1, spawnPoint = "west", spread = 6 },
			},
		},
	}),

	--======================================================================
	-- 2 — Stables. Runners arrive. Four small waves rather than three, because
	-- the winch takes longer than the ropes did and somebody should still be
	-- coming while it is wound. Seven for one player, ten for eight.
	--======================================================================
	area_2 = chamber(2, 15, {
		{ id = "w1", groups = { { enemyId = "undead_shambler", count = 2, full = 4, spawnPoint = "west", spread = 8 } } },
		{
			id = "w2",
			groups = {
				{ enemyId = "undead_shambler", count = 1, spawnPoint = "north", spread = 8 },
				{ enemyId = "undead_runner", count = 1, full = 2, spawnPoint = "east", spread = 8 },
			},
		},
		{ id = "w3", groups = { { enemyId = "undead_runner", count = 1, spawnPoint = "west", spread = 10 } } },
		{
			id = "w4",
			groups = {
				{ enemyId = "undead_shambler", count = 1, spawnPoint = "north", spread = 10 },
				{ enemyId = "undead_runner", count = 1, spawnPoint = "west", spread = 10 },
			},
		},
	}),

	--======================================================================
	-- 3 to 8 have no waves: each has a work of its own that calls its dead (configs/Works, configs/Forest,
	-- configs/Catacombs; `ownsWaves` in configs/Trials). The old waves are in git before 0.67.0.
	--======================================================================

	--======================================================================
	-- 9 is deliberately absent. The Keep Steps are the King, and a boss is
	-- not a wave table — it gets its own service when it is built.
	--======================================================================

	-- Chapter 1's encounter (replaces the mission's old flat 3-dummy spawn).
	chapter_one_ambush = {
		id = "chapter_one_ambush",
		mode = "Sequential",
		-- Named markers rather than coordinates: place them in Studio, drag them
		-- where the fight should come from, and this needs no edit. See
		-- Shared.World.Markers, and tools/ScaffoldAreas to create them.
		spawnPoints = {
			north = "Battleground.Chamber1.Spawns.North",
			east = "Battleground.Chamber1.Spawns.East",
			west = "Battleground.Chamber1.Spawns.West",
		},
		waves = {
			{
				id = "wave_1",
				groups = {
					{ enemyId = "training_dummy", count = 2, spawnPoint = "north", spread = 5 },
				},
			},
			{
				id = "wave_2",
				groups = {
					{ enemyId = "training_dummy", count = 1, spawnPoint = "east" },
					{ enemyId = "undead_brute", count = 1, spawnPoint = "west" }, -- elite
				},
			},
		},
	},
}

return table.freeze(Encounters)
