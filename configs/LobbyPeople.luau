--!strict
--[[
	Config: LobbyPeople (2026-12-25)
	Who lives in the camp, where they stand, what they are at, and what they say when somebody comes near.

	Stood in the lobby by tools/PlacePeople (workspace.Lobby.People: after that they can be moved by hand), moved by
	Shared/Anim/FolkMotion, spoken for by Client/Controllers/FolkController.

	  Body   which of ServerStorage.Assets.LobbyFolk           At / Yaw  where, and the way they face (0 = toward the train)
	  Work   what FolkMotion makes them do                     Spot      the point they work on (world)
	  Drop   pieces of the body's clothes or tools left out
	  Slide  how far the tool is pushed through the fist       Flip      the tool the other way up
	  Coat   another colour for what is worn                   Says      one of these, over the head, when a player comes

	Read via: Config.get("LobbyPeople")
]]

export type Person = {
	Name: string,
	Body: string,
	At: Vector3,
	Yaw: number,
	Work: string,
	Spot: Vector3?,
	Slide: number?,
	Flip: boolean?,
	Drop: { string }?,
	Coat: Color3?,
	Says: { string }?,
}

local People: { Person } = {
	-- the train: one at each end of the steps
	{
		Name = "Guard of the West Steps",
		Body = "guard",
		At = Vector3.new(-47.4, 2, -53.4),
		Yaw = 172,
		Work = "guard",
		Slide = 1.05,
		Says = {
			"Four to a wagon. Look to each other.",
			"The rails go on past the ridge. We do not.",
			"Nobody has walked back up that line in three nights.",
		},
	},
	{
		Name = "Guard of the East Steps",
		Body = "guard",
		At = Vector3.new(-4.4, 2, -54.6),
		Yaw = 190,
		Work = "guard",
		Slide = 1.05,
		Coat = Color3.fromRGB(96, 84, 70),
		Says = {
			"Keep a wall at your back and a friend at your side.",
			"My brother took the second wagon. Ask after him, will you?",
			"If the King is still up there, he knows we are coming.",
		},
	},
	-- the square: the first face a newcomer sees
	{
		Name = "Watchman of the Square",
		Body = "watchman",
		At = Vector3.new(-10.5, 2, 31),
		Yaw = 200,
		Work = "watch",
		Says = {
			"New face. Good. We need every one.",
			"The Veteran is by the train. Hear him out before you ride.",
			"Quiet tonight. I do not like it quiet.",
		},
	},
	-- the towers
	{ Name = "Archer of the West Tower", Body = "archer", At = Vector3.new(-92.4, 22.68, -49.0), Yaw = 6, Work = "archer", Drop = { "arrow" } },
	{ Name = "Archer of the East Tower", Body = "archer", At = Vector3.new(102.2, 22.68, -42.4), Yaw = -8, Work = "archer", Drop = { "arrow" } },
	-- the fire
	{
		Name = "Cook",
		Body = "cook",
		At = Vector3.new(-23.4, 2, 100.7),
		Yaw = 0,
		Work = "cook",
		Spot = Vector3.new(-23.4, 5.6, 97.9),
		Flip = true,
		Says = {
			"Barley, onion, and whatever the archers shot.",
			"Eat before you ride. Nobody cooks down there.",
			"Bring your own bowl next time.",
		},
	},
	-- the market
	{
		Name = "Merchant",
		Body = "merchant",
		At = Vector3.new(35.25, 2, 13.4),
		Yaw = 90,
		Work = "merchant",
		Spot = Vector3.new(34.2, 5.3, 13.4),
		Says = {
			"Bread, jugs, a good ham. Look all you like.",
			"I sell to the ones who come back, too. There are fewer.",
			"Gold from the castle is still gold.",
		},
	},
	{
		Name = "Cloth Merchant",
		Body = "merchant",
		At = Vector3.new(35.25, 2, 28.0),
		Yaw = 88,
		Work = "merchant",
		Spot = Vector3.new(34.2, 5.3, 28.0),
		Coat = Color3.fromRGB(74, 58, 44),
		Says = {
			"Wool from over the river. The last of it.",
			"Take a blanket. The halls are cold.",
		},
	},
	{
		Name = "Groom",
		Body = "groom",
		Drop = { "BodyTabardFront", "BodyTabardBack", "BodyStar" }, -- a man of the stable, not a soldier
		At = Vector3.new(42.2, 2, 36.6),
		Yaw = -90,
		Work = "groom",
		Spot = Vector3.new(44.5, 6.2, 36.6),
		Says = {
			"The horses will not go near the line. Clever beasts.",
			"This was the King's own saddle once.",
		},
	},
	-- the chapel
	{
		Name = "Brother",
		Body = "brother",
		At = Vector3.new(10.2, 3.4, 106.4),
		Yaw = 14,
		Work = "pray",
		Says = {
			"I will say your name tonight.",
			"He was a good King once. Pray for that one.",
			"Leave what you carry on the table. It will be here.",
		},
	},
}

local LobbyPeople = {
	-- how near a player must be for one of them to look up and to speak
	LookRange = 15,
	SpeakRange = 11,
	SpeakAgain = 45, -- seconds before the same one speaks again
	SpeakSeconds = 4.4,

	People = People,

	-- the smith is the developer's own, and stays where he is: he is only given a hammer
	Smith = { Hammer = 0.85, Grip = 0.45, Spot = Vector3.new(-38.35, 4.12, 26.0) },
}

return table.freeze(LobbyPeople)
