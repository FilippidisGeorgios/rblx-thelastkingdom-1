--!strict
--[[
	Config: Rows
	Every number and every word of the WEEPING ROWS (area 7, docs/plans/designs/weeping-rows.md): the lanes, the houses and their doors, where
	the women sit, what wakes them, how they run, what a candle in a window does, the three bells on the rope of the gate.
	The houses are built by `tools/BuildRows.luau` from the lists below, and the ways through the lanes are reckoned from the same lists
	(Shared/World/PestPlan): what is moved here is moved for the builder, for the women and for the check together.

	THE RULE: "Do not wake them. No light. Crouch."

	WORDS. *Seat* = a place where one of them sits and weeps. *Her window* = the window of her own house; on its sill stands a candle.
	*To listen* = she stops weeping and lifts her head: she has noticed something. In this place it is the SILENCE that warns.

	Compass: the party comes in at the north-west (gate 6) and leaves at the south-east (gate 7). "North" is +z, west is -x. Lengths in
	studs, times in seconds. The ground is at y 2, the floor of a house at y 2.4. A way somebody looks is told in degrees as everywhere in
	the builders: 180 north, 0 south, -90 east, 90 west.

	Read via: Config.get("Rows")
]]

local V = Vector3.new

export type Room = { id: string, kind: string, X0: number, X1: number, Z0: number, Z1: number }
export type Door = { id: string, x: number, z: number, along: string, from: string, to: string, deep: number, house: string? }
export type Gap = { x: number, z: number, along: string, from: string, to: string, wide: number, deep: number }
export type Solid = { what: string, x: number, z: number, w: number, d: number, high: number, turn: number? }
export type Seat = { x: number, z: number, face: number, pose: string }
export type Woman = { id: string, house: string, bell: boolean, voice: number, high: number, seats: { Seat } }

local GROUND = 2
local FLOOR = 2.4
local DOOR = { Wide = 4.4, High = 7.6 }
local SILL, HEAD = 3.3, 6.6 -- a window, over the floor of its house
local BELL_HIGH = 7 -- the mouth of a bell, over the ground: it hangs under the jetty of the house, where a raised arm reaches its tongue

--==========================================================================
-- THE LANES, THE YARDS AND THE HOUSES ONE CAN GO THROUGH (inner faces)
--==========================================================================
local ROOMS: { Room } = {
	-- where they come in
	{ id = "court", kind = "court", X0 = -172, X1 = -134, Z0 = -1520, Z1 = -1491 },
	{ id = "gate_street", kind = "lane", X0 = -160, X1 = -148, Z0 = -1558, Z1 = -1520 },
	{ id = "long_row", kind = "lane", X0 = -160, X1 = -68, Z0 = -1570, Z1 = -1558 },
	{ id = "linen_yard", kind = "yard", X0 = -118, X1 = -52, Z0 = -1620, Z1 = -1590 },
	{ id = "west_alley", kind = "alley", X0 = -52, X1 = -34, Z0 = -1613, Z1 = -1603 },
	-- the middle
	{ id = "square", kind = "square", X0 = -34, X1 = 34, Z0 = -1640, Z1 = -1580 },
	-- north-east: Candle Row
	{ id = "candle_lane", kind = "lane", X0 = 14, X1 = 25, Z0 = -1580, Z1 = -1536 },
	{ id = "candle_row", kind = "lane", X0 = 14, X1 = 130, Z0 = -1536, Z1 = -1525 },
	{ id = "north_alley", kind = "alley", X0 = 121, X1 = 130, Z0 = -1562, Z1 = -1536 },
	{ id = "hen_yard", kind = "yard", X0 = 56, X1 = 130, Z0 = -1600, Z1 = -1562 },
	{ id = "east_alley", kind = "alley", X0 = 34, X1 = 56, Z0 = -1596, Z1 = -1587 },
	-- south-west: Dyers' Row
	{ id = "dyers_lane", kind = "lane", X0 = -32, X1 = -21, Z0 = -1666, Z1 = -1640 },
	{ id = "dyers_row", kind = "lane", X0 = -136, X1 = -21, Z0 = -1678, Z1 = -1666 },
	{ id = "dye_yard", kind = "yard", X0 = -126, X1 = -72, Z0 = -1648, Z1 = -1630 },
	{ id = "dye_alley", kind = "alley", X0 = -112, X1 = -103, Z0 = -1630, Z1 = -1620 },
	{ id = "vat_alley", kind = "alley", X0 = -136, X1 = -126, Z0 = -1666, Z1 = -1640 },
	-- south: Bakers' Row
	{ id = "bakers_lane", kind = "lane", X0 = 0, X1 = 11, Z0 = -1702, Z1 = -1640 },
	{ id = "bakers_row", kind = "lane", X0 = -84, X1 = 11, Z0 = -1714, Z1 = -1702 },
	{ id = "bakers_alley", kind = "alley", X0 = -84, X1 = -75, Z0 = -1702, Z1 = -1678 },
	-- south-east: the way to the gate
	{ id = "gate_row", kind = "lane", X0 = 34, X1 = 150, Z0 = -1640, Z1 = -1628 },
	{ id = "gate_lane", kind = "lane", X0 = 134, X1 = 150, Z0 = -1696, Z1 = -1640 },
	{ id = "winch_shed", kind = "shed", X0 = 150, X1 = 158, Z0 = -1652, Z1 = -1641 },
	{ id = "gate_court", kind = "court", X0 = 134, X1 = 172, Z0 = -1726, Z1 = -1696 }, -- (as far as the grille of the gate)
	{ id = "back_yard", kind = "yard", X0 = 40, X1 = 114, Z0 = -1700, Z1 = -1660 },
	{ id = "south_alley", kind = "alley", X0 = 11, X1 = 40, Z0 = -1690, Z1 = -1681 },
	-- the houses one can go through: one for each of the women, and the house of the boy's family on the square
	{ id = "anne", kind = "house", X0 = -100, X1 = -83, Z0 = -1589, Z1 = -1571 },
	{ id = "joan", kind = "house", X0 = 86, X1 = 103, Z0 = -1561, Z1 = -1537 },
	{ id = "ellen", kind = "house", X0 = -103, X1 = -86, Z0 = -1665, Z1 = -1649 },
	{ id = "kate", kind = "house", X0 = -48, X1 = -31, Z0 = -1701, Z1 = -1679 },
	{ id = "bess", kind = "house", X0 = -20, X1 = -3, Z0 = -1579, Z1 = -1562 },
	{ id = "agnes", kind = "house", X0 = 84, X1 = 101, Z0 = -1659, Z1 = -1641 },
	{ id = "rose", kind = "house", X0 = 115, X1 = 133, Z0 = -1690, Z1 = -1673 },
	{ id = "home", kind = "house", X0 = 35, X1 = 52, Z0 = -1619, Z1 = -1602 },
}

