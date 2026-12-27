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

local CANDLE = Color3.fromRGB(255, 196, 134)
local FIRE = Color3.fromRGB(255, 164, 92)
local MOON = Color3.fromRGB(130, 164, 232)

local WIND = "rbxassetid://9125742262" -- a far wind, PSE
local FIRESOUND = "rbxassetid://86364224123797" -- our own (tools/sounds/blaze.js)
local BELL = "rbxassetid://98776183972329" -- our own (tools/sounds/bell.js)
local WHEELS = "rbxassetid://9112778661" -- an old wagon, PSE

local AlbumFilm = {
	-- what each kind of body needs under every pose, to stand with its arms down
	Rest = {
		plain = {},
		king = {},
		spread = { RightShoulder = { -6, 0, -44 }, LeftShoulder = { -6, 0, 44 }, RightElbow = { -20, 0, 0 }, LeftElbow = { -20, 0, 0 } },
	},
	Flake = "rbxassetid://114024852373010",
	-- the song of the album (tools/sounds/lullaby.js): the lute, and a voice that hums it at the very end
	Music = { lute = "rbxassetid://82326405271273", luteVolume = 0.5, hum = "rbxassetid://138785903528862", humVolume = 0.5 },
	Last = "A candle in the window, for forty years.", -- under the last words of the whole story
	-- what each picture is heard as. Without `at`: all through it. With `at`: once, at that second.
	Heard = {
		supper = { { id = FIRESOUND, volume = 0.1, speed = 1.2 } },
		horse = { { id = FIRESOUND, volume = 0.1, speed = 1.2 } },
		song = { { id = WIND, volume = 0.16, speed = 0.7 } },
		well = { { id = WIND, volume = 0.3, speed = 0.45 } },
		bells = { { id = BELL, at = 0.4, volume = 0.4, speed = 1.1 }, { id = BELL, at = 3.2, volume = 0.45, speed = 1.1 }, { id = BELL, at = 6, volume = 0.5, speed = 1.1 } },
		goodbye = { { id = WIND, volume = 0.4 } },
		wagon = { { id = WIND, volume = 0.45 }, { id = WHEELS, volume = 0.3, speed = 0.8 } },
		fire = { { id = WIND, volume = 0.35 }, { id = FIRESOUND, volume = 0.16, speed = 1.1 } },
		sword = { { id = WIND, volume = 0.4 } },
		winters = { { id = WIND, volume = 0.6, speed = 1.1 } },
		light = { { id = WIND, volume = 0.22, speed = 0.8 } },
	} :: { [string]: { { id: string, volume: number, speed: number?, at: number? } } },
	Skies = { overcast = { side = "rbxassetid://101447904058823", up = "rbxassetid://80951134151379" } },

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
			Sky = "overcast",
			Lighting = {
				ClockTime = 17.3, GeographicLatitude = 58, Brightness = 1.8, ExposureCompensation = -0.05,
				Ambient = Color3.fromRGB(70, 70, 84), OutdoorAmbient = Color3.fromRGB(104, 106, 128),
				ColorShift_Top = Color3.fromRGB(40, 20, 0), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.5, GlobalShadows = true,
			},
			Air = { Density = 0.44, Offset = 0.05, Color = Color3.fromRGB(206, 184, 172), Decay = Color3.fromRGB(150, 126, 128), Glare = 0.2, Haze = 2.2 },
			Tone = { Brightness = 0, Contrast = 0.1, Saturation = -0.1, TintColor = Color3.fromRGB(255, 244, 236) },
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
		snownight = {
			Lighting = {
				ClockTime = 1.4, GeographicLatitude = 58, Brightness = 2.2, ExposureCompensation = 0.35,
				Ambient = Color3.fromRGB(34, 42, 60), OutdoorAmbient = Color3.fromRGB(58, 72, 104),
				ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
				EnvironmentDiffuseScale = 0.25, EnvironmentSpecularScale = 0.2, ShadowSoftness = 0.4, GlobalShadows = true,
			},
			Air = { Density = 0.4, Offset = 0.05, Color = Color3.fromRGB(84, 100, 134), Decay = Color3.fromRGB(40, 50, 74), Glare = 0, Haze = 1.8 },
			Tone = { Brightness = 0, Contrast = 0.1, Saturation = -0.12, TintColor = Color3.fromRGB(226, 236, 255) },
			Bloom = { Intensity = 0.55, Size = 30, Threshold = 1.2 },
		},
	},

	Pictures = {
		--==================================================================
		-- HOME
		--==================================================================
		-- the table in the evening: Father breaks the bread and gives the first piece to the child
		supper = {
			set = "Home", light = "room", seconds = 9,
			cam = { eye = V(-4.7, 4.6, -3.4), eye2 = V(-3, 4.3, -2.7), aim = V(3.4, 2.7, 0.9), fov = 42 },
			lights = {
				{ at = V(2.2, 4, 0), color = CANDLE, range = 20, power = 1.5, flicker = 0.2 },
				{ at = V(-3.5, 6.5, -4), color = CANDLE, range = 16, power = 0.35, shadows = false },
			},
			things = {
				{ name = "Table", at = at(2.6, 0, 0, 0), scale = 0.92 },
				{ name = "Bench", at = at(2.2, 0, 2.9, 0), scale = 0.8 },
				{ name = "Bench", at = at(6.6, 0, 0.2, 90), scale = 0.8 },
				{ name = "TableCandle", at = at(2.2, 2.4, -0.2, 30) },
				{ name = "Jug", at = at(3.4, 2.4, -0.9, 70) },
				{ name = "BreadBasket", at = at(5, 2.4, -0.8, 20), scale = 0.55 },
				{ name = "Bowl", at = at(1.1, 2.4, 0.8, 0), scale = 0.8 },
				{ name = "Bowl", at = at(3.4, 2.4, 0.8, 0), scale = 0.7 },
				{ name = "Goblet", at = at(4.6, 2.4, -0.7, 0) },
				{ name = "Barrel", at = at(8.4, 0, 4.4, 0) },
				{ id = "loaf", name = "Loaf", at = at(4.6, 2.4, 0.2, 0), scale = 0.9 },
			},
			folk = {
				{
					who = "Father", at = at(6.5, 0, 0.2, 90),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 42, 10, 0 }, LeftShoulder = { 44, -10, 0 }, RightElbow = { 52, 0, 0 }, LeftElbow = { 50, 0, 0 }, Waist = { -8, 6, 0 }, Neck = { -6, 22, 0 } }) },
						{ 2, but(SIT, { RightShoulder = { 42, 10, 0 }, LeftShoulder = { 44, -10, 0 }, RightElbow = { 52, 0, 0 }, LeftElbow = { 50, 0, 0 }, Waist = { -8, 6, 0 }, Neck = { -6, 22, 0 } }) },
						{ 4, but(SIT, { RightShoulder = { 34, 10, 0 }, LeftShoulder = { 74, 6, 10 }, RightElbow = { 56, 0, 0 }, LeftElbow = { 16, 0, 0 }, Waist = { -14, 26, 0 }, Neck = { 0, 26, 0 } }) },
					},
				},
				{
					who = "Mother", at = at(0.9, 0, 2.8, 0),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 34, -14, 0 }, LeftShoulder = { 34, 14, 0 }, RightElbow = { 66, 0, 0 }, LeftElbow = { 66, 0, 0 }, Neck = { -4, -30, 0 } }) },
						{ 3, but(SIT, { RightShoulder = { 34, -14, 0 }, LeftShoulder = { 34, 14, 0 }, RightElbow = { 66, 0, 0 }, LeftElbow = { 66, 0, 0 }, Neck = { -4, -30, 0 } }) },
						{ 6, but(SIT, { RightShoulder = { 40, -20, 0 }, LeftShoulder = { 34, 14, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 66, 0, 0 }, Waist = { 0, -14, 0 }, Neck = { -12, -34, 0 } }) },
					},
				},
				{
					who = "Boy", at = at(3.5, 0.62, 2.7, 0),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 40, 0, 0 }, LeftShoulder = { 40, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Neck = { 4, -46, 0 }, RightKnee = { -70, 0, 0 }, LeftKnee = { -86, 0, 0 } }) },
						{ 2.6, but(SIT, { RightShoulder = { 40, 0, 0 }, LeftShoulder = { 40, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Neck = { 4, -46, 0 }, RightKnee = { -90, 0, 0 }, LeftKnee = { -70, 0, 0 } }) },
						{ 4.4, but(SIT, { RightShoulder = { 72, -20, 0 }, LeftShoulder = { 60, -10, 0 }, RightElbow = { 14, 0, 0 }, LeftElbow = { 30, 0, 0 }, Waist = { -6, -24, 0 }, Neck = { 8, -30, 0 }, RightKnee = { -72, 0, 0 }, LeftKnee = { -88, 0, 0 } }) },
					},
				},
			},
		},
		-- one winter's work in his hands
		horse = {
			set = "Home", light = "room", seconds = 9,
			cam = { eye = V(-0.4, 3.3, -5.4), eye2 = V(0.1, 3.1, -4.2), aim = V(0.2, 2.8, 1), fov = 47 },
			lights = {
				{ at = V(4.6, 2.2, -2.4), color = FIRE, range = 22, power = 1.5, flicker = 0.3 },
				{ at = V(-4, 6, -3), color = CANDLE, range = 14, power = 0.3, shadows = false },
			},
			things = {
				{ id = "horse", name = "ToyHorse", at = at(0, 2.6, 0.5, 0), scale = 0.85 },
				{ name = "Chair", at = at(5.6, 0, 3.6, 40) },
				{ name = "Barrel", at = at(8.4, 0, 4.4, 0) },
			},
			folk = {
				{
					who = "Father", at = at(1.9, 0, 0.6, 90),
					keys = {
						{ 0, but(KNEEL, { RightShoulder = { 52, 8, 0 }, RightElbow = { 34, 0, 0 }, LeftShoulder = { 52, -8, 0 }, LeftElbow = { 34, 0, 0 }, Waist = { -10, 0, 0 }, Neck = { -4, 0, 0 } }) },
						{ 3.4, but(KNEEL, { RightShoulder = { 62, 8, 0 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 62, -8, 0 }, LeftElbow = { 14, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { -2, 0, 0 } }) },
						{ 6.4, but(KNEEL, { RightShoulder = { 62, 8, 0 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 62, -8, 0 }, LeftElbow = { 14, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { 0, 0, 0 } }) },
					},
					holds = { { id = "horse", how = "both", at = C(0, 0.42, -0.35) * A(0, rad(180), 0) } },
				},
				{
					who = "Boy", at = at(-1.4, 0, 0.6, -90),
					keys = {
						{ 0, but(STAND, { RightShoulder = { 20, 0, 0 }, LeftShoulder = { 24, 0, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 }, Neck = { 0, 0, 0 } }) },
						{ 1.4, but(STAND, { RightShoulder = { 20, 0, 0 }, LeftShoulder = { 24, 0, 0 }, RightElbow = { 60, 0, 0 }, LeftElbow = { 60, 0, 0 }, Neck = { 0, 0, 0 } }) },
						{ 3.4, but(STAND, { RightShoulder = { 66, 6, 0 }, LeftShoulder = { 66, -6, 0 }, RightElbow = { 14, 0, 0 }, LeftElbow = { 14, 0, 0 }, Waist = { -6, 0, 0 }, Neck = { -8, 0, 0 } }) },
						{ 6, but(STAND, { RightShoulder = { 66, 6, 0 }, LeftShoulder = { 66, -6, 0 }, RightElbow = { 14, 0, 0 }, LeftElbow = { 14, 0, 0 }, Waist = { -6, 0, 0 }, Neck = { 14, 0, 0 } }) },
					},
				},
				{
					who = "Mother", at = at(4.4, 0, 4.2, 40),
					keys = { { 0, but(STAND, { RightShoulder = { 24, 22, 0 }, LeftShoulder = { 24, -22, 0 }, RightElbow = { 78, 0, 0 }, LeftElbow = { 78, 0, 0 }, Neck = { -10, 6, 0 } }) } },
				},
			},
		},
		-- she sings until the child sleeps
		song = {
			set = "Home", light = "room", seconds = 9.5,
			cam = { eye = V(-5.6, 5.4, -4.2), eye2 = V(-5.7, 4.7, -2), aim = V(-5.7, 2.5, 3.4), fov = 44 },
			lights = {
				{ at = V(-8.9, 3.5, 4.9), color = CANDLE, range = 18, power = 1.5, flicker = 0.18 },
				{ at = V(-1.5, 6, -1.5), color = CANDLE, range = 16, power = 0.45, shadows = false },
				{ at = V(2, 6.5, -3), color = MOON, range = 20, power = 0.35, shadows = false },
			},
			things = {
				{ name = "Box", at = at(-9, 0, 5, 10), scale = 0.9 },
				{ name = "TableCandle", at = at(-9, 1.9, 5, 0) },
				{ name = "Seat", at = at(-3.5, 0, 3, 90), scale = 0.7 },
				{ name = "Blanket", at = at(-6.5, 2.1, 0.95, 90), scale = 1.12 },
				{ name = "Blanket", at = at(-6.55, 1.74, 0.95, 90), scale = 1.22 },
				{ name = "ToyHorse", at = at(-9, 2.35, 3.9, 200), scale = 0.75 },
			},
			folk = {
				{
					who = "Boy", at = at(-6.4, 1.3, 2.15, 0),
					keys = { { 0, { Root = { 84, 0, 0 }, RightShoulder = { -4, 0, 0 }, LeftShoulder = { -4, 0, 0 }, RightElbow = { 0, 0, 0 }, LeftElbow = { 0, 0, 0 }, RightAnkle = { -40, 0, 0 }, LeftAnkle = { -40, 0, 0 }, Neck = { -8, -34, 0 } } } },
				},
				{
					who = "Mother", at = at(-3.6, 0, 3.2, 84),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 30, 0, 0 }, LeftShoulder = { 44, 0, 0 }, RightElbow = { 50, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -16, -14, 0 }, Neck = { -14, -10, 0 } }) },
						{ 3, but(SIT, { RightShoulder = { 58, 0, 0 }, LeftShoulder = { 44, 0, 0 }, RightElbow = { 26, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -22, -18, 0 }, Neck = { -14, -10, 0 } }) },
						{ 6, but(SIT, { RightShoulder = { 50, 0, 0 }, LeftShoulder = { 44, 0, 0 }, RightElbow = { 34, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -20, -16, 0 }, Neck = { -18, -10, 0 } }) },
					},
				},
			},
		},

		--==================================================================
		-- THE KING
		--==================================================================
		-- the chapel: the child is before the King, Father on his knee behind
		king = {
			set = "Chapel", light = "chapel", seconds = 9,
			cam = { eye = V(-6.2, 4.4, -4.2), eye2 = V(-4.6, 4.3, -3), aim = V(1.5, 3.9, 2), fov = 46 },
			lights = {
				{ at = V(0, 6, 9), color = CANDLE, range = 26, power = 1.3, flicker = 0.12 },
				{ at = V(-7, 8, -2), color = Color3.fromRGB(206, 214, 240), range = 24, power = 0.8, shadows = false },
				{ at = V(-4, 6, -5), color = Color3.fromRGB(255, 236, 214), range = 22, power = 0.9, shadows = false },
			},
			things = {},
			folk = {
				{
					who = "King", at = at(0.9, 0.6, 3.4, 12),
					keys = {
						{ 0, but(STAND, { RightShoulder = { 18, 0, 0 }, RightElbow = { 40, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { -18, 0, 0 } }) },
						{ 1.4, but(STAND, { RightShoulder = { 18, 0, 0 }, RightElbow = { 40, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { -18, 0, 0 } }) },
						{ 4, but(STAND, { RightShoulder = { 46, 6, 0 }, RightElbow = { 20, 0, 0 }, Waist = { -24, 0, 0 }, Neck = { -16, 0, 0 } }) },
					},
				},
				{
					who = "Boy", at = at(0.2, 0.6, 0.7, 192),
					keys = { { 0, but(STAND, { RightShoulder = { 14, 20, 0 }, LeftShoulder = { 14, -20, 0 }, RightElbow = { 70, 0, 0 }, LeftElbow = { 70, 0, 0 }, Neck = { 22, 0, 0 } }) } },
				},
				{
					who = "Father", at = at(3.4, 0.6, -1.6, 200),
					keys = { { 0, but(KNEEL, { LeftShoulder = { 40, 0, 0 }, LeftElbow = { 50, 0, 0 }, Waist = { -14, 0, 0 }, Neck = { -24, 0, 0 } }) } },
				},
			},
		},
		-- nobody was meant to see him go
		well = {
			set = "Deep", light = "deep", seconds = 9,
			cam = { eye = V(6.2, 2.4, 27.5), eye2 = V(4.6, 3.6, 24), aim = V(-0.6, 5.4, 0), fov = 52 },
			lights = {
				{ at = V(0, 5.5, 0), color = Color3.fromRGB(96, 176, 236), range = 40, power = 2.4, flicker = 0.12 },
				{ at = V(-9, 11, 13), color = Color3.fromRGB(110, 150, 210), range = 32, power = 0.5, shadows = false },
				{ at = V(5, 6, 26), color = Color3.fromRGB(150, 160, 190), range = 22, power = 0.7, shadows = false },
			},
			folk = {
				{ who = "King", at = at(0.4, 0, 18.5, 0), walk = { from = 0, to = 8, by = V(0, 0, -5.2), beat = 1.15, long = 0.5 }, keys = { { 0, but(STAND, { Neck = { -10, 0, 0 } }) } } },
			},
		},
		-- the night every soldier was called
		bells = {
			set = "Home", light = "nightroom", seconds = 9,
			cam = { eye = V(5.6, 4.7, 1.9), eye2 = V(3.6, 4.4, 1.3), aim = V(-4.6, 3.2, -1.7), fov = 57 },
			lights = {
				{ at = V(-12.5, 6, -13), color = MOON, range = 40, power = 3.2 },
				{ at = V(-14, 5, -9.4), color = FIRE, range = 18, power = 1.1, flicker = 0.35, shadows = false },
				{ at = V(2.4, 5, -1.6), color = CANDLE, range = 18, power = 1, flicker = 0.25 },
			},
			things = { { id = "spear", name = "Spear", at = at(-3, 0, -3, 0), scale = 0.9 } },
			folk = {
				{
					who = "Father", at = at(-3.7, 0, -2, -148),
					keys = {
						{ 0, but(STAND, { LeftShoulder = { 14, 0, -20 }, LeftElbow = { 60, 0, 0 }, RightShoulder = { 30, 0, 0 }, RightElbow = { 30, 0, 0 }, Neck = { -8, 0, 0 } }) },
						{ 4.4, but(STAND, { LeftShoulder = { 14, 0, -20 }, LeftElbow = { 60, 0, 0 }, RightShoulder = { 30, 0, 0 }, RightElbow = { 30, 0, 0 }, Neck = { -8, 0, 0 } }) },
						{ 6, but(STAND, { LeftShoulder = { 14, 0, -20 }, LeftElbow = { 60, 0, 0 }, Neck = { -4, 0, 0 } }) },
					},
					turns = { { 0, 0 }, { 4.4, 0 }, { 6, -158 } },
					walk = { from = 5.8, to = 9, by = V(-3.4, 0, -4.6), beat = 1.8, long = 0.8 },
					holds = { { id = "spear", limb = "LeftHand", how = "upright", at = C(0, -3.9, 0) } },
				},
				{
					who = "Boy", at = at(-2.4, 0, 1.2, 28),
					keys = {
						{ 0, but(STAND, { RightShoulder = { 10, 0, 0 }, LeftShoulder = { 12, 0, 0 }, Neck = { 14, 0, 0 } }) },
						{ 5, but(STAND, { RightShoulder = { 10, 0, 0 }, LeftShoulder = { 12, 0, 0 }, Neck = { 14, 0, 0 } }) },
						{ 6.4, but(STAND, { RightShoulder = { 62, 0, 0 }, RightElbow = { 10, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { 6, 0, 0 } }) },
					},
				},
				{
					who = "Mother", at = at(-1.2, 0, 3.2, 30),
					keys = { { 0, but(STAND, { RightShoulder = { 26, 22, 0 }, LeftShoulder = { 26, -22, 0 }, RightElbow = { 84, 0, 0 }, LeftElbow = { 84, 0, 0 }, Neck = { -2, 0, 0 } }) } },
				},
				{ who = "Guard", at = at(-14.5, -2.05, -11, 90), walk = { from = 0, to = 7, by = V(-16, 0, 0), beat = 2.2, long = 1 }, keys = { { 0, STAND } } },
				{ who = "Watchman", at = at(-7.5, -2.05, -12.5, 90), walk = { from = 0, to = 8, by = V(-18, 0, 0), beat = 2.2, long = 1 }, keys = { { 0, STAND } } },
				{ who = "Archer", at = at(-2, -2.05, -11.4, 90), walk = { from = 0, to = 8, by = V(-18, 0, 0), beat = 2.2, long = 1 }, keys = { { 0, STAND } } },
			},
		},

		--==================================================================
		-- THE ROAD NORTH
		--==================================================================
		goodbye = {
			set = "Winter", light = "snowday", seconds = 10, snow = 260,
			cam = { eye = V(-5.6, 3.3, 8.8), eye2 = V(-4.7, 3.3, 7.2), aim = V(-0.7, 2.9, -0.2), fov = 48 },
			folk = {
				{
					who = "Father", at = at(-1.6, -0.08, 0, 180),
					keys = {
						{ 0, but(KNEEL, { RightShoulder = { 60, 4, 0 }, RightElbow = { 18, 0, 0 }, LeftShoulder = { 54, -4, 0 }, LeftElbow = { 26, 0, 0 }, Waist = { -10, 0, 0 }, Neck = { -4, 0, 0 } }) },
						{ 3.4, but(KNEEL, { RightShoulder = { 66, 4, 0 }, RightElbow = { 14, 0, 0 }, LeftShoulder = { 54, -4, 0 }, LeftElbow = { 26, 0, 0 }, Waist = { -16, 0, 0 }, Neck = { -8, 0, 0 } }) },
						{ 5, but(STAND, { Neck = { -16, 0, 0 } }) },
					},
					turns = { { 0, 0 }, { 5, 0 }, { 6.2, 180 } },
					walk = { from = 6, to = 10, by = V(1.6, 0, -9.5), beat = 1.7, long = 0.85 },
				},
				{
					who = "Boy", at = at(-1.7, 0, 2.9, 0),
					keys = { { 0, but(STAND, { RightShoulder = { 30, 0, 0 }, LeftShoulder = { 34, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 } }) }, { 5.4, but(STAND, { Neck = { 14, 0, 0 } }) }, { 7, but(STAND, { RightShoulder = { 120, 0, -14 }, RightElbow = { 20, 0, 0 }, Neck = { 6, 0, 0 } }) } },
				},
				{
					who = "Mother", at = at(0.6, 0, 3, 48),
					keys = { { 0, but(STAND, { RightShoulder = { 26, 24, 0 }, LeftShoulder = { 26, -24, 0 }, RightElbow = { 84, 0, 0 }, LeftElbow = { 84, 0, 0 }, Neck = { -8, 0, 0 } }) } },
				},
				{ who = "Guard", at = at(1.4, 0, -9, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ who = "Watchman", at = at(4.2, 0, -10.5, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ who = "Archer", at = at(1.6, 0, -15, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ who = "Guard", at = at(4.4, 0, -17, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ who = "Watchman", at = at(1.7, 0, -22, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
				{ who = "Archer", at = at(4.5, 0, -23.5, 0), walk = { from = 0, to = 10, by = V(0.8, 0, -17), beat = 1.7, long = 0.85 }, keys = { { 0, STAND } } },
			},
		},
		wagon = {
			set = "Winter", light = "snownight", seconds = 9, snow = 320,
			cam = { eye = V(-1.9, 5.3, 11.6), eye2 = V(-0.8, 4.9, 0.2), aim = V(0.5, 3.5, 3), aim2 = V(0.7, 3.6, -7), fov = 42 },
			lights = { { at = V(3.9, 5.4, 5.6), color = FIRE, range = 22, power = 1.7, flicker = 0.3 },
				{ at = V(-2.5, 7, 9), color = MOON, range = 22, power = 0.9, shadows = false } },
			things = {
				{ id = "cart", name = "Wagon", at = at(0.4, 0, 3, 0), drop = true, motion = { by = V(0.4, 0, -10), seconds = 9, shake = 0.1 } },
				{ name = "Sack", on = "cart", at = at(-0.95, 2.38, 2.2, 20), scale = 0.85 },
				{ name = "Sack", on = "cart", at = at(1.15, 2.38, 2.4, 100), scale = 0.8 },
				{ name = "Sack", on = "cart", at = at(1, 2.38, 0.5, 60), scale = 0.95 },
				{ name = "Sack", on = "cart", at = at(-0.8, 2.38, 0.2, 200), scale = 1 },
				{ name = "Barrel", on = "cart", at = at(-0.7, 2.38, -2, 0), scale = 0.8 },
				{ name = "Sack", on = "cart", at = at(0.8, 2.38, -1.6, 120), scale = 1 },
			},
			folk = {
				{ who = "Boy", on = "cart", at = at(0.12, 2.42, 1.7, 176), keys = {
					{ 0, but(HUDDLE, { Neck = { 6, 16, 0 } }) },
					{ 4, but(HUDDLE, { Neck = { 6, 16, 0 } }) },
					{ 6, but(HUDDLE, { Waist = { -10, 0, 0 }, Neck = { -4, -20, 0 } }) },
				} },
				{ who = "Guard", at = at(4.7, 0, 0.4, 0), walk = { from = 0, to = 9, by = V(0.4, 0, -10), beat = 1.5, long = 0.7 }, keys = { { 0, STAND } } },
				{ who = "Watchman", at = at(0.3, 0, -3.6, 0), walk = { from = 0, to = 9, by = V(0.4, 0, -10), beat = 1.5, long = 0.7 }, keys = { { 0, but(STAND, { Waist = { -12, 0, 0 } }) } } },
			},
		},
		fire = {
			set = "Winter", light = "snownight", seconds = 9.5, snow = 200,
			cam = { eye = V(31, 2.7, -28.2), eye2 = V(32, 2.7, -26.4), aim = V(34.4, 2.4, -17), fov = 42 },
			lights = { { at = V(35.4, 2, -20.8), color = FIRE, range = 26, power = 2.4, flicker = 0.35 },
				{ at = V(35, 1.8, -24), color = FIRE, range = 7, power = 0.8, flicker = 0.35, shadows = false } },
			things = {
				{ name = "CampFire", at = at(35.9, 0, -21.4, 30), drop = true },
				{ name = "Seat", at = at(34.4, 0, -16.6, 0), drop = true, scale = 0.8 },
				{ name = "Tent", at = at(40, 0, -9.5, 100), drop = true },
				{ name = "Tent", at = at(28, 0, -9.5, 74), drop = true },
				{ name = "Barrel", at = at(41, 0, -16.5, 0), drop = true },
				{ name = "Sack", at = at(39.4, 0, -15, 0), drop = true },
			},
			folk = {
				{
					who = "Father", at = at(35.1, 0, -16.8, 6),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 34, 0, 0 }, LeftShoulder = { -10, 0, -44 }, LeftElbow = { 26, 0, 0 }, Waist = { -6, 14, 0 }, Neck = { -8, 26, 0 } }) },
						{ 5, but(SIT, { RightShoulder = { 34, 0, 0 }, LeftShoulder = { -10, 0, -44 }, LeftElbow = { 26, 0, 0 }, Waist = { -8, 18, 0 }, Neck = { -10, 30, 0 } }) },
						{ 7, but(SIT, { RightShoulder = { 34, 0, 0 }, LeftShoulder = { -10, 0, -44 }, LeftElbow = { 26, 0, 0 }, Waist = { -6, 14, 0 }, Neck = { -4, 0, 0 } }) },
					},
				},
				{
					who = "Boy", at = at(32.75, 0.4, -16.7, -10),
					keys = {
						{ 0, but(SIT, { RightShoulder = { 60, 0, 0 }, LeftShoulder = { 60, 0, 0 }, RightElbow = { 30, 0, 0 }, LeftElbow = { 30, 0, 0 }, Waist = { -12, 0, -6 }, Neck = { 0, 0, 0 } }) },
						{ 3, but(SIT, { RightShoulder = { 60, 0, 0 }, LeftShoulder = { 60, 0, 0 }, RightElbow = { 30, 0, 0 }, LeftElbow = { 30, 0, 0 }, Waist = { -12, 0, -6 }, Neck = { 0, 0, 0 } }) },
						{ 5, but(SIT, { RightShoulder = { 50, 0, 0 }, LeftShoulder = { 50, 0, 0 }, RightElbow = { 40, 0, 0 }, LeftElbow = { 40, 0, 0 }, Waist = { -6, -10, -8 }, Neck = { 18, -34, 0 } }) },
					},
				},
			},
		},

		--==================================================================
		-- THE WAY BACK
		--==================================================================
		-- in the grey morning after: he gives the child his sword, and sends them home
		sword = {
			set = "Winter", light = "snowday", seconds = 10, snow = 260,
			cam = { eye = V(26.4, 2.9, -18.2), eye2 = V(27.8, 2.7, -17.4), aim = V(34, 1.7, -15.5), fov = 45 },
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
						{ 7, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { -8, 6, 0 }, RightShoulder = { 54, 0, 0 }, RightElbow = { 22, 0, 0 }, LeftShoulder = { 54, 0, 0 }, LeftElbow = { 22, 0, 0 } } },
						{ 9.4, { RightHip = { 100, 0, 6 }, LeftHip = { 128, 0, -4 }, RightKnee = { -8, 0, 0 }, LeftKnee = { -76, 0, 0 }, Waist = { 10, 0, 0 }, Neck = { -34, 10, 0 }, RightShoulder = { 40, 0, 0 }, RightElbow = { 30, 0, 0 }, LeftShoulder = { 40, 0, 0 }, LeftElbow = { 30, 0, 0 } } },
					},
					holds = { { id = "sword", how = "both", at = C(-1.5, 0.14, 0) * A(rad(90), 0, 0) } },
				},
				{
					who = "Boy", at = at(32.6, -0.1, -17.4, -150),
					keys = {
						{ 0, but(KNEEL, { LeftHip = { 0, 0, 0 }, LeftKnee = { -96, 0, 0 }, LeftAnkle = { -58, 0, 0 }, RightShoulder = { 20, 0, 0 }, LeftShoulder = { 20, 0, 0 }, Neck = { -6, 0, 0 } }) },
						{ 2.6, but(KNEEL, { LeftHip = { 0, 0, 0 }, LeftKnee = { -96, 0, 0 }, LeftAnkle = { -58, 0, 0 }, RightShoulder = { 20, 0, 0 }, LeftShoulder = { 20, 0, 0 }, Neck = { -6, 0, 0 } }) },
						{ 5, but(KNEEL, { LeftHip = { 0, 0, 0 }, LeftKnee = { -96, 0, 0 }, LeftAnkle = { -58, 0, 0 }, RightShoulder = { 60, 0, 0 }, LeftShoulder = { 60, 0, 0 }, RightElbow = { 20, 0, 0 }, LeftElbow = { 20, 0, 0 }, Neck = { -4, 0, 0 } }) },
					},
				},
			},
		},
		winters = {
			set = "Winter", light = "snowdusk", seconds = 9.5, snow = 420,
			cam = { eye = V(-3.4, 3, 26), eye2 = V(-3, 3.6, 21), aim = V(1.4, 5, -10), fov = 46 },
			folk = {
				{ who = "Wanderer", at = at(0.2, 0, 14, 0), walk = { from = 0, to = 9.5, by = V(0.6, 0, -13), beat = 1.35, long = 0.7 }, keys = { { 0, but(STAND, { Waist = { -9, 0, 0 }, Neck = { -6, 0, 0 } }) } } },
			},
		},
		light = {
			set = "Winter", light = "snownight", seconds = 11, snow = 200,
			cam = { eye = V(-22.4, 4.3, -16.4), eye2 = V(-25, 4.7, -11.6), aim = V(-31.2, 5, 2.4), fov = 44 },
			lights = {
				{ at = V(-31.4, 7, 4.4), color = CANDLE, range = 20, power = 1.9, flicker = 0.12 },
				{ at = V(-31.6, 6.6, 1.4), color = CANDLE, range = 14, power = 1.1, flicker = 0.12, shadows = false },
				{ at = V(-24, 9, -13), color = MOON, range = 26, power = 0.9, shadows = false },
			},
			things = { { name = "Candlestick", at = at(-31.6, 5.75, 3.9, 0), scale = 0.8 } },
			folk = {
				{ who = "Wanderer", at = at(-29.2, 0, -7.6, 166), walk = { from = 3, to = 9, by = V(-1, 0, 4.4), beat = 1.1, long = 0.45 }, keys = { { 0, but(STAND, { Neck = { 6, 0, 0 } }) } } },
				{ who = "Mother", at = at(-31, 1.5, 5.8, 6), keys = { { 0, but(STAND, { RightShoulder = { 30, 20, 0 }, RightElbow = { 80, 0, 0 } }) } } },
			},
		},
	} :: { [string]: any },
}

return AlbumFilm
