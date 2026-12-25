--!strict
--[[
	DressVault.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressVault.Source)()      (safe to run again)
	       after BuildCatacombs / BuildCatacombsProps / BuildCellar, and after DressGarth (its bones and candles) and
	       DressWards (a dressed lantern post is copied for the cellar's stair).

	WHAT STANDS UNDER THE GROUND: the Catacombs of area 4 and the Kitchens' cellar of area 3, changed from blocks for
	modelled things (tools/blender/make_vault.py, asset vault_v3), and MOVED OUT OF THE WALLS. BuildCatacombsProps put every
	wall-side thing 2.9 studs from the middle of its cell, but the wall is at 3.5: half of every chest, the plate and the axle
	of every lever, the bells and their beam stood inside the stone. Here each is set from the face of its wall.

	  Marks     pocket / key chests, levers, bells with their ropes, tool racks, the tables with papers, the fallen beams.
	            What can be touched is made ready for the client to move (tag TLK_Fixture: Server/World/Trial/Fixture,
	            Client/Controllers/FixtureController): a lid, a lever's throw, a bell and its clapper, a rope.
	  Halls     casks, boxes, rocks, ore carts, cots with their sheets, tombs, webs in real corners, jars of clay, rags.
	  Sand      650 balls along the foot of the walls: drifts.   Pebbles: broken stone, not little bricks.
	  Stains    flat dark-red boxes: old dried stains (tools/textures/stain.py), brown, their edges their own. The words on the
	            walls are scratched in the same brown, thin and tall, no longer in a comic's dripping letters.
	  Cellar    casks, hams, sacks, jars, a trestle table, the two chests, torches, the lantern at the head of the stair,
	            the rubble of the three burrows.
	  Area 5    the two mine carts; the gold of the mine (yellow bars that stood off the rock): a seam of quartz in the wall
	            with small dull nuggets in it. `GoldVein` is the unseen part Trial/Mine looks for, facing out of the wall;
	            what shines is its child `Gold`.
	  Letter    ServerStorage.Assets.Props.Letter: what a paper on a table looks like (Server/World/Trial/Read).

	What a player or the Doctor can bump into keeps its old simple body, unseen, and keeps its NAME where a script looks for
	it (Body, Base, Rope, Top, Beam, Rubble): nobody's way changes.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local VAULT = 117159333563133
local HALL = 130506544596097
local WARDS = 87215916338969

local decorations = (workspace :: any).Gameplay.Battleground.Decorations :: Instance
local tombs = (decorations :: any).Area4.Catacombs :: Instance
local cellar = (decorations :: any).Area3.Cellar :: Instance
local marks = (tombs :: any).Marks :: Instance
local props = (tombs :: any).Props :: Instance

local M = Enum.Material
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local rad = math.rad
type Look = { m: Enum.Material, color: Color3, v: string? }
local OAK: Look = { m = M.Wood, color = c(112, 92, 76), v = "TLK_OakBeam1" }
local GREYWOOD: Look = { m = M.Wood, color = c(124, 108, 94), v = "TLK_OakBeam1" }
local UPRIGHT: Look = { m = M.Wood, color = c(118, 98, 78), v = "TLK_OakBeam" }
local IRON: Look = { m = M.Metal, color = c(112, 106, 100), v = "TLK_OldIron" }
local STONE: Look = { m = M.Slate, color = c(150, 134, 108) }
local ROPE: Look = { m = M.Fabric, color = c(128, 106, 78), v = "TLK_Burlap" }
local LINEN: Look = { m = M.Fabric, color = c(156, 142, 116), v = "TLK_Burlap" }
local WOOL: Look = { m = M.Fabric, color = c(116, 102, 84), v = "TLK_OldWool" }
local CLAY: Look = { m = M.Concrete, color = c(140, 98, 70) } -- CeramicTiles draws the joints between tiles across a jar
local SAND: Look = { m = M.Sand, color = c(255, 250, 238), v = "SandFloor1" }
local LOOK: { [string]: Look } = {
	Chest_Wood = OAK, Chest_Iron = IRON, Chest_Linen = LINEN, ChestLid_Wood = OAK, ChestLid_Iron = IRON,
	Coins = { m = M.Metal, color = c(176, 134, 58) },
	Cask_Wood = UPRIGHT, Cask_Iron = IRON, Box_Wood = GREYWOOD,
	Jar_1_Clay = CLAY, Jar_1_Cloth = LINEN, Jar_1_Rope = ROPE, Jar_2_Clay = CLAY, Jar_2_Wood = GREYWOOD,
	Ham_Meat = { m = M.Leather, color = c(84, 57, 41) }, Ham_Bone = { m = M.Plaster, color = c(158, 146, 120) }, Ham_Rope = ROPE,
	Sack_Cloth = LINEN, Sack_Rope = ROPE, Loaf = { m = M.Sand, color = c(134, 96, 58) },
	Rock_1 = STONE, Rock_2 = STONE, Rock_3 = STONE, Drift_1 = SAND, Drift_2 = SAND, Drift_3 = SAND,
	Rag_1 = WOOL, Rag_2 = WOOL, Blanket = WOOL, Web = { m = M.SmoothPlastic, color = c(168, 166, 158) },
	Cot_Wood = GREYWOOD, Sheet_Cloth = LINEN,
	Tomb_Stone = { m = M.Slate, color = c(168, 152, 124) }, TombLid_Stone = { m = M.Slate, color = c(180, 164, 136) },
	Cart_Wood = GREYWOOD, Cart_Iron = IRON, Cart_Load = { m = M.Slate, color = c(122, 112, 98) },
	Pick_Wood = UPRIGHT, Pick_Iron = IRON, Hammer_Wood = UPRIGHT, Hammer_Iron = IRON,
	Saw_Wood = GREYWOOD, Saw_Iron = { m = M.Metal, color = c(142, 136, 128), v = "TLK_OldIron" }, Saw_Rope = ROPE,
	Balk_1 = GREYWOOD, Balk_2 = GREYWOOD,
	LeverPlate_Iron = IRON, LeverThrow_Iron = { m = M.Metal, color = c(130, 123, 115), v = "TLK_OldIron" }, LeverThrow_Wood = UPRIGHT,
	Bell_Bronze = { m = M.Metal, color = c(112, 84, 46) }, BellClapper_Iron = IRON, BellHang_Iron = IRON,
	BellRope_Rope = ROPE, BellRope_Wool = LINEN,
	Table_Wood = OAK, Trestle_Wood = OAK, Bench_Wood = OAK,
	Letter_Page = { m = M.Plaster, color = c(206, 184, 140), v = "TLK_Parchment" }, Letter_Ink = { m = M.SmoothPlastic, color = c(40, 30, 24) },
	Letter_Wax = { m = M.SmoothPlastic, color = c(96, 26, 28) }, Letter_Ribbon = { m = M.Fabric, color = c(96, 30, 32) },
	Litter_Hay = { m = M.Grass, color = c(205, 196, 176), v = "TLK_Hay" },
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
		assert(d, "DressVault: the asset has no " .. name)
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

-- an old part that stays only as a body; its name is kept, scripts look for it
local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
end

local rng = Random.new(1412)
local function shade(color: Color3, from: number, to: number): Color3
	local k = rng:NextNumber(from, to)
	return Color3.new(math.min(color.R * k, 1), math.min(color.G * k, 1), math.min(color.B * k, 1))
end
local function yaw(): CFrame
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
local function drop(parent: Instance, names: { string })
	for _, p in parent:GetChildren() do
		if table.find(names, p.Name) then
			p:Destroy()
		end
	end
end
local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
-- the client moves it (Client/Controllers/FixtureController): it must come whole
local function fixture(m: Model, kind: string, hinge: CFrame, more: { [string]: any }?)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Fixture", kind)
	m:SetAttribute("Hinge", hinge)
	for name, value in more or {} :: { [string]: any } do
		m:SetAttribute(name, value)
	end
	CollectionService:AddTag(m, "TLK_Fixture")
end

load(VAULT, "Vault", LOOK)
load(HALL, "Hall", {
	Torch_Iron = { m = M.Metal, color = c(118, 112, 106), v = "TLK_OldIron" },
	Torch_Brand = { m = M.Wood, color = c(58, 46, 38), v = "TLK_OakBeam" },
	Chair_Wood = { m = M.Wood, color = c(100, 74, 52), v = "TLK_OakBeam1" },
})
load(WARDS, "Wards", { Spade_Wood = UPRIGHT, Spade_Iron = IRON, Post_Wood = UPRIGHT })

local recording = ChangeHistoryService:TryBeginRecording("DressVault")
local n: { [string]: number } = {}
local function count(what: string, by: number?)
	n[what] = (n[what] or 0) + (by or 1)
end

local shell = RaycastParams.new()
shell.FilterType = Enum.RaycastFilterType.Exclude
shell.FilterDescendantsInstances = { marks, props, (tombs :: any).Detail, (tombs :: any).Bones, (tombs :: any).Scares }

--==========================================================================
-- What a hand can move
--==========================================================================
-- `at`: the floor under the middle of the chest, its front toward -Z
local function chest(m: Model, body: BasePart, at: CFrame, size: Vector3, full: number, coins: boolean)
	drop(m, { "Lid", "Band", "Clasp" })
	local wood = shade(OAK.color, 0.86, 1.08)
	body.Size = Vector3.new(3.0 * size.X, 1.8 * size.Y, 1.9 * size.Z)
	body.CFrame = at * CFrame.new(0, 0.9 * size.Y, 0)
	hide(body)
	put("Chest_Wood", at, m, true, wood, size)
	put("Chest_Iron", at, m, false, nil, size)
	put("Chest_Linen", at, m, false, nil, size)
	if coins then
		put("Coins", at, m, false, nil, size)
	end
	local lid = group(m, "Lid")
	put("ChestLid_Wood", at, lid, true, wood, size)
	put("ChestLid_Iron", at, lid, false, nil, size)
	fixture(m, "lid", at * CFrame.new(Vector3.new(0, 1.32, 0.95) * size), { Full = full })
	count("chests")
end

local function lever(m: Model)
	local base = m:FindFirstChild("Base") :: BasePart
	-- the face of the wall behind it, at the floor, -Z into the cell
	local wall = base.CFrame * CFrame.new(0, -2.6, -0.6)
	drop(m, { "Handle", "Knob", "Plate" })
	local axle = wall * CFrame.new(0, 2.35, -0.28)
	base.CFrame = axle
	hide(base)
	put("LeverPlate_Iron", axle, m, true)
	local throw = group(m, "Throw")
	local from = 35
	put("LeverThrow_Iron", axle * CFrame.Angles(0, 0, rad(from)), throw, true)
	put("LeverThrow_Wood", axle * CFrame.Angles(0, 0, rad(from)), throw, true)
	fixture(m, "lever", axle, { From = from, Full = -from })
	count("levers")
end

local function bell(m: Model)
	local rope = m:FindFirstChild("Rope") :: BasePart
	local wall = rope.CFrame * CFrame.new(1.4, -5.0, 0)
	drop(m, { "Knob", "Bell", "Clapper" })
	local beam = m:FindFirstChild("Beam") :: BasePart
	-- spiked to the roof, clear of the wall behind; into the side wall where there is one
	local ends = {}
	for _, side in { -1, 1 } do
		local hit = workspace:Raycast(wall * Vector3.new(0, 6.6, -1.25), wall.RightVector * side * 6, shell)
		table.insert(ends, if hit then hit.Distance + 0.1 else 2.7)
	end
	beam.Size = Vector3.new(ends[1] + ends[2], 0.5, 0.5)
	beam.CFrame = wall * CFrame.new((ends[2] - ends[1]) / 2, 7.36, -1.25)
	beam.Material, beam.MaterialVariant, beam.Color = OAK.m, "TLK_OakBeam1", OAK.color

	local pin = wall * CFrame.new(1.2, 6.42, -1.25)
	put("BellHang_Iron", pin, m, false)
	local toll = group(m, "Toll")
	put("Bell_Bronze", pin, group(toll, "Swing"), true)
	put("BellClapper_Iron", pin, group(toll, "Clapper"), false)
	fixture(toll, "bell", pin)

	local foot = wall * CFrame.new(-1.4, 0, -0.75)
	local pull = group(m, "Pull")
	local line = group(pull, "Rope")
	local tall = Vector3.new(1, 1.12, 1)
	put("BellRope_Rope", foot, line, true, nil, tall)
	put("BellRope_Wool", foot, line, true, nil, tall)
	fixture(pull, "rope", foot * CFrame.new(0, 7.6, 0))
	-- where a hand takes it: the prompt hangs over this
	rope.Size = Vector3.new(0.4, 2, 0.4)
	rope.CFrame = foot * CFrame.new(0, 3.2, 0)
	hide(rope)
	count("bells")
end

local function rack(m: Model)
	local posts, beams = parts(m, "Post"), parts(m, "Beam")
	if #posts < 2 or #beams < 2 then
		return
	end
	-- the first post stands at -2 of the rack's own middle
	local a, b = posts[1], posts[2]
	if a.CFrame:PointToObjectSpace(b.Position).X < 0 then
		a, b = b, a
	end
	local at = a.CFrame * CFrame.new(2, -3, 0)
	drop(m, { "Saw", "ShovelBlade", "ShovelShaft", "PickShaft", "PickHead", "HammerShaft", "HammerHead" })
	for _, p in posts do
		p.Material, p.MaterialVariant, p.Color = OAK.m, "TLK_OakBeam", OAK.color
	end
	for _, p in beams do
		p.Material, p.MaterialVariant, p.Color = OAK.m, "TLK_OakBeam1", OAK.color
	end
	local lower = if beams[1].Position.Y < beams[2].Position.Y then beams[1] else beams[2]
	m.PrimaryPart = lower
	local function peg(x: number, y: number)
		local p = Instance.new("Part")
		p.Name = "Peg"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.5, 0.11, 0.11)
		p.CFrame = at * CFrame.new(x, y, -0.32) * CFrame.Angles(0, rad(90), rad(-8))
		p.Material, p.MaterialVariant, p.Color = IRON.m, "TLK_OldIron", IRON.color
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = m
	end
	-- the pick hangs by its head from two pegs, the hammer the same way, the saw from the lower beam; the spade leans
	local pick = at * CFrame.new(-1.05, 2.18, -0.34) * CFrame.Angles(0, 0, rad(2))
	put("Pick_Wood", pick, m, true)
	put("Pick_Iron", pick, m, true)
	peg(-1.26, 5.18)
	peg(-0.82, 5.18)
	local hammer = at * CFrame.new(0.42, 3.05, -0.44) * CFrame.Angles(0, rad(90), rad(-1))
	put("Hammer_Wood", hammer, m, true)
	put("Hammer_Iron", hammer, m, true)
	peg(0.24, 5.03)
	peg(0.60, 5.03)
	local saw = at * CFrame.new(0.30, 1.92, -0.30) * CFrame.Angles(0, 0, rad(-4))
	for _, name in { "Saw_Wood", "Saw_Iron", "Saw_Rope" } do
		put(name, saw, m, name == "Saw_Wood")
	end
	peg(-0.35, 2.52)
	peg(0.95, 2.44)
	local spade = at * CFrame.new(1.62, 0.02, -0.80) * CFrame.Angles(rad(8), rad(6), 0)
	put("Spade_Wood", spade, m, true)
	put("Spade_Iron", spade, m, true)
	count("racks")
end

local function paperTable(m: Model)
	local top = m:FindFirstChild("Top") :: BasePart
	local wall = top.CFrame * CFrame.new(0, -2.3, -0.4)
	drop(m, { "Leg" })
	local at = wall * CFrame.new(0, 0, -0.88)
	top.Size = Vector3.new(2.6, 0.35, 1.6)
	top.CFrame = at * CFrame.new(0, 2.3, 0)
	hide(top)
	put("Table_Wood", at, m, true, shade(OAK.color, 0.86, 1.06))
	local candle = m:FindFirstChild("PaperCandle")
	local wax = candle and candle:FindFirstChild("Candle_2_Wax")
	if candle and wax and wax:IsA("BasePart") then
		local to = at * Vector3.new(-0.92, 0, 0.36)
		local by = Vector3.new(to.X - wax.Position.X, 0, to.Z - wax.Position.Z)
		for _, p in candle:GetChildren() do
			if p:IsA("BasePart") then
				p.CFrame += by
			end
		end
	end
	count("tables")
end

for _, m in marks:GetChildren() do
	if not m:IsA("Model") or m:GetAttribute("Dressed") then
		continue
	end
	if m:FindFirstChild("Handle") then
		lever(m)
	elseif m:FindFirstChild("Rope") then
		bell(m)
	elseif m:FindFirstChild("PickShaft") then
		rack(m)
	elseif m:FindFirstChild("PaperCandle") then
		paperTable(m)
	elseif m:FindFirstChild("Body") and m:FindFirstChild("Lid") then
		local body = m:FindFirstChild("Body") :: BasePart
		local wall = body.CFrame * CFrame.new(0, -0.9, -0.3)
		chest(m, body, wall * CFrame.new(rng:NextNumber(-0.25, 0.25), 0, -1.26) * CFrame.Angles(0, rad(rng:NextNumber(-2, 2)), 0), even(0.9), 78, false)
	elseif m.Name == "Barricade" then
		-- They were strewn in the air in the middle of the road, touching nothing. A roof that came down: each beam is
		-- wedged from a wall, the floor or the roof to another. The script (Trial/Catacombs) cuts them loose; they keep their
		-- names, and they are solid themselves.
		local heart, number = Vector3.zero, 0
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				heart += p.Position
				number += 1
			end
		end
		heart /= number
		local west = workspace:Raycast(Vector3.new(heart.X, -66, heart.Z), Vector3.new(-8, 0, 0), shell)
		local east = workspace:Raycast(Vector3.new(heart.X, -66, heart.Z), Vector3.new(8, 0, 0), shell)
		assert(west and east, "DressVault: the road at the barricade has no walls")
		local road = CFrame.new((west.Position.X + east.Position.X) / 2, -70, heart.Z)
		m:ClearAllChildren()
		m:SetAttribute("Road", road) -- the middle of the road at the floor, Z along it: where the cut beams are laid (Trial/Catacombs)
		for i, l in {
			{ -3.5, 0.5, 0.3, 3.5, 5.7, -0.3 }, { 3.5, 0.6, 0.9, -3.5, 6.3, 0.5 }, { -2.7, 0, 1.5, -1.3, 7.7, 0.2 }, { 1.5, 0, -1.3, 2.9, 7.7, 0.4 },
			{ -3.5, 2.7, -0.8, 3.5, 3.3, -1.0 }, { -3.5, 1.5, 1.4, 3.5, 0.9, 1.7 }, { -0.6, 0, 2.2, 0.9, 7.7, -0.6 }, { -3.5, 5.2, 1.2, 3.5, 4.5, 1.3 },
			{ 3.1, 0, 2.6, -0.9, 7.6, -1.2 }, { -3.2, 0.42, -2.3, 2.9, 0.42, -2.9 }, { -3.3, 0.42, 2.9, 1.2, 1.5, 2.4 },
		} do
			local from, to = road * Vector3.new(l[1], l[2], l[3]), road * Vector3.new(l[4], l[5], l[6])
			local at = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, 0, rng:NextNumber(-0.5, 0.5))
			local new = put(("Balk_%d"):format(i % 2 + 1), at, m, true, shade(GREYWOOD.color, 0.78, 1.05), Vector3.new(1, 1, ((to - from).Magnitude + 0.3) / 6.6))
			new.CollisionFidelity = Enum.CollisionFidelity.Box
			new.Name = "Beam"
			new.CanCollide, new.CanQuery = true, true
			if i == 5 then
				m.PrimaryPart = new
			end
			count("beams")
		end
		for i, l in {
			{ -2.4, 0.4, 0.4, 2.6 }, { 2.3, 0.35, 0.5, 2.3 }, { 0.2, 0.3, 0.9, 1.9 }, { -1.0, 0.3, -1.6, 1.7 }, { 1.4, 0.25, 2.5, 1.3 }, { -2.9, 0.2, 2.2, 1.1 },
			{ 2.9, 0.2, -1.8, 1.2 }, { 0.7, 0.2, -2.4, 0.9 }, { -0.4, 0.15, 3.3, 0.7 }, { 2.4, 0.15, 3.4, 0.6 }, { -2.0, 0.15, -3.5, 0.7 },
		} do
			local k = l[4]
			local new = put(("Rock_%d"):format(i % 3 + 1), road * CFrame.new(l[1], l[2], l[3]) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), m, true, shade(STONE.color, 0.85, 1.05), Vector3.new(k, k * 0.8, k * 0.9))
			new.CollisionFidelity = Enum.CollisionFidelity.Hull
			new.Name = "Rubble"
			new.CanCollide, new.CanQuery = k > 1, true
		end
	elseif m.Name == "EntranceTable" then
		local top = m:FindFirstChild("Top") :: BasePart
		drop(m, { "Leg" })
		put("Trestle_Wood", top.CFrame * CFrame.new(0, -3.2, 0), m, true, nil, Vector3.new(0.97, 3.4 / 3.3, 1.02))
		hide(top)
		m.PrimaryPart = top
		count("tables")
	else
		continue
	end
	m:SetAttribute("Dressed", true)
