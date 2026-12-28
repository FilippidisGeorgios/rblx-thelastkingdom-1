--!nonstrict
--[[
	Config: AlbumFilm
	The twelve pictures of the album as scenes that are acted (configs/Album says what they are and what is written under
	them). DATA: which place, which light, who stands where and moves how, where the eye is. Played by Shared/Album/Scene.

	Studs, from the middle of the set. -Z is the way a person looks at their own zero. A scene is photographed at its first
	moment (`node tools/ui/album.js print <capture> <name>`): change a scene's beginning, and its picture has to be taken again.

	Read via: Config.get("AlbumFilm")
]]

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

local function at(x: number, y: number, z: number, turn: number?): CFrame
	return C(x, y, z) * A(0, rad(turn or 0), 0)
end

--==========================================================================
-- POSES (degrees)
--   Waist, Neck       + leans back and looks up, - bows;  about: + turns to their left
--   Shoulder, Hip     + forward;  Elbow + bends;  Knee - bends
--==========================================================================
type Pose = { [string]: any }
local STAND: Pose = { RightHip = { 1, 0, 1 }, LeftHip = { -2, 0, -2 }, RightElbow = { 14, 0, 0 }, LeftElbow = { 16, 0, 0 } }
local SIT: Pose = { RightHip = { 86, 0, 0 }, LeftHip = { 84, 0, 0 }, RightKnee = { -84, 0, 0 }, LeftKnee = { -80, 0, 0 }, RightShoulder = { 30, 0, 0 }, LeftShoulder = { 30, 0, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 } }
-- the right knee on the ground, the left foot before them
local KNEEL: Pose = { RightHip = { 0, 0, 0 }, RightKnee = { -96, 0, 0 }, RightAnkle = { -58, 0, 0 }, LeftHip = { 92, 0, 0 }, LeftKnee = { -90, 0, 0 }, RightElbow = { 30, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -6, 0, 0 } }
-- small, the knees drawn up, the arms round them
local HUDDLE: Pose = { RightHip = { 122, 0, 0 }, LeftHip = { 118, 0, 0 }, RightKnee = { -122, 0, 0 }, LeftKnee = { -118, 0, 0 }, RightShoulder = { 56, 26, 0 }, LeftShoulder = { 56, -26, 0 }, RightElbow = { 44, 0, 0 }, LeftElbow = { 44, 0, 0 }, Waist = { -14, 0, 0 } }
-- a pose with some of its joints said anew
local function but(pose: Pose, joints: Pose): Pose
	local out = table.clone(pose)
	for k, v in joints do
		out[k] = v
	end
	return out
end

-- one place of the lens on its way through a shot: at this share of it, eye, what it looks at, how wide (docs/systems/Films.md)
local function K(share: number, eye: Vector3, aim: Vector3, fov: number, roll: number?): any
	return { share = share, eye = eye, aim = aim, fov = fov, roll = roll }
end
-- a toy that gallops: from here to there, up and down, looking the way it goes
local function gallop(from: Vector3, to: Vector3, seconds: number, step: number): { any }
	local keys, n = {}, math.floor(seconds / step)
	local way = CFrame.lookAt(Vector3.zero, Vector3.new(to.X - from.X, 0, to.Z - from.Z))
	for i = 0, n do
		table.insert(keys, { i * step, CFrame.new(from:Lerp(to, i / n) + V(0, if i % 2 == 1 then 0.34 else 0, 0)) * way * A(rad(if i % 2 == 1 then 13 else -13), 0, 0) })
	end
	return keys
end
-- a dark trunk goes by, close before the lens: one shot ends behind it, and the next one begins there. `eye` is where the
-- lens begins, `by` how far it goes with whoever walks (toward -Z, seen from the left), `open`/`close` whether it opens and closes.
-- (`stay`: how long it stands before the lens when it has just been cut to: the new light needs a moment to settle)
local function trunk(eye: Vector3, by: number, seconds: number, open: boolean, close: boolean, stay: number?): { any }
	local keys, TURN, STEP = {}, A(0, 0, rad(90)), 0.05
	for i = 0, math.ceil(seconds / STEP) do
		local s = math.min(seconds, i * STEP)
		local side = 9
		local still = stay or 0
		if open and s < still + 0.5 then
			side = 3.8 * (math.max(0, s - still) / 0.5)
		elseif close and s > seconds - 0.5 then
			side = -3.8 * ((seconds - s) / 0.5)
		end
		table.insert(keys, { s, CFrame.new(eye.X + 1.55, eye.Y, eye.Z - by * (s / seconds) + side) * TURN })
	end
	return keys
end
-- a sword: from its grip the blade goes `along`, and its flat side looks `flat`
local function lay(grip: Vector3, along: Vector3, flat: Vector3): CFrame
	local x = along.Unit
	local y = flat:Cross(x).Unit
	return CFrame.fromMatrix(grip, x, y, x:Cross(y))
end
-- a loaf or a plate on an open palm (the palm looks along its own Z)
local ONPALM = A(rad(90), 0, 0)

local CANDLE = Color3.fromRGB(255, 196, 134)
local FIRE = Color3.fromRGB(255, 176, 108)
local MOON = Color3.fromRGB(130, 164, 232)

local WIND = "rbxassetid://9125742262" -- a far wind, PSE
local FIRESOUND = "rbxassetid://86364224123797" -- our own (tools/sounds/blaze.js)
local BELL = "rbxassetid://98776183972329" -- our own (tools/sounds/bell.js)
local WHEELS = "rbxassetid://9112778661" -- an old wagon, PSE
local DRONE = "rbxassetid://9114353261" -- a deep, uneasy rumble, PSE
local KNOCK = "rbxassetid://9120950231" -- wood on wood, PSE
local STEP, STEP2 = "rbxassetid://9114523345", "rbxassetid://9114523358" -- a foot, one of each, PSE
local BLADE = "rbxassetid://9119747260" -- a sword that is moved, PSE

