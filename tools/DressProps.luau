--!strict
--[[
	DressProps.luau (2026-12-24)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressProps.Source)()      (safe to run again)

	What was still a box or a stack of cylinders becomes a modelled mesh (tools/blender/make_props.py, asset castle_props_v1):

	  stakes and the palisade  pointed logs, hewn by an axe          tower roofs   a shingled cone instead of nine discs
	  dead trees               a trunk with roots, limbs, twigs      flags         cloth with folds, the chevron sewn on it
	  the forecourt's kings    robe, mantle, beard, crown, sword     the garden    dead hedges with bare twigs
	  fire baskets             iron straps on three legs, coals      the carriage  a coach with gilt and one broken wheel
	  tents                    canvas that sags, tied-back flaps     rubble        broken stones instead of small blocks
	  wheels                   felloes, spokes, hub and iron tyre

	HOW    The first run copies the uploaded model into ServerStorage.Assets.PropsRaw (Rojo does not own Assets). Every new
	       part keeps the NAME, the colour and the place of what it replaces. What a player walks into stays a simple shape:
	       a tree keeps its trunk and a hedge its block as an invisible collider, a tent and a statue get a hull.

	NOTE: a tool, not game code. Not synced by Rojo. Run tools/OptimiseCastle.luau after it.
]]

local InsertService = game:GetService("InsertService")
local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET = 118694719078057
local BARK = { "rbxassetid://127162128439391", "rbxassetid://102653183518957" } -- no roughness map: Roblox refused it

local gameplay = workspace:FindFirstChild("Gameplay")
local bg = gameplay and gameplay:FindFirstChild("Battleground")
assert(bg, "DressProps: no Gameplay.Battleground — is this the Forgotten Lands place?")

local assets = ServerStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ServerStorage
local raw = assets:FindFirstChild("PropsRaw")
if not raw then
	raw = InsertService:LoadAsset(ASSET)
	raw.Name = "PropsRaw"
	raw.Parent = assets
end

local M = Enum.Material
local rng = Random.new(1224)
local recording = ChangeHistoryService:TryBeginRecording("DressProps")

-- a bark for everything that grew here
do
	local v = MaterialService:FindFirstChild("TLK_Bark", true)
	if not v then
		v = Instance.new("MaterialVariant")
		v.Name = "TLK_Bark"
		v.BaseMaterial = M.Wood
		v.Parent = MaterialService
	end
	local mv = v :: any
	mv.ColorMap, mv.NormalMap = BARK[1], BARK[2]
	mv.StudsPerTile = 4
	-- tent cloth: the sack's own weave, but as fine as canvas is
	local c = MaterialService:FindFirstChild("TLK_Canvas", true)
	local from = MaterialService:FindFirstChild("TLK_Burlap", true) :: any
	if not c and from then
		c = from:Clone()
		c.Name = "TLK_Canvas"
		c.Parent = MaterialService
	end
	if c and from then
		local v2 = c :: any
		v2.ColorMap, v2.NormalMap, v2.RoughnessMap = from.ColorMap, from.NormalMap, from.RoughnessMap
		v2.StudsPerTile = 1.2
	end
end

-- the frame the models were built in (the importer turns a glTF half a turn)
local function mark(name: string): Vector3
	return (raw:FindFirstChild("Props_" .. name, true) :: BasePart).Position
end
local FRAME: CFrame
do
	local o = mark("M0")
	local x = (mark("MX") - o).Unit
	local y = mark("MY") - o
	y = (y - x * y:Dot(x)).Unit
	FRAME = CFrame.fromMatrix(o, x, y, x:Cross(y))
end

type Kit = { source: MeshPart, at: CFrame, size: Vector3 }
local kit: { [string]: Kit } = {}
for _, d in raw:GetDescendants() do
	if d:IsA("MeshPart") then
		local at = FRAME:ToObjectSpace(d.CFrame)
		-- the size along the BUILT axes (the turn is a half turn, so the same numbers)
		kit[d.Name] = { source = d, at = at, size = d.Size }
	end
end

local made = 0
type Look = { material: Enum.Material, variant: string?, color: Color3, collide: string?, reflect: number? }

-- puts a mesh so that its own origin stands at `cf`, stretched by `scale` along the built axes
local function put(name: string, cf: CFrame, scale: Vector3, look: Look, parent: Instance, called: string?): MeshPart
	local k = kit[name]
	local p = k.source:Clone()
	p.Name = called or name
	p.Size = k.size * scale
	p.CFrame = cf * CFrame.new(k.at.Position * scale) * k.at.Rotation
	p.Anchored = true
	p.Material = look.material
	p.MaterialVariant = look.variant or ""
	p.Color = look.color
	p.Reflectance = look.reflect or 0
	p.TextureID = ""
	local c = look.collide
	p.CanCollide = c ~= nil
	p.CanQuery = c ~= nil
	p.CanTouch = false
	p.CollisionFidelity = if c == "Hull" then Enum.CollisionFidelity.Hull elseif c == "Precise" then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box
	p.RenderFidelity = Enum.RenderFidelity.Automatic
	p.CastShadow = true
	p:SetAttribute("TLK_Prop", true)
	p.Parent = parent
	made += 1
	return p
