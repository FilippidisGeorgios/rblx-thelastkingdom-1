--!strict
--[[
	Config: Trials
	What each chamber ASKS of the party (docs/systems/Trials.md). One entry per
	chamber that has a data-driven trial; chambers 1 and 2 predate this and run
	their own services (BarricadeService, WinchService), which still call
	AreaService.clear themselves.

	Read via: Config.get("Trials")

	SCHEMA
	Trials[areaIndex] = {
		phases = {
			{
				id = string,
				hint = string,                 -- the top line while this phase is live ("%d" / "%d" fill from progress)
				mode = "all" | "any" | "count"?,
				count = number?,
				tasks = { { id = string, kind = string, ...params } },
			},
		},
		pressure = { { id = string, kind = string, from = "start" | phaseId?, ...params } },
		deeds = { { id = string, kind = string, ...params } },   -- optional, never gate
	}

	Task kinds and their params are documented at the top of each module in
	Server/World/Trial/. Positions are NAMES of scenery under
	Workspace.Gameplay.Battleground (dotted paths), never coordinates, so the
	trial follows the art when it moves.
]]

local Catacombs = require(script.Parent.Catacombs)
local Forest = require(script.Parent.Forest)

-- Nine pages in the Catacombs, each on a little table that the builder named Paper1 .. Paper9.
local CatacombPages = {}
for i, page in Catacombs.Pages do
	table.insert(CatacombPages, { at = "Decorations.Area4.Catacombs.Marks.Paper" .. i, title = page.title, sign = page.sign, lines = page.lines })
end

-- Two pages in the King's Wood, each on a mark the builder named.
local ForestPages = {}
for _, page in Forest.Pages do
	table.insert(ForestPages, { at = "Decorations.Area6.Forest.Marks." .. page.mark, title = page.title, sign = page.sign, lines = page.lines })
end

