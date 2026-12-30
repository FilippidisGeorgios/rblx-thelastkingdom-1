--[[
	BuildTombs.luau (2026-12-27)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(bundle.__Tools.BuildTombs.Source)()("earth" | "kit" | "stairs" | "things")
	       (each part is safe to run again; "earth" first. "kit" once: it brings the models in and keeps them)

	Area 4 made again: the Catacombs dug in REAL earth. The old ones (tools/BuildCatacombs) were blocks with a picture of sand on
	them; here every passage, hall, hole and shaft is a hollow in Roblox terrain, worked out as one smooth shape (`air`, below)
	and written voxel by voxel, so the walls bend, the floor lies in sand and nothing is square. And the yard above is one old
	burial hill: nobody can cross it above the ground.

	  earth    the block of earth under the yard with the plan of configs/CatacombsMaze dug out of it; the hill with its two hollows
	  kit      ServerStorage.Assets.TombKit: the stone and wood of tools/blender/make_tombs.py and make_tombs2.py, and what is
	           used again of the old build (levers, bells, chests, tables, bones), each once, ready to be set down
	  stairs   the two spiral stairs in their shafts (no wall of their own any more: the earth is the wall)
	  things   what stands in it, set by asking a ray where the earth is (marks for Trial/Catacombs, props, bones, words)

	The old build is not thrown away: ServerStorage.Assets.Retired.Area4 (models of the yard), the tools in git.

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local function fresh(module: Instance): any
	return require(module:Clone()) -- Studio keeps an old copy of a module it has seen
end
local cfg = fresh(ReplicatedStorage.Config.Catacombs)
local plan = fresh(ReplicatedStorage.Config.CatacombsMaze)
local Maze = fresh(game:GetService("ReplicatedStorage").Shared.World.CatacombMaze)
local maze = Maze.new(plan, cfg.Layout)

local L = cfg.Layout
local FLOOR, PITCH, R0, H0 = L.FloorY, L.Pitch, L.HalfWidth, L.PassageHeight
local Hill = cfg.Hill
local T = workspace.Terrain
local M = Enum.Material
local noise = math.noise

--==========================================================================
-- THE SHAPE: air(x, y, z) = how many studs inside a hollow this point is (more than 0: air; less: earth)
--==========================================================================
type Seg = { ax: number, az: number, bx: number, bz: number, r: number, h: number, y: number }
local segs: { Seg } = {}
local halls: { any } = {}
local holes: { any } = {}

local function seg(ax: number, az: number, bx: number, bz: number, r: number, h: number, y: number?)
	table.insert(segs, { ax = ax, az = az, bx = bx, bz = bz, r = r, h = h, y = y or FLOOR })
end

local function inHall(c: number, r: number): string?
	return maze:hallAt(c, r)
end

local DIR = { E = { 1, 0 }, W = { -1, 0 }, S = { 0, -1 }, N = { 0, 1 } } -- in the world: { x, z }

maze:setShut("gate", false)
for r = 0, plan.Rows - 1 do
	for c = 0, plan.Cols - 1 do
		for _, dir in { "E", "S" } do
			if maze:isOpen(c, r, dir) then
				local c2, r2 = c + (if dir == "E" then 1 else 0), r + (if dir == "S" then 1 else 0)
				if not (inHall(c, r) and inHall(c, r) == inHall(c2, r2)) then
					local ax, az = maze:centre(c, r)
					local bx, bz = maze:centre(c2, r2)
					seg(ax, az, bx, bz, R0, H0)
				end
			end
		end
	end
end
for _, h in plan.Halls do
	local ax, az = maze:centre(h.c0, h.r0)
	local bx, bz = maze:centre(h.c1, h.r1)
	local grow = if h.id == "centre" then 7.4 else 6.4
	table.insert(halls, {
		id = h.id,
		x = (ax + bx) / 2,
		z = (az + bz) / 2,
		hx = math.abs(bx - ax) / 2 + grow,
		hz = math.abs(bz - az) / 2 + grow,
		h = if h.id == "centre" then L.HallHeight + 2 else L.HallHeight - 2,
	})
end
-- the barred holes of the cells
local ALCOVES = { { 11, 9, "E" }, { 10, 9, "S" } }
for _, a in ALCOVES :: { any } do
	local x, z = maze:centre(a[1], a[2])
	local d = DIR[a[3]]
	seg(x + d[1] * 6, z + d[2] * 6, x + d[1] * 13, z + d[2] * 13, 4.3, 9.4)
end

-- the way from the foot of the stair, widened into a small room; and from the last cell to the foot of the other stair
local down, up = cfg.Stairs.Down, cfg.Stairs.Up
do
	local sx, sz = maze:centre(plan.Start[1], plan.Start[2])
	seg(down.X - down.Radius + 2, down.Z, sx, sz, R0, H0)
	table.insert(halls, { id = "start", x = 112, z = down.Z, hx = 9, hz = 7.5, h = 10.5 })
	local ex, ez = maze:centre(plan.Exit[1], plan.Exit[2])
	seg(up.X + up.Radius - 2, up.Z, ex, ez, 4.2, H0)
end

-- the holes: a small round hole in the wall, a tiny room behind it. The earth is made of cubes of 4 studs: a hole's middle
-- lies between two of them, or its one side comes out thicker than the other.
local function holeAt(f: any): (number, number)
	local x, z = maze:centre(f.c, f.r)
	if DIR[f.side][1] == 0 then
		return math.round(x / 4) * 4, z
	end
	return x, math.round(z / 4) * 4
end
for _, f in plan.Features do
	if f.kind == "pocket" then
		local x, z = holeAt(f)
		local d = DIR[f.side]
		table.insert(holes, { x = x, z = z, dx = d[1], dz = d[2], id = f.id })
	elseif f.kind == "nest" then
		-- a low hollow at the foot of the wall, where one of them lies
		local x, z = maze:centre(f.c, f.r)
		local d = DIR[f.side]
		seg(x, z, x + d[1] * (R0 + 1.6), z + d[2] * (R0 + 1.6), 2.6, 4.6)
	end
end

local function toSeg(s: Seg, x: number, z: number): number
	local vx, vz = s.bx - s.ax, s.bz - s.az
	local len = vx * vx + vz * vz
	local t = if len > 0 then math.clamp(((x - s.ax) * vx + (z - s.az) * vz) / len, 0, 1) else 0
	return math.sqrt((x - s.ax - vx * t) ^ 2 + (z - s.az - vz * t) ^ 2)
end

-- the larger of two, with the edge between them rounded off over k studs
local function blend(a: number, b: number, k: number): number
	local h = math.clamp(0.5 + 0.5 * (a - b) / k, 0, 1)
	return b + (a - b) * h + k * h * (1 - h)
end

-- an arch: `out` = 0 in the middle, 1 at the foot of the wall; yy = height over the floor. Studs inside it.
local function arch(out: number, yy: number, r: number, h: number, square: number): number
	local q = (math.abs(out) ^ square + (math.max(yy, 0) / h) ^ square) ^ (1 / square)
	return (1 - q) * math.min(r, h)
end

-- the floor: level in the middle of a way, sand gathered along the foot of the walls
local function floorAt(x: number, z: number, out: number): number
	return FLOOR + 0.18 * noise(x / 7, z / 7, 3.3) + math.clamp(out - 0.45, 0, 1) ^ 2 * (3.0 + 2.2 * noise(x / 11, z / 11, 8.1))
end

--[[
	THE HOLES (2026-12-30, the developer: "where one crouches the wood stands far out of where it should, and the stones too"). They
	were a funnel in the wall with a loose hoop of stones standing in the passage before it. Now each is what a digger would make: the
	wall as it was, a THROAT cut straight into firm earth (5 to 6 wide, 5.5 high), and behind it the small room. What holds the throat up
	(stone or timber, `things`) stands INSIDE it.
	`THROAT`: how far in from the middle of the passage the throat begins: the first column of cubes whose neighbours, 6 studs to
	either side and 4 up, lie at least 1.5 studs in the earth. Measured on the plan; measure it again if a hole moves.
]]
local THROAT = { pocket1 = 7.4, pocket2 = 7.2, pocket3 = 7.5, pocket4 = 8.0, pocket5 = 7.7 }
local ROOM = 8 -- from the throat to the middle of the room

local function below(x: number, y: number, z: number): number
	local rough = 0.85 * noise(x / 9.3, y / 7.1, z / 9.3) + 0.5 * noise(x / 4.7, y / 4.1, z / 4.7 + 40)
	local best, out = -50, 1
	for _, s in segs do
		if math.abs(y - s.y) < 40 then
			local d = toSeg(s, x, z)
			if d < s.r + 9 then
				local r = s.r * (1 + 0.13 * noise(x / 17, z / 17, 1.7))
				local a = arch(d / r, y - s.y, r, s.h * (1 + 0.1 * noise(x / 13, z / 13, 5.1)), 2.5)
				best = blend(best, a, 1.6)
				out = math.min(out, d / r)
			end
		end
	end
	for _, h in halls do
		local ox, oz = (x - h.x) / h.hx, (z - h.z) / h.hz
		if math.abs(ox) < 2 and math.abs(oz) < 2 then
			local o = (math.abs(ox) ^ 4 + math.abs(oz) ^ 4) ^ 0.25
			local a = arch(o, y - FLOOR, math.min(h.hx, h.hz), h.h, 2.3)
			best = blend(best, a, 2.4)
			out = math.min(out, o)
		end
	end
	-- the floor under all of it
	local a = math.min(best + rough, y - floorAt(x, z, out))
	for _, h in holes do
		-- along the hole (from the middle of the passage) and across it
		local along = (x - h.x) * h.dx + (z - h.z) * h.dz
		local across = math.abs((x - h.x) * h.dz) + math.abs((z - h.z) * h.dx)
		if along > 0 and along < 26 and across < 12 then
			local yy, mid = y - FLOOR, THROAT[h.id] + ROOM
			local crawl = math.min(2.6 - across, 5.2 - yy, mid - 1 - along)
			local room = math.min(3.5 - across, 5.8 - yy, 3.4 - math.abs(along - mid))
			local both = math.min(math.max(crawl, room) + 0.25 * noise(x / 5, y / 5, z / 5 + 9), yy + 0.15 - 0.12 * noise(x / 7, z / 7, 3.3))
			if both > a then
				a = both
			elseif a < 0 and across < 9 and along > 3 and yy < 8.5 then
				-- firm earth beside the mouth: less of a funnel (the passage's own roof stays as it was)
				a = math.max(both, a - math.clamp((8.5 - across) / 3, 0, 1))
			end
		end
	end
	return a
end

-- the shafts and the two mouths (from a hollow of the hill to the top landing)
local function shaft(s: any, x: number, y: number, z: number): number
	local d = math.sqrt((x - s.X) ^ 2 + (z - s.Z) ^ 2)
	local r = s.Radius + 0.1 + 0.7 * noise(x / 6.1, y / 5.3, z / 6.1)
	local top = s.Top + 13
	local dome = if y > top - 6 then math.sqrt(math.max(0, 1 - ((y - (top - 6)) / 6) ^ 2)) else 1
	return math.min(r * dome - d, y - s.Bottom, top - y)
end
local function mouth(s: any, box: any, x: number, y: number, z: number): number
	local toward = if s.Landing == 90 then 1 else -1
	local z0 = s.Z + toward * (s.Radius - 3)
	local z1 = if toward > 0 then box.z0 + 3 else box.z1 - 3
	local lo, hi = math.min(z0, z1), math.max(z0, z1)
	local dz = math.max(lo - z, z - hi, 0)
	local d = math.abs(x - s.X)
	local wide = Hill.MouthHalf * (1 + 0.16 * noise(z / 6, y / 7, 2.2))
	return math.min(arch(d / wide, y - s.Top, wide, Hill.MouthHeight, 2.4) - dz, y - s.Top + 0.15) + 0.4 * noise(x / 5, y / 5, z / 5)
end

-- the hill's skin over (x, z)
local function outside(b: any, x: number, z: number): number
	-- studs outside a hollow's box; the sides that lie on a castle wall do not count
	local ax = if b.x1 >= Hill.X1 then b.x0 - x elseif b.x0 <= Hill.X0 then x - b.x1 else math.max(b.x0 - x, x - b.x1)
	local az = if b.z1 >= Hill.Z1 then b.z0 - z elseif b.z0 <= Hill.Z0 then z - b.z1 else math.max(b.z0 - z, z - b.z1)
	if ax <= 0 and az <= 0 then
		return math.max(ax, az)
	end
	return math.sqrt(math.max(ax, 0) ^ 2 + math.max(az, 0) ^ 2)
end
local function skin(x: number, z: number): number
	local edge = math.min(x - Hill.X0, Hill.X1 - x, z - Hill.Z0, Hill.Z1 - z)
	local rise = math.clamp(edge / 95, 0, 1)
	local top = Hill.Rim + (Hill.Top - Hill.Rim) * math.sin(rise * math.pi / 2)
	top += 7 * noise(x / 47, z / 47, 6.1) + 3 * noise(x / 19, z / 19, 9.4) + 1.1 * noise(x / 8, z / 8, 2.5)
	for _, b in { Hill.In, Hill.Out } do
		local d = outside(b, x, z) + 2.2 * noise(x / 10, z / 10, 4.2)
		local bank = if d <= 0 then 0 elseif d < 4 then Hill.Bank * (d / 4) ^ 0.8 else Hill.Bank + (d - 4) * 1.25
		top = math.min(top, bank)
	end
	return Hill.Ground + math.max(top, 0) + 0.25 * noise(x / 6, z / 6, 1.1)
end

--==========================================================================
-- PART: earth
--==========================================================================
local function matBelow(x: number, y: number, z: number): Enum.Material
	-- sand on the floor and heaped at the walls; above it earth, with beds of sandstone and a little rock
	if y < FLOOR + 1.6 then
		return M.Sand
	end
	local n = noise(x / 15, y / 5, z / 15)
	local bed = noise(3.7, (y + 1.6 * noise(x / 21, z / 21, 7)) / 4.6, 11)
	if bed + n * 0.5 > 0.42 then
		return M.Sandstone
	elseif n < -0.42 then
		return M.Rock
	end
	return M.Ground
end
local function matHill(x: number, y: number, z: number, top: number): Enum.Material
	local n = noise(x / 14, y / 6, z / 14)
	local bed = noise(9.1, (y + 3 * noise(x / 26, z / 26, 3)) / 5.2, 4)
	if top - y < 5 and y > Hill.Ground + 18 and n > -0.12 then
		return M.Mud
	elseif bed + n * 0.4 > 0.44 then
		return M.Sandstone
	elseif n < -0.44 then
		return M.Rock
	end
	return M.Ground
end

local RES = 4
local function write(lo: Vector3, hi: Vector3, fill: (number, number, number) -> (number, Enum.Material)): number
	-- in slabs along x, so Studio breathes
	local count = 0
	local step = 32
	for x0 = lo.X, hi.X - 1, step do
		local x1 = math.min(x0 + step, hi.X)
		local nx, ny, nz = (x1 - x0) / RES, (hi.Y - lo.Y) / RES, (hi.Z - lo.Z) / RES
		local mats, occ = table.create(nx), table.create(nx)
		for i = 1, nx do
			mats[i], occ[i] = table.create(ny), table.create(ny)
			for j = 1, ny do
				local mr, orow = table.create(nz), table.create(nz)
				for k = 1, nz do
					local x, y, z = x0 + (i - 0.5) * RES, lo.Y + (j - 0.5) * RES, lo.Z + (k - 0.5) * RES
					local o, m = fill(x, y, z)
					if o <= 0.004 then
						mr[k], orow[k] = M.Air, 0
					else
						mr[k], orow[k] = m, math.min(o, 1)
						count += 1
					end
				end
				mats[i][j], occ[i][j] = mr, orow
			end
		end
		T:WriteVoxels(Region3.new(Vector3.new(x0, lo.Y, lo.Z), Vector3.new(x1, hi.Y, hi.Z)), RES, mats, occ)
		task.wait()
	end
	return count
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = collide ~= false
	p.CanQuery = collide ~= false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Folder") then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made
end

local area4 = (workspace :: any).Gameplay.Battleground.Decorations.Area4 :: Instance
local root = folder(area4, "Catacombs")

-- (measured: Roblox puts the skin at the middle of the last filled voxel plus 4 x its occupancy, so a voxel is as full as its
-- middle is deep)
local function occupancy(air: number): number
	return math.clamp(-air / RES, 0, 1)
end

local function earth(): string
	local n1 = write(Vector3.new(-176, -88, -964), Vector3.new(164, -48, -740), function(x, y, z)
		local a = below(x, y, z)
		a = math.max(a, shaft(down, x, y, z), shaft(up, x, y, z))
		return occupancy(a), matBelow(x, y, z)
	end)
	local n2 = write(Vector3.new(-184, -48, -976), Vector3.new(184, 80, -736), function(x, y, z)
		local top = skin(x, z)
		local a = y - top
		-- (what is dug is cut out of the hill)
		a = math.max(a, shaft(down, x, y, z), shaft(up, x, y, z), mouth(down, Hill.In, x, y, z), mouth(up, Hill.Out, x, y, z))
		return occupancy(a), matHill(x, y, z, top)
	end)
	-- (the old mountain's ridge stood higher than the hill does)
	T:FillBlock(CFrame.new(0, 100, -856), Vector3.new(368, 40, 240), M.Air)
	-- what stood in the yard lies under the hill now: kept, not thrown away
	local assets = folder(ServerStorage, "Assets")
	local retired = folder(folder(assets, "Retired"), "Area4")
	local moved = {}
	for _, m in area4:GetChildren() do
		if m ~= root and m.Name ~= "WallTorches" and m.Name ~= "LanternPost" then
			m.Parent = retired
			table.insert(moved, m.Name)
			task.wait()
		end
	end
	return ("earth: %d voxels below, %d in the hill; put away: %s"):format(n1, n2, table.concat(moved, ", "))
end

--==========================================================================
-- PART: kit
--==========================================================================
type Look = { m: Enum.Material, color: Color3, v: string? }
local STONE: Look = { m = M.Slate, color = Color3.fromRGB(146, 131, 107) }
local WOOD: Look = { m = M.Wood, color = Color3.fromRGB(116, 98, 82), v = "TLK_OakBeam1" }
local POST: Look = { m = M.Wood, color = Color3.fromRGB(110, 92, 74), v = "TLK_OakBeam" }
local IRON: Look = { m = M.Metal, color = Color3.fromRGB(112, 106, 100), v = "TLK_OldIron" }
local ROOT: Look = { m = M.Wood, color = Color3.fromRGB(84, 66, 50), v = "TLK_OakBeam" }
local LINEN: Look = { m = M.Fabric, color = Color3.fromRGB(156, 142, 116), v = "TLK_Burlap" }

local MODELS: { any } = {
	{ 100475573588985, {
		Pier_Stone = STONE, Column_Stone = STONE, Arch_Stone = STONE, Hole_Stone = STONE, Shelves_Stone = STONE, Stand_Stone = STONE,
		Frame_Wood = POST, Grille_Iron = IRON, Nail_Iron = IRON,
	} },
	{ 118626637945186, {
		Sign_Wood = WOOD, Roots_1 = ROOT, Roots_2 = ROOT, Coffin_Wood = WOOD, CoffinLid_Wood = WOOD, Shroud_Linen = LINEN,
		Rubble_Stone = { m = M.Slate, color = Color3.fromRGB(124, 108, 86) }, Bier_Wood = WOOD,
	} },
}

local function store(): Folder
	return folder(folder(ServerStorage, "Assets"), "TombKit")
end

local function buildKit(): string
	local K = store()
	K:ClearAllChildren()
	local names = {}
	local InsertService = game:GetService("InsertService")
	for _, spec in MODELS do
		local ok, version = pcall(function()
			return InsertService:GetLatestAssetVersionAsync(spec[1])
		end)
		local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(spec[1])
		local function at(name: string): Vector3
			return (raw:FindFirstChild(name, true) :: BasePart).Position
		end
		local o = at("Tombs_M0")
		local x = (at("Tombs_MX") - o).Unit
		local y = at("Tombs_MY") - o
		y = (y - x * y:Dot(x)).Unit
		local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
		for name, look in spec[2] do
			local found = raw:FindFirstChild(name, true)
			local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
			assert(d, "BuildTombs: the asset has no " .. name)
			local p = d:Clone()
			p:ClearAllChildren()
			p.Name = name
			p.TextureID = ""
			p.Material, p.MaterialVariant, p.Color = look.m, look.v or "", look.color
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p:SetAttribute("Own", frame:ToObjectSpace(d.CFrame))
			p.Parent = K
			table.insert(names, name)
		end
		raw:Destroy()
	end

	-- what the old build leaves behind. (It was moved to ServerStorage.TLK_OldTombs before the earth was dug.)
	local old = ServerStorage:FindFirstChild("TLK_OldTombs") :: any
	assert(old, "BuildTombs kit: no TLK_OldTombs")
	local marks = old:FindFirstChild("Marks") or (root :: any).Marks
	for name, from in { Lever = "lever_ward", Bell = "bell1", Chest = "pocket1", Desk = "Paper3", Table = "EntranceTable" } do
		local m = marks[from]:Clone()
		m.Name = name
		m.Parent = K
		table.insert(names, name)
	end
	-- things of several pieces: gathered round the first, standing on y = 0, its own turn taken out
	local function gather(name: string, from: Instance, main: string, others: { string }, near: number, baseY: number?)
		local first = from:FindFirstChild(main) :: BasePart
		local m = Instance.new("Model")
		m.Name = name
		local list = { first }
		for _, o in others do
			local best, least: any = nil, near
			for _, c in from:GetChildren() do
				if c.Name == o and c:IsA("BasePart") and (c.Position - first.Position).Magnitude < least then
					best, least = c, (c.Position - first.Position).Magnitude
				end
			end
			if best then
				table.insert(list, best)
			end
		end
		local _, turn = first.CFrame:ToOrientation()
		local foot = CFrame.new(first.Position.X, baseY or (first.Position.Y - first.Size.Y / 2), first.Position.Z) * CFrame.Angles(0, turn, 0)
		for _, p in list do
			local n = p:Clone()
			n.CFrame = foot:ToObjectSpace(p.CFrame)
			n.CanCollide, n.CanQuery, n.CanTouch = false, false, false
			n.Parent = m
		end
		m.WorldPivot = CFrame.identity
		m.Parent = K
		table.insert(names, name)
	end
	local props = old.Props
	gather("Cask", props, "Cask_Wood", { "Cask_Iron" }, 1, FLOOR)
	gather("Cot", props, "Cot_Wood", { "Sheet_Cloth" }, 2, FLOOR)
	gather("Tomb", props, "Tomb_Stone", { "TombLid_Stone" }, 3, FLOOR)
	gather("Jar1", props, "Jar_1_Clay", { "Jar_1_Cloth", "Jar_1_Rope" }, 0.8)
	gather("Jar2", props, "Jar_2_Clay", { "Jar_2_Wood" }, 0.8)
	gather("Book", props, "Volume_Cover", { "Volume_Pages" }, 0.6)
	gather("Saw", props, "Saw_Wood", { "Saw_Iron", "Saw_Rope" }, 1.2)
	gather("Chair", props, "Chair_Wood", {}, 1, FLOOR)
	gather("Rag1", props, "Rag_1", {}, 1)
	gather("Rag2", props, "Rag_2", {}, 1)
	gather("Bone1", props, "Bone_1", {}, 1)
	gather("Bone2", props, "Bone_2", {}, 1)
	gather("Bone3", props, "Bone_3", {}, 1)
	local candle = props.PocketCandle:Clone()
	candle.Name = "Candle"
	candle.Parent = K
	for name, from in { Skeleton = "Skeleton", Skull = "Skull" } do
		local mesh = old.Bones:FindFirstChild(from):FindFirstChildWhichIsA("MeshPart", true):Clone()
		mesh:ClearAllChildren()
		mesh.Name = name
		mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.Anchored = false, false, false, true
		mesh.CFrame = CFrame.identity
		mesh.Parent = K
	end
	local words = old.Scares:FindFirstChild("Words"):Clone()
	words.Parent = K
	return "kit: " .. table.concat(names, " ")
end

--==========================================================================
-- SETTING DOWN
--==========================================================================
local ONLY_EARTH = RaycastParams.new()
ONLY_EARTH.FilterType = Enum.RaycastFilterType.Include
ONLY_EARTH.FilterDescendantsInstances = { T }

local rng = Random.new(1227)
local V3 = Vector3.new
local rad = math.rad

local function cast(from: Vector3, dir: Vector3): RaycastResult?
	return workspace:Raycast(from, dir, ONLY_EARTH)
end
local function groundAt(x: number, z: number, from: number?): number
	local h = cast(V3(x, from or (FLOOR + 5), z), V3(0, -16, 0))
	return if h then h.Position.Y else FLOOR
end
local function ceilingAt(x: number, z: number): number
	local h = cast(V3(x, FLOOR + 4, z), V3(0, 40, 0))
	return if h then h.Position.Y else FLOOR + 9
end
-- how far the earth is from (x, z) toward (dx, dz), h studs over the floor
local function wallFrom(x: number, z: number, dx: number, dz: number, h: number): number
	local hit = cast(V3(x, FLOOR + h, z), V3(dx, 0, dz) * 40)
	return if hit then hit.Distance else 40
end

-- a mesh of the kit at `at` (its own origin and axes), `size` times as large along its own axes
local function mesh(name: string, at: CFrame, parent: Instance, size: Vector3?): MeshPart
	local k = (store() :: any)[name] :: MeshPart
	local own = k:GetAttribute("Own") :: CFrame
	local p = k:Clone()
	p:SetAttribute("Own", nil)
	if size then
		local s = own.Rotation:VectorToObjectSpace(size)
		p.Size *= V3(math.abs(s.X), math.abs(s.Y), math.abs(s.Z))
		p.CFrame = at * CFrame.new(own.Position * size) * own.Rotation
	else
		p.CFrame = at * own
	end
	p.Parent = parent
	return p
end
-- a model of the kit; what the client moves about a hinge takes its hinge along
local function model(name: string, at: CFrame, parent: Instance, called: string?): Model
	local m = (store() :: any)[name]:Clone() :: Model
	local was = m:GetPivot()
	for _, d in { m :: Instance, table.unpack(m:GetDescendants()) } do
		local h = d:GetAttribute("Hinge")
		if typeof(h) == "CFrame" then
			d:SetAttribute("Hinge", at * was:ToObjectSpace(h))
		end
	end
	m:PivotTo(at)
	m.Name = called or name
	m.Parent = parent
	return m
end
-- an unseen body: what a thing is to someone who walks into it
local function body(parent: Instance, size: Vector3, at: CFrame, round: boolean?): Part
	local p = part(parent, "Body", size, if round then at * CFrame.Angles(0, 0, rad(90)) else at, Color3.fromRGB(120, 110, 96), M.Slate, true)
	if round then
		p.Shape = Enum.PartType.Cylinder
		p.Size = V3(size.Y, size.X, size.Z)
	end
	p.Transparency = 1
	p.CastShadow = false
	return p
end
local function mark(parent: Instance, name: string, at: Vector3): Part
	local p = part(parent, name, V3(1, 1, 1), CFrame.new(at), Color3.new(), M.SmoothPlastic, false)
	p.Transparency = 1
	p.CastShadow = false
	return p
end
local function picture(parent: Instance, name: string, image: string, wide: number, high: number, at: CFrame): Part
	-- it looks along `at`'s -Z
	local p = part(parent, name, V3(wide, high, 0.02), at, Color3.new(1, 1, 1), M.SmoothPlastic, false)
	p.Transparency = 1
	p.CastShadow = false
	local d = Instance.new("Decal")
	d.Texture = image
	d.Face = Enum.NormalId.Front
	d.Parent = p
	return p
end

--[[
	The foot of a wall: from the middle of cell (c, r) toward `side`, `along` studs to the right of it as one looks at the wall.
	The frame stands on the ground at the face of the earth (measured `h` studs up); its -Z looks out into the passage.
]]
local function foot(c: number, r: number, side: string, h: number, along: number?): (CFrame, number)
	local x, z = maze:centre(c, r)
	local d = DIR[side]
	local a = along or 0
	x, z = x - d[2] * a, z + d[1] * a
	local far = wallFrom(x, z, d[1], d[2], h)
	local wx, wz = x + d[1] * far, z + d[2] * far
	local y = groundAt(wx - d[1] * 1.6, wz - d[2] * 1.6)
	local p = V3(wx, y, wz)
	return CFrame.lookAt(p, p - V3(d[1], 0, d[2])), far
end

--[[
	A thing that stands on its own feet before a wall. The earth rises to the wall over its last two or three studs, so what was set by
	the ground at ONE point hung in the air in front (chests, tables, tombs: 0.2 to 1.3 studs, found 2026-12-30). `at` = foot(...); the
	thing is `wide` studs along the wall and stands from `back` to `back + deep` studs before it. It comes out of the wall, `most` studs
	at most, until the sand behind it is no more than `drift` higher than the ground in front, and stands on the LOWEST ground under it,
	a finger deep: sand lies against its back. Gives the frame again, and how far it came out.
	(The ground is asked from 2.6 up, where a passage is widest: higher up its walls lean in, and a ray would begin in the earth.)
]]
local function seat(at: CFrame, wide: number, back: number, deep: number, most: number?, drift: number?): (CFrame, number)
	local best, moved = at, 0
	for k = 0, most or 0.8, 0.2 do
		local low, high = math.huge, -math.huge
		for _, s in { -0.5, 0, 0.5 } do
			for _, d in { 0, 0.5, 1 } do
				local p = at * V3(s * wide, 0, -(back + k + deep * d))
				local y = groundAt(p.X, p.Z, FLOOR + 2.6)
				low, high = math.min(low, y), math.max(high, y)
			end
		end
		best, moved = CFrame.new(0, low - 0.08 - at.Y, 0) * at * CFrame.new(0, 0, -k), k
		if high - low <= (drift or 0.45) then
			break
		end
	end
	return best, moved
end

--[[
	What leans: its foot out on the sand, its head against the earth. The walls are bent like the inside of a barrel, so no one angle is
	right (the coffins and the lids stood 0.6 to 3.9 studs free of their walls, leaning out into the room: found 2026-12-30). `at` =
	foot(...); the thing is `wide` and `tall`, and its back lies `back` studs behind the plane that is given out (its middle, -Z out).
	The earth itself is asked behind eighteen points of its back: of all leans the one whose head comes nearest to the wall, with
	nothing of it in the earth but its foot, against which the sand may lie. Where the wall is open behind it (a hole, a corner)
	it goes a step or two along the wall; and it does not stand where another one leans already.
]]
local leaning: { Vector3 } = {}
local function leanAt(at: CFrame, wide: number, tall: number, back: number, deep: number): (CFrame, number)
	local toWall = at.ZVector
	local function behind(p: Vector3): number
		local hit = cast(p - toWall * 3, toWall * 6.5)
		return if hit then hit.Distance - 3 else 3.5
	end
	local best, least = at, math.huge
	for lean = 6, 18, 2 do
		local set, head, out, touches = at, 0, back + 0.6, false
		for _ = 1, 6 do
			-- (it stands on the lowest ground under its foot, and as that comes out the ground is another)
			local low = math.huge
			for _, x in { -0.3, 0, 0.3 } do
				for _, d in { 0.1, 0.6, 1 } do
					local p = at * V3(x * wide, 0, -out - deep * d)
					low = math.min(low, groundAt(p.X, p.Z, FLOOR + 2.6))
				end
			end
			set = CFrame.new(0, low - 0.08 - at.Y, 0) * at * CFrame.new(0, 0, -out) * CFrame.Angles(rad(lean), 0, 0) * CFrame.new(0, tall / 2, 0)
			local gap = math.huge
			head = math.huge
			for _, h in { -0.47, -0.3, 0, 0.25, 0.42, 0.5 } do
				for _, x in { -0.4, 0, 0.4 } do
					local free = behind(set * V3(x * wide, h * tall, back)) + (if h < -0.4 then 0.7 elseif h < -0.2 then 0.35 else 0)
					gap = math.min(gap, free)
					if h > 0.4 then
						head = math.min(head, free)
					end
				end
			end
			if math.abs(gap) < 0.05 then
				touches = true
				break
			end
			out -= gap
		end
		local worth = head + lean * 0.022 + (if touches and out < back + 3.4 then 0 else 50) -- (farther out there is no wall behind it, or a corner)
		if worth < least then
			best, least = set, worth
		end
	end
	return best, least
end
local function leanTo(at: CFrame, wide: number, tall: number, back: number, deep: number): CFrame
	local best, least = nil :: CFrame?, math.huge
	for _, s in { 0, 0.5, -0.5, 1, -1, 1.5, -1.5, 2, -2, 2.5, -2.5, 3, -3, 3.5, -3.5 } do
		local one, worth = leanAt(at * CFrame.new(s, 0, 0), wide, tall, back, deep)
		worth += math.abs(s) * 0.12
		for _, other in leaning do
			local d = one.Position - other
			if V3(d.X, 0, d.Z).Magnitude < wide + 0.35 then
				worth += 100
			end
		end
		if worth < least then
			best, least = one, worth
		end
	end
	local set = best :: CFrame
	table.insert(leaning, set.Position)
	return set
end

--==========================================================================
-- PART: stairs
--==========================================================================
local function stairsAgain(): string
	local s = (root :: any).Stairs :: Instance
	local n = 0
	for _, name in { "CaveSill", "DownCap" } do
		local p = s:FindFirstChild(name)
		if p then
			p:Destroy()
			n += 1
		end
	end
	for _, name in { "Down", "Up" } do
		local one = s:FindFirstChild(name)
		if one then
			local f = one:FindFirstChild("Floor")
			if f then
				f:Destroy()
				n += 1
			end
			for _, core in one:GetChildren() do
				if core.Name == "Core" and core:IsA("BasePart") then
					core.Material, core.MaterialVariant, core.Color = STONE.m, "", STONE.color
				end
			end
		end
	end
	return ("stairs: %d old floors and caps taken away"):format(n)
end

--==========================================================================
-- PART: things
--==========================================================================
local MAP = "rbxassetid://112624999536291"
local MAP_WORDS = "rbxassetid://127128667143513"
local QUIET = "rbxassetid://135982772426043"

local function things(): string
	local count = {}
	local function n(what: string)
		count[what] = (count[what] or 0) + 1
	end
	for _, name in { "Marks", "Halls", "Ways", "Bones", "Words", "Surface" } do
		local f = root:FindFirstChild(name)
		if f then
			f:Destroy()
		end
	end
	local marks, inHalls, ways, bones, words, surface = folder(root, "Marks"), folder(root, "Halls"), folder(root, "Ways"), folder(root, "Bones"), folder(root, "Words"), folder(root, "Surface")

	local taken: { Vector3 } = {} -- where something stands already
	local function free(p: Vector3, r: number): boolean
		for _, q in taken do
			if V3(p.X - q.X, 0, p.Z - q.Z).Magnitude < r then
				return false
			end
		end
		return true
	end
	local function take(p: Vector3)
		table.insert(taken, p)
	end

	local function spin(): CFrame
		return CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	end
	local function skull(at: Vector3, look: CFrame?)
		local p = (store() :: any).Skull:Clone() :: MeshPart
		p.Size *= rng:NextNumber(0.92, 1.12)
		p.CFrame = CFrame.new(at + V3(0, p.Size.Y * 0.42, 0)) * (look or (spin() * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, rng:NextNumber(-0.5, 0.5))))
		p.CastShadow = false -- there are a hundred of them, and the lantern throws shadows
		p.Parent = bones
		n("skull")
	end
	local function bone(at: Vector3)
		local m = model("Bone" .. rng:NextInteger(1, 3), CFrame.new(at) * spin() * CFrame.Angles(rng:NextNumber(-0.25, 0.25), 0, 0), bones)
		m.Name = "Bone"
		for _, p in m:GetChildren() do
			(p :: BasePart).CastShadow = false
		end
		n("bone")
	end
	local function skeleton(at: Vector3, yaw: number)
		local p = (store() :: any).Skeleton:Clone() :: MeshPart
		p.CFrame = CFrame.new(at + V3(0, 0.45, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(rad(-90), 0, 0)
		p.Parent = bones
		n("skeleton")
	end
	local function candle(at: Vector3, parent: Instance)
		-- the old candle's pivot is not at its foot: set it by its wax
		local m = (store() :: any).Candle:Clone() :: Model
		local wax = m:FindFirstChild("Candle_2_Wax") :: BasePart
		m:PivotTo(m:GetPivot() + (at + V3(0, wax.Size.Y / 2, 0) - wax.Position))
		m.Parent = parent
		n("candle")
	end
	local function lidWords(at: CFrame, text: string)
		-- a coffin's lid against the wall, words scratched on the side that was inside. `at`: the foot of the wall, -Z out
		local lean = leanTo(at, 2.4, 6.5, 0.27, 0.1)
		local lid = lean * CFrame.fromMatrix(Vector3.zero, V3(1, 0, 0), V3(0, 0, 1), V3(0, -1, 0))
		mesh("CoffinLid_Wood", lid, words)
		local w = (store() :: any).Words:Clone() :: Part
		w.Size = V3(1.9, 2.6, 0.02)
		w.CFrame = lean * CFrame.new(0, 0.75, -0.03)
		local label = w:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel
		label.Text = text
		label.TextScaled = true
		label.TextWrapped = true
		w.Parent = words
		take(at.Position)
		n("words")
	end
	local function coffin(at: CFrame, dead: boolean, parent: Instance)
		-- a coffin on its foot, its head against the wall; `at`: the foot of the wall, -Z out
		local up = leanTo(at, 2.4, 6.7, 0, 1.34)
		mesh("Coffin_Wood", up * CFrame.fromMatrix(Vector3.zero, V3(-1, 0, 0), V3(0, 0, -1), V3(0, -1, 0)), parent)
		if dead then
			mesh("Shroud_Linen", up * CFrame.new(0, -0.15, -0.2) * CFrame.fromMatrix(Vector3.zero, V3(0, 1, 0), V3(0, 0, -1), V3(-1, 0, 0)), parent)
		end
		body(parent, V3(2.4, 6.6, 1.5), up * CFrame.new(0, 0, -0.7))
		take(at.Position)
		n("coffin")
	end
	local function shelves(at: CFrame, parent: Instance)
		-- (cut into the wall: it does not come out, it goes down to the ground before it, and the sand has run in behind)
		at = seat(at, 9, 1.2, 0.8, 0)
		local s = at * CFrame.new(0, -0.17, 0.7)
		mesh("Shelves_Stone", s, parent)
		body(parent, V3(9.4, 7.4, 2.7), s * CFrame.new(0, 3.7, -1.35))
		for _, y in { 0.42, 2.88, 5.18 } do
			for _, x in { -2.35, 2.35 } do
				local roll = rng:NextNumber()
				if roll < 0.42 then
					mesh("Shroud_Linen", s * CFrame.new(x, y, -1.45) * CFrame.Angles(0, if rng:NextNumber() < 0.5 then math.pi else 0, 0), parent, V3(0.68, 0.72, 0.72))
				elseif roll < 0.8 then
					for k = 0, 4 do
						local at2 = s * V3(x - 1.5 + k * 0.75, y, -2.0 + rng:NextNumber(-0.1, 0.1))
						skull(at2, s.Rotation * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.15, 0.15)))
					end
				else
					for _ = 1, 4 do
						bone(s * V3(x + rng:NextNumber(-1.2, 1.2), y, rng:NextNumber(-2.0, -0.9)))
					end
				end
			end
		end
		take(at.Position)
		n("shelves")
	end

	-- THE WAYS ------------------------------------------------------------------------------------------------------------
	local links = {}
	for r = 0, plan.Rows - 1 do
		for c = 0, plan.Cols - 1 do
			for _, dir in { "E", "S" } do
				if maze:isOpen(c, r, dir) then
					local c2, r2 = c + (if dir == "E" then 1 else 0), r + (if dir == "S" then 1 else 0)
					local ha, hb = inHall(c, r), inHall(c2, r2)
					if not (ha and ha == hb) then
						table.insert(links, { c = c, r = r, c2 = c2, r2 = r2, dir = dir, ha = ha, hb = hb })
					end
				end
			end
		end
	end
	local turnOf = { E = CFrame.Angles(0, rad(90), 0), S = CFrame.identity }
	local gateOf = plan.Gate
	for i, l in links do
		local ax, az = maze:centre(l.c, l.r)
		local bx, bz = maze:centre(l.c2, l.r2)
		local along = V3(bx - ax, 0, bz - az).Unit
		local across = V3(-along.Z, 0, along.X)
		local face = CFrame.lookAt(Vector3.zero, along)
		if l.c == gateOf[1] and l.r == gateOf[2] and l.dir == gateOf[3] then
			-- the gate, in its own arch
			local mid = V3((ax + bx) / 2, 0, (az + bz) / 2)
			local dl, dr = wallFrom(mid.X, mid.Z, across.X, across.Z, 3), wallFrom(mid.X, mid.Z, -across.X, -across.Z, 3)
			mid += across * (dl - dr) / 2
			local at = CFrame.new(mid.X, FLOOR - 0.3, mid.Z) * face
			mesh("Arch_Stone", at * CFrame.new(0, 0.2, 0), ways, V3(1.02, 1.04, 1.25))
			for _, s in { -1, 1 } do
				body(ways, V3(2.2, 9, 2.4), at * CFrame.new(s * 5.4, 4.5, 0))
			end
			local g = Instance.new("Model")
			g.Name = "Gate"
			mesh("Grille_Iron", at, g)
			local b = body(g, V3(9.4, 10, 0.5), at * CFrame.new(0, 5, 0))
			g.PrimaryPart = b
			g.Parent = marks
			take(mid)
			n("gate")
		elseif (l.ha ~= nil) ~= (l.hb ~= nil) then
			-- where a passage opens into a hall: a doorway of rough stone
			local hall = nil
			for _, h in halls do
				if h.id == (l.ha or l.hb) then
					hall = h
				end
			end
			local fromHall = if l.ha then along else -along
			local hx, hz = if l.ha then ax else bx, if l.ha then az else bz
			local reach = if math.abs(fromHall.X) > 0.5 then hall.hx - math.abs(hx - hall.x) else hall.hz - math.abs(hz - hall.z)
			-- (where the passage has another beside it at the hall's very mouth, one foot stood free in the air: then it stands a
			-- little farther in, or turned a little, where both of its feet are in the earth; never with a foot in the mouth of a hole)
			local mid, turned, least = Vector3.zero, face, math.huge
			for more = 1, 4, 0.5 do
				for _, turn in { 0, 8, -8, 16, -16 } do
					local way = face * CFrame.Angles(0, rad(turn), 0)
					local side = way.RightVector
					local m = V3(hx, 0, hz) + fromHall * (reach + more)
					local l1, r1 = wallFrom(m.X, m.Z, side.X, side.Z, 3), wallFrom(m.X, m.Z, -side.X, -side.Z, 3)
					m += side * (math.min(l1, 7) - math.min(r1, 7)) / 2
					local cost = l1 + r1 + math.abs(turn) * 0.05
					for _, h in holes do
						for _, s in { -5.2, 5.2 } do
							local foot = m + side * s
							local along2 = (foot.X - h.x) * h.dx + (foot.Z - h.z) * h.dz
							local across2 = math.abs((foot.X - h.x) * h.dz) + math.abs((foot.Z - h.z) * h.dx)
							if along2 > 2 and along2 < 16 and across2 < 3.8 then
								cost += 100
							end
						end
					end
					if cost < least - 0.2 then
						mid, turned, least = m, way, cost
					end
					if turn == 0 and cost < 12.6 then
						break
					end
				end
				if least < 12.6 then
					break
				end
			end
			local at = CFrame.new(mid.X, FLOOR - 0.1, mid.Z) * turned
			mesh("Arch_Stone", at, ways)
			for _, s in { -1, 1 } do
				body(ways, V3(1.8, 8, 1.9), at * CFrame.new(s * 5.2, 4, 0))
			end
			take(mid)
			n("arch")
		end
		if i % 8 == 0 then
			task.wait()
		end
	end

	--[[
		THE MINERS' TIMBER (2026-12-30, the developer: "the logic of how the wood has been put there does not stand"). It was one frame
		here and one there, ten studs apart, each holding up itself. Timber holds a ROOF: now it stands in rows of three, four studs
		apart, over the low places, and old coffin boards run from cap to cap and carry the earth. Six rows, the same number of frames.
		The places are measured on the plan (both walls near, no bend, the Doctor's hat goes under); walls and roof are asked here.
	]]
	local ROWS = {
		{ { 86.5, -787.6 }, { 90.4, -788.1 }, { 94.4, -788.3 } }, -- the first passage after the stair
		{ { -0.6, -801.4 }, { 3.4, -801.9 }, { 7.4, -802.1 } }, -- west of the hall
		{ { -21.2, -812.9 }, { -21.7, -816.9 }, { -21.9, -820.9 } }, -- to his room
		{ { 42.9, -834.3 }, { 43.8, -838.3 }, { 44.6, -842.2 } }, -- south of the hall
		{ { -69.2, -823.9 }, { -69.2, -827.9 }, { -68.8, -831.9 } }, -- to the hall of the gate
		{ { -113.8, -922.1 }, { -110.2, -920.2 }, { -106.5, -918.7 } }, -- the last road
	}
	local CAP_LOW, CAP_TOP = 8.67, 9.71 -- of the frame: the under side of its cap, and the top
	local function timber(places: { Vector3 }, along: Vector3, size: (number, Vector3) -> Vector3, parent: Instance): number
		-- the frames at `places` (middle of the way, floor level) and the boards on them; gives how high it is free under the caps
		local least = math.huge
		for i, p in places do
			local s = size(i, p)
			local at = CFrame.lookAt(p, p + along) * CFrame.Angles(0, if rng:NextNumber() < 0.5 then math.pi else 0, 0)
			mesh("Frame_Wood", at, parent, s)
			for _, k in { -1, 1 } do
				body(parent, V3(0.8, CAP_LOW * s.Y, 0.8), at * CFrame.new(k * 4.45 * s.X, CAP_LOW * s.Y / 2, 0))
			end
			take(p)
			n("frame")
			least = math.min(least, CAP_LOW * s.Y)
		end
		return least
	end
	for i, row in ROWS :: { any } do
		local from, to = V3(row[1][1], 0, row[1][2]), V3(row[#row][1], 0, row[#row][2])
		local along = (to - from).Unit
		local across = V3(-along.Z, 0, along.X)
		local places, wide = {}, {}
		for k, spot in row do
			local dl, dr = wallFrom(spot[1], spot[2], across.X, across.Z, 4), wallFrom(spot[1], spot[2], -across.X, -across.Z, 4)
			local mid = V3(spot[1], FLOOR, spot[2]) + across * math.clamp((dl - dr) / 2, -1, 1)
			places[k], wide[k] = mid, math.clamp(((dl + dr) / 2 + 0.2) / 4.85, 0.68, 1.2)
		end
		-- the lowest earth over the middle of the row (farther out the ends of the caps go into the earth, as they should)
		local roof = math.huge
		for d = -0.5, (to - from).Magnitude + 0.5, 0.5 do
			for q = -1, 1 do
				local p = from + along * d + across * q
				roof = math.min(roof, ceilingAt(p.X, p.Z) - FLOOR)
			end
		end
		local sy = math.clamp((roof - 0.42) / CAP_TOP, 0.8, 1.1)
		local free = timber(places, along, function(k: number): Vector3
			return V3(wide[k], sy, 1)
		end, ways)
		if free < 7.4 then
			warn(("BuildTombs: under row %d it is only %.1f free: his hat is at 7.3"):format(i, free))
		end
		local middle = (places[1] + places[#places]) / 2
		for _, k in { -1.3, 1.3 } do
			local p = middle + across * k + V3(0, CAP_TOP * sy - 0.05, 0)
			mesh("CoffinLid_Wood", CFrame.lookAt(p, p + along * (if k > 0 then 1 else -1)), ways, V3(1, 1.4, 1.34))
		end
		n("row")
	end

	-- WHAT THE ERRAND NEEDS ----------------------------------------------------------------------------------------------
	for _, f in plan.Features do
		if f.kind == "lever" then
			local at = foot(f.c, f.r, f.side, 2.5)
			local front = at * CFrame.new(0, -0.1, -1.25)
			mesh("Stand_Stone", front, inHalls)
			body(inHalls, V3(2.3, 4.5, 1.7), front * CFrame.new(0, 2.25, 0.85))
			model("Lever", front * CFrame.new(0, 2.35, 0) * CFrame.Angles(0, rad(-90), 0), marks, f.id)
			take(front.Position)
			n("lever")
		elseif f.kind == "paper" then
			local at = seat(foot(f.c, f.r, f.side, 2), 2.6, 0.5, 1.6)
			model("Desk", at * CFrame.new(0, 2.38, -1.3), marks, "P" .. string.sub(f.id, 2))
			take(at.Position)
			n("paper")
		elseif f.kind == "bell" then
			local at = foot(f.c, f.r, f.side, 4)
			local p = V3(at.X, FLOOR + 3.2, at.Z) + at.LookVector * 1.3
			local out = at.LookVector
			local m = model("Bell", CFrame.fromMatrix(p, out, V3(0, 1, 0)), marks, f.id)
			local beam = m:FindFirstChild("Beam") :: Part
			local bell = m:FindFirstChild("BellHang_Iron", true) :: BasePart
			local rope = m:FindFirstChild("BellRope_Rope", true) :: BasePart
			local toll = m:FindFirstChild("Toll") :: Model
			if beam and bell and rope then
				-- it hangs right under the roof: at the height of the eyes the bell hid the rope from him who stands before it, and whoever
				-- comes out of the wall there (seen in Studio, 30 Dec)
				local roof = cast(bell.Position - V3(0, 2, 0), V3(0, 14, 0))
				local lift = V3(0, if roof then math.clamp(roof.Position.Y - 0.35 - (beam.Position.Y + 0.3), 0, 1.5) else 0, 0)
				beam.CFrame += lift
				bell.CFrame += lift
				toll:PivotTo(toll:GetPivot() + lift)
				toll:SetAttribute("Hinge", (toll:GetAttribute("Hinge") :: any) + lift)
				-- the beam goes over the bell from earth to earth the shortest way there is: across a passage, or over a corner from the
				-- one wall to the other (at the corner of bell 1 one end of it hung in the air)
				local over = V3(bell.Position.X, beam.Position.Y, bell.Position.Z)
				local best, way, l1, l2 = math.huge, out, 5, 5
				for a = 0, 170, 10 do
					local dir = CFrame.Angles(0, rad(a), 0):VectorToWorldSpace(out)
					local one, two = wallFrom(over.X, over.Z, dir.X, dir.Z, over.Y - FLOOR), wallFrom(over.X, over.Z, -dir.X, -dir.Z, over.Y - FLOOR)
					if one + two < best - 0.4 then
						best, way, l1, l2 = one + two, dir, one, two
					end
				end
				beam.Size = V3(l1 + l2 + 1.6, 0.6, 0.55)
				beam.CFrame = CFrame.fromMatrix(over + way * (l1 - l2) / 2, way, V3(0, 1, 0))
				--[[
					The rope ended in the air over the beam, tied to nothing. It does not ring the bell above it but one far off (the
					hunter goes there), so it hangs over the end of an arm and goes on into the wall. The walls lean in: where the earth
					is lower than the rope is long (bell 1: its upper third was in the wall), the rope is shorter.
				]]
				local foot = V3(rope.Position.X, rope.Position.Y - rope.Size.Y / 2, rope.Position.Z)
				local over2 = cast(foot + V3(0, 1, 0), V3(0, 12, 0))
				local room = if over2 then over2.Position.Y - 0.5 - foot.Y else 99
				if room < rope.Size.Y then
					rope.Size = V3(rope.Size.X, room, rope.Size.Z)
					rope.CFrame = rope.CFrame.Rotation + foot + V3(0, room / 2, 0)
				end
				local top = foot + V3(0, rope.Size.Y + 0.1, 0)
				local back = math.min(wallFrom(top.X, top.Z, -out.X, -out.Z, top.Y - FLOOR), 5)
				local arm = beam:Clone()
				arm.Name = "RopeArm"
				arm.Size = V3(back + 0.8, 0.34, 0.34) -- a hand before the rope, half a stud into the earth
				arm.CFrame = CFrame.fromMatrix(top - out * (back + 0.2) / 2, out, V3(0, 1, 0))
				arm.Parent = m
				local from, to = top + V3(0, 0.12, 0), top - out * (back + 0.5) + V3(0, 0.35, 0)
				local line = part(m, "RopeLine", V3((to - from).Magnitude, 0.16, 0.16), CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, rad(90), 0), rope.Color, rope.Material, false)
				line.Shape = Enum.PartType.Cylinder
			end
			take(at.Position)
			n("bell")
		elseif f.kind == "pocket" then
			local x, z = holeAt(f)
			local d = DIR[f.side]
			local into = V3(d[1], 0, d[2])
			local across = V3(-d[2], 0, d[1])
			local throat = THROAT[f.id]
			-- a point `far` studs in and `side` studs beside the middle line; on the floor
			local function spot(far: number, side: number): Vector3
				return V3(x, FLOOR, z) + into * far + across * side
			end
			-- the same between the two walls as they came out
			local function between(far: number): Vector3
				local p = spot(far, 0)
				local dl, dr = wallFrom(p.X, p.Z, across.X, across.Z, 2.5), wallFrom(p.X, p.Z, -across.X, -across.Z, 2.5)
				return spot(far, math.clamp((dl - dr) / 2, -0.6, 0.6))
			end
			-- what holds the throat up, inside it, let into the earth on both sides and under the roof; one goes in with bent knees
			if f.id == "pocket4" or f.id == "pocket5" then
				-- beside the built halls: a mason's arch
				local p = between(throat + 1.6)
				local at = CFrame.lookAt(p, p - into)
				mesh("Arch_Stone", at, ways, V3(0.60, 0.51, 0.8))
				for _, k in { -1, 1 } do
					body(ways, V3(1.4, 5, 1.7), at * CFrame.new(k * 3.25, 2.5, 0))
				end
				body(ways, V3(6, 1.7, 1.7), at * CFrame.new(0, 5.35, 0))
			else
				-- a miner's: two frames, and three boards along the way on their caps
				local places = { between(throat + 1.2), between(throat + 4.0) }
				local free = timber(places, into, function(): Vector3
					return V3(0.68, 0.545, 0.8)
				end, ways)
				for _, p in places do
					body(ways, V3(6.6, 1, 0.8), CFrame.lookAt(p, p + into) * CFrame.new(0, free + 0.5, 0))
				end
				local middle = (places[1] + places[2]) / 2 + V3(0, CAP_TOP * 0.545 - 0.03, 0)
				for k = -1, 1 do
					local p = middle + across * k * 1.75
					mesh("CoffinLid_Wood", CFrame.lookAt(p, p + into * (if k == 0 then -1 else 1)), ways, V3(0.78, 1.1, 0.82))
				end
			end
			-- the room behind it: the chest, its back to the end wall, some bones, a candle in the corner
			local p = spot(throat + ROOM + 0.3, 0)
			local at = seat(CFrame.lookAt(p, p - into), 2.7, -0.9, 1.8, 0)
			model("Chest", at * CFrame.new(0, 0.79, 0), marks, f.id)
			mark(marks, f.id .. "_hole", spot(throat + 1.6, 0) + V3(0, 2, 0))
			for _ = 1, 3 do
				local q = spot(rng:NextNumber(throat + 5.4, throat + 7), rng:NextNumber(-2.2, 2.2))
				bone(V3(q.X, groundAt(q.X, q.Z, FLOOR + 3), q.Z))
			end
			local q = spot(throat + 7.4, 2.3)
			candle(V3(q.X, groundAt(q.X, q.Z, FLOOR + 3), q.Z), ways)
			take(spot(4, 0))
			take(spot(throat, 0))
			n("pocket")
		elseif f.kind == "nest" then
			local at = foot(f.c, f.r, f.side, 1.4)
			mark(marks, f.id, at.Position + at.LookVector * 1.4)
			for _ = 1, 3 do
				local q = at.Position + at.LookVector * rng:NextNumber(0.6, 3) + at.RightVector * rng:NextNumber(-2, 2)
				bone(V3(q.X, groundAt(q.X, q.Z), q.Z))
			end
			take(at.Position)
			n("nest")
		elseif f.kind == "picture" then
			-- a stone tomb along the wall: a picture lies on its lid (Server/World/AlbumService)
			local at = seat(foot(f.c, f.r, f.side, 2), 6.6, 0.45, 3.1, 1.2)
			local stand = at * CFrame.new(0, 0, -2.0) * CFrame.Angles(0, rad(90), 0)
			model("Tomb", stand, inHalls)
			body(inHalls, V3(3.1, 2.8, 6.6), stand * CFrame.new(0, 1.4, 0))
			local top = part(marks, f.id, V3(3, 0.1, 1.6), at * CFrame.new(0, 2.76, -2.0), Color3.new(), M.Slate, false)
			top.Transparency = 1
			candle(at * V3(2.2, 2.8, -1.6), inHalls)
			take(at.Position)
			n("picture")
		end
	end

	-- THE HALLS ----------------------------------------------------------------------------------------------------------
	local by: { [string]: any } = {}
	for _, h in halls do
		by[h.id] = h
	end
	-- the hall in the middle: a square pier with the map on it, columns round it
	do
		local h = by.centre
		local at = CFrame.new(h.x, FLOOR - 0.1, h.z)
		mesh("Pier_Stone", at, inHalls)
		body(inHalls, V3(5, 1, 5), at * CFrame.new(0, 0.45, 0))
		body(inHalls, V3(4.1, 17, 4.1), at * CFrame.new(0, 8.5, 0))
		-- toward the way in (the east), at the height of the eyes
		local face = CFrame.lookAt(V3(h.x + 2.09, FLOOR + 5.0, h.z), V3(h.x + 9, FLOOR + 5.0, h.z))
		picture(marks, "map", MAP, 3.5, 2.62, face)
		picture(inHalls, "MapWords", MAP_WORDS, 1.9, 1.42, face * CFrame.new(0, 2.15, 0))
		for _, s in { -1, 1 } do
			for _, t in { -1, 1 } do
				mesh("Nail_Iron", face * CFrame.new(s * 1.6, t * 1.17, -0.03), inHalls)
			end
			candle(V3(h.x + 2.32, FLOOR + 1.02, h.z + s * 1.5), inHalls)
		end
		-- out of the Doctor's way: his line goes from the middle of a cell to the middle of the next (8 to either side)
		for _, at in { { 0, -11.5 }, { 0, 11.5 }, { -14.4, -8 }, { -14.4, 8 }, { 14.4, -8 }, { 14.4, 8 } } do
			local x, z = h.x + at[1], h.z + at[2]
			local up = math.max(ceilingAt(x, z) - FLOOR, ceilingAt(h.x + at[1] * 0.8, z) - FLOOR)
			mesh("Column_Stone", CFrame.new(x, FLOOR - 0.15, z) * CFrame.Angles(0, rng:NextNumber(-0.06, 0.06), 0), inHalls, V3(1, math.max(up + 0.8, 11) / 14, 1))
			body(inHalls, V3(2.6, 13, 2.6), CFrame.new(x, FLOOR + 6.5, z), true)
			take(V3(x, 0, z))
		end
		take(V3(h.x, 0, h.z))
	end
	-- the bones
	shelves(foot(5, 0, "N", 3), inHalls)
	shelves(foot(6, 0, "E", 3), inHalls)
	shelves(foot(6, 1, "S", 3), inHalls)
	do
		local h = by.ossuary
		for ring, spec in { { 2.5, 15, 0 }, { 1.8, 12, 0.5 }, { 1.1, 8, 1.0 }, { 0.45, 3, 1.5 } } :: { any } do
			for k = 1, spec[2] do
				local a = k / spec[2] * math.pi * 2 + ring * 0.4
				local p = V3(h.x + math.cos(a) * spec[1], FLOOR + spec[3], h.z + math.sin(a) * spec[1])
				skull(p, CFrame.lookAt(Vector3.zero, V3(math.cos(a), 0, math.sin(a))) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.2, 0.2)))
			end
		end
		for _ = 1, 16 do
			local a = rng:NextNumber(0, 6.28)
			local d = rng:NextNumber(2.6, 3.8)
			bone(V3(h.x + math.cos(a) * d, FLOOR + 0.05, h.z + math.sin(a) * d))
		end
		body(inHalls, V3(5, 2, 5), CFrame.new(h.x, FLOOR + 0.9, h.z), true)
		candle(V3(h.x, FLOOR + 2.15, h.z), inHalls)
		take(V3(h.x, 0, h.z))
	end
	-- his room
	do
		local at = seat(foot(5, 5, "N", 2.5), 6.2, 0.7, 3, 1.2)
		local top = at * CFrame.new(0, 0, -2.2)
		model("Table", top * CFrame.new(0, 3.2, 0), inHalls, "WorkTable")
		local y = 5.35 -- the top of the trestle over its foot (measured below)
		local t = inHalls:FindFirstChild("WorkTable") :: Model
		local board = t:FindFirstChild("Top") :: BasePart
		-- the table on its feet
		local cf, size = t:GetBoundingBox()
		t:PivotTo(t:GetPivot() + V3(0, top.Position.Y - (cf.Position.Y - size.Y / 2), 0))
		y = board.Position.Y + board.Size.Y / 2
		local function on(x: number, z: number): Vector3
			local p = top * V3(x, 0, z)
			return V3(p.X, y, p.Z)
		end
		model("Saw", CFrame.new(on(0.6, -0.5) + V3(0, 0.05, 0)) * top.Rotation * CFrame.Angles(0, 0.4, 0) * CFrame.Angles(rad(-90), 0, 0) , inHalls)
		model("Jar1", CFrame.new(on(-2.2, 0.6)) * spin(), inHalls)
		model("Jar1", CFrame.new(on(-1.6, 0.9)) * spin(), inHalls)
		model("Jar2", CFrame.new(on(2.3, 0.7)) * spin(), inHalls)
		model("Book", CFrame.new(on(-0.7, 0.2)) * top.Rotation * CFrame.Angles(0, 0.3, 0), inHalls)
		candle(on(1.5, 0.8), inHalls)
		local stool = top * CFrame.new(-0.8, 0, -3.1) * CFrame.Angles(0, rad(200), 0)
		model("Chair", seat(CFrame.new(stool.X, groundAt(stool.X, stool.Z), stool.Z) * stool.Rotation, 1.7, -0.9, 1.8, 0), inHalls)
		take(at.Position)
		local h = by.study
		for _, s in { { -4.6, 1.5, 8 }, { 3.6, -3.0, -14 } } :: { any } do
			local p = CFrame.new(h.x + s[1], groundAt(h.x + s[1], h.z + s[2]), h.z + s[2]) * CFrame.Angles(0, rad(s[3]), 0)
			mesh("Bier_Wood", p, inHalls)
			mesh("Shroud_Linen", p * CFrame.new(0, 1.56, 0) * CFrame.Angles(0, rad(90), 0), inHalls, V3(1.05, 1, 1))
			body(inHalls, V3(2.4, 2.4, 7.2), p * CFrame.new(0, 1.2, 0))
			take(p.Position)
			n("bier")
		end
		local s6 = foot(6, 6, "S", 2.5)
		coffin(s6 * CFrame.new(-2.4, 0, 0), true, inHalls)
		coffin(s6 * CFrame.new(1.2, 0, 0), false, inHalls)
	end
	-- the cells
	for _, a in ALCOVES :: { any } do
		local x, z = maze:centre(a[1], a[2])
		local d = DIR[a[3]]
		local g = by.gaol
		local reach = if d[1] ~= 0 then g.hx - math.abs(x - g.x) else g.hz - math.abs(z - g.z)
		local mid = V3(x + d[1] * (reach + 0.4), FLOOR - 0.4, z + d[2] * (reach + 0.4))
		local at = CFrame.lookAt(mid, mid - V3(d[1], 0, d[2]))
		mesh("Grille_Iron", at, inHalls, V3(1.04, 1, 1))
		body(inHalls, V3(9.6, 10, 0.4), at * CFrame.new(0, 5, 0))
		local inside = mid + V3(d[1], 0, d[2]) * 3.4
		skeleton(V3(inside.X, groundAt(inside.X, inside.Z), inside.Z), rng:NextNumber(0, 6.28))
		model("Rag1", CFrame.new(inside.X + d[2] * 2, groundAt(inside.X + d[2] * 2, inside.Z + d[1] * 2), inside.Z + d[1] * 2) * spin(), inHalls)
		take(mid)
		n("cell")
	end
	do
		local at = seat(foot(10, 8, "N", 2), 5.9, 0.4, 2.6)
		model("Cot", at * CFrame.new(0, 0, -1.7) * CFrame.Angles(0, rad(90), 0), inHalls)
		body(inHalls, V3(5.9, 2.2, 2.6), at * CFrame.new(0, 1.1, -1.7))
		take(at.Position)
	end
	-- the gate's hall: those who waited for it to open
	do
		local h = by.gatehall
		for _, s in { { -6, -9 }, { 3.5, -10 }, { 8, 5 } } do
			local x, z = h.x + s[1], h.z + s[2]
			skeleton(V3(x, groundAt(x, z), z), rng:NextNumber(0, 6.28))
			take(V3(x, 0, z))
		end
		coffin(foot(2, 6, "W", 2.5, 1.4), true, inHalls)
		coffin(foot(3, 6, "S", 2.5, 0), false, inHalls)
		shelves(foot(3, 7, "E", 3), inHalls)
	end
	-- the foot of the stair
	do
		local h = by.start
		local function wall(dz: number, dx: number): CFrame
			local far = wallFrom(h.x + dx, h.z, 0, dz, 2.5)
			local p = V3(h.x + dx, 0, h.z + dz * far)
			p = V3(p.X, groundAt(p.X, p.Z - dz * 1.6), p.Z)
			return CFrame.lookAt(p, p - V3(0, 0, dz))
		end
		lidWords(wall(1, -2.4), "HE HEARS")
		coffin(wall(1, 1.4), true, inHalls)
		coffin(wall(-1, 0.4), false, inHalls)
		mark(marks, "SafeRoom", V3(h.x, FLOOR + 3, h.z))
	end
	do
		local h = by.study
		mark(marks, "DoctorStart", V3(h.x, FLOOR + 1, h.z + 5))
		mark(marks, "ExitTop", V3(up.X, 5, up.Z - 9.5)).Size = V3(4, 4, 4)
	end
	task.wait()

	-- FEW WORDS ----------------------------------------------------------------------------------------------------------
	-- (each before a wall: south of (11, 6) the way is open, and the lid that stood there leant on the cells' far wall)
	for i, spec in { { 11, 6, "E" }, { 8, 3, "S" }, { 3, 3, "W" }, { 7, 6, "N" } } :: { any } do
		lidWords(foot(spec[1], spec[2], spec[3], 2.5, 1.5), cfg.Writings[i + 1])
	end

	-- ALONG THE WAYS -----------------------------------------------------------------------------------------------------
	-- the walls that have a small room behind them (what was laid "at the foot of the wall" there lay in the room)
	local hollow: { [string]: boolean } = {}
	for _, f in plan.Features do
		if f.kind == "pocket" then
			hollow[f.c .. "," .. f.r .. f.side] = true
		end
	end
	local function farFromHoles(x: number, z: number): boolean
		for _, h in holes do
			local along = math.clamp((x - h.x) * h.dx + (z - h.z) * h.dz, 0, THROAT[h.id] + ROOM)
			if V3(x - h.x - h.dx * along, 0, z - h.z - h.dz * along).Magnitude < 5 then
				return false
			end
		end
		return true
	end
	for r = 0, plan.Rows - 1 do
		for c = 0, plan.Cols - 1 do
			if maze:used(c, r) then
				local x, z = maze:centre(c, r)
				local hall = inHall(c, r)
				-- roots, through the roof
				if rng:NextNumber() < (if hall then 0.3 else 0.62) then
					local px, pz = x + rng:NextNumber(-3, 3), z + rng:NextNumber(-3, 3)
					local y = ceilingAt(px, pz)
					if y - FLOOR < 14 and free(V3(px, 0, pz), 2.5) and farFromHoles(px, pz) then
						-- (never down into a face: a body that stands is 5.2 high)
						local which = rng:NextInteger(1, 2)
						local k = math.min(rng:NextNumber(0.7, 1.15), (y + 0.35 - FLOOR - 6) / (if which == 1 then 3.02 else 4.97))
						if k > 0.35 then
							local p = mesh("Roots_" .. which, CFrame.new(px, y + 0.35, pz) * spin(), ways, V3(k, k, k))
							p.Color = p.Color:Lerp(Color3.new(), 0.4) -- (they had the colour of the timber: roots are nearly black)
							n("roots")
						end
					end
				end
				-- at the foot of the walls: bones, a skull, fallen stone
				for _, side in { "E", "S", "W", "N" } do
					if not maze:isOpen(c, r, side) and not hollow[c .. "," .. r .. side] and rng:NextNumber() < 0.6 then
						local at = foot(c, r, side, 1, rng:NextNumber(-3, 3))
						if free(at.Position, 3.2) then
							local roll = rng:NextNumber()
							if roll < 0.16 then
								local k = rng:NextNumber(0.6, 1)
								mesh("Rubble_Stone", at * CFrame.new(0, -0.1, -0.4) * spin(), ways, V3(k, k, k))
								n("rubble")
							elseif roll < 0.3 then
								local p = at.Position + at.LookVector * 1.4
								skeleton(V3(p.X, groundAt(p.X, p.Z), p.Z), rng:NextNumber(0, 6.28))
							elseif roll < 0.66 then
								local p = at.Position + at.LookVector * rng:NextNumber(0.5, 1.2)
								skull(V3(p.X, groundAt(p.X, p.Z) - 0.08, p.Z))
								if rng:NextNumber() < 0.5 then
									local q = p + at.RightVector * rng:NextNumber(0.6, 1.1)
									skull(V3(q.X, groundAt(q.X, q.Z) - 0.08, q.Z))
								end
							else
								for _ = 1, rng:NextInteger(2, 4) do
									local p = at.Position + at.LookVector * rng:NextNumber(0.4, 2.2) + at.RightVector * rng:NextNumber(-1.4, 1.4)
									bone(V3(p.X, groundAt(p.X, p.Z), p.Z))
								end
							end
							take(at.Position)
						end
					end
				end
			end
		end
		task.wait()
	end

	-- THE HILL'S MOUTHS --------------------------------------------------------------------------------------------------
	for _, e in { { down, Hill.In.z0 - 2.2, 1, "In" }, { up, Hill.Out.z1 + 2.2, -1, "Out" } } :: { any } do
		local s, z, face = e[1], e[2], e[3]
		local at = CFrame.lookAt(V3(s.X, s.Top - 0.2, z), V3(s.X, s.Top - 0.2, z + face * 10))
		mesh("Arch_Stone", at, surface, V3(1.1, 1.12, 2.2))
		for _, k in { -1, 1 } do
			body(surface, V3(1.8, 9, 3), at * CFrame.new(k * 5.7, 4.5, 0))
		end
		-- old boards from firm earth to the head of the stair (the earth falls away into the shaft before its landing: found by
		-- walking into it, 2026-12-27)
		local from, to = z - face * 2.5, s.Z + face * 11.2
		local long = math.abs(to - from)
		for i = -2, 2 do
			local b = Instance.new("Part")
			b.Name = "Board"
			b.Anchored = true
			b.Size = V3(2.02, 0.5, long + rng:NextNumber(-0.5, 0.5))
			b.CFrame = CFrame.new(s.X + i * 2.06, s.Top - 0.26 + rng:NextNumber(-0.05, 0.03), (from + to) / 2) * CFrame.Angles(0, rad(rng:NextNumber(-0.7, 0.7)), rad(rng:NextNumber(-0.8, 0.8)))
			b.Material = Enum.Material.WoodPlanks
			b.Color = Color3.fromRGB(94, 80, 62):Lerp(Color3.fromRGB(74, 62, 47), rng:NextNumber())
			b.TopSurface, b.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			b.Parent = surface
		end
	end
	do
		-- the table with the lanterns, beside the mouth, and the words
		local x, z = down.X + 12, Hill.In.z0 + 7.5
		local y = groundAt(x, z, 12)
		local t = model("Table", CFrame.new(x, y + 3.2, z) * CFrame.Angles(0, rad(-8), 0), marks, "EntranceTable")
		local cf, size = t:GetBoundingBox()
		t:PivotTo(t:GetPivot() + V3(0, y - (cf.Position.Y - size.Y / 2), 0))
		local board = t:FindFirstChild("Top") :: BasePart
		mark(marks, "LanternSpot", (board.CFrame * CFrame.new(-2, board.Size.Y / 2 + 0.4, 0)).Position)
		-- the castle's torches: those the hill lies over go to the store, and one burns at each mouth
		local torches = area4:FindFirstChild("WallTorches")
		local kept = folder(folder(folder(ServerStorage, "Assets"), "Retired"), "Area4")
		if torches then
			for _, t in torches:GetChildren() do
				local p = (t :: Model):GetPivot().Position
				local open = false
				for _, h in { Hill.In, Hill.Out } :: { any } do
					if p.X > h.x0 - 4 and p.X < h.x1 + 4 and p.Z > h.z0 - 4 and p.Z < h.z1 + 4 then
						open = true
					end
				end
				if not open then
					if not store():FindFirstChild("Torch") then
						local one = t:Clone()
						one.Name = "Torch"
						one.Parent = store()
					end
					t.Parent = kept
				end
			end
		end
		for _, e in { { down, Hill.In.z0, -1 }, { up, Hill.Out.z1, 1 } } :: { any } do
			local s, zz, into = e[1], e[2], e[3]
			local from = V3(s.X + 7.4, 10, zz - into * 8)
			local hit = cast(from, V3(0, 0, into * 30))
			if hit and store():FindFirstChild("Torch") then
				-- a torch looks into the wall that carries it
				model("Torch", CFrame.lookAt(hit.Position - V3(0, 0, into * 0.55), hit.Position + V3(0, 0, into * 9)), surface)
				n("torch")
			end
		end
		-- a hollow is a small place between banks: the torches of a wide yard made it as bright as noon
		for _, where in { surface, torches } :: { any } do
			for _, d in if where then where:GetDescendants() else {} do
				if d:IsA("PointLight") then
					d.Range, d.Brightness = 20, 0.75
				end
			end
		end
		local sx, sz = down.X - 9.5, Hill.In.z0 + 5
		local sign = CFrame.lookAt(V3(sx, groundAt(sx, sz, 12), sz), V3(sx + 3, groundAt(sx, sz, 12), sz + 12))
		mesh("Sign_Wood", sign, surface)
		body(surface, V3(7.4, 5.4, 0.6), sign * CFrame.new(0, 2.7, 0.1))
		picture(surface, "Quiet", QUIET, 5.6, 1.87, sign * CFrame.new(0, 3.55, -0.17))
	end

	local out = {}
	for k, v in count do
		table.insert(out, k .. " " .. v)
	end
	table.sort(out)
	return "things: " .. table.concat(out, ", ")
end

return function(what: string): string
	if what == "earth" then
		return earth()
	elseif what == "kit" then
		return buildKit()
	elseif what == "stairs" then
		return stairsAgain()
	elseif what == "things" then
		return things()
	end
	return "?"
end
