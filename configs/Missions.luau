--!strict
--[[
	Config: Missions
	Data-driven mission definitions. A mission is an ordered list of objectives plus
	placeholder narrative and a (symbolic) reward. New missions are DATA, not code —
	the World MissionRuntimeService runs whatever is defined here.

	THE RUN IS THE CASTLE (2026-12-24). The nine areas say what to do in them (configs/Trials); the mission is the whole
	way through: it begins at the start platform and ends at the arch on top of the keep, and while it lasts a party
	that is all down has lost the run (World/DeathService). It used to be the three steps of the first test slice (walk
	here, walk there, kill the training dummies), was over in the second area, and left the rest of the castle outside
	any run.

	Schema: see `ReplicatedStorage.Shared.Mission.Types` (MissionDef / ObjectiveDef).
	Read via: Config.get("Missions")
]]

local Missions = {
	chapter_one_return = {
		id = "chapter_one_return",
		displayName = "The Return",
		region = "forgotten_lands",
		intro = "Forty years gone. You come back, and the castle is silent.",
		outro = "The King kneels, and the bells are quiet.",
		-- (what the run is worth is counted by World/RunSettlement: gold carried out, experience by what was done)
		objectives = {
			--[[
				`hint` is the line the PLAYER reads at the top of the screen, whenever no area has a line of its own up:
				in the passage from one area to the next, and in the first moments of each.

				PLAIN WORDS. Three or four of them, the ones a twelve-year-old uses. The story can be written however it
				likes; the instruction is a road sign, and a road sign nobody parses instantly has failed.
			]]
			{
				id = "leave_castle",
				type = "Leave",
				hint = "Go on through the castle",
				description = "Go through the castle, area by area, and out by the arch at the top of the keep.",
			},
		},
	},
}

return table.freeze(Missions)
