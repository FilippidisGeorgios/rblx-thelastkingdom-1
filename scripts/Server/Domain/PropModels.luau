--!strict
--[[
	PropModels
	The things that can be searched, taken or opened, and the light that says so.

	place()  puts a modelled crate, barrel, sack or bale on the ground, from ServerStorage.Assets.Props (hand-made, not
	         owned by Rojo). It gives nil where that folder is missing, so the caller builds its plain stand-in and a
	         place without the models still plays.
	glow()   the one mark for "you can touch this", the same in every deed: a thin warm edge that does not pass through
	         walls, and a faint warmth that breathes. Seeing a thing is the search; the mark must never be the map.
	         Until 0.54 each deed had its own copy, with a fill strong enough to wash the wood out to one pale colour.
	chest()  a modelled chest whose lid opens (Trial/Fixture.turn, drawn by Client/Controllers/FixtureController).
	piece()  one piece of a kit modelled in Blender (ServerStorage.Assets.<kit>), set down by its own zero and axes.
	dress()  gives a plain part the surface of what it is made of (tools/ApplyMaterials makes the surfaces).

	Location: ServerScriptService.Server.Domain.PropModels
]]

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local PropModels = {}

-- What a part of this material wears in the castle.
local SURFACE: { [Enum.Material]: string } = {
	[Enum.Material.Wood] = "TLK_OakBeam",
	[Enum.Material.WoodPlanks] = "TLK_OldPlanks",
	[Enum.Material.CorrodedMetal] = "TLK_Iron",
	[Enum.Material.Fabric] = "TLK_Burlap",
	[Enum.Material.Grass] = "TLK_Hay",
}

function PropModels.dress(part: BasePart)
	local name = SURFACE[part.Material]
	if name then
		part.MaterialVariant = name
	end
end

-- A modelled thing standing on the ground at `foot`, `height` studs tall. nil when the place has no such model.
-- Two shelves may hold the same name (a table for a house, a table for a tomb): `from` names one of them.
function PropModels.place(name: string, parent: Instance, foot: CFrame, height: number, from: string?): Model?
	local assets = ServerStorage:FindFirstChild("Assets")
	local source: Instance? = nil
	local shelves: { string } = if from then { from } else { "Props", "TombKit" }
	for _, shelf in shelves do
		local folder = assets and assets:FindFirstChild(shelf)
		source = source or (folder and folder:FindFirstChild(name)) or nil
	end
	if not (source and source:IsA("Model")) then
		return nil
	end
	local model = source:Clone() :: Model
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * height / math.max(size.Y, 0.1))
	-- by its box, not its pivot: the models came from different hands
	local box, scaled = model:GetBoundingBox()
	local want = foot * CFrame.new(0, scaled.Y / 2, 0)
	model:PivotTo(want * box:ToObjectSpace(model:GetPivot()))
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
		end
	end
	model.Parent = parent
	return model
end

-- A chest standing on the ground at `foot`, its lock toward the foot's look. Its lid opens with `Trial/Fixture.turn`.
function PropModels.chest(parent: Instance, foot: CFrame, height: number): Model?
	local model = PropModels.place("Chest", parent, foot, height)
	if not model then
		return nil
	end
	local assets = ServerStorage:FindFirstChild("Assets") :: any
	local source = assets.TombKit:FindFirstChild("Chest") or assets.Props:FindFirstChild("Chest")
	local hinge = source:GetAttribute("Hinge")
	if typeof(hinge) == "CFrame" then
		local own = source:GetPivot():ToObjectSpace(hinge)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		model:SetAttribute("Hinge", model:GetPivot() * (own.Rotation + own.Position * model:GetScale()))
		CollectionService:AddTag(model, "TLK_Fixture")
	end
	return model
end

-- One piece of `ServerStorage.Assets.<kit>` with its own zero and axes at `at`. nil when the place has no such piece.
function PropModels.piece(kit: string, name: string, at: CFrame, parent: Instance, scale: number?): BasePart?
	local assets = ServerStorage:FindFirstChild("Assets")
	local shelf = assets and assets:FindFirstChild(kit)
	local source = shelf and shelf:FindFirstChild(name)
	if not (source and source:IsA("BasePart")) then
		return nil
	end
	local own = source:GetAttribute("Own")
	local zero = if typeof(own) == "CFrame" then own else CFrame.new()
	local p = source:Clone() :: BasePart
	p:SetAttribute("Own", nil)
	if scale then
		p.Size *= scale
		zero = zero.Rotation + zero.Position * scale
	end
	p.CFrame = at * zero
	p.Anchored = true
	p.CanTouch = false
	p.Parent = parent
	return p
end

function PropModels.glow(adornee: Instance): Highlight
	local h = Instance.new("Highlight")
	h.Name = "Glow"
	h.FillColor = Color3.fromRGB(255, 206, 138)
	h.FillTransparency = 0.93
	h.OutlineColor = Color3.fromRGB(255, 220, 164)
	h.OutlineTransparency = 0.62
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = adornee
	h.Parent = adornee
	h:AddTag("TLK_NearGlow") -- (drawn only as far as they can see: Client/Controllers/GlintController)
	TweenService:Create(h, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		FillTransparency = 0.99,
		OutlineTransparency = 0.8,
	}):Play()
	return h
end

return PropModels
