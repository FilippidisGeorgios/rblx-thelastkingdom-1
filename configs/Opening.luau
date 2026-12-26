--!strict
--[[
	Config: Opening
	The film a player sees ONCE, the very first time they ever join, before they enter the lobby (docs/systems/Opening.md).
	The story of the forty years in forty seconds: the castle at its best, the company that marched out (the player among
	them), the King who went down to the well under his castle, the night the dead rose, and the road back.

	It is DATA: when each picture begins and ends, where the camera goes, what the light is, what is said and heard. The
	stage is built by Shared/Opening/Stage, played by Client/Controllers/OpeningController, and Server/Hub/OpeningService
	decides who sees it. It cannot be skipped (the developer, 2026-12-25), so it is kept under forty seconds.

	All places are in the CASTLE's own studs (the Forgotten Lands' coordinates); `Origin` is where that is put in the lobby
	place, far out of sight of it. The deep room is `Deep` in the same studs.

	Read via: Config.get("Opening")
]]

local V = Vector3.new

local Opening = {
	Enabled = true,

	-- Seconds of black between "everything is loaded" and the first picture (the developer: two).
	AfterLoading = 2,
	-- The scene as a whole. Past `GiveUp` seconds the player goes into the game whatever has happened.
	Seconds = 39.4,
	GiveUp = 60,
	-- A player whose game stopped in the middle of it (a phone that ran out of memory) is not shown it for ever.
	Tries = 3,

	Origin = V(0, 0, -7000),
	Deep = V(2600, 0, 0),
	Ground = 2, -- the road's height
	Bridge = { Top = 1.35, From = 80, To = 145 },

	--======================================================================
	-- THE PICTURES
	--======================================================================
	--[[
		at, to     seconds of the scene
		light      a key of Light
		cam        the camera's way: at which share of the shot, where it stands, what it looks at, its field of view
		ease       "both" (starts and stops softly), "out" (already moving, stops softly), "none" (an even pace)
		shake      how much the hand that holds the camera moves
		dip        seconds of black at the start and at the end (a cut is 0)
		who        what is on the stage: wheat, crows, flags, company, dead, king, mist
	]]
	Shots = {
		{
			name = "castle", at = 0, to = 5.2, light = "gold", ease = "both", shake = 0.25, dip = { 1.4, 0 },
			who = { "wheat", "crows", "flags" },
			cam = {
				{ share = 0, eye = V(-96, 6.2, 330), aim = V(-34, 30, 60), fov = 52 },
				{ share = 1, eye = V(-84, 24, 296), aim = V(-8, 58, 20), fov = 56 },
			},
		},
		{
			name = "towers", at = 5.2, to = 8.6, light = "gold", ease = "none", shake = 0.3, dip = { 0, 0 },
			who = { "crows", "flags" },
			cam = {
				{ share = 0, eye = V(-250, 176, 128), aim = V(-150, 160, 6), fov = 46 },
				{ share = 1, eye = V(-196, 184, 118), aim = V(-90, 150, 4), fov = 46 },
			},
		},
		{
			name = "company", at = 8.6, to = 12, light = "gold", ease = "out", shake = 0.6, dip = { 0, 0 },
			who = { "company", "flags", "dust" },
			cam = {
				{ share = 0, eye = V(6.2, 3.0, 159), aim = V(-0.8, 7.6, 130), fov = 47 },
				{ share = 1, eye = V(5.4, 3.3, 172.5), aim = V(-0.6, 6.8, 146), fov = 45 },
			},
		},
		{
			name = "you", at = 12, to = 14.6, light = "gold", ease = "none", shake = 0.7, dip = { 0, 0.5 },
			who = { "company", "dust" },
			follow = "hero", -- the camera's places are measured from the player's own body
			focus = { 5, 0.35, 0.1 }, -- in focus round them; how soft what is far and near is
			cam = {
				{ share = 0, eye = V(4.6, 1.5, 6.4), aim = V(-0.4, 1.0, 0), fov = 38 },
				{ share = 1, eye = V(3.7, 1.6, 5.2), aim = V(-0.2, 1.25, 0), fov = 36 },
			},
		},
		{
			name = "well", at = 14.6, to = 20.4, light = "deep", ease = "out", shake = 0.25, dip = { 0.7, 0 },
			who = { "king" }, deep = true,
			cam = {
				{ share = 0, eye = V(6.4, 2.3, 27.5), aim = V(-0.6, 6.6, -4), fov = 58 },
				{ share = 1, eye = V(3.4, 5.4, 21.5), aim = V(-0.4, 5.2, 1), fov = 50 },
			},
		},
		{
			name = "reach", at = 20.4, to = 23.6, light = "deep", ease = "both", shake = 0.35, dip = { 0, 0 },
			focus = { 4, 0.4, 0.2 },
			who = { "king" }, deep = true,
			cam = {
				{ share = 0, eye = V(-3.6, 4.4, -0.6), aim = V(0, 5.85, 8), fov = 40 },
				{ share = 1, eye = V(-2.4, 4.9, 1.2), aim = V(-0.1, 6.35, 8), fov = 34 },
			},
		},
		{
			name = "night", at = 23.6, to = 27, light = "night", ease = "none", shake = 0.3, dip = { 0, 0 },
			who = { "crows", "mist" },
			cam = {
				{ share = 0, eye = V(-84, 24, 296), aim = V(-8, 58, 20), fov = 56 },
				{ share = 1, eye = V(-78, 26, 284), aim = V(-6, 60, 20), fov = 54 },
			},
		},
		{
			name = "dead", at = 27, to = 31, light = "night", ease = "out", shake = 0.6, dip = { 0, 0.35 },
			who = { "dead", "mist" },
			cam = {
				{ share = 0, eye = V(5.8, 3.0, 161), aim = V(-0.6, 6.4, 139), fov = 47 },
				{ share = 1, eye = V(5.0, 3.1, 165), aim = V(-0.6, 6.0, 148), fov = 44 },
			},
		},
	},

	--[[
		The last picture is the lobby itself, under its own light: from over the chapel, with the castle dark on the far
		hills, down past its roof to the player's own back. Then their eyes open. In the LOBBY's own studs.
		way: where the camera starts, and two places that pull it aside on its way (a curve: past the inn and the chapel)
		behind: where it ends, from the player's head; aim: what it looks at first, and at the end from the head
		face: which way the player stands meanwhile
	]]
	Home = {
		at = 31.6, to = 39.4, dip = { 1.2, 0.9 },
		way = { V(-4, 66, 190), V(-34, 46, 130), V(-30, 12, 88) },
		behind = V(0.5, 2.6, 9), aim = { V(4, 18, -60), V(1.2, 1.2, -24) }, fov = { 62, 56 }, face = V(0, 0, -1),
	},

	--======================================================================
	-- THE LIGHT
	--======================================================================
	Light = {
		gold = {
			Lighting = {
				ClockTime = 17, GeographicLatitude = 63, Brightness = 3.1, ExposureCompensation = 0.08,
				Ambient = Color3.fromRGB(58, 54, 62), OutdoorAmbient = Color3.fromRGB(98, 92, 100),
				ColorShift_Top = Color3.fromRGB(255, 172, 96), ColorShift_Bottom = Color3.fromRGB(40, 30, 26),
				EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 0.5, ShadowSoftness = 0.25,
			},
			Air = { Density = 0.27, Offset = 0.02, Color = Color3.fromRGB(230, 208, 184), Decay = Color3.fromRGB(196, 134, 86), Glare = 0.7, Haze = 1.8 },
			Tone = { Brightness = 0, Contrast = 0.18, Saturation = -0.2, TintColor = Color3.fromRGB(255, 238, 214) },
			Bloom = { Intensity = 0.35, Size = 40, Threshold = 1.5 },
			Rays = { Intensity = 0.09, Spread = 0.7 },
			Clouds = { Cover = 0.8, Density = 0.42, Color = Color3.fromRGB(255, 214, 178) },
			Windows = "day",
		},
		deep = {
			Lighting = {
				ClockTime = 0, GeographicLatitude = 45, Brightness = 0, ExposureCompensation = 0.35,
				Ambient = Color3.fromRGB(15, 17, 23), OutdoorAmbient = Color3.fromRGB(15, 17, 23),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.3,
			},
			Air = { Density = 0, Offset = 0, Color = Color3.fromRGB(60, 70, 84), Decay = Color3.new(), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0, Contrast = 0.12, Saturation = -0.1, TintColor = Color3.fromRGB(234, 242, 255) },
			Bloom = { Intensity = 0.7, Size = 36, Threshold = 1.1 },
			Rays = { Intensity = 0, Spread = 0 },
			Windows = "day",
		},
		night = {
			Lighting = {
				ClockTime = 4.2, GeographicLatitude = 63, Brightness = 8, ExposureCompensation = 0.55, -- (the moon stands where the evening sun stood)
				Ambient = Color3.fromRGB(40, 46, 62), OutdoorAmbient = Color3.fromRGB(96, 110, 144),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.3, ShadowSoftness = 0.3,
			},
			Air = { Density = 0.33, Offset = 0.1, Color = Color3.fromRGB(120, 136, 166), Decay = Color3.fromRGB(60, 70, 96), Glare = 0, Haze = 1.6 },
			Tone = { Brightness = 0, Contrast = 0.07, Saturation = -0.25, TintColor = Color3.fromRGB(222, 232, 255) },
			Bloom = { Intensity = 0.6, Size = 30, Threshold = 1.2 },
			Rays = { Intensity = 0, Spread = 0 },
			Windows = "night",
		},
	},
	-- The ground's own colours while the scene lasts: ripe fields and trodden earth. (One set for day and night: a new
	-- colour makes the terrain be built again, and that would be seen in the middle of the scene.)
	Water = Color3.fromRGB(58, 66, 66), -- the moat (the lobby's own water is a clear blue)
	Soil = { Grass = Color3.fromRGB(138, 112, 62), LeafyGrass = Color3.fromRGB(142, 114, 64), Mud = Color3.fromRGB(104, 84, 58), Ground = Color3.fromRGB(116, 94, 64), Concrete = Color3.fromRGB(140, 122, 98) },

	--======================================================================
	-- WHAT IS SAID (the Veteran's voice; the words are written small under the picture)
	--======================================================================
	Voice = {
		Volume = 1.28, -- (1.5 until 2026-12-26: the developer wanted him a little quieter)
		Duck = 0.72, -- how loud the music stays while someone speaks
		Lines = {
			{ at = 1.0, seconds = 4.3, id = "rbxassetid://96451134372992", text = "Asterfall. The strongest kingdom of the north." },
			{ at = 5.9, seconds = 5.65, id = "rbxassetid://88471308563437", text = "When a darkness woke beyond its borders, the king sent out his finest." },
			{ at = 12.3, seconds = 1.55, id = "rbxassetid://98558587657358", text = "You were one of them." },
			{ at = 14.85, seconds = 5.5, id = "rbxassetid://100166530712890", text = "You did not come back. So the king reached for the power beneath his castle." },
			{ at = 20.55, seconds = 2.7, id = "rbxassetid://92301921693864", text = "It was never meant for human hands." },
			{ at = 27.6, seconds = 2.15, id = "rbxassetid://102806221901314", text = "And the dead rose." },
			{ at = 31.7, seconds = 6.2, id = "rbxassetid://122849959380929", text = "Forty years have passed. Tonight, at last, you come home." },
		},
	},
	Title = { at = 35.4, to = 38.6, text = "THE LAST KINGDOM", sub = "The road back begins here" },

	--======================================================================
	-- WHAT IS HEARD
	--======================================================================
	-- from: the second of the track it starts at. keys: { second of the scene, volume }
	Music = {
		{ id = "rbxassetid://1837435712", from = 22.5, at = 0, keys = { { 0, 0 }, { 1.2, 0.55 }, { 11, 0.62 }, { 13.6, 0.5 }, { 15.4, 0 } } },
		{ id = "rbxassetid://1840651049", from = 24.0, at = 14.2, keys = { { 14.2, 0 }, { 16, 0.7 }, { 23.4, 0.9 }, { 24.2, 0.35 }, { 30, 0.6 }, { 32, 0 } } },
		{ id = "rbxassetid://1837435712", from = 6.0, at = 31.2, keys = { { 31.2, 0 }, { 33.4, 0.6 }, { 37.5, 0.7 }, { 39.4, 0 } } },
	},
	Hits = {
		{ at = 0.2, id = "rbxassetid://9119388384", from = 0.2, volume = 0.9, speed = 0.7, cut = 9 }, -- a deep far blow, under the first picture
		{ at = 14.7, id = "rbxassetid://9116799404", from = 0, volume = 1.1, speed = 0.5, cut = 3 }, -- an iron door, far above
		{ at = 23.3, id = "rbxassetid://9119388384", from = 0.2, volume = 2.0, speed = 0.55, cut = 9 },
		{ at = 23.7, id = "rbxassetid://9116282875", from = 1.3, volume = 0.9, speed = 1, cut = 9 }, -- the sky cracks with the white
		{ at = 24.1, id = "rbxassetid://9113169432", from = 0, volume = 1.8, speed = 0.85, cut = 9 },
		{ at = 26.2, id = "rbxassetid://9116282875", from = 1.3, volume = 0.6, speed = 0.9, cut = 9 },
		{ at = 26.5, id = "rbxassetid://9113169432", from = 0, volume = 1.4, speed = 0.75, cut = 9 },
		{ at = 28.75, id = "rbxassetid://9116282875", from = 1.3, volume = 0.7, speed = 0.95, cut = 9 }, -- and shows who comes over the bridge
		{ at = 29.05, id = "rbxassetid://9113169432", from = 0, volume = 1.4, speed = 0.8, cut = 9 },
		{ at = 35.4, id = "rbxassetid://98776183972329", from = 0, volume = 1.0, speed = 0.9, cut = 9 }, -- our own bell, with the name
	},
	White = { 23.15, 23.6, 24.1 }, -- the light out of the well fills the picture: it begins, is whole, is gone
	Flashes = { 23.75, 24.05, 26.25, 26.4, 28.75, 28.95 }, -- lightning (a flash of the whole sky)
	Boots = { "rbxassetid://9114523345", "rbxassetid://9114523358" },
	BootsVolume = 0.3,

	--======================================================================
	-- WHO IS ON THE STAGE
	--======================================================================
	Company = {
		Speed = 6.2, -- studs a second
		Lead = 137, -- where the front row is when the shot of the company begins
		Rows = 5, Between = 5.4, -- the rows, and how far one is behind the other
		Files = { -4.6, 0, 4.6 }, -- the three files across the road
		Hero = { 2, 3 }, -- the player's own place: row, file
		Carry = { "spear", "spear", "sword", "bow", "sword", "spear", "bow" },
	},
	DeadSpeed = 3.1,
	TheDead = { -- how each walks (kind) and whose body it is; across the road (x), and along it (z) when their shot begins
		{ kind = "undead_knight", body = "dead_knight", x = 0.6, z = 139 },
		{ kind = "undead_spearman", body = "dead_guard", x = -5.4, z = 134.5 },
		{ kind = "undead_shambler", body = "dead_soldier", x = 5.2, z = 136 },
		{ kind = "undead_shambler", body = "dead_burned", x = -2.6, z = 129.5 },
		{ kind = "undead_spearman", body = "dead_spearman", x = 3.0, z = 127.5 },
		{ kind = "undead_shambler", body = "dead_buried", x = -7.4, z = 126 },
		{ kind = "undead_runner", body = "dead_starved", x = 7.6, z = 128 },
		{ kind = "undead_brute_heavy", body = "dead_gravedigger", x = -1.0, z = 120.5 },
		{ kind = "undead_shambler", body = "dead_burned", x = 5.8, z = 119 },
		{ kind = "undead_shambler", body = "dead_soldier", x = -5.0, z = 116 },
		{ kind = "undead_spearman", body = "dead_guard", x = 1.8, z = 113 },
		{ kind = "undead_shambler", body = "dead_buried", x = 8.0, z = 111.5 },
	},
	King = {
		From = 21.0, To = 8.15, Speed = 2.6, Seconds = { 14.6, 20.4 }, Gold = Color3.fromRGB(159, 104, 55),
		--[[
			What he does there, all of it { when, what } and measured from the middle of the well (y from the floor):
			19.6 he stands over it, looks down   20.2 the right hand goes out, half closed   21.0 it stops, draws back a little
			21.5 it goes on, and opens: the light comes up to it   22.0 the left one too   22.7 he looks up; it has hold of HIM
		]]
		Hands = {
			Right = {
				weight = { { 19.7, 0 }, { 20.9, 1 } },
				at = { { 20.2, V(0.72, 4.7, 7.0) }, { 21.0, V(0.62, 4.95, 6.7) }, { 21.5, V(0.68, 5.05, 6.92) }, { 22.3, V(0.5, 4.95, 6.3) }, { 23.6, V(0.62, 5.2, 6.25) } },
				fingers = { { 21.0, V(-0.05, -0.35, -1) }, { 21.5, V(-0.05, -0.2, -1) }, { 22.3, V(-0.15, 0.02, -1) }, { 23.6, V(-0.2, 0.3, -1) } },
				palm = { { 21.5, V(-0.35, -1, 0.1) }, { 22.3, V(-0.2, -1, -0.05) }, { 23.6, V(-0.55, -0.85, -0.2) } },
				open = { { 19.7, 0 }, { 20.8, 0.32 }, { 21.5, 0.5 }, { 22.3, -0.6 }, { 23.6, -0.35 } },
			},
			Left = {
				weight = { { 21.4, 0 }, { 22.5, 1 } },
				at = { { 21.4, V(-0.8, 4.4, 7.3) }, { 22.6, V(-0.6, 4.75, 6.55) }, { 23.6, V(-0.7, 5.05, 6.4) } },
				fingers = { { 21.8, V(0.1, -0.2, -1) }, { 22.6, V(0.15, 0.05, -1) }, { 23.6, V(0.2, 0.3, -1) } },
				palm = { { 21.8, V(0.4, -1, 0) }, { 23.6, V(0.6, -0.8, -0.2) } },
				open = { { 21.4, 0.1 }, { 22.0, 0.25 }, { 22.8, -0.5 }, { 23.6, -0.3 } },
			},
		} :: { [string]: { [string]: { { any } } } },
		Bow = { { 19.4, 0 }, { 21.0, 9 }, { 21.5, 7 }, { 22.4, 13 }, { 23.4, 5 } },
		Look = { { 18.4, V(0, 5.5, -2) }, { 19.8, V(0, 3.0, 3) }, { 22.2, V(0, 3.4, 3.4) }, { 23.2, V(-1.6, 6.3, 0.5) } } :: { { any } },
		Shake = { { 21.5, 0 }, { 22.6, 0.05 }, { 23.5, 0.16 } },
		Lit = { { 21.5, 0 }, { 23.3, 1 } },
		-- threads of light: which finger, where on the water it comes from, how much later than the first
		Threads = {
			{ side = "Right", finger = "Middle3", from = V(0.5, 2.3, 4.3), late = 0 },
			{ side = "Right", finger = "Index3", from = V(0.1, 2.3, 3.6), late = 0.15 },
			{ side = "Right", finger = "Ring3", from = V(1.2, 2.3, 3.8), late = 0.3 },
			{ side = "Left", finger = "Middle3", from = V(-0.7, 2.3, 4.1), late = 0.4 },
			{ side = "Left", finger = "Index3", from = V(-0.2, 2.3, 3.2), late = 0.5 },
		},
	},
	Wheat = { Many = 330, Few = 130, From = V(-138, 0, 214), To = V(-18, 0, 326) },
	-- the two sides of the road past the bridge: no blades of grass before the camera there, but ripe wheat
	Roadside = { From = V(9, 0, 148), To = V(20, 0, 186), Many = 80 },
	Crows = 9,
	-- the poles on the towers that carry a flag: their tops
	Flags = { V(-54, 170, 20), V(-74, 155, 20), V(74, 148, 20), V(54, 164, 20), V(-187, 176, 20), V(188, 170, 20) },
	FlagImage = "rbxassetid://78107241005911",
	FlagSize = Vector2.new(17, 8.5),
	ShaftImage = "rbxassetid://139207286004991",
}

return table.freeze(Opening)
