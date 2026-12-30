--!strict
--[[
	Config: Frights
	What frightens a player in the dark places (area 4 the Catacombs, area 6 the King's Wood) beside the one who hunts there: when
	it may come (Rules, read by Shared/Fear/Director), what there is (Kinds), and what it sounds like (Sounds). What each one DOES
	is a module of its own, Shared/Fear/Frights/<Module>. The whole of it is told in docs/systems/Fear.md.

	The developer's words it answers to: "ten times more frightening", "enough jump scares, from where you do not expect it", "put
	those faces on the walls again", "hard for the nerves", "7 to 10 of the dead in each area and the one who hunts": so none of
	this is an enemy. It never hurts, never blocks, never takes a key or the view, and only the one player sees it.

	THERE IS NO BLOOD IN THIS GAME, no wound, nobody hanged, no child's body: not here either.

	Read via: Config.get("Frights")
]]

local Frights = {
	--======================================================================
	-- WHEN (Shared/Fear/Director). Tried on a thousand made-up visits of ten minutes: about ten small ones, four or five
	-- middling, three big; the gaps between them lie anywhere between 5 and 76 seconds.
	--======================================================================
	Rules = {
		Quiet = 40, -- seconds of peace when a place is entered: the dark does it alone
		Fill = 110, -- seconds until the dread is full, for somebody who walks among others
		Alone = 1.5, -- times as quick for somebody who is alone
		Slow = 1.25, -- times as quick for somebody who stands still or creeps
		Need = { small = 0.05, mid = 0.3, big = 0.7 }, -- how full it must be
		Lean = { mid = 0.3, big = 0.45 }, -- when one of a size may come: how surely it is that one and not a smaller one
		Left = { small = 1, mid = 0.6, big = 0.1 }, -- what is left of the dread after one
		Rest = { small = { 4, 13 }, mid = { 14, 36 }, big = { 30, 70 } }, -- seconds of peace after one
		Hush = { 2.5, 6.5 }, -- seconds of silence before a big one
		Wait = 9, -- and so many more, if nothing fits at that moment
		Late = 0.35, -- how often it comes only when the sounds are back
		LateBy = { 1.6, 4.5 },
		Stale = 0.45, -- its weight times this for every time it has come
		Empty = 0.2, -- one hush in five ends in nothing
		EmptyLeft = 0.8,
		Spare = 0.35, -- something real leaves half of the dread, and never less than this
		Gap = 25, -- seconds after a loud one before a place may bring the next
		GapSure = 12, -- the same for one that is certain
		GapSmall = 5,
	},
	--[[
		THINGS THAT A FRIGHT NEEDS AND ITS PLACE HAS NOT: copies of them are laid out for every client (Server/World/FrightService,
		ReplicatedStorage.TLK_Frights), and a fright asks for one by its name (`w.thing`). Beside these there is always "Lantern", the
		one a hand carries, standing by itself.
	]]
	Shelf = {
		StagSkull = "ServerStorage.Assets.Forest.StagSkull",
		Rope = "ServerStorage.Assets.WorksKit.BellRope_Hemp",
		Scarecrow = "ServerStorage.Assets.Forest.Scarecrow", -- (the one of the kitchens' garden, kept: tools/BuildYards, "shelf")
	},

	Stir = 0.06, -- a lever, a chest, a page: so much of the dread at once
	Again = 150, -- seconds away from a place after which coming back is a new visit

	--======================================================================
	-- THE LIGHT THAT FAILS (Shared/Fear/Dark): two rules that hold for every fright
	--======================================================================
	Dark = {
		PerSecond = 2, -- hard changes of the light in any one second (three flashes in a second can hurt people)
		Longest = 1.2, -- seconds of real darkness: nobody is made to walk blind
		Candles = 14, -- studs: flames so near go with the lantern
	},

	--======================================================================
	-- WHEN NOTHING MAY HAPPEN (Client/Controllers/FrightController)
	--======================================================================
	Busy = {
		Way = 60, -- studs along the passages to the Doctor: the real one is the fright then
		Straight = 24, -- and through the earth
		Wood = 45, -- studs to the Huntsman, when he is not gone away
		Near = 34, -- studs along the way: he came so near that a peace follows when he has gone
		Fight = 22, -- studs to one of the dead that is awake
		Blow = 6, -- seconds after a blow given or taken
		Hand = 1, -- seconds after a hand has been at something
		Window = 14, -- seconds after the game's window came to the front again
		Idle = 40, -- seconds without a step: only small ones
		Slow = 22, -- pictures a second: under it only what is heard
		-- peace after something real: { least, most } seconds
		Spent = { hunter = { 12, 30 }, fight = { 10, 20 }, risen = { 45, 45 }, friend = { 30, 30 } },
		-- two friends so near each other never have a big one together: they take turns, in windows of so many seconds
		Friends = 20,
		Turn = 12,
	},

	--======================================================================
	-- WHAT THERE IS.
	--   size, weight, most (in one visit), from (seconds into it), needs: Shared/Fear/Director. `needs` are asked of the facts:
	--     walks, still (seconds) · slow (under 3 studs a second, or crouched) · ahead, behind (free studs) · walls (the nearer
	--     one) · wide (the roomier side) · earth (soft ground before them) · hall · levers (pulled) · far (studs to the hunter,
	--     along the way) · moved (studs from where the last big one was) · alone (nobody within 24) · friend (somebody within 14) · couldBe (a friend is down here, farther
	--     off) · hears (their volume is not 0) · fires (burning) · seenWall
	--   weight 0: it belongs to a place: its module is asked (`spot`), and then `Chance` = { first visit, later ones }
	--   Card = { first visit, later }: dealt when the place is entered; one that was dealt comes for certain when its place does
	--   Deal: of all kinds with the same name here only ONE is dealt
	--   Through: what is not in its way ("page", "hand", "stair", "hole", "hunter")
	--   Told: the server says when (something real goes with it: World/Trial/Huntsman)
	--   Thread: it lasts for minutes beside the others and asks for its own loud moments
	--   With: its own numbers
	--======================================================================
	Areas = {
		tombs = {
			Area = 4,
			Root = "Decorations.Area4.Catacombs",
			Bodies = { "dead_buried", "dead_guard", "dead_buried", "dead_starved" }, -- made ready in the first quiet seconds
			Hand = "dead_buried",
			Kinds = {
				-- THE SMALL NOTHINGS: a sound, and nothing comes of it
				scratch = { size = "small", weight = 2, Module = "Nothing", needs = { walls = { most = 6 }, hears = true }, With = { { at = 0, say = "Scratch", from = "wall" }, { at = 2, say = "ScratchOne", from = "wall", chance = 0.4 } } },
				stone = { size = "small", weight = 1.5, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "StoneSlide", from = "behind", far = { 30, 45 } }, { at = 0, say = "Wagon", from = "behind", far = { 30, 45 } } } },
				step = { size = "small", weight = 1.5, Module = "Nothing", needs = { behind = 10, hears = true }, With = { { at = 0, say = "BareStep", from = "behind", far = { 9, 14 } } } },
				cold = { size = "small", weight = 1.5, Module = "Nothing", With = { { at = 0, say = "ColdAir", from = "opening" }, { at = 0.15, dim = { 0.7, 0.8, 0.5, 0.3 } } } },
				hinge = { size = "small", weight = 1, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "Hinge", from = "behind", far = { 34, 42 } } } },
				chain = { size = "small", weight = 1, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "Chain", from = "side", far = { 30, 38 } } } },
				grains = { size = "small", weight = 1, Module = "Nothing", needs = { slow = true, ahead = 4 }, With = { { at = 0, say = "Grains", from = "roof", far = { 2.6, 3.4 } }, { at = 0, crumbs = 9 } } },
				breath = { size = "small", weight = 1, most = 2, Module = "Nothing", needs = { still = 2, hears = true }, With = { { at = 0, say = "Breath", from = "ear" } } },
				hum = { size = "small", weight = 0.6, most = 1, from = 180, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "Hum", from = "behind", far = { 42, 48 } } } },
				-- one step too many
				steps = { size = "small", weight = 4, most = 5, Module = "Steps", needs = { walks = 3, behind = 10, friend = false, far = 80, hears = true } },
				-- a hand out of the earth, beside the foot
				hand = { size = "mid", weight = 2, most = 3, Module = "Hand", needs = { walks = 1, ahead = 9, earth = true } },
				-- a lantern far ahead that is no friend's
				stranger = { size = "mid", weight = 1.5, most = 1, from = 120, Module = "Stranger", needs = { ahead = 40, couldBe = false, far = 80, levers = { most = 2 } } },
				-- the light goes out, and somebody stands there when it comes back
				dark = { size = "big", weight = 3, most = 2, from = 150, Module = "LightsOut", needs = { ahead = 6, friend = false, hall = false, far = 80, moved = 40 } },
				-- bare feet, nearer and nearer, and past you
				runs = { size = "big", weight = 2, most = 2, from = 120, Module = "Runs", needs = { ahead = 34, behind = 12, wide = 4, friend = false, far = 80, moved = 40 } },

				-- THE PLACES
				-- the wall that looks back: one face, on and on through the whole of it
				watcher = { size = "small", weight = 0, most = 1, from = 8, Module = "Watcher", Thread = true, Chance = { 1, 1 } },
				leap = { size = "big", weight = 0, most = 1, from = 90 }, -- (the end of it: Watcher asks for it itself)
				-- two eyes at the end of a long passage
				face = { size = "mid", weight = 0, most = 4, Module = "EndOfPassage", Chance = { 0.5, 0.4 }, needs = { far = 60 } },
				-- a far candle is hidden for a moment; and somebody stands before a near one
				crossing = { size = "small", weight = 0, most = 4, Module = "Crossing", Chance = { 0.5, 0.45 } }, -- (only six candles are ever seen from so far, each is asked once a visit)
				shape = { size = "mid", weight = 0, most = 1, from = 60, Module = "BeforeCandle", Chance = { 0.35, 0.25 } },
				-- hands out of both walls of a narrow passage
				hands = { size = "big", weight = 0, most = 1, from = 90, Module = "BothWalls", Card = { 1, 0.6 }, needs = { far = 70 } },
				-- when you put the page down and turn round
				turn = { size = "big", weight = 0, most = 1, from = 60, Module = "BehindYou", Card = { 1, 0.6 }, Through = { "page" }, needs = { friend = false, far = 80 } },
				-- the small room behind a hole, one of the two
				room = { size = "big", weight = 0, most = 1, from = 60, Module = "LooksIn", Card = { 0.65, 0.4 }, Deal = "hole", Through = { "hole", "hand" }, needs = { friend = false, far = 80 } },
				hole = { size = "big", weight = 0, most = 1, from = 60, Module = "HeadInHole", Card = { 1, 0.5 }, Deal = "hole", Through = { "hole", "hand" }, needs = { friend = false, far = 80 } },
				-- the three levers
				skulls = { size = "mid", weight = 0, most = 1, from = 20, Module = "Skulls", Card = { 1, 0.6 }, Through = { "hand" }, needs = { levers = { most = 1 } } },
				shoulder = { size = "mid", weight = 0, most = 1, from = 20, Module = "Shoulder", Card = { 1, 0.6 }, Through = { "hand" }, needs = { levers = { most = 1 }, friend = false } },
				cell = { size = "big", weight = 0, most = 1, from = 20, Module = "Cell", Card = { 1, 0.7 }, Through = { "hand", "hunter" } },
				-- "We put them down here instead"
				fall = { size = "mid", weight = 0, most = 1, from = 0, Module = "PutDown", Card = { 1, 0.5 }, Through = { "stair" } },
				-- somebody reads the map with you
				reads = { size = "mid", weight = 0, most = 2, from = 30, Module = "ReadsWithYou", Chance = { 1, 0.7 }, Through = { "page", "hand", "panel" }, needs = { far = 80 } },
				-- "The dead sit up when I call them"
				linen = { size = "mid", weight = 0, most = 1, from = 60, Module = "FortySecond", Card = { 1, 0.5 }, needs = { far = 80 } },
				-- the coffins that lean by the walls
				knock = { size = "small", weight = 0, most = 3, Module = "Knocks", Chance = { 0.5, 0.4 }, needs = { hears = true } },
				words = { size = "small", weight = 0, most = 2, Module = "Words", Chance = { 1, 0.7 } },
				coffin = { size = "mid", weight = 0, most = 1, from = 40, Module = "InCoffin", Chance = { 0.45, 0.35 } },
				-- the child who counts: a thread, and the only thing down here that ends well
				child = { size = "small", weight = 0, most = 1, from = 30, Module = "Counts", Thread = true, Card = { 1, 0.6 } },
				-- small ones that make a lid, a rope, a chest suspect
				tomb = { size = "mid", weight = 0, most = 1, from = 60, Module = "StoneLid", Card = { 0.6, 0.5 }, needs = { far = 80 } },
				rope = { size = "mid", weight = 0, most = 1, Module = "RopePulls", Card = { 1, 0.6 }, Through = { "hand" } },
				chest = { size = "small", weight = 0, most = 1, Module = "HoldsLid", Card = { 1, 0.6 }, Through = { "hand", "hole" } },
			},
			--[[
				BARE EARTH THAT CAN CARRY A FACE: the point between its eyes, and which way that wall looks. Reckoned on the saved
				place: the first sixteen come before the eyes on most of the shortest ways. `fit` is asked again at the moment
				itself, so one that no longer fits is simply left out.
			]]
			Walls = {
				{ 21.5, -65, -789.4, "E" }, { 55.8, -65, -906.3, "N" }, { -86.2, -64.2, -902.8, "N" }, { 45.8, -64.2, -855.5, "N" },
				{ -40.9, -64.2, -844, "E" }, { -18.2, -65, -798.6, "S" }, { 66.2, -65, -854.2, "W" }, { -73.2, -64.6, -802.6, "E" },
				{ 26, -65, -767.2, "S" }, { 61, -65, -849.4, "S" }, { -15, -64.2, -763, "W" }, { 66.5, -65, -770.9, "W" },
				{ 13.3, -65, -849.6, "S" }, { -64.6, -65, -765.6, "S" }, { 29.4, -65, -826.8, "N" }, { -17.7, -65, -819.6, "W" },
				{ 108.2, -65, -794.1, "N" }, { 10.5, -64.2, -890.7, "N" }, { -89.1, -65, -886.2, "E" }, { -116.6, -64.2, -927.7, "N" },
				{ 50.5, -64.6, -808, "W" }, { 6.4, -65, -806.5, "N" }, { -14.8, -64.2, -839.8, "W" }, { 76.6, -64.6, -782.7, "S" },
				{ -42.5, -65, -865.5, "E" }, { -81.2, -64.6, -847.3, "S" }, { -41, -64.2, -761, "E" }, { 30.4, -64.2, -877.7, "S" },
				{ -3.7, -65, -854.5, "N" }, { 57.4, -65, -793.1, "N" }, { 88, -65, -792.1, "N" },
			},
		},

		wood = {
			Area = 6,
			Root = "Decorations.Area6.Forest",
			Bodies = { "dead_buried", "dead_guard", "dead_burned", "dead_villager", "dead_buried" }, -- (the scarecrow keeps one of the buried to itself)
			Kinds = {
				twig = { size = "small", weight = 2.5, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "Twig", from = "side", far = { 16, 26 } }, { at = 1.1, say = "Twig", from = "side", far = { 12, 20 }, chance = 0.35 } } },
				leaves = { size = "small", weight = 1.5, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "Leaves", from = "behind", far = { 14, 22 } }, { at = 0.22, say = "Leaves", from = "behind", far = { 14, 22 } }, { at = 0.42, say = "Leaves", from = "behind", far = { 14, 22 } } } },
				branch = { size = "small", weight = 1, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "Branch", from = "side", far = { 28, 40 } } } },
				trunk = { size = "small", weight = 1, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "KnockWood", from = "side", far = { 24, 34 } }, { at = 0.9, say = "KnockWood", from = "side", far = { 24, 34 }, chance = 0.6 } } },
				step = { size = "small", weight = 1.5, Module = "Nothing", needs = { hears = true }, With = { { at = 0, say = "BareStep", from = "behind", far = { 9, 14 } } } },
				breath = { size = "small", weight = 1, most = 2, Module = "Nothing", needs = { still = 2, hears = true }, With = { { at = 0, say = "Breath", from = "ear" } } },
				cold = { size = "small", weight = 1, Module = "Nothing", With = { { at = 0, say = "ColdAir", from = "side", far = { 8, 12 } }, { at = 0.15, dim = { 0.7, 0.8, 0.5, 0.3 } } } },
				steps = { size = "small", weight = 3, most = 4, Module = "Steps", needs = { walks = 3, behind = 8, friend = false, far = 45, hears = true } },
				-- a burned one stands with its back to a trunk, and its head goes with you
				tree = { size = "mid", weight = 2, most = 3, Module = "BehindTree", needs = { walks = 1, far = 45 } },
				hand = { size = "mid", weight = 1.5, most = 2, Module = "Hand", needs = { walks = 1, ahead = 9, earth = true, far = 45 } },
				dark = { size = "big", weight = 2, most = 1, from = 100, Module = "LightsOut", needs = { ahead = 6, friend = false, far = 60, moved = 40 } },
				-- a stag's skull on a rope
				skull = { size = "big", weight = 2, most = 1, from = 60, Module = "FallingSkull", needs = { walks = 1.5, ahead = 8, far = 45, moved = 40 } },

				-- the first page of the wood, and whose shadow lies on it; and the road to the gate when three fires burn
				board = { size = "mid", weight = 0, most = 1, Module = "ShadowOnBoard", Told = true, Through = { "page", "hand", "panel", "hunter", "window", "idle" } },
				road = { size = "mid", weight = 0, most = 1, Module = "LastRoad", Told = true, Through = { "page", "hand", "panel", "hunter", "fight", "window", "idle", "slow" } },

				-- the eyes round the fire that has just caught
				eyes = { size = "mid", weight = 0, most = 3, from = 0, Module = "WatchTrees", Chance = { 1, 1 }, Through = { "hand", "hunter", "fight" } },
				-- the feet behind the fallen trunk
				feet = { size = "big", weight = 0, most = 1, from = 30, Module = "FeetBehind", Card = { 1, 0.7 }, needs = { far = 45 } },
				-- "Edwin went out for wood. I see his lantern from here."
				edwin = { size = "mid", weight = 0, most = 1, from = 0, Module = "Edwin", Thread = true, Card = { 1, 0.7 } },
				-- three knocks from inside the shed
				home = { size = "mid", weight = 0, most = 1, from = 20, Module = "SomebodyHome", Card = { 1, 0.7 }, needs = { hears = true, far = 45 } },
				-- the scarecrow whose head turns
				scarecrow = { size = "mid", weight = 0, most = 1, from = 0, Module = "Scarecrow", Thread = true, Chance = { 1, 1 } },
				-- your own lids, when you hold him with your look
				lids = { size = "small", weight = 0, most = 1, from = 0, Module = "TiredEyes", Thread = true, Chance = { 1, 1 }, Through = { "hunter" } },
				-- the crowns of the trees shake where he walks
				crowns = { size = "small", weight = 0, most = 1, from = 0, Module = "Crowns", Thread = true, Chance = { 1, 1 }, Through = { "hunter" } },
			},
		},
	},

	--======================================================================
	-- WHAT IT SOUNDS LIKE (Shared/Fear/Voice). Only clips that are in the game already, at other speeds. A Volume is the loudness
	-- wanted divided by the clip's own peak (tools/SoundMeter); none may be louder than 0.6, for a fright that hurts the ears is a
	-- bad one. `Peak` is written where it was measured. NOT ONE of these speeds has been listened to yet (Studio was closed).
	--======================================================================
	Sounds = {
		-- in the earth and the stone
		Scratch = { Id = "rbxassetid://83537427476660", Speed = { 1.6, 2 }, Volume = 0.25, Peak = 0.7, Far = 40 },
		ScratchOne = { Id = "rbxassetid://83537427476660", Speed = { 1.8, 2 }, Volume = 0.22, Peak = 0.7, Cut = 0.2, Far = 40 },
		Nails = { Id = "rbxassetid://9118627630", Speed = { 2, 2.3 }, Volume = 0.4, Cut = 0.15, Fade = 0.05, Far = 40 },
		StoneSlide = { Id = "rbxassetid://9118627392", Speed = { 0.32, 0.4 }, Volume = 0.8, Cut = 1.8, Fade = 0.3, Far = 90 },
		StoneShut = { Id = "rbxassetid://9118627392", Speed = 0.36, Volume = 0.7, Cut = 1, Fade = 0.2, Far = 60 },
		Wagon = { Id = "rbxassetid://9112778661", Speed = { 0.38, 0.42 }, Volume = 0.35, Cut = 1.8, Fade = 0.3, Far = 90 },
		Grains = { Id = "rbxassetid://9118627630", Speed = 0.6, Volume = 0.12, Cut = 1.2, Fade = 0.4, Far = 30 },
		Crumbs = { Ids = { "rbxassetid://9118627392", "rbxassetid://9118627630" }, Speed = { 1.5, 1.8 }, Volume = 0.18, Cut = 0.5, Far = 36 },
		EarthBreaks = { Id = "rbxassetid://9113484814", Speed = 0.8, Volume = 0.35, Peak = 0.63, Far = 40 },
		-- feet
		BareStep = { Ids = { "rbxassetid://9114523345", "rbxassetid://9114523358" }, Speed = { 1.3, 1.45 }, Volume = 0.55, Peak = 0.31, Near = 4, Far = 60 },
		-- (their own boots, a hair lower: configs/Audio.Steps)
		BootStep = { Ids = { "rbxassetid://9114523345", "rbxassetid://9114523358" }, Speed = { 0.74, 0.87 }, Volume = 0.2, Peak = 0.31, Near = 4, Far = 34 },
		SlowStep = { Ids = { "rbxassetid://9114523345", "rbxassetid://9114523358" }, Speed = { 1, 1.1 }, Volume = 0.4, Peak = 0.31, Near = 4, Far = 50 },
		-- breath and voice (our own)
		Breath = { Ids = { "rbxassetid://99607547033254", "rbxassetid://100255483573786" }, Speed = { 0.72, 0.8 }, Volume = 0.2, Peak = 0.7 },
		BreathIn = { Id = "rbxassetid://99998386357842", Speed = { 0.6, 0.7 }, Volume = 0.22, Peak = 0.7 },
		Cry = { Ids = { "rbxassetid://139712233475107", "rbxassetid://108413622318266" }, Speed = { 2, 2.2 }, Volume = 0.5, Peak = 0.7, Cut = 0.8, Far = 60 },
		CrySoft = { Ids = { "rbxassetid://139712233475107", "rbxassetid://108413622318266" }, Speed = { 2, 2.2 }, Volume = 0.28, Peak = 0.7, Cut = 0.7, Far = 50 },
		Hum = { Id = "rbxassetid://138785903528862", Speed = 1.4, Volume = 0.2, From = 19.45, Cut = 6.2, Fade = 0.8, Near = 10, Far = 90, Dull = 16 },
		-- iron, wood, rope
		Iron = { Id = "rbxassetid://9116799404", Speed = 2, Volume = 0.6, Cut = 0.5, Far = 60 },
		Hinge = { Id = "rbxassetid://9120829478", Speed = 0.65, Volume = 0.35, From = 0.35, Cut = 2, Fade = 0.3, Far = 70 },
		Creak = { Id = "rbxassetid://9120829478", Speed = { 0.6, 0.7 }, Volume = 0.45, From = 0.35, Cut = 2, Fade = 0.3, Far = 45 },
		Squeal = { Id = "rbxassetid://9120829478", Speed = { 1.9, 2.1 }, Volume = 0.3, From = 0.35, Cut = 0.4, Far = 45 },
		Chain = { Id = "rbxassetid://9113561873", Speed = 0.75, Volume = 0.3, Cut = 0.8, Fade = 0.2, Far = 80 },
		KnockWood = { Ids = { "rbxassetid://9120950231", "rbxassetid://9120946512" }, Speed = { 0.62, 0.7 }, Volume = 0.5, Far = 60 },
		KnockDull = { Id = "rbxassetid://9114543259", Speed = { 0.56, 0.6 }, Volume = 0.5, From = 0.68, Cut = 0.8, Far = 40 },
		Tick = { Id = "rbxassetid://9120950231", Speed = 0.7, Volume = 0.25, Cut = 0.2, Far = 26 },
		Neck = { Id = "rbxassetid://9120950231", Speed = { 1.7, 1.9 }, Volume = 0.3, Cut = 0.12, Fade = 0.05, Far = 26 },
		Rope = { Id = "rbxassetid://9120805879", Speed = { 0.55, 0.6 }, Volume = 0.6, Far = 60 },
		Snap = { Id = "rbxassetid://9120800171", Speed = 0.9, Volume = 0.5, Cut = 0.6, Far = 70 },
		Branch = { Id = "rbxassetid://9120800171", Speed = { 0.9, 1.35 }, Volume = 0.4, Cut = 0.4, Far = 90 },
		Twig = { Id = "rbxassetid://9120800171", Speed = { 1.6, 1.8 }, Volume = 0.16, Cut = 0.3, Far = 60 },
		Leaves = { Id = "rbxassetid://9118627630", Speed = { 2.2, 2.6 }, Volume = 0.16, Cut = 0.16, Fade = 0.06, Far = 45 },
		-- air and weight
		ColdAir = { Id = "rbxassetid://9114463219", Speed = { 0.45, 0.5 }, Volume = 0.45, From = 0.2, Cut = 1.4, Fade = 0.4, Far = 40 },
		Puff = { Id = "rbxassetid://9114463219", Speed = 0.9, Volume = 0.3, From = 0.2, Cut = 0.5, Far = 26 },
		Whoosh = { Id = "rbxassetid://9120972321", Speed = { 0.5, 0.6 }, Volume = 1, Peak = 0.35, Cut = 0.6, Far = 50 },
		Blow = { Id = "rbxassetid://9113484814", Speed = 0.47, Volume = 0.7, Peak = 0.63, Far = 60 },
		BlowSoft = { Id = "rbxassetid://9113484814", Speed = 0.5, Volume = 0.45, Peak = 0.63, Far = 50 },
		BodyDown = { Id = "rbxassetid://9113484814", Speed = { 0.42, 0.5 }, Volume = 0.7, Peak = 0.63, Near = 10, Far = 120 },
		Drag = { Id = "rbxassetid://9118627392", Speed = { 0.28, 0.32 }, Volume = 0.35, Cut = 2.5, Fade = 0.4, Near = 10, Far = 110 },
		Tear = { Id = "rbxassetid://9116282875", Speed = 0.65, Volume = 0.5, Peak = 0.72, From = 1.3, Cut = 0.35, Far = 50 },
	},
}

return table.freeze(Frights)
