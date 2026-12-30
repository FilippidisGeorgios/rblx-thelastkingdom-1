--!strict
--[[
	Config: Catacombs
	The numbers of area 4, the Catacombs (docs/systems/Catacombs.md): how big the passages are, how loud things are, how the
	big blind dead one listens, how many crawlers, what the papers say. The floor plan itself is `CatacombsMaze.luau`
	(written by tools/catacombs_plan.js); the earth it is dug in is made by `tools/BuildTombs.luau`.

	WORDS. *Cell* = one square of the floor plan (16 studs). *Passage* = a tunnel in the earth, about 9 wide and 9 high. *Hole* =
	a small round hole in a wall that a crouched body can enter, with a tiny room behind it: treasure, and a place to hide.
	*The Doctor* = the big blind dead one. *Noise* = anything that can be heard: he goes to the loudest thing he heard last.

	2026-12-27, the developer's word: shorter (they walked 30 to 40 minutes in it), darker, 60% fewer dead, a hall in the middle
	with a map, no crawling through holes from one passage to the next, he kills at a touch and never dies, he hears a crouched
	body only from 5 studs.

	Read via: Config.get("Catacombs")
]]

local Catacombs = {
	Area = 4,

	--======================================================================
	-- WHERE THE PLAN STANDS (studs): far under the yard of area 4.
	--======================================================================
	Layout = {
		Pitch = 16, -- from the middle of a cell to the middle of the next (4 voxels of earth)
		X0 = -124, -- west edge of the plan
		ZTop = -748, -- north edge of the plan (south is -z)
		FloorY = -70, -- the floor (a little uneven: the middle of a passage is level)
		HalfWidth = 4.7, -- half a passage
		PassageHeight = 9.6, -- in the middle of a passage
		HallHeight = 15,
	},

	-- The two deep stairs: round shafts with a spiral stair round an open well, from the ground (y 2) to the floor.
	Stairs = {
		-- Turns is NOT a round number on purpose: the last step must stand IN the doorway at the foot (west, 180 degrees, for the
		-- way down; east, 0 degrees, for the way up), and the first step leaves the top landing (north, 90; south, 270).
		Down = { X = 141, Z = -786.75, Radius = 14, Well = 6, Top = 2, Bottom = -70, Turns = 2.75, Clockwise = true, Door = 180, Landing = 90 },
		Up = { X = -152, Z = -923.25, Radius = 14, Well = 6, Top = 2, Bottom = -70, Turns = 3.25, Clockwise = false, Door = 0, Landing = 270 },
	},

	--[[
		THE HILL. The whole yard is an old burial hill; nobody crosses it above the ground. Two hollows are dug in it: one from
		the gate of area 3 to the mouth of the way down, one from the mouth of the way up to the gate of area 5.
		Each: the box of its floor { x0, x1, z0, z1 } and the mouth it leads to.
	]]
	Hill = {
		X0 = -181, X1 = 181, Z0 = -973, Z1 = -737, -- from castle wall to castle wall
		Ground = 2,
		Top = 58, -- how high it is in the middle
		Rim = 30, -- and at the castle's walls
		Bank = 15, -- the earth round a hollow goes straight up this far, then leans back
		In = { x0 = 124, x1 = 181, z0 = -764, z1 = -737 },
		Out = { x0 = -181, x1 = -128, z0 = -973, z1 = -946 },
		MouthHalf = 5, -- half the width of a mouth
		MouthHeight = 11,
	},

	--======================================================================
	-- LIGHT AND DARK
	--======================================================================
	-- Below this height (studs) nothing a body carries gives light but the lantern: a blade's glow is put out (LanternService).
	DarkBelow = -20,
	-- The lantern the table gives (it is carried for the rest of the run: the forest will need it). It reaches 2/5 of what it
	-- did (2026-12-30, the developer: "if 5/5 was how far the lamp reached, take 3/5 away"; it was 23.6, and 29.5 before that).
	-- So short a light cannot reach the next passage either, where a weak machine draws it without shadows.
	Lantern = {
		Item = "lantern",
		Range = 9.4,
		Brightness = 1.68,
		Color = Color3.fromRGB(255, 224, 172),
		-- the lanterns of the others, as each player's own screen shows them (Shared/LanternLight, LanternShadeController):
		-- a share of their light and reach, and all within Near studs of you together no more than Sum lanterns
		Others = { Share = 0.5, Reach = 0.75, Near = 40, Sum = 0.9 },
		Outside = 0.3, -- share of it that is left where there is other light (the yards, the houses), each player's own eyes: LanternShadeController
		Shadows = true, -- the walls stop the light (without it the passages would glow through the earth)
	},
	-- What a candle or a lamp at a table gives: only near.
	Candle = { Range = 7, Brightness = 1.0, Color = Color3.fromRGB(255, 176, 96) },

	--======================================================================
	-- NOISE. Every number is "how far the sound carries along the passages, in studs". Earth stops it, so a loud noise in the
	-- next passage is far away for the Doctor. A crouched step is so quiet that it is measured straight, from body to body.
	--======================================================================
	Noise = {
		StepWalk = 26, -- an upright body walking (he was too quick to find you at 33): much farther than your light goes
		StepRun = 52, -- running (speed over RunSpeed)
		StepCrouch = 5, -- a crouched body that moves, measured straight. A body that is still makes nothing at all
		RunSpeed = 17,
		Hit = 42, -- a blow that lands
		Kill = 48, -- a dead one going down
		Blade = 62, -- a blade that meets nobody and rings on stone or iron (2026-12-30): louder than any blow that lands
		Knock = 36, -- the same on wood
		Arrow = 56, -- an arrow in the wall, or in him: he goes to where it struck
		Lever = 112,
		Chest = 20,
		Bell = 400, -- a bell pulled: heard everywhere, at the bell
		-- how often a moving body makes its sound (seconds), and the loudest one remembered counts for this long
		StepEvery = 0.45,
		Remember = 8,
	},

	--======================================================================
	-- THE DOCTOR (the big blind one). He is not killed: arrows and blades only tell him where to go.
	--======================================================================
	Doctor = {
		Id = "plague_doctor",
		MaxHealth = 1500,
		-- studs a second (a crouched player does 8, a walking one 16). 17% faster since 2026-12-30, the developer's word (they
		-- were 7, 10.5, 13.5, 14.5): while he follows your steps you cannot stroll away any more, and in the hunt after the last
		-- lever only running keeps you before him
		Speeds = { Prowl = 8.2, Investigate = 12.3, Chase = 15.8, Hunt = 17 },
		RunFrom = 14, -- from this many studs a second his body runs, below it he strides
		KillReach = 2.4, -- from the middle of him to the middle of you: he has to touch you. By the wall of a passage he goes past
		HoldSeconds = 2.6, -- he stands over the one he has caught
		Windup = 0.16, Strike = 0.2, Recover = 2.24, -- his hands come up, are on you, and stay (the picture only: the touch is the end)
		SearchSeconds = 5, -- he stands and listens where the noise was
		ListenSeconds = 2.5, -- a breath at each stop of his round
		ChaseCells = 4, -- he takes up the chase of a body he keeps hearing within this many cells
		--[[
			HE COMES AND HE GOES (2026-12-30; Domain/DoctorBrain). "Near" is this many studs along the passages. The longer nobody
			has been near him, the surer his next stop is two or three cells from somebody: from Least at once to Most after Lonely
			seconds. After Enough seconds about them without a catch he goes as far away as there is, and they can breathe
			(those seconds are forgotten Forget times as fast while he is alone).
		]]
		Pull = { Near = 46, Least = 0.15, Most = 0.9, Lonely = 70, Enough = 32, Forget = 1.5 },
		SpawnHall = "study",
		HomeHall = "study", -- after he has caught someone he goes back here
	},

	--======================================================================
	-- THE CRAWLERS: 7 for one player, 10 for eight (2026-12-30: the developer's "7 to 10 in each area"; about 7 it was already)
	--======================================================================
	Crawlers = {
		Many = { count = 7, full = 10 }, -- one to a niche: the plan has ten niches
		Detection = 20, -- they notice you only this close
	},

	--======================================================================
	-- THE ERRAND: three levers, in any order; the third opens the gate and the door behind it, and he comes running.
	--======================================================================
	Errand = {
		Levers = 3,
		LeverHold = 1.4,
		BellHold = 0.8,
		BellCooldown = 30,
		LanternHold = 0.8,
		HuntSeconds = 45, -- how long he hunts after the last lever
	},

	--======================================================================
	-- THINGS TO FRIGHTEN WITH (tools/BuildTombs)
	--======================================================================
	-- Small, scratched into the wall at the height of the eyes, few (2026-12-27: they were 28, and large).
	Writings = { "HE HEARS", "STAND STILL", "SHH", "DO NOT RU-", "HELP M-" },

	--======================================================================
	-- SOUNDS. Replace an Id and nothing else changes.
	--======================================================================
	-- What the player's own senses do below the ground (Client/Controllers/DreadController). Roblox's own library sounds.
	Dread = {
		Drone = { Id = "rbxassetid://9114353261", Volume = 0.35 }, -- a deep, uneasy rumble, always there below the ground
		--[[
			THE HEART (2026-12-30, the developer: "stronger beats, and let one feel it on his screen, when he is near"). It
			quickens as he comes near, and with every beat the edges of the picture close in, the picture draws together by a hair,
			the flame in the hand dips and the phone or the gamepad knocks.
			`Beat`: ONE beat as a clip, { Id, Start, Cut, Volume }: then every beat is played by itself, exactly with its picture,
			`Rate` times a minute (far, near). Until one is measured in Studio the library's long clip runs (`Speed`,
			`Quicken`) and the picture follows its loudness.
		]]
		Heart = { Id = "rbxassetid://9043365842", Volume = 1.8, Speed = 0.9, Quicken = 0.7, Rate = { 62, 150 }, Beat = nil :: any },
		HeartFrom = 55, -- studs from the one who hunts at which it begins
		HeartTo = 8, -- and at which it is at its strongest
		Edges = { Depth = 0.44, Steady = 0.14, Beat = 0.56 }, -- the dark at the edges at its feet: all the time, and with each beat
		Throb = 1.4, -- degrees the picture draws together with each beat
		Dip = 0.34, -- how much of its light the lantern loses with each beat
		Waver = 0.1, -- how much the lantern wavers all the time
		Shrink = 0.4, -- how much of its reach it loses when he is at its feet
	},

	Sounds = {
		-- Measured clips of Roblox's licensed library (docs/systems/Sound.md). The levers, bells, gates, doors and lids are not
		-- here: they sound where they are drawn (configs/Audio, Client/Controllers/FixtureController).
		Stomp = { Id = "rbxassetid://9114523345", Speed = 0.46, Volume = 2.6, Reach = 90 }, -- the Doctor's step: a foot on stone, slowed
		Roar = { Id = "rbxassetid://9116799404", Speed = 0.55, Volume = 2.2, Reach = 110 }, -- he has heard someone: iron groaning, not a voice
	},

	--======================================================================
	-- WHAT IS WRITTEN. English, because it is shown in the game. Short: a line that begins with "- " is a point of a list.
	--======================================================================
	Entrance = {
		title = "Before you go down",
		sign = "the last mason",
		lines = {
			"- Take the lantern.",
			"- He is blind. He hears.",
			"- If he is near: stand still.",
			"- Three levers open the way out.",
		},
	},

	-- The names on the map (Client/UI/MapUi draws it; where they stand comes from the plan).
	Map = {
		title = "Map",
		sign = "from memory",
		places = {
			{ hall = "start", name = "Way down" },
			{ hall = "centre", name = "The hall" },
			{ hall = "ossuary", name = "The bones", lever = true },
			{ hall = "study", name = "His room", lever = true },
			{ hall = "gaol", name = "The cells", lever = true },
			{ hall = "gatehall", name = "The gate" },
			{ hall = "exit", name = "Way out" },
		},
	},

	Pages = {
		{
			title = "The gravedigger",
			sign = "Osric Thane",
			lines = {
				"- 912 dead this winter.",
				"- No ground left for them.",
				"We put them down here instead.",
			},
		},
		{
			title = "The physician, first page",
			sign = "Lucan Verrow",
			lines = {
				"The dead sit up when I call them.",
				"41 so far.",
				"The Warden calls it a miracle.",
			},
		},
		{
			title = "The physician, last page",
			sign = "written blind",
			lines = {
				"They tried it on me.",
				"- I do not see any more.",
				"- I hear every step.",
				"I am very big now, and very sorry.",
			},
		},
		{
			title = "Chalk, low on the wall",
			sign = "a child",
			lines = {
				"400 steps to the door.",
				"It does not open from here.",
				"Mother has been quiet a long time.",
			},
		},
	},
}

return table.freeze(Catacombs)
