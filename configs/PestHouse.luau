--!strict
--[[
	Config: PestHouse
	Every number and every word of area 1, the Pest House (docs/systems/PestHouse.md): where its rooms, doors and things stand, how
	long a torch burns, how the Nurse moves, how the candles go out, what is written. The house is built by `tools/BuildPestHouse.luau`
	from the lists below, and the ways through it (`Shared/World/PestPlan`) are reckoned from the same lists: what is moved here is moved
	for the builder, for her and for the check together.

	THE RULE: "She fears fire. Do not let yours go out."

	WORDS. *Ring* = the circle round a flame she never enters. *Fever fire* = an iron basket on a stand, to be lit; four of them open the
	way out. *The gesture* = in the corridor they take a step forward, and she takes one back. *The gust* = the wind through the window
	when the third fire burns. *Sleeper* = one of the common dead who lie in the beds: seven get up for one player, ten for eight.

	Compass: the party walks toward -z ("north" in the plan of the house). West is -x. Lengths in studs, times in seconds. The ground
	is at y 2, the floor of the house at y 2.3.

	Read via: Config.get("PestHouse")
]]

local V = Vector3.new

export type Room = { id: string, X0: number, X1: number, Z0: number, Z1: number, High: number, Ridge: number?, Dark: boolean }
export type Door = { id: string, x: number, z: number, along: string, from: string, to: string, deep: number }
export type Solid = { what: string, x: number, z: number, w: number, d: number, high: number, turn: number? }
export type Candle = { id: string, at: Vector3, on: string, n: Vector3?, pair: number? }

local FLOOR = 2.3

--==========================================================================
-- THE ROOMS (inner faces) AND THE DOORS
-- They lie between the castle's own towers: the two side towers and the tower of the passage stand into the yard (measured in the saved
-- place), so the corridor ends at x -142 and the cold room has a corner taken out of it.
--==========================================================================
local ROOMS: { Room } = {
	{ id = "wash", X0 = -18, X1 = 34, Z0 = -108, Z1 = -89, High = 11, Dark = false },
	{ id = "corridor", X0 = -142, X1 = -19.6, Z0 = -108, Z1 = -98, High = 11, Dark = true },
	{ id = "ward", X0 = -158, X1 = -75, Z0 = -219, Z1 = -110, High = 11, Ridge = 20, Dark = true },
	{ id = "linen", X0 = -73, X1 = 2, Z0 = -213, Z1 = -110, High = 12, Dark = true },
	{ id = "still", X0 = 4, X1 = 62, Z0 = -213, Z1 = -110, High = 12, Dark = true },
	{ id = "cold", X0 = 64, X1 = 158, Z0 = -202, Z1 = -110, High = 11, Ridge = 20, Dark = true },
	{ id = "nook", X0 = 140, X1 = 166, Z0 = -219, Z1 = -202, High = 11, Dark = true },
}

-- `along`: the way the wall runs; `deep`: how thick the wall is there
local DOORS: { Door } = {
	{ id = "front", x = 0, z = -88, along = "x", from = "yard", to = "wash", deep = 2 },
	{ id = "west", x = -18.8, z = -103, along = "z", from = "wash", to = "corridor", deep = 1.6 },
	{ id = "ward", x = -137, z = -109, along = "x", from = "corridor", to = "ward", deep = 2 },
	{ id = "linen", x = -74, z = -122, along = "z", from = "ward", to = "linen", deep = 2 },
	{ id = "still", x = 3, z = -206, along = "z", from = "linen", to = "still", deep = 2 },
	{ id = "cold", x = 63, z = -131, along = "z", from = "still", to = "cold", deep = 2 },
	{ id = "last", x = 153, z = -220, along = "x", from = "nook", to = "gate", deep = 2 },
}

-- the cold room and the child's nook are one room: no wall between them
local GAPS = { { x = 149, z = -202, along = "x", from = "cold", to = "nook", wide = 18, deep = 0 } }

--==========================================================================
-- THE THINGS THAT STAND IN THEM
--==========================================================================
-- the great ward: two long halls side by side, with a wall of boards between them. Its posts stand on the lines between the beds, and so far
-- from their feet that a body gets by (2 wide) wherever it likes
local BAY = 9.4
local FIRST = -117.3
local BAYS = 8
local WARD_POSTS = { -146.5, -132.5, -107.5, -86.5 }

--[[
	Who lies where, from the way in to the far end, one letter for each place between two posts:
	  .  the bed is made, nobody           o  somebody lies in it (a shape under a blanket)      x  the curtain is drawn before it
	  c  no bed: a chair and a chest       h  somebody whose head shows: when the fever fire burns he draws the blanket over it
	  1 2 3 4  a sleeper: he gets up       -  nothing (the way out is there)
]]
local WARD_ROWS = {
	{ x = -154.1, head = -1, row = "ox4.xoho", wall = -158 },
	{ x = -124.1, head = 1, row = ".oxo1x2h", wall = -120.4 },
	{ x = -115.9, head = -1, row = "xo.3oxoh", wall = -119.6 },
	{ x = -78.9, head = 1, row = "-ocxo.oh", wall = -75 },
}

local SIZE = {
	bed = { 7.4, 3.3, 3 }, -- along the wall's normal, across, high
	bier = { 2.8, 8.3, 2.1 },
}