local Trials = {
	--======================================================================
	-- 3 — Kitchens. The supper bell (2026-12-27; the cook's broth and the villagers it cured are kept in `RetiredTrials`).
	--
	-- The yard is quiet until somebody rings the supper bell. Then every dead one in it comes to eat, in three courses, and round
	-- the bell hang four cauldrons of burning fat: pull a chain and it goes over on whoever stands before it. When the last
	-- course is down the gate opens. Everything stands in one place and nothing is carried (Trial/Supper, configs/Works).
	--======================================================================
	[3] = {
		-- the bell calls its own dead
		ownsWaves = true,

		phases = {
			{
				id = "supper",
				hint = "Ring the supper bell",
				tasks = { { id = "supper", kind = "supper", root = "Decorations.Area3.Supper" } },
			},
		},

		pressure = {},

		--[[
			The cellar (BigRun.md, built by tools/BuildCellar.luau; the verb is Trial/Cellar): a stair beside the kitchen
			hall, a door that wants a key, a larder, a LOW passage you must crouch through, and a flooded vault under the
			Dairy where the dead dig up through the floor. The key is somewhere in the yard (five spots, one holds it,
			rolled each run). Never needed for the gate; paid in the hoard's prize.
		]]
		deeds = {
			{
				id = "cellar",
				kind = "cellar",
				root = "Decorations.Area3.Cellar",
				places = {
					"Decorations.Area3.Store",
					"Decorations.Area3.Smokehouse",
					"Decorations.Area3.Granary",
					"Decorations.Area3.CooksHouse",
					"Decorations.Area3.Bakehouse",
					"Decorations.Area3.Garden",
					"Decorations.Area3.Sty",
				},
				searches = 5,
				radius = 24,
				searchHold = 1.4,
				crawlers = 3,
				larderPrize = "deed_kitchen_larder",
				prize = "deed_kitchen_hoard",
			},
		},
	},

	--======================================================================
	-- 5 — Smithy. The ram (2026-12-27; the three blows of the forge and the door that was burned are kept in `RetiredTrials`).
	--
	-- The way out is a barred timber gate and the smiths' ram stands in the yard on its wheels. Stay by it and it rolls; the dead
	-- come from the walls and hold it; at the gate, three swings (Trial/Ram, configs/Works). Beside it, for whoever wants them:
	-- one stop at the anvil, that changes how you fight for the rest of the run, the woodyard, and the mine.
	--======================================================================
	[5] = {
		-- the ram brings its own dead
		ownsWaves = true,

		phases = {
			{
				id = "ram",
				hint = "Take the ram to the gate",
				tasks = { { id = "ram", kind = "ram", model = "Decorations.Area5.Ram", gate = "Decorations.Area5.TimberGate" } },
			},
		},

		pressure = {},

		deeds = {
			{
				-- one hold, one choice, no work before it (`rounds = 0`)
				id = "forge",
				kind = "forge",
				hearth = "Decorations.Area5.Smithy.ForgeHearth",
				bellows = "Decorations.Area5.Smithy.ForgeBellows",
				anvil = "Decorations.Area5.Smithy.ForgeAnvil",
				rounds = 0,
				hold = 1.2,
				tempers = {
					edge = { name = "Sharper: +18% damage", damage = 1.18, text = "a sharper edge" },
					point = { name = "Longer: +3 reach", reach = 3, text = "a longer point" },
					weight = { name = "Heavier: +40% damage, slower", damage = 1.4, cooldown = 1.35, pierce = 0.6, text = "a heavier blade" },
				},
			},
			{
				id = "wood",
				kind = "chop",
				woodyard = "Decorations.Area5.Woodyard",
				trees = "Decorations.Area5",
				stack = "Decorations.Area5.Woodyard.PlankStack",
				chopHold = 2.8,
				perTree = 3,
				stackPlanks = 4,
				target = 12,
				prize = "deed_smithy_planks",
			},
			{
				id = "mine",
				kind = "mine",
				veins = "Decorations.Area5.Mine",
				count = 8,
				table = "mine_vein",
				hold = 2.2,
			},
		},
	},

	--======================================================================
	-- 6 — The King's Wood (it took the Great Hall's place; the old trial is kept in `RetiredTrials`).
	--
	-- The lord's garden behind the hall grew into the King's hunting wood, broke the west wall and swallowed the yard. Night under
	-- the trees, and only the lantern from the catacombs to see by. The Huntsman keeps the wood: he moves only when nobody is
	-- looking at him. Three watch-fires open the gate; to light one you turn your back on the wood. The errand is one task
	-- (`Trial/Forest`, docs/systems/Forest.md). Two pages are the deed.
	--======================================================================
	[6] = {
		-- the wood calls its own dead (each fire wakes some), and the Huntsman: no wave in the yard
		ownsWaves = true,

		phases = {
			{
				id = "fires",
				hint = "Light the watch-fires (%d of %d)",
				tasks = { { id = "forest", kind = "forest" } },
			},
		},

		pressure = {},

		deeds = {
			{
				id = "pages",
				kind = "letters",
				prize = Forest.PagesPrize,
				letters = ForestPages,
			},
		},
	},

	--======================================================================
	-- 7 — The Rows. Home (2026-12-27; the prisoner who had to be led to the gate is kept in `RetiredTrials`: nobody follows anybody).
	--
	-- An empty street, and somebody humming. The voice leads to the house where the player was born: a woman at the window, gone
	-- like smoke when you come near; a wooden horse on a child's bed. Then the bells ring, the houses wake, and the gate goes up
	-- slowly with the dead before it (Trial/Home, configs/Works). Two papers in two houses are the deed.
	--======================================================================
	[7] = {
		-- the street is empty until the bells
		ownsWaves = true,

		phases = {
			{
				id = "home",
				hint = "Somebody is humming. Follow the voice",
				tasks = { { id = "home", kind = "home", mother = "Decorations.Area7.Home.Mother", horse = "Decorations.Area7.Home.Horse" } },
			},
		},

		pressure = {},

		deeds = {
			{
				id = "letters",
				kind = "letters",
				prize = "deed_rows_letters",
				letters = {
					{
						at = "Decorations.Area7.WidowsHouse.Table",
						title = "To Edric, in the north",
						sign = "your Maud",
						lines = {
							"- Every night the little one asks if the road is open.",
							"- I say yes, and I leave a candle in the window.",
							"- Come home before the winter.",
						},
					},
					{
						at = "Decorations.Area7.ClerksHouse.Table",
						title = "The Company of the North",
						sign = "Hobb Tarrow, clerk",
						lines = {
							"- Gone north: sixty-one.",
							"- And one child, hidden in the last wagon.",
							"- Come home: none.",
						},
					},
				},
			},
		},
	},

	--======================================================================
	-- 8 — The Inner Ward. The breach (2026-12-27; the trench dug by hand is kept in `RetiredTrials`).
	--
	-- The arch fell over the way out and buried it. The siege engine stands before the heap: lift its arm, then three times wind,
	-- load and pull the pin, and the heap goes into the yard a third at a time. The first two stones wake the ward (Trial/Breach,
	-- configs/Works). Two papers in the camp are the deed.
	--======================================================================
	[8] = {
		-- the engine's noise calls them
		ownsWaves = true,

		phases = {
			{
				id = "breach",
				hint = "The way out is buried. Lift the arm of the siege engine",
				tasks = {
					{ id = "breach", kind = "breach", model = "Decorations.Area8.Camp.Mangonel", heap = "Decorations.Area8.Breach", prize = "deed_ward_mangonel" },
				},
			},
		},

		pressure = {},

		deeds = {
			{
				id = "papers",
				kind = "letters",
				prize = "deed_ward_papers",
				letters = {
					{
						at = "Decorations.Area8.Camp.Trestle",
						title = "Order of the day",
						sign = "Aldous Venn, marshal",
						lines = {
							"- Nobody leaves by the arch.",
							"- If the bells ring, do not answer.",
							"- Say nothing to the families.",
						},
					},
					{
						at = "Decorations.Area8.MarshalsHouse.Table",
						title = "To the King, never sent",
						sign = "A. Venn",
						lines = {
							"- I held the line for forty days.",
							"- The Company is not coming back.",
							"- Come out, my king. Let the bells be.",
						},
					},
				},
			},
		},
	},

	--======================================================================
	-- 9 — The Keep Steps. The King, and the way out.
	--
	-- Four phases, and they are the last of the run: break the King in his three
	-- faces (and do not kill him: kneel him, and release him), watch the keep's
	-- door answer, hear the scribe out and take his key, unlock the marshal's door
	-- and go up together to the light at the end of the wall-walk. No gate: the
	-- ending. Three papers in the court's own buildings are the deeds.
	--======================================================================
	[9] = {
		phases = {
			{
				id = "king",
				hint = "Break the King: face %d of %d",
				tasks = {
					{
						id = "king",
						kind = "king",
						enemy = "the_king",
						landing = "Decorations.Area9.KeepLanding",
						centre = "Battleground.Chamber9.Objectives.Centre",
						guard = {
							id = "undead_spearman",
							count = 2,
							spawns = { "Battleground.Chamber9.Spawns.West", "Battleground.Chamber9.Spawns.East" },
						},
						release = 5,
						slow = 0.55,
					},
				},
			},
			{
				id = "door",
				hint = "The keep is opening",
				tasks = {
					{
						id = "door",
						kind = "unseal",
						door = "Decorations.Area9.Keep.Interior.KeepDoor",
						seal = "Decorations.Area9.Keep.KeepDoor",
						bar = "Decorations.Area9.Keep.Bar",
						from = "Battleground.Chamber9.Objectives.Centre",
						to = "Decorations.Area9.KeepLanding",
					},
				},
			},
			{
				id = "hall",
				hint = "Hear the scribe out",
				tasks = {
					{
						id = "scribe",
						kind = "scribe",
						at = "Decorations.Area9.Keep.Interior.Desk.ScribeAt",
						enemy = "scribe_npc",
						name = "Orrin Vale, keeper of the rolls",
						key = "keep_key",
						-- what his hands do with each line below (Shared/Anim/ScribeMotion)
						gestures = { "write", "write", "down", "bells", "drawer", "hands", "heart", "west", "open" },
						lines = {
							"You came up the Steps. Nobody has come up the Steps in forty years, and I have written that down every morning, in case.",
							"Do not mind the quill. It dries if I stop. I stopped once, the ninth night of the bells, and I have not stopped since.",
							"He went down under the keep, the King. Not to hide: to fetch. Something fell on Asterfall the year the Company marched. It fell into the old well under this hall, and he went to bring it up.",
							"He brought it up. The bells rang nine days. Everyone who heard them lay down in the morning, and was still lying down at noon. I heard them too. I was writing.",
							"The Company\'s names are in the third drawer, under the star. I have copied them nine hundred and eleven times. I do not know why I know how many.",
							"You let him go. I heard it: the bells stopped, and the quiet is so large that I do not know where to put my hands.",
							"He was not wicked. He was sad, as the child drew him. If it is true that a king can carry a kingdom, it is also true that a kingdom can sit down on him.",
							"The way out is up. The marshal\'s stair, behind the little door in the west of the hall. I keep the key, because I keep everything.",
							"Take it. Go up into the light, all of you together, and say that Asterfall remembers. And ask what it was that sent the Company north. Nobody ever wrote that down.",
						},
					},
				},
			},
			{
				id = "way",
				hint = "Unlock the marshal's door, and go up together",
				tasks = {
					{
						id = "exit",
						kind = "exit",
						door = "Decorations.Area9.Keep.Interior.RoofDoor",
						arch = "Decorations.Area9.Keep.Interior.ExitArch",
						key = "keep_key",
						leave = 2,
					},
				},
			},
		},

		pressure = {},

		deeds = {
			{
				id = "papers",
				kind = "letters",
				prize = "deed_keep_papers",
				letters = {
					{
						at = "Decorations.Area9.Chancery.Table",
						title = "The Last Writ of the Chancery",
						sign = "Clerk of the Seal, under the King's hand",
						lines = {
							"By the King's order: that the bells be rung for the Company's return, nine for the nine halls it left, at the hours of the old rule.",
							"By the King's order: that no person leave the keep by the stair or the court without his seal. By the King's order: that the well be opened.",
							"Sealed in the ninth month. The seal will not take the wax. I have put it in the fire to warm it, and it is cold when I take it out.",
						},
					},
					{
						at = "Decorations.Area9.Treasury.Clutter",
						title = "The Treasurer's Reckoning",
						sign = "Hollis Crane, treasurer of Asterfall",
						lines = {
							"Received, this quarter: nothing. Paid out: the stonemasons of the north quarter, for the well-head, to be built in secret. Paid out: the same again.",
							"I am asked what the well is for. I have been told it is for water. I have been told it is for the Company's homecoming. Nobody has told me why the masons ask to be paid in candles.",
							"If these books are found: the kingdom was solvent on the day it fell. It was the King who was not.",
						},
					},
					{
						at = "Decorations.Area9.KingsGarden.Seat",
						cut = true, -- no paper on it: the words are in the stone (tools/DressGarth)
						title = "Cut in the stone of a bench",
						sign = "a child's hand, then a man's",
						lines = {
							"Here the King sat in the evenings, and the child drew him, and he said it was not a good likeness, and kept it.",
							"Underneath, in a larger and more careful hand, the same words again, and then: she would have liked the garden this year.",
						},
					},
				},
			},
		},
	},

	--======================================================================
	-- 4 — The Catacombs (it took the Graveyard’s place; the old trial is kept in `RetiredTrials`).
	--
	-- A mountain shuts the yard from wall to wall. A table by its one cave gives each of the party a lantern, and a deep stair
	-- goes down into the dark: a maze of passages two bodies wide, crawls only a crouching body fits, letters, blood,
	-- eyes on the walls, and a huge blind doctor who goes to whatever he hears. The way out is on the far side, behind an
	-- iron gate (three levers), a barricade (an axe) and an iron door (a key), and then up another deep stair. The errand
	-- is one task here (`Trial/Catacombs`), which runs its own stages and tells the top line. Nine pages are the deed.
	--======================================================================
	[4] = {
		-- the Catacombs call their own dead (the crawlers in their niches, the Doctor): no wave in the yard above
		ownsWaves = true,

		phases = {
			{
				id = "below",
				hint = "Take the lantern from the table and go down into the mountain",
				tasks = { { id = "catacombs", kind = "catacombs" } },
			},
		},

		pressure = {},

		deeds = {
			{
				id = "pages",
				kind = "letters",
				prize = "deed_catacomb_pages",
				letters = CatacombPages,
			},
		},
	},
}

return table.freeze(Trials)