end

local function plain(p: BasePart): boolean
	return #CollectionService:GetTags(p) == 0
end

local function jitter(c: Color3, by: number): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, s, math.clamp(v * (1 + rng:NextNumber(-by, by)), 0, 1))
end

-- an invisible collider: the old part keeps doing the one thing it was good at
local function ghost(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
	p.Material = M.SmoothPlastic
	p.MaterialVariant = ""
end

local function kids(m: Instance, name: string): { BasePart }
	local out = {}
	for _, d in m:GetChildren() do
		if d:IsA("Part") and d.Name == name then
			table.insert(out, d)
		end
	end
	return out
end

local count: { [string]: number } = {}
local function tally(k: string)
	count[k] = (count[k] or 0) + 1
end

local models: { Model } = {}
for _, d in bg:GetDescendants() do
	if d:IsA("Model") then
		table.insert(models, d)
	end
end

local function base(name: string): string
	return (string.gsub(name, "%d+$", ""))
end

------------------------------------------------------------------------------------------------------------------------
-- logs with a point
------------------------------------------------------------------------------------------------------------------------
local function logs(m: Model, shaft: string, pair: string, over: number)
	local points = kids(m, "Point")
	if #points == 0 then
		return
	end
	for _, s in kids(m, shaft) do
		if (s :: Part).Shape ~= Enum.PartType.Cylinder then
			continue
		end
		local up = s.CFrame.XVector
		if up.Y < 0 then
			up = -up
		end
		local len = s.Size.X + over
		local foot = s.Position - up * (s.Size.X / 2)
		local side = up:Cross(Vector3.new(rng:NextNumber(-1, 1), 0.1, rng:NextNumber(-1, 1))).Unit
		local cf = CFrame.fromMatrix(foot, side, up)
		local name = pair .. (if rng:NextNumber() < 0.5 then "_A" else "_B")
		local k = kit[name]
		local thick = s.Size.Y / k.size.X * 1.12
		put(name, cf, Vector3.new(thick, len / k.size.Y, thick), { material = M.Wood, variant = if rng:NextNumber() < 0.5 then "TLK_OakBeam" else "TLK_OakBeam2", color = jitter(s.Color, 0.12), collide = "Box" }, m, shaft)
		s:Destroy()
		tally(shaft)
	end
	for _, p in points do
		p:Destroy()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- dead trees
------------------------------------------------------------------------------------------------------------------------
local TREES = { "DeadTree_A", "DeadTree_B", "DeadTree_C" }
local TALL = { DeadTree_A = 26.9, DeadTree_B = 22.6, DeadTree_C = 26.0 }
local WIDE = { DeadTree_A = 1.15, DeadTree_B = 0.95, DeadTree_C = 1.35 }
local treeAt = 0
local function deadTree(m: Model)
	local trunk = kids(m, "Trunk")[1]
	if not trunk or trunk.Transparency == 1 then
		return
	end
	local cf, size = m:GetBoundingBox()
	local up = trunk.CFrame.XVector
	if up.Y < 0 then
		up = -up
	end
	local foot = trunk.Position - up * (trunk.Size.X / 2)
	local top = cf.Position.Y + size.Y / 2
	-- (a turned model's box can be higher than the tree: the highest branch end is the truth)
	top = -math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			top = math.max(top, d.Position.Y + math.abs(d.CFrame.XVector.Y) * d.Size.X / 2)
		end
	end
	treeAt += 1
	local name = TREES[(treeAt - 1) % 3 + 1]
	local tall = math.max(9, (top - foot.Y) * 1.12)
	local k = tall / TALL[name]
	local thick = math.clamp((trunk.Size.Y / 2) / (WIDE[name] * k), 0.85, 1.3) * k
	local color = jitter(Color3.fromRGB(150, 140, 128), 0.08)
	put(name, CFrame.new(foot.X, foot.Y + 0.1, foot.Z) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0), Vector3.new(thick, k, thick), { material = M.Wood, variant = "TLK_Bark", color = color }, m, "Wood")
	for _, d in m:GetChildren() do
		if d:IsA("Part") and (d.Name == "Branch" or d.Name == "Root") then
			d:Destroy()
		end
	end
	ghost(trunk)
	tally("dead tree")
end

------------------------------------------------------------------------------------------------------------------------
-- the kings
------------------------------------------------------------------------------------------------------------------------
local function statue(m: Model)
	local robe = kids(m, "Robe")[1]
	local head = kids(m, "Head")[1]
	local chest = kids(m, "Chest")[1]
	local blade = kids(m, "Blade")[1]
	if not (robe and chest and blade) then
		return
	end
	local up = robe.CFrame.XVector
	if (chest.Position - robe.Position):Dot(up) < 0 then
		up = -up
	end
	local front = blade.Position - robe.Position
	front = (front - up * front:Dot(up)).Unit
	local foot = robe.Position - up * (robe.Size.X / 2)
	local cf = CFrame.fromMatrix(foot, front:Cross(up), up, -front)
	local p = put("Statue_King", cf, Vector3.one, { material = M.Slate, color = robe.Color, collide = "Hull" }, m, "King")
	if math.abs(up.Y) < 0.7 then
		-- the fallen one: laid on the ground, not in it
		local low = math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					low = math.min(low, (p.CFrame * (p.Size / 2 * Vector3.new(sx, sy, sz))).Y)
				end
			end
		end
		p.CFrame += Vector3.new(0, 2 - low - 0.45, 0)
	end
	if head then
		head:Destroy()
	end
	for _, d in m:GetChildren() do
		if d:IsA("Part") then
			d:Destroy()
		end
	end
	tally("king")
end

------------------------------------------------------------------------------------------------------------------------
-- fire baskets
------------------------------------------------------------------------------------------------------------------------
local function brazier(m: Model)
	local bowl = kids(m, "Bowl")[1]
	if not bowl or not plain(bowl) then
		return
	end
	local low = math.huge
	for _, l in kids(m, "Leg") do
		for _, s in { -0.5, 0.5 } do
			low = math.min(low, (l.CFrame * Vector3.new(0, 0, l.Size.Z * s)).Y, (l.CFrame * Vector3.new(0, l.Size.Y * s, 0)).Y, (l.CFrame * Vector3.new(l.Size.X * s, 0, 0)).Y)
		end
	end
	if low == math.huge then
		low = bowl.Position.Y - 2.6
	end
	local top = bowl.Position.Y + bowl.Size.X / 2
	local ky = (top - low) / 3.5
	local kx = bowl.Size.Y / 2.55
	local cf = CFrame.new(bowl.Position.X, low, bowl.Position.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	put("Brazier_Iron", cf, Vector3.new(kx, ky, kx), { material = M.CorrodedMetal, variant = "TLK_Iron", color = Color3.fromRGB(92, 86, 82), collide = "Hull" }, m, "Basket")
	put("Brazier_Coal", cf, Vector3.new(kx * 0.98, ky, kx * 0.98), { material = M.Slate, color = Color3.fromRGB(44, 38, 36) }, m, "Coal")
	for _, d in m:GetChildren() do
		if d:IsA("Part") and (d.Name == "Leg" or d.Name == "Bowl" or d.Name == "Coal") then
			d:Destroy()
		elseif d:IsA("Part") and d.Name == "Coals" then
			d.Size = Vector3.new(1.9 * kx, 0.72, 1.9 * kx)
			d.CFrame = CFrame.new(bowl.Position.X, low + 3.3 * ky, bowl.Position.Z)
			d.Color = Color3.fromRGB(255, 120, 40)
		end
	end
	tally("fire basket")
end

------------------------------------------------------------------------------------------------------------------------
-- tents
------------------------------------------------------------------------------------------------------------------------
local function tent(m: Model)
	local cloth = kids(m, "Canvas")
	local ridge = kids(m, "Ridge")[1]
	if #cloth < 4 or not ridge then
		return
	end
	local along = ridge.CFrame.XVector
	along = Vector3.new(along.X, 0, along.Z).Unit
	local x0, x1, y0, y1, half = math.huge, -math.huge, math.huge, -math.huge, 0
	local across = along:Cross(Vector3.yAxis)
	for _, c in cloth do
		for _, sx in { -0.5, 0.5 } do
			for _, sz in { -0.5, 0.5 } do
				local w = c.CFrame * Vector3.new(c.Size.X * sx, 0, c.Size.Z * sz)
				local r = w - ridge.Position
				x0, x1 = math.min(x0, r:Dot(along)), math.max(x1, r:Dot(along))
				y0, y1 = math.min(y0, w.Y), math.max(y1, w.Y)
				half = math.max(half, math.abs(r:Dot(across)))
			end
		end
	end
	local L, H, W = x1 - x0, y1 - y0, half * 2
	local mid = ridge.Position + along * ((x0 + x1) / 2)
	local color = Color3.fromRGB(186, 172, 146)
	local look: Look = { material = M.Fabric, variant = "TLK_Canvas", color = color, collide = "Precise" }
	-- the open end (+X of the model) looks at the road
	local out = if (Vector3.zero - Vector3.new(mid.X, 0, 0)):Dot(along) >= 0 then along else -along
	local cf = CFrame.fromMatrix(Vector3.new(mid.X, y0, mid.Z), out, Vector3.yAxis)
	if H < 2.6 then
		look.collide = nil
		put("Tent_Fallen", cf, Vector3.new(L / 10, 1.15, W / 11), look, m, "Canvas")
		ridge.Transparency = 1
		ridge.CanCollide = false
	else
		put("Tent_Canvas", cf, Vector3.new((L + 0.3) / 10, (H + 0.1) / 5, W / 8), look, m, "Canvas")
	end
	for _, c in cloth do
		c:Destroy()
	end
	tally("tent")
end

------------------------------------------------------------------------------------------------------------------------
-- wheels
------------------------------------------------------------------------------------------------------------------------
local function wheel(cf: CFrame, dia: number, color: Color3, parent: Instance)
	local k = dia / 2
	put("Wheel_Wood", cf, Vector3.new(k * 0.9, k, k), { material = M.Wood, variant = "TLK_OakBeam", color = color, collide = "Box" }, parent, "Wheel")
	put("Wheel_Iron", cf, Vector3.new(k * 0.9, k, k), { material = M.CorrodedMetal, variant = "TLK_Iron", color = Color3.fromRGB(88, 80, 76) }, parent, "Tyre")
	tally("wheel")
end

------------------------------------------------------------------------------------------------------------------------
-- the carriage: one wheel off, the body down on that corner
------------------------------------------------------------------------------------------------------------------------
local function carriage(m: Model)
	local body = kids(m, "Body")[1]
	if not body then
		return
	end
	local ground = 2
	-- it runs along its longest level side (the old body's axes are turned any way)
	local long, along = 0, Vector3.zAxis
	for axis, len in { [body.CFrame.XVector] = body.Size.X, [body.CFrame.YVector] = body.Size.Y, [body.CFrame.ZVector] = body.Size.Z } do
		if math.abs(axis.Y) < 0.6 and len > long then
			long, along = len, Vector3.new(axis.X, 0, axis.Z).Unit
		end
	end
	local yaw = CFrame.fromMatrix(Vector3.new(body.Position.X, ground, body.Position.Z), Vector3.yAxis:Cross(along), Vector3.yAxis, along)
	local lean = yaw * CFrame.new(-2.95, 0, -3.3) * CFrame.Angles(math.rad(3.5), 0, math.rad(-5)) * CFrame.new(2.95, 0, 3.3)
	local wood = Color3.fromRGB(110, 76, 58)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d:Destroy()
		end
	end
	put("Carriage_Wood", lean, Vector3.one, { material = M.Wood, variant = "TLK_OakBeam1", color = wood, collide = "Hull" }, m, "Body")
	put("Carriage_Trim", lean, Vector3.one, { material = M.Metal, color = Color3.fromRGB(176, 140, 74), reflect = 0.05 }, m, "Trim")
	put("Carriage_Roof", lean, Vector3.one, { material = M.Leather, color = Color3.fromRGB(74, 26, 28), collide = "Hull" }, m, "Roof")
	put("Carriage_Dark", lean, Vector3.one, { material = M.SmoothPlastic, color = Color3.fromRGB(12, 11, 13) }, m, "Window")
	for _, at in { { -2.95, -3.3 }, { 2.95, 3.3 }, { -2.95, 3.3 } } do
		wheel(lean * CFrame.new(at[1], 2, at[2]), 4, wood, m)
	end
	-- the fourth lies where it rolled
	wheel(yaw * CFrame.new(6.4, 0.3, -5.6) * CFrame.Angles(0, 0.6, math.rad(86)), 4, wood, m)
	tally("carriage")
end

------------------------------------------------------------------------------------------------------------------------
-- roofs: every stack of discs with one axis
------------------------------------------------------------------------------------------------------------------------
local function roof(m: Model, name: string)
	local stacks: { [string]: { BasePart } } = {}
	for _, p in kids(m, name) do
		if (p :: Part).Shape == Enum.PartType.Cylinder and math.abs(p.CFrame.XVector.Y) > 0.95 then
			local key = ("%d,%d"):format(math.round(p.Position.X), math.round(p.Position.Z))
			stacks[key] = stacks[key] or {}
			table.insert(stacks[key], p)
		end
	end
	for _, s in stacks do
		if #s < 3 then
			continue
		end
		local wide, low, high = 0, math.huge, -math.huge
		for _, p in s do
			wide = math.max(wide, p.Size.Y)
			low = math.min(low, p.Position.Y - p.Size.X / 2)
			high = math.max(high, p.Position.Y + p.Size.X / 2)
		end
		local r = wide / 2 * 1.06
		local tall = (high - low) * 1.12
		put("Roof_Cone", CFrame.new(s[1].Position.X, low, s[1].Position.Z), Vector3.new(r, tall, r), { material = M.RoofShingles, variant = "TLK_Shingles" .. rng:NextInteger(1, 3), color = jitter(Color3.fromRGB(104, 88, 78), 0.06) }, m, name)
		for _, p in s do
			p:Destroy()
		end
		tally("tower roof")
	end
end

------------------------------------------------------------------------------------------------------------------------
-- flags
------------------------------------------------------------------------------------------------------------------------
local function flag(m: Model)
	local cloth = kids(m, "Cloth")[1]
	local charge = kids(m, "Charge")[1]
	if not cloth or not charge or cloth.Size.Z > 0.6 then
		return
	end
	local band = kids(m, "Band")[1]
	local rags = kids(m, "Rag")
	local cf = cloth.CFrame
	-- the face it shows: where the charge is sewn
	local face = cf.ZVector * (if (charge.Position - cloth.Position):Dot(cf.ZVector) >= 0 then 1 else -1)
	local top = cf * CFrame.new(0, cloth.Size.Y / 2, 0)
	local torn = #rags > 0
	local w, h = cloth.Size.X, cloth.Size.Y
	if torn then
		h += 1.4
	end
	local up = cf.YVector
	local at = CFrame.fromMatrix(top.Position + face * (w * 0.045), up:Cross(face), up, face)
	local depth = math.min(w, 5)
	put(if torn then "FlagTorn_Cloth" else "Flag_Cloth", at, Vector3.new(w, h, depth), { material = M.Fabric, color = cloth.Color }, m, "Cloth")
	put(if torn then "FlagTorn_Sign" else "Flag_Sign", at, Vector3.new(w, h, depth), { material = M.Fabric, color = charge.Color }, m, "Charge")
	cloth:Destroy()
	for _, d in m:GetChildren() do
		if d:IsA("Part") and (d.Name == "Charge" or d.Name == "Rag") then
			d:Destroy()
		end
	end
	if band then
		band:Destroy()
	end
	tally("flag")
end

------------------------------------------------------------------------------------------------------------------------
-- hedges and rubble (single parts)
------------------------------------------------------------------------------------------------------------------------
local function hedge(p: BasePart)
	if p.Transparency == 1 then
		return
	end
	local n = 2
	local each = p.Size.Z / n
	for i = 1, n do
		local at = p.CFrame * CFrame.new(0, -p.Size.Y / 2, -p.Size.Z / 2 + each * (i - 0.5)) * CFrame.Angles(0, math.pi / 2 + (if i % 2 == 0 then math.pi else 0), 0)
		put(if i % 2 == 0 then "Hedge_A" else "Hedge_B", at, Vector3.new(each / 7.9, p.Size.Y / 1.8, p.Size.X / 1.4), { material = M.Wood, variant = "TLK_Bark", color = jitter(Color3.fromRGB(112, 98, 78), 0.1) }, p.Parent :: Instance, "Twigs")
	end
	ghost(p)
	tally("hedge")
end

local RUBBLE = { "Rubble_A", "Rubble_B", "Rubble_C", "Rubble_D" }
local function rubble(p: BasePart)
	local name = RUBBLE[rng:NextInteger(1, 4)]
	local s = p.Size * 1.14 / kit[name].size
	local q = put(name, p.CFrame, s, { material = p.Material, variant = p.MaterialVariant, color = p.Color, collide = if p.CanCollide then "Hull" else nil }, p.Parent :: Instance, p.Name)
	q.CanQuery = p.CanQuery
	q.CastShadow = p.CastShadow
	p:Destroy()
	tally("stone")
end

------------------------------------------------------------------------------------------------------------------------
for i, m in models do
	if i % 400 == 0 then
		task.wait()
	end
	if not m.Parent then
		continue
	end
	local n = base(m.Name)
	if n == "Stakes" then
		logs(m, "Stake", "Stake", 0.85)
	elseif n == "Palisade" then
		logs(m, "Log", "Pale", 1.1)
	elseif n == "DeadTree" then
		deadTree(m)
	elseif n == "Figure" then
		statue(m)
	elseif n == "Brazier" or n == "GraveBrazier" then
		brazier(m)
	elseif n == "Tent" or n == "CommandTent" then
		tent(m)
	elseif n == "RoyalCarriage" then
		carriage(m)
	elseif n == "Banner" then
		flag(m)
	end
	if n == "Mangonel" or n == "Props" or n == "Hollow" or n == "MineCart" then
		for _, w in kids(m, "Wheel") do
			if (w :: Part).Shape == Enum.PartType.Cylinder and #w:GetChildren() == 0 then
				wheel(w.CFrame, w.Size.Y, w.Color, m)
				w:Destroy()
			end
		end
	end
	roof(m, "Roof")
	roof(m, "Cap")
end

local parts: { BasePart } = {}
for _, d in bg:GetDescendants() do
	if d:IsA("Part") and (d.Shape == Enum.PartType.Block or (d.Name == "Stone" and d.Shape == Enum.PartType.Ball)) then
		table.insert(parts, d)
	end
end
for i, p in parts do
	if i % 500 == 0 then
		task.wait()
	end
	if p.Name == "Hedge" then
		hedge(p)
	elseif p.Name == "Stone" and (p :: Part).Shape == Enum.PartType.Ball and #p:GetChildren() == 0 then
		-- a round pebble was a perfect ball: a fieldstone, lying as it fell
		p.CFrame *= CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
		rubble(p)
	elseif (p.Name == "Rubble" or p.Name == "Loose") and p.Material == M.Slate and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 6 and #p:GetChildren() == 0 and plain(p) and next(p:GetAttributes()) == nil and not p:FindFirstAncestor("Cellar") then
		rubble(p)
	end
end
for _, d in bg:GetDescendants() do
	if d:IsA("Part") and d.Name == "Topiary" then
		put("DeadTree_B", CFrame.new(d.Position.X, 2, d.Position.Z), Vector3.new(0.2, 0.24, 0.2), { material = M.Wood, variant = "TLK_Bark", color = Color3.fromRGB(150, 140, 128) }, d.Parent :: Instance, "Bush")
		d:Destroy()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- the land round the castle (Gameplay.Surroundings): its parts are all named "Part"
------------------------------------------------------------------------------------------------------------------------
local land = (gameplay :: Instance):FindFirstChild("Surroundings")
local function cylinders(m: Instance): { BasePart }
	local out = {}
	for _, d in m:GetChildren() do
		if d:IsA("Part") and d.Shape == Enum.PartType.Cylinder then
			table.insert(out, d)
		end
	end
	return out
end
if land then
	for i, m in land:GetDescendants() do
		if i % 600 == 0 then
			task.wait()
		end
		if m:IsA("Model") and m.Name == "DeadTree" then
			local all = cylinders(m)
			if #all < 3 then
				continue
			end
			-- the trunk is the thickest; its foot is where it stands
			table.sort(all, function(a, b)
				return a.Size.Y > b.Size.Y
			end)
			local trunk = all[1]
			local up = trunk.CFrame.XVector
			if up.Y < 0 then
				up = -up
			end
			local foot = trunk.Position - up * (trunk.Size.X / 2)
			local top = -math.huge
			for _, d in all do
				top = math.max(top, d.Position.Y + math.abs(d.CFrame.XVector.Y) * d.Size.X / 2)
			end
			treeAt += 1
			local name = TREES[(treeAt - 1) % 3 + 1]
			local k = math.max(9, (top - foot.Y) * 1.05) / TALL[name]
			local c = trunk.Color
			local far = put(name, CFrame.new(foot.X, foot.Y + 0.2, foot.Z) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0), Vector3.new(k * 1.1, k, k * 1.1), { material = M.Wood, variant = "TLK_Bark", color = jitter(Color3.fromRGB(130, 120, 110), 0.1) }, m, "Wood")
			far.CastShadow = m:IsDescendantOf(land:FindFirstChild("Hill") or land)
			for _, d in all do
				if d ~= trunk then
					d:Destroy()
				end
			end
			trunk.Color = c
			ghost(trunk)
			tally("far tree")
		elseif m.Name == "Stakes" and m.Parent and m.Parent.Name == "Moat" then
			for _, s in cylinders(m) do
				local up = s.CFrame.XVector
				if up.Y < 0 then
					up = -up
				end
				local name = if rng:NextNumber() < 0.5 then "Stake_A" else "Stake_B"
				local size = kit[name].size
				local thick = s.Size.Y / size.X * 1.1
				put(name, CFrame.fromMatrix(s.Position - up * (s.Size.X / 2), up:Cross(Vector3.new(0.3, 0.1, 0.9)).Unit, up), Vector3.new(thick, s.Size.X / size.Y, thick), { material = M.Wood, variant = "TLK_OakBeam2", color = jitter(Color3.fromRGB(84, 72, 60), 0.12), collide = "Box" }, m, "Stake")
				s:Destroy()
				tally("moat stake")
			end
		elseif m.Name == "Fires" and m.Parent and m.Parent.Name == "Bridge" then
			for _, bowl in kids(m, "Bowl") do
				local low = 2
				for _, d in cylinders(m) do
					if d.Name == "Part" and d.Material == M.Metal and (d.Position - bowl.Position).Magnitude < 5 then
						low = math.min(d.Position.Y - math.abs(d.CFrame.XVector.Y) * d.Size.X / 2, if low == 2 then math.huge else low)
						d:Destroy()
					end
				end
				local tall = bowl.Position.Y + bowl.Size.X / 2 - low
				local cf = CFrame.new(bowl.Position.X, low, bowl.Position.Z)
				put("Brazier_Iron", cf, Vector3.new(1.25, tall / 3.5, 1.25), { material = M.CorrodedMetal, variant = "TLK_Iron", color = Color3.fromRGB(92, 86, 82), collide = "Hull" }, m, "Basket")
				put("Brazier_Coal", cf, Vector3.new(1.22, tall / 3.5, 1.22), { material = M.Slate, color = Color3.fromRGB(44, 38, 36) }, m, "Coal")
				bowl:Destroy()
				tally("bridge basket")
			end
		elseif m:IsA("Part") and m.Name == "Wheel" and m.Shape == Enum.PartType.Cylinder then
			wheel(m.CFrame, m.Size.Y, Color3.fromRGB(96, 80, 66), m.Parent :: Instance)
			m:Destroy()
		elseif m:IsA("Part") and m.Name == "Rubble" and m.Parent and m.Parent.Name == "Cottage" and m.Shape == Enum.PartType.Block then
			rubble(m)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- dry grass where nobody walks: at the foot of walls, round what stands about. Thrown again on every run (same seed).
------------------------------------------------------------------------------------------------------------------------
local AREAS = { { "Area1", 0, -220 }, { "Area2", -248, -490 }, { "Area3", -494, -720 }, { "Area5", -1010, -1232 }, { "Area7", -1492, -1720 }, { "Area8", -1726, -1990 }, { "Area9", -1996, -2216 } }
local GROWS = { [M.Ground] = true, [M.Grass] = true, [M.LeafyGrass] = true, [M.Mud] = true, [M.Salt] = true }
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
ground.RespectCanCollide = false
local function tuft(at: Vector3, parent: Instance)
	local k = rng:NextNumber(0.8, 1.7)
	local p = put(if rng:NextNumber() < 0.55 then "Tuft_A" else "Tuft_B", CFrame.new(at - Vector3.new(0, 0.06, 0)) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), rng:NextNumber(0, 6.28), rng:NextNumber(-0.1, 0.1)), Vector3.new(k, k * rng:NextNumber(0.85, 1.35), k), { material = M.Grass, variant = "TLK_Hay", color = jitter(Color3.fromRGB(150, 136, 112), 0.14) }, parent, "Tuft")
	p.CastShadow = false