end
task.wait()

--==========================================================================
-- The halls
--==========================================================================
local function jar(at: CFrame, tall: number, parent: Instance)
	local color = shade(CLAY.color, 0.72, 1.12)
	if rng:NextNumber() < 0.5 then
		local k = even(tall / 0.8)
		put("Jar_1_Clay", at, parent, true, color, k)
		put("Jar_1_Cloth", at, parent, false, shade(LINEN.color, 0.8, 1), k)
		put("Jar_1_Rope", at, parent, false, nil, k)
	else
		local k = even(tall / 0.72)
		put("Jar_2_Clay", at, parent, true, color, k)
		put("Jar_2_Wood", at, parent, false, nil, k)
	end
	count("jars")
end
local function cask(p: BasePart, parent: Instance, size: Vector3)
	-- a cylinder's axis is its X; the cask stands along Y
	local at = p.CFrame * CFrame.Angles(0, 0, rad(-90)) * CFrame.new(0, -p.Size.X / 2, 0) * yaw()
	put("Cask_Wood", at, parent, true, shade(UPRIGHT.color, 0.72, 1.0), size)
	put("Cask_Iron", at, parent, false, nil, size)
	hide(p)
	p.Name = "Body"
	count("casks")
end
local function cart(box: BasePart, parent: Instance, load_: boolean)
	local at = box.CFrame * CFrame.new(0, -2.1, 0)
	put("Cart_Wood", at, parent, true, shade(GREYWOOD.color, 0.8, 1))
	put("Cart_Iron", at, parent, true)
	if load_ then
		put("Cart_Load", at, parent, false)
	end
	hide(box)
	box.Name = "Body"
	count("carts")
