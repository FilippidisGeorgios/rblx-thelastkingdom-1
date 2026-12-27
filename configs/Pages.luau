--!strict
--[[
	Config: Pages
	The Journal's pages (docs/systems/Spoils.md §6.2, Story.md). A page is a thing the
	party copies out of a place in the castle when a Deed is done: it comes home in the
	stash as `page_<id>` (never lost, even on a wiped run) and is read in the Chapel.

	They are the Story's papyrus language: short, in the voice of whoever wrote the
	original, and they never explain the curse: three short points, a fact each (a line that begins with
	"- " is a point on the papyrus, Client/UI/DocumentUi).

	Read via: Config.get("Pages")

	[id] = {
		Order = number,        -- the castle's order (area), the Journal's order
		Place = string,        -- where it was found
		Title = string,
		Sign = string,         -- who wrote it
		Lines = { string },
	}
]]

local Pages = {
	page_graveyard_bell = {
		Order = 4,
		Place = "the Catacombs",
		Title = "The sexton's book",
		Sign = "Aldous Pell",
		Lines = {
			"- Buried this winter: 912.",
			"- I ring the bell for each one.",
			"- They do not stay to hear it.",
		},
	},
	page_smithy_tally = {
		Order = 5,
		Place = "the Smithy",
		Title = "The smith's count",
		Sign = "Gerrit Hale",
		Lines = {
			"- Swords for the Company: 61.",
			"- After the bells I made three more.",
			"- I do not know who they were for.",
		},
	},
	page_rows_letters = {
		Order = 7,
		Place = "the Rows",
		Title = "The clerk's list",
		Sign = "Hobb Tarrow",
		Lines = {
			"- The King asks if the dead can hear.",
			"- I told him: no.",
			"- He asked me to ring louder.",
		},
	},
	page_ward_papers = {
		Order = 8,
		Place = "the Inner Ward",
		Title = "The marshal's report",
		Sign = "A. Venn",
		Lines = {
			"- We held the gate for three nights.",
			"- Then our own dead came up the road.",
			"- They knew the way in.",
		},
	},
	page_keep_papers = {
		Order = 9,
		Place = "the Keep",
		Title = "The scribe's last page",
		Sign = "Orrin Vale",
		Lines = {
			"- The King went down alone, on the first frost.",
			"- What came back knew my name.",
			"- It asked if the bells had been rung.",
		},
	},
}

return table.freeze(Pages)
