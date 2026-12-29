--!strict
--[[
	Config: Hub
	Data for the Kingdom Hub place: where the lobby's functional instances live and
	how the departure train behaves. Everything a designer might retune (timings,
	party rules, marker look, branding) is DATA here — the TrainService holds only
	logic.

	The station is `workspace.Lobby.TrainStation`: one "Main Train" (the engine),
	four models all named "Wagon", and "Train Tracks". EACH WAGON RUNS ITS OWN
	PARTY — four wagons means four independent departures, not one train.

	Read via: Config.get("Hub")
]]

local Hub = {
	Train = {
		-- Where the station lives: workspace.<LobbyFolder>.<StationFolder>
		LobbyFolder = "Lobby",
		StationFolder = "TrainStation",

		-- All four wagons share ONE name, so they are collected by name and then
		-- ordered along the rails.
		WagonName = "Wagon",

		-- Boarding zones. Place a part per wagon by hand at
		-- `Lobby.<ZoneFolder>.<ZonePrefix><n>` (n = 1..4, front of the rake first)
		-- and the service will use it verbatim — move it, resize it, rotate it, and
		-- both the trigger and its glow follow. Without one, a zone is derived from
		-- the wagon's own bounds as a fallback.
		ZoneFolder = "Interactables",
		ZonePrefix = "BoardingZone",
		AutoZonePadding = Vector3.new(0, 8, 0),

		-- The engine itself (the developer's model under the station). It stands with its fire in: a thin smoke from the
		-- stack, and when a wagon leaves, its whistle and a great breath of smoke, for everyone in the camp.
		Engine = {
			Name = "Main Train",
			Horn = "Horn",
			Smoke = "Smoke",
			RestRate = 10,
			PuffRate = 60,
			PuffSeconds = 4,
		},

		PollSeconds = 0.4,

		-- Timings.
		PromptWindowSeconds = 20, -- how long the "create a party" offer stands
		DepartureSeconds = 30, -- countdown once a party has been called
		FullDepartureSeconds = 5, -- RESTARTS at this the moment the wagon fills

		-- A teleport can fail for reasons no player caused. Try again quietly
		-- before giving up and telling them.
		DepartureAttempts = 2,
		RetrySeconds = 8,

		-- The moment of departure (2026-12-28): at zero steam closes round the wagon and the party's screens go dark, and
		-- after SteamSeconds their bodies are not in it any more. They wait, unseen, under the camp (WaitAt) until the
		-- teleport takes them.
		SteamSeconds = 0.55,
		LostSeconds = 45, -- still here this long after: brought back to the camp, and told
		WaitAt = Vector3.new(0, -160, -85),

		-- Where a boarded player is placed: dropped in just above the wagon floor.
		-- The floor is the part of this name inside the wagon (tools/BuildLobbyTrain); without
		-- one, the top of the wagon's box is taken.
		FloorName = "Floor",
		SeatDropHeight = 3.2,
	},

	-- Nobody is ever left standing on the rails. Stepping off a party, or letting
	-- the boarding offer time out, walks the player back to the camp spawn.
	Spawn = {
		Folder = "Spawn",
		PartName = "SpawnPoint",
		DropHeight = 4,
	},

	-- Once you are in a wagon you are committed: invisible walls hold the party in
	-- so the only way out is the Leave button. They are on their own collision
	-- group, so they exist ONLY for players already aboard — anyone else walks
	-- straight through to join.
	Barrier = {
		Enabled = true,
		Height = 24,
		Thickness = 1,
		Roof = true, -- stops players stacking to climb out
	},

	-- The glowing footprint that tells a player where to stand. Drawn on the
	-- ground beneath each boarding zone, so it always matches the real trigger.
	Marker = {
		Enabled = true,
		Color = Color3.fromRGB(188, 136, 58), -- antique gold, matching the UI
		Thickness = 0.24,
		Height = 0.06,
		Faint = 0.72, -- how see-through it is at its lowest, and at its highest
		Bright = 0.3,
		LightBrightness = 0.8,
		LightRange = 16,
		PulseSeconds = 2.2,
	},

	-- EVERY lamp in the camp is driven from here. The lanterns are hand-placed in
	-- Studio, but their light is not tuned there one by one — change a number
	-- below and every lantern in the lobby changes with it on the next run.
	--
	-- Why the defaults are low: a lantern's stock Brightness/Range floods the
	-- scene at low graphics quality, where Roblox falls back to cheaper lighting
	-- and the falloff is much harsher. Tuning at maximum quality is a trap — it
	-- looks right there and blows out for most players.
	Lights = {
		Enabled = true,

		-- Never retune lights the game itself created — the boarding markers and
		-- the interaction rings own their look, and having this service overwrite
		-- them would quietly undo it.
		IgnoreFolders = { "TrainRuntime", "InteractionRuntime" },

		-- A light is matched by the names of the models it sits inside. FIRST
		-- MATCH WINS, so keep specific names above generic ones.
		-- 2026-12-26, the developer: "let the area they reach be a little larger, not brighter, so that the light is not spoiled":
		-- every range went up by about a quarter and every strength came down by about a tenth (a wider light is also a little
		-- stronger under the lamp; this takes that back).
		Groups = {
			{
				Name = "FireBowls", -- the bronze bowls on tripods (tools/LightLobby): a place's own fire, wide and low
				Match = { "Fire Bowl" },
				Brightness = 3, -- the developer's own number (2026-12-26): "make it 3 in all of them"
				Range = 30,
				Color = Color3.fromRGB(255, 160, 80),
				Shadows = false,
			},
			{
				Name = "Chapel", -- candles and a brazier between stone walls (first: its own torches are not the lane's)
				Match = { "Chapel" },
				Brightness = 0.82,
				Range = 23,
				Color = Color3.fromRGB(255, 190, 120),
				Shadows = false,
			},
			{
				-- TEST (2026-07-31): wide, soft throw down the lanes. Sits ABOVE
				-- the generic "Lantern" group so the posts are claimed first.
				Name = "LanternPosts",
				Match = { "Lantern Post" },
				Brightness = 0.72,
				Range = 49,
				Color = Color3.fromRGB(255, 186, 112),
				Shadows = false,
			},
			{
				Name = "Lanterns", -- any other lantern: the camp's baseline light
				Match = { "Lantern" },
				Brightness = 0.82,
				Range = 20,
				Color = Color3.fromRGB(255, 186, 112),
				Shadows = false,
			},
			{
				Name = "Torches", -- shorter throw, hotter colour
				Match = { "Torch" },
				Brightness = 0.9,
				Range = 17,
				Color = Color3.fromRGB(255, 166, 82),
				Shadows = false,
			},
			{
				Name = "Campfires", -- the one thing allowed to dominate its corner
				Match = { "Campfire", "Fire Pit", "Bonfire" },
				Brightness = 1.35,
				Range = 30,
				Color = Color3.fromRGB(255, 148, 62),
				Shadows = false,
			},
			{
				Name = "Forge", -- ember light: bright but tight, so it reads as heat
				Match = { "Smelter", "Forgable", "Anvil", "Forge" },
				Brightness = 1.1,
				Range = 14,
				Color = Color3.fromRGB(255, 120, 40),
				Shadows = false,
			},
			{
				Name = "Indoors", -- the rooms of the two houses (Dressing.Houses): a room is walked in, not only seen from the lane
				Match = { "Houses" },
				Brightness = 0.95,
				Range = 22,
				Color = Color3.fromRGB(255, 200, 138),
				Shadows = false,
			},
			{
				Name = "Windows", -- warm interiors seen from the lane
				Match = { "House" },
				Brightness = 0.72,
				Range = 18,
				Color = Color3.fromRGB(255, 206, 150),
				Shadows = false,
			},
		},

		-- Everything the groups did not claim — including the 14 lights sitting in
		-- models still called "Model". Rename those in Studio and they can join a
		-- group instead of falling back here.
		Default = {
			Brightness = 0.65,
			Range = 15,
			Color = Color3.fromRGB(255, 196, 130),
			Shadows = false,
		},

		SpotAngle = 90, -- SpotLights only
	},

	-- The way to the train for whoever has never ridden (2026-12-28): small black arrows drawn on the earth with a burnt
	-- stick, from the middle of the camp to the foot of the ramp, drawn anew again and again (Client/Controllers/GuideController).
	Guide = {
		Enabled = true,
		Image = "rbxassetid://98062392922977", -- assets/VFX/marks/arrow.png
		From = Vector3.new(-2.4, 2, 36.5),
		To = Vector3.new(-25.2, 2, -53.5), -- the middle of the ramp: no wagon is pointed at
		Spacing = 5.6,
		Size = 2.9,
		Sway = 0.35, -- how far a hand strays from the line
		Strength = 0.92,
		FirstWait = 1.2, -- seconds after the player stands in the camp
		Speed = 30, -- studs a second the drawing hand walks ahead
		Every = 4.2, -- seconds from one drawing of the trail to the next
		Rise = 0.22,
		Hold = 1.5,
		Fall = 1.3,
	},

	-- The loading screen shown while a player is moved between places. It cannot
	-- animate (Roblox freezes it), so the words carry it.
	Teleport = {
		There = { Line = "Forty winters later, you go back.", Footer = "The road to the Forgotten Lands" }, -- the train leaves
		Back = { Line = "The road back is long.", Footer = "The road home" }, -- and from the castle to the lobby again
	},

	-- The experience is published under the group, not a personal account.
	--
	-- Group membership is the ONLY social action a game can actually verify
	-- (`player:IsInGroup`), and the only one Roblox permits rewarding. Likes and
	-- favourites are neither checkable nor allowed to be paid for — they may be
	-- asked for politely and nothing more.
	Social = {
		GroupId = 32361153,
		GroupName = "Ancient Guardian Souls",
	},

	-- Shown on the departure panel. LogoAssetId stays empty until the real logo is
	-- uploaded; the panel falls back to an engraved wordmark.
	Brand = {
		Title = "THE LAST KINGDOM",
		Developer = "by Cookies11f",
		LogoAssetId = "",
	},

	-- What a departing party is sent to play. Later this comes from the player's
	-- chapter selection at the Quartermaster instead of a fixed entry.
	Run = {
		ChapterId = "chapter_one",
		MissionId = "chapter_one_return",
	},
}

return table.freeze(Hub)
