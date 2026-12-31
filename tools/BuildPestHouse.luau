--[[
	BuildPestHouse.luau (2026-12-30)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(bundle.__Tools.BuildPestHouse.Source)()()          builds the house (safe to run again)
	                                     loadstring(bundle.__Tools.BuildPestHouse.Source)()("undo")    takes it away and puts the old
	                                                                                                   yard back, as it was

	Area 1 made new: the Pest House (docs/systems/PestHouse.md). A long low house of plaster and black timber that shuts the outer ward
	from wall to wall; in it the washing room, the corridor of candles, the great ward, the linen room, the still room, the cold room and
	the corner of a child. Everything stands where `configs/PestHouse.luau` says: this tool has no measure of a room, a door, a bed or a
	flame of its own, so what is moved there moves here, for the Nurse's ways (Shared/World/PestPlan) and for the check with it.

	  Gameplay.Battleground.Decorations.Area1.PestHouse
	    Shell      floors, walls, ceilings, roofs            Rooms     what stands in each room, one folder for each
	    Doors      front, last (two leaves each)             Window    the boards the wind breaks
	    Candles    one model for each, named by its id       Fires     the four fever fires;  Hearth, Torch (the ring by the door)
	    Shared     the five soft lights of the corridor      Lamps     the four over the last door
	    Lying      what lies where a sleeper lies            Hiding    those who draw the blanket over their head
	    Solid      unseen: what a body meets                 Zones     unseen: the dark (configs/LightZones)
	    Rule       the rule in chalk, on boards, beside the front door

	WHAT GOES AWAY. The old outer ward behind the arrival yard (the barricade, the barracks, the sergeants' house ...) is not thrown away:
	ServerStorage.Assets.Retired.Area1, each thing with the attribute `From` = where it stood in the tree. Nothing south of the yard's
	line (PestHouse.Yard) is touched.

	OUT OF WHAT. Only things of the shelf (ServerStorage.Assets) and plain parts with the place's own materials. The sheets and curtains
	are the folds of a cloak (BodyKit.cloak), hung up: one mesh instead of a stack of boards, and it falls like cloth.

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local CollectionService = game:GetService("CollectionService")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local function fresh(module: Instance): any
	return require(module:Clone()) -- Studio keeps an old copy of a module it has seen
end

local cfg = fresh(ReplicatedStorage.Config.PestHouse)
local album = fresh(ReplicatedStorage.Config.Album)
local ChalkHand = fresh(ReplicatedStorage.Shared.World.ChalkHand)

local V3 = Vector3.new
local rad = math.rad
local F, G = cfg.Floor, cfg.Ground
local UP = Vector3.yAxis

local SEED = 1348
local rng = Random.new(SEED)
local function rand(a: number, b: number): number
	return rng:NextNumber(a, b)
end

local rooms: { [string]: any } = {}
for _, r in cfg.Rooms do
	rooms[r.id] = r
end
local doors: { [string]: any } = {}
for _, d in cfg.Doors do
	doors[d.id] = d
end

--==========================================================================
-- MATERIALS: the castle's own (tools/BuildWards), greyer. { material, variant, colour, how far a piece may be from it }
--==========================================================================
local Mat = Enum.Material
local RGB = Color3.fromRGB
local MAT: { [string]: any } = {
	plaster = { Mat.Plaster, "TLK_Daub", RGB(172, 163, 146), 0.05 },
	plasterIn = { Mat.Plaster, "TLK_Daub", RGB(150, 144, 132), 0.05 },
	oak = { Mat.Wood, "TLK_OakBeam", RGB(92, 78, 68), 0.1 }, -- upright
	beam = { Mat.Wood, "TLK_OakBeam1", RGB(92, 78, 68), 0.1 }, -- lying
	oakPale = { Mat.Wood, "TLK_OakBeam1", RGB(132, 116, 98), 0.08 },
	planks = { Mat.WoodPlanks, "TLK_OldPlanks", RGB(128, 112, 96), 0.09 },
	planksDark = { Mat.WoodPlanks, "TLK_OldPlanks", RGB(84, 73, 64), 0.08 },
	thatch = { Mat.Grass, "TLK_Thatch2", RGB(150, 142, 124), 0.07 },
	thatchDark = { Mat.Grass, "TLK_Thatch3", RGB(116, 107, 92), 0.07 },
	hay = { Mat.Grass, "TLK_Hay", RGB(206, 184, 132), 0.06 },
	stone = { Mat.Slate, nil, RGB(104, 101, 96), 0.07 },
	stoneDark = { Mat.Slate, nil, RGB(74, 72, 70), 0.07 },
	earth = { Mat.Slate, "TLK_YardMud", RGB(84, 76, 66), 0.05 },
	soot = { Mat.Slate, nil, RGB(30, 27, 26), 0.05 },
	iron = { Mat.Metal, "TLK_OldIron", RGB(70, 66, 62), 0.06 },
	copper = { Mat.Metal, nil, RGB(134, 86, 58), 0.07 },
	linen = { Mat.Fabric, "TLK_OldLinen", RGB(178, 170, 152), 0.05 },
	linenGrey = { Mat.Fabric, "TLK_OldLinen", RGB(140, 135, 124), 0.06 },
	wool = { Mat.Fabric, "TLK_OldWool", RGB(98, 90, 82), 0.09 },
	leather = { Mat.Leather, nil, RGB(70, 54, 42), 0.12 },
	parchment = { Mat.Fabric, "TLK_Parchment", RGB(206, 194, 166), 0.03 },
	chalk = { Mat.Concrete, nil, RGB(205, 200, 186), 0.02 }, -- (rough, or it shines: Shared/Fear/Chalk)
	water = { Mat.Glass, nil, RGB(44, 52, 52), 0 },
	dark = { Mat.SmoothPlastic, nil, RGB(8, 8, 9), 0 },
	ember = { Mat.Neon, nil, RGB(196, 74, 26), 0.05 },
	flame = { Mat.Neon, nil, RGB(255, 178, 92), 0 },
	moon = { Mat.Neon, nil, RGB(126, 146, 178), 0 },
	night = { Mat.Neon, nil, RGB(47, 59, 88), 0 }, -- the sky in a window: night, not day
}

local known: { [string]: boolean } = {}
local function hasVariant(name: string): boolean
	if known[name] == nil then
		known[name] = MaterialService:FindFirstChild(name, true) ~= nil
	end
	return known[name]
end

local function dress(p: BasePart, key: string, share: number?)
	local m = MAT[key]
	local f = (share or 1) * (1 + rand(-m[4], m[4]))
	p.Material = m[1]
	p.MaterialVariant = if m[2] and hasVariant(m[2]) then m[2] else ""
	p.Color = Color3.new(math.clamp(m[3].R * f, 0, 1), math.clamp(m[3].G * f, 0, 1), math.clamp(m[3].B * f, 0, 1))
end

--==========================================================================
-- PIECES. Nothing that is only looked at is met by a body or a ray: walls, floors, posts and the unseen `Solid` are.
--==========================================================================
local made = 0
local house: any

local function group(parent: Instance, name: string, class: string?): any
	local g = Instance.new(class or "Model")
	g.Name = name
	g.Parent = parent
	return g
end

-- A piece of the house that comes to a screen whole or not at all. Streaming promises 64 studs, and the corridor is 122 long, the way to the far candle
-- 128: whoever steps in must have its end, every one of its candles and the zone that makes it dark, on the smallest phone too.
local function whole(parent: Instance, name: string): any
	local g = group(parent, name)
	g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return g
end

local function touch(p: BasePart, solid: boolean)
	p.Anchored = true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
end

local function part(parent: Instance, name: string, size: Vector3, at: CFrame, key: string, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	touch(p, solid == true)
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 3
	dress(p, key)
	p.Parent = parent
	made += 1
	return p
end

-- a box between two corners
local function box(parent: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, key: string, solid: boolean?): Part
	return part(
		parent,
		name,
		V3(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)),
		CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		key,
		solid
	)
end

-- a squared timber from a to b, `w` across and `h` deep
local function beam(parent: Instance, name: string, a: Vector3, b: Vector3, w: number, h: number, key: string, up: Vector3?, solid: boolean?): Part
	local along = b - a
	local u = up or if math.abs(along.Unit.Y) > 0.98 then Vector3.zAxis else UP
	return part(parent, name, V3(w, h, along.Magnitude), CFrame.lookAt((a + b) / 2, b, u), key, solid)
end

-- a round one, `r` thick
local function pole(parent: Instance, name: string, a: Vector3, b: Vector3, r: number, key: string): Part
	local along = b - a
	local u = if math.abs(along.Unit.Y) > 0.98 then Vector3.zAxis else UP
	local p = part(parent, name, V3(along.Magnitude, r * 2, r * 2), CFrame.lookAt((a + b) / 2, b, u) * CFrame.Angles(0, rad(90), 0), key)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- a drum that stands: `wide` across, `high`, its foot at `foot`
local function drum(parent: Instance, name: string, foot: Vector3, wide: number, high: number, key: string): Part
	return pole(parent, name, foot, foot + V3(0, high, 0), wide / 2, key)
end

-- What the boy wrote. `board`: where his nought lies on the wall, looking INTO it. Neighbouring strokes are not as thick: where they cross, no two faces
-- lie in one plane.
local function chalk(parent: Instance, board: CFrame, lines: any, wide: number)
	for i, p in ChalkHand.plates(board, lines, wide, Random.new(SEED)) do
		part(parent, "Chalk", V3(p.long, p.wide, 0.062 + 0.014 * (i % 3)), p.cframe, "chalk")
	end
end

-- an egg: a part whose block is drawn as a ball of any three measures
local function egg(parent: Instance, name: string, size: Vector3, at: CFrame, key: string): Part
	local p = part(parent, name, size, at, key)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function wedge(parent: Instance, name: string, size: Vector3, at: CFrame, key: string): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = at
	touch(p, false)
	p.CastShadow = true
	dress(p, key)
	p.Parent = parent
	made += 1
	return p
end

local function unseen(p: BasePart): BasePart
	p.Transparency = 1
	p.CastShadow = false
	return p
end

--==========================================================================
-- THE SHELF
--==========================================================================
local ASSETS = ServerStorage:WaitForChild("Assets")
local missing: { [string]: boolean } = {}

local function shelf(path: string): Instance?
	local at: Instance? = ASSETS
	for name in path:gmatch("[^/]+") do
		at = at and at:FindFirstChild(name)
	end
	if not at and not missing[path] then
		missing[path] = true
		warn("BuildPestHouse: the shelf has no " .. path)
	end
	return at
end

-- One mesh of a kit, its own foot and front (-Z) on `at`; `size` = so many times as large along its own axes (or a number for all three).
local function piece(parent: Instance, path: string, at: CFrame, size: (Vector3 | number)?, name: string?): MeshPart?
	local k = shelf(path)
	if not k or not k:IsA("MeshPart") then
		return nil
	end
	local own = k:GetAttribute("Own")
	if typeof(own) ~= "CFrame" then
		own = k.CFrame -- (the clothes lie on the shelf as they are worn)
	end
	local s = if typeof(size) == "Vector3" then size elseif size then V3(size, size, size) else Vector3.one
	local p = k:Clone()
	p:SetAttribute("Own", nil)
	local turned = own.Rotation:VectorToObjectSpace(s)
	p.Size = k.Size * V3(math.abs(turned.X), math.abs(turned.Y), math.abs(turned.Z))
	p.CFrame = at * CFrame.new(own.Position * s) * own.Rotation
	p.Name = name or p.Name
	touch(p, false)
	p.Parent = parent
	made += 1
	return p
end

-- A whole model of the shelf, its lowest point on `at`, `scale` times as large. Lights and flames that came with it go: the lights of this
-- house are counted (docs/systems/PestHouse.md).
local function stand(parent: Instance, path: string, at: CFrame, scale: number?, name: string?): Model?
	local k = shelf(path)
	if not k or not k:IsA("Model") then
		return nil
	end
	local m = k:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	if scale and scale ~= 1 then
		m:ScaleTo(m:GetScale() * scale)
	end
	local pivot = m:GetPivot()
	m:PivotTo(CFrame.new()) -- (measured upright: a box about a turned model is not its own)
	local middle, size = m:GetBoundingBox()
	local foot = middle.Position - V3(0, size.Y / 2, 0)
	m:PivotTo(at * CFrame.new(-foot) * CFrame.new(m:GetPivot().Position))
	pivot = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			touch(d, false)
			made += 1
		end
	end
	m.Name = name or m.Name
	m.Parent = parent
	return m
end

--[[
	Cloth that hangs: the folds of a cloak, `wide` across and `high`, from a rail. `at` = the middle of its upper edge; it hangs across `at`'s
	X and falls along -Y; `deep` = how far its folds stand out. The folds look the other way when `back`.
]]
local CLOAK = "BodyKit/cloak"
local function cloth(parent: Instance, name: string, at: CFrame, wide: number, high: number, deep: number, key: string, back: boolean?): BasePart
	local k = shelf(CLOAK)
	local p: BasePart
	if k and k:IsA("MeshPart") then
		p = k:Clone()
		p.Size = V3(wide, high, deep)
		p.Name = name
		touch(p, false)
		p.Parent = parent
		made += 1
	else
		p = part(parent, name, V3(wide, high, 0.12), CFrame.new(), key)
	end
	p.CFrame = at * CFrame.new(0, -high / 2, 0) * CFrame.Angles(0, if back then math.pi else 0, 0)
	p.CastShadow = true
	dress(p, key)
	return p
end

-- Linen laid together, `size` large, its middle on `at`: what lies in the shelf's chest.
local function folded(parent: Instance, size: Vector3, at: CFrame, key: string): BasePart
	local k = shelf("TombKit/Chest/Chest_Linen")
	local p: BasePart
	if k and k:IsA("MeshPart") then
		p = k:Clone()
		p.Size = size
		p.CFrame = at
		p.Name = "Folded"
		touch(p, false)
		dress(p, key)
		p.Parent = parent
		made += 1
	else
		p = part(parent, "Folded", size, at, key)
	end
	p.CastShadow = false
	return p
end

--==========================================================================
-- FLAMES
--==========================================================================
local function lod(d: Instance, on: boolean)
	-- lights and sparks far off are put out by each screen (Controllers/DetailLodController); `LodWant` = what the game wants of them
	d:SetAttribute("LodWant", on)
	CollectionService:AddTag(d, "TLK_Lod")
	;(d :: any).Enabled = on
end

local function light(parent: Instance, range: number, brightness: number, color: Color3, shadows: boolean, on: boolean): PointLight
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = shadows
	l.Parent = parent
	lod(l, on)
	return l
end

--[[
	A tongue of flame: the flame of the shelf's candle, `high` studs, its foot on `foot`. Every screen bends it away from her
	(Controllers/FlameController, by the tag), so it remembers its foot and its height.
]]
local function tongue(parent: Instance, name: string, foot: Vector3, high: number, wide: number, kind: string, on: boolean): BasePart
	local k = shelf("TombKit/Candle/Flame")
	local size = V3(wide, high, wide)
	local p: BasePart
	if k and k:IsA("BasePart") then
		p = k:Clone()
		for _, d in p:GetChildren() do
			d:Destroy()
		end
		p.Size = size
		p.Name = name
		touch(p, false)
		p.Parent = parent
		made += 1
	else
		p = part(parent, name, size, CFrame.new(), "flame")
	end
	dress(p, "flame")
	p.CastShadow = false
	p.CFrame = CFrame.new(foot + V3(0, high / 2, 0))
	p.Transparency = if on then 0 else 1
	p:SetAttribute("Flame", kind)
	p:SetAttribute("Foot", foot)
	p:SetAttribute("Lit", on)
	CollectionService:AddTag(p, "TLK_Flame")
	return p
end

local function sparks(core: BasePart, scale: number, on: boolean)
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Fire"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Rate = 20 * scale
	fire.Lifetime = NumberRange.new(0.5, 1)
	fire.Speed = NumberRange.new(1.4 * scale, 2.8 * scale)
	fire.SpreadAngle = Vector2.new(9, 9)
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3 * scale), NumberSequenceKeypoint.new(1, 0.2) })
	fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	fire.Color = ColorSequence.new(RGB(255, 170, 70), RGB(255, 90, 30))
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Acceleration = V3(0, 3, 0)
	fire.Parent = core
	lod(fire, on)
	local spark = Instance.new("ParticleEmitter")
	spark.Name = "Sparks"
	spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spark.Rate = 4 * scale
	spark.Lifetime = NumberRange.new(1.2, 2.6)
	spark.Speed = NumberRange.new(2, 5)
	spark.SpreadAngle = Vector2.new(26, 26)
	spark.Size = NumberSequence.new(0.1)
	spark.Color = ColorSequence.new(RGB(255, 160, 60))
	spark.LightEmission = 1
	spark.Acceleration = V3(0, 2, 0)
	spark.Parent = core
	lod(spark, on)