end

for _, p in parts(props, "Barrel") do
	cask(p, props, Vector3.new(0.95, p.Size.X / 2.6, 0.95))
end
for _, p in parts(props, "Crate") do
	local s = p.Size.Y
	put("Box_Wood", p.CFrame * CFrame.new(0, -s / 2, 0), props, true, shade(GREYWOOD.color, 0.78, 1.04), even(s / 2.06))
	hide(p)
	p.Name = "Body"
	count("boxes")
end
for i, p in parts(props, "Rock") do
	put(("Rock_%d"):format(i % 3 + 1), p.CFrame, props, true, shade(STONE.color, 0.84, 1.08), p.Size * 1.12)
	hide(p)
	p.Name = "Body"
	count("rocks")
end
for _, box in parts(props, "CartBox") do
	local loaded = 0
	for _, p in props:GetChildren() do
		if p:IsA("BasePart") and string.find(p.Name, "^Ore") and (p.Position - box.Position).Magnitude < 4 then
			p:Destroy()
			loaded += 1
		end
	end
	cart(box, props, loaded > 0)
end
drop(props, { "CartBand", "Wheel", "Hoop", "CotLeg" })

for _, p in parts(props, "Sarcophagus") do
	put("Tomb_Stone", p.CFrame * CFrame.new(0, -1.1, 0), props, true)
	hide(p)
	p.Name = "Body"
	count("tombs")
