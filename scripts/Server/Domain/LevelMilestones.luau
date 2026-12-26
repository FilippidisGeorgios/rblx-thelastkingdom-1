--!strict
--[[
	LevelMilestones (domain)
	Where the prizes sit on the road from level 1 to the top: at the levels `configs/Experience.Milestones.Levels` names
	(10, 20, 30, 40, 50, 70, 90, 100), and a MILESTONE (one of the great prizes) from `GreatFrom` up. Pure: levels and the
	config in, levels out.

	What a prize IS lives in `configs/Experience.LevelRewards[level]` (Domain/Prizes hands it over); this only says WHERE
	the prizes are and which ones a player has reached.

	Location: ServerScriptService.Server.Domain.LevelMilestones
]]

local LevelMilestones = {}

export type Rules = { Levels: { number }, GreatFrom: number }

export type Stop = {
	level: number,
	milestone: boolean, -- one of the great prizes
	reached: boolean,
	given: boolean, -- the config says what the prize is
}

-- Is there a prize at this level?
function LevelMilestones.isRewardLevel(level: number, rules: Rules): boolean
	return table.find(rules.Levels, level) ~= nil
end

function LevelMilestones.isMilestone(level: number, rules: Rules): boolean
	return level >= rules.GreatFrom and LevelMilestones.isRewardLevel(level, rules)
end

-- The next prize level above `level`, up to `maxLevel`; nil when there is none left.
function LevelMilestones.nextRewardLevel(level: number, maxLevel: number, rules: Rules): number?
	local best: number? = nil
	for _, at in rules.Levels do
		if at > level and at <= maxLevel and (best == nil or at < best) then
			best = at
		end
	end
	return best
end

-- Every prize level a player passes going from `from` to `to` (exclusive of `from`, inclusive of `to`).
function LevelMilestones.reachedBetween(from: number, to: number, rules: Rules): { number }
	local out: { number } = {}
	for level = from + 1, to do
		if LevelMilestones.isRewardLevel(level, rules) then
			table.insert(out, level)
		end
	end
	return out
end

-- The whole road, in order, for drawing: a stop at every prize level.
function LevelMilestones.road(level: number, maxLevel: number, rules: Rules, rewards: { [number]: any }?): { Stop }
	local stops: { Stop } = {}
	for at = 1, maxLevel do
		if LevelMilestones.isRewardLevel(at, rules) then
			table.insert(stops, {
				level = at,
				milestone = LevelMilestones.isMilestone(at, rules),
				reached = level >= at,
				given = rewards ~= nil and rewards[at] ~= nil,
			})
		end
	end
	return stops
end

return LevelMilestones