local AlbumFilm = {
	-- what each kind of body needs under every pose, to stand with its arms down
	Rest = {
		plain = {},
		king = {},
		spread = { RightShoulder = { -6, 0, -44 }, LeftShoulder = { -6, 0, 44 }, RightElbow = { -20, 0, 0 }, LeftElbow = { -20, 0, 0 } },
	},
	Flake = "rbxassetid://114024852373010",
	--[[
		THE MUSIC. The song of the album is ours (tools/sounds/lullaby.js): the lute at home, and a woman's voice that hums it twice:
		over the child's bed, and forty years later in the last picture. Between them three pieces of APM's (Creator Store, free),
		chosen by what is written about them and by what tools/SoundMeter and a spectrum measured, not by ear:
		`strings` a solemn lament for strings, no beat in it; `horn` a sorrowful cor anglais, one long even line; `loss` a small
		string orchestra that from its 52nd second rises for forty seconds and dies away: as long as it is to the last picture.
	]]
	Music = {
		tracks = {
			lute = { id = "rbxassetid://82326405271273", volume = 0.7, from = 0 },
			hum = { id = "rbxassetid://138785903528862", volume = 0.28, from = 0 },
			strings = { id = "rbxassetid://9044559513", volume = 0.95, from = 20 }, -- "In Commemoration of a Fallen Lover"
			horn = { id = "rbxassetid://1842184491", volume = 0.2, from = 0 }, -- "Kaddish"
			loss = { id = "rbxassetid://9043586061", volume = 0.5, from = 52 }, -- "Lost"
		} :: { [string]: { id: string, volume: number, from: number } },
		of = {
			supper = "lute", horse = "lute", song = "hum",
			king = "strings", well = "strings", bells = "strings",
			goodbye = "horn", wagon = "horn", fire = "horn",
			sword = "loss", winters = "loss", light = "hum",
		} :: { [string]: string },
		-- how loud within a picture: { second, share }. She falls silent when he sleeps.
		level = {
			song = { { 0, 1 }, { 11.4, 1 }, { 13.6, 0 } },
			well = { { 0, 0.7 }, { 9, 0.7 }, { 14, 1 } },
			bells = { { 0, 0.8 } },
			fire = { { 0, 1 }, { 9.4, 1 }, { 12, 1.5 } },
			light = { { 0, 0.9 }, { 9.6, 1 }, { 15, 1.35 } },
		} :: { [string]: { { number } } },
	},
	Last = "A candle in the window, for forty years.", -- under the last words of the whole story
	-- what lies over the picture: the dark round the edges, the grain, the dust and hairs of an old film, a soft light, the
	-- candle of the titles (tools/fx/film.js); `shape` is how wide the picture is for its height, between its black bars
	Look = {
		veil = "rbxassetid://115318178844462", grain = "rbxassetid://85630413328038", dust = "rbxassetid://105523737997864",
		glow = "rbxassetid://91771323998821", flame = "rbxassetid://95524140207224", shape = 2.2,
	},
	-- which piece of the lens's own picture became the print (tools/ui/album.js print): where its middle was, as a share of the
	-- capture's width (1593 x 521), and how much nearer. So the print can lie down on the very place it was taken from.
	Cut = {
		supper = { 0.54 }, horse = { 0.483 }, song = { 0.534, 1.12 }, king = { 0.452 }, well = { 0.465 }, bells = { 0.496 },
		goodbye = { 0.534 }, wagon = { 0.54 }, fire = { 0.477 }, sword = { 0.534 }, winters = { 0.521 }, light = { 0.54 },
	} :: { [string]: { number } },
	CutFrom = 1593 / 521,
	--[[
		What each picture is heard as, in its own seconds. Without `at` or `every` it goes on and on (from, to; `keys`:
		{ second, share }); `at`: once; `every`: again and again, from, to (steps, hooves), never twice quite the same.
	]]
	Heard = {
		supper = { { id = FIRESOUND, volume = 0.1, speed = 1.2, to = 12 }, { id = WIND, volume = 0.4, speed = 0.9, from = 11.8 } },
		horse = { { id = FIRESOUND, volume = 0.1, speed = 1.2 }, { id = KNOCK, volume = 0.14, speed = 1.8, every = 0.52, from = 9.3, to = 13.6 } },
		song = { { id = WIND, volume = 0.16, speed = 0.7 } },
		king = { { id = WIND, volume = 0.1, speed = 0.6 }, { id = BELL, at = 11.95, volume = 0.05, speed = 2.9 } }, -- (the crown comes down)
		well = { { id = DRONE, volume = 0.6, speed = 0.92, keys = { { 0, 0.6 }, { 9.2, 0.7 }, { 14, 1.3 } } }, { id = WIND, volume = 0.3, speed = 0.45 }, { id = STEP, volume = 0.3, speed = 0.72, every = 0.87, from = 0.4, to = 9 } },
		bells = {
			{ id = BELL, at = 0.4, volume = 0.4, speed = 1.1 }, { id = BELL, at = 3.2, volume = 0.45, speed = 1.1 }, { id = BELL, at = 6, volume = 0.45, speed = 1.1 },
			{ id = BELL, at = 8.9, volume = 0.6, speed = 1.1 }, { id = BELL, at = 11.7, volume = 0.62, speed = 1.1 }, { id = WIND, volume = 0.4, speed = 0.9, from = 8.8 },
		},
		goodbye = { { id = WIND, volume = 0.4 }, { id = STEP, volume = 0.16, speed = 0.7, every = 0.59, from = 0.2, to = 15 }, { id = STEP2, volume = 0.13, speed = 0.66, every = 0.59, from = 0.42, to = 15 } },
		wagon = { { id = WIND, volume = 0.45 }, { id = WHEELS, volume = 0.3, speed = 0.8 } },
		fire = { { id = WIND, volume = 0.35, keys = { { 0, 1 }, { 9.4, 1 }, { 11, 0.6 } } }, { id = FIRESOUND, volume = 0.18, speed = 1.1, keys = { { 0, 1 }, { 9.4, 1 }, { 10, 0.6 } } } },
		sword = { { id = WIND, volume = 0.4 }, { id = BLADE, at = 5.1, volume = 0.05, speed = 0.8, cut = 1.1 }, { id = STEP, volume = 0.2, speed = 0.86, every = 0.555, from = 10.2, to = 15.8 } },
		winters = {
			{ id = WIND, volume = 0.6, speed = 1.1, keys = { { 0, 1 }, { 7.1, 1 }, { 7.7, 0.25 }, { 10.1, 0.25 }, { 10.7, 0.6 }, { 13.1, 0.6 }, { 13.7, 0.9 } } },
			{ id = STEP, volume = 0.14, speed = 0.8, every = 0.74, from = 0.3, to = 4 }, { id = STEP, volume = 0.24, speed = 0.92, every = 0.526, from = 4.1, to = 7.3 },
			{ id = STEP2, volume = 0.24, speed = 0.84, every = 0.571, from = 7.5, to = 10.3 }, { id = STEP, volume = 0.26, speed = 0.74, every = 0.625, from = 10.5, to = 13.3 },
		},
		light = { { id = WIND, volume = 0.3, speed = 0.8, keys = { { 0, 1 }, { 4.8, 1 }, { 5.4, 0.4 } } }, { id = FIRESOUND, volume = 0.07, speed = 1.3, from = 5 } },
	} :: { [string]: { { id: string, volume: number, speed: number?, at: number?, every: number?, from: number?, to: number?, cut: number?, keys: { { number } }? } } },
	-- (tools/fx/skies.js: one side serves all four. A sky of our own goes black when the engine's clock says night: so the
	-- lights under `night` have a morning's clock and a sun as weak as a moon. "clear" is the engine's own.)
	Skies = {
		overcast = { side = "rbxassetid://101447904058823", up = "rbxassetid://80951134151379" },
		night = { side = "rbxassetid://129299637553560", up = "rbxassetid://132705839773868" },
		dusk = { side = "rbxassetid://131356525618271", up = "rbxassetid://140092234508074" },
	},

	Sets = {
		Home = { at = V(6000, 300, 6000) },
		Winter = { at = V(7000, 300, 6000), uneven = true },
		Chapel = { at = V(6000, 300, 7000) },
		Deep = { at = V(7000, 300, 7000) },
	},

	Light = {
		room = {
			Lighting = {
				ClockTime = 0, GeographicLatitude = 45, Brightness = 0, ExposureCompensation = 0.3,
				Ambient = Color3.fromRGB(46, 38, 34), OutdoorAmbient = Color3.fromRGB(26, 32, 48),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.3, GlobalShadows = true,
			},
			Air = { Density = 0, Offset = 0, Color = Color3.fromRGB(60, 70, 84), Decay = Color3.new(), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0.02, Contrast = 0.1, Saturation = -0.05, TintColor = Color3.fromRGB(255, 240, 222) },
			Bloom = { Intensity = 0.5, Size = 30, Threshold = 1.3 },
		},
		nightroom = {
			Lighting = {
				ClockTime = 0, GeographicLatitude = 45, Brightness = 0, ExposureCompensation = 0.35,
				Ambient = Color3.fromRGB(32, 34, 44), OutdoorAmbient = Color3.fromRGB(40, 52, 80),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.3, GlobalShadows = true,
			},
			Air = { Density = 0, Offset = 0, Color = Color3.fromRGB(60, 70, 84), Decay = Color3.new(), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0.02, Contrast = 0.12, Saturation = -0.1, TintColor = Color3.fromRGB(240, 240, 255) },
			Bloom = { Intensity = 0.5, Size = 30, Threshold = 1.3 },
		},
		-- before the house, at night: what the windows let out, and stars
		yard = {
			Sky = "night",
			Lighting = {
				ClockTime = 9.4, GeographicLatitude = 58, Brightness = 0.22, ExposureCompensation = 0.3,
				Ambient = Color3.fromRGB(26, 27, 32), OutdoorAmbient = Color3.fromRGB(34, 38, 50),
				ColorShift_Top = Color3.fromRGB(0, 14, 50), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.1, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.3, GlobalShadows = true,
			},
			Air = { Density = 0.2, Offset = 0, Color = Color3.fromRGB(44, 54, 80), Decay = Color3.fromRGB(24, 30, 46), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0.02, Contrast = 0.08, Saturation = -0.12, TintColor = Color3.fromRGB(244, 242, 255) },
			Bloom = { Intensity = 0.55, Size = 30, Threshold = 1.2 },
		},
		chapel = {
			Lighting = {
				ClockTime = 10, GeographicLatitude = 45, Brightness = 2, ExposureCompensation = 0.25,
				Ambient = Color3.fromRGB(56, 54, 58), OutdoorAmbient = Color3.fromRGB(80, 84, 96),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.1, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.4, GlobalShadows = true,
			},
			Air = { Density = 0, Offset = 0, Color = Color3.fromRGB(160, 170, 184), Decay = Color3.new(), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0, Contrast = 0.12, Saturation = -0.05, TintColor = Color3.fromRGB(255, 246, 234) },
			Bloom = { Intensity = 0.6, Size = 34, Threshold = 1.3 },
		},
		deep = {
			Lighting = {
				ClockTime = 0, GeographicLatitude = 45, Brightness = 0, ExposureCompensation = 0.35,
				Ambient = Color3.fromRGB(18, 21, 28), OutdoorAmbient = Color3.fromRGB(18, 21, 28),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.1, ShadowSoftness = 0.3, GlobalShadows = true,
			},
			Air = { Density = 0, Offset = 0, Color = Color3.fromRGB(60, 70, 84), Decay = Color3.new(), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0, Contrast = 0.12, Saturation = -0.1, TintColor = Color3.fromRGB(234, 242, 255) },
			Bloom = { Intensity = 0.7, Size = 36, Threshold = 1.1 },
		},
		snowdusk = {
			Sky = "dusk",
			Lighting = {
				ClockTime = 17.3, GeographicLatitude = 58, Brightness = 1.6, ExposureCompensation = -0.1,
				Ambient = Color3.fromRGB(64, 64, 84), OutdoorAmbient = Color3.fromRGB(94, 96, 126),
				ColorShift_Top = Color3.fromRGB(40, 20, 0), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.5, GlobalShadows = true,
			},
			Air = { Density = 0.34, Offset = 0.05, Color = Color3.fromRGB(204, 160, 144), Decay = Color3.fromRGB(120, 104, 132), Glare = 0, Haze = 0.7 },
			Tone = { Brightness = 0, Contrast = 0.1, Saturation = -0.14, TintColor = Color3.fromRGB(255, 244, 238) },
			Bloom = { Intensity = 0.4, Size = 24, Threshold = 1.6 },
		},
		snowday = {
			Sky = "overcast",
			Lighting = {
				ClockTime = 9.2, GeographicLatitude = 58, Brightness = 1.6, ExposureCompensation = -0.1,
				Ambient = Color3.fromRGB(92, 98, 110), OutdoorAmbient = Color3.fromRGB(122, 130, 146),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.7, GlobalShadows = true,
			},
			Air = { Density = 0.46, Offset = 0.05, Color = Color3.fromRGB(196, 204, 216), Decay = Color3.fromRGB(150, 160, 178), Glare = 0, Haze = 2.6 },
			Tone = { Brightness = 0, Contrast = 0.1, Saturation = -0.2, TintColor = Color3.fromRGB(240, 246, 255) },
			Bloom = { Intensity = 0.3, Size = 24, Threshold = 2 },
		},
		-- the years between
		spring = {
			Sky = "clear",
			Lighting = {
				ClockTime = 15, GeographicLatitude = 48, Brightness = 2.7, ExposureCompensation = 0.05,
				Ambient = Color3.fromRGB(96, 98, 100), OutdoorAmbient = Color3.fromRGB(124, 130, 134),
				ColorShift_Top = Color3.fromRGB(46, 32, 6), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.4, GlobalShadows = true,
			},
			Air = { Density = 0.32, Offset = 0.1, Color = Color3.fromRGB(204, 214, 220), Decay = Color3.fromRGB(150, 160, 172), Glare = 0, Haze = 1.5 },
			Tone = { Brightness = 0.02, Contrast = 0.08, Saturation = -0.06, TintColor = Color3.fromRGB(255, 251, 240) },
			Bloom = { Intensity = 0.4, Size = 24, Threshold = 1.6 },
		},
		autumn = {
			Sky = "overcast",
			Lighting = {
				ClockTime = 15.6, GeographicLatitude = 44, Brightness = 2.6, ExposureCompensation = 0.05,
				Ambient = Color3.fromRGB(104, 92, 84), OutdoorAmbient = Color3.fromRGB(142, 124, 110),
				ColorShift_Top = Color3.fromRGB(70, 32, 0), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.4, GlobalShadows = true,
			},
			Air = { Density = 0.38, Offset = 0.1, Color = Color3.fromRGB(232, 206, 178), Decay = Color3.fromRGB(190, 150, 120), Glare = 0, Haze = 2.8 },
			Tone = { Brightness = 0.01, Contrast = 0.1, Saturation = -0.06, TintColor = Color3.fromRGB(255, 244, 228) },
			Bloom = { Intensity = 0.5, Size = 28, Threshold = 1.4 },
		},
		snownight = {
			Sky = "night",
			Lighting = {
				ClockTime = 9.4, GeographicLatitude = 58, Brightness = 0.5, ExposureCompensation = 0.35,
				Ambient = Color3.fromRGB(34, 42, 60), OutdoorAmbient = Color3.fromRGB(58, 72, 104),
				ColorShift_Top = Color3.fromRGB(0, 20, 70), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.25, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.4, GlobalShadows = true,
			},
			Air = { Density = 0.36, Offset = 0.05, Color = Color3.fromRGB(34, 48, 78), Decay = Color3.fromRGB(22, 32, 54), Glare = 0, Haze = 0 },
			Tone = { Brightness = 0, Contrast = 0.1, Saturation = -0.12, TintColor = Color3.fromRGB(226, 236, 255) },
			Bloom = { Intensity = 0.55, Size = 30, Threshold = 1.2 },
		},
	},

	-- what the white land is when it is not white (by the names of the set's own pieces)
	Seasons = {
		spring = { Land = { material = Enum.Material.Grass, color = Color3.fromRGB(92, 112, 62) } },
		autumn = { Land = { material = Enum.Material.LeafyGrass, color = Color3.fromRGB(134, 104, 62) } },
	},

	Pictures = {
		--==================================================================
		-- HOME
		--==================================================================
		-- the table in the evening: Father breaks the bread and gives the first piece to the child
		supper = {
			set = "Home", light = "room", seconds = 14.8,
			cam = { eye = V(-4.7, 4.6, -3.4), eye2 = V(-3.7, 4.4, -3), aim = V(3.4, 2.7, 0.9), fov = 42 },
			lights = {
				{ at = V(2.2, 4, 0), color = CANDLE, range = 20, power = 1.5, flicker = 0.2 },
				{ at = V(-3.5, 6.5, -4), color = CANDLE, range = 16, power = 0.35, shadows = false, shots = { 1, 2, 3 } },
				{ at = V(-2.5, 3.4, -8.6), color = CANDLE, range = 12, power = 0.7, shadows = false, shots = { 4 } },
			},
			air = {
				{ kind = "candle", on = "candle", at = V(0, 0.93, 0) },
				{ kind = "motes", at = V(2.6, 4.2, 1.6), size = V(6, 2.6, 3), shots = { 2, 3 } },
			},
			things = {
				{ name = "Table", at = at(2.6, 0, 0, 0), scale = 0.92 },
				{ name = "Bench", at = at(2.2, 0, 2.9, 0), scale = 0.8 },
				{ name = "Bench", at = at(6.6, 0, 0.2, 90), scale = 0.8 },
				{ id = "candle", name = "WaxCandle", at = at(2.2, 2.4, -0.2, 30) },
				{ id = "jug", name = "Jug", at = at(3.4, 2.4, -0.9, 70) },
				{ name = "BreadBasket", at = at(5, 2.4, -0.8, 20), scale = 0.55 },
				{ name = "Bowl", at = at(1.1, 2.4, 0.8, 0), scale = 0.8 },
				{ name = "Bowl", at = at(3.4, 2.4, 0.8, 0), scale = 0.7 },
				{ name = "Goblet", at = at(4.6, 2.4, -0.7, 0) },
				{ name = "Barrel", at = at(8.4, 0, 4.4, 0) },
				{ id = "loaf", name = "Loaf", at = at(4.6, 2.4, 0.2, 0), scale = 0.9, to = 2.1 },
				-- it is broken
				{ id = "rest", name = "Loaf", at = at(4.9, 2.4, -0.1, 0), scale = 0.55, from = 2.1 },
				{ id = "piece", name = "Loaf", at = at(4.6, 2.4, 0.4, 0), scale = 0.36, from = 2.1, to = 9.6 },
				-- and broken again
				{ id = "mine", name = "Loaf", at = at(3.5, 2.6, 1.6, 0), scale = 0.28, from = 9.6 },
				{ id = "yours", name = "Loaf", at = at(3.2, 2.6, 1.6, 0), scale = 0.28, from = 9.6 },
			},
			folk = {
				{
					who = "Father", at = at(6.5, 0, 0.2, 90),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 42, 10, 0 }, LeftShoulder = { 44, -10, 0 }, RightElbow = { 52, 0, 0 }, LeftElbow = { 50, 0, 0 }, Waist = { -8, 6, 0 }, Neck = { -6, 22, 0 } }) },
						{ 2, but(SIT, { RightShoulder = { 42, 10, 0 }, LeftShoulder = { 44, -10, 0 }, RightElbow = { 52, 0, 0 }, LeftElbow = { 50, 0, 0 }, Waist = { -8, 6, 0 }, Neck = { -6, 22, 0 } }) },
						{ 4, but(SIT, { RightShoulder = { 34, 10, 0 }, LeftShoulder = { 74, 6, 10 }, RightElbow = { 56, 0, 0 }, LeftElbow = { 16, 0, 0 }, Waist = { -14, 26, 0 }, Neck = { 0, 26, 0 } }) },
						{ 7, but(SIT, { RightShoulder = { 34, 10, 0 }, LeftShoulder = { 40, 0, 0 }, RightElbow = { 56, 0, 0 }, LeftElbow = { 60, 0, 0 }, Waist = { -6, 16, 0 }, Neck = { 0, 26, 0 } }) },
					},
					look = { { 0, "loaf", 0.4 }, { 2.4, "Boy", 0.8 } },
					face = { { 0, "calm" }, { 2.4, "smile", 1.4 }, { 6.4, "glad", 1 }, { 9, "tender", 1 } },
					grip = { Right = 0.42, Left = { { 0, 0.42 }, { 5.4, 0.3 }, { 6.2, 0.05 }, { 7.4, 0.3 } } },
					reach = {
						{ side = "Left", from = 2.7, to = 6.4, over = 1.2, at = V(4.55, 3.02, 1.62), fingers = V(-1, 0.05, 0.25), palm = V(0.1, 1, -0.1) },
						{ side = "Right", at = V(4.92, 2.72, -0.06), fingers = V(-1, 0, 0.5), palm = V(0.1, 0.8, 0.6), to = 9, over = 1 },
						{ side = "Left", at = V(4.92, 2.72, 0.5), fingers = V(-1, 0, -0.5), palm = V(0.1, 0.8, -0.6), to = 2.2, over = 0.8 },
					},
					holds = {
						{ id = "loaf", how = "both", at = C(0, 0.2, -0.1) },
						{ id = "rest", how = "palm", side = "Right", at = C(0, 0, 0.16) * ONPALM },
						{ id = "piece", how = "palm", side = "Left", at = C(0, -0.05, 0.16) * ONPALM },
					},
				},
				{
					who = "Mother", at = at(0.9, 0, 2.8, 0),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 34, -14, 0 }, LeftShoulder = { 34, 14, 0 }, RightElbow = { 66, 0, 0 }, LeftElbow = { 66, 0, 0 }, Neck = { -4, -30, 0 } }) },
						{ 3, but(SIT, { RightShoulder = { 34, -14, 0 }, LeftShoulder = { 34, 14, 0 }, RightElbow = { 66, 0, 0 }, LeftElbow = { 66, 0, 0 }, Neck = { -4, -30, 0 } }) },
						{ 6, but(SIT, { RightShoulder = { 40, -20, 0 }, LeftShoulder = { 34, 14, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 66, 0, 0 }, Waist = { 0, -14, 0 }, Neck = { -12, -34, 0 } }) },
					},
					look = { { 0, "Father", 0.7 }, { 3.4, "Boy", 0.8 } },
					face = { { 0, "calm" }, { 3.4, "smile", 1.2 }, { 9.6, "awe", 0.6 }, { 10.5, "glad", 0.9 } },
					reach = {
						{ side = "Right", from = 9.7, over = 0.9, at = V(2.5, 2.98, 1.72), fingers = V(0.8, 0.05, -0.6), palm = V(0, 1, 0) },
					},
					grip = { Right = { { 0, 0.25 }, { 10, 0.05 }, { 11, 0.35 } } },
					holds = { { id = "yours", how = "palm", side = "Right", from = 10.7, over = 0.35, at = C(0, -0.05, 0.13) * ONPALM } },
				},
				{
					who = "Boy", at = at(3.5, 0.62, 2.7, 0),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 40, 0, 0 }, LeftShoulder = { 40, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Neck = { 4, -46, 0 }, RightKnee = { -70, 0, 0 }, LeftKnee = { -86, 0, 0 } }) },
						{ 2.6, but(SIT, { RightShoulder = { 40, 0, 0 }, LeftShoulder = { 40, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Neck = { 4, -46, 0 }, RightKnee = { -90, 0, 0 }, LeftKnee = { -70, 0, 0 } }) },
						{ 4.4, but(SIT, { RightShoulder = { 72, -20, 0 }, LeftShoulder = { 60, -10, 0 }, RightElbow = { 14, 0, 0 }, LeftElbow = { 30, 0, 0 }, Waist = { -6, -24, 0 }, Neck = { 8, -30, 0 }, RightKnee = { -72, 0, 0 }, LeftKnee = { -88, 0, 0 } }) },
						{ 7, but(SIT, { RightShoulder = { 50, 0, 0 }, LeftShoulder = { 50, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { 0, 0, 0 }, RightKnee = { -90, 0, 0 }, LeftKnee = { -72, 0, 0 } }) },
						{ 10, but(SIT, { RightShoulder = { 50, 0, 0 }, LeftShoulder = { 50, 10, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { 0, 18, 0 }, Neck = { 0, 20, 0 }, RightKnee = { -72, 0, 0 }, LeftKnee = { -88, 0, 0 } }) },
					},
					look = { { 0, "Father", 0.9 }, { 1.4, "loaf", 0.8 }, { 2.4, "piece", 0.85 }, { 6.5, "Father", 0.9, 0.6 }, { 8, "piece", 0.8 }, { 9.7, "Mother", 0.9, 0.6 } },
					face = { { 0, "smile" }, { 2.6, "awe", 0.8 }, { 5.6, "smile", 0.6 }, { 6.6, "laugh", 0.7 }, { 8.2, "smile", 0.8 }, { 10.6, "glad", 0.6 } },
					reach = {
						{ side = "Right", from = 3.6, over = 1, at = V(3.82, 2.98, 1.62), fingers = V(-0.3, 0.1, -1), palm = V(-0.35, 1, 0), to = 13 },
						{ side = "Left", from = 3.6, over = 1, at = V(3.36, 2.98, 1.62), fingers = V(0.3, 0.1, -1), palm = V(0.35, 1, 0), to = 9.9 },
						{ side = "Left", from = 9.9, over = 0.7, at = V(2.78, 3.12, 1.74), fingers = V(-0.8, 0, -0.6), palm = V(0, 1, 0), to = 11.2 },
					},
					grip = { Right = { { 0, 0.24 }, { 5, 0 }, { 6, 0.42 } }, Left = { { 0, 0.24 }, { 5, 0 }, { 6, 0.42 }, { 10.4, 0.42 }, { 10.9, 0 } } },
					holds = {
						{ id = "piece", how = "both", from = 5.6, over = 0.45, at = C(0, 0.16, -0.12) },
						{ id = "mine", how = "palm", side = "Right", at = C(0, -0.05, 0.12) * ONPALM },
						{ id = "yours", how = "palm", side = "Left", to = 11.1, at = C(0, -0.05, 0.12) * ONPALM },
					},
				},
			},
			shots = {
				{ to = 4.4 },
				-- over the flame: the bread comes into his hands
				{ to = 8.6, ease = "float", things = { jug = false, candle = { at = at(2.62, 2.4, 0.55, 30) } }, keys = { K(0, V(2.75, 3.5, -1.5), V(3.72, 3.15, 1.9), 36), K(1, V(2.95, 3.55, -1), V(3.6, 3.5, 2.2), 33) }, focus = { { 0, "piece", 0.6, 0.35, 0.5 }, { 0.45, "Boy", 0.6, 0.35, 0.5 }, { 1, "Boy", 0.6, 0.35, 0.5 } } },
				-- he gives half of it to her
				{ to = 12, ease = "float", things = { jug = false }, keys = { K(0, V(3.1, 3.85, -1.9), V(2.45, 3.35, 2.4), 35), K(1, V(2.7, 3.8, -1.6), V(2.2, 3.45, 2.4), 33) }, focus = { { 0, "Boy", 1, 0.35, 0.4 }, { 0.55, "Mother", 1, 0.35, 0.4 } } },
				-- all of it, seen from the cold
				{ to = 14.8, light = "yard", ease = "out", keys = { K(0, V(-8.2, 3.5, -12.9), V(0.2, 3.4, 0), 38), K(1, V(-11.8, 4.7, -18.8), V(-1.2, 4.2, 0), 40) } },
			},
		},
		-- one winter's work in his hands
		horse = {
			set = "Home", light = "room", seconds = 14,
			cam = { eye = V(-0.4, 3.3, -5.4), eye2 = V(0.1, 3.15, -4.4), aim = V(0.2, 2.8, 1), fov = 47 },
			lights = {
				{ at = V(4.6, 2.2, -2.4), color = FIRE, range = 22, power = 1.5, flicker = 0.3, shots = { 1, 2 } },
				{ at = V(-4, 6, -3), color = CANDLE, range = 14, power = 0.3, shadows = false, shots = { 1, 2 } },
				-- the last one: a candle on the floor behind the horse, and its shadow on the wall as tall as a real one
				{ at = V(2.4, 1.1, -0.6), color = CANDLE, range = 30, power = 2, flicker = 0.1, shots = { 3 } },
				{ at = V(-3, 5, -3), color = CANDLE, range = 18, power = 0.2, shadows = false, shots = { 3 } },
			},
			things = {
				{ id = "horse", name = "ToyHorse", at = at(0, 2.6, 0.5, 0), scale = 0.85 },
				{ id = "chair", name = "Chair", at = at(5.6, 0, 3.6, 40) },
				{ id = "barrel", name = "Barrel", at = at(8.4, 0, 4.4, 0) },
				{ id = "floor", name = "WaxCandle", at = at(2.4, 0, -0.6, 0), shots = { 3 } },
			},
			air = { { kind = "candle", on = "floor", at = V(0, 0.93, 0), shots = { 3 } } },
			folk = {
				{
					who = "Father", at = at(1.9, 0, 0.6, 90),
					keys = {
						{ 0, but(KNEEL, { RightShoulder = { 52, 8, 0 }, RightElbow = { 34, 0, 0 }, LeftShoulder = { 52, -8, 0 }, LeftElbow = { 34, 0, 0 }, Waist = { -10, 0, 0 }, Neck = { -4, 0, 0 } }) },
						{ 3.4, but(KNEEL, { RightShoulder = { 62, 8, 0 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 62, -8, 0 }, LeftElbow = { 14, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { -2, 0, 0 } }) },
						{ 6.4, but(KNEEL, { RightShoulder = { 30, 8, 0 }, RightElbow = { 44, 0, 0 }, LeftShoulder = { 30, -8, 0 }, LeftElbow = { 44, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { 0, 0, 0 } }) },
					},
					look = { { 0, "Boy", 0.8 } },
					face = { { 0, "calm" }, { 0.6, "smile", 1.4 }, { 3.6, "glad", 1 } },
					grip = { Right = { { 0, 0.4 }, { 3.4, 0.4 }, { 4.2, 0.1 } }, Left = { { 0, 0.4 }, { 3.4, 0.4 }, { 4.2, 0.1 } } },
					holds = { { id = "horse", how = "both", at = C(0, 0.42, -0.35) * A(0, rad(180), 0) } },
				},
				{
					who = "Boy", at = at(-1.4, 0, 0.6, -90),
					keys = {
						{ 0, but(STAND, { RightShoulder = { 20, 0, 0 }, LeftShoulder = { 24, 0, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 }, Neck = { 0, 0, 0 } }) },
						{ 1.4, but(STAND, { RightShoulder = { 20, 0, 0 }, LeftShoulder = { 24, 0, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 }, Neck = { 0, 0, 0 } }) },
						{ 3.4, but(STAND, { RightShoulder = { 66, 6, 0 }, LeftShoulder = { 66, -6, 0 }, RightElbow = { 14, 0, 0 }, LeftElbow = { 14, 0, 0 }, Waist = { -6, 0, 0 }, Neck = { -8, 0, 0 } }) },
						{ 5.4, but(STAND, { RightShoulder = { 40, 6, 0 }, LeftShoulder = { 40, -6, 0 }, RightElbow = { 66, 0, 0 }, LeftElbow = { 66, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { -10, 0, 0 } }) },
					},
					look = { { 0, "horse", 0.85 }, { 7.4, "Father", 0.9, 0.7 }, { 9.4, "horse", 0.85 } },
					face = { { 0, "awe" }, { 4.6, "smile", 1 }, { 7.2, "laugh", 0.8 } },
					grip = { Right = { { 0, 0.2 }, { 3, 0 }, { 4, 0.5 } }, Left = { { 0, 0.2 }, { 3, 0 }, { 4, 0.5 } } },
					reach = {
						{ side = "Right", from = 4.3, over = 1.1, at = V(-0.52, 2.72, 0.9), fingers = V(0.75, 0.35, -0.55), palm = V(0.1, 0.35, -1) },
						{ side = "Left", from = 4.3, over = 1.1, at = V(-0.52, 2.72, 0.3), fingers = V(0.75, 0.35, 0.55), palm = V(0.1, 0.35, 1) },
					},
					holds = { { id = "horse", how = "both", from = 3.5, over = 0.7, at = C(0, 0.4, -0.2) * A(0, rad(180), 0) } },
				},
				{
					who = "Mother", at = at(4.4, 0, 4.2, 40),
					keys = { { 0, but(STAND, { RightShoulder = { 24, 22, 0 }, LeftShoulder = { 24, -22, 0 }, RightElbow = { 78, 0, 0 }, LeftElbow = { 78, 0, 0 }, Neck = { -10, 6, 0 } }) } },
					look = { { 0, "Boy", 0.7 } },
					face = { { 0, "smile" } },
				},
			},
			shots = {
				{ to = 4.8 },
				-- it is his
				{ to = 9, ease = "float", folk = { Mother = false }, keys = { K(0, V(2.1, 3.3, -1.3), V(-0.7, 3.12, 0.6), 38), K(1, V(1.75, 3.35, -1), V(-1, 3.3, 0.6), 35) }, focus = { { 0, "horse", 0.5, 0.35, 0.5 }, { 0.35, "horse", 0.5, 0.35, 0.5 }, { 0.6, "Boy", 0.5, 0.35, 0.5 } } },
				-- and it gallops
				{
					to = 14, ease = "float", dip = { 0, 0.4 },
					things = { chair = false, barrel = false, floor = { at = at(2.4, 0, -0.6, 0) }, horse = { keys = gallop(V(2.1, 1.75, 1.35), V(3.7, 1.85, 1.5), 5.2, 0.26) } },
					folk = {
						Father = false, Mother = false,
						Boy = {
							at = at(0.9, 0, 1.5, -100),
							keys = { { 0, but(KNEEL, { LeftHip = { 0, 0, 0 }, LeftKnee = { -96, 0, 0 }, LeftAnkle = { -58, 0, 0 }, RightShoulder = { 60, 0, 0 }, LeftShoulder = { 20, 0, 0 }, Waist = { -6, 0, 0 } }) }, { 5, but(KNEEL, { LeftHip = { 0, 0, 0 }, LeftKnee = { -96, 0, 0 }, LeftAnkle = { -58, 0, 0 }, RightShoulder = { 70, 0, 0 }, LeftShoulder = { 20, 0, 0 }, Waist = { -20, 0, 0 } }) } },
							look = { { 0, "horse", 0.6 }, { 1, V(5, 4, 5.8), 0.85, 1 } },
							face = { { 0, "smile" }, { 1, "awe", 0.8 }, { 2.6, "laugh", 0.7 } },
							reach = { { side = "Right", on = "horse", at = V(0, -0.5, 0.45), fingers = V(0, 0.1, -1), palm = V(0, 1, 0) } },
							grip = { Right = 0.55 }, holds = false,
						},
					},
					keys = { K(0, V(0.7, 3.5, -4.4), V(3.2, 2.9, 6), 42), K(1, V(0.4, 3.4, -4.1), V(3.8, 3.1, 6), 40) },
				},
			},
		},
		-- she sings until the child sleeps
		song = {
			set = "Home", light = "room", seconds = 14.4,
			cam = { eye = V(-5.6, 5.4, -4.2), eye2 = V(-5.7, 4.9, -2.6), aim = V(-5.7, 2.5, 3.4), fov = 44 },
			lights = {
				{ at = V(-8.9, 3.5, 4.9), color = CANDLE, range = 18, power = 1.5, flicker = 0.18, keys = { { 0, 1 }, { 12.2, 1 }, { 13.4, 0.12 } } },
				{ at = V(-1.5, 6, -1.5), color = CANDLE, range = 16, power = 0.45, shadows = false, shots = { 1 } },
				{ at = V(-2.4, 5.4, 0.6), color = MOON, range = 14, power = 0.5, shadows = false, shots = { 2 } },
				{ at = V(2, 6.5, -3), color = MOON, range = 20, power = 0.35, shadows = false },
				{ at = V(-7.6, 6.4, -0.6), color = MOON, range = 14, power = 0.7, shadows = false, shots = { 3 } },
			},
			air = { { kind = "candle", on = "candle", at = V(0, 0.93, 0), to = 13.1 } },
			things = {
				{ name = "Box", at = at(-9, 0, 5, 10), scale = 0.9 },
				{ id = "candle", name = "WaxCandle", at = at(-9, 1.9, 5, 0) },
				{ name = "Seat", at = at(-3.95, 0, 3.7, 90), scale = 0.62 },
				{ name = "Blanket", at = at(-6.5, 2.1, 0.95, 90), scale = 1.12 },
				{ name = "Blanket", at = at(-6.55, 1.74, 0.95, 90), scale = 1.22 },
				{ id = "horse", name = "ToyHorse", at = C(-7.35, 2.62, 1.75) * A(0, rad(20), 0) * A(0, 0, rad(84)), scale = 0.6 },
			},
			folk = {
				{
					who = "Boy", at = at(-6.4, 1.3, 2.15, 0), still = 0.3,
					keys = { { 0, { Root = { 84, 0, 0 }, RightShoulder = { -4, 0, 0 }, LeftShoulder = { -4, 0, 0 }, RightElbow = { 0, 0, 0 }, LeftElbow = { 0, 0, 0 }, RightAnkle = { -40, 0, 0 }, LeftAnkle = { -40, 0, 0 }, Neck = { -8, -34, 0 } } } },
					look = { { 0, "Mother", 0.7 }, { 9.6, V(-6.9, 6, 2.2), 0.75, 2.4 } },
					face = { { 0, "smile" }, { 4, "tender", 1.4 }, { 9.8, "asleep", 2.2 } },
					grip = { Right = 0.3, Left = { { 0, 0.55 }, { 11, 0.55 }, { 12.4, 0.08 } } },
					reach = { { side = "Left", at = V(-7.28, 2.72, 1.95), fingers = V(-0.35, -0.1, -1), palm = V(-0.3, -1, 0.1) }, { side = "Right", at = V(-6.1, 2.6, 1.5), fingers = V(-0.8, 0, -0.5), palm = V(0, -1, 0) } },
				},
				{
					who = "Mother", at = at(-4.15, 0, 3.8, 88),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 30, 0, 0 }, LeftShoulder = { 44, 0, 0 }, RightElbow = { 50, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -16, -14, 0 }, Neck = { -14, -10, 0 } }) },
						{ 3, but(SIT, { RightShoulder = { 58, 0, 0 }, LeftShoulder = { 44, 0, 0 }, RightElbow = { 26, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -22, -14, 0 }, Neck = { -14, -10, 0 } }) },
						{ 9, but(SIT, { RightShoulder = { 58, 0, 0 }, LeftShoulder = { 44, 0, 0 }, RightElbow = { 26, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -22, -14, 0 }, Neck = { -14, -10, 0 } }) },
						{ 11, but(SIT, { RightShoulder = { 58, 0, 0 }, LeftShoulder = { 44, 0, 0 }, RightElbow = { 26, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -30, -12, 0 }, Neck = { -14, -10, 0 } }) },
					},
					look = { { 0, "Boy", 0.8 } },
					face = { { 0, "tender" }, { 4.8, "smile", 1.2 }, { 8, "tender", 1.4 } },
					speak = { { 0, 0.55 }, { 9, 0.5 }, { 11, 0 } },
					-- her hand on his hair, over and over
					reach = {
						{ side = "Left", from = 0.8, over = 1.4, on = { who = "Boy", limb = "Face" }, fingers = V(-1, 0.1, 0), palm = V(0, -0.2, 1), keys = { { 0, C(0.05, 0.36, 0.06) }, { 2.4, C(0.08, 0.46, 0.34) * A(rad(50), 0, 0) }, { 3.8, C(0.05, 0.36, 0.06) }, { 6, C(0.08, 0.46, 0.34) * A(rad(50), 0, 0) }, { 7.4, C(0.05, 0.36, 0.06) }, { 9.8, C(0.08, 0.46, 0.34) * A(rad(50), 0, 0) }, { 11.4, C(0.05, 0.36, 0.06) }, { 14, C(0.08, 0.44, 0.24) * A(rad(36), 0, 0) } } },
						{ side = "Right", at = V(-5.6, 2.62, 2.6), fingers = V(-1, 0, 0.25), palm = V(0, -1, 0) },
					},
					grip = { Right = 0.2, Left = 0.08 },
				},
			},
			shots = {
				{ to = 4.8 },
				-- she sings
				{ to = 9.2, ease = "float", keys = { K(0, V(-7.5, 3.55, 1.4), V(-4.7, 3.72, 3.65), 34), K(1, V(-7.1, 3.5, 1.65), V(-4.8, 3.7, 3.7), 31) }, focus = { { 0, "Mother", 0.7, 0.35, 0.4 } } },
				-- and he sleeps; the candle goes out
				{ to = 14.4, ease = "float", keys = { K(0, V(-7.5, 4, 1.7), V(-6.5, 2.3, 3.75), 31), K(1, V(-8.3, 5.6, -0.6), V(-5.95, 2.7, 3.2), 43) }, focus = { { 0, "Boy", 0.7, 0.3, 0.3 }, { 0.5, "horse", 0.6, 0.3, 0.3 }, { 0.8, "Boy", 1.4, 0.2, 0.2 } } },
			},
		},

		--==================================================================
		-- THE KING
		--==================================================================
		-- the chapel: the child is before the King, Father on his knee behind
		king = {
			set = "Chapel", light = "chapel", seconds = 14.8,
			cam = { eye = V(-6.2, 4.4, -4.2), eye2 = V(-4.8, 4.3, -3.2), aim = V(1.5, 3.9, 2), fov = 46 },
			lights = {
				{ at = V(0, 6, 9), color = CANDLE, range = 26, power = 1.3, flicker = 0.12, shots = { 1, 3 } },
				{ at = V(-7, 8, -2), color = Color3.fromRGB(206, 214, 240), range = 24, power = 0.8, shadows = false, shots = { 1 } },
				{ at = V(-4, 6, -5), color = Color3.fromRGB(255, 236, 214), range = 22, power = 0.9, shadows = false, shots = { 1 } },
				{ at = V(-4, 7, 7), color = CANDLE, range = 22, power = 0.75, flicker = 0.12, shots = { 2 } },
				{ at = V(4, 6.4, -1), color = Color3.fromRGB(255, 232, 206), range = 13, power = 1.15, shadows = false, shots = { 2 } },
				{ at = V(-3.6, 6.2, 2.6), color = Color3.fromRGB(255, 232, 204), range = 16, power = 0.9, shots = { 3 } },
			},
			air = {
				{ kind = "shaft", at = V(-11, 13, 1), toward = V(3, 0.6, 2.4), wide = { 3, 6 }, power = 0.5, color = Color3.fromRGB(255, 240, 214), shots = { 1 } },
				{ kind = "motes", at = V(0.4, 4.8, 1.6), size = V(6, 4, 5), shots = { 2, 3 } },
			},
			things = {
				{ id = "paper", name = "Drawing", at = at(0.3, 3.4, 1.4, 0) },
				{ id = "crown", name = "Crown", at = at(0.3, 5.5, 1.6, 0), shots = { 3 } },
			},
			folk = {
				{
					who = "King", at = at(0.9, 0.6, 3.4, 12),
					keys = {
						{ 0, but(STAND, { RightShoulder = { 18, 0, 0 }, RightElbow = { 40, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { -18, 0, 0 } }) },
						{ 1.2, but(STAND, { RightShoulder = { 18, 0, 0 }, RightElbow = { 40, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { -18, 0, 0 } }) },
						{ 3.6, but(STAND, { RightShoulder = { 46, 6, 0 }, RightElbow = { 20, 0, 0 }, Waist = { -26, 0, 0 }, Neck = { -16, 0, 0 } }) },
					},
					reach = { { side = "Right", from = 2, over = 1.6, on = "paper", at = V(0.05, 0.36, 0.06), fingers = V(-0.15, -0.6, 0.8), palm = V(0, -0.4, 0.4) } },
					grip = { Right = { { 0, 0.2 }, { 2.6, 0 }, { 3.8, 0.5 } } },
				},
				{
					who = "Boy", at = at(0.2, 0.6, 0.7, 192),
					keys = {
						{ 0, but(STAND, { RightShoulder = { 40, 6, 0 }, LeftShoulder = { 40, -6, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 }, Neck = { 22, 0, 0 } }) },
						{ 2.2, but(STAND, { RightShoulder = { 62, 6, 0 }, LeftShoulder = { 62, -6, 0 }, RightElbow = { 34, 0, 0 }, LeftElbow = { 34, 0, 0 }, Neck = { 24, 0, 0 } }) },
					},
					look = { { 0, "King", 0.85 } },
					face = { { 0, "worry" }, { 3, "awe", 0.8 } },
					holds = { { id = "paper", how = "both", at = C(0, 0.24, -0.06) * A(rad(-24), 0, 0) } },
					grip = { Right = 0.5, Left = 0.5 },
				},
				{
					who = "Father", at = at(3.4, 0.6, -1.6, 200),
					keys = { { 0, but(KNEEL, { LeftShoulder = { 40, 0, 0 }, LeftElbow = { 50, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { -24, 0, 0 } }) } },
					look = { { 0, "Boy", 0.5 } },
					face = { { 0, "worry" } },
				},
			},
			shots = {
				{ to = 4.4 },
				-- he goes down on his knee to see it
				{
					to = 9, ease = "float",
					things = { paper = {} },
					folk = {
						King = {
							at = at(0.55, 0.6, 3.1, 4),
							keys = { { 0, but(KNEEL, { Waist = { -8, 0, 0 }, Neck = { -20, 0, 0 } }) }, { 2.2, but(KNEEL, { Waist = { -8, 0, 0 }, Neck = { -20, 0, 0 } }) }, { 2.9, but(KNEEL, { Waist = { -8, 0, 0 }, Neck = { -2, 0, 0 } }) }, { 3.4, but(KNEEL, { Waist = { -8, 0, 0 }, Neck = { -14, 0, 0 } }) }, { 3.9, but(KNEEL, { Waist = { -8, 0, 0 }, Neck = { -2, 0, 0 } }) } },
							reach = {
								{ side = "Right", at = V(0.95, 3.75, 1.78), fingers = V(-0.6, 0.3, -0.6), palm = V(-0.3, 0.2, 0.6) },
								{ side = "Left", at = V(0.25, 3.75, 1.7), fingers = V(0.6, 0.3, -0.6), palm = V(0.3, 0.2, 0.6) },
							},
							holds = { { id = "paper", how = "both", at = C(0, 0.24, -0.04) * A(rad(-34), 0, 0) } },
							grip = { Right = 0.45, Left = 0.45 },
						},
						Boy = {
							keys = { { 0, but(STAND, { RightShoulder = { 14, 20, 0 }, LeftShoulder = { 14, -20, 0 }, RightElbow = { 74, 0, 0 }, LeftElbow = { 74, 0, 0 } }) } },
							look = { { 0, "King", 0.9 }, { 1.2, "paper", 0.8, 0.5 }, { 2.4, "King", 0.9, 0.5 } },
							face = { { 0, "worry" }, { 2.7, "awe", 0.5 }, { 3.3, "laugh", 0.7 } },
							holds = {}, reach = {},
						},
						Father = false,
					},
					keys = { K(0, V(2.2, 4.85, -1.9), V(0.62, 4.6, 2), 41), K(1, V(2, 4.8, -1.5), V(0.6, 4.75, 2), 38) },
					focus = { { 0, "paper", 0.5, 0.3, 0.3 }, { 0.42, "paper", 0.5, 0.3, 0.3 }, { 0.6, "King", 0.5, 0.35, 0.3 } },
				},
				-- and puts his crown on the child: it is too big
				{
					to = 14.8, ease = "float",
					things = {
						paper = false,
						crown = { keys = { { 0, C(0.36, 5.45, 1.75) }, { 1.5, C(0.18, 5.2, 0.62) }, { 2.2, C(0.17, 4.9, 0.5) }, { 2.7, C(0.17, 4.9, 0.5) }, { 2.95, C(0.17, 4.6, 0.52) * A(rad(5), 0, rad(4)) }, { 4.3, C(0.17, 4.6, 0.52) * A(rad(5), 0, rad(4)) }, { 4.8, C(0.17, 4.84, 0.44) * A(rad(-13), 0, rad(6)) } } },
					},
					folk = {
						King = {
							at = at(0.55, 0.6, 3.1, 4), hide = { "Crown" },
							keys = { { 0, but(KNEEL, { Waist = { -8, 0, 0 }, Neck = { -10, 0, 0 }, RightShoulder = { 60, 0, 0 }, LeftShoulder = { 60, 0, 0 } }) }, { 1.6, but(KNEEL, { Waist = { -14, 0, 0 }, Neck = { -8, 0, 0 }, RightShoulder = { 70, 0, 0 }, LeftShoulder = { 70, 0, 0 } }) } },
							reach = {
								{ side = "Right", on = "crown", to = 2.6, over = 0.8, at = V(0.44, -0.06, 0.1), fingers = V(-0.25, 0.1, -1), palm = V(-1, 0, 0) },
								{ side = "Left", on = "crown", to = 2.6, over = 0.8, at = V(-0.44, -0.06, 0.1), fingers = V(0.25, 0.1, -1), palm = V(1, 0, 0) },
							},
							grip = { Right = { { 0, 0.4 }, { 2.4, 0.4 }, { 2.7, 0.1 } }, Left = { { 0, 0.4 }, { 2.4, 0.4 }, { 2.7, 0.1 } } },
						},
						Boy = {
							keys = { { 0, but(STAND, { RightShoulder = { 14, 14, 0 }, LeftShoulder = { 14, -14, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 }, Neck = { 6, 0, 0 } }) }, { 3.6, but(STAND, { RightShoulder = { 100, 10, 0 }, LeftShoulder = { 14, -14, 0 }, RightElbow = { 90, 0, 0 }, LeftElbow = { 60, 0, 0 }, Neck = { 6, 0, 0 } }) } },
							look = { { 0, "crown", 0.5 }, { 1.6, "King", 0.5, 0.6 } },
							face = { { 0, "awe" }, { 2.2, "smile", 0.5 }, { 3, "awe", 0.2 }, { 3.7, "laugh", 0.5 } },
							holds = {},
							reach = { { side = "Right", from = 3.7, over = 0.6, on = "crown", at = V(-0.24, -0.12, 0.5), fingers = V(0.4, 1, -0.2), palm = V(0, 0.2, -1) } },
							grip = { Right = 0.2, Left = 0.3 },
						},
						Father = { at = at(4.4, 0.6, 0.75, 96), look = { { 0, "crown", 0.5 }, { 2, "Boy", 0.6 } }, face = { { 0, "awe" }, { 3.4, "glad", 0.8 } } },
					},
					keys = { K(0, V(-2.7, 4.5, 2), V(0.4, 4.55, 0.72), 38), K(1, V(-2.3, 4.45, 1.85), V(0.4, 4.48, 0.68), 35) },
					focus = { { 0, "crown", 0.5, 0.3, 0.3 }, { 0.3, "Boy", 0.5, 0.35, 0.3 } },
				},
			},
		},
		-- nobody was meant to see him go
		well = {
			set = "Deep", light = "deep", seconds = 14.6,
			cam = { eye = V(6.2, 2.4, 27.5), eye2 = V(5, 3.2, 25), aim = V(-0.6, 5.4, 0), fov = 52 },
			lights = {
				{ at = V(0, 5.5, 0), color = Color3.fromRGB(96, 176, 236), range = 40, power = 2.4, flicker = 0.12, keys = { { 0, 1 }, { 11.4, 1 }, { 14.4, 1.5 } } },
				{ at = V(-9, 11, 13), color = Color3.fromRGB(110, 150, 210), range = 32, power = 0.5, shadows = false },
				{ at = V(5, 6, 26), color = Color3.fromRGB(150, 160, 190), range = 22, power = 0.7, shadows = false, shots = { 1 } },
				{ at = V(3.6, 3.2, 18), color = Color3.fromRGB(120, 176, 230), range = 14, power = 0.8, shadows = false, shots = { 2 } },
				{ at = V(-1.4, 4.4, 4.4), color = Color3.fromRGB(196, 214, 236), range = 13, power = 0.75, shadows = false, shots = { 3 } },
			},
			air = {
				{ kind = "mist", at = V(0, 1.4, 0), size = V(12, 1, 12), color = Color3.fromRGB(120, 190, 240), rate = 6, power = 0.7 },
				{ kind = "motes", at = V(0, 5, 6), size = V(12, 6, 12), color = Color3.fromRGB(150, 210, 255), rate = 12, shots = { 2, 3 } },
			},
			things = { { id = "paper", name = "Drawing", at = at(0, 4, 9, 0), shots = { 3 }, to = 13.2 } },
			folk = {
				{ who = "King", at = at(0.4, 0, 18.5, 0), walk = { from = 0, to = 9.6, by = V(0, 0, -6.2), beat = 1.15, long = 0.5 }, keys = { { 0, but(STAND, { Neck = { -10, 0, 0 } }) } } },
				{
					who = "Boy", at = at(6.5, 0, 22.4, 26), shots = { 2, 3 },
					keys = { { 0, but(STAND, { RightShoulder = { 40, 20, 0 }, RightElbow = { 90, 0, 0 }, LeftShoulder = { 20, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -8, 8, -6 } }) } },
					look = { { 0, "King", 0.7 } },
					face = { { 0, "worry" } },
					reach = { { side = "Right", at = V(6.95, 3.25, 21.2), fingers = V(-0.3, 1, -0.1), palm = V(0.9, 0, -0.3) } },
					grip = { Right = 0.05 },
				},
			},
			shots = {
				{ to = 4.4 },
				-- a child who should have been asleep
				{ to = 9.2, ease = "float", keys = { K(0, V(8.3, 4.2, 26.4), V(5, 3.9, 16), 36), K(1, V(7.6, 4.1, 25.6), V(3.6, 4.2, 13), 34) }, focus = { { 0, "Boy", 0.8, 0.2, 0.3 }, { 0.4, "Boy", 0.8, 0.2, 0.3 }, { 0.7, "King", 2, 0.2, 0.35 } } },
				-- he looks at it once more, and takes it with him
				{
					to = 14.6, ease = "float",
					folk = {
						King = {
							at = at(0.3, 0, 9.4, 0),
							keys = {
								{ 0, but(STAND, { RightShoulder = { 40, 0, 0 }, RightElbow = { 70, 0, 0 }, Waist = { -4, 0, 0 }, Neck = { -24, 0, 0 } }) },
								{ 2.6, but(STAND, { RightShoulder = { 40, 0, 0 }, RightElbow = { 70, 0, 0 }, Waist = { -4, 0, 0 }, Neck = { -24, 0, 0 } }) },
								{ 4.4, but(STAND, { RightShoulder = { 24, 30, 0 }, RightElbow = { 110, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { 0, 0, 0 } }) },
							},
							walk = false,
							reach = { { side = "Right", at = V(0.62, 4.2, 7.9), fingers = V(-0.5, 0.6, -0.4), palm = V(-0.3, 0.1, 1), to = 2.6, over = 1.1 }, { side = "Right", from = 2.6, over = 1.1, at = V(0.16, 4.75, 8.55), fingers = V(-0.9, 0.35, 0.1), palm = V(0, 0, 1) } },
							holds = { { id = "paper", how = "palm", side = "Right", at = C(-0.1, 0.12, -0.08) * A(0, 0, rad(150)) } },
							grip = { Right = { { 0, 0.62 }, { 3.6, 0.62 }, { 4.4, 0.2 } } },
						},
					},
					keys = { K(0, V(-0.9, 3.9, 3.5), V(0.85, 4.95, 9.4), 40), K(1, V(-0.7, 3.4, 2.7), V(0.8, 5.3, 9.4), 38) },
					focus = { { 0, "paper", 0.8, 0.2, 0.2 }, { 0.5, "King", 1, 0.25, 0.2 } },
					dip = { 0, 0.5 },
				},
			},
		},
		-- the night every soldier was called
		bells = {
			set = "Home", light = "nightroom", seconds = 13.8,
			cam = { eye = V(5.6, 4.7, 1.9), eye2 = V(4.2, 4.5, 1.5), aim = V(-4.6, 3.2, -1.7), fov = 57 },
			lights = {
				{ at = V(-12.5, 6, -13), color = MOON, range = 40, power = 3.2, shots = { 1, 2 } },
				{ at = V(-14, 5, -9.4), color = FIRE, range = 18, power = 1.1, flicker = 0.35, shadows = false, shots = { 1 } },
				{ at = V(2.4, 5, -1.6), color = CANDLE, range = 18, power = 1, flicker = 0.25, keys = { { 0, 1 }, { 4.8, 1 }, { 4.9, 0.6 }, { 9, 0.5 }, { 9.1, 1 }, { 20, 1 } } },
				{ on = "torch1", at = V(0, 2.4, 0), color = FIRE, range = 20, power = 1.6, flicker = 0.3 },
				{ on = "torch2", at = V(0, 2.4, 0), color = FIRE, range = 18, power = 1.3, flicker = 0.3 },
				{ on = "torch3", at = V(0, 2.4, 0), color = FIRE, range = 18, power = 1.3, flicker = 0.3 },
				{ at = V(-0.6, 4.2, 1.4), color = CANDLE, range = 8, power = 0.3, shadows = false, shots = { 2 } },
			},
			air = {
				{ kind = "torch", on = "torch1", at = V(0, 2.2, 0), scale = 1.3 },
				{ kind = "torch", on = "torch2", at = V(0, 2.2, 0), scale = 1.3 },
				{ kind = "torch", on = "torch3", at = V(0, 2.2, 0), scale = 1.3 },
				{ kind = "breath", on = { who = "Father" }, at = V(0, -0.2, -0.35), every = 3, late = 0.6, scale = 1, shots = { 2 } },
			},
			things = {
				{ id = "spear", name = "Spear", at = at(-3, 0, -3, 0), scale = 0.9 },
				{ id = "torch1", name = "HandTorch", at = at(0, 0, 0, 0) },
				{ id = "torch2", name = "HandTorch", at = at(0, 0, 0, 0) },
				{ id = "torch3", name = "HandTorch", at = at(0, 0, 0, 0) },
			},
			folk = {
				{
					who = "Father", at = at(-3.7, 0, -2, -148),
					keys = { { 0, but(STAND, { LeftShoulder = { 14, 0, -20 }, LeftElbow = { 60, 0, 0 }, RightShoulder = { 30, 0, 0 }, RightElbow = { 30, 0, 0 }, Neck = { -8, 0, 0 } }) } },
					look = { { 0, "Boy", 0.7 } },
					face = { { 0, "brave" }, { 2.4, "grave", 1.4 } },
					holds = { { id = "spear", limb = "LeftHand", how = "upright", at = C(0, -3.9, 0) } },
					grip = { Left = 0.75 },
				},
				{
					who = "Boy", at = at(-2.4, 0, 1.2, 28),
					keys = { { 0, but(STAND, { RightShoulder = { 10, 0, 0 }, LeftShoulder = { 12, 0, 0 }, Neck = { 14, 0, 0 } }) } },
					look = { { 0, "Father", 0.85 } },
					face = { { 0, "worry" } },
				},
				{
					who = "Mother", at = at(-1.2, 0, 3.2, 30),
					keys = { { 0, but(STAND, { RightShoulder = { 26, 22, 0 }, LeftShoulder = { 26, -22, 0 }, RightElbow = { 84, 0, 0 }, LeftElbow = { 84, 0, 0 }, Neck = { -2, 0, 0 } }) } },
					look = { { 0, "Father", 0.7 } },
					face = { { 0, "worry" } },
				},
				{ who = "Guard", at = at(-11, -2.05, -11, 90), walk = { from = 0, to = 7, by = V(-16, 0, 0), beat = 2.2, long = 1 }, keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, RightElbow = { 60, 0, 0 } }) } }, holds = { { id = "torch1", limb = "RightHand", how = "upright", at = C(0, -0.9, 0) } } },
				{ who = "Watchman", at = at(-4.5, -2.05, -12.5, 90), walk = { from = 0, to = 14, by = V(-31, 0, 0), beat = 2.2, long = 1 }, keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, RightElbow = { 60, 0, 0 } }) } }, holds = { { id = "torch2", limb = "RightHand", how = "upright", at = C(0, -0.9, 0) } } },
				{ who = "Archer", at = at(4, -2.05, -11.4, 90), walk = { from = 0, to = 14, by = V(-31, 0, 0), beat = 2.2, long = 1 }, keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, RightElbow = { 60, 0, 0 } }) } }, holds = { { id = "torch3", limb = "RightHand", how = "upright", at = C(0, -0.9, 0) } } },
			},
			shots = {
				{ to = 4.8 },
				-- he looks at them, so as not to forget
				{
					to = 9, ease = "float",
					folk = {
						Father = {
							at = at(-2.9, 0, -3.1, -30),
							keys = { { 0, but(STAND, { LeftShoulder = { 14, 0, -20 }, LeftElbow = { 60, 0, 0 } }) } },
							turns = { { 0, 168 }, { 2.9, 168 }, { 4.2, 40 } },
							look = { { 0, "Mother", 0.8 }, { 1.4, "Boy", 0.9, 0.6 }, { 3, V(-6, 4, -12), 0.6, 0.7 } },
							face = { { 0, "sad" }, { 1.5, "tender", 0.9 }, { 2.9, "brave", 0.7 } },
						},
						Guard = { at = at(1.6, -2.05, -10.4, 90), walk = { from = 0, to = 5, by = V(-13, 0, 0), beat = 2.2, long = 1 } },
						Watchman = { at = at(-3, -2.05, -11.6, 90), walk = { from = 0, to = 5, by = V(-12, 0, 0), beat = 2.2, long = 1 } },
						Archer = { at = at(6, -2.05, -11, 90), walk = { from = 0, to = 5, by = V(-13, 0, 0), beat = 2.2, long = 1 } },
					},
					keys = { K(0, V(-1.55, 4.2, 1), V(-2.75, 5.05, -3.1), 34), K(1, V(-1.75, 4.25, 0.5), V(-2.85, 5.05, -3.1), 32) },
					focus = { { 0, "Father", 0.8, 0.45, 0.4 } },
				},
				-- the same door, the same night air: and one of them is missing
				{
					to = 13.8, light = "yard", ease = "out",
					folk = {
						Father = { at = at(-3.4, -2.05, -8.2, 100), turns = false, walk = { from = 0, to = 5, by = V(-9.4, 0, -2.2), beat = 1.9, long = 0.9 }, keys = { { 0, but(STAND, { LeftShoulder = { 14, 0, -20 }, LeftElbow = { 60, 0, 0 }, Neck = { -10, 0, 0 } }) } }, look = false },
						Boy = { at = at(-3.5, 0, -5.7, 34), keys = { { 0, but(STAND, { RightShoulder = { 10, 0, 0 }, LeftShoulder = { 12, 0, 0 } }) }, { 2.4, but(STAND, { RightShoulder = { 70, 0, 0 }, RightElbow = { 20, 0, 0 }, LeftShoulder = { 12, 0, 0 } }) } } },
						Mother = { at = at(-2.2, 0, -4.9, 34), reach = { { side = "Right", on = { who = "Boy", limb = "LeftUpperArm" }, at = V(0, 0.3, -0.1), fingers = V(-0.3, -0.6, -0.8), palm = V(-0.4, -0.8, 0) } } },
						Guard = { at = at(5.4, -2.05, -12.4, 90), walk = { from = 0, to = 5, by = V(-13, 0, 0), beat = 2.2, long = 1 } },
						Watchman = { at = at(-0.6, -2.05, -12.2, 90), walk = { from = 0, to = 5, by = V(-13, 0, 0), beat = 2.2, long = 1 } },
						Archer = { at = at(11, -2.05, -12.6, 90), walk = { from = 0, to = 5, by = V(-13, 0, 0), beat = 2.2, long = 1 } },
					},
					keys = { K(0, V(-9, 3.4, -16.4), V(-1.8, 3, -4), 35), K(1, V(-11, 4.2, -19), V(-2.6, 3.2, -4), 38) },
				},
			},
		},

		--==================================================================
		-- THE ROAD NORTH
		--==================================================================
		goodbye = {
			set = "Winter", light = "snowday", seconds = 15.4, snow = 260,
			cam = { eye = V(-5.6, 3.3, 8.8), eye2 = V(-4.9, 3.3, 7.5), aim = V(-0.7, 2.9, -0.2), fov = 48 },
			air = {
				{ kind = "breath", on = { who = "Boy" }, at = V(0, -0.16, -0.05), every = 2.4, late = 0.3, scale = 0.7, shots = { 1, 2 } },
				{ kind = "breath", on = { who = "Father" }, at = V(0, -0.2, -0.05), every = 3.1, late = 1.2, scale = 1, shots = { 1, 2 } },
				{ kind = "torch", on = "torch1", at = V(0, 2.2, 0), scale = 1.4, shots = { 3 } },
				{ kind = "torch", on = "torch2", at = V(0, 2.2, 0), scale = 1.4, shots = { 3 } },
				{ kind = "torch", on = "torch3", at = V(0, 2.2, 0), scale = 1.4, shots = { 3 } },
				{ kind = "torch", on = "torch4", at = V(0, 2.2, 0), scale = 1.4, shots = { 3 } },
			},
			lights = {
				{ on = "torch1", at = V(0, 2.5, 0), color = FIRE, range = 15, power = 0.6, flicker = 0.3, shadows = false, shots = { 3 } },
				{ on = "torch2", at = V(0, 2.5, 0), color = FIRE, range = 15, power = 0.6, flicker = 0.3, shadows = false, shots = { 3 } },
				{ on = "torch3", at = V(0, 2.5, 0), color = FIRE, range = 15, power = 0.6, flicker = 0.3, shadows = false, shots = { 3 } },
				{ on = "torch4", at = V(0, 2.5, 0), color = FIRE, range = 15, power = 0.6, flicker = 0.3, shadows = false, shots = { 3 } },
			},
			things = {
				{ id = "torch1", name = "HandTorch", at = at(0, 0, 0, 0), shots = { 3 } },
				{ id = "torch2", name = "HandTorch", at = at(0, 0, 0, 0), shots = { 3 } },
				{ id = "torch3", name = "HandTorch", at = at(0, 0, 0, 0), shots = { 3 } },
				{ id = "torch4", name = "HandTorch", at = at(0, 0, 0, 0), shots = { 3 } },
			},
			folk = {
				{
					who = "Father", at = at(-1.6, -0.08, 0, 180),
					keys = {
						{ 0, but(KNEEL, { RightShoulder = { 60, 4, 0 }, RightElbow = { 18, 0, 0 }, LeftShoulder = { 54, -4, 0 }, LeftElbow = { 26, 0, 0 }, Waist = { -10, 0, 0 }, Neck = { -4, 0, 0 } }) },
						{ 3.4, but(KNEEL, { RightShoulder = { 66, 4, 0 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 54, -4, 0 }, LeftElbow = { 26, 0, 0 }, Waist = { -16, 0, 0 }, Neck = { -8, 0, 0 } }) },
					},
					look = { { 0, "Boy", 0.7 } },
					face = { { 0, "tender" } },
				},
				{
					who = "Boy", at = at(-1.7, 0, 2.9, 0),
					keys = { { 0, but(STAND, { RightShoulder = { 30, 0, 0 }, LeftShoulder = { 34, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 } }) } },
					look = { { 0, "Father", 0.8 } },
					face = { { 0, "sad" } },
				},
				{
					who = "Mother", at = at(0.6, 0, 3, 48),
					keys = { { 0, but(STAND, { RightShoulder = { 26, 24, 0 }, LeftShoulder = { 26, -24, 0 }, RightElbow = { 84, 0, 0 }, LeftElbow = { 84, 0, 0 }, Neck = { -8, 0, 0 } }) } },
					look = { { 0, "Father", 0.6 } },
					face = { { 0, "sad" } },
				},
				{ id = "Guard", who = "Guard", at = at(1.4, 0, -9, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ id = "Watchman", who = "Watchman", at = at(4.2, 0, -10.5, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ id = "Archer", who = "Archer", at = at(1.6, 0, -15, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ id = "Guard2", who = "Guard", at = at(4.4, 0, -17, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ id = "Watchman2", who = "Watchman", at = at(1.7, 0, -22, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ id = "Archer2", who = "Archer", at = at(4.5, 0, -23.5, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
			},
			shots = {
				{ to = 4.4 },
				-- without a word
				{
					to = 9.2, ease = "float",
					folk = {
						Father = {
							keys = { { 0, but(KNEEL, { Waist = { -4, 0, 0 }, Neck = { -4, 0, 0 } }) }, { 2, but(KNEEL, { Waist = { -9, 0, 0 }, Neck = { -20, 0, 6 } }) } },
							look = { { 0, "Boy", 0.4 }, { 1.4, "Boy", 0.05, 1 } },
							face = { { 0, "tender" }, { 1.6, "closed", 1 } },
							reach = { { side = "Left", on = { who = "Boy", limb = "Face" }, at = V(0.36, -0.16, 0.42), fingers = V(-0.5, 0.35, 0.8), palm = V(-1, 0, -0.3) }, { side = "Right", on = { who = "Boy", limb = "UpperTorso" }, at = V(-0.12, -0.12, 0.42), fingers = V(1, 0.15, 0.1), palm = V(0, 0, -1) } },
							grip = { Right = 0.35, Left = 0.3 },
						},
						Boy = {
							at = at(-1.7, -0.2, 1.2, 0),
							keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, LeftShoulder = { 60, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 } }) }, { 2, but(STAND, { RightShoulder = { 60, 0, 0 }, LeftShoulder = { 60, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -5, 0, 0 }, Neck = { -12, 0, 0 } }) } },
							look = { { 0, "Father", 0.4 } },
							face = { { 0, "sad" }, { 1.8, "weep", 1 } },
							reach = { { side = "Right", on = { who = "Father", limb = "UpperTorso" }, at = V(-0.5, 0.34, -0.46), fingers = V(0, 1, 0.1), palm = V(0, 0, 1) }, { side = "Left", on = { who = "Father", limb = "UpperTorso" }, at = V(0.66, -0.24, 0), fingers = V(-0.2, 0.3, 1), palm = V(-1, 0, 0) } },
							grip = { Right = 0.3, Left = 0.35 },
						},
						Mother = false,
					},
					keys = { K(0, V(-4.1, 4.2, 4.7), V(-1.95, 3.45, 0.6), 33), K(1, V(-3.7, 4.2, 4.5), V(-1.85, 3.55, 0.6), 30) },
					focus = { { 0, "Father", 1, 0.3, 0.3 } },
				},
				-- as far as he was let. (`black`: a cut that time passes in: { going, staying, coming }, the cut is where it is black)
				{
					to = 15.4, ease = "float", light = "snowdusk", snow = true, black = { 0.35, 0.75, 0.5 },
					folk = {
						Father = { at = at(-0.6, 0, -8, 0), turns = false, look = false, reach = false, keys = { { 0, but(STAND, { Neck = { -10, 0, 0 } }) } }, walk = { from = 0, to = 6.2, by = V(1.6, 0, -10), beat = 1.6, long = 0.85 } },
						Boy = {
							at = at(-1.4, 0, 1, 0), look = false, reach = false,
							keys = { { 0, but(STAND, { Waist = { -14, 0, 0 } }) }, { 2.4, but(STAND, { Waist = { -14, 0, 0 } }) }, { 3.2, STAND }, { 4.4, but(STAND, { RightShoulder = { 128, 0, -14 }, RightElbow = { 20, 0, 0 } }) } },
							walk = { from = 0, to = 2.6, by = V(0.5, 0, -5.8), beat = 3.2, long = 1 },
						},
						Mother = { at = at(1, 0, 3.6, 10), look = false },
						Guard = { at = at(2.4, 0, -16, -16), walk = { from = 0, to = 6.4, by = V(3.2, 0, -10.4), beat = 1.7, long = 0.85 }, keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, RightElbow = { 60, 0, 0 } }) } }, holds = { { id = "torch1", limb = "RightHand", how = "upright", at = C(0, -0.9, 0) } } },
						Watchman = { at = at(6.6, 0, -23, -14), walk = { from = 0, to = 6.4, by = V(2.4, 0, -10.6), beat = 1.7, long = 0.85 }, keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, RightElbow = { 60, 0, 0 } }) } }, holds = { { id = "torch2", limb = "RightHand", how = "upright", at = C(0, -0.9, 0) } } },
						Archer = { at = at(9.4, 0, -31, 0), walk = { from = 0, to = 6.4, by = V(0, 0, -10.8), beat = 1.7, long = 0.85 }, keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, RightElbow = { 60, 0, 0 } }) } }, holds = { { id = "torch3", limb = "RightHand", how = "upright", at = C(0, -0.9, 0) } } },
						Guard2 = { at = at(9, 0, -40, 14), walk = { from = 0, to = 6.4, by = V(-2.4, 0, -10.6), beat = 1.7, long = 0.85 }, keys = { { 0, but(STAND, { RightShoulder = { 60, 0, 0 }, RightElbow = { 60, 0, 0 } }) } }, holds = { { id = "torch4", limb = "RightHand", how = "upright", at = C(0, -0.9, 0) } } },
						Watchman2 = { at = at(6.4, 0, -49, 16), walk = { from = 0, to = 6.4, by = V(-3, 0, -10.4), beat = 1.7, long = 0.85 } },
						Archer2 = { at = at(3, 0, -58, 10), walk = { from = 0, to = 6.4, by = V(-1.6, 0, -10.6), beat = 1.7, long = 0.85 } },
					},
					keys = { K(0, V(-3.6, 4.6, 8.4), V(0.8, 4.4, -10), 44), K(1, V(-5.6, 11.5, 12.6), V(4, 6.6, -22), 46) },
				},
			},
		},
		wagon = {
			set = "Winter", light = "snownight", seconds = 13.4, snow = 320,
			cam = { eye = V(-1.9, 5.3, 11.6), eye2 = V(-1.4, 5.1, 7), aim = V(0.5, 3.5, 3), aim2 = V(0.6, 3.7, -1.6), fov = 42 },
			lights = {
				{ at = V(3.9, 5.4, 5.6), color = FIRE, range = 22, power = 1.7, flicker = 0.3, shots = { 1 } },
				{ at = V(-2.5, 7, 9), color = MOON, range = 22, power = 0.9, shadows = false, shots = { 1, 2 } },
				{ on = "cart", at = V(2.6, 5.4, 3.6), color = FIRE, range = 14, power = 1.3, flicker = 0.3, shots = { 2 } },
				{ on = "cart", at = V(2.4, 6.4, -1.4), color = FIRE, range = 13, power = 0.8, flicker = 0.3, shots = { 3 } },
				{ at = V(-31.4, 7, 5.4), color = CANDLE, range = 24, power = 1.5, flicker = 0.1, shots = { 3 } },
				{ at = V(-36.5, 6, 7.4), color = CANDLE, range = 22, power = 1.1, flicker = 0.1, shadows = false, shots = { 3 } },
			},
			air = { { kind = "breath", on = { who = "Boy" }, at = V(0, -0.16, -0.05), every = 2.2, late = 0.4, scale = 0.7, shots = { 1, 2 } } },
			things = {
				{ id = "cart", name = "Wagon", at = at(0.4, 0, 3, 0), drop = true, motion = { by = V(0.4, 0, -10), seconds = 9, shake = 0.1 } },
				{ id = "sack1", name = "Sack", on = "cart", at = at(-0.95, 2.38, 2.2, 20), scale = 0.85 },
				{ id = "sack2", name = "Sack", on = "cart", at = at(1.15, 2.38, 2.4, 100), scale = 0.8 },
				{ name = "Sack", on = "cart", at = at(1, 2.38, 0.5, 60), scale = 0.95 },
				{ name = "Sack", on = "cart", at = at(-0.8, 2.38, 0.2, 200), scale = 1 },
				{ name = "Barrel", on = "cart", at = at(-0.7, 2.38, -2, 0), scale = 0.8 },
				{ name = "Sack", on = "cart", at = at(0.8, 2.38, -1.6, 120), scale = 1 },
				{ id = "horse", name = "ToyHorse", on = { who = "Boy", limb = "UpperTorso" }, at = C(0, -0.08, -0.56) * A(0, rad(78), 0), scale = 0.55 },
			},
			folk = {
				{
					who = "Boy", on = "cart", at = at(0.12, 2.42, 1.7, 176),
					keys = {
						{ 0, but(HUDDLE, { Neck = { 6, 16, 0 } }) },
						{ 4, but(HUDDLE, { Neck = { 6, 16, 0 } }) },
						{ 6, but(HUDDLE, { Waist = { -10, 0, 0 }, Neck = { -4, -20, 0 } }) },
					},
					face = { { 0, "worry" } },
					reach = {
						{ side = "Right", on = { who = "Boy", limb = "UpperTorso" }, at = V(0.2, -0.2, -0.72), fingers = V(-1, 0.2, 0), palm = V(0, 0.1, 1) },
						{ side = "Left", on = { who = "Boy", limb = "UpperTorso" }, at = V(-0.2, 0.02, -0.74), fingers = V(1, 0.2, 0), palm = V(0, 0.1, 1) },
					},
					grip = { Right = 0.35, Left = 0.35 },
				},
				{ who = "Guard", at = at(4.7, 0, 0.4, 0), walk = { from = 0, to = 9, by = V(0.4, 0, -10), beat = 1.5, long = 0.7 }, keys = { { 0, STAND } } },
				{ who = "Watchman", at = at(0.3, 0, -3.6, 0), walk = { from = 0, to = 9, by = V(0.4, 0, -10), beat = 1.5, long = 0.7 }, keys = { { 0, but(STAND, { Waist = { -12, 0, 0 } }) } } },
			},
			shots = {
				{ to = 4.4 },
				-- cold, and too late to climb down
				{
					to = 8.8, ease = "float", follow = "cart",
					things = { cart = { at = at(0.4, 0, -1, 0), motion = { by = V(0.2, 0, -4.8), seconds = 4.4, shake = 0.1 } }, sack1 = false },
					folk = {
						Boy = { keys = { { 0, but(HUDDLE, { Waist = { -8, 0, 0 } }) } }, look = { { 0, V(-1.4, 3.6, 6), 0.7 }, { 1.8, V(-20, 6, 26), 0.8, 1.2 } }, face = { { 0, "worry" }, { 2.2, "sad", 1.2 } } },
						Guard = { at = at(5, 0, -4, 0), walk = { from = 0, to = 4.4, by = V(0.2, 0, -4.8), beat = 1.5, long = 0.7 } },
						Watchman = false,
					},
					keys = { K(0, V(-1, 4.9, 3.7), V(0.5, 4.85, 0.6), 34), K(1, V(-0.8, 4.95, 3.3), V(0.5, 4.95, 0.6), 31) },
					focus = { { 0, "Boy", 0.8, 0.35, 0.3 } },
				},
				-- the light of the house, smaller and smaller
				{
					to = 13.4, ease = "none", follow = "cart",
					things = { cart = { at = at(-28.6, 0, -29, 0), motion = { by = V(0.3, 0, -6.4), seconds = 4.6, shake = 0.1 } }, sack1 = false },
					folk = {
						Boy = { keys = { { 0, but(HUDDLE, { Waist = { -4, 0, 0 } }) } }, look = { { 0, V(-35, 6, 4), 0.8 } } },
						Guard = false, Watchman = false,
					},
					keys = { K(0, V(-27.2, 6, -31.4), V(-31.6, 5.4, -2), 38), K(1, V(-27.2, 6.1, -31.6), V(-31.6, 5.6, -2), 38) },
					focus = { { 0, V(-34, 6, 4), 20, 0.25, 0.2 } },
					dip = { 0, 0.8 },
				},
			},
		},
		fire = {
			set = "Winter", light = "snownight", seconds = 15.6, snow = 200,
			cam = { eye = V(31, 2.7, -28.2), eye2 = V(31.6, 2.7, -27), aim = V(34.4, 2.4, -17), fov = 42 },
			lights = {
				{ at = V(35.4, 2, -20.8), color = FIRE, range = 26, power = 2.2, flicker = 0.35, keys = { { 0, 1 }, { 4.3, 1 }, { 4.4, 0.7 }, { 9.3, 0.7 }, { 9.4, 1 }, { 30, 1 } } },
				{ at = V(35, 1.8, -24), color = FIRE, range = 7, power = 0.8, flicker = 0.35, shadows = false, shots = { 1 } },
			},
			air = {
				{ kind = "fire", on = "camp", at = V(0, 0.5, 0), scale = 3 },
				{ kind = "embers", on = "camp", at = V(0, 1.6, 0), size = V(0.8, 0.2, 0.8), rate = 18, scale = 0.62, life = NumberRange.new(2.4, 4.4), speed = NumberRange.new(2.4, 4.6), spread = 16, pull = V(0.2, 0.6, 0) },
				{ kind = "aurora", at = V(44, 150, -250), long = 640, tall = 210, many = 12, power = 1, shots = { 3 } },
				{ kind = "aurora", at = V(-10, 230, -330), long = 760, tall = 260, many = 11, power = 0.55, seed = 7, shots = { 3 } },
				{ kind = "breath", on = { who = "Boy" }, at = V(0, -0.16, -0.05), every = 2.6, late = 0.8, scale = 0.6, shots = { 2 } },
			},
			things = {
				{ id = "camp", name = "CampFire", at = at(35.9, 0, -21.4, 30), drop = true },
				{ name = "Seat", at = at(34.4, 0, -16.6, 0), drop = true, scale = 0.8 },
				{ id = "tent1", name = "Tent", at = at(40, 0, -9.5, 100), drop = true },
				{ id = "tent2", name = "Tent", at = at(28, 0, -9.5, 74), drop = true },
				{ name = "Barrel", at = at(41, 0, -16.5, 0), drop = true },
				{ name = "Sack", at = at(39.4, 0, -15, 0), drop = true },
				{ id = "horse", name = "ToyHorse", on = { who = "Boy", limb = "UpperTorso" }, at = C(0, -0.3, -0.6) * A(0, rad(78), 0), scale = 0.55 },
			},
			folk = {
				{
					who = "Father", at = at(35.1, 0, -16.8, 6),
					keys = { { 0, but(SIT, { RightShoulder = { 34, 0, 0 }, LeftShoulder = { -10, 0, -44 }, LeftElbow = { 26, 0, 0 }, Waist = { -6, 14, 0 } }) } },
					look = { { 0, "Boy", 0.75 } },
					face = { { 0, "tender" } },
					reach = {
						{ side = "Left", on = { who = "Boy", limb = "UpperTorso" }, at = V(-0.4, 0.2, 0.3), fingers = V(-0.6, -0.5, -0.5), palm = V(0.6, -0.3, -0.7) },
						{ side = "Right", at = V(35.75, 2.72, -17.9), fingers = V(-0.35, -0.2, -1), palm = V(0, -1, 0) },
					},
					grip = { Right = 0.3, Left = 0.25 },
				},
				{
					who = "Boy", at = at(33.5, 0.4, -16.8, -8),
					keys = { { 0, but(SIT, { RightShoulder = { 40, 0, 0 }, LeftShoulder = { 40, 0, 0 }, RightElbow = { 70, 0, 0 }, LeftElbow = { 70, 0, 0 }, Waist = { -8, 0, -8 } }) } },
					look = { { 0, V(35.9, 1.4, -21.4), 0.7 } },
					face = { { 0, "calm" } },
					reach = {
						{ side = "Right", on = { who = "Boy", limb = "UpperTorso" }, at = V(0.2, -0.42, -0.76), fingers = V(-1, 0.2, 0), palm = V(0, 0.1, 1) },
						{ side = "Left", on = { who = "Boy", limb = "UpperTorso" }, at = V(-0.2, -0.2, -0.78), fingers = V(1, 0.2, 0), palm = V(0, 0.1, 1) },
					},
					grip = { Right = 0.35, Left = 0.35 },
				},
			},
			shots = {
				{ to = 4.4 },
				-- he may stay, this one night
				{
					to = 9.4, ease = "float",
					folk = {
						Father = { keys = { { 0, but(SIT, { RightShoulder = { 34, 0, 0 }, Waist = { -8, 16, 0 } }) } }, look = { { 0, V(35.9, 1.4, -21.4), 0.6 }, { 1.2, "Boy", 0.8, 1 } }, face = { { 0, "grave" }, { 1.4, "smile", 1.4 } } },
						Boy = { keys = { { 0, but(SIT, { Waist = { -8, 0, -6 } }) }, { 3, but(SIT, { Waist = { -8, -6, -14 }, Neck = { 0, 0, -14 } }) } }, look = { { 0, V(35.9, 1.4, -21.4), 0.6 }, { 1.6, "Father", 0.7, 0.8 }, { 3.6, V(35.9, 3, -21.4), 0.5, 1 } }, face = { { 0, "sad" }, { 2, "smile", 1 }, { 3.8, "tender", 1 } } },
					},
					keys = { K(0, V(34.3, 2.6, -26), V(34.25, 3.6, -17), 26), K(1, V(34.15, 2.7, -25.2), V(34.2, 3.7, -17), 25) },
					focus = { { 0, "Boy", 1.4, 0.35, 0.3 } },
				},
				-- and the sky over all of it
				{
					to = 15.6, ease = "float", dip = { 0, 0.6 },
					keys = { K(0, V(33.7, 3.4, -10.4), V(34.5, 2.7, -21), 40), K(0.3, V(33.7, 3.4, -10.2), V(34.5, 3.6, -21), 42), K(1, V(33.7, 3.7, -9.6), V(34.8, 13.6, -30), 58) },
				},
			},
		},

		--==================================================================
		-- THE WAY BACK
		--==================================================================
		-- in the grey morning after: he gives the child his sword, and sends them home
		sword = {
			set = "Winter", light = "snowday", seconds = 16, snow = 260,
			cam = { eye = V(26, 3.2, -18.5), eye2 = V(26.6, 3.2, -18.2), aim = V(34, 2.3, -15.5), fov = 46 },
			air = {
				{ kind = "breath", on = { who = "Boy" }, at = V(0, -0.16, -0.05), every = 2.2, late = 0.4, scale = 0.7 },
				{ kind = "breath", on = { who = "Father" }, at = V(0, -0.2, -0.05), every = 3.6, late = 1.4, scale = 0.9, shots = { 1, 2 } },
			},
			things = {
				{ name = "Wagon", at = at(39, 0, -10, 62), drop = true },
				{ name = "Tent", at = at(45, 0, -4, 150), drop = true },
				{ id = "sword", name = "Sword", at = at(33, 2, -16, 0) },
				{ name = "Sack", at = at(38.6, 0, -15.6, 40), drop = true },
			},
			folk = {
				{
					who = "Father", at = at(34.6, -0.38, -13.4, 22),
					keys = {
						{ 0, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { 8, 0, 0 }, Neck = { -14, 6, 0 }, RightShoulder = { 34, 0, 0 }, RightElbow = { 46, 0, 0 }, LeftShoulder = { 34, 0, 0 }, LeftElbow = { 46, 0, 0 } } },
						{ 3.4, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { -8, 6, 0 }, RightShoulder = { 54, 0, 0 }, RightElbow = { 22, 0, 0 }, LeftShoulder = { 54, 0, 0 }, LeftElbow = { 22, 0, 0 } } },
					},
					look = { { 0, "Boy", 0.7 } },
					face = { { 0, "pain" }, { 2.4, "tender", 1.4 } },
					holds = { { id = "sword", how = "both", at = C(-1.5, 0.14, 0) * A(rad(90), 0, 0) } },
					grip = { Right = 0.5, Left = 0.5 },
				},
				{
					who = "Boy", at = at(32.7, 0, -17.5, -150),
					keys = {
						{ 0, but(STAND, { RightShoulder = { 14, 0, 6 }, LeftShoulder = { 14, 0, -6 }, RightElbow = { 26, 0, 0 }, LeftElbow = { 26, 0, 0 }, Waist = { -4, 0, 0 }, Neck = { -12, 0, 0 } }) },
						{ 2.6, but(STAND, { RightShoulder = { 14, 0, 6 }, LeftShoulder = { 14, 0, -6 }, RightElbow = { 26, 0, 0 }, LeftElbow = { 26, 0, 0 }, Waist = { -4, 0, 0 }, Neck = { -12, 0, 0 } }) },
						{ 5, but(STAND, { RightShoulder = { 52, 0, 0 }, LeftShoulder = { 52, 0, 0 }, RightElbow = { 24, 0, 0 }, LeftElbow = { 24, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { -10, 0, 0 } }) },
					},
					look = { { 0, "Father", 0.8 } },
					face = { { 0, "sad" } },
				},
			},
			shots = {
				{ to = 5 },
				-- he closes the small hands over it
				{
					to = 10, ease = "float",
					things = { sword = { at = lay(V(32.72, 1.74, -14.16), V(0.927, 0.02, -0.375), V(0, -1, 0)) } },
					folk = {
						Father = {
							holds = false,
							keys = { { 0, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { -6, 0, 0 }, Neck = { -8, 6, 0 }, RightShoulder = { 54, 0, 0 }, RightElbow = { 22, 0, 0 }, LeftShoulder = { 54, 0, 0 }, LeftElbow = { 22, 0, 0 } } } },
							reach = {
								{ side = "Right", on = "sword", at = V(1.7, 0, 0.09), fingers = V(0, -1, 0), palm = V(0, 0, -1) },
								{ side = "Left", on = "sword", at = V(0.4, 0.02, 0.09), fingers = V(0, -1, 0), palm = V(0, 0, -1), to = 1.6, over = 0.9 },
								{ side = "Left", on = "sword", from = 1.6, over = 1.1, at = V(-0.26, 0.05, -0.2), fingers = V(0, -1, 0.25), palm = V(0, 0.2, 1) },
							},
							grip = { Right = 0.35, Left = { { 0, 0.35 }, { 1.8, 0.2 }, { 3, 0.6 } } },
							face = { { 0, "tender" }, { 2.8, "smile", 1 } },
						},
						Boy = {
							at = at(32.3, -0.2, -15.72, -166),
							keys = { { 0, but(KNEEL, { LeftHip = { 0, 0, 0 }, LeftKnee = { -96, 0, 0 }, LeftAnkle = { -58, 0, 0 }, RightShoulder = { 50, 0, 0 }, LeftShoulder = { 50, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -10, 0, 0 } }) } },
							look = { { 0, "sword", 0.8 }, { 2.2, "Father", 0.85, 0.7 } },
							face = { { 0, "sad" }, { 2.4, "weep", 1 }, { 4, "brave", 0.8 } },
							reach = {
								{ side = "Right", on = "sword", at = V(-0.46, -0.03, -0.07), fingers = V(0.1, 1, 0.35), palm = V(0, -0.35, 1) },
								{ side = "Left", on = "sword", at = V(-0.14, -0.03, -0.07), fingers = V(-0.1, 1, 0.35), palm = V(0, -0.35, 1) },
							},
							grip = { Right = { { 0, 0.15 }, { 1.2, 0.7 } }, Left = { { 0, 0.15 }, { 1.2, 0.7 } } },
						},
					},
					keys = { K(0, V(27.6, 2.6, -15), V(33, 2.2, -14.5), 31), K(1, V(27.9, 2.75, -14.9), V(33, 2.6, -14.5), 30) },
					focus = { { 0, "sword", 0.7, 0.3, 0.3 }, { 0.35, "sword", 0.7, 0.3, 0.3 }, { 0.6, "Boy", 0.7, 0.3, 0.3 } },
				},
				-- and he goes, as he was told
				{
					to = 16, ease = "none", follow = "Boy", dip = { 0, 0.6 },
					things = { sword = { on = { who = "Boy", limb = "UpperTorso" }, at = lay(V(0.4, -0.06, -0.5), V(0.1, 0.8, 0.59), V(0, -0.59, 0.8)) } },
					folk = {
						Father = {
							keys = {
								{ 0, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { 0, 0, 0 }, RightShoulder = { 92, 0, 0 }, RightElbow = { 24, 0, 0 }, LeftShoulder = { 24, 0, 0 }, LeftElbow = { 40, 0, 0 } } },
								{ 2.4, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { 0, 0, 0 }, RightShoulder = { 92, 0, 0 }, RightElbow = { 24, 0, 0 }, LeftShoulder = { 24, 0, 0 }, LeftElbow = { 40, 0, 0 } } },
								{ 4.4, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { -34, 0, 0 }, RightShoulder = { 30, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftShoulder = { 24, 0, 0 }, LeftElbow = { 40, 0, 0 } } },
							},
							holds = false, look = { { 0, "Boy", 0.8 }, { 3, "Boy", 0.05, 1.2 } }, face = { { 0, "tender" } },
						},
						Boy = {
							at = at(31.6, 0, -19.2, 26.8), walk = { from = 0, to = 6, by = V(-2.4, 0, -4.8), beat = 1.8, long = 0.7 },
							keys = { { 0, but(STAND, { Waist = { -14, 0, 0 } }) } },
							look = { { 0, V(27, 2.6, -30), 0.6 } },
							face = { { 0, "weep" }, { 3, "brave", 1.4 } },
							reach = {
								{ side = "Right", on = "sword", at = V(-0.2, -0.08, 0.04), fingers = V(0, 0.25, -1), palm = V(0, 1, 0.2) },
								{ side = "Left", on = "sword", at = V(-0.52, 0.08, 0.04), fingers = V(0, -0.25, -1), palm = V(0, -1, 0.2) },
							},
							grip = { Right = 0.8, Left = 0.8 },
						},
					},
					keys = { K(0, V(27.7, 2.9, -21.5), V(31.45, 3.35, -18.2), 34), K(1, V(27.3, 2.9, -21.8), V(31.4, 3.45, -18.3), 34) },
					focus = { { 0, "Boy", 0.8, 0.3, 0.3 } },
				},
			},
		},
		winters = {
			set = "Winter", light = "snowdusk", seconds = 18.6, snow = 420,
			cam = { eye = V(-3.4, 3, 26), eye2 = V(-3.2, 3.3, 23.6), aim = V(1.4, 5, -10), fov = 46 },
			lights = {
				{ at = V(-31.4, 7, 5.4), color = CANDLE, range = 26, power = 1.7, flicker = 0.1, shots = { 5 } },
				{ at = V(-36.5, 6, 7.4), color = CANDLE, range = 22, power = 1.2, flicker = 0.1, shadows = false, shots = { 5 } },
				{ at = V(-7, 8, -41), color = MOON, range = 14, power = 0.35, shadows = false, shots = { 5 } },
			},
			air = {
				{ kind = "motes", at = V(0, 3.4, 4), size = V(12, 5, 16), rate = 14, shots = { 3 } },
				{ kind = "leaves", at = V(3, 7, 2), size = V(16, 5, 24), rate = 12, scale = 0.7, shots = { 4 } },
				{ kind = "breath", on = { who = "Boy" }, at = V(0, -0.16, -0.05), every = 1.8, late = 0.3, scale = 0.7, shots = { 2 } },
			},
			things = {
				{ id = "trunk", name = "Trunk", at = at(0, -60, 0, 0), shots = { 2, 3, 4 } },
				{ id = "sword1", name = "Sword", on = { who = "Boy", limb = "LowerTorso" }, at = C(0.5, 0.42, -0.25) * A(0, rad(-90), 0) * A(0, 0, rad(-29)), shots = { 2 } },
				{ id = "sword2", name = "Sword", on = { who = "Youth", limb = "UpperTorso" }, at = C(0.62, 0.72, 0.46) * A(0, 0, rad(-128)), shots = { 3 } },
				{ id = "sword3", name = "Sword", on = { who = "Wanderer", limb = "UpperTorso" }, at = C(0.8, 0.9, 0.62) * A(0, 0, rad(-124)), shots = { 1, 4, 5 } },
			},
			folk = {
				{ who = "Wanderer", at = at(0.2, 0, 14, 0), shots = { 1, 4, 5 }, walk = { from = 0, to = 9.5, by = V(0.6, 0, -13), beat = 1.35, long = 0.7 }, keys = { { 0, but(STAND, { Waist = { -9, 0, 0 }, Neck = { -6, 0, 0 } }) } }, face = { { 0, "grave" } } },
				{ who = "Boy", at = at(0.5, 0, 8, 0), shots = { 2 }, keys = { { 0, but(STAND, { Waist = { -14, 0, 0 } }) } }, face = { { 0, "brave" } } },
				{ who = "Youth", at = at(0.5, 0, 8, 0), shots = { 3 }, keys = { { 0, STAND } }, face = { { 0, "calm" } } },
			},
			shots = {
				{ to = 4 },
				-- behind every tree a year, and he is taller
				{
					to = 7.4, ease = "none", follow = "Boy",
					things = { trunk = { keys = trunk(V(-7, 3.2, 7.7), 4.4, 3.4, false, true) } },
					folk = { Boy = { walk = { from = 0, to = 3.4, by = V(0, 0, -4.4), beat = 1.9, long = 0.72 }, reach = {
						{ side = "Right", on = "sword1", at = V(-0.12, 0, 0.06), fingers = V(0, -0.6, -0.8), palm = V(0, 0.6, -0.8) },
						{ side = "Left", on = "sword1", at = V(-0.5, 0, 0.06), fingers = V(0.4, -0.5, 0.8), palm = V(0, -0.8, -0.5) },
					}, grip = { Right = 0.8, Left = 0.8 } } },
					keys = { K(0, V(-7, 3.2, 7.7), V(0.5, 3, 7.4), 44), K(1, V(-7, 3.2, 7.7), V(0.5, 3, 7.4), 44) },
					focus = { { 0, "Boy", 1.4, 0.2, 0.3 } },
				},
				{
					to = 10.4, ease = "none", follow = "Youth", light = "spring", season = "spring", snow = false,
					things = { trunk = { keys = trunk(V(-7, 3.2, 7.7), 4.8, 3, true, true, 0.15) } },
					folk = { Youth = { walk = { from = 0, to = 3, by = V(0, 0, -4.8), beat = 1.75, long = 0.8 }, look = { { 0, V(-1, 5, -20), 0.6 } } } },
					keys = { K(0, V(-7, 3.2, 7.7), V(0.5, 3.1, 7.4), 44), K(1, V(-7, 3.2, 7.7), V(0.5, 3.1, 7.4), 44) },
					focus = { { 0, "Youth", 1.4, 0.2, 0.3 } },
				},
				{
					to = 13.4, ease = "none", follow = "Wanderer", light = "autumn", season = "autumn", snow = false,
					things = { trunk = { keys = trunk(V(-7, 3.2, 7.7), 5.4, 3, true, true, 0.3) } },
					folk = { Wanderer = { at = at(0.5, 0, 8, 0), walk = { from = 0, to = 3, by = V(0, 0, -5.4), beat = 1.6, long = 0.85 }, keys = { { 0, but(STAND, { Waist = { -4, 0, 0 }, Neck = { -4, 0, 0 } }) } }, face = { { 0, "calm" } } } },
					keys = { K(0, V(-7, 3.2, 7.7), V(0.5, 3.4, 7.4), 46), K(1, V(-7, 3.2, 7.7), V(0.5, 3.4, 7.4), 46) },
					focus = { { 0, "Wanderer", 1.6, 0.2, 0.3 } },
				},
				-- and then, far off, a light
				{
					to = 18.6, ease = "float", light = "snownight", black = { 0, 0.7, 0.6 },
					folk = { Wanderer = { at = at(-13.4, 0, -36.5, 151), walk = { from = 0, to = 2.4, by = V(-1.6, 0, 3), beat = 1.35, long = 0.7 }, keys = { { 0, but(STAND, { Waist = { -14, 0, 0 }, Neck = { -20, 0, 0 } }) }, { 2.4, but(STAND, { Waist = { -14, 0, 0 }, Neck = { -20, 0, 0 } }) }, { 3.8, but(STAND, { Waist = { 0, 0, 0 }, Neck = { 6, 0, 0 } }) } } } },
					keys = { K(0, V(-8.6, 4.8, -44), V(-23, 6, -12), 38), K(1, V(-9.4, 5, -42), V(-24, 6.2, -12), 34) },
					focus = { { 0, "Wanderer", 3, 0.2, 0.2 }, { 0.55, "Wanderer", 3, 0.2, 0.2 }, { 0.85, V(-31.5, 6, 3), 20, 0.2, 0.2 } },
				},
			},
		},
		light = {
			set = "Winter", light = "snownight", seconds = 20, snow = 200,
			cam = { eye = V(-22.4, 4.3, -16.4), eye2 = V(-23.6, 4.5, -14.2), aim = V(-31.2, 5, 2.4), fov = 44 },
			lights = {
				{ at = V(-31.4, 7, 4.4), color = CANDLE, range = 20, power = 1.7, flicker = 0.12, shots = { 1 } },
				{ at = V(-31.6, 6.6, 1.4), color = CANDLE, range = 13, power = 0.7, flicker = 0.12, shadows = false, shots = { 1 } },
				{ at = V(-24, 9, -13), color = MOON, range = 26, power = 0.55, shadows = false, shots = { 1 } },
				{ at = V(-35.6, 5.6, 9.6), color = CANDLE, range = 20, power = 1.05, flicker = 0.12, shots = { 2 } },
				{ at = V(-37.4, 6.4, 10.4), color = Color3.fromRGB(255, 206, 150), range = 20, power = 1.3, flicker = 0.08, shots = { 3 } },
				{ at = V(-31, 7, 11.5), color = CANDLE, range = 16, power = 0.6, shadows = false, shots = { 3 } },
				{ at = V(-34, 6.8, 10.8), color = CANDLE, range = 16, power = 1.25, flicker = 0.12, shadows = false, shots = { 4 } },
				{ at = V(-39, 8, -2), color = MOON, range = 18, power = 0.8, shadows = false, shots = { 2, 3 } },
			},
			air = {
				{ kind = "candle", on = "candle", at = V(0, 0.93, 0), shots = { 2, 3, 4 } },
				{ kind = "motes", at = V(-36.4, 5.4, 8.4), size = V(6, 4, 5), shots = { 3, 4 } },
				{ kind = "snow", at = V(-37, 8, -23), size = V(44, 18, 38), rate = 220, near = 0, wind = V(0.3, 0, -0.1), shots = { 2, 3, 4 } },
				{ kind = "breath", on = { who = "Wanderer" }, at = V(0, -0.2, -0.05), every = 2.8, late = 0.6, scale = 1, shots = { 2 } },
			},
			things = {
				{ name = "Candlestick", at = at(-31.6, 5.75, 3.9, 0), scale = 0.8, shots = { 1 } },
				{ id = "box", name = "Box", at = at(-35.6, 1.5, 9, 12), scale = 0.9, shots = { 2, 3, 4 } },
				{ id = "candle", name = "WaxCandle", at = at(-35.6, 3.4, 9, 0), shots = { 2, 3, 4 } },
				{ id = "horse", name = "ToyHorse", at = at(-36.2, 3.9, 9.1, 60), scale = 0.55, shots = { 2, 3, 4 } },
			},
			folk = {
				{ who = "Wanderer", at = at(-29.2, 0, -7.6, 166), walk = { from = 2.6, to = 7, by = V(-1, 0, 4.4), beat = 1.1, long = 0.45 }, keys = { { 0, but(STAND, { Neck = { 6, 0, 0 } }) } }, face = { { 0, "awe" } } },
				{ who = "Mother", at = at(-31, 1.5, 5.8, 6), shots = { 1, 3 }, keys = { { 0, but(STAND, { RightShoulder = { 30, 20, 0 }, RightElbow = { 80, 0, 0 } }) } }, face = { { 0, "tender" } } },
				{ who = "Boy", at = at(-36.8, 1.5, 3.6, 180), shots = { 3 }, keys = { { 0, STAND } }, face = { { 0, "glad" } } },
			},
			shots = {
				{ to = 5 },
				-- he stands at the door
				{
					to = 9.6, ease = "float", snow = false,
					folk = { Wanderer = {
						at = at(-36.7, 0.1, -1.6, 180), walk = { from = 0, to = 2.4, by = V(0, 1.4, 4.2), beat = 1.2, long = 0.5 },
						keys = { { 0, but(STAND, { Neck = { -4, 0, 0 } }) } },
						look = { { 0, V(-36, 5, 9), 0.6 }, { 2.6, "candle", 0.7, 1 } },
						face = { { 0, "worry" }, { 2.4, "awe", 1.4 } },
					} },
					keys = { K(0, V(-35.1, 5.1, 11.4), V(-36.4, 6, 3), 33), K(1, V(-35.2, 5.2, 11), V(-36.5, 6.3, 3), 30) },
					focus = { { 0, "candle", 0.6, 0.2, 0.35 }, { 0.3, "candle", 0.6, 0.2, 0.35 }, { 0.6, "Wanderer", 0.8, 0.3, 0.35 } },
				},
				-- it was only yesterday
				{
					to = 14, ease = "float", snow = false, tone = { Saturation = -0.12, TintColor = Color3.fromRGB(255, 240, 214), Contrast = 0.02 },
					things = { box = { at = at(-39.2, 1.5, 10.2, 20) }, candle = { at = at(-39.2, 3.4, 10.2, 0) }, horse = false },
					folk = {
						Wanderer = { at = at(-36.7, 1.5, 4.3, 184), walk = false, keys = { { 0, but(STAND, { Neck = { -4, 0, 0 } }) } }, look = { { 0, "Boy", 0.7 } }, face = { { 0, "awe" }, { 1.8, "weep", 1.6 } } },
						Mother = {
							at = at(-35.9, 1.42, 9.5, 10),
							keys = { { 0, but(KNEEL, { RightShoulder = { 66, 26, 0 }, LeftShoulder = { 66, -26, 0 }, RightElbow = { 18, 0, 0 }, LeftElbow = { 18, 0, 0 } }) }, { 1.3, but(KNEEL, { RightShoulder = { 66, 26, 0 }, LeftShoulder = { 66, -26, 0 }, RightElbow = { 18, 0, 0 }, LeftElbow = { 18, 0, 0 } }) }, { 2.2, but(KNEEL, { RightShoulder = { 66, 6, 0 }, LeftShoulder = { 66, -6, 0 }, RightElbow = { 50, 0, 0 }, LeftElbow = { 50, 0, 0 }, Waist = { -10, 0, 0 } }) } },
							look = { { 0, "Boy", 0.8 } }, face = { { 0, "glad" }, { 2, "closed", 0.8 } },
							reach = { { side = "Right", from = 1.4, over = 0.7, on = { who = "Boy", limb = "UpperTorso" }, at = V(-0.2, 0.1, 0.42), fingers = V(1, 0.3, 0), palm = V(0, 0, -1) }, { side = "Left", from = 1.4, over = 0.7, on = { who = "Boy", limb = "Head" }, at = V(0.1, 0, 0.42), fingers = V(-0.6, 0.8, 0), palm = V(0, 0, -1) } },
						},
						Boy = {
							at = at(-37.3, 1.5, 5, 166), walk = { from = 0, to = 1.5, by = V(1, 0, 3.2), beat = 3.2, long = 1 },
							keys = { { 0, but(STAND, { RightShoulder = { 60, 20, 0 }, LeftShoulder = { 60, -20, 0 } }) }, { 1.7, but(STAND, { RightShoulder = { 84, 0, 0 }, LeftShoulder = { 84, 0, 0 }, RightElbow = { 30, 0, 0 }, LeftElbow = { 30, 0, 0 }, Waist = { -8, 0, 0 } }) } },
							look = { { 0, "Mother", 0.7 } },
						},
					},
					keys = { K(0, V(-29.4, 5.4, 12.4), V(-36.4, 5.1, 7.2), 42), K(1, V(-30.4, 5.3, 12), V(-36.4, 5.1, 7.3), 38) },
					focus = { { 0, "Boy", 1.4, 0.25, 0.2 }, { 0.6, "Boy", 1.4, 0.25, 0.2 }, { 0.85, "Wanderer", 1.2, 0.2, 0.25 } },
				},
				-- the horse his father made
				{
					to = 20, ease = "float", dip = { 0, 1 }, snow = false,
					folk = { Wanderer = {
						at = at(-36.7, 1.5, 6.6, 196), walk = false,
						keys = { { 0, but(STAND, { Waist = { -8, 0, 0 } }) }, { 4, but(STAND, { Waist = { -2, 0, 0 } }) } },
						look = { { 0, "horse", 0.8 }, { 3.6, V(-34.4, 6.9, 12), 0.75, 1.4 } },
						face = { { 0, "sad" }, { 1.6, "weep", 1.4 }, { 3.8, "smile", 1.4 } },
						holds = { { id = "horse", how = "both", at = C(0, 0.36, -0.16) * A(0, rad(96), 0) } },
						reach = { { side = "Right", keys = { { 0, C(-36.98, 4.95, 7.9) }, { 2.8, C(-36.98, 4.95, 7.9) }, { 4.6, C(-36.98, 5.6, 7.8) } }, fingers = V(0.5, 0.1, 0.85), palm = V(0.3, 1, 0) }, { side = "Left", keys = { { 0, C(-36.26, 4.95, 8.1) }, { 2.8, C(-36.26, 4.95, 8.1) }, { 4.6, C(-36.26, 5.6, 8) } }, fingers = V(-0.6, 0.1, 0.8), palm = V(-0.3, 1, 0) } },
						grip = { Right = 0.35, Left = 0.35 },
					} },
					keys = { K(0, V(-35.1, 5.7, 10.2), V(-36.6, 5.35, 8.1), 32), K(0.35, V(-35.1, 5.8, 10.3), V(-36.6, 5.55, 8.1), 32), K(0.55, V(-35.1, 6, 10.4), V(-36.6, 5.9, 7.9), 33), K(1, V(-35, 6.6, 10.9), V(-36.75, 6.95, 7.2), 35) },
					focus = { { 0, "horse", 0.5, 0.3, 0.3 }, { 0.4, "horse", 0.5, 0.3, 0.3 }, { 0.7, "Wanderer", 0.6, 0.3, 0.3 } },
				},
			},
		},
	} :: { [string]: any },
}

return AlbumFilm
