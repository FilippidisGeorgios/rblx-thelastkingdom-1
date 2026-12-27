--[[
	BuildWorks.luau (2026-12-27)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(bundle.__Tools.BuildWorks.Source)()("kit" | "supper" | "ram" | "breach" | "home")
	       ("album" too: the old picture in its frame that each player finds for themselves, ServerStorage.Assets.AlbumKit)
	       (each part is safe to run again; "kit" once: it brings the models in and keeps them in ServerStorage.Assets.WorksKit)

	Sets down the works of the areas from the numbers of configs/Works:
	  supper   area 3: the supper bell and the four cauldrons of burning fat round it
	  ram      area 5: the ram on its wheels, and the timber gate it breaks
	  breach   area 8: the heap over the way out, and the siege engine turned to it
	  home     area 7: the child's bed, the carved horse and the candle in the house where the player was born
	The models are tools/blender/make_works.py. What moves is tagged TLK_Works and drawn by Client/Controllers/WorksController.

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local function fresh(module: Instance): any
	return require(module:Clone()) -- Studio keeps an old copy of a module it has seen
end
local cfg = fresh(ReplicatedStorage.Config.Works)
local V = Vector3.new
local M = Enum.Material
local rad = math.rad

local WORKS_ASSET = 88556652058199

type Look = { m: Enum.Material, color: Color3, v: string? }
local STONE: Look = { m = M.Slate, color = Color3.fromRGB(146, 131, 107) }
local WOOD: Look = { m = M.Wood, color = Color3.fromRGB(116, 98, 82), v = "TLK_OakBeam1" }
local POST: Look = { m = M.Wood, color = Color3.fromRGB(110, 92, 74), v = "TLK_OakBeam" }
local PALE: Look = { m = M.Wood, color = Color3.fromRGB(150, 122, 90), v = "TLK_OakBeam1" }
local IRON: Look = { m = M.Metal, color = Color3.fromRGB(112, 106, 100), v = "TLK_OldIron" }
local LINEN: Look = { m = M.Fabric, color = Color3.fromRGB(156, 142, 116), v = "TLK_Burlap" }

local PIECES: { [string]: Look } = {
	Gallows_Wood = POST, Gallows_Iron = IRON, Cauldron_Iron = { m = M.Metal, color = Color3.fromRGB(70, 66, 62), v = "TLK_OldIron" },
	PitStones_Stone = STONE, PitLogs_Wood = { m = M.Wood, color = Color3.fromRGB(58, 46, 38), v = "TLK_OakBeam" },
	BellPost_Wood = POST, SupperBell_Bronze = { m = M.Metal, color = Color3.fromRGB(128, 106, 72), v = "TLK_OldIron" }, BellRope_Hemp = LINEN,
	RamFrame_Wood = POST, RamRoof_Wood = WOOD, RamFrame_Iron = IRON, RamBeam_Wood = POST, RamBeam_Iron = IRON,
	RamWheel_Wood = WOOD, RamWheel_Iron = IRON, GateBoard_Wood = WOOD, GateBoard_Iron = IRON,
	Boulder_1 = STONE, Boulder_2 = STONE, Boulder_3 = STONE, Boulder_4 = STONE,
	ChildBed_Wood = WOOD, ChildBed_Linen = LINEN, ToyHorse_Wood = PALE, Lectern_Wood = WOOD,
	Book_Leather = { m = M.Leather, color = Color3.fromRGB(96, 60, 42) }, Book_Paper = { m = M.Fabric, color = Color3.fromRGB(222, 206, 170) },
}

local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Folder
end
local function store(): Folder
	return folder(folder(ServerStorage, "Assets"), "WorksKit")
end
local decorations = (workspace :: any).Gameplay.Battleground.Decorations

local function buildKit(): string
	local K = store()
	K:ClearAllChildren()
	local InsertService = game:GetService("InsertService")
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(WORKS_ASSET)
	end)
	local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(WORKS_ASSET)
	local function at(name: string): Vector3
		return (raw:FindFirstChild(name, true) :: BasePart).Position
	end
	local o = at("Tombs_M0")
	local x = (at("Tombs_MX") - o).Unit
	local y = at("Tombs_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	local n = 0
	for name, look in PIECES do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		assert(d, "BuildWorks: the asset has no " .. name)
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color = look.m, look.v or "", look.color
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p:SetAttribute("Own", frame:ToObjectSpace(d.CFrame))
		p.Parent = K
		n += 1
	end
	raw:Destroy()
	return "kit: " .. n .. " pieces"
end

-- a piece of the kit, its own origin and axes at `at`
local function piece(name: string, at: CFrame, parent: Instance): MeshPart
	local k = (store() :: any)[name] :: MeshPart
	local p = k:Clone()
	p:SetAttribute("Own", nil)
	p.CFrame = at * (k:GetAttribute("Own") :: CFrame)
	p.Parent = parent
	return p
end
local function group(name: string, pivot: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = pivot
	return m
end
-- an unseen body: what a thing is to someone who walks into it
local function body(parent: Instance, size: Vector3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name = "Body"
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Material = M.Wood
	p.Size = size
	p.CFrame = at
	p.Parent = parent
	return p
end
local function works(m: Model, kind: string)
	m:SetAttribute("Works", kind)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- few parts, and nobody may miss one of them
	CollectionService:AddTag(m, "TLK_Works")
end
local function emitter(parent: Instance, set: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	for k, v in set do
		(e :: any)[k] = v
	end
	e.Parent = parent
end
local function seq(...: number): NumberSequence
	local keys, list = {}, { ... }
	for i = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i + 1]))
	end
	return NumberSequence.new(keys)
end

--==========================================================================
-- 3: THE SUPPER BELL
--==========================================================================
local function supper(): string
	local S = cfg.Supper
	local area = decorations.Area3
	local old = area:FindFirstChild("Supper")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Supper"

	local foot = CFrame.new(S.Bell)
	local bell = group("Bell", foot)
	piece("BellPost_Wood", foot, bell)
	local swing = Instance.new("Folder")
	swing.Name = "Swing"
	swing.Parent = bell
	piece("SupperBell_Bronze", foot * CFrame.new(0, 7.7, 0), swing)
	piece("BellRope_Hemp", foot * CFrame.new(0, 5.6, 0), swing)
	for _, s in { -1, 1 } do
		body(bell, V(0.9, 9, 1), foot * CFrame.new(s * 2.4, 4.5, 0))
	end
	bell:SetAttribute("Axis", CFrame.new(0, 7.7, 0))
	bell:SetAttribute("RungAt", 0)
	works(bell, "bell")
	bell.WorldPivot = foot
	bell.Parent = root

	for i, spec in S.Cauldrons do
		local at = CFrame.lookAt(spec.at + spec.face * 3.2, spec.at + spec.face * 10)
		local m = group("Cauldron" .. i, at)
		piece("Gallows_Wood", at, m)
		piece("Gallows_Iron", at, m)
		local under = at * CFrame.new(0, 0, -2.6)
		piece("PitStones_Stone", under, m)
		piece("PitLogs_Wood", under * CFrame.Angles(0, i, 0), m)
		local pot = Instance.new("Folder")
		pot.Name = "Pot"
		pot.Parent = m
		piece("Cauldron_Iron", at * CFrame.new(0, 5.9, -2.6), pot)
		-- the fat, a hand below the rim: hot, it glows
		local fat = Instance.new("Part")
		fat.Name = "Fat"
		fat.Shape = Enum.PartType.Cylinder
		fat.Anchored = true
		fat.CanCollide, fat.CanQuery, fat.CanTouch, fat.CastShadow = false, false, false, false
		fat.Material = M.Neon
		fat.Color = Color3.fromRGB(196, 72, 14)
		fat.Size = V(0.1, 3.2, 3.2)
		fat.CFrame = at * CFrame.new(0, 5.94, -2.6) * CFrame.Angles(0, 0, rad(90))
		fat.Parent = pot
		emitter(fat, {
			Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 5, Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(1.6, 3),
			Size = seq(0, 0.7, 1, 2.6), Transparency = seq(0, 1, 0.25, 0.8, 1, 1), Color = ColorSequence.new(Color3.fromRGB(120, 92, 66)),
			EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(16, 16),
		})
		-- the fire under it
		local heat = Instance.new("Part")
		heat.Name = "Heat"
		heat.Anchored = true
		heat.CanCollide, heat.CanQuery, heat.CanTouch, heat.CastShadow = false, false, false, false
		heat.Transparency = 1
		heat.Size = V(2, 0.4, 2)
		heat.CFrame = under * CFrame.new(0, 0.9, 0)
		heat.Parent = m
		emitter(heat, {
			Texture = "rbxasset://textures/particles/fire_main.dds", Rate = 22, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(2, 4),
			Size = seq(0, 0.9, 0.4, 1.5, 1, 0.2), Transparency = seq(0, 0.4, 0.6, 0.55, 1, 1), LightEmission = 0.7,
			Color = ColorSequence.new(Color3.fromRGB(255, 176, 84), Color3.fromRGB(214, 62, 16)), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(12, 12),
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 146, 66)
		light.Range = 20
		light.Brightness = 2.3
		light.Shadows = false
		light.Parent = heat
		body(m, V(1, 10, 1), at * CFrame.new(0, 5, 3.2))
		body(m, V(5, 1, 5), under * CFrame.new(0, 0.3, 0))
		body(m, V(3.6, 2.6, 3.6), under * CFrame.new(0, 4.6, 0))
		m:SetAttribute("Axis", CFrame.new(0, 5.9, -2.6))
		m:SetAttribute("PulledAt", 0)
		m:SetAttribute("HotAt", 0)
		works(m, "cauldron")
		m.WorldPivot = at
		m.Parent = root
	end
	root.Parent = area

	-- the yard's own brazier stood in the west cauldron's fire
	local said = ""
	for _, d in area:GetDescendants() do
		if d.Name == "Brazier" and d:IsA("Model") and not d:IsDescendantOf(root) then
			local p = d:GetPivot().Position
			for _, spec in S.Cauldrons do
				local off = V(p.X - spec.at.X, 0, p.Z - spec.at.Z)
				local out = off:Dot(spec.face)
				if out > 0 and out < 26 and math.abs(off:Dot(spec.face:Cross(Vector3.yAxis))) < 9 then
					d:PivotTo(d:GetPivot() + spec.face:Cross(Vector3.yAxis) * 15)
					said ..= (" brazier moved from %.0f,%.0f"):format(p.X, p.Z)
				end
			end
		end
	end
	return "supper: a bell, " .. #S.Cauldrons .. " cauldrons" .. said
end

--==========================================================================
-- 5: THE RAM AND THE TIMBER GATE
--==========================================================================
local function ram(): string
	local R = cfg.Ram
	local area = decorations.Area5
	for _, name in { "Ram", "TimberGate" } do
		local old = area:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local at = CFrame.lookAt(R.Way[1], R.Way[2])
	local m = group("Ram", at)
	for _, name in { "RamFrame_Wood", "RamRoof_Wood", "RamFrame_Iron" } do
		piece(name, at, m)
	end
	-- its first piece carries the sound of the wheels
	local beam = Instance.new("Folder")
	beam.Name = "Beam"
	beam.Parent = m
	piece("RamBeam_Wood", at, beam)
	piece("RamBeam_Iron", at, beam)
	local n = 0
	for _, x in { -3.75, 3.75 } do
		for _, z in { -5.2, 5.2 } do
			n += 1
			local axle = at * CFrame.new(x, 1.55, z)
			local w = group("Wheel" .. n, axle)
			local turn = axle * CFrame.Angles(n * 0.7, 0, 0)
			piece("RamWheel_Wood", turn, w)
			piece("RamWheel_Iron", turn, w)
			w.WorldPivot = axle
			w.Parent = m
		end
	end
	-- nobody walks through it: two long sides and its beam
	for _, s in { -1, 1 } do
		body(m, V(1.6, 5.4, 17), at * CFrame.new(s * 3.8, 2.9, 0))
	end
	body(m, V(2, 2.2, 17), at * CFrame.new(0, 4.4, 0))
	for k, v in { Gone = 0, Pace = 0, GoneAt = 0, SwungAt = 0 } do
		m:SetAttribute(k, v)
	end
	works(m, "ram")
	m.WorldPivot = at
	m.Parent = area

	-- the gate: eight boards the whole width of the way out, their iron toward the yard
	local mid = CFrame.new(153, 2, -1224)
	local g = group("TimberGate", mid)
	for i = 1, 8 do
		local foot = mid * CFrame.new((i - 4.5) * 5.72, 0, 0)
		local b = group("Board" .. i, foot)
		local faced = foot * CFrame.Angles(0, math.pi, 0)
		piece("GateBoard_Wood", faced, b)
		piece("GateBoard_Iron", faced, b)
		body(b, V(5.7, 27, 1), foot * CFrame.new(0, 13.5, 0))
		b.WorldPivot = foot
		b.Parent = g
	end
	g:SetAttribute("Blows", 0)
	g:SetAttribute("BlowAt", 0)
	works(g, "gate")
	g.WorldPivot = mid
	g.Parent = area
	return "ram: at " .. tostring(at.Position) .. ", a gate of 8 boards"
end

--==========================================================================
-- 7: HOME
--==========================================================================
-- (needs the bundle's tools in _G.B: tools/PoseBody)
local function home(): string
	local H = cfg.Home
	local area = decorations.Area7
	local old = area:FindFirstChild("Home")
	if old then
		old:Destroy()
	end
	local assets = ServerStorage:FindFirstChild("Assets") :: Instance
	local grown = area.WidowsHouse:FindFirstChild("Bed") -- the bed that stood there gives its place to the child's
	if grown then
		grown.Name = "WidowsBed"
		grown.Parent = folder(assets, "Retired")
	end
	local f = Instance.new("Model")
	f.Name = "Home"
	f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	-- she stands at the back window with her hands before her, her head a little down
	local people = assets:FindFirstChild("Undead") :: Instance
	local who = (people:FindFirstChild("living_mother") or people:FindFirstChild("living_woman")) :: Model
	local m = who:Clone()
	m.Name = "Mother"
	local pose = (loadstring :: any)((_G :: any).B.PoseBody.Source)()
	pose(m, CFrame.new(H.Mother), {
		Waist = { 3, 0, 1 },
		Neck = { -13, 9, 3 },
		RightShoulder = { 22, 16, 4 },
		RightElbow = { 66, 0, 0 },
		LeftShoulder = { 20, -18, -4 },
		LeftElbow = { 70, 0, 0 },
		RightHip = { 1, 0, 1 },
		LeftHip = { -2, 0, -1 },
	})
	for _, d in m:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("Humanoid") or d:IsA("AnimationConstraint") or d:IsA("BallSocketConstraint") or d:IsA("NoCollisionConstraint") then
			d:Destroy()
		end
	end
	for k in m:GetAttributes() do
		m:SetAttribute(k, nil)
	end
	m:SetAttribute("GoneAt", 0)
	m:SetAttribute("Sings", false)
	works(m, "mother")
	m.Parent = f

	-- the child's bed, and on it the horse
	local at = CFrame.new(H.Bed) * CFrame.Angles(0, math.pi, 0)
	local bed = group("ChildBed", at)
	piece("ChildBed_Wood", at, bed)
	piece("ChildBed_Linen", at, bed)
	body(bed, V(3.5, 2, 6), at * CFrame.new(0, 1, 0))
	bed.Parent = f
	local horseAt = at * CFrame.new(0.25, 1.92, 0.6) * CFrame.Angles(0, math.rad(62), math.rad(-4))
	local horse = group("Horse", horseAt)
	piece("ToyHorse_Wood", horseAt, horse).CanCollide = false
	horse.Parent = f

	-- the light in the window
	local candle = ((assets:FindFirstChild("TombKit") :: Instance):FindFirstChild("Candle") :: Model):Clone()
	candle.Name = "WindowCandle"
	local box, size = candle:GetBoundingBox()
	candle:PivotTo(CFrame.new(H.Candle + Vector3.new(0, size.Y / 2, 0)) * box:ToObjectSpace(candle:GetPivot()))
	local light = candle:FindFirstChildWhichIsA("PointLight", true)
	if light then
		light.Range, light.Brightness = 15, 0.4 -- a small light: the walls are pale and near
		light.Color = Color3.fromRGB(255, 176, 98)
	end
	candle.Parent = f
	f.Parent = area
	return "home: " .. who.Name .. " at the window, a bed, a horse, a candle"
end

--==========================================================================
-- 8: THE BREACH
--==========================================================================
--[[
	The heap: three layers of boulders over the way out, one on the other, leaning back to the wall. Each stone knows which blow
	throws it (`Blow`: 1 the top, 3 the ground); the few at the two sides (0) stay where they are. An unseen body for each layer
	stops whoever climbs; the server takes it away with its stones.
]]
local function breach(): string
	local B = cfg.Breach
	local area = decorations.Area8
	local old = area:FindFirstChild("Breach")
	if old then
		old:Destroy()
	end
	local loose = area:FindFirstChild("PassageRubble") -- the few stones that lay there before: they would lie in the heap
	if loose then
		loose.Parent = folder(ServerStorage:FindFirstChild("Assets") :: Instance, "Retired")
	end
	local H = B.Heap
	local base = CFrame.new(H.Middle) -- -Z goes out of the yard
	local m = group("Breach", base)
	local dice = Random.new(8)
	local n = 0
	local function stone(at: Vector3, size: number, blow: number)
		local p = piece("Boulder_" .. dice:NextInteger(1, 4), CFrame.new(), m)
		local big = math.max(p.Size.X, p.Size.Y, p.Size.Z)
		p.Size = p.Size * (size / big)
		p.CFrame = base * CFrame.new(at) * CFrame.Angles(dice:NextNumber(0, 6), dice:NextNumber(0, 6), dice:NextNumber(0, 6))
		p.CanCollide, p.CanTouch = false, false
		p.CanQuery = false
		p:SetAttribute("Blow", blow)
		n += 1
	end
	local step = 5.0
	local high = { { 0, 8.4, 3 }, { 8.4, 16.6, 2 }, { 16.6, H.High, 1 } } -- from, to, blow
	for _, layer in high do
		local from, to, blow = layer[1], layer[2], layer[3]
		-- how far it comes out into the yard: the ground layer the farthest
		local deep = H.Deep * (1 - from / H.High * 0.82)
		for y = from + 1.9, to - 0.4, 3.9 do
			local out = H.Deep * (1 - y / H.High * 0.86)
			for x = -H.Wide / 2 + 2, H.Wide / 2 - 2, step do
				for z = 1, math.max(1, out), step do
					-- only what can be seen: the face, the top of a layer, and one row behind it
					local inside = z < out - step * 1.6 and y < to - 4.2
					if not inside then
						local side = math.abs(x) > H.Wide / 2 - 5 and blow == 3 and y < 4
						stone(Vector3.new(x + dice:NextNumber(-1.5, 1.5), y + dice:NextNumber(-0.7, 0.9), z + dice:NextNumber(-1.4, 1.4)), dice:NextNumber(5.4, 8.2), if side then 0 else blow)
					end
				end
			end
		end
		local b = body(m, V(H.Wide, to - from, deep), base * CFrame.new(0, (from + to) / 2, deep / 2))
		b.Material = M.Slate
		b:SetAttribute("Body", blow)
	end
	m:SetAttribute("Blows", 0)
	m:SetAttribute("BlowAt", 0)
	works(m, "heap")
	m.WorldPivot = base
	m.Parent = area

	-- the engine, turned to it
	local engine = area.Camp:FindFirstChild("Mangonel") :: Model
	local aim = B.At[2]
	-- (it throws along its own +Z)
	engine:PivotTo(CFrame.lookAt(B.Engine, V(aim.X, B.Engine.Y, aim.Z)) * CFrame.Angles(0, math.pi, 0))
	return "breach: " .. n .. " stones, the engine at " .. tostring(B.Engine)
end

--==========================================================================
-- THE OLD PICTURE (World/AlbumService hands it to the clients, Client/Controllers/AlbumController sets it down)
--==========================================================================
--[[
	Zero at the ground under its middle, its face toward -Z: the frame of tools/blender/make_frame.py, the print in it (the
	client writes which one), and a candle beside it with a small light, so that it is seen from across a room.
]]
local FRAME_ASSET = 111623135868200
local function album(): string
	local assets = folder(ServerStorage, "Assets")
	local old = assets:FindFirstChild("AlbumKit")
	if old then
		old:Destroy()
	end
	local raw = game:GetService("InsertService"):LoadAsset(FRAME_ASSET)
	local wood = raw:FindFirstChild("Frame_Wood", true) :: BasePart
	local back = raw:FindFirstChild("Frame_Back", true) :: BasePart
	-- (the importer turns a model about: where its leg is says which way it looks)
	local turned = back.Position.Z > wood.Position.Z
	local function put(d: BasePart, middle: Vector3): BasePart
		local p = d:Clone()
		p:ClearAllChildren()
		p.CFrame = CFrame.new(middle) * CFrame.Angles(0, if turned then math.pi else 0, 0) * d.CFrame.Rotation
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		return p
	end
	local m = Instance.new("Model")
	m.Name = "Picture"
	m.WorldPivot = CFrame.new()
	local w = put(wood, V(0, 0.5461, 0.3231))
	w.Material, w.MaterialVariant, w.Color = PALE.m, PALE.v :: string, Color3.fromRGB(122, 92, 64)
	w.Parent = m
	local b = put(back, V(0, 0.5386, 0.17))
	b.Material, b.Color = M.Wood, Color3.fromRGB(60, 46, 34)
	b.Parent = m
	local card = Instance.new("Part")
	card.Name = "Card"
	card.Size = V(1.15, 0.8625, 0.012)
	card.Material, card.Color = M.Fabric, Color3.fromRGB(214, 196, 158)
	card.Anchored, card.CanCollide, card.CanQuery, card.CanTouch = true, false, false, false
	card.CFrame = CFrame.new(0, 0.5433, 0.142) * CFrame.Angles(rad(15), 0, 0)
	local print = Instance.new("Decal")
	print.Name = "Print"
	print.Face = Enum.NormalId.Front
	print.Parent = card
	card.Parent = m
	local candle = ((assets:FindFirstChild("TombKit") :: Instance):FindFirstChild("Candle") :: Model):Clone()
	candle.Name = "Candle"
	local box, size = candle:GetBoundingBox()
	candle:PivotTo(CFrame.new(1.0, size.Y / 2, -0.34) * box:ToObjectSpace(candle:GetPivot()))
	local light = candle:FindFirstChildWhichIsA("PointLight", true)
	if light then
		light.Range, light.Brightness = 9, 0.35 -- (it often stands an arm's length from a pale wall)
		light.Shadows = false
	end
	candle.Parent = m
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
			d.CastShadow = false
		end
	end
	raw:Destroy()
	local kit = folder(assets, "AlbumKit")
	m.Parent = kit
	return "album: the picture, turned " .. tostring(turned)
end

return function(what: string): string
	if what == "kit" then
		return buildKit()
	elseif what == "supper" then
		return supper()
	elseif what == "ram" then
		return ram()
	elseif what == "home" then
		return home()
	elseif what == "breach" then
		return breach()
	elseif what == "album" then
		return album()
	end
	return "?"
end
