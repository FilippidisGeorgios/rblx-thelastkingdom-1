--[[
	BuildYards.luau (2026-12-30)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(game.ServerStorage.TLK_Tools.BuildYards.Source)()("all")
	       or one piece: "shelf" | "earth" | "stone" | "houses" | "kept" | "floats" | "things" | "water" | "dry"
	       (each may be run again at any time: it takes away what it made before)

	Builds the DROWNED YARDS (areas 2 and 3 as one place, docs/systems/DrownedYards.md) in the stables' and the kitchens' stead:

	  shelf    all of the old two areas goes, whole, to ServerStorage.Assets.Retired.Area2 / .Area3; five houses of the kitchens
	           stay where they stand (KEPT), and the torches on the castle's walls, which burn just over the water
	  earth    the cellar is filled again, the ground is mud, seven hollows keep their water, one mound carries the old tree
	  stone    the dam and its stair, the walls one walks on, the two quays of the wheels, the causeway, the breach in the
	           east of the cross-wall, the garden, the walls of the run
	  houses   two cottages, stables, dovecote, forge, sheds, the grain store, hay wains, the wood pile
	  kept     the houses that stayed: their fires go out, their feet are wet
	  floats   what floats (configs/Yards.Floats), each one model with an unseen solid under it
	  things   wheels, planks, barrels, lanterns, the page, the boat, the marks the trial asks for, the gate's planks, the dark
	  water    the lake, at its first height ("dry" takes it out again)

	Every number the game needs too stands in configs/Yards; the rest of the plan is here. The houses are made of the pieces of
	tools/BuildWards.luau (its `lib`), so they are of one hand with the other yards.

	Compass: north is +z. Heights: the ground is 2, the lake stands at 12, then at 7. What is walked on at 12 has its top at 13 to
	15.3; what is walked on at 7 has it at 8.

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

-- (a copy of the config is asked: what Studio has required once it keeps, and after a sync that would be the old one)
local fresh = ReplicatedStorage:WaitForChild("Config"):WaitForChild("Yards"):Clone()
fresh.Parent = ReplicatedStorage:WaitForChild("Config")
local cfg = require(fresh) :: any
fresh:Destroy()
local Terrain = workspace.Terrain

local V = Vector3.new
local rad = math.rad
local GROUND = 2
local L1, L2 = cfg.Lake.Levels[1], cfg.Lake.Levels[2]

-- The pieces of the village builder. (Outside Studio the check hands them in.)
local Wards: any = ...
if type(Wards) ~= "table" then
	Wards = (loadstring((ServerStorage :: any).TLK_Tools.BuildWards.Source) :: any)("kit")
end
local K = Wards.lib
local part, wedge, beam, pole, ball, model = K.part, K.wedge, K.beam, K.pole, K.ball, K.model
local rand, jit, chance = K.rand, K.jit, K.chance

local battleground = (workspace :: any).Gameplay.Battleground
local decorations = battleground.Decorations
local assets = (ServerStorage :: any).Assets

local said: { string } = {}
local function say(text: string)
	table.insert(said, text)
	print("[Yards] " .. text)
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

local area2 = folder(decorations, "Area2")
local root = folder(area2, "Yards")

-- An empty folder for one piece of the work.
local function section(name: string): Folder
	local old = root:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	return folder(root, name)
end

--==========================================================================
-- SMALL PIECES
--==========================================================================
local function box(parent: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, key: string, tint: Color3?): BasePart
	return part(parent, name, V(math.abs(x1 - x0), y1 - y0, math.abs(z1 - z0)), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), key, tint)
end

-- Solid and never seen.
local function unseen(parent: Instance, name: string, size: Vector3, cf: CFrame): BasePart
	local p = part(parent, name, size, cf, "dark")
	p.Transparency = 1
	p.CastShadow = false
	return p
end

-- A piece of a shelf of ServerStorage.Assets with its own zero at `at` (its attribute `Own`).
local function piece(kit: string, name: string, at: CFrame, parent: Instance, scale: number?, solid: boolean?): BasePart?
	local shelf = assets:FindFirstChild(kit)
	local source = shelf and shelf:FindFirstChild(name)
	if not (source and source:IsA("BasePart")) then
		warn(("[Yards] no %s.%s"):format(kit, name))
		return nil
	end
	local own = source:GetAttribute("Own")
	local zero = if typeof(own) == "CFrame" then own else CFrame.new()
	local p = source:Clone() :: BasePart
	p:SetAttribute("Own", nil)
	if scale then
		p.Size *= scale
		zero = zero.Rotation + zero.Position * scale
	end
	p.CFrame = at * zero
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = solid == true
	p.Parent = parent
	return p
end

local marks: Folder
local function mark(name: string, at: CFrame | Vector3, attributes: { [string]: any }?): BasePart
	local old = marks:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local p = unseen(marks, name, Vector3.one, if typeof(at) == "CFrame" then at else CFrame.new(at :: Vector3))
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	for key, value in attributes or {} do
		p:SetAttribute(key, value)
	end
	return p
end

--[[
	A run of stone to walk on, `top` high: a body in lengths, each a finger out of line with the next, and a coping of single
	stones. `first`, `last`: that end is broken, and its courses go down into the water like steps.
]]
local function run(parent: Instance, name: string, x0: number, x1: number, z0: number, z1: number, top: number, first: boolean?, last: boolean?): Model
	local m = model(parent, name)
	local alongX = math.abs(x1 - x0) >= math.abs(z1 - z0)
	local a0, a1 = if alongX then math.min(x0, x1) else math.min(z0, z1), if alongX then math.max(x0, x1) else math.max(z0, z1)
	local b0, b1 = if alongX then math.min(z0, z1) else math.min(x0, x1), if alongX then math.max(z0, z1) else math.max(x0, x1)
	local function stone(what: string, from: number, to: number, low: number, high: number, wider: number, off: number, key: string): BasePart
		if alongX then
			return box(m, what, from, to, low, high, b0 - wider + off, b1 + wider + off, key)
		end
		return box(m, what, b0 - wider + off, b1 + wider + off, low, high, from, to, key)
	end
	local at = a0
	while at < a1 - 0.01 do
		local long = rand(8, 13)
		if a1 - at - long < 4 then
			long = a1 - at
		end
		stone("Body", at, at + long, GROUND - 1.5, top - 0.5, 0, jit(0.12), "rubble")
		at += long
	end
	at = a0
	while at < a1 - 0.01 do
		local long = rand(2.6, 4.2)
		if a1 - at - long < 1.4 then
			long = a1 - at
		end
		local c = stone("Coping", at + 0.03, at + long - 0.03, top - 0.55, top + jit(0.04), 0.22 + jit(0.12), jit(0.06), "stone")
		c.CastShadow = false
		at += long
	end
	for side, broken in { first == true, last == true } do
		if broken then
			local edge, way = if side == 1 then a0 else a1, if side == 1 then -1 else 1
			for k = 1, 3 do
				local long = rand(0.9, 1.5)
				local high = top - 0.4 - k * rand(1.7, 2.3)
				local s = stone("Broken", if way > 0 then edge else edge - long, if way > 0 then edge + long else edge, GROUND - 1, high, -rand(0.1, 0.7), jit(0.3), "rubble")
				s.CFrame *= CFrame.Angles(0, jit(0.05), 0)
				edge += way * long
			end
		end
	end
	return m
end

-- A flight of stone steps from (x, z) at `low` up to `high`, going along `dir`. Its ramp is what is walked on.
local function steps(parent: Instance, name: string, foot: Vector3, dir: Vector3, high: number, long: number, wide: number)
	local m = model(parent, name)
	local rise = high - foot.Y
	local n = math.max(2, math.ceil(rise / 0.9))
	local base = CFrame.lookAt(foot, foot + dir)
	for i = 1, n do
		local top = rise * i / n
		local s = part(m, "Step", V(wide + jit(0.15), top + 1.5, long / n + 0.08), base * CFrame.new(jit(0.05), (top - 1.5) / 2 - 0.02, -(i - 0.5) * long / n), "stone")
		s.CanCollide = false
		s.CastShadow = false
	end
	K.ramp(m, foot, dir, rise, long, wide)
	return m
end

-- What was under the water is dark with it, for good.
local function soak(m: Instance, below: number)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and p.Material ~= Enum.Material.Neon and not p:GetAttribute("Dry") then
			local high = math.abs(p.CFrame.RightVector.Y) * p.Size.X + math.abs(p.CFrame.UpVector.Y) * p.Size.Y + math.abs(p.CFrame.LookVector.Y) * p.Size.Z
			if p.Position.Y < below - 0.4 and p.Position.Y + high / 2 < below + 2.6 then
				p:SetAttribute("Dry", p.Color)
				p.Color = Color3.new(p.Color.R * 0.58, p.Color.G * 0.57, p.Color.B * 0.55)
			end
		end
	end
end

-- A fire in an iron basket on a post, or on a wall bracket: seen from far (Client/Controllers/GlintController).
local function basket(parent: Instance, at: Vector3, scale: number, range: number, far: number?): Model
	local m = model(parent, "FireBasket")
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		beam(m, "Rib", at + V(math.cos(a) * 0.5, -0.9, math.sin(a) * 0.5) * scale, at + V(math.cos(a) * 1.0, 0.5, math.sin(a) * 1.0) * scale, 0.16 * scale, 0.16 * scale, "ironDark")
	end
	local ring = part(m, "Ring", V(0.2, 2.1, 2.1) * scale, CFrame.new(at + V(0, 0.45, 0) * scale) * CFrame.Angles(0, 0, rad(90)), "ironDark")
	;(ring :: Part).Shape = Enum.PartType.Cylinder
	local coals = ball(m, "Coals", V(1.5, 0.8, 1.5) * scale, CFrame.new(at + V(0, -0.3, 0) * scale), "ember")
	coals.Color = Color3.fromRGB(150, 76, 28) -- (a glow, not a red lamp)
	local core = K.fireAt(m, at + V(0, 0.7, 0) * scale, scale, range)
	if far then
		core:SetAttribute("Glint", "candle")
		core:SetAttribute("GlintFar", far)
		CollectionService:AddTag(core, "TLK_Glint")
	end
	return m
end

-- A basket of fire on an oak post, standing at `foot`.
local function lantern(parent: Instance, foot: Vector3, far: number?): Model
	local m = model(parent, "FirePost")
	beam(m, "Post", foot - V(0, 0.4, 0), foot + V(jit(0.15), 5.4, jit(0.15)), 0.55, 0.55, "oakDark")
	for _, s in { -1, 1 } do
		beam(m, "Foot", foot + V(s * 1.1, 0.1, 0), foot + V(0, 1.8, 0), 0.3, 0.3, "oakDark")
		beam(m, "Foot", foot + V(0, 0.1, s * 1.1), foot + V(0, 1.8, 0), 0.3, 0.3, "oakDark")
	end
	basket(m, foot + V(0, 6.2, 0), 0.72, 34, far)
	-- (softer than a fire elsewhere: one stands within arm's length of it, and water beside a strong light turns to mud)
	for _, d in m:GetDescendants() do
		if d:IsA("PointLight") then
			d.Brightness, d.Range = 1.25, 30
		end
	end
	return m
end

-- One plank that lies from a to b (their heights are its upper side's).
local function plank(parent: Instance, name: string, a: Vector3, b: Vector3, wide: number, boards: number?): Model
	local m = model(parent, name)
	local n = boards or 2
	local cf = CFrame.lookAt((a + b) / 2, b)
	local each = wide / n
	for k = 1, n do
		local p = part(m, "Plank", V(each - 0.08, 0.28, (b - a).Magnitude + jit(0.5)), cf * CFrame.new((k - (n + 1) / 2) * each, -0.14 + jit(0.03), jit(0.2)) * CFrame.Angles(0, jit(0.012), jit(0.015)), "planks")
		p.CastShadow = true
	end
	return m
end

--==========================================================================
-- SHELF: the two old areas go, whole
--==========================================================================
local KEPT = { KitchenHall = true, CooksHouse = true, Dairy = true, Bakehouse = true, Granary = true }

local function shelf()
	local retired = folder(assets, "Retired")
	-- the wood borrows its scarecrow from the kitchens' garden (configs/Frights.Shelf): it gets one of its own first
	local garden = decorations:FindFirstChild("Area3") and decorations.Area3:FindFirstChild("Garden")
	local crow = garden and garden:FindFirstChild("Scarecrow")
	local forest = folder(assets, "Forest")
	if crow and not forest:FindFirstChild("Scarecrow") then
		local copy = crow:Clone()
		copy.Parent = forest
	end
	local moved, stayed = 0, 0
	for n = 2, 3 do
		local area = decorations:FindFirstChild("Area" .. n)
		local keep = folder(retired, "Area" .. n)
		for _, child in if area then area:GetChildren() else {} do
			if child == root or child.Name == "WallTorches" or (n == 3 and KEPT[child.Name]) then
				stayed += 1
			else
				child.Parent = keep
				moved += 1
			end
		end
	end
	say(("shelf: %d things of the old areas to Assets.Retired, %d stay"):format(moved, stayed))
end

--==========================================================================
-- EARTH
--==========================================================================
local MOUND = V(2, 0, -345)
local MOUND_TOP = 13.4

local function region(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): Region3
	return Region3.new(V(x0, y0, z0), V(x1, y1, z1)):ExpandToGrid(4)
end

local function earth()
	-- the kitchens' cellar (tools/BuildCellar) is filled again with the earth that was there before it
	local backup = ServerStorage:FindFirstChild("CellarTerrainBackup")
	if backup and backup:IsA("TerrainRegion") then
		Terrain:PasteRegion(backup, Vector3int16.new(-25, -4, -180), true)
	else
		Terrain:FillBlock(CFrame.new(-60, -8, -689), V(84, 19.8, 66), Enum.Material.Ground)
	end
	-- mud, wall to wall
	local ground = region(-184, 184, -8, 8, -736, -232)
	for _, was in { "Grass", "LeafyGrass", "Ground", "Pavement", "Cobblestone", "Sand", "Rock", "Slate", "Limestone", "Asphalt", "Concrete" } do
		pcall(function()
			Terrain:ReplaceMaterial(ground, 4, (Enum.Material :: any)[was], Enum.Material.Mud)
		end)
	end
	-- hollows that keep their water
	for _, p in cfg.Lake.Pools do
		local deep = if p.r >= 9 then 4.2 else 3.2
		local ballR = (p.r * p.r + deep * deep) / (2 * deep)
		Terrain:FillBall(V(p.x, GROUND - deep + ballR, p.z), ballR, Enum.Material.Air)
	end
	-- the mound of the old tree
	Terrain:FillBall(V(MOUND.X, MOUND_TOP - 17, MOUND.Z), 17, Enum.Material.Mud)
	Terrain:FillBall(V(MOUND.X + 6, MOUND_TOP - 19, MOUND.Z - 5), 16, Enum.Material.Mud)
	-- heaps of silt here and there, so that the bottom is no table
	local rng = Random.new(231)
	for _ = 1, 46 do
		local x, z = rng:NextNumber(-168, 168), rng:NextNumber(-722, -276)
		local r = rng:NextNumber(5, 12)
		local far = true
		for _, p in cfg.Lake.Pools do
			far = far and (V(p.x, 0, p.z) - V(x, 0, z)).Magnitude > p.r + r
		end
		if far then
			Terrain:FillBall(V(x, GROUND - r + rng:NextNumber(0.2, 1.1), z), r, Enum.Material.Mud)
		end
	end
	say("earth: the cellar filled, mud, seven hollows, the mound")
end

--==========================================================================
-- STONE
--==========================================================================
local DAM_TOP = 13.2

local function dam(f: Instance)
	local m = model(f, "Dam")
	-- the core: stone and rammed earth; its top is flagged and walked on
	box(m, "Core", 118, 181, GROUND - 2, DAM_TOP - 0.5, -271.6, -265, "rubble")
	box(m, "Core", 118.4, 125.6, GROUND - 2, DAM_TOP - 0.5, -265, -246, "rubble")
	local x = 118
	while x < 180.9 do
		local long = math.min(rand(3, 4.6), 181 - x)
		if 181 - x - long < 1.5 then
			long = 181 - x
		end
		local c = box(m, "Flag", x + 0.03, x + long - 0.03, DAM_TOP - 0.55, DAM_TOP + jit(0.04), -272.1 + jit(0.15), -264.5 + jit(0.1), "stone")
		c.CastShadow = false
		x += long
	end
	local z = -264.4
	while z < -246.2 do
		local long = math.min(rand(3, 4.4), -246 - z)
		if -246 - z - long < 1.5 then
			long = -246 - z
		end
		local c = box(m, "Flag", 117.9 + jit(0.1), 126.1 + jit(0.12), DAM_TOP - 0.55, DAM_TOP + jit(0.04), z + 0.03, z + long - 0.03, "stone")
		c.CastShadow = false
		z += long
	end
	-- the dry side: planks, driven against the stone and wedged with shores
	local face = model(f, "DamFace")
	for row = 0, 7 do
		local y0 = GROUND - 0.3 + row * 1.62
		local at = 125.8 - (row % 2) * 4 + jit(1)
		while at < 180.6 do
			local long = rand(9, 14)
			local from, to = math.max(at, 125.6), math.min(at + long, 180.8)
			if to - from > 0.6 then
				local p = box(face, "Board", from + 0.04, to - 0.04, y0 + 0.03, y0 + 1.6, -265.1, -264.45 + jit(0.08), "planks")
				p.CFrame *= CFrame.Angles(0, 0, jit(0.004))
			end
			at += long
		end
		at = -264.4 + (row % 2) * 3
		while at < -246.4 do
			local long = rand(7, 11)
			local from, to = math.max(at, -264.4), math.min(at + long, -246.2)
			if to - from > 0.6 then
				box(face, "Board", 125.55, 126.2 + jit(0.08), y0 + 0.03, y0 + 1.6, from + 0.04, to - 0.04, "planks")
			end
			at += long
		end
	end
	for k = 0, 8 do
		local px = 130 + k * 6.2
		if math.abs(px - 150) > 3.4 then
			beam(face, "Post", V(px, GROUND - 1, -263.9), V(px + jit(0.15), DAM_TOP + rand(-0.6, 0.5), -263.9), 1.0, 1.0, "oakDark", Vector3.zAxis)
			-- a shore from the post down to a stake in the ground
			local foot = V(px + jit(0.4), GROUND + 0.2, -256.6 + jit(0.6))
			beam(face, "Shore", foot, V(px, rand(8.6, 10), -263.5), 0.85, 0.85, "oak")
			beam(face, "Stake", foot + V(0, -1, 0.8), foot + V(0, 1.2, 0.5), 0.6, 0.6, "oakDark", Vector3.xAxis)
		end
	end
	for k = 0, 2 do
		local pz = -261.2 + k * 5.6
		beam(face, "Post", V(126.7, GROUND - 1, pz), V(126.7, DAM_TOP + rand(-0.6, 0.4), pz), 1.0, 1.0, "oakDark")
		local foot = V(133 + jit(0.5), GROUND + 0.2, pz + jit(0.4))
		beam(face, "Shore", foot, V(127.1, rand(8.2, 9.6), pz), 0.85, 0.85, "oak")
	end
	beam(face, "Waler", V(126.4, 9.7, -263.6), V(146.6, 9.6, -263.6), 0.7, 0.9, "oak")
	beam(face, "Waler", V(153.6, 9.6, -263.6), V(180.6, 9.8, -263.6), 0.7, 0.9, "oak")
	-- the stair up
	K.stair(f, V(150, GROUND, -249.6), V(0, 0, -1), DAM_TOP - GROUND, 5, nil, 1.2)
	-- where it leaks: thin jets out of the seams
	for i, at in { V(131.5, 8.3, -264.2), V(140.2, 5.1, -264.2), V(158.4, 9.9, -264.2), V(166.8, 6.6, -264.2), V(175, 3.6, -264.2), V(126.5, 7.2, -255) } do
		local out = if i == 6 then V(1, 0, 0) else V(0, 0, 1)
		local p = unseen(face, "Leak", V(0.7, 0.12, 0.12), CFrame.lookAt(at, at + out))
		p.CanCollide = false
		K.emitter(p, {
			Name = "Jet",
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			EmissionDirection = Enum.NormalId.Front,
			Rate = 60,
			Lifetime = NumberRange.new(0.42, 0.62),
			Speed = NumberRange.new(6, 9),
			SpreadAngle = Vector2.new(3, 6),
			Acceleration = V(0, -58, 0),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(1, 0.5) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.7, 0.7), NumberSequenceKeypoint.new(1, 1) }),
			Color = ColorSequence.new(Color3.fromRGB(150, 172, 186)),
			LightInfluence = 1,
			LightEmission = 0.1,
		})
		local wet = part(face, "Puddle", V(0.06, rand(4, 6), rand(3, 5)), CFrame.new(at.X, GROUND + 0.12, at.Z) * CFrame.new(out * 4) * CFrame.Angles(0, 0, rad(90)), "water")
		;(wet :: Part).Shape = Enum.PartType.Cylinder
		wet.CanCollide = false
		wet.CastShadow = false
		wet.Reflectance = 0.25
		wet.Transparency = 0.25
	end
