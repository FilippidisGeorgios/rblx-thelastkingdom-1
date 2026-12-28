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
	-- The film's number. Whoever saw an older one sees the new one, once (Server/Domain/Opening).
	Version = 2,

	-- Seconds of black between "everything is loaded" and the first picture (the developer: two).
	AfterLoading = 2,
	-- The scene as a whole. Past `GiveUp` seconds the player goes into the game whatever has happened.
	Seconds = 39.4,
	GiveUp = 60,
	-- A player whose game stopped in the middle of it (a phone that ran out of memory) is not shown it for ever.
	Tries = 3,

	Origin = V(0, 0, -7000),
	-- just under the road: near enough for its lights to be worked out while the pictures above it run (from far away they
	-- came two and a half seconds after the cut)
	Deep = V(0, -84, 150),
	Ground = 2, -- the road's height
	Bridge = { Top = 1.35, From = 80, To = 145 },

	--======================================================================
	-- THE PICTURES
	--======================================================================
	--[[
		at, to     seconds of the scene
		light      a key of Light
		cam        the camera's way (Shared/Film/Lens.path): at which share of the shot, where it stands, what it looks at,
		           its field of view
		ease       a pace of Lens.EASE: "both", "in", "out", "none", "float"
		shake      how much the hand that holds the camera moves
		dip        seconds of black at the start and at the end (a cut is 0)
		hold       seconds of full black before the first of them begins to lift (may be left out)
		who        what is on the stage: wheat, crows, flags, company, dead, king, mist, wave, hand
		dark       the night's own things: lightning, dead wheat
	]]
	Shots = {
		{
			name = "castle", at = 0, to = 5.2, light = "gold", ease = "in", shake = 0.25, dip = { 1.4, 0 },
			who = { "wheat", "crows", "flags" },
			cam = {
				{ share = 0, eye = V(-96, 7.6, 332), aim = V(-44, 28, 60), fov = 50 },
				{ share = 0.45, eye = V(-92, 10.5, 318), aim = V(-28, 40, 40), fov = 52 },
				{ share = 1, eye = V(-84, 24, 296), aim = V(-10, 60, 20), fov = 56 },
			},
		},
		{
			name = "towers", at = 5.2, to = 8.6, light = "gold", ease = "none", shake = 0.3, dip = { 0, 0 },
			who = { "crows", "flags" },
			cam = {
				{ share = 0, eye = V(-122, 164, 168), aim = V(-158, 174, 20), fov = 42 },
				{ share = 1, eye = V(-104, 179, 142), aim = V(-146, 180, 20), fov = 40 },
			},
		},
		{
			name = "company", at = 8.6, to = 12, light = "march", ease = "none", shake = 0.6, dip = { 0, 0 }, -- against the sun, from the side of the road
			who = { "company", "flags", "dust" },
			cam = {
				{ share = 0, eye = V(14.4, 2.6, 152.5), aim = V(0, 6.8, 144), fov = 46 },
				{ share = 1, eye = V(12.4, 2.8, 160), aim = V(0, 6.6, 152), fov = 44 },
			},
		},
		{
			name = "you", at = 12, to = 14.6, light = "you", ease = "none", shake = 0.7, dip = { 0, 0.5 },
			who = { "company", "dust" },
			follow = "hero", -- the camera's places are measured from the player's own body
			focus = { 5, 0.35, 0.1 }, -- in focus round them; how soft what is far and near is
			cam = {
				{ share = 0, eye = V(4.6, 1.5, 6.4), aim = V(-0.4, 1.0, 0), fov = 38 },
				{ share = 1, eye = V(3.7, 1.6, 5.2), aim = V(-0.2, 1.25, 0), fov = 36 },
			},
		},
		{
			name = "well", at = 14.6, to = 20.4, light = "deep", ease = "out", shake = 0.25, dip = { 0.8, 0 },
			hold = 0.95, -- black this long first: "You did not come back" (and the light down there needs the time to come)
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
			-- the same place as the first picture: a pillar of light over the keep, a ring of it that runs over the land, and
			-- whatever it passes dies
			name = "night", at = 23.6, to = 27, light = "night", ease = "none", shake = 0.3, dip = { 0, 0 }, dark = true,
			who = { "wheat", "crows", "wave" },
			cam = {
				{ share = 0, eye = V(-84, 20, 298), aim = V(-10, 66, 20), fov = 58 },
				{ share = 1, eye = V(-88, 14, 304), aim = V(-14, 56, 20), fov = 56 },
			},
		},
		{
			name = "hand", at = 27, to = 28.5, light = "grave", ease = "out", shake = 0.5, dip = { 0, 0 }, dark = true,
			who = { "hand" },
			focus = { 3, 0.35, 0.2 },
			cam = {
				{ share = 0, eye = V(-9.9, 2.9, 174.4), aim = V(-11.6, 2.75, 170), fov = 42 },
				{ share = 1, eye = V(-10.3, 3.1, 173.6), aim = V(-11.6, 2.95, 170), fov = 38 },
			},
		},
		{
			name = "dead", at = 28.5, to = 31, light = "dead", ease = "out", shake = 0.6, dip = { 0, 0.35 }, dark = true,
			who = { "dead", "mist" },
			cam = {
				{ share = 0, eye = V(5.4, 2.7, 164), aim = V(-0.4, 6.6, 144), fov = 46 },
				{ share = 1, eye = V(4.4, 2.9, 167.5), aim = V(-0.4, 6.2, 150), fov = 42 },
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
		-- (black from 31, with the Card on it: and the lobby's lights have the time to come)
		at = 32.8, to = 39.4, dip = { 1.7, 0.9 },
		way = { V(-14, 46, 134), V(-36, 34, 108), V(-30, 11, 82) }, -- (no farther: the engine leaves out lamps that are far from the eye)
		behind = V(0.5, 2.6, 9), aim = { V(4, 18, -60), V(1.2, 1.2, -24) }, fov = { 62, 56 }, face = V(0, 0, -1),
	},

	--======================================================================
	-- THE LIGHT
	--======================================================================
	Light = {
		-- the last hour of the day, the sun going down behind the castle (Sky: a key of Skies; Sun: how large it is)
		gold = {
			Sky = "dusk", Sun = 13,
			Lighting = {
				ClockTime = 17.52, GeographicLatitude = -42, Brightness = 3.6, ExposureCompensation = 0.3,
				Ambient = Color3.fromRGB(84, 74, 88), OutdoorAmbient = Color3.fromRGB(142, 122, 136),
				ColorShift_Top = Color3.fromRGB(255, 168, 104), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.55, EnvironmentSpecularScale = 0.5, ShadowSoftness = 0.25,
			},
			Air = { Density = 0.26, Offset = 0.1, Color = Color3.fromRGB(214, 178, 166), Decay = Color3.fromRGB(120, 92, 112), Glare = 0.5, Haze = 1.5 },
			Tone = { Brightness = 0, Contrast = 0.16, Saturation = -0.1, TintColor = Color3.fromRGB(255, 244, 232) },
			Bloom = { Intensity = 0.5, Size = 44, Threshold = 1.3 },
			Rays = { Intensity = 0.14, Spread = 0.8 },
			Windows = "lit",
		},
		deep = {
			Sky = "night", Sun = 0, -- (not seen from down there: it is made ready for the night)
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
		-- (a sky of our own goes black when the clock says night: this night has the clock of a morning)
		night = {
			Sky = "night", Sun = 0,
			Lighting = {
				ClockTime = 9.4, GeographicLatitude = 58, Brightness = 0.7, ExposureCompensation = 0.4,
				Ambient = Color3.fromRGB(34, 42, 60), OutdoorAmbient = Color3.fromRGB(62, 78, 112),
				ColorShift_Top = Color3.fromRGB(0, 20, 70), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.25, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.4,
			},
			Air = { Density = 0.3, Offset = 0.05, Color = Color3.fromRGB(44, 62, 98), Decay = Color3.fromRGB(26, 38, 64), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0, Contrast = 0.16, Saturation = -0.4, TintColor = Color3.fromRGB(216, 230, 255) },
			Bloom = { Intensity = 0.8, Size = 40, Threshold = 1.1 },
			Rays = { Intensity = 0, Spread = 0 },
			Windows = "lit",
		},
	},
	-- The skies (side, up): painted ones, the same as in the album's scenes.
	Skies = {
		night = { side = "rbxassetid://129299637553560", up = "rbxassetid://132705839773868" },
		dusk = { side = "rbxassetid://131356525618271", up = "rbxassetid://140092234508074" },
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
			{ at = 31.7, seconds = 6.2, shown = 33.4, id = "rbxassetid://122849959380929", text = "Forty years have passed. Tonight, at last, you come home." },
		},
	},
	-- What lies over every picture: dark (0 dark .. 1 nothing), rough (the grain, the same way), the glow behind the name.
	Look = { veil = "rbxassetid://115318178844462", dark = 0.45, grain = "rbxassetid://85630413328038", rough = 0.955, glow = "rbxassetid://91771323998821" },
	-- The words on the black before the last picture (the line under it is written from `shown` on, after them).
	Card = { at = 31.3, to = 33.2, text = "Forty years later" },
	Title = { at = 35.6, to = 38.7, text = "THE LAST KINGDOM", sub = "The road back begins here" },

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
		{ at = 23.3, id = "rbxassetid://9119388384", from = 0.2, volume = 1.6, speed = 0.55, cut = 9 },
		{ at = 23.7, id = "rbxassetid://9116282875", from = 1.3, volume = 0.9, speed = 1, cut = 9 }, -- the sky cracks with the white
		{ at = 24.1, id = "rbxassetid://9113169432", from = 0, volume = 1.3, speed = 0.85, cut = 9 },
		{ at = 25.65, id = "rbxassetid://9119388384", from = 0.2, volume = 1.2, speed = 0.8, cut = 4 }, -- the wave goes over us
		{ at = 26.45, id = "rbxassetid://9116282875", from = 1.3, volume = 0.6, speed = 0.9, cut = 9 },
		{ at = 27.3, id = "rbxassetid://9119388384", from = 0.2, volume = 1.6, speed = 1.15, cut = 2 }, -- a hand, out of the earth
		{ at = 28.6, id = "rbxassetid://9116282875", from = 1.3, volume = 0.7, speed = 0.95, cut = 9 }, -- and shows who comes over the bridge
		{ at = 28.9, id = "rbxassetid://9113169432", from = 0, volume = 1.1, speed = 0.8, cut = 9 },
		{ at = 35.6, id = "rbxassetid://98776183972329", from = 0, volume = 0.75, speed = 0.9, cut = 9 }, -- our own bell, with the name
	},
	White = { 23.15, 23.6, 24.1 }, -- the light out of the well fills the picture: it begins, is whole, is gone
	Flashes = { 23.75, 24.05, 26.45, 26.6, 27.36, 28.6, 28.8, 30.1 }, -- lightning (a flash of the whole sky)
	-- How the picture is knocked: { second, degrees, how long it dies away }
	Jolts = { { 23.6, 1.6, 0.5 }, { 25.85, 2.6, 0.5 }, { 27.36, 2.2, 0.3 }, { 28.6, 0.8, 0.3 } },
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
	--[[
		The wave of light out of the well: where it starts, when, how fast it runs (studs a second); the pillar over the keep
		(how wide, how strong), which dies at `Till`; the windows go out behind it, from the top of the towers down.
	]]
	Wave = {
		From = V(0, 5, -40), At = 23.8, Speed = 165, Tall = 34,
		Pillar = { { wide = 16, power = 1 }, { wide = 60, power = 0.62 }, { wide = 190, power = 0.26 } }, Up = 1500, Till = 26.7,
		Windows = { 25.3, 26.5 },
		Dead = Color3.fromRGB(104, 100, 98), -- wheat that it has passed
		Crows = { 150, 70 }, -- how far out, and up, it drives them
	},
	--[[
		Who comes out of the earth: whose body, where, which hand, when it breaks through, how the hands stand. `up`: how far the
		body has risen by then.
	]]
	Risers = {
		{ body = "dead_soldier", at = V(-11.6, 0, 170), side = "Right", when = 27.36, turn = 200 },
		{ body = "dead_burned", at = V(-14.8, 0, 165.6), side = "Left", when = 27.75, turn = 170 },
		{ body = "dead_starved", at = V(-9.0, 0, 164.4), side = "Right", when = 27.95, turn = 190 },
	},
	Wheat = { Many = 330, Few = 130, From = V(-138, 0, 214), To = V(-18, 0, 326) },
	-- the two sides of the road past the bridge: no blades of grass before the camera there, but ripe wheat
	Roadside = { From = V(9, 0, 148), To = V(20, 0, 186), Many = 80, Clear = { V(9, 0, 130), V(20, 0, 172) } }, -- Clear: where the camera walks beside the march
	Crows = 9,
	-- the poles on the towers that carry a flag: their tops
	Flags = { V(-54, 170, 20), V(-74, 155, 20), V(74, 148, 20), V(54, 164, 20), V(-187, 176, 20), V(188, 170, 20) },
	FlagImage = "rbxassetid://78107241005911",
	FlagSize = Vector2.new(17, 8.5),
	ShaftImage = "rbxassetid://139207286004991",
	ClothImage = "rbxassetid://129110272962154", -- a curtain of light, bright at its foot
}

-- A light that is another one with a few things changed.
local function like(name: string, changes: { [string]: any })
	local out: any = {}
	for part, values in (Opening.Light :: any)[name] do
		out[part] = if typeof(values) == "table" then table.clone(values) else values
	end
	for part, values in changes do
		if typeof(values) == "table" then
			for k, v in values do
				out[part][k] = v
			end
		else
			out[part] = values
		end
	end
	return out
end
do
	local L: any = Opening.Light
	-- the march, against the sun; and the player among them, with the sun in their face
	L.march = like("gold", { Lighting = { ClockTime = 17.58, GeographicLatitude = 22, ExposureCompensation = 0.38 } })
	L.you = like("gold", { Lighting = { ClockTime = 17.3, GeographicLatitude = 63, Brightness = 4 } })
	-- a hand in the dead wheat, close; and the dead on the bridge, with a cold light behind them
	L.grave = like("night", { Lighting = { ExposureCompensation = 0.6, Brightness = 1.2 }, Air = { Density = 0.34 } })
	L.dead = like("night", { Lighting = { ExposureCompensation = 0.45, Brightness = 0.5 }, Air = { Density = 0.4 }, Windows = "day" })
end

return table.freeze(Opening)
