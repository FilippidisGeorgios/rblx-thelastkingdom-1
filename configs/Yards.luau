--!strict
--[[
	Config: Yards
	Every number and every word of the DROWNED YARDS (areas 2 and 3 as one place, docs/systems/DrownedYards.md): where the lake
	lies and how high it stands, what floats on it, how the Drowned One feels, comes and takes, how the sluices are turned, how
	one swims and climbs out. The stone, the houses and the floats are made by `tools/BuildYards.luau`, which leaves a named
	mark at each place (`Decorations.Area2.Yards.Marks.<Name>`) for the trial (Server/World/Trial/Yards).

	THE RULE: "It feels the water. Stay out of it."

	THE LAKE has three heights. 12: roofs and lofts are islands. 7: walls and wagons are. And none: the ground. Each sluice
	lets it down one step. The ground of the castle is y 2.

	Compass: the party comes in at the north-east (gate 1), goes west over the first yard, south under the west arch, and east
	over the second yard to gate 3. "North" is +z.

	Read via: Config.get("Yards")
]]

export type Float = { x: number, z: number, kind: string, yaw: number? }

local Yards = {
	Areas = { 2, 3 },
	Out = 3, -- the gate that is the way out
	LightProfile = "Yards",

	--======================================================================
	-- THE LAKE
	--======================================================================
	Lake = {
		-- the ground it covers: its edges lie inside the stone of the walls (whole cells of terrain: four studs)
		X0 = -184,
		X1 = 184,
		Z0 = -728,
		Z1 = -232,
		Top = 16, -- no water is ever written above this
		-- the dry court behind gate 1: no water east of X and north of Z (both lines lie inside the dam)
		Court = { X = 122, Z = -268 },
		Levels = { 12, 7, 0 }, -- (0 lies under the ground: dry)
		Seconds = 10, -- one step down
		Writes = 20, -- in so many small steps of the terrain
		-- hollows in the ground that keep their water when the rest is gone
		PoolLevel = 1.4,
		Pools = {
			{ x = -132, z = -604, r = 11 }, -- the last one: it lies in this
			{ x = -52, z = -662, r = 7 },
			{ x = 22, z = -676, r = 9 },
			{ x = 84, z = -640, r = 8 },
			{ x = 60, z = -704, r = 6 },
			{ x = 118, z = -700, r = 5 },
			{ x = -20, z = -610, r = 8 },
		},
	},

	--======================================================================
	-- IN THE WATER (Client/Controllers/SwimController, Trial/Yards)
	--======================================================================
	Swim = {
		-- somebody is in the water when the middle of their body is lower than this over the surface, for so long
		Over = 0.8,
		For = 0.25,
		-- climbing out: against an edge (a key held against it so long, or Space)
		Push = 0.12,
		Ahead = { 1.5, 2.3, 3.1 }, -- how far ahead of the body it looks for something to stand on
		Under = 0.6, -- the edge may lie so far under the surface,
		High = 5.5, -- or so far over it
		Room = 5.2, -- and a body must fit on it
		Seconds = 0.55, -- up and over
	},

	--======================================================================
	-- WHAT FLOATS (Client/Controllers/FloatController; made by tools/BuildYards). A top lies `Over` over the water.
	--======================================================================
	Float = {
		Over = 0.9,
		Hull = 3.4, -- how deep the unseen solid under it is (nobody swims beneath one)
		Sink = 0.45, -- it gives under a foot
		Slow = 0.75, -- and goes on giving, until it goes under
		Tilt = 3.5, -- degrees, toward whoever stands on it
		Bears = 6, -- seconds; on a hard run HardBears
		HardBears = 4.4,
		Gone = 3, -- then it is under for so long
		Rest = 5, -- so long nobody must have stood on it for it to bear the whole time again
	},
	-- kind = the size of its deck (x, z before the yaw)
	FloatKinds = {
		raft = Vector3.new(6, 0, 6),
		door = Vector3.new(4.6, 0, 7),
		bed = Vector3.new(5.4, 0, 8),
		hay = Vector3.new(6, 0, 6),
		barrels = Vector3.new(5, 0, 5),
		table = Vector3.new(5, 0, 6.4),
	},
	Floats = {
		-- the north way: from the grooms' cottage by the dovecote, the wagons, the fallen wall, the cart shed and the forge
		{ x = 136.4, z = -300, kind = "raft", yaw = 4 },
		{ x = 126, z = -296.5, kind = "door", yaw = 90 },
		{ x = 94.5, z = -287, kind = "raft", yaw = -8 },
		{ x = 83.5, z = -283, kind = "bed", yaw = 90 },
		{ x = 73, z = -285.5, kind = "hay", yaw = 12 },
		{ x = 31, z = -281.5, kind = "raft", yaw = -5 },
		{ x = 21.5, z = -279.5, kind = "barrels", yaw = 20 },
		{ x = -38.8, z = -275.5, kind = "door", yaw = 84 },
		{ x = -49, z = -270, kind = "raft", yaw = 9 },
		{ x = -90, z = -270.5, kind = "raft", yaw = -10 },
		{ x = -99, z = -277.5, kind = "hay", yaw = 15 },
		{ x = -106.4, z = -285, kind = "raft", yaw = 30 },
		{ x = -134, z = -312.5, kind = "raft", yaw = 6 },
		{ x = -143, z = -320.5, kind = "bed", yaw = 60 },
		{ x = -149.5, z = -328.5, kind = "raft", yaw = -12 },
		{ x = -151, z = -336.5, kind = "barrels", yaw = 10 },
		-- the south way: from the stables by the hay barn, the grain store and the other cottage
		{ x = 20.5, z = -411, kind = "raft", yaw = 7 },
		{ x = 10.5, z = -413.5, kind = "bed", yaw = 88 },
		{ x = 0.5, z = -410, kind = "hay", yaw = -14 },
		{ x = -10, z = -412, kind = "raft", yaw = 3 },
		{ x = -51.5, z = -412.5, kind = "raft", yaw = -6 },
		{ x = -62, z = -410.5, kind = "door", yaw = 92 },
		{ x = -152.5, z = -388.3, kind = "raft", yaw = 11 },
		{ x = -148.6, z = -379.5, kind = "door", yaw = -4 },
		-- the middle: from the wagons to the old tree, and on to the hay barn
		{ x = 33, z = -291, kind = "table", yaw = 30 },
		{ x = 27, z = -301, kind = "raft", yaw = -20 },
		{ x = 19, z = -311, kind = "door", yaw = 40 },
		{ x = 11, z = -321.5, kind = "raft", yaw = 10 },
		{ x = 6, z = -331, kind = "hay", yaw = 24 },
		{ x = -5.5, z = -357.5, kind = "raft", yaw = 16 },
		{ x = -13, z = -368, kind = "bed", yaw = 28 },
		{ x = -20, z = -379, kind = "raft", yaw = 0 },
		{ x = -25, z = -387.5, kind = "barrels", yaw = 45 },
		{ x = -28.5, z = -395.8, kind = "raft", yaw = -9 },
		-- for the second height: behind the arch, in the garden, by the wood pile and the tower's foot
		{ x = -153, z = -500.5, kind = "raft", yaw = 8 },
		{ x = -151, z = -510.5, kind = "bed", yaw = 10 },
		{ x = -149, z = -553, kind = "raft", yaw = 5 },
		{ x = -151, z = -597, kind = "raft", yaw = 12 },
		{ x = -154, z = -607.5, kind = "bed", yaw = -5 },
		{ x = -158, z = -618.5, kind = "raft", yaw = 21 },
		{ x = -160.5, z = -629, kind = "door", yaw = 8 },
		{ x = -165, z = -638.5, kind = "barrels", yaw = 10 },
	} :: { Float },

	--======================================================================
	-- THE DROWNED ONE (Domain/DrownedBrain, Trial/Drowned)
	--======================================================================
	Drowned = {
		Id = "the_drowned",
		HeartFrom = 60,
		Speeds = {
			Roam = 9, -- slow rings, far off
			Come = 26, -- to a sound, to the wheel, to a float that has been stood on too long
			Hunt = 44, -- somebody is in the water
			Turn = 20, -- going off after a blow of its own
			Land = 18.5, -- on its hands, when the water is gone (a body walks 16, runs 24 for six seconds)
		},
		Gather = 60, -- studs a second, each second: how quickly it comes to its speed
		Notice = 0.6, -- seconds in the water before it knows
		KillReach = 3.4,
		-- wandering: never this near to anybody dry, never farther than this from the nearest of them
		Shy = 60,
		HardShy = 42,
		Leash = 150,
		Search = 3, -- seconds round a place where something fell in
		SearchRing = 9,
		-- a float: it comes when somebody has stood so long, and strikes it from below at Knock
		Hears = { After = 2.2, Within = 90 },
		Knock = 4.5,
		KnockReach = 5,
		-- after a blow of its own (a float, a wave) it turns away: whoever fell has so long to get out
		Rest = 2.6,
		Away = 20, -- after it has had somebody
		First = 14, -- after the first showing
		-- an arrow or a barrel in the water draws it for so long, once in so long
		Lure = { Seconds = 8, Every = 15, Within = 160 },
		-- at the wheel: it goes round so near, and then a wave goes over the ledge. `Rear`: the warning.
		Wheel = { Ring = 13, Before = 2.2, Rear = 1.3, Wave = 0.5, Between = 4.4, Reach = 11, Push = 32, PushSeconds = 0.32 },
		-- how deep its body swims under the surface: when nobody is near, and when it comes (a pale shape under the black)
		Deep = 9,
		Shallow = 2.6,
		--[[
			WITHOUT ITS WATER. It lies in the last pool. When the first of them is `From` studs from the foot of the stair (or after
			`Wait` seconds) it stands up out of it, and `Rise` seconds later it comes. `Lead`: never does it start nearer than this
			(they get so much more time), `Most`: nor farther. It goes round what stands there (Domain/YardWays).
		]]
		Land = { From = 16, Wait = 9, Rise = 1.7, Lead = 38, Most = 56, KillReach = 3, Remember = 0.5 },
	},

	--======================================================================
	-- THE SLUICES
	--======================================================================
	Sluice = {
		Seconds = 12, -- of turning, for one pair of hands
		More = 0.6, -- each further pair counts so much
		Turns = 3, -- how often the wheel goes round
		Near = 7,
	},
	-- The two quays the wheels stand on (stone of tools/BuildYards): the box of the top, how high it lies, where the wheel is.
	-- One turns it with one's back to the lake.
	Quays = {
		{ X0 = -158, X1 = -145, Z0 = -372, Z1 = -342, Top = 13.2, Wheel = Vector3.new(-155.6, 13.2, -355) },
		{ X0 = -178, X1 = -163, Z0 = -670, Z1 = -645, Top = 8.2, Wheel = Vector3.new(-175.4, 8.2, -657) },
	},

	-- The first showing: one of the dead stands on a raft; he sees you, and comes, and steps into the water
	Showing = { At = Vector3.new(119, 0, -317), After = 1.2, Latest = 7, Wake = 74, Speed = 48 },

	-- The dead: where each stands (marks Dead1.. of the builder). `count` for one player, `full` for eight, at each step.
	Dead = { { count = 4, full = 5 }, { count = 2, full = 4 } }, -- with the one of the showing: seven to ten
	DeadTune = { detection = 30, leash = 26, maxDrop = 2.4 },
	-- a blow knocks one of them into the water when he stands so near an edge
	Edge = { Within = 3.4, Flight = 0.45, Out = 5, Taken = 1.3 },

	-- The planks that lie ready: a hold, and they lie there for everybody, for good
	Plank = { Hold = 1.2, Seconds = 0.7 },
	-- The barrels that stand ready: a push, and one goes in
	Barrel = { Hold = 0.5, Flight = 0.8, Again = 40 },

	-- The child's boat with its candle: a few leaps ahead of whoever is farthest on
	Boat = { Ahead = 30, Speed = 7, Ways = {
		{ Vector3.new(133, 0, -286), Vector3.new(121, 0, -308), Vector3.new(84, 0, -300), Vector3.new(44, 0, -316), Vector3.new(-6, 0, -300), Vector3.new(-50, 0, -292), Vector3.new(-90, 0, -312), Vector3.new(-128, 0, -334), Vector3.new(-139, 0, -352) },
		{ Vector3.new(-139, 0, -376), Vector3.new(-138, 0, -432), Vector3.new(-142, 0, -478), Vector3.new(-143, 0, -504), Vector3.new(-134, 0, -532), Vector3.new(-139, 0, -560), Vector3.new(-139, 0, -596), Vector3.new(-148, 0, -634), Vector3.new(-157, 0, -655) },
	} },

	--======================================================================
	-- WORDS
	--======================================================================
	Line = "Open the sluices (%d of %d)",
	Below = "The way out is under the water.",
	Met = "It feels the water.",
	Half = "The water sinks. Go south, under the arch.",
	Run = "RUN",
	RunLine = "Run to the gate in the east!",
	Shut = "The gate is down. It cannot follow.",
	Duck = "Let go. Get down!",
	Page = {
		title = "Before you cross",
		sign = "the last groom",
		lines = { "- It feels the water.", "- Stay on the roofs. Climb out fast.", "- Two sluices let the lake out." },
	},
	Prompts = {
		Turn = "Turn",
		Wheel = "Sluice wheel",
		Lay = "Lay",
		Plank = "Plank",
		Push = "Push",
		Barrel = "Barrel",
	},
}

-- Is this point (its x and z) in the two yards, wherever high it lies?
function Yards.contains(p: Vector3): boolean
	local lake = Yards.Lake
	return p.X > lake.X0 and p.X < lake.X1 and p.Z > lake.Z0 and p.Z < lake.Z1
end

-- Is it where the lake is (the court behind the dam is not)?
function Yards.wet(x: number, z: number): boolean
	local lake = Yards.Lake
	return x > lake.X0 and x < lake.X1 and z > lake.Z0 and z < lake.Z1 and not (x > lake.Court.X and z > lake.Court.Z)
end

return table.freeze(Yards)
