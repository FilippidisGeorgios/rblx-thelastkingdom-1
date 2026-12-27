--!strict
--[[
	Config: Testing (2026-12-27)
	TEST MODE, asked for by the developer to walk through every area to the very end: "the bow does unlimited damage, so
	that I can kill everything and see all the areas without having any trouble when I die".

	  !! TURN IT OFF BEFORE THE GAME IS PUBLISHED FOR PLAYERS: On = false.

	Even while it is on it is only for whoever plays in Studio and, in the real game, for the owner of the experience
	(World/TestModeService.isTester, Hub/AlbumStandService). Nobody else ever has it.

	Read via: Config.get("Testing")
]]

local Testing = {
	On = true,

	-- one arrow ends anything it goes into, at any draw: the dead, the Doctor, the Huntsman, the King (he kneels at once:
	-- his end is not a kill). The sword is as it always is, so a real fight can still be felt.
	BowEndsAnything = true,
	ArrowsNeverRunOut = true,

	-- a tester who falls gets up again where they fell, whole, for nothing: no gold, no choice, no run lost
	GetUp = true,
	GetUpAfter = 2, -- seconds on the ground
	SafeSeconds = 4, -- seconds nothing can hurt them once they stand (whoever felled them is still there)

	-- the album in the lobby is full, so that every scene of the story can be watched. The real album is not touched
	WholeAlbum = true,
}

return table.freeze(Testing)