-- `from` and `to` are the two rooms; a house's front door goes to its lane, its back door to a yard.
local DOORS: { Door } = {
	{ id = "anne_front", x = -87, z = -1570.5, along = "x", from = "long_row", to = "anne", deep = 1, house = "anne" },
	{ id = "anne_back", x = -96, z = -1589.5, along = "x", from = "anne", to = "linen_yard", deep = 1, house = "anne" },
	{ id = "joan_front", x = 99, z = -1536.5, along = "x", from = "candle_row", to = "joan", deep = 1, house = "joan" },
	{ id = "joan_back", x = 90, z = -1561.5, along = "x", from = "joan", to = "hen_yard", deep = 1, house = "joan" },
	{ id = "ellen_front", x = -99, z = -1665.5, along = "x", from = "ellen", to = "dyers_row", deep = 1, house = "ellen" },
	{ id = "ellen_back", x = -90, z = -1648.5, along = "x", from = "dye_yard", to = "ellen", deep = 1, house = "ellen" },
	{ id = "kate_front", x = -35, z = -1701.5, along = "x", from = "kate", to = "bakers_row", deep = 1, house = "kate" },
	{ id = "kate_back", x = -44, z = -1678.5, along = "x", from = "dyers_row", to = "kate", deep = 1, house = "kate" },
	{ id = "bess_front", x = -7, z = -1579.5, along = "x", from = "bess", to = "square", deep = 1, house = "bess" },
	{ id = "agnes_front", x = 97, z = -1640.5, along = "x", from = "gate_row", to = "agnes", deep = 1, house = "agnes" },
	{ id = "agnes_back", x = 88, z = -1659.5, along = "x", from = "agnes", to = "back_yard", deep = 1, house = "agnes" },
	{ id = "rose_front", x = 133.5, z = -1677, along = "z", from = "rose", to = "gate_lane", deep = 1, house = "rose" },
	{ id = "rose_back", x = 114.5, z = -1686, along = "z", from = "back_yard", to = "rose", deep = 1, house = "rose" },
	{ id = "home_front", x = 34.5, z = -1606, along = "z", from = "square", to = "home", deep = 1, house = "home" },
}