end

-- The quay of a wheel: a run of stone, and a grating under it where the lake goes out.
local function quay(f: Instance, i: number)
	local q = cfg.Quays[i]
	local m = model(f, "Quay" .. i)
	-- (behind it is the castle's own stone: it goes in under that)
	local back = if i == 1 then -164 else -181
	box(m, "Body", back, q.X1 - 0.2, GROUND - 1.5, q.Top - 0.5, q.Z0 + 0.2, q.Z1 - 0.2, "rubble")
	local z = q.Z0
	while z < q.Z1 - 0.01 do
		local deep = math.min(rand(2.8, 4), q.Z1 - z)
		if q.Z1 - z - deep < 1.4 then
			deep = q.Z1 - z
		end
		local x = back
		while x < q.X1 - 0.01 do
			local long = math.min(rand(3, 5.5), q.X1 - x)
			if q.X1 - x - long < 1.6 then
				long = q.X1 - x
			end
			local c = box(m, "Flag", x + 0.03, x + long - 0.03, q.Top - 0.55, q.Top + jit(0.035), z + 0.03, z + deep - 0.03, "stone")
			c.CastShadow = false
			x += long
		end
		z += deep
	end
	-- the grating, in the face toward the lake, before the wheel
	local mid = q.Wheel.Z
	box(m, "Mouth", q.X1 - 0.35, q.X1 - 0.1, GROUND - 1, GROUND + 4.6, mid - 2.6, mid + 2.6, "dark")
	for k = -2, 2 do
		pole(m, "Bar", V(q.X1 + 0.05, GROUND - 1, mid + k * 1.0), V(q.X1 + 0.05, GROUND + 4.6, mid + k * 1.0), 0.14, "ironDark")
	end
	for _, y in { GROUND + 0.6, GROUND + 3.4 } do
		pole(m, "Bar", V(q.X1 + 0.1, y, mid - 2.6), V(q.X1 + 0.1, y, mid + 2.6), 0.12, "ironDark")
	end
	box(m, "Lintel", q.X1 - 0.6, q.X1 + 0.25, GROUND + 4.6, GROUND + 5.7, mid - 3.4, mid + 3.4, "stone")
	return m
end

--[[
	The wall between the yards has fallen in its east part. `from`, `to`: the x between which it is gone. What was there is kept
	(ServerStorage.Assets.Retired.Area2Wall); a long piece is cut, a short one goes.
]]
local BREACH = { from = 92, to = 173 }

local function breach(f: Instance)
	local keep = assets.Retired:FindFirstChild("Area2Wall")
	local structure = battleground:FindFirstChild("Chamber2") and battleground.Chamber2:FindFirstChild("Structure")
	local wall = structure and structure:FindFirstChild("CrossWallB")
	local cut, gone = 0, 0
	if wall and not keep then
		keep = folder(assets.Retired, "Area2Wall")
		for _, d in wall:GetDescendants() do
			if d:IsA("BasePart") then
				local cf, size = d.CFrame, d.Size
				local ex = math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z
				local x0, x1 = d.Position.X - ex / 2, d.Position.X + ex / 2
				if x1 > BREACH.from and x0 < BREACH.to then
					local copy = d:Clone()
					copy:SetAttribute("Was", d:GetFullName())
					copy.Parent = keep
					if ex > 60 then
						-- a long course: what is left of it on either side
						local axis = if math.abs(cf.RightVector.X) > 0.9 then "X" elseif math.abs(cf.LookVector.X) > 0.9 then "Z" else "Y"
						local function lay(p: BasePart, a: number, b: number)
							local s = p.Size
							p.Size = V(if axis == "X" then b - a else s.X, if axis == "Y" then b - a else s.Y, if axis == "Z" then b - a else s.Z)
							p.CFrame = cf.Rotation + V((a + b) / 2, cf.Position.Y, cf.Position.Z)
						end
						if x1 - BREACH.to > 0.5 then
							local east = d:Clone()
							lay(east, BREACH.to, x1)
							east.Parent = d.Parent
						end
						lay(d, x0, BREACH.from)
						cut += 1
					else
						d:Destroy()
						gone += 1
					end
				end
			end
		end
	end
	local m = model(f, "Breach")
	local sample = wall and wall:FindFirstChild("Wall")
	local tint = if sample and sample:IsA("BasePart") then sample.Color else nil
	local rng = Random.new(480)
	-- the broken ends: every course stands a little less far into the gap than the one under it
	for _, side in { { BREACH.from, 1 }, { BREACH.to, -1 } } do
		local edge, into = side[1], side[2]
		local y = 0
		while y < 46 do
			local h = rng:NextNumber(2.6, 4)
			local reach = math.max(0.6, (1 - y / 48) ^ 1.5 * (if into > 0 then 13 else 5) + rng:NextNumber(-1.4, 1.4))
			local z = -487
			while z < -473.2 do
				local w = math.min(rng:NextNumber(3.6, 7), -473 - z)
				local out = math.max(0.5, reach + rng:NextNumber(-2, 1.2))
				local c = box(m, "BrokenCourse", if into > 0 then edge else edge - out, if into > 0 then edge + out else edge, y, y + h - 0.06, z, z + w - 0.08, "rubble", tint)
				c.CFrame *= CFrame.Angles(rng:NextNumber(-0.02, 0.02), rng:NextNumber(-0.03, 0.03), rng:NextNumber(-0.02, 0.02))
				z += w
			end
			y += h
		end
	end
	-- the fallen wall: great pieces that lie as they fell, and the scree they lie in. (Low before the fires: x 128 to 164.)
	local function lump(name: string, at: Vector3, turn: Vector3, scale: number)
		local p = piece("RuinKit", name, CFrame.new(at) * CFrame.Angles(rad(turn.X), rad(turn.Y), rad(turn.Z)), m, scale, true)
		if p and tint then
			p.Color = tint
		end
	end
	lump("Scree_Stone", V(112, -3.5, -481), V(0, 12, 0), 1)
	lump("Scree_Stone", V(140, -7.5, -478), V(0, 96, 0), 1.05)
	lump("Scree_Stone", V(163, -6, -484), V(0, 200, 0), 1)
	lump("Shaft_1", V(108, 6.2, -466), V(8, 24, 12), 0.66)
	lump("Shaft_2", V(126, 3.6, -497), V(-6, 118, 20), 0.6)
	lump("Shaft_3", V(161, 4.4, -470), V(12, 70, -14), 0.55)
	lump("Shaft_2", V(97, 8.4, -492), V(5, 160, 8), 0.7)
	for _ = 1, 26 do
		local s = rng:NextNumber(1.4, 4.4)
		local x, z = rng:NextNumber(94, 171), -480 + rng:NextNumber(-27, 25)
		local p = part(m, "Block", V(s * rng:NextNumber(1, 1.6), s * 0.8, s), CFrame.new(x, GROUND + s * 0.2, z) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)), "rubble", tint)
		p.CanCollide = s > 2
	end
	say(("breach: %d long courses cut, %d short pieces taken out"):format(cut, gone))
