--!strict
--[[
	DressGarth.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressGarth.Source)()      (safe to run again)
	       after BuildWards / BuildChambers / OptimiseCastle, DressWards and ApplyMaterials.

	THE GARDEN, THE BARN FLOOR, THE CHAPEL'S PLAIN THINGS AND THE BLOOMERY, changed for modelled ones
	(tools/blender/make_garth.py, asset garth_v3; the spade is of wards_v2):

	  Bed           flat slabs of earth with cubes on them: dug ridges, five withered plants, bean poles.
	  Scarecrow, Wheelbarrow, Bale (a tied truss of hay), Bellows (ForgeBellows moves: Client FixtureController).
	  Clutter       Straw and Bone, 760 little blocks: loose stalks, a thigh, a rib, a shin.
	  Candle, Stub, Flame    wax that has run, a wick, a flame with a point. Their lights and fires are kept.
	  Chapel        the lectern and its book, the font and its lid.   Catacombs: Bone, Book, Ore.
	  MassGrave     smooth balls of earth: thrown spoil, lime, a spade.
	  Bloomery      three cylinders: a clay furnace with a mouth, embers and slag.   Ore: broken lumps.

	The leaves of the grown trees and the wax of the candles are put right too (see THE TREES and "glow").

	What was there is read first (place, tilt, colour), then deleted, so a second run finds nothing to change but the paint: it
	gives every piece already standing the look written below again. Whatever a player or
	one of the dead could bump into keeps its old simple body, unseen: nobody's way through the areas changes.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")

local GARTH = 103825904926810
local WARDS = 87215916338969

local gameplay = (workspace :: any).Gameplay :: Instance
local decorations = (gameplay :: any).Battleground.Decorations :: Instance

local M = Enum.Material
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local rad = math.rad
type Look = { m: Enum.Material, color: Color3, v: string? }
local EARTH: Look = { m = M.Ground, color = c(84, 64, 48) } -- dug and manured
local SPOIL: Look = { m = M.Ground, color = c(58, 42, 30) } -- from deep down, wet (Ground is a pale picture: a dark colour)
local LEAF: Look = { m = M.Leather, color = c(104, 84, 56) } -- withered
local STRAW: Look = { m = M.SmoothPlastic, color = c(168, 144, 100) } -- Fabric on a stalk this thin breaks into stripes
local OAK: Look = { m = M.Wood, color = c(112, 92, 76), v = "TLK_OakBeam1" }
local GREYWOOD: Look = { m = M.Wood, color = c(124, 108, 94), v = "TLK_OakBeam" }
local IRON: Look = { m = M.Metal, color = c(112, 106, 100), v = "TLK_OldIron" }
local STONE: Look = { m = M.Slate, color = c(118, 114, 106) }
local ROPE: Look = { m = M.Fabric, color = c(118, 98, 72), v = "TLK_Burlap" }
local LEATHER: Look = { m = M.Leather, color = c(84, 58, 42) }
local BONE: Look = { m = M.Plaster, color = c(158, 146, 120) }
local WAX: Look = { m = M.SmoothPlastic, color = c(196, 182, 148) }
local INK: Look = { m = M.SmoothPlastic, color = c(40, 30, 24) }
local PAGE: Look = { m = M.Plaster, color = c(188, 168, 128), v = "TLK_Parchment" }
local EMBER: Look = { m = M.Neon, color = c(226, 78, 22) }
local LOOK: { [string]: Look } = {
	Bed_A = EARTH, Bed_B = EARTH, Spoil_1 = SPOIL, Spoil_2 = SPOIL, Lime = { m = M.Sand, color = c(196, 194, 184) },
	Plant_1 = LEAF, Plant_2 = LEAF, Plant_3 = LEAF, Plant_4 = LEAF, Plant_5 = LEAF,
	Beans_Wood = GREYWOOD, Beans_Vine = LEAF, Beans_Rope = ROPE,
	Scarecrow_Wood = GREYWOOD, Scarecrow_Coat = { m = M.Fabric, color = c(92, 78, 60), v = "TLK_OldWool" },
	Scarecrow_Head = { m = M.Fabric, color = c(146, 130, 102), v = "TLK_Burlap" }, Scarecrow_Thread = INK,
	Scarecrow_Straw = STRAW, Scarecrow_Hat = { m = M.Fabric, color = c(150, 124, 80), v = "TLK_Burlap" }, Scarecrow_Rope = ROPE,
	Straw_1 = STRAW, Straw_2 = STRAW, Straw_3 = STRAW, Bone_1 = BONE, Bone_2 = BONE, Bone_3 = BONE,
	Ore_1 = STONE, Ore_2 = STONE, Ore_3 = STONE,
	Truss_Hay = { m = M.Grass, color = c(205, 196, 176), v = "TLK_Hay" }, Truss_Rope = ROPE,
	Barrow_Wood = OAK, Barrow_Iron = IRON,
	Bellows_Wood = OAK, Bellows_Top = OAK, Bellows_Iron = IRON, Bellows_Tacks = IRON,
	Bellows_Fold_1 = LEATHER, Bellows_Fold_2 = LEATHER, Bellows_Fold_3 = LEATHER, Bellows_Fold_4 = LEATHER,
	Lectern_Wood = OAK, Tome_Pages = PAGE, Tome_Cover = LEATHER, Tome_Ink = INK, Volume_Cover = LEATHER, Volume_Pages = PAGE,
	Font_Stone = STONE, Font_Water = { m = M.SmoothPlastic, color = c(22, 26, 30) }, Lid_Wood = OAK,
	Candle_1_Wax = WAX, Candle_1_Wick = INK, Candle_2_Wax = WAX, Candle_2_Wick = INK, Candle_3_Wax = WAX, Candle_3_Wick = INK,
	Stick_Iron = IRON, Flame = { m = M.Neon, color = c(255, 178, 92) },
	Furnace_Clay = { m = M.Ground, color = c(150, 112, 88) }, Furnace_Stone = STONE, Furnace_Band = ROPE, Furnace_Ember = EMBER,
	Furnace_Slag = { m = M.Slate, color = c(52, 48, 48) },
}

local kit: { [string]: { p: MeshPart, own: CFrame } } = {}
local function load(asset: number, stem: string, names: { [string]: Look })
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(asset)
	end)
	local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(asset)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild(stem .. name, true) :: BasePart).Position
	end
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for name, l in names do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		assert(d, "DressGarth: the asset has no " .. name)
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color = l.m, l.v or "", l.color
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		kit[name] = { p = p, own = frame:ToObjectSpace(d.CFrame) }
	end
	raw:Destroy()
