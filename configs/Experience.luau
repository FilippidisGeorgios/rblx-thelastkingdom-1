--!strict
--[[
	Config: Experience
	Character progression: how much XP each level costs, what earns XP, and where the prizes sit.
	("Experience" here means XP/levels, distinct from the Roblox "experience".)

	Read via: Config.get("Experience"). Values are PROVISIONAL (tuned in the Balance phase).

	THE CURVE (level 100 is the top, and the way there is meant to be long):
	  levels  1 to 30   EASY. The cost grows 12% a level from 60 XP: the first ten levels take a handful of kills
	                    each, level 20 costs about 500 XP, level 30 about 1,600. A first-timer climbs through
	                    these in the first few runs.
	  levels 31 to 100  HARD. Each level costs 4% more than the last, with nothing to soften it: level 50 costs
	                    3,500 XP, level 75 about 9,000, level 99 about 24,000. At the sources below (a full
	                    victory is worth about 2,300 XP) the second half is dozens of runs, not a few.
	  Whole way: about 12,900 XP to reach level 30 and about 600,000 to reach level 100.

	Change the five numbers in `Curve`, not the table: it is built from them.

	Schema:
		MaxLevel     = number,
		XpToLevel    = { number },              -- XpToLevel[level] = XP to reach level+1
		Sources      = what a run pays, per player (Domain/RunXp)
		Milestones   = where the prizes are (Domain/LevelMilestones); `LevelRewards[level]` is what is given
]]

local Curve = {
	MaxLevel = 100,
	Base = 60, -- XP from level 1 to 2
	EarlyGrowth = 1.12, -- per level, up to EarlyUntil
	EarlyUntil = 30,
	LateGrowth = 1.04, -- per level, after it
}

local function build(): { number }
	local table_: { number } = {}
	local atTurn = Curve.Base * Curve.EarlyGrowth ^ (Curve.EarlyUntil - 1)
	for level = 1, Curve.MaxLevel - 1 do
		local xp = if level <= Curve.EarlyUntil
			then Curve.Base * Curve.EarlyGrowth ^ (level - 1)
			else atTurn * Curve.LateGrowth ^ (level - Curve.EarlyUntil)
		table_[level] = math.floor(xp / 5 + 0.5) * 5 -- tidy: whole fives
	end
	return table_
end

local Experience = {
	MaxLevel = Curve.MaxLevel,
	Curve = Curve,
	-- XP to go FROM this level to the next (index = level).
	XpToLevel = build(),

	--[[
		What a run pays each player when it ends (a win OR a wipe: progress persists). Chamber `n`
		pays `Chamber.Base + Chamber.PerChamber * n` the first time the party clears it in the run.
	]]
	Sources = {
		-- by the Tier of the enemy slain (configs/Enemies). Since 2026-12-30 seven to ten of the dead come in an area, about a
		-- third of what came before: each is worth three times as much, so that a run pays what it paid
		Kill = { Standard = 6, Elite = 16, Boss = 60 },
		Chamber = { Base = 30, PerChamber = 10 },
		Deed = 60, -- each deed done in the run (the party shares it)
		Won = 300, -- the castle is taken
		-- the rest of a good run: standing beside the party, and helping it
		Assist = 4, -- each dead enemy someone else finished, that this player had struck in the last seconds
		Revive = 40, -- each fallen friend this player raised
		Time = { PerMinute = 6, CapMinutes = 60 }, -- minutes spent on their feet in the run, up to the cap
		--[[
			A player who took no part (barely struck, helped nobody) is paid the SHARED prizes (chambers, deeds, the
			victory) at `IdleShare` of their value, and no time pay: a stand-in at the gate is not carried to a level.
			"Took part" is a contribution of `MinContribution`: damage dealt + 25 per assist + 100 per revive, which is
			a couple of good blows, so no one who plays comes near the line.
		]]
		Participation = { MinContribution = 100, IdleShare = 0.3, AssistWorth = 25, ReviveWorth = 100 },
	},

	--[[
		THE ROLL OF HONOUR on the closing card of a won run (Domain/Mvp): everyone aboard, in order of what they
		did. The weights are in "points of doing", nothing to do with XP. It is kept quiet on purpose: names, one
		line each, a small laurel for the first. A run with one player shows their tally and no laurel.
	]]
	Mvp = {
		Kill = { Standard = 1, Elite = 5, Boss = 30 },
		Assist = 0.5,
		Revive = 15,
		Damage = 0.01, -- per point dealt
	},

	--[[
		THE PRIZES OF THE ROAD, exactly where the developer put them (2026-12-26: "10, 20, 30, 40, 50, 70, 90, 100, and
		the last three must be good, without making it pay to win"). From `GreatFrom` up a prize is a GREAT one: a look
		nobody else has and a title.

		WHAT THEY ARE. The first four are the four charms that do something (configs/Chapel.Charms): one is worn at a time, and
		each is a small comfort, not a stronger blow. From 50 up they are looks and titles only. None of it can be bought,
		so nothing here is strength for money. The gold is PROVISIONAL: the money of the game is the last thing to be
		decided, and these numbers with it.

		Schema:  LevelRewards[level] = { Gold = number?, Items = { [itemId] = count }?, Skins = { skinId }?, Title = string? }
	]]
	Milestones = {
		Levels = { 10, 20, 30, 40, 50, 70, 90, 100 },
		GreatFrom = 70,
	},
	LevelRewards = {
		[10] = { Items = { saints_medal = 1 }, Gold = 150 },
		[20] = { Items = { brass_stirrup = 1 }, Gold = 300 },
		[30] = { Items = { hollow_lantern = 1 }, Gold = 500 },
		[40] = { Items = { mourners_veil = 1 }, Gold = 750 },
		[50] = { Skins = { "shield_chapel" }, Gold = 1000 },
		[70] = { Skins = { "bow_vesper" }, Gold = 2000, Title = "The Unbowed" },
		[90] = { Skins = { "sword_night" }, Gold = 3000, Title = "Bane of the Hollow" },
		[100] = { Skins = { "sword_king", "shield_king" }, Gold = 5000, Title = "Heir of Asterfall" },
	},
}

return table.freeze(Experience)