end

local function stone()
	local f = section("Stone")
	K.seed(4110)
	dam(f)
	-- north
	run(f, "NorthWall", -6, 14, -281, -277, DAM_TOP, true, true)
	run(f, "NorthWall", -32, -11.5, -281, -277, DAM_TOP, true, true)
	-- the paddock's wall, and the piece that turns to the loose boxes
	run(f, "PaddockWall", 138, 142, -338, -315, DAM_TOP, true, true)
	run(f, "PaddockWall", 138, 142, -364, -343.5, DAM_TOP, true, true)
	run(f, "PaddockWall", 138, 142, -409, -369.5, DAM_TOP, false, true)
	run(f, "PaddockWall", 117, 142, -413, -409, DAM_TOP, true, false)
	-- south, between the grain store and the west cottage
	run(f, "SouthWall", -112, -90, -414, -410, DAM_TOP, true, true)
	run(f, "SouthWall", -145.5, -117.5, -414, -410, DAM_TOP, false, true)
	-- the quays, their steps, and the causeway south for the second height
	quay(f, 1)
	steps(f, "QuaySteps", V(-154, 8, -380.5), V(0, 0, 1), DAM_TOP, 8.5, 5.6)
	run(f, "Causeway", -157, -145, -388, -380.5, 8, false, false)
	run(f, "Causeway", -150.4, -145, -418, -388, 8, true, false)
	run(f, "Causeway", -153, -147, -455, -423.5, 8, true, true)
	run(f, "Causeway", -156, -150, -494, -466, 8, true, true)
	-- the kitchen garden: its beds are drowned, its walls are not
	run(f, "GardenWall", -151, -122, -522, -518, 8.2, false, true)
	run(f, "GardenWall", -116.5, -88, -522, -518, 8.2, true, false)
	run(f, "GardenWall", -151, -147, -546, -522, 8.2, true, false)
	run(f, "GardenWall", -147, -104, -546, -542, 8.2, false, true)
	run(f, "GardenWall", -151, -147, -572, -560, 8.2, false, true)
	run(f, "GardenWall", -122, -118, -572, -546, 8.2, false, false)
	run(f, "GardenWall", -151, -130, -576, -572, 8.2, false, true)
	run(f, "GardenWall", -124, -88, -576, -572, 8.2, true, false)
	run(f, "GardenWall", -92, -88, -540, -522, 8.2, true, false)
	run(f, "GardenWall", -92, -88, -572, -545.5, 8.2, false, true)
	quay(f, 2)
	steps(f, "QuaySteps", V(-154.5, GROUND, -666.6), V(-1, 0, 0), 8.2, 8.6, 6.4)
	-- the run: three walls across the kitchens' yard. The ways through never lie one behind the other: south, north, and south
	-- again; and round the north end of each there is one more, longer
	local function across(x: number, z0: number, z1: number, ways: { { number } })
		local at = z0 -- (from the south, upward)
		for _, w in ways do
			run(f, "YardWall", x - 1.4, x + 1.4, at, w[1], 9.6, false, false)
			at = w[2]
		end
		run(f, "YardWall", x - 1.4, x + 1.4, at, z1, 9.6, false, false)
	end
	across(-60, -721, -620, { { -713, -705 }, { -677.5, -667.5 } })
	across(10, -721, -600, { { -641, -632 } })
	across(76, -721, -612, { { -716, -707 }, { -671, -662 } })
	breach(f)
	soak(f, L1)
	say("stone: dam, walls, two quays, the causeway, the garden, the walls of the run")
end

--==========================================================================
-- HOUSES
--==========================================================================
-- A hay wain, loaded: its top at `top`, its length along the frame's z.
local function hayWain(parent: Instance, name: string, x: number, z: number, turn: number, top: number, long: number?): Model
	local m = model(parent, name)
	local at = CFrame.new(x, GROUND, z) * CFrame.Angles(0, rad(turn), 0)
	for _, n in { "Wagon_Wood", "Wagon_Iron", "Wagon_Bed" } do
		piece("RuinKit", n, at * CFrame.new(0, 0, 1.6), m, 1.15)
	end
	local L = long or 12
	-- the load: trusses in courses, wider at the middle; its top is trodden flat
	local y = GROUND + 3
	local high = top - y
	local courses = 3
	for c = 1, courses do
		local h = high / courses
		local wide = ({ 5.0, 5.7, 5.4 })[c]
		local n = 2 + c % 2
		for k = 1, n do
			local l = (L - (3 - c) * 0.5) / n
			local p = part(m, "Hay", V(wide + jit(0.25), h + 0.05, l + 0.05), at * CFrame.new(jit(0.1), y - GROUND + (c - 0.5) * h, -(L - (3 - c) * 0.5) / 2 + (k - 0.5) * l), "hay")
			p.CFrame *= CFrame.Angles(0, jit(0.02), 0)
		end
	end
	-- two ropes over it
	for _, s in { -0.27, 0.27 } do
		local a = at * CFrame.new(-2.9, high + 1, s * L)
		beam(m, "Rope", (a * CFrame.new(0, -3.5, 0)).Position, a.Position, 0.16, 0.16, "burlap")
		beam(m, "Rope", (at * CFrame.new(2.9, high + 1, s * L)).Position, (at * CFrame.new(2.9, high - 2.5, s * L)).Position, 0.16, 0.16, "burlap")
		beam(m, "Rope", (at * CFrame.new(-2.75, high + 3.06, s * L)).Position, (at * CFrame.new(2.75, high + 3.06, s * L)).Position, 0.16, 0.12, "burlap")
	end
	return m