end

local function smoke(core: BasePart, rate: number, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Rate = rate
	e.Lifetime = NumberRange.new(5, 9)
	e.Speed = NumberRange.new(2, 3.4)
	e.SpreadAngle = Vector2.new(9, 9)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(RGB(74, 72, 72))
	e.Acceleration = V3(0.7, 1, 0)
	e.LightInfluence = 1
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-16, 16)
	e.Parent = core
	return e
end

--==========================================================================
-- THE OLD YARD GOES (and comes back)
--==========================================================================
local function decorations(): Instance
	return (workspace :: any).Gameplay.Battleground.Decorations.Area1
end

-- whole things of the old ward that stand behind the arrival yard
local OLD = { "Ruin", "Woodshed", "Barracks", "Camp", "MusterYard", "BurntStore", "WatchPlatform", "Barricade", "LastStand", "SergeantsHouse" }

local function middleOf(thing: Instance): Vector3?
	if thing:IsA("Model") then
		local ok, at = pcall(function()
			return (thing:GetBoundingBox())
		end)
		return if ok then at.Position else nil
	elseif thing:IsA("BasePart") then
		return thing.Position
	end
	return nil
end

local function inTheWay(p: Vector3): boolean
	local b = cfg.Box
	return p.X > b.X0 - 6 and p.X < b.X1 + 4 and p.Z > b.Z0 - 1 and p.Z < cfg.Yard and p.Y < 40
end

local function retired(): Instance
	local r = ASSETS:FindFirstChild("Retired") or group(ASSETS, "Retired", "Folder")
	return r:FindFirstChild("Area1") or group(r, "Area1", "Folder")
end

local function moveOut(): number
	local area, away = decorations(), retired()
	local n = 0
	local function out(thing: Instance, from: string)
		thing:SetAttribute("From", from)
		thing.Parent = away
		n += 1
	end
	for _, name in OLD do
		local thing = area:FindFirstChild(name)
		if thing then
			out(thing, "Area1")
		end
	end
	-- the lantern posts, one by one
	for _, thing in area:GetChildren() do
		if thing.Name ~= "PestHouse" and thing.Name:match("LanternPost") then
			local at = middleOf(thing)
			if at and inTheWay(at) then
				out(thing, "Area1")
			end
		end
	end
	-- the grass, the torches on the walls and the small things lie in one group each, over the whole ward: only what stands in the house goes
	for _, name in { "DryGrass", "WallTorches", "Clutter" } do
		local from = area:FindFirstChild(name)
		if from then
			for _, thing in from:GetChildren() do
				local at = middleOf(thing)
				if at and inTheWay(at) then
					out(thing, "Area1/" .. name)
				end
			end
		end
	end
	-- stones that fell off the castle's towers
	local structure = (workspace :: any).Gameplay.Battleground:FindFirstChild("Chamber1")
	structure = structure and structure:FindFirstChild("Structure")
	if structure then
		for _, d in structure:GetDescendants() do
			if d.Name == "BrokenStone" and d:IsA("BasePart") and d.Position.Y < 22 and inTheWay(d.Position) then
				out(d, "Structure/" .. (d.Parent :: Instance).Name)
			end
		end
	end
	return n
end

--[[
	The torches on the castle's walls round about cast no shadows, so their light goes through a wall and lies on the floor of a room
	where nothing burns. Each is drawn in until it ends at the house (`RangeWas`: what it had). `back`: as they were.
]]
local function neighbours(back: boolean): number
	local n = 0
	for _, l in (workspace :: any).Gameplay.Battleground:GetDescendants() do
		if not l:IsA("PointLight") or l:FindFirstAncestor("PestHouse") then
			continue
		end
		local was = l:GetAttribute("RangeWas")
		if type(was) == "number" then
			l.Range = was
			l:SetAttribute("RangeWas", nil)
		end
		local at = l.Parent
		if back or not (at and at:IsA("BasePart")) or at.Position.Z > cfg.Yard or at.Position.Y > 60 then
			continue
		end
		local far = math.huge
		for _, r in cfg.Rooms do
			local dx = math.max(r.X0 - at.Position.X, 0, at.Position.X - r.X1)
			local dz = math.max(r.Z0 - at.Position.Z, 0, at.Position.Z - r.Z1)
			far = math.min(far, math.sqrt(dx * dx + dz * dz))
		end
		if far < l.Range and not l.Shadows then
			l:SetAttribute("RangeWas", l.Range)
			l.Range = math.max(4, far)
			n += 1
		end
	end
	return n
end

local function moveBack(): number
	local area, away = decorations(), retired()
	local structure = (workspace :: any).Gameplay.Battleground.Chamber1.Structure
	local n = 0
	for _, thing in away:GetChildren() do
		local from = thing:GetAttribute("From")
		if type(from) == "string" then
			local top, sub = from:match("^([^/]+)/?(.*)$")
			local parent: Instance? = if top == "Structure" then structure else area
			if sub and sub ~= "" and parent then
				parent = parent:FindFirstChild(sub, true)
			end
			if parent then
				thing:SetAttribute("From", nil)
				thing.Parent = parent
				n += 1
			end
		end
	end
	return n
end

--==========================================================================
-- THE SHELL: floors, walls with their doors, ceilings, roofs
--==========================================================================
local DOOR_W, DOOR_H = cfg.Door.Wide, cfg.Door.High
local T = 2 -- how thick a wall is
local EAVE = F + 11.4 -- where the walls of the front range end
local CEIL = F + 11

-- A wall along x (between two z) or along z (between two x), from the ground to `top`, with a hole for every door that is in it.
local function wall(parent: Instance, name: string, along: string, a: number, b: number, c0: number, c1: number, top: number, key: string)
	local mid = (c0 + c1) / 2
	local holes = {}
	for _, d in cfg.Doors do
		local at, across = if along == "x" then d.x else d.z, if along == "x" then d.z else d.x
		if d.along == along and math.abs(across - mid) < 1.2 and at > a and at < b then
			table.insert(holes, at)
		end
	end
	table.sort(holes)
	local color: Color3? = nil -- (one wall, one colour: else the piece over the door is a patch)
	local function run(from: number, to: number, y0: number, y1: number)
		if to - from < 0.05 then
			return
		end
		local p = if along == "x" then box(parent, name, from, to, y0, y1, c0, c1, key, true) else box(parent, name, c0, c1, y0, y1, from, to, key, true)
		color = color or p.Color
		p.Color = color :: Color3
	end
	local from = a
	for _, at in holes do
		run(from, at - DOOR_W / 2, G - 0.4, top)
		run(at - DOOR_W / 2, at + DOOR_W / 2, F + DOOR_H, top)
		from = at + DOOR_W / 2
	end
	run(from, b, G - 0.4, top)
end

