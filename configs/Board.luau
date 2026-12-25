--[[
	Config: Board (2026-12-25)
	What is nailed to the lobby's board. The five sheets are the developer's; this says what is written on each.

	  Stat = "level" | "kills" | "runsWon"   the names of those who have the most of it, of everybody who ever played
	  Lines = { ... }                        a notice: these words

	The words are the Company's: short, in ink, medieval. The first letters of a line are not coloured, nothing blinks.

	Read via: Config.get("Board") (Server/Hub/BoardService). Where each sheet hangs: tools/DressLobby ("Board").
]]

local Board = {
	Rows = 5,
	RefreshSeconds = 150, -- how often the names are asked for again
	StoreName = "TLK_Board_v1_", -- an OrderedDataStore for each Stat

	Sheets = {
		{ Id = "Road", Title = "Furthest on the road", Stat = "level" },
		{
			Id = "Wanted",
			Title = "Wanted",
			Lines = { "The King who will not lie down.", "Bring back the crown." },
			Foot = "By order of the Company",
		},
		{ Id = "Dead", Title = "Most dead put down", Stat = "kills" },
		{
			Id = "Ride",
			Title = "To all who ride",
			Lines = { "Four to a wagon.", "Stand in the gold light by the train.", "Look to each other." },
		},
		{ Id = "Home", Title = "Came home the most", Stat = "runsWon" },
	},
}

return table.freeze(Board)