end

local LIGHT = Color3.fromRGB(255, 176, 100)
-- a candle left burning in a loft
local function candle(parent: Instance, at: Vector3)
	local m = model(parent, "Candle")
	local wax = part(m, "Wax", V(0.8, 0.32, 0.32), CFrame.new(at + V(0, 0.4, 0)) * CFrame.Angles(0, 0, rad(90)), "linen", Color3.fromRGB(226, 212, 178))
	;(wax :: Part).Shape = Enum.PartType.Cylinder
	wax.CanCollide = false
	local flame = part(m, "Flame", V(0.16, 0.34, 0.16), CFrame.new(at + V(0, 1.0, 0)), "ember")
	;(flame :: Part).Shape = Enum.PartType.Ball
	flame.CanCollide = false
	flame.CastShadow = false
	K.pointLight(flame, LIGHT, 1.1, 18)
	return m
end

local function cottage(f: Instance, name: string, x: number, z: number, facing: string, doors: any, furnish: any): Model
	return K.house(f, K.at(x, z, facing), {
		name = name,
		W = 20,
		D = 12,
		storeys = 2,
		front = { "window", "door", "window", "wall" },
		back = { "wall", "window", "wall", "window" },
		upperFront = doors.front,
		upperBack = { "window", "wall", "window", "wall" },
		upperLeft = doors.left,
		upperRight = doors.right,
		roof = { kind = "thatch", chimneyX = 6.5, plain = true },
		glow = true,
		damage = 0.1,
		furnish = furnish,
	})
end

local function openWide(m: Instance, above: number)
	-- the loft doors one goes through stand open against the wall, and their leaves stop nobody. And whoever comes in must not
	-- see the lit windows from behind (each is one glowing sheet): sacking hangs before them.
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Glow" and d.Position.Y > above then
			local c = part(d.Parent :: Instance, "Curtain", V(d.Size.X + 0.7, d.Size.Y + 0.7, 0.07), d.CFrame * CFrame.new(jit(0.1), 0.05, 0.2) * CFrame.Angles(0, 0, jit(0.02)), "burlap", Color3.fromRGB(92, 74, 52))
			c.CanCollide = false
			c.CastShadow = false
		end
		if d:IsA("Model") and d.Name == "Door" and d:GetPivot().Position.Y > above then
			for _, p in d:GetDescendants() do
				if p:IsA("BasePart") then
					p.CanCollide = false
				end
			end
		end
	end
end

local function dovecote(f: Instance)
	local m = model(f, "Dovecote")
	local x, z = 109.5, -290
	local half = 5
	-- the tower: four sides of plain stone, a course at the gallery, a cap
	box(m, "Footing", x - half - 0.7, x + half + 0.7, GROUND - 1, GROUND + 1.4, z - half - 0.7, z + half + 0.7, "rubble")
	box(m, "Tower", x - half, x + half, GROUND, 25, z - half, z + half, "rubble")
	box(m, "Course", x - half - 0.35, x + half + 0.35, 19.4, 20.1, z - half - 0.35, z + half + 0.35, "stone")
	box(m, "Course", x - half - 0.5, x + half + 0.5, 24.5, 25.4, z - half - 0.5, z + half + 0.5, "stone")
	K.roof(m, CFrame.new(x, 25.3, z), half * 2, half * 2, { kind = "shingles", pitch = 47, plain = true, gableKey = "rubble" })
	-- the birds' holes: rows of them on every side, each with its ledge
	for side = 0, 3 do
		local S = CFrame.new(x, 0, z) * CFrame.Angles(0, rad(side * 90), 0)
		for row = 0, 2 do
			for k = -1, 1 do
				local at = S * CFrame.new(k * 2.6 + (row % 2) * 0.6, 21.2 + row * 1.3 - 0.4, -half - 0.02)
				part(m, "Hole", V(0.75, 0.8, 0.1), at, "dark").CastShadow = false
			end
			if row ~= 1 then
				part(m, "Perch", V(7.6, 0.16, 0.55), S * CFrame.new(0.2, 21.2 + row * 1.3 - 0.9, -half - 0.3), "stone").CastShadow = false
			end
		end
	end
	-- the gallery: boards on beams, all round, on posts out of the water; its rail is broken where one comes and goes
	local out = 8
	for side = 0, 3 do
		local S = CFrame.new(x, 0, z) * CFrame.Angles(0, rad(side * 90), 0)
		for k = 0, 3 do
			local p = part(m, "Deck", V(if k < 3 then 3.96 else 3.96, 0.34, 3.05), S * CFrame.new(-6 + k * 4, DAM_TOP - 0.17 + jit(0.02), -half - 1.5), "planks")
			p.CastShadow = k == 1
		end
		beam(m, "Bearer", (S * CFrame.new(-out, DAM_TOP - 0.7, -out + 0.5)).Position, (S * CFrame.new(out, DAM_TOP - 0.7, -out + 0.5)).Position, 0.7, 0.8, "oakDark")
		for _, px in { -out + 0.6, 0 } do
			beam(m, "Post", (S * CFrame.new(px, GROUND - 1, -out + 0.6)).Position, (S * CFrame.new(px, DAM_TOP - 0.9, -out + 0.6)).Position, 0.8, 0.8, "oakDark")
		end
		if side % 2 == 0 then
			for _, px in { -out + 0.4, -out / 2, out / 2, out - 0.4 } do
				beam(m, "RailPost", (S * CFrame.new(px, DAM_TOP, -out + 0.3)).Position, (S * CFrame.new(px + jit(0.2), DAM_TOP + 3.1, -out + 0.3)).Position, 0.34, 0.34, "oak")
			end
			beam(m, "Rail", (S * CFrame.new(-out + 0.2, DAM_TOP + 2.9, -out + 0.3)).Position, (S * CFrame.new(-out / 2 + 0.6, DAM_TOP + 2.8, -out + 0.3)).Position, 0.3, 0.4, "oak")
			beam(m, "Rail", (S * CFrame.new(out / 2 - 0.4, DAM_TOP + 2.8, -out + 0.3)).Position, (S * CFrame.new(out - 0.2, DAM_TOP + 2.9, -out + 0.3)).Position, 0.3, 0.4, "oak")
		end
	end
end

local function hoist(f: Instance)
	local m = model(f, "HoistStage")
	local x0, x1, z0, z1, top = 91, 96.5, -414, -408.4, 15.2
	for _, x in { x0 + 0.5, x1 - 0.5 } do
		for _, z in { z0 + 0.5, z1 - 0.5 } do
			beam(m, "Post", V(x, GROUND - 1, z), V(x, top - 0.6, z), 0.9, 0.9, "oakDark")
		end
		beam(m, "Bearer", V(x, top - 0.65, z0 - 0.3), V(x, top - 0.65, z1 + 0.3), 0.7, 0.8, "oakDark")
	end
	beam(m, "Brace", V(x0 + 0.5, 9, z0 + 0.5), V(x1 - 0.5, top - 1.2, z0 + 0.5), 0.45, 0.5, "oak")
	beam(m, "Brace", V(x1 - 0.5, 9, z1 - 0.5), V(x0 + 0.5, top - 1.2, z1 - 0.5), 0.45, 0.5, "oak")
	for k = 0, 4 do
		part(m, "Deck", V(x1 - x0 + 0.3, 0.32, 1.08), CFrame.new((x0 + x1) / 2, top - 0.16, z0 + 0.6 + k * 1.12), "planks")
	end
	-- the arm the hay was swung with, and what still hangs on it
	local foot = V(x1 - 0.7, top, z0 + 0.6)
	beam(m, "Mast", foot, foot + V(0, 9, 0), 0.7, 0.7, "oak")
	beam(m, "Arm", foot + V(1.4, 8.6, -0.2), foot + V(-7.4, 9.6, 0.6), 0.5, 0.6, "oak")
	beam(m, "Strut", foot + V(0, 5.4, 0), foot + V(-3.4, 9, 0.2), 0.4, 0.45, "oak")
	beam(m, "Rope", foot + V(-7, 9.4, 0.55), foot + V(-7, 2.6, 0.55), 0.14, 0.14, "burlap")
	piece("RuinKit", "Wagon_Bed", CFrame.new(foot + V(-7, 0.3, 0.55)) * CFrame.Angles(0, rad(70), rad(6)), m, 0.5)
end

local function hayBarn(f: Instance)
	local shed = K.openShed(f, K.at(-31, -412, "S"), 26, 16, 10, { kind = "thatch", pitch = 48, plain = true, gables = false })
	shed.Name = "HayBarn"
	-- the hay under its roof: one goes through over it, between the slopes
	local top = 13.3
	local function hay(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number)
		local p = box(shed, "Hay", x0, x1, y0, y1, z0, z1, "hay")
		p.CFrame *= CFrame.Angles(0, jit(0.015), 0)
		return p
	end
	local x = -44
	while x < -18.1 do
		local long = math.min(rand(3.6, 5), -18 - x)
		if -18 - x - long < 2 then
			long = -18 - x
		end
		hay(x, x + long + 0.03, GROUND, top + jit(0.06), -414.7 + jit(0.2), -409.3 + jit(0.2))
		-- banked up under the eaves on both sides
		hay(x, x + long, GROUND, top + rand(0.4, 1.6), -418.6, -414.5 + jit(0.3))
		hay(x, x + long, GROUND, top + rand(0.4, 1.6), -409.5 + jit(0.3), -405.4)
		x += long
	end
	-- a fork left standing in it
	pole(shed, "Fork", V(-25, top - 0.4, -409.8), V(-25.6, top + 5, -409.2), 0.12, "oak")
	return shed
end

local function looseBoxes(f: Instance)
	-- a row of loose boxes under a pent roof, low toward the paddock
	local B = K.at(106, -409, "E")
	local m = K.leanTo(f, B, 14, 10, 12.2, 9.6, { kind = "shingles", sides = true })
	m.Name = "LooseBoxes"
	for k = 0, 3 do
		local y0 = GROUND
		box(m, "Partition", 101.6, 110, y0, y0 + 6.4, -416 + k * 4.66 - 0.2, -416 + k * 4.66 + 0.2, "planks")
	end
	for y = 0.5, 11, 1.02 do
		box(m, "BackBoard", 100.9, 101.2, GROUND + y, GROUND + y + 0.98, -416, -402, "planks")
	end
	return m
