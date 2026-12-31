--!strict
--[[
	ChalkHand (2026-12-31)
	The handwriting of a boy of eight, in chalk (docs/Story.md: in every place he has left Papa the rule, low on the wall, with three
	strokes under it, and beside it the toy he hid there, drawn with a few lines).

	Pure arithmetic: letters and drawings are lists of lines, right and up of their left lower corner; whoever builds a place lays them on
	his wall as thin plates (`plates`). Nothing here touches the world, so a spec can ask everything of it.

	    local hand = ChalkHand.write("Do not wake them.", 0.8, Random.new(6))      -- letters 0.8 high
	    for _, p in ChalkHand.plates(board, hand.lines, 0.075) do … end            -- board: a CFrame on the wall, looking INTO it

	The hand: capitals, no two of them as high, none of them quite upright, the line climbs a little: he wrote in the dark and in a hurry.

	Location: ReplicatedStorage.Shared.World.ChalkHand (used by the builders of the places: tools/BuildRows and the others)
]]

local ChalkHand = {}

export type Line = { Vector2 }
export type Writing = { lines: { Line }, wide: number, high: number }
export type Plate = { cframe: CFrame, long: number, wide: number }

ChalkHand.COLOR = Color3.fromRGB(205, 200, 186)
ChalkHand.MATERIAL = Enum.Material.Concrete -- (rough: smooth and white it shone in the lantern like a lamp: Shared/Fear/Chalk)

local v = Vector2.new

-- Every letter in a box one high: how wide it is, and its lines.
type Letter = { wide: number, lines: { Line } }
local function letter(wide: number, ...: Line): Letter
	return { wide = wide, lines = { ... } }
end
local ROUND: Line = { v(0.36, 1), v(0.1, 0.84), v(0, 0.5), v(0.1, 0.14), v(0.36, 0), v(0.62, 0.15), v(0.72, 0.5), v(0.61, 0.86), v(0.34, 1.02) }
local LETTERS: { [string]: Letter } = {
	A = letter(0.72, { v(0, 0), v(0.36, 1), v(0.72, 0) }, { v(0.13, 0.36), v(0.6, 0.38) }),
	B = letter(0.6, { v(0, 0), v(0, 1), v(0.4, 0.94), v(0.46, 0.72), v(0.05, 0.54), v(0.52, 0.42), v(0.55, 0.12), v(0, 0) }),
	C = letter(0.62, { v(0.6, 0.86), v(0.36, 1), v(0.08, 0.8), v(0, 0.46), v(0.12, 0.12), v(0.4, 0), v(0.62, 0.14) }),
	D = letter(0.66, { v(0.02, 0), v(0, 1) }, { v(-0.04, 1), v(0.4, 0.9), v(0.64, 0.55), v(0.5, 0.16), v(-0.02, 0) }),
	E = letter(0.54, { v(0.54, 1), v(0, 0.98), v(0.02, 0), v(0.56, 0.02) }, { v(0.02, 0.52), v(0.42, 0.54) }),
	F = letter(0.54, { v(0.54, 1), v(0, 0.98), v(0.02, 0) }, { v(0.02, 0.52), v(0.42, 0.54) }),
	G = letter(0.68, { v(0.62, 0.88), v(0.36, 1), v(0.08, 0.8), v(0, 0.46), v(0.12, 0.12), v(0.42, 0), v(0.66, 0.12), v(0.66, 0.44), v(0.38, 0.44) }),
	H = letter(0.62, { v(0, 0), v(0.02, 1) }, { v(0.62, 0), v(0.6, 1) }, { v(0.01, 0.5), v(0.61, 0.54) }),
	I = letter(0.06, { v(0.03, 0), v(0.02, 1) }),
	J = letter(0.44, { v(0.42, 1), v(0.42, 0.2), v(0.24, 0), v(0, 0.16) }),
	K = letter(0.6, { v(0, 0), v(0.02, 1) }, { v(0.56, 0.98), v(0.03, 0.44), v(0.6, 0) }),
	L = letter(0.52, { v(0.02, 1), v(0, 0.02), v(0.52, 0) }),
	M = letter(0.82, { v(0, 0), v(0.08, 1), v(0.41, 0.4), v(0.74, 1), v(0.82, 0) }),
	N = letter(0.64, { v(0, 0), v(0.02, 1), v(0.62, 0.02), v(0.64, 1) }),
	O = letter(0.72, ROUND),
	P = letter(0.56, { v(0.02, 0), v(0, 1), v(0.44, 0.94), v(0.54, 0.72), v(0.36, 0.5), v(0.02, 0.46) }),
	Q = letter(0.76, ROUND, { v(0.44, 0.26), v(0.78, -0.08) }),
	R = letter(0.6, { v(0.02, 0), v(0, 1), v(0.44, 0.94), v(0.54, 0.74), v(0.36, 0.53), v(0.02, 0.5) }, { v(0.24, 0.5), v(0.6, 0) }),
	S = letter(0.58, { v(0.54, 0.88), v(0.3, 1), v(0.05, 0.84), v(0.12, 0.58), v(0.46, 0.44), v(0.56, 0.2), v(0.3, 0), v(0, 0.12) }),
	T = letter(0.66, { v(0, 0.98), v(0.66, 1) }, { v(0.34, 1), v(0.32, 0) }),
	U = letter(0.62, { v(0, 1), v(0.02, 0.24), v(0.3, 0), v(0.58, 0.22), v(0.62, 1) }),
	V = letter(0.68, { v(0, 1), v(0.35, 0), v(0.68, 1) }),
	W = letter(0.94, { v(0, 1), v(0.24, 0), v(0.47, 0.66), v(0.7, 0), v(0.94, 1) }),
	X = letter(0.64, { v(0, 1), v(0.64, 0) }, { v(0.62, 1), v(0, 0) }),
	Y = letter(0.64, { v(0, 1), v(0.32, 0.5), v(0.64, 1) }, { v(0.32, 0.5), v(0.3, 0) }),
	Z = letter(0.6, { v(0.02, 1), v(0.6, 0.98), v(0, 0.02), v(0.62, 0) }),
	["."] = letter(0.08, { v(0, 0), v(0.08, 0.06) }),
	[","] = letter(0.1, { v(0.08, 0.06), v(0, -0.16) }),
	["'"] = letter(0.08, { v(0.06, 1.05), v(0.02, 0.84) }),
}
local GAP, SPACE = 0.2, 0.5

