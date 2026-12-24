--[[
	Body (2026-12-24): what is under the kit. The bodies of the dead were plain blocks and cylinders with a cloth picture on
	them; this puts modelled clothes, boots, feet and hands (tools/blender/make_body.py, asset body_v2) in their place.

	    local Body = require(lab.Body)
	    Body.library()      -- the uploaded model -> ServerStorage.Assets.BodyKit, one MeshPart per piece
	    Body.wearAll()      -- every body in ServerStorage.Assets.Undead
	    Body.wear(model)    -- one body

	THE BLOCKS STAY, as bones: the joints, the clips, the hits and Domain/CrawlerBody all know them by name. Each is hidden
	and a piece is welded on it, stretched from the size it was modelled round (REF) to the block's own size, in the block's
	material and colour. So one shirt fits the runner and the Huntsman, and a body whose colours change is dressed again by
	running this again (every new part is named Body<Piece> and says whose place it took in the attribute BodyOf).

	Rows of thin boards become one cloth: the skirt (SkF1..6, SkB, SkL, SkR), the tail of a tabard (TabF, TabB), an apron,
	the hem of a robe, a cloak (Cl1..9). Run it after Outfit and Kit.

	A tool, not game code.
]]

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local Body = {}

Body.ASSET = 100784201795651

local V3 = Vector3.new
-- the size of the block each piece was modelled round (printed by make_body.py)
local REF: { [string]: Vector3 } = {
	chest = V3(2.0, 1.6, 1.0), hips = V3(1.7, 0.5, 0.9), skirt = V3(1.7, 0.5, 0.9), tail = V3(1.7, 0.5, 0.9),
	belt = V3(1.80, 0.14, 0.98), buckle = V3(1.80, 0.14, 0.98), tabard = V3(1.39, 1.03, 0.07), star = V3(0.60, 0.60, 0.03),
	sleeve = V3(1.2, 0.6, 0.6), sleeve_low = V3(1.12, 0.48, 0.48), forearm = V3(1.12, 0.48, 0.48),
	thigh = V3(1.18, 0.78, 0.78), shin = V3(1.16, 0.56, 0.56), shank = V3(1.16, 0.56, 0.56),
	boot = V3(0.60, 0.24, 1.18), foot = V3(0.60, 0.24, 1.18), shaft = V3(0.62, 0.66, 0.66),
	claw_r = V3(0.47, 0.43, 0.22), claw_l = V3(0.47, 0.43, 0.22), palm_r = V3(0.47, 0.43, 0.22), palm_l = V3(0.47, 0.43, 0.22),
	cloak = V3(2.0, 1.6, 1.0), hood = V3(1, 1, 1),
	coat = V3(2.0, 1.6, 1.0), mantle = V3(2.0, 1.6, 1.0), hat = V3(0.93, 1.55, 1.55),
}