end
for _, p in parts(props, "Lid") do
	-- slid a little off, as they were found
	put("TombLid_Stone", p.CFrame * CFrame.new(0, -0.3, 0), props, true)
	hide(p)
	p.Name = "Body"
end
for _, p in parts(props, "CotFrame") do
	local at = p.CFrame * CFrame.new(0, -1.3, 0)
	put("Cot_Wood", at, props, true, shade(GREYWOOD.color, 0.8, 1.02))
	put("Sheet_Cloth", at, props, true, shade(LINEN.color, 0.68, 0.95))
	hide(p)
	p.Name = "Body"
	count("cots")
end
drop(props, { "Cloth" })
for _, p in parts(props, "Blanket") do
	if p:IsA("MeshPart") then
		continue
	end
	put("Blanket", p.CFrame * CFrame.new(0, -0.06, 0), props, false, shade(WOOL.color, 0.8, 1.1))
	p:Destroy()
	count("cloths")
end
for i, p in parts(props, "Rag") do
	local kind = i % 2 + 1
	local long, wide = if kind == 1 then 1.8 else 1.5, if kind == 1 then 1.2 else 1.4
	put(("Rag_%d"):format(kind), p.CFrame * CFrame.new(0, -p.Size.Y / 2 - 0.03, 0), props, false, shade(WOOL.color, 0.66, 1.12), Vector3.new(p.Size.X / long, 1, p.Size.Z / wide))
	p:Destroy()
	count("cloths")
end
for _, p in parts(props, "Jar") do
	local tall = p.Size.X
	jar(CFrame.new(p.Position - Vector3.new(0, tall / 2, 0)) * yaw(), tall, props)
	p:Destroy()
end
task.wait()

-- webs: each looks for the nearest corner of two walls and the roof. One that hung in the open, between two walls that face
-- each other, goes to the corner nearest to it; with no corner near it there is no web.
local ROOF = -62.4
for _, p in parts(props, "Web") do
	local from = Vector3.new(p.Position.X, ROOF - 1.2, p.Position.Z)
	local hits: { { dir: Vector3, at: number } } = {}
	-- it was hung on the walls' own line: step off it toward the middle first
	for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local r = workspace:Raycast(from, dir * 9, shell)
		if r and math.abs(r.Normal:Dot(dir)) > 0.95 then
			table.insert(hits, { dir = dir, at = r.Distance })
		end
	end
	table.sort(hits, function(a, b)
		return a.at < b.at
	end)
	local one = hits[1]
	local two = nil
	for _, h in hits do
		if one and math.abs(h.dir:Dot(one.dir)) < 0.1 then
			two = h
			break
		end
	end
	if one and two and one.at + two.at < 9 then
		local corner = from + one.dir * one.at + two.dir * two.at
		corner = Vector3.new(corner.X, ROOF - 0.02, corner.Z)
		local a, b = -one.dir, -two.dir -- along the walls, away from the corner
		if a:Cross(Vector3.yAxis):Dot(b) < 0 then
			a, b = b, a
		end
		local k = rng:NextNumber(0.9, 1.25)
		local w = put("Web", CFrame.fromMatrix(corner, -a, Vector3.yAxis, -b), props, false, nil, Vector3.new(k, rng:NextNumber(0.9, 1.3), k))
		w.Transparency = 0.45
		count("webs")
	else
		count("webs taken down")
	end
	p:Destroy()