end
local function folder(parent: Instance): Folder
	local old = parent:FindFirstChild("DryGrass")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "DryGrass"
	f.Parent = parent
	return f
end
local deco = bg:FindFirstChild("Decorations") :: Instance
if deco:FindFirstChild("Area4") and (deco :: any).Area4:FindFirstChild("DryGrass") then
	(deco :: any).Area4.DryGrass:Destroy() -- area 4 is under the ground since 0.43
end
for _, a in AREAS do
	local home = deco:FindFirstChild(a[1] :: string)
	if not home then
		continue
	end
	local f = folder(home)
	local placed = 0
	for _ = 1, 6000 do
		if placed >= 90 then
			break
		end
		local x, z = rng:NextNumber(-180, 180), rng:NextNumber(a[3] :: number, a[2] :: number)
		local hit = workspace:Raycast(Vector3.new(x, 3.6, z), Vector3.new(0, -3, 0), ground)
		if not hit or hit.Instance ~= workspace.Terrain or not GROWS[hit.Material] or hit.Normal.Y < 0.8 then
			continue
		end
		if workspace:Raycast(hit.Position + Vector3.yAxis, Vector3.new(0, 40, 0), ground) then
			continue -- under a roof
		end
		local wall = false
		for i = 0, 7 do
			local w = workspace:Raycast(hit.Position + Vector3.new(0, 0.8, 0), Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4)) * 2.6, ground)
			if w and w.Instance.Name ~= "Tuft" then
				wall = true
				break
			end
		end
		if wall or (math.abs(x) > 14 and rng:NextNumber() < 0.06) then
			-- it comes up in families
			tuft(hit.Position, f)
			placed += 1
			for _ = 1, rng:NextInteger(0, 2) do
				local n = hit.Position + Vector3.new(rng:NextNumber(-1.6, 1.6), 0, rng:NextNumber(-1.6, 1.6))
				local h = workspace:Raycast(n + Vector3.new(0, 1.2, 0), Vector3.new(0, -2.5, 0), ground)
				if h and h.Instance == workspace.Terrain and GROWS[h.Material] then
					tuft(h.Position, f)
					placed += 1
				end
			end
		end
	end
	count["dry grass"] = (count["dry grass"] or 0) + placed
	task.wait()
