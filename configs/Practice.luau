--[[
	Config: Practice (2026-12-25)
	The practice yard of the lobby: the developer's own weapon racks, whose "Take" now does what it says, and the straw
	men beside them. Nothing here is worth anything: no gold, no experience, nobody can be hurt.

	Read via: Config.get("Practice") (Server/Hub/PracticeService, Client/Controllers/PracticeController)
]]

local Practice = {
	-- the racks: every model under this folder that has a part `Interactive` with a prompt in it can be taken
	Racks = { Folder = "Decorations", Name = "Weapon Racks", Part = "Interactive" },
	StrawTag = "TLK_StrawMan", -- the straw men (tools/DressLobby sets it)

	--[[
		By the name of the model on the rack.
		  Along   the part's own axis the weapon lies on, pommel to point
		  At      where the fist closes, as a share of the length, from the middle (below zero = toward the pommel)
		  Most    the longest it may be in the hand, studs (a six stud blade would stand in front of your eyes)
		  Pose    the weapon of configs/Gear whose way of being held and swung it borrows
		  Weight  how hard it shoves a straw man
		  Gap     seconds before it can strike again
	]]
	Weapons = {
		["Linked Sword"] = { Title = "Sword", Along = "Z", At = -0.31, Most = 4.0, Pose = "starter_sword", Weight = 0.9, Gap = 0.6 },
		["Trust Blade"] = { Title = "Arming sword", Along = "Y", At = -0.34, Most = 4.0, Pose = "starter_sword", Weight = 0.9, Gap = 0.6 },
		["Claymore"] = { Title = "Claymore", Along = "Z", At = -0.33, Most = 4.7, Pose = "starter_sword", Weight = 1.25, Gap = 0.75 },
		["Highlander Sword"] = { Title = "Highland sword", Along = "Z", At = -0.338, Most = 4.7, Pose = "starter_sword", Weight = 1.25, Gap = 0.75 },
		["Battle Axe"] = { Title = "Battle axe", Along = "Z", At = -0.24, Most = 3.7, Pose = "starter_sword", Weight = 1.5, Gap = 0.85 },
		["Mace"] = { Title = "Mace", Along = "Z", At = -0.297, Most = 2.9, Pose = "starter_sword", Weight = 1.35, Gap = 0.7 },
		-- held in both hands at the chest as a spear is; it shoots instead of striking
		["Crossbow"] = { Title = "Crossbow", Along = "Z", At = -0.17, Most = 3.5, Pose = "footman_spear", Shoots = true, Turn = -31, Weight = 1.1, Gap = 1.6 },
	},

	Reach = 6.6, -- studs from the middle of a body to the middle of a straw man
	Arc = 52, -- degrees to either side of where you look

	Bolt = {
		Far = 220, -- studs
		Speed = 210, -- studs a second
		Stays = 30, -- seconds it stands where it struck
		Most = 24, -- in the world at once, on one screen
	},

	-- how a straw man takes a blow (only a picture, on each player's own screen)
	Straw = {
		Shove = 2.5, -- radians a second at Weight 1
		Stiff = 11, -- how quickly the stake brings him back (radians a second)
		Slack = 0.13, -- how soon he is still (0 = never)
		Twist = 1.5, -- how much he turns round the stake
		Most = 17, -- degrees, never further over
	},

	Hint = {
		Blade = "Left click: strike the straw men.   E at the rack, or 1: put it back.",
		Shoots = "Left click: loose a bolt.   E at the rack, or 1: put it back.",
		Seconds = 9,
	},
}

return table.freeze(Practice)
