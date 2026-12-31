--!strict
--[[
	Config: Skins
	The looks a player's weapons can wear (docs/systems/ProfilePass.md, Server/Domain/Skins). A SKIN CHANGES THE LOOK AND
	NOTHING ELSE: there is no number of the fight in this file, and Skins.spec refuses one.

	THE FIVE RARITIES are the developer's (2026-12-26): Common grey, Rare light blue, Epic mauve, Mythical "the royal bordeaux",
	Special gold with beige. A square shows its rarity by its colour, its edge, a faint sheen AND its written name (a player
	who cannot tell the colours apart still reads it).

	WHERE A SKIN COMES FROM (`Source`). Nothing is random and nothing is sold: every skin has one known place, written on its
	square until the player has it.
	  { Kind = "start" }             everybody has it: what the weapon looks like without a skin
	  { Kind = "area", Area = n }    found in the castle: the first time the player is there when area n is cleared
	  { Kind = "victory" }           found when the King kneels
	  { Kind = "level", Level = n }  the prize of that level (configs/Experience.LevelRewards gives it)
	  { Kind = "pass", Step = n }    that step of the battle pass (configs/Pass gives it)
	Skins.spec holds the three files together: a skin is given in exactly the one place its Source says.

	THE MODELS. `Base` is a model in `ReplicatedStorage.WeaponModels` (put there by tools/BuildWeaponModels, from our own
	uploaded meshes); `Paint` recolours its parts by name. A skin without a `Base` leaves the weapon as it is (the developer's
	own sword, the yew bow).

	Read via: Config.get("Skins")
]]

type Paint = { Colour: Color3?, Material: Enum.Material?, Variant: string? }

local rgb = Color3.fromRGB
local METAL = Enum.Material.Metal
local LEATHER = Enum.Material.Leather
local WOOD = Enum.Material.Wood
local SMOOTH = Enum.Material.SmoothPlastic

local function paint(colour: Color3, material: Enum.Material?, variant: string?): Paint
	return { Colour = colour, Material = material, Variant = variant }
end