end
if land then
	-- along the road up to the bridge, and the hill where the scene is told
	local f = folder(land)
	local placed = 0
	for _ = 1, 5000 do
		if placed >= 260 then
			break
		end
		local z = rng:NextNumber(130, 860)
		local x = rng:NextNumber(-90, 90)
		local hit = workspace:Raycast(Vector3.new(x, 140, z), Vector3.new(0, -200, 0), ground)
		if hit and hit.Instance == workspace.Terrain and GROWS[hit.Material] and hit.Material ~= M.Mud then
			tuft(hit.Position, f)
			placed += 1
		end
	end
	count["dry grass"] = (count["dry grass"] or 0) + placed
end

-- a bucket at every well and trough, a coil of rope where carts are loaded
for _, m in deco:GetDescendants() do
	if m:IsA("Model") and not m:GetAttribute("TLK_Dressed") then
		local n = base(m.Name)
		if n == "Well" or n == "Trough" or n == "Cart" or n == "Woodshed" then
			local cf, size = m:GetBoundingBox()
			local side = rng:NextNumber(0, 6.28)
			for try = 1, 6 do
				local a = side + try * 1.05
				local reach = math.max(size.X, size.Z) / 2 + 0.9
				local h = workspace:Raycast(Vector3.new(cf.X + math.cos(a) * reach, 5, cf.Z + math.sin(a) * reach), Vector3.new(0, -4, 0), ground)
				if h and h.Position.Y < 2.9 and h.Normal.Y > 0.95 then
					local at = CFrame.new(h.Position) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
					if n == "Well" or n == "Trough" then
						put("Bucket_Wood", at, Vector3.one, { material = M.Wood, variant = "TLK_OakBeam", color = Color3.fromRGB(120, 104, 88) }, m, "Bucket")
						put("Bucket_Iron", at, Vector3.one, { material = M.CorrodedMetal, variant = "TLK_Iron", color = Color3.fromRGB(88, 80, 76) }, m, "BucketIron")
						tally("bucket")
					else
						put("Rope_Coil", at, Vector3.one, { material = M.Fabric, variant = "TLK_Burlap", color = Color3.fromRGB(150, 132, 104) }, m, "Rope")
						tally("rope")
					end
					break
				end
			end
			m:SetAttribute("TLK_Dressed", true)
		end
	end
