--!strict
--[[
	Config: Works
	The big things a party works while the dead come at them (2026-12-27, the developer: "δράση, όχι δουλειές"):

	  Supper   area 3, the kitchens. Ring the supper bell and every dead one in the yard comes to eat. Four cauldrons of
	           burning fat hang round the bell: pull a chain and it goes over on whoever stands before it. (Trial/Supper)
	  Ram      area 5, the smithy. A ram on wheels rolls to the timber gate as long as somebody stays by it and none of the
	           dead is at it. At the gate, swing it three times. (Trial/Ram)
	  Breach   area 8, the inner ward. The way out is buried: the siege engine throws three stones at the heap. (Trial/Breach)
	  Home     area 7, the Rows. A voice, a house, a wooden horse; then the bells. (Trial/Home)

	What stands where is put there by tools/BuildWorks.luau from these same numbers; how it moves is Shared/Anim/WorksMotion,
	drawn by each player's own game (Client/Controllers/WorksController).

	Groups of the dead: { id, count, from }: `count` is for one player in the first area; Trial/Horde multiplies it by the
	party and the depth (configs/Difficulty). `flat` ones only by the party.

	Read via: Config.get("Works")
]]

local V = Vector3.new

local Works = {
	--======================================================================
	-- 3: THE SUPPER BELL
	--======================================================================
	Supper = {
		Bell = V(16, 2, -577),
		-- where each post stands, and which way its cauldron goes over (away from the bell)
		Cauldrons = {
			{ at = V(16, 2, -563), face = V(0, 0, 1) },
			{ at = V(2, 2, -577), face = V(-1, 0, 0) },
			{ at = V(16, 2, -591), face = V(0, 0, -1) },
			{ at = V(30, 2, -577), face = V(1, 0, 0) },
		},
		-- the burning fat on the ground: from under the cauldron this far out, this wide, for this long
		Fire = { Long = 15, Wide = 10, Seconds = 7, Every = 0.4, Damage = 26 },
		Pour = 0.7, -- seconds from the pull to the fire on the ground
		Ready = 14, -- and until it is full and hot again
		PullHold = 0.25,
		RingHold = 0.5,
		-- the courses: each comes when the one before is down (or after `Patience` seconds with a few still about)
		Patience = 40,
		Breath = 4, -- seconds between two courses: the bell rings by itself
		Courses = {
			{
				say = "They heard it. Pull a chain: the fat burns whoever stands before it.",
				groups = {
					{ id = "undead_shambler", count = 3, from = "North" },
					{ id = "undead_shambler", count = 2, from = "West" },
				},
			},
			{
				say = "The bell rings by itself. More of them.",
				groups = {
					{ id = "undead_shambler", count = 3, from = "East" },
					{ id = "undead_runner", count = 2, from = "West" },
				},
			},
			{
				say = "The last ones, and something heavy with them.",
				groups = {
					{ id = "undead_shambler", count = 3, from = "North" },
					{ id = "undead_runner", count = 2, from = "East" },
					{ id = "undead_brute_heavy", count = 1, from = "West", flat = true },
				},
			},
		},
	},

	--======================================================================
	-- 5: THE RAM
	--======================================================================
	Ram = {
		-- its way, from where it stands to the gate (the last point is worked out from the gate itself)
		Way = { V(0, 2, -1100), V(34, 2, -1116), V(76, 2, -1118), V(112, 2, -1146), V(147, 2, -1178) },
		Stop = 17.2, -- its middle stands this far before the gate: its head just touches when it swings
		Reach = 13, -- somebody this near keeps it rolling
		Held = 9, -- one of the dead this near stops it
		Speed = 5.4, -- studs a second with one player
		Each = 1.2, -- and more for each one more
		Most = 8.5,
		SwingHold = 0.7,
		Swings = 3,
		Between = 2.4, -- seconds before it can be swung again
		-- when it has gone this share of the way (or at this blow), these come
		Surges = {
			{
				at = 0.16, say = "They hear the wheels.",
				groups = { { id = "undead_shambler", count = 3, from = "East" }, { id = "undead_runner", count = 1, from = "North" } },
			},
			{
				at = 0.45, say = "More of them, from the wall.",
				groups = { { id = "undead_spearman", count = 2, from = "East" }, { id = "undead_shambler", count = 2, from = "West" } },
			},
			{
				at = 0.74, say = "Keep it rolling. Do not let them hold it.",
				groups = { { id = "undead_runner", count = 3, from = "West" }, { id = "undead_archer", count = 1, from = "North" } },
			},
			{
				blow = 1, say = "Something heavy heard that.",
				groups = { { id = "undead_brute_heavy", count = 1, from = "West", flat = true }, { id = "undead_shambler", count = 2, from = "North" } },
			},
		},
	},

	--======================================================================
	-- 7: HOME
	--======================================================================
	-- (what comes is more than what stands here: a later area multiplies its numbers, configs/Scaling; alone, about eighteen in all)
	Home = {
		House = "Decorations.Area7.WidowsHouse",
		Mother = V(47.2, 4.05, -1678.3), -- her feet: at the back window, looking out, her back to the door
		Bed = V(58.6, 4.05, -1677.2), -- the middle of the child's bed, its head to the back wall
		Candle = V(49.6, 7.36, -1669.05), -- on the sill of the front window: the light kept for forty years
		Near = 9.5, -- somebody this near, and she is gone
		TakeHold = 0.6,
		Quiet = 1.6, -- seconds between the horse and the first stroke of the bells
		Rise = 32, -- seconds the gate takes to go up
		Between = V(104, 2, -1694), -- half way from the house to the gate: the dead come up round this
		Surges = {
			{ at = 0.5, groups = { { id = "undead_shambler", count = 3, from = "North" } } },
			{ at = 11, groups = { { id = "undead_runner", count = 1, from = "West" }, { id = "undead_spearman", count = 1, from = "East" } } },
			{ at = 21, groups = { { id = "undead_runner", count = 1, from = "North" }, { id = "undead_shambler", count = 1, from = "West" } } },
		},
		Bell = { Id = "rbxassetid://98776183972329", Speed = 0.8, Volume = 0.7, Reach = 700 },
		Gate = { Id = "rbxassetid://9119077404", Speed = 0.9, Volume = 0.8, Reach = 260 }, -- a ratchet, tooth by tooth
	},

	--======================================================================
	-- 8: THE BREACH
	--======================================================================
	Breach = {
		Shots = 3, -- a third of the heap each
		-- where the engine stands, and what it throws at (the middle of the heap; how high, for each stone)
		Engine = V(-147, 2, -1887),
		At = { V(-153, 21, -1962), V(-152, 13, -1960), V(-153, 6, -1958) },
		Wind = 2.8, -- seconds at the windlass
		-- the heap over the way out: from the wall's foot into the yard
		Heap = { Middle = V(-153, 2, -1980), Wide = 46, High = 25, Deep = 26 },
		Surges = {
			{
				blow = 1, say = "A drum, far off in the ward. They heard the stone fall.",
				groups = { { id = "undead_shambler", count = 2, from = "East" }, { id = "undead_runner", count = 1, from = "West" } },
			},
			{
				blow = 2, say = "Plate on stone. Something heavy is walking.",
				groups = { { id = "undead_knight", count = 1, from = "East", flat = true }, { id = "undead_spearman", count = 1, from = "West" }, { id = "undead_shambler", count = 1, from = "North" } },
			},
		},
	},

	Sounds = {
		Pour = { Id = "rbxassetid://9114463219", Speed = 0.5, Volume = 0.9, Reach = 110 },
	},
}

return table.freeze(Works)