-- Can it be written? (Everything the rules need; a spec asks it for each of them.)
function ChalkHand.knows(text: string): boolean
	for c in text:upper():gmatch(".") do
		if c ~= " " and not LETTERS[c] then
			return false
		end
	end
	return true
end

-- One line of words, `size` high. `random`: another hand each time, the same for the same seed.
function ChalkHand.write(text: string, size: number, random: Random): Writing
	local out: { Line } = {}
	local x, climb = 0, random:NextNumber(0.004, 0.03)
	for c in text:upper():gmatch(".") do
		local l = LETTERS[c]
		if not l then
			x += SPACE * size * random:NextNumber(0.9, 1.2)
			continue
		end
		local tall = size * random:NextNumber(0.88, 1.1)
		local lean = random:NextNumber(-0.09, 0.11)
		local lift = x * climb + size * random:NextNumber(-0.05, 0.05)
		for _, line in l.lines do
			local made: Line = {}
			for _, p in line do
				local up = p.Y * tall
				table.insert(made, v(x + p.X * tall + up * lean + random:NextNumber(-0.014, 0.014) * size, lift + up + random:NextNumber(-0.014, 0.014) * size))
			end
			table.insert(out, made)
		end
		x += (l.wide + GAP) * tall
	end
	return { lines = out, wide = math.max(0, x - GAP * size), high = size * 1.2 }
end

-- The three strokes under each rule: three calls of the horn, three fingers.
function ChalkHand.three(size: number, random: Random): Writing
	local out: { Line } = {}
	for i = 0, 2 do
		local x = i * size * 0.42
		local lean = random:NextNumber(0.02, 0.16) * size
		table.insert(out, { v(x, random:NextNumber(-0.06, 0.04) * size), v(x + lean, random:NextNumber(0.9, 1.08) * size) })
	end
	return { lines = out, wide = size, high = size * 1.1 }
end

local function round(x: number, y: number, w: number, h: number, n: number, from: number?): Line
	local l: Line = {}
	for i = 0, n do
		local a = (from or 0) + i / n * 2 * math.pi
		table.insert(l, v(x + math.cos(a) * w, y + math.sin(a) * h))
	end
	return l
