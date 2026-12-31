--!strict
--[[
	Config: Album
	The player's own story, in twelve old pictures (docs/systems/Album.md; the developer, 2026-12-27: "an album in which we
	collect photographs, at most two in a run ... with it the whole story is acted out in the lobby: the player was once a
	little child").

	WHO. The player was a child of eight. Maud their mother, Edric their father, a soldier of the Company. The King. The last wagon.
	Forty years later they come home, and the candle still stands in the window.

	Four chapters of three pictures. Every picture is a scene of our own, built as a stage (tools/LoadAlbum, configs/AlbumFilm), photographed
	there (`node tools/ui/album.js print`), and played there again in the lobby when its chapter is whole: the picture comes alive.

	Pictures are found in the ORDER of the story, whichever of the places is found first: nobody reads the end before the beginning.
	Each player finds their own: nobody sees another's, nobody can take another's.

	Read via: Config.get("Album")
]]

local V = Vector3.new

local Album = {
	PerRun = 2, -- how many pictures lie in a run, for each player
	Reach = 14, -- studs: how near you must be for the server to believe it
	Near = 70, -- studs: a quiet word that one is near

	--======================================================================
	-- THE STORY (`id` is what is saved; never change one)
	--======================================================================
	Chapters = {
		{ id = "home", name = "Home", pictures = { "supper", "horse", "song" } },
		{ id = "king", name = "The King", pictures = { "king", "well", "bells" } },
		{ id = "north", name = "The road north", pictures = { "goodbye", "wagon", "fire" } },
		{ id = "back", name = "The way back", pictures = { "sword", "winters", "light" } },
	},
	Pictures = {
		supper = { name = "Supper", line = "There were three of us.", image = "rbxassetid://129533421404999" },
		horse = { name = "The wooden horse", line = "Father carved it for me, one winter.", image = "rbxassetid://84311547679842" },
		song = { name = "The song", line = "Mother sang it every night.", image = "rbxassetid://127116719577838" },
		king = { name = "The King", line = "He was kind. And he was sad.", image = "rbxassetid://77686960611350" },
		well = { name = "The well", line = "At night he went down to it, alone.", image = "rbxassetid://99278521905671" },
		bells = { name = "The bells", line = "One night they called every soldier.", image = "rbxassetid://80309777916214" },
		goodbye = { name = "Goodbye", line = "Father marched north with the Company.", image = "rbxassetid://128582120590065" },
		wagon = { name = "The last wagon", line = "I hid between the sacks.", image = "rbxassetid://128684770980465" },
		fire = { name = "The fire in the snow", line = "He found me on the third night.", image = "rbxassetid://121910529793059" },
		sword = { name = "The sword", line = "\"Go home,\" he said. I was eight.", image = "rbxassetid://79724296601988" },
		winters = { name = "Forty winters", line = "I looked for the road back.", image = "rbxassetid://73048124511151" },
		light = { name = "The light", line = "She kept a candle in the window.", image = "rbxassetid://114680610834450" },
	} :: { [string]: { name: string, line: string, image: string } },
	Aspect = 4 / 3,

	--======================================================================
	-- WHERE THEY LIE (Forgotten Lands): one of the first places, one of the later ones, new ones each run
	--======================================================================
	-- at: what it stands on; turn: degrees, which way it looks (0: to +Z)
	Places = {
		{
			-- the Drowned Yards: in the two lofts, under the old tree, at the blind end of the garden's wall
			{ area = 2, mark = "Decorations.Area2.Yards.Marks.picture_a" },
			{ area = 2, mark = "Decorations.Area2.Yards.Marks.picture_b" },
			{ area = 2, mark = "Decorations.Area2.Yards.Marks.picture_c" },
			{ area = 2, mark = "Decorations.Area2.Yards.Marks.picture_d" },
			{ area = 4, mark = "Decorations.Area4.Catacombs.Marks.picture_a" },
			{ area = 4, mark = "Decorations.Area4.Catacombs.Marks.picture_b" },
		},
		{
			{ area = 5, mark = "Decorations.Area5.Pit.Marks.picture_a" },
			{ area = 6, at = V(-119.4, 2.4, -1250.6), turn = -45 }, -- in the two sheds of the wood
			{ area = 6, at = V(82, 2.4, -1444.6), turn = 180 },
			{ area = 7, mark = "Decorations.Area7.Rows.Marks.picture_a" },
			{ area = 7, mark = "Decorations.Area7.Rows.Marks.picture_b" },
			{ area = 8, at = V(-55, 7.1, -1793.6), turn = 0 },
			{ area = 8, at = V(-99, 4.6, -1848.7), turn = 0 },
		},
	} :: { { { area: number, at: Vector3?, turn: number?, mark: string? } } },
	-- the lute of the same song, very quiet, comes out of a picture for whoever is this near
	Song = { id = "rbxassetid://82326405271273", Volume = 0.35, From = 42, Far = 44 },
}

return table.freeze(Album)
