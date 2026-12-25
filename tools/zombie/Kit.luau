--[[
	Kit (2026-12-24): the soldiers' kit and the faces of the dead, modelled instead of built from small cubes.

	    local Kit = require(lab.Kit)
	    Kit.library()          -- the two uploaded models -> ServerStorage.Assets.SoldierKit, one Model per piece
	    Kit.dressAll()         -- every body in ServerStorage.Assets.Undead: each old piece out, the new one in its place
	    Kit.dress(model)       -- one body

	THE LIVING (2026-12-25): `head_man` and `head_elder` (asset heads_living_v1, same maker) are the faces of the people who
	are alive: the scribe of area 9 wears the elder in the library itself, the cured and the prisoners get the man when
	they are spawned (Domain/LivingBody). Their skin and hair are one picture each, so the parts stay white.

	THE MODELS: tools/blender/make_kit.py (asset kit_v1) and tools/blender/make_heads.py (asset heads_v1, whose colour and
	relief are pictures: SurfaceAppearance). A piece has the NAME, the FRAME and the material names of the one it replaces
	in ServerStorage.Assets.UndeadKitField, so Domain/GearModels builds the players' spear, bow, arrows and quiver from
	these without knowing the difference.

	PUTTING ONE ON. An old piece in a body tells where it sat: any of its unions, against the same union in the old kit,
	gives the frame and the scale it was put on with, and its weld gives the part it rode on. The new piece remembers both
	(its pivot, the attribute KitScale, KitOn), so this can be run again after the model or the look changes.

	A tool, not game code.
]]

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = {}

Kit.KIT_ASSET = 92299851946969
Kit.HEADS_ASSET = 101620492381905
Kit.LIVING_ASSET = 129760522880335

local function id(n: number): string
	return ("rbxassetid://%.0f"):format(n)
end

Kit.FACES = {
	gaunt = { id(116300778316439), id(127432715086021) },
	torn = { id(102638136260423), id(125039788090091) },
	old = { id(139884348288704), id(76116985362505) },
	heavy = { id(76736223166966), id(84910863520171) },
}
-- the faces of those who are alive
Kit.LIVING = {
	man = { id(111732876825399), id(83508050377878) },
	elder = { id(71380035429531), id(89133524231084) },
}
-- the old heads were about this much smaller, in the old kit's units, than the new ones were modelled
local HEAD_UNIT = 1.0694

local M = Enum.Material
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- material name in the model -> { Roblox material, colour, variant?, reflectance? }; "<piece>__<name>" comes first
local LOOK: { [string]: { any } } = {
	steel = { M.Metal, c(255, 255, 255), "TLK_OldIron" },
	iron = { M.Metal, c(168, 164, 160), "TLK_OldIron" },
	brass = { M.Metal, c(150, 116, 62), "", 0.05 },
	leather = { M.Leather, c(70, 47, 33), "" },
	strap = { M.Leather, c(96, 68, 46), "" },
	wood = { M.Wood, c(126, 98, 68), "" },
	cloth = { M.Fabric, c(62, 56, 50), "" },
	mail = { M.Metal, c(168, 168, 175), "TLK_Mail" },
	paint = { M.Wood, c(84, 30, 34), "" },
	bone = { M.SmoothPlastic, c(196, 184, 150), "" },
	horn = { M.SmoothPlastic, c(44, 36, 30), "", 0.04 },
	feather = { M.Fabric, c(92, 87, 80), "" },
	soil = { M.SmoothPlastic, c(52, 41, 32), "" },
	Teeth = { M.SmoothPlastic, c(176, 160, 118), "" },
	Skin = { M.Concrete, c(140, 136, 124), "" },
	Hair = { M.Fabric, c(44, 38, 33), "" },
	-- what a player carries is kept: the points bright, the wood oiled
	spear_head__steel = { M.Metal, c(172, 174, 180), "", 0.08 },
	arrow__steel = { M.Metal, c(150, 150, 154), "", 0.05 },
	arrow__paint = { M.Fabric, c(104, 40, 40), "" },
	arrow__wood = { M.Wood, c(176, 148, 106), "" },
	bow_long__wood = { M.Wood, c(140, 96, 58), "" },
	spear_shaft__wood = { M.Wood, c(134, 104, 72), "" },
	head_old__Hair = { M.Fabric, c(150, 146, 136), "" },
	head_man__Hair = { M.Fabric, c(74, 54, 40), "" },
	head_elder__Hair = { M.Fabric, c(168, 164, 154), "" },
	head_man__Skin = { M.SmoothPlastic, c(196, 152, 122), "" },
	head_elder__Skin = { M.SmoothPlastic, c(190, 150, 124), "" },
}

