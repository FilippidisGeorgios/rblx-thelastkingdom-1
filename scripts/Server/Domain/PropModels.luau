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
	dress()  gives a plain part the surface of what it is made of (tools/ApplyMaterials makes the surfaces).

	Location: ServerScriptService.Server.Domain.PropModels
]]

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
function PropModels.place(name: string, parent: Instance, foot: CFrame, height: number): Model?
	local assets = ServerStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	local source = props and props:FindFirstChild(name)
	if not (source and source:IsA("Model")) then
		return nil
	end
	local model = source:Clone()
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
	TweenService:Create(h, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		FillTransparency = 0.99,
		OutlineTransparency = 0.8,
	}):Play()
	return h
end

return PropModels
