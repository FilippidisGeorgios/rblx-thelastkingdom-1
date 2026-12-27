--!strict
--[[
	Config: ScribeBook (2026-12-25)
	What the scribe of area 9 is writing while the party climbs the stairs to him, letter by letter, in the book on his desk
	(Shared/Anim/ScribeMotion moves the quill; tools/BuildScribe makes the desk). Whoever walks round behind him can read it
	over his shoulder.

	Pages are written in order and then again from the first: he has copied them nine hundred and eleven times. At most ten
	lines to a page and about twenty-two letters to a line, plain letters only (the quill goes letter by letter).
	The names are working names, like every name in docs/Story.md.

	Read via: Config.get("ScribeBook")
]]

local ScribeBook = {
	-- how fast he writes: seconds for a letter
	LetterSeconds = 0.17,
	-- lines he gets out of one dip of the quill
	LinesPerDip = 2,

	Pages = {
		{
			"The names of the",
			"Company, copied out",
			"for the nine hundred",
			"and twelfth time.",
			"",
			"Wulf, who carried",
			"the star before them.",
			"Ansel and Hew, twins.",
			"Maud of the hill road.",
		},
		{
			"Tobin, who sang.",
			"Little Perrin.",
			"Isolde Marrow, whose",
			"sister stayed behind.",
			"Garrick the carter.",
			"Osbert, who could not",
			"swim and said so.",
			"Sixty-one names, and",
			"one child without one.",
		},
		{
			"This morning. Frost on",
			"the inside of the glass.",
			"Nobody came up the",
			"Steps. I have written",
			"it down.",
			"",
			"The bells are quiet.",
			"The candle is good for",
			"nine hours yet.",
		},
		{
			"In the night I heard",
			"somebody on the stair.",
			"It was the stair.",
			"",
			"If a hand other than",
			"mine should turn this",
			"page: the key is on my",
			"belt, and I will want",
			"to tell you first.",
		},
	},
}

return table.freeze(ScribeBook)