-- Where two of them are one: the mouth of a lane, a gate without leaves.
local GAPS: { Gap } = {
	{ x = -154, z = -1520, along = "x", from = "court", to = "gate_street", wide = 12, deep = 0 },
	{ x = -154, z = -1558, along = "x", from = "gate_street", to = "long_row", wide = 12, deep = 0 },
	{ x = -52, z = -1608, along = "z", from = "linen_yard", to = "west_alley", wide = 10, deep = 0 },
	{ x = -34, z = -1608, along = "z", from = "west_alley", to = "square", wide = 10, deep = 0 },
	{ x = 19.5, z = -1580, along = "x", from = "square", to = "candle_lane", wide = 11, deep = 0 },
	{ x = 19.5, z = -1536, along = "x", from = "candle_lane", to = "candle_row", wide = 11, deep = 0 },
	{ x = 125.5, z = -1536, along = "x", from = "candle_row", to = "north_alley", wide = 9, deep = 0 },
	{ x = 125.5, z = -1562, along = "x", from = "north_alley", to = "hen_yard", wide = 9, deep = 0 },
	{ x = 56, z = -1591.5, along = "z", from = "hen_yard", to = "east_alley", wide = 9, deep = 0 },
	{ x = 34, z = -1591.5, along = "z", from = "east_alley", to = "square", wide = 9, deep = 0 },
	{ x = -26.5, z = -1640, along = "x", from = "square", to = "dyers_lane", wide = 11, deep = 0 },
	{ x = -26.5, z = -1666, along = "x", from = "dyers_lane", to = "dyers_row", wide = 11, deep = 0 },
	{ x = -131, z = -1666, along = "x", from = "dyers_row", to = "vat_alley", wide = 10, deep = 0 },
	{ x = -126, z = -1644, along = "z", from = "vat_alley", to = "dye_yard", wide = 8, deep = 0 },
	{ x = -107.5, z = -1630, along = "x", from = "dye_yard", to = "dye_alley", wide = 9, deep = 0 },
	{ x = -107.5, z = -1620, along = "x", from = "dye_alley", to = "linen_yard", wide = 9, deep = 0 },
	{ x = -79.5, z = -1678, along = "x", from = "dyers_row", to = "bakers_alley", wide = 9, deep = 0 },
	{ x = -79.5, z = -1702, along = "x", from = "bakers_alley", to = "bakers_row", wide = 9, deep = 0 },
	{ x = 5.5, z = -1702, along = "x", from = "bakers_row", to = "bakers_lane", wide = 11, deep = 0 },
	{ x = 5.5, z = -1640, along = "x", from = "bakers_lane", to = "square", wide = 11, deep = 0 },
	{ x = 11, z = -1685.5, along = "z", from = "bakers_lane", to = "south_alley", wide = 9, deep = 0 },
	{ x = 40, z = -1685.5, along = "z", from = "south_alley", to = "back_yard", wide = 9, deep = 0 },
	{ x = 34, z = -1634, along = "z", from = "square", to = "gate_row", wide = 12, deep = 0 },
	{ x = 142, z = -1640, along = "x", from = "gate_row", to = "gate_lane", wide = 16, deep = 0 },
	{ x = 150, z = -1646.5, along = "z", from = "gate_lane", to = "winch_shed", wide = 11, deep = 0 },
	{ x = 142, z = -1696, along = "x", from = "gate_lane", to = "gate_court", wide = 16, deep = 0 },
}

--==========================================================================
-- THE WINDOWS: one in the front of each house, a candle on its sill. `out`: where the lane is.
--==========================================================================
export type Window = { house: string, x: number, z: number, out: string }
local WINDOWS: { Window } = {
	{ house = "anne", x = -95.5, z = -1570.5, out = "N" },
	{ house = "joan", x = 90.6, z = -1536.5, out = "N" },
	{ house = "ellen", x = -90.6, z = -1665.5, out = "S" },
	{ house = "kate", x = -43.4, z = -1701.5, out = "S" },
	{ house = "bess", x = -15.4, z = -1579.5, out = "S" },
	{ house = "agnes", x = 88.6, z = -1640.5, out = "N" },
	{ house = "rose", x = 133.5, z = -1685.4, out = "E" },
	{ house = "home", x = 34.5, z = -1614.4, out = "W" },
}
local OUT = { N = V(0, 0, 1), S = V(0, 0, -1), E = V(1, 0, 0), W = V(-1, 0, 0) }
-- the way somebody looks who looks out of it, or who sits with her back to it
local LOOKS = { N = 180, S = 0, E = -90, W = 90 }

