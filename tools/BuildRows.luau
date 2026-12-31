--[[
	BuildRows.luau (2026-12-31)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(game.ServerStorage.TLK_Tools.BuildRows.Source)()("all")
	       or one piece: "shelf" | "ground" | "fronts" | "yards" | "houses" | "things" | "works" | "marks" | "body"
	       (each may be run again at any time: it takes away what it made before)

	Builds the WEEPING ROWS (area 7, docs/plans/designs/weeping-rows.md) in the stead of the cheerful street:

	  shelf     everything of the old area goes, whole, to ServerStorage.Assets.Retired.Area7 (its torches on the castle's walls too: no lamp
	            burns in here)
	  ground    earth in the lanes with a gutter down the middle, flags on the square and before the doors
	  fronts    THE STREET MAKER: along every edge of every lane that is not a mouth or one of the eight houses it sets house fronts, each
	            as deep as there is room behind it, their upper storeys leaning over the lane; no two alike
	  yards     the walls and fences of the yards and alleys
	  houses    the eight one can go into: two doors, a window with a candle on its sill, a table, a bed, a cold hearth
	  things    what stands about: every entry of configs/Rows.Solids
	  works     the bells, the mast, the ropes, the winch, the small door of the old woman
	  marks     the chalk, the letters, the toy and the loaf; the dark
	  body      ServerStorage.Assets.Undead.the_mourner and the_mother (tools/BuildMourner.luau does that; here it is only asked for)

	Where everything is stands in configs/Rows, and nothing here says it again: what is moved there is moved for the builder, for the women
	and for the check together. The small pieces are those of tools/BuildWards.luau (its `lib`).

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

-- (a copy is asked: what Studio has required once it keeps, and after a sync that would be the old one)
local function fresh(module: Instance): any
	local copy = module:Clone()
	copy.Parent = module.Parent
	local value = require(copy)
	copy:Destroy()
	return value
end
local H = fresh(ReplicatedStorage:WaitForChild("Config"):WaitForChild("Rows"))
local Terrain = workspace.Terrain

local V = Vector3.new
local rad = math.rad
local G, F = H.Ground, H.Floor

-- The pieces of the village builder. (Outside Studio the check hands them in.)
local Wards: any = ...
if type(Wards) ~= "table" then
	Wards = (loadstring((ServerStorage :: any).TLK_Tools.BuildWards.Source) :: any)("kit")
end
local K = Wards.lib
local part, wedge, beam, model = K.part, K.wedge, K.beam, K.model
local function pole(parent: Instance, name: string, a: Vector3, b: Vector3, r: number, key: string, tint: Color3?): BasePart
	local p = K.pole(parent, name, a, b, r, key)
	if tint then
		p.Color = tint
	end
	return p
end
-- an egg: a part with a round mesh in it (a part of the shape Ball knows only one measure)
local function egg(parent: Instance, name: string, size: Vector3, at: CFrame, key: string, tint: Color3?): BasePart
	local p = part(parent, name, size, at, key, tint)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local battleground = (workspace :: any).Gameplay.Battleground
local decorations = battleground.Decorations
local assets = (ServerStorage :: any).Assets

local said: { string } = {}
local function say(text: string)
	table.insert(said, text)
	print("[Rows] " .. text)
end

local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		local made = Instance.new("Folder")
		made.Name = name
		made.Parent = parent
		return made
	end
	return f :: Folder
end

local area7 = folder(decorations, "Area7")
local root = folder(area7, "Rows")

-- An empty folder for one piece of the work.
local function section(name: string): Folder
	local old = root:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	return folder(root, name)
end

-- The same street every time: each piece has a throw of the dice of its own.
local rng = Random.new(7)
local function rand(a: number, b: number): number
	return rng:NextNumber(a, b)
end
local function jit(a: number): number
	return rng:NextNumber(-a, a)
end
local function chance(p: number): boolean
	return rng:NextNumber() < p
end
local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

--==========================================================================
-- COLOURS: a street that was once washed in seven colours, and forty years of soot and rain on them
--==========================================================================
local WASH = {
	Color3.fromRGB(150, 142, 126),
	Color3.fromRGB(146, 126, 96),
	Color3.fromRGB(142, 120, 110),
	Color3.fromRGB(154, 151, 142),
	Color3.fromRGB(124, 123, 117),
	Color3.fromRGB(118, 124, 128),
	Color3.fromRGB(134, 118, 92),
}
local GREY = Color3.fromRGB(116, 102, 88) -- boards that nobody has oiled
local CLOTH = { Color3.fromRGB(172, 166, 152), Color3.fromRGB(158, 152, 138), Color3.fromRGB(146, 142, 134) }

-- a thing that nobody can walk through and nobody sees
local function wall(parent: Instance, name: string, size: Vector3, cf: CFrame): BasePart
	local p = part(parent, name, size, cf, "dark")
	p.Transparency = 1
	p.CastShadow = false
	return p
end
-- a thing for the eye alone
local function light(p: BasePart): BasePart
	p.CastShadow = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end
local function unseen(parent: Instance, name: string, cf: CFrame | Vector3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = V(0.6, 0.6, 0.6)
	p.CFrame = if typeof(cf) == "Vector3" then CFrame.new(cf) else cf
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Parent = parent
	return p
end

--==========================================================================
-- THE FRAME OF A FRONT: its origin at its left end on the ground, +X along it, +Y up, -Z OUT into the lane.
-- `side` is the edge of the room it stands on.
--==========================================================================
type Edge = { side: string, at: number, from: number, to: number, room: any }
local TURN = { N = 0, S = 180, E = 90, W = -90 }

local function frameOf(side: string, at: number, from: number, to: number): (CFrame, number)
	local long = to - from
	if side == "N" then
		return CFrame.new(from, G, at), long
	elseif side == "S" then
		return CFrame.new(to, G, at) * CFrame.Angles(0, rad(180), 0), long
	elseif side == "E" then
		return CFrame.new(at, G, to) * CFrame.Angles(0, rad(90), 0), long
	end
	return CFrame.new(at, G, from) * CFrame.Angles(0, rad(-90), 0), long
end

--==========================================================================
-- WHAT IS TAKEN: rooms, towers, and every house that stands already
--==========================================================================
type Rect = { X0: number, X1: number, Z0: number, Z1: number }
local taken: { Rect } = {}
local function keepOut(r: Rect, by: number)
	table.insert(taken, { X0 = r.X0 - by, X1 = r.X1 + by, Z0 = r.Z0 - by, Z1 = r.Z1 + by })
end
local function hits(r: Rect): boolean
	if r.X0 < -177 or r.X1 > 177 or r.Z0 < -1720.4 or r.Z1 > -1490.6 then
		return true
	end
	for _, t in taken do
		if r.X0 < t.X1 - 0.02 and r.X1 > t.X0 + 0.02 and r.Z0 < t.Z1 - 0.02 and r.Z1 > t.Z0 + 0.02 then
			return true
		end
	end
	return false
end
-- the ground a front of `long` studs and `deep` studs takes
local function footprint(side: string, at: number, from: number, to: number, deep: number): Rect
	if side == "N" then
		return { X0 = from, X1 = to, Z0 = at + 0.05, Z1 = at + deep }
	elseif side == "S" then
		return { X0 = from, X1 = to, Z0 = at - deep, Z1 = at - 0.05 }
	elseif side == "E" then
		return { X0 = at + 0.05, X1 = at + deep, Z0 = from, Z1 = to }
	end
	return { X0 = at - deep, X1 = at - 0.05, Z0 = from, Z1 = to }
end
local function room(side: string, at: number, from: number, to: number, most: number): number
	local deep = most
	while deep > 1.2 and hits(footprint(side, at, from, to, deep)) do
		deep -= 0.5
	end
	return deep
end

local function reckonTaken()
	table.clear(taken)
	for _, r in H.Rooms do
		keepOut(r, if r.kind == "house" then 1.05 else 0)
	end
	for _, t in H.Towers do
		keepOut(t, 0.4)
	end
	local small = H.Woman.Door
	keepOut({ X0 = small.x - 7.4, X1 = small.x + 0.4, Z0 = small.z - 2.6, Z1 = small.z + 2.6 }, 0)
end

--==========================================================================
-- THE EDGES OF THE ROOMS, with their mouths and the eight houses cut out of them
--==========================================================================
local function edges(kinds: { [string]: boolean }): { Edge }
	local list: { Edge } = {}
	for _, r in H.Rooms do
		if not kinds[r.kind] then
			continue
		end
		for _, side in { "N", "S", "E", "W" } do
			local alongX = side == "N" or side == "S"
			local at = if side == "N" then r.Z1 elseif side == "S" then r.Z0 elseif side == "E" then r.X1 else r.X0
			local a0, a1 = if alongX then r.X0 else r.Z0, if alongX then r.X1 else r.Z1
			-- the castle's own wall needs no houses before it
			if (r.id == "court" and side == "N") or (r.id == "gate_court" and side == "S") then
				continue
			end
			if r.id == "gate_court" and not alongX then
				a0 = math.max(a0, -1720.4)
			end
			local cuts: { { number } } = {}
			local function cut(c0: number, c1: number)
				if c1 > a0 and c0 < a1 then -- (a house may stand on this line, but far along it)
					table.insert(cuts, { c0, c1 })
				end
			end
			for _, g in H.Gaps do
				if (g.from == r.id or g.to == r.id) and (g.along == "x") == alongX and math.abs((if alongX then g.z else g.x) - at) < 0.6 then
					local c = if alongX then g.x else g.z
					cut(c - g.wide / 2, c + g.wide / 2)
				end
			end
			for _, o in H.Rooms do
				if o.id ~= r.id then
					-- a house whose wall is this edge, or another lane that lies right behind it
					local near = if alongX
						then (if side == "N" then o.Z0 - at else at - o.Z1)
						else (if side == "E" then o.X0 - at else at - o.X1)
					local o0, o1 = if alongX then o.X0 else o.Z0, if alongX then o.X1 else o.Z1
					if o.kind == "house" and near > 0.9 and near < 1.1 then
						cut(o0 - 1.02, o1 + 1.02)
					end
				end
			end
			local small = H.Woman.Door
			if r.id == "square" and side == "W" then
				cut(small.z - 2.6, small.z + 2.6) -- (the old woman's door has a wall of its own: `works`)
			end
			table.sort(cuts, function(p, q)
				return p[1] < q[1]
			end)
			local from = a0
			for _, c in cuts do
				if c[1] - from > 0.8 then
					table.insert(list, { side = side, at = at, from = from, to = math.min(c[1], a1), room = r })
				end
				from = math.max(from, c[2])
			end
			if a1 - from > 0.8 then
				table.insert(list, { side = side, at = at, from = from, to = a1, room = r })
			end
		end
	end
	return list
end

--==========================================================================
-- SHELF: the old street goes, whole
--==========================================================================
local function shelf()
	local retired = folder(folder(assets, "Retired"), "Area7")
	local moved = 0
	for _, child in area7:GetChildren() do
		if child ~= root then
			child.Parent = retired
			moved += 1
		end
	end
	say(("shelf: %d things of the old street to Assets.Retired.Area7"):format(moved))
end

-- A piece of the old street, to be used again: `path` inside the retired area.
local function old(path: string): Instance?
	local at: Instance? = folder(folder(assets, "Retired"), "Area7")
	for name in path:gmatch("[^%.]+") do
		at = at and at:FindFirstChild(name)
	end
	return at
end

--==========================================================================
-- GROUND: only the skin of it changes; it stays as flat as it is
--==========================================================================
local function ground()
	local x0, x1, z0, z1 = -180, 180, -1724, -1488
	local region = Region3.new(V(x0, -4, z0), V(x1, 4, z1))
	local materials, occupancy = Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	local M = Enum.Material
	local inside: { [string]: Enum.Material } = {
		lane = M.Mud,
		alley = M.Mud,
		shed = M.Ground,
		court = M.Cobblestone,
		square = M.Cobblestone,
		yard = M.Ground,
	}
	local n = 0
	for ix = 1, size.X do
		for iz = 1, size.Z do
			local x, z = x0 + (ix - 0.5) * 4, z0 + (iz - 0.5) * 4
			local what = M.Ground
			for _, r in H.Rooms do
				if x > r.X0 - 1 and x < r.X1 + 1 and z > r.Z0 - 1 and z < r.Z1 + 1 and inside[r.kind] then
					what = inside[r.kind]
					if r.kind == "lane" and math.noise(x / 17, z / 17, 3.1) > 0.12 then
						what = M.Ground
					elseif r.kind == "yard" and math.noise(x / 21, z / 21, 8.7) > 0.2 then
						what = M.Mud
					end
				end
			end
			for iy = 1, size.Y do
				if occupancy[ix][iy][iz] > 0 and materials[ix][iy][iz] ~= M.Water then
					materials[ix][iy][iz] = what
					n += 1
				end
			end
		end
	end
	Terrain:WriteVoxels(region, 4, materials, occupancy)
	-- flags: a worn line of flat stones down each lane, and before each of the eight doors
	local f = section("Flags")
	rng = Random.new(71)
	local laid = 0
	local function flag(x: number, z: number, w: number, d: number)
		local p = part(f, "Flag", V(w, 0.5, d), CFrame.new(x, G - 0.16 + jit(0.03), z) * CFrame.Angles(jit(0.012), rad(jit(9)), jit(0.012)), "stone", Color3.fromRGB(86, 83, 78))
		p.CastShadow = false
		laid += 1
	end
	for _, r in H.Rooms do
		if r.kind == "lane" then
			local long = r.X1 - r.X0 > r.Z1 - r.Z0
			local a, b = if long then r.X0 else r.Z0, if long then r.X1 else r.Z1
			local mid = if long then (r.Z0 + r.Z1) / 2 else (r.X0 + r.X1) / 2
			local s = a + 2
			while s < b - 1 do
				local w = rand(2.2, 3.8)
				if chance(0.8) then
					local off = jit(0.7)
					if long then
						flag(s + w / 2, mid + off, w - 0.25, rand(2, 2.9))
					else
						flag(mid + off, s + w / 2, rand(2, 2.9), w - 0.25)
					end
				end
				s += w
			end
		end
	end
	for _, d in H.Doors do
		if d.id:find("_front") then
			local out = H.out((H.window(d.house) :: any).out)
			flag(d.x + out.X * 1.7, d.z + out.Z * 1.7, if out.X ~= 0 then 2.2 else 4.6, if out.X ~= 0 then 4.6 else 2.2)
		end
	end
	say(("ground: %d voxels, %d flags"):format(n, laid))
end

--==========================================================================
-- A HOUSE, as the lane sees it. `W`: its frame; `L` long, `D` deep. The eight real ones have the same upper storey and roof (`over`).
--==========================================================================
local LOW = 8.8 -- the ground storey, up to the boards of the one over it
type Look = { tint: Color3, up: number, jetty: number, roof: string, pitch: number, gable: boolean, chimney: boolean }

local function lookOf(L: number, narrow: boolean?): Look
	return {
		tint = pick(WASH),
		up = rand(6.3, 7.7),
		jetty = if narrow then rand(0.35, 0.6) else rand(0.9, 1.5),
		roof = if chance(0.36) then "thatch" else "shingles",
		pitch = rand(46, 54),
		gable = L < 15.4 and chance(0.42),
		chimney = chance(0.34),
	}
end

-- Where the post number `i` stands on a wall of so many bays. The first and the last stand a hair out of its ends: no two faces that can
-- be seen may lie in one plane, or they flicker (tools/luau/planes.js finds them).
local function postAt(i: number, bays: number, L: number): number
	return if L < 0.8 then L / 2 else math.clamp(L * i / bays, 0.33, L - 0.33)
end

-- timber on the face of a wall: `z` is that face, the timber stands a little out of it
local function timber(m: Instance, W: CFrame, x0: number, y0: number, x1: number, y1: number, z: number, wide: number?)
	-- (a post, a rail and a brace that cross do not lie in one plane: two faces in one plane flicker)
	local out = if math.abs(y1 - y0) < 0.2 then 0.1 elseif math.abs(x1 - x0) < 0.2 then 0.06 else 0.03
	local a, b = W * CFrame.new(x0, y0, z - out), W * CFrame.new(x1, y1, z - out)
	local p = beam(m, "Timber", a.Position, b.Position, wide or 0.72, 0.42, "oakDark", W.ZVector)
	p.CastShadow = false
	return p
end

-- A dark window with its frame, and two shutters: "open", "closed" or one of them gone.
local function deadWindow(m: Instance, W: CFrame, x: number, y0: number, y1: number, wide: number, z: number, how: string)
	local mid = (y0 + y1) / 2
	light(part(m, "Dark", V(wide, y1 - y0, 0.12), W * CFrame.new(x, mid, z - 0.02), "dark"))
	timber(m, W, x - wide / 2 - 0.2, y0 - 0.15, x + wide / 2 + 0.2, y0 - 0.15, z - 0.05, 0.4)
	local leaf = wide / 2
	for _, s in { -1, 1 } do
		if how == "one" and s == 1 then
			continue
		end
		if how == "closed" then
			light(part(m, "Shutter", V(leaf - 0.05, y1 - y0, 0.2), W * CFrame.new(x + s * leaf / 2, mid, z - 0.24), "planks", GREY))
		else
			-- swung back against the wall, not quite
			local hinge = W * CFrame.new(x + s * wide / 2, mid, z - 0.2) * CFrame.Angles(0, rad(s * rand(12, 34)), 0)
			light(part(m, "Shutter", V(leaf, y1 - y0, 0.18), hinge * CFrame.new(s * leaf / 2, 0, 0), "planks", GREY))
		end
	end
end

-- Does somebody in a yard see the back of it over his fence?
local function backSeen(W: CFrame, L: number, D: number): boolean
	for _, far in { 1.5, 7, 13 } do
		local p = (W * CFrame.new(L / 2, 0, D + far)).Position
		for _, r in H.Rooms do
			if r.kind == "yard" and p.X > r.X0 and p.X < r.X1 and p.Z > r.Z0 and p.Z < r.Z1 then
				return true
			end
		end
	end
	return false
end

-- The side of a house that stands at the mouth of a lane, from the ground to its roof. `left`: the end where its frame begins.
local function sideTimber(m: Instance, W: CFrame, L: number, D: number, J: number, up: number, left: boolean, stone: boolean)
	-- (its own frame: -Z out of the side)
	local low = if left then W * CFrame.new(0, 0, D) * CFrame.Angles(0, rad(90), 0) else W * CFrame.new(L, 0, 0) * CFrame.Angles(0, rad(-90), 0)
	local high = if left then low else W * CFrame.new(L, 0, -J) * CFrame.Angles(0, rad(-90), 0)
	local n = math.max(1, math.floor(D / 4.6 + 0.5))
	for i = 0, n do
		if not stone then
			timber(m, low, postAt(i, n, D), 0.4, postAt(i, n, D), LOW - 0.5, 0.02)
		end
		timber(m, high, postAt(i, n, D + J), LOW + 0.5, postAt(i, n, D + J), LOW + up - 0.4, 0.02)
	end
	if not stone then
		timber(m, low, 0.1, 4.7, D - 0.1, 4.7, 0.02, 0.55)
	end
	timber(m, high, 0.1, LOW + 0.4, D + J - 0.1, LOW + 0.4, 0.02, 0.8)
	timber(m, high, 0.1, LOW + up * 0.44, D + J - 0.1, LOW + up * 0.44, 0.02, 0.55)
	timber(m, high, 0.1, LOW + up - 0.3, D + J - 0.1, LOW + up - 0.3, 0.02, 0.7)
end

-- The storey over the lane, and the roof. `z`: where the wall under it stands.
local function over(m: Instance, W: CFrame, L: number, D: number, o: Look, windows: { number }?)
	local J, y0, y1 = o.jetty, LOW, LOW + o.up
	local face = -J
	-- its boards, the beam that carries it, the ends of the joists
	part(m, "Under", V(L, 0.3, D + J), W * CFrame.new(L / 2, y0 - 0.15, (D - J) / 2), "planks", Color3.fromRGB(84, 74, 64))
	timber(m, W, 0.1, y0 + 0.45, L - 0.1, y0 + 0.45, face, 0.95)
	local n = math.max(2, math.floor(L / 3.4))
	local sunk = jit(0.06)
	for i = 0, n do
		local x = 0.35 + (L - 0.7) * i / n
		light(part(m, "Joist", V(0.5, 0.55, J + 0.66), W * CFrame.new(x, y0 - 0.5 + sunk, -J / 2 - 0.13), "oakDark"))
	end
	-- the walls
	part(m, "Plaster", V(L, o.up, 0.5), W * CFrame.new(L / 2, (y0 + y1) / 2, face + 0.25), "daub", o.tint)
	for _, x in { 0.24, L - 0.24 } do
		part(m, "Side", V(0.4, o.up, D + J - 0.54), W * CFrame.new(x, (y0 + y1) / 2, (D - J) / 2 + 0.23), "daub", o.tint)
	end
	part(m, "Back", V(L - 0.8, o.up, 0.4), W * CFrame.new(L / 2, (y0 + y1) / 2, D - 0.2), "daub", o.tint)
	if o.up > 3 and backSeen(W, L, D) then
		local B = W * CFrame.new(L, 0, D) * CFrame.Angles(0, rad(180), 0)
		local n = math.max(2, math.floor(L / 5.4 + 0.5))
		for i = 0, n do
			timber(m, B, postAt(i, n, L), y0 + 0.1, postAt(i, n, L), y1 - 0.2, 0.02)
		end
		timber(m, B, 0.1, y0 + o.up * 0.44, L - 0.1, y0 + o.up * 0.44, 0.02, 0.55)
		timber(m, B, 0.1, y1 - 0.3, L - 0.1, y1 - 0.3, 0.02, 0.7)
		if L > 9 then
			local x = L * (rng:NextInteger(1, n) - 0.5) / n
			deadWindow(m, B, x, y0 + o.up * 0.44 + 0.4, y0 + o.up * 0.44 + 2.6, 2, 0.02, pick({ "closed", "one" }))
		end
	end
	-- its timbers
	local bays = math.max(2, math.floor(L / 4.4 + 0.5))
	local loft = o.up < 3
	for i = 0, bays do
		local x = postAt(i, bays, L)
		timber(m, W, x, y0 + 0.8, x, y1 - 0.4, face)
	end
	timber(m, W, 0.1, y1 - 0.3, L - 0.1, y1 - 0.3, face, if loft then 0.4 else 0.7)
	local places = windows or { rng:NextInteger(1, bays) }
	local has: { [number]: boolean } = {}
	for _, b in places do
		has[b] = true
	end
	for b = 1, if loft then 0 else bays do
		local x0, x1 = L * (b - 1) / bays + 0.4, L * b / bays - 0.4
		local mid = y0 + o.up * 0.42
		if has[b] then
			deadWindow(m, W, (x0 + x1) / 2, y0 + 2.1, y0 + 5, math.min(x1 - x0 - 0.9, 2.7), face, pick({ "open", "closed", "one", "closed" }))
		else
			timber(m, W, x0, mid, x1, mid, face, 0.55)
			if b == 1 or b == bays then
				local s = if b == 1 then 1 else -1
				local foot = if b == 1 then x0 else x1
				timber(m, W, foot, y0 + 0.9, foot + s * math.min(x1 - x0, 2.3), mid, face, 0.5)
			end
		end
	end
	-- the roof: along the lane, or its gable towards it
	local key = if o.roof == "thatch" then "thatch" else "shingles"
	local thick = if o.roof == "thatch" then 1.5 else 0.5
	local soot = if o.roof == "thatch" then Color3.fromRGB(120, 110, 92) else Color3.fromRGB(112, 108, 104)
	local p = rad(o.pitch)
	if not o.gable then
		local half = (D + J) / 2
		local mid = (D - J) / 2
		local rise = half * math.tan(p)
		local eave = 1.3
		local slope = (half + eave) / math.cos(p)
		for _, s in { -1, 1 } do
			local c = W * CFrame.new(L / 2, y1 + rise, mid) * CFrame.Angles(s * p, 0, 0) * CFrame.new(0, thick / 2 - 0.05, s * slope / 2)
			part(m, "Roof", V(L + 0.5, thick, slope), c, key, soot)
			-- its gables: two wedges at each end
			for _, x in { 0.25, L - 0.25 } do
				wedge(m, "Gable", V(0.5, rise, half), W * CFrame.new(x, y1 + rise / 2, mid + s * half / 2) * CFrame.Angles(0, if s > 0 then rad(180) else 0, 0), "daub", o.tint)
			end
		end
		pole(m, "Ridge", (W * CFrame.new(-0.3, y1 + rise + thick * 0.5, mid)).Position, (W * CFrame.new(L + 0.3, y1 + rise + thick * 0.5, mid)).Position, if o.roof == "thatch" then 0.95 else 0.4, key)
		if o.chimney then
			local x = rand(0.24, 0.76) * L
			part(m, "Chimney", V(2, 5.4, 2), W * CFrame.new(x, y1 + rise + 0.4, mid + 1.4), "stone", Color3.fromRGB(84, 80, 76))
			part(m, "Chimney", V(2.5, 0.5, 2.5), W * CFrame.new(x, y1 + rise + 3.2, mid + 1.4), "stone", Color3.fromRGB(84, 80, 76))
		end
	else
		local half = L / 2
		local rise = half * math.tan(p)
		local eave = 0.9
		local slope = (half + eave) / math.cos(p)
		local mid = (D - J) / 2
		local long = D + J + 1.5
		for _, s in { -1, 1 } do
			local c = W * CFrame.new(half, y1 + rise, mid - 0.45) * CFrame.Angles(0, 0, -s * p) * CFrame.new(s * slope / 2, thick / 2 - 0.05, 0)
			part(m, "Roof", V(slope, thick, long), c, key, soot)
			for _, z in { face + 0.25, D - 0.25 } do
				wedge(m, "Gable", V(0.5, rise, half), W * CFrame.new(half + s * half / 2, y1 + rise / 2, z) * CFrame.Angles(0, rad(-s * 90), 0), "daub", o.tint)
			end
			-- the boards along its edge
			beam(m, "Barge", (W * CFrame.new(half, y1 + rise + 0.35, face - 1.05)).Position, (W * CFrame.new(half + s * (half + eave), y1 - eave * math.tan(p) + 0.35, face - 1.05)).Position, 0.3, 0.9, "oakDark", W.ZVector)
		end
		timber(m, W, half, y1 - 0.2, half, y1 + rise - 0.6, face, 0.6)
		timber(m, W, half * 0.42, y1 + rise * 0.4, L - half * 0.42, y1 + rise * 0.4, face, 0.55)
		pole(m, "Ridge", (W * CFrame.new(half, y1 + rise + thick * 0.4, face - 1)).Position, (W * CFrame.new(half, y1 + rise + thick * 0.4, D + 0.4)).Position, if o.roof == "thatch" then 0.9 else 0.36, key)
	end
end

-- A front one cannot go into: a plinth, a door that is nailed or locked, a shuttered window, and all the rest over it.
local function front(parent: Instance, W: CFrame, L_: number, D: number, openLeft: boolean, openRight: boolean, stone: boolean, narrow: boolean, low: boolean)
	local m = model(parent, "Front")
	-- (a hair shorter than its place, so that no two of them lie in one plane)
	local L = L_ - 0.08
	W = W * CFrame.new(0.04, 0, jit(0.05) + 0.06)
	local o = lookOf(L, narrow)
	if low then
		-- (a cottage: nothing but a loft over its door)
		o.up, o.gable, o.pitch, o.chimney = 1.6, false, 40, false
	end
	local deep = math.max(D, 1.4)
	part(m, "Plinth", V(L + 0.12, 1.6, 1.1), W * CFrame.new(L / 2, 0.7, 0.4), "rubble", Color3.fromRGB(88, 85, 80))
	part(m, "Plaster", V(L, LOW - 1.6, 0.6), W * CFrame.new(L / 2, 1.3 + (LOW - 1.6) / 2, 0.36), "daub", o.tint)
	-- (of the walls nobody sees only those are there that the end of a row shows)
	for _, e in { { open = openLeft, x = 0.24, left = true }, { open = openRight, x = L - 0.24, left = false } } do
		if e.open then
			part(m, "Side", V(0.4, LOW - 0.3, deep - 0.7), W * CFrame.new(e.x, (LOW - 0.3) / 2, deep / 2 + 0.33), "daub", o.tint)
			sideTimber(m, W, L, deep, o.jetty, o.up, e.left, stone)
		end
	end
	part(m, "Back", V(L - 0.8, LOW - 0.3, 0.4), W * CFrame.new(L / 2, (LOW - 0.3) / 2, deep - 0.2), "daub", o.tint)
	local bays = math.max(2, math.floor(L / 4.4 + 0.5))
	for i = 0, bays do
		local x = postAt(i, bays, L)
		timber(m, W, x, 1.4, x, LOW - 0.79, 0.06)
	end
	local doorIn = rng:NextInteger(1, bays)
	local windowIn = if bays > 2 or chance(0.6) then (doorIn % bays) + 1 else 0
	for b = 1, bays do
		local x0, x1 = L * (b - 1) / bays + 0.36, L * b / bays - 0.36
		local x = (x0 + x1) / 2
		if b == doorIn then
			local wide = math.min(x1 - x0, 3.5)
			local p = part(m, "Door", V(wide, 6.9, 0.3), W * CFrame.new(x, 3.55, -0.02), "planks", Color3.fromRGB(96, 82, 68))
			p.CastShadow = false
			for _, y in { 1.4, 5.7 } do
				light(part(m, "Strap", V(wide * 0.8, 0.26, 0.08), W * CFrame.new(x - wide * 0.08, y, -0.2), "iron"))
			end
			timber(m, W, x0 - 0.2, 7.3, x1 + 0.2, 7.3, 0.06)
			light(part(m, "Step", V(wide + 0.7, 0.5, 1.3), W * CFrame.new(x, 0.16, -0.5), "stone", Color3.fromRGB(86, 83, 78)))
			if chance(0.3) then
				-- nailed shut
				for _, y in { 2.6, 4.6 } do
					light(part(m, "Nailed", V(wide + 1, 0.55, 0.22), W * CFrame.new(x, y, -0.34) * CFrame.Angles(0, 0, rad(jit(14))), "planks", GREY))
				end
			end
		elseif b == windowIn then
			deadWindow(m, W, x, 3.4, 6.4, math.min(x1 - x0 - 0.5, 3), 0.06, pick({ "closed", "closed", "open", "one" }))
		else
			timber(m, W, x0, 4.7, x1, 4.7, 0.06, 0.55)
		end
	end
	over(m, W, L, deep, o)
	return m
end

-- Where there is no room for a house: the blind side of one, or a wall as high as a storey.
local function blind(parent: Instance, W: CFrame, L_: number, D: number, high: number, tint: Color3?)
	local m = model(parent, "Blind")
	local L = L_ - 0.08
	W = W * CFrame.new(0.04, 0, jit(0.05) + 0.06)
	local t = tint or pick(WASH)
	local deep = math.clamp(D, 0.8, 3.4)
	part(m, "Plinth", V(L + 0.12, 1.5, 0.9), W * CFrame.new(L / 2, 0.65, 0.35), "rubble", Color3.fromRGB(88, 85, 80))
	part(m, "Plaster", V(L, high, deep - 0.1), W * CFrame.new(L / 2, high / 2, deep / 2 + 0.05), "daub", t)
	local bays = math.max(1, math.floor(L / 5.2 + 0.5))
	for i = 0, bays do
		local x = postAt(i, bays, L)
		timber(m, W, x, 1.3, x, high - 0.3, 0.05)
	end
	timber(m, W, 0.1, high * 0.52, L - 0.1, high * 0.52, 0.05, 0.6)
	timber(m, W, 0.1, high - 0.3, L - 0.1, high - 0.3, 0.05, 0.7)
	-- a short roof that leans back
	local lean = rad(34)
	local slope = (deep + 1) / math.cos(lean)
	part(m, "Roof", V(L + 0.3, 0.5, slope), W * CFrame.new(L / 2, high + (deep + 1) * math.tan(lean) / 2 - 0.3, deep / 2 - 0.5) * CFrame.Angles(lean, 0, 0), "shingles", Color3.fromRGB(112, 108, 104))
	return m
end

-- What is left of a stretch when the sides of the houses round the corner are taken away: where one of them stands on the line of the
-- lane already, it is the wall.
local built: { Rect } = {}
local function bare(e: Edge): { Edge }
	local alongX = e.side == "N" or e.side == "S"
	local cuts: { { number } } = {}
	for _, r in built do
		local face = if e.side == "N" then r.Z0 elseif e.side == "S" then r.Z1 elseif e.side == "E" then r.X0 else r.X1
		local c0, c1 = if alongX then r.X0 else r.Z0, if alongX then r.X1 else r.Z1
		if math.abs(face - e.at) < 0.2 and c1 > e.from + 0.1 and c0 < e.to - 0.1 then
			table.insert(cuts, { c0, c1 })
		end
	end
	table.sort(cuts, function(p, q)
		return p[1] < q[1]
	end)
	local list: { Edge } = {}
	local from = e.from
	for _, c in cuts do
		if c[1] - from > 0.3 then
			table.insert(list, { side = e.side, at = e.at, from = from, to = c[1], room = e.room })
		end
		from = math.max(from, c[2])
	end
	if e.to - from > 0.3 then
		table.insert(list, { side = e.side, at = e.at, from = from, to = e.to, room = e.room })
	end
	return list
end

--==========================================================================
-- THE STREET MAKER
--==========================================================================
local FRONTS = { lane = true, square = true, court = true }

-- Does somebody who stands in another lane see the end of this row? (There is a room behind the front, just beyond its end.)
local function endSeen(side: string, at: number, finish: number, dir: number): boolean
	local back = if side == "N" or side == "E" then 0.7 else -0.7
	local alongX = side == "N" or side == "S"
	local x, z = if alongX then finish + dir * 0.7 else at + back, if alongX then at + back else finish + dir * 0.7
	for _, r in H.Rooms do
		if r.kind ~= "house" and x > r.X0 and x < r.X1 and z > r.Z0 and z < r.Z1 then
			return true
		end
	end
	return false
end

-- One bare stretch: houses of twelve to eighteen studs, as many as go into it.
local function row(f: Instance, e: Edge): (number, number)
	local long = e.to - e.from
	local n = math.max(1, math.floor(long / 15 + 0.5))
	if long / n > 18.5 then
		n += 1
	end
	local widths, sum = {}, 0
	for _ = 1, n do
		local w = rand(0.84, 1.16)
		table.insert(widths, w)
		sum += w
	end
	local houses, blinds = 0, 0
	local from = e.from
	for i = 1, n do
		local to = if i == n then e.to else from + widths[i] / sum * long
		local deep = room(e.side, e.at, from, to, 11.5)
		local W, L = frameOf(e.side, e.at, from, to)
		local foot = footprint(e.side, e.at, from, to, math.max(deep, 1.3))
		if deep >= 5 and L >= 7.5 then
			local first, last = i == 1 and endSeen(e.side, e.at, from, -1), i == n and endSeen(e.side, e.at, to, 1)
			if e.side == "S" or e.side == "E" then
				first, last = last, first -- (their frame begins at the other end)
			end
			local street = e.room.id == "gate_street"
			-- (the first house of Gate Street has the wall with the rule for its side; those at its end are low: over them one sees the keep)
			front(f, W, L, deep, first, last, street and e.side == "E" and i == n, street, e.room.id == "long_row" and e.side == "S" and from < -146)
			table.insert(built, foot)
			houses += 1
		else
			blind(f, W, L, deep, if L < 7.5 then rand(12.5, 14) else rand(13, 16.5))
			blinds += 1
		end
		table.insert(taken, foot)
		from = to
	end
	return houses, blinds
end

local function fronts()
	local f = section("Fronts")
	rng = Random.new(72)
	reckonTaken()
	table.clear(built)
	local houses, blinds = 0, 0
	local list = edges(FRONTS)
	-- the long ones first: they get the room
	table.sort(list, function(a, b)
		return a.to - a.from > b.to - b.from
	end)
	for _, whole in list do
		if whole.room.id == "court" and whole.side == "S" and whole.from > -149 then
			-- beside the mouth of the street a wall of stone, and on it the rule
			local W, L = frameOf(whole.side, whole.at, whole.from, whole.to)
			local m = model(f, "GardenWall")
			part(m, "Stone", V(L, 7.4, 1.4), W * CFrame.new(L / 2, 3.6, 0.6), "rubble", Color3.fromRGB(104, 100, 95))
			part(m, "Coping", V(L + 0.2, 0.5, 2), W * CFrame.new(L / 2, 7.5, 0.6), "stone", Color3.fromRGB(92, 89, 84))
			table.insert(taken, footprint(whole.side, whole.at, whole.from, whole.to, 1.6))
		else
			for _, e in bare(whole) do
				local h, b = row(f, e)
				houses += h
				blinds += b
			end
		end
	end
	say(("fronts: %d houses, %d blind walls, %d parts"):format(houses, blinds, #f:GetDescendants()))
end

--==========================================================================
-- YARDS AND ALLEYS: the blind sides of houses, garden walls, fences of boards
--==========================================================================
local function fenceRun(m: Instance, W: CFrame, L: number)
	local n = math.max(1, math.floor(L / 5.4 + 0.5))
	for i = 0, n do
		local x = postAt(i, n, L)
		beam(m, "Post", (W * CFrame.new(x, -0.4, 0.5)).Position, (W * CFrame.new(x + jit(0.15), 7.9 + jit(0.3), 0.5 + jit(0.12))).Position, 0.6, 0.6, "oakDark")
	end
	for i = 1, n do
		local x0, x1 = L * (i - 1) / n, L * i / n
		local high = 7.2 + jit(0.4)
		part(m, "Boards", V(x1 - x0 - 0.04, high, 0.26), W * CFrame.new((x0 + x1) / 2, high / 2 - 0.05, 0.28) * CFrame.Angles(rad(jit(1.4)), 0, rad(jit(0.8))), "planks", Color3.fromRGB(118, 104, 90))
	end
	beam(m, "Rail", (W * CFrame.new(0.1, 5.6, 0.1)).Position, (W * CFrame.new(L - 0.1, 5.7, 0.1)).Position, 0.24, 0.5, "oakDark")
end

local function yards()
	local f = section("Yards")
	rng = Random.new(73)
	if #taken == 0 then
		reckonTaken()
	end
	local walls, fences, sides = 0, 0, 0
	for _, e in edges({ yard = true, alley = true }) do
		local W, L = frameOf(e.side, e.at, e.from, e.to)
		if e.room.kind == "alley" then
			for _, s in bare(e) do
				local from = s.from
				local n = math.max(1, math.floor((s.to - s.from) / 13 + 0.5))
				for i = 1, n do
					local to = s.from + (s.to - s.from) * i / n
					local w, long = frameOf(s.side, s.at, from, to)
					blind(f, w, long, room(s.side, s.at, from, to, 3.4), rand(11.5, 15))
					sides += 1
					from = to
				end
			end
		elseif L > 9 and chance(0.42) then
			local m = model(f, "GardenWall")
			part(m, "Stone", V(L - 0.06, 7.6, 1), W * CFrame.new(L / 2, 3.7, 0.52), "rubble", Color3.fromRGB(100, 96, 91))
			part(m, "Coping", V(L, 0.45, 1.5), W * CFrame.new(L / 2, 7.65, 0.52), "stone", Color3.fromRGB(92, 89, 84))
			walls += 1
		else
			fenceRun(model(f, "Fence"), W, L)
			fences += 1
		end
	end
	say(("yards: %d blind sides, %d walls, %d fences, %d parts"):format(sides, walls, fences, #f:GetDescendants()))
end

--==========================================================================
-- THE EIGHT HOUSES ONE CAN GO INTO
--==========================================================================
type Hole = { x0: number, x1: number, y0: number, y1: number }

-- A wall with holes in it, `T` thick, standing behind the face of its frame.
local function pierced(m: Instance, W: CFrame, L: number, high: number, T: number, holes: { Hole }, tint: Color3)
	table.sort(holes, function(a, b)
		return a.x0 < b.x0
	end)
	local function panel(x0: number, x1: number, y0: number, y1: number)
		if x1 - x0 > 0.05 and y1 - y0 > 0.05 then
			part(m, "Wall", V(x1 - x0, y1 - y0, T), W * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, T / 2), "daub", tint)
		end
	end
	local from = 0
	for _, h in holes do
		panel(from, h.x0, 0, high)
		panel(h.x0, h.x1, 0, h.y0)
		panel(h.x0, h.x1, h.y1, high)
		from = h.x1
	end
	panel(from, L, 0, high)
	-- timber round each hole, on both faces
	for _, h in holes do
		for _, z in { 0, T + 0.12 } do
			timber(m, W, h.x0 - 0.26, math.max(h.y0 - 0.5, 0.2), h.x0 - 0.26, h.y1 + 0.58, z, 0.6)
			timber(m, W, h.x1 + 0.26, math.max(h.y0 - 0.5, 0.2), h.x1 + 0.26, h.y1 + 0.58, z, 0.6)
			timber(m, W, h.x0 - 0.62, h.y1 + 0.26, h.x1 + 0.62, h.y1 + 0.26, z, 0.6)
		end
	end
end

-- One leaf of a door, shut; it is hung at the left end (`left`) or the right end of its hole and goes inward.
local function leafOf(parent: Instance, name: string, W: CFrame, x0: number, x1: number, y0: number, high: number, z: number, left: boolean): Model
	local m = model(parent, name)
	local wide = x1 - x0 - 0.08
	local base = W * CFrame.new(if left then x0 + 0.04 else x1 - 0.04, y0 + 0.05, z)
	local dir = if left then 1 else -1
	for i = 0, 2 do
		part(m, "Board", V(wide / 3 - 0.04, high - 0.1, 0.28), base * CFrame.new(dir * wide / 3 * (i + 0.5), high / 2, 0), "planks", Color3.fromRGB(112, 96, 80))
	end
	for _, y in { 1.2, high - 1.5 } do
		light(part(m, "Ledge", V(wide - 0.4, 0.5, 0.18), base * CFrame.new(dir * wide / 2, y, 0.22), "oak"))
		light(part(m, "Strap", V(wide * 0.74, 0.22, 0.08), base * CFrame.new(dir * wide * 0.39, y, -0.18), "iron"))
	end
	for _, s in { -1, 1 } do
		light(part(m, "Ring", V(0.5, 0.6, 0.1), base * CFrame.new(dir * (wide - 0.55), 3.6, s * 0.24), "ironDark"))
	end
	m:SetAttribute("HingeAt", base.Position)
	m:SetAttribute("Opens", if left then -98 else 98)
	return m
end

-- small things
local function bowl(parent: Instance, at: CFrame, over_: boolean?)
	local c = if over_ then at * CFrame.new(0, 0.16, 0) * CFrame.Angles(rad(180), 0, 0) else at * CFrame.new(0, 0.16, 0)
	local p = light(part(parent, "Bowl", V(0.3, 0.86, 0.86), c * CFrame.Angles(0, 0, rad(90)), "oak"))
	;(p :: Part).Shape = Enum.PartType.Cylinder
	if not over_ then
		local d = light(part(parent, "Bowl", V(0.04, 0.68, 0.68), c * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, rad(90)), "dark"))
		;(d :: Part).Shape = Enum.PartType.Cylinder
	end
end

local function stool(parent: Instance, at: CFrame)
	local seat = part(parent, "Stool", V(0.24, 1.7, 1.7), at * CFrame.new(0, 1.66, 0) * CFrame.Angles(0, 0, rad(90)), "oak")
	;(seat :: Part).Shape = Enum.PartType.Cylinder
	light(seat)
	for i = 0, 2 do
		local a = i / 3 * 2 * math.pi + 0.4
		light(beam(parent, "Leg", (at * CFrame.new(math.cos(a) * 0.45, 1.56, math.sin(a) * 0.45)).Position, (at * CFrame.new(math.cos(a) * 0.72, 0, math.sin(a) * 0.72)).Position, 0.2, 0.2, "oakDark"))
	end
end

-- what lies on each table: one small thing that says who lived here
local ON_TABLE: { [string]: (Instance, CFrame) -> () } = {
	anne = function(m, c)
		bowl(m, c * CFrame.new(-1.7, 0, 0.2))
		bowl(m, c * CFrame.new(1.7, 0, 0.1), true)
	end,
	joan = function(m, c)
		-- a shirt, half sewn
		light(part(m, "Shirt", V(1.9, 0.12, 1.3), c * CFrame.new(1.3, 0.06, 0.1) * CFrame.Angles(0, 0.3, 0), "linen"))
		light(part(m, "Sleeve", V(1.2, 0.1, 0.5), c * CFrame.new(0.2, 0.05, 0.6) * CFrame.Angles(0, -0.5, 0), "linen"))
		bowl(m, c * CFrame.new(-1.7, 0, 0.1))
	end,
	ellen = function(m, c)
		-- a glove of leather, and the other hand's never made
		light(part(m, "Glove", V(0.6, 0.2, 1), c * CFrame.new(1.5, 0.1, 0.1) * CFrame.Angles(0, 0.7, 0), "burlap"))
		bowl(m, c * CFrame.new(-1.5, 0, 0.2))
		bowl(m, c * CFrame.new(0.2, 0, 0.3), true)
	end,
	kate = function(m, c)
		-- a loaf like a stone, cut in two halves
		for _, x in { 1.1, 1.9 } do
			light(part(m, "Loaf", V(0.68, 0.6, 1.1), c * CFrame.new(x, 0.3, 0.1) * CFrame.Angles(0, 0.1, 0), "burlap", Color3.fromRGB(120, 96, 68)))
		end
		bowl(m, c * CFrame.new(-1.6, 0, 0.1))
	end,
	bess = function(m, c)
		-- two bowls, and a wreath long dry
		bowl(m, c * CFrame.new(-1.7, 0, 0.1))
		bowl(m, c * CFrame.new(1.7, 0, 0.1), true)
		for i = 0, 5 do
			local a = i / 6 * 2 * math.pi
			light(part(m, "Wreath", V(0.6, 0.16, 0.2), c * CFrame.new(math.cos(a) * 0.55, 0.08, 0.2 + math.sin(a) * 0.55) * CFrame.Angles(0, -a + math.pi / 2, 0), "hay"))
		end
	end,
	agnes = function(m, c)
		-- a man's hood, folded
		light(part(m, "Hood", V(1.4, 0.3, 1.2), c * CFrame.new(1.4, 0.15, 0.1) * CFrame.Angles(0, 0.2, 0), "burlap", Color3.fromRGB(86, 78, 66)))
		bowl(m, c * CFrame.new(-1.6, 0, 0.1))
	end,
	rose = function(m, c)
		-- two cups
		for _, x in { -1.4, 1.4 } do
			light(pole(m, "Cup", (c * CFrame.new(x, 0, 0.1)).Position, (c * CFrame.new(x, 0.6, 0.1)).Position, 0.24, "oak"))
		end
	end,
	home = function(m, c)
		-- four bowls
		for i, x in { -2, -0.8, 0.8, 2 } do
			bowl(m, c * CFrame.new(x, 0, 0.1 + (i % 2) * 0.2))
		end
	end,
}

local function insideOf(id: string): { [string]: any }
	local found: { [string]: any } = {}
	local r = H.room(id)
	for _, s in H.Solids do
		if s.x > r.X0 and s.x < r.X1 and s.z > r.Z0 and s.z < r.Z1 then
			found[s.what] = s
		end
	end
	return found
end

local function realHouse(f: Instance, doors: Instance, windows: Instance, r: any)
	local id = r.id
	local m = model(f, id)
	local w = H.window(id) :: any
	local side = ({ N = "S", S = "N", E = "W", W = "E" } :: any)[w.out]
	local alongX = side == "N" or side == "S"
	local at = if side == "S" then r.Z1 + 1 elseif side == "N" then r.Z0 - 1 elseif side == "W" then r.X1 + 1 else r.X0 - 1
	local W, L = frameOf(side, at, (if alongX then r.X0 else r.Z0) - 1, (if alongX then r.X1 else r.Z1) + 1)
	local D = (if alongX then r.Z1 - r.Z0 else r.X1 - r.X0) + 2
	local o = lookOf(L)
	o.gable = D > L or chance(0.3) -- (a deep house turns its gable to the lane, or its roof would be as high as a church's)
	local floor = F - G
	local function own(x: number, z: number): Vector3
		return W:PointToObjectSpace(V(x, G, z))
	end

	-- FRONT AND BACK, with their holes
	local wide = H.Door.Wide
	local wx = own(w.x, w.z).X
	local front_: { Hole } = { { x0 = wx - H.Window.Wide / 2, x1 = wx + H.Window.Wide / 2, y0 = floor + H.Window.Sill, y1 = floor + H.Window.Head } }
	local back: { Hole } = {}
	for _, d in H.Doors do
		if d.house == id then
			local x = own(d.x, d.z)
			local hole = { x0 = x.X - wide / 2, x1 = x.X + wide / 2, y0 = 0, y1 = floor + H.Door.High }
			if d.id:find("_front") then
				table.insert(front_, hole)
				local left = x.X > wx -- hung on the side of the window, so that it stands against nobody's table
				leafOf(doors, d.id, W, hole.x0, hole.x1, floor, H.Door.High, 0.5, not left)
			else
				-- (the back wall's own frame looks out into the yard)
				local B = W * CFrame.new(L, 0, D) * CFrame.Angles(0, rad(180), 0)
				local bx = B:PointToObjectSpace(V(d.x, G, d.z)).X
				local h2 = { x0 = bx - wide / 2, x1 = bx + wide / 2, y0 = 0, y1 = floor + H.Door.High }
				table.insert(back, h2)
				leafOf(doors, d.id, B, h2.x0, h2.x1, floor, H.Door.High, 0.5, bx > L / 2)
			end
		end
	end
	pierced(m, W, L, LOW - 0.3, 1, front_, o.tint)
	pierced(m, W * CFrame.new(L, 0, D) * CFrame.Angles(0, rad(180), 0), L, LOW - 0.3, 1, back, o.tint)
	for _, x in { 0.5, L - 0.5 } do
		part(m, "Wall", V(1, LOW - 0.3, D - 2), W * CFrame.new(x, (LOW - 0.3) / 2, D / 2), "daub", o.tint)
	end
	part(m, "Plinth", V(L + 0.12, 1.1, 0.5), W * CFrame.new(L / 2, -0.1, 0.1), "rubble", Color3.fromRGB(88, 85, 80))
	for _, x in { 0.33, L - 0.33 } do
		timber(m, W, x, 0.4, x, LOW - 0.5, 0)
	end
	-- FLOOR, CEILING, BEAMS
	part(m, "Floor", V(L - 2, 0.5, D - 2), W * CFrame.new(L / 2, floor - 0.25, D / 2), "planks", Color3.fromRGB(110, 96, 82))
	for _, h in front_ do
		if h.y0 == 0 then
			part(m, "Threshold", V(wide, 0.5, 1.02), W * CFrame.new((h.x0 + h.x1) / 2, floor - 0.25, 0.5), "stone", Color3.fromRGB(86, 83, 78))
		end
	end
	local B = W * CFrame.new(L, 0, D) * CFrame.Angles(0, rad(180), 0)
	for _, h in back do
		part(m, "Threshold", V(wide, 0.5, 1.02), B * CFrame.new((h.x0 + h.x1) / 2, floor - 0.25, 0.5), "stone", Color3.fromRGB(86, 83, 78))
	end
	for i = 1, 3 do
		light(beam(m, "Beam", (W * CFrame.new(1, LOW - 0.75, D * i / 4)).Position, (W * CFrame.new(L - 1, LOW - 0.75, D * i / 4)).Position, 0.7, 0.8, "oakDark"))
	end
	over(m, W, L, D, o)

	-- THE WINDOW: two bars, a sill, the candle; it is dark until somebody lights it
	local win = model(windows, id)
	win.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local y0, y1 = floor + H.Window.Sill, floor + H.Window.Head
	for _, x in { -0.55, 0.55 } do
		light(part(win, "Bar", V(0.2, y1 - y0, 0.2), W * CFrame.new(wx + x, (y0 + y1) / 2, 0.3) * CFrame.Angles(0, rad(45), 0), "oakDark"))
	end
	light(part(win, "Sill", V(H.Window.Wide + 0.7, 0.28, 1.7), W * CFrame.new(wx, y0 - 0.1, 0.75), "oak"))
	local foot = W * CFrame.new(wx, y0 + 0.04, 0.95)
	local dish = light(part(win, "Dish", V(0.1, 0.7, 0.7), foot * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, rad(90)), "ironDark"))
	;(dish :: Part).Shape = Enum.PartType.Cylinder
	light(pole(win, "Wax", (foot * CFrame.new(0, 0.08, 0)).Position, (foot * CFrame.new(0, 0.86, 0)).Position, 0.17, "linen"))
	light(part(win, "Wick", V(0.05, 0.16, 0.05), foot * CFrame.new(0, 0.93, 0), "soot"))
	local flame = light(part(win, "Flame", V(0.2, 0.46, 0.2), foot * CFrame.new(0, 1.2, 0), "ember", Color3.fromRGB(214, 150, 74)))
	flame.CastShadow = false
	flame.Transparency = 1
	flame:SetAttribute("Lit", false)
	win:SetAttribute("Lit", false)
	-- the light in the room, and the one that falls through the bars on the stones of the lane
	local core = unseen(win, "Core", foot * CFrame.new(0, 1.5, 0.9))
	local C = H.Candle
	local inner = Instance.new("PointLight")
	inner.Name = "Room"
	inner.Color, inner.Range, inner.Brightness, inner.Shadows, inner.Enabled = C.Color, C.Range, C.Brightness, true, false
	inner.Parent = core
	local cone = unseen(win, "Cone", CFrame.lookAt((foot * CFrame.new(0, 1.9, 2.4)).Position, (foot * CFrame.new(0, -1.6, -6)).Position))
	local outer = Instance.new("SpotLight")
	outer.Name = "Street"
	outer.Face, outer.Angle = Enum.NormalId.Front, 96
	outer.Color, outer.Range, outer.Brightness, outer.Shadows, outer.Enabled = C.Color, C.Street.Range, C.Street.Brightness, true, false
	outer.Parent = cone

	-- WHAT IS IN IT
	local has = insideOf(id)
	local t = has.table
	if t then
		local c = W * CFrame.new(wx, floor, own(t.x, t.z).Z)
		part(m, "TableTop", V(math.max(t.w, t.d), 0.3, math.min(t.w, t.d)), c * CFrame.new(0, 2.55, 0), "planks", Color3.fromRGB(124, 108, 90)):SetAttribute("Table", id)
		for _, x in { -2.1, 2.1 } do
			for _, z in { -0.85, 0.85 } do
				light(beam(m, "Leg", (c * CFrame.new(x, 2.4, z)).Position, (c * CFrame.new(x * 1.06, 0, z * 1.1)).Position, 0.34, 0.34, "oakDark"))
			end
		end
		local put = ON_TABLE[id]
		if put then
			put(m, c * CFrame.new(0, 2.7, 0.3))
		end
	end
	local chair, face = H.chair(id)
	if chair then
		stool(m, CFrame.new(chair) * CFrame.Angles(0, rad(face), 0))
	end
	local bed = has.bed
	if bed then
		-- its head to the wall it is nearest to with its short side
		local alongZ = bed.d > bed.w
		local long, broad = math.max(bed.w, bed.d), math.min(bed.w, bed.d)
		local headLow = if alongZ then bed.z - r.Z0 < r.Z1 - bed.z else bed.x - r.X0 < r.X1 - bed.x
		local turn = if alongZ then (if headLow then 180 else 0) else (if headLow then -90 else 90)
		local c = CFrame.new(bed.x, F, bed.z) * CFrame.Angles(0, rad(turn), 0) -- (+Z: the head)
		part(m, "Bed", V(broad, 0.9, long), c * CFrame.new(0, 0.85, 0), "oakDark")
		part(m, "Mattress", V(broad - 0.3, 0.6, long - 0.4), c * CFrame.new(0, 1.55, 0), "linen", CLOTH[2])
		light(part(m, "Blanket", V(broad - 0.1, 0.24, long * 0.62), c * CFrame.new(0, 1.92, -long * 0.17), "burlap", pick({ Color3.fromRGB(96, 84, 70), Color3.fromRGB(84, 90, 92), Color3.fromRGB(104, 88, 62) })))
		light(part(m, "Pillow", V(broad - 0.9, 0.36, 1), c * CFrame.new(0, 1.98, long / 2 - 0.9) * CFrame.Angles(rad(-6), 0, 0), "linen", CLOTH[1]))
		part(m, "HeadBoard", V(broad + 0.12, 3.1, 0.3), c * CFrame.new(0, 1.55, long / 2 - 0.08), "oakDark")
	end
	local he = has.hearth
	if he then
		local alongZ = he.d > he.w
		local wallAt = if alongZ
			then (if he.x - r.X0 < r.X1 - he.x then 90 else -90)
			else (if he.z - r.Z0 < r.Z1 - he.z then 180 else 0)
		-- its frame: -Z out into the room
		local c = CFrame.new(he.x, F, he.z) * CFrame.Angles(0, rad(wallAt + 180), 0)
		local long, thick = math.max(he.w, he.d), math.min(he.w, he.d)
		for _, s in { -1, 1 } do
			part(m, "Hearth", V(0.9, 4.2, thick), c * CFrame.new(s * (long / 2 - 0.45), 2.1, 0), "rubble")
		end
		part(m, "Hearth", V(long + 0.2, 0.8, thick + 0.3), c * CFrame.new(0, 4.6, -0.1), "oakDark")
		part(m, "Hearth", V(long, LOW - floor - 5, thick), c * CFrame.new(0, 5 + (LOW - floor - 5) / 2 - 0.2, 0), "rubble")
		part(m, "Hearth", V(long - 1.8, 4.2, 0.3), c * CFrame.new(0, 2.1, thick / 2 - 0.2), "soot")
		light(part(m, "Ash", V(long - 2, 0.3, thick - 0.5), c * CFrame.new(0, 0.12, 0), "soot", Color3.fromRGB(70, 68, 66)))
		light(pole(m, "Log", (c * CFrame.new(-0.9, 0.42, 0.1)).Position, (c * CFrame.new(0.8, 0.46, -0.2)).Position, 0.2, "charred"))
	end
	table.insert(taken, { X0 = r.X0 - 1, X1 = r.X1 + 1, Z0 = r.Z0 - 1, Z1 = r.Z1 + 1 })
	return m
end

local function houses()
	local f = section("Houses")
	local doors, windows = section("Doors"), section("Windows")
	rng = Random.new(74)
	for _, r in H.Rooms do
		if r.kind == "house" then
			realHouse(f, doors, windows, r)
		end
	end
	-- Anne's shutter: shut at first, and the candle behind it burns (the first showing: configs/Rows.Show)
	local w = H.window(H.First.house) :: any
	local side = ({ N = "S", S = "N", E = "W", W = "E" } :: any)[w.out]
	local W = frameOf(side, w.z + 0.5, w.x - H.Window.Wide / 2, w.x + H.Window.Wide / 2)
	local shutter = leafOf(windows:FindFirstChild(H.First.house) :: any, "Shutter", W, 0, H.Window.Wide, F - G + H.Window.Sill, H.Window.Head - H.Window.Sill, -0.24, false)
	shutter:SetAttribute("Opens", -168)
	say(("houses: eight, %d doors, %d parts"):format(#doors:GetChildren(), #f:GetDescendants() + #doors:GetDescendants() + #windows:GetDescendants()))
end

--==========================================================================
-- THINGS: one maker for each word of configs/Rows.Solids. `s`: the entry; its footprint is what the women reckon with, so nothing
-- that somebody could stumble over stands out of it.
--==========================================================================
type Solid = { what: string, x: number, z: number, w: number, d: number, high: number, turn: number? }

-- A mesh of the shelf that stands alone there (WorksKit, RuinKit, TombKit): its own zero at `where`.
local function piece(kit: string, name: string, where: CFrame, parent: Instance, scale: number?, solid: boolean?): BasePart?
	local store = assets:FindFirstChild(kit)
	local source = store and store:FindFirstChild(name)
	if not (source and source:IsA("BasePart")) then
		warn(("[Rows] no %s.%s"):format(kit, name))
		return nil
	end
	local p = source:Clone() :: BasePart
	local kept = source:GetAttribute("Own")
	local zero = if typeof(kept) == "CFrame" then kept else CFrame.new()
	p:SetAttribute("Own", nil)
	if scale then
		p.Size *= scale
		zero = zero.Rotation + zero.Position * scale
	end
	p.CFrame = where * zero
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.Parent = parent
	return p
end

-- A thing of the shelf Props, standing on the ground; `share`: of its own size.
local function stand(parent: Instance, name: string, at: CFrame, share: number, solid: boolean?): Model?
	local m = K.prop(parent, name, at, share)
	if m then
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanTouch = false
				if not solid then
					p.CanCollide = false
				end
			end
		end
	end
	return m
end

-- its frame on the ground, its longer side along X
local function frameOfThing(s: Solid): (CFrame, number, number)
	local c = CFrame.new(s.x, G, s.z) * CFrame.Angles(0, rad(s.turn or 0), 0)
	if s.d > s.w then
		return c * CFrame.Angles(0, rad(90), 0), s.d, s.w
	end
	return c, s.w, s.d
end

-- the side of its room it stands against: its back is there. A CFrame whose -Z looks away from that wall.
local function backTo(s: Solid): (CFrame, number, number)
	local best, side = math.huge, "N"
	for _, r in H.Rooms do
		if s.x > r.X0 and s.x < r.X1 and s.z > r.Z0 and s.z < r.Z1 then
			for name, far in { N = r.Z1 - s.z - s.d / 2, S = s.z - s.d / 2 - r.Z0, E = r.X1 - s.x - s.w / 2, W = s.x - s.w / 2 - r.X0 } do
				if far < best then
					best, side = far, name
				end
			end
		end
	end
	local turn = ({ N = 0, S = 180, E = 90, W = -90 } :: any)[side]
	local long, deep = s.w, s.d
	if side == "E" or side == "W" then
		long, deep = s.d, s.w
	end
	return CFrame.new(s.x, G, s.z) * CFrame.Angles(0, rad(turn), 0), long, deep
end

local function drum(parent: Instance, name: string, foot: CFrame, r: number, high: number, key: string, tint: Color3?): BasePart
	local p = part(parent, name, V(high, r * 2, r * 2), foot * CFrame.new(0, high / 2, 0) * CFrame.Angles(0, 0, rad(90)), key, tint)
	;(p :: Part).Shape = Enum.PartType.Cylinder
	return p
end

local make: { [string]: (Instance, Solid) -> () } = {}

function make.cart(m, s)
	local c, long, short = frameOfThing(s)
	local at = c * CFrame.Angles(0, rad(90), 0)
	local k = long / 12
	piece("RuinKit", "Wagon_Wood", at, m, k)
	piece("RuinKit", "Wagon_Iron", at, m, k)
	piece("RuinKit", "Wagon_Bed", at, m, k)
	if chance(0.75) then
		stand(m, pick({ "Sacks", "Crate", "Firewood" }), c * CFrame.new(rand(0.2, 1.4), 2.1 * k / 0.83, 0) * CFrame.Angles(0, rand(0, 3), 0), 0.62)
	end
	wall(m, "Stop", V(long * 0.9, 3.4, short * 0.84), c * CFrame.new(0, 1.7, 0))
end

function make.barrels(m, s)
	local c, long, short = frameOfThing(s)
	local k = math.min(short / 3, 0.9)
	local n = math.max(1, math.floor(long / (3 * k) + 0.25))
	for i = 1, n do
		local x = if n == 1 then 0 else -long / 2 + 1.5 * k + (long - 3 * k) * (i - 1) / (n - 1)
		stand(m, "Barrel", c * CFrame.new(x, 0, jit(0.1)) * CFrame.Angles(0, rand(0, 6), 0), k * (if i == 2 then 0.92 else 1), true)
	end
	if long == short then
		stand(m, "Barrel", c * CFrame.new(long * 0.24, 0, -short * 0.24) * CFrame.Angles(0, 1, 0), 0.62, true)
	end
end

function make.wood(m, s)
	local c, long, short = backTo(s)
	if long < short then
		long, short = short, long
		c *= CFrame.Angles(0, rad(90), 0)
	end
	local k = math.min(short / 2.9, 0.92)
	local n = math.max(1, math.floor(long / (3.9 * k) + 0.4))
	local rows = math.max(1, math.floor((s.high - 0.3) / (2.05 * k) + 0.3))
	for y = 1, rows do
		for i = 1, n do
			local x = (i - (n + 1) / 2) * long / n
			stand(m, "Firewood", c * CFrame.new(x + jit(0.08), (y - 1) * 1.95 * k, 0) * CFrame.Angles(0, if (i + y) % 2 == 0 then rad(180) else 0, 0), k)
		end
	end
	for _, x in { -long / 2 + 0.12, long / 2 - 0.12 } do
		light(beam(m, "Stake", (c * CFrame.new(x, -0.3, -short / 2 + 0.2)).Position, (c * CFrame.new(x + jit(0.1), s.high + 0.5, -short / 2 + 0.2)).Position, 0.3, 0.3, "oakDark"))
	end
	wall(m, "Stop", V(long, s.high, short), c * CFrame.new(0, s.high / 2, 0))
end

function make.crates(m, s)
	local c, long, short = frameOfThing(s)
	local k = math.min(short / 4.2, 0.95)
	local n = math.max(1, math.floor(long / (4.5 * k) + 0.35))
	for i = 1, n do
		local x = if n == 1 then 0 else (i - (n + 1) / 2) * long / n
		stand(m, "Crate", c * CFrame.new(x, 0, 0) * CFrame.Angles(0, rad(jit(5)), 0), k)
	end
	stand(m, "Crate", c * CFrame.new(jit(long * 0.12), 2.6 * k, 0) * CFrame.Angles(0, rad(rand(8, 26)), 0), k * 0.92)
	wall(m, "Stop", V(long, math.min(s.high, 5 * k), short), c * CFrame.new(0, math.min(s.high, 5 * k) / 2, 0))
end

function make.trough(m, s)
	local c, long, short = frameOfThing(s)
	for _, z in { -1, 1 } do
		part(m, "Side", V(long, 1.3, 0.28), c * CFrame.new(0, 1.5, z * (short / 2 - 0.2)) * CFrame.Angles(rad(z * 9), 0, 0), "planks")
	end
	for _, x in { -1, 1 } do
		part(m, "End", V(0.3, 1.3, short - 0.2), c * CFrame.new(x * (long / 2 - 0.3), 1.45, 0), "planks")
		part(m, "Foot", V(0.5, 0.95, short), c * CFrame.new(x * (long / 2 - 1), 0.45, 0), "oakDark")
	end
	part(m, "Bottom", V(long - 0.4, 0.24, short - 0.5), c * CFrame.new(0, 0.95, 0), "planks")
	light(part(m, "Water", V(long - 0.7, 0.06, short - 0.62), c * CFrame.new(0, 1.72, 0), "water", Color3.fromRGB(24, 29, 30)))
end

function make.tub(m, s)
	local c = CFrame.new(s.x, G, s.z)
	local r = math.min(s.w, s.d) / 2 - 0.1
	drum(m, "Tub", c, r, s.high - 0.2, "planks")
	for _, y in { 0.5, s.high - 0.8 } do
		light(drum(m, "Hoop", c * CFrame.new(0, y, 0), r + 0.06, 0.2, "iron"))
	end
	light(drum(m, "Suds", c * CFrame.new(0, s.high - 0.24, 0), r - 0.2, 0.08, "water", Color3.fromRGB(38, 42, 42)))
	light(part(m, "Wash", V(1.6, 0.5, 1.1), c * CFrame.new(0.4, s.high - 0.12, 0.2) * CFrame.Angles(0.1, 0.6, 0.1), "linen", CLOTH[2]))
	light(beam(m, "Paddle", (c * CFrame.new(-0.9, 0.6, -0.4)).Position, (c * CFrame.new(-1.6, 5.2, -0.9)).Position, 0.22, 0.34, "oak"))
end

-- The dyers' vats: a high tub, and the last colour in it
local DYE = { Color3.fromRGB(26, 32, 48), Color3.fromRGB(62, 48, 24), Color3.fromRGB(34, 36, 34), Color3.fromRGB(44, 30, 26) }
local dyed = 0
function make.vat(m, s)
	local c = CFrame.new(s.x, G, s.z)
	local r = math.min(s.w, s.d) / 2 - 0.05
	dyed += 1
	drum(m, "Vat", c, r, s.high - 0.3, "planks", Color3.fromRGB(128, 112, 96))
	light(drum(m, "Rim", c * CFrame.new(0, s.high - 0.34, 0), r, 0.3, "oakDark"))
	for _, y in { 0.7, s.high - 1.3 } do
		light(drum(m, "Hoop", c * CFrame.new(0, y, 0), r + 0.07, 0.24, "iron"))
	end
	light(drum(m, "Dye", c * CFrame.new(0, s.high - 0.06, 0), r - 0.34, 0.06, "water", DYE[(dyed - 1) % #DYE + 1]))
	if dyed % 2 == 1 then
		light(beam(m, "Paddle", (c * CFrame.new(0.8, s.high - 1, -0.3)).Position, (c * CFrame.new(2.1, s.high + 3.6, 0.6)).Position, 0.26, 0.26, "oak"))
	else
		-- a length of cloth, half in, half out
		light(part(m, "Cloth", V(1.6, 2.9, 0.12), c * CFrame.new(0, s.high - 1.3, -r - 0.1) * CFrame.Angles(rad(-3), 0, 0), "linen", DYE[(dyed - 1) % #DYE + 1]:Lerp(CLOTH[1], 0.35)))
	end
end

--[[
	Washing: a line between two posts, and the cloth on it. It hangs over somebody's head and down to his ankles: it hides, and he walks
	through it (Controllers/LinenController moves every part with the tag, for whoever goes by).
]]
local function cloth(parent: Instance, name: string, at: CFrame, wide: number, high: number, deep: number, tint: Color3, back: boolean): BasePart
	local kit = assets:FindFirstChild("BodyKit")
	local source = kit and kit:FindFirstChild("cloak")
	local p: BasePart
	if source and source:IsA("MeshPart") then
		p = source:Clone()
		p.Name = name
		p.Size = V(wide, high, deep)
		p.Anchored = true
		p.Material, p.MaterialVariant, p.Color = Enum.Material.Fabric, "TLK_OldLinen", tint
		if p:IsA("MeshPart") then
			p.TextureID = ""
		end
		for _, d in p:GetChildren() do
			d:Destroy()
		end
		p.Parent = parent
	else
		p = part(parent, name, V(wide, high, 0.12), CFrame.new(), "linen", tint)
	end
	light(p)
	p.CastShadow = true
	p.CFrame = at * CFrame.new(0, -high / 2, 0) * CFrame.Angles(0, if back then rad(180) else 0, 0)
	CollectionService:AddTag(p, "TLK_Sheet")
	return p
end

function make.sheet(m, s)
	local c, long = frameOfThing(s)
	for _, x in { -1, 1 } do
		light(beam(m, "Post", (c * CFrame.new(x * (long / 2 + 0.2), -0.4, 0)).Position, (c * CFrame.new(x * (long / 2 + 0.3), 8.2, jit(0.2))).Position, 0.36, 0.36, "oakDark"))
	end
	-- the line sags a little
	local a, b = c * CFrame.new(-long / 2 - 0.25, 7.54, 0), c * CFrame.new(long / 2 + 0.25, 7.54, 0)
	local mid = c * CFrame.new(0, 7.42, 0)
	light(pole(m, "Line", a.Position, mid.Position, 0.06, "burlap"))
	light(pole(m, "Line", mid.Position, b.Position, 0.06, "burlap"))
	local n = math.max(1, math.floor(long / 5.4 + 0.5))
	for i = 1, n do
		local wide = long / n - 0.3
		local x = (i - (n + 1) / 2) * long / n
		cloth(m, "Sheet", c * CFrame.new(x, 7.5, 0) * CFrame.Angles(0, rad(jit(2.4)), 0), wide, rand(6.2, 6.8), rand(0.7, 1.1), pick(CLOTH), i % 2 == 0)
	end
end

function make.stall(m, s)
	local c, long, deep = backTo(s)
	-- four posts, a counter to the lane, boards at the back, and what is left of its roof
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			beam(m, "Post", (c * CFrame.new(x * (long / 2 - 0.25), -0.3, z * (deep / 2 - 0.25))).Position, (c * CFrame.new(x * (long / 2 - 0.25), if z > 0 then 8.4 else 7.2, z * (deep / 2 - 0.25))).Position, 0.42, 0.42, "oakDark")
		end
		light(beam(m, "Rail", (c * CFrame.new(x * (long / 2 - 0.25), 7.15, -deep / 2 + 0.2)).Position, (c * CFrame.new(x * (long / 2 - 0.25), 8.3, deep / 2 - 0.2)).Position, 0.3, 0.3, "oakDark"))
	end
	part(m, "Counter", V(long - 0.2, 0.26, 1.7), c * CFrame.new(0, 3.1, -deep / 2 + 0.85), "planks"):SetAttribute("Counter", true)
	part(m, "Front", V(long - 0.5, 2.7, 0.2), c * CFrame.new(0, 1.5, -deep / 2 + 0.3), "planks", Color3.fromRGB(112, 98, 84))
	for i = 0, 2 do
		if i ~= 1 or chance(0.5) then
			part(m, "Back", V(long - 0.5, 1.5, 0.18), c * CFrame.new(0, 1.2 + i * 1.8, deep / 2 - 0.2), "planks", Color3.fromRGB(104, 92, 80))
		end
	end
	light(beam(m, "Rail", (c * CFrame.new(-long / 2 + 0.1, 7.2, -deep / 2 + 0.22)).Position, (c * CFrame.new(long / 2 - 0.1, 7.2, -deep / 2 + 0.22)).Position, 0.24, 0.3, "oakDark"))
	-- its cloth: once striped, now one grey; a third of it hangs down torn
	local pitch = math.atan2(1.2, deep - 0.4)
	local gone = rng:NextInteger(1, 3)
	for i = 1, 3 do
		local wide = long / 3
		local x = (i - 2) * wide
		if i ~= gone then
			light(part(m, "Awning", V(wide + 0.02, 0.1, deep / math.cos(pitch) + 1), c * CFrame.new(x, 7.82, -0.35) * CFrame.Angles(-pitch, 0, 0), "burlap", if i % 2 == 0 then Color3.fromRGB(118, 110, 98) else Color3.fromRGB(94, 88, 80)))
		else
			light(part(m, "Torn", V(wide * 0.8, 2.9, 0.1), c * CFrame.new(x, 5.8, -deep / 2 + 0.12) * CFrame.Angles(rad(5), 0, rad(jit(7))), "burlap", Color3.fromRGB(104, 97, 86)))
		end
	end
	if chance(0.6) then
		stand(m, "BreadBasket", c * CFrame.new(rand(-long * 0.3, -long * 0.15), 3.24, -deep / 2 + 0.85) * CFrame.Angles(0, rand(0, 3), 0), 0.8)
	end
	if chance(0.7) then
		stand(m, "Sacks", c * CFrame.new(long * 0.2, 0, deep * 0.12) * CFrame.Angles(0, rand(0, 3), 0), 0.6)
	end
end

function make.well(m, s)
	local c = CFrame.new(s.x, G, s.z)
	local r = H.Well.r
	-- a ring of stones, worn; dark water a man's height down
	local n = 14
	for row = 0, 1 do
		for i = 0, n - 1 do
			local a = (i + row * 0.5) / n * 2 * math.pi
			local at = c * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.72 + row * 1.3, -(r - 0.42))
			part(m, "Ring", V(2 * math.pi * (r - 0.1) / n + 0.06, 1.34, 0.86 + jit(0.06)), at * CFrame.Angles(0, rad(jit(2)), 0), "stone", Color3.fromRGB(110, 106, 100))
		end
	end
	for i = 0, n - 1 do
		local a = i / n * 2 * math.pi
		part(m, "Rim", V(2 * math.pi * r / n + 0.05, 0.36, 1.1), c * CFrame.Angles(0, a, 0) * CFrame.new(0, 2.82 + (i % 2) * 0.04, -(r - 0.5)), "stone", Color3.fromRGB(122, 118, 111))
	end
	light(drum(m, "Dark", c * CFrame.new(0, 0.04, 0), r - 0.7, 0.1, "dark"))
	wall(m, "Stop", V(3.4, 2.9, 3.4), c * CFrame.new(0, 1.45, 0))
	-- two posts, a roller, a rope with a pail, a small roof
	local f = c * CFrame.Angles(0, rad(40), 0)
	for _, x in { -1, 1 } do
		light(beam(m, "Post", (f * CFrame.new(x * (r - 0.4), 2.6, 0)).Position, (f * CFrame.new(x * (r - 0.4), 9.75, 0)).Position, 0.44, 0.44, "oakDark"))
	end
	light(pole(m, "Roller", (f * CFrame.new(-r + 0.3, 6.2, 0)).Position, (f * CFrame.new(r - 0.3, 6.2, 0)).Position, 0.3, "oak"))
	light(pole(m, "Rope", (f * CFrame.new(0.3, 6, -0.3)).Position, (f * CFrame.new(0.3, 1.2, -0.3)).Position, 0.07, "burlap"))
	light(drum(m, "Pail", f * CFrame.new(1.6, 3, 1.5), 0.55, 1, "planks"))
	for _, z in { -1, 1 } do
		light(part(m, "Roof", V(r * 2 + 1 + z * 0.05, 0.3, 2.9), f * CFrame.new(0, 9.1, z * 1.05) * CFrame.Angles(rad(z * 40), 0, 0), "shingles", Color3.fromRGB(110, 106, 102)))
	end
end

function make.oven(m, s)
	local c, long, deep = backTo(s)
	c, long, deep = CFrame.new(s.x, G, s.z) * CFrame.Angles(0, rad(-90), 0), s.d, s.w
	part(m, "Base", V(long, 2.9, deep), c * CFrame.new(0, 1.45, 0), "rubble")
	part(m, "Shelf", V(long + 0.4, 0.4, deep + 0.4), c * CFrame.new(0, 3, 0), "stone", Color3.fromRGB(96, 92, 87))
	egg(m, "Dome", V(long - 0.3, 7.6, deep - 1), c * CFrame.new(0, 3.1, 0.4), "daub", Color3.fromRGB(120, 106, 90))
	light(part(m, "Mouth", V(2.3, 1.7, 0.4), c * CFrame.new(0, 4, -deep / 2 + 0.75), "dark"))
	for _, x in { -1, 1 } do
		light(part(m, "Cheek", V(0.5, 2.1, 0.9), c * CFrame.new(x * 1.4, 4.1, -deep / 2 + 0.8), "stone"))
	end
	light(part(m, "Lintel", V(3.5, 0.5, 0.95), c * CFrame.new(0, 5.3, -deep / 2 + 0.8), "stone"))
	light(drum(m, "Flue", c * CFrame.new(0.4, 6, 1.2), 0.6, 2.2, "rubble"))
	light(beam(m, "Peel", (c * CFrame.new(-long / 2 - 0.1, 0.2, -1.6)).Position, (c * CFrame.new(-long / 2 + 0.6, 7.4, -0.4)).Position, 0.2, 0.2, "oak"))
end

function make.hens(m, s)
	local c, long, deep = backTo(s)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			beam(m, "Leg", (c * CFrame.new(x * (long / 2 - 0.4), -0.2, z * (deep / 2 - 0.6))).Position, (c * CFrame.new(x * (long / 2 - 0.4), 1.6, z * (deep / 2 - 0.6))).Position, 0.5, 0.5, "oakDark")
		end
	end
	part(m, "House", V(long - 0.4, 3.6, deep - 0.8), c * CFrame.new(0, 3.2, 0), "planks", Color3.fromRGB(112, 98, 84))
	light(part(m, "Hole", V(1.3, 1.5, 0.1), c * CFrame.new(-long * 0.2, 2.6, -deep / 2 + 0.38), "dark"))
	light(part(m, "Hatch", V(1.5, 1.7, 0.14), c * CFrame.new(-long * 0.2 + 1.5, 2.7, -deep / 2 + 0.28), "planks"))
	light(beam(m, "Plank", (c * CFrame.new(-long * 0.2, 1.7, -deep / 2 + 0.3)).Position, (c * CFrame.new(-long * 0.2 - 2.6, 0.1, -deep / 2 + 0.1)).Position, 1, 0.16, "planks"))
	for _, z in { -1, 1 } do
		light(part(m, "Roof", V(long + 0.3 + z * 0.05, 0.3, deep / 2 + 0.9), c * CFrame.new(0, 5.85, z * (deep / 4 + 0.05)) * CFrame.Angles(rad(z * 28), 0, 0), "shingles", Color3.fromRGB(110, 106, 102)))
	end
	wall(m, "Stop", V(long, 6.6, deep), c * CFrame.new(0, 3.3, 0))
	-- feathers and straw are all that is left
	for i = 1, 7 do
		light(part(m, "Straw", V(rand(0.8, 1.6), 0.08, 0.2), c * CFrame.new(rand(-long / 2, long / 2), 0.02 + i * 0.02, -deep / 2 - rand(0, 1.6)) * CFrame.Angles(0, rand(0, 3), 0), "hay", Color3.fromRGB(150, 138, 108)))
	end
end

function make.shed(m, s)
	local c, long, deep = backTo(s)
	for _, z in { -1, 1 } do
		part(m, "Wall", V(long, 7.4, 0.4), c * CFrame.new(0, 3.7, z * (deep / 2 - 0.2)), "planks", Color3.fromRGB(110, 97, 84))
	end
	for _, x in { -1, 1 } do
		part(m, "Wall", V(0.4, 7.4, deep - 0.8), c * CFrame.new(x * (long / 2 - 0.2), 3.7, 0), "planks", Color3.fromRGB(104, 92, 80))
		for _, z in { -1, 1 } do
			light(beam(m, "Post", (c * CFrame.new(x * (long / 2 - 0.1), -0.2, z * (deep / 2 - 0.1))).Position, (c * CFrame.new(x * (long / 2 - 0.1), 7.8, z * (deep / 2 - 0.1))).Position, 0.6, 0.6, "oakDark"))
		end
	end
	light(part(m, "Door", V(3.4, 6.2, 0.2), c * CFrame.new(-long * 0.16, 3.1, -deep / 2 - 0.1), "planks", Color3.fromRGB(92, 80, 68)))
	light(part(m, "Bar", V(4.4, 0.5, 0.2), c * CFrame.new(-long * 0.16, 3.4, -deep / 2 - 0.28) * CFrame.Angles(0, 0, rad(3)), "oakDark"))
	part(m, "Roof", V(long + 1, 0.4, deep + 1.6), c * CFrame.new(0, 8.2, -0.1) * CFrame.Angles(rad(-11), 0, 0), "shingles", Color3.fromRGB(110, 106, 102))
end

function make.bench(m, s)
	local c, long, deep = frameOfThing(s)
	part(m, "Seat", V(long, 0.26, deep - 0.1), c * CFrame.new(0, s.high - 0.13, 0), "planks", Color3.fromRGB(118, 104, 90))
	for _, x in { -1, 1 } do
		part(m, "Leg", V(0.36, s.high - 0.26, deep - 0.4), c * CFrame.new(x * (long / 2 - 0.7), (s.high - 0.26) / 2, 0), "oakDark")
	end
end

-- The end of the Long Row: a whole front has come down across it.
function make.fallen(m, s)
	local c = CFrame.new(s.x, G, s.z)
	local long, wide = s.w, s.d -- along the lane, across it
	wall(m, "Stop", V(long - 1, 22, wide + 0.4), c * CFrame.new(0.8, 11, 0)).CanQuery = false
	local tint = WASH[3]
	-- the wall itself lies over the rest, broken in two
	for i, z in { -wide * 0.24, wide * 0.27 } do
		local g = c * CFrame.new(0.4, 2.5 + i * 0.4, z) * CFrame.Angles(0, rad(jit(7)), rad(if i == 1 then 47 else 39))
		part(m, "Front", V(8.6, 0.6, wide * 0.46), g, "daub", tint)
		for k = -1, 1 do
			light(part(m, "Timber", V(9 + k * 0.1, 0.4 + k * 0.05, 0.7), g * CFrame.new(0.2, 0.46, k * wide * 0.17), "oakDark"))
		end
		light(part(m, "Timber", V(0.7, 0.5, wide * 0.44), g * CFrame.new(1.4, 0.52, 0), "oakDark"))
	end
	part(m, "Slab", V(5.4, 0.5, wide * 0.7), c * CFrame.new(2.2, 6.6, 0.4) * CFrame.Angles(rad(6), rad(4), rad(24)), "shingles", Color3.fromRGB(110, 106, 102))
	for _ = 1, 9 do
		local z = rand(-wide / 2 + 0.6, wide / 2 - 0.6)
		light(beam(m, "Broken", (c * CFrame.new(rand(-long / 2 + 0.4, 0), rand(0.1, 1), z)).Position, (c * CFrame.new(rand(0.5, 3), rand(5, 9.4), z + jit(2.4))).Position, 0.55, 0.6, pick({ "oakDark", "oak", "charred" })))
	end
	for i = 1, 11 do
		local z = -wide / 2 + (i - 0.5) * wide / 11
		piece("WorksKit", "Boulder_" .. (i % 4 + 1), c * CFrame.new(-long / 2 + rand(0.7, 1.8), -0.2, z) * CFrame.Angles(0, rand(0, 6), 0), m, rand(0.9, 1.5), true)
	end
	for _ = 1, 8 do
		light(part(m, "Shard", V(rand(0.8, 1.9), 0.3, rand(0.6, 1.4)), c * CFrame.new(rand(-long / 2, -long / 2 + 1.6), rand(0.1, 0.5), rand(-wide / 2 + 0.5, wide / 2 - 0.5)) * CFrame.Angles(jit(0.4), rand(0, 6), jit(0.4)), "daub", tint))
	end
end

--[[
	The pole on the square: in the summer before the war they had danced round it. The watchman has laid the rope of the gate over its
	top, for from there one sees every bell.
]]
function make.post(m, s)
	local c = CFrame.new(s.x, G, s.z)
	local high = H.Mast.High
	drum(m, "Foot", c * CFrame.new(0, -0.2, 0), 1.15, 1.1, "stone")
	for i = 0, 3 do
		local a = rad(45 + 90 * i)
		light(beam(m, "Wedge", (c * CFrame.new(math.cos(a) * 1.05, 0.7, math.sin(a) * 1.05)).Position, (c * CFrame.new(math.cos(a) * 0.4, 3, math.sin(a) * 0.4)).Position, 0.34, 0.44, "oakDark"))
	end
	pole(m, "Mast", (c * CFrame.new(0, 0.6, 0)).Position, (c * CFrame.new(0, high * 0.55, 0)).Position, 0.52, "oak", Color3.fromRGB(140, 126, 112))
	pole(m, "Mast", (c * CFrame.new(0, high * 0.55 - 0.4, 0)).Position, (c * CFrame.new(0, high, 0)).Position, 0.38, "oak", Color3.fromRGB(132, 118, 104))
	for _, y in { 4.6, high * 0.55, high - 1.2 } do
		light(drum(m, "Hoop", c * CFrame.new(0, y, 0), 0.6, 0.34, "iron"))
	end
	-- the wreath, forty years dry, and its ribbons
	for i = 0, 11 do
		local a = i / 12 * 2 * math.pi
		light(part(m, "Wreath", V(1.3, 0.5, 0.55), c * CFrame.new(math.cos(a) * 2.1, high - 2.6 + jit(0.12), math.sin(a) * 2.1) * CFrame.Angles(jit(0.2), -a + rad(90), jit(0.2)), "hay", Color3.fromRGB(116, 104, 78)))
	end
	for i = 0, 3 do
		local a = i / 4 * 2 * math.pi + 0.4
		light(pole(m, "Cord", (c * CFrame.new(0, high - 0.8, 0)).Position, (c * CFrame.new(math.cos(a) * 2.1, high - 2.5, math.sin(a) * 2.1)).Position, 0.05, "burlap"))
	end
	for i = 0, 8 do
		local a = i / 9 * 2 * math.pi + 0.2
		local long = rand(6, 15)
		local top = V(math.cos(a) * 2.2, high - 2.8, math.sin(a) * 2.2)
		local foot = V(math.cos(a) * rand(1.2, 2.9), high - 2.8 - long, math.sin(a) * rand(1.2, 2.9))
		local r = light(beam(m, "Ribbon", (c * CFrame.new(top)).Position, (c * CFrame.new(foot)).Position, 0.34, 0.05, "linen"))
		r.Color = pick({ Color3.fromRGB(120, 114, 104), Color3.fromRGB(104, 100, 98), Color3.fromRGB(116, 104, 88) })
	end
end

function make.winch() end -- (stands with the ropes: `works`)
function make.stones() end -- (lie there already: the castle's own tower has lost them)

local function things()
	local f = section("Things")
	rng = Random.new(75)
	dyed = 0
	local n = 0
	for _, s in H.Solids do
		if s.what ~= "table" and s.what ~= "bed" and s.what ~= "hearth" then
			local maker = make[s.what]
			if maker then
				if s.what ~= "winch" then
					maker(model(f, s.what), s)
					n += 1
				end
			else
				warn("[Rows] nothing makes a " .. s.what)
			end
		end
	end
	say(("things: %d of them, %d parts"):format(n, #f:GetDescendants()))
end

--==========================================================================
-- WORKS: the bells, the ropes, the winch, the old woman's door
--==========================================================================
-- A rope through these points: each stretch hangs a little. The feast's pennants are on it still, all of one grey.
local function rope(parent: Instance, name: string, points: { Vector3 }, sag: number, pennants: boolean): Model
	local m = model(parent, name)
	local count = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local far = (b - a).Magnitude
		local n = if far < 12 then 1 else math.clamp(math.floor(far / 16 + 0.5), 2, 9)
		local down = if far < 12 then 0 else sag * math.min(1, far / 90)
		local last = a
		for k = 1, n do
			local t = k / n
			local at = a:Lerp(b, t) - V(0, 4 * down * t * (1 - t), 0)
			light(pole(m, "Rope", last, at, 0.11, "burlap", Color3.fromRGB(134, 124, 106)))
			if pennants and far > 30 then
				local along = (at - last).Unit
				for j = 1, 2 do
					count += 1
					local p = last:Lerp(at, (j - 0.5) / 2)
					local flat = CFrame.lookAt(p, p + V(along.Z, 0, -along.X))
					local flag = light(part(m, "Pennant", V(0.8, 1.5, 0.05), flat * CFrame.new(0, -0.75, 0) * CFrame.Angles(rad(jit(16)), 0, rad(jit(6))), "linen"))
					flag.Color = pick({ Color3.fromRGB(116, 110, 100), Color3.fromRGB(98, 94, 90), Color3.fromRGB(108, 98, 84) })
				end
			end
			last = at
		end
	end
	return m
end

-- how high the roofs are under a point (what is built already): a plumb line let down on every board of them
local function roofUnder(at: Vector3): number
	local top = G
	local from = V(at.X, 90, at.Z)
	for _, name in { "Fronts", "Houses" } do
		local f = root:FindFirstChild(name)
		if f then
			for _, p in f:GetDescendants() do
				if p:IsA("BasePart") and p.Transparency < 1 and p.Position.Y > 12 and (p.Position - at).Magnitude < 60 then
					local o, d = p.CFrame:PointToObjectSpace(from), p.CFrame:VectorToObjectSpace(V(0, -1, 0))
					local h = p.Size / 2
					local near, far = -math.huge, math.huge
					for _, axis in { "X", "Y", "Z" } do
						local a, b, c = (o :: any)[axis], (d :: any)[axis], (h :: any)[axis]
						if math.abs(b) < 1e-6 then
							if math.abs(a) > c then
								near = math.huge
							end
						else
							local t0, t1 = (-c - a) / b, (c - a) / b
							near, far = math.max(near, math.min(t0, t1)), math.min(far, math.max(t0, t1))
						end
					end
					if near <= far and near < math.huge then
						top = math.max(top, 90 - near)
					end
				end
			end
		end
	end
	return top
end

local function fork(m: Instance, at: Vector3, top: number)
	-- an iron crutch on the ridge that carries the rope
	light(beam(m, "Crutch", V(at.X, top - 1.6, at.Z), V(at.X, at.Y - 0.5, at.Z), 0.3, 0.3, "ironDark"))
	light(beam(m, "Crutch", V(at.X, at.Y - 0.6, at.Z), at + V(0.5, 0.3, 0), 0.2, 0.2, "ironDark"))
	light(beam(m, "Crutch", V(at.X, at.Y - 0.6, at.Z), at + V(-0.5, 0.3, 0), 0.2, 0.2, "ironDark"))
end

local function works()
	local f = section("Works")
	rng = Random.new(76)
	local bells = folder(f, "Bells")
	local mastTop = V(H.Mast.x, G + H.Mast.High - 0.4, H.Mast.z)

	-- THE BELLS: each on an arm that comes out of the house over her head
	for _, b in H.Bells do
		local out = H.out(b.out)
		local wallAt = V(b.x, 0, b.z)
		local mouth = G + H.Bell.High
		local k = 0.6 -- of the supper bell
		local high = 2.5 * k
		local hang = wallAt + out * H.Bell.Out + V(0, mouth + high, 0) -- where it hangs from
		local face = CFrame.lookAt(hang, hang + out)
		local m = model(bells, b.id)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		light(beam(m, "Arm", wallAt + V(0, mouth + high + 0.36, 0) - out * 0.2, hang + V(0, 0.36, 0) + out * 0.6, 0.5, 0.5, "oakDark"))
		light(beam(m, "Brace", wallAt + V(0, mouth + high - 1.5, 0), hang + V(0, 0.2, 0) - out * 0.7, 0.34, 0.34, "oakDark"))
		local toll = model(m, "Toll")
		local swing = folder(toll, "Swing")
		local bronze = piece("WorksKit", "SupperBell_Bronze", face, swing, k)
		if bronze then
			-- (by its box: its crown on the pin)
			bronze.CFrame = CFrame.new(hang - V(0, high / 2, 0)) * face.Rotation
			bronze.CastShadow = true
		end
		local clapper = folder(toll, "Clapper")
		light(pole(clapper, "Tongue", hang - V(0, 0.3, 0), hang - V(0, high + 0.1, 0), 0.05, "ironDark"))
		local knob = light(egg(clapper, "Knob", V(0.34, 0.34, 0.34), CFrame.new(hang - V(0, high + 0.12, 0)), "ironDark"))
		knob.CastShadow = false
		toll:SetAttribute("Fixture", "bell")
		toll:SetAttribute("Hinge", CFrame.lookAt(hang, hang + V(out.Z, 0, -out.X))) -- (Z along the pin: it swings out and in)
		CollectionService:AddTag(toll, "TLK_Fixture")
		-- the rag that is tied round its tongue: not to be seen until it is there (Controllers/RowsController, attribute `Tied`)
		local rag = folder(m, "Rag")
		for i, r in { { 0.62, 0.5 }, { 0.5, 0.62 } } do
			local w = light(part(rag, "Rag", V(r[1], 0.5, r[2]), CFrame.new(hang - V(0, high + 0.02 + i * 0.06, 0)) * CFrame.Angles(0, i * 0.8, 0.1), "linen"))
			w.Transparency = 1
		end
		for i, s in { -1, 1 } do
			local tail = light(part(rag, "Rag", V(0.2, 0.9 + i * 0.2, 0.05), CFrame.new(hang - V(s * 0.12, high + 0.7, 0)) * face.Rotation * CFrame.Angles(0, 0, rad(s * 9)), "linen"))
			tail.Transparency = 1
		end
		m:SetAttribute("Tied", false)
		m:SetAttribute("Mouth", V(hang.X, mouth, hang.Z))

		-- ITS ROPE: up the front of the house, over the ridge, and away to the mast
		local lip = 5 -- so far out its eave reaches
		while lip > 0 and roofUnder(wallAt + out * lip) < mouth + 6 do
			lip -= 0.1
		end
		local eave = wallAt + out * (lip + 0.5)
		eave = V(eave.X, roofUnder(wallAt + out * lip) + 0.4, eave.Z)
		local ridge, top = wallAt, G
		for back = 0, 16, 0.5 do
			local y = roofUnder(wallAt - out * back)
			if y > top then
				ridge, top = wallAt - out * back, y
			end
		end
		ridge = V(ridge.X, top + 2.2, ridge.Z)
		for k = 1, 9 do -- (it lies on nothing between the eave and the ridge)
			local at = eave:Lerp(ridge, k / 10)
			local under = roofUnder(at) + 0.3
			if at.Y < under then
				ridge += V(0, (under - at.Y) * 10 / k, 0)
			end
		end
		fork(m, ridge, top)
		rope(f, "Rope_" .. b.id, { hang + out * 0.4 + V(0, 0.6, 0), eave, ridge, mastTop }, 3, true)
	end

	-- THE WINCH, and the shed over it
	local w = H.Winch.At
	local r = H.room("winch_shed")
	local shed = model(f, "WinchShed")
	local cx, cz = (r.X0 + r.X1) / 2, (r.Z0 + r.Z1) / 2
	local lx, lz = r.X1 - r.X0, r.Z1 - r.Z0
	for _, z in { r.Z0 - 0.2, r.Z1 + 0.2 } do
		part(shed, "Wall", V(lx, 9.6, 0.4), CFrame.new(cx, G + 4.8, z), "planks", Color3.fromRGB(110, 97, 84))
	end
	part(shed, "Wall", V(0.4, 9.6, lz + 0.8), CFrame.new(r.X1 + 0.2, G + 4.8, cz), "planks", Color3.fromRGB(104, 92, 80))
	for _, z in { r.Z0, r.Z1 } do
		beam(shed, "Post", V(r.X0 + 0.3, G - 0.3, z), V(r.X0 + 0.3, G + 10.2, z), 0.7, 0.7, "oakDark")
	end
	beam(shed, "Lintel", V(r.X0 + 0.3, G + 10, r.Z0 - 0.4), V(r.X0 + 0.3, G + 10, r.Z1 + 0.4), 0.8, 0.8, "oakDark")
	part(shed, "Roof", V(lx + 2.6, 0.45, lz + 1.6), CFrame.new(cx - 0.6, G + 11, cz) * CFrame.Angles(0, 0, rad(10)), "shingles", Color3.fromRGB(110, 106, 102))
	wall(shed, "Stop", V(lx + 1, 20, lz + 1), CFrame.new(cx, G + 21.6, cz)).CanQuery = false

	local winch = model(f, "Winch")
	winch.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local spot
	for _, s in H.Solids do
		if s.what == "winch" then
			spot = s
		end
	end
	local k = 0.45
	local foot = CFrame.new(spot.x, G, spot.z) * CFrame.Angles(0, rad(90), 0)
	piece("RuinKit", "WinchFrame_Wood", foot, winch, k, true)
	piece("RuinKit", "WinchFrame_Iron", foot, winch, k)
	local axle = foot * CFrame.new(0, 6.4 * k, 0)
	local turns = folder(winch, "Drum")
	for _, name in { "WinchDrum_Wood", "WinchDrum_Rope", "WinchDrum_Iron", "WinchCrank_Iron", "WinchCrank_Wood" } do
		piece("RuinKit", name, axle, turns, k)
	end
	winch:SetAttribute("Axle", axle) -- (Controllers/RowsController turns what is in `Drum` about its X)
	winch:SetAttribute("Turns", 0)
	wall(winch, "Stop", V(spot.w, 4.4, spot.d), CFrame.new(spot.x, G + 2.2, spot.z))

	-- THE ROPES OF THE GATE: from the mast along the Gate Row to a post beside the winch, down to its drum; and from there over the lane
	-- into the wall over the gate
	local head = V(r.X0 + 0.6, G + 27, r.Z1 + 1)
	beam(f, "RopePost", V(head.X, G - 0.4, head.Z), V(head.X, head.Y + 0.6, head.Z), 0.8, 0.8, "oakDark")
	light(beam(f, "RopeArm", head + V(-1.6, 0, 0), head + V(1.6, 0, 0), 0.4, 0.5, "oakDark"))
	rope(f, "Rope_gate", { mastTop, head }, 3.4, true)
	rope(f, "Rope_winch", { head, V(head.X + 2.6, G + 11.6, w.Z), V(spot.x, axle.Y + 0.9, w.Z) }, 0, false)
	rope(f, "Rope_wall", { head, V(153, G + 34, H.Gate.Z + 5) }, 2.4, false)

	-- THE OLD WOMAN'S DOOR: a low one, in the wall of the square; behind it a passage that is only dark
	local d = H.Woman.Door
	local W, L = frameOf("W", d.x + 0.5, d.z - 2.6, d.z + 2.6)
	local m = model(f, "SmallDoor")
	local tint = WASH[4]
	local x0, x1 = L / 2 - d.Wide / 2, L / 2 + d.Wide / 2
	pierced(m, W, L, 12.6, 1, { { x0 = x0, x1 = x1, y0 = 0, y1 = d.High } }, tint)
	timber(m, W, 0.1, 12.2, L - 0.1, 12.2, 0, 0.8)
	light(part(m, "Step", V(d.Wide + 0.8, 0.4, 1.2), W * CFrame.new(L / 2, 0.1, -0.5), "stone", Color3.fromRGB(86, 83, 78)))
	-- the passage: two walls, a roof, and its end
	for _, x in { x0 - 0.3, x1 + 0.3 } do
		part(m, "Passage", V(0.6, d.High + 1, 6), W * CFrame.new(x, (d.High + 1) / 2, 4), "soot")
	end
	part(m, "Passage", V(d.Wide + 1.2, 0.6, 6), W * CFrame.new(L / 2, d.High + 0.6, 4), "soot")
	part(m, "Passage", V(d.Wide + 1.2, d.High + 1, 0.6), W * CFrame.new(L / 2, (d.High + 1) / 2, 7.2), "soot")
	light(part(m, "Dark", V(d.Wide, d.High, 0.2), W * CFrame.new(L / 2, d.High / 2, 6.7), "dark"))
	part(m, "Roof", V(L + 0.4, 0.5, 3.2), W * CFrame.new(L / 2, 13.4, 0.9) * CFrame.Angles(rad(30), 0, 0), "shingles", Color3.fromRGB(112, 108, 104))
	leafOf(m, "Leaf", W, x0, x1, 0.02, d.High, 0.5, true)
	-- (she goes through it and nobody after her: whoever slipped in would be shut up in there)
	wall(m, "Stop", V(d.Wide, d.High, 0.4), W * CFrame.new(L / 2, d.High / 2, 0.9)).CanQuery = false

	say(("works: three bells, the mast's ropes, the winch, the small door, %d parts"):format(#f:GetDescendants()))
end

--==========================================================================
-- MARKS: the words, the toy, the loaf, the pictures, the dark
--==========================================================================
local function marks()
	local f = section("Marks")
	rng = Random.new(77)
	local function mark(name: string, at: CFrame | Vector3): BasePart
		return unseen(f, name, at)
	end
	-- THE RULE, on the garden wall beside the mouth of the street, as high as a child reaches
	local ChalkHand = fresh(ReplicatedStorage.Shared.World.ChalkHand)
	local board = CFrame.new(H.Chalk.At) * CFrame.Angles(0, rad(H.Chalk.face + 180), 0) -- it looks into the wall
	local chalk = model(f, "Chalk")
	local written = ChalkHand.board({ "Do not wake them.", "No light. Crouch." }, "rattle", 0.66, 6)
	for _, p in ChalkHand.plates(board, written.lines, 0.085, Random.new(5)) do
		local s = light(part(chalk, "Stroke", V(p.long, p.wide, 0.04), p.cframe, "linen", ChalkHand.COLOR))
		s.Material, s.MaterialVariant, s.Color = ChalkHand.MATERIAL, "", ChalkHand.COLOR
		s.CastShadow = false
	end
	mark("Rule", board * CFrame.new(0, 0, 1))

	-- THE LETTERS lie where they were read last
	local letters = folder(f, "Letters")
	local function sheet(name: string, at: CFrame)
		local p = light(part(letters, name, V(1.2, 0.05, 1.5), at, "linen"))
		p.Transparency = 1 -- (Trial/Read lays the page on it)
		p.CanQuery = false
	end
	local t, w = nil, H.window(H.First.house)
	for _, s in H.Solids do
		if s.what == "table" and math.abs(s.x - w.x) < 3 and math.abs(s.z - w.z) < 4 then
			t = s
		end
	end
	sheet("Anne", CFrame.new(t.x + 0.2, F + 2.72, t.z) * CFrame.Angles(0, rad(170), 0))
	local mast = H.Mast
	-- nailed to the pole, at the height of the eyes, to whoever comes from the west
	sheet("Mast", CFrame.new(mast.x - 0.62, G + 4.6, mast.z) * CFrame.Angles(0, 0, rad(90)))
	sheet("Stall", CFrame.new(24 - 1.1, G + 3.26, -1618.6) * CFrame.Angles(0, rad(84), 0))

	-- THE TOY and THE LOAF, on the step of the house of the boy's family
	mark("Toy", H.Toy.At)
	mark("Loaf", H.Loaf)
	local home = model(f, "HomeStep")
	part(home, "Step", V(2.4, 0.62, 13.4), CFrame.new(32.9, G + 0.26, -1608.4), "stone", Color3.fromRGB(94, 90, 85))

	-- four pictures of the child's album: a picture looks the way its mark does
	mark("picture_a", CFrame.lookAt(V(-14.4, G + 3.4, -1563), V(-11, G + 3.2, -1571)))
	mark("picture_b", CFrame.lookAt(V(-104.6, G + 1.4, -1621.6), V(-108, G + 2, -1626)))
	mark("picture_c", CFrame.lookAt(V(112.6, G + 1.4, -1661.4), V(104, G + 1.8, -1668)))
	mark("picture_d", CFrame.lookAt(V(-82, G + 1.4, -1699), V(-78, G + 1.6, -1692)))

	-- THE LIGHT OF THE PLACE
	local B = H.Box
	local zone = unseen(f, "Zone", CFrame.new((B.X0 + B.X1) / 2, 40, (B.Z0 + B.Z1) / 2))
	zone.Size = V(B.X1 - B.X0, 100, B.Z1 - B.Z0)
	zone:SetAttribute("Profile", H.LightProfile)
	zone:SetAttribute("Priority", 2)
	CollectionService:AddTag(zone, "TLK_LightZone")
	say(("marks: the rule in %d strokes, three letters, four pictures"):format(#chalk:GetChildren()))
end

--==========================================================================
local ORDER = { "shelf", "ground", "fronts", "yards", "houses", "things", "works", "marks" }
local PARTS: { [string]: () -> () } = {
	shelf = shelf,
	ground = ground,
	fronts = fronts,
	yards = yards,
	houses = houses,
	things = things,
	works = works,
	marks = marks,
}

return function(what: string?): string
	table.clear(said)
	reckonTaken()
	local wanted = what or "all"
	for _, name in ORDER do
		if wanted == "all" or (" " .. wanted .. " "):find(" " .. name .. " ", 1, true) then
			PARTS[name]()
		end
	end
	pcall(function()
		ChangeHistoryService:SetWaypoint("BuildRows " .. wanted)
	end)
	return table.concat(said, "\n")
end