local solids: { Solid } = {}
local function solid(what: string, x: number, z: number, w: number, d: number, high: number, turn: number?)
	table.insert(solids, { what = what, x = x, z = z, w = w, d = d, high = high, turn = turn })
end

export type Bed = { x: number, z: number, head: number, who: string, wall: number }
local beds: { Bed } = {}
for _, row in WARD_ROWS do
	for i = 1, BAYS do
		local who = row.row:sub(i, i)
		local z = FIRST - BAY * (i - 0.5)
		if who ~= "-" then
			table.insert(beds, { x = row.x, z = z, head = row.head, who = who, wall = row.wall })
			if who == "c" then
				solid("chest", row.wall - row.head * 1.6, z + 1.8, 2.6, 4, 2.4)
				solid("chair", row.wall - row.head * 2, z - 2.4, 2, 2, 3.6)
			else
				solid("bed", row.x, z, SIZE.bed[1], SIZE.bed[2], SIZE.bed[3])
			end
		end
	end
end
local wardPosts: { Vector3 } = {}
for _, x in WARD_POSTS do
	for k = 0, BAYS do
		table.insert(wardPosts, V(x, FLOOR, FIRST - BAY * k))
	end
	table.insert(wardPosts, V(x, FLOOR, -206))
end
for _, p in wardPosts do
	solid("post", p.X, p.Z, 1.1, 1.1, 20)
end
-- the wall of boards between the men's side and the women's
local PARTITION = { x = -120, Z0 = FIRST - BAY * BAYS - 1, Z1 = -110, High = 9 }
solid("partition", PARTITION.x, (PARTITION.Z0 + PARTITION.Z1) / 2, 0.8, PARTITION.Z1 - PARTITION.Z0, PARTITION.High)
solid("table", -97, -158, 3.6, 16, 3.2)
solid("bench", -100.4, -158, 1.3, 14, 1.9)
solid("bench", -93.6, -158, 1.3, 14, 1.9)
solid("barrow", -139.5, -152, 3.2, 5.4, 2.6, 24)
solid("chest", -150, -217.2, 5.4, 2.6, 2.4)
solid("cupboard", -139, -217.6, 6, 2, 7)
solid("cupboard", -100, -217.6, 6, 2, 7)
solid("bench", -132.5, -207, 1.4, 6, 1.9, 12)
solid("bench", -109.5, -208, 1.4, 6, 1.9, -14)