--==========================================================================
-- THE WOMEN: where each of them sits, first here and then there. A bell hangs over the first seat of three of them.
--   heels   on the ground in the road, sitting back on her heels, her hands in her lap
--   wall    against a wall, her knees drawn up
--   step    on a low stone, her face in her hands
--   rock    against a wall, her arms round her knees, rocking
--   stand   on her feet, her forehead against the wall
--   well    on the ground, her cheek on the stone rim
--   bowed   on her knees in the middle of the road, bowed to the ground
--   bench   on a bench, her hands open in her lap
--==========================================================================
local WOMEN: { Woman } = {
	{ id = "anne", house = "anne", bell = false, voice = 1, high = 1, seats = {
		{ x = -118, z = -1564, face = -90, pose = "heels" },
		{ x = -95.5, z = -1568.7, face = 180, pose = "wall" },
	} },
	{ id = "joan", house = "joan", bell = true, voice = 2, high = 1.06, seats = {
		{ x = 94.8, z = -1534.8, face = 180, pose = "step" },
		{ x = 58, z = -1526.5, face = 0, pose = "wall" },
	} },
	{ id = "ellen", house = "ellen", bell = true, voice = 3, high = 0.95, seats = {
		{ x = -94.8, z = -1667.3, face = 0, pose = "rock" },
		{ x = -60, z = -1676.4, face = 180, pose = "wall" },
	} },
	{ id = "kate", house = "kate", bell = true, voice = 1, high = 1.12, seats = {
		{ x = -39.2, z = -1703.1, face = 180, pose = "stand" },
		{ x = -68, z = -1712.4, face = 180, pose = "wall" },
	} },
	{ id = "bess", house = "bess", bell = false, voice = 2, high = 0.92, seats = {
		{ x = -5.6, z = -1600.2, face = 48, pose = "well" },
		{ x = -15.4, z = -1581.4, face = 0, pose = "wall" },
	} },
	{ id = "agnes", house = "agnes", bell = false, voice = 3, high = 1.04, seats = {
		{ x = 100, z = -1634, face = -90, pose = "bowed" },
		{ x = 62, z = -1638.4, face = 180, pose = "wall" },
	} },
	{ id = "rose", house = "rose", bell = false, voice = 1, high = 0.98, seats = {
		{ x = 148.4, z = -1668, face = 90, pose = "bench" },
		{ x = 135.4, z = -1685.4, face = -90, pose = "wall" },
	} },
}

--==========================================================================
-- WHAT STANDS IN THE LANES, THE YARDS AND THE HOUSES (`high`: from 6 on it hides somebody). A sheet hides, and a player walks through it.
--==========================================================================
local WELL = { x = -9, z = -1603.4, r = 2.7 }
local MAST = { x = 8, z = -1617, High = 40 } -- the pole they danced round, in the summer before the war
local solids: { Solid } = {}
local function solid(what: string, x: number, z: number, w: number, d: number, high: number, turn: number?)
	table.insert(solids, { what = what, x = x, z = z, w = w, d = d, high = high, turn = turn })
end