local Skins = {
	-- from the plainest to the finest; `Sheen` is the light that lies across the square
	Rarities = {
		{ Id = "Common", Colour = rgb(142, 144, 148), Sheen = rgb(196, 198, 202) },
		{ Id = "Rare", Colour = rgb(104, 172, 222), Sheen = rgb(182, 220, 246) },
		{ Id = "Epic", Colour = rgb(158, 112, 190), Sheen = rgb(212, 180, 234) },
		{ Id = "Mythical", Colour = rgb(148, 34, 58), Sheen = rgb(222, 120, 136) },
		{ Id = "Special", Colour = rgb(206, 164, 82), Sheen = rgb(240, 226, 188) },
	},

	-- the list on the left of the Equipment page, top to bottom. `Locked` = a weapon that is not in the game yet.
	Weapons = {
		{ Id = "starter_sword", Name = "Sword", Icon = "sword" },
		{ Id = "hunting_bow", Name = "Bow", Icon = "bow" },
		{ Id = "shield", Name = "Shield", Icon = "shield" },
		{ Id = "axe", Name = "Axe", Icon = "axe", Locked = "It comes later." },
		{ Id = "mace", Name = "Mace", Icon = "mace", Locked = "It comes later." },
	},

	-- what an area is called on a square ("Clear the stables")
	AreaNames = {
		"the barracks",
		"the Drowned Yards",
		"the Drowned Yards",
		"the catacombs",
		"the Great Pit",
		"the King's Wood",
		"the market rows",
		"the last line",
		"the keep",
	},

	List = {
		--==================================================================
		-- THE SWORD
		--==================================================================
		sword_old = {
			Weapon = "starter_sword",
			Name = "The old blade",
			Rarity = "Common",
			Line = "It came out of the North with you.",
			Source = { Kind = "start" },
			Preview = "old_sword",
		},
		sword_soldier = {
			Weapon = "starter_sword",
			Name = "Soldier's sword",
			Rarity = "Common",
			Line = "One of four hundred, all alike.",
			Source = { Kind = "area", Area = 1 },
			Base = "arming_sword",
		},
		sword_watch = {
			Weapon = "starter_sword",
			Name = "Sword of the Watch",
			Rarity = "Rare",
			Line = "The night guard kept theirs cleaner than the day guard did.",
			Source = { Kind = "area", Area = 5 },
			Base = "knight_sword",
			Paint = {
				Blade = paint(rgb(176, 188, 200), METAL),
				Guard = paint(rgb(128, 140, 152), METAL),
				Pommel = paint(rgb(70, 110, 146), METAL),
				Grip = paint(rgb(38, 58, 80), LEATHER),
			},
		},
		sword_knight = {
			Weapon = "starter_sword",
			Name = "The mourning knight",
			Rarity = "Epic",
			Line = "Dark steel, and a ribbon that was violet once.",
			Source = { Kind = "pass", Step = 6 },
			Base = "knight_sword",
			Paint = {
				Blade = paint(rgb(112, 108, 124), METAL),
				Guard = paint(rgb(70, 62, 80), METAL),
				Pommel = paint(rgb(116, 88, 138), METAL),
				Grip = paint(rgb(58, 40, 70), LEATHER),
			},
		},
		sword_night = {
			Weapon = "starter_sword",
			Name = "Night over Asterfall",
			Rarity = "Mythical",
			Line = "Quenched on the night the star came down.",
			Source = { Kind = "level", Level = 90 },
			Base = "night_sword",
			Paint = {
				Blade = paint(rgb(74, 68, 78), METAL),
				Guard = paint(rgb(92, 34, 48), METAL),
				Pommel = paint(rgb(92, 34, 48), METAL),
				Grip = paint(rgb(28, 22, 26), LEATHER),
			},
		},
		sword_king = {
			Weapon = "starter_sword",
			Name = "The King's sword",
			Rarity = "Special",
			Line = "He laid it down. You may take it up.",
			Source = { Kind = "level", Level = 100 },
			Base = "king_sword",
			Paint = {
				Blade = paint(rgb(222, 214, 194), METAL),
				Guard = paint(rgb(206, 164, 82), METAL),
				Pommel = paint(rgb(206, 164, 82), METAL),
				Grip = paint(rgb(196, 176, 134), LEATHER),
			},
		},

		--==================================================================
		-- THE BOW
		--==================================================================
		bow_yew = {
			Weapon = "hunting_bow",
			Name = "Yew bow",
			Rarity = "Common",
			Line = "Plain, straight, and older than you.",
			Source = { Kind = "start" },
			Preview = "long_bow",
		},
		bow_ash = {
			Weapon = "hunting_bow",
			Name = "Ash bow",
			Rarity = "Common",
			Line = "Pale wood from the paddock fence.",
			Source = { Kind = "area", Area = 2 },
			Base = "long_bow",
			Paint = {
				Wood = paint(rgb(178, 158, 122), WOOD),
				Horn = paint(rgb(96, 84, 70), SMOOTH),
				Leather = paint(rgb(88, 70, 52), LEATHER),
			},
		},
		bow_hunter = {
			Weapon = "hunting_bow",
			Name = "The Huntsman's bow",
			Rarity = "Rare",
			Line = "He hunted for the King's table. Then for nothing.",
			Source = { Kind = "area", Area = 6 },
			Base = "recurve_bow",
			Paint = {
				Wood = paint(rgb(74, 88, 102), WOOD),
				Horn = paint(rgb(198, 204, 208), SMOOTH),
				Leather = paint(rgb(38, 58, 80), LEATHER),
			},
		},
		bow_raven = {
			Weapon = "hunting_bow",
			Name = "Raven",
			Rarity = "Epic",
			Line = "The birds come when it is strung.",
			Source = { Kind = "pass", Step = 9 },
			Base = "recurve_bow",
			Paint = {
				Wood = paint(rgb(44, 36, 52), WOOD),
				Horn = paint(rgb(118, 90, 140), SMOOTH),
				Leather = paint(rgb(70, 44, 88), LEATHER),
			},
		},
		bow_vesper = {
			Weapon = "hunting_bow",
			Name = "Vesper",
			Rarity = "Mythical",
			Line = "Named for the bell that rings before dark.",
			Source = { Kind = "level", Level = 70 },
			Base = "royal_bow",
			Paint = {
				Wood = paint(rgb(92, 22, 36), WOOD),
				Horn = paint(rgb(40, 34, 38), SMOOTH),
				Leather = paint(rgb(30, 24, 26), LEATHER),
				Metal = paint(rgb(96, 92, 98), METAL),
			},
		},
		bow_crown = {
			Weapon = "hunting_bow",
			Name = "Bow of the crown",
			Rarity = "Special",
			Line = "Made for a hunt that never rode out.",
			Source = { Kind = "pass", Step = 12 },
			Base = "royal_bow",
			Paint = {
				Wood = paint(rgb(196, 176, 134), WOOD),
				Horn = paint(rgb(214, 200, 168), SMOOTH),
				Leather = paint(rgb(110, 80, 48), LEATHER),
				Metal = paint(rgb(206, 164, 82), METAL),
			},
		},

		--==================================================================
		-- THE SHIELD
		--==================================================================
		shield_smith = {
			Weapon = "shield",
			Name = "The smith's shield",
			Rarity = "Common",
			Line = "It hung over the forge until somebody asked for it.",
			Source = { Kind = "start" },
			Base = "smith_shield",
		},
		shield_board = {
			Weapon = "shield",
			Name = "Plain board",
			Rarity = "Common",
			Line = "Good oak. It was the lid of something.",
			Source = { Kind = "area", Area = 3 },
			Base = "kite_shield",
			Paint = {
				Paint = paint(rgb(112, 90, 66), Enum.Material.WoodPlanks),
				Brass = paint(rgb(96, 92, 90), METAL),
			},
		},
		shield_watch = {
			Weapon = "shield",
			Name = "Shield of the Watch",
			Rarity = "Rare",
			Line = "Blue, so that the men on the wall knew their own.",
			Source = { Kind = "pass", Step = 3 },
			Base = "kite_shield",
			Paint = {
				Paint = paint(rgb(46, 72, 96), WOOD),
				Brass = paint(rgb(188, 196, 204), METAL),
				Iron = paint(rgb(150, 158, 166), METAL),
			},
		},
		shield_chapel = {
			Weapon = "shield",
			Name = "The chapel star",
			Rarity = "Epic",
			Line = "It stood by the altar for forty years.",
			Source = { Kind = "level", Level = 50 },
			Base = "star_shield",
			Paint = {
				Face = paint(rgb(62, 44, 76), SMOOTH),
				Star = paint(rgb(202, 184, 220), METAL),
				Rim = paint(rgb(120, 112, 132), METAL),
			},
		},
		shield_oath = {
			Weapon = "shield",
			Name = "The oath kept",
			Rarity = "Mythical",
			Line = "The Company's colours, carried all the way up.",
			Source = { Kind = "victory" },
			Base = "star_shield",
			Paint = {
				Face = paint(rgb(104, 16, 36), SMOOTH),
				Star = paint(rgb(196, 188, 178), METAL),
				Rim = paint(rgb(70, 66, 70), METAL),
			},
		},
		shield_king = {
			Weapon = "shield",
			Name = "The King's shield",
			Rarity = "Special",
			Line = "Gold on beige. It was never struck.",
			Source = { Kind = "level", Level = 100 },
			Base = "star_shield",
			Paint = {
				Face = paint(rgb(176, 158, 122), SMOOTH),
				Star = paint(rgb(206, 164, 82), METAL),
				Rim = paint(rgb(206, 164, 82), METAL),
			},
		},
	},
}

return table.freeze(Skins)
