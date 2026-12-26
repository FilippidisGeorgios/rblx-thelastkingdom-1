--!strict
--[[
	Prizes.spec
	The claim: a prize of the road is collected once, by the player, into the purse, the stash and the skins; a bad reward
	is refused whole; and the real eight prizes give things that exist, the last three great, and no strength for money.

	Location: TestService.Tests.Prizes.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Prizes = require(ServerScriptService.Server.Domain.Prizes)
local Experience: any = require(ReplicatedStorage.Config.Experience)

local milestones = { Levels = { 5, 10, 15 }, GreatFrom = 10 }
local items = { bone_dust = true, iron_shard = true }

local rewards: { [number]: Prizes.Reward } = {
	[5] = { Gold = 100, Items = { bone_dust = 3 } },
	[10] = { Gold = 250, Items = { iron_shard = 2 }, Title = "Footman of the Wall" },
	[15] = { Items = { bone_dust = 5 } },
}

local function profile(level: number): { [string]: any }
	return { level = level, currency = 0, stash = {} }
end

return function(t: any)
	t.test("the prize levels up to the player's own", function()
		local levels = Prizes.prizeLevels(12, milestones)
		assert(#levels == 2 and levels[1] == 5 and levels[2] == 10, "5 and 10")
		assert(#Prizes.prizeLevels(4, milestones) == 0, "none before the first")
		assert(#Prizes.prizeLevels(100, Experience.Milestones) == 8, "eight stops on the real road")
	end)

	t.test("the real prizes: things that exist, skins and titles for the great ones, nothing that is a stronger blow", function()
		local realItems: any = require(ReplicatedStorage.Config.Items)
		local skins: any = require(ReplicatedStorage.Config.Skins)
		local chapel: any = require(ReplicatedStorage.Config.Chapel)
		local p = profile(100)
		for _, level in Experience.Milestones.Levels do
			local reward = Experience.LevelRewards[level]
			for key in reward do
				assert(key == "Gold" or key == "Items" or key == "Skins" or key == "Title", "only these four kinds of prize: " .. tostring(key))
			end
			for itemId in reward.Items or {} do
				local charm = chapel.Charms[itemId]
				assert(charm and not charm.Pending, itemId .. " is a charm that does something")
				assert(not (charm.Mods and charm.Mods.damage), itemId .. " does not strike harder")
			end
			if level >= Experience.Milestones.GreatFrom then
				assert(reward.Skins and #reward.Skins >= 1 and reward.Title, level .. " is a great prize: a skin and a title")
			end
			local claim, why = Prizes.claim(p, level, Experience.LevelRewards, Experience.Milestones, realItems, skins)
			assert(claim ~= nil, ("level %d can be claimed: %s"):format(level, tostring(why)))
			assert(#claim.skins == #(reward.Skins or {}), "every skin of it was new")
		end
		assert(#Prizes.waiting(p, Experience.LevelRewards, Experience.Milestones) == 0, "and then the road is collected")
	end)

	t.test("a prize with a skin nobody defined is refused whole", function()
		local p = profile(5)
		local broken: { [number]: Prizes.Reward } = { [5] = { Gold = 50, Skins = { "no_such_skin" } } }
		assert(Prizes.claim(p, 5, broken, milestones, items, { List = {} }) == nil, "refused")
		assert(p.currency == 0 and not Prizes.isClaimed(p, 5), "no gold given and not marked taken")
	end)

	t.test("what is waiting is what was reached, defined and not yet taken, lowest first", function()
		local p = profile(12)
		local waiting = Prizes.waiting(p, rewards, milestones)
		assert(#waiting == 2 and waiting[1].level == 5 and waiting[2].level == 10, "5 and 10; 15 is not reached")
		assert(not waiting[1].milestone and waiting[2].milestone, "the tenth is a milestone")
	end)

	t.test("claiming pays gold into the purse and items into the stash, and marks the level taken", function()
		local p = profile(10)
		local claim = Prizes.claim(p, 10, rewards, milestones, items)
		assert(claim ~= nil, "claimed")
		assert(claim.gold == 250 and claim.items.iron_shard == 2 and claim.title == "Footman of the Wall" and claim.milestone, "what was given")
		assert(p.currency == 250 and p.stash.iron_shard == 2, "in the profile")
		assert(p.prizes.titles["Footman of the Wall"] == true, "and the title is kept")
		assert(Prizes.isClaimed(p, 10) and not Prizes.isClaimed(p, 5), "only that level is taken")
	end)

	t.test("a prize is taken once: the second claim gives nothing", function()
		local p = profile(10)
		assert(Prizes.claim(p, 5, rewards, milestones, items) ~= nil, "the first time")
		local again, why = Prizes.claim(p, 5, rewards, milestones, items)
		assert(again == nil and why == "already taken", "refused: " .. tostring(why))
		assert(p.currency == 100 and p.stash.bone_dust == 3, "and nothing was paid twice")
		assert(#Prizes.waiting(p, rewards, milestones) == 1, "only the tenth is left")
	end)

	t.test("a level not yet reached, or without a prize, cannot be claimed", function()
		local p = profile(7)
		local early, why = Prizes.claim(p, 10, rewards, milestones, items)
		assert(early == nil and why == "not reached", "the tenth is for later")
		local odd, why2 = Prizes.claim(p, 7, rewards, milestones, items)
		assert(odd == nil and why2 == "no prize", "level 7 is not a prize level")
		assert(p.currency == 0 and next(p.stash) == nil, "nothing moved")
	end)

	t.test("a reward naming an item nobody defined is refused whole, and the level stays open", function()
		local p = profile(5)
		local broken: { [number]: Prizes.Reward } = { [5] = { Gold = 50, Items = { not_an_item = 1 } } }
		local claim, why = Prizes.claim(p, 5, broken, milestones, items)
		assert(claim == nil and why == "no prize", "refused")
		assert(p.currency == 0 and not Prizes.isClaimed(p, 5), "no gold given and not marked taken")
	end)

	t.test("several claims in a row add up, and an old profile without the field is mended", function()
		local p = profile(15)
		for _, level in { 5, 10, 15 } do
			assert(Prizes.claim(p, level, rewards, milestones, items) ~= nil, "claim " .. level)
		end
		assert(p.currency == 350 and p.stash.bone_dust == 8 and p.stash.iron_shard == 2, "the sum")
		assert(#Prizes.waiting(p, rewards, milestones) == 0, "the road is collected")
	end)
end
