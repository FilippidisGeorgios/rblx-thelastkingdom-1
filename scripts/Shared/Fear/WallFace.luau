--!strict
--[[
	Fear.WallFace (2026-12-30)
	A face in a wall. The developer liked those of the first Catacombs best ("it was more frightening then: put those faces on the
	walls again"): two white eyes and a crooked row of teeth, at the end of a long passage. They were painted things that hung there
	for good. This one is IN the earth, and it is alive: every piece of it lies where a ray of its own met the wall, so it is bent as
	the wall is bent; its eyes open, and follow you; its grin spreads; its jaw can fall open far too wide.

	ASLEEP it is only the earth of the wall itself: two lids, the ridge of a nose, a shut mouth, in the wall's own colour and stuff.
	Whoever goes by with a lantern sees that something is wrong with this wall, and no more. Then the lids go up.

	What it looks like is one pure table (`pieces`), told by six numbers:
	    eyes   0 shut .. 1 wide open
	    grin   0 no mouth .. 1 the whole crooked row of teeth
	    gape   0 the teeth are together .. 1 the jaw hangs down to the breast
	    gaze   which way the pupils look: right and up of the middle, -1 .. 1
	    pupil  0 blank white eyes .. 1 they have seen you
	    sleep  0 a bare wall .. 1 a sleeping face stands out of it in relief (nil: 0)

	Location: ReplicatedStorage.Shared.Fear.WallFace (client; the pieces are plain parts, made once and used again).
]]

local Sense = require(script.Parent.Sense)

local WallFace = {}

export type Look = { eyes: number, grin: number, gape: number, gaze: Vector2, pupil: number, sleep: number? }
export type Piece = {
	kind: string, -- "eye", "pupil", "socket", "tooth", "maw", "earth" (the wall's own stuff)
	spot: number, -- which place of the wall it lies on (`SPOTS`)
	off: Vector2, -- right and up of that place, studs
	size: Vector3, -- wide, high, thick
	turn: number, -- degrees, to the left
	out: number, -- how far it stands before the wall
	show: number, -- 0 not there .. 1
}

local ROW = 6 -- teeth to either side of the middle one
local EACH = 0.34 -- studs from one to the next
local EYE = 1.0 -- studs from the middle to an eye

-- how the grin hangs: deepest in the middle, its corners high up beside the cheeks
local function curve(k: number): number
	return -1.2 - 0.95 * (1 - (k / ROW) ^ 2)
end

-- the places of the wall: the two eyes, then a column for every tooth
local SPOTS: { Vector2 } = { Vector2.new(-EYE, 0), Vector2.new(EYE, 0) }
for k = -ROW, ROW do
	table.insert(SPOTS, Vector2.new(k * EACH, curve(k)))
end
WallFace.SPOTS = SPOTS

-- (every tooth its own: no two are alike, and the face is the same each time)
local TEETH: { { long: number, low: number, turn: number, wide: number, gone: boolean } } = {}
do
	local r = Random.new(1227)
	for k = -ROW, ROW do
		TEETH[k + ROW + 1] = {
			long = r:NextNumber(0.35, 0.7),
			low = r:NextNumber(0.26, 0.5),
			turn = r:NextNumber(-9, 9) - k * 3,
			wide = r:NextNumber(0.15, 0.22),
			gone = r:NextNumber() < 0.12 and k ~= 0,
		}
	end
end

function WallFace.pieces(look: Look): { Piece }
	local list: { Piece } = {}
	local open, grin, gape = math.clamp(look.eyes, 0, 1), math.clamp(look.grin, 0, 1), math.clamp(look.gape, 0, 1)
	for i, side in { -1, 1 } do
		-- shut it is a slit, wide it is nearly round; screaming the eyes are larger than they should be
		local wide = 0.95 + 0.25 * gape
		local high = (0.05 + 0.55 * open + 0.4 * gape * open)
		table.insert(list, { kind = "socket", spot = i, off = Vector2.zero, size = Vector3.new(wide * 1.5, 0.35 + high * 1.35, 0.1), turn = side * 6, out = 0.02, show = math.min(1, open * 3) })
		table.insert(list, { kind = "eye", spot = i, off = Vector2.zero, size = Vector3.new(wide, high, 0.14), turn = side * -7 * (1 - gape), out = 0.1, show = math.min(1, open * 6) })
		local small = 0.2 * (1 - 0.35 * gape)
		local reach = Vector2.new((wide - small) * 0.36, math.max(0, high - small) * 0.36)
		table.insert(list, {
			kind = "pupil", spot = i,
			off = Vector2.new(math.clamp(look.gaze.X, -1, 1) * reach.X, math.clamp(look.gaze.Y, -1, 1) * reach.Y),
			size = Vector3.new(small, math.min(small, high * 0.9), 0.1), turn = 0, out = 0.16,
			show = if high > 0.2 then math.clamp(look.pupil, 0, 1) * math.min(1, open * 2) else 0,
		})
	end
	for k = -ROW, ROW do
		local n = k + ROW + 1
		local spot = n + 2
		local t = TEETH[n]
		-- the grin comes from the middle and spreads to its corners
		local here = math.clamp(grin * 1.5 - 0.5 * math.abs(k) / ROW, 0, 1)
		local hang = 1 - (k / ROW) ^ 2
		local drop = gape * 2.6 * hang ^ 0.6
		local up = if k % 2 == 0 then 0.08 else -0.08
		if not t.gone then
			table.insert(list, { kind = "tooth", spot = spot, off = Vector2.new(0, up + 0.12 * gape), size = Vector3.new(t.wide, t.long * (0.3 + 0.7 * here), 0.1), turn = t.turn, out = 0.12, show = here })
		end
		-- the teeth of the jaw are behind the upper ones until it falls
		table.insert(list, { kind = "tooth", spot = spot, off = Vector2.new(0, up - t.long * 0.5 - t.low * 0.4 - drop), size = Vector3.new(t.wide * 0.95, t.low * (0.4 + 0.6 * here), 0.1), turn = -t.turn * 0.7, out = 0.1, show = here * math.clamp(gape * 5, 0, 1) })
		table.insert(list, { kind = "maw", spot = spot, off = Vector2.new(0, up - drop * 0.5 - 0.08), size = Vector3.new(EACH * 1.7, 0.3 + t.long * 0.6 + drop, 0.08), turn = 0, out = 0.03, show = here })
	end
	-- asleep: what of it stands out of the wall is the wall. The lids go up as the eyes open, the lips draw back from the teeth
	local sleep = math.clamp(look.sleep or 0, 0, 1)
	local function lump(spot: number, off: Vector2, size: Vector3, turn: number, much: number)
		-- (it grows out of the wall and sinks into it again: nothing fades in)
		table.insert(list, { kind = "earth", spot = spot, off = off, size = size, turn = turn, out = -size.Z * 0.5 + size.Z * 0.38 * much, show = if much > 0.02 then 1 else 0 })
	end
	for i, side in { -1, 1 } do
		lump(i, Vector2.new(0, 0.34 * open + 0.2 * gape), Vector3.new(1.3, 0.95 - 0.6 * open, 0.62), side * -7, sleep)
	end
	lump(ROW + 3, Vector2.new(0, 1.55), Vector3.new(0.5, 1.15, 0.6), 0, sleep * (1 - gape))
	for k = -4, 4, 2 do
		lump(k + ROW + 3, Vector2.new(0, 0.1), Vector3.new(0.84, 0.36, 0.5), -k * 5, sleep * math.clamp(1 - grin * 2.5, 0, 1))
	end
	return list
end

--==========================================================================
-- IN THE WORLD
--==========================================================================
export type Face = {
	model: Model,
	parts: { Part },
	hits: { Sense.Hit }?, -- where it lies; nil: nowhere
	right: Vector3,
	middle: Vector3, -- between the eyes
	out: Vector3, -- away from the wall
	look: Look,
}

local COLOR: { [string]: Color3 } = {
	eye = Color3.fromRGB(255, 255, 255),
	pupil = Color3.fromRGB(0, 0, 0),
	socket = Color3.fromRGB(6, 5, 4),
	tooth = Color3.fromRGB(206, 200, 180),
	maw = Color3.fromRGB(4, 3, 3),
	earth = Color3.fromRGB(92, 76, 60),
}
local NOTHING: Look = { eyes = 0, grin = 0, gape = 0, gaze = Vector2.zero, pupil = 0 }
local AWAY = CFrame.new(0, -330, 0)

function WallFace.new(parent: Instance): Face
	local m = Instance.new("Model")
	m.Name = "WallFace"
	local parts: { Part } = {}
	for i, piece in WallFace.pieces({ eyes = 1, grin = 1, gape = 1, gaze = Vector2.zero, pupil = 1, sleep = 1 }) do
		local p = Instance.new("Part")
		p.Name = piece.kind
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Shape = if piece.kind == "tooth" then Enum.PartType.Block else Enum.PartType.Ball
		-- (a ball is always round: a flat one is a ball in a mesh that stretches it)
		if piece.kind ~= "tooth" then
			p.Shape = Enum.PartType.Block
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		p.Material = if piece.kind == "eye" or piece.kind == "tooth" then Enum.Material.Neon elseif piece.kind == "earth" then Enum.Material.Ground else Enum.Material.SmoothPlastic
		p.Color = COLOR[piece.kind]
		p.Transparency = 1
		p.CFrame = AWAY
		p.Parent = m
		parts[i] = p
	end
	m.Parent = parent
	return { model = m, parts = parts, hits = nil, right = Vector3.xAxis, middle = Vector3.zero, out = Vector3.zAxis, look = NOTHING }
end

--[[
	Lays it into the wall that a ray from `middle` (between its eyes to be) meets toward `into`. False: no face can be there.
	`colorOf`: the colour of a stuff of the wall, for a face that is asleep in it.
]]
function WallFace.fit(face: Face, cast: Sense.Cast, middle: Vector3, into: Vector3, reach: number, colorOf: ((Enum.Material) -> Color3?)?): boolean
	-- (seen from the front its right is our left: the spots are the same to either side)
	local hits = Sense.onWall(cast, middle, into, SPOTS, reach, 2.6)
	face.hits = hits
	if not hits then
		return false
	end
	local way = Sense.level(into)
	face.out = -way
	face.right = way:Cross(Vector3.yAxis)
	face.middle = (hits[1].at + hits[2].at) / 2
	local stuff = hits[1].material
	if stuff then
		local color = if colorOf then colorOf(stuff) else nil
		for _, p in face.parts do
			if p.Name == "earth" then
				pcall(function()
					p.Material = stuff -- (a stuff only the ground can be made of stays what it was)
				end)
				p.Color = color or COLOR.earth
			end
		end
	end
	WallFace.set(face, NOTHING)
	return true
end

function WallFace.set(face: Face, look: Look)
	face.look = look
	local hits = face.hits
	if not hits then
		return
	end
	for i, piece in WallFace.pieces(look) do
		local p = face.parts[i]
		if not p then
			break
		end
		if piece.show <= 0.01 then
			if p.Transparency ~= 1 then
				p.Transparency = 1
				p.CFrame = AWAY
			end
			continue
		end
		local hit = hits[piece.spot]
		-- it looks out of the wall as the wall looks, but never far to a side: half the wall's own turn
		local out = (hit.normal + face.out * 1.2).Unit
		local at = hit.at + face.right * piece.off.X + Vector3.new(0, piece.off.Y, 0) + out * piece.out
		p.Size = piece.size
		p.CFrame = CFrame.lookAt(at, at + out) * CFrame.Angles(0, 0, math.rad(-piece.turn))
		p.Transparency = 1 - piece.show
	end
end

-- Which way the pupils must look to look at `at`.
function WallFace.gazeAt(face: Face, at: Vector3): Vector2
	local to = at - face.middle
	local far = math.max(1, to:Dot(face.out))
	return Vector2.new(math.clamp(to:Dot(face.right) / far * 1.6, -1, 1), math.clamp(to.Y / far * 1.6, -1, 1))
end

function WallFace.hide(face: Face)
	face.hits = nil
	face.look = NOTHING
	for _, p in face.parts do
		p.Transparency = 1
		p.CFrame = AWAY
	end
end

return WallFace
