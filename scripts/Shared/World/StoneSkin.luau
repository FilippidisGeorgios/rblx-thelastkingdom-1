--!strict
--[[
	StoneSkin (2026-12-31)
	A body that has turned to stone, as a screen draws it (docs/systems/GreatPit.md §Stone; Controllers/StoneController): every piece of
	it, and whatever it wears and holds, becomes bare grey rock, and is as it was again when the stone breaks. Nothing is loaded for it:
	the pictures are taken off, the shape stays.

	    local skin = StoneSkin.on(model, from?, seconds?)   the grey comes over it from the side of `from` (where the light is)
	    StoneSkin.off(skin)                                 flesh again
	    StoneSkin.copy(model) → Model                       a statue of it as it stands now, that has nothing to do with it any more

	Only this screen's own copy of the parts is touched. Not a wound, no gore: a statue.

	Location: ReplicatedStorage.Shared.World.StoneSkin (called by the clients only).
]]

local StoneSkin = {}

-- the rock of the pit, a little lighter than the walls, so that a statue is seen before them
local GREYS = { Color3.fromRGB(126, 124, 119), Color3.fromRGB(118, 117, 113), Color3.fromRGB(133, 130, 124) }
local MATERIAL = Enum.Material.Slate

type Was = { part: BasePart, material: Enum.Material, variant: string, color: Color3, texture: string?, shine: number, gone: { Instance } }
export type Skin = { model: Model, was: { Was }, worn: { Instance }, link: RBXScriptConnection?, over: boolean }

-- the pictures on a body that are not on one of its parts
local function isWorn(d: Instance): boolean
	return d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic")
end
local function isPicture(d: Instance): boolean
	return d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture")
end

local function rock(p: BasePart, n: number)
	p.Material = MATERIAL
	p.MaterialVariant = ""
	p.Color = GREYS[n % #GREYS + 1]
	p.Reflectance = 0
	if p:IsA("MeshPart") and p.TextureID ~= "" then
		p.TextureID = ""
	end
end

local function turn(skin: Skin, p: BasePart)
	local was: Was = {
		part = p,
		material = p.Material,
		variant = p.MaterialVariant,
		color = p.Color,
		texture = if p:IsA("MeshPart") then p.TextureID else nil,
		shine = p.Reflectance,
		gone = {},
	}
	for _, d in p:GetChildren() do
		if isPicture(d) then
			table.insert(was.gone, d)
			d.Parent = nil
		end
	end
	table.insert(skin.was, was)
	rock(p, #skin.was)
end

function StoneSkin.on(model: Model, from: Vector3?, seconds: number?): Skin
	local skin: Skin = { model = model, was = {}, worn = {}, link = nil, over = false }
	local parts: { { part: BasePart, far: number } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			-- (what is not seen stays as it is)
			if d.Transparency < 0.98 then
				table.insert(parts, { part = d, far = if from then (d.Position - from).Magnitude else 0 })
			end
		elseif isWorn(d) then
			table.insert(skin.worn, d)
		end
	end
	for _, d in skin.worn do
		d.Parent = nil
	end
	table.sort(parts, function(a, b)
		return a.far < b.far
	end)
	local long = seconds or 0
	if long <= 0 or #parts < 2 then
		for _, e in parts do
			turn(skin, e.part)
		end
	else
		task.spawn(function()
			local began = os.clock()
			for i, e in parts do
				local at = began + long * (i - 1) / (#parts - 1)
				while os.clock() < at do
					task.wait()
				end
				if skin.over then
					return
				end
				if e.part.Parent then
					turn(skin, e.part)
				end
			end
		end)
	end
	-- (a piece that streams in later, or a weapon that is given back)
	skin.link = model.DescendantAdded:Connect(function(d: Instance)
		if d:IsA("BasePart") and not skin.over then
			task.defer(function()
				if not skin.over and d.Parent and d.Transparency < 0.98 and d.Material ~= MATERIAL then
					turn(skin, d)
				end
			end)
		end
	end)
	return skin
end

function StoneSkin.off(skin: Skin)
	if skin.over then
		return
	end
	skin.over = true
	if skin.link then
		skin.link:Disconnect()
		skin.link = nil
	end
	for _, w in skin.was do
		local p = w.part
		if p.Parent then
			p.Material, p.MaterialVariant, p.Color, p.Reflectance = w.material, w.variant, w.color, w.shine
			if p:IsA("MeshPart") and w.texture then
				p.TextureID = w.texture
			end
			for _, d in w.gone do
				d.Parent = p
			end
		end
	end
	if skin.model.Parent then
		for _, d in skin.worn do
			d.Parent = skin.model
		end
	end
end

function StoneSkin.copy(model: Model): Model
	local made = Instance.new("Model")
	made.Name = "TLK_Statue"
	local n = 0
	for _, p in model:GetDescendants() do
		-- (clothes that are laid over a body have no shape of their own without one)
		if p:IsA("BasePart") and p.Transparency < 0.98 and p.Name ~= "HumanoidRootPart" and not p:FindFirstChildOfClass("WrapLayer") then
			local c = p:Clone()
			for _, d in c:GetChildren() do
				if not d:IsA("DataModelMesh") then
					d:Destroy()
				end
			end
			n += 1
			rock(c, n)
			for _, d in c:GetChildren() do
				if d:IsA("SpecialMesh") then
					d.TextureId = ""
				end
			end
			c.Anchored = true
			c.CanCollide, c.CanQuery, c.CanTouch = false, false, false
			c.LocalTransparencyModifier = 0
			c.CFrame = p.CFrame
			c.Parent = made
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	made.WorldPivot = if root and root:IsA("BasePart") then root.CFrame else model:GetPivot()
	return made
end

return StoneSkin
