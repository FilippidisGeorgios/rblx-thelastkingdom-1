--!strict
--[[
	Config: ItemArt
	The picture of each item (UI/ItemArt, UI/ItemCard): the AI-generated mesh and its texture, as asset ids,
	so a place needs no copy of the models, only the config. An item with no entry here is drawn from its
	`Look` in configs/Items (a block, a ball, a disc, a bar). Every page_* shares the `page` entry.

	Made with the Studio generate_mesh tool (a text prompt per item, in docs/systems/ItemArt.md): to remake one,
	generate it again and replace its two ids.

	Read via: Config.get("ItemArt")

	Art = {
		[key] = {
			Mesh = "rbxassetid://...",
			Texture = "rbxassetid://...",
			Size = Vector3,     -- how big the mesh is by itself (MeshPart.MeshSize): what lies on the ground is scaled by it
			Tilt = Vector3?,    -- degrees the model is turned toward the viewer; default (14, -38, 0)
		},
	}
]]

local ItemArt = {
	Art = {
		bone_dust = { Mesh = "rbxassetid://139672385940052", Texture = "rbxassetid://124288464646992", Size = Vector3.new(1.000, 0.809, 0.754) },
		grave_cloth = { Mesh = "rbxassetid://102098918362470", Texture = "rbxassetid://75530439075732", Size = Vector3.new(0.799, 1.000, 0.797) },
		rusted_iron = { Mesh = "rbxassetid://88312305338421", Texture = "rbxassetid://76617923425683", Size = Vector3.new(0.276, 0.500, 0.274) },
		wild_feather = { Mesh = "rbxassetid://136988444118005", Texture = "rbxassetid://135607675567935", Size = Vector3.new(0.298, 0.300, 0.031) },
		tallow = { Mesh = "rbxassetid://119512339284795", Texture = "rbxassetid://127775093857976", Size = Vector3.new(0.800, 0.312, 0.800) },
		grave_silver = { Mesh = "rbxassetid://116814435661246", Texture = "rbxassetid://78570010594846", Size = Vector3.new(0.870, 0.314, 0.500) },
		hollow_ember = { Mesh = "rbxassetid://76944998813420", Texture = "rbxassetid://85103318633386", Size = Vector3.new(0.800, 0.783, 0.790) },
		bandage = { Mesh = "rbxassetid://132181896354465", Texture = "rbxassetid://135205083566192", Size = Vector3.new(0.468, 0.579, 0.800) },
		arrow_bundle = { Mesh = "rbxassetid://94998704505412", Texture = "rbxassetid://100206401558367", Size = Vector3.new(0.135, 0.400, 0.133) },
		oil_pot = { Mesh = "rbxassetid://120229237092053", Texture = "rbxassetid://74776813804689", Size = Vector3.new(0.750, 0.800, 0.767) },
		hearty_dish = { Mesh = "rbxassetid://130906248920859", Texture = "rbxassetid://111701230028915", Size = Vector3.new(0.838, 0.600, 0.841) },
		saints_medal = { Mesh = "rbxassetid://114804233345729", Texture = "rbxassetid://97089396140587", Size = Vector3.new(0.781, 1.000, 0.097) },
		company_signet = { Mesh = "rbxassetid://82118950664453", Texture = "rbxassetid://99871759204227", Size = Vector3.new(0.163, 0.194, 0.200) },
		brass_stirrup = { Mesh = "rbxassetid://106444852379517", Texture = "rbxassetid://116320841330029", Size = Vector3.new(0.395, 0.603, 0.300) },
		mourners_veil = { Mesh = "rbxassetid://122713070836876", Texture = "rbxassetid://106110914587994", Size = Vector3.new(0.351, 0.300, 0.294) },
		hollow_lantern = { Mesh = "rbxassetid://100100455866724", Texture = "rbxassetid://126290320026581", Size = Vector3.new(0.699, 1.011, 0.700) },
		sextons_key = { Mesh = "rbxassetid://89149520650534", Texture = "rbxassetid://99428722649844", Size = Vector3.new(0.400, 0.867, 0.122) },
		kings_seal = { Mesh = "rbxassetid://81199509955208", Texture = "rbxassetid://80672018354905", Size = Vector3.new(0.799, 0.900, 0.145) },
		star_shard = { Mesh = "rbxassetid://91836898437677", Texture = "rbxassetid://87628324742653", Size = Vector3.new(0.500, 0.491, 0.185) },
		page = { Mesh = "rbxassetid://88449846831863", Texture = "rbxassetid://100598647091501", Size = Vector3.new(0.689, 0.379, 0.400) },
	},
}

return table.freeze(ItemArt)
