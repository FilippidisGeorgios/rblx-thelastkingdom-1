--!strict
--[[
	LoadAlbum.luau (2026-12-27)

	WHERE  the lobby place (Kingdom Hub), Edit mode.
	RUN    loadstring(bundle.__Tools.LoadAlbum.Source)()      (safe to run again: everything but the people is made afresh)

	Fills ServerStorage.Assets.Album, the stage of the album's scenes (configs/AlbumFilm, Shared/Album/Scene):

	  Sets    Home   the house the player was born in, with the child's bed in it (tools/PackAlbum, from the castle)
	          Winter the road under snow (tools/blender/make_snow.py), its wood, the same house beside it, the castle far off
	          Chapel our own chapel, the one of the lobby
	          Deep   the room of the well under the castle, from the opening film
	  Things  the small pieces, one Model each, zero at the ground under its middle, front toward -Z
	  Folk    the people: Father, Mother, Boy, Wanderer (generated with Roblox's own avatar tool; brought in from Workspace
	          the first time, by name "Living Father" ...), King (the opening film's), and three soldiers.
	          The Boy is "Living Boy v2" since 2026-12-28: his face can move, and his skin and clothes were retouched (the ids are
	          in assets/manifest.json, album_boy_*). It lies untouched in ServerStorage.Assets.Retired, beside the first one
	(The few pieces of 2026-12-28, the crown, the drawing, the torch ..., are made by tools/LoadFilmThings, after this one.)

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local V = Vector3.new
local PIECES, SNOW, WAGON = 79423608112662, 94743296690616, 77307853260781
local assets = (ServerStorage :: any).Assets
local report = {}

local function id(n: number): string
	return ("rbxassetid://%.0f"):format(n)
end
for _, v in {
	{ "TLK_OakBeam2", Enum.Material.Wood, 5.7, 100475087719153, 106712003079633, 80915681026848 },
	{ "TLK_OakBeam3", Enum.Material.Wood, 5.7, 86130233271699, 119182003545125, 128321440949899 },
	{ "TLK_Thatch1", Enum.Material.Grass, 8.4, 92810599000739, 109181020648010, 88897397311015 },
	{ "TLK_Thatch2", Enum.Material.Grass, 9.6, 92810599000739, 109181020648010, 88897397311015 },
} :: { { any } } do
	if not MaterialService:FindFirstChild(v[1]) then
		local mv = Instance.new("MaterialVariant")
		mv.Name, mv.BaseMaterial, mv.StudsPerTile = v[1], v[2], v[3]
		mv.MaterialPattern = Enum.MaterialPattern.Organic
		mv.ColorMap, mv.NormalMap, mv.RoughnessMap = id(v[4]), id(v[5]), id(v[6])
		mv.Parent = MaterialService
	end
end

local album = assets:FindFirstChild("Album")
if not album then
	album = Instance.new("Folder")
	album.Name = "Album"
	album.Parent = assets
end
local function shelf(name: string, keep: boolean?): Folder
	local f = album:FindFirstChild(name)
	if f and not keep then
		f:Destroy()
		f = nil
	end
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = album
	end
	return f
end
local sets, things, folk = shelf("Sets"), shelf("Things"), shelf("Folk", true)

local function still(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("Sound") or (d:IsA("BasePart") and d.Name == "Solid") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		end
	end
end
-- its zero under its middle
local function settle(m: Model)
	local box, size = m:GetBoundingBox()
	m.PrimaryPart = nil
	m.WorldPivot = CFrame.new(box.Position - V(0, size.Y / 2, 0))
	m:PivotTo(CFrame.new())
end
local function piece(source: Instance, name: string, parent: Instance, at: CFrame?): Model
	local m: Model
	if source:IsA("Model") then
		m = source:Clone()
	else
		m = Instance.new("Model")
		source:Clone().Parent = m
	end
	m.Name = name
	still(m)
	if at then
		m:PivotTo(at)
	end
	m.Parent = parent
	return m
end

--==========================================================================
-- things
--==========================================================================
local pieces = InsertService:LoadAsset(PIECES)
local pack = pieces:FindFirstChild("AlbumPack", true) or pieces:FindFirstChildWhichIsA("Model")
local kit, props = assets.LobbyKit, assets.LobbyProps
for _, n in { "ToyHorse", "Sword", "BreadBasket", "Firewood" } do
	piece(pack[n], n, things)
end
for new, old in { Bench = "Bench", Chair = "Chair", Trestle = "Trestle Table", Bowl = "Bowl", Jug = "Jug", Goblet = "Goblet", Plate = "Plate", Loaf = "Loaf", Sack = "Sack", Tent = "Tent", Stake = "Stake", Candlestick = "Candlestick", TableCandle = "Table Candle", FireBowl = "Fire Bowl", Flame = "Flame", Kneeler = "Kneeler", Bell = "Bell", Blanket = "Blanket", Spear = "Spear", Rope = "Rope Coil", Box = "Box", Chest = "Chest", Seat = "Log Seat 1", TorchBasket = "Torch Basket" } do
	piece(kit[old], new, things)
end
settle(piece(props.Cart, "Cart", things))
settle(piece(props.Barrel, "Barrel", things))
settle(piece(pack.House.Table, "Table", things))
settle(things.BreadBasket)
settle(things.Firewood)

-- the open wagon and the hood (tools/blender/make_wagon.py)
local cloth: BasePart
do
	local loaded = InsertService:LoadAsset(WAGON)
	local wagon = Instance.new("Model")
	wagon.Name = "Wagon"
	local bed: BasePart? = nil
	for _, d in loaded:GetDescendants() do
		if d:IsA("BasePart") then
			local n = d.Name
			if n:find("Hood") then
				cloth = d
				d.Material, d.Color = Enum.Material.Fabric, Color3.fromRGB(46, 43, 33)
				d.Parent = nil
			elseif n:find("Wagon") then
				d.Parent = wagon
				if n:find("Iron") then
					d.Material, d.Color = Enum.Material.Metal, Color3.fromRGB(58, 54, 50)
				else
					d.Material, d.MaterialVariant, d.Color = Enum.Material.Wood, "TLK_OakBeam3", Color3.fromRGB(150, 122, 92)
					bed = if n:find("Bed") then d else bed
				end
			end
		end
	end
	assert(bed and cloth, "the wagon did not load")
	local box, size = wagon:GetBoundingBox()
	wagon.WorldPivot = CFrame.new(bed.Position.X, box.Y - size.Y / 2, bed.Position.Z)
	wagon:PivotTo(CFrame.new())
	still(wagon)
	wagon.Parent = things
	loaded:Destroy()
end

-- a camp's fire: a copy of the one that burns in the lobby (its stones, its sticks, its ash), with the flames of a fire bowl
do
	local fire = Instance.new("Model")
	fire.Name = "CampFire"
	local camp = (workspace.Lobby.Decorations.Campfire :: Instance):Clone()
	for _, d in camp:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Fire" and d.Name ~= "Ash" then
			d.Parent = fire
		end
	end
	camp:Destroy()
	do
		local box, size = fire:GetBoundingBox()
		fire.WorldPivot = CFrame.new(box.X, box.Y - size.Y / 2 + 0.53, box.Z) -- (the stones on the ground, the sticks in it)
		fire:PivotTo(CFrame.new())
	end
	local core = kit["Fire Bowl"]:FindFirstChild("FireCore", true)
	if core then
		local c = core:Clone()
		c.CFrame = CFrame.new(0, 0.17, 0)
		for _, l in c:GetDescendants() do
			if l:IsA("Light") then
				l:Destroy()
			end
		end
		c.Parent = fire
	end
	fire.WorldPivot = CFrame.new()
	fire:ScaleTo(0.62)
	fire.Parent = things
	still(fire)
end

--==========================================================================
-- sets
--==========================================================================
--[[
	The house as it was forty years before: in the castle its plaster has fallen in places and the woven laths show. Here
	every such place gets its plaster back: laths that stand together are one hole, and a plate as large as the hole covers it
	on both sides. Its door hangs shut, its table and its cask are the family's own (put back by each scene).
]]
local function whole(house: Model)
	for _, wall in house:GetChildren() do
		if wall.Name == "Wall" then
			local laths: { BasePart } = {}
			for _, d in wall:GetDescendants() do
				if d:IsA("BasePart") and (d.Name == "Stave" or d.Name == "Withy") then
					table.insert(laths, d)
				elseif d.Name == "DaubChunk" then
					d:Destroy()
				end
			end
			local daub = wall:FindFirstChild("Daub", true) :: BasePart?
			local function box(p: BasePart): (Vector3, Vector3)
				local c, h = p.CFrame, p.Size / 2
				local r = V(
					math.abs(c.RightVector.X) * h.X + math.abs(c.UpVector.X) * h.Y + math.abs(c.LookVector.X) * h.Z,
					math.abs(c.RightVector.Y) * h.X + math.abs(c.UpVector.Y) * h.Y + math.abs(c.LookVector.Y) * h.Z,
					math.abs(c.RightVector.Z) * h.X + math.abs(c.UpVector.Z) * h.Y + math.abs(c.LookVector.Z) * h.Z
				)
				return p.Position - r, p.Position + r
			end
			local holes: { { a: Vector3, b: Vector3 } } = {}
			for _, p in laths do
				local a, b = box(p)
				local mine = { a = a, b = b }
				local i = 1
				while i <= #holes do
					local h = holes[i]
					local pad = 0.55
					if h.a.X - pad < mine.b.X and h.b.X + pad > mine.a.X and h.a.Y - pad < mine.b.Y and h.b.Y + pad > mine.a.Y and h.a.Z - pad < mine.b.Z and h.b.Z + pad > mine.a.Z then
						mine.a, mine.b = h.a:Min(mine.a), h.b:Max(mine.b)
						table.remove(holes, i)
						i = 1
					else
						i += 1
					end
				end
				table.insert(holes, mine)
			end
			for _, h in holes do
				local size = h.b - h.a
				if daub and size.Y > 0.6 then
					local plate = daub:Clone()
					plate.Name = "Mended"
					local alongX = size.X > size.Z
					plate.Size = if alongX then V(size.X + 0.1, size.Y + 0.1, 0.42) else V(0.42, size.Y + 0.1, size.Z + 0.1)
					plate.CFrame = CFrame.new((h.a + h.b) / 2)
					plate.Parent = wall
				end
			end
			for _, p in laths do
				p:Destroy()
			end
			table.insert(report, "mended " .. #holes .. " holes")
		end
	end
	for _, d in house:GetChildren() do
		if d.Name == "Table" or d.Name == "Barrel" then
			d:Destroy()
		end
	end
end

local home = Instance.new("Model")
home.Name = "Home"
whole(piece(pack.House, "House", home, CFrame.new()))
piece(pack.ChildBed, "ChildBed", home, CFrame.new(-6.6, 0, 2.2))
-- what one sees through its open door: snow, and the edge of a wood
do
	local yard = Instance.new("Part")
	yard.Name = "Yard"
	yard.Size, yard.CFrame = V(120, 1, 70), CFrame.new(0, -2.55, -36)
	yard.Material, yard.Color = Enum.Material.Snow, Color3.fromRGB(226, 234, 244)
	yard.Parent = home
	still(home)
	for i, p in { V(-38, 0, -27), V(-27, 0, -31), V(-46, 0, -20), V(-33, 0, -44), V(-52, 0, -36), V(-19, 0, -39), V(4, 0, -34), V(14, 0, -28), V(-8, 0, -46) } do
		local tree = piece(pack[({ "Fir1", "Fir3", "Fir5", "Fir2", "Fir7" })[i % 5 + 1]], "Tree", home)
		tree:PivotTo(CFrame.new(p + V(0, -2.4, 0)) * CFrame.Angles(0, i * 1.7, 0))
	end
end
home.WorldPivot = CFrame.new()
home.Parent = sets

local chapel = Instance.new("Model")
chapel.Name = "Chapel"
piece(kit["Chapel Shell"], "Shell", chapel, CFrame.new())
for _, d in chapel:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Chapel_Glass" then
		d.Color = Color3.fromRGB(112, 110, 104) -- a grey day behind them
	end
end
-- (between two flags one sees the sky under it)
do
	local under = Instance.new("Part")
	under.Name = "Under"
	under.Size, under.CFrame = V(33, 0.2, 29), CFrame.new(0, 0.2, 0)
	under.Material, under.Color = Enum.Material.Slate, Color3.fromRGB(40, 36, 32)
	under.Parent = chapel
	still(chapel)
end
chapel.WorldPivot = CFrame.new()
chapel.Parent = sets

piece(assets.Opening.Deep, "Deep", sets)

local winter = Instance.new("Model")
winter.Name = "Winter"
do
	local loaded = InsertService:LoadAsset(SNOW)
	local land = loaded:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
	land.Name = "Land"
	-- (its own zero is the road: the importer puts the middle of the box there)
	land.Anchored = true
	land.CollisionFidelity = Enum.CollisionFidelity.Box
	land.Material = Enum.Material.Snow
	land.Color = Color3.fromRGB(226, 234, 244)
	land.CFrame = CFrame.new(0, (-0.33 + 13.4) / 2, 0)
	land.CanCollide, land.CanTouch, land.CanQuery = false, false, false
	land.Parent = winter
	loaded:Destroy()
	-- the ground is asked from the mesh itself: a collision shape lies a stud over a land like this
	local mesh = AssetService:CreateEditableMeshAsync(land.MeshContent)
	local shrink = land.Size / land.MeshSize
	local function ground(x: number, z: number): number
		local from = land.CFrame:PointToObjectSpace(V(x, 60, z)) / shrink
		local _, hit = (mesh :: any):RaycastLocal(from, V(0, -120, 0) / shrink)
		return if hit then (land.CFrame * (hit * shrink)).Y else 0
	end
	-- and written down for the scene: every second stud round the road, the camp and the house (Shared/Album/Scene)
	do
		local rows = {}
		for z = -70, 70, 2 do
			local row = {}
			for x = -56, 56, 2 do
				table.insert(row, ("%.2f"):format(ground(x, z)))
			end
			table.insert(rows, table.concat(row, " "))
			if z % 20 == 0 then
				task.wait()
			end
		end
		local heights = Instance.new("StringValue")
		heights.Name = "Heights"
		heights.Value = table.concat(rows, "\n")
		heights:SetAttribute("X", -56)
		heights:SetAttribute("Z", -70)
		heights:SetAttribute("Step", 2)
		heights.Parent = winter
	end
	-- the wood: the same trees every time, none on the road, in the camp, or before the house
	local rng = Random.new(12)
	local kinds = { "Fir1", "Fir2", "Fir3", "Fir5", "Fir7", "Fir3", "Fir5" }
	local stood: { Vector3 } = {}
	local tries = 0
	while #stood < 74 and tries < 4000 do
		tries += 1
		local x, z = rng:NextNumber(-118, 118), rng:NextNumber(-118, 118)
		local road = 3 * math.sin(-z * 0.021)
		local clear = math.abs(x - road) > 12 and (V(x, 0, z) - V(34, 0, -20)).Magnitude > 19 and (V(x, 0, z) - V(-34, 0, 10)).Magnitude > 24
			and not (x < -4 and x > -40 and z < 12 and z > -26)
		for _, p in stood do
			clear = clear and (p - V(x, 0, z)).Magnitude > 9
		end
		if clear then
			table.insert(stood, V(x, 0, z))
			local tree = piece(pack[kinds[rng:NextInteger(1, #kinds)]], "Tree", winter)
			tree:ScaleTo(rng:NextNumber(0.75, 1.35))
			tree:PivotTo(CFrame.new(x, ground(x, z) - 0.4, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		end
	end
	local house = piece(pack.House, "House", winter)
	whole(house)
	house:PivotTo(CFrame.new(-34, ground(-34, 10) + 1.5, 10) * CFrame.Angles(0, math.rad(0), 0))
	local far = piece(kit["Far Castle"], "Castle", winter)
	far:PivotTo(CFrame.new(20, 6, -620))
	winter.WorldPivot = CFrame.new()
	winter.Parent = sets
	table.insert(report, ("winter: %d trees, road %.2f, camp %.2f, house %.2f"):format(#stood, ground(0, 0), ground(34, -20), ground(-34, 10)))
end
pieces:Destroy()

--==========================================================================
-- folk
--==========================================================================
local function light(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BallSocketConstraint") or d:IsA("NoCollisionConstraint") or d:IsA("WrapTarget") or d:IsA("Humanoid") or d:IsA("LuaSourceContainer") or (d:IsA("ValueBase")) or d:IsA("Animator") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		end
	end
end
for name, def in {
	Father = { "Living Father", 1 }, Mother = { "Living Mother", 0.95 }, Boy = { "Living Boy v2", 0.7 }, Wanderer = { "Living Wanderer", 1.02 },
} :: { [string]: { any } } do
	local found = workspace:FindFirstChild(def[1])
	if found then
		local was = folk:FindFirstChild(name)
		if was then
			was:Destroy()
		end
		local m = found:Clone() :: Model
		m.Name = name
		light(m)
		if name == "Wanderer" then
			-- (the tool left the back of the head bare)
			local head = m:FindFirstChild("Head") :: BasePart
			local hood = cloth:Clone()
			hood.Name = "Hood"
			hood.Anchored, hood.CanCollide, hood.CanTouch, hood.CanQuery = false, false, false, false
			hood.CFrame = head.CFrame
			-- (the importer turns a model about: its face looks to +Z)
			local turn = CFrame.Angles(0, math.pi, 0)
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = head, hood, turn
			weld.Parent = hood
			hood.Parent = m
		end
		m:ScaleTo(def[2])
		m:SetAttribute("Rest", "spread")
		m:SetAttribute("Stand", 3 * def[2])
		m.Parent = folk
	end
	table.insert(report, name .. " " .. (if folk:FindFirstChild(name) then "is here" else "MISSING"))
end
for name, source in { King = assets.Opening.Dead.living_king, Guard = assets.LobbyFolk.guard, Watchman = assets.LobbyFolk.watchman, Archer = assets.LobbyFolk.archer } :: { [string]: Model } do
	if not folk:FindFirstChild(name) then
		local m = source:Clone()
		m.Name = name
		light(m)
		m:SetAttribute("Rest", if name == "King" then "king" else "plain")
		m.Parent = folk
	end
end
album:SetAttribute("Count", #album:GetDescendants())
table.insert(report, "in all " .. #album:GetDescendants())
return table.concat(report, "\n")
