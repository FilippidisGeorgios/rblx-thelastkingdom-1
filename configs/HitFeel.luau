--!strict
--[[
	Config: HitFeel (2026-12-24)
	How a blow is FELT: by the one who strikes, by the body that is struck, and by you when it is you.

	Everything here is a picture or a sound on your own screen. What a blow DOES (who is hit, how much it hurts) is the
	server's and is not touched by any number in this file.

	Read via: Config.get("HitFeel") (Client/Controllers/HitFeelController, Client/Controllers/AudioController)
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

	-- What comes off the body: dust and shreds of old cloth from the dead, sparks from iron. No blood.
	Burst = {
		Far = 70, -- studs: beyond this nothing is drawn
		Dust = 7,
		Shreds = 9,
		Sparks = 16,
		Fall = 9, -- the dust a body lifts as it comes down
		-- the units that wear plate or mail: sparks, and the ring of iron (configs/Audio.Iron)
		Iron = { undead_knight = true, undead_spearman = true, undead_sentinel = true, the_king = true },
	},

	-- YOU are struck: the picture is thrown away from whoever did it and the edges go dark for a moment.
	Hurt = {
		Least = 0.02, -- a loss of health smaller than this share is not a blow (it is bleeding, cold...)
		Pitch = 2.4, -- degrees
		Roll = 4.2,
		Push = 0.22, -- studs the eyes are pushed
		Edge = 0.62, -- how dark the edges go (0..1)
		EdgeSeconds = 0.55,
		Near = 16, -- studs: whoever is striking within this is the one who did it
	},
}

return table.freeze(HitFeel)