end

-- `at`: the piece's own origin and axes, as it was built; `size`: made this much larger along its own axes
local function put(name: string, at: CFrame, parent: Instance, shadow: boolean, color: Color3?, size: Vector3?): MeshPart
	local k = kit[name]
	local p = k.p:Clone()
	if size then
		-- the mesh's axes may lie across the build's: turn the scale into them (they are square to each other)
		local r = k.own.Rotation
		local s = r:VectorToObjectSpace(size)
		s = Vector3.new(math.abs(s.X), math.abs(s.Y), math.abs(s.Z))
		p.Size *= s
		p.CFrame = at * CFrame.new(k.own.Position * size) * r
	else
		p.CFrame = at * k.own
	end
	p.CastShadow = shadow
	if color then
		p.Color = color
	end
	p.Parent = parent
	return p
end

-- wax lets a little of its flame through: the same piece again, a hair larger, a faint glow over it
local WARM = c(210, 128, 66)
local function glow(wax: BasePart)
	local g = wax:Clone() :: MeshPart
	g:ClearAllChildren()
	g.Name = string.gsub(wax.Name, "_Wax$", "_Glow")
	g.Size = wax.Size * 1.012
	g.Material, g.MaterialVariant, g.Color, g.Transparency = M.Neon, "", WARM, 0.62
	g.CastShadow = false
	g.Parent = wax.Parent
end

-- an old part that stays only as a body to walk against
local function unseen(p: BasePart)
	p.Name = "Body"
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
end

local rng = Random.new(1412)
local function shade(color: Color3, from: number, to: number): Color3
	local k = rng:NextNumber(from, to)
	return Color3.new(math.min(color.R * k, 1), math.min(color.G * k, 1), math.min(color.B * k, 1))
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z).Unit
end
local function turn(): CFrame
	return CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
