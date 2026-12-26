--!strict
--[[
	Config: Pass
	The battle pass (docs/systems/ProfilePass.md, Server/Domain/Pass): one road of steps that the runs move along.

	FREE, AND LOOKS ONLY. The developer keeps the money of the game for the very end (2026-12-26), so there is one road and
	it costs nothing; and whatever is on it is a skin, a title or a little gold, never strength (Pass.spec refuses anything
	else). If a paid road ever comes it is another list of the same kind, with the same rule.

	WHAT MOVES IT: the same experience a run pays (configs/Experience.Sources), won or lost. `XpPerStep` 1,000 with a full
	victory worth about 2,300 makes the whole road five or six victories, or some fifteen shorter runs.

	A SEASON has an id. When the id changes, the road begins again from the first step; what was taken is kept for good.

	Schema, a step:  { Gold = number?, Skins = { skinId }?, Title = string? }

	Read via: Config.get("Pass")
]]

local Pass = {
	Season = {
		Id = "first_muster",
		Name = "The First Muster",
		Line = "The Company calls its people home. Every run, won or lost, takes you further.",
	},
	XpPerStep = 1000,
	Steps = {
		{ Gold = 60 },
		{ Title = "Of the First Muster" },
		{ Skins = { "shield_watch" } },
		{ Gold = 100 },
		{ Title = "Lantern Bearer" },
		{ Skins = { "sword_knight" } },
		{ Gold = 140 },
		{ Title = "Friend of Ravens" },
		{ Skins = { "bow_raven" } },
		{ Gold = 200 },
		{ Title = "The Last Watch" },
		{ Skins = { "bow_crown" } },
	},
}

return table.freeze(Pass)