function Body.library(): Folder
	local assets = ServerStorage:FindFirstChild("Assets") :: Instance
	local old = assets:FindFirstChild("BodyKit")
	if old then
		old:Destroy()
	end
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(Body.ASSET)
	end)
	local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(Body.ASSET)
	local m0 = (raw:FindFirstChild("Body_M0", true) :: BasePart).Position
	local x = ((raw:FindFirstChild("Body_MX", true) :: BasePart).Position - m0).Unit
	local yr = (raw:FindFirstChild("Body_MY", true) :: BasePart).Position - m0
	local y = (yr - x * yr:Dot(x)).Unit
	local frame = CFrame.fromMatrix(m0, x, y, x:Cross(y))
	local lib = Instance.new("Folder")
	lib.Name = "BodyKit"
	for piece in REF do
		local found = raw:FindFirstChild("Body_" .. piece, true) :: Instance
		local d = (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart
		local p = d:Clone()
		p:ClearAllChildren()
		p.TextureID = ""
		p.CFrame = frame:ToObjectSpace(d.CFrame)
		p.Name = piece
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Parent = lib
	end
	raw:Destroy()
	lib.Parent = assets
	return lib
end

type Look = { Material: Enum.Material, Variant: string, Color: Color3, Reflectance: number? }

-- Cloth is worn linen, whatever cloth the blocks had (the pictures of 2026-11-14 were creased so deep that a shirt looked
-- like bark), and its colour a little faded.
local function lookOf(p: BasePart, shade: number?): Look
	local k = shade or 1
	if p.Material == Enum.Material.Fabric then
		-- the dyes have gone: a red of the garrison is a brown red
		local grey = (p.Color.R + p.Color.G + p.Color.B) / 3
		local c = p.Color:Lerp(Color3.new(grey, grey, grey), 0.22)
		k *= 0.98
		return { Material = p.Material, Variant = "TLK_OldLinen", Color = Color3.new(math.min(1, c.R * k), math.min(1, c.G * k), math.min(1, c.B * k)), Reflectance = 0 }
	end
	return { Material = p.Material, Variant = p.MaterialVariant, Color = Color3.new(math.min(1, p.Color.R * k), math.min(1, p.Color.G * k), math.min(1, p.Color.B * k)), Reflectance = p.Reflectance }
end

-- A piece on a bone: `at` is the frame it is laid in (the block's own, unless it says otherwise), `size` the block's.
local function put(body: Model, piece: string, bone: BasePart, at: CFrame, size: Vector3, look: Look, of: string, label: string?): MeshPart
	local master = ((ServerStorage :: any).Assets.BodyKit :: any)[piece] :: MeshPart
	local ref = REF[piece]
	local k = V3(size.X / ref.X, size.Y / ref.Y, size.Z / ref.Z)
	local p = master:Clone()
	local rel = master.CFrame
	p.Name = "Body" .. (label or (string.upper(string.sub(piece, 1, 1)) .. string.sub(piece, 2)))
	-- the piece's own axes may lie along others of the frame's: stretch each by the frame's axis it lies on
	local function along(v: Vector3): number
		return math.abs(v.X) * k.X + math.abs(v.Y) * k.Y + math.abs(v.Z) * k.Z
	end
	p.Size = V3(master.Size.X * along(rel.RightVector), master.Size.Y * along(rel.UpVector), master.Size.Z * along(rel.LookVector))
	p.CFrame = at * (CFrame.new(rel.Position * k) * rel.Rotation)
	p.Material = look.Material
	p.MaterialVariant = look.Variant
	p.Color = look.Color
	p.Reflectance = look.Reflectance or 0
	p.Anchored = false
	p.CastShadow = true
	p:SetAttribute("BodyOf", of)
	local w = Instance.new("WeldConstraint")
	w.Part0 = bone
	w.Part1 = p
	w.Parent = p
	p.Parent = body
	return p
end

-- what the dead wore keeps its colour; where the kit left bright steel on a limb, it is mail under the plates
local MAIL: Look = { Material = Enum.Material.Metal, Variant = "TLK_Mail", Color = Color3.fromRGB(150, 150, 156), Reflectance = 0 }
local WOOL: { [string]: Color3 } = {
	Coat = Color3.fromRGB(94, 62, 44), Sleeve = Color3.fromRGB(94, 62, 44), Skirt = Color3.fromRGB(90, 59, 42),
	Cape = Color3.fromRGB(92, 24, 34), Ermine = Color3.fromRGB(204, 198, 184), CuffFur = Color3.fromRGB(204, 198, 184),
}
local DARK_LEATHER: Look = { Material = Enum.Material.Leather, Variant = "", Color = Color3.fromRGB(44, 33, 27), Reflectance = 0 }

function Body.wear(body: Model): number
	local b = body :: any
	local count = 0
	-- again: the pieces of the last time go, and the blocks they hid come back to be read
	for _, d in body:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("BodyOf") then
			d:Destroy()
		end
	end
	local function hide(p: Instance?)
		if p and p:IsA("BasePart") then
			if p:GetAttribute("BodyWas") == nil then
				p:SetAttribute("BodyWas", p.Transparency)
			end
			p.Transparency = 1
			p.CastShadow = false
		end
	end
	local function shown(p: BasePart): boolean
		return ((p:GetAttribute("BodyWas") or p.Transparency) :: number) < 0.9
	end
	local function named(pattern: string): { BasePart }
		local out = {}
		for _, d in body:GetChildren() do
			if d:IsA("BasePart") and string.match(d.Name, pattern) and not d:GetAttribute("BodyOf") then
				table.insert(out, d)
			end
		end
		return out
	end
	local function on(piece: string, block: BasePart?, look: Look?, label: string?)
		if block and shown(block) then
			put(body, piece, block, block.CFrame, block.Size, look or lookOf(block), block.Name, label)
			hide(block)
			count += 1
		end
	end
	local fleshy = function(p: BasePart): boolean
		return p.Material == Enum.Material.Concrete or p.Material == Enum.Material.CrackedLava
	end
	local function limbLook(p: BasePart): Look
		return if p.Material == Enum.Material.Metal and p.MaterialVariant == "" then MAIL else lookOf(p)
	end

	on("chest", b.UpperTorso)
	on("hips", b.LowerTorso)
	for _, side in { "Right", "Left" } do
		local upper, lower, hand = b[side .. "UpperArm"], b[side .. "LowerArm"], b[side .. "Hand"]
		if not body:FindFirstChild("Garb") then -- the King's sleeves and the knight's plates are made to the blocks
			on("sleeve", upper, limbLook(upper))
			on(if fleshy(lower) then "forearm" else "sleeve_low", lower, limbLook(lower))
		end
		local thigh, shin, foot = b[side .. "UpperLeg"], b[side .. "LowerLeg"], b[side .. "Foot"]
		on("thigh", thigh, limbLook(thigh))
		on(if fleshy(shin) then "shank" else "shin", shin, limbLook(shin))
		for _, ball in { "ShoulderBall", "ElbowBall", "KneeBall" } do
			hide(body:FindFirstChild(side .. ball))
		end
		-- the hand: open, with its own fingers, or the palm of a fist (Grip has built the fingers round the haft)
		local s = if side == "Right" then "r" else "l"
		local fist = body:FindFirstChild("Fingers" .. side) ~= nil
		on((if fist then "palm_" else "claw_") .. s, hand, lookOf(hand), if fist then "Palm" else "Hand")
		-- the foot: a boot where there is a boot's top, or any foot that is not bare
		local top = body:FindFirstChild(side .. "BootTop") :: BasePart?
		local toe = body:FindFirstChild(side .. "Toe") :: BasePart?
		if top or not fleshy(foot) then
			local look = if top then lookOf(top) elseif foot.Material == Enum.Material.Metal and foot.MaterialVariant == "" then DARK_LEATHER else lookOf(foot)
			on("boot", foot, look)
			if top and shown(top) then
				put(body, "shaft", foot, top.CFrame, top.Size, look, top.Name)
				hide(top)
				count += 1
			end
		else
			on("foot", foot)
		end
		hide(toe)
		hide(body:FindFirstChild(side .. "Cuff"))
	end
	-- loose fingers belong to the open hands: the claw has its own
	for _, d in body:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "Finger" or d.Name == "Thumb" or d.Name == "Knuckles" or d.Name == "Vein") then
			hide(d)
		end
	end

	-- what stood on the skin and stands off it now
	if body:FindFirstChild("TabardFront") then -- a tabard covers the tear in the side
		for _, d in named("^Rib%d$") do
			hide(d)
		end
		hide(body:FindFirstChild("Spine"))
		hide(body:FindFirstChild("Tear"))
	end
	for _, d in body:GetChildren() do
		if d:IsA("BasePart") and (string.match(d.Name, "^Rib%d$") or d.Name == "Spine" or d.Name == "QuillShaft" or string.match(d.Name, "^Vane")) then
			d.Color = Color3.fromRGB(132, 120, 96) -- old bone, not chalk
		end
	end
	for _, d in named("^Gorget%d+$") do
		hide(d)
	end
	-- the small cloth and leather that stays (a pouch, a cap, a rag, a strap) goes over to the same cloth
	for _, d in body:GetDescendants() do
		if d:IsA("BasePart") and not d:GetAttribute("BodyOf") and d.Material == Enum.Material.Fabric and string.match(d.MaterialVariant, "^RotCloth") then
			d.MaterialVariant = "TLK_OldLinen"
		end
	end

	-- the King's coat and cape (tools/zombie/Garb): Roblox's own cloth was a cable-knit jumper at this size
	local garb = body:FindFirstChild("Garb")
	for _, d in if garb then garb:GetDescendants() else {} do
		if d:IsA("BasePart") and d.Material == Enum.Material.Fabric then
			d.MaterialVariant = "TLK_OldWool"
			local dye = WOOL[string.match(d.Name, "^%a+") :: string]
			if dye then
				d.Color = dye
			end
		end
	end

	-- cloth made of boards
	local hips, chest = b.LowerTorso :: BasePart, b.UpperTorso :: BasePart
	local turned = CFrame.Angles(0, math.pi, 0)
	local function cloth(piece: string, pattern: string, bone: BasePart, at: CFrame, stretch: Vector3, shade: number, label: string?)
		local rows = named(pattern)
		if #rows == 0 then
			return
		end
		put(body, piece, bone, at, bone.Size * stretch, lookOf(rows[1], shade), string.match(rows[1].Name, "^%a+") :: string, label)
		for _, r in rows do
			hide(r)
		end
		count += 1
	end
	cloth("skirt", "^Sk[FBLR]%d$", hips, hips.CFrame, Vector3.one, 1)
	cloth("tail", "^TabF%d$", hips, hips.CFrame, Vector3.one, 1.05, "Tail")
	cloth("tail", "^TabB%d$", hips, hips.CFrame * turned, Vector3.one, 1, "TailBack")
	cloth("tail", "^Apron%d$", hips, hips.CFrame * CFrame.new(0, 0, -0.03), V3(1.1, 1.35, 1.08), 1.05, "Tail")
	cloth("tail", "^RobeHem%d$", hips, hips.CFrame * CFrame.new(0, 0, -0.03), V3(1.25, 1.75, 1.05), 1.05, "Tail")
	cloth("cloak", "^Cl%d$", chest, chest.CFrame, V3(1.02, 1, 1.08), 1)
	hide(body:FindFirstChild("CloakYoke"))
	-- the long coat of the Doctor and the Huntsman, his cape of hide, the Doctor's hat
	local back = body:FindFirstChild("CoatBack") :: BasePart?
	if back then
		put(body, "coat", chest, chest.CFrame, chest.Size * V3(1.04, 1, 1.06), lookOf(back, 1.1), "CoatBack")
		for _, d in named("^Coat%a+$") do
			hide(d)
		end
		count += 1
	end
	local cape = body:FindFirstChild("Capelet") :: BasePart?
	if cape then
		put(body, "mantle", chest, chest.CFrame, chest.Size * V3(1.04, 1, 1.08), { Material = Enum.Material.Leather, Variant = "", Color = Color3.fromRGB(66, 50, 38), Reflectance = 0 }, "Capelet")
		hide(cape)
		hide(body:FindFirstChild("Hood"))
		count += 1
	end
	local crown = body:FindFirstChild("Brim") and body:FindFirstChild("Crown") :: BasePart?
	if crown and crown:IsA("BasePart") then
		put(body, "hat", b.Head, crown.CFrame, crown.Size, { Material = Enum.Material.Leather, Variant = "", Color = Color3.fromRGB(46, 37, 32), Reflectance = 0 }, "Hat")
		hide(crown)
		hide(body:FindFirstChild("Brim"))
		count += 1
	end
	-- the Burned: a skull of a block and a box has the gaunt face now, charred
	local skull = body:FindFirstChild("Skull") :: BasePart?
	local heads = (ServerStorage :: any).Assets:FindFirstChild("SoldierKit")
	if skull and heads then
		local s = b.Head.Size.X / 0.95
		for _, m in heads.head_gaunt:GetChildren() do
			if m.Name ~= "Hair" then
				local p = m:Clone() :: MeshPart
				p.Size *= s
				p.CFrame = b.Head.CFrame * CFrame.new(m.Position * s) * m.CFrame.Rotation
				p.Name = "Body" .. m.Name
				p.Color = if m.Name == "Teeth" then Color3.fromRGB(120, 104, 82) else skull.Color
				p:SetAttribute("BodyOf", "Skull")
				local face = p:FindFirstChildOfClass("SurfaceAppearance")
				if face then
					face.Color = Color3.fromRGB(74, 58, 50)
				end
				local w = Instance.new("WeldConstraint")
				w.Part0 = b.Head
				w.Part1 = p
				w.Parent = p
				p.Parent = body
			end
		end
		hide(skull)
		hide(body:FindFirstChild("Jaw"))
		hide(body:FindFirstChild("Neck"))
		local side = -1
		for _, e in named("^Ember$") do
			e.Size = Vector3.one * 0.1
			for _, j in e:GetChildren() do
				if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
					j:Destroy()
				end
			end
			e.CFrame = b.Head.CFrame * CFrame.new(side * 0.144 * s, 0.045 * s, -0.40 * s)
			local w = Instance.new("WeldConstraint")
			w.Part0 = b.Head
			w.Part1 = e
			w.Parent = e
			side = 1
		end
		count += 1
	end
	for _, flat in { "TabardFront", "TabardBack", "ApronBib", "RobeFront" } do
		local t = body:FindFirstChild(flat) :: BasePart?
		if t and shown(t) then
			local back = chest.CFrame:PointToObjectSpace(t.Position).Z > 0
			put(body, "tabard", chest, if back then t.CFrame * turned else t.CFrame, V3(t.Size.X, t.Size.Y, 0.07 * chest.Size.Z / 0.9), lookOf(t), t.Name, if back then "TabardBack" else "TabardFront")
			hide(t)
			count += 1
		end
	end
	local core, bar = body:FindFirstChild("StarCore") :: BasePart?, body:FindFirstChild("StarBar0") :: BasePart?
	if core and bar and shown(bar) then
		put(body, "star", chest, CFrame.new(bar.Position) * chest.CFrame.Rotation * CFrame.new(0, 0, -0.03), V3(bar.Size.X * 1.12, bar.Size.X * 1.12, 0.03), { Material = Enum.Material.Metal, Variant = "", Color = Color3.fromRGB(150, 118, 60), Reflectance = 0.05 }, "StarCore")
		hide(core)
		for _, r in named("^StarBar%d$") do
			hide(r)
		end
		count += 1
	end
	for _, name in { "Belt", "Rope" } do
		local belt = body:FindFirstChild(name) :: BasePart?
		if belt and shown(belt) then
			local look = if name == "Belt" then { Material = Enum.Material.Leather, Variant = "", Color = belt.Color, Reflectance = 0 } else lookOf(belt)
			put(body, "belt", hips, belt.CFrame, belt.Size, look :: Look, name)
			hide(belt)
			if name == "Belt" and body:FindFirstChild("Buckle") then
				put(body, "buckle", hips, belt.CFrame, belt.Size, { Material = Enum.Material.Metal, Variant = "", Color = Color3.fromRGB(150, 118, 60), Reflectance = 0.05 }, "Buckle")
				hide(body:FindFirstChild("Buckle"))
			end
			count += 1
		end
	end
	-- the gravedigger's hood: in the frame and the scale of the head Kit put on
	local hood = body:FindFirstChild("HoodPoint") and body:FindFirstChild("Hood") :: BasePart?
	if hood then
		local head: Model? = nil
		for _, m in body:GetChildren() do
			if m:IsA("Model") and string.sub(m.Name, 1, 5) == "head_" then
				head = m
			end
		end
		if head then
			local s = head:GetAttribute("KitScale") :: number
			put(body, "hood", b.Head, head:GetPivot(), Vector3.one * s, lookOf(hood, 1.1), "Hood")
			for _, n in { "Hood", "HoodPoint", "HoodBrow", "HoodFold", "Sack" } do
				hide(body:FindFirstChild(n))
			end
			for _, m in named("^Mantle%d$") do
				hide(m)
			end
			count += 1
		end
	end
	return count
end

function Body.wearAll(): string
	local out = {}
	for _, body in (ServerStorage :: any).Assets.Undead:GetChildren() do
		if body:IsA("Model") then
			table.insert(out, body.Name .. " " .. Body.wear(body))
		end
	end
	return table.concat(out, ", ")
end

return Body