end
local function even(k: number): Vector3
	return Vector3.new(k, k, k)
end
local function parts(parent: Instance, name: string): { BasePart }
	local l = {}
	for _, p in parent:GetChildren() do
		if p.Name == name and p:IsA("BasePart") then
			table.insert(l, p)
		end
	end
	return l
end

-- what there is to do
local found: { [string]: { Instance } } = {}
for _, name in { "Bed", "Scarecrow", "Wheelbarrow", "Bale", "Bellows", "ForgeBellows", "Straw", "Bone", "Ore", "Candle", "Stub", "Flame", "Lectern", "Font", "MassGrave", "Bloomery", "Book" } do
	found[name] = {}
end
for i, d in gameplay:GetDescendants() do
	if i % 8000 == 0 then
		task.wait()
	end
	local l = found[d.Name]
	if l and (d:IsA("Part") or d:IsA("Model")) then
		table.insert(l, d)
	end
end

if GARTH == 0 then
	error("DressGarth: no asset id")
end
load(GARTH, "Garth", LOOK)
load(WARDS, "Wards", { Spade_Wood = OAK, Spade_Iron = IRON })
local recording = ChangeHistoryService:TryBeginRecording("DressGarth")
local n = { beds = 0, plants = 0, straw = 0, bones = 0, candles = 0, flames = 0, ore = 0, trusses = 0, barrows = 0, bellows = 0, others = 0 }

--==========================================================================
-- the garden
--==========================================================================
-- two or three kinds to a bed, the way it was sown
local SOWN = { { 1, 1, 1, 5 }, { 3, 3, 3, 4 }, { 2, 2, 1, 2 }, { 5, 5, 3, 5 }, { 4, 4, 2, 5 }, { 1, 2, 1, 1 } }
local bedNumber = 0
for _, m in found.Bed do
	local soil = m:FindFirstChild("Soil") :: BasePart?
	if not (m:IsA("Model") and soil and soil:IsA("Part") and soil.Transparency < 1) then
		continue
	end
	bedNumber += 1
	local long = soil.Size.Z > 10
	-- 0.34 up: the furrows' own hollows lie that deep, and the ground (flat, at y 2.00) swallowed them
	local ground = CFrame.new(soil.Position - Vector3.new(0, soil.Size.Y / 2 - 0.34, 0)) * soil.CFrame.Rotation
	m:SetAttribute("Raised", true)
	put(if long then "Bed_B" else "Bed_A", ground, m, true, shade(EARTH.color, 0.92, 1.08), Vector3.new(soil.Size.X / (if long then 7 else 9), 1, soil.Size.Z / (if long then 12 else 8)))
	local row = SOWN[(bedNumber - 1) % #SOWN + 1]
	local beans: Vector3? = nil
	if bedNumber % 3 == 2 then
		local z = if long then rng:NextNumber(-3, 3) else rng:NextNumber(-1.5, 1.5)
		beans = Vector3.new(if long then 0 else 0.7 * (if rng:NextNumber() < 0.5 then -1 else 1), 0.34, z)
		local at = ground * CFrame.new(beans) * turn()
		put("Beans_Wood", at, m, true, shade(GREYWOOD.color, 0.8, 1))
		put("Beans_Vine", at, m, false, shade(LEAF.color, 0.75, 0.95))
		put("Beans_Rope", at, m, false)
	end
	for _, p in parts(m, "Plant") do
		local at = soil.CFrame:PointToObjectSpace(p.Position)
		local x = if long then math.round(at.X / 1.4) * 1.4 else (math.floor(at.X / 1.4) + 0.5) * 1.4
		x += rng:NextNumber(-0.12, 0.12)
		if rng:NextNumber() < 0.9 and not (beans and (Vector3.new(x, 0, at.Z) - Vector3.new(beans.X, 0, beans.Z)).Magnitude < 1.7) then
			local kind = row[rng:NextInteger(1, 4)]
			local k = rng:NextNumber(0.78, 1.18)
			put(("Plant_%d"):format(kind), ground * CFrame.new(x, 0.40, at.Z) * turn(), m, false, shade(LEAF.color, 0.8, 1.12), Vector3.new(k, k * rng:NextNumber(0.85, 1.1), k))
			n.plants += 1
		end
		p:Destroy()
	end
	unseen(soil)
	n.beds += 1
end

for _, m in found.Scarecrow do
	local coat, pole = m:FindFirstChild("Coat") :: BasePart?, m:FindFirstChild("Pole") :: BasePart?
	if coat and pole and coat:IsA("Part") then
		local at = CFrame.new(pole.Position - Vector3.new(0, pole.Size.X / 2, 0)) * coat.CFrame.Rotation * CFrame.Angles(0, 0, rad(-2.5))
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p ~= coat then
				p:Destroy()
			end
		end
		unseen(coat)
		for _, piece in { "Wood", "Coat", "Head", "Thread", "Straw", "Hat", "Rope" } do
			put("Scarecrow_" .. piece, at, m, piece ~= "Thread" and piece ~= "Rope")
		end
		n.others += 1
	end
end

--==========================================================================
-- the barn and the yard
--==========================================================================
for _, p in found.Bale do
	if p:IsA("Part") and p.Transparency < 1 and p.Shape == Enum.PartType.Block then
		local at = p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0) * CFrame.Angles(0, if rng:NextNumber() < 0.5 then math.pi else 0, 0)
		local size = Vector3.new(p.Size.X / 3.6, p.Size.Y / 2.1, p.Size.Z / 2.2)
		put("Truss_Hay", at, p.Parent :: Instance, true, shade(LOOK.Truss_Hay.color, 0.82, 1.08), size)
		put("Truss_Rope", at, p.Parent :: Instance, false, nil, size)
		unseen(p)
		n.trusses += 1
	end