-- the court: the cart nobody loaded any more
solid("cart", -168, -1511, 5, 10, 4.6, 8)
solid("barrels", -137, -1516.4, 4, 4, 3.6)
solid("wood", -161.6, -1493.4, 7, 2.6, 4.2)
-- Gate Street and the Long Row: its far end is shut by a front that has come down
solid("trough", -149.4, -1541, 2.2, 6, 2.4)
solid("crates", -158.4, -1549, 2.8, 4, 4.4)
solid("barrels", -130, -1568.4, 4.4, 2.8, 3.6)
solid("wood", -106.4, -1559.4, 6.6, 2.4, 4.4)
solid("fallen", -71.4, -1564, 6.6, 12, 9)
-- the linen yard: three lines, and what is washed there
solid("sheet", -101, -1599.4, 11, 0.5, 7.4)
solid("sheet", -84, -1604.6, 12, 0.5, 7.4)
solid("sheet", -100, -1610.4, 12, 0.5, 7.4)
solid("sheet", -68, -1598.6, 0.5, 9, 7.4)
solid("tub", -113.4, -1594, 4, 4, 2.6)
solid("wood", -115.6, -1613, 2.6, 7, 4.4)
solid("cart", -61, -1616.4, 9, 4.4, 4.6)
-- the square
solid("well", WELL.x, WELL.z, 5.4, 5.4, 3)
solid("post", MAST.x, MAST.z, 2.4, 2.4, MAST.High)
solid("stall", -24, -1586, 8, 4, 8.4)
solid("stall", 24, -1617, 4, 8, 8.4)
solid("barrels", 30.6, -1583.4, 4, 4, 3.6)
solid("cart", -12, -1634.6, 10, 4.6, 4.6, 6)
solid("crates", -31.4, -1621, 3.6, 3.6, 4.4)
-- Candle Row
solid("barrels", 15.8, -1561, 2.8, 4.4, 3.6)
solid("wood", 44, -1534.8, 7, 2.2, 4.4)
solid("stall", 73, -1526.8, 8, 3.2, 8.4)
solid("crates", 111, -1534.4, 4, 2.8, 4.4)
-- the hen yard
solid("hens", 118.4, -1594.6, 9, 6.4, 7)
solid("wood", 106, -1563.8, 8, 2.6, 4.4)
solid("cart", 76, -1584, 5, 10, 4.6, -24)
solid("sheet", 92, -1577, 12, 0.5, 7.4)
solid("tub", 62, -1565.6, 4, 4, 2.6)
-- Dyers' Row: its cloth hangs across the lane, over the heads
solid("barrels", -22.8, -1652, 2.6, 4.4, 3.6)
solid("crates", -118, -1667.6, 4.4, 2.8, 4.4)
solid("stall", -76, -1668, 8, 3.2, 8.4)
solid("wood", -48, -1676.6, 6.6, 2.4, 4.4)
-- the dyers' yard: four vats and a line
solid("vat", -120, -1634, 5, 5, 4.2)
solid("vat", -120, -1643, 5, 5, 4.2)
solid("vat", -94, -1633.4, 5, 5, 4.2)
solid("vat", -84, -1633.4, 5, 5, 4.2)
solid("sheet", -102, -1641.6, 10, 0.5, 7.4)
solid("wood", -74, -1645.4, 3, 5, 4.4)
-- Bakers' Row: the oven of the street, cold
solid("oven", -57.6, -1705, 7, 6, 7.4)
solid("barrels", 2, -1668, 3, 4.4, 3.6)
solid("crates", 9.2, -1652, 3, 4, 4.4)
solid("cart", -14, -1711.4, 9, 4.2, 4.6)
solid("wood", -79.4, -1712.8, 7, 2, 4.4)
-- the Gate Row and the lane to the gate
solid("stall", 46, -1629.8, 8, 3.2, 8.4)
solid("barrels", 78, -1638.6, 4.4, 2.6, 3.6)
solid("crates", 118, -1629.6, 4.4, 3, 4.4)
solid("bench", 149, -1668, 1.7, 6, 1.7)
solid("winch", 155.8, -1646.5, 3.4, 6, 4.4)
solid("cart", 167, -1702, 5, 10, 4.6, -10)
solid("barrels", 137, -1699, 4, 4, 3.6)
-- the back yard
solid("shed", 47, -1665, 12, 8, 9)
solid("wood", 68, -1698, 9, 3, 4.4)
solid("sheet", 90, -1678, 0.5, 13, 7.4)
solid("sheet", 78, -1671, 12, 0.5, 7.4)
solid("tub", 94, -1697.4, 4, 4, 2.6)
solid("stones", 108, -1696.2, 13, 8.6, 6.4) -- (what the tower behind has lost: they lay there before the yard did)
solid("cart", 62, -1684, 10, 5, 4.6, 18)

-- in the houses: the table under the window, the bed and the cold hearth across the room from the way through it
local INSIDE = {
	-- house, bed x z w d, hearth x z w d
	anne = { bed = { -86.4, -1583, 3.6, 7.4 }, hearth = { -99, -1580.6, 2, 5 } },
	joan = { bed = { 99.8, -1553, 3.6, 7.4 }, hearth = { 87, -1549, 2, 5 } },
	ellen = { bed = { -99.6, -1655, 7.2, 3.6 }, hearth = { -87, -1657.6, 2, 4.6 } },
	kate = { bed = { -34, -1685.6, 3.6, 7.4 }, hearth = { -47, -1689.6, 2, 5 } },
	bess = { bed = { -6.2, -1565, 6.4, 3.6 }, hearth = { -19, -1570.4, 2, 5 } },
	agnes = { bed = { 98, -1656, 5.2, 3.6 }, hearth = { 85, -1650.6, 2, 5 } },
	rose = { bed = { 120, -1675, 7.4, 3.4 }, hearth = { 126, -1689, 5, 2 } },
	home = { bed = { 48.2, -1616.6, 7, 3.8 }, hearth = { 51, -1609, 2, 5 } },
}
for _, w in WINDOWS do
	local h = (INSIDE :: any)[w.house]
	local out = (OUT :: any)[w.out] :: Vector3
	local t = V(w.x, 0, w.z) - out * 2.1
	local across = out.X ~= 0
	solid("table", t.X, t.Z, if across then 2.6 else 5.2, if across then 5.2 else 2.6, 2.7)
	solid("bed", h.bed[1], h.bed[2], h.bed[3], h.bed[4], 2.4)
	solid("hearth", h.hearth[1], h.hearth[2], h.hearth[3], h.hearth[4], 7)
end