--[[
	The linen room. Sheets on wooden racks, a maze that is no puzzle: from each side two or three turns, and two ways round most of it, so
	that whoever stands in one of them does not close it. { from x, from z, to x, to z }
]]
local RACKS = {
	{ -73, -131, -41, -131 },
	{ -31, -131, -5, -131 },
	{ -62, -144, -20, -144 },
	{ -10, -144, 2, -144 },
	{ -73, -157, -42, -157 },
	{ -30, -157, 2, -157 },
	{ -58, -157, -58, -170 },
	{ -12, -166, -12, -179 },
	{ -58, -179, -22, -179 },
	{ -12, -179, 2, -179 },
	{ -73, -195, -44, -195 },
	{ -34, -195, 2, -195 },
}
for _, r in RACKS do
	solid("rack", (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, math.max(math.abs(r[3] - r[1]), 0.8), math.max(math.abs(r[4] - r[2]), 0.8), 8)
end
solid("tub", -56, -114.6, 5.4, 5.4, 3)
solid("tub", -43, -114.6, 5.4, 5.4, 3)
solid("basket", -20, -112.8, 3, 3, 2.4)
solid("basket", -66, -210, 3, 3, 2.4)
solid("table", -30, -210.8, 12, 3.2, 3.2)

-- the still room: jars on shelves as high as walls, so that the way winds between them
local SHELVES = {
	{ X0 = 4, X1 = 47, z = -190 },
	{ X0 = 19, X1 = 62, z = -168 },
	{ X0 = 19, X1 = 62, z = -146 },
}
local SHELF = { Deep = 2.6, High = 8.6 }
for _, s in SHELVES do
	solid("shelf", (s.X0 + s.X1) / 2, s.z, s.X1 - s.X0, SHELF.Deep, SHELF.High)
end
solid("table", 31, -179, 16, 3.6, 3.2)
solid("still", 52, -157, 6, 6, 8)
solid("table", 24, -112, 14, 3.2, 3.2)
solid("barrel", 7, -113, 3, 3, 4)
solid("barrel", 10.4, -112.4, 3, 3, 4)
solid("crate", 40, -211, 4, 3.4, 3.4)
solid("crate", 45, -211.2, 3.4, 3, 3)
solid("sacks", 58.6, -210.4, 5, 4.4, 2.6)

--[[
	The cold room. Its posts stand in three rows under the roof, the covered biers between them. Three biers lie exactly on the line from
	the door to the far candle, each in a patch of moon: whoever runs sees what he has to run round.
]]
local COLD_POSTS = { X = { 72.3, 86.2, 100, 113.9, 127.7, 141.5 }, Z = { -133, -156, -179 } }
local coldPosts: { Vector3 } = {}
for _, x in COLD_POSTS.X do
	for _, z in COLD_POSTS.Z do
		table.insert(coldPosts, V(x, FLOOR, z))
		solid("post", x, z, 1.1, 1.1, 20)
	end
end
export type Bier = { x: number, z: number, moon: boolean?, who: string? }
local biers: { Bier } = {
	{ x = 79.2, z = -144.5, moon = true },
	{ x = 107, z = -167.6, moon = true },
	{ x = 134.6, z = -190.5, moon = true },
	{ x = 93.1, z = -144.5, who = "sleeper" },
	{ x = 120.8, z = -167.5, who = "sleeper" },
	{ x = 93.1, z = -121 },
	{ x = 107, z = -121 },
	{ x = 120.8, z = -121 },
	{ x = 134.6, z = -121 },
	{ x = 148.6, z = -121 },
	{ x = 107, z = -144.5 },
	{ x = 120.8, z = -144.5 },
	{ x = 134.6, z = -144.5, who = "sleeper" },
	{ x = 148.6, z = -144.5 },
	{ x = 134.6, z = -167.5 },
	{ x = 148.6, z = -167.5 },
	{ x = 79.2, z = -167.5 },
	{ x = 93.1, z = -190.5 },
	{ x = 79.2, z = -190.5 },
	{ x = 107, z = -190.5 },
}
for _, b in biers do
	solid("bier", b.x, b.z, SIZE.bier[1], SIZE.bier[2], SIZE.bier[3])
end
solid("cot", 142.4, -212.6, 3.8, 6.6, 3.4)
solid("stool", 142.2, -207, 2, 2, 2)
solid("bench", 163.6, -211, 1.6, 9, 1.9)
solid("candlestand", 145.5, -199.5, 1.2, 1.2, 4.6)

-- the washing room
solid("hearth", 31.4, -98.5, 5.2, 11, 7)
solid("table", 10, -105.9, 16, 3.4, 3.2)
solid("stand", 0, -98.4, 3.2, 2.6, 4.2)
solid("cupboard", -12, -90.2, 8, 2, 7)
solid("bench", 22, -90.2, 8, 1.6, 1.9)
solid("bucket", -15.4, -96, 2, 2, 2)
solid("bundle", 31.4, -91, 2.2, 2.2, 2.4) -- a tub of torches by the hearth: for whoever came in without one

--==========================================================================
-- THE FLAMES
--==========================================================================
-- the four fever fires, in the order of the way
-- (`wake`: whoever was alone and lost his life wakes there, by the last fire he has lit that still burns, looking at it)
local FIRES = {
	{ id = "ward", at = V(-121, FLOOR, -206), wake = V(-117.5, FLOOR + 3, -200) },
	{ id = "linen", at = V(-35, FLOOR, -168), wake = V(-30, FLOOR + 3, -173) },
	{ id = "still", at = V(51, FLOOR, -117), wake = V(46, FLOOR + 3, -122) },
	{ id = "last", at = V(151, FLOOR, -203.5), wake = V(147.5, FLOOR + 3, -209.5) },
}
local FIRE_BODY = { 3.4, 3.4, 4.6 }
for _, f in FIRES do
	solid("fire", f.at.X, f.at.Z, FIRE_BODY[1], FIRE_BODY[2], FIRE_BODY[3])
end

-- the corridor: fifteen pairs, the first nearest the washing room, the last the farthest from it
local PAIRS = 15
local PAIR_FROM, PAIR_TO = -25, -131.5
local CANDLE_HIGH = FLOOR + 5.5

local candles: { Candle } = {}
local pairX: { number } = {}
for i = 1, PAIRS do
	local x = PAIR_FROM + (PAIR_TO - PAIR_FROM) * (i - 1) / (PAIRS - 1)
	pairX[i] = x
	table.insert(candles, { id = ("c%02da"):format(i), at = V(x, CANDLE_HIGH, -98.9), on = "corridor", n = V(0, 0, -1), pair = i })
	table.insert(candles, { id = ("c%02db"):format(i), at = V(x, CANDLE_HIGH, -107.1), on = "corridor", n = V(0, 0, 1), pair = i })
end

-- the other rooms: `n` = the way the thing it is fixed to looks (none: it stands on something, at that height)
local function candle(id: string, x: number, y: number, z: number, n: Vector3?)
	table.insert(candles, { id = id, at = V(x, FLOOR + y, z), on = if n then "wall" else "thing", n = n })
end
candle("ward1", -130.4, 5.5, -110.9, V(0, 0, -1)) -- beside the way in
candle("ward2", -145.6, 5.5, -136.1, V(1, 0, 0))
candle("ward3", -133.4, 5.5, -154.9, V(-1, 0, 0))
candle("ward4", -145.6, 5.5, -173.7, V(1, 0, 0))
candle("ward5", -106.6, 5.5, -183.1, V(1, 0, 0))
candle("ward6", -97, 3.2, -164.4) -- on the long table
candle("ward7", -87.4, 5.5, -145.5, V(-1, 0, 0))
candle("ward8", -75.9, 5.5, -128.2, V(-1, 0, 0)) -- beside the way to the linen
candle("linen1", -72.1, 5.5, -116, V(1, 0, 0))
candle("linen2", -30.4, 5.5, -110.9, V(0, 0, -1))
candle("linen3", 1.1, 5.5, -150.5, V(-1, 0, 0))
candle("linen4", -72.1, 5.5, -164, V(1, 0, 0))
candle("linen5", -26, 3.2, -210.6) -- on the folding table
candle("linen6", 1.1, 5.5, -199.4, V(-1, 0, 0)) -- beside the way to the still room
candle("still1", 4.9, 5.5, -198.6, V(1, 0, 0))
candle("still2", 61.1, 5.5, -200, V(-1, 0, 0))
candle("still3", 36, 3.2, -179) -- on the long table
candle("still4", 4.9, 5.5, -178, V(1, 0, 0))
candle("still5", 4.9, 5.5, -156, V(1, 0, 0))
candle("still6", 28, 3.2, -111.8) -- under the south wall
candle("cold1", 71.5, 5.5, -156, V(-1, 0, 0))
candle("cold2", 113.9, 5.5, -132.2, V(0, 0, 1))
candle("cold3", 157.1, 5.5, -156, V(-1, 0, 0))
-- the star: the one candle that burns when all the others are out. It stands on a stand of its own, before the last fire.
candle("star", 145.5, 4.6, -199.5)

local PestHouse = {
	Area = 1,
	Name = "PEST HOUSE",
	Floor = FLOOR,
	Ground = 2,

	--======================================================================
	-- WHERE
	--======================================================================
	Rooms = ROOMS,
	Doors = DOORS,
	Gaps = GAPS,
	Door = { Wide = 6, High = 8 },
	-- all of the house with its walls, for the one question "is it in the house"
	Box = { X0 = -162, X1 = 168, Z0 = -221, Z1 = -87 },
	Solids = solids,
	Beds = beds,
	Bed = SIZE.bed,
	Bay = { Long = BAY, From = FIRST, Count = BAYS },
	WardPosts = wardPosts,
	Partition = PARTITION,
	Racks = RACKS,
	Rack = { High = 7.6, Bay = 8.4 },
	Shelves = SHELVES,
	Shelf = SHELF,
	Biers = biers,
	Bier = SIZE.bier,
	ColdPosts = coldPosts,
	-- the window of the still room, boarded up until the wind has it: in its south wall, beside the third fire
	Window = { x = 56, z = -109, Wide = 5, Sill = 4.6, Head = 8.8 },
	-- the shut doors on the south side of the corridor (nobody opens them)
	Closets = { -41, -64, -87, -110 },
	-- where whoever was alone and lost his life wakes before the first fire burns, looking at the door
	Wake = { At = V(0, 5, -78), Look = V(0, 5, -100) },
	-- the arrival yard before the door: everything south of this line stays as it was
	Yard = -84,

	--======================================================================
	-- THE DARK (configs/LightZones)
	--======================================================================
	LightProfile = "PestHouse",
	-- while the candles go out one sees to the far end of the corridor
	CorridorProfile = "PestCorridor",
	-- the cold room, where they run with nothing in their hand: the moon comes through the roof, and what stands there is black before it
	MoonProfile = "PestMoon",

	--======================================================================
	-- THE TORCH. In the LEFT hand; its flame is a clock.
	--======================================================================
	Torch = {
		Friend = 4, -- a friend's torch gives as much flame as it has itself; it is offered when that is so many seconds more than one's own
		Full = 25, -- seconds a new flame burns
		Hard = 20, -- the same in the hardest run (the way between by Scaling.hunterPace)
		-- how fast it burns: standing or walking, and faster than `Fast` studs a second ("the wind eats it")
		Rate = 1,
		RunRate = 3,
		Fast = 17,
		-- the clock stands still until the gesture is over (the plan's "ten seconds free" ended in the middle of it), and wherever there is
		-- a hearth: in the washing room and in the yard
		-- its light: as wide as this while more than `Wide` of it is left, then evenly down to `Least`; in the last `Gutter` seconds it dips
		Range = 18,
		Least = 9,
		Wide = 1 / 3,
		Gutter = 5,
		Brightness = 2.1,
		Color = Color3.fromRGB(255, 176, 96),
		Shadows = true,
		Glint = 90, -- a friend's is seen as a point so far off, when it is too far to light anything (Controllers/GlintController)
		-- the ring that holds her
		Ring = 9,
		-- a new flame: how long E is held, how near, and only when this share of the old one or less is left (or it is out)
		Hold = 0.6,
		Reach = 7,
		Low = 0.7,
		-- HOW IT IS HELD, in the left hand. `InHand`: the stick in the fist (its +Y runs along it). `Eye`: in the bearer's own picture (the space
		-- of the eyes: +X right, +Y up, -Z ahead): where the fist is, which way the stick goes, which way the elbow lies; only the edge of
		-- the fist shows (configs/View.Body). `Carry`: the same on the body, as friends see it (the body's own space)
		InHand = CFrame.new(0, -0.16, 0) * CFrame.Angles(math.rad(-90), 0, 0),
		Eye = { At = V(-2.2, -1.92, -1.9), Way = V(0.05, 0.97, -0.24), Elbow = V(-0.5, -0.6, 0.62) },
		Carry = { At = V(-1.2, 0.75, -1.35), Way = V(-0.1, 0.97, -0.22) },
		Stick = { Below = 0.5, Above = 1.35, Wide = 0.2 },
		-- its flame when it is new: so high, so wide, in pieces one on the other (Shared/Anim/FlameBend), each with its share of the height
		Flame = { High = 1.05, Wide = 0.42, Shares = { 0.34, 0.28, 0.22, 0.16 } },
		-- so far from the house's walls it may be carried; beyond that it is left behind (the gate has its own light)
		Leave = 34,
		-- the torch in its iron ring beside the front door: it burns for ever, and whoever takes it takes another like it
		Wall = { At = V(5.2, 8.1, -86.2), Range = 20, Brightness = 1.6, Hold = 0.4 },
	},

	--======================================================================
	-- THE FEVER FIRES
	--======================================================================
	Fires = FIRES,
	Fire = {
		Hold = 1.4,
		Reach = 8,
		Ring = 22, -- the ring that holds her
		Range = 34,
		Brightness = 2.6,
		Color = Color3.fromRGB(255, 158, 78),
		Catch = 0.9, -- it grows for so long; its ring is there at once
		High = 4.4, -- the flame's foot over the floor
		Body = FIRE_BODY, -- the room it takes: wide, deep, high
	},
	Hearth = {
		At = V(30.4, FLOOR + 1.6, -98.5),
		Range = 30,
		Brightness = 1.9,
		Color = Color3.fromRGB(255, 164, 88),
		Reach = 9,
		Bundle = V(31.4, FLOOR, -91), -- the tub of torches beside it
	},

	--======================================================================
	-- THE CANDLES (54). No light of their own; they hold nobody off.
	--======================================================================
	Candles = candles,
	Pairs = pairX, -- x of each pair of the corridor
	Candle = {
		Out = 10, -- one so near to her goes out
		Hold = 0.4, -- to light it again with a burning torch
		Reach = 6.5,
		Glint = 130, -- how far off its flame is seen as a point (Controllers/GlintController)
	},
	-- the five soft lights of the corridor, each for three pairs: as many of their candles burn, so bright it is
	Shared = { High = FLOOR + 6.4, Range = 21, Brightness = 0.95, Color = Color3.fromRGB(255, 182, 108), Pairs = 3 },

	--======================================================================
	-- THE CORRIDOR: the ten seconds the whole game is taught in
	--======================================================================
	Corridor = {
		-- a burning torch is so many studs inside: so long after that the farthest candle goes out
		In = 5,
		After = 1.6,
		Every = 0.45, -- from one candle to the next
		First = 1.1, -- (the very first one is alone for a moment: they must see it)
		Trail = 4.5, -- so far behind the last candle that went out she stands
		-- the dark comes as far as the torch's ring: what burns in it burns on. She stops so many studs from the torch
		Stop = 20,
		-- a step of theirs is a step of hers, a breath later; so fast she can go back
		Back = 26,
		Ease = 7, -- how quickly she takes up their pace (1/s)
		-- they go back: she comes after them, but slowly; they only stand: after so long she comes one step nearer, no nearer than Nearest
		Follow = 3.4,
		Stand = 7,
		StepIn = 2.6,
		Nearest = 12.5,
		-- both have gone so far: the gesture is made
		Gesture = 2.6,
		-- at the corner she turns into the ward and is not there any more for so long
		Corner = V(-137, FLOOR, -103),
		Leave = V(-137, FLOOR, -126),
		LeaveSpeed = 15,
		Gone = 12,
	},

	--======================================================================
	-- THE NURSE
	--======================================================================
	Nurse = {
		Id = "the_nurse",
		Height = 8.4,
		Radius = 1.2, -- how much room she needs between two things
		Hunts = 55, -- the heart is heard from so far (Controllers/DreadController)
		Speeds = {
			Far = 7,
			Edge = 9,
			Back = 14, -- before a ring that comes
			Come = 17, -- after somebody without fire (Come grows from `Edge` to it in `Grow` seconds)
		},
		Grow = 2,
		-- she does not come nearer than this while everybody has kept his fire
		Keep = 34,
		-- at the edge of a ring: so near and so far she stands, so long; then she is away for so long
		Edge = { Near = 11, Far = 20, Stand = { 3, 7 }, Away = { 8, 16 }, Seek = 46 },
		-- where she stands seen from the one she comes for: before him, beside him, behind him (degrees off his look, how often)
		Sides = { { 28, 5 }, { 90, 3 }, { 180, 2 } },
		Dark = 4, -- seconds without a ring before she comes
		-- she is farther than `Over` from him then, and nobody has her before his eyes: she is not there for a breath (`Gone`), and then she
		-- is, so far from him (`Near`), behind something. Else the dark of a large house would be no danger at all
		-- (`Way`: a place farther off than `Near` counts as if it were so many studs more to go; `Look`: degrees off his look that are before his eyes)
		Skip = { Over = 46, Gone = 0.7, Near = { 24, 54 }, Way = 90, Look = 70 },
		-- (near over a wall may be far to go) no farther than this is a walk to her. What is farther she does not go when nobody sees it: she is
		-- there a breath later (`Skip.Gone`), and stands there for `Rest` seconds
		Walk = 90,
		Rest = 3.5,
		Reach = 2.6, -- she takes whoever is so near
		Burn = 0.6, -- so deep in a ring, and no way out of it: it has burnt her
		Least = 6, -- before the gesture she comes so near and no nearer
		-- so long she is not there: after a catch, after she was burnt back, after a fever fire caught
		Gone = { Catch = 12, Burnt = 10, Fire = 8 },
		-- where she comes back: so far from everybody at least
		Again = 34,
		Hold = 1.6, -- she stands over the one she has taken
		-- a breath of pale light before the veil (Domain/HunterGlow): her face is the first thing the eye finds, and there is none
		Glow = { Range = 7, Brightness = 0.32, Color = Color3.fromRGB(196, 200, 206) },
		--[[
			HOW SHE MOVES on a screen (Shared/Anim/NurseMotion, Controllers/NurseController). She has no steps: the whole of her goes, a little
			forward of her own hem, and the cloth comes after and hangs still again when she stands. Degrees at `Full` studs a second.
		]]
		Drawn = {
			Lean = 5, -- all of her, about her neck: the hem stays behind
			Skirt = 5, -- the four falls of the gown besides, about her waist
			Veil = 15, -- the long veil behind her head and the thin one before her face
			Full = 17,
			-- her face follows whoever is nearest: so far to a side, down and up (degrees), slowly
			Look = { Side = 62, Down = 40, Up = 14, Quick = 2.2, Most = 70, From = 60 },
			-- when she has stood for so long and nobody has moved her, her head goes to one side
			Tilt = { After = 3, Over = 5, Degrees = 13 },
			-- quicker than this straight at somebody, she stretches out her hands
			Hands = { From = 13, Quick = 1.9 },
			-- and the one she has: she bends over him from the floor up, and her hands come to both sides of his face
			Take = { Tip = 12, Chest = 9, Seconds = 0.5, Beside = 0.62 },
		},
		-- her song
		Hum = { Id = "rbxassetid://138785903528862", Speed = 0.72, Volume = 0.5, Near = 7, Far = 64 },
		-- the dark places she goes between
		Haunts = {
			V(-139.5, FLOOR, -130), V(-139.5, FLOOR, -184), V(-150, FLOOR, -211), V(-97, FLOOR, -206), V(-88.5, FLOOR, -176), V(-105, FLOOR, -132),
			V(-64, FLOOR, -115), V(-14, FLOOR, -120), V(-68, FLOOR, -150), V(-6, FLOOR, -151), V(-65, FLOOR, -187), V(-28, FLOOR, -187), V(-50, FLOOR, -206),
			V(24, FLOOR, -202), V(55, FLOOR, -184), V(11, FLOOR, -172), V(33, FLOOR, -158), V(13, FLOOR, -128), V(38, FLOOR, -134),
			V(-46, FLOOR, -103), V(-84, FLOOR, -103), V(-122, FLOOR, -103),
			V(70, FLOOR, -121), V(100, FLOOR, -127), V(120.8, FLOOR, -133), V(153, FLOOR, -180), V(86.2, FLOOR, -174), V(113.9, FLOOR, -194), V(72, FLOOR, -196),
		},
	},

	-- THE FLAME IS THE COMPASS: it leans away from her. Degrees at a distance; drawn by each screen for itself (Controllers/FlameController)
	Lean = {
		From = 60, -- studs: upright until here
		To = 12, -- and at its most from here on
		Most = 55, -- degrees
		Shiver = 20, -- nearer than this it trembles
		Shake = 6, -- degrees of the trembling
		Quick = 5, -- how fast it follows (1/s)
	},

	--======================================================================
	-- THE GUST, AND THE RUN THROUGH THE DARK
	--======================================================================
	Gust = {
		Fire = 3, -- the fire that brings it
		After = 1.5, -- seconds it has burnt
		Wind = 6, -- the wind is heard and the sheets fly
		Rooms = { "still", "cold", "linen" }, -- whose candles it takes
		-- the door it throws open, so many times quicker than a hand opens one; the rooms behind it are nobody's until then, and what is
		-- seen through it then is one candle
		Door = "cold",
		Rate = 4,
		Shut = { cold = true, nook = true },
		Star = "star", -- but this one burns on
		Reach = 75, -- the torches within so many studs of the window go out
		-- she comes: so far behind the last of them at first, and so far when he is there; `Grace`: she does not move yet
		Grace = 1.6,
		Behind = { From = 40, To = 9 },
		-- how fast: when she is where she wants to be, and when she is more than a few steps behind that. The second is quicker than anybody
		-- runs, and nobody loses by it: whoever keeps going is never nearer to her than `Behind`
		Speed = 17,
		Haste = 30,
		-- slower than `Steady` studs a second towards the star: every second she is `Dawdle` studs nearer
		Steady = 5,
		Dawdle = 5,
		-- and he who is there and does not light his torch: from so near the star she is so much nearer every second
		AtStar = { Within = 9, Rate = 1.4 },
		-- nobody stands any more: so long after that the ember of the fire it took burns up again by itself, and there they wake. (The way
		-- from the second fire is a whole room more: whoever did not know it died on it again and again)
		Ember = 0.7,
		-- a torch burns again: it throws her back to its edge, and so long she stands there before she goes away
		Wait = 14,
		-- and after so long she comes as she always does
		Seconds = 45,
	},

	-- when the last fire burns: her cry, and so long after it the last door
	Last = { Door = 3.2 },

	--======================================================================
	-- THE SLEEPERS. Seven for one player, ten for eight (the law of every area: scripts/Tests/Dead.spec): the first so many of the
	-- list get up; the others of it lie there all the same, and nobody knows which they are
	--======================================================================
	Sleepers = {
		Id = "undead_shambler",
		Many = { count = 7, full = 10 },
		Near = 14, -- a living body so near, and dark round it for so long: he gets up
		Dark = 2,
		-- up, he finds whoever is so near, and goes so far after them
		Sees = 38,
		Leash = 70,
		-- where they lie; `up`: where he stands when he has got up
		List = {
			{ id = "ward1", lies = "bed", at = V(-124.1, FLOOR, FIRST - BAY * 4.5), up = V(-132.6, FLOOR, FIRST - BAY * 4.5) },
			{ id = "ward2", lies = "bed", at = V(-124.1, FLOOR, FIRST - BAY * 6.5), up = V(-132.6, FLOOR, FIRST - BAY * 6.5) },
			{ id = "ward3", lies = "bed", at = V(-115.9, FLOOR, FIRST - BAY * 3.5), up = V(-107.4, FLOOR, FIRST - BAY * 3.5) },
			{ id = "linen", lies = "floor", at = V(-27, FLOOR, -147.2), up = V(-27, FLOOR, -151) },
			{ id = "still", lies = "floor", at = V(26, FLOOR, -149.6), up = V(26, FLOOR, -153) },
			{ id = "cold1", lies = "bier", at = V(93.1, FLOOR, -144.5), up = V(97.6, FLOOR, -146) },
			{ id = "cold2", lies = "bier", at = V(120.8, FLOOR, -167.5), up = V(116.4, FLOOR, -168) },
			-- (for more than one)
			{ id = "ward4", lies = "bed", at = V(-154.1, FLOOR, FIRST - BAY * 2.5), up = V(-145.4, FLOOR, FIRST - BAY * 2.5) },
			{ id = "linen2", lies = "floor", at = V(-52, FLOOR, -209.4), up = V(-52, FLOOR, -205) },
			{ id = "cold3", lies = "bier", at = V(134.6, FLOOR, -144.5), up = V(130.2, FLOOR, -146) },
		},
	},

	--======================================================================
	-- LINEN. What hangs and what lies over somebody; every screen draws it for itself (Client/Controllers/LinenController)
	--======================================================================
	Linen = {
		Far = 75, -- studs from the eyes: beyond it nothing of it moves
		Swing = { Rate = 0.55, Calm = 0.22 }, -- swings in a second, and how much of itself each one loses
		Touch = { Reach = 3.6, Degrees = 24, Full = 14 }, -- who goes by within `Reach` pushes a sheet out, all the way at `Full` studs a second
		Wind = { Degrees = 46, Seconds = 7, Left = 4 }, -- the gust: how far out, how long, and what is left of it afterwards
		Way = V(-1, 0, -0.45), -- where the wind goes: from the window in the still room through the doors
		Draw = 1.3, -- seconds in which a blanket is drawn over a head
		--[[
			THE SHADOW ON THE CLOTH THAT IS NOT THEIRS. Once, among the sheets, while their torch burns: a shadow goes beside them on the
			cloth, a little ahead, as fast as they. They stop, and it stops. Then it goes on without them.
		]]
		Shadow = {
			After = 3, -- seconds among the sheets before it can be
			Side = { 3, 9.5 }, -- studs between them and the cloth
			Ahead = 7.5, -- it goes so far before them along the line
			Cloth = 17, -- so much cloth must be left before them at least
			Walk = 5, -- they go along it at least so fast (studs a second), for half a second
			With = { 1.5, 3.2 }, -- seconds it goes with them, at least and at most
			Stands = { 0.9, 1.5 }, -- then it stands so long; the second: when they had stopped before it did
			Speed = 21, -- and goes, to the end of the line
			Her = 24, -- never while she herself is so near
			Foot = 1.65, -- studs over the floor: where the cloth ends that it lies on
			Head = 7.25,
			Before = 0.1, -- studs before the outermost fold
		},
	},

	--======================================================================
	-- THE CHILD'S CORNER (docs/Story.md: Nell, a lamb of rag with one singed ear, tucked into the last bed)
	--======================================================================
	Lamb = { At = V(142.44, FLOOR + 2.16, -210.8), Reach = 7, Hold = 0.4 }, -- (its head, on the pillow)
	-- a small window in the north wall, before the eyes of whoever lies here: under it, outside, his father stood and blew his horn
	SongWindow = { x = 142.8, Wide = 2.5, Sill = 4.7, Head = 7.1 },
	-- the picture beside it (configs/Album: a picture that is in the game already)
	Picture = { id = "song", at = V(142.2, FLOOR + 2, -207), turn = 90 },
	-- THE RULE as he left it for his father, beside the front door, where everybody has to take his torch: chalk, no higher than a boy of
	-- eight reaches, three strokes under it and the toy of this place beside it (Shared/World/ChalkHand; `At`: its middle, on the face of the wall).
	-- This bay of the wall is boarded and not plastered: on pale plaster, in the light of a torch, chalk is not seen (`Boards`: from x to x, their feet, their heads)
	Chalk = { At = V(8.4, 5.15, -87), Boards = { 4.8, 12.7, 3.45, 7.75 }, Rows = { "She fears fire.", "Do not let", "yours go out." }, Toy = "lamb", High = 0.5, Wide = 0.065, Seed = 6 },
	Name = { Text = "NELL", High = 0.42, Wide = 0.055, Seed = 8 }, -- her name, by the same hand, on the board of her bed
	-- the four small lamps over the last door
	Lamps = { Y = FLOOR + 9.3, Z = -218.7, X = { 149.4, 151.8, 154.2, 156.6 } },

	--======================================================================
	-- SOUNDS. All of them are clips the game already has, at other speeds (docs/systems/Sound.md); nobody has listened to them yet
	--======================================================================
	Sounds = {
		Breath = { Id = "rbxassetid://9114463219", Speed = 0.9, Volume = 0.34, Reach = 90, From = 0.2, To = 0.75 }, -- a candle goes out
		Take = { Id = "rbxassetid://9114463219", Speed = 1.05, Volume = 0.55, Reach = 60, From = 0.1, To = 1 }, -- a torch takes fire
		Out = { Id = "rbxassetid://9114463219", Speed = 0.62, Volume = 0.7, Reach = 70, From = 0.2, To = 1.1 }, -- a torch goes out
		Catch = { Id = "rbxassetid://9114463219", Speed = 0.8, Volume = 1.1, Reach = 140 }, -- a fever fire catches
		Shout = { Id = "rbxassetid://9114463219", Speed = 0.55, Volume = 1.6, Reach = 260 }, -- the last one goes up like a shout
		Burn = { Id = "rbxassetid://86364224123797", Speed = 1, Volume = 0.3, Near = 7, Far = 46 }, -- fire that goes on burning (looped)
		Lamp = { Id = "rbxassetid://98776183972329", Speed = 2.15, Volume = 0.4, Reach = 400, To = 3.4 }, -- a lamp over the last door is lit
		Shriek = { Id = "rbxassetid://139712233475107", Speed = 2.1, Volume = 0.55, Reach = 160 }, -- she is burnt back
		ShriekIron = { Id = "rbxassetid://9116799404", Speed = 1.9, Volume = 0.5, Reach = 160, To = 1.6 },
		Boards = { Id = "rbxassetid://9120800171", Speed = 0.85, Volume = 1.0, Reach = 200, To = 2.2 }, -- the window comes in
		Wind = { Id = "rbxassetid://9125742262", Speed = 1.25, Volume = 1.3, Reach = 260 },
		Blanket = { Id = "rbxassetid://9120805879", Speed = 0.55, Volume = 0.5, Reach = 50 }, -- a blanket drawn over a head
		Lamb = { Id = "rbxassetid://138785903528862", Speed = 1.4, Volume = 0.3, Reach = 40, From = 19.45, To = 25 }, -- "Papa...": there is no child's voice yet, so the song it was sung
	},

	--======================================================================
	-- WHAT IS WRITTEN. English, because it is shown in the game; short, and in letters.
	--======================================================================
	Lines = {
		Torch = "Take the torch",
		Fires = "Light the fever fires (%d of %d)",
		Dark = "Run to the last candle", -- (after the gust, until a torch burns again)
		Done = "Go on. The gate is open.",
	},
	Page = {
		title = "Before you go in",
		sign = "the last nurse",
		lines = {
			"- She fears fire.",
			"- A torch burns down. Light the four fever fires.",
			"- Do not run with a flame.",
		},
	},
	Notes = {
		Fears = "She fears fire.",
		Wind = "One candle still burns.",
		Hand = "The torch needs that hand.", -- (a bow or a spear wants both)
		Cold = "Your torch is out. Take fire from a candle.", -- (at a cold basket, without a flame)
		Lamb = "\"Papa...\"",
	},
	-- what stands beside the key: the act, the thing
	Prompts = {
		Torch = { "Take", "Torch" },
		Fire = { "Light", "Fever fire" },
		TakeFire = { "Take fire", "Fever fire" },
		Hearth = { "Take fire", "Hearth" },
		Candle = { "Take fire", "Candle" },
		Relight = { "Light", "Candle" },
		Friend = "Take fire", -- and the friend's name
		Lamb = { "Pick up", "Lamb" },
	},
}

-- The room `p` is in (its doorways belong to the room behind them); nil outside.
function PestHouse.roomAt(p: Vector3): string?
	for _, r in ROOMS do
		if p.X >= r.X0 - 1 and p.X <= r.X1 + 1 and p.Z >= r.Z0 - 1 and p.Z <= r.Z1 + 1 then
			return r.id
		end
	end
	return nil
end

-- Whether `p` is in the house, the washing room with it.
function PestHouse.contains(p: Vector3): boolean
	return p.Y > -4 and p.Y < 26 and PestHouse.roomAt(p) ~= nil
end

-- Whether `p` is where she can come: every room but the washing room.
function PestHouse.isDark(p: Vector3): boolean
	if not PestHouse.contains(p) then
		return false
	end
	return PestHouse.roomAt(p) ~= "wash"
end

return table.freeze(PestHouse)