end

for _, m in found.Wheelbarrow do
	local old = m:FindFirstChildWhichIsA("MeshPart", true)
	if old and old.Name ~= "Barrow_Wood" and not m:FindFirstChild("Barrow_Wood") then
		local ground = CFrame.new(old.Position - Vector3.new(0, old.Size.Y / 2, 0)) * CFrame.lookAlong(Vector3.zero, flat(old.CFrame.LookVector)).Rotation
		put("Barrow_Wood", ground, m, true, shade(OAK.color, 0.85, 1.05))
		put("Barrow_Iron", ground, m, true)
		local body = Instance.new("Part")
		body.Anchored = true
		body.Size = Vector3.new(2, 2.2, 3.6)
		body.CFrame = ground * CFrame.new(0, 1.1, 0)
		body.Parent = m
		unseen(body)
		old:Destroy()
		n.barrows += 1
	end
end

for _, name in { "Bellows", "ForgeBellows" } do
	for _, m in found[name] do
		local nozzle, bag = m:FindFirstChild("Nozzle") :: BasePart?, m:FindFirstChild("Bag") :: BasePart?
		if not (m:IsA("Model") and nozzle and bag) then
			continue
		end
		local low = math.huge
		for _, p in parts(m, "Board") do
			low = math.min(low, p.Position.Y)
		end
		local dir = flat(nozzle.Position - bag.Position)
		local at = CFrame.lookAlong(Vector3.new(bag.Position.X, low - 2.15, bag.Position.Z), dir)
		if (m.Parent :: Instance).Name == "Bloomery" then
			at *= CFrame.new(0, 0, 1.5) -- the clay is thicker than the old cylinder was
		end
		local pivot = m:GetPivot()
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p ~= bag then
				p:Destroy()
			end
		end
		bag.Size = Vector3.new(2.2, 3.2, 4.2)
		bag.CFrame = at * CFrame.new(0, 1.8, 0)
		unseen(bag)
		for _, piece in { "Wood", "Top", "Iron", "Tacks", "Fold_1", "Fold_2", "Fold_3", "Fold_4" } do
			put("Bellows_" .. piece, at, m, piece ~= "Tacks")
		end
		m.PrimaryPart = nil
		m.WorldPivot = if name == "ForgeBellows" then pivot else at
		-- where its hinge is, for whoever moves it
		m:SetAttribute("Hinge", at * CFrame.new(0, 2.3, -2))
		if name == "ForgeBellows" then
			-- Trial/Forge says when it is pressed, Client/Controllers/FixtureController moves it
			m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			m:SetAttribute("Fixture", "bellows")
			CollectionService:AddTag(m, "TLK_Fixture")
		end
		n.bellows += 1
	end
end

