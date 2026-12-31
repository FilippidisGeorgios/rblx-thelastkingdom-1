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
local CARRY = 78 -- how far the hand with the lantern is turned forward (MournerMotion: 26 + 66, less her stoop)
local made: { string } = {}

local function build(name: string, shawl: Color3, carries: boolean?): Model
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
	-- `at`: over the floor of her own space (her soles at y 0, she looks to -Z); `turn` in degrees
	local here = root.CFrame * CFrame.new(0, -(m:GetAttribute("Sole") :: number), 0)
	local function sewn(host: BasePart, p: BasePart, at: CFrame)
		p.CFrame = here * at
		p.Material, p.MaterialVariant = Enum.Material.Fabric, LINEN
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
		p.CastShadow = true
		p.Parent = m
		local w = Instance.new("Weld")
		w.Name = "Sewn"
		w.Part0, w.Part1 = host, p
		w.C0 = host.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
	end
	local function sew(piece: string, host: BasePart, size: Vector3, at: CFrame, tint: Color3)
		local source = kit:FindFirstChild(piece)
		assert(source, "BodyKit." .. piece .. " is not there")
		local p = source:Clone() :: BasePart
		p.Name = "Shawl_" .. piece
		p:SetAttribute("Cut", "Body_" .. piece) -- (for the offline camera)
		p.Size, p.Color = size, tint
		sewn(host, p, at)
	end
	local function ball(wide: number, tint: Color3): BasePart
		local p = Instance.new("Part")
		p.Name = "Shawl_knee"
		p.Shape = Enum.PartType.Ball
		p.Size, p.Color = V(wide, wide, wide), tint
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		return p
	end
	-- THE SHAWL: over the head, about the shoulders, and down the back (the hood and the cloak of the kit look the other way)
	local back = CFrame.Angles(0, math.pi, 0)
	local headAt = (here:Inverse() * head.CFrame).Position
	sew("hood", head, V(1.62, 1.86, 1.62), CFrame.new(headAt + V(0, 0.02, 0.12)) * back, shawl)
	sew("mantle", chest, V(2.3, 1.62, 1.62), CFrame.new(0, 4.12, 0.02), shawl)
	sew("cloak", chest, V(1.9, 2.5, 1.2), CFrame.new(0, 3.3, 0.34) * back * CFrame.Angles(math.rad(3), 0, 0), shawl)
	-- A LONG SKIRT OF WOOL: a wide sleeve round each thigh and each shin, so that it goes wherever her legs go
	local function jointAt(name: string): Vector3
		local limb = m:FindFirstChild(name) :: BasePart
		local j = limb:FindFirstChildWhichIsA("Motor6D") :: Motor6D
		assert(j and j.Part0, name .. " has no joint")
		return (here:Inverse() * ((j.Part0 :: BasePart).CFrame * j.C0)).Position
	end
	local wool = Color3.new(shawl.R * 0.78, shawl.G * 0.76, shawl.B * 0.74)
	for _, side in { "Right", "Left" } do
		local hip, knee, ankle = jointAt(side .. "UpperLeg"), jointAt(side .. "LowerLeg"), jointAt(side .. "Foot")
		for i, one in { { hip + V(0, 0.18, 0), knee - V(0, 0.16, 0), side .. "UpperLeg", 1.14 }, { knee + V(0, 0.2, 0), ankle + V(0, 0.1, 0), side .. "LowerLeg", 1.2 } } do
			local a, b, wide = one[1] :: Vector3, one[2] :: Vector3, one[4] :: number
			sew("sleeve", m:FindFirstChild(one[3] :: string) :: BasePart, V((b - a).Magnitude, wide, wide), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), wool)
		end
		-- (the cloth over her knee: without it a bent leg shows the open end of a sleeve)
		sewn(m:FindFirstChild(side .. "UpperLeg") :: BasePart, ball(1.1, wool), CFrame.new(knee))
	end
	if carries then
		local lamp = Instance.new("Part")
		lamp.Name = "Lamp"
		lamp.Size = V(0.5, 0.8, 0.5)
		lamp.Material, lamp.Color = Enum.Material.Neon, Color3.fromRGB(196, 138, 66)
		local hand = m:FindFirstChild("RightHand") :: BasePart
		-- (it hangs straight down when her arm is held out before her, as MournerMotion has her carry it)
		lamp.CFrame = hand.CFrame * CFrame.Angles(math.rad(-CARRY), 0, 0) * CFrame.new(0, -0.85, 0)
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
build("the_mother", Color3.fromRGB(92, 74, 56), true)
print("[Mourner] " .. table.concat(made, ", "))
return table.concat(made, ", ")
