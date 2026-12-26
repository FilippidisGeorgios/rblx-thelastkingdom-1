--!strict
--[[
	LevelMilestones.spec
	Where the prizes sit: at the levels the config names and nowhere else, the great ones from a level up; the next one and
	how far, the prizes passed by a gain, and the whole road for drawing. And the real config, level by level, as the
	developer set it (2026-12-26).

	Location: TestService.Tests.LevelMilestones.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local LevelMilestones = require(ServerScriptService.Server.Domain.LevelMilestones)
local Experience: any = require(ReplicatedStorage.Config.Experience)

local rules = { Levels = { 10, 20, 30, 70 }, GreatFrom = 70 }

return function(t: any)
	t.test("a prize at the levels named and at no other; the great ones from GreatFrom up", function()
		assert(not LevelMilestones.isRewardLevel(1, rules), "level 1 is where everyone starts")
		assert(LevelMilestones.isRewardLevel(10, rules) and LevelMilestones.isRewardLevel(70, rules), "10 and 70")
		assert(not LevelMilestones.isRewardLevel(40, rules) and not LevelMilestones.isRewardLevel(15, rules), "40 and 15 are not named")
		assert(LevelMilestones.isMilestone(70, rules) and not LevelMilestones.isMilestone(30, rules), "70 is great, 30 is not")
		assert(not LevelMilestones.isMilestone(80, rules), "a high level without a prize is no great prize")
	end)

	t.test("the next prize above a level, and none past the last", function()
		assert(LevelMilestones.nextRewardLevel(1, 100, rules) == 10, "from 1 it is 10")
		assert(LevelMilestones.nextRewardLevel(10, 100, rules) == 20, "standing on one, the next")
		assert(LevelMilestones.nextRewardLevel(31, 100, rules) == 70, "over the gap")
		assert(LevelMilestones.nextRewardLevel(70, 100, rules) == nil, "nothing above the last")
		assert(LevelMilestones.nextRewardLevel(31, 60, rules) == nil, "nor past the top level")
	end)

	t.test("the prizes a gain passes: not the level left, the level reached", function()
		local got = LevelMilestones.reachedBetween(3, 21, rules)
		assert(#got == 2 and got[1] == 10 and got[2] == 20, "3 to 21 passes 10 and 20")
		assert(#LevelMilestones.reachedBetween(10, 19, rules) == 0, "10 to 19: the 10 was already had")
		assert(#LevelMilestones.reachedBetween(9, 10, rules) == 1, "reaching 10 counts")
		assert(#LevelMilestones.reachedBetween(17, 17, rules) == 0, "no gain, no prize")
	end)

	t.test("the road has a stop at each, reached up to the player's level", function()
		local road = LevelMilestones.road(23, 100, rules, { [10] = { Gold = 100 } })
		assert(#road == 4 and road[1].level == 10 and road[4].level == 70, "four stops in order")
		assert(road[2].reached and not road[3].reached, "20 is behind a level-23 player, 30 ahead")
		assert(road[4].milestone and not road[1].milestone, "the last is great")
		assert(road[1].given and not road[2].given, "a prize in the config shows as given")
	end)

	t.test("the real config: 10, 20, 30, 40, 50, 70, 90, 100, a prize at every one and at no other", function()
		local wanted = { 10, 20, 30, 40, 50, 70, 90, 100 }
		assert(#Experience.Milestones.Levels == #wanted, "eight")
		for i, level in wanted do
			assert(Experience.Milestones.Levels[i] == level, "stop " .. i .. " is " .. level)
			assert(Experience.LevelRewards[level] ~= nil, "a prize at " .. level)
		end
		local n = 0
		for _ in Experience.LevelRewards do
			n += 1
		end
		assert(n == #wanted, "and at no other level")
		assert(Experience.Milestones.GreatFrom == 70, "the last three are the good ones")
	end)
end