--==========================================================================
-- what lies on the ground
--==========================================================================
local function in_(p: Instance, name: string): boolean
	return p.Parent ~= nil and (p.Parent :: Instance).Name == name
end
for i, p in found.Straw do
	if i % 200 == 0 then
		task.wait()
	end
	if p:IsA("Part") and in_(p, "Clutter") then
		local k = math.clamp(p.Size.Z / 1.7, 0.75, 1.35)
		local at = CFrame.new(p.Position - Vector3.new(0, p.Size.Y / 2, 0)) * turn()
		put(("Straw_%d"):format(rng:NextInteger(1, 3)), at, p.Parent :: Instance, false, shade(STRAW.color, 0.7, 1.06), Vector3.new(k, 1, k))
		p:Destroy()
		n.straw += 1
	end
end
for i, p in found.Bone do
	if i % 200 == 0 then
		task.wait()
	end
	if p:IsA("Part") and p.Transparency < 1 and (in_(p, "Clutter") or in_(p, "Props")) then
		local r = rng:NextNumber()
		local kind = if r < 0.42 then 1 elseif r < 0.70 then 2 else 3
		local k = math.clamp(p.Size.Z / 1.45, 0.62, 1.12)
		local at = p.CFrame * CFrame.new(0, -p.Size.Y / 2 - 0.01, 0) * CFrame.Angles(0, if rng:NextNumber() < 0.5 then math.pi else 0, 0)
		put(("Bone_%d"):format(kind), at, p.Parent :: Instance, false, shade(if in_(p, "Props") then p.Color else BONE.color, 0.8, 1.02), even(k))
		p:Destroy()
		n.bones += 1
	end
end
for _, p in found.Ore do
	if p:IsA("Part") and p.Transparency < 1 and not CollectionService:HasTag(p, "Ore") then
		local s = p.Size
		local ball = p.Shape == Enum.PartType.Ball
		local k = Vector3.new(s.X, if ball then s.Y else (s.X + s.Z) / 2, s.Z) * (if ball then 1.12 else 1.0)
		local at = if ball then CFrame.new(p.Position - Vector3.new(0, s.Y * 0.5, 0)) * turn() else CFrame.new(p.Position - Vector3.new(0, k.Y * 0.42, 0)) * p.CFrame.Rotation
		put(("Ore_%d"):format(rng:NextInteger(1, 3)), at, p.Parent :: Instance, true, shade(p.Color, 0.85, 1.1), k)
		if p.CanCollide then
			unseen(p)
		else
			p:Destroy()
		end
		n.ore += 1
	end
end

for _, m in found.MassGrave do
	for i, p in parts(m, "Earth") do
		local kind = (i - 1) % 2 + 1
		local at = CFrame.new(p.Position.X, 2, p.Position.Z) * CFrame.Angles(0, rng:NextNumber(-0.25, 0.25) + (if i % 3 == 0 then math.pi else 0), 0)
		put(("Spoil_%d"):format(kind), at, m, true, shade(SPOIL.color, 0.9, 1.08), Vector3.new(rng:NextNumber(0.94, 1.12), p.Size.Y / 4 * rng:NextNumber(0.9, 1.15), rng:NextNumber(0.9, 1.05)))
		unseen(p)
	end
	for _, p in parts(m, "Clod") do
		p:Destroy()
	end
	for _, p in parts(m, "Lime") do
		put("Lime", CFrame.new(p.Position - Vector3.new(0, 0.05, 0)) * p.CFrame.Rotation, m, false, nil, Vector3.new(p.Size.X / 2, 1, p.Size.Z / 3.2))
		p:Destroy()
	end
	local blade = m:FindFirstChild("Blade") :: BasePart?
	if blade and blade:IsA("Part") then
		local at = CFrame.new(blade.Position.X, 1.75, blade.Position.Z) * blade.CFrame.Rotation
		put("Spade_Wood", at, m, true)
		put("Spade_Iron", at, m, true)
		for _, name in { "Blade", "Handle", "Grip" } do
			for _, p in parts(m, name) do
				p:Destroy()
			end
		end
		n.others += 1
	end
end

