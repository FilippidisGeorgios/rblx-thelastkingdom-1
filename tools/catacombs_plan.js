#!/usr/bin/env node
/*
	catacombs_plan.js - writes configs/CatacombsMaze.luau from the drawing below (docs/systems/Catacombs.md).

	The plan is DRAWN BY HAND since 2026-12-27: a hall in the middle, three ways out of it, one lever at the end of each, one gate,
	one road out. (The old one was rolled by a machine: 396 cells, and the developer walked 30 to 40 minutes in it.)

	  WAYS    lines of cells joined one to the next. "c,r": c counts from the west, r from the north.
	  HALLS   blocks of cells with nothing between them.
	  SHIFT   how far a cell's middle lies off the grid, so that no passage runs straight for long.

	node tools/catacombs_plan.js          writes the config and prints the drawing
*/
const fs = require("fs"), path = require("path");
const COLS = 14, ROWS = 11;
const HALLS = [
	{ id: "centre", c0: 9, c1: 10, r0: 2, r1: 4 },
	{ id: "ossuary", c0: 5, c1: 6, r0: 0, r1: 1 },
	{ id: "study", c0: 5, c1: 6, r0: 5, r1: 6 },
	{ id: "gaol", c0: 10, c1: 11, r0: 8, r1: 9 },
	{ id: "gatehall", c0: 2, c1: 3, r0: 6, r1: 7 },
];
const WAYS = [
	"13,2 12,2 11,2 10,2", // the foot of the stair, straight on, the hall
	"9,2 9,1 8,1 7,1 6,1", // north and west: the bones
	"9,1 10,1 11,1 11,2", // a loop back to the way in
	"9,3 8,3 7,3 6,3 6,4 6,5", // west: his room
	"10,4 10,5 10,6 11,6 11,7 11,8", // south: the cells
	"10,6 9,6 8,6 8,7 8,8 9,8 10,8", // and round to them
	"5,1 4,1 3,1 3,2 3,3 4,3 5,3 6,3", // the bones to the west way
	"3,3 3,4 3,5 3,6", // and down to the gate
	"5,6 4,6 3,6", // his room to the gate
	"6,6 7,6 8,6", // his room to the cells
	"8,8 7,8 6,8 5,8 5,7 5,6", // the cells to his room, the long way
	"2,7 2,8 2,9 1,9 1,10 0,10", // THE ROAD, behind the gate
];
const GATE = [2, 7, "S"], EXIT = [0, 10], START = [13, 2];
const FEATURES = [
	["map", "map", 10, 3, "S"],
	["lever", "lever_ossuary", 5, 0, "W"],
	["lever", "lever_study", 6, 5, "E"],
	["lever", "lever_gaol", 11, 9, "S"],
	["paper", "paper1", 9, 4, "S"],
	["paper", "paper2", 6, 0, "N"],
	["paper", "paper3", 5, 5, "W"],
	["paper", "paper4", 10, 9, "W"],
	["bell", "bell1", 11, 1, "N"],
	["bell", "bell2", 3, 4, "W"],
	["bell", "bell3", 7, 8, "S"],
	["pocket", "pocket1", 8, 1, "N"],
	["pocket", "pocket2", 12, 2, "S"],
	["pocket", "pocket3", 4, 3, "S"],
	["pocket", "pocket4", 11, 7, "E"],
	["pocket", "pocket5", 6, 8, "S"],
	["picture", "picture_a", 5, 1, "S"],
	["picture", "picture_b", 11, 8, "E"],
	["nest", "nest1", 10, 1, "N"], ["nest", "nest2", 7, 1, "N"], ["nest", "nest3", 4, 1, "N"], ["nest", "nest4", 7, 3, "N"],
	["nest", "nest5", 3, 2, "W"], ["nest", "nest6", 9, 6, "N"], ["nest", "nest7", 8, 7, "W"], ["nest", "nest8", 5, 8, "W"],
	["nest", "nest9", 4, 6, "S"], ["nest", "nest10", 9, 8, "S"],
];
const cells = Array.from({ length: ROWS }, () => Array(COLS).fill(0));
const used = new Set();
function join(a, b) {
	const [c, r] = a, [d, s] = b;
	used.add(c + "," + r); used.add(d + "," + s);
	if (r === s && Math.abs(c - d) === 1) cells[r][Math.min(c, d)] |= 1;
	else if (c === d && Math.abs(r - s) === 1) cells[Math.min(r, s)][c] |= 2;
	else throw new Error("not neighbours: " + a + " " + b);
}
// (in the middle of the centre stands the pier with the map: nobody walks through it)
for (const h of HALLS) for (let r = h.r0; r <= h.r1; r++) for (let c = h.c0; c <= h.c1; c++) { if (c < h.c1 && !(h.id === "centre" && r === 3)) join([c, r], [c + 1, r]); if (r < h.r1) join([c, r], [c, r + 1]); }
for (const w of WAYS) { const p = w.split(" ").map((s) => s.split(",").map(Number)); for (let i = 1; i < p.length; i++) join(p[i - 1], p[i]); }
join(GATE.slice(0, 2), [GATE[0], GATE[1] + 1]);
// the middles: a little off the grid; halls, the way in and the exit stay
let seed = 41; const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647);
const inHall = (c, r) => HALLS.some((h) => c >= h.c0 && c <= h.c1 && r >= h.r0 && r <= h.r1);
const shift = {};
for (const k of [...used].sort()) {
	const [c, r] = k.split(",").map(Number);
	const dx = (rnd() * 2 - 1) * 3.2, dz = (rnd() * 2 - 1) * 3.2;
	if (!inHall(c, r) && k !== START.join(",") && k !== "2,8") shift[k] = [+dx.toFixed(1), +dz.toFixed(1)];
}
shift["12,2"] = [0, 1.2]; shift["11,2"] = [0, -0.8];
shift[EXIT.join(",")] = [0, -7.2];
const line = (o) => "\t\t" + o + ",\n";
let out = `--!strict
--[[
	Config: CatacombsMaze
	The catacombs' floor plan. WRITTEN BY tools/catacombs_plan.js (the drawing is there: change it there and run it again).

	A plan is a grid of CELLS (${COLS} columns, ${ROWS} rows). Each cell is one digit in \`Cells[row][col]\`:
	  1 = open to the EAST neighbour, 2 = open to the SOUTH neighbour, 3 = both, 0 = neither. Column 0 is the west (the exit
	  side), the last column the east (where you come down); row 0 is the north, the last row the south. South is -z in the world.
	A cell nobody can enter (no opening on any side) is solid earth.

	\`Shift\`: how far a cell's middle lies off the grid, { x, z } in studs. \`Gate\` is the one shut way: the road out lies behind it.
	\`Features\`: what stands in a cell, and on which side of it (\`side\`) it stands.

	Read via: Config.get("CatacombsMaze")
]]

local CatacombsMaze = {
	Cols = ${COLS},
	Rows = ${ROWS},
	Cells = {
`;
for (const r of cells) out += line(`"${r.join("")}"`);
out += "\t},\n\tLow = {}, -- openings only a crouched body can pass: none (closed at the developer's word, 2026-12-27)\n\tHalls = {\n";
for (const h of HALLS) out += line(`{ id = "${h.id}", c0 = ${h.c0}, c1 = ${h.c1}, r0 = ${h.r0}, r1 = ${h.r1} }`);
out += `\t},\n\tRoad = { { 2, 8 }, { 2, 9 }, { 1, 9 }, { 1, 10 }, { 0, 10 } }, -- from the gate to the door\n\tGate = { ${GATE[0]}, ${GATE[1]}, "${GATE[2]}" },\n\tStart = { ${START.join(", ")} },\n\tExit = { ${EXIT.join(", ")} },\n\tFeatures = {\n`;
for (const f of FEATURES) out += line(`{ kind = "${f[0]}", id = "${f[1]}", c = ${f[2]}, r = ${f[3]}, side = "${f[4]}" }`);
out += "\t},\n\tShift = {\n";
for (const k of Object.keys(shift)) out += line(`["${k}"] = { ${shift[k].join(", ")} }`);
out += "\t},\n}\n\nreturn table.freeze(CatacombsMaze)\n";
fs.writeFileSync(path.join(__dirname, "..", "configs", "CatacombsMaze.luau"), out);
for (const f of FEATURES) {
	const [kind, id, c, r, side] = f;
	if (!used.has(c + "," + r)) throw new Error(id + " stands in solid earth");
	const open = side === "E" ? cells[r][c] & 1 : side === "S" ? cells[r][c] & 2 : side === "W" ? c > 0 && cells[r][c - 1] & 1 : r > 0 && cells[r - 1][c] & 2;
	if (open && kind !== "map") throw new Error(id + " stands in an opening");
}
let art = "";
for (let r = 0; r < ROWS; r++) { let a = "", b = ""; for (let c = 0; c < COLS; c++) { const on = used.has(c + "," + r); a += (on ? (inHall(c, r) ? "#" : "o") : ".") + (cells[r][c] & 1 ? "--" : "  "); b += cells[r][c] & 2 ? "|  " : "   "; } art += a + "\n" + b + "\n"; }
console.log(art, used.size + " cells");