end

-- the Doctor's desk and chair
for _, p in parts(props, "Saw") do
	local saw = p.CFrame * CFrame.new(0, -0.02, 0) * CFrame.Angles(rad(90), 0, 0)
	for _, name in { "Saw_Wood", "Saw_Iron", "Saw_Rope" } do
		put(name, saw, props, false, nil, even(0.62))
	end
	p:Destroy()
end
for _, p in parts(props, "Chair") do
	local back = props:FindFirstChild("ChairBack")
	if back and back:IsA("BasePart") then
		local front = p.Position - back.Position
		front = Vector3.new(front.X, 0, front.Z).Unit
		local floor = p.Position - Vector3.new(0, 1.7, 0)
		put("Chair_Wood", CFrame.lookAt(floor, floor + front) * CFrame.Angles(0, rad(-14), 0), props, true, nil, even(0.86))
		back:Destroy()
		p:Destroy()
		count("chairs")
	end
end

-- drifts of sand along the walls
for i, p in parts((tombs :: any).Detail, "Drift") do
	local d = put(("Drift_%d"):format(i % 3 + 1), p.CFrame * CFrame.new(0, 0.02, 0), (tombs :: any).Detail, false, p.Color, Vector3.new(p.Size.X / 2.8, p.Size.Y / 2 / 0.36, p.Size.Z / 1.2))
	d.Material, d.MaterialVariant = p.Material, p.MaterialVariant
	d.Name = "Drifted"
	p:Destroy()
	count("drifts")
	if i % 150 == 0 then
		task.wait()
	end
end

for i, p in parts((tombs :: any).Detail, "Pebble") do
	local k = math.max(p.Size.X, p.Size.Z) * 1.25
	local d = put(("Rock_%d"):format(i % 3 + 1), CFrame.new(p.Position.X, -70 + k * 0.2, p.Position.Z) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), (tombs :: any).Detail, false, shade(STONE.color, 0.85, 1.15), even(k))
	d.Name = "Chip"
	p:Destroy()
	count("chips")
end

--==========================================================================
-- Old stains, words
--==========================================================================
local scares = (tombs :: any).Scares :: Instance
local function stain(picture: string, at: CFrame, size: Vector3, face: Enum.NormalId, tint: number)
	local p = Instance.new("Part")
	p.Name = "Stain"
	p.Size = size
	p.CFrame = at
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	local d = Instance.new("Decal")
	d.Texture = picture
	d.Face = face
	d.Transparency = rng:NextNumber(0.06, 0.3)
	d.Color3 = Color3.new(tint, tint, tint)
	d.Parent = p
	p.Parent = scares
	count("stains")
end
local POOL, DRAG, SMEAR = "rbxassetid://135571288885403", "rbxassetid://83732993450343", "rbxassetid://83553170228382"
for i, p in parts(scares, "Pool") do
	local d = p.Size.Y * 1.5
	stain(POOL, CFrame.new(p.Position.X, -69.955 + i * 0.001, p.Position.Z) * yaw(), Vector3.new(d, 0.02, d * rng:NextNumber(0.75, 1)), Enum.NormalId.Top, 1)
	p:Destroy()
end
-- four boxes in a row were one drag
local drags = parts(scares, "Drag")
for i = 1, #drags - 3, 4 do
	local mid = (drags[i].Position + drags[i + 1].Position + drags[i + 2].Position + drags[i + 3].Position) / 4
	local flip = if rng:NextNumber() < 0.5 then math.pi else 0
	-- the picture runs along the part's Z; no longer than the ground it lies on
	local dir = drags[i].CFrame.LookVector
	local far = { 4.6, 4.6 }
	for k, s in { -1, 1 } do
		local hit = workspace:Raycast(Vector3.new(mid.X, -69, mid.Z), dir * s * 5, shell)
		if hit then
			far[k] = hit.Distance - 0.1
		end
	end
	stain(DRAG, CFrame.lookAt(Vector3.new(mid.X, -69.94 + i * 0.0005, mid.Z), Vector3.new(mid.X, -69.94 + i * 0.0005, mid.Z) + dir) * CFrame.new(0, 0, -(far[2] - far[1]) / 2) * CFrame.Angles(0, flip, 0), Vector3.new(2.9, 0.02, far[1] + far[2]), Enum.NormalId.Top, 1)
end
drop(scares, { "Drag" })
for _, p in parts(scares, "Smear") do
	local tall = p.Size.Y * 1.35
	stain(SMEAR, p.CFrame, Vector3.new(tall * 0.75, tall, 0.02), Enum.NormalId.Front, 1)
	p:Destroy()
end
for _, p in parts(scares, "Words") do
	local text = p:FindFirstChildWhichIsA("TextLabel", true)
	if text and text.Font == Enum.Font.Creepster then
		text.FontFace = Font.new("rbxasset://fonts/families/AmaticSC.json", Enum.FontWeight.Bold)
		text.TextColor3 = c(58, 26, 20)
		text.TextTransparency = 0.12
		count("words")
	end
end
task.wait()

--==========================================================================
-- The small room at the foot of the stair, the head of the stair, skulls
--==========================================================================
local safe = (tombs :: any).SafeRoom :: Instance
local tableTop = safe:FindFirstChild("Table")
if tableTop and tableTop:IsA("BasePart") and tableTop.Transparency < 1 then
	drop(safe, { "TableLeg" })
	put("Table_Wood", tableTop.CFrame * CFrame.new(0, -2.4, 0), safe, true, nil, Vector3.new(1.15, 2.55 / 2.475, 1.22))
	hide(tableTop)
	count("tables")
end
local bench = safe:FindFirstChild("Bench")
if bench and bench:IsA("BasePart") and bench.Transparency < 1 then
	drop(safe, { "BenchLeg" })
	put("Bench_Wood", bench.CFrame * CFrame.new(0, -1.6, 0), safe, true, nil, Vector3.new(1, 1.85 / 1.8, 1.1))
	hide(bench)
end
local straw = parts(safe, "Straw")
if #straw > 0 then
	put("Litter_Hay", CFrame.new(straw[1].Position.X, -70, straw[1].Position.Z) * CFrame.Angles(0, rad(4), 0), safe, true)
	drop(safe, { "Straw" })