--==========================================================================
-- candles
--==========================================================================
local tops: { Vector3 } = {}
local function light(base: Vector3, h: number, parent: Instance, altar: boolean)
	local at = CFrame.new(base) * turn()
	local wax = shade(WAX.color, 0.88, 1.04)
	if altar then
		put("Stick_Iron", at, parent, true)
		glow(put("Candle_3_Wax", at, parent, false, wax))
		put("Candle_3_Wick", at, parent, false)
		table.insert(tops, base + Vector3.new(0, 1.64, 0))
	else
		local stub = h < 0.75
		local k = Vector3.new(1, h / (if stub then 0.52 else 1), 1)
		local name = if stub then "Candle_2" else "Candle_1"
		glow(put(name .. "_Wax", at, parent, false, wax, k))
		put(name .. "_Wick", at, parent, false, nil, k)
		table.insert(tops, base + Vector3.new(0, h + 0.03, 0))
	end
	n.candles += 1
end
for _, p in found.Candle do
	if p:IsA("Part") and p.Transparency < 1 then
		local standing = if p.Shape == Enum.PartType.Cylinder then p.Size.X else p.Size.Y
		light(p.Position - Vector3.new(0, standing / 2, 0), standing, p.Parent :: Instance, in_(p, "Chapel"))
		p:Destroy()
	end
end
for _, p in found.Stub do
	if p:IsA("Part") and p.Parent and string.find((p.Parent :: Instance).Name, "Candle") then
		light(p.Position - Vector3.new(0, p.Size.Y / 2, 0), p.Size.Y, p.Parent :: Instance, false)
		p:Destroy()
	end
end
for _, p in found.Flame do
	if p:IsA("Part") and p.Material == M.Neon then
		local big = p.Size.Y > 0.5 -- a torch's: it burns above its own middle, inside a Fire
		local base = p.Position - Vector3.new(0, p.Size.Y / 2, 0)
		if not big then
			local best = 0.9
			for _, t in tops do
				local d = (t - p.Position).Magnitude
				if d < best then
					best, base = d, t
				end
			end
		end
		local k = if big then Vector3.new(2.6, 2.2, 2.6) else Vector3.new(1, rng:NextNumber(0.85, 1.15), 1)
		local f = put("Flame", CFrame.new(base) * turn(), p.Parent :: Instance, false, nil, k)
		for _, d in p:GetChildren() do
			d.Parent = f
		end
		for _, t in CollectionService:GetTags(p) do
			CollectionService:AddTag(f, t)
		end
		for a, v in p:GetAttributes() do
			f:SetAttribute(a, v)
		end
		p:Destroy()
		n.flames += 1
	end
end

--==========================================================================
-- the chapel
--==========================================================================
local chapel = (decorations :: any).Area4.Chapel :: Instance
local lectern = parts(chapel, "Lectern")
if #lectern == 2 then
	local low, board = lectern[1], lectern[2]
	if low.Position.Y > board.Position.Y then
		low, board = board, low
	end
	local at = CFrame.lookAlong(Vector3.new(low.Position.X, low.Position.Y - low.Size.X / 2, low.Position.Z), flat(board.CFrame.UpVector))
	put("Lectern_Wood", at, chapel, true)
	put("Tome_Pages", at, chapel, true)
	put("Tome_Cover", at, chapel, true)
	put("Tome_Ink", at, chapel, false)
	for _, p in { low, board } do
		p:Destroy()
	end
	for _, p in parts(chapel, "Book") do
		p:Destroy()
	end
	n.others += 1
end
local font = parts(chapel, "Font")
if #font == 2 then
	local low, bowl = font[1], font[2]
	if low.Position.Y > bowl.Position.Y then
		low, bowl = bowl, low
	end
	local at = CFrame.new(low.Position - Vector3.new(0, low.Size.X / 2, 0)) * CFrame.Angles(0, rad(22.5), 0)
	put("Font_Stone", at, chapel, true)
	put("Font_Water", at, chapel, false).Reflectance = 0.12
	for _, p in parts(chapel, "FontLid") do
		put("Lid_Wood", CFrame.new(at.Position + Vector3.new(0.52, 4.07, 0.44)) * CFrame.Angles(0, rad(17), 0), chapel, true)
		p:Destroy()
	end
	unseen(low)
	unseen(bowl)
	n.others += 1
