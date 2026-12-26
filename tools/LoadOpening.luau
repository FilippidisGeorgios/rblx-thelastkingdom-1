--!strict
--[[
	LoadOpening.luau (2026-12-25)

	WHERE  the lobby place (The Last Kingdom / Kingdom Hub), Edit mode, after LoadLobbyKit and PlacePeople.
	RUN    from a bundle:  loadstring(bundle.__Tools.LoadOpening.Source)()      (safe to run again: made afresh)

	Fills ServerStorage.Assets.Opening (Rojo does not own it) with the stage of the opening scene (docs/systems/Opening.md).
	Server/Hub/OpeningService hands a copy of it to a player who joins for the first time, and to nobody else:

	  Castle, Land   our castle and its ground, only what the camera sees (tools/PackOpening, made in the Forgotten Lands)
	  Dead           the dead (tools/PackOpeningDead: one skin each, nothing in their hands), and living_king, the King as he was
	  Folk           three of the lobby's guards (a spear, a sword, a bow), with what a hand needs to hold them
	  Kit            wheat, the mountains, a crow (tools/blender/make_opening.py)
	  Deep           the room under the castle, its pivot the middle of the well's mouth on the floor

	Everything of the stage stands in the castle's own coordinates; configs/Opening says where in the world that is.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local PACK = 102518642989192 -- tools/PackOpening
local KING = 71694091394930 -- tools/PackOpeningDead("upload", { "living_king" }): one skin, a crown, no cloak
local DEAD = 88265019115247 -- tools/PackOpeningDead: the dead of one skin, in the place of the older ones
local MODELS = 74436534669251 -- tools/blender/make_opening.py, assets/Models/opening/opening.glb

assert(workspace:FindFirstChild("Lobby"), "LoadOpening: no workspace.Lobby - is this the lobby place?")
local recording = ChangeHistoryService:TryBeginRecording("LoadOpening")

local M = Enum.Material
local rgb = Color3.fromRGB

-- the castle's surfaces that the lobby does not have yet
local function variant(name: string, from: string, studs: number)
	if MaterialService:FindFirstChild(name) then
		return
	end
	local mv = (MaterialService:FindFirstChild(from) :: MaterialVariant):Clone()
	mv.Name = name
	mv.StudsPerTile = studs
	mv.Parent = MaterialService
end
variant("TLK_Shingles1", "TLK_Shingles", 4.7)
variant("TLK_Shingles2", "TLK_Shingles", 5.4)
variant("TLK_Shingles3", "TLK_Shingles", 5.8)
variant("TLK_OakBeam2", "TLK_OakBeam", 5.7)
variant("TLK_OakBeam3", "TLK_OakBeam1", 5.7)

local assets = ServerStorage:FindFirstChild("Assets") :: Instance
local old = assets:FindFirstChild("Opening")
if old then
	old:Destroy()
end
local opening = Instance.new("Folder")
opening.Name = "Opening"

--==========================================================================
-- the castle, the land, the dead
--==========================================================================
local raw = InsertService:LoadAsset(PACK)
local pack = raw:FindFirstChild("OpeningPack", true) :: Instance
for _, name in { "Castle", "Land", "Dead" } do
	(pack:FindFirstChild(name) :: Instance).Parent = opening
end
raw:Destroy()
do
	local graves = opening:FindFirstChild("Dead") :: Instance
	graves:ClearAllChildren() -- (the older bodies, made of many pieces, that came with the castle)
	for _, id in { DEAD, KING } do
		local packed = InsertService:LoadAsset(id)
		for _, m in (packed:FindFirstChild("OpeningDead", true) :: Instance):GetChildren() do
			m.Parent = graves
		end
		packed:Destroy()
	end
end
for _, d in opening:GetDescendants() do
	if d:IsA("BasePart") and d.MaterialVariant ~= "" and not MaterialService:FindFirstChild(d.MaterialVariant) then
		warn("LoadOpening: no surface " .. d.MaterialVariant)
		d.MaterialVariant = ""
	end
end

--==========================================================================
-- our own models
--==========================================================================
type Look = { m: Enum.Material, color: Color3, v: string? }
local STONE: Look = { m = M.Slate, color = rgb(92, 92, 98) }
local LOOKS: { [string]: Look } = {
	Wheat_1 = { m = M.Fabric, color = rgb(214, 172, 98) },
	Wheat_2 = { m = M.Fabric, color = rgb(198, 154, 84) },
	Ridge = { m = M.Rock, color = rgb(112, 104, 102) },
	Bird_Body = { m = M.Fabric, color = rgb(22, 21, 24) },
	Bird_Wing = { m = M.Fabric, color = rgb(22, 21, 24) },
	Deep_Wall = STONE,
	Deep_Back = { m = M.Slate, color = rgb(24, 24, 28) },
	Deep_Dome = { m = M.Slate, color = rgb(70, 70, 76) },
	Deep_Pillar = { m = M.Slate, color = rgb(100, 100, 106) },
	Deep_Rib = { m = M.Slate, color = rgb(96, 96, 102) },
	Deep_Floor = { m = M.Slate, color = rgb(78, 78, 84) },
	Deep_Step = { m = M.Slate, color = rgb(88, 88, 94) },
	Deep_Rim = { m = M.Slate, color = rgb(96, 96, 102) },
	Deep_Shaft = { m = M.Slate, color = rgb(86, 88, 94) },
	Deep_Lid = { m = M.Slate, color = rgb(94, 94, 100) },
	Deep_Rune = { m = M.Neon, color = rgb(150, 206, 224) },
	Deep_Chain = { m = M.Metal, color = rgb(70, 64, 60), v = "TLK_OldIron" },
}
local models = InsertService:LoadAsset(MODELS)
local function marker(name: string): Vector3
	return (models:FindFirstChild("Opening" .. name, true) :: BasePart).Position
end
-- the frame the models were built in (the importer turns a glTF half a turn)
local o = marker("_M0")
local x = (marker("_MX") - o).Unit
local y = marker("_MY") - o
y = (y - x * y:Dot(x)).Unit
local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
-- The mountains are longer than a part may be (2048), so the importer made EVERYTHING smaller to fit them: the markers
-- were built one stud apart, and say by how much. The mountains stay as they came; the rest gets its size back.
local grown = 1 / (marker("_MX") - o).Magnitude

local pieces: { [string]: MeshPart } = {}
for name, l in LOOKS do
	local found = models:FindFirstChild(name, true)
	local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
	if not d then
		warn("LoadOpening: no " .. name)
		continue
	end
	local p = d:Clone()
	p:ClearAllChildren()
	p.Name = name
	p.TextureID = ""
	p.Material, p.MaterialVariant, p.Color = l.m, l.v or "", l.color
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	-- its own origin is where it was built round
	p.CFrame = frame:ToObjectSpace(d.CFrame)
	if name ~= "Ridge" then
		p.Size *= grown
		p.CFrame = p.CFrame.Rotation + p.CFrame.Position * grown
	end
	p.PivotOffset = p.CFrame:Inverse()
	pieces[name] = p
end
models:Destroy()

local function model(name: string, parent: Instance, names: { string }): Model
	local m = Instance.new("Model")
	m.Name = name
	for _, n in names do
		pieces[n].Parent = m
	end
	m.WorldPivot = CFrame.new()
	m.Parent = parent
	return m
end
local kit = Instance.new("Folder")
kit.Name = "Kit"
kit.Parent = opening
for _, n in { "Wheat_1", "Wheat_2", "Ridge", "Bird_Body", "Bird_Wing" } do
	pieces[n].Parent = kit
end
pieces.Deep_Rune.CastShadow = false
pieces.Ridge.CastShadow = false
local deep = {}
for name in LOOKS do
	if string.sub(name, 1, 5) == "Deep_" then
		table.insert(deep, name)
	end
end
model("Deep", opening, deep)

--==========================================================================
-- two of the lobby's guards, as they stand there (tools/PlacePeople has put the tools in their hands), and a swordsman who
-- stands nowhere (the watchman of the square: the developer wanted nobody idle there)
--==========================================================================
local folk = Instance.new("Folder")
folk.Name = "Folk"
folk.Parent = opening
local function hire(name: string, m: Instance)
	local c = m:Clone() :: Model
	for _, tag in c:GetTags() do
		c:RemoveTag(tag)
	end
	for _, d in c:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	c.Name = name
	c:PivotTo(CFrame.new(0, 2.5, 0))
	c.Parent = folk
end
for name, work in { spear = "guard", bow = "archer" } do
	for _, m in CollectionService:GetTagged("TLK_Folk") do
		if m:IsDescendantOf(workspace) and m:GetAttribute("Work") == work then
			hire(name, m)
			break
		end
	end
end
hire("sword", (assets :: any).LobbyFolk.watchman)

for _, d in opening:GetDescendants() do
	if d:IsA("Model") then
		d.ModelStreamingMode = Enum.ModelStreamingMode.Default
	end
end
opening:SetAttribute("Count", #opening:GetDescendants())
opening.Parent = assets
-- to see the scene in Studio at every Play: tick this attribute of Workspace (it is only read in Studio)
if workspace:GetAttribute("PlayOpening") == nil then
	workspace:SetAttribute("PlayOpening", false)
end
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local report = {}
for _, c in opening:GetChildren() do
	table.insert(report, c.Name .. " " .. #c:GetDescendants())
end
table.insert(report, ("models x%.3f"):format(grown))
print("LoadOpening: " .. table.concat(report, ", "))
return table.concat(report, ", ")
