--[[
	ApplyMaterials — run in the FORGOTTEN LANDS place, in EDIT MODE. Safe to run again.

	The houses' four surfaces, from photographed materials (Poly Haven, CC0) instead of the generated ones they had:
	thatch was mossy green and lay in stripes, the plaster looked like a stretched sketch, the oak had no grain. What was
	made for the game: assets/Materials/<name>/, graded with tools/textures/grade.py (a part's own Color multiplies the map,
	so a map as dark as the photograph would turn a brown beam black), uploaded, registered in assets/manifest.json.

	  1. THE MAPS. The variants keep their names (TLK_Thatch, TLK_Thatch1, ...): every build tool still works, and the four
	     numbered copies of one material now differ only a little in size, so that two roofs side by side do not repeat.
	  2. THE GRAIN. Roblox lays a material upright on a part's sides, whatever way the part lies, so a beam lying down
	     had its grain running ACROSS it. TLK_OakBeam is upright grain (posts); TLK_OakBeam1 is grain lying down (beams,
	     rails, logs). A beam long in Z is turned a quarter in its own frame (its Size X and Z change places): the same box
	     in the same place, and now its grain lies right on the top as well. Only still scenery is turned: not anything that
	     has children, a tag, an attribute, or stands inside a model a script moves.
	  3. A LONE BOARD is one piece of wood, not a wall of planks: it takes the beam's grain.
	  4. COLOURS. Plaster is lime (no pink or green houses), straw is straw.
	  6. MAIL. What shows of the dead knight between his plates was Roblox's DiamondPlate, the tread of a modern floor; it
	     is riveted rings now (tools/textures/mail.py), a variant of Metal this tool makes if it is not there.
	  7. OLD IRON. The dead soldiers' plate and the iron of the players' weapons (tools/zombie/Kit): hammered, scratched,
	     rusty in the low places (tools/textures/iron.py), the variant TLK_OldIron of Metal.
	  10. NO ORANGE IRON. Straps, hinges, bars, wall anchors were CorrodedMetal, which Roblox draws as bright orange rust:
	     in firelight a door looked bandaged. They are the same old iron now (about 3,500 parts), dark, a little warm.
	  9. PARCHMENT (TLK_Parchment, of Plaster; tools/textures/parchment.py): pages, sheets, rolls.
	  11. WHAT DID NOT DRAW (found 2026-12-25 by standing every variant of the place on one wall and looking). A picture can
	     be uploaded, approved, load as a decal, and still never be packed into a material: Roblox then draws the bare
	     colour and says nothing. Every thatched roof was a smooth grey slab, the bark of every dead tree plain. Thatch is a
	     new tile laid in courses (tools/textures/thatch.py), bark the same pictures sent again as PNG; shingles 1-3 and
	     marble 1-3 take the maps of the one that does draw; canvas takes the old linen's. Buckets and fire baskets wore
	     TLK_Iron, which is orange paint: old iron now. The square patches on the roofs (Moss) are gone.
	     THE RULE: after any upload, look at the material on a part. "Approved" is not "drawn".
	  8. OLD CLOTH. The rags of the dead (TLK_OldLinen) and the King's coat and cape (TLK_OldWool), tools/textures/cloth.py.
	  5. FIRELIGHT was so deep an orange that a lit wall turned red. A flame's light is a pale warm yellow; the darkness
	     round it does the rest.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local CollectionService = game:GetService("CollectionService")
local MaterialService = game:GetService("MaterialService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local function id(n: number): string
	return ("rbxassetid://%.0f"):format(n)
end

local BEAM = { id(100475087719153), id(106712003079633), id(80915681026848) }
local BEAM_SIDE = { id(86130233271699), id(119182003545125), id(128321440949899) }
local THATCH = { id(92810599000739), id(109181020648010), id(88897397311015) }
local BARK = { id(115866764465363), id(72193459677901), "" } -- no roughness map: Roblox refused it
local LINEN = { id(104713869424485), id(83820504505951), id(130265650726452) }
local PLASTER = { id(98527037949794), id(107849628742154), id(118950546740428) }
local PLANKS = { id(76693368478081), id(124678667072098), id(100456827525026) }

-- variant = { maps, studs per tile }
local VARIANTS: { [string]: { any } } = {
	TLK_OakBeam = { BEAM, 5 },
	TLK_OakBeam1 = { BEAM_SIDE, 5 },
	TLK_OakBeam2 = { BEAM, 5.7 },
	TLK_OakBeam3 = { BEAM_SIDE, 5.7 },
	TLK_Thatch = { THATCH, 9 },
	TLK_Thatch1 = { THATCH, 8.4 },
	TLK_Thatch2 = { THATCH, 9.6 },
	TLK_Thatch3 = { THATCH, 10.2 },
	TLK_Daub = { PLASTER, 9 },
	TLK_Daub1 = { PLASTER, 8 },
	TLK_Daub2 = { PLASTER, 10 },
	TLK_Daub3 = { PLASTER, 11 },
	TLK_OldPlanks = { PLANKS, 7 },
	TLK_OldPlanks1 = { PLANKS, 6.4 },
	TLK_OldPlanks2 = { PLANKS, 7.6 },
	TLK_OldPlanks3 = { PLANKS, 8 },
	TLK_Bark = { BARK, 4 },
	TLK_Canvas = { LINEN, 3.4 },
}
-- the copies that never drew: the maps of the first of the family, each a little larger or smaller
local COPIES: { [string]: { any } } = {
	TLK_Shingles1 = { "TLK_Shingles", 4.7 },
	TLK_Shingles2 = { "TLK_Shingles", 5.4 },
	TLK_Shingles3 = { "TLK_Shingles", 5.8 },
	SandMarble1 = { "SandMarble", 3.6 },
	SandMarble2 = { "SandMarble", 4.4 },
	SandMarble3 = { "SandMarble", 5 },
}

-- (6) riveted mail
do
	local mail = MaterialService:FindFirstChild("TLK_Mail")
	if not mail then
		mail = Instance.new("MaterialVariant")
		mail.Name = "TLK_Mail"
		mail.Parent = MaterialService
	end
	local m = mail :: MaterialVariant
	m.BaseMaterial = Enum.Material.Metal
	m.ColorMap, m.NormalMap = id(90285831442584), id(110010652597625)
	m.RoughnessMap, m.MetalnessMap = id(109149753940263), id(93440141884982)
	m.StudsPerTile = 0.75
	local undead = game:GetService("ServerStorage"):FindFirstChild("Assets")
	undead = undead and undead:FindFirstChild("Undead")
	for _, d in if undead then undead:GetDescendants() else {} do
		if d:IsA("BasePart") and d.Material == Enum.Material.DiamondPlate then
			d.Material = Enum.Material.Metal
			d.MaterialVariant = "TLK_Mail"
			d.Color = Color3.fromRGB(150, 150, 156) -- the map itself is dark steel
		end
	end
end

-- (7) old iron
do
	local iron = MaterialService:FindFirstChild("TLK_OldIron")
	if not iron then
		iron = Instance.new("MaterialVariant")
		iron.Name = "TLK_OldIron"
		iron.Parent = MaterialService
	end
	local m = iron :: MaterialVariant
	m.BaseMaterial = Enum.Material.Metal
	m.ColorMap, m.NormalMap = id(101374688266885), id(96519256966402)
	m.RoughnessMap, m.MetalnessMap = id(120226919582169), id(75096235921833)
	m.StudsPerTile = 1.6
end

-- (8) what the dead and the King are dressed in (tools/textures/cloth.py): name, tile, colour, normal, roughness
for _, c in {
	{ "TLK_OldLinen", 2.4, 104713869424485, 83820504505951, 130265650726452 },
	{ "TLK_OldWool", 2.6, 112176065942300, 124869327368845, 117126805658076 },
	-- (9) scraped skin, what the castle writes on (tools/textures/parchment.py)
	{ "TLK_Parchment", 3.2, 139320327089386, 129539465657451, 122895649263777, Enum.Material.Plaster },
} do
	local v = MaterialService:FindFirstChild(c[1])
	if not v then
		v = Instance.new("MaterialVariant")
		v.Name = c[1]
		v.Parent = MaterialService
	end
	local m = v :: MaterialVariant
	m.BaseMaterial = (c[6] or Enum.Material.Fabric) :: Enum.Material
	m.StudsPerTile = c[2]
	m.ColorMap, m.NormalMap, m.RoughnessMap = id(c[3]), id(c[4]), id(c[5])
end

local gameplay = workspace:FindFirstChild("Gameplay")
local battleground = gameplay and gameplay:FindFirstChild("Battleground")
assert(battleground, "ApplyMaterials: no Gameplay.Battleground — is this the Forgotten Lands place?")

local recording = ChangeHistoryService:TryBeginRecording("ApplyMaterials")

local maps = 0
for _, v in MaterialService:GetDescendants() do
	if v:IsA("MaterialVariant") and VARIANTS[v.Name] then
		local set = VARIANTS[v.Name]
		v.ColorMap, v.NormalMap, v.RoughnessMap = set[1][1], set[1][2], set[1][3]
		v.StudsPerTile = set[2]
		maps += 1
	elseif v:IsA("MaterialVariant") and COPIES[v.Name] then
		local from = MaterialService:FindFirstChild(COPIES[v.Name][1], true) :: MaterialVariant
		v.ColorMap, v.NormalMap, v.RoughnessMap, v.MetalnessMap = from.ColorMap, from.NormalMap, from.RoughnessMap, from.MetalnessMap
		v.StudsPerTile = COPIES[v.Name][2]
		maps += 1
	end
end
MaterialService:FindFirstChild("TLK_Canvas", true).MetalnessMap = ""

-- a part inside one of these belongs to a script: it is never turned, only re-grained. (The mangonel was forgotten once:
-- its script lays the arm along Z and tells the long arm from the short one by Size.Z, so a turned arm was "missing" and
-- the deed of area 8 was dead. Found by driving the whole castle, 2026-12-24.)
local MOVES = { Door = true, Gate = true, Portcullis = true, Drawbridge = true, Winch = true, Lid = true, Mangonel = true, Bellows = true, Bar = true }
local function moves(p: Instance): boolean
	local up: Instance? = p
	while up and up ~= battleground do
		for word in MOVES do
			if string.find(up.Name, word, 1, true) then
				return true
			end
		end
		up = up.Parent
	end
	return false
end

local function still(p: BasePart): boolean
	return p.Anchored
		and #p:GetChildren() == 0
		and #CollectionService:GetTags(p) == 0
		and next(p:GetAttributes()) == nil
		and not (p.Parent and p.Parent:IsA("Model") and (p.Parent :: Model).PrimaryPart == p)
		and not moves(p)
end

local turned, regrained, boards, recoloured = 0, 0, 0, 0
local n = 0
for _, p in battleground:GetDescendants() do
	n += 1
	if n % 4000 == 0 then
		task.wait()
	end
	if not p:IsA("Part") then
		continue
	end
	local family = string.gsub(p.MaterialVariant, "%d+$", "")
	local s = p.Size

	if family == "TLK_OldPlanks" and p.Shape == Enum.PartType.Block then
		local sides = { s.X, s.Y, s.Z }
		table.sort(sides)
		if sides[2] < 1.5 and sides[3] > sides[2] * 2 then
			p.Material = Enum.Material.Wood
			p.MaterialVariant = "TLK_OakBeam"
			family = "TLK_OakBeam"
			boards += 1
		end
	end

	if family == "TLK_OakBeam" then
		local lying: boolean
		if p.Shape == Enum.PartType.Cylinder then
			lying = true -- a cylinder's axis is its X, whatever way it stands
		elseif s.Y >= s.X and s.Y >= s.Z then
			lying = false
		else
			lying = true
			if p.Shape == Enum.PartType.Block and s.Z > s.X and still(p) then
				local cf = p.CFrame
				p.Size = Vector3.new(s.Z, s.Y, s.X)
				p.CFrame = cf * CFrame.Angles(0, math.rad(90), 0)
				turned += 1
			end
		end
		-- the two sizes of the same grain, by where it is, so a second run gives the same answer
		local odd = math.floor(math.abs(p.Position.X * 7 + p.Position.Z * 3)) % 2 == 1
		p.MaterialVariant = if lying then (if odd then "TLK_OakBeam3" else "TLK_OakBeam1") else (if odd then "TLK_OakBeam2" else "TLK_OakBeam")
		regrained += 1
	elseif family == "TLK_Daub" then
		local _, sat, val = p.Color:ToHSV()
		p.Color = Color3.fromHSV(0.105, math.clamp(sat, 0.08, 0.17), val)
		recoloured += 1
	elseif family == "TLK_Thatch" then
		local _, _, val = p.Color:ToHSV()
		p.Color = Color3.fromHSV(0.1, 0.27, math.clamp(val, 0.62, 0.8))
		recoloured += 1
	end
end

local irons = 0
for i, p in gameplay:GetDescendants() do
	if i % 4000 == 0 then
		task.wait()
	end
	if p:IsA("BasePart") and p.Material == Enum.Material.CorrodedMetal and (p.MaterialVariant == "" or string.find(p.MaterialVariant, "^TLK_Iron")) then
		local h, s, v = p.Color:ToHSV()
		p.Material = Enum.Material.Metal
		p.MaterialVariant = "TLK_OldIron"
		p.Color = Color3.fromHSV(h, s * 0.3, math.clamp(v * 1.7, 0.36, 0.52)) -- the map is dark already
		irons += 1
	end
end

-- square patches laid on the thatch
local patches = 0
for _, p in battleground:GetDescendants() do
	if p:IsA("Part") and p.Name == "Moss" and string.find(p.MaterialVariant, "^TLK_Thatch") then
		p:Destroy()
		patches += 1
	end
end

local fires = 0
for _, l in gameplay:GetDescendants() do
	if l:IsA("Light") then
		local hue, sat, val = l.Color:ToHSV()
		if hue > 0.03 and hue < 0.13 and sat > 0.3 then
			l.Color = Color3.fromHSV(math.max(hue, 0.08), math.min(sat, 0.56), val)
			if l.Range < 50 then
				l.Brightness = math.min(l.Brightness, 2.3)
			end
			fires += 1
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(("[ApplyMaterials] %d variants set; %d beams (%d turned a quarter, %d lone boards), %d walls and roofs coloured, %d fires, %d irons"):format(maps, regrained, turned, boards, recoloured, fires, irons))
return ("variants %d beams %d turned %d boards %d coloured %d fires %d irons %d patches %d"):format(maps, regrained, turned, boards, recoloured, fires, irons, patches)