end

--[[
	The toys as he draws them, each about one high. (docs/Story.md §4: lamb, boat, bird, knight, owl, rattle, puppet, crown; the horse is
	drawn only on the last table.)
]]
local TOYS: { [string]: { Line } } = {
	lamb = {
		{ v(0.3, 0.3), v(0.18, 0.44), v(0.26, 0.6), v(0.42, 0.68), v(0.6, 0.72), v(0.8, 0.68), v(0.96, 0.6), v(1.02, 0.44), v(0.9, 0.3), v(0.6, 0.26), v(0.3, 0.3) },
		round(0.12, 0.72, 0.15, 0.13, 6),
		{ v(0.2, 0.84), v(0.32, 0.92), v(0.26, 0.78) },
		{ v(0.36, 0.28), v(0.34, 0) },
		{ v(0.5, 0.26), v(0.5, 0) },
		{ v(0.76, 0.28), v(0.76, 0) },
		{ v(0.9, 0.3), v(0.92, 0) },
	},
	boat = {
		{ v(0, 0.36), v(0.2, 0.04), v(0.88, 0.02), v(1.1, 0.4), v(0, 0.36) },
		{ v(0.54, 0.38), v(0.54, 0.7) },
		{ v(0.54, 0.7), v(0.47, 0.82), v(0.55, 1), v(0.62, 0.82), v(0.54, 0.7) },
	},
	bird = {
		{ v(0.96, 0.56), v(0.72, 0.68), v(0.56, 0.5), v(0.2, 0.46), v(0, 0.64), v(0.1, 0.24), v(0.42, 0.1), v(0.76, 0.22), v(0.88, 0.5) },
		{ v(0.96, 0.56), v(1.12, 0.5), v(0.9, 0.44) },
		{ v(0.36, 0.36), v(0.52, 0.24), v(0.3, 0.2) },
		{ v(0.44, 0.1), v(0.42, 0) },
		{ v(0.58, 0.12), v(0.58, 0) },
	},
	knight = {
		round(0.4, 0.84, 0.13, 0.13, 6),
		{ v(0.27, 0.88), v(0.4, 1.08), v(0.53, 0.88) },
		{ v(0.4, 0.7), v(0.4, 0.32) },
		{ v(0.4, 0.32), v(0.24, 0) },
		{ v(0.4, 0.32), v(0.56, 0) },
		{ v(0.1, 0.5), v(0.4, 0.62), v(0.72, 0.56) },
		{ v(0.74, 0.34), v(0.72, 1.02) },
		{ v(0.64, 0.6), v(0.84, 0.62) },
	},
	owl = {
		{ v(0.14, 0.94), v(0.06, 0.6), v(0.1, 0.2), v(0.36, 0.04), v(0.62, 0.2), v(0.68, 0.6), v(0.6, 0.94), v(0.5, 0.86), v(0.24, 0.86), v(0.14, 0.94) },
		round(0.25, 0.66, 0.11, 0.11, 6),
		round(0.51, 0.66, 0.11, 0.11, 6),
		{ v(0.34, 0.54), v(0.38, 0.44), v(0.42, 0.54) },
		{ v(0.22, 0.32), v(0.3, 0.24), v(0.38, 0.32), v(0.46, 0.24), v(0.54, 0.32) },
	},
	rattle = {
		round(0.5, 0.74, 0.25, 0.24, 8),
		{ v(0.44, 0.5), v(0.26, 0.02) },
		{ v(0.56, 0.5), v(0.36, 0) },
		{ v(0.27, 0.76), v(0.5, 0.7), v(0.74, 0.78) },
		{ v(0.92, 0.6), v(1.06, 0.54) },
		{ v(0.94, 0.8), v(1.1, 0.84) },
		{ v(0.08, 0.62), v(-0.06, 0.56) },
	},
	puppet = {
		round(0.4, 0.82, 0.18, 0.17, 7),
		{ v(0.4, 1), v(0.41, 0.64) },
		{ v(0.27, 0.74), v(0.32, 0.7), v(0.37, 0.74) },
		{ v(0.44, 0.7), v(0.49, 0.74), v(0.54, 0.7) },
		{ v(0.32, 0.64), v(0.12, 0.04), v(0.68, 0.04), v(0.48, 0.64) },
		{ v(0.27, 0.5), v(0.04, 0.4) },
		{ v(0.53, 0.5), v(0.76, 0.4) },
	},
	crown = {
		{ v(0.06, 0.1), v(0, 0.76), v(0.24, 0.42), v(0.4, 0.9), v(0.58, 0.42), v(0.82, 0.78), v(0.78, 0.1), v(0.06, 0.1) },
		{ v(0.05, 0.24), v(0.79, 0.24) },
	},
	horse = {
		{ v(0.02, 0.74), v(0.08, 0.66), v(0.24, 0.72), v(0.34, 0.5), v(0.86, 0.5), v(1, 0.34) },
		{ v(0.02, 0.74), v(0.2, 0.94), v(0.36, 0.84), v(0.46, 0.62) },
		{ v(0.34, 0.5), v(0.3, 0.3), v(0.84, 0.3), v(0.86, 0.5) },
		{ v(0.34, 0.3), v(0.28, 0) },
		{ v(0.46, 0.3), v(0.46, 0) },
		{ v(0.72, 0.3), v(0.72, 0) },
		{ v(0.82, 0.3), v(0.88, 0) },
	},
}
ChalkHand.Toys = TOYS