end

local function woodPile(f: Instance)
	local m = model(f, "WoodPile")
	-- split logs in rows across, a frame of stakes; the top is walked on
	local x0, x1, z0, z1, top = -155, -145, -589, -581.5, 8.4
	local r = 0.62
	local row = 0
	local y = GROUND + r
	while y < top - r * 0.5 do
		local n = math.floor((z1 - z0) / (r * 2.02))
		for k = 0, n - 1 do
			local z = z0 + r + k * r * 2.02 + (row % 2) * r * 0.9
			-- (only what is seen: the two outer rows of every layer, and the whole upper layer)
			if k < 1 or k > n - 2 or y > top - 2 * r then
				pole(m, "Log", V(x0 + jit(0.4), y, z), V(x1 + jit(0.4), y, z), r * rand(0.9, 1.05), "oak")
			end
		end
		row += 1
		y += r * 1.72
	end
	unseen(m, "Body", V(x1 - x0, top - GROUND + 1, z1 - z0), CFrame.new((x0 + x1) / 2, (GROUND - 1 + top) / 2, (z0 + z1) / 2))
	for _, x in { x0 + 1.4, x1 - 1.4 } do
		for _, z in { z0 - 0.3, z1 + 0.9 } do
			beam(m, "Stake", V(x, GROUND - 1, z), V(x, top + 1.4, z), 0.45, 0.45, "oakDark")
		end
	end
	return m
end

