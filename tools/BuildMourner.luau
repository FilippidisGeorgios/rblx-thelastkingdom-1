--[[
	BuildMourner.luau (2026-12-31)

	WHERE  Forgotten Lands, Edit mode.   RUN  loadstring(game.ServerStorage.TLK_Tools.BuildMourner.Source)()

	Makes two bodies out of Assets.Undead.living_woman (docs/plans/designs/weeping-rows.md, docs/Story.md):
	  the_mourner   one of the wives of the Company: a shawl of undyed wool over her head and shoulders. She is alive or as good as: no wound, no bone
	  the_mother    the old woman who goes about at night and asks for a boy: a brown shawl, white hair under it, a small lantern in her hand
	Both keep in the attribute `Sole` how high their root stands over the floor. The shawls are pieces of BodyKit, welded on ("Sewn").

	NOTE: a tool, not game code. The result lives in the place.
]]
local ServerStorage = game:GetService("ServerStorage")
local assets = (ServerStorage :: any).Assets
local undead, kit = assets.Undead, assets.BodyKit

local V = Vector3.new
local LINEN = "TLK_OldWool"
local made: { string } = {}

local function build(name: string, shawl: Color3, hair: Color3?): Model
	local old = undead:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local from = undead:FindFirstChild("living_woman")
	assert(from, "Assets.Undead.living_woman is not there")
	local m = from:Clone()
	m.Name = name
	m:PivotTo(CFrame.new(0, 200, 0))
	m.Parent = workspace
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
	m.PrimaryPart = root
	local low = math.huge
	for _, side in { "Right", "Left" } do
		local foot = m:FindFirstChild(side .. "Foot") :: BasePart
		low = math.min(low, foot.Position.Y - foot.Size.Y / 2)
	end
	m:SetAttribute("Sole", root.Position.Y - low)
	local head, chest = m:FindFirstChild("Head") :: BasePart, m:FindFirstChild("UpperTorso") :: BasePart
	local function sew(piece: string, host: BasePart, size: Vector3, at: Vector3, tint: Color3, tilt: number?)
		local source = kit:FindFirstChild(piece)
		assert(source, "BodyKit." .. piece .. " is not there")
		local p = source:Clone() :: BasePart
		p.Name = "Shawl_" .. piece
		p:SetAttribute("Cut", "Body_" .. piece) -- (for the offline camera)
		p.Size = size
		p.CFrame = CFrame.new(host.Position) * root.CFrame.Rotation * CFrame.new(at) * CFrame.Angles(math.rad(tilt or 0), 0, 0)
		p.Material, p.MaterialVariant, p.Color = Enum.Material.Fabric, LINEN, tint
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
		p.CastShadow = true
		p.Parent = m
		local w = Instance.new("Weld")
		w.Name = "Sewn"
		w.Part0, w.Part1 = host, p
		w.C0 = host.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
	end
	local h, c = head.Size, chest.Size
	sew("hood", head, V(h.X * 1.34, h.Y * 1.36, h.Z * 1.4), V(0, h.Y * 0.05, h.Z * 0.09), shawl)
	sew("mantle", chest, V(c.X * 1.34, c.Y * 0.84, c.Z * 1.42), V(0, c.Y * 0.2, 0), shawl)
	sew("cloak", chest, V(c.X * 1.14, c.Y * 1.5, c.Z * 0.7), V(0, -c.Y * 0.34, c.Z * 0.5), shawl)
	if hair then
		m:SetAttribute("Hair", hair)
		local lamp = Instance.new("Part")
		lamp.Name = "Lamp"
		lamp.Size = V(0.5, 0.8, 0.5)
		lamp.Material, lamp.Color = Enum.Material.Neon, Color3.fromRGB(196, 138, 66)
		local hand = m:FindFirstChild("RightHand") :: BasePart
		lamp.CFrame = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.7, 0)
		lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.Massless = false, false, false, false, true
		lamp.Parent = m
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = hand, lamp
		w.C0 = hand.CFrame:ToObjectSpace(lamp.CFrame)
		w.Parent = lamp
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 176, 96), 8, 0.55, false
		l.Parent = lamp
	end
	m:PivotTo(CFrame.new(0, m:GetAttribute("Sole") :: number, 0))
	m.Parent = undead
	table.insert(made, ("%s (root %.2f over the floor)"):format(name, m:GetAttribute("Sole") :: number))
	return m
end

build("the_mourner", Color3.fromRGB(122, 116, 106))
build("the_mother", Color3.fromRGB(92, 74, 56), Color3.fromRGB(206, 202, 194))
print("[Mourner] " .. table.concat(made, ", "))
return table.concat(made, ", ")
