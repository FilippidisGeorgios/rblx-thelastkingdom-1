--!strict
--[[
	Skins.spec
	The looks of the weapons: a skin changes the look and NOTHING else (no number of the fight can be written in one), it is
	owned before it is worn, the starting ones are everybody's, and the three files that hand them out (configs/Skins,
	Experience.LevelRewards, configs/Pass) agree about where each one is got, exactly once.

	Location: TestService.Tests.Skins.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Skins = require(ServerScriptService.Server.Domain.Skins)
local cfg: any = require(ReplicatedStorage.Config.Skins)
local Pass: any = require(ReplicatedStorage.Config.Pass)
local Experience: any = require(ReplicatedStorage.Config.Experience)

local ALLOWED = { Weapon = true, Name = true, Rarity = true, Line = true, Source = true, Base = true, Paint = true, Preview = true }
local PAINT = { Colour = true, Material = true, Variant = true }

local function contains(list: { string }?, id: string): boolean
	return list ~= nil and table.find(list, id) ~= nil
end

return function(t: any)
	t.test("a skin is a look and nothing else: no damage, reach, speed or shape can be written in one", function()
		for id, skin in cfg.List do
			for key in skin do
				assert(ALLOWED[key], ("%s has '%s': a skin may only change the look"):format(id, tostring(key)))
			end
			for part, paint in skin.Paint or {} do
				for key in paint do
					assert(PAINT[key], ("%s.%s has '%s'"):format(id, part, tostring(key)))
				end
			end
		end
	end)

	t.test("every skin is of a weapon in the list, of a known rarity, with a name and a line", function()
		local weapons: { [string]: any } = {}
		for _, weapon in cfg.Weapons do
			weapons[weapon.Id] = weapon
		end
		for id, skin in cfg.List do
			assert(weapons[skin.Weapon] and not weapons[skin.Weapon].Locked, id .. " is for a weapon of the game")
			assert(Skins.rank(cfg, skin.Rarity) > 0, id .. " has a rarity")
			assert(#skin.Name > 0 and #skin.Line > 0, id .. " has its words")
			assert(#Skins.where(cfg, skin) > 0, id .. " says where it is got")
			assert(skin.Base or skin.Preview, id .. " has a picture")
		end
	end)

	t.test("the five rarities, plain to fine, and each weapon has something of every one", function()
		local names = { "Common", "Rare", "Epic", "Mythical", "Special" }
		assert(#cfg.Rarities == 5, "five")
		for i, name in names do
			assert(cfg.Rarities[i].Id == name, i .. " is " .. name)
		end
		for _, weapon in cfg.Weapons do
			if not weapon.Locked then
				for _, name in names do
					local found = false
					for _, skin in cfg.List do
						found = found or (skin.Weapon == weapon.Id and skin.Rarity == name)
					end
					assert(found, weapon.Name .. " has a " .. name .. " skin")
				end
				assert(Skins.starter(cfg, weapon.Id) ~= nil, weapon.Name .. " has a look to begin with")
			end
		end
	end)

	t.test("each skin is given in exactly the one place its Source says", function()
		for id, skin in cfg.List do
			local source = skin.Source
			local places = 0
			for level, reward in Experience.LevelRewards do
				if contains(reward.Skins, id) then
					places += 1
					assert(source.Kind == "level" and source.Level == level, id .. " is a prize of level " .. level)
				end
			end
			for step, reward in Pass.Steps do
				if contains(reward.Skins, id) then
					places += 1
					assert(source.Kind == "pass" and source.Step == step, id .. " is on step " .. step)
				end
			end
			if source.Kind == "level" or source.Kind == "pass" then
				assert(places == 1, id .. " is really given there")
			else
				assert(places == 0, id .. " is found, not given")
				assert(source.Kind == "start" or source.Kind == "victory" or cfg.AreaNames[source.Area] ~= nil, id .. " is found somewhere that exists")
			end
		end
	end)

	t.test("a new player owns the starting looks, wears them, and may not wear another", function()
		local p: { [string]: any } = {}
		assert(Skins.worn(p, cfg, "starter_sword") == "sword_old" and Skins.worn(p, cfg, "shield") == "shield_smith", "the first looks")
		assert(Skins.worn(p, cfg, "axe") == nil, "a weapon that is not in the game wears nothing")
		local weapon, why = Skins.wear(p, cfg, "sword_king")
		assert(weapon == nil and why == "not yours", "not found yet")
		local none, why2 = Skins.wear(p, cfg, "a_made_up_skin")
		assert(none == nil and why2 == "no such skin", "nor one that does not exist")
		assert(Skins.worn(p, cfg, "starter_sword") == "sword_old", "nothing changed")
	end)

	t.test("found once, worn, and back again", function()
		local p: { [string]: any } = {}
		assert(Skins.give(p, cfg, "sword_watch", 5) and not Skins.give(p, cfg, "sword_watch", 6), "new only once")
		assert(not Skins.give(p, cfg, "sword_old", 5), "the first look is not news")
		assert(not Skins.give(p, cfg, "nothing", 5), "nor is a skin that does not exist")
		assert(Skins.wear(p, cfg, "sword_watch") == "starter_sword" and Skins.worn(p, cfg, "starter_sword") == "sword_watch", "worn")
		assert(Skins.worn(p, cfg, "hunting_bow") == "bow_yew", "the bow is as it was")
		assert(Skins.wear(p, cfg, "sword_old") == "starter_sword" and Skins.worn(p, cfg, "starter_sword") == "sword_old", "and off again")
	end)

	t.test("a worn skin that is lost, or was written for another weapon, falls back to the first look", function()
		local p: { [string]: any } = { skins = { owned = {}, worn = { starter_sword = "sword_king", hunting_bow = "sword_old" } } }
		assert(Skins.worn(p, cfg, "starter_sword") == "sword_old", "not owned")
		assert(Skins.worn(p, cfg, "hunting_bow") == "bow_yew", "a sword's skin on a bow")
	end)

	t.test("what an area and a victory leave to be found", function()
		assert(Skins.foundInArea(cfg, 1)[1] == "sword_soldier", "the barracks")
		assert(#Skins.foundInArea(cfg, 99) == 0, "nowhere")
		assert(Skins.foundInVictory(cfg)[1] == "shield_oath", "the King kneels")
	end)

	t.test("the page: every weapon in the list's order, its skins plain to fine, the first look first", function()
		local p: { [string]: any } = {}
		Skins.give(p, cfg, "bow_ash", 1)
		local view = Skins.view(p, cfg)
		assert(#view == #cfg.Weapons and view[2].id == "hunting_bow", "the list")
		assert(view[2].owned == 2 and view[2].total == 6, "two of six bows")
		assert(view[2].skins[1].id == "bow_yew" and view[2].skins[1].worn and view[2].skins[2].id == "bow_ash", "the yew bow, then the ash")
		assert(view[2].skins[6].rarity == "Special" and not view[2].skins[6].owned, "the finest last")
		assert(view[4].locked and #view[4].skins == 0 and view[4].worn == nil, "the axe is locked")
	end)
end
