--!strict
--[[
	Config: CatacombsMaze
	The catacombs' floor plan. WRITTEN BY tools/catacombs_plan.js (the drawing is there: change it there and run it again).

	A plan is a grid of CELLS (14 columns, 11 rows). Each cell is one digit in `Cells[row][col]`:
	  1 = open to the EAST neighbour, 2 = open to the SOUTH neighbour, 3 = both, 0 = neither. Column 0 is the west (the exit
	  side), the last column the east (where you come down); row 0 is the north, the last row the south. South is -z in the world.
	A cell nobody can enter (no opening on any side) is solid earth.

	`Shift`: how far a cell's middle lies off the grid, { x, z } in studs. `Gate` is the one shut way: the road out lies behind it.
	`Features`: what stands in a cell, and on which side of it (`side`) it stands.

	Read via: Config.get("CatacombsMaze")
]]

local CatacombsMaze = {
	Cols = 14,
	Rows = 11,
	Cells = {
		"00000320000000",
		"00031111131200",
		"00020000033110",
		"00031131122000",
		"00020020012000",
		"00020320002000",
		"00331311311200",
		"00300200200200",
		"00200111113200",
		"03000000001000",
		"10000000000000",
	},
	Low = {}, -- openings only a crouched body can pass: none (closed at the developer's word, 2026-12-27)
	Halls = {
		{ id = "centre", c0 = 9, c1 = 10, r0 = 2, r1 = 4 },
		{ id = "ossuary", c0 = 5, c1 = 6, r0 = 0, r1 = 1 },
		{ id = "study", c0 = 5, c1 = 6, r0 = 5, r1 = 6 },
		{ id = "gaol", c0 = 10, c1 = 11, r0 = 8, r1 = 9 },
		{ id = "gatehall", c0 = 2, c1 = 3, r0 = 6, r1 = 7 },
	},
	Road = { { 2, 8 }, { 2, 9 }, { 1, 9 }, { 1, 10 }, { 0, 10 } }, -- from the gate to the door
	Gate = { 2, 7, "S" },
	Start = { 13, 2 },
	Exit = { 0, 10 },
	Features = {
		{ kind = "map", id = "map", c = 10, r = 3, side = "S" },
		{ kind = "lever", id = "lever_ossuary", c = 5, r = 0, side = "W" },
		{ kind = "lever", id = "lever_study", c = 6, r = 5, side = "E" },
		{ kind = "lever", id = "lever_gaol", c = 11, r = 9, side = "S" },
		{ kind = "paper", id = "paper1", c = 9, r = 4, side = "S" },
		{ kind = "paper", id = "paper2", c = 6, r = 0, side = "N" },
		{ kind = "paper", id = "paper3", c = 5, r = 5, side = "W" },
		{ kind = "paper", id = "paper4", c = 10, r = 9, side = "W" },
		{ kind = "bell", id = "bell1", c = 11, r = 1, side = "N" },
		{ kind = "bell", id = "bell2", c = 3, r = 4, side = "W" },
		{ kind = "bell", id = "bell3", c = 7, r = 8, side = "S" },
		{ kind = "pocket", id = "pocket1", c = 8, r = 1, side = "N" },
		{ kind = "pocket", id = "pocket2", c = 12, r = 2, side = "S" },
		{ kind = "pocket", id = "pocket3", c = 4, r = 3, side = "S" },
		{ kind = "pocket", id = "pocket4", c = 11, r = 7, side = "E" },
		{ kind = "pocket", id = "pocket5", c = 6, r = 8, side = "S" },
		{ kind = "picture", id = "picture_a", c = 5, r = 1, side = "S" },
		{ kind = "picture", id = "picture_b", c = 11, r = 8, side = "E" },
		{ kind = "nest", id = "nest1", c = 10, r = 1, side = "N" },
		{ kind = "nest", id = "nest2", c = 7, r = 1, side = "N" },
		{ kind = "nest", id = "nest3", c = 4, r = 1, side = "N" },
		{ kind = "nest", id = "nest4", c = 7, r = 3, side = "N" },
		{ kind = "nest", id = "nest5", c = 3, r = 2, side = "W" },
		{ kind = "nest", id = "nest6", c = 9, r = 6, side = "N" },
		{ kind = "nest", id = "nest7", c = 8, r = 7, side = "W" },
		{ kind = "nest", id = "nest8", c = 5, r = 8, side = "W" },
		{ kind = "nest", id = "nest9", c = 4, r = 6, side = "S" },
		{ kind = "nest", id = "nest10", c = 9, r = 8, side = "S" },
	},
	Shift = {
		["0,10"] = { 0, -7.2 },
		["1,10"] = { 1, 0.4 },
		["1,9"] = { 1.2, 1.8 },
		["10,1"] = { -2.5, -1.2 },
		["10,5"] = { -1.5, 3.1 },
		["10,6"] = { 2.8, 1.9 },
		["11,1"] = { 2.4, 1.7 },
		["11,2"] = { 0, -0.8 },
		["11,6"] = { 1.6, -2.1 },
		["11,7"] = { -2, -2.8 },
		["12,2"] = { 0, 1.2 },
		["2,9"] = { -2, 1.2 },
		["3,1"] = { 2.8, 2.3 },
		["3,2"] = { -2.1, 3.2 },
		["3,3"] = { -0.4, -0.4 },
		["3,4"] = { -1.4, 1.6 },
		["3,5"] = { -1.2, 2.4 },
		["4,1"] = { 1, 1.4 },
		["4,3"] = { 0.9, 1.5 },
		["4,6"] = { 1.2, -2.4 },
		["5,3"] = { 1.1, -2.2 },
		["5,7"] = { -2.3, 3.1 },
		["5,8"] = { 2.1, 1.8 },
		["6,3"] = { 0.1, 0.5 },
		["6,4"] = { -2.1, -2.6 },
		["6,8"] = { 1.7, -2.3 },
		["7,1"] = { -2.5, -2.6 },
		["7,3"] = { -1.6, 2.8 },
		["7,6"] = { 0.5, 2.8 },
		["7,8"] = { -2.4, -1.9 },
		["8,1"] = { 0.9, 2.6 },
		["8,3"] = { -2.1, 1.6 },
		["8,6"] = { 0.3, -2.3 },
		["8,7"] = { 2.3, -2.7 },
		["8,8"] = { -1.3, -2.4 },
		["9,1"] = { -0.3, -0.4 },
		["9,6"] = { 1.3, -2.4 },
		["9,8"] = { 3.2, 2 },
	},
}

return table.freeze(CatacombsMaze)
