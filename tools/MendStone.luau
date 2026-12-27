--[[
	MendStone.luau (2026-12-27)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(bundle.__Tools.MendStone.Source)()("kit" | "winch" | "temper" | "arches" | "stones" | "tower" | "skirts" | "wagons" | "arms" | "stairs" | "hung" | "houses" | "bars" | "lamps" | "all")
	       (each part is safe to run again: it changes what is still the old kind, and finds nothing the second time)

	The developer (2026-12-27): things hang in the air, others go into one another, and the castle looks made of blocks.
	What tools/FloatAudit found, and what was only boxes, is made whole:
	  kit      the models of tools/blender/make_ruin.py and the open wagon, kept in ServerStorage.Assets.RuinKit
	  arches   the eight passages and every tower window and tower door: the loose stones of their arches (turned the wrong
	           way, with gaps between them) become one arch each
	  stones   the blocks that lie at the towers' feet become broken stone
	  tower    area 8: the tower across the yard, its stump, and the two slopes one climbs it by (they were loose stones in the air)
	  wagons   the carts: the ones thrown over hung two studs up; all become the open wagon, standing or lying as a wagon lies
	  arms     spears stood together
	  stairs   the winding stairs of the Catacombs: a bearer under every step, from the pillar to the wall
	  winch    (part of kit) the winch of the Stables gate, tools/blender/make_winch.py
	  houses   the slot between two storeys gets its course; stacks that stood in a wall's foot are moved out
	  lamps    the lamps and torches of the yards a third weaker (they burned the walls beside them white)
	  bars     the lit tower windows: an iron grille before the light, which was a flat orange strip, and the light a little lower
	  hung     small things: hooks, boards, mangers, torches, arrows get what holds them, or are put where they are held

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local ServerStorage = game:GetService("ServerStorage")
local InsertService = game:GetService("InsertService")

local V = Vector3.new
local M = Enum.Material
local rad = math.rad
local rng = Random.new(812)
local GROUND = 2

local RUIN_ASSET, WAGON_ASSET, WINCH_ASSET, TEMPER_ASSET = 109809811689997, 77307853260781, 73476266030293, 105282792185970

local B = (workspace :: any).Gameplay.Battleground
local D = B.Decorations

type Look = { m: Enum.Material, color: Color3, v: string? }
local PALE: Look = { m = M.Slate, color = Color3.fromRGB(112, 108, 100) }
local WARM: Look = { m = M.Slate, color = Color3.fromRGB(98, 92, 82) }
local DARK: Look = { m = M.Slate, color = Color3.fromRGB(60, 59, 60) }
local ASH: Look = { m = M.Slate, color = Color3.fromRGB(20, 19, 19) }
local RUIN: Look = { m = M.Slate, color = Color3.fromRGB(120, 114, 104) }
local POST: Look = { m = M.Wood, color = Color3.fromRGB(110, 92, 74), v = "TLK_OakBeam" }
local WOOD: Look = { m = M.Wood, color = Color3.fromRGB(116, 98, 82), v = "TLK_OakBeam1" }
local IRON: Look = { m = M.Metal, color = Color3.fromRGB(96, 90, 84), v = "TLK_OldIron" }
local CORD: Look = { m = M.Fabric, color = Color3.fromRGB(130, 114, 88), v = "TLK_Burlap" }

local PIECES: { [string]: Look } = {
	Shaft_1 = RUIN, Shaft_2 = RUIN, Shaft_3 = RUIN, Stump_Stone = RUIN, Scree_Stone = RUIN, Parapet_1 = RUIN, Parapet_2 = RUIN,
	GateArch_Ring = PALE, GateArch_Wall = { m = M.Slate, color = Color3.fromRGB(84, 82, 79) }, Grille_Wood = POST, Grille_Iron = IRON,
	WindowArch_Stone = PALE, WindowArch_Hood = DARK, WindowArch_Dark = ASH, Arms_Wood = WOOD, Arms_Iron = IRON, Arms_Cord = CORD,
}
local WAGON: { [string]: Look } = { Wagon_Bed = { m = M.Wood, color = Color3.fromRGB(128, 106, 82), v = "TLK_OakBeam3" }, Wagon_Wood = { m = M.Wood, color = Color3.fromRGB(118, 96, 74), v = "TLK_OakBeam3" }, Wagon_Iron = IRON }

local function store(): Folder
	local assets = (ServerStorage :: any).Assets
	local f = assets:FindFirstChild("RuinKit")
	if not f then
		f = Instance.new("Folder")
		f.Name = "RuinKit"
		f.Parent = assets
	end
	return f
end

local function load(id: number): Instance
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(id)
	end)
	return if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(id)
end
local function take(raw: Instance, looks: { [string]: Look }, frame: CFrame)
	for name, look in looks do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		assert(d, "MendStone: the asset has no " .. name)
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color = look.m, look.v or "", look.color
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, true
		p.CollisionFidelity = Enum.CollisionFidelity.Hull
		p.RenderFidelity = Enum.RenderFidelity.Automatic
		p:SetAttribute("Own", frame:ToObjectSpace(d.CFrame))
		p.Parent = store()
	end
end

local WINCH: { [string]: Look } = {
	Frame_Wood = POST, Frame_Iron = IRON, Drum_Wood = WOOD, Drum_Rope = CORD, Drum_Iron = IRON, Crank_Wood = WOOD, Crank_Iron = IRON,
}

local TEMPER: { [string]: Look } = {
	Grind_Wood = POST, Grind_Stone = PALE, Grind_Iron = IRON,
	FileBlock_Wood = WOOD, FileBlock_Iron = IRON, PommelBlock_Wood = WOOD, PommelBlock_Iron = IRON,
}

-- the frame of an asset that carries its three marks: <name>_M0 the zero, _MX and _MY its axes
local function marked(raw: Instance, name: string): CFrame
	local function at(mark: string): Vector3
		return (raw:FindFirstChild(name .. mark, true) :: BasePart).Position
	end
	local o = at("_M0")
	local x = (at("_MX") - o).Unit
	local y = at("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	return CFrame.fromMatrix(o, x, y, x:Cross(y))
end

-- the winch of the Stables gate (tools/blender/make_winch.py): Server/World/WinchService sets it down
local function winch(): string
	for _, p in store():GetChildren() do
		if p.Name:sub(1, 5) == "Winch" then
			p:Destroy()
		end
	end
	local raw = load(WINCH_ASSET)
	take(raw, WINCH, marked(raw, "Winch"))
	raw:Destroy()
	-- its foot, its axle and the handle's square end each carry their own zero already: only the names are made plain
	for name in WINCH do
		(store() :: any)[name].Name = "Winch" .. name
	end
	return "winch: 7 pieces"
end

-- the three ways to finish a blade before the smithy (tools/blender/make_temper.py): Server/World/Trial/Forge sets them down
local function temper(): string
	for name in TEMPER do
		local old = store():FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local raw = load(TEMPER_ASSET)
	take(raw, TEMPER, marked(raw, "Temper"))
	raw:Destroy()
	-- the old grindstone in the yard was a cylinder on two blocks, and it did nothing
	local yard = D.Area5:FindFirstChild("SmithYard")
	local old = yard and yard:FindFirstChild("Grindstone")
	if old then
		old.Parent = (ServerStorage :: any).Assets.Retired
	end
	return "temper: 7 pieces" .. (if old then ", the old grindstone put away" else "")
end

local function kit(): string
	store():ClearAllChildren()
	local raw = load(RUIN_ASSET)
	local function at(name: string): Vector3
		return (raw:FindFirstChild(name, true) :: BasePart).Position
	end
	local o = at("Ruin_M0")
	local x = (at("Ruin_MX") - o).Unit
	local y = at("Ruin_MY") - o
	y = (y - x * y:Dot(x)).Unit
	take(raw, PIECES, CFrame.fromMatrix(o, x, y, x:Cross(y)))
	raw:Destroy()
	-- the wagon has no markers. Its bed lies about its own middle, 2.3 over the ground; the shafts point to -Z, so the whole
	-- reaches farther there than its bed does
	raw = load(WAGON_ASSET)
	local bed = raw:FindFirstChild("Wagon_Bed", true) :: BasePart
	local wood = raw:FindFirstChild("Wagon_Wood", true) :: BasePart
	local iron = raw:FindFirstChild("Wagon_Iron", true) :: BasePart
	local ahead = wood.Position - bed.Position
	ahead = V(ahead.X, 0, ahead.Z).Unit
	local foot = math.min(wood.Position.Y - wood.Size.Y / 2, iron.Position.Y - iron.Size.Y / 2)
	take(raw, WAGON, CFrame.lookAlong(V(bed.Position.X, foot, bed.Position.Z), ahead))
	raw:Destroy()
	winch()
	temper()
	return "kit: " .. #store():GetChildren() .. " pieces"
end

-- a piece of the kit, its own zero and axes at `at`, grown by `s` along its own axes
local function piece(name: string, at: CFrame, parent: Instance, s: Vector3?): MeshPart
	local k = (store() :: any)[name] :: MeshPart
	local own = k:GetAttribute("Own") :: CFrame
	local p = k:Clone()
	p:SetAttribute("Own", nil)
	if s then
		local function along(a: Vector3): number
			return math.abs(a.X) * s.X + math.abs(a.Y) * s.Y + math.abs(a.Z) * s.Z
		end
		p.Size = p.Size * V(along(own.RightVector), along(own.UpVector), along(own.LookVector))
		own = own.Rotation + own.Position * s
	end
	p.CFrame = at * own
	p.Parent = parent
	return p
end
local function shade(p: BasePart, k: number)
	local h, s, v = p.Color:ToHSV()
	p.Color = Color3.fromHSV(h, s, math.clamp(v * k, 0, 1))
end
local function model(parent: Instance, name: string, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = at
	m.Parent = parent
	return m
end
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, look: Look): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanTouch = false, false
	p.Size = size
	p.CFrame = cf
	p.Material, p.MaterialVariant, p.Color = look.m, look.v or "", look.color
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, look: Look): Part
	return part(parent, name, V(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.95 then V(1, 0, 0) else V(0, 1, 0)), look)
end

--==========================================================================
-- the arches
--==========================================================================
local function arches(): string
	local gates, heads = 0, 0
	for k = 1, 8 do
		local passage = B["Chamber" .. k].Structure:FindFirstChild("Passage")
		if passage and passage:FindFirstChild("Voussoir") then
			local spring, zed = math.huge, 0
			for _, d in passage:GetChildren() do
				if d.Name == "Voussoir" then
					spring, zed = math.min(spring, d.Position.Y), d.Position.Z
				end
			end
			for _, d in passage:GetChildren() do
				if d.Name == "Voussoir" or d.Name == "Bar" then
					d:Destroy()
				end
			end
			local at = CFrame.new(passage.Span.Position.X, spring, zed)
			local ring = piece("GateArch_Ring", at, passage)
			local wall = piece("GateArch_Wall", at, passage)
			ring.Name, wall.Name = "GateArch", "GateArchWall"
			wall.Color, wall.Material = passage.Span.Color, passage.Span.Material
			gates += 1
			task.wait()
		end
	end
	-- the towers: a window is an Opening 9 high, a door a Doorway 14 high; the arch's stones stand round the middle of its head
	for _, d in B:GetDescendants() do
		if d:IsA("Part") and (d.Name == "Opening" or d.Name == "Doorway") and d.Parent then
			local w = d.Size.X
			local head = d.CFrame * CFrame.new(0, d.Size.Y / 2, 0)
			local old = {}
			for _, q in d.Parent:GetChildren() do
				if (q.Name == "Voussoir" or q.Name == "Hood") and q:IsA("Part") and (q.Position - head.Position).Magnitude < w / 2 + 3.6 then
					table.insert(old, q)
				end
			end
			if #old > 0 then
				for _, q in old do
					q:Destroy()
				end
				local s = V(w / 4, w / 4, 1)
				local z = head * CFrame.new(0, 0, if d.Name == "Doorway" then 0.2 else 0)
				for _, n in { "WindowArch_Stone", "WindowArch_Hood", "WindowArch_Dark" } do
					if n == "WindowArch_Hood" and w > 6 then
						continue -- (over a door this wide the tower's wall bends away from it: its ends stood off in the air)
					end
					local p = piece(n, z, d.Parent, s)
					p.CanQuery = false
					p.CastShadow = n == "WindowArch_Hood"
					if n == "WindowArch_Dark" then
						p.Color, p.Material = d.Color, d.Material
					end
				end
				heads += 1
				if heads % 40 == 0 then
					task.wait()
				end
			end
		end
	end
	return ("arches: %d gates, %d windows and doors"):format(gates, heads)
end

--==========================================================================
-- broken stone
--==========================================================================
local function boulder(parent: Instance, size: Vector3, cf: CFrame, colour: Color3, solid: boolean?): MeshPart
	local works = (ServerStorage :: any).Assets.WorksKit
	local p = works["Boulder_" .. rng:NextInteger(1, 4)]:Clone() :: MeshPart
	p:SetAttribute("Own", nil)
	p.Name = "BrokenStone"
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.CanCollide = solid ~= false
	p.CanQuery = true
	p.CollisionFidelity = Enum.CollisionFidelity.Hull
	p.Parent = parent
	return p
end
local function stones(): string
	local n = 0
	for _, d in B:GetDescendants() do
		if d:IsA("Part") and d.Parent and (d.Name == "CollapsedStair" or (d.Name == "Stone" and d.Parent.Name == "Rubble")) then
			local s = d.Size
			local small = math.min(s.X, s.Y, s.Z)
			-- a slab of a stone is no stone: none thinner than half its breadth
			boulder(d.Parent, V(math.max(s.X, small), math.max(s.Y, (s.X + s.Z) * 0.3), s.Z) * 1.08, d.CFrame * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Color3.fromRGB(104, 99, 90):Lerp(Color3.fromRGB(74, 71, 67), rng:NextNumber()), d.CanCollide)
			d:Destroy()
			n += 1
			if n % 60 == 0 then
				task.wait()
			end
		end
	end
	return "stones: " .. n
end

-- the heads of the two slopes end in a straight cut where they are wider than the tower: broken stone lies along it
local function skirts(): string
	local m = D.Area8.FallenTower
	if m:GetAttribute("Skirts") then
		return "skirts: done before"
	end
	m:SetAttribute("Skirts", true)
	local n = 0
	for _, scree in m:GetChildren() do
		if scree.Name == "Scree" then
			local own = (store() :: any).Scree_Stone:GetAttribute("Own") :: CFrame
			local at = scree.CFrame * (own.Rotation:Inverse())
			at = at.Rotation + V(scree.Position.X, GROUND, scree.Position.Z)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { scree }
			for _, side in { -1, 1 } do
				for x = 6.5, 16.5, 1.25 do
					local top = (at * CFrame.new(side * x, 30, -13.6)).Position
					local hit = workspace:Raycast(top, V(0, -40, 0), params)
					local h = if hit then hit.Position.Y - GROUND else 0
					local y = 0.4
					repeat
						local s = rng:NextNumber(2.3, 4)
						boulder(m, V(s * 1.15, s * 0.9, s), at * CFrame.new(side * (x + rng:NextNumber(-0.5, 0.5)), math.min(y, math.max(h - 0.5, 0.4)), -14.2 - rng:NextNumber(0, 0.7)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6), rng:NextNumber(-0.5, 0.5)), Color3.fromRGB(120, 114, 104):Lerp(Color3.fromRGB(84, 81, 75), rng:NextNumber()))
						y += s * 0.62
						n += 1
					until y > h
				end
			end
		end
	end
	return "skirts: " .. n
end

--==========================================================================
-- the tower that came down (area 8)
--==========================================================================
local function tower(): string
	local m = D.Area8:FindFirstChild("FallenTower")
	if not m or not m:FindFirstChild("Drum") then
		return "tower: done before"
	end
	local keep = { BannerPole = true }
	for _, d in m:GetChildren() do
		if not keep[d.Name] then
			d:Destroy()
		end
	end
	local X0, Z = -78, -1905
	local R = 8.6
	local AXIS = GROUND + R - 0.9 -- it broke the ground it fell on
	local TOP = AXIS + R + 0.05
	local stump = piece("Stump_Stone", CFrame.new(X0, GROUND, Z) * CFrame.Angles(0, rad(-20), 0), m)
	stump.CanCollide = true
	stump.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
	local from, long = X0 + 12, 22.4
	for i = 1, 5 do
		local at = CFrame.new(from + (i - 0.5) * long, AXIS - rng:NextNumber(0, 0.3), Z + rng:NextNumber(-0.7, 0.7)) * CFrame.Angles(0, rad(rng:NextNumber(-2.2, 2.2)), rad(rng:NextNumber(-0.8, 0.8))) * CFrame.Angles(i * 1.3, 0, 0)
		local p = piece("Shaft_" .. ((i - 1) % 3 + 1), at, m)
		p.Name = "Shaft"
		p.CanCollide = true
		shade(p, rng:NextNumber(0.9, 1.08))
		task.wait()
	end
	local far = from + 5 * long
	-- the way along its back, over the breaks: a hand's breadth under the stones, and no wider than the back is flat
	local walk = part(m, "Walk", V(far - from - 1, 0.6, 6), CFrame.new((from + far) / 2, TOP - 0.75, Z), RUIN)
	walk.Transparency, walk.CanCollide, walk.CastShadow = 1, true, false
	-- the two slopes: from the north, near the stump, and from the east, at the crown. Their heads lie on its back
	for _, at in { CFrame.new(X0 + 20, GROUND, Z + 1.5 + 13.5), CFrame.new(far - 1.5 + 13.5, GROUND, Z) * CFrame.Angles(0, rad(90), 0) } do
		local p = piece("Scree_Stone", at, m, V(1, (TOP - GROUND) / 16.2, 1))
		p.Name = "Scree"
		p.CanCollide = true
		shade(p, 0.96)
		task.wait()
	end
	-- at the breaks, and round about: what came off it
	local grey = Color3.fromRGB(120, 114, 104)
	for i = 0, 5 do
		local x = from + i * long + (if i == 0 then -1.6 elseif i == 5 then 1 else 0)
		for _, side in { -1, 1 } do
			for _ = 1, 3 do
				local s = rng:NextNumber(1.6, 3.6)
				local z = side * rng:NextNumber(7, 11)
				if not (side > 0 and x > -76 and x < -40) then
					boulder(m, V(s * 1.2, s * 0.9, s), CFrame.new(x + rng:NextNumber(-3, 3), GROUND + s * 0.24, Z + z) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), grey:Lerp(Color3.fromRGB(80, 77, 72), rng:NextNumber()))
				end
			end
		end
	end
	-- pieces of the crown, thrown
	for i, q in { { far + 6, -17, 1, 88, 20 }, { far + 16, -13, 2, 0, 65 }, { far + 24, 12, 1, 90, -35 }, { far + 5, 18, 2, 86, 140 }, { far + 33, -5, 2, 0, 200 } } do
		local lying = q[4] > 1
		local at = CFrame.new(q[1], GROUND + (if lying then 1.05 else -0.25), Z + q[2]) * CFrame.Angles(0, rad(q[5]), 0) * CFrame.Angles(rad(q[4]), 0, rad(if lying then 0 else 7))
		local p = piece("Parapet_" .. q[3], at, m)
		p.Name = "Parapet"
		p.CanCollide = true
		shade(p, 0.9 + i * 0.03)
	end
	local pole = m:FindFirstChild("BannerPole")
	if pole then
		pole.CFrame = CFrame.new(-14, TOP + 0.12, Z + 1.2) * CFrame.Angles(0, rad(12), rad(0.6))
	end
	return "tower: down again, in stone"
