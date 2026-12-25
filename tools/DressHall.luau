--!strict
--[[
	DressHall.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressHall.Source)()      (safe to run again)
	       after LightCastle (wall torches), BuildWards / BuildChambers (what lies about) and BuildKeepInterior (the hall).

	THE LAST THINGS THAT WERE BLOCKS, changed for modelled ones (tools/blender/make_hall.py, asset hall_v1, and make_yard.py, asset
	yard_v1; helmets, arrows and armour are the soldiers' own, ServerStorage.Assets.SoldierKit):

	  Torch           117 wall torches: a forged plate, an arm, a basket of bars, charred brands. The flame, its light and its
	                  name (FireCore) are untouched: scripts find them.
	  Helm + Brim     a ball in a plate, on the ground after every fight: a nasal helmet or a kettle hat.
	  Shaft + Fletch  arrows standing in the earth: the archers' arrow, head in the ground.
	  Shield + Rim + Boss   round shields left lying: boards, rim, boss, straps; every third one hewn open.
	  Dummy           the muster yard's straw men: a sack tied to a post, straw coming out of its cuts.
	  ArmourStand     the armoury's two suits: the soldiers' own mail shirt and coat of plates, on the stand that was there.
	  Hall            the chairs of the high table, plates, goblets, a jug, three candles; the four lights on the pillars (the
	                  same torch); the two braziers (the castle's own, tools/DressProps).

	Old parts are deleted; what they were is read from them first (place, tilt, colour), so a second run finds nothing to do.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local HALL, YARD = 130506544596097, 97218187263181

local decorations = (workspace :: any).Gameplay.Battleground.Decorations :: Instance
local soldier = (ServerStorage :: any).Assets.SoldierKit :: Folder

local M = Enum.Material
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
type Look = { m: Enum.Material, color: Color3, v: string?, r: number? }
local LOOK: { [string]: Look } = {
	Torch_Iron = { m = M.Metal, color = c(118, 112, 106), v = "TLK_OldIron" },
	Torch_Brand = { m = M.Wood, color = c(58, 46, 38), v = "TLK_OakBeam" },
	Shield_Wood = { m = M.Wood, color = c(110, 72, 58), v = "TLK_OakBeam1" },
	Shield_Iron = { m = M.Metal, color = c(126, 120, 114), v = "TLK_OldIron" },
	Broken_Wood = { m = M.Wood, color = c(110, 72, 58), v = "TLK_OakBeam1" },
	Broken_Iron = { m = M.Metal, color = c(126, 120, 114), v = "TLK_OldIron" },
	Chair_Wood = { m = M.Wood, color = c(100, 74, 52), v = "TLK_OakBeam1" },
	Goblet = { m = M.Metal, color = c(150, 146, 138), v = "TLK_OldIron" },
	Plate = { m = M.Metal, color = c(158, 154, 146), v = "TLK_OldIron" },
	Jug = { m = M.Concrete, color = c(124, 90, 66) },
	Candle_Wax = { m = M.SmoothPlastic, color = c(108, 95, 73) },
	Dummy_Sack = { m = M.Fabric, color = c(150, 134, 110), v = "TLK_Burlap" },
	Dummy_Rope = { m = M.Fabric, color = c(116, 98, 74), v = "TLK_Burlap" },
	Dummy_Straw = { m = M.Grass, color = c(236, 214, 166), v = "TLK_Hay" },
	Dummy_Wood = { m = M.Wood, color = c(104, 82, 62), v = "TLK_OakBeam" },
	Candle_Iron = { m = M.Metal, color = c(110, 104, 98), v = "TLK_OldIron" },
}

local kit: { [string]: { p: MeshPart, own: CFrame } } = {}
for stem, asset in { Hall = HALL, Yard = YARD } do
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(asset)
	end)
	local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(asset)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild(stem .. name, true) :: BasePart).Position
	end
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for name, l in LOOK do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		if not d then
			continue
		end
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color, p.Reflectance = l.m, l.v or "", l.color, l.r or 0
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		kit[name] = { p = p, own = frame:ToObjectSpace(d.CFrame) }
	end
	raw:Destroy()
end

local function put(name: string, at: CFrame, parent: Instance, shadow: boolean): MeshPart
	local k = kit[name]
	local p = k.p:Clone()
	p.CFrame = at * k.own
	p.CastShadow = shadow
	p.Parent = parent
	return p
end

-- a piece of the soldiers' kit as something that lies there
local function lay(piece: string, at: CFrame, parent: Instance, only: { [string]: boolean }?, shadow: boolean, scale: number?)
	local m = (soldier:FindFirstChild(piece) :: Model):Clone()
	if scale then
		m:ScaleTo(scale)
	end
	m:PivotTo(at)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and (not only or only[p.Name]) then
			p.Anchored = true
			p.CastShadow = shadow
			if p.Name == "steel" or p.Name == "iron" then
				p.Color = c(120, 112, 104) -- forty years on the ground
			end
			p.Parent = parent
		end
	end
	m:Destroy()
end

-- a helmet that would stand on the tip of its nose guard sinks to its rim
local function settle(g: Instance)
	local kids = g:GetChildren()
	local steel: BasePart? = nil
	for i = #kids, math.max(1, #kids - 2), -1 do
		local p = kids[i]
		if p:IsA("BasePart") and p.Name == "steel" then
			steel = p
		end
	end
	if not steel then
		return
	end
	local s, low = steel.Size / 2, math.huge
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				low = math.min(low, (steel.CFrame * Vector3.new(s.X * x, s.Y * y, s.Z * z)).Y)
			end
		end
	end
	local hit = workspace:Raycast(steel.Position, Vector3.new(0, -4, 0))
	local drop = low - (if hit then hit.Position.Y else 2) + 0.05
	if drop > 0.12 then
		for i = #kids, math.max(1, #kids - 2), -1 do
			local p = kids[i]
			if p:IsA("BasePart") and (p.Name == "steel" or p.Name == "iron" or p.Name == "leather") then
				p.CFrame -= Vector3.new(0, drop, 0)
			end
		end
	end
end

local recording = ChangeHistoryService:TryBeginRecording("DressHall")
local rng = Random.new(1409)
local n = { torches = 0, helms = 0, arrows = 0, shields = 0, chairs = 0, table = 0 }

--==========================================================================
-- wall torches
--==========================================================================
local all = decorations:GetDescendants()
for i, t in all do
	if i % 4000 == 0 then
		task.wait()
	end
	if t.Name ~= "Torch" or not (t:IsA("Model") or t:IsA("Folder")) then
		continue
	end
	local plate, core = t:FindFirstChild("Plate"), t:FindFirstChild("FireCore")
	if not (plate and core and plate:IsA("BasePart") and core:IsA("BasePart")) then
		continue
	end
	-- the plate stood 0.1 off `base`, base 0.2 off the wall; the flame is on the room's side of it
	local out = core.Position - plate.Position
	out = Vector3.new(out.X, 0, out.Z).Unit
	local wall = plate.Position - out * 0.3
	-- the brand's top stood at +3.0 over the plate's middle, 2.0 out; the basket here ends at +1.55, 1.6 out: a third bigger
	local at = CFrame.lookAt(wall + Vector3.new(0, 0.62, 0), wall + Vector3.new(0, 0.62, 0) + out)
	for _, name in { "Plate", "Arm", "Cup", "Brand" } do
		local p = t:FindFirstChild(name)
		if p then
			p:Destroy()
		end
	end
	for _, name in { "Torch_Iron", "Torch_Brand" } do
		local p = put(name, at, t, false)
		p.Size *= 1.15
		p.CFrame = at * CFrame.new(kit[name].own.Position * 1.15) * kit[name].own.Rotation
	end
	core.CFrame = CFrame.new(at * Vector3.new(0, 2.05, -1.98))
	n.torches += 1
end

--==========================================================================
-- what lies about after a fight
--==========================================================================
local function nearest(list: { BasePart }, to: Vector3, reach: number): BasePart?
	local best, d = nil, reach
	for _, p in list do
		if p.Parent and (p.Position - to).Magnitude < d then
			best, d = p, (p.Position - to).Magnitude
		end
	end
	return best
end
local function named(parent: Instance, name: string): { BasePart }
	local l = {}
	for _, p in parent:GetChildren() do
		if p.Name == name and p:IsA("Part") then
			table.insert(l, p)
		end
	end
	return l
end

-- wherever one of these stands: the ground after a fight, the armoury's shelves, a stand, the straw man of the yard
local places: { [Instance]: boolean } = {}
for i, p in decorations:GetDescendants() do
	if i % 4000 == 0 then
		task.wait()
	end
	if (p.Name == "Helm" or p.Name == "Fletch" or p.Name == "Shield") and p:IsA("Part") and p.Parent then
		places[p.Parent] = true
	end
end
for g in places do
	local brims = named(g, "Brim")
	for _, h in named(g, "Helm") do
		local brim = nearest(brims, h.Position, 1.2)
		if not brim then
			continue
		end
		-- `cf` of BuildWards.helmet: the brim is 0.12 over it
		local cf = brim.CFrame * CFrame.new(0, -0.12, 0)
		local kettle = rng:NextNumber() < 0.4
		h:Destroy()
		brim:Destroy()
		lay(if kettle then "helm_kettle" else "helm_nasal", cf * CFrame.new(0, 0.30, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), g, nil, false)
		if g.Name == "Clutter" then
			settle(g)
		end
		n.helms += 1
	end
	local fletch = named(g, "Fletch")
	for _, s in named(g, "Shaft") do
		if s.Size.Magnitude > 3 or #fletch == 0 then
			continue
		end
		-- the tail is the end with the feathers
		local axis = s.CFrame.RightVector
		if s.Size.X < math.max(s.Size.Y, s.Size.Z) then
			axis = if s.Size.Y > s.Size.Z then s.CFrame.UpVector else s.CFrame.LookVector
		end
		local f = nearest(fletch, s.Position, 2)
		if not f then
			continue
		end
		if (f.Position - s.Position):Dot(axis) > 0 then
			axis = -axis -- now it points to the head
		end
		local mid = s.Position
		s:Destroy()
		for _ = 1, 3 do
			local one = nearest(fletch, mid, 1.7)
			if one then
				one:Destroy()
			end
		end
		-- the kit's arrow lies along X; its feathers are at whichever end the mesh `feather` is
		local arrow = soldier:FindFirstChild("arrow") :: Model
		local wood, feather = arrow:FindFirstChild("wood") :: BasePart, arrow:FindFirstChild("feather") :: BasePart
		local pivot = arrow:GetPivot()
		local toHead = pivot:VectorToObjectSpace((wood.Position - feather.Position).Unit)
		local base = CFrame.lookAt(Vector3.zero, axis, if math.abs(axis.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
		local turn = CFrame.lookAt(Vector3.zero, toHead, if math.abs(toHead.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
		local r = base * turn:Inverse()
		local at = CFrame.new(mid) * r * CFrame.new(-pivot:PointToObjectSpace(wood.Position))
		lay("arrow", at, g, { wood = true, feather = true, paint = true }, false)
		n.arrows += 1
	end
	local rims, bosses = named(g, "Rim"), named(g, "Boss")
	for _, s in named(g, "Shield") do
		local rim, boss = nearest(rims, s.Position, 1), nearest(bosses, s.Position, 1.2)
		if not (rim and boss) then
			continue
		end
		-- BuildWards.shield: a cylinder along its own X; the front is the boss's side
		local cf, colour = s.CFrame, s.Color
		if (boss.Position - s.Position):Dot(cf.RightVector) < 0 then
			cf *= CFrame.Angles(0, math.pi, 0)
		end
		s:Destroy()
		rim:Destroy()
		boss:Destroy()
		local stem = if n.shields % 3 == 2 then "Broken" else "Shield"
		local at = CFrame.fromMatrix(cf.Position, cf.UpVector, cf.UpVector:Cross(cf.RightVector), -cf.RightVector) * CFrame.new(0, 0, 0.07) * CFrame.Angles(0, 0, rng:NextNumber(0, 6.28))
		-- the painted ones were bright: old paint on grey wood
		put(stem .. "_Wood", at, g, true).Color = colour:Lerp(c(104, 88, 74), 0.55)
		put(stem .. "_Iron", at, g, false)
		n.shields += 1
	end
end

--==========================================================================
-- the straw men, and the armour on its stands
--==========================================================================
local men, suits = 0, 0
for i, m in decorations:GetDescendants() do
	if i % 4000 == 0 then
		task.wait()
	end
	if m.Name == "Dummy" and m:FindFirstChild("Chest") then
		local neck, socket = m:FindFirstChild("Neck") :: BasePart, m:FindFirstChild("Socket") :: BasePart
		local helmed = m:FindFirstChild("steel") ~= nil or m:FindFirstChild("Helm") ~= nil
		local kettle = m:FindFirstChild("leather") ~= nil
		local floor = socket.Position - Vector3.new(0, socket.Size.Y / 2, 0)
		local look, up = neck.CFrame.LookVector, neck.CFrame.UpVector
		-- they all ended up leaning; this one stands on two sleepers, so it leans less
		up = Vector3.yAxis:Lerp(up, 0.35).Unit
		local at = CFrame.lookAt(floor - Vector3.new(0, 0.07, 0), floor - Vector3.new(0, 0.07, 0) + (look - up * look:Dot(up)).Unit, up)
		m:ClearAllChildren()
		for _, name in { "Dummy_Sack", "Dummy_Rope", "Dummy_Straw", "Dummy_Wood" } do
			put(name, at, m, name == "Dummy_Sack" or name == "Dummy_Wood")
		end
		if helmed then
			lay(if kettle then "helm_kettle" else "helm_nasal", at * CFrame.new(0.11, 6.02, -0.09) * CFrame.Angles(math.rad(-6), math.rad(8), math.rad(-7)), m, nil, true, 1.45)
		end
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Anchored = true
		body.Transparency = 1
		body.Size = Vector3.new(1.7, 6.8, 1.5)
		body.CFrame = at * CFrame.new(0, 3.4, 0)
		body.CanTouch, body.CastShadow = false, false
		body.Parent = m
		men += 1
	elseif m.Name == "ArmourStand" and m:FindFirstChild("Mail") then
		local base, post, shoulders = m:FindFirstChild("Base") :: BasePart, m:FindFirstChild("Post") :: BasePart, m:FindFirstChild("Shoulders") :: BasePart
		local kettle = m:FindFirstChild("leather") ~= nil
		local at = CFrame.lookAt(shoulders.Position, shoulders.Position + base.CFrame.LookVector)
		for _, p in m:GetChildren() do
			if p ~= base and p ~= post and p ~= shoulders then
				p:Destroy()
			end
		end
		shoulders.Size = Vector3.new(1.9, 0.26, 0.26)
		local k = 1.22
		if kettle then -- a coat of plates, with its shoulders
			lay("torso_brigandine", at * CFrame.new(0, -0.92, 0), m, nil, true, k)
			for _, side in { -1, 1 } do
				lay(if side < 0 then "pauldron_l" else "pauldron_r", at * CFrame.new(side * 1.12, -0.42, 0), m, nil, true, k)
			end
		else -- a mail shirt with its hood
			lay("torso_hauberk", at * CFrame.new(0, -0.92, 0), m, nil, true, k)
			lay("coif_mail", at * CFrame.new(0, 0.62, 0), m, nil, true, k)
		end
		lay(if kettle then "helm_kettle" else "helm_nasal", at * CFrame.new(0, 0.66, 0), m, nil, true, k)
		local form = Instance.new("Part") -- the turned block a helmet stands on
		form.Name = "Form"
		form.Shape = Enum.PartType.Ball
		form.Size = Vector3.one * 0.86
		form.CFrame = at * CFrame.new(0, 0.80, 0)
		form.Material, form.MaterialVariant, form.Color = post.Material, post.MaterialVariant, post.Color
		form.Anchored, form.CanCollide, form.CanTouch = true, false, false
		form.Parent = m
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Anchored = true
		body.Transparency = 1
		body.Size = Vector3.new(2.3, 5.4, 1.3)
		body.CFrame = at * CFrame.new(0, -2.2, 0)
		body.CanTouch, body.CastShadow = false, false
		body.Parent = m
		suits += 1
	end
end

--==========================================================================
-- the high table (area 9)
--==========================================================================
local hall = decorations:FindFirstChild("Area9") and (decorations :: any).Area9:FindFirstChild("Hall", true)
if hall then
	for _, ch in hall:GetChildren() do
		if ch.Name ~= "Chair" or #ch:GetChildren() < 5 then
			continue
		end
		-- the seat is the flat square one, the back the one that is tall and wide
		local seat: BasePart?, back: BasePart? = nil, nil
		for _, p in ch:GetChildren() do
			if p:IsA("BasePart") then
				if math.abs(p.Size.X - 2.2) < 0.05 and math.abs(p.Size.Z - 2.2) < 0.05 then
					seat = p
				elseif p.Size.X > 2 and p.Size.Y > 2.4 then
					back = p
				end
			end
		end
		if not (seat and back) then
			continue
		end
		-- its front is away from the back; its floor 2.2 under the seat's middle
		local up = seat.CFrame.UpVector
		local front = seat.Position - back.Position
		front = (front - up * front:Dot(up)).Unit
		local floor = seat.Position - up * 2.2
		ch:ClearAllChildren()
		local at = CFrame.lookAt(floor, floor + front, up)
		put("Chair_Wood", at, ch, true)
		-- simple bodies: the seat and its back
		local solid = Instance.new("Part")
		solid.Name = "Body"
		solid.Anchored = true
		solid.Transparency = 1
		solid.Size = Vector3.new(2.2, 2.3, 2.2)
		solid.CFrame = at * CFrame.new(0, 1.15, 0)
		solid.CanTouch = false
		solid.CastShadow = false
		solid.Parent = ch
		n.chairs += 1
	end
	-- the pillars' lights: a box and a cylinder each
	for _, cup in named(hall, "SconceCup") do
		local bracket = nearest(named(hall, "SconceBracket"), cup.Position, 1.6)
		local flame = nearest(named(hall, "Flame"), cup.Position, 1.6)
		if bracket and flame then
			local out = Vector3.new(cup.Position.X - bracket.Position.X, 0, 0).Unit
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { cup, bracket, flame }
			local hit = workspace:Raycast(bracket.Position + out * 3, -out * 8, params)
			local wall = if hit then hit.Position else bracket.Position - out * 0.7
			local at = CFrame.lookAt(wall, wall + out)
			put("Torch_Iron", at, hall, false)
			put("Torch_Brand", at, hall, false)
			flame.CFrame = CFrame.new(at * Vector3.new(0, 1.75, -1.72))
			cup:Destroy()
			bracket:Destroy()
			n.torches += 1
		end
	end
	-- the braziers by the door
	local props = (ServerStorage :: any).Assets:FindFirstChild("PropsRaw")
	for _, bowl in named(hall, "BrazierBowl") do
		local stem = nearest(named(hall, "BrazierStem"), bowl.Position, 3)
		local basket, coal = props and props:FindFirstChild("Brazier_Iron", true), props and props:FindFirstChild("Brazier_Coal", true)
		if stem and basket and coal then
			local floor = Vector3.new(bowl.Position.X, stem.Position.Y - stem.Size.X / 2, bowl.Position.Z)
			for _, from in { basket, coal } do
				local p = (from :: MeshPart):Clone()
				p:ClearAllChildren()
				local iron = from == basket
				p.TextureID = ""
				p.Material = if iron then M.Metal else M.Slate
				p.MaterialVariant = if iron then "TLK_OldIron" else ""
				p.Color = if iron then c(118, 112, 106) else c(44, 38, 36)
				p.Size *= Vector3.new(1.1, 1.06, 1.1)
				p.CFrame = CFrame.new(floor + (from :: MeshPart).Position * Vector3.new(1.1, 1.06, 1.1))
				p.Anchored = true
				p.CanCollide = iron
				p.CanTouch = false
				p.Name = if iron then "Basket" else "Coal"
				p.Parent = hall
			end
			local flame = nearest(named(hall, "Flame"), bowl.Position, 2.5)
			if flame then
				flame.CFrame = CFrame.new(floor + Vector3.new(0, 4.2, 0))
			end
			bowl:Destroy()
			stem:Destroy()
		end
	end
	local t = hall:FindFirstChild("Table")
	if t then
		for _, p in t:GetChildren() do
			if not p:IsA("Part") then
				continue
			end
			if p.Name == "Plate" then
				put("Plate", CFrame.new(p.Position.X, p.Position.Y - 0.09, p.Position.Z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), t, false)
				p:Destroy()
				n.table += 1
			elseif p.Name == "Goblet" then
				local tipped = math.abs(p.CFrame.RightVector.Y) < 0.8
				local top = p.Position.Y - (if tipped then 0.5 else 0.45)
				local at = CFrame.new(p.Position.X, top, p.Position.Z)
				-- one lies on its side: on the edge of its foot and of its bowl
				put("Goblet", if tipped then at * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0.7, 0) * CFrame.Angles(math.rad(-90), 0, 0) else at, t, false)
				p:Destroy()
				n.table += 1
			elseif p.Name == "Candle" then
				local at = CFrame.new(p.Position.X, p.Position.Y - 0.7, p.Position.Z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
				put("Candle_Wax", at, t, false)
				put("Candle_Iron", at, t, false)
				local flame: BasePart? = nil
				for _, f in t:GetChildren() do
					if f.Name == "CandleFlame" and f:IsA("BasePart") and math.abs(f.Position.Z - p.Position.Z) < 0.5 then
						flame = f
					end
				end
				if flame then
					flame.CFrame = at * CFrame.new(0.03, 1.40, 0.01)
					flame.Size = Vector3.new(0.09, 0.26, 0.09)
					if flame:IsA("Part") then
						flame.Shape = Enum.PartType.Block
						local mesh = flame:FindFirstChildOfClass("SpecialMesh") or Instance.new("SpecialMesh")
						mesh.MeshType = Enum.MeshType.Sphere
						mesh.Parent = flame
					end
					flame.Color = c(255, 196, 104)
				end
				p:Destroy()
				n.table += 1
			end
		end
		if not t:FindFirstChild("Jug") then
			local top = t:FindFirstChild("Top") :: BasePart
			put("Jug", CFrame.new(top.Position.X + 0.7, top.Position.Y + top.Size.Y / 2, top.Position.Z + 1.7) * CFrame.Angles(0, 0.9, 0), t, true)
		end
	end
end

-- the barrows and carts are good models in new white wood, bright as linen under the moon: the same picture, darker
local worn = 0
for _, p in decorations:GetDescendants() do
	if p:IsA("MeshPart") and p.TextureID ~= "" and not p:FindFirstChildOfClass("SurfaceAppearance") then
		local up = p.Parent and p.Parent.Parent
		if up and (up.Name == "Wheelbarrow" or up.Name == "Cart") then
			local s = Instance.new("SurfaceAppearance")
			s.ColorMap = p.TextureID
			s.Color = c(150, 124, 102)
			s.Parent = p
			worn += 1
		end
	elseif p:IsA("BasePart") and p.Material == M.Fabric and p.MaterialVariant == "" and (p.Name == "Roll" or p.Name == "Notice" or p.Name == "Map") then
		p.Material, p.MaterialVariant = M.Plaster, "TLK_Parchment" -- Fabric reads as bark on a thing this small
		p.Color = p.Color:Lerp(c(98, 84, 64), 0.7)
	elseif p:IsA("BasePart") and p.Material == M.Fabric and p.Name == "Book" then
		p.Material, p.Color = M.Leather, p.Color:Lerp(c(70, 44, 34), 0.5)
	elseif p:IsA("BasePart") and p.Name == "Manure" then
		p.Color = c(118, 94, 70) -- it was so black that it looked like a hole in the ground
	end
end

-- the chancery's rolls were six cylinders sunk to the middle in the table: a heap of real ones (the scribe's own, tools/BuildScribe),
-- at one end, so that the last writ has the bare board
local chancery = (decorations :: any).Area9:FindFirstChild("Chancery")
local heap = (decorations :: any).Area9:FindFirstChild("Scroll_Heap", true)
if chancery and heap and chancery:FindFirstChild("Roll") then
	local box, size = (chancery.Table :: Model):GetBoundingBox()
	for _, p in chancery:GetChildren() do
		if p.Name == "Roll" then
			p:Destroy()
		end
	end
	local h = heap:Clone()
	h.CFrame = box * CFrame.new(2.45, size.Y / 2 + h.Size.Y / 2 - 0.02, -0.75) * CFrame.Angles(0, 0.4, 0) * heap.CFrame.Rotation
	h.CanCollide = false
	h.Parent = chancery
end
-- strips of linen, not of slate (DressPrisoner, run after this one, puts modelled rolls in their place)
for _, p in (decorations :: any).Area8.Camp:GetChildren() do
	if p.Name == "Bandage" and p:IsA("BasePart") then
		p.Material, p.MaterialVariant, p.Color = M.Fabric, "TLK_Burlap", c(196, 184, 160)
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return ("[DressHall] %d torches, %d helmets, %d arrows, %d shields, %d chairs, %d things on the table, %d barrows and carts, %d straw men, %d suits of armour"):format(n.torches, n.helms, n.arrows, n.shields, n.chairs, n.table, worn, men, suits)
