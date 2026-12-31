--!strict
--[[
	Config: Difficulty

	TWO independent curves, multiplied together:

	  PlayerCount — how much harder it gets with more people in the party
	  Areas       — how much harder it gets as you go DEEPER into the castle

	They are separate on purpose. Party size changes how much the room can
	chew through; depth changes what the castle is willing to send. A solo
	player in area 8 and a party of four in area 2 should both be working hard,
	and only two numbers multiplied can say that.

	NEITHER SAYS HOW MANY COME (2026-12-30, the developer: "7 to 10 of them in
	each area, and the rest is the main boss"). That is written group by group,
	`count` for one player and `full` for eight (Shared/Scaling.many), and
	Tests/Dead.spec adds every area up. Depth and danger make a body harder to
	put down; the fear is the hunter's work.

	Read via: Config.get("Difficulty"). Values are PROVISIONAL.
]]

local Difficulty = {
	--======================================================================
	-- PLAYER COUNT
	--
	-- The "balanced, not linear" rule: more players => tougher enemies and
	-- better rewards, but roughly the SAME completion time. Eight people in
	-- one doorway are not eight times as effective as one.
	--
	-- Schema:
	--   PlayerCount[count] = { EnemyHealthMult, EliteWeight, RewardMult }
	--======================================================================
	PlayerCount = {
		[1] = { EnemyHealthMult = 1.0, EliteWeight = 0.0, RewardMult = 1.0 },
		[2] = { EnemyHealthMult = 1.1, EliteWeight = 0.1, RewardMult = 1.3 },
		[3] = { EnemyHealthMult = 1.15, EliteWeight = 0.15, RewardMult = 1.6 },
		[4] = { EnemyHealthMult = 1.2, EliteWeight = 0.2, RewardMult = 1.9 },
		[5] = { EnemyHealthMult = 1.25, EliteWeight = 0.25, RewardMult = 2.2 },
		[6] = { EnemyHealthMult = 1.3, EliteWeight = 0.3, RewardMult = 2.5 },
		[7] = { EnemyHealthMult = 1.35, EliteWeight = 0.35, RewardMult = 2.8 },
		[8] = { EnemyHealthMult = 1.4, EliteWeight = 0.4, RewardMult = 3.1 },
	},

	--======================================================================
	-- THE RUN, AREA BY AREA
	--
	-- This is the SHAPE of the game, written as numbers. Read the health
	-- column down the page and you can see the run:
	--
	--     1-3   a ramp you can feel; the heavy ones arrive in 3
	--       4   the turn — the Catacombs
	--       5   THE SPIKE — the biggest jump: the smithy made you stronger for
	--           the rest of the run, so it has to cost something
	--     6-8   relentless, no let-up
	--       9   the King
	--
	-- `Unlocks` is the single source of truth for WHEN each enemy first
	-- appears. Content (Encounters/Works) picks from what is unlocked; it does
	-- not get to introduce a heavy one in area 1. (The archers of the dead went
	-- on 2026-12-30, the developer's word.)
	--
	-- Schema:
	--   Areas[index] = {
	--       Label, EnemyHealthMult, EnemyDamageMult,
	--       Unlocks = { enemyId, ... },   -- FIRST seen here
	--   }
	--======================================================================
	Areas = {
		[1] = {
			-- The first who cannot be killed: the Nurse, and her rule.
			Label = "Pest House",
			EnemyHealthMult = 1.0,
			EnemyDamageMult = 1.0,
			Unlocks = { "undead_shambler", "the_nurse" },
		},
		[2] = {
			Label = "The Drowned Yards", -- (one place with the third: configs/Castle.Joined)
			EnemyHealthMult = 1.05,
			EnemyDamageMult = 1.05,
			Unlocks = { "undead_runner", "the_drowned" },
		},
		[3] = {
			Label = "The Drowned Yards",
			EnemyHealthMult = 1.1,
			EnemyDamageMult = 1.1,
			Unlocks = { "undead_crawler", "undead_brute_heavy" },
		},
		[4] = {
			-- The turn: the Catacombs, and the first who cannot be killed.
			Label = "Graveyard",
			EnemyHealthMult = 1.25,
			EnemyDamageMult = 1.2,
			Unlocks = { "plague_doctor" },
		},
		[5] = {
			-- THE SPIKE.
			Label = "The Great Pit", -- (he is no unit of configs/Enemies: Server/World/Trial/Overseer)
			EnemyHealthMult = 1.5,
			EnemyDamageMult = 1.45,
			Unlocks = { "undead_spearman" },
		},
		[6] = {
			Label = "Great Hall",
			EnemyHealthMult = 1.7,
			EnemyDamageMult = 1.6,
			Unlocks = { "the_huntsman" },
		},
		[7] = {
			Label = "The Rows",
			EnemyHealthMult = 1.85,
			EnemyDamageMult = 1.7,
			Unlocks = {},
		},
		[8] = {
			Label = "Inner Ward",
			EnemyHealthMult = 2.0,
			EnemyDamageMult = 1.85,
			Unlocks = { "undead_knight" },
		},
		[9] = {
			Label = "Keep Steps",
			EnemyHealthMult = 2.2,
			EnemyDamageMult = 2.0,
			Unlocks = { "the_king" },
		},
	},

	--[[
		Party-size tiers, ascending: a group of `count` players gets the first
		tier whose `maxPlayers` it fits into. Shown in the lobby when boarding
		and carried across in the teleport payload.
	]]
	Tiers = {
		{ id = "Normal", maxPlayers = 4 },
		{ id = "Hard", maxPlayers = 8 },
	},

	--[[
		DANGER: the third curve, on top of the party size and the depth. One number from 0 to 100 that the train
		shows ("+34 of 100 harder") and the run uses (Shared/Danger, Shared/Scaling.setRunDanger).

		It has two parts:
		  the mode      Hard adds `Mode.Hard` points. A party of 5 or more is Hard whatever it chooses; a smaller
		                one may choose Hard, never the other way round (a big party cannot play Normal).
		  the veterans  the AVERAGE level of the party, from level 1 (0 points) to MaxLevel (`LevelPoints`). So a
		                pair of level-100 players is +100, and a level-50 pair about +50.

		THE SHIELD keeps a new player from being buried by their friends' levels. The third-weakest player of the
		party decides it: if three or more are rookies (level 5 or less) only `Keep` (15%) of the veterans' points
		count; from level 5 to level 20 of that third player the shield fades out (a third player at level 12 keeps
		about half), and from level 20 the average counts in full. Fewer than three players is never shielded: two
		level-0 players among veterans still take the average, as they chose to.
		  Example: four level-0 and four level-100 players, an average of 50, three or more rookies: the veterans
		  add 50 x 0.15 = 7.5 points, plus Hard's 25 for eight players.

		`AtFull` is what the enemies get at 100 points; any lower is a share of it. Damage is left alone, so a hard run is
		tense and not a run where one hit is a down, and no more of the dead come (see the top of this file): what a hard
		run changes for the nerves is `Hunter`, how much quicker whoever hunts you is. Provisional, like all of this.
	]]
	Danger = {
		Max = 100,
		MaxLevel = 100,
		LevelPoints = 100, -- the points of a party whose average level is MaxLevel
		Mode = { Normal = 0, Hard = 25 },
		Shield = { Need = 3, RookieBelow = 5, FreeFrom = 20, Keep = 0.15 },
		AtFull = { EnemyHealth = 0.6, Hunter = 0.1, Elite = 0.2, Reward = 0.5 },
	},
}

return table.freeze(Difficulty)
