--!strict
--[[
	Config: LightZones
	How dark a room is made, for the rooms that are underground or shut in.

	A real ceiling stops the sun and the moon, but Roblox also lights every room with a flat "ambient" light and a
	reflection of the sky, which a ceiling cannot stop: a cellar built under the castle would still glow faintly.
	A light zone turns those two down while a player is inside a box, and brings them back when the player leaves.
	Torches, fires and lanterns are then the only light, which is what makes a place frightening.

	THE FAIRNESS RULE (the same as `Graphics.luau`): a zone is part of the PLACE, so it is the same for every player,
	whatever picture quality they chose. Nothing here is read from the player's settings. And a zone may set only the
	things below (a spec checks it): how much ambient light, how bright the sky reflection is, how thick the haze.

	WHERE THE BOXES ARE. Parts in the place, tagged `TLK_LightZone`, with the attribute `Profile` (a name from
	`Profiles` below) and an optional `Priority` number. They are invisible, do not collide and cannot be touched.
	`tools/BuildCellar.luau` makes the cellar's. Several may overlap: see `Shared/LightZone` (the higher priority, then
	the smaller box).

	Profile fields (all optional except the fades):
	  Ambient, OutdoorAmbient              the flat light in a room (Color3)
	  Brightness                           the sun / moon's strength
	  ExposureCompensation                 how bright the picture is overall
	  EnvironmentDiffuseScale, EnvironmentSpecularScale   how much of the sky is reflected into the room
	  AtmosphereDensity                    the thickness of the haze
	  Fog = { Start, End, Color }          where sight ENDS (2026-12-30): what is farther than End studs from the eyes is only
	                                       Color, from Start on it goes there. A weak machine draws a light without shadows and
	                                       every surface smooth, and a player on it saw far down a passage that is black for the
	                                       others; this is drawn alike at every quality. (Roblox draws it only while there is no
	                                       Atmosphere, so that one is taken out for as long as the player is in the zone.)
	  FadeIn, FadeOut                      seconds to go into the room's light, and back to the place's own

	Read via: Config.get("LightZones")
]]