end

--==========================================================================
-- the wagons
--==========================================================================
local function wagon(parent: Instance, at: CFrame, s: number): Model
	local m = model(parent, "Wagon", at)
	for _, n in { "Wagon_Bed", "Wagon_Wood", "Wagon_Iron" } do
		local p = piece(n, at, m, V(s, s, s))
		p.CanQuery = false
	end
	-- what one walks into: its bed with its sides, and each wheel
	local body = part(m, "Body", V(4.7, 2.2, 7.8) * s, at * CFrame.new(0, 3 * s, 0), WOOD)
	local bodies = { body }
	for _, z in { 2.35, -2.35 } do
		table.insert(bodies, part(m, "Body", V(5.6, 2.8, 2.6) * s, at * CFrame.new(0, 1.4 * s, z * s), WOOD))
	end
	for _, p in bodies do
		p.Transparency, p.CanCollide, p.CastShadow = 1, true, false
	end
	return m
end
local function wagons(): string
	local S = 1.2
	local done, kept = 0, {}
	local list = {}
	for a = 1, 9 do
		for _, d in D["Area" .. a]:GetDescendants() do
			if d:IsA("Model") and d.Name == "Cart" then
				table.insert(list, { a, d })
			end
		end
	end
	for i, it in list do
		local a, cart = it[1], it[2]
		local box, size = cart:GetBoundingBox()
		local look = cart:GetPivot().LookVector
		local up = cart:GetPivot().UpVector
		local over = up.Y < 0.5
		local flat = if over then V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit else V(look.X, 0, look.Z).Unit
		local floor = if over then GROUND else box.Y - size.Y / 2
		local base = CFrame.lookAlong(V(box.X, floor, box.Z), flat)
		-- standing: as the old one stood, or turned about, or across: the first way in which it touches nothing
		local best, hits = nil, math.huge
		local others = OverlapParams.new()
		others.FilterType = Enum.RaycastFilterType.Exclude
		others.FilterDescendantsInstances = { cart, workspace.Terrain }
		for _, turn in { 0, 180, 25, -25, 90, -90, 155, -155 } do
			for _, slide in { V(0, 0, 0), V(0, 0, 2.4), V(0, 0, -2.4) } do
				local at = base * CFrame.Angles(0, rad(turn), 0) * CFrame.new(slide)
				local n = 0
				for _, q in workspace:GetPartBoundsInBox(at * CFrame.new(0, 2.6 * S, -2 * S), V(5.8, 3.6, 12.2) * S, others) do
					if q.Transparency < 1 and not q:IsDescendantOf(cart) and q.Size.Y > 0.3 then
						n += 1
					end
				end
				if n < hits then
					best, hits = at, n
				end
			end
			if hits == 0 then
				break
			end
		end
		if over then
			-- thrown over: on its side (its rail and its wheels on the ground), or on its back
			local back = i % 3 == 0
			local lie = if back then CFrame.new(0, 4.043 * S - 0.08, 0) * CFrame.Angles(0, 0, rad(180)) else CFrame.new(0, 3.179 * S - 0.1, 0) * CFrame.Angles(0, 0, rad(102))
			wagon(cart.Parent, best * lie, S)
			cart:Destroy()
			done += 1
		elseif hits <= 1 then
			wagon(cart.Parent, best, S)
			cart:Destroy()
			done += 1
		else
			table.insert(kept, ("area %d (%d, %d) touches %d"):format(a, box.X, box.Z, hits))
		end
	end
	return ("wagons: %d; left as they were: %s"):format(done, if #kept > 0 then table.concat(kept, "; ") else "none")
end

local function arms(): string
	local n = 0
	for _, d in D:GetDescendants() do
		if d:IsA("Model") and d.Name == "StandOfArms" and d:FindFirstChild("Head") then
			local mid, k = V(0, 0, 0), 0
			for _, q in d:GetChildren() do
				if q.Name == "Spear" then
					mid += q.Position
					k += 1
				end
			end
			mid /= k
			d:ClearAllChildren()
			local at = CFrame.new(mid.X, GROUND, mid.Z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
			for _, name in { "Arms_Wood", "Arms_Iron", "Arms_Cord" } do
				piece(name, at, d).CanQuery = false
			end
			n += 1
		end
	end
	return "arms: " .. n
end

--==========================================================================
-- the winding stairs of the Catacombs
--==========================================================================
local function stairs(): string
	local n = 0
	for _, way in D.Area4.Catacombs.Stairs:GetChildren() do
		local steps, core = way:FindFirstChild("Steps"), way:FindFirstChild("Core")
		if steps and core and not steps:FindFirstChild("Bearer") then
			for _, s in steps:GetChildren() do
				if s.Name == "Step" then
					-- a beam let into the pillar and into the wall, under the back half of the step
					local out = V(s.Position.X - core.Position.X, 0, s.Position.Z - core.Position.Z)
					local dir = out.Unit
					local reach = out.Magnitude + s.Size.X / 2 + 1.6
					local mid = V(core.Position.X, s.Position.Y - 0.36, core.Position.Z) + dir * (reach / 2)
					local p = part(steps, "Bearer", V(reach, 0.42, 0.5), CFrame.fromMatrix(mid, dir, V(0, 1, 0)), { m = M.Wood, color = Color3.fromRGB(82, 66, 50):Lerp(Color3.fromRGB(104, 84, 62), rng:NextNumber()) })
					p.CanQuery = false
					n += 1
				end
			end
		end
	end
	return "stairs: " .. n .. " bearers"
end

--==========================================================================
-- small things that hung on nothing
--==========================================================================
local function hung(): string
	local n = 0
	for _, d in B:GetDescendants() do
		if d.Name == "WindowArch_Hood" and math.max(d.Size.X, d.Size.Z) > 12 then
			d:Destroy()
		end
	end
	local function once(m: Instance): boolean
		if m:GetAttribute("Mended") then
			return false
		end
		m:SetAttribute("Mended", true)
		return true
	end
	for _, d in D:GetDescendants() do
		if d:IsA("Model") and d.Name == "ForgeHearth" and once(d) then
			-- the smith's hood leaned the wrong way: its beam hung before it by itself
			local hood = d:FindFirstChild("Hood")
			if hood then
				hood.CFrame *= CFrame.Angles(rad(-56), 0, 0)
				n += 1
			end
		end
	end
	local forge = D.Area2:FindFirstChild("Forge", true)
	if forge and forge:FindFirstChild("ToolBoard") and once(forge) then
		for _, d in forge:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "ToolBoard" or d.Name == "Horseshoe") and math.abs(d.Position.X + 124) < 0.5 then
				d.CFrame += V(-0.32, 0, 0) -- flat on the posts of the wall
			end
		end
		n += 1
	end
	local stand = D.Area1:FindFirstChild("LastStand", true)
	if stand and once(stand) then
		local pole, flag = stand:FindFirstChild("BannerPole"), stand:FindFirstChild("Banner")
		if pole and flag then
			-- the cloth to the staff: its near edge on it
			local axis = if pole.Size.X > pole.Size.Y then pole.CFrame.RightVector else pole.CFrame.UpVector
			local t = (flag.Position.Y - pole.Position.Y) / (if math.abs(axis.Y) > 0.05 then axis.Y else 1)
			local on = pole.Position + axis * math.clamp(t, -6, 6)
			local side = if flag.Size.Z > flag.Size.X then flag.CFrame.LookVector else flag.CFrame.RightVector
			local half = math.max(flag.Size.Z, flag.Size.X) / 2
			local a, b = flag.Position + side * half, flag.Position - side * half
			local near = if (V(a.X, on.Y, a.Z) - on).Magnitude < (V(b.X, on.Y, b.Z) - on).Magnitude then a else b
			flag.CFrame += V(on.X - near.X, 0, on.Z - near.Z)
			n += 1
		end
	end
	local hall = D.Area7:FindFirstChild("MarketHall", true)
	if hall and once(hall) then
		for _, d in hall:GetChildren() do
			if d.Name == "Pan" and d:IsA("BasePart") then
				local top = V(d.Position.X, 10.15, d.Position.Z)
				for k = 0, 2 do
					local a = k / 3 * math.pi * 2
					rod(hall, "PanChain", top, d.Position + V(math.cos(a) * 0.62, 0, math.sin(a) * 0.62), 0.06, IRON)
				end
				n += 1
			end
		end
	end
	local far: Instance? = nil
	for _, m in D.Area7:GetDescendants() do
		if m:IsA("Model") and m.Name == "Bunting" then
			local r = m:FindFirstChild("Rope")
			if r and math.abs((r :: BasePart).Position.X + 77) < 0.6 and math.abs((r :: BasePart).Position.Z + 1546) < 8 then
				far = m
			end
		end
	end
	if far and once(far) then
		rod(far, "Tie", V(-77, 12.9, -1540.6), V(-77, 13.5, -1539.5), 0.1, CORD)
		rod(far, "Tie", V(-77, 12.9, -1552.5), V(-77, 13.1, -1553.2), 0.1, CORD)
		n += 1
	end
	for _, m in D.Area8:GetDescendants() do
		if m:IsA("Model") and m.Name == "LanternPost" then
			local base = m:FindFirstChild("Post_Stone", true)
			if base and (base.Position - V(-24.1, 2, -1873.3)).Magnitude < 1 and once(m) then
				m:PivotTo(m:GetPivot() + V(0, -1.2, 0)) -- the road is worn hollow there
				n += 1
			end
		end
	end
	-- the torches of the hall hung between the pillars
	local keep = D.Area9:FindFirstChild("Hall", true)
	if keep and once(keep) then
		for _, d in keep:GetChildren() do
			if d:IsA("BasePart") and (d.Name:find("^Torch") or d.Name == "Flame") and math.abs(math.abs(d.Position.X) - 9.1) < 0.8 and math.abs(d.Position.Y - 35) < 2.2 then
				local out = if d.Position.X > 0 then 0.42 else -0.42
				d.CFrame += V(out, 0, if d.Position.Z > -2190 then 6 else -6)
				n += 1
			end
		end
	end
	-- what had lain on the old carts is set down beside the wagons
	for a, at in { [1] = V(103, 6, -26), [2] = V(-85, 5, -248) } do
		local area = D["Area" .. a]
		if not area:GetAttribute("Unloaded") then
			area:SetAttribute("Unloaded", true)
			for _, d in area:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "body_geom" and (d.Position - at).Magnitude < 1.5 then
					local best, seen = nil, math.huge
					local others = OverlapParams.new()
					others.FilterType = Enum.RaycastFilterType.Exclude
					others.FilterDescendantsInstances = { d, workspace.Terrain }
					for r = 0, 10, 2 do
						for k = 0, 11 do
							local g = k / 12 * math.pi * 2
							local spot = V(d.Position.X + math.cos(g) * r, GROUND + d.Size.Y / 2, d.Position.Z + math.sin(g) * r)
							local hits = 0
							for _, q in workspace:GetPartBoundsInBox(CFrame.new(spot), d.Size - V(0, 0.6, 0), others) do
								hits += if q.Size.Y > 0.3 then 1 else 0
							end
							if hits < seen then
								best, seen = spot, hits
							end
						end
					end
					d.CFrame = d.CFrame.Rotation + best
					n += 1
				end
			end
		end
	end
	-- the caps of the stair turrets stood a stud over them
	local float0 = (_G :: any).Float
	if float0 then
		for k = 1, 9 do
			for _, h in float0.scan(B["Chamber" .. k]) do
				if h.below > 0 and h.below < 3 and h.names:find("Cap") then
					for _, p in h.parts do
						p.CFrame += V(0, -(h.below + 0.05), 0)
					end
					n += 1
				end
			end
			task.wait()
		end
	end
	-- the field hospital's table stood round the tent's pole, and a barrel in the tent's rope
	do
		local camp = D.Area8.Camp
		if not camp:GetAttribute("Mended") then
			camp:SetAttribute("Mended", true)
			for _, d in camp:GetDescendants() do
				if d:IsA("BasePart") and (d.Name == "Bandage" or d.Name == "body_geom") and math.abs(d.Position.X + 99) < 2.2 and math.abs(d.Position.Z + 1852) < 2.4 then
					d.CFrame += V(0, 0, 3.3)
				elseif d:IsA("BasePart") and (d.Position - V(-90.4, 4, -1851)).Magnitude < 1.6 and d.Parent.Name ~= "Tent" then
					d.CFrame += V(2.4, 0, -2)
				end
			end
		end
	end
	local function mark(p: Instance)
		n += 1
		return p
	end
	-- bars of hooks: two irons up to the ceiling's beams
	for _, d in D:GetDescendants() do
		if d.Name == "HookBar" and d:IsA("BasePart") and not d:GetAttribute("Held") then
			d:SetAttribute("Held", true)
			local len = math.max(d.Size.X, d.Size.Z)
			local axis = if d.Size.X >= d.Size.Z then d.CFrame.RightVector else d.CFrame.LookVector
			local joist = math.huge
			for _, q in d.Parent:GetChildren() do
				if q.Name == "Joist" and q:IsA("BasePart") then
					local under = q.Position.Y - q.Size.Y / 2
					if under > d.Position.Y - 0.5 then
						joist = math.min(joist, under)
					end
				end
			end
			if joist < d.Position.Y + 8 then
				for _, s in { -0.42, 0.42 } do
					local p = d.Position + axis * (len * s)
					mark(rod(d.Parent, "Hanger", p, V(p.X, joist + 0.3, p.Z), 0.12, IRON))
				end
			end
		elseif d.Name == "Manger" and d:IsA("BasePart") and not d:GetAttribute("Held") then
			-- a manger stands on four legs
			d:SetAttribute("Held", true)
			local floor = workspace:Raycast(d.Position - V(0, d.Size.Y / 2 + 0.05, 0), V(0, -8, 0))
			local y = if floor then floor.Position.Y else d.Position.Y - 3.2
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					local p = (d.CFrame * CFrame.new(x * (d.Size.X / 2 - 0.2), 0, z * (d.Size.Z / 2 - 0.2))).Position
					mark(rod(d.Parent, "MangerLeg", V(p.X, y - 0.1, p.Z), V(p.X, d.Position.Y + d.Size.Y / 2 - 0.1, p.Z), 0.36, POST))
				end
			end
		end
	end
	-- arrows and other clutter a third of a stud up: let down until it stands
	local float = (_G :: any).Float
	if float then
		for a = 1, 9 do
			if a ~= 4 then
				for _, h in float.scan(D["Area" .. a]) do
					local small = h.size.Magnitude < 6
					if h.below > 0 and h.below < 0.7 and small then
						for _, p in h.parts do
							p.CFrame += V(0, -(h.below + 0.18), 0)
						end
						n += 1
					end
				end
			end
		end
	end
	return "hung: " .. n
end

--==========================================================================
-- 8. HOUSES: the open slot between two storeys, stacks that stood in a wall
--==========================================================================
local function houses(): string
	local n, moved = 0, 0
	for _, d in D:GetDescendants() do
		if d.Name == "StoreyCourse" then
			d:Destroy()
		elseif d:GetAttribute("StoreyFilled") then
			d:SetAttribute("StoreyFilled", nil)
		end
	end
	for _, joist in D:GetDescendants() do
		if joist.Name ~= "Joist" or not joist:IsA("BasePart") or joist.Parent:GetAttribute("StoreyFilled") then
			continue
		end
		local house = joist.Parent
		house:SetAttribute("StoreyFilled", true)
		-- the joists of this house, by height
		local rows: { [number]: { lo: number, hi: number, x0: number, x1: number, z0: number, z1: number } } = {}
		for _, j in house:GetChildren() do
			if j.Name == "Joist" and j:IsA("BasePart") then
				local a = (j.CFrame * CFrame.new(0, 0, j.Size.Z / 2)).Position
				local b = (j.CFrame * CFrame.new(0, 0, -j.Size.Z / 2)).Position
				local key = math.round(j.Position.Y * 10)
				local r = rows[key] or { lo = j.Position.Y - 0.4, hi = j.Position.Y + 0.4, x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
				r.x0, r.x1 = math.min(r.x0, a.X, b.X), math.max(r.x1, a.X, b.X)
				r.z0, r.z1 = math.min(r.z0, a.Z, b.Z), math.max(r.z1, a.Z, b.Z)
				rows[key] = r
			end
		end
		for _, r in rows do
			-- is there a storey above? (its sills lie on the joists)
			local above = false
			for _, s in house:GetDescendants() do
				if s:IsA("BasePart") and s.Name == "Sill" and math.abs(s.Position.Y - s.Size.Y / 2 - r.hi) < 0.3 or (s:IsA("BasePart") and s.Name == "Sill" and math.abs(s.Position.Y - 0.5 - r.hi) < 0.35) then
					above = true
					break
				end
			end
			if not above then
				continue
			end
			for _, w in house:GetDescendants() do
				if w:IsA("Part") and (w.Name == "Masonry" or w.Name == "Plate") and math.abs(w.CFrame.UpVector.Y) + math.abs(w.CFrame.RightVector.Y) > 0.99 then
					local up = if math.abs(w.CFrame.UpVector.Y) > 0.99 then w.Size.Y else w.Size.X
					local p = w.Position
					if math.abs(p.Y + up / 2 - r.lo) < 0.12 and p.X > r.x0 - 14 and p.X < r.x1 + 14 and p.Z > r.z0 - 14 and p.Z < r.z1 + 14 then
						-- a course as long as the piece under it, a hand back from its face, so the joists' ends still stand out
						local flat = if math.abs(w.CFrame.UpVector.Y) > 0.99 then V(w.Size.X, 0, w.Size.Z) else V(w.Size.Y, 0, w.Size.Z)
						local rot = if math.abs(w.CFrame.UpVector.Y) > 0.99 then w.CFrame.Rotation else w.CFrame.Rotation * CFrame.Angles(0, 0, rad(90))
						local long = math.max(flat.X, flat.Z)
						local thick = math.max(0.3, math.min(flat.X, flat.Z) - 0.36)
						local size = if flat.X >= flat.Z then V(long, r.hi - r.lo, thick) else V(thick, r.hi - r.lo, long)
						if long > 0.5 then
							local f = part(house, "StoreyCourse", size, CFrame.new(p.X, (r.lo + r.hi) / 2, p.Z) * rot, WOOD)
							f.Material, f.MaterialVariant, f.Color = w.Material, w.MaterialVariant, w.Color:Lerp(Color3.new(0, 0, 0), 0.18)
							n += 1
						end
					end
				end
			end
		end
		if n % 40 == 0 then
			task.wait()
		end
	end
	-- a stack of firewood, or sacks, that stood partly inside a wall's foot
	if not D:GetAttribute("StacksMoved") then
		D:SetAttribute("StacksMoved", true)
		for _, j in { { 2, V(142.2, 3.4, -293.5), V(0, 0, 1.4) }, { 2, V(-150.2, 3.4, -411.5), V(0, 0, -1.4) }, { 5, V(-56.5, 3.4, -1037.8), V(0, 0, -1.4) }, { 3, V(-102, 3.5, -563.8), V(1.1, 0, 0) }, { 3, V(-102.3, 5.6, -563.7), V(1.1, 0, 0) }, { 3, V(-102.8, 4.5, -566), V(1.1, 0, -1) }, { 3, V(-103.5, 3.5, -566.1), V(1.1, 0, -1) }, { 3, V(-33.5, 3.5, -520.5), V(0, 0, -0.8) } } do
			for _, p in D["Area" .. j[1]]:GetDescendants() do
				if p:IsA("BasePart") and p.Name == "body_geom" and (p.Position - j[2]).Magnitude < 0.8 then
					p.CFrame += j[3]
					moved += 1
				end
			end
		end
	end
	-- the Marshal's house (area 8): its stone was the very grey of the castle wall behind it, and from afar its upper storey
	-- hung in the air. A darker, warmer stone.
	for _, d in D.Area8.MarshalsHouse:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Slate and not d:GetAttribute("Toned") then
			local g = (d.Color.R + d.Color.G + d.Color.B) / 3
			d.Color = Color3.new(g * 0.78, g * 0.66, g * 0.52)
			d:SetAttribute("Toned", true)
		end
	end
	return ("houses: %d courses, %d stacks"):format(n, moved)
end

-- A lit tower window was one flat strip of light. Now it burns behind iron: a standing bar and four across it.
local function bars(): string
	local n = 0
	for _, d in B:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Opening" and d.Material == M.Neon and not d:GetAttribute("Barred") then
			d:SetAttribute("Barred", true)
			d.Color = d.Color:Lerp(Color3.new(0, 0, 0), 0.3)
			local top = d:FindFirstAncestorWhichIsA("Model") or d.Parent :: Instance
			local half = d.Size / 2
			local high = 0
			for _, s in (d.Parent :: Instance):GetChildren() do
				if s.Name == "WindowArch_Dark" and s:IsA("BasePart") and (s.Position - d.Position).Magnitude < half.Y + 2 then
					s.Color = d.Color
					high = s.Size.Y
				end
			end
			local face = d.CFrame * CFrame.new(0, 0, half.Z - 0.05)
			local function bar(size: Vector3, at: CFrame)
				local p = part(top, "WindowBar", size, face * at, IRON)
				p.CanQuery, p.CastShadow = false, false
			end
			bar(V(0.17, d.Size.Y + high, 0.17), CFrame.new(0, high / 2, 0))
			for k = 0, 3 do
				bar(V(d.Size.X + 0.1, 0.14, 0.12), CFrame.new(0, -half.Y + (k + 0.75) * d.Size.Y / 3.6, 0.1))
			end
			n += 1
		end
	end
	-- The light was the red of a furnace (the developer: little red). A room with a fire and candles in it is amber.
	local warm = 0
	for _, d in B:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Barred") and not d:GetAttribute("Amber") then
			d:SetAttribute("Amber", true)
			local r = d.Color.R
			d.Color = Color3.new(r, r * 0.66, r * 0.31)
			for _, s in (d.Parent :: Instance):GetChildren() do
				if s.Name == "WindowArch_Dark" and s:IsA("BasePart") and (s.Position - d.Position).Magnitude < d.Size.Y / 2 + 2 then
					s.Color = d.Color
				end
			end
			warm += 1
		end
	end
	return "bars: " .. n .. " windows, " .. warm .. " made amber"
end

--[[
	Every lamp and torch of the yards shone so strongly that a pale wall beside it was a white sheet: no plaster, no thatch, no
	night (looked at in play, 2026-12-27). They give two thirds of it now. Not the small ones (a candle), not what is under
	the ground (configs/Catacombs has its own), not the sky's own fill and not the well's.
]]
local TAME = 0.62
local function lamps(): string
	local n = 0
	for _, d in B:GetDescendants() do
		if d:IsA("PointLight") and not d:GetAttribute("Tamed") and d.Brightness > 0.8 and d.Range >= 16 then
			local holder = d.Parent :: Instance
			local at = if holder:IsA("Attachment") then holder.WorldPosition elseif holder:IsA("BasePart") then holder.Position else nil
			if at and at.Y > -10 and holder.Name ~= "MoonFill" and holder.Name ~= "CurseLight" then
				d:SetAttribute("Tamed", d.Brightness)
				d.Brightness *= TAME
				n += 1
			end
		end
	end
	return "lamps: " .. n .. " tamed"
end

local PARTS: { [string]: () -> string } = { winch = winch, temper = temper, lamps = lamps, bars = bars, skirts = skirts, houses = houses, kit = kit, arches = arches, stones = stones, tower = tower, wagons = wagons, arms = arms, stairs = stairs, hung = hung }
return function(what: string): string
	local out = {}
	for _, name in if what == "all" then { "kit", "arches", "stones", "tower", "skirts", "wagons", "arms", "stairs", "hung", "houses", "bars", "lamps" } else what:split(" ") do
		table.insert(out, PARTS[name]())
		task.wait()
	end
	return table.concat(out, "\n")
end