local function put(p: BasePart, piece: string, name: string)
	local l = LOOK[piece .. "__" .. name] or LOOK[name] or LOOK.iron
	p.Name = name
	p.Material = l[1]
	p.Color = l[2]
	p.MaterialVariant = l[3] or ""
	p.Reflectance = l[4] or 0
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
end

local function newest(asset: number): Instance
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(asset)
	end)
	return if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(asset)
end

local function frameOf(raw: Instance, stem: string): CFrame
	local m0 = (raw:FindFirstChild(stem .. "_M0", true) :: BasePart).Position
	local x = ((raw:FindFirstChild(stem .. "_MX", true) :: BasePart).Position - m0).Unit
	local yr = (raw:FindFirstChild(stem .. "_MY", true) :: BasePart).Position - m0
	local y = (yr - x * yr:Dot(x)).Unit
	return CFrame.fromMatrix(m0, x, y, x:Cross(y))
end

function Kit.library(): Folder
	local assets = ServerStorage:FindFirstChild("Assets") :: Instance
	local old = assets:FindFirstChild("SoldierKit")
	if old then
		old:Destroy()
	end
	local lib = Instance.new("Folder")
	lib.Name = "SoldierKit"
	local function model(name: string): Model
		local m = lib:FindFirstChild(name)
		if not m then
			m = Instance.new("Model")
			m.Name = name
			m.Parent = lib
		end
		return m :: Model
	end
	local raw = newest(Kit.KIT_ASSET)
	local f = frameOf(raw, "Kit")
	for _, d in raw:GetDescendants() do
		local piece, name = string.match(d.Name, "^([%w_]-)__(%w+)$")
		if piece and d:IsA("MeshPart") then
			local p = d:Clone()
			p.CFrame = f:ToObjectSpace(d.CFrame)
			put(p, piece, name)
			p.Parent = model(piece)
		end
	end
	raw:Destroy()
	for _, set in { { asset = Kit.HEADS_ASSET, faces = Kit.FACES }, { asset = Kit.LIVING_ASSET, faces = Kit.LIVING } } do
		raw = newest(set.asset)
		for kind, maps in set.faces :: { [string]: { string } } do
			local hf = frameOf(raw, "Head_" .. kind)
			for _, name in { "Skin", "Teeth", "Hair" } do
				local found = raw:FindFirstChild("Head_" .. kind .. "__" .. name, true)
				if not found then
					continue -- the living keep their mouths shut: no teeth
				end
				local d = (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart
				local p = d:Clone()
				p:ClearAllChildren()
				p.TextureID = ""
				p.CFrame = hf:ToObjectSpace(d.CFrame)
				put(p, "head_" .. kind, name)
				if name == "Skin" then
					local sa = Instance.new("SurfaceAppearance")
					sa.Name = "Face"
					sa.ColorMap = maps[1]
					sa.NormalMap = maps[2]
					sa.Parent = p
				end
				p.Parent = model("head_" .. kind)
			end
		end
		raw:Destroy()
	end
	for _, m in lib:GetChildren() do
		(m :: Model).WorldPivot = CFrame.new()
	end
	lib.Parent = assets
	return lib
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- where an old piece sat, how big it was, and on which part: from one of its unions, or from what a new piece remembers
local function seat(body: Model, piece: Model, ref: Model): (CFrame?, number, BasePart?)
	local on = piece:GetAttribute("KitOn")
	if on then
		return piece:GetPivot(), piece:GetAttribute("KitScale") :: number, body:FindFirstChild(on :: string) :: BasePart?
	end
	for _, r in ref:GetChildren() do
		local u = r:IsA("BasePart") and piece:FindFirstChild(r.Name)
		if u and u:IsA("BasePart") then
			local s = u.Size.X / (r :: BasePart).Size.X
			local rel = ref:GetPivot():ToObjectSpace((r :: BasePart).CFrame)
			local frame = u.CFrame * (CFrame.new(rel.Position * s) * rel.Rotation):Inverse()
			local home: BasePart? = nil
			for _, j in body:GetDescendants() do
				if j:IsA("WeldConstraint") or j:IsA("JointInstance") then
					local a, b = (j :: any).Part0, (j :: any).Part1
					if a and b and (a.Parent == piece) ~= (b.Parent == piece) then
						home = if a.Parent == piece then b else a
						break
					end
				end
			end
			return frame, s, home
		end
	end
	return nil, 1, nil
end

-- which face a body has now: the King is the old man under the crown; the scribe is alive
local FACE_OF = { the_king = "head_old", undead_scribe = "head_elder" }
-- under a hood the hair only comes through the cloth
local NO_HAIR = { undead_brute_heavy = true }

function Kit.dress(body: Model): number
	local assets = ServerStorage:FindFirstChild("Assets") :: any
	local lib, oldKit = assets.SoldierKit, assets.UndeadKitField
	local count = 0
	local shell = false
	for _, piece in body:GetDescendants() do
		if not piece:IsA("Model") then
			continue
		end
		local ref = oldKit:FindFirstChild(if string.sub(piece.Name, 1, 5) == "head_" and not oldKit:FindFirstChild(piece.Name) then "head_old" else piece.Name)
		if not (ref and lib:FindFirstChild(piece.Name)) then
			continue
		end
		local head = string.sub(piece.Name, 1, 5) == "head_"
		local frame, s, on = seat(body, piece, ref)
		if not (frame and on) then
			warn("[Kit] no seat for " .. piece.Name .. " on " .. body.Name)
			continue
		end
		local name = if head and FACE_OF[body.Name] then FACE_OF[body.Name] else piece.Name
		local parent = piece.Parent
		local again = piece:GetAttribute("KitOn") ~= nil
		local made = lib[name]:Clone() :: Model
		local k = if head and not again then s / HEAD_UNIT else s
		if math.abs(k - 1) > 1e-3 then
			made:ScaleTo(k)
		end
		made:PivotTo(frame)
		made:SetAttribute("KitScale", k)
		made:SetAttribute("KitOn", on.Name)
		if head and NO_HAIR[body.Name] then
			made.Hair:Destroy()
		end
		piece:Destroy()
		for _, p in made:GetChildren() do
			if p:IsA("BasePart") then
				weld(on, p)
			end
		end
		made.Parent = parent
		count += 1
		shell = shell or string.sub(name, 1, 6) == "torso_"
	end
	-- hidden, not taken away (joints and cloth hang from them): the neck's cylinder and cords are inside the new neck, and
	-- the block of the chest is inside the mail or the brigandine
	for _, d in body:GetChildren() do
		if d:IsA("BasePart") then
			if d.Name == "NeckCord" or (d.Name == "Neck" and body:FindFirstChild("Skin", true)) or (shell and d.Name == "UpperTorso") then
				d.Transparency = 1
			end
		end
	end
	return count
end

function Kit.dressAll(): string
	local out = {}
	for _, body in (ServerStorage :: any).Assets.Undead:GetChildren() do
		if body:IsA("Model") then
			table.insert(out, body.Name .. " " .. Kit.dress(body))
		end
	end
	return table.concat(out, ", ")
end

return Kit
