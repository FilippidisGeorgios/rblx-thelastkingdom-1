--!strict
--[[
	Config: HitFeel (2026-12-24, 2026-12-30)
	How a blow is FELT: by the one who strikes, by the body that is struck, by the stone that was in the way, and by you
	when it is you.

	Everything here is a picture, a sound or a shake of the pad on your own side. What a blow DOES (who is hit, how much it
	hurts) is the server's and is not touched by any number in this file.

	NO BLOOD, ANYWHERE (the developer's rule, 2026-12-30). From the dead come dust and shreds of old cloth, from iron
	sparks; a wound of your own is a soft colour at the edges of the picture and nothing else.

	Read via: Config.get("HitFeel") (Client/Controllers/HitFeelController, Client/Controllers/AudioController,
	Client/UI/Rumble, Shared/Combat/Struck)
]]

local HitFeel = {
	--[[
		YOUR blow lands (at the moment the edge arrives, not at the click: PlayerActionAnims.CONTACT). For a few hundredths
		of a second everything about it stops: the arm stays in the body, the body hangs where it is. Then it is thrown.
		Each number is for a blow of common weight and grows with how much of the body's health it took.
	]]
	Stop = {
		Arm = 0.05, -- seconds your own arm stays in it
		Body = 0.07, -- seconds the body hangs still
		Kill = 1.6, -- times longer when it was the last one
		Most = 0.13, -- never longer than this
	},
	View = {
		Pitch = -0.9, -- degrees the picture dips as it lands
		Roll = 1.1, -- and leans, the way the blade was going
	},

	-- What comes off the body: dust and shreds of old cloth from the dead, sparks from iron.
	Burst = {
		Far = 70, -- studs: beyond this nothing is drawn
		Dust = 7,
		Shreds = 9,
		Sparks = 16,
		Fall = 9, -- the dust a body lifts as it comes down
		-- the units that wear plate or mail: sparks, and the ring of iron (configs/Audio.Iron)
		Iron = { undead_knight = true, undead_spearman = true, undead_sentinel = true, the_king = true },
	},

	--[[
		YOUR blade meets the place itself, and nobody: a wall, a door post, the earth (2026-12-30; Shared/Combat/Struck says
		what it met). A cut that passes through a wall is what makes a sword look like a picture of a sword. Now stone throws
		the blade back with a ring and sparks and keeps a pale scratch for a while, wood holds the edge a moment, earth takes
		it with a dull sound. If one of the dead stands near ahead of you the blow is his and none of this happens.

		For each: `Back` the blade is thrown back, or `Stop` it stays in it for so many seconds; what flies; how the picture
		is knocked (degrees up, degrees over); the scratch (`Mark`, seconds); the sounds of configs/Audio; the shake (Rumble).
	]]
	Stone = {
		Reach = 4.4, -- studs from the eyes: as far as a blade gets
		Thick = 0.35, -- the path of the edge is this thick
		Crowd = 10, -- one of the dead this near, ahead, and the blow is meant for him
		Ahead = 0.35, -- (how much "ahead" is: the cosine)
		Far = 60, -- another player's blade: beyond this it is neither seen nor heard
		stone = { Back = true, Sparks = 13, Dust = 4, Glow = 1.6, Pitch = 1.1, Roll = 1.5, Mark = 9, Sounds = { "BladeStone", "StoneChip" }, Rumble = "stone" },
		iron = { Back = true, Sparks = 18, Dust = 0, Glow = 2.0, Pitch = 1.1, Roll = 1.5, Mark = 7, Sounds = { "BladeStone" }, Rumble = "stone" },
		wood = { Stop = 0.06, Sparks = 0, Dust = 3, Shreds = 5, Glow = 0, Pitch = -0.7, Roll = 0.8, Mark = 9, Sounds = { "BladeWood" }, Rumble = "wood" },
		earth = { Stop = 0.04, Sparks = 0, Dust = 7, Glow = 0, Pitch = -0.5, Roll = 0.6, Sounds = { "BladeEarth" }, Rumble = "wood" },
		cloth = { Sparks = 0, Dust = 3, Glow = 0, Pitch = -0.2, Roll = 0.3, Sounds = { "BladeEarth" } },
	},

	-- YOU are struck: the picture is thrown away from whoever did it, and its edges redden.
	Hurt = {
		Least = 0.02, -- a loss of health smaller than this share is not a blow (it is bleeding, cold...)
		Pitch = 2.4, -- degrees
		Roll = 4.2,
		Push = 0.22, -- studs the eyes are pushed
		Near = 16, -- studs: whoever is striking within this is the one who did it
		--[[
			The edges (2026-12-30; Shared/Senses, Client/UI/ScreenEdges). The developer: "slightly, just so: a little red all
			round, but not too much"; and then: never again realistic blood. So it is a colour that comes from the very edge
			and is gone a tenth of the way in; stronger on the side the blow came from, so you know where to turn.
		]]
		Edge = {
			Color = Color3.fromRGB(122, 14, 12),
			Depth = 0.24, -- share of the shorter side of the screen; it thins out so fast that about half of this is seen
			All = 0.24, -- how strong it is all round, after a heavy blow (0..1)
			Side = 0.42, -- and how much more on the side it came from
			Most = 0.72, -- never stronger than this, however many blows
			Least = 0.6, -- a light blow beside a heavy one
			Heavy = 0.3, -- a heavy blow takes this share of a full life
			Rise = 0.05, -- seconds
			Seconds = { 3, 5 }, -- gone after so many: a light blow, a heavy one
		},
		--[[
			Little life left: the edges stay faintly red and breathe. SILENT: the sound of a heart means one thing in this game,
			that something hunts you and is near (Client/Controllers/DreadController).
		]]
		Low = {
			From = 0.3, -- share of a full life
			Faint = 0.1, -- how strong at that line
			Full = 0.24, -- and with nothing left
			Breath = 0.35, -- how much of it comes and goes
			Rate = { 52, 84 }, -- beats a minute: at that line, with nothing left
		},
	},

	--[[
		THE HANDS FEEL IT TOO (2026-12-30): the shake of a phone or a gamepad, as a row of { milliseconds, how strong 0..1 }.
		A device without one stays still, and how strong it is in all is the player's own setting in Roblox.
		`heart` is one beat (Senses.beat): what nobody on a screen can hear in a noisy room, the hand still tells.
	]]
	Rumble = {
		hurt = { { 0, 0.9 }, { 60, 1 }, { 180, 0.35 }, { 320, 0 } },
		body = { { 0, 0.55 }, { 40, 0.5 }, { 110, 0 } }, -- your edge in a body
		stone = { { 0, 1 }, { 35, 0.25 }, { 60, 0.7 }, { 95, 0.15 }, { 130, 0.35 }, { 190, 0 } }, -- a blade that rings
		wood = { { 0, 0.6 }, { 70, 0.4 }, { 140, 0 } },
		shield = { { 0, 0.8 }, { 50, 0.7 }, { 170, 0 } },
		heart = { { 0, 0 }, { 45, 1 }, { 130, 0.15 }, { 250, 0 }, { 300, 0.55 }, { 400, 0.1 }, { 480, 0 } },
		fright = { { 0, 1 }, { 220, 0.9 }, { 520, 0 } },
	},
}

return table.freeze(HitFeel)
