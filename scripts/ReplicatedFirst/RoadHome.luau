--!strict
--[[
	RoadHome
	The picture of the loading screen, and where things lie in it (2026-12-29; docs/systems/Loading.md).

	ONE PLACE, SEEN FROM ONE SPOT: a valley at night with the castle on its hill, a village, the family's house, and in its
	window a candle and the child's wooden horse. The five pictures are the same camera with a longer and a longer lens
	(tools/blender/render_road_home.py), so each one lies exactly inside the widest: the screen can draw back from the
	candle to the castle, or go nearer to the castle, and what it shows is always sharp.

	`at` is where a picture's middle lies in the widest one (from its left and its top), `near` how many times nearer it is.
	The nearer ones are faded at their edges, so that no frame is seen where one ends.

	Read by TitleScreen here, and by Client/UI/TeleportScreen (the same picture while Roblox moves the player from one
	place to the other: on arrival the loading screen goes on from it without a jump).

	Location: ReplicatedFirst.RoadHome (it is there before anything else has come)
]]

export type Picture = { id: string, near: number, at: Vector2 }

local WINDOW = Vector2.new(0.7665, 0.64316)
local KEEP = Vector2.new(0.402, 0.262)

local RoadHome = {
	-- how wide the pictures are for their height
	Shape = 16 / 9,

	Valley = { id = "", near = 1, at = Vector2.new(0.5, 0.5) } :: Picture,
	Village = { id = "", near = 3.2, at = WINDOW } :: Picture,
	House = { id = "", near = 10.2, at = WINDOW } :: Picture,
	Window = { id = "", near = 31, at = WINDOW } :: Picture,
	Castle = { id = "", near = 2.45, at = KEEP } :: Picture,

	-- where a light burns (in the widest picture): the candle in the window, the lantern of the one who walks home
	Candle = Vector2.new(0.76246, 0.6446),
	Lantern = Vector2.new(0.4972, 0.7485),

	Title = { id = "", shape = 2048 / 794 },
	Sword = { cold = "", lit = "", shape = 1 / 0.24 },
	-- chalk drawings, 256 points each, side by side: the train, the wooden horse, the one with the beak, a lantern, an hourglass
	Marks = { id = "", train = 0, horse = 1, beak = 2, lantern = 3, glass = 4 },
	Glow = "rbxassetid://91771323998821",
	Veil = "rbxassetid://115318178844462",

	-- where the name of the game stands on a wide screen (of the screen): the middle of its top edge, and how wide it is
	TitleAt = Vector2.new(0.785, 0.055),
	TitleWide = 0.38,
}

return RoadHome
