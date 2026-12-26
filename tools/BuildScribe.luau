--!strict
--[[
	BuildScribe.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.BuildScribe.Source)()      (safe to run again)
	       after tools/BuildKeepInterior (which deletes the whole Interior) and after tools/zombie/Kit.dress.

	THE SCRIBE'S CORNER, area 9. Was: a table of blocks as high as his chest, with him in front of it and his back to it.
	Now, from modelled meshes (tools/blender/make_scribe.py, asset scribe_v1): a writing desk with pointed arches on the side
	the party sees, a sloped board, an open book, ink, candles run down over each other, scrolls; behind him three bays of
	shelves on the bare wall between the windows; the chest of three drawers with the star, under the east window; and what
	forty years of writing leave on a floor. He stands BEHIND the desk and looks at whoever comes up the hall.

	What the game reads by name in Interior.Desk (Trial/Scribe, Shared/Anim/ScribeMotion):
	  ScribeAt    where he stands              DeskFrame  the desk's own space: X to his right, +Z toward him
	  PageRight   the page he writes on        PageLeft   the page before it      InkAt  the ink, in the pot

	AND WHAT HE WEARS (make_worn.py, asset scribe_worn_v2), put on ServerStorage.Assets.Undead.undead_scribe: a wool cap and
	riveted spectacles on his head, the quill in his writing hand (attachment QuillTip at its tip), the key in the other
	(unseen until he holds it out). The satchel, its strap and the ink patches of cardboard are gone: he is at his desk.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local DESK_ASSET, WORN_ASSET = 76595423389211, 127001811414255

local interior = (workspace :: any).Gameplay.Battleground.Decorations.Area9.Keep.Interior :: Model
local FLOOR, BACK = 20, -2211.9
local DESK = CFrame.new(0, FLOOR, -2205) * CFrame.Angles(0, math.pi, 0) -- the models' front is -Z, the party comes from +Z

local M = Enum.Material
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local OAK, OAK_DARK, PAPER, PAPER_OLD = c(112, 84, 60), c(88, 66, 49), c(112, 98, 77), c(98, 84, 64)

type Look = { m: Enum.Material, color: Color3, v: string?, r: number? }
local LOOK: { [string]: Look } = {
	Desk_Wood = { m = M.Wood, color = OAK, v = "TLK_OakBeam1" },
	Desk_Iron = { m = M.Metal, color = c(120, 112, 106), v = "TLK_OldIron" },
	Book_Cover = { m = M.Leather, color = c(74, 46, 34) },
	Book_Pages = { m = M.Plaster, color = c(124, 110, 88), v = "TLK_Parchment" },
	Book_Ribbon = { m = M.Fabric, color = c(92, 34, 40) },
	Ink_Pot = { m = M.Concrete, color = c(78, 62, 52) },
	Ink_Black = { m = M.Glass, color = c(12, 10, 14), r = 0.12 },
	Candle_Wax = { m = M.SmoothPlastic, color = c(108, 95, 73) },
	Candle_Iron = { m = M.Metal, color = c(110, 104, 98), v = "TLK_OldIron" },
	Paper_Desk = { m = M.Plaster, color = PAPER, v = "TLK_Parchment" },
	Paper_Floor = { m = M.Plaster, color = PAPER, v = "TLK_Parchment" },
	Paper_Stack1 = { m = M.Plaster, color = PAPER_OLD, v = "TLK_Parchment" },
	Paper_Stack2 = { m = M.Plaster, color = PAPER, v = "TLK_Parchment" },
	Paper_Stack3 = { m = M.Plaster, color = PAPER_OLD, v = "TLK_Parchment" },
	Scroll_Heap = { m = M.Plaster, color = PAPER, v = "TLK_Parchment" },
	Shelf_Wood = { m = M.Wood, color = OAK_DARK, v = "TLK_OakBeam" },
	Shelf_Rolls = { m = M.Plaster, color = PAPER_OLD, v = "TLK_Parchment" },
	Shelf_Books = { m = M.Leather, color = c(66, 44, 35) },
	Chest_Wood = { m = M.Wood, color = OAK, v = "TLK_OakBeam1" },
	Chest_Iron = { m = M.Metal, color = c(150, 140, 128), v = "TLK_OldIron" },
	Stool_Wood = { m = M.Wood, color = OAK, v = "TLK_OakBeam" },
	Quill = { m = M.SmoothPlastic, color = c(82, 75, 64) },
	Key = { m = M.Metal, color = c(120, 112, 104), v = "TLK_OldIron" },
	Worn_Cap = { m = M.Fabric, color = c(64, 62, 70), v = "TLK_OldWool" },
	Worn_Specs = { m = M.SmoothPlastic, color = c(58, 44, 32), r = 0.03 },
	Worn_Glass = { m = M.Glass, color = c(190, 200, 196), r = 0.10 },
}

local function newest(asset: number): Instance
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(asset)
	end)
	return if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(asset)