local function houses()
	local f = section("Houses")
	K.seed(4112)
	--------------------------------------------------------------------------
	-- the first wain, and the plank up to the cottage's loft
	--------------------------------------------------------------------------
	hayWain(f, "FirstWain", 147, -281.5, 0, 13)
	plank(f, "LaidPlank", V(148.4, DAM_TOP + 0.2, -270.6), V(147.6, 13.25, -277), 2.6)
	plank(f, "LaidPlank", V(146.5, 13.2, -285.4), V(146.05, 15.42, -293), 2.6)
	local east = cottage(f, "GroomsCottageE", 150, -302, "W", { front = { "window", "door", "window", "window" }, left = { "wall", "door" }, right = { "door", "wall" } }, function(m, B, info)
		local U = B * CFrame.new(0, info.upperY + 0.02, 0)
		K.prop(m, "Bed", U * CFrame.new(6.6, 0, -4) * CFrame.Angles(0, rad(90), 0))
		K.prop(m, "Table", U * CFrame.new(1.4, 0, -4.7), 0.8)
		K.prop(m, "Barrel", U * CFrame.new(-8.6, 0, 4.6))
		-- things of the room below have come up the stair with the water
		K.prop(m, "Barrel", B * CFrame.new(-2.2, 7.6, 3.2) * CFrame.Angles(rad(74), 0, rad(20)))
		candle(m, (U * CFrame.new(1.0, 2.1, -4.9)).Position)
	end)
	openWide(east, 13)
	--------------------------------------------------------------------------
	-- north
	--------------------------------------------------------------------------
	dovecote(f)
	hayWain(f, "Wain", 60, -283, 90, 13)
	hayWain(f, "Wain", 44, -279, 90, 13)
	local carts = K.openShed(f, K.at(-70, -264, "S"), 24, 12, 9, { kind = "shingles", pitch = 34 })
	carts.Name = "CartShed"
	K.prop(carts, "Cart", K.at(-66, -264, "W"))
	K.house(f, K.at(-119, -302, "E"), {
		name = "Forge",
		W = 20,
		D = 14,
		storeys = 1,
		ground = "stone",
		front = { "bay", "bay", "door", "window" },
		roof = { kind = "shingles", chimneyX = -6 },
		damage = 0.1,
		furnish = function(m, B, info)
			K.prop(m, "Anvil", B * CFrame.new(-4, info.plinthH + 0.3, -2))
			K.hearth(m, B * CFrame.new(-6, info.plinthH + 0.3, 4.6), 6, false)
			K.prop(m, "Trough", B * CFrame.new(1, info.plinthH + 0.3, 4))
		end,
	})
	--------------------------------------------------------------------------
	-- south
	--------------------------------------------------------------------------
	looseBoxes(f)
	hoist(f)
	local stables = K.house(f, K.at(55, -412, "N"), {
		name = "Stables",
		W = 56,
		D = 15,
		storeys = 2,
		front = { "window", "wall", "door", "window", "wall", "open", "open", "wall", "window", "door", "wall", "window" },
		back = { "wall", "wall", "window", "wall", "wall", "window", "wall", "wall", "window", "wall", "wall", "wall" },
		left = { "wall", "door", "wall" },
		right = { "wall", "door", "wall" },
		upperFront = { "wall", "window", "wall", "wall", "window", "door", "wall", "wall", "window", "wall", "window", "wall" },
		upperBack = { "wall", "wall", "window", "wall", "wall", "wall", "window", "wall", "wall", "window", "wall", "wall" },
		upperLeft = { "wall", "door", "wall" },
		upperRight = { "wall", "door", "wall" },
		roof = { kind = "thatch", chimneys = {}, plain = true },
		glow = false,
		damage = 0.16,
		furnish = function(m, B, info)
			local U = B * CFrame.new(0, info.upperY + 0.02, 0)
			for _, at in { V(-6, 0, 5.4), V(2, 0, 6), V(9, 0, 5.2), V(20, 0, 5.8), V(24, 0, -6), V(-12, 0, -6.2), V(6, 0, -6.4) } do
				K.baleStack(m, U * CFrame.new(at) * CFrame.Angles(0, rad(jit(4)), 0), 1, 1, if chance(0.5) then 2 else 1)
			end
			K.saddleRack(m, U * CFrame.new(15.5, 0, 5.4))
			candle(m, (U * CFrame.new(20, 2.2, 5.6)).Position)
			-- the horses' stalls below, seen only when the water is gone
			K.stalls(m, B * CFrame.new(6, 0, 0), 40, 13, info.plinthH + 0.3, 6)
		end,
	})
	openWide(stables, 13)
	hayBarn(f)
	K.house(f, K.at(-77, -417, "S"), {
		name = "GrainStore",
		W = 14,
		D = 10,
		storeys = 1,
		front = { "wall", "door", "wall" },
		back = { "wall", "wall", "wall" },
		roof = { kind = "shingles" },
		damage = 0.1,
	})
	local west = cottage(f, "GroomsCottageW", -157, -405, "E", { front = { "door", "window", "window", "wall" }, left = { "wall", "wall" }, right = { "door", "wall" } }, function(m, B, info)
		local U = B * CFrame.new(0, info.upperY + 0.02, 0)
		K.prop(m, "Bed", U * CFrame.new(-1.4, 0, -4.4) * CFrame.Angles(0, rad(90), 0))
		K.prop(m, "Shelf", U * CFrame.new(8.6, 0, 3.4) * CFrame.Angles(0, rad(-90), 0))
		K.prop(m, "Sacks", U * CFrame.new(-8.4, 0, 4.4))
		K.prop(m, "Crate", U * CFrame.new(3.4, 0, -4.8), 0.8)
		candle(m, (U * CFrame.new(3.4, 2.0, -4.8)).Position)
	end)
	openWide(west, 13)
	--------------------------------------------------------------------------
	-- the second yard
	--------------------------------------------------------------------------
	woodPile(f)
	for _, m in f:GetChildren() do
		soak(m, L1)
		if m:IsA("Model") then
			m.ModelStreamingMode = Enum.ModelStreamingMode.Default
		end
	end
	say(("houses: %d parts"):format(#f:GetDescendants()))
end

--==========================================================================
-- KEPT: the five houses of the kitchens
--==========================================================================
local function kept()
	local area3 = decorations:FindFirstChild("Area3")
	local fires, wet = 0, 0
	for name in KEPT do
		local house = area3 and area3:FindFirstChild(name)
		if house then
			for _, d in house:GetDescendants() do
				if (d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") or d:IsA("Smoke")) and d.Parent and d.Parent:IsA("BasePart") then
					-- under the water nothing burns; and no chimney smokes over a drowned hearth
					if d.Parent.Position.Y < 14 or d:IsA("ParticleEmitter") then
						d:Destroy()
						fires += 1
					end
				end
			end
			for _, p in house:GetDescendants() do
				if p:IsA("BasePart") and (p.Name == "Coals" or p.Name == "Ember" or (p.Name == "Glow" and p.Position.Y < 13)) and p.Material == Enum.Material.Neon then
					p:Destroy()
				end
			end
			soak(house, L1)
			wet += 1
		end
	end
	-- the torches of the castle's walls: those that would burn under water go
	for n = 2, 3 do
		local area = decorations:FindFirstChild("Area" .. n)
		local torches = area and area:FindFirstChild("WallTorches")
		for _, t in if torches then torches:GetChildren() else {} do
			local core = t:FindFirstChild("FireCore", true)
			if core and core:IsA("BasePart") and core.Position.Y < L1 + 1.6 then
				t:Destroy()
			end
		end
	end
	say(("kept: %d houses, %d fires out"):format(wet, fires))
end

--==========================================================================
-- FLOATS
--==========================================================================
local supports = RaycastParams.new()
supports.FilterType = Enum.RaycastFilterType.Exclude
supports.IgnoreWater = true
supports.RespectCanCollide = true

-- What lies on the water of each kind: built round the middle of its deck's top.
local FLOAT_LOOK: { [string]: (Instance, Vector3) -> () } = {
	raft = function(m, size)
		for k = 0, 5 do
			pole(m, "Log", V(-size.X / 2 + 0.5 + k, -0.55, -size.Z / 2 + jit(0.35)), V(-size.X / 2 + 0.5 + k, -0.55, size.Z / 2 + jit(0.35)), 0.52, "oakDark")
		end
		for _, z in { -size.Z / 2 + 1, size.Z / 2 - 1 } do
			beam(m, "Tie", V(-size.X / 2, -0.12, z), V(size.X / 2, -0.12, z), 0.6, 0.26, "oak")
		end
	end,
	door = function(m, size)
		for k = 0, 3 do
			local w = size.X / 4
			part(m, "Board", V(w - 0.05, 0.4, size.Z), CFrame.new(-size.X / 2 + (k + 0.5) * w, -0.22, jit(0.05)), "planks")
		end
		for _, z in { -size.Z * 0.32, size.Z * 0.32 } do
			part(m, "Strap", V(size.X - 0.5, 0.1, 0.42), CFrame.new(0.2, 0.02, z), "ironDark")
		end
		local ring = part(m, "Ring", V(0.12, 0.7, 0.7), CFrame.new(size.X * 0.32, 0.06, 0) * CFrame.Angles(0, 0, rad(90)), "iron")
		;(ring :: Part).Shape = Enum.PartType.Cylinder
	end,
	bed = function(m, size)
		beam(m, "Side", V(-size.X / 2 + 0.25, -0.5, -size.Z / 2), V(-size.X / 2 + 0.25, -0.5, size.Z / 2), 0.4, 0.8, "oakDark")
		beam(m, "Side", V(size.X / 2 - 0.25, -0.5, -size.Z / 2), V(size.X / 2 - 0.25, -0.5, size.Z / 2), 0.4, 0.8, "oakDark")
		part(m, "Mattress", V(size.X - 0.7, 0.7, size.Z - 0.9), CFrame.new(0, -0.36, 0), "burlap")
		part(m, "Blanket", V(size.X - 0.5, 0.16, size.Z * 0.5), CFrame.new(0, -0.05, size.Z * 0.16) * CFrame.Angles(0, 0.05, 0), "cloth", Color3.fromRGB(70, 60, 58))
		part(m, "HeadBoard", V(size.X, 2.4, 0.35), CFrame.new(0, 0.3, -size.Z / 2 + 0.2) * CFrame.Angles(rad(-6), 0, 0), "oakDark")
	end,
	hay = function(m, size)
		for k = 0, 1 do
			local p = part(m, "Hay", V(size.X, 1.5, size.Z / 2 - 0.06), CFrame.new(jit(0.15), -0.75, (k - 0.5) * size.Z / 2) * CFrame.Angles(0, jit(0.03), 0), "hay")
			p.CastShadow = true
		end
		for _, x in { -1.6, 1.6 } do
			part(m, "Twine", V(0.14, 1.56, size.Z + 0.05), CFrame.new(x, -0.75, 0), "burlap", Color3.fromRGB(110, 90, 64))
		end
	end,
	barrels = function(m, size)
		for _, x in { -1.2, 1.2 } do
			local b = part(m, "Barrel", V(size.Z - 0.4, 2.2, 2.2), CFrame.new(x, -1.2, 0) * CFrame.Angles(0, rad(90), 0), "oak")
			;(b :: Part).Shape = Enum.PartType.Cylinder
			for _, z in { -1.3, 1.3 } do
				local h = part(m, "Hoop", V(0.24, 2.3, 2.3), CFrame.new(x, -1.2, z) * CFrame.Angles(0, rad(90), 0), "iron")
				;(h :: Part).Shape = Enum.PartType.Cylinder
			end
		end
		for k = 0, 3 do
			part(m, "Board", V(size.X, 0.28, size.Z / 4 - 0.08), CFrame.new(jit(0.12), -0.14, -size.Z / 2 + (k + 0.5) * size.Z / 4), "planks")
		end
	end,
	table = function(m, size)
		for k = 0, 3 do
			part(m, "Board", V(size.X / 4 - 0.05, 0.42, size.Z), CFrame.new(-size.X / 2 + (k + 0.5) * size.X / 4, -0.21, jit(0.06)), "planks")
		end
		for _, x in { -size.X / 2 + 0.6, size.X / 2 - 0.6 } do
			for _, z in { -size.Z / 2 + 0.7, size.Z / 2 - 0.7 } do
				beam(m, "Leg", V(x, -0.3, z), V(x * 1.05, -3, z * 1.05), 0.45, 0.45, "oakDark")
			end
		end
	end,
}

local function floats()
	local f = section("Floats")
	K.seed(4113)
	supports.FilterDescendantsInstances = { f }
	local over, hull = cfg.Float.Over, cfg.Float.Hull
	local high = 0
	for i, spec in cfg.Floats do
		local size = cfg.FloatKinds[spec.kind]
		local m = model(f, "Float" .. i)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		-- the unseen solid: what one stands on, and what keeps a swimmer from coming up beneath it
		local deck = unseen(m, "Deck", V(size.X, hull, size.Z), CFrame.new(0, -hull / 2, 0))
		FLOAT_LOOK[spec.kind](m, size)
		if spec.lamp then
			-- a lantern on a crook: a small light far out on the black water, and somebody stands beside it
			local foot = CFrame.new(-size.X * 0.37, 0, size.Z * 0.36)
			pole(m, "Crook", (foot * CFrame.new(0, -0.3, 0)).Position, (foot * CFrame.new(0.1, 5.7, -0.05)).Position, 0.14, "oakDark")
			pole(m, "Crook", (foot * CFrame.new(0.05, 5.62, -0.05)).Position, (foot * CFrame.new(1.25, 6.05, -0.1)).Position, 0.1, "oakDark")
			beam(m, "Chain", (foot * CFrame.new(1.15, 6, -0.1)).Position, (foot * CFrame.new(1.15, 5.2, -0.1)).Position, 0.06, 0.06, "ironDark")
			K.prop(m, "Lantern", foot * CFrame.new(1.15, 3.7, -0.1), 0.85)
			local glow = part(m, "LampGlow", V(0.34, 0.46, 0.34), foot * CFrame.new(1.15, 4.3, -0.1), "ember")
			glow.Transparency = 0.35
			K.pointLight(glow, LIGHT, 1.5, 22)
			glow:SetAttribute("Glint", "candle")
			glow:SetAttribute("GlintFar", 220)
			CollectionService:AddTag(glow, "TLK_Glint")
		end
		-- where it lies when there is no water left under it: on whatever is highest below
		local turn = CFrame.Angles(0, rad(spec.yaw or 0), 0)
		local rest = GROUND
		for _, dx in { -0.42, 0, 0.42 } do
			for _, dz in { -0.42, 0, 0.42 } do
				local p = CFrame.new(spec.x, L1 - 0.2, spec.z) * turn * CFrame.new(dx * size.X, 0, dz * size.Z)
				local hit = workspace:Raycast(p.Position, V(0, -14, 0), supports)
				if hit then
					rest = math.max(rest, hit.Position.Y)
				end
			end
		end
		local thick = if spec.kind == "barrels" then 2.3 elseif spec.kind == "hay" then 1.5 elseif spec.kind == "table" then 3 else 1
		rest = math.min(rest + thick, L1 + over)
		high = math.max(high, rest)
		-- it was made round the middle of its top; now to its place, and all of it hangs on the deck: the screens move only that
		local home = CFrame.new(spec.x, L1 + over, spec.z) * turn
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = home * p.CFrame
			end
		end
		m.PrimaryPart = deck
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p ~= deck then
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.Massless = true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = deck, p
				w.Parent = p
				p.Anchored = false
			end
		end
		m:SetAttribute("Kind", spec.kind)
		m:SetAttribute("Rest", rest)
		m:SetAttribute("Home", CFrame.new(spec.x, 0, spec.z) * turn)
		CollectionService:AddTag(m, "TLK_Float")
	end
	say(("floats: %d"):format(#cfg.Floats))
end

--==========================================================================
-- THINGS
--==========================================================================
-- A sluice's wheel on its stand; the wheel is a model of its own, turned about the frame's X.
local function sluiceWheel(f: Instance, i: number)
	local q = cfg.Quays[i]
	local m = model(f, "Sluice" .. i)
	-- the wheel stands across the wall: whoever turns it looks west, the lake is behind them
	local foot = CFrame.new(q.Wheel) * CFrame.Angles(0, rad(90), 0)
	local AXLE = 3.5
	for _, s in { -1, 1 } do
		beam(m, "Cheek", (foot * CFrame.new(-1.6, -0.2, s * 1.4)).Position, (foot * CFrame.new(-1.6, 4.4, s * 0.35)).Position, 0.7, 0.55, "oakDark")
		beam(m, "Sole", (foot * CFrame.new(-2.4, 0.2, s * 1.5)).Position, (foot * CFrame.new(1.2, 0.2, s * 1.5)).Position, 0.6, 0.5, "oakDark")
	end
	beam(m, "Head", (foot * CFrame.new(-1.6, 4.4, -1)).Position, (foot * CFrame.new(-1.6, 4.4, 1)).Position, 0.8, 0.6, "oakDark")
	-- the rack of the sluice board goes up beside the axle as it turns
	local rack = model(m, "Rack")
	part(rack, "Bar", V(0.34, 6.4, 0.8), foot * CFrame.new(-2.5, 2.2, 0), "ironDark") -- (rust is red in the light of a fire)
	for k = 0, 9 do
		part(rack, "Tooth", V(0.5, 0.2, 0.8), foot * CFrame.new(-2.32, -0.6 + k * 0.62, 0), "ironDark").CastShadow = false
	end
	local wheel = model(m, "Wheel")
	local axle = foot * CFrame.new(0, AXLE, 0)
	piece("WorksKit", "RamWheel_Wood", axle, wheel, 1.62)
	piece("WorksKit", "RamWheel_Iron", axle, wheel, 1.62)
	pole(wheel, "Axle", (axle * CFrame.new(-2.5, 0, 0)).Position, (axle * CFrame.new(0.7, 0, 0)).Position, 0.26, "ironDark")
	-- four grips round the rim
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		local at = axle * CFrame.new(0.5, math.cos(a) * 2.2, math.sin(a) * 2.2)
		pole(wheel, "Grip", at.Position, (at * CFrame.new(1.0, 0, 0)).Position, 0.16, "oak")
	end
	wheel.WorldPivot = axle
	unseen(m, "Solid", V(1.2, 5, 4.6), foot * CFrame.new(-0.6, 2.5, 0))
	m:SetAttribute("Axle", axle)
	m:SetAttribute("Sluice", i)
	mark("Wheel" .. i, foot * CFrame.new(1.4, AXLE, 0))
	return m
end

local function barrel(f: Instance, name: string, at: Vector3, out: Vector3): Model?
	local b = K.prop(f, "Barrel", CFrame.new(at) * CFrame.Angles(0, rad(rand(0, 360)), 0), 0.9)
	if b then
		b.Name = name
		b:SetAttribute("Out", out)
	end
	return b
end

-- a child's boat: a whittled hull, a leaf of a sail, the stump of a candle. `burning`: with its light (the one that goes ahead);
-- the others have theirs put out until Client/Controllers/YardsController lights them.
local SAIL = Color3.fromRGB(74, 104, 70)
local function toyBoat(f: Instance, name: string, at: Vector3, burning: boolean): Model
	local m = model(f, name)
	local k = 1.5 -- (one sees it from sixty studs off)
	local WOOD, RIM = Color3.fromRGB(150, 112, 78), Color3.fromRGB(104, 74, 50)
	local hull = part(m, "Hull", V(0.62, 0.3, 1.3) * k, CFrame.new(0, 0.05 * k, 0), "oak", WOOD)
	for _, s in { -1, 1 } do
		-- the two cheeks of the bow, and the rim along each side
		wedge(m, "Bow", V(0.3, 0.31, 0.72) * k, CFrame.new(V(s * 0.155, 0.05, -1.01) * k) * CFrame.Angles(0, 0, rad(-90 * s)), "oak", WOOD)
		beam(m, "Rim", V(s * 0.31, 0.24, 0.68) * k, V(s * 0.31, 0.24, -0.66) * k, 0.07 * k, 0.12 * k, "oakDark").Color = RIM
		beam(m, "Rim", V(s * 0.31, 0.24, -0.62) * k, V(0, 0.27, -1.38) * k, 0.07 * k, 0.12 * k, "oakDark").Color = RIM
	end
	beam(m, "Rim", V(-0.34, 0.24, 0.66) * k, V(0.34, 0.24, 0.66) * k, 0.07 * k, 0.12 * k, "oakDark").Color = RIM
	-- a twig for a mast, a yard, and a rag of green for a sail (green is the way on, everywhere in this castle)
	pole(m, "Mast", V(0, 0.18, -0.3) * k, V(0.03, 1.62, -0.36) * k, 0.055 * k, "oakDark")
	pole(m, "Yard", V(-0.5, 1.42, -0.36) * k, V(0.5, 1.46, -0.34) * k, 0.04 * k, "oakDark")
	part(m, "Sail", V(0.84, 0.52, 0.025) * k, CFrame.new(V(0, 1.17, -0.31) * k) * CFrame.Angles(rad(9), 0, rad(2)), "linen", SAIL)
	part(m, "Sail", V(0.78, 0.44, 0.025) * k, CFrame.new(V(0, 0.71, -0.33) * k) * CFrame.Angles(rad(-13), 0, rad(2)), "linen", SAIL)
	local wax = part(m, "Wax", V(0.36, 0.2, 0.2) * k, CFrame.new(V(0, 0.37, 0.26) * k) * CFrame.Angles(0, 0, rad(90)), "linen", Color3.fromRGB(226, 212, 178))
	;(wax :: Part).Shape = Enum.PartType.Cylinder
	local dish = part(m, "Dish", V(0.05, 0.34, 0.34) * k, CFrame.new(V(0, 0.22, 0.26) * k) * CFrame.Angles(0, 0, rad(90)), "ironDark")
	;(dish :: Part).Shape = Enum.PartType.Cylinder
	local flame = part(m, "Flame", V(0.1, 0.24, 0.1) * k, CFrame.new(V(0, 0.67, 0.26) * k), "ember")
	K.pointLight(flame, LIGHT, if burning then 1.3 else 1.9, if burning then 15 else 22)
	flame:SetAttribute("Glint", "candle")
	flame:SetAttribute("GlintFar", 170)
	if burning then
		CollectionService:AddTag(flame, "TLK_Glint")
	else
		flame.Transparency = 1
		for _, d in flame:GetDescendants() do
			if d:IsA("Light") then
				d.Enabled = false
			end
		end
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			if p ~= hull then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = hull, p
				w.Parent = p
				p.Anchored = false
				p.Massless = true
			end
		end
	end
	m.PrimaryPart = hull
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	hull.CFrame = CFrame.new(at.X, L1 + 0.05, at.Z)
	return m
end

local function boat(f: Instance)
	toyBoat(f, "Boat", cfg.Boat.Ways[1][1], true)
	-- the little fleet, that has no light yet
	for i, at in cfg.Fleet.At do
		toyBoat(f, "Fleet" .. i, at, false)
	end
end

local function gate(f: Instance)
	-- the stop-planks behind the grille of the way out (the trial hangs them on the grille), and two fires over its arch
	local m = model(f, "StopPlanks")
	local x0, x1 = 131, 175
	for row = 0, 8 do
		local y0 = GROUND - 0.4 + row * 1.34
		local at = x0 - (row % 2) * 5
		while at < x1 - 0.1 do
			local long = rand(11, 16)
			local from, to = math.max(at, x0), math.min(at + long, x1)
			if to - from > 0.5 then
				box(m, "Board", from + 0.04, to - 0.04, y0 + 0.02, y0 + 1.32, -727.9, -727.3 + jit(0.06), "planks")
			end
			at += long
		end
	end
	for _, x in { 134, 143.5, 153, 162.5, 172 } do
		beam(m, "Post", V(x, GROUND - 0.5, -727), V(x, 13.9, -727), 0.9, 0.7, "oakDark", Vector3.zAxis)
	end
	soak(m, L1)
	for _, x in { 134.5, 171.5 } do
		local b = model(f, "GateFire")
		beam(b, "Bracket", V(x, 32.4, -723.4), V(x, 33.6, -718.6), 0.5, 0.5, "ironDark")
		beam(b, "Strut", V(x, 29.6, -723.2), V(x, 32.9, -719.8), 0.35, 0.35, "ironDark")
		basket(b, V(x, 35.2, -718.4), 1.5, 60, 520)
	end
end

local function things()
	marks = section("Marks")
	local f = section("Things")
	K.seed(4114)
	-- the court: two baskets of fire on the ground, one on the dam's head beside the page
	lantern(f, V(133.5, GROUND, -244.5))
	lantern(f, V(169.5, GROUND, -258))
	lantern(f, V(143.6, DAM_TOP, -268.6), 260)
	-- the page: on a crate at the head of the stair
	K.prop(f, "Crate", CFrame.new(156.4, DAM_TOP, -268.2) * CFrame.Angles(0, rad(14), 0), 0.8)
	mark("Page", CFrame.new(156.4, DAM_TOP + 2.2, -268.2) * CFrame.Angles(0, rad(180), 0))
	-- the two wheels, a fire beside each, barrels on the edge
	sluiceWheel(f, 1)
	sluiceWheel(f, 2)
	lantern(f, V(-155.8, DAM_TOP, -345.6), 340)
	lantern(f, V(-175.6, 8.2, -647.6), 340)
	barrel(f, "Barrel1", V(-146.6, DAM_TOP, -344.4), Vector3.xAxis)
	barrel(f, "Barrel2", V(-146.6, DAM_TOP, -368.6), Vector3.xAxis)
	barrel(f, "Barrel3", V(-164.6, 8.2, -647), Vector3.xAxis)
	barrel(f, "Barrel4", V(-164.6, 8.2, -661.6), Vector3.xAxis)
	barrel(f, "Barrel5", V(140, DAM_TOP, -385), -Vector3.xAxis)
	barrel(f, "Barrel6", V(-152.5, 8, -434), Vector3.xAxis)
	-- the planks that lie ready: each is where it waits, and knows where it will lie
	local function ready(name: string, wait: { Vector3 }, lie: { Vector3 }, wide: number)
		local p = plank(f, name, wait[1], wait[2], wide, 3)
		local mid = (lie[1] + lie[2]) / 2
		p.WorldPivot = CFrame.lookAt((wait[1] + wait[2]) / 2, wait[2])
		p:SetAttribute("Lie", CFrame.lookAt(mid, lie[2]))
		p:SetAttribute("From", lie[1])
		return p
	end
	ready("ReadyPlank1", { V(95.2, 15.5, -413.4), V(91.4, 15.5, -404.6) }, { V(93.4, 15.42, -411.2), V(80.6, 15.42, -411.2) }, 2.4)
	ready("ReadyPlank2", { V(-152.2, 8.3, -454.6), V(-152.2, 8.3, -440.6) }, { V(-151, 8.28, -453), V(-151.8, 8.28, -468.4) }, 2.4)
	-- the old tree on its mound, and what somebody hid under it
	local kit = assets:FindFirstChild("ForestKit")
	local tree = kit and kit:FindFirstChild("Bare5")
	if tree and tree:IsA("Model") then
		local t = tree:Clone()
		t.Name = "OldTree"
		local bb, size = t:GetBoundingBox()
		t:PivotTo(CFrame.new(MOUND.X - 1.5, MOUND_TOP - 0.7 + size.Y / 2, MOUND.Z + 1.5) * bb:ToObjectSpace(t:GetPivot()))
		t.Parent = f
	end
	mark("Chest1", CFrame.new(MOUND.X + 2.6, MOUND_TOP - 0.3, MOUND.Z - 2) * CFrame.Angles(0, rad(150), 0))
	mark("Chest2", CFrame.new(-106.5, 8.25, -544) * CFrame.Angles(0, rad(-90), 0))
	-- the four pictures of the child's album (configs/Album.Places): on the table and the crate of the two lofts, by their
	-- candles; under the old tree; where the garden's wall ends. A picture looks the way its mark does.
	local LOFT = 15.23 -- (the boards of a cottage's upper floor)
	mark("picture_a", K.at(150, -302, "W") * CFrame.new(2.3, LOFT - GROUND + 2.1, -4.9) * CFrame.Angles(0, rad(180), 0))
	mark("picture_b", K.at(-157, -405, "E") * CFrame.new(4.5, LOFT - GROUND + 2.0, -4.9) * CFrame.Angles(0, rad(180), 0))
	mark("picture_c", CFrame.new(MOUND.X + 0.4, MOUND_TOP - 0.15, MOUND.Z - 2.4) * CFrame.Angles(0, rad(20), 0))
	mark("picture_d", CFrame.new(-113.5, 8.22, -545.1) * CFrame.Angles(0, rad(180), 0))
	boat(f)
	gate(f)
	--------------------------------------------------------------------------
	-- where everything is
	--------------------------------------------------------------------------
	local high = { V(107, DAM_TOP, -296.5), V(48, 15.3, -409.5), V(-21, DAM_TOP, -279), V(-155, 15.3, -407), V(-36, 13.3, -412) }
	local low = { V(-130, 8.2, -544), V(-120, 8.2, -560), V(-101, 8.2, -520), V(-150, 8.4, -584) }
	for i, at in high do
		mark("Dead" .. i, at)
	end
	for i, at in low do
		mark("Dead" .. (#high + i), at)
	end
	mark("Respawn0", CFrame.lookAt(V(140, DAM_TOP + 3, -268), V(140, DAM_TOP + 3, -300)))
	mark("Respawn1", CFrame.lookAt(V(-149, DAM_TOP + 3, -349), V(-149, DAM_TOP + 3, -400)))
	mark("Respawn2", CFrame.lookAt(V(-168, 8.2 + 3, -650), V(-150, 8.2 + 3, -664)))
	mark("StairFoot", V(-153, GROUND, -666.6))
	mark("Pool", V(cfg.Lake.Pools[1].x, GROUND, cfg.Lake.Pools[1].z))
	mark("GateLine", V(153, GROUND, -730))
	-- the light of the place
	local L = cfg.Lake
	local zone = unseen(f, "Zone", V(L.X1 - L.X0, 90, L.Z1 - L.Z0), CFrame.new((L.X0 + L.X1) / 2, 35, (L.Z0 + L.Z1) / 2))
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	zone:SetAttribute("Profile", cfg.LightProfile)
	zone:SetAttribute("Priority", 2)
	CollectionService:AddTag(zone, "TLK_LightZone")
	say("things: wheels, planks, barrels, fires, the tree, the boat, the gate's planks, the marks")
end

--==========================================================================
-- THE DROWNED ONE'S BODY
--==========================================================================
--[[
	A starved body, half as large again as a man, as pale as what has lain in water for years, and what is left of its hair hangs
	from its skull in wet strands, with weed in it. It lies on the shelf of the dead (`Assets.Undead.the_drowned`), from where
	World/EnemyService takes it (configs/Enemies.the_drowned). How it swims and runs: Shared/Anim/DrownedMotion.
]]
local DROWNED_TALL = 1.5
local function body()
	local store = assets:FindFirstChild("Undead")
	local source = store and store:FindFirstChild("dead_starved")
	if not (store and source and source:IsA("Model")) then
		warn("[Yards] no Undead.dead_starved: the Drowned One has no body")
		return
	end
	local old = store:FindFirstChild("the_drowned")
	if old then
		old:Destroy()
	end
	K.seed(4115)
	local m = source:Clone()
	m.Name = "the_drowned"
	m:SetAttribute("Type", "the_drowned")
	for _, look in m:GetDescendants() do
		if look:IsA("SurfaceAppearance") then
			look.Color = Color3.fromRGB(226, 238, 240)
		end
	end
	local head = m:FindFirstChild("Head")
	local chest = m:FindFirstChild("UpperTorso")
	if head and head:IsA("BasePart") and chest and chest:IsA("BasePart") then
		local HAIR, WEED = Color3.fromRGB(26, 25, 23), Color3.fromRGB(44, 44, 32)
		local function hang(on: BasePart, p: BasePart, color: Color3, material: Enum.Material)
			p.Color = color
			p.Material = material
			p.MaterialVariant = ""
			p.Reflectance = 0.06 -- (wet)
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = on, p
			w.Parent = p
			p.Anchored = false
		end
		local function strand(on: BasePart, a: Vector3, b: Vector3, thick: number, color: Color3)
			hang(on, pole(m, "Strand", a, b, thick, "dark"), color, Enum.Material.SmoothPlastic)
		end
		-- (in the head's own frame: its up is up when it looks at you, whatever stoop the body is kept in)
		local H, C = head.CFrame, chest.CFrame
		local half = head.Size / 2
		-- before the face: over one of its eyes, never over the other
		local FACE = { -58, -50, -42, -35, -28, -21, -13, 1, 44, 53 }
		for i = 1, 38 + #FACE do
			-- round the skull: thick behind and at the sides
			local before = FACE[i - 38]
			local a = if before then rad(180 + before) else rad(-122 + 244 * (i - 1) / 37 + rand(-3, 3))
			local out = V(math.sin(a), 0, math.cos(a))
			-- from the crown over the bulge of the skull to its edge, and down (a little outside of it: it must not go into the bone)
			local crown = V(out.X * half.X * 0.2, half.Y * 1.01, half.Z * (0.06 + out.Z * 0.3))
			local bulge = V(out.X * half.X * 0.74, half.Y * 0.8, half.Z * (0.04 + out.Z * 0.82))
			local edge = V(out.X * half.X * 1.04, half.Y * rand(0.26, 0.42), half.Z * (0.02 + out.Z * 1.08))
			local long = if before then rand(0.7, 1.35) else rand(0.9, 1.95)
			local to = edge + out * (if before then rand(0.02, 0.07) else rand(-0.02, 0.14)) + V(rand(-0.06, 0.06), -long, rand(-0.05, 0.07))
			local thick = if before then rand(0.014, 0.026) else rand(0.024, 0.052)
			strand(head, H * crown, H * bulge, thick, HAIR)
			strand(head, H * bulge, H * edge, thick, HAIR)
			strand(head, H * edge, H * to, thick * 0.85, if not before and chance(0.16) then WEED else HAIR)
		end
		-- weed over its shoulders
		local neck = head:FindFirstChild("Neck")
		local nape = if neck and neck:IsA("Motor6D") then neck.C0.Position else V(0, chest.Size.Y / 2, 0)
		for i = 1, 12 do
			local x = rand(-0.62, 0.62)
			local front = i % 3 == 0
			local from = nape + V(x, -0.1 - math.abs(x) * 0.28, if front then -rand(0.24, 0.34) else rand(0.16, 0.3))
			strand(chest, C * from, C * (from + V(rand(-0.1, 0.1) + x * 0.12, -rand(0.7, 1.6), if front then -0.06 else rand(0.02, 0.16))), rand(0.018, 0.04), if i % 4 == 0 then HAIR else WEED)
		end
		--[[
			What is left of its clothes: dark wet cloth in strips, round the hips and down the thighs. (Under water the body is one
			pale shape: without it nobody sees that it wears anything.) A ring of strips round the line from `a` down to `b`, in the
			frame of what they hang on; `wide`, `deep`: the ring; each strip as long as `least`..`most` of the way to `b`.
		]]
		local CLOTH = { Color3.fromRGB(35, 39, 37), Color3.fromRGB(47, 47, 39), Color3.fromRGB(28, 30, 31), Color3.fromRGB(40, 36, 31) }
		local function rags(on: BasePart, a: Vector3, b: Vector3, count: number, wide: number, deep: number, flare: number, least: number, most: number)
			local down = (b - a).Unit
			local right = (Vector3.xAxis - down * Vector3.xAxis:Dot(down)).Unit
			local back = right:Cross(-down)
			for i = 1, count do
				local turn = (i + rand(-0.2, 0.2)) / count * math.pi * 2
				local out = right * (math.sin(turn) * wide) + back * (math.cos(turn) * deep)
				local over = if i % 2 == 0 then 1.07 else 1
				local top = a + out * over
				local foot = a + down * ((b - a).Magnitude * rand(least, most)) + out * over * flare
				local up = (top - foot).Unit
				local side = up:Cross(out.Unit).Unit
				local strip = part(m, "Rag", V(2 * math.pi * math.max(wide, deep) / count * rand(1, 1.7), (top - foot).Magnitude, 0.022), on.CFrame * CFrame.fromMatrix((top + foot) / 2, side, up, side:Cross(up)) * CFrame.Angles(0, rand(-0.25, 0.25), rand(-0.07, 0.07)), "dark")
				hang(on, strip, CLOTH[1 + i % #CLOTH], Enum.Material.Fabric)
			end
		end
		local hips = m:FindFirstChild("LowerTorso")
		local function joint(on: string, name: string): Motor6D?
			local limb = m:FindFirstChild(on)
			local found = limb and limb:FindFirstChild(name)
			return if found and found:IsA("Motor6D") then found else nil
		end
		local waist = joint("UpperTorso", "Waist")
		if hips and hips:IsA("BasePart") then
			local middle = if waist then waist.C0.Position else V(0, hips.Size.Y / 2, 0)
			for _, s in { "Left", "Right" } do
				local hip, knee = joint(s .. "UpperLeg", s .. "Hip"), joint(s .. "LowerLeg", s .. "Knee")
				local thigh = m:FindFirstChild(s .. "UpperLeg")
				if hip and knee and thigh and thigh:IsA("BasePart") then
					rags(thigh, hip.C1.Position + V(0, -0.12, 0), knee.C0.Position, 14, 0.32, 0.36, 0.84, 0.5, 1.06)
				end
			end
			rags(hips, middle + V(0, -0.06, 0), middle + V(0, -1.05, 0), 27, 0.5, 0.42, 1.1, 0.5, 1.05)
			rags(hips, middle + V(0, 0.1, 0), middle + V(0, -0.14, 0), 16, 0.49, 0.41, 1.03, 0.9, 1) -- (its belt)
			-- and what trails behind it in the water
			for i = 1, 7 do
				local x = -0.42 + 0.14 * (i - 1) + rand(-0.04, 0.04)
				local top = middle + V(x, -0.2, 0.4 - math.abs(x) * 0.3)
				local foot = top + V(rand(-0.1, 0.1), -rand(1.2, 2.1), rand(0.1, 0.24))
				local up = (top - foot).Unit
				local side = up:Cross(Vector3.zAxis).Unit
				hang(hips, part(m, "Rag", V(rand(0.1, 0.2), (top - foot).Magnitude, 0.022), hips.CFrame * CFrame.fromMatrix((top + foot) / 2, side, up, side:Cross(up)), "dark"), CLOTH[1 + i % #CLOTH], Enum.Material.Fabric)
			end
		end
	end
	m:ScaleTo(DROWNED_TALL)
	m.Parent = store
	say(("body: the_drowned, %g times a man"):format(DROWNED_TALL))
end

--==========================================================================
-- WATER
--==========================================================================
--[[
	Fills the lake to `level` (0: none, but what the hollows keep). The same reckoning as Server/World/Trial/LakeWater, which
	lets it down in the game.
]]
local function fill(level: number)
	local L = cfg.Lake
	local box3 = region(L.X0, L.X1, -8, L.Top, L.Z0, L.Z1)
	local ch = Terrain:ReadVoxelChannels(box3, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	local size = ch.Size
	local low = box3.CFrame.Position - box3.Size / 2
	for x = 1, size.X do
		for z = 1, size.Z do
			local px, pz = low.X + (x - 0.5) * 4, low.Z + (z - 0.5) * 4
			local wet = cfg.wet(px, pz)
			local pool = false
			for _, p in L.Pools do
				pool = pool or (px - p.x) ^ 2 + (pz - p.z) ^ 2 < (p.r + 3) ^ 2
			end
			local own = if not wet then -100 elseif pool then math.max(level, L.PoolLevel) else level
			for y = 1, size.Y do
				local want = math.clamp((own - (low.Y + (y - 1) * 4)) / 4, 0, 1)
				ch.LiquidOccupancy[x][y][z] = if ch.SolidOccupancy[x][y][z] >= 1 then 0 else want
			end
		end
	end
	Terrain:WriteVoxelChannels(box3, 4, { SolidMaterial = ch.SolidMaterial, SolidOccupancy = ch.SolidOccupancy, LiquidOccupancy = ch.LiquidOccupancy })
end

local function water(level: number)
	fill(level)
	workspace:SetAttribute("LakeFrom", level)
	workspace:SetAttribute("LakeTo", level)
	workspace:SetAttribute("LakeAt", 0)
	workspace:SetAttribute("LakeFor", 0)
	-- black water, that gives back the moon and the fires; and clear for a few studs, so that the posts go down into it, and
	-- something pale goes by beneath a raft (less clear, and it is mud wherever a torch stands near it)
	Terrain.WaterColor = Color3.fromRGB(3, 7, 9)
	Terrain.WaterTransparency = 0.7
	Terrain.WaterReflectance = 1
	Terrain.WaterWaveSize = 0.12
	Terrain.WaterWaveSpeed = 7
	say(("water: at %g"):format(level))
end

--==========================================================================
local PARTS: { [string]: () -> () } = {
	shelf = shelf,
	earth = earth,
	stone = stone,
	houses = houses,
	kept = kept,
	floats = floats,
	things = things,
	body = body,
	water = function()
		water(L1)
	end,
	dry = function()
		water(0)
	end,
}

return function(what: string?): string
	table.clear(said)
	local recording = ChangeHistoryService:TryBeginRecording("BuildYards")
	local before = K.count()
	for _, name in if what == nil or what == "all" then { "shelf", "earth", "stone", "houses", "kept", "things", "floats", "body", "water" } else what:split(" ") do
		if name == "floats" then
			marks = folder(root, "Marks")
		end
		assert(PARTS[name], "no such part: " .. name)()
		task.wait()
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	table.insert(said, ("%d parts made"):format(K.count() - before))
	return table.concat(said, "\n")
end
