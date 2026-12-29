--!strict
--[[
	Struck.spec
	Validates what a blade is told it met (Shared/Combat/Struck): by the material, and where a modelled thing has none of its
	own, by the words of its name; and that every kind it can answer has a row in configs/HitFeel.Stone with sounds that exist.

	Location: TestService.Tests.Struck.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Struck = require(ReplicatedStorage.Shared.Combat.Struck)

return function(t: any)
	t.test("the material says it", function()
		assert(Struck.kindOf("Slate", { "Anything" }) == "stone", "slate is stone")
		assert(Struck.kindOf("Concrete", { "WoodenDoor" }) == "stone", "the material counts before the name")
		assert(Struck.kindOf("WoodPlanks", {}) == "wood", "planks")
		assert(Struck.kindOf("CorrodedMetal", {}) == "iron", "rusted iron")
		assert(Struck.kindOf("Ground", {}) == "earth" and Struck.kindOf("LeafyGrass", {}) == "earth", "the ground")
		assert(Struck.kindOf("Fabric", {}) == "cloth", "cloth")
	end)

	t.test("water, air and light are nothing", function()
		for _, name in { "Water", "Air", "Neon", "ForceField" } do
			assert(Struck.kindOf(name, { "StoneWall" }) == nil, name)
		end
	end)

	t.test("a modelled thing is told by its name, or by what it belongs to", function()
		assert(Struck.kindOf("Plastic", { "PitStones_Stone" }) == "stone", "the kits name what they are made of")
		assert(Struck.kindOf("Plastic", { "Gallows_Iron" }) == "iron", "iron")
		assert(Struck.kindOf("SmoothPlastic", { "Mesh", "OldBarrel" }) == "wood", "its owner's name")
		assert(Struck.kindOf("SmoothPlastic", { "Mesh_001", "Geometry", "GraveSlab" }) == "stone", "two owners up")
		assert(Struck.kindOf("Plastic", { "IronDoor" }) == "iron", "a door of iron is iron")
		assert(Struck.kindOf("Plastic", { "Thing" }) == "wood", "nobody can tell: a dull knock")
	end)

	t.test("every material of the engine is known: only what is wood, or cannot be told, is taken for wood", function()
		local wood = { Wood = true, WoodPlanks = true, Cardboard = true, Plastic = true, SmoothPlastic = true }
		local none = { Air = true, Water = true, Neon = true, ForceField = true }
		for _, item in Enum.Material:GetEnumItems() do
			local kind = Struck.kindOf(item.Name, { "Thing" })
			assert((kind == nil) == (none[item.Name] == true), item.Name .. " is something, or is nothing")
			assert((kind == "wood") == (wood[item.Name] == true), item.Name .. " is taken for " .. tostring(kind))
		end
	end)

	t.test("each kind has its row, and its sounds and its shake exist", function()
		local feel = Config.get("HitFeel")
		local audio = Config.get("Audio")
		for _, kind in { "stone", "iron", "wood", "earth", "cloth" } do
			local row = feel.Stone[kind]
			assert(row, "a row for " .. kind)
			assert(row.Back == true or row.Stop or kind == "cloth", kind .. ": the blade is thrown back or held")
			for _, name in row.Sounds do
				local def = audio[name]
				assert(def and def.Ids and #def.Ids > 0, kind .. ": no sound called " .. name)
			end
			assert(row.Rumble == nil or feel.Rumble[row.Rumble], kind .. ": no shake called " .. tostring(row.Rumble))
		end
	end)
end