end
for _, p in found.Book do
	if p:IsA("Part") and in_(p, "Props") then
		local at = p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)
		put("Volume_Cover", at, p.Parent :: Instance, true, shade(LEATHER.color, 0.8, 1.2))
		put("Volume_Pages", at, p.Parent :: Instance, false)
		p:Destroy()
		n.others += 1
	end
end

--==========================================================================
-- the bloomery
--==========================================================================
for _, m in found.Bloomery do
	local shaft, tap = parts(m, "Shaft"), m:FindFirstChild("Tap") :: BasePart?
	if #shaft == 0 or not tap then
		continue
	end
	local base = shaft[1]
	for _, p in shaft do
		if p.Position.Y < base.Position.Y then
			base = p
		end
	end
	local foot = Vector3.new(base.Position.X, base.Position.Y - base.Size.X / 2, base.Position.Z)
	local at = CFrame.lookAlong(foot, flat(tap.Position - foot))
	for _, piece in { "Clay", "Stone", "Band", "Ember", "Slag" } do
		put("Furnace_" .. piece, at, m, piece ~= "Ember")
	end
	for _, p in shaft do
		unseen(p)
	end
	for _, p in parts(m, "Slag") do
		p:Destroy()
	end
	-- the two glowing slabs stay for their lights alone
	for _, name in { "Tap", "Top" } do
		for _, p in parts(m, name) do
			p.Transparency = 1
			p.CanCollide = false
			p.CastShadow = false
		end
	end
	n.others += 1
end

--==========================================================================
-- what a run before this one put there: the look above, again (each keeps how much lighter or darker it was)
--==========================================================================
local function bright(color: Color3): number
	return color.R + color.G + color.B
end
local painted, renewed = 0, 0
-- leaves one face thick: seen from both sides
local THIN = { Plant_1 = true, Plant_2 = true, Plant_3 = true, Plant_4 = true, Plant_5 = true, Beans_Vine = true, Scarecrow_Straw = true }
local KEEP = { Ore = true, Bone = true } -- they took the colour of what they replaced
for i, d in gameplay:GetDescendants() do
	if i % 8000 == 0 then
		task.wait()
	end
	if not d:IsA("MeshPart") then
		continue
	end
	if d.Name == "Candle_1_Wax" or d.Name == "Candle_2_Wax" or d.Name == "Candle_3_Wax" then
		local parent = d.Parent :: Instance
		local has = false
		for _, o in parent:GetChildren() do
			if o:IsA("MeshPart") and string.find(o.Name, "_Glow$") and (o.Position - d.Position).Magnitude < 0.05 then
				has = true
				break
			end
		end
		if not has then
			glow(d)
		end
	end
	local l = LOOK[d.Name]
	-- a newer upload of the same piece (its frame is the same: only the mesh changes)
	if l and kit[d.Name].p.MeshId ~= d.MeshId then
		d:ApplyMesh(kit[d.Name].p)
		renewed += 1
		if renewed % 200 == 0 then
			task.wait()
		end
	end
	if THIN[d.Name] then
		d.DoubleSided = true
	end
	if l and not KEEP[string.match(d.Name, "^%a+") or ""] and (d.Material ~= l.m or d.MaterialVariant ~= (l.v or "") or math.abs(bright(d.Color) / bright(l.color) - 1) > 0.42) then
		d.Material, d.MaterialVariant = l.m, l.v or ""
		d.Color = shade(l.color, 0.88, 1.08)
		painted += 1
	end
end

--==========================================================================
-- THE TREES: the leaves of the grown trees had a picture that never arrives (a flat grey card, and twigs as bare squares).
-- The one tree whose leaves do show gives them its own.
--==========================================================================
local grown = (gameplay :: any):FindFirstChild("MeshTrees", true) or workspace:FindFirstChild("MeshTrees", true)
local leaves, cards = 0, 0
if grown then
	local good: SurfaceAppearance? = nil
	for _, s in grown:GetDescendants() do
		if s:IsA("SurfaceAppearance") and string.find(s.ColorMap, "137829536243328") then
			good = s
			break
		end
	end
	for _, d in grown:GetDescendants() do
		if d:IsA("MeshPart") then
			local s = d:FindFirstChildWhichIsA("SurfaceAppearance")
			if s and string.find(s.ColorMap, "101042001231771") then
				d:Destroy() -- a twig card with no twig on it
				cards += 1
			elseif good and string.find(d.MeshId, "133318329767986") and not (s and string.find(s.ColorMap, "137829536243328")) then
				if s then
					s:Destroy()
				end
				good:Clone().Parent = d
				leaves += 1
			end
		end
	end