--==========================================================================
local Rows = {
	Area = 7,
	Name = "THE WEEPING ROWS",
	Ground = GROUND,
	Floor = FLOOR,

	Rooms = ROOMS,
	Doors = DOORS,
	Door = DOOR,
	Gaps = GAPS,
	Solids = solids,
	Windows = WINDOWS,
	Window = { Sill = SILL, Head = HEAD, Wide = 3.2 },
	Women = WOMEN,

	-- the whole of it: whoever is in here is in the Rows
	Box = { X0 = -178, X1 = 178, Z0 = -1734, Z1 = -1490 },
	-- two places in the walls' feet where a tower stands in
	Towers = {
		{ X0 = -130, X1 = -85, Z0 = -1502, Z1 = -1490 },
		{ X0 = -178, X1 = -161, Z0 = -1631, Z1 = -1578 },
		{ X0 = 161, X1 = 178, Z0 = -1631, Z1 = -1578 },
		{ X0 = 85, X1 = 130, Z0 = -1721, Z1 = -1707 },
	},

	LightProfile = "Rows",

	--======================================================================
	-- WHAT WAKES THEM. Each has an attention of her own, 0 to 1. `Fill`: the seconds in which such a thing fills the whole of it.
	--======================================================================
	Wake = {
		Light = { Far = 26, Fill = 1.2, Near = 12, NearFill = 0.7 }, -- an open lantern she can see
		Run = { Over = 17, Far = 22, Fill = 0.9 }, -- faster than so many studs a second
		Walk = { Over = 9.5, Far = 11, Fill = 2.4 },
		Soft = { Far = 2.6, Fill = 1.1 }, -- crouched, slow, or only standing there
		Touch = 1.9, -- so near: at once
		Blow = { Far = 20, Add = 0.6 }, -- a blow, one of the dead going down, somebody falling
		Shut = { Far = 9, Add = 0.3 }, -- a door in a quiet hand
		Slam = { Far = 24, Add = 0.6 }, -- a door in the hand of somebody who runs
		Listen = 0.34, -- from here on she does not weep: she is still, and her head turns to where it came from
		Calm = 0.08, -- and here she weeps again
		Hold = 0.6, -- so long nothing sinks after the last thing she noticed
		Fade = 0.4, -- a second
		Dull = { Share = 0.5, Seconds = 10 }, -- after she has run for nothing, or has held somebody
	},

	--======================================================================
	-- HOW THEY RUN
	--======================================================================
	Run = {
		Id = "mourner", -- configs/Enemies
		Rise = 0.8, -- to get up
		Speed = 23, -- a walker makes 16, a runner 24 for six seconds (times Scaling.hunterPace)
		Turn = 9, -- radians a second
		Take = 2.5,
		Reach = 5.2, -- higher or lower than so much: she cannot
		Sees = 60, -- whoever she runs after, she sees in the dark so far, when nothing stands between
		Lose = 2.2, -- without seeing or hearing him
		Look = 2, -- she stands, and looks about her
		Sit = 1.3, -- to go down again
		Knock = 3.2, -- she beats on a shut door
		Hold = 2.4, -- her arms round somebody (configs/Caught.mourner)
		After = 5, -- then she kneels there
		Body = 1.15, -- so much room she needs
		Again = 0.3, -- the way is looked for anew
	},

	-- she gets up and goes to her other seat: one at a time, the answer to whoever only stands there
	Wander = { From = 35, To = 60, Speed = 5, Rise = 1.6 },

	--======================================================================
	-- THE CANDLE IN HER WINDOW
	--======================================================================
	Candle = {
		Hold = 1.2,
		Reach = 8,
		Rise = 1.5, -- she gets up without hurry
		Speed = 6.5,
		Wait = 1.6, -- somebody stands in her way: so long she waits for him
		Range = 19,
		Brightness = 1.5,
		Color = Color3.fromRGB(255, 176, 96),
		Street = { Range = 26, Brightness = 1.15 }, -- what falls into the lane
		Chair = 4.6, -- from the middle of the wall to where she sits at the table
	},
	-- the window of the boy's family: every one of them is still for so long and turns her head to it
	HomeStill = 5,

	--======================================================================
	-- THE BELLS, THE MAST, THE WINCH, THE GATE
	--======================================================================
	Bell = { High = BELL_HIGH, Hold = 2, Reach = 8, Out = 2.2 }, -- `Out`: it hangs so far before the wall, on an arm
	Bells = {
		{ id = "joan", x = 95, z = -1536, out = "N" },
		{ id = "ellen", x = -95, z = -1666, out = "S" },
		{ id = "kate", x = -39.4, z = -1702, out = "S" },
	},
	Well = WELL,
	Mast = MAST,
	Winch = { At = V(154.2, GROUND + 3.4, -1646.5), Hold = 2.5, Reach = 9 },
	Gate = {
		Z = -1726, -- they do not go through it: here they stand, their arms held out
		Scream = 2.2, -- after the pull: it wakes all who still sit outside
		-- (2026-12-31, played: Rose is at the gate 5.4 s after the pull, whoever runs from the winch after 3.3)
		-- so high it stands after so many seconds: under the third one goes crouched, under the fourth upright, after the last it is done
		Lift = { { 0, 0 }, { 2.2, 1.2 }, { 4.6, 4.4 }, { 6, 5.9 }, { 9.5, 12 } },
		Longing = 9, -- so long they stand there before they sit down again
	},

	--======================================================================
	-- WHERE THEY BEGIN
	--======================================================================
	Start = { At = V(-154, 5, -1500), Look = V(-154, 5, -1540) },
	Chalk = { At = V(-141, 5.2, -1519.3), face = 180 }, -- on the wall beside the mouth of the street
	-- the one window high in the keep: it goes out when the first of them steps into the street
	-- (straight over the end of Gate Street: whoever comes in sees it between the roofs, and nothing stands before it)
	Keep = { At = V(-154, 232, -2050), Out = -1518.5, Fade = 1.6 },

	--======================================================================
	-- THE FIRST SHOWING: the wind has Anne's shutter, and her candle burns
	--======================================================================
	Show = {
		Near = 38, -- somebody so near who sees her
		Room = "long_row",
		Shutter = 0, -- the wind flings it open
		Head = 1.1, -- the weeping stops; so long the veil is still
		Rise = 1.9, -- she is up
		Run = 2.6, -- and runs
		Speed = 25,
		Out = 0.25, -- her breath puts the candle out, so long after she is there
		Stand = 1.5, -- she stands
	},
	-- her house: the letter, and the candle that they light themselves
	First = { house = "anne", Step = 2.4 }, -- (coming home for the first time she takes nobody)

	--======================================================================
	-- THE WOMAN IN THE STREET (docs/Story.md §8). She is no enemy.
	--======================================================================
	Woman = {
		Trigger = { At = V(-36, 5, -1608), Near = 12 }, -- the first of them comes to the end of the alley
		Speed = 9.5,
		Quick = 12.5, -- with a light in her eyes
		-- x, z, what she does there and for how long
		Way = {
			{ x = 58, z = -1634 },
			{ x = 30, z = -1632.6 },
			{ x = 30.4, z = -1606.6, act = "lay", face = -90, seconds = 3 }, -- the loaf, on the step of her own house
			{ x = 10, z = -1599 },
			{ x = -4.4, z = -1597.4, act = "hand", face = 24, seconds = 2.2, soothes = "bess" },
			{ x = -22, z = -1592.4 },
			{ x = -31.4, z = -1590, act = "key", face = 90, seconds = 1.6 },
			{ x = -37, z = -1590, act = "gone" },
		},
		Door = { x = -34.5, z = -1590, along = "z", Wide = 3.4, High = 6.4 }, -- the small door in the wall of the square
		Close = 3.2, -- somebody so near in her way: she lifts the lantern to his face, and goes on
		Look = 1.7,
		Glare = 24, -- an open lantern so near: her hand before her eyes
		Lantern = { Range = 8, Brightness = 0.55 },
	},

	-- the rattle on the step of the house
	Toy = { id = "rattle", picture = "sword", At = V(32.9, GROUND + 0.75, -1609.2), Reach = 8, Hold = 0.4 },
	Loaf = V(32.8, GROUND + 0.6, -1603.4),

	--======================================================================
	-- THE DEAD: in the yards, never in a lane
	--======================================================================
	Dead = {
		Id = "dead_villager",
		Few = 6, -- for one player
		Many = 9, -- for eight
		Sees = 24,
		Leash = 44,
		List = {
			V(-74, 5, -1612), V(100, 5, -1588), V(56, 5, -1692), V(-106, 5, -1637), V(70, 5, -1572), V(100, 5, -1668),
			V(-60, 5, -1602), V(84, 5, -1694), V(-131, 5, -1652),
		},
	},

	--======================================================================
	-- THE LETTERS (three lines, large and black on cream papyrus)
	--======================================================================
	Letters = {
		{ id = "anne", path = "Letters.Anne", title = "Our window", sign = "Anne", lines = {
			"- If I am asleep in the street, do not wake me.",
			"- Light the candle in our window.",
			"- I will know it is you.",
		} },
		{ id = "gate", path = "Letters.Mast", title = "The gate", sign = "the last watchman", lines = {
			"- The gate hangs on this rope. Three bells hang on it too.",
			"- Tie them, and nobody wakes.",
			"- Or pull, and run.",
		} },
		{ id = "clerk", path = "Letters.Stall", title = "The Company of the North", sign = "Hobb Tarrow, clerk", lines = {
			"- Gone north: sixty-one.",
			"- Come home: none.",
			"- In seven houses the table is still set.",
		} },
	},

	--======================================================================
	-- WORDS
	--======================================================================
	Lines = {
		Rule = "Do not wake them. No light. Crouch.",
		Bells = "Tie the three bells (%d of 3)",
		Rope = "Pull the rope",
		Run = "Run!",
		Done = "The gate is open.",
	},
	Notes = {
		Cover = "Cover your lantern: %s",
		Papa = "\"Papa...\"",
		Lit = "She is home.",
		All = "Every window has a light.",
		NoLight = "You need a lantern to light it.",
	},
	Prompts = {
		Candle = { "Light", "Candle" },
		Bell = { "Tie", "Bell" },
		Rope = { "Pull", "Rope" },
		Open = { "Open", "Door" },
		Shut = { "Shut", "Door" },
		Toy = { "Take", "Rattle" },
	},
	DoorHold = 0.15,

	--======================================================================
	-- SOUNDS (Id, Speed, Volume, Reach; From and To: only those seconds of the clip). Not one of them has been listened to by a person yet.
	--======================================================================
	Sounds = {
		-- seven voices out of three recordings: each woman has her own height (`Women.high`)
		Weep = {
			{ Id = "rbxassetid://9113997586", Speed = 1, Volume = 0.42, Near = 7, Far = 62 },
			{ Id = "rbxassetid://9113996536", Speed = 1, Volume = 0.42, Near = 7, Far = 62 },
			{ Id = "rbxassetid://9113996529", Speed = 1, Volume = 0.42, Near = 7, Far = 62 },
		},
		Gasp = { Id = "rbxassetid://9113996278", Speed = 0.94, Volume = 0.6, Reach = 60 }, -- she has seen a light
		Feet = { Id = "rbxassetid://9113124912", Speed = 1.3, Volume = 0.7, Reach = 90 },
		Knock = { Id = "rbxassetid://9120487388", Speed = 0.95, Volume = 0.8, Reach = 90 },
		Bell = { Id = "rbxassetid://98776183972329", Speed = 1.3, Volume = 1.2, Reach = 600 }, -- our own
		Scream = { Id = "rbxassetid://9116799404", Speed = 0.74, Volume = 2.6, Reach = 700 }, -- the gate, for the first time in forty years
		Shutter = { Id = "rbxassetid://9120800171", Speed = 1.15, Volume = 0.8, Reach = 120, To = 1.6 },
		Blown = { Id = "rbxassetid://9114463219", Speed = 0.9, Volume = 0.4, Reach = 60, From = 0.2, To = 0.75 },
		Light = { Id = "rbxassetid://9114463219", Speed = 1.25, Volume = 0.4, Reach = 40, From = 0.1, To = 0.8 },
		Rag = { Id = "rbxassetid://9120805879", Speed = 0.8, Volume = 0.5, Reach = 30 },
		Toy = { Id = "rbxassetid://138785903528862", Speed = 1.4, Volume = 0.3, Reach = 40, From = 19.45, To = 25 }, -- (as the lamb of the Pest House)
	},
}

--==========================================================================
-- Asked of the lists (pure)
--==========================================================================
local byId: { [string]: Room } = {}
for _, r in ROOMS do
	byId[r.id] = r
end

function Rows.room(id: string): Room?
	return byId[id]
end

-- In the Rows, from the gate behind to the gate before.
function Rows.contains(at: Vector3): boolean
	local B = Rows.Box
	return at.X >= B.X0 and at.X <= B.X1 and at.Z >= B.Z0 and at.Z <= B.Z1
end

function Rows.window(house: string): Window?
	for _, w in WINDOWS do
		if w.house == house then
			return w
		end
	end
	return nil
end

-- the way a window looks: out of the house
function Rows.out(side: string): Vector3
	return (OUT :: any)[side]
end

-- Where she sits at the table of her house, and which way she looks: out of the window.
function Rows.chair(house: string): (Vector3?, number)
	local w = Rows.window(house)
	if not w then
		return nil, 0
	end
	return V(w.x, FLOOR, w.z) - Rows.out(w.out) * Rows.Candle.Chair, (LOOKS :: any)[w.out]
end

function Rows.woman(id: string): Woman?
	for _, w in WOMEN do
		if w.id == id then
			return w
		end
	end
	return nil
end

return table.freeze(Rows)
