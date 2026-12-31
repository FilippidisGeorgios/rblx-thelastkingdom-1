--!strict
--[[
	Config: RetiredTrials
	Trials that are no longer played, kept so that nothing is lost. Nothing reads this file.

	(`undead_archer`, named in two of them, has no entry in configs/Enemies since 0.67.0: the developer wants no archers of the dead.)

	[4] The Graveyard, "carry the fire": four braziers, graves that open section by section, the belfry bell. It gave its place to the
	Catacombs (2026-10-31, docs/systems/Catacombs.md): the burying ground is still in the yard behind the mountain, but its trial
	is not run. To bring it back, move this entry into `Trials.luau` and say what happens to the Catacombs.

	[6] The Great Hall, "the siege": board the four doors with planks, then hold the hall against three waves. It gave its place to the
	King's Wood (2026-11-03, docs/systems/Forest.md): the hall and its yard were moved to `ServerStorage.Assets.Retired.Area6`.

	[3] The Kitchens, "the broth": read a recipe, fetch four things, mind the pot, feed five of the dead, who turned back into villagers and
	walked with the party. The developer (2026-12-27): cooking and bodyguards are a chore, never again. The supper bell took its place.

	[3b] The Kitchens, "the supper bell" (2026-12-27 to 2026-12-30): ring it, and the dead come to eat; four cauldrons of fat to tip over
	them; and the cellar beside it, a deed. The Drowned Yards took the place of the stables and the kitchens; both old yards were
	moved to `ServerStorage.Assets.Retired.Area2` and `.Area3` (tools/BuildYards.luau). Its verbs stand in Trial/Supper and Trial/Cellar.

	[7] The Rows, "the prisoner": untie a man in the tavern and lead him to the gate. Nobody guards or leads anybody any more (the developer,
	    2026-12-27).
	[8] The Inner Ward, "the trench": a held pick, five lengths of digging. Now the siege engine opens the way.
	[5] The Smithy, "the forge and the burned door": three blows at a heat, then oil and fire carried to a door. Confusing and dull by the
	same word; the ram took its place (docs/systems/Works.md).

	[5b] The Smithy, "the ram" (2026-12-27 to 2026-12-31): stay by it and it rolls; the anvil, the woodyard and the mine beside it. The Great
	Pit was dug out of its ground; the old yard was moved to `ServerStorage.Assets.Retired.Area5` (tools/BuildPit.luau).
]]

