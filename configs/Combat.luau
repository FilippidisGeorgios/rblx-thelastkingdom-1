--!strict
--[[
	Config: Combat
	Global combat RULES and structure (not weapon- or enemy-specific).

	Read via: Config.get("Combat")

	NOTE: `Resistances` is sensitive-ish (reveals defensive tuning). It syncs to
	ReplicatedStorage.Config for now while empty; candidate to move server-only
	with the other sensitive configs before real values land (see README).

	Schema:
		FriendlyFire           = boolean,   -- allow same-faction damage (default off/nil)
		CritMultiplier         = number,    -- global crit damage multiplier
		InvulnerabilitySeconds = number,    -- default i-frame window granted after a hit
		Resistances = {                     -- resist multipliers, looked up per faction
			[faction: string] = { [damageType: string]: number },
		},
		HitValidation = {                   -- server-side anti-cheat tolerances
			MaxRangeStuds    = number,
			MaxRatePerSecond = number,
		},
		Mend = { After, Every, Pieces, Share = { [mode]: number } }, -- life that comes back by itself (Domain/Mending)
]]

local Combat = {
	Resistances = {},
	HitValidation = {},

	--[[
		LIFE COMES BACK BY ITSELF (2026-12-30, the developer's own figures): four seconds without a blow, given or taken, and
		then a share of a full life every two seconds: 3% on the easy mode, 1% on the hard one. `Pieces`: each share comes in so
		many small steps, so the bar creeps and does not jump. World/MendService.
	]]
	Mend = {
		After = 4,
		Every = 2,
		Pieces = 4,
		Share = { Normal = 0.03, Hard = 0.01 },
	},
}

return table.freeze(Combat)