end

-- nothing hangs in the air: a crate, a barrel (many lay half a stud up), a sack or a bale goes down onto what is under it
do
	local STANDS = { Crate = true, Barrel = true, Sacks = true, Firewood = true, HayBaleMesh = true, Wheelbarrow = true, Trough = true }
	local all: { { model: Model, low: number } } = {}
	local function lowest(m: Model): number
		local low = math.huge
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local c, h = d.CFrame, d.Size / 2
				low = math.min(low, c.Y - math.abs(c.XVector.Y) * h.X - math.abs(c.YVector.Y) * h.Y - math.abs(c.ZVector.Y) * h.Z)
			end
		end
		return low
	end
	for _, m in deco:GetDescendants() do
		if m:IsA("Model") and STANDS[base(m.Name)] then
			local low = lowest(m)
			if low < math.huge then
				table.insert(all, { model = m, low = low })
			end
		end
	end
	table.sort(all, function(a, b)
		return a.low < b.low
	end)
	for _, e in all do
		local box = e.model:GetBoundingBox()
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Exclude
		p.FilterDescendantsInstances = { e.model }
		local h = workspace:Raycast(Vector3.new(box.X, e.low + 0.3, box.Z), Vector3.new(0, -1.7, 0), p)
		if h then
			local gap = e.low - h.Position.Y
			if gap > 0.08 then
				e.model:PivotTo(e.model:GetPivot() - Vector3.new(0, gap - 0.02, 0))
				tally("set down")
			end
		end
	end
end

-- what an earlier run of this tool placed follows the choices above
for _, d in bg:GetDescendants() do
	if d:IsA("MeshPart") and d.Name == "Canvas" and d:GetAttribute("TLK_Prop") then
		d.MaterialVariant = "TLK_Canvas"
		d.Color = Color3.fromRGB(186, 172, 146)
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local words = {}
for k, v in count do
	table.insert(words, ("%s %d"):format(k, v))
end
table.sort(words)
print(("[DressProps] %d meshes placed: %s"):format(made, table.concat(words, ", ")))
return ("%d meshes: %s"):format(made, table.concat(words, ", "))