end

local bones = (tombs :: any).Bones :: Instance
local skullKind: MeshPart? = nil
local function agedSkull(p: MeshPart)
	-- the maker's texture is a museum's white: the same picture, the colour of the bones about it
	local s = p:FindFirstChildWhichIsA("SurfaceAppearance") or Instance.new("SurfaceAppearance")
	s.ColorMap = "rbxassetid://106081806374109"
	s.Color = c(150, 136, 108)
	s.Parent = p
	p.TextureID = ""
	p.Material = M.Plaster
end
for i, d in bones:GetDescendants() do
	if d.Name == "body_geom" and d:IsA("MeshPart") then
		if not d:FindFirstChildWhichIsA("SurfaceAppearance") then
			agedSkull(d)
			count("skulls")
		end
		skullKind = d
	end
	if i % 300 == 0 then
		task.wait()
	end
end
local function skull(at: CFrame, k: number, parent: Instance)
	assert(skullKind, "DressVault: no skull to copy")
	local p = (skullKind :: MeshPart):Clone()
	p.Name = "Skull"
	p.Size *= k
	p.CFrame = at
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Parent = parent
end
for i = 1, 3 do
	local old = (tombs :: any).Surface:FindFirstChild("Skull" .. i)
	if old and old:IsA("Part") then
		skull(CFrame.new(old.Position + Vector3.new(0, 0.08, 0)) * CFrame.Angles(rad(6), rad(({ 170, 196, 150 })[i]), rad(({ 8, -5, 12 })[i])), 1.7, (tombs :: any).Surface)
		old:Destroy()
	end
end
task.wait()

--==========================================================================
-- The Kitchens' cellar
--==========================================================================
local larder, cistern, stair, crawl = (cellar :: any).Larder :: Instance, (cellar :: any).Cistern :: Instance, (cellar :: any).Stair :: Instance, (cellar :: any).Crawl :: Instance

for _, pair in { { larder, "Chest", 85 }, { cistern, "Hoard", 100 } } :: { any } do
	local m = (pair[1] :: Instance):FindFirstChild(pair[2])
	if m and m:IsA("Model") and not m:GetAttribute("Dressed") then
		local body = m:FindFirstChild("Body") :: BasePart
		-- as it was built, its clasp was on its +Z
		chest(m, body, body.CFrame * CFrame.new(0, -0.85, 0) * CFrame.Angles(0, math.pi, 0), Vector3.new(1.2, 1.12, 1.16), pair[3], pair[2] == "Hoard")
		m.PrimaryPart = body
		m:SetAttribute("Dressed", true)
		if pair[2] == "Hoard" then
			-- the candle stood on its lid, which opens: on the step beside it now
			for _, p in cistern:GetChildren() do
				if p:IsA("BasePart") and (string.find(p.Name, "^Candle_2") or (p.Name == "Flame" and p.Size.Y < 0.5)) then
					p.CFrame += Vector3.new(0, -2.10, -1.13)
				end
			end
		end
	end
end

local FLOOR = -14
for _, p in parts(larder, "Cask") do
	cask(p, larder, Vector3.new(1.12, 1, 1.12))
end
drop(larder, { "Hoop" })
for _, p in parts(larder, "Ham") do
	local k = rng:NextNumber(0.78, 0.9)
	-- its cord hung it at a man's chest: a short one, under the beam
	for _, cord in parts(larder, "Cord") do
		if (Vector3.new(cord.Position.X, 0, cord.Position.Z) - Vector3.new(p.Position.X, 0, p.Position.Z)).Magnitude < 0.3 then
			local top = cord.Position.Y + cord.Size.Y / 2
			cord.Size = Vector3.new(0.08, 0.4, 0.08)
			cord.CFrame = CFrame.new(cord.Position.X, top - 0.2, cord.Position.Z)
			cord.Material, cord.MaterialVariant, cord.Color = ROPE.m, "TLK_Burlap", ROPE.color
			local at = CFrame.new(cord.Position.X, top - 0.36 - 1.42 * k, cord.Position.Z) * yaw()
			put("Ham_Meat", at, larder, true, shade(LOOK.Ham_Meat.color, 0.85, 1.15), even(k))
			put("Ham_Bone", at, larder, false, nil, even(k))
			put("Ham_Rope", at, larder, false, nil, even(k))
			count("hams")
			break
		end
	end
	p:Destroy()
end
for i, p in parts(larder, "Sack") do
	local at = CFrame.new(p.Position.X, FLOOR, p.Position.Z) * yaw()
	local k = if i == 1 then 1 else 0.88
	put("Sack_Cloth", at, larder, true, shade(LINEN.color, 0.85, 1.05), even(k))
	put("Sack_Rope", at, larder, false, nil, even(k))
	p:Destroy()
	count("sacks")
end
for _, p in parts(larder, "Loaf") do
	if p:IsA("MeshPart") then
		continue
	end
	put("Loaf", CFrame.new(p.Position.X, -10.7, p.Position.Z) * CFrame.Angles(0, rad(24), 0), larder, true)
	p:Destroy()
end
for _, p in parts(larder, "Jar") do
	local tall = rng:NextNumber(0.86, 1.08)
	jar(CFrame.new(p.Position.X + rng:NextNumber(-0.1, 0.1), p.Position.Y - 0.55, p.Position.Z + rng:NextNumber(-0.4, 0.4)) * yaw(), tall, larder)
	p:Destroy()
end
local board = larder:FindFirstChild("TableTop")
if board and board:IsA("BasePart") and board.Transparency < 1 then
	drop(larder, { "TableLeg" })
	put("Trestle_Wood", CFrame.new(board.Position.X, FLOOR, board.Position.Z), larder, true, nil, Vector3.new(1.05, 1, 0.97))
	hide(board)
	count("tables")
end
for _, p in parts(crawl, "Straw") do
	put("Litter_Hay", CFrame.new(p.Position.X, FLOOR, p.Position.Z), crawl, true, nil, Vector3.new(0.66, 0.6, 0.8))
	p:Destroy()
end