-- posts and lintel of a doorway, a hand proud of the wall on both sides
local function doorFrame(parent: Instance, d: any)
	local deep = math.max(d.deep, 1.6) + 0.5
	local g = group(parent, "Frame_" .. d.id)
	for _, s in { -1, 1 } do
		local off = s * (DOOR_W / 2 + 0.2)
		local size = if d.along == "x" then V3(0.8, DOOR_H + 0.3, deep) else V3(deep, DOOR_H + 0.3, 0.8)
		local at = if d.along == "x" then V3(d.x + off, F + DOOR_H / 2 + 0.15, d.z) else V3(d.x, F + DOOR_H / 2 + 0.15, d.z + off)
		part(g, "Jamb", size, CFrame.new(at), "oak")
	end
	-- (its under side a hair lower than the wall's over the hole: two faces in one plane flicker)
	local size = if d.along == "x" then V3(DOOR_W + 2.4, 1.025, deep + 0.1) else V3(deep + 0.1, 1.025, DOOR_W + 2.4)
	part(g, "Lintel", size, CFrame.new(d.x, F + DOOR_H + 0.4875, d.z), "beam")
end

-- a roof's side from `foot` (the eave) up to `ridge`, along x or z between a and b: one slab, `thick`; its under side is what a room sees
local function slope(parent: Instance, name: string, along: string, a: number, b: number, foot: Vector2, ridge: Vector2, thick: number, key: string): Part
	-- foot and ridge: (across, y)
	local run = ridge - foot
	local mid = (foot + ridge) / 2
	local lift = Vector2.new(-run.Y, run.X).Unit
	if lift.Y < 0 then
		lift = -lift
	end
	local c = mid + lift * thick / 2
	local len = (a + b) / 2
	local at, to
	if along == "x" then
		at, to = V3(len, c.Y, c.X), V3(0, run.Y, run.X)
	else
		at, to = V3(c.X, c.Y, len), V3(run.X, run.Y, 0)
	end
	local up = if along == "x" then V3(0, lift.Y, lift.X) else V3(lift.X, lift.Y, 0)
	return part(parent, name, V3(math.abs(b - a), thick, run.Magnitude), CFrame.lookAt(at, at + to, up), key)
end

-- the three-cornered end of a roof: two wedges back to back, `thick` deep
local function gable(parent: Instance, along: string, across0: number, across1: number, ridge: number, y0: number, y1: number, at: number, thick: number, key: string)
	for _, s in { { across0, ridge }, { across1, ridge } } do
		local wide = math.abs(s[2] - s[1])
		local mid = (s[1] + s[2]) / 2
		-- (a wedge is highest at its back, +Z)
		local pos = if along == "z" then V3(mid, (y0 + y1) / 2, at) else V3(at, (y0 + y1) / 2, mid)
		local toRidge = if along == "z" then V3(s[2] - s[1], 0, 0).Unit else V3(0, 0, s[2] - s[1]).Unit
		wedge(parent, "Gable", V3(thick, y1 - y0, wide), CFrame.lookAt(pos, pos - toRidge), key)
	end
end

local function shell()
	local S = whole(house, "Shell")
	local w, c, m, l, s, d, n = rooms.wash, rooms.corridor, rooms.ward, rooms.linen, rooms.still, rooms.cold, rooms.nook

	-- FLOORS -----------------------------------------------------------------
	local floors = group(S, "Floors")
	local function strips(name: string, along: string, x0: number, x1: number, z0: number, z1: number, count: number, key: string)
		for i = 0, count - 1 do
			local f = nil
			if along == "x" then
				local step = (z1 - z0) / count
				f = box(floors, name, x0, x1, G - 0.5, F, z0 + step * i + 0.03, z0 + step * (i + 1) - 0.03, key, true)
			else
				local step = (x1 - x0) / count
				f = box(floors, name, x0 + step * i + 0.03, x0 + step * (i + 1) - 0.03, G - 0.5, F, z0, z1, key, true)
			end
			f.CastShadow = false
		end
	end
	-- (a floor that goes on through a doorway ends a hair before the wall does: through the slits one would see both ends flicker)
	local N = 0.05
	strips("Flags", "z", w.X0 - 1.6 + N, w.X1, w.Z0, w.Z1 + T - N, 7, "stone")
	strips("Boards", "x", c.X0, c.X1, c.Z0, c.Z1, 6, "planks")
	-- the ward: boards down the middle of each hall, trodden earth under the beds; the ways between the rooms belong to it
	local posts = { -146.5, -132.5, -107.5, -86.5 }
	box(floors, "Earth", m.X0, posts[1], G - 0.5, F, m.Z0, m.Z1, "earth", true)
	strips("Boards", "z", posts[1], posts[2], m.Z0, m.Z1 + T - N, 4, "planks")
	box(floors, "Earth", posts[2], posts[3], G - 0.5, F, m.Z0, m.Z1, "earth", true)
	strips("Boards", "z", posts[3], posts[4], m.Z0, m.Z1, 5, "planks")
	box(floors, "Earth", posts[4], m.X1 + T - N, G - 0.5, F, m.Z0, m.Z1, "earth", true)
	strips("Flags", "x", l.X0, l.X1 + T - N, l.Z0, l.Z1, 7, "stoneDark")
	strips("Flags", "x", s.X0, s.X1 + T - N, s.Z0, s.Z1, 8, "stone")
	strips("Flags", "z", d.X0, d.X1, d.Z0, d.Z1, 8, "stoneDark")
	strips("Boards", "x", n.X0, n.X1, n.Z0 - T + N, n.Z1, 4, "planks")
	-- the sill of the front door, worn hollow by those who were carried in
	box(floors, "Sill", -3.6, 3.6, G - 0.5, F - 0.08, w.Z1 + T, w.Z1 + T + 1.5, "stone", true)

	-- WALLS ------------------------------------------------------------------
	-- (no corner belongs to two walls: where one ends in another it ends at its face, or both show there and flicker)
	local walls = group(S, "Walls")
	local front0, front1 = w.Z1, w.Z1 + T -- z of the front wall
	local back0, back1 = c.Z0 - T, c.Z0 -- z of the wall behind the front range
	wall(walls, "Front", "x", -167, w.X1 + 1.6, front0, front1, EAVE, "plaster")
	wall(walls, "West", "z", w.Z0, w.Z1, w.X0 - 1.6, w.X0, CEIL, "plasterIn")
	wall(walls, "East", "z", back1, front0, w.X1, w.X1 + 1.6, EAVE, "plaster")
	wall(walls, "Back", "x", m.X0 - T, w.X1 + 1.6, back0, back1, EAVE, "plasterIn")
	wall(walls, "South", "x", c.X0 - 1.6, w.X0 - 1.6, c.Z1, c.Z1 + 1.6, CEIL, "plasterIn")
	wall(walls, "End", "z", c.Z0, c.Z1, c.X0 - 1.6, c.X0, CEIL, "planksDark")
	-- the great ward
	wall(walls, "West", "z", m.Z0, m.Z1, m.X0 - T, m.X0, CEIL, "plasterIn")
	wall(walls, "North", "x", m.X0 - T, m.X1, m.Z0 - T, m.Z0, CEIL, "plasterIn")
	wall(walls, "East", "z", m.Z0 - T, m.Z1, m.X1, l.X0, F + 12, "plasterIn")
	-- linen, still
	wall(walls, "North", "x", l.X0, s.X1 + T, l.Z0 - T, l.Z0, F + 12, "plasterIn")
	wall(walls, "Between", "z", l.Z0, l.Z1, l.X1, s.X0, F + 12, "plasterIn")
	wall(walls, "Between", "z", s.Z0, s.Z1, s.X1, d.X0, F + 12, "plasterIn")
	-- the south wall of the yard's corner, with the window the wind will have
	local W = cfg.Window
	local south = box(walls, "South", w.X1 + 1.6, W.x - W.Wide / 2, G - 0.4, EAVE, back0, back1, "plaster", true)
	box(walls, "South", W.x + W.Wide / 2, 160, G - 0.4, EAVE, back0, back1, "plaster", true).Color = south.Color
	box(walls, "South", W.x - W.Wide / 2, W.x + W.Wide / 2, G - 0.4, F + W.Sill, back0, back1, "plaster", true).Color = south.Color
	box(walls, "South", W.x - W.Wide / 2, W.x + W.Wide / 2, F + W.Head, EAVE, back0, back1, "plaster", true).Color = south.Color
	-- the cold room and the nook
	wall(walls, "East", "z", d.Z0, d.Z1, d.X1, d.X1 + T, CEIL, "plasterIn")
	wall(walls, "North", "x", d.X0, n.X0, d.Z0 - T, d.Z0, CEIL, "plasterIn")
	wall(walls, "Corner", "x", d.X1 + T, n.X1 + T, d.Z0, d.Z0 + T, CEIL, "plasterIn")
	wall(walls, "West", "z", n.Z0, d.Z0 - T, n.X0 - T, n.X0, CEIL, "plasterIn")
	wall(walls, "East", "z", n.Z0, d.Z0, n.X1, n.X1 + T, CEIL, "plasterIn")
	-- (the last wall closes the arch of the passage as high as the arch is open)
	wall(walls, "North", "x", n.X0 - 12, n.X1 + 8, n.Z0 - T, n.Z0, F + 25, "plaster")
	-- the wall of boards between the men's side and the women's
	local P = cfg.Partition
	box(walls, "Partition", P.x - 0.3, P.x + 0.3, G, F + P.High, P.Z0, P.Z1, "planksDark", true)

	for _, door in cfg.Doors do
		doorFrame(S, door)
	end

	-- CEILINGS ---------------------------------------------------------------
	local ceil = group(S, "Ceilings")
	local function lid(x0: number, x1: number, z0: number, z1: number, y: number)
		box(ceil, "Ceiling", x0, x1, y, y + 0.6, z0, z1, "planksDark", true)
	end
	lid(w.X0 - 1.6, w.X1 + 1, w.Z0 - 1, w.Z1 + 1, CEIL)
	lid(c.X0 - 1, c.X1, c.Z0 - 1, c.Z1 + 1, CEIL)
	lid(l.X0 - 1, l.X1 + 1, l.Z0 - 1, l.Z1 + 1, F + 12)
	lid(s.X0 - 1, s.X1 + 1, s.Z0 - 1, s.Z1 + 1, F + 12)
	lid(n.X0 - 1, n.X1 + 1, n.Z0 - 1, n.Z1 + 1.6, CEIL)
	for x = w.X0 + 4.4, w.X1 - 2, 8.7 do
		box(ceil, "Beam", x - 0.5, x + 0.5, CEIL - 1, CEIL, w.Z0, w.Z1, "beam")
	end
	for z = l.Z0 + 6, l.Z1 - 2, 10.6 do
		box(ceil, "Beam", l.X0, l.X1, F + 11, F + 12, z - 0.5, z + 0.5, "beam")
		box(ceil, "Beam", s.X0, s.X1, F + 11, F + 12, z - 0.5, z + 0.5, "beam")
	end
	for x = n.X0 + 5, n.X1 - 2, 8 do
		box(ceil, "Beam", x - 0.5, x + 0.5, CEIL - 1, CEIL, n.Z0, n.Z1, "beam")
	end

	-- THE OPEN ROOFS of the ward (two halls side by side, ridges along z) and of the cold room (two naves, ridges along x) -----------
	local roofs = group(S, "Roofs")
	local wallTop, ridgeTop = CEIL - 0.2, F + m.Ridge
	local halves = { { m.X0 - T, P.x, -139.5 }, { P.x, l.X0, -97 } }
	for _, h in halves do
		slope(roofs, "Thatch", "z", m.Z0 - T, m.Z1 + T, Vector2.new(h[1], wallTop), Vector2.new(h[3], ridgeTop), 1.4, "thatchDark")
		slope(roofs, "Thatch", "z", m.Z0 - T, m.Z1 + T, Vector2.new(h[2], wallTop), Vector2.new(h[3], ridgeTop), 1.4, "thatchDark")
		beam(roofs, "Ridge", V3(h[3], ridgeTop - 0.5, m.Z0), V3(h[3], ridgeTop - 0.5, m.Z1), 0.8, 0.9, "beam")
		gable(roofs, "z", h[1], h[2], h[3], CEIL, ridgeTop, m.Z0 - T / 2, T, "plasterIn")
		gable(roofs, "z", h[1], h[2], h[3], CEIL, ridgeTop, m.Z1 + T / 2, T, "plasterIn")
	end
	local naves = { { d.Z1 + T, -156, -133 }, { -156, d.Z0 - T, -179 } }
	for i, h in naves do
		for j, foot in { h[1], h[2] } do
			local first = i == 1 and j == 1 -- (it goes on over the still room: from the yard the two are one long roof)
			local a = if first then 5 else s.X1 + 0.3 -- (behind the still room's wall, not in its face)
			-- a hole where the moon comes in: three biers lie on the way to the far candle, and each is seen
			local hole = nil
			for _, b in cfg.Biers do
				if b.moon and (b.z - foot) * (b.z - h[3]) < 0 then
					hole = b
				end
			end
			local from, to = Vector2.new(foot, wallTop), Vector2.new(h[3], ridgeTop)
			if hole then
				local t = (hole.z - foot) / (h[3] - foot)
				local up = 2.3 / math.abs(h[3] - foot)
				local lo, hi = from:Lerp(to, math.max(t - up, 0.02)), from:Lerp(to, math.min(t + up, 0.98))
				slope(roofs, "Thatch", "x", a, hole.x - 2, from, to, 1.4, "thatchDark")
				slope(roofs, "Thatch", "x", hole.x + 2.2, d.X1 + T, from, to, 1.4, "thatchDark")
				slope(roofs, "Thatch", "x", hole.x - 2, hole.x + 2.2, from, lo, 1.4, "thatchDark")
				slope(roofs, "Thatch", "x", hole.x - 2, hole.x + 2.2, hi, to, 1.4, "thatchDark")
				-- the laths are still across it
				for k = -1, 1 do
					local p = lo:Lerp(hi, 0.5 + k * 0.3)
					box(roofs, "Lath", hole.x - 2.2, hole.x + 2.4, p.Y + 0.1, p.Y + 0.35, p.X - 0.12, p.X + 0.12, "oakPale")
				end
			else
				slope(roofs, "Thatch", "x", a, d.X1 + T, from, to, 1.4, if first then "thatch" else "thatchDark")
			end
		end
		beam(roofs, "Ridge", V3(d.X0, ridgeTop - 0.5, h[3]), V3(d.X1, ridgeTop - 0.5, h[3]), 0.8, 0.9, "beam")
		gable(roofs, "x", h[1], h[2], h[3], CEIL, ridgeTop, s.X1 + T / 2, T, "plasterIn")
		gable(roofs, "x", h[1], h[2], h[3], CEIL, ridgeTop, d.X1 + T / 2, T, "plasterIn")
	end
end

--==========================================================================
-- WHAT IS SEEN FROM THE YARD
--==========================================================================
local function outside()
	local O = whole(house, "Outside")
	local w = rooms.wash
	local face = w.Z1 + T -- the front of the house looks toward +z
	local x0, x1 = -167, w.X1 + 1.6

	-- the frame: black timber on old plaster. Posts to both sides of the door; the bays grow from there
	local frame = group(O, "Frame")
	local z = face + 0.12
	box(frame, "Plate", x0 - 0.12, x1, EAVE - 1.1, EAVE, face - 0.3, face + 0.42, "beam")
	box(frame, "Plinth", x0, -DOOR_W / 2 - 0.6, G - 0.4, G + 1.5, face, face + 0.6, "stone", true)
	box(frame, "Plinth", DOOR_W / 2 + 0.6, x1 + 0.5, G - 0.4, G + 1.5, face, face + 0.6, "stone", true)
	box(frame, "Rail", x0, -DOOR_W / 2 - 0.6, G + 5.7, G + 6.5, face - 0.3, face + 0.34, "beam")
	box(frame, "Rail", DOOR_W / 2 + 0.6, x1, G + 5.7, G + 6.5, face - 0.3, face + 0.34, "beam")
	local bay = 8.7
	local xs = {}
	for k = 0, 18 do
		table.insert(xs, -4.4 - bay * k)
	end
	for k = 0, 3 do
		table.insert(xs, 4.4 + bay * k)
	end
	table.insert(xs, x1 - 0.5)
	table.insert(xs, x0 + 0.42) -- (the corner post at the west end; the rail ends in it)
	for _, x in xs do
		if x > x0 then
			box(frame, "Post", x - 0.48, x + 0.48, G + 1.5, EAVE - 1.1, face - 0.3, face + 0.4, "oak")
		end
	end
	-- braces: two that lean together under the plate, in every other bay
	for k = 0, 17 do
		local a = -4.4 - bay * k
		if k % 3 == 1 then
			beam(frame, "Brace", V3(a - 0.4, EAVE - 5, z), V3(a - 3.6, EAVE - 1.3, z), 0.62, 0.5, "beam", Vector3.zAxis)
			beam(frame, "Brace", V3(a - bay + 0.4, EAVE - 5, z), V3(a - bay + 3.6, EAVE - 1.3, z), 0.62, 0.5, "beam", Vector3.zAxis)
		elseif k % 3 == 2 then
			beam(frame, "Brace", V3(a - 0.4, G + 5.6, z), V3(a - bay + 0.4, G + 1.7, z), 0.62, 0.5, "beam", Vector3.zAxis)
		end
	end
	beam(frame, "Brace", V3(4.8, EAVE - 5, z), V3(8, EAVE - 1.3, z), 0.62, 0.5, "beam", Vector3.zAxis)

	-- the windows: nailed up from outside. (`into` = the one the wind will have: its boards belong to the window, and there is a hole behind)
	local function boarded(x: number, zz: number, y0: number, wide: number, high: number, into: Instance?)
		local g = group(O, "Boarded")
		if not into then
			box(g, "Dark", x - wide / 2, x + wide / 2, y0, y0 + high, zz, zz + 0.06, "dark")
		end
		box(g, "SillBeam", x - wide / 2 - 0.4, x + wide / 2 + 0.4, y0 - 0.5, y0, zz, zz + 0.5, "beam")
		box(g, "Head", x - wide / 2 - 0.4, x + wide / 2 + 0.4, y0 + high, y0 + high + 0.5, zz, zz + 0.5, "beam")
		for s = -1, 1, 2 do
			box(g, "Jamb", x + s * (wide / 2 + 0.17) - 0.18, x + s * (wide / 2 + 0.17) + 0.18, y0, y0 + high, zz, zz + 0.44, "oak")
		end
		for i = 0, 2 do
			local y = y0 + high * (0.2 + 0.3 * i) + rand(-0.12, 0.12)
			part(into or g, "Nailed", V3(wide + rand(0.7, 1.3), rand(0.62, 0.85), 0.2), CFrame.new(x + rand(-0.15, 0.15), y, zz + 0.5 + 0.045 * i) * CFrame.Angles(0, 0, rad(rand(-7, 7))), "planks")
		end
	end
	for _, k in { 0, 3, 6, 9, 12, 15 } do
		boarded(-4.4 - bay * (k + 0.5), face, G + 6.6, 3.6, 3)
	end
	boarded(4.4 + bay * 1.5, face, G + 6.6, 3.6, 3)

	-- the bundle of straw on its pole: so a house with the fever was marked. Nobody had to be able to read
	local mark = group(O, "Bundle")
	pole(mark, "Pole", V3(0, EAVE - 2, face - 0.4), V3(0, EAVE + 0.5, face + 5.2), 0.17, "oakPale")
	pole(mark, "Cord", V3(0, EAVE + 0.4, face + 4.9), V3(0, EAVE - 2, face + 4.9), 0.05, "oakPale")
	local tie = V3(0, EAVE - 2.1, face + 4.9)
	for i = 0, 10 do
		-- stalks bound at the neck: short ears above, long straw below, and wider the farther from the string
		local a, out = rad(360 / 11 * i + rand(-9, 9)), rand(0.75, 1.05)
		local way = V3(math.cos(a), 0, math.sin(a))
		pole(mark, "Straw", tie + way * 0.2 + V3(0, 0.2, 0), tie + way * out * 0.95 - V3(0, rand(2.5, 3), 0), rand(0.24, 0.32), "hay")
		if i % 2 == 0 then
			pole(mark, "Ears", tie + way * 0.2 - V3(0, 0.2, 0), tie + way * out * 0.62 + V3(0, rand(0.9, 1.2), 0), rand(0.2, 0.27), "hay")
		end
	end
	drum(mark, "Tie", tie - V3(0, 0.16, 0), 1.12, 0.32, "leather")

	-- THE ROOF: thatch in three courses, low over the wall like a brow; it has sunk between its timbers
	local roof = group(O, "Roof")
	local ridgeZ, ridgeY = (w.Z1 + rooms.corridor.Z0) / 2, G + 24.4
	local eaveZ, eaveY = face + 2.2, EAVE - 1.5
	local run = V3(0, ridgeY - eaveY, ridgeZ - eaveZ)
	local course = run.Magnitude / 3
	local dir = run.Unit
	local out = V3(0, -dir.Z, dir.Y) -- away from the roof
	local cuts = { x0, -139, -113, -84, -57, -31, -8, 13, x1 + 1.6 }
	for i = 0, 2 do
		for j = 1, #cuts - 1 do
			local a, b = cuts[j], cuts[j + 1]
			local sag = if j % 2 == 0 then -0.55 else 0.05
			local mid = V3((a + b) / 2, eaveY, eaveZ) + dir * (course * (i + 0.5) + 0.4) + out * (0.5 + 0.34 * (2 - i) * 0.4) + V3(0, sag, 0)
			local p = part(roof, "Thatch", V3(b - a + 0.3 + 0.08 * i, 1.7, course + 1.6), CFrame.lookAt(mid, mid + dir, out) * CFrame.Angles(rad(-3.2), 0, rad(rand(-0.5, 0.5))), "thatch")
			p.CastShadow = true
		end
	end
	for j = 1, #cuts - 1 do
		local a, b = cuts[j], cuts[j + 1]
		local sag = if j % 2 == 0 then -0.55 else 0.05
		-- the ridge: a roll of straw, pegged down
		local p = part(roof, "RidgeRoll", V3(b - a + 0.4, 1.5, if j % 2 == 0 then 3.9 else 3.8), CFrame.new((a + b) / 2, ridgeY + 0.85 + sag, ridgeZ) * CFrame.Angles(0, 0, rad(rand(-0.6, 0.6))), "thatchDark")
		p.CastShadow = true
		for k = 1, 2 do
			local x = a + (b - a) * (k - 0.5) / 2
			beam(roof, "Peg", V3(x - 2.4, ridgeY - 0.6 + sag, ridgeZ + 2.5), V3(x + 2.4, ridgeY + 0.4 + sag, ridgeZ + 2.3), 0.22, 0.22, "oakPale")
			beam(roof, "Peg", V3(x + 2.4, ridgeY - 0.6 + sag, ridgeZ + 2.5), V3(x - 2.4, ridgeY + 0.4 + sag, ridgeZ + 2.3), 0.22, 0.22, "oakPale")
		end
	end
	slope(roof, "Thatch", "x", x0, x1 + 1.5, Vector2.new(rooms.corridor.Z0 - 3.4, EAVE - 0.4), Vector2.new(ridgeZ, ridgeY), 1.4, "thatchDark")
	-- its east end, over the corner of the yard
	gable(O, "x", w.Z1 + T, rooms.corridor.Z0 - T, ridgeZ, EAVE - 0.2, ridgeY, w.X1 + 0.8, 1.5, "plaster")
	local ex = x1 + 0.1
	local fr = group(O, "Frame")
	for _, s in { 1, -1 } do
		beam(fr, "Barge", V3(x1 + 1.1, EAVE - 1.4, ridgeZ + s * 13.4), V3(x1 + 1.1, ridgeY + 0.6, ridgeZ), 0.4, 1, "beam", Vector3.xAxis)
	end
	box(fr, "KingPost", ex - 0.3, ex + 0.35, EAVE, ridgeY - 1, ridgeZ - 0.5, ridgeZ + 0.5, "oak")
	-- (tie and rail end inside the wall behind them, or the still room has their ends in its plaster)
	box(fr, "Tie", ex - 0.3, ex + 0.4, EAVE - 1, EAVE, rooms.corridor.Z0 - T + 0.1, face, "beam")
	box(fr, "Collar", ex - 0.26, ex + 0.39, EAVE + 5, EAVE + 5.8, ridgeZ - 5.6, ridgeZ + 5.6, "beam")
	for _, zz in { face - 0.4, ridgeZ + 4, ridgeZ - 4, rooms.corridor.Z0 - T + 0.4 } do
		box(fr, "Post", ex - 0.3, ex + 0.4, G + 1.5, EAVE - 1, zz - 0.46, zz + 0.46, "oak")
	end
	box(fr, "Rail", ex - 0.3, ex + 0.34, G + 5.7, G + 6.5, rooms.corridor.Z0 - T + 0.1, face, "beam")
	box(fr, "Plinth", x1, x1 + 0.6, G - 0.4, G + 1.5, rooms.corridor.Z0, face, "stone", true)

	-- the chimney over the hearth: somebody keeps a fire in there
	local H = cfg.Hearth.At
	local stack = group(O, "Chimney")
	box(stack, "Stack", H.X - 1.4, H.X + 2.6, EAVE, ridgeY + 6.4, H.Z - 2.2, H.Z + 2.2, "stone")
	box(stack, "Cap", H.X - 1.8, H.X + 3, ridgeY + 6.4, ridgeY + 7.1, H.Z - 2.6, H.Z + 2.6, "stoneDark")
	local mouth = unseen(part(stack, "Mouth", V3(1.4, 0.4, 1.4), CFrame.new(H.X + 0.6, ridgeY + 7.4, H.Z), "soot"))
	local e = smoke(mouth, 3, 1.6)
	lod(e, true)

	-- THE LONG HOUSE BEHIND, seen over the corner of the yard: its wall and its frame (the roof is the cold room's own)
	local back = rooms.corridor.Z0
	local fb = group(O, "Frame")
	box(fb, "Plate", x1, 160, EAVE - 1.1, EAVE - 0.1, back - 0.3, back + 0.42, "beam")
	box(fb, "Plinth", x1, 160, G - 0.4, G + 1.5, back, back + 0.55, "stone", true)
	box(fb, "Rail", x1, cfg.Window.x - 3, G + 5.7, G + 6.5, back - 0.3, back + 0.32, "beam")
	box(fb, "Rail", cfg.Window.x + 3, 160, G + 5.7, G + 6.5, back - 0.3, back + 0.32, "beam")
	for k = 0, 13 do
		local x = 42 + 8.7 * k
		if math.abs(x - cfg.Window.x) > 3 then
			box(fb, "Post", x - 0.46, x + 0.46, G + 1.5, EAVE - 1.1, back - 0.3, back + 0.38, "oak")
		end
	end
	boarded(cfg.Window.x, back, F + cfg.Window.Sill, cfg.Window.Wide - 0.3, cfg.Window.Head - cfg.Window.Sill, house.Window)
	for _, x in { 81.2, 107.2, 133.3 } do
		boarded(x, back, G + 6.6, 3.4, 2.8)
	end
	-- its eave
	slope(O, "Eave", "x", x1 + 1.6, 160, Vector2.new(back + 2.4, EAVE - 1.3), Vector2.new(back - 2, EAVE + 0.35), 1.3, "thatch")
end

--==========================================================================
-- THE DOORS
--==========================================================================
-- one leaf of a door: hung at `hinge` (its lower corner), closed it runs `dir` (+1 or -1) along x, its ring on the side of +z; in a wall that
-- runs another way all of it is turned about the hinge by `turn` degrees
local function leaf(parent: Instance, name: string, hinge: Vector3, dir: number, wide: number, high: number, key: string, turn: number?)
	local g = group(parent, name)
	local base = CFrame.new(hinge) * CFrame.Angles(0, rad(turn or 0), 0)
	for i = 0, 2 do
		local b = part(g, "Board", V3(wide / 3 - 0.05, high, 0.34), base * CFrame.new(dir * wide / 3 * (i + 0.5), high / 2, 0), key, true)
		b.CastShadow = true
	end
	for _, y in { 1.2, high - 1.4 } do
		part(g, "Ledge", V3(wide - 0.3, 0.55, 0.22), base * CFrame.new(dir * wide / 2, y, -0.27), "oak")
		part(g, "Strap", V3(wide * 0.8, 0.24, 0.1), base * CFrame.new(dir * wide * 0.42, y, 0.21), "iron")
	end
	local ring = part(g, "Ring", V3(0.14, 0.8, 0.8), base * CFrame.new(dir * (wide - 0.6), 3.7, 0.26) * CFrame.Angles(0, rad(90), 0), "iron")
	ring.Shape = Enum.PartType.Cylinder
	g:SetAttribute("HingeAt", hinge) -- (Trial/PestHouse turns it about here)
	return g
end

local function hangDoors()
	local D = whole(house, "Doors")
	for _, id in { "front", "last" } do
		local d = doors[id]
		local g = group(D, id, "Folder")
		local z = d.z + (if id == "front" then 0.5 else 0)
		leaf(g, "LeafW", V3(d.x - DOOR_W / 2, F + 0.06, z), 1, DOOR_W / 2, DOOR_H - 0.1, "planks")
		leaf(g, "LeafE", V3(d.x + DOOR_W / 2, F + 0.06, z), -1, DOOR_W / 2, DOOR_H - 0.1, "planks")
	end
	-- the one the wind throws open (in a wall along z): its ring on the side they come from, it flies away from them
	do
		local d = doors[cfg.Gust.Door]
		local g = group(D, d.id, "Folder")
		leaf(g, "LeafW", V3(d.x, F + 0.06, d.z - DOOR_W / 2), 1, DOOR_W / 2, DOOR_H - 0.1, "planks", -90)
		leaf(g, "LeafE", V3(d.x, F + 0.06, d.z + DOOR_W / 2), -1, DOOR_W / 2, DOOR_H - 0.1, "planks", -90)
	end
	-- the shut doors on the south side of the corridor: nobody opens them
	local c = rooms.corridor
	for _, x in cfg.Closets do
		local g = group(D, "Closet")
		box(g, "Panel", x - 1.9, x + 1.9, F, F + 7.2, c.Z1 - 0.16, c.Z1, "planksDark") -- (before the boards of the wall)
		for _, s in { -1, 1 } do
			box(g, "Jamb", x + s * 2.15 - 0.3, x + s * 2.15 + 0.3, F, F + 7.4, c.Z1 - 0.34, c.Z1, "oak")
		end
		box(g, "Lintel", x - 2.7, x + 2.7, F + 7.2, F + 7.9, c.Z1 - 0.38, c.Z1, "beam")
		box(g, "Strap", x - 1.8, x + 0.9, F + 1.3, F + 1.5, c.Z1 - 0.2, c.Z1, "iron")
		box(g, "Strap", x - 1.8, x + 0.9, F + 5.5, F + 5.7, c.Z1 - 0.2, c.Z1, "iron")
	end

	-- the window of the still room: boards on the inside of a hole
	local W = cfg.Window
	local g = house.Window
	local inner = W.z - T / 2
	for i = 0, 3 do
		local y = F + W.Sill + (W.Head - W.Sill) * (i + 0.5) / 4
		part(g, "Board", V3(W.Wide + 0.9, (W.Head - W.Sill) / 4 - 0.07, 0.24), CFrame.new(W.x + rand(-0.1, 0.1), y, inner - 0.14) * CFrame.Angles(0, 0, rad(rand(-1.6, 1.6))), "planks")
	end
	box(g, "SillBeam", W.x - W.Wide / 2 - 0.5, W.x + W.Wide / 2 + 0.5, F + W.Sill - 0.5, F + W.Sill, inner - 0.35, inner, "beam")
	box(g, "Head", W.x - W.Wide / 2 - 0.5, W.x + W.Wide / 2 + 0.5, F + W.Head, F + W.Head + 0.5, inner - 0.35, inner, "beam")
	-- the night behind them: seen when they are gone
	local pane = box(g, "Night", W.x - W.Wide / 2, W.x + W.Wide / 2, F + W.Sill, F + W.Head, W.z + 0.3, W.z + 0.36, "night")
	pane.Transparency = 1
	pane.CastShadow = false
end

--==========================================================================
-- THE FLAMES: candles, fever fires, hearth, the torch by the door
--==========================================================================
local function flames()
	local C = whole(house, "Candles")
	for _, c in cfg.Candles do
		local g = group(C, c.id)
		g:SetAttribute("Lit", true)
		local high = if c.on == "corridor" or c.id == "star" then 0.95 else 0.7
		local wax = piece(g, "TombKit/Candle/Candle_2_Wax", CFrame.new(), nil, "Wax")
		if not wax then
			wax = drum(g, "Wax", c.at, 0.6, high, "linen") :: any
		else
			wax.Size = V3(0.62, high, 0.56)
			wax.CFrame = CFrame.new(c.at + V3(0, high / 2, 0)) * CFrame.Angles(0, rand(0, 6), 0)
			wax.CastShadow = false
		end
		local flame = tongue(g, "Flame", c.at + V3(0, high - 0.02, 0), 0.74, 0.26, "candle", true)
		flame:SetAttribute("Glint", "candle")
		flame:SetAttribute("GlintFar", cfg.Candle.Glint)
		CollectionService:AddTag(flame, "TLK_Glint")
		if c.n then
			-- an iron arm out of the wall, and the dish on it
			drum(g, "Dish", c.at - V3(0, 0.12, 0), 0.95, 0.14, "iron")
			beam(g, "Arm", c.at - V3(0, 0.16, 0), c.at - c.n * 1 - V3(0, 0.62, 0), 0.16, 0.2, "iron")
		end
	end

	-- THE FEVER FIRES: the castle's own iron baskets, cold, with wood laid ready in them
	local B = whole(house, "Fires")
	for _, f in cfg.Fires do
		local g = group(B, f.id)
		g:SetAttribute("Lit", false)
		local k = cfg.Fire.Body[1] / 2.91 -- (as wide as the plan says)
		local iron = piece(g, "PropsRaw/castle_props_v1/Brazier_Iron_Node/Brazier_Iron", CFrame.new(f.at), V3(k, 4.5 / 3.75, k), "Basket")
		if iron then
			dress(iron, "iron")
			local coal = piece(g, "PropsRaw/castle_props_v1/Brazier_Coal_Node/Brazier_Coal", CFrame.new(f.at), V3(k, 4.5 / 3.75, k), "Coal")
			if coal then
				dress(coal, "soot")
			end
		else
			drum(g, "Basket", f.at + V3(0, 2.6, 0), 3, 1.9, "iron")
			drum(g, "Foot", f.at, 0.6, 2.6, "iron")
		end
		for i = 0, 2 do
			local a = rad(60 * i + 14)
			local out = V3(math.cos(a), 0, math.sin(a)) * 1.25
			pole(g, "Wood", f.at + V3(0, 4.25, 0) - out, f.at + V3(0, 4.6 + 0.16 * i, 0) + out, 0.19, "oakPale")
		end
		-- a stone under it, so that nobody burns the house down
		local slab = part(g, "Stone", V3(5.2, 0.14, 5.2), CFrame.new(f.at + V3(0, 0.07, 0)) * CFrame.Angles(0, rad(rand(-6, 6)), 0), "stoneDark")
		slab.CastShadow = false
		local core = unseen(part(g, "Core", V3(0.5, 0.5, 0.5), CFrame.new(f.at + V3(0, cfg.Fire.High + 1.2, 0)), "ember"))
		light(core, cfg.Fire.Range, cfg.Fire.Brightness, cfg.Fire.Color, true, false)
		sparks(core, 1.5, false)
		for i = 0, 4 do
			local a = rad(72 * i)
			local out = if i == 0 then Vector3.zero else V3(math.cos(a), 0, math.sin(a)) * 0.72
			tongue(g, "Flame", f.at + V3(0, cfg.Fire.High - 0.2, 0) + out, if i == 0 then 3.1 else 2 + 0.24 * (i % 3), if i == 0 then 1.35 else 0.95, "fire", false)
		end
	end

	-- THE HEARTH of the washing room -----------------------------------------
	local H = cfg.Hearth.At
	local h = group(house, "Hearth")
	local wx = rooms.wash.X1
	for _, s in { -1, 1 } do
		box(h, "Cheek", wx - 5, wx, F, F + 6.2, H.Z + s * 4.6 - 0.9, H.Z + s * 4.6 + 0.9, "stone")
	end
	box(h, "Mantel", wx - 5.4, wx, F + 6.1, F + 7.2, H.Z - 5.8, H.Z + 5.8, "oak")
	-- the hood goes back to the wall as it goes up
	local hood = wedge(h, "Hood", V3(10.6, 3.9, 4.6), CFrame.lookAt(V3(wx - 2.3, F + 9.1, H.Z), V3(wx - 6, F + 9.1, H.Z)), "stone")
	hood.CastShadow = true
	box(h, "Back", wx - 0.3, wx, F, F + 6.2, H.Z - 3.8, H.Z + 3.8, "soot")
	box(h, "Stone", wx - 6.4, wx, F, F + 0.35, H.Z - 5, H.Z + 5, "stoneDark")
	piece(h, "WorksKit/PitLogs_Wood", CFrame.new(H.X, F + 0.4, H.Z) * CFrame.Angles(0, rad(90), 0), V3(1.2, 1, 0.9), "Logs")
	egg(h, "Embers", V3(2.6, 0.7, 4), CFrame.new(H.X, F + 0.62, H.Z), "ember")
	local core = unseen(part(h, "Core", V3(0.5, 0.5, 0.5), CFrame.new(H + V3(0, 0.6, 0)), "ember"))
	light(core, cfg.Hearth.Range, cfg.Hearth.Brightness, cfg.Hearth.Color, true, true)
	sparks(core, 1.6, true)
	for i = -1, 1 do
		tongue(h, "Flame", H + V3(0, -0.5, i * 0.95), if i == 0 then 2.5 else 1.8, if i == 0 then 1.2 else 0.9, "hearth", true)
	end
	-- a kettle on its crane
	beam(h, "Crane", V3(wx - 0.4, F + 5.4, H.Z + 3.2), V3(wx - 3.7, F + 5.4, H.Z), 0.22, 0.26, "iron")
	pole(h, "Chain", V3(H.X, F + 5.4, H.Z), V3(H.X, F + 5.12, H.Z), 0.07, "iron")
	for _, s in { -1, 1 } do
		pole(h, "Bail", V3(H.X, F + 5.16, H.Z), V3(H.X + s * 1.17, F + 4.6, H.Z), 0.05, "iron") -- (from the hook to the kettle's ears)
	end
	piece(h, "WorksKit/Cauldron_Iron", CFrame.new(H.X, F + 4.6, H.Z), 0.55, "Kettle")

	-- THE TORCH IN ITS RING, by the front door ---------------------------------
	local t = group(house, "Torch")
	local at = cfg.Torch.Wall.At
	local face = rooms.wash.Z1 + T
	box(t, "Plate", at.X - 0.34, at.X + 0.34, at.Y - 1.9, at.Y - 0.3, face, face + 0.44, "iron")
	beam(t, "Arm", V3(at.X, at.Y - 1.2, face + 0.2), V3(at.X, at.Y - 1.2, at.Z + 0.1), 0.2, 0.24, "iron")
	drum(t, "Ring", V3(at.X, at.Y - 1.34, at.Z), 0.72, 0.26, "iron")
	pole(t, "Stick", V3(at.X, at.Y - 2.5, at.Z + 0.08), V3(at.X, at.Y - 0.55, at.Z), 0.17, "oakPale")
	piece(t, "TombKit/Torch/Torch_Brand", CFrame.new(), nil, "Brand")
	local brand = t:FindFirstChild("Brand")
	if brand and brand:IsA("BasePart") then
		brand.Size = V3(0.62, 1.1, 0.7)
		brand.CFrame = CFrame.new(at - V3(0, 0.4, 0))
	end
	local tc = unseen(part(t, "Core", V3(0.4, 0.4, 0.4), CFrame.new(at + V3(0, 0.5, 0)), "ember"))
	light(tc, cfg.Torch.Wall.Range, cfg.Torch.Wall.Brightness, cfg.Torch.Color, true, true)
	sparks(tc, 0.7, true)
	tongue(t, "Flame", at, 1.5, 0.62, "torch", true)

	-- THE FIVE SOFT LIGHTS OF THE CORRIDOR: each for three pairs of candles ------
	local L = whole(house, "Shared")
	local per = cfg.Shared.Pairs
	for i = 1, #cfg.Pairs / per do
		local x = cfg.Pairs[per * (i - 1) + 2]
		local p = unseen(part(L, ("Light%d"):format(i), V3(0.4, 0.4, 0.4), CFrame.new(x, cfg.Shared.High, (rooms.corridor.Z0 + rooms.corridor.Z1) / 2), "ember"))
		light(p, cfg.Shared.Range, cfg.Shared.Brightness, cfg.Shared.Color, false, true)
	end
end

--==========================================================================
-- THE ROOMS
--==========================================================================
local function furnish(parent: Instance, what: string, foot: CFrame, w: number, d: number, high: number)
	-- the plain furniture, of boards: a table, a bench, a chest, a cupboard with its doors, a stool
	local g = group(parent, (what:gsub("^%l", string.upper)))
	local function at(x: number, y: number, z: number): CFrame
		return foot * CFrame.new(x, y, z)
	end
	if what == "table" or what == "bench" or what == "stool" then
		local t = if what == "table" then 0.32 else 0.26
		part(g, "Top", V3(w, t, d), at(0, high - t / 2, 0), "oakPale")
		local long = if w > d then w else d
		local legs = if long > 11 then 3 else 2
		for i = 1, legs do
			local off = (i - 0.5) / legs - 0.5
			off = off * (if legs == 2 then 1.6 else 1.3)
			if w > d then
				part(g, "Leg", V3(0.5, high - t, d * 0.8), at(off * w, (high - t) / 2, 0), "oak")
			else
				part(g, "Leg", V3(w * 0.8, high - t, 0.5), at(0, (high - t) / 2, off * d), "oak")
			end
		end
	elseif what == "cupboard" then
		-- its front looks along -Z of `foot`
		part(g, "Case", V3(w, high, d - 0.2), at(0, high / 2, 0.1), "planksDark")
		for _, s in { -1, 1 } do
			part(g, "Door", V3(w / 2 - 0.2, high - 0.9, 0.16), at(s * w / 4, high / 2, -d / 2 + 0.08), "planks")
			part(g, "Pull", V3(0.16, 0.5, 0.16), at(s * 0.45, high * 0.52, -d / 2 - 0.04), "iron")
		end
		part(g, "Top", V3(w + 0.5, 0.3, d + 0.3), at(0, high + 0.1, 0), "beam")
	end
	return g
end

local function solidOf(what: string, x: number, z: number): any
	for _, s in cfg.Solids do
		if s.what == what and math.abs(s.x - x) < 0.05 and math.abs(s.z - z) < 0.05 then
			return s
		end
	end
	return nil
end

-- the frame of a thing of the plan, on the floor
local function frameOf(s: any): CFrame
	return CFrame.new(s.x, F, s.z) * CFrame.Angles(0, rad(s.turn or 0), 0)
end

local function wash(): Instance
	local R = whole(house.Rooms, "wash")
	local r = rooms.wash
	-- posts on the long walls, dark boards as high as a hand
	for x = r.X0 + 4.4, r.X1 - 2, 8.7 do
		for _, z in { r.Z0, r.Z1 } do
			if math.abs(x) > 3.6 or z == r.Z0 then
				local s = if z == r.Z0 then 1 else -1
				box(R, "Post", x - 0.42, x + 0.42, F, CEIL - 1, z, z + s * 0.32, "oak")
			end
		end
	end
	box(R, "Dado", r.X0, r.X1, F, F + 3.2, r.Z0, r.Z0 + 0.14, "planksDark")

	-- the reading stand, straight ahead of whoever comes in
	local st = solidOf("stand", 0, -98.4)
	if st then
		piece(R, "WorksKit/Lectern_Wood", CFrame.new(st.x, F, st.z) * CFrame.Angles(0, math.pi, 0), 0.82, "Stand")
		local page = part(R, "Page", V3(1.3, 0.05, 1.7), CFrame.new(st.x, F + 2.825, st.z + 0.14) * CFrame.Angles(rad(28), 0, 0), "parchment") -- (on the board, which slopes as much)
		page.CastShadow = false
	end

	-- the long table with the basins
	local tb = solidOf("table", 10, -105.9)
	if tb then
		furnish(R, "table", frameOf(tb), tb.w, tb.d, tb.high)
		for i, x in { 4.4, 8.2, 12 } do
			drum(R, "Basin", V3(x, F + tb.high, tb.z + 0.2), 2.3, 0.62, if i == 2 then "copper" else "iron")
			local water = drum(R, "Water", V3(x, F + tb.high + 0.56, tb.z + 0.2), 2, 0.1, "water")
			water.CastShadow = false
		end
		for i = 0, 2 do
			folded(R, V3(2.1 - 0.1 * i, 0.34, 1.6), CFrame.new(15.6, F + tb.high + 0.17 + 0.34 * i, tb.z) * CFrame.Angles(0, rad(rand(-5, 5)), 0), "linen")
		end
	end

	-- the aprons on their pegs, one beside the other; and one peg much too high, with nothing on it
	local z = r.Z0 + 0.3
	box(R, "PegRail", -14.6, 0.2, F + 6.5, F + 6.9, r.Z0, z, "beam")
	for i = 0, 4 do
		local x = -13.6 + 2.9 * i
		cloth(R, "Apron", CFrame.new(x, F + 6.6, z + 0.5), 2, 4.6, 0.8, if i % 2 == 0 then "linen" else "linenGrey")
		box(R, "Peg", x - 0.08, x + 0.08, F + 6.3, F + 6.46, z, z + 0.72, "oakPale")
	end
	box(R, "Peg", 0.9, 1.1, F + 9.6, F + 9.8, r.Z0, z + 0.7, "oakPale")
	box(R, "PegBoard", 0.5, 1.5, F + 9.2, F + 10.2, r.Z0, z - 0.06, "beam")

	-- cupboard, bench, bucket; under the bench the shoes of those who went in
	local cu, be, bu = solidOf("cupboard", -12, -90.2), solidOf("bench", 22, -90.2), solidOf("bucket", -15.4, -96)
	if cu then
		furnish(R, "cupboard", frameOf(cu) * CFrame.Angles(0, 0, 0), cu.w, cu.d, cu.high)
	end
	if be then
		furnish(R, "bench", frameOf(be), be.w, be.d, be.high)
		for i = 0, 5 do
			local x = be.x - 3.2 + 1.25 * i
			for s = -1, 1, 2 do
				part(R, "Shoe", V3(0.34, 0.36, 0.95), CFrame.new(x + s * 0.22, F + 0.18, be.z - 1.5 + rand(-0.12, 0.12)) * CFrame.Angles(0, rad(rand(-9, 9)), 0), "leather")
			end
		end
	end
	if bu then
		local w = piece(R, "PropsRaw/castle_props_v1/Bucket_Wood_Node/Bucket_Wood", CFrame.new(bu.x, F, bu.z), 1.5, "Bucket")
		if w then
			dress(w, "oakPale")
			local i = piece(R, "PropsRaw/castle_props_v1/Bucket_Iron_Node/Bucket_Iron", CFrame.new(bu.x, F, bu.z), 1.5, "BucketIron")
			if i then
				dress(i, "iron")
			end
		end
	end
	stand(R, "Props/Firewood", CFrame.new(26.4, F, -106) * CFrame.Angles(0, rad(90), 0), 0.8, "Firewood")

	-- the tub of torches by the hearth
	local tub = solidOf("bundle", cfg.Hearth.Bundle.X, cfg.Hearth.Bundle.Z)
	if tub then
		local at = V3(tub.x, F, tub.z)
		local w = piece(R, "PropsRaw/castle_props_v1/Bucket_Wood_Node/Bucket_Wood", CFrame.new(at), 1.5, "Tub")
		if w then
			dress(w, "oakPale")
		else
			drum(R, "Tub", at, 1.7, 1.6, "oakPale")
		end
		for i = 0, 4 do
			local a = rad(72 * i + 20)
			local out = V3(math.cos(a), 0, math.sin(a))
			local foot, top = at + out * 0.3 + V3(0, 0.3, 0), at + out * (0.62 + 0.06 * (i % 3)) + V3(0, 2.5 + 0.22 * (i % 3), 0)
			pole(R, "Torch", foot, top, 0.18, "oakPale")
			local brand = piece(R, "TombKit/Torch/Torch_Brand", CFrame.new(), nil, "Brand")
			if brand then
				brand.Size = V3(0.42, 0.74, 0.46)
				brand.CFrame = CFrame.lookAt(top, top + (top - foot)) * CFrame.Angles(rad(-90), 0, 0)
			end
		end
	end
	return R
end

local function corridor(): Instance
	local R = whole(house.Rooms, "corridor")
	local r = rooms.corridor
	-- a frame at every pair of candles: two posts and a beam. They stand closer the farther one looks: that is what makes it long
	local at = { r.X1 - 0.9, r.X0 + 0.8 }
	for i = 1, #cfg.Pairs do
		table.insert(at, cfg.Pairs[i] + 1.4)
	end
	for _, x in at do
		box(R, "Post", x - 0.4, x + 0.4, F, CEIL - 0.9, r.Z1 - 0.36, r.Z1, "oak")
		if x > r.X0 + 9 or x < r.X0 + 2 then -- (there the way into the ward is)
			box(R, "Post", x - 0.4, x + 0.4, F, CEIL - 0.9, r.Z0, r.Z0 + 0.36, "oak")
		end
		box(R, "Beam", x - 0.45, x + 0.45, CEIL - 0.9, CEIL, r.Z0, r.Z1, "beam")
	end
	-- boards to the height of a hip, and a rail
	local dw = doors.ward
	box(R, "Dado", r.X0, r.X1, F, F + 3.1, r.Z1 - 0.12, r.Z1, "planksDark")
	box(R, "Rail", r.X0, r.X1, F + 3.1, F + 3.4, r.Z1 - 0.24, r.Z1, "beam")
	box(R, "Dado", dw.x + DOOR_W / 2 + 0.6, r.X1, F, F + 3.1, r.Z0, r.Z0 + 0.12, "planksDark")
	box(R, "Rail", dw.x + DOOR_W / 2 + 0.6, r.X1, F + 3.1, F + 3.4, r.Z0, r.Z0 + 0.24, "beam")
	return R
end

-- The blanket of a cot is the cot's own cloth, which hangs over its side in folds: in the colour of a blanket. (It was a board of wool once.)
local function blanket(cot: Instance?, key: string): Color3
	local over = cot and cot:FindFirstChild("Sheet_Cloth", true)
	if over and over:IsA("BasePart") then
		dress(over, key)
		return over.Color
	end
	return MAT[key][3]
end

-- what lies under it: knees, hips, shoulders. `at` = the middle of the bed's upper side, -Z = where the head is
local function lump(parent: Instance, at: CFrame, key: string, color: Color3, head: boolean?)
	local function one(size: Vector3, x: number, y: number, z: number)
		egg(parent, "Lump", size, at * CFrame.new(x, y, z), key).Color = color -- (one blanket, one colour)
	end
	-- (first the whole of it, low and wide: the cloth does not begin at the skin)
	one(V3(2.75, 0.8, if head == false then 5.2 else 6), 0, -0.06, if head == false then 0.7 else 0.3)
	one(V3(2.1, 1.5, 3.4), 0, 0.36, -0.75)
	one(V3(1.6, 1.15, 4.6), rand(-0.12, 0.12), 0.27, 1.35)
	if head ~= false then
		one(V3(1.1, 1.05, 1.3), 0, 0.5, -2.45)
	end
end

local function ward(): Instance
	local R = whole(house.Rooms, "ward")
	local r = rooms.ward
	local B = cfg.Bay
	local wallTop, ridge = CEIL, F + r.Ridge
	local P = cfg.Partition

	-- THE FRAMES: each hall has its posts in two rows, a beam from one to the other and rafters up to the ridge
	local frame = group(R, "Frame")
	local halls = { { -146.5, -132.5, -139.5, r.X0, P.x }, { -107.5, -86.5, -97, P.x, r.X1 } }
	local zs = {}
	for k = 0, B.Count do
		table.insert(zs, B.From - B.Long * k)
	end
	table.insert(zs, -206)
	local function roofAt(h: any, x: number): number
		local foot = if x < h[3] then h[4] else h[5]
		return CEIL - 0.2 + (ridge - CEIL + 0.2) * (x - foot) / (h[3] - foot)
	end
	for _, h in halls do
		for i, z in zs do
			for _, x in { h[1], h[2] } do
				box(frame, "Post", x - 0.55, x + 0.55, G, roofAt(h, x) - 0.2, z - 0.55, z + 0.55, "oak", true)
			end
			box(frame, "Tie", h[1], h[2], F + 9.8, F + 10.8, z - 0.45, z + 0.45, "beam")
			if i % 2 == 1 or i == #zs then
				for _, x in { h[4], h[5] } do
					beam(frame, "Rafter", V3(x, CEIL - 0.5, z), V3(h[3], ridge - 0.7, z), 0.7, 0.8, "beam")
				end
			end
		end
		-- the long beams the posts carry
		for _, x in { h[1], h[2] } do
			box(frame, "Plate", x - 0.4, x + 0.4, F + 10.8, F + 11.6, r.Z0, r.Z1, "beam")
		end
	end

	-- THE BEDS
	local beds = group(R, "Beds", "Folder")
	local heads = whole(house, "Hiding")
	local lying = house.Lying
	local top = 1.527 * cfg.Bed[1] / 5.9 -- how high one lies in a cot: its cloth sags between the rails (which are at 1.95)
	local nth = 0
	for _, b in cfg.Beds do
		nth += 1
		local foot = V3(b.x, F, b.z)
		local toHead = V3(b.head, 0, 0)
		local at = CFrame.lookAt(foot, foot + toHead) -- (a cot has its high end at -Z)
		if b.who == "c" then
			local s = solidOf("chest", b.wall - b.head * 1.6, b.z + 1.8)
			if s then
				stand(beds, "TombKit/Chest", CFrame.lookAt(V3(s.x, F, s.z), V3(s.x - b.head, F, s.z)), 1.25, "Chest")
			end
			local c = solidOf("chair", b.wall - b.head * 2, b.z - 2.4)
			if c then
				stand(beds, "TombKit/Chair", CFrame.lookAt(V3(c.x, F, c.z), V3(c.x - b.head, F, c.z)), 0.95, "Chair")
			end
			continue
		end
		local cot = stand(beds, "TombKit/Cot", at, cfg.Bed[1] / 5.9, "Bed")
		local sheet = at * CFrame.new(0, top, 0)
		egg(beds, "Pillow", V3(2, 0.62, 1.15), sheet * CFrame.new(0, 0.2, -2.75), "linen")
		if b.who == "." then
			folded(beds, V3(2.4, 0.46, 1.4), sheet * CFrame.new(0, 0.12, 2.1) * CFrame.Angles(0, rad(rand(-4, 4)), 0), "wool")
		elseif b.who == "o" or b.who == "x" then
			local key = if nth % 3 == 0 then "linenGrey" else "wool"
			lump(beds, sheet, key, blanket(cot, key))
		elseif b.who == "h" then
			-- he lies with his head out, and looks at the ceiling
			local g = group(heads, ("Head%d"):format(#heads:GetChildren() + 1))
			local color = blanket(cot, "wool")
			lump(g, sheet, "wool", color, false)
			local face = shelf("Undead/dead_starved/Head")
			if face and face:IsA("BasePart") then
				local head = face:Clone()
				for _, d in head:GetDescendants() do
					if d:IsA("JointInstance") or d:IsA("Attachment") or d:IsA("WeldConstraint") or d:IsA("Motor6D") then
						d:Destroy()
					end
				end
				head.Name = "Head"
				touch(head, false)
				head.CFrame = sheet * CFrame.new(0, 0.66, -2.7) * CFrame.Angles(rad(74), 0, 0)
				head.Parent = g
				made += 1
			end
			-- (large enough that nothing of the head looks out of it, however it breathes)
			local over = egg(g, "Over", V3(2.1, 1.34, 2.2), sheet * CFrame.new(0, 0.44, -0.9), "wool")
			over.Color = color
			over:SetAttribute("To", sheet * CFrame.new(0, 0.74, -2.65))
		else
			-- a sleeper: he is in it, and later he is not
			local g = group(lying, "ward" .. b.who)
			lump(g, sheet, "wool", blanket(cot, "wool"))
		end
	end

	-- THE CURTAINS: rods from post to post, cloth on them. Drawn right across where the plan says so, and else pushed to one side
	local cur = group(R, "Curtains", "Folder")
	local line = { [-1] = { [-154.1] = -146.5, [-115.9] = -107.5 }, [1] = { [-124.1] = -132.5, [-78.9] = -86.5 } }
	for _, x in { -146.5, -132.5, -107.5, -86.5 } do
		pole(cur, "Rod", V3(x, F + 7.7, B.From), V3(x, F + 7.7, B.From - B.Long * B.Count), 0.09, "iron")
	end
	for i, b in cfg.Beds do
		local x = line[b.head][b.x]
		if not x then
			continue
		end
		local face = CFrame.Angles(0, rad(90), 0)
		if b.who == "x" then
			for s = -1, 1, 2 do
				cloth(cur, "Curtain", CFrame.new(x, F + 7.75, b.z + s * 2.15) * face, 4.5, 6.9, 0.8, if i % 2 == 0 then "linen" else "linenGrey", s > 0)
			end
		elseif b.who ~= "c" and i % 2 == 1 then
			local s = if i % 4 == 1 then 1 else -1
			cloth(cur, "Curtain", CFrame.new(x, F + 7.75, b.z + s * 3.3) * face, 1.9, 6.9, 0.9, "linenGrey", s > 0)
		end
	end

	-- THE MIDDLE OF THE HALLS
	local th = solidOf("table", -97, -158)
	if th then
		furnish(R, "table", frameOf(th), th.w, th.d, th.high)
		for i, z in { -153, -156.4, -161.6 } do
			drum(R, "Bowl", V3(-97 + (if i == 2 then 0.8 else -0.6), F + th.high, z), 0.95, 0.4, "oakPale")
		end
		stand(R, "TombKit/Book", CFrame.new(-97.4, F + th.high, -150.8) * CFrame.Angles(0, rad(-12), 0), 1.2, "Book")
		for _, s in cfg.Solids do
			if s.what == "bench" and s.z == th.z then
				furnish(R, "bench", frameOf(s), s.w, s.d, s.high)
			end
		end
	end
	local ba = solidOf("barrow", -139.5, -152)
	if ba then
		stand(R, "Props/Wheelbarrow", frameOf(ba), 1.25, "Wheelbarrow")
	end
	for _, s in cfg.Solids do
		if s.z < -203 and s.x < -75 then
			if s.what == "cupboard" then
				furnish(R, "cupboard", frameOf(s) * CFrame.Angles(0, math.pi, 0), s.w, s.d, s.high)
			elseif s.what == "bench" then
				furnish(R, "bench", frameOf(s), s.w, s.d, s.high)
			elseif s.what == "chest" then
				stand(R, "TombKit/Chest", frameOf(s) * CFrame.Angles(0, math.pi, 0), 1.6, "Chest")
			end
		end
	end
	return R
end

local function linen(): Instance
	local R = whole(house.Rooms, "linen")
	local K = cfg.Rack
	local n = 0
	for _, k in cfg.Racks do
		local a, b = V3(k[1], F, k[2]), V3(k[3], F, k[4])
		local long = (b - a).Magnitude
		local dir = (b - a).Unit
		local side = V3(-dir.Z, 0, dir.X)
		local bays = math.max(1, math.floor(long / K.Bay + 0.5))
		local g = group(R, "Rack")
		beam(g, "Rail", a + V3(0, K.High - 0.4, 0), b + V3(0, K.High - 0.4, 0), 0.26, 0.34, "oakPale")
		beam(g, "Rail", a + V3(0, 0.9, 0), b + V3(0, 0.9, 0), 0.24, 0.3, "oakPale")
		for i = 0, bays do
			local p = a + dir * math.clamp(long * i / bays, 0.3, long - 0.3)
			beam(g, "Post", p, p + V3(0, K.High, 0), 0.42, 0.42, "oak", side)
			-- (where two racks meet in a corner their feet cross: one kind is a finger higher)
			local thick = if math.abs(dir.X) > 0.5 then 0.32 else 0.37
			beam(g, "Foot", p - side * 1.15 + V3(0, thick / 2, 0), p + side * 1.15 + V3(0, thick / 2, 0), 0.52, thick, "oak")
		end
		for i = 1, bays do
			n += 1
			local wide = long / bays - 0.35
			local mid = a + dir * (long * (i - 0.5) / bays) + V3(0, K.High - 0.2, 0)
			-- a finger off the line, each a little turned: washing, not a wall
			local at = CFrame.lookAt(mid, mid + side) * CFrame.new(0, 0, rand(-0.12, 0.12)) * CFrame.Angles(0, rad(rand(-2.2, 2.2)), 0)
			cloth(g, "Sheet", at, wide, 6.3 + rand(-0.45, 0.35), rand(0.7, 1.1), if n % 4 == 0 then "linenGrey" else "linen", n % 2 == 0)
		end
	end
	for _, s in cfg.Solids do
		if s.x > -73 and s.x < 2 and s.z < -110 then
			if s.what == "tub" then
				drum(R, "Tub", V3(s.x, F, s.z), s.w, s.high, "oakPale")
				drum(R, "Hoop", V3(s.x, F + 0.6, s.z), s.w + 0.16, 0.26, "iron")
				drum(R, "Hoop", V3(s.x, F + s.high - 0.7, s.z), s.w + 0.16, 0.26, "iron")
				local water = drum(R, "Water", V3(s.x, F + s.high - 0.02, s.z), s.w - 0.6, 0.06, "water")
				water.CastShadow = false
			elseif s.what == "basket" then
				drum(R, "Basket", V3(s.x, F, s.z), s.w, s.high - 0.5, "hay")
				egg(R, "Wash", V3(s.w - 0.3, 1.5, s.w - 0.4), CFrame.new(s.x, F + s.high - 0.55, s.z), "linen")
			elseif s.what == "table" then
				furnish(R, "table", frameOf(s), s.w, s.d, s.high)
				for i = 0, 3 do
					folded(R, V3(2, 0.36 + 0.3 * (i % 2), 1.7), CFrame.new(s.x - 4 + 2.4 * i, F + s.high + 0.18 + 0.15 * (i % 2), s.z) * CFrame.Angles(0, rad(rand(-6, 6)), 0), "linen")
				end
			end
		end
	end
	-- the one who lies on the floor behind the second row
	return R
end

local function still(): Instance
	local R = whole(house.Rooms, "still")
	local H = cfg.Shelf
	for _, s in cfg.Shelves do
		local g = group(R, "Shelf")
		local long = s.X1 - s.X0
		local bays = math.floor(long / 7.1 + 0.5)
		for i = 0, bays do
			local x = math.clamp(s.X0 + long * i / bays, s.X0 + 0.2, s.X1 - 0.2)
			box(g, "Upright", x - 0.2, x + 0.2, F, F + H.High, s.z - H.Deep / 2, s.z + H.Deep / 2, "oak")
		end
		for i = 0, 4 do
			local y = F + 0.4 + (H.High - 0.7) * i / 4
			box(g, "Board", s.X0 + 0.1, s.X1 - 0.1, y - 0.12, y + 0.12, s.z - H.Deep / 2 + 0.1, s.z + H.Deep / 2 - 0.1, "oakPale")
		end
		-- behind the jars, boards: one sees through nowhere but at the ends
		box(g, "Back", s.X0 + 0.1, s.X1 - 0.1, F, F + H.High - 0.2, s.z - 0.07, s.z + 0.07, "planksDark")
		-- the jars, in clumps, with gaps where one was taken
		for i = 1, bays do
			for side = -1, 1, 2 do
				for shelfNo = 1, 3 do
					if rng:NextNumber() < 0.42 then
						local x = s.X0 + long * (i - 0.5) / bays + rand(-2, 2)
						local y = F + 0.52 + (H.High - 0.7) * shelfNo / 4
						local which = if (i + shelfNo) % 2 == 0 then "TombKit/Jar2" else "TombKit/Jar1"
						stand(g, which, CFrame.new(x, y, s.z + side * 0.72) * CFrame.Angles(0, rand(0, 6), 0), if which == "TombKit/Jar2" then 1.75 else 2.1, "Jar")
					end
				end
			end
		end
	end
	for _, s in cfg.Solids do
		if s.x > 4 and s.x < 62 and s.z < -110 then
			if s.what == "table" then
				furnish(R, "table", frameOf(s), s.w, s.d, s.high)
			elseif s.what == "barrel" then
				stand(R, "Props/Barrel", frameOf(s), 1, "Barrel")
			elseif s.what == "crate" then
				stand(R, "Props/Crate", frameOf(s), s.w / 4.4, "Crate")
			elseif s.what == "sacks" then
				stand(R, "Props/Sacks", frameOf(s), 1.05, "Sacks")
			elseif s.what == "still" then
				-- a copper still: the pot on its little oven, the hat, the long beak, the glass it drips into
				local at = V3(s.x, F, s.z)
				drum(R, "Oven", at, 4.6, 2.2, "stone")
				egg(R, "Pot", V3(4, 3, 4), CFrame.new(at + V3(0, 3.5, 0)), "copper")
				drum(R, "Neck", at + V3(0, 4.7, 0), 1.1, 1.3, "copper")
				egg(R, "Hat", V3(2.3, 1.7, 2.3), CFrame.new(at + V3(0, 6.5, 0)), "copper")
				pole(R, "Beak", at + V3(-0.6, 6.7, 0), at + V3(-3, 3.2, 1.2), 0.2, "copper")
				drum(R, "Flask", at + V3(-3, 1.9, 1.2), 1, 1.2, "iron")
			end
		end
	end
	-- on the long table: copper, a jug, a scale of jars
	for i, x in { 25.4, 28.6, 33.8, 36.9 } do
		if i % 2 == 1 then
			egg(R, "Copper", V3(1.5, 1.3, 1.5), CFrame.new(x, F + 3.7, -179.3), "copper")
			drum(R, "Lip", V3(x, F + 4.2, -179.3), 0.8, 0.42, "copper")
		else
			stand(R, "TombKit/Jar1", CFrame.new(x, F + 3.2, -178.6), 2, "Jar")
		end
	end
	stand(R, "TombKit/Book", CFrame.new(29.8, F + 3.2, -179) * CFrame.Angles(0, rad(14), 0), 1.2, "Book")
	return R
end

local function cold(): Instance
	local R = whole(house.Rooms, "cold")
	local r = rooms.cold
	local ridge = F + r.Ridge
	local frame = group(R, "Frame")
	local rows = { [-133] = 1, [-156] = 0, [-179] = 1 }
	for _, p in cfg.ColdPosts do
		box(frame, "Post", p.X - 0.55, p.X + 0.55, G, (if rows[p.Z] == 1 then ridge - 1 else CEIL - 0.2), p.Z - 0.55, p.Z + 0.55, "oak", true)
	end
	-- under the valley a long beam, and a tie across each nave at every post
	box(frame, "Plate", r.X0, r.X1, CEIL - 0.9, CEIL - 0.1, -156.45, -155.55, "beam")
	local xs = {}
	for _, p in cfg.ColdPosts do
		if p.Z == -156 then
			table.insert(xs, p.X)
		end
	end
	for i, x in xs do
		box(frame, "Tie", x - 0.42, x + 0.42, F + 9.4, F + 10.3, r.Z0, r.Z1, "beam")
		if i % 2 == 0 then
			for _, h in { { r.Z1, -133 }, { -156, -133 }, { -156, -179 }, { r.Z0, -179 } } do
				beam(frame, "Rafter", V3(x, CEIL - 0.5, h[1]), V3(x, ridge - 0.7, h[2]), 0.7, 0.8, "beam")
			end
		end
	end

	-- THE BIERS, each with one who is covered
	local biers = group(R, "Biers", "Folder")
	local lying = house.Lying
	local sleeping = 0
	local k = cfg.Bier[2] / 7.2
	for i, b in cfg.Biers do
		local at = CFrame.new(b.x, F, b.z)
		piece(biers, "TombKit/Bier_Wood", at, k, "Bier")
		local holds: Instance = biers
		if b.who == "sleeper" then
			sleeping += 1
			holds = group(lying, ("cold%d"):format(sleeping))
		end
		-- (the covered one lies along his own X, his head at -X; the head of the bier is where the wall is)
		local up = 1.57 * k + 0.02
		local turn = if b.z > -156 then 90 else -90
		piece(holds, "TombKit/Shroud_Linen", at * CFrame.new(0, up, 0) * CFrame.Angles(0, rad(turn + (if i % 3 == 0 then 2 else -1)), 0), V3(1.16, 1.15, 1.25), "Covered")
	end

	-- THE MOON: three holes in the roof, three patches. Light that is only painted: a shaft and what it lies on
	local moon = group(R, "Moon", "Folder")
	for _, b in cfg.Biers do
		if b.moon then
			local foot = V3(b.x + 0.4, F, b.z)
			local over = V3(b.x + 0.1, F + 17, b.z)
			local shaft = beam(moon, "Shaft", foot, over, 4.2, 4.6, "moon", Vector3.xAxis)
			shaft.Transparency = 0.955
			shaft.CastShadow = false
			local patch = box(moon, "Patch", foot.X - 2.6, foot.X + 2.6, F + 0.02, F + 0.05, foot.Z - 4.7, foot.Z + 4.7, "moon")
			patch.Transparency = 0.86
			patch.CastShadow = false
			-- and the cloth itself is pale
			for _, d in biers:GetChildren() do
				if d.Name == "Covered" and (d :: any).Position and ((d :: any).Position - V3(b.x, (d :: any).Position.Y, b.z)).Magnitude < 1.4 then
					(d :: any).Color = RGB(172, 180, 196)
				end
			end
		end
	end

	-- the stand of the one candle that goes on burning
	local st = solidOf("candlestand", 145.5, -199.5)
	if st then
		local at = V3(st.x, F, st.z)
		drum(R, "Foot", at, 1.3, 0.24, "iron")
		drum(R, "Stem", at, 0.24, st.high - 0.1, "iron")
		drum(R, "Dish", at + V3(0, st.high - 0.14, 0), 1.05, 0.14, "iron")
	end
	return R
end

local function nook(): Instance
	local R = whole(house.Rooms, "nook")
	-- a child's cot, small, among all the large ones; a lamb of rag in it, the picture beside it
	local s = solidOf("cot", 142.4, -212.6)
	local blanket: MeshPart? = nil
	if s then
		local at = CFrame.new(s.x, F, s.z)
		piece(R, "WorksKit/ChildBed_Wood", at, 1, "ChildBed")
		blanket = piece(R, "WorksKit/ChildBed_Linen", at, 1, "ChildBedLinen")
		-- HER NAME, in chalk, on the outside of the bed board, where one comes past
		local name = ChalkHand.write(cfg.Name.Text, cfg.Name.High, Random.new(cfg.Name.Seed))
		chalk(group(R, "NameOnBoard"), CFrame.new(s.x - name.wide / 2, F + 1.98, s.z + 2.98), name.lines, cfg.Name.Wide)
	end
	local st = solidOf("stool", 142.2, -207)
	if st then
		furnish(R, "stool", frameOf(st), st.w, st.d, st.high)
		local pic = stand(R, "AlbumKit/Picture", CFrame.new(cfg.Picture.at) * CFrame.Angles(0, rad(-90), 0), 1.25, "Picture")
		if pic then
			-- (its candle stays on the shelf: every flame of this house is counted)
			local candle = pic:FindFirstChild("Candle")
			if candle then
				candle:Destroy()
				made -= 4
			end
			local print_ = pic:FindFirstChild("Print", true)
			if print_ and print_:IsA("Decal") then
				print_.Texture = album.Pictures[cfg.Picture.id].image
			end
		end
	end
	local be = solidOf("bench", 163.6, -211)
	if be then
		furnish(R, "bench", frameOf(be), be.w, be.d, be.high)
	end
	--[[
		THE LAMB: rags tied with thread, two buttons, and it has been held a great deal; one ear is singed (it lay too near a fever fire).
		Somebody has put it to bed: its head on the pillow, its face to the room, the blanket up to its chest and two feet over the edge.
		(All of it hangs on where its head lies, `cfg.Lamb.At`.)
	]]
	local lamb = group(house, "Lamb")
	local lies = cfg.Lamb.At
	local head = CFrame.lookAt(lies, lies + V3(0.62, 0.34, -0.7), V3(0, 1, 0.3))
	egg(lamb, "Head", V3(0.46, 0.46, 0.5), head, "linen")
	egg(lamb, "Muzzle", V3(0.26, 0.24, 0.26), head * CFrame.new(0, -0.06, -0.23), "linenGrey")
	for _, x in { -1, 1 } do
		local ear = head * CFrame.new(x * 0.26, 0, 0.04) * CFrame.Angles(0, 0, rad(x * 28))
		egg(lamb, "Eye", V3(0.07, 0.07, 0.05), head * CFrame.new(x * 0.12, 0.08, -0.21), "leather")
		if x < 0 then
			egg(lamb, "Ear", V3(0.12, 0.3, 0.2), ear, "linenGrey")
		else
			egg(lamb, "Ear", V3(0.12, 0.2, 0.2), ear * CFrame.new(0, 0.05, 0), "linenGrey")
			egg(lamb, "EarSinged", V3(0.11, 0.17, 0.17), ear * CFrame.new(0, -0.06, 0), "soot")
		end
		local a, b = lies + V3(x * 0.2 - 0.04, -0.27, -0.42), lies + V3(x * 0.25 - 0.04, -0.17, -0.86)
		egg(lamb, "Foot", V3(0.19, 0.19, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), "linenGrey")
	end
	local nape, breast = lies + V3(0, -0.1, -0.08), lies + V3(-0.04, -0.52, -0.5)
	egg(lamb, "Neck", V3(0.32, 0.32, (breast - nape).Magnitude), CFrame.lookAt((nape + breast) / 2, breast), "linen")
	pole(lamb, "Collar", nape:Lerp(breast, 0.44), nape:Lerp(breast, 0.56), 0.18, "wool")
	egg(lamb, "Body", V3(0.72, 0.62, 1.02), CFrame.new(lies + V3(-0.04, -0.62, -0.8)), "linen")
	-- the blanket over it, of the same cloth as the cot's: a small mound, and round it the cloth it lifts; the sheet turned down over its chest
	for _, m in { { V3(1.02, 0.86, 1.6), V3(-0.04, -0.66, -1.15) }, { V3(2.1, 0.44, 2.3), V3(-0.04, -0.64, -1.25) } } do
		local over = egg(lamb, "TuckedIn", m[1], CFrame.new(lies + m[2]), "linen")
		if blanket then
			over.Material, over.MaterialVariant, over.Color = blanket.Material, blanket.MaterialVariant, blanket.Color
		end
	end
	egg(lamb, "Fold", V3(1.12, 0.27, 0.36), CFrame.new(lies + V3(-0.04, -0.43, -0.54)) * CFrame.Angles(rad(-14), 0, 0), "linen")

	-- the four small lamps over the last door, dark until the fires burn
	local L = whole(house, "Lamps")
	for i, x in cfg.Lamps.X do
		local p = V3(x, cfg.Lamps.Y, cfg.Lamps.Z)
		local g = group(L, ("Lamp%d"):format(i))
		g:SetAttribute("Lit", false)
		box(g, "Hook", x - 0.06, x + 0.06, p.Y + 0.7, p.Y + 0.82, rooms.nook.Z0, p.Z + 0.06, "iron")
		drum(g, "Cap", p + V3(0, 0.42, 0), 0.62, 0.3, "iron")
		drum(g, "Base", p - V3(0, 0.62, 0), 0.62, 0.14, "iron")
		for _, a in { 45, 135, 225, 315 } do
			local o = V3(math.cos(rad(a)), 0, math.sin(rad(a))) * 0.26
			pole(g, "Bar", p + o - V3(0, 0.5, 0), p + o + V3(0, 0.44, 0), 0.035, "iron")
		end
		tongue(g, "Flame", p - V3(0, 0.46, 0), 0.62, 0.3, "lamp", false)
	end

	--[[
		THE WINDOW over the foot of the cot, before the eyes of whoever lies in it. They did not let the boy's father in; so every evening he
		stood outside under it and blew his horn (docs/Story.md §2, and the picture beside the cot). It has been nailed up since, like all the
		others: inside a little of the night comes between the boards, from outside it is black.
	]]
	local W = cfg.SongWindow
	local win = group(R, "SongWindow")
	local x0, x1, y0, y1 = W.x - W.Wide / 2, W.x + W.Wide / 2, F + W.Sill, F + W.Head
	for _, s in { 1, -1 } do
		local face = if s == 1 then rooms.nook.Z0 else rooms.nook.Z0 - T
		local function on(name: string, a0: number, a1: number, b0: number, b1: number, deep: number, key: string): Part
			return box(win, name, a0, a1, b0, b1, face, face + s * deep, key)
		end
		on("Pane", x0, x1, y0, y1, 0.06, if s == 1 then "night" else "dark").CastShadow = false
		on("SillBeam", x0 - 0.45, x1 + 0.45, y0 - 0.42, y0, 0.46, "beam")
		on("Head", x0 - 0.4, x1 + 0.4, y1, y1 + 0.42, 0.42, "beam")
		on("Jamb", x0 - 0.32, x0, y0, y1, 0.38, "oak")
		on("Jamb", x1, x1 + 0.32, y0, y1, 0.38, "oak")
		for i = 0, 1 do
			local mid = V3(W.x + rand(-0.08, 0.08), y0 + (y1 - y0) * (0.27 + 0.45 * i), face + s * 0.49)
			part(win, "Nailed", V3(W.Wide + rand(0.6, 1), rand(0.6, 0.74), 0.16), CFrame.new(mid) * CFrame.Angles(0, 0, rad(rand(-6, 6))), "planks")
		end
	end
	return R
end

--==========================================================================
-- WHAT A BODY MEETS, AND THE DARK
--==========================================================================
-- (these are met as they are seen: walls and posts)
local SEEN = { post = true, partition = true }

local function unseenThings()
	local S = whole(house, "Solid")
	for _, s in cfg.Solids do
		if not SEEN[s.what] then
			local p = part(S, s.what, V3(s.w, s.high, s.d), frameOf(s) * CFrame.new(0, s.high / 2, 0), "dark", true)
			unseen(p)
		end
	end
	local Z = whole(house, "Zones")
	local function zone(name: string, x0: number, x1: number, z0: number, z1: number, high: number, profile: string, priority: number)
		local p = box(Z, name, x0, x1, G - 1, F + high, z0, z1, "dark")
		unseen(p)
		p:SetAttribute("Profile", profile)
		p:SetAttribute("Priority", priority)
		CollectionService:AddTag(p, "TLK_LightZone")
	end
	for id, r in rooms do
		-- a wall's half on each side: from one room into the next there is no gap of moonlight
		local lit = id == "wash" or id == "corridor"
		zone(id, r.X0 - 1, r.X1 + 1, r.Z0 - 1, r.Z1 + 1, (r.Ridge or r.High) + 1, if lit then cfg.CorridorProfile elseif id == "cold" then cfg.MoonProfile else cfg.LightProfile, if lit then 3 else 2)
	end
	-- those who lie on the floor
	for _, s in cfg.Sleepers.List do
		if s.lies == "floor" then
			local g = group(house.Lying, s.id)
			local at = CFrame.new(s.at) * CFrame.Angles(0, rad(rand(-14, 14)), 0)
			piece(g, "TombKit/Shroud_Linen", at, V3(1.02, 1, 1.1), "Covered")
			made += 0
		end
	end
end

-- THE RULE in chalk beside the front door (docs/Story.md §4). By itself, whole, and built last: nothing before it is thrown otherwise for it.
local function rule()
	local C = cfg.Chalk
	local R = whole(house, "Rule")
	local x0, x1, y0, y1 = table.unpack(C.Boards)
	local many = 9
	for i = 1, many do
		-- upright boards between the timbers, every other one a hair prouder: the seams are seen, and the chalk lies on all of them
		local w = (x1 - x0) / many
		local p = box(R, "Board", x0 + w * (i - 1), x0 + w * i, y0, y1, C.At.Z, C.At.Z + 0.12 + 0.014 * (i % 2), "planks")
		dress(p, "planks", rand(0.5, 0.62))
	end
	chalk(R, CFrame.new(C.At + V3(0, 0, 0.127)), ChalkHand.board(C.Rows, C.Toy, C.High, C.Seed).lines, C.Wide)
end

--==========================================================================
local function build(): string
	local area = decorations()
	local gone = moveOut()
	local old = area:FindFirstChild("PestHouse")
	if old then
		old:Destroy() -- (its own: nobody has laid a hand on it that is not in this tool)
	end
	made = 0
	rng = Random.new(SEED) -- (built again, it is the same house)
	house = group(area, "PestHouse", "Folder")
	local counts: { string } = {}
	local before = 0
	local function done(name: string)
		table.insert(counts, ("%s %d"):format(name, made - before))
		before = made
	end
	group(house, "Rooms", "Folder")
	group(house, "Lying", "Folder")
	whole(house, "Window")
	shell()
	done("shell")
	outside()
	done("outside")
	hangDoors()
	done("doors")
	flames()
	done("flames")
	wash()
	done("wash")
	corridor()
	done("corridor")
	ward()
	done("ward")
	linen()
	done("linen")
	still()
	done("still")
	cold()
	done("cold")
	nook()
	done("nook")
	unseenThings()
	done("unseen")
	rule()
	done("rule")
	local drawnIn = neighbours(false)
	local parts, lights = 0, 0
	for _, d in house:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	return ("BuildPestHouse: %d parts, %d lights (%s); %d old things moved to Assets.Retired.Area1; %d lights of the walls round about drawn in"):format(parts, lights, table.concat(counts, ", "), gone, drawnIn)
end

local function undo(): string
	local old = decorations():FindFirstChild("PestHouse")
	if old then
		old:Destroy()
	end
	neighbours(true)
	return ("BuildPestHouse: the house is gone, %d old things stand again"):format(moveBack())
end

return function(what: string?): string
	local ChangeHistoryService = game:GetService("ChangeHistoryService")
	local recording = ChangeHistoryService:TryBeginRecording("BuildPestHouse")
	local ok, said = pcall(if what == "undo" then undo else build)
	if recording then
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if not ok then
		error(said, 0)
	end
	print(said)
	return said
end
