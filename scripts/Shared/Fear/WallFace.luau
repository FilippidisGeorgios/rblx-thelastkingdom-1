--!strict
--[[
	Fear.WallFace (2026-12-30)
	A face in a wall. The developer liked those of the first Catacombs best ("it was more frightening then: put those faces on the
	walls again"): two white eyes and a crooked row of teeth, at the end of a long passage. They were painted things that hung there
	for good. This one is IN the earth, and it is alive.

	WHAT IT IS MADE OF. The head of one of the dead (the guard's: a drawn face with hollow eyes, and it has NO MOUTH), seven times as
	large as a man's, of the wall's own stuff and in its colour, sunk into the wall to the cheekbones. It is a whole head, so it can
	come out of the earth, sink into it again, and TURN in it, after whoever goes by. Two white eyes lie in its hollows, under lids
	that go up; and in a face that had no mouth one opens: a crooked row of teeth from cheek to cheek, on a black that no light
	reaches. Then the jaw comes down, far too far: it is the same head once more, that lies in the first until then.
	Where the head has not come yet (a place that is not all here) the face is what it was at first: a few lumps of earth, the eyes
	and the teeth, each where a ray of its own met the wall.

	ASLEEP it is only earth: a brow, a nose, two shut lids. Whoever goes by with a lantern sees that something is wrong with this
	wall, and no more.

	What it looks like is one pure table (`pieces`), told by these numbers:
	    eyes   0 shut .. 1 wide open
	    grin   0 no mouth .. 1 the whole crooked row of teeth
	    gape   0 the teeth are together .. 1 the jaw hangs down to the breast
	    gaze   which way the pupils look: right and up of the middle, -1 .. 1
	    pupil  0 blank white eyes .. 1 they have seen you
	    focus  a point: both eyes are turned to it (from close by the two of them do not look the same way)
	    sleep  0 a bare wall .. 1 the head stands out of it (nil: 0: eyes and teeth in a bare wall; eyes alone: two cracks in its
	           crust, and what looks out of them)
	    turn, nod, tilt   degrees the head is turned to the right (as you see it), bowed, laid over to the right
	    leap   0 it is in its wall .. 1 it is where `reach` has said: before somebody's eyes
	    hole   0 or 1: the head is not in its wall any more, and where it was the wall is torn open (with sleep 0). Eyes and grin
	           are then what looks out of it: there is no face round them, only the black

	Location: ReplicatedStorage.Shared.Fear.WallFace (client; the pieces are plain parts, made once and used again).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sense = require(script.Parent.Sense)

local WallFace = {}

export type Look = {
	eyes: number,
	grin: number,
	gape: number,
	gaze: Vector2,
	pupil: number,
	focus: Vector3?,
	sleep: number?,
	turn: number?,
	nod: number?,
	tilt: number?,
	leap: number?,
	hole: number?,
}
export type Piece = {
	kind: string, -- "eye", "pupil", "socket", "tooth", "maw", "earth" (the wall's own stuff), "slab" (a plate of it)
	spot: number, -- which place of the face it lies on (`SPOTS`)
	off: Vector2, -- right and up of that place, studs
	size: Vector3, -- wide, high, thick
	turn: number, -- degrees, to the left
	out: number, -- how far it stands before the wall
	show: number, -- 0 not there .. 1
	drop: number, -- how far the falling jaw has carried it down (it is in `off` already)
	lift: number?, -- a plate: how steeply its inner edge stands off the wall, degrees
}

--==========================================================================
-- THE HEAD
--==========================================================================
local HEAD = "dead_guard" -- whose (ReplicatedStorage.TLK_Bodies: they lie there for every player already)
local LARGE = Vector3.new(7.8, 6.4, 4.6) -- how much larger than his: broader than a man's face should be, and flatter
-- Measured on that mesh, in its own studs: x to ITS right, y up from the middle of its box, z how far behind its foremost point.
local EYE = Vector3.new(0.105, 0.062, 0.148)
local FRONT = -0.370 -- its foremost point
local NARROW = 0.6 -- the jaw against the head: what is behind its chin must not look out at the sides
-- the row of teeth from its left cheek to its right one (from our left to our right): the place, and which way the skin looks there
local ROW = 6 -- teeth to either side of the middle one
local GUMS: { { number } } = {
	{ 0.185, -0.050, 0.162, 0.69, -0.62, -0.33 },
	{ 0.154, -0.085, 0.171, 0.74, -0.56, -0.36 },
	{ 0.123, -0.114, 0.125, 0.87, -0.19, -0.44 },
	{ 0.092, -0.136, 0.073, 0.71, -0.16, -0.67 },
	{ 0.062, -0.152, 0.054, 0.38, -0.19, -0.90 },
	{ 0.031, -0.162, 0.049, 0.16, -0.24, -0.94 },
	{ 0.000, -0.165, 0.049, -0.15, -0.25, -0.94 },
	{ -0.031, -0.162, 0.060, -0.49, -0.22, -0.84 },
	{ -0.062, -0.152, 0.080, -0.72, -0.21, -0.65 },
	{ -0.092, -0.136, 0.130, -0.88, -0.22, -0.41 },
	{ -0.123, -0.114, 0.200, -0.94, -0.13, -0.25 },
	{ -0.154, -0.085, 0.230, -0.67, -0.33, -0.64 },
	{ -0.185, -0.050, 0.240, -0.67, -0.49, -0.52 },
}
local EACH = GUMS[1][1] * LARGE.X / ROW -- studs from one tooth to the next

type Place = { at: Vector3, out: Vector3 } -- from between its eyes, at its foremost plane: x to its right, y up, z into the wall
local PLACES: { Place } = {}
-- the same places seen from before it: right and up of the middle between its eyes. The two eyes, then a column for every tooth
local SPOTS: { Vector2 } = {}
local function place(x: number, y: number, z: number, out: Vector3)
	local at = Vector3.new(x * LARGE.X, (y - EYE.Y) * LARGE.Y, z * LARGE.Z)
	table.insert(PLACES, { at = at, out = out })
	table.insert(SPOTS, Vector2.new(-at.X, at.Y))
end
place(EYE.X, EYE.Y, EYE.Z, Vector3.new(0, 0, -1))
place(-EYE.X, EYE.Y, EYE.Z, Vector3.new(0, 0, -1))
for _, g in GUMS do
	-- (what lies on a cheek still looks half at you: a tooth seen from its edge is none)
	place(g[1], g[2], g[3], (Vector3.new(g[4], g[5], g[6]) + Vector3.new(0, 0, -1.1)).Unit)
end
WallFace.SPOTS = SPOTS
-- how steep the line of its lips is at every tooth (degrees, to the left)
local RISE: { number } = {}
for n = 1, 2 * ROW + 1 do
	local a, b = SPOTS[math.max(1, n - 1) + 2], SPOTS[math.min(2 * ROW + 1, n + 1) + 2]
	RISE[n] = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
end

-- (every tooth its own: no two are alike, and the face is the same each time)
local TEETH: { { long: number, low: number, turn: number, wide: number, gone: boolean } } = {}
do
	local r = Random.new(1227)
	for k = -ROW, ROW do
		TEETH[k + ROW + 1] = {
			long = r:NextNumber(0.34, 0.66),
			low = r:NextNumber(0.22, 0.42),
			turn = r:NextNumber(-9, 9) - k * 3,
			wide = r:NextNumber(0.15, 0.22),
			gone = r:NextNumber() < 0.12 and k ~= 0,
		}
	end
end

--[[
	The hole it leaves: as large as the head. It has broken out of the earth: round the rim stand the plates of the crust, pushed up
	from inside, and what is between and behind them is black (the black pieces of its mouth).
]]
local MIDDLE = Vector2.new(0, -0.5) -- of the hole, from between the eyes
local RIM = Vector2.new(1.85, 2.3) -- half as wide, half as high
-- the plates: where (degrees round the hole), how far out (1: on the rim), how long, how broad, turned out of the round, and
-- how steeply it stands
local SLABS: { { number } } = {
	{ 6, 1.02, 1.9, 1.05, 14, 16 }, { 38, 1.16, 1.6, 1.15, -18, 10 }, { 70, 1, 1.9, 0.95, 9, 20 }, { 103, 1.12, 1.5, 1.1, -20, 12 },
	{ 132, 0.98, 1.8, 0.95, 12, 18 }, { 164, 1.14, 2, 1.1, -10, 11 }, { 198, 1, 1.6, 1.1, 20, 17 }, { 228, 1.15, 1.7, 1.2, -13, 9 },
	{ 259, 1, 1.75, 0.95, 11, 21 }, { 291, 1.13, 1.5, 1.15, -20, 12 }, { 326, 0.99, 2, 1.05, 16, 15 },
}
--[[
	An eye that opens in a bare wall is a crack in its crust: four plates of it stand up round what looks out. Of our right eye (the
	left one is the same, mirrored): right and up of its middle, how long, how broad, how it lies, how steeply it stands. The upper
	edge comes down toward the nose.
]]
local CRACK: { { number } } = {
	{ 0.32, 0.46, 0.95, 0.5, 104, 24 }, { -0.4, 0.2, 0.85, 0.46, 122, 18 }, { -0.3, -0.38, 0.8, 0.4, 258, 16 }, { 0.4, -0.22, 0.8, 0.44, 292, 22 },
}
-- and the black: nine pieces inside the rim, five round the middle
local BLACK: { { number } } = {}
for i = 1, 2 * ROW + 2 do
	table.insert(BLACK, if i <= 9 then { i * 40, 0.6 } else { i * 72 + 20, 0.24 })
end
local function onRim(degrees: number, far: number): Vector2
	local a = math.rad(degrees)
	return Vector2.new(math.cos(a) * RIM.X * far, math.sin(a) * RIM.Y * far) + MIDDLE
end
-- (over and under the eyes a wall below the ground bends toward you)
local function bend(y: number): number
	return 0.13 * (y - MIDDLE.Y) ^ 2
end
local function tear(list: { Piece }, hole: number)
	local black, slabs = 0, 0
	for _, piece in list do
		if piece.kind == "maw" then
			black += 1
			local to = onRim(BLACK[black][1], BLACK[black][2])
			piece.off = to * hole - SPOTS[piece.spot]
			piece.size = Vector3.new(1.7 * hole, 1.9 * hole, if black <= 9 then 0.2 else 0.3)
			piece.turn, piece.out, piece.show, piece.drop = 0, 0.05 + bend(to.Y) * hole, 1, 0
		elseif piece.kind == "slab" then
			slabs += 1
			local c = SLABS[slabs]
			local to = onRim(c[1], c[2])
			piece.off = to * hole - SPOTS[piece.spot]
			piece.size = Vector3.new(c[4] * hole, c[3] * hole, 0.3)
			piece.turn, piece.out, piece.show, piece.lift = c[1] + c[5], 0.02 + bend(to.Y) * hole, 1, c[6]
		elseif piece.kind == "socket" then
			piece.show = 0
		else
			piece.out += 0.3 -- what looks out of it lies before the black
			if piece.kind == "tooth" and (piece.spot < 5 or piece.spot > 2 * ROW + 1) then
				piece.show = 0 -- (and no tooth on the crust)
			end
		end
	end
end

function WallFace.pieces(look: Look): { Piece }
	local list: { Piece } = {}
	local open, grin, gape = math.clamp(look.eyes, 0, 1), math.clamp(look.grin, 0, 1), math.clamp(look.gape, 0, 1)
	local sleep = math.clamp(look.sleep or 0, 0, 1)
	-- a head that stands out of its wall has a mouth: shut it is one crooked line, much too long
	local lips = math.clamp(sleep * 4 - 2.2, 0, 1)
	local hole = math.clamp(look.hole or 0, 0, 1)
	local crack = if sleep < 0.02 and grin < 0.02 and hole < 0.02 then open else 0 -- eyes in a bare wall, and nothing else of a face
	for i, side in { -1, 1 } do
		-- shut it is a slit, wide it is nearly round; screaming the eyes are larger than they should be
		local wide = 0.82 + 0.25 * gape
		local high = (0.05 + 0.5 * open + 0.35 * gape * open)
		if crack > 0 then
			wide, high = 1, 0.16 + 0.5 * open
		end
		local hollow = if crack > 0 then Vector3.new(1.35, high * 1.2, 0.1) else Vector3.new(wide * 1.45, 0.35 + high * 1.35, 0.1)
		table.insert(list, { kind = "socket", spot = i, off = Vector2.zero, size = hollow, turn = side * (if crack > 0 then 14 else 6), out = 0.02, show = math.min(1, open * 3), drop = 0 })
		table.insert(list, { kind = "eye", spot = i, off = Vector2.zero, size = Vector3.new(wide, high, if crack > 0 then 0.06 else 0.14), turn = side * (if crack > 0 then 14 else 9 * (1 - gape)), out = if crack > 0 then 0.09 else 0.1, show = math.min(1, open * 6), drop = 0 })
		local small = 0.15 * (1 - 0.35 * gape)
		local reach = Vector2.new((wide - small) * 0.36, math.max(0, high - small) * 0.36)
		table.insert(list, {
			kind = "pupil", spot = i,
			off = Vector2.new(math.clamp(look.gaze.X, -1, 1) * reach.X, math.clamp(look.gaze.Y, -1, 1) * reach.Y),
			size = Vector3.new(small, math.min(small, high * 0.9), 0.1), turn = 0, out = 0.16,
			show = if crack > 0 then (if open > 0.24 then math.clamp(look.pupil, 0, 1) else 0) elseif high > 0.2 then math.clamp(look.pupil, 0, 1) * math.min(1, open * 2) else 0,
			drop = 0,
		})
	end
	for k = -ROW, ROW do
		local n = k + ROW + 1
		local spot = n + 2
		local t = TEETH[n]
		-- the grin comes from the middle and spreads to its corners
		local here = math.clamp(grin * 1.5 - 0.5 * math.abs(k) / ROW, 0, 1)
		local hang = 1 - (k / ROW) ^ 2
		local drop = gape * 2.2 * hang ^ 0.6
		local up = if k % 2 == 0 then 0.08 else -0.08
		if not t.gone then
			table.insert(list, { kind = "tooth", spot = spot, off = Vector2.new(0, up + 0.12 * gape), size = Vector3.new(t.wide * 1.35, t.long * 1.45 * (0.1 + 0.9 * here), 0.1), turn = t.turn, out = 0.12 + 0.13 * gape, show = math.min(1, here * 8), drop = 0 })
		end
		-- the teeth of the jaw are behind the upper ones until it falls
		table.insert(list, { kind = "tooth", spot = spot, off = Vector2.new(EACH * 0.4, up - t.long * 0.5 - t.low * 0.5 - 0.1 - drop), size = Vector3.new(t.wide * 1.25, t.low * 1.4 * (0.4 + 0.6 * here), 0.1), turn = -t.turn * 0.7, out = 0.1 + 0.12 * gape + 0.3 * gape ^ 4, show = here * math.clamp(math.max(gape * 5, (grin - 0.7) * 5), 0, 1) * math.clamp(hang * 6 - 3.6, 0, 1), drop = drop })
		table.insert(list, { kind = "maw", spot = spot, off = Vector2.new(0, up - drop * 0.5 - 0.2), size = Vector3.new(EACH * (1.9 - (k / ROW) ^ 4) + 0.3 * gape * hang, 0.07 + ((0.33 + t.long * 0.6 + t.low * 0.6) * (0.5 + 0.5 * hang)) * math.max(here, gape) + drop, 0.08 + 0.2 * gape), turn = RISE[n] * (1 - math.max(here, gape)), out = 0.03 + 0.04 * gape, show = math.max(math.min(1, here * 8), if math.abs(k) < ROW then lips else 0), drop = drop })
	end
	-- the throat, behind the teeth
	table.insert(list, { kind = "maw", spot = ROW + 3, off = Vector2.new(0, -1.02 * gape), size = Vector3.new(2.15, 0.3 + 2.2 * gape, 1.5), turn = 0, out = -0.48, show = if gape > 0.05 then 1 else 0, drop = 2.2 * gape })
	-- asleep: what of it stands out of the wall is the wall. The lids go up as the eyes open, the lips draw back from the teeth
	local function lump(spot: number, off: Vector2, size: Vector3, turn: number, much: number)
		-- (it grows out of the wall and sinks into it again: nothing fades in)
		table.insert(list, { kind = "earth", spot = spot, off = off, size = size, turn = turn, out = -size.Z * 0.5 + size.Z * 0.38 * much, show = if much > 0.02 then 1 else 0, drop = 0 })
	end
	for i, side in { -1, 1 } do
		lump(i, Vector2.new(0, 0.3 * open + 0.2 * gape), Vector3.new(1.1, 0.8 - 0.5 * open, 0.62), side * -7, sleep)
	end
	lump(ROW + 3, Vector2.new(0, 1.2), Vector3.new(0.5, 1, 0.6), 0, sleep * (1 - gape))
	for k = -4, 4, 2 do
		lump(k + ROW + 3, Vector2.new(0, 0.1), Vector3.new(0.7, 0.32, 0.5), -k * 5, sleep * math.clamp(1 - grin * 2.5, 0, 1))
	end
	for i in SLABS do
		local side = if i % 2 == 0 then -1 else 1
		local c = CRACK[(i + 1) // 2]
		local up = 0.42 + 0.58 * crack -- (the plates come apart as it opens)
		table.insert(list, {
			kind = "slab", spot = i % 2 + 1,
			off = if c then Vector2.new(side * c[1], c[2] * up) else Vector2.zero,
			size = if c then Vector3.new(c[4], c[3], 0.26) else Vector3.new(0.9, 1.5, 0.3),
			turn = if not c then 0 elseif side > 0 then c[5] else 180 - c[5],
			out = -0.1 + 0.14 * math.min(1, crack * 3), show = if c and crack > 0.02 then 1 else 0, drop = 0, lift = if c then c[6] else 0,
		})
	end
	if hole > 0.02 then
		tear(list, hole)
	end
	return list
end

--==========================================================================
-- IN THE WORLD
--==========================================================================
export type Face = {
	model: Model,
	parts: { Part },
	mask: BasePart?, -- the head, and
	jaw: BasePart?, -- the head once more: what comes down of it
	hits: { Sense.Hit }?, -- where it lies; nil: nowhere
	rim: { Sense.Hit }?, -- where the plates round its hole lie, and then its black pieces (`tear`)
	right: Vector3,
	middle: Vector3, -- between the eyes, on the wall
	out: Vector3, -- away from the wall
	stand: number, -- how far its foremost point stands before `middle` when it is awake
	goal: CFrame?, -- where a leap ends (`reach`)
	at: CFrame, -- between its eyes, at its foremost plane, as it is drawn just now; it looks along this
	look: Look,
}

local COLOR: { [string]: Color3 } = {
	-- (Neon that is white has a halo round it: two lamps in the black. So dark it is an eye: seen in Studio, 30 Dec 2026)
	eye = Color3.fromRGB(176, 171, 156),
	pupil = Color3.fromRGB(0, 0, 0),
	socket = Color3.fromRGB(6, 5, 4),
	tooth = Color3.fromRGB(150, 143, 124),
	stain = Color3.fromRGB(104, 95, 73),
	maw = Color3.fromRGB(4, 3, 3),
	slab = Color3.fromRGB(92, 76, 60),
	earth = Color3.fromRGB(92, 76, 60),
}
local NOTHING: Look = { eyes = 0, grin = 0, gape = 0, gaze = Vector2.zero, pupil = 0 }
local AWAY = CFrame.new(0, -330, 0)

-- The head of the dead, bare: no skin on it, no bones in it. Nil while it has not come from the server yet.
local function head(name: string): BasePart?
	local shelf = ReplicatedStorage:FindFirstChild("TLK_Bodies")
	local body = shelf and shelf:FindFirstChild(HEAD)
	local from = body and body:FindFirstChild("Head")
	if not (from and from:IsA("MeshPart")) then
		return nil
	end
	local p = from:Clone()
	p:ClearAllChildren()
	p.Name = name
	p.TextureID = ""
	p.Size = p.Size * LARGE * (if name == "Jaw" then Vector3.new(NARROW, 1, 1) else Vector3.one)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Ground
	p.Color = COLOR.earth
	p.Transparency = 1
	p.CFrame = AWAY
	return p
end

local function dress(face: Face)
	if face.mask and face.jaw then
		return
	end
	local a, b = head("Mask"), head("Jaw")
	if a and b then
		a.Parent, b.Parent = face.model, face.model
		face.mask, face.jaw = a, b
	end
end

function WallFace.new(parent: Instance): Face
	local m = Instance.new("Model")
	m.Name = "WallFace"
	local parts: { Part } = {}
	local stain = Random.new(41) -- (no tooth is as white as the next, and it is the same each time)
	for i, piece in WallFace.pieces({ eyes = 1, grin = 1, gape = 1, gaze = Vector2.zero, pupil = 1, sleep = 1 }) do
		local p = Instance.new("Part")
		p.Name = piece.kind
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		-- (a ball is always round: a flat one is a block with a ball's mesh that stretches with it)
		if piece.kind ~= "slab" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		-- (black Neon is black in any light: a hole)
		p.Material = if piece.kind == "earth" or piece.kind == "slab" then Enum.Material.Ground else Enum.Material.Neon
		p.Color = if piece.kind == "tooth" then COLOR.tooth:Lerp(COLOR.stain, stain:NextNumber()) else COLOR[piece.kind]
		p.Transparency = 1
		p.CFrame = AWAY
		p.Parent = m
		parts[i] = p
	end
	m.Parent = parent
	local face: Face = {
		model = m, parts = parts, mask = nil, jaw = nil, hits = nil, rim = nil, right = Vector3.xAxis, middle = Vector3.zero, out = Vector3.zAxis,
		stand = 0, goal = nil, at = AWAY, look = NOTHING,
	}
	dress(face)
	return face
end

--[[
	Lays it into the wall that a ray from `middle` (between its eyes to be) meets toward `into`. False: no face can be there.
	`colorOf`: the colour of a stuff of the wall, for a face that is asleep in it.
]]
function WallFace.fit(face: Face, cast: Sense.Cast, middle: Vector3, into: Vector3, reach: number, colorOf: ((Enum.Material) -> Color3?)?): boolean
	-- (seen from the front its right is our left: the spots are the same to either side)
	local hits = Sense.onWall(cast, middle, into, SPOTS, reach, 2.6)
	face.hits, face.rim = hits, nil
	if not hits then
		return false
	end
	local way = Sense.level(into)
	local right = way:Cross(Vector3.yAxis)
	face.middle = (hits[1].at + hits[2].at) / 2
	-- the wall may run askew: the head looks out of it as the wall does
	local up, down = 0, 0
	for i, s in SPOTS do
		up += s.X * (hits[i].at - face.middle):Dot(-way)
		down += s.X * s.X
	end
	local slope = math.clamp(up / down, -0.6, 0.6) -- studs nearer to us for every stud to the right
	face.out = (-way - right * slope).Unit
	face.right = (-face.out):Cross(Vector3.yAxis)
	-- it stands out so far that every tooth of it is before the earth
	local stand = 0.9
	for i, p in PLACES do
		stand = math.max(stand, (hits[i].at - face.middle):Dot(face.out) + p.at.Z + 0.12)
	end
	face.stand = math.min(stand, 2.1)
	face.goal = nil
	dress(face)
	local stuff, color = hits[1].material, nil :: Color3?
	if stuff then
		local thing = hits[1].thing
		color = if thing and thing:IsA("BasePart") and not thing:IsA("Terrain") then thing.Color elseif colorOf then colorOf(stuff) else nil
	end
	local function paint(p: BasePart?)
		if p and stuff then
			pcall(function()
				p.Material = stuff :: Enum.Material -- (a stuff only the ground can be made of stays what it was)
			end)
			p.Color = color or COLOR.earth
		end
	end
	paint(face.mask)
	paint(face.jaw)
	for _, p in face.parts do
		if p.Name == "earth" or p.Name == "slab" then
			paint(p)
		end
	end
	WallFace.set(face, NOTHING)
	return true
end

-- Before the hole is shown (`hole`): where do its plates and its black pieces lie? One ray for each. (Without this they lie by guess.)
function WallFace.tear(face: Face, cast: Sense.Cast)
	if not face.hits then
		return
	end
	local rim: { Sense.Hit } = {}
	for _, all in { SLABS, BLACK } do
		for _, c in all do
			local to = onRim(c[1], c[2])
			local at = face.middle + face.right * to.X + Vector3.new(0, to.Y, 0)
			table.insert(rim, cast(at + face.out * 2.2, -face.out * 3.2) or { at = at, normal = face.out, far = 0 })
		end
	end
	face.rim = rim
end

local function put(p: BasePart, at: CFrame, size: Vector3?, show: number)
	if show <= 0.01 then
		if p.Transparency ~= 1 then
			p.Transparency = 1
			p.CFrame = AWAY
		end
		return
	end
	if size then
		p.Size = size
	end
	p.CFrame = at
	p.Transparency = 1 - show
end

-- the neck it turns on, from between its eyes
local NECK = CFrame.new(0, -0.9, 1.5)
local KCEN = NECK:Inverse()

-- Is it drawn so already? (Whoever stands before it sees the same face for seconds: then nothing is reckoned at all.)
local function same(a: Look, b: Look, middle: Vector3): boolean
	return (a.leap or 0) == 0 and (b.leap or 0) == 0
		and a.eyes == b.eyes and a.grin == b.grin and a.gape == b.gape and a.pupil == b.pupil
		and (a.sleep or 0) == (b.sleep or 0) and (a.hole or 0) == (b.hole or 0)
		and (a.turn or 0) == (b.turn or 0) and (a.nod or 0) == (b.nod or 0) and (a.tilt or 0) == (b.tilt or 0)
		and (a.gaze - b.gaze).Magnitude < 0.01 -- (its pupils creep after you: a hair's breadth is nothing)
		and (a.focus == b.focus or a.focus ~= nil and b.focus ~= nil and (a.focus - b.focus).Magnitude < 0.015 * (a.focus - middle).Magnitude)
end

function WallFace.set(face: Face, look: Look)
	local hits = face.hits
	if not hits then
		face.look = look
		return
	end
	if same(face.look, look, face.middle) then
		return
	end
	face.look = look
	local relief = math.clamp(look.sleep or 0, 0, 1)
	local mask, jaw = face.mask, face.jaw
	local whole = mask ~= nil and jaw ~= nil and relief > 0.02
	local gape = math.clamp(look.gape, 0, 1)
	local leap = math.clamp(look.leap or 0, 0, 1)
	-- the head: how far out of the earth, whither it is turned; and what comes down of it
	local out = (face.stand + 0.4 * gape) * relief - (0.35 + face.stand * 0.2) * (1 - relief)
	local eyes = face.middle + Vector3.new(0, 0.45 * gape * relief, 0) -- (it throws its head up as its jaw comes down)
	local home = CFrame.lookAt(eyes + face.out * out, eyes + face.out * (out + 1))
	local nod = math.rad((look.nod or 0) + 7 + 8 * gape)
	local how = CFrame.Angles(0, math.rad(look.turn or 0), 0) * CFrame.Angles(-nod, 0, 0) * CFrame.Angles(0, 0, math.rad(look.tilt or 0))
	local up = home * NECK * how * KCEN
	if face.goal and leap > 0 then
		-- (it comes out first, and turns to you as it comes: a head that turns before is half in the earth still)
		local to = face.goal * how
		up = up:Lerp(to, leap).Rotation + up.Position:Lerp(to.Position, 1 - (1 - leap) ^ 2)
	end
	face.at = up
	local gums = (GUMS[ROW + 1][2] - EYE.Y) * LARGE.Y - 0.5
	-- (it is a whole head: as it goes down its brow comes by behind the eyes above, and must lean back not to cover them)
	local lean = 24 * math.min(1, gape * 9) * (1 - gape) + 10 * gape
	local low = up * CFrame.new(0, gums - (2.05 + 0.35 * leap) * gape, 0.4 * gape) * CFrame.Angles(math.rad(lean), 0, 0) * CFrame.new(0, -gums, 0)
	if mask and jaw then
		-- (its foremost plane, between the eyes, against the middle of its box)
		local box = CFrame.new(0, -EYE.Y * LARGE.Y, -FRONT * LARGE.Z)
		put(mask, up * box, nil, if whole then 1 else 0)
		put(jaw, low * CFrame.new(0, 0, 0.02) * box, nil, if whole and gape > 0.01 then 1 else 0)
	end
	local lids, slabs, black = 0, 0, 0
	local ball = eyes -- the middle of the eye that was laid last: its pupil comes next
	-- (before the eye, on the way to whoever it looks at: else, from close by, the two of them squint outward)
	local function pupil(out_: Vector3, before_: number): Vector3
		local to = if look.focus then (look.focus - ball).Unit else out_
		return ball + to * (before_ / math.max(0.4, to:Dot(out_)))
	end
	for i, piece in WallFace.pieces(look) do
		local p = face.parts[i]
		if not p then
			break
		end
		local show = piece.show
		if piece.kind == "earth" then
			lids += 1
			if whole and lids > 2 then
				show = 0 -- (its nose and its lips are the head's own)
			end
		end
		if piece.kind == "slab" then
			slabs += 1
		end
		if show <= 0.01 then
			put(p, AWAY, nil, 0)
		elseif piece.kind == "slab" then
			-- its inner edge stands off the wall, its outer one is in it
			local rim = if (look.hole or 0) > 0.02 then face.rim else nil
			local hit = if rim then rim[slabs] else hits[piece.spot]
			local way = (hit.normal + face.out * 0.6).Unit
			local at = hit.at + (if rim then Vector3.zero else face.right * piece.off.X + Vector3.new(0, piece.off.Y, 0) + way * piece.out)
			local flat = CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, math.rad(-piece.turn))
			put(p, flat * CFrame.Angles(0, math.rad(piece.lift or 0), 0), piece.size, show)
		elseif face.rim and piece.kind == "maw" and (look.hole or 0) > 0.02 then
			black += 1
			local hit = face.rim[#SLABS + black]
			local way = (hit.normal + face.out * 0.6).Unit
			local at = hit.at + way * 0.04
			put(p, CFrame.lookAt(at, at + way), piece.size, show)
		elseif whole then
			local spot = PLACES[piece.spot]
			local here = up * CFrame.new(spot.at)
			local high = piece.size.Y
			if piece.kind == "maw" then
				-- from the gums above to those of the jaw; the corners of the mouth stay shut
				local open = piece.drop / 2.2
				local there = here.Position:Lerp((low * CFrame.new(spot.at)).Position, math.min(1, open / math.max(gape, 0.01) * 1.25))
				local long = (there - here.Position).Magnitude
				here = CFrame.new((here.Position + there) / 2) * up.Rotation
				high += long - piece.drop - 0.8 * gape -- (it ends at the gums of the jaw: below them is a chin)
			elseif piece.drop > 0 then
				here = low * CFrame.new(spot.at * Vector3.new(1 - (1 - NARROW) * 0.6 * gape, 1, 1))
				-- (and carry no teeth of the jaw)
				show *= math.clamp(piece.drop / gape / 2.2 * 4 - 1.6, 0, 1)
			end
			local wide = piece.size.X
			if piece.kind == "socket" then
				-- (the head has hollows of its own; and as it goes back into the earth there is only a line of black round its eyes)
				local thin = math.min(1, relief * 1.3)
				wide, high = math.min(wide, 1.15) * (0.78 + 0.22 * thin), math.min(high, 0.8) * (0.62 + 0.38 * thin)
			end
			local face_ = here.Rotation * spot.out
			local at = here * Vector3.new(-piece.off.X, if piece.kind == "maw" then -0.2 + 0.55 * gape elseif piece.drop > 0 then piece.off.Y + piece.drop + 0.7 * gape + 0.3 * gape ^ 4 else piece.off.Y, 0) + face_ * piece.out
			if piece.spot <= 2 and piece.kind ~= "earth" then
				-- the eyes never go into the earth: when the head sinks, they are the last of it
				local hit = hits[piece.spot]
				at += face.out * math.max(0, (hit.at - at):Dot(face.out) + piece.out) * (1 - leap)
				if piece.kind == "eye" then
					ball = at
				elseif piece.kind == "pupil" then
					at = pupil(face_, 0.06) + here.Rotation * Vector3.new(-piece.off.X, piece.off.Y, 0)
				end
			end
			put(p, CFrame.lookAt(at, at + face_, here.UpVector) * CFrame.Angles(0, 0, math.rad(-piece.turn)), Vector3.new(wide, high, piece.size.Z), show)
		else
			local hit = hits[piece.spot]
			-- it looks out of the wall as the wall looks, but never far to a side: half the wall's own turn
			local way = (hit.normal + face.out * 1.2).Unit
			local at = hit.at + face.right * piece.off.X + Vector3.new(0, piece.off.Y, 0) + way * piece.out
			if piece.kind == "eye" then
				ball = at
			elseif piece.kind == "pupil" then
				at = pupil(way, 0.05) + face.right * piece.off.X + Vector3.new(0, piece.off.Y, 0)
			end
			-- (no hollow round it: only a line of black)
			local size = if piece.kind == "socket" then piece.size * Vector3.new(0.8, 0.62, 1) else piece.size
			put(p, CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0, math.rad(-piece.turn)), size, show)
		end
	end
end

-- Which way the pupils must look to look at `at`.
function WallFace.gazeAt(face: Face, at: Vector3): Vector2
	local to = at - face.middle
	local far = math.max(1, to:Dot(face.out))
	return Vector2.new(math.clamp(to:Dot(face.right) / far * 1.6, -1, 1), math.clamp(to.Y / far * 1.6, -1, 1))
end

--[[
	Where a leap ends: `near` studs before these eyes, turned to them, `aside` degrees from the middle of what they see toward the
	wall it comes out of. (Set once, when it leaps: it does not follow whoever turns away.)
]]
function WallFace.reach(face: Face, eye: CFrame, near: number, aside: number)
	local look = Sense.level(eye.LookVector)
	local right = look:Cross(Vector3.yAxis)
	local to = Sense.level(face.middle - eye.Position)
	local side = if to:Dot(right) >= 0 then 1 else -1
	local far = math.deg(math.acos(math.clamp(to:Dot(look), -1, 1)))
	local a = math.rad(math.min(aside, far) * side)
	local way = look * math.cos(a) + right * math.sin(a)
	-- (its eyes a little over yours: what is before you then is its mouth)
	local at = eye.Position + way * near + Vector3.new(0, 0.6, 0)
	face.goal = CFrame.lookAt(at, eye.Position + Vector3.new(0, 0.25, 0))
end

function WallFace.hide(face: Face)
	face.hits = nil
	face.goal = nil
	face.look = NOTHING
	for _, p in face.parts do
		put(p, AWAY, nil, 0)
	end
	if face.mask and face.jaw then
		put(face.mask, AWAY, nil, 0)
		put(face.jaw, AWAY, nil, 0)
	end
end

return WallFace