local LightZones = {
	Tag = "TLK_LightZone",

	--[[
		FLAMES FAR OFF (2026-12-30, Client/Controllers/GlintController). Where sight ends in the dark a candle would end too, and in a
		real dark a flame is the one thing that is seen a long way: a point, with nothing round it. So each is drawn as a point from
		From studs on (whole from Full on, where the flame itself is lost in the dark) until Far, when nothing stands between.
		`Front`: only from before it (eyes). A part with the tag and the attribute `Glint` = one of the kinds is one; the candles
		under the ground and the lanterns of the others are found without a tag. The attribute `GlintFar` is a Far of its own; while
		`GlintShut` is true it is not drawn (an eye that blinks).
		`Size`: dots of the screen across, thirty studs off; nearer it grows a little, farther it shrinks a little. `Halo`: so many times as
		wide is the light in the air round it (an eye has next to none: two of them stand close together). Judged in Studio on 30 Dec: a
		candle of three dots nobody would have seen.
	]]
	Glints = {
		Tag = "TLK_Glint",
		From = 9,
		Full = 17,
		Kinds = {
			candle = { Far = 90, Size = 4.4, Halo = 7, Color = Color3.fromRGB(255, 184, 104), Flicker = 0.4 },
			lantern = { Far = 60, Size = 5.6, Halo = 7, Color = Color3.fromRGB(255, 214, 152), Flicker = 0.18 },
			eyes = { Far = 42, Size = 3, Halo = 2, Color = Color3.fromRGB(206, 210, 178), Flicker = 0, Front = true },
			-- (what looks into the firelight in the wood: amber, small and low, so that nobody takes it for his)
			beast = { Far = 48, Size = 2.4, Halo = 2, Color = Color3.fromRGB(255, 178, 84), Flicker = 0 },
		},
	},

	Profiles = {
		-- the Catacombs (docs/systems/Catacombs.md): NOTHING lights the place. The lantern each body carries and the odd candle
		-- by a letter are all there is, so a corridor ends where the lantern's light does.
		Catacombs = {
			Ambient = Color3.fromRGB(0, 0, 0),
			OutdoorAmbient = Color3.fromRGB(0, 0, 0),
			Brightness = 0,
			ExposureCompensation = 0.5, -- (0.85 until 2026-12-27: "darker still")
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0,
			AtmosphereDensity = 0,
			-- (what your own lantern lights is dimmed a little; beyond a cell and a quarter there is nothing. Flames farther off are
			-- points of light: Client/Controllers/GlintController)
			Fog = { Start = 7, End = 20, Color = Color3.fromRGB(0, 0, 0) },
			FadeIn = 1.6,
			FadeOut = 2.2,
		},
		-- the mouth of the cave and the top of the exit stair: the day goes out slowly as you go in
		CatacombMouth = {
			Ambient = Color3.fromRGB(14, 14, 18),
			OutdoorAmbient = Color3.fromRGB(18, 18, 24),
			Brightness = 0.15,
			ExposureCompensation = 0.5,
			EnvironmentDiffuseScale = 0.06,
			EnvironmentSpecularScale = 0.08,
			AtmosphereDensity = 0.05,
			FadeIn = 1.2,
			FadeOut = 1.6,
		},

		-- the King's Wood (docs/systems/Forest.md): night under the trees. No flat light, no glow from the sky; and MIST, a cold
		-- blue-grey one: what is near is black before it, what is far is lost in it. (Until 30 December 2026 it had the haze of an
		-- Atmosphere, and whoever stood in the wood in Studio saw black before black: of the Huntsman, twelve studs off, two dots.
		-- An Atmosphere is lit by the sky, so it is pale toward the moon and nothing on the other side; this one is alike all
		-- round, and at every picture quality. Now he is a black man with antlers at thirty studs.)
		Forest = {
			Ambient = Color3.fromRGB(2, 2, 3),
			OutdoorAmbient = Color3.fromRGB(4, 5, 8),
			Brightness = 0.05,
			ExposureCompensation = 0.6,
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0.02,
			AtmosphereDensity = 0,
			Fog = { Start = 6, End = 70, Color = Color3.fromRGB(19, 24, 34) },
			FadeIn = 2.6,
			FadeOut = 2.4,
		},

		--[[
			The Pest House (docs/systems/PestHouse.md): the wards are as black as the Catacombs, and what is lit there is lit by a flame
			that somebody carried in. A little farther to see than under the ground: the rooms are wide, a torch lights eighteen
			studs, and what stands just beyond it must be guessed.
		]]
		PestHouse = {
			Ambient = Color3.fromRGB(0, 0, 0),
			OutdoorAmbient = Color3.fromRGB(0, 0, 0),
			Brightness = 0,
			ExposureCompensation = 0.55,
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0,
			AtmosphereDensity = 0,
			Fog = { Start = 8, End = 34, Color = Color3.fromRGB(0, 0, 0) },
			FadeIn = 1.4,
			FadeOut = 1.6,
		},
		-- its washing room and the corridor of the candles: the same dark, but one sees to the far end of it. What goes out there is seen
		-- to go out
		PestCorridor = {
			Ambient = Color3.fromRGB(0, 0, 0),
			OutdoorAmbient = Color3.fromRGB(0, 0, 0),
			Brightness = 0,
			ExposureCompensation = 0.55,
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0,
			AtmosphereDensity = 0,
			Fog = { Start = 60, End = 170, Color = Color3.fromRGB(0, 0, 0) },
			FadeIn = 1.2,
			FadeOut = 1.6,
		},
		-- its cold room, which they cross without a light: a thin cold haze under the holes in the roof, as in the King's Wood. What stands
		-- in the way is black before it, and so is whoever comes after them
		PestMoon = {
			Ambient = Color3.fromRGB(2, 2, 3),
			OutdoorAmbient = Color3.fromRGB(2, 2, 3),
			Brightness = 0,
			ExposureCompensation = 0.55,
			EnvironmentDiffuseScale = 0,
			EnvironmentSpecularScale = 0,
			AtmosphereDensity = 0,
			Fog = { Start = 5, End = 74, Color = Color3.fromRGB(17, 22, 32) },
			FadeIn = 0.9,
			FadeOut = 1.4,
		},

		-- the Drowned Yards (docs/systems/DrownedYards.md): the place's own night, which on black water is the best of all lights; with
		-- the breath of the water in it, so that the far wall is grey and what comes over the lake comes out of something
		Yards = {
			AtmosphereDensity = 0.4,
			FadeIn = 3,
			FadeOut = 3,
		},

		-- the Weeping Rows: moon on the roofs, on the square and down the middle of the lanes, and a low mist. A pale shawl is seen at
		-- twenty-five, the far end of a lane is only guessed
		Rows = {
			Ambient = Color3.fromRGB(14, 17, 22),
			OutdoorAmbient = Color3.fromRGB(24, 29, 38),
			Brightness = 0.62,
			ExposureCompensation = 0.5,
			EnvironmentDiffuseScale = 0.08,
			EnvironmentSpecularScale = 0.08,
			AtmosphereDensity = 0,
			Fog = { Start = 14, End = 190, Color = Color3.fromRGB(17, 21, 28) },
			FadeIn = 2.4,
			FadeOut = 2.4,
		},

		-- the Great Pit (docs/systems/GreatPit.md): a hole in the night. The moon does not come down into it; the light that is there goes
		-- round. And dust in the air, so that his light is seen in it as he sweeps, and the far wall is only guessed
		Pit = {
			Ambient = Color3.fromRGB(9, 11, 13),
			OutdoorAmbient = Color3.fromRGB(12, 15, 18),
			Brightness = 0.22,
			ExposureCompensation = 0.55,
			EnvironmentDiffuseScale = 0.05,
			EnvironmentSpecularScale = 0.05,
			AtmosphereDensity = 0,
			Fog = { Start = 20, End = 270, Color = Color3.fromRGB(13, 16, 18) },
			FadeIn = 2.4,
			FadeOut = 2.4,
		},

		-- the eyes under the water of that lake (put on by LightZoneController.over, by no box). A body's length is seen
		Under = {
			Ambient = Color3.fromRGB(10, 16, 20),
			OutdoorAmbient = Color3.fromRGB(14, 22, 28),
			Brightness = 0.35,
			ExposureCompensation = 0.5,
			EnvironmentDiffuseScale = 0.05,
			EnvironmentSpecularScale = 0.1,
			AtmosphereDensity = 0,
			Fog = { Start = 0, End = 26, Color = Color3.fromRGB(7, 13, 17) },
			FadeIn = 0.1,
			FadeOut = 0.3,
		},

		-- under the ground: black but for what burns
		Cellar = {
			Ambient = Color3.fromRGB(6, 6, 8),
			OutdoorAmbient = Color3.fromRGB(8, 8, 11),
			Brightness = 0.1,
			ExposureCompensation = 0.55,
			EnvironmentDiffuseScale = 0.05,
			EnvironmentSpecularScale = 0.08,
			AtmosphereDensity = 0.08,
			FadeIn = 1.1,
			FadeOut = 1.6,
		},
	},
}

return table.freeze(LightZones)