end

-- the frame the models were built in, from their three markers
local function frameOf(raw: Instance, stem: string): CFrame
	local o = (raw:FindFirstChild(stem .. "_M0", true) :: BasePart).Position
	local x = ((raw:FindFirstChild(stem .. "_MX", true) :: BasePart).Position - o).Unit
	local y = (raw:FindFirstChild(stem .. "_MY", true) :: BasePart).Position - o
	y = (y - x * y:Dot(x)).Unit
	return CFrame.fromMatrix(o, x, y, x:Cross(y))
end

local recording = ChangeHistoryService:TryBeginRecording("BuildScribe")
local raw, worn = newest(DESK_ASSET), newest(WORN_ASSET)
local rawAt, wornAt = frameOf(raw, "Props"), frameOf(worn, "Worn")

local function piece(from: Instance, frame: CFrame, name: string): (MeshPart, CFrame)
	local found = from:FindFirstChild(name, true) :: Instance
	local d = (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart
	local p = d:Clone()
	p:ClearAllChildren()
	local l = LOOK[name]
	p.Name = name
	p.TextureID = ""
	p.Material, p.MaterialVariant, p.Color, p.Reflectance = l.m, l.v or "", l.color, l.r or 0
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = true
	return p, frame:ToObjectSpace(d.CFrame)
end

--==========================================================================
-- the corner
--==========================================================================
local old = interior:FindFirstChild("Desk")
if old then
	old:Destroy()
end
local desk = Instance.new("Model")
desk.Name = "Desk"

local function put(name: string, at: CFrame, tone: number?): MeshPart
	local p, own = piece(raw, rawAt, name)
	p.CFrame = at * own
	p.Anchored = true
	p.RenderFidelity = Enum.RenderFidelity.Precise -- one corner of one hall: its rolls and candles stay round
	if tone then
		p.Color = Color3.new(p.Color.R * tone, p.Color.G * tone, p.Color.B * tone)
	end
	p.Parent = desk
	return p
end

local function mark(name: string, size: Vector3, at: CFrame, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Anchored = true
	p.Transparency = 1
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = desk
	return p
end

for _, name in { "Desk_Wood", "Desk_Iron", "Book_Cover", "Book_Pages", "Book_Ribbon", "Candle_Wax", "Candle_Iron", "Paper_Desk" } do
	put(name, DESK)
end
-- the ink, close by the book: an arm is an arm long (2026-12-26: the scribe of one skin has a man's arms)
local INK_NEARER = 0.42
for _, name in { "Ink_Pot", "Ink_Black" } do
	put(name, DESK * CFrame.new(-INK_NEARER, 0, 0))
end
put("Scroll_Heap", DESK * CFrame.new(2.95, 2.95, -0.2) * CFrame.Angles(0, 0.1, 0))
put("Stool_Wood", DESK * CFrame.new(2.55, 0, 2.75) * CFrame.Angles(0, 0.7, 0))
put("Paper_Stack1", DESK * CFrame.new(-4.55, 0, 0.7) * CFrame.Angles(0, 0.3, 0))
put("Paper_Stack2", DESK * CFrame.new(-4.85, 0, -1.0) * CFrame.Angles(0, -0.4, 0))
put("Paper_Stack3", DESK * CFrame.new(4.55, 0, -0.9) * CFrame.Angles(0, 0.5, 0))
put("Paper_Stack2", DESK * CFrame.new(5.2, 0, 5.4) * CFrame.Angles(0, 1.2, 0), 0.92)
put("Paper_Stack1", DESK * CFrame.new(6.7, 0, 5.7) * CFrame.Angles(0, 2.2, 0), 1.06)
put("Paper_Stack3", DESK * CFrame.new(5.9, 0, 4.1) * CFrame.Angles(0, 2.9, 0))
put("Paper_Floor", DESK * CFrame.new(0.2, 0.01, 3.4) * CFrame.Angles(0, 0.15, 0))
put("Paper_Floor", DESK * CFrame.new(-0.4, 0.01, -3.0) * CFrame.Angles(0, 3.3, 0), 0.95)

-- shelves on the bare wall between the windows (their middles are at x = +-5.67 and +-17)
local BEHIND = CFrame.Angles(0, math.pi, 0)
for i, x in { 0, -11.35, 11.35 } do
	local at = CFrame.new(x, FLOOR, BACK + 0.74) * BEHIND
	for _, name in { "Shelf_Wood", "Shelf_Rolls", "Shelf_Books" } do
		put(name, at, ({ 1, 0.93, 1.05 })[i])
	end
	mark("ShelfBody", Vector3.new(5.1, 12, 1.5), at * CFrame.new(0, 6, 0), true)
end
-- the chest with the star, under the east window
local CHEST = CFrame.new(5.75, FLOOR, BACK + 0.86) * BEHIND * CFrame.Angles(0, 0.06, 0)
put("Chest_Wood", CHEST)
put("Chest_Iron", CHEST)
mark("ChestBody", Vector3.new(2.3, 3.1, 1.7), CHEST * CFrame.new(0, 1.55, 0), true)
mark("DeskBody", Vector3.new(7.2, 3.0, 2.9), DESK * CFrame.new(0, 1.5, 0), true)

-- the flames: one light for the three of them
local WICKS = { Vector3.new(-2.92, 4.02, 0.42), Vector3.new(-3.18, 3.66, -0.10), Vector3.new(-2.74, 3.44, -0.42) }
for i, w in WICKS do
	local f = Instance.new("Part")
	f.Name = "CandleFlame"
	f.Shape = Enum.PartType.Ball
	f.Size = Vector3.new(0.1, 0.1, 0.1)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(0.85, if i == 1 then 2.7 else 2.2, 0.85)
	mesh.Parent = f
	f.CFrame = DESK * CFrame.new(w + Vector3.new(0.01, 0.13, 0))
	f.Color = c(255, 196, 104)
	f.Material = M.Neon
	f.Anchored = true
	f.CanCollide, f.CanQuery, f.CanTouch, f.CastShadow = false, false, false, false
	f.Parent = desk
	if i == 1 then
		local l = Instance.new("PointLight")
		l.Color = c(255, 198, 134)
		l.Brightness = 0.7 -- it stands an arm from his face: brighter, and he is white
		l.Range = 18
		l.Shadows = false
		l.Parent = f
		CollectionService:AddTag(l, "TLK_Lod")
	end
end

-- what the game reads
mark("ScribeAt", Vector3.one, DESK * CFrame.new(0, 1, 1.85) * BEHIND)
mark("DeskFrame", Vector3.one, DESK)
local SLOPE = math.atan2(0.80, 2.25) -- make_scribe.py: SLOPE, O, PW, PH, ZC, page_h
local BOARD = DESK * CFrame.new(0, 3.459, 0.15) * CFrame.Angles(SLOPE, 0, 0)
mark("PageRight", Vector3.new(1.60, 0.01, 1.80), BOARD * CFrame.new(0.96, 0.222, 0.06))
mark("PageLeft", Vector3.new(1.60, 0.01, 1.80), BOARD * CFrame.new(-0.92, 0.222, 0.06))
mark("InkAt", Vector3.new(0.1, 0.1, 0.1), DESK * CFrame.new(2.88 - INK_NEARER, 3.26, 0.55))
desk.Parent = interior

--==========================================================================
-- the man
--==========================================================================
local body = (ServerStorage :: any).Assets.Undead.undead_scribe :: Model
for _, d in body:GetDescendants() do
	if d:IsA("BasePart") or d:IsA("Attachment") then
		local n = d.Name
		if
			n == "QuillShaft" or n == "Vane" or n == "InkStain" or n == "InkStain2" or n == "Satchel" or n == "Strap" or n == "Roll"
			or n == "Pouch" or n == "PouchFlap" or n == "InkHorn" or n == "Cap" or n == "Lens" or LOOK[n] or n == "QuillTip"
		then
			d:Destroy()
		end
	end
end
-- a scribe's gown has sleeves to the wrist: the bare forearm of the soldier under it was a stump at the elbow
local gown = body:FindFirstChild("BodySleeve", true) :: MeshPart
for _, d in body:GetDescendants() do
	if d:IsA("MeshPart") and d.Name == "BodyForearm" then
		d.Material, d.MaterialVariant, d.Color = gown.Material, gown.MaterialVariant, gown.Color
	end
end
local function wear(p: MeshPart, on: BasePart, at: CFrame)
	p.Anchored = false
	p.Massless = true
	p.CFrame = on.CFrame * at
	p.Parent = body
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = on, p
	w.C0 = at
	w.Parent = p
end
local headPart = body:FindFirstChild("Head") :: BasePart
local face = body:FindFirstChild("head_elder", true) :: Model
assert(face, "BuildScribe: the scribe has no living face yet: run tools/zombie/Kit.library() and Kit.dress(undead_scribe)")
local faceAt = headPart.CFrame:ToObjectSpace(face:GetPivot())
for _, name in { "Worn_Cap", "Worn_Specs", "Worn_Glass" } do
	local p, own = piece(worn, wornAt, name)
	if name == "Worn_Glass" then
		p.Transparency = 0.82
		p.CastShadow = false
	end
	wear(p, headPart, faceAt * own)
end
-- THE QUILL, held as a quill is: between the thumb's end and two fingers' ends, leaning back over the root of the thumb.
-- In the hand's space (up = the wrist, +Z = the palm, -X = the thumb): where the tip is, and the way to the feather.
local TIP, TO_FEATHER = Vector3.new(-0.13, -0.68, 0.36), Vector3.new(-0.06, 0.86, -0.50)
do
	local rightHand = body:FindFirstChild("RightHand") :: BasePart
	local y = TO_FEATHER.Unit
	local x = Vector3.xAxis
	x = (x - y * x:Dot(y)).Unit
	local at = CFrame.fromMatrix(TIP, x, y)
	local p, own = piece(raw, rawAt, "Quill")
	wear(p, rightHand, at * own)
	local tip = Instance.new("Attachment")
	tip.Name = "QuillTip"
	tip.CFrame = at
	tip.Parent = rightHand
end
-- THE KEY, across the open palm of the left hand
do
	local leftHand = body:FindFirstChild("LeftHand") :: BasePart
	local p, own = piece(raw, rawAt, "Key")
	p.Transparency = 1
	wear(p, leftHand, CFrame.new(0.02, -0.12, 0.20) * CFrame.Angles(0, 0, math.rad(62)) * CFrame.new(0, 0.36, 0) * own)
end

raw:Destroy()
worn:Destroy()
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return "[BuildScribe] desk of " .. #desk:GetChildren() .. " pieces; the scribe dressed"