-- torches: a stick on a rod. The castle's own, its brand's head where the flame stands
for _, room in { stair, larder, cistern } do
	for _, stick in parts(room, "Torch") do
		local bracket: BasePart?, flame: BasePart? = nil, nil
		for _, p in room:GetChildren() do
			if p:IsA("BasePart") then
				local d = (p.Position - stick.Position).Magnitude
				if p.Name == "Bracket" and d < 1.4 then
					bracket = p
				elseif p.Name == "Flame" and d < 1.8 then
					flame = p
				end
			end
		end
		if not (bracket and flame) then
			continue
		end
		local out = flame.Position - bracket.Position
		out = Vector3.new(out.X, 0, out.Z)
		out = if math.abs(out.X) > math.abs(out.Z) then Vector3.new(math.sign(out.X), 0, 0) else Vector3.new(0, 0, math.sign(out.Z))
		local where = RaycastParams.new()
		where.FilterDescendantsInstances = { stick, bracket, flame }
		local hit = workspace:Raycast(flame.Position, -out * 6, where)
		local wall = if hit then hit.Position else bracket.Position - out * 0.6
		local k = 0.85
		local base = flame.Position.Y - flame.Size.Y / 2
		local at = CFrame.lookAt(Vector3.new(wall.X, base + 0.14 - 1.55 * k, wall.Z), Vector3.new(wall.X, base + 0.14 - 1.55 * k, wall.Z) + out)
		put("Torch_Iron", at, room, false, nil, even(k))
		put("Torch_Brand", at, room, false, nil, even(k))
		local head = at * Vector3.new(0, 0, -1.6 * k)
		flame.CFrame += Vector3.new(head.X - flame.Position.X, 0, head.Z - flame.Position.Z)
		stick:Destroy()
		bracket:Destroy()
		count("torches")
	end
end

-- the lantern at the head of the stair: one of the castle's own posts
local lamp = stair:FindFirstChild("LanternPost")
if lamp and lamp:IsA("BasePart") then
	local source: Model? = nil
	for _, m in decorations:GetDescendants() do
		if m.Name == "LanternPost" and m:IsA("Model") and m:FindFirstChild("Post_Wood") and m:FindFirstChild("LampGlow") then
			source = m
			break
		end
	end
	if source then
		local from = (source:FindFirstChild("Post_Wood") :: BasePart).CFrame * kit.Post_Wood.own:Inverse()
		local new = source:Clone()
		local ground = Vector3.new(lamp.Position.X, 2, lamp.Position.Z)
		local to = CFrame.fromMatrix(ground, Vector3.new(0, 0, -1), Vector3.yAxis, Vector3.new(0, 0, -1):Cross(Vector3.yAxis))
		for _, p in new:GetDescendants() do
			if p:IsA("BasePart") then
				p.CFrame = to * from:ToObjectSpace(p.CFrame)
			end
		end
		new.Parent = stair
		drop(stair, { "Lantern", "LanternArm" })
		lamp:Destroy()
		count("lantern posts")
	end
end

for _, burrow in (cistern :: any).Burrows:GetChildren() do
	for i, p in parts(burrow, "Rubble") do
		if p:IsA("MeshPart") then
			continue
		end
		local new = put(("Rock_%d"):format(i % 3 + 1), p.CFrame, burrow, true, shade(c(104, 96, 84), 0.8, 1.1), p.Size * 1.2)
		new.Name = "Rubble" -- Trial/Cellar heaves them up and over
		p:Destroy()
		count("rubble")
	end
	local pit = burrow:FindFirstChild("Pit")
	if pit and pit:IsA("BasePart") then
		pit.Material, pit.MaterialVariant, pit.Color = M.Ground, "", c(46, 36, 28)
	end
end

-- somebody who had come for the chest
-- The water: black and still, with the stones standing in it. Glass scatters a torch over the whole face (it looked
-- like wet sand); a smooth, nearly black surface keeps only what stands behind it.
local function stillWater(p: BasePart)
	p.Material, p.MaterialVariant = M.SmoothPlastic, ""
	p.Color, p.Transparency, p.Reflectance = c(9, 12, 13), 0.12, 0.1
	p.CastShadow = false
end
-- the tombs are dry sand to the walls: round pads of water on it looked like holes, so there are none
for _, p in tombs:GetDescendants() do
	if p.Name == "Puddle" and p:IsA("BasePart") then
		p:Destroy()
	end
end
local pool = cistern:FindFirstChild("Pool")
if pool and pool:IsA("BasePart") then
	stillWater(pool)
end

local remains = cistern:FindFirstChild("Bones")
if remains and remains:IsA("BasePart") then
	local at = CFrame.new(remains.Position.X, -12.9, remains.Position.Z) * remains.CFrame.Rotation
	local source: { [string]: BasePart } = {}
	for _, p in props:GetChildren() do
		if p:IsA("MeshPart") and string.find(p.Name, "^Bone_%d$") and not source[p.Name] then
			source[p.Name] = p
		end
	end
	for i, l in {
		{ "Bone_1", -0.55, 0.25, 20 }, { "Bone_1", -0.35, -0.22, 8 }, { "Bone_3", 0.30, 0.34, 80 }, { "Bone_3", 0.48, -0.30, 104 }, { "Bone_2", 0.42, 0.02, 60 }, { "Bone_2", 0.66, 0.10, 95 },
	} :: { any } do
		local s = source[l[1]]
		if s then
			local p = s:Clone()
			p.CFrame = at * CFrame.new(l[2], 0.10, l[3]) * CFrame.Angles(rad(i * 7 % 9), rad(l[4]), 0)
			p.Parent = cistern
		end
	end
	remains:Destroy()
	local head = cistern:FindFirstChild("Skull")
	if head and head:IsA("Part") then
		skull(CFrame.new(head.Position.X, -12.56, head.Position.Z) * CFrame.Angles(rad(12), rad(150), rad(18)), 1, cistern)
		head:Destroy()
	end
end

--==========================================================================
-- The mine carts of area 5
--==========================================================================
for _, m in (decorations :: any).Area5:GetDescendants() do
	local floor = m:FindFirstChild("Floor")
	if m.Name ~= "MineCart" or not m:IsA("Model") or m:GetAttribute("Dressed") or not (floor and floor:IsA("BasePart")) then
		continue
	end
	local at = floor.CFrame * CFrame.new(0, -1.35, 0)
	local stands = at.UpVector.Y > 0.9
	put("Cart_Wood", at, m, true, shade(GREYWOOD.color, 0.8, 1))
	put("Cart_Iron", at, m, true)
	if stands then
		put("Cart_Load", at, m, false)
	else
		-- what was in it lies in front of its mouth
		local mouth = Vector3.new(at.UpVector.X, 0, at.UpVector.Z).Unit
		local along = mouth:Cross(Vector3.yAxis)
		for i = 1, 11 do
			local k = rng:NextNumber(0.35, 0.95)
			local p = at.Position + mouth * (2.9 + rng:NextNumber(0, 2.4)) + along * rng:NextNumber(-2.1, 2.1)
			put(("Rock_%d"):format(i % 3 + 1), CFrame.new(p.X, 2 + k * 0.28, p.Z) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), m, true, shade(c(122, 112, 98), 0.8, 1.1), even(k))
		end
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			if p.Name == "Floor" or p.Name == "Side" or p.Name == "End" then
				hide(p)
			elseif p.Name == "Axle" or p.Name == "Wheel" or p.Name == "Tyre" or p.Name == "Band" or p.Name == "Body" or string.find(p.Name, "^Ore") then
				p:Destroy()
			end
		end
	end
	m:SetAttribute("Dressed", true)
	count("carts")
end

