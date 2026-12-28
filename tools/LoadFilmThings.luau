--[[
	LoadFilmThings (2026-12-28)
	The small pieces the films were given on 2026-12-28, made out of what the place already has (Edit mode, the Hub; run through
	the sync bundle or the command bar): in ServerStorage.Assets.Album.Things
	  Crown     the King's own, by itself: it is put on a child's head
	  Drawing   what the child gave him: charcoal on a torn piece (tools/ui/album.js drawing)
	  SnowCap   snow that lies on somebody who sits still
	  WaxCandle a round candle that may be looked at closely
	  HandTorch a torch for the hand
	  Trunk     a tree that passes before the lens: the years change behind it
	Run again, it makes them again. (tools/LoadAlbum makes the rest of the kit.)
]]
local assets = game:GetService("ServerStorage").Assets
local album = assets.Album
local things = album.Things
local DRAWING = "rbxassetid://82283309030462"
local report = {}

local function piece(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end
local function thing(name: string, parts: { BasePart })
	local was = things:FindFirstChild(name)
	if was then
		was:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = name
	for _, p in parts do
		p.Parent = m
	end
	m.PrimaryPart = parts[1]
	m.Parent = things
	table.insert(report, name)
end

local crown = album.Folk.King:FindFirstChild("Crown", true)
if crown then
	local c = crown:Clone()
	for _, d in c:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Attachment") then
			d:Destroy()
		end
	end
	c.Name = "Gold"
	c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.Transparency = true, false, false, false, 0
	c.CFrame = CFrame.new()
	thing("Crown", { c })
end

local sheet = piece({ Name = "Sheet", Size = Vector3.new(0.62, 0.775, 0.01), Transparency = 1, CFrame = CFrame.new() })
for _, side in { { Enum.NormalId.Front, Color3.new(1, 1, 1) }, { Enum.NormalId.Back, Color3.fromRGB(206, 190, 160) } } do
	local d = Instance.new("Decal")
	d.Face, d.Texture, d.Color3 = side[1], DRAWING, side[2]
	d.Parent = sheet
end
thing("Drawing", { sheet })

local cap = piece({ Name = "Snow", Size = Vector3.new(1, 1, 1), Material = Enum.Material.Snow, Color = Color3.fromRGB(234, 240, 250), CFrame = CFrame.new() })
local round = Instance.new("SpecialMesh")
round.MeshType, round.Scale = Enum.MeshType.Sphere, Vector3.new(1, 0.5, 1)
round.Parent = cap
thing("SnowCap", { cap })

-- a candle that may be looked at closely: round, a little melted, on its iron plate (its pivot under the plate)
do
	local WAX, IRON = Color3.fromRGB(226, 206, 160), Color3.fromRGB(44, 42, 40)
	local up = CFrame.Angles(0, 0, math.rad(90))
	local plate = piece({ Name = "Plate", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, 0.8, 0.8), Material = Enum.Material.Metal, Color = IRON, CFrame = CFrame.new(0, 0.025, 0) * up })
	local rim = piece({ Name = "Rim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 0.4, 0.4), Material = Enum.Material.Metal, Color = IRON, CFrame = CFrame.new(0, 0.09, 0) * up })
	local wax = piece({ Name = "Wax", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.82, 0.3, 0.3), Material = Enum.Material.SmoothPlastic, Color = WAX, CFrame = CFrame.new(0, 0.46, 0) * up })
	local pool = piece({ Name = "Pool", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.012, 0.24, 0.24), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(250, 214, 140), CFrame = CFrame.new(0, 0.872, 0) * up })
	local wick = piece({ Name = "Wick", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 0.022, 0.022), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(18, 14, 12), CFrame = CFrame.new(0.006, 0.92, 0) * CFrame.Angles(0, 0, math.rad(80)) })
	local parts = { plate, rim, wax, pool, wick }
	-- where it ran down
	for i, d in { { 20, 0.62, 0.36 }, { 96, 0.7, 0.22 }, { 170, 0.56, 0.44 }, { 238, 0.72, 0.18 }, { 300, 0.6, 0.34 } } do
		local a = math.rad(d[1])
		local run = piece({ Name = "Run" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(d[3], 0.05, 0.05), Material = Enum.Material.SmoothPlastic, Color = WAX, CFrame = CFrame.new(math.cos(a) * 0.145, 0.87 - d[3] / 2, math.sin(a) * 0.145) * up })
		local drop = piece({ Name = "Drop" .. i, Shape = Enum.PartType.Ball, Size = Vector3.one * 0.066, Material = Enum.Material.SmoothPlastic, Color = WAX, CFrame = CFrame.new(math.cos(a) * 0.148, 0.87 - d[3], math.sin(a) * 0.148) })
		table.insert(parts, run)
		table.insert(parts, drop)
	end
	for _, p in parts do
		p.CastShadow = p == plate or p == wax
	end
	thing("WaxCandle", parts)
	things.WaxCandle.PrimaryPart = nil
	things.WaxCandle.WorldPivot = CFrame.new()
end

-- a torch for the hand: an ash stick, its head wrapped in pitch cloth (its pivot at the foot; the fire is lit by Air, at 2.2)
do
	local WOOD, CLOTH = Color3.fromRGB(74, 54, 38), Color3.fromRGB(34, 27, 22)
	local up = CFrame.Angles(0, 0, math.rad(90))
	local parts = {
		piece({ Name = "Stick", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.9, 0.15, 0.15), Material = Enum.Material.Wood, Color = WOOD, CFrame = CFrame.new(0, 0.95, 0) * up }),
		piece({ Name = "Cloth", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.46, 0.3, 0.3), Material = Enum.Material.Fabric, Color = CLOTH, CFrame = CFrame.new(0, 2, 0) * up }),
		piece({ Name = "Band1", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.07, 0.35, 0.35), Material = Enum.Material.Fabric, Color = WOOD, CFrame = CFrame.new(0, 1.86, 0) * CFrame.Angles(math.rad(8), 0, 0) * up }),
		piece({ Name = "Band2", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.07, 0.36, 0.36), Material = Enum.Material.Fabric, Color = WOOD, CFrame = CFrame.new(0, 2.08, 0) * CFrame.Angles(math.rad(-9), 0, 0) * up }),
	}
	for _, p in parts do
		p.CastShadow = false
	end
	thing("HandTorch", parts)
	things.HandTorch.PrimaryPart = nil
	things.HandTorch.WorldPivot = CFrame.new()
end

-- the child some years on: the same body, a head taller
do
	local folk = album.Folk
	local old = folk:FindFirstChild("Youth")
	if old then
		old:Destroy()
	end
	local youth = folk.Boy:Clone()
	youth.Name = "Youth"
	youth:ScaleTo(youth:GetScale() * 1.24)
	local stand = youth:GetAttribute("Stand")
	if stand then
		youth:SetAttribute("Stand", stand * 1.24)
	end
	youth.Parent = folk
end

local trunk = piece({ Name = "Bark", Shape = Enum.PartType.Cylinder, Size = Vector3.new(30, 2.4, 2.4), Material = Enum.Material.Wood, Color = Color3.fromRGB(26, 21, 18), CFrame = CFrame.Angles(0, 0, math.rad(90)) })
thing("Trunk", { trunk })

return table.concat(report, ", ")