local RetiredTrials: { [any]: any } = {
	--======================================================================
	-- 4 — Graveyard. Carry the fire.
	--
	-- Four braziers, one to each section of the burying ground. A torch burns
	-- for 25 seconds and is lit at the chapel altar (or at a brazier already
	-- alight); the braziers are 36 to 150 studs from it. Each section's graves
	-- keep giving up the dead until ITS brazier burns, so the order you light
	-- them in is the whole decision.
	--======================================================================
	[4] = {
		phases = {
			{
				id = "fire",
				hint = "Carry fire from the chapel to the braziers (%d of %d)",
				tasks = {
					{
						id = "braziers",
						kind = "light",
						braziers = "Decorations.Area4.GraveBraziers",
						sources = { "Decorations.Area4.Chapel.Altar" },
						torchSeconds = 25,
						holdSeconds = 2.2,
						sourceHoldSeconds = 0.7,
					},
				},
			},
		},

		pressure = {
			{
				id = "graves",
				kind = "rising",
				from = "start",
				braziers = "Decorations.Area4.GraveBraziers",
				graves = { "Decorations.Area4.NewGraves", "Decorations.Area4.Churchyard" },
				gravesPerSection = 6, -- graves in each section that can open
				interval = 9, -- seconds between pulses in a section
				burst = 2, -- the dead per pulse (before the party / depth curve)
				cap = 7, -- alive from one section at once (before the curve)
				stagger = 5, -- sections wake this many seconds apart
				enemies = {
					{ id = "undead_shambler", weight = 3 },
					{ id = "undead_runner", weight = 1 },
				},
				-- Every Nth pulse in a section carries a Gravedigger: the first heavy weapons.
				heavy = { id = "undead_brute_heavy", every = 4 },
			},
		},

		deeds = {
			{
				id = "bell",
				kind = "toll",
				rope = "Decorations.Area4.Belfry.BellRope",
				bell = "Decorations.Area4.Belfry.Bell",
				prize = "deed_graveyard_bell",
				-- What answers the bell: the hardest hour of the chamber.
				answer = {
					{ id = "undead_shambler", count = 5 },
					{ id = "undead_runner", count = 3 },
					{ id = "undead_brute_heavy", count = 1 },
				},
			},
		},
	},

	--======================================================================
	-- 6 — Great Hall. The siege.
	--
	-- The hall has four doorways and, on the Great Hall's own terms, a pause:
	-- 75 seconds in which to fetch planks and nail the doors (up to six a door,
	-- four seal it), then a horn, then three waves of spearmen and archers that
	-- come to the DOORS and break them. The barricades are things the dead
	-- attack, so the boards are health, not decoration. Boarding is a deed
	-- (nothing waits on it); the gate rises when the siege is cleared.
	--======================================================================
	[6] = {
		ownsWaves = true,

		phases = {
			{
				id = "hold",
				hint = "Board the doors, then hold the hall",
				tasks = {
					-- (the encounter `area_6` went on 2026-12-30: write its waves again before this trial comes back)
					{ id = "siege", kind = "siege", encounter = "area_6", grace = 75 },
				},
			},
		},

		pressure = {},

		deeds = {
			{
				id = "boards",
				kind = "board",
				hall = "Decorations.Area6.GreatHall",
				maxPlanks = 6,
				sealPlanks = 4,
				healthPerPlank = 150,
				nailHold = 1.1,
				racks = { { door = 2, planks = 8 }, { door = 4, planks = 8 } },
			},
		},
	},

	--======================================================================
	-- 3 — Kitchens. The recipe, the pot, the five.
	--
	-- Read the cook's parchment, fetch what it asks for (four of seven things,
	-- rolled each run), put it all in the pot in the kitchen hall and MIND it
	-- while it simmers (the smell draws the dead, and the pot only cooks while
	-- someone is near it), then take a ladle to each of five penned dead. They
	-- turn back into villagers and walk with the party through 4 to 6.
	--======================================================================
	[3] = {
		recipe = {
			title = "Marta's Broth",
			sign = "Marta, cook of the keep",
			intro = "If any of them ever come back from the Hollow, this is the broth that brought my sister round the winter the fever took the village. Do not ask me why it works. Bring me:",
			outro = "All of it into the great pot in the hall. Mind it until it speaks; they come to the smell, so keep your sword by you. Then a ladle to each, and do not be afraid of their eyes.",
			pick = 4,
			pool = {
				{ id = "flour", name = "Flour", line = "Flour, a good fistful, from the granary where the dry sacks were kept.", where = "Decorations.Area3.Granary", prop = "sack" },
				{ id = "salted_meat", name = "Salted Meat", line = "Salted meat, the oldest hams in the smokehouse.", where = "Decorations.Area3.Smokehouse", prop = "ham" },
				{ id = "herbs", name = "Herbs", line = "Thyme and sage, from the kitchen garden.", where = "Decorations.Area3.Garden", prop = "herbs" },
				{ id = "well_water", name = "Well Water", line = "A bucket from the well. The water there never turned.", where = "Decorations.Area3.Well", prop = "bucket" },
				{ id = "turnips", name = "Turnips", line = "Turnips from the garden, as many as a hand will hold.", where = "Decorations.Area3.Garden", prop = "crate" },
				{ id = "ale", name = "Ale", line = "A little ale from the dairy cellar, for body.", where = "Decorations.Area3.Dairy", prop = "cask" },
				{ id = "salt", name = "Salt", line = "A crock of salt from the store.", where = "Decorations.Area3.Store", prop = "crock" },
			},
		},

		phases = {
			{
				id = "read",
				hint = "Find the cook's parchment in the kitchen hall",
				tasks = { { id = "parchment", kind = "read", at = "Decorations.Area3.KitchenHall.Table", title = "Marta's Broth", sign = "Marta, cook of the keep", recipe = true } },
			},
			{
				id = "gather",
				hint = "Gather what the recipe asks for (%d of %d)",
				tasks = { { id = "ingredients", kind = "gather" } },
			},
			{
				id = "cook",
				hint = "Put the ingredients in the pot (%d of %d)",
				tasks = {
					{ id = "pot", kind = "cook", pot = "Decorations.Area3.KitchenHall.Cauldron", simmerSeconds = 30, mindRadius = 22, portions = 5 },
				},
			},
			{
				id = "feed",
				hint = "Take the broth to the penned (%d of %d)",
				tasks = {
					{
						id = "penned",
						kind = "feed",
						near = "Decorations.Area3.Well",
						radius = 80,
						gateToward = "Decorations.Area3.KitchenHall.Cauldron",
						holdSeconds = 2.5,
						penned = {
							{ dead = "undead_shambler", cure = "cured_villager" },
							{ dead = "undead_shambler", cure = "cured_villager" },
							{ dead = "undead_shambler", cure = "cured_villager" },
							{ dead = "undead_archer", cure = "cured_villager_bow" },
							{ dead = "undead_archer", cure = "cured_villager_bow" },
						},
						lines = {
							"\"...Marta? Is that her pot? Gods, the smell of it.\"",
							"\"I was in the yard. I was in the yard and then I was here.\"",
							"\"Forty years? That is not possible. My daughter was six.\"",
							"\"I remember the bell. I remember it did not stop.\"",
							"\"Give me a bow. I will not stand behind you for this.\"",
						},
					},
				},
			},
		},

		pressure = {
			{
				id = "smell",
				kind = "tide",
				from = "signal:simmer",
				untilPhase = "cook",
				spawns = {
					"Battleground.Chamber3.Spawns.North",
					"Battleground.Chamber3.Spawns.East",
					"Battleground.Chamber3.Spawns.West",
				},
				interval = 7,
				burst = 2,
				cap = 8,
				enemies = {
					{ id = "undead_shambler", weight = 3 },
					{ id = "undead_runner", weight = 1 },
				},
			},
		},

	},

	--======================================================================
	-- 5 — Smithy. THE SPIKE. The forge, and the door that is burned.
	--
	-- Two jobs, in any order, in a yard full of men-at-arms and bows: work the
	-- forge (three blows at a heat that will not hold, then a temper that
	-- changes how you fight for the rest of the run), and burn the timber door
	-- out of the yard (oil from the far west, fire from the forge, the door at
	-- the far east: the longest carry in the game). Two deeds beside them: the
	-- woodyard (planks for the Great Hall) and the mine (gold, and the pickaxe
	-- the Inner Ward will want).
	--======================================================================
	[5] = {
		phases = {
			{
				id = "work",
				hint = "Temper your blade at the forge, and burn the door",
				mode = "all",
				tasks = {
					{
						id = "forge",
						kind = "forge",
						hearth = "Decorations.Area5.Smithy.ForgeHearth",
						bellows = "Decorations.Area5.Smithy.ForgeBellows",
						anvil = "Decorations.Area5.Smithy.ForgeAnvil",
						rounds = 3,
						decaySeconds = 55,
						pump = 0.14,
						pumpHold = 0.45,
						strikeHold = 1.0,
						strikeCost = 0.38,
						thresholds = { 0.70, 0.76, 0.82 },
						tempers = {
							edge = { name = "Edge", damage = 1.18, text = "an edge that bites deeper (+18% damage)" },
							point = { name = "Point", reach = 3, text = "a point that reaches further (+3 studs)" },
							weight = { name = "Weight", damage = 1.4, cooldown = 1.35, pierce = 0.6, text = "a weight that breaks things (+40% damage, slower swing, plate does not stop it)" },
						},
					},
					{
						id = "door",
						kind = "burn",
						oilStore = "Decorations.Area5.OilStore",
						torchRack = "Decorations.Area5.TorchRack",
						fire = "Decorations.Area5.Smithy.ForgeHearth",
						jars = 2,
						torchSeconds = 50,
						pourHold = 1.2,
						setHold = 1.4,
						takeHold = 0.8,
					},
				},
			},
		},

		pressure = {},
	},

	--======================================================================
	-- 7 — The Rows. The prisoner.
	--
	-- A villager is tied to a chair in the tavern. Untie him (a held twenty
	-- seconds, kept if you break off) and bring him to the gate alive, through
	-- the maze of lanes, with the chamber's waves on you and the dead going for
	-- him as much as for you. If he dies a second is found, and a third; if he
	-- lives to the end of the run the whole team earns more gold. Three letters
	-- in three houses are the deed.
	--======================================================================
	[7] = {
		phases = {
			{
				id = "rescue",
				hint = "Free the prisoner in the tavern, and bring him to the gate",
				tasks = {
					{
						id = "prisoner",
						kind = "rescue",
						chair = "Decorations.Area7.Tavern.PrisonerChair",
						enemy = "prisoner_villager",
						seconds = 20,
						reach = 28,
						retries = 2,
						respawnDelay = 18,
						lines = {
							"\"The gate road. Is it still there? Take me to it. Please.\"",
							"\"They kept me for the bell. I never learned what the bell wanted.\"",
							"\"Keep walking. I will be behind you and I will not stop.\"",
						},
					},
				},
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
						at = "Decorations.Area7.ClerksHouse.Table",
						title = "The Clerk's Last Entry",
						sign = "Hobb Tarrow, clerk of the Rows",
						lines = {
							"Muster of the Rows, the fourth winter after the Company marched. Households answering: nineteen of sixty-one.",
							"The king's heralds still ride the road each new moon, reading the names of the absent out of the great book. They read them very loud. I think he believes they can hear.",
							"No grain from the keep since Candlemas. The bells ring the hours and the hours are wrong.",
							"If this is found: the Company's names are in the third drawer, under the star. Whoever comes home should have them back.",
						},
					},
					{
						at = "Decorations.Area7.WidowsHouse.Table",
						title = "To Edric, in the north",
						sign = "Your Maud",
						lines = {
							"The boy asks every night whether the road is open. I say it is, and he sleeps.",
							"They say the king went down under the keep to bring something up. They say the bells did not stop for nine days. I have shut the south shutters and I do not look at the keep any more.",
							"The dead stand in the lane in the mornings now and they do not seem to know why. Old Pell is among them. I put out his boots.",
							"Come home. Come home before the winter, if there is still a home.",
						},
					},
					{
						at = "Decorations.Area7.Cottage.Table",
						title = "A Child's Drawing",
						sign = "charcoal, on the back of a bill of lading",
						lines = {
							"A tall house with a red light at the top. A great star falling on it, gold where the child had a gold stub to use.",
							"Under it a stick figure in a crown, and a smaller figure holding its hand. Letters, uneven: PAPA SAYS THE KING IS SAD.",
							"At the bottom, in a grown hand: Do not let her draw it again.",
						},
					},
				},
			},
		},
	},

	--======================================================================
	-- 8 — The Inner Ward. The line, and the way out under the arch.
	--
	-- The tower fell across the ward and the arch over the passage came down
	-- with it. The only way on is to cut a trench through the heap: a held pick,
	-- five lengths of it, a timber frame at the end of each. Hands off and it
	-- slips back, as far as the last frame. Every frame set is noise, and the
	-- noise carries to the far end of the ward: a surge for each, the last of
	-- them the line's own guard in plate. The fallen tower is the one high
	-- ground; the two slopes of rubble up to it are the only way up. Three
	-- papers in the camp, and the broken mangonel, are the deeds.
	--======================================================================
	[8] = {
		phases = {
			{
				id = "dig",
				hint = "Dig out the buried passage: frames set %d of %d",
				tasks = {
					{
						id = "passage",
						kind = "dig",
						seconds = 26,
						bare = 0.45,
						fall = 0.8,
						hands = 0.5,
					},
				},
			},
		},

		pressure = {
			{
				id = "surge1",
				kind = "surge",
				from = "signal:shore1",
				warn = "A drum, far off in the ward. They heard the picks.",
				delay = 12,
				groups = {
					{ id = "undead_shambler", count = 3, spawn = "Battleground.Chamber8.Spawns.East", spread = 14 },
					{ id = "undead_runner", count = 2, spawn = "Battleground.Chamber8.Spawns.West", spread = 12 },
				},
			},
			{
				id = "surge2",
				kind = "surge",
				from = "signal:shore2",
				warn = "Horns on the east wall. Men-at-arms are coming along the line.",
				delay = 12,
				groups = {
					{ id = "undead_spearman", count = 3, spawn = "Battleground.Chamber8.Spawns.West", spread = 12 },
					{ id = "undead_archer", count = 2, spawn = "Battleground.Chamber8.Spawns.East", spread = 12 },
				},
			},
			{
				id = "surge3",
				kind = "surge",
				from = "signal:shore3",
				warn = "Plate on stone, from the far side of the ward. Something heavy is walking.",
				delay = 10,
				groups = {
					{ id = "undead_knight", count = 1, spawn = "Battleground.Chamber8.Spawns.East", spread = 4, flat = true },
					{ id = "undead_shambler", count = 3, spawn = "Battleground.Chamber8.Spawns.West", spread = 14 },
				},
			},
			{
				id = "surge4",
				kind = "surge",
				from = "signal:shore4",
				warn = "The bells have stopped. The line's own guard has begun to march.",
				delay = 10,
				groups = {
					{ id = "undead_knight", count = 1, spawn = "Battleground.Chamber8.Spawns.West", spread = 4, flat = true },
					{ id = "undead_knight", count = 1, spawn = "Battleground.Chamber8.Spawns.East", spread = 4, flat = true },
					{ id = "undead_brute_heavy", count = 1, spawn = "Battleground.Chamber8.Spawns.East", spread = 6, flat = true },
					{ id = "undead_runner", count = 3, spawn = "Battleground.Chamber8.Spawns.West", spread = 14 },
				},
			},
		},

		deeds = {
			{
				id = "papers",
				kind = "letters",
				prize = "deed_ward_papers",
				letters = {
					{
						at = "Decorations.Area8.Camp.Trestle",
						title = "Order of the Day",
						sign = "Marshal Aldous Venn, under the Company's star",
						lines = {
							"The line holds at the palisade. The tower holds at the line. Nobody leaves the ward by the arch; the arch is the king's, and it is shut.",
							"The sappers will mine the keep road by night in case the hollow comes up that way. They will say nothing to the families. The hospital will say nothing to the families.",
							"If the bells begin again, we do not answer them. That is an order. I do not wish to hear that any man has answered them.",
						},
					},
					{
						at = "Decorations.Area8.Camp.Table",
						title = "The Surgeon's Tally",
						sign = "Ilse Marrow, field surgeon",
						lines = {
							"Cots: 31. Linen: for nine. Bone-saws: two, one bent. Poppy: none since the fourth week.",
							"Cause of death, this week. Fever: 3. The line: 11. Not the line, not the fever: 17. These are men who lie down quietly in the morning and are still lying down at noon, and I have stopped writing why.",
							"The cold comes up the ward from the keep. It is not the winter's cold. The candles lean toward it.",
						},
					},
					{
						at = "Decorations.Area8.MarshalsHouse.Table",
						title = "Unsent: to the King",
						sign = "A. Venn, never sealed",
						lines = {
							"Majesty. I have held the line forty days and forty nights and on the forty-first the tower fell on its own, with no hand near it and no gun, as if the stone had grown tired.",
							"My sappers dig toward the keep and are met, I will not say by what. They come back, those that come back, and ask me when you will come out.",
							"If you can hear me down there: the Company is not coming. They went north the winter before the star fell. It is only us. Come out, my king, and let the bells be.",
						},
					},
				},
			},
			{
				id = "mangonel",
				kind = "mangonel",
				model = "Decorations.Area8.Camp.Mangonel",
				stones = 4,
				splash = 15,
				damage = 190,
				minRange = 40,
				maxRange = 150,
				windSeconds = 4,
				prize = "deed_ward_mangonel",
			},
		},
	},

	--======================================================================
	-- 3 — Kitchens. The supper bell (2026-12-27; the cook's broth and the villagers it cured are kept in `RetiredTrials`).
	--
	-- The yard is quiet until somebody rings the supper bell. Then every dead one in it comes to eat, in three courses, and round
	-- the bell hang four cauldrons of burning fat: pull a chain and it goes over on whoever stands before it. When the last
	-- course is down the gate opens. Everything stands in one place and nothing is carried (Trial/Supper, configs/Works).
	--======================================================================
	SupperBell = {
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
				crawlers = { count = 2 },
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
	Ram = {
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
				prize = "deed_smithy_planks", -- (what it held is the overseer's chest of the Great Pit now: configs/Loot deed_pit_count)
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
}

return table.freeze(RetiredTrials)