end

--==========================================================================
-- WORDS THAT ARE CUT, not written: the King's bench and the gamekeepers' board. Dark in the cut, a thin light edge under it.
--==========================================================================
local FONT = Font.new("rbxasset://fonts/families/Fondamento.json")
local function carve(p: BasePart, face: Enum.NormalId, words: string, width: number, high: number, down: number, dark: Color3, light: Color3)
	for _, old in p:GetChildren() do
		if old:IsA("SurfaceGui") then
			old:Destroy()
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Cut"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 90
	gui.LightInfluence = 1
	gui.MaxDistance = 60
	for i, colour in { light, dark } do
		local text = Instance.new("TextLabel")
		text.Name = if i == 1 then "Edge" else "Words"
		text.BackgroundTransparency = 1
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		local off = if i == 1 then 3 else 0
		if face == Enum.NormalId.Top then
			-- the top of a part is drawn turned: its X runs along the part's Z
			text.Rotation = 90
			text.Position = UDim2.new(0.5, -off, down, off * 0.6)
			text.Size = UDim2.fromOffset(p.Size.X * 90 * width, p.Size.Z * 90 * high)
		else
			text.Position = UDim2.new(0.5, off * 0.6, down, off)
			text.Size = UDim2.fromScale(width, high)
		end
		text.TextScaled = true
		text.FontFace = FONT
		text.Text = words
		text.TextColor3 = colour
		text.TextTransparency = if i == 1 then 0.55 else 0.12
		text.ZIndex = i
		text.AutoLocalize = false
		text.Parent = gui
	end
	gui.Parent = p
end

local seat = (decorations :: any).Area9.KingsGarden:FindFirstChild("Seat")
if seat and seat:IsA("BasePart") then
	if seat.Size.Y > 1 then
		-- it was one block: a slab, and the two stones that carry it
		local foot = seat.Position.Y - seat.Size.Y / 2
		local top = seat.Position.Y + seat.Size.Y / 2
		for _, side in { -1, 1 } do
			local leg = seat:Clone()
			leg:ClearAllChildren()
			leg.Name = "SeatFoot"
			leg.Size = Vector3.new(0.9, top - 0.46 - foot, seat.Size.Z - 0.6)
			leg.CFrame = seat.CFrame * CFrame.new(side * 2.35, (foot + top - 0.46) / 2 - seat.Position.Y, 0)
			leg.Color = seat.Color:Lerp(Color3.new(), 0.12)
			leg.Parent = seat.Parent
		end
		seat.Size = Vector3.new(seat.Size.X, 0.48, seat.Size.Z)
		seat.Position = Vector3.new(seat.Position.X, top - 0.24, seat.Position.Z)
	end
	carve(seat, Enum.NormalId.Top, "HERE THE KING SAT IN THE EVENINGS\nand she drew him", 0.86, 0.6, 0.5, Color3.fromRGB(24, 23, 24), Color3.fromRGB(176, 172, 166))
end
local board = (decorations :: any).Area6:FindFirstChild("GamekeepersBoard", true)
if board and board:FindFirstChild("Board") then
	-- between the two posts, which stand before it
	carve(board.Board, Enum.NormalId.Front, "KEEP THE\nKING'S WOOD\nthree fires,\nand the gate", 0.66, 0.8, 0.5, Color3.fromRGB(12, 9, 7), Color3.fromRGB(150, 118, 88))
	board.Board.Color = Color3.fromRGB(104, 82, 62) -- the pitch shows on it by the light of a lantern
end

for _, k in kit do
	k.p:Destroy()
end
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return ("beds %d plants %d straw %d bones %d candles %d flames %d ore %d trusses %d barrows %d bellows %d others %d | meshes renewed %d painted again %d | leaves %d cards %d"):format(
	n.beds, n.plants, n.straw, n.bones, n.candles, n.flames, n.ore, n.trusses, n.barrows, n.bellows, n.others, renewed, painted, leaves, cards
)