-- A toy, `size` high.
function ChalkHand.toy(name: string, size: number, random: Random): Writing
	local out: { Line } = {}
	local wide = 0
	for _, line in TOYS[name] or {} do
		local made: Line = {}
		for _, p in line do
			wide = math.max(wide, p.X * size)
			table.insert(made, p * size + v(random:NextNumber(-0.012, 0.012), random:NextNumber(-0.012, 0.012)) * size)
		end
		table.insert(out, made)
	end
	return { lines = out, wide = wide, high = size }
end

-- The same lines, moved.
function ChalkHand.moved(lines: { Line }, by: Vector2): { Line }
	local out: { Line } = {}
	for _, line in lines do
		local made: Line = {}
		for _, p in line do
			table.insert(made, p + by)
		end
		table.insert(out, made)
	end
	return out
end

--[[
	A whole board: the rule in one or two lines, three strokes under it, the toy beside it. Its middle is nought.
]]
function ChalkHand.board(rows: { string }, toy: string, size: number, seed: number): Writing
	local random = Random.new(seed)
	local out: { Line } = {}
	local wide = 0
	local step = size * 1.42
	local written: { Writing } = {}
	for _, text in rows do
		local w = ChalkHand.write(text, size, random)
		wide = math.max(wide, w.wide)
		table.insert(written, w)
	end
	local high = #rows * step + size * 1.5
	for i, w in written do
		for _, l in ChalkHand.moved(w.lines, v(-wide / 2 + random:NextNumber(0, 0.25) * size, high / 2 - i * step)) do
			table.insert(out, l)
		end
	end
	for _, l in ChalkHand.moved(ChalkHand.three(size * 0.9, random).lines, v(-wide / 2 + size * 0.2, -high / 2)) do
		table.insert(out, l)
	end
	local t = ChalkHand.toy(toy, size * 1.9, random)
	for _, l in ChalkHand.moved(t.lines, v(wide / 2 + size * 0.9, -high * 0.12)) do
		table.insert(out, l)
	end
	return { lines = out, wide = wide + size * 0.9 + t.wide, high = high }
end

--[[
	Thin plates for these lines on a board. `board`: its middle on the face of the wall; it LOOKS into the wall, its right is the
	reader's right. No two strokes are quite as wide.
]]
function ChalkHand.plates(board: CFrame, lines: { Line }, wide: number, random: Random?): { Plate }
	local list: { Plate } = {}
	local r = random or Random.new(1)
	for _, line in lines do
		local w = wide * r:NextNumber(0.8, 1.25)
		for i = 1, #line - 1 do
			local a, b = line[i], line[i + 1]
			local along = b - a
			local long = along.Magnitude
			if long > 1e-3 then
				local mid = (a + b) / 2
				-- its X along the stroke, its Z out of the wall
				local turn = math.atan2(along.Y, along.X)
				table.insert(list, { cframe = board * CFrame.new(mid.X, mid.Y, 0) * CFrame.Angles(0, 0, turn), long = long + w * 0.7, wide = w })
			end
		end
	end
	return list
end

return table.freeze(ChalkHand)