--==========================================================================
-- The gold in the walls of the mine
--==========================================================================
do
	local mine = (decorations :: any).Area5.Mine :: Instance
	local veins = parts(mine, "GoldVein")
	-- tools/BuildWards: MINE_MOUTH, MINE_IN
	local mouth, inward = Vector3.new(-124, 0, -1170), Vector3.new(-1, 0, -1).Unit
	local across = inward:Cross(Vector3.yAxis)
	local rock = RaycastParams.new()
	rock.FilterType = Enum.RaycastFilterType.Include
	rock.FilterDescendantsInstances = { workspace.Terrain, mine }
	local QUARTZ, GOLD = c(104, 97, 87), c(156, 116, 48)
	if #veins > 0 and not veins[1]:GetAttribute("Dressed") then
		for i, vein in veins do
			-- one each side in turn, a man's reach apart; between the timbers, on the bare rock
			local side = if i % 2 == 0 then 1 else -1
			local along = 3.4 + math.floor((i - 1) / 2) * 3.5 + (if side > 0 then 1.6 else 0)
			local up = rng:NextNumber(4.7, 7.1)
			local hit: RaycastResult? = nil
			for _, step in { 0, 0.5, -0.5, 1, -1, 1.5, -1.5 } do
				local from = mouth + inward * (along + step) + Vector3.new(0, up, 0)
				local bare = true
				for _, wide in { -0.9, 0, 0.9 } do
					local h = workspace:Raycast(from + inward * wide, across * side * 8, rock)
					if not (h and h.Instance == workspace.Terrain) then
						bare = false
					elseif wide == 0 then
						hit = h
					end
				end
				if bare then
					break
				end
				hit = nil
			end
			if not hit then
				vein:Destroy()
				continue
			end
			-- -Z out of the wall; the seam runs a little uphill
			local at = CFrame.lookAt(hit.Position, hit.Position + hit.Normal) * CFrame.Angles(0, 0, rad(rng:NextNumber(-34, 34)))
			vein.Size = Vector3.new(2, 0.9, 0.6)
			vein.CFrame = at * CFrame.new(0, 0, -0.1)
			vein.CanCollide = false
			vein.Reflectance = 0
			hide(vein)
			local tint = shade(QUARTZ, 0.86, 1.08)
			-- a crooked line of lumps sunk in the rock (the ground is drawn up to a third of a stud before or behind where one touches it),
			-- and nuggets that sit in them, small: a thumb's end, a pea
			local x, dip = -1.25, rng:NextNumber(-0.1, 0.1)
			for j = 1, 7 do
				local wide, tall = rng:NextNumber(0.42, 0.74), rng:NextNumber(0.24, 0.42)
				dip = math.clamp(dip + rng:NextNumber(-0.14, 0.14), -0.22, 0.22)
				local lump = at * CFrame.new(x, dip, 0.14) * CFrame.Angles(0, 0, rng:NextNumber(-0.4, 0.4))
				local q = put(("Rock_%d"):format(j % 3 + 1), lump, vein, false, shade(tint, 0.88, 1.1), Vector3.new(wide, tall, 1.05))
				q.Name = "Quartz"
				q.CFrame += lump.Position - q.Position -- by its middle, not by the foot it was modelled on
				q.Material, q.MaterialVariant = M.Marble, ""
				for _ = 1, rng:NextInteger(1, 3) do
					local r, a = math.sqrt(rng:NextNumber()) * 0.8, rng:NextNumber(0, math.pi * 2)
					local gx, gy = math.cos(a) * r, math.sin(a) * r
					local k = rng:NextNumber(0.05, 0.12)
					local on = lump * Vector3.new(gx * wide / 2, gy * tall / 2, -0.47 * math.sqrt(1 - r * r))
					local g = put(("Rock_%d"):format(rng:NextInteger(1, 3)), CFrame.new(on) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)), vein, false, shade(GOLD, 0.8, 1.12), Vector3.new(k * 1.3, k, k))
					g.Name = "Gold"
					g.CFrame += on - g.Position
					g.Material, g.MaterialVariant = M.Metal, ""
				end
				x += wide * 0.74
			end
			vein:SetAttribute("Dressed", true)
			count("veins")
		end
	end
end

--==========================================================================
-- What is still a plain block: its grain, its iron
--==========================================================================
local function finishBlocks(root: Instance)
	for i, p in root:GetDescendants() do
		if i % 2000 == 0 then
			task.wait()
		end
		if not (p:IsA("Part") and p.Transparency < 1 and p.MaterialVariant == "") then
			continue
		end
		if p.Material == M.Metal or p.Material == M.CorrodedMetal then
			local _, _, v = p.Color:ToHSV()
			p.Material, p.MaterialVariant = M.Metal, "TLK_OldIron"
			p.Color = Color3.fromHSV(0.08, 0.10, math.clamp(v * 1.7, 0.34, 0.48))
			count("irons")
		elseif p.Material == M.WoodPlanks then
			p.MaterialVariant = "TLK_OldPlanks"
			p.Color = p.Color:Lerp(c(128, 106, 84), 0.5)
			count("woods")
		elseif p.Material == M.Wood then
			local s = p.Size
			if p.Shape == Enum.PartType.Cylinder or not (s.Y >= s.X and s.Y >= s.Z) then
				p.MaterialVariant = "TLK_OakBeam1"
				-- grain runs along X: one long in Z is turned a quarter in its own frame, the same box in the same place
				local inScript = p:FindFirstAncestor("Door") or p:FindFirstAncestor("Gate") or p:FindFirstAncestor("IronDoor") or #p:GetChildren() > 0
				if p.Shape == Enum.PartType.Block and s.Z > s.X and not inScript then
					local cf = p.CFrame
					p.Size = Vector3.new(s.Z, s.Y, s.X)
					p.CFrame = cf * CFrame.Angles(0, rad(90), 0)
				end
			else
				p.MaterialVariant = "TLK_OakBeam"
			end
			p.Color = p.Color:Lerp(c(124, 102, 80), 0.6)
			count("woods")
		end
	end
end
finishBlocks(tombs)
finishBlocks(cellar)

--==========================================================================
-- A paper on a table, for Trial/Read
--==========================================================================
local storeProps = (ServerStorage :: any).Assets.Props :: Instance
local oldLetter = storeProps:FindFirstChild("Letter")
if oldLetter then
	oldLetter:Destroy()
end
local letter = group(storeProps, "Letter")
for _, name in { "Letter_Page", "Letter_Ink", "Letter_Wax", "Letter_Ribbon" } do
	local p = put(name, CFrame.identity, letter, false)
	p.DoubleSided = true
end
letter.WorldPivot = CFrame.identity

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local words = {}
for what, k in n do
	table.insert(words, ("%s %d"):format(what, k))
end
table.sort(words)
local out = "[DressVault] " .. table.concat(words, ", ")
print(out)
return out
