--[[
	BuildPit.luau (2026-12-31)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(game.ServerStorage.TLK_Tools.BuildPit.Source)()("all")
	       or one piece: "shelf" | "earth" | "road" | "timber" | "stations" | "things" | "ride" | "body"
	       (each may be run again at any time: it takes away what it made before)

	Builds the GREAT PIT (area 5, docs/systems/GreatPit.md) in the stead of the mine and the smithy:

	  shelf     everything of the old area goes, whole, to ServerStorage.Assets.Retired.Area5; the torches on the castle's walls stay,
	            and the old oil store, which keeps the powder now
	  earth     the hole itself: an ellipse of 230 by 180 studs, 42 deep, with the road winding down its side, cut in Roblox terrain
	            as one smooth shape; the shoulder of rock with the fallen tunnel; three side tunnels, nine pockets; two heaps of spoil
	  road      sleepers and rails, with their gap at the bridge and their points at the crane
	  timber    the screens of boards on the edge, the roofed gallery, the frames of the tunnels and pockets, the ladder
	  stations  the drawbridge and its winch; the crane, its arm and its lever; the boulder and the ore bucket; the fallen stones
	  things    the page, the board, fires, heaps, the stone miners, the toy; the marks the trial asks for; the dark
	  ride      the miners' cart in the tunnel, the trestle over the drop, the straw at its end
	  body      ServerStorage.Assets.Undead.the_overseer

	Every number the game needs too stands in configs/Pit; the rest of the plan is here. The line of the road is Shared/World/Track's,
	so what is built and what the cart rolls on are the same. The small pieces are those of tools/BuildWards.luau (its `lib`).

	A place is told by DEGREES round the middle (0 east, 90 north, 180 west, 270 south, the second round after 360) and `w`, the
	studs it lies in from the rim; or, on the road, by its own frame: +X the pit's side, -X the wall's, -Z down the road.

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

-- (copies are asked: what Studio has required once it keeps, and after a sync that would be the old one)
local function fresh(module: Instance): any
	local copy = module:Clone()
	copy.Parent = module.Parent
	local value = require(copy)
	copy:Destroy()
	return value
end
local P = fresh(ReplicatedStorage:WaitForChild("Config"):WaitForChild("Pit"))
local Track = fresh(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("Track"))
local shape, road = Track.shape(P), Track.spiral(P)
local ride = Track.ride(P, road)
local Terrain = workspace.Terrain
local noise = math.noise

local V = Vector3.new
local rad = math.rad
local GROUND, FLOOR = P.Ground, P.Floor
local CX, CZ = P.Centre.X, P.Centre.Z

-- The pieces of the village builder. (Outside Studio the check hands them in.)
local Wards: any, PoseBody: any = ...
if type(Wards) ~= "table" then
	Wards = (loadstring((ServerStorage :: any).TLK_Tools.BuildWards.Source) :: any)("kit")
end
local K = Wards.lib
local part, wedge, beam, pole, ball, model = K.part, K.wedge, K.beam, K.pole, K.ball, K.model
local rand, jit, chance = K.rand, K.jit, K.chance

local battleground = (workspace :: any).Gameplay.Battleground
local decorations = battleground.Decorations
local assets = (ServerStorage :: any).Assets

local said: { string } = {}
local function say(text: string)
	table.insert(said, text)
	print("[Pit] " .. text)
end

local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		local made = Instance.new("Folder")
		made.Name = name
		made.Parent = parent
		return made
	end
	return f :: Folder
end

local area5 = folder(decorations, "Area5")
local root = folder(area5, "Pit")

-- An empty folder for one piece of the work.
local function section(name: string): Folder
	local old = root:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	return folder(root, name)
end

--==========================================================================
-- SHELF: the old area goes, whole
--==========================================================================
local KEPT = { WallTorches = true, OilStore = true }

local function shelf()
	local retired = folder(folder(assets, "Retired"), "Area5")
	local moved, stayed = 0, 0
	for _, child in area5:GetChildren() do
		if child == root or KEPT[child.Name] then
			stayed += 1
		else
			child.Parent = retired
			moved += 1
		end
	end
	say(("shelf: %d things of the old area to Assets.Retired.Area5, %d stay"):format(moved, stayed))
end

--==========================================================================
-- EARTH
--
-- One question is asked of every point: how many studs is it inside the AIR (more than 0), or how deep in the rock (less)? Each round of
-- the road is a cut: all that is over it and inward of its wall is air. Between two cuts the rock stands at 71 degrees.
--==========================================================================
local FACE = 2.9 -- so many studs up for one level
local LEAN = math.sqrt(1 + FACE * FACE)
local OUTER, INNER = P.Road.Outer, P.Road.Inner

-- A passage of its own: the middle of its floor goes from a to b; half as wide as `r`, `h` high.
type Tube = { a: Vector3, b: Vector3, r: number, h: number, soft: number? }
local tubes: { Tube } = {}
local function tube(a: Vector3, b: Vector3, r: number, h: number, soft: number?)
	table.insert(tubes, { a = a, b = b, r = r, h = h, soft = soft })
end

-- A place by the road: `side` + the pit, - the wall; `up` over the road; `along` down the road.
local function by(degrees: number, side: number, up: number?, along: number?): CFrame
	return road:at(road:sAt(degrees)) * CFrame.new(side, up or 0, -(along or 0))
end
local function at(degrees: number, side: number, up: number?, along: number?): Vector3
	return by(degrees, side, up, along).Position
end
local function lower(p: Vector3, y: number): Vector3
	return V(p.X, y, p.Z)
end

-- The three side tunnels: where the trial's dead stand, where the winch is. (Also asked for by the pieces further down.)
local ADIT = {}
do
	-- A: the bridge's. Straight in and steeply down, then both ways: to the winch, that looks at the bridge through a slit; to a dead end
	local d = P.Bridge.Adit
	local y = road:at(road:sAt(d)).Position.Y
	ADIT.A = {
		door = at(d, -7),
		bend = lower(at(d, -OUTER - 16), -12),
		winch = V(-30, -12, -1195),
		turn = V(-36, -12, -1192.4), -- (the winch itself: beside the light that falls through the slit)
		window = lower(at(257, -OUTER + 1), -11),
		back = V(-79, -12, -1197),
		y = y,
	}
	-- B: the crane's: a nook round a corner, to breathe in
	d = P.Crane.Adit
	ADIT.B = { door = at(d, -7), bend = at(d, -OUTER - 9), back = at(d, -OUTER - 10.5, 0, 12) }
	-- C: the rock's: two arms in the dark
	d = P.Rock.Adit
	ADIT.C = { door = at(d, -7), bend = at(d, -OUTER - 12), left = at(d, -OUTER - 13, 0, -13), right = at(d, -OUTER - 14, 0, 11) }
end

local MOUTH = road:at(road:sAt(720)).Position -- the end of the road; from here it goes north under the rock
local ROOM = P.Tunnel.Room

local function passages()
	table.clear(tubes)
	local a = ADIT.A
	tube(a.door, lower(at(P.Bridge.Adit, -OUTER - 3), a.y - 1), 3.7, 8.6)
	tube(lower(at(P.Bridge.Adit, -OUTER - 3), a.y - 1), a.bend, 3.7, 8.2)
	tube(a.bend, a.winch, 3.6, 7.6)
	tube(a.winch - V(6, 0, 0), a.winch + V(7, 0, 0.5), 5.2, 8.6)
	tube(a.winch + V(4.5, 1.4, 3), a.window + V(0, 1.4, 0), 2.7, 6)
	tube(a.bend, a.back, 3.6, 7.6)
	tube(a.back, a.back + V(-3, 0, 5), 4.8, 8)
	local b = ADIT.B
	tube(b.door, b.bend, 3.7, 8.2)
	tube(b.bend, b.back, 4, 7.8)
	local c = ADIT.C
	tube(c.door, c.bend, 3.8, 8.4)
	tube(c.left, c.bend, 3.8, 7.8)
	tube(c.bend, c.right, 4, 7.8)
	-- the pockets: a hollow along the road; boards close one half of it (`timber`)
	for _, degrees in P.Pockets do
		tube(at(degrees, -OUTER - 1.6, 0, -4.6), at(degrees, -OUTER - 1.6, 0, 4.6), 3.8, 7.2)
	end
	-- the fallen tunnel, and the room at its end
	tube(MOUTH + V(0, 0, -3), MOUTH + V(0, 0, P.Road.Tail - 1), P.Tunnel.Wide / 2, P.Tunnel.High)
	tube(MOUTH + V(0, 0, ROOM.From + 5), MOUTH + V(0, 0, ROOM.To - 5), ROOM.Wide / 2, ROOM.High)
end

local function blend(a: number, b: number, k: number): number
	local h = math.max(k - math.abs(a - b), 0) / k
	return math.max(a, b) + h * h * k / 4
end

-- Studs inside the passages (under 0: beside them).
local function hollow(x: number, y: number, z: number): number
	local best = -50
	for _, t in tubes do
		local bx, bz = t.b.X - t.a.X, t.b.Z - t.a.Z
		local along = math.clamp(((x - t.a.X) * bx + (z - t.a.Z) * bz) / math.max(bx * bx + bz * bz, 0.01), 0, 1)
		local d = math.sqrt((x - t.a.X - bx * along) ^ 2 + (z - t.a.Z - bz * along) ^ 2)
		if d < t.r + 7 then
			local yy = y - (t.a.Y + (t.b.Y - t.a.Y) * along)
			if yy > -8 and yy < t.h + 8 then
				local r = t.r * (1 + 0.12 * noise(x / 9, z / 9, 1.7))
				local q = ((d / r) ^ 3 + (math.max(yy, 0) / t.h) ^ 3) ^ (1 / 3)
				local air = math.min((1 - q) * math.min(r, t.h / 2 + 1), yy + 0.1)
				best = blend(best, air, 1.2)
			end
		end
	end
	return best
end

-- Heaps of what was dug out, in the two corners where no gate is.
local HEAPS = { { x = -174, z = -1218, r = 74, h = 25 }, { x = 176, z = -996, r = 58, h = 17 } }
local X0, X1, Z0, Z1 = -176, 176, -1220, -996

-- The ground as it lies outside the pit.
local function skin(x: number, z: number): number
	local edge = math.min(x - X0, X1 - x, z - Z0, Z1 - z)
	local top = 0.22 * noise(x / 7, z / 7, 1.1) * math.clamp(edge / 12, 0, 1)
	for _, h in HEAPS do
		local d = math.sqrt((x - h.x) ^ 2 + (z - h.z) ^ 2) + 9 * noise(x / 23, z / 23, 4.4)
		local t = math.clamp(1 - d / h.r, 0, 1)
		top += h.h * t * t * (3 - 2 * t) * (1 + 0.16 * noise(x / 13, z / 13, 7.7))
	end
	return GROUND + top
end

-- What of the road is broken off, for the bridge: a slope of what fell, down to the round below.
local GAP = P.Bridge
local SCREE = { w0 = 12.2, y0 = -10.4, w1 = 27, y1 = -33.2 }

local function terrain(): number
	passages()
	local shoulder = P.Tunnel.Shoulder
	local RES = 4
	local y0, y1 = -48, 36
	local nx, ny, nz = (X1 - X0) / RES, (y1 - y0) / RES, (Z1 - Z0) / RES
	local M = Enum.Material
	local count = 0
	local screeSlope = (SCREE.y0 - SCREE.y1) / (SCREE.w1 - SCREE.w0)
	local screeLean = math.sqrt(1 + screeSlope * screeSlope)
	local mats, occ = table.create(nx), table.create(nx)
	for i = 1, nx do
		mats[i], occ[i] = table.create(ny), table.create(ny)
		for j = 1, ny do
			mats[i][j], occ[i][j] = table.create(nz, M.Air), table.create(nz, 0)
		end
		for k = 1, nz do
			local x, z = X0 + (i - 0.5) * RES, Z0 + (k - 0.5) * RES
			local top = skin(x, z)
			local w, degrees = shape.polar(x, z)
			-- the cuts at this side of the pit: how high the road is, where its wall begins, how far in from there
			local cuts = {}
			if w > -40 then
				local d = degrees
				while d <= shape.last do
					if d >= shape.first then
						table.insert(cuts, { y = shape.y(d), edge = shape.w(d) - OUTER, d = d })
					end
					d += 360
				end
			end
			local floorEdge = shape.bare(degrees)
			local perDegree = 1.69 -- (studs, on the road at the bridge)
			local north = z - shoulder.Z
			local shoulderEdge = shape.floor(degrees)
			local shoulderTop = 0
			local hasShoulder = degrees > 0 and degrees < shoulder.To and shoulderEdge > floorEdge + 0.5
			if hasShoulder then
				local d = degrees + 360
				local high, inner = shape.y(d) - 0.7, shape.w(d) + INNER
				shoulderTop = high - 0.27 * math.max(0, w - inner)
			end
			-- Where the road runs over this column its skin is given exactly. (A cube of the earth is 4 studs wide: if the way to the edge
			-- were asked too, the outer third of the road would sink by a stud or two.)
			local flat: number? = nil
			for n, c in cuts do
				local below = cuts[n + 1]
				local ends = if below then below.edge - (c.y - below.y) / FACE else floorEdge - (c.y - FLOOR) / FACE
				if w > c.edge + 0.4 and w < ends + 2 and not (c.d < 360 and c.d > GAP.From and c.d < GAP.To) then
					flat = c.y - 0.12
				end
			end
			local r = math.sqrt((x - CX) ^ 2 + (z - CZ) ^ 2)
			local heap = P.Heap.Top + (FLOOR - P.Heap.Top) * math.clamp((r - P.Heap.Radius * 0.5) / (P.Heap.Radius * 0.6), 0, 1)
			for j = 1, ny do
				local y = y0 + (j - 0.5) * RES
				-- the walls are rough, what one walks on is not
				local rough = 1.0 * noise(x / 11, y / 7.3, z / 11) + 0.6 * noise(x / 5.1, y / 4.3, z / 5.1 + 40)
				local air = y - top
				local bed = 0 -- 1: something one walks on is the nearest
				for _, c in cuts do
					local up = y - c.y + 0.12
					local wall = ((w - c.edge) * FACE + (y - c.y)) / LEAN + rough
					local a = math.min(up, wall)
					if a > air then
						air = a
						bed = if up < wall then 1 else 0
					end
					if c.d < 360 and c.d > GAP.From - 3 and c.d < GAP.To + 3 then
						-- (its two broken ends are not straight either)
						local ragged = 1.3 * noise(y / 5, w / 5, 3.1)
						local side = math.min(c.d - GAP.From, GAP.To - c.d) * perDegree + ragged
						local over = (y - (SCREE.y0 - (w - SCREE.w0) * screeSlope)) / screeLean + 0.5 * rough
						-- (down to the round below, and no farther)
						local gap = math.min(side, wall, over, y - shape.y(c.d + 360) + 0.12)
						if gap > air then
							air = gap
							bed = 0
						end
					end
				end
				if w > floorEdge - 20 then
					local up = y - FLOOR + 0.12
					local wall = ((w - floorEdge) * FACE + (y - FLOOR)) / LEAN + rough
					local a = math.min(up, wall)
					if a > air then
						air = a
						bed = if up < wall then 1 else 0
					end
				end
				if hasShoulder then
					local rock = math.min((north * 4 - (y - FLOOR)) / 4.12, ((shoulderEdge - w) * FACE - (y - FLOOR)) / LEAN, (shoulderTop - y) * 0.96) - 0.7 * rough
					if -rock < air then
						air = -rock
						bed = 0
					end
				end
				if r < 20 then
					local rock = heap - y
					if -rock < air then
						air = -rock
						bed = 1
					end
				end
				if y < 6 then
					local h = hollow(x, y, z)
					if h > -3 then
						local a = if h > air then h else air
						air = math.max(a, h + (if h > 0 then 0 else 0.25 * rough))
					end
				end
				local o = math.clamp(-air / RES, 0, 1)
				if flat and y > flat - 5 and y <= flat then
					o = math.max(o, math.min((flat - y) / RES, 1))
				end
				if o > 0.004 then
					-- earth on top, with beds of sandstone; then rock, in beds; trodden earth on the road and on the floor
					local n = noise(x / 17, y / 6, z / 17)
					local layer = noise(3.7, (y + 2.4 * noise(x / 37, z / 37, 7)) / 6.1, 11)
					local m
					if y > top - 3 and y > -6 then
						m = if n > 0.28 then M.Mud else M.Ground
					elseif -air < RES and bed == 1 then
						m = if n > 0.34 then M.Mud else M.Ground
					elseif y > -9 + 5 * n then
						m = if layer > 0.24 then M.Sandstone elseif n < -0.3 then M.Rock else M.Ground
					elseif layer > 0.2 then
						m = M.Slate
					elseif layer < -0.32 then
						m = M.Sandstone
					else
						m = M.Rock
					end
					mats[i][j][k], occ[i][j][k] = m, o
					count += 1
				end
			end
		end
		if i % 11 == 0 then
			task.wait()
		end
	end
	Terrain:WriteVoxels(Region3.new(V(X0, y0, Z0), V(X1, y1, Z1)), RES, mats, occ)
	return count
end

local function earth()
	say(("earth: %d voxels of it left, %d passages"):format(terrain(), #tubes))
end

--==========================================================================
-- SMALL PIECES
--==========================================================================
local GAUGE = 1.7 -- the rails lie so far to each side of their line
local RAIL = 0.7 -- and so high is their upper side over the road

-- Solid and never seen.
local function unseen(parent: Instance, name: string, size: Vector3, cf: CFrame): BasePart
	local p = part(parent, name, size, cf, "dark")
	p.Transparency = 1
	p.CastShadow = false
	return p
end
-- Something one walks through, and no ray asks for.
local function light(p: BasePart): BasePart
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	return p
end

-- A piece of a shelf of ServerStorage.Assets with its own zero at `where` (its attribute `Own`).
local function piece(kit: string, name: string, where: CFrame, parent: Instance, scale: number?, solid: boolean?): BasePart?
	local store = assets:FindFirstChild(kit)
	local source = store and store:FindFirstChild(name)
	if not (source and source:IsA("BasePart")) then
		warn(("[Pit] no %s.%s"):format(kit, name))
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
	p.CFrame = where * zero
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.Parent = parent
	return p
end

local marks: Folder
local function mark(name: string, where: CFrame | Vector3, attributes: { [string]: any }?): BasePart
	local old = marks:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local p = light(unseen(marks, name, Vector3.one, if typeof(where) == "CFrame" then where else CFrame.new(where :: Vector3)))
	if attributes then
		for key, value in attributes do
			p:SetAttribute(key, value)
		end
	end
	return p
end

--[[
	What moves in the game is ONE body with everything else fixed to it: `body` stands, unseen, where the thing's own zero is, and
	whoever moves it moves the rest. (Nobody walks on it but where `solid` says so: a fixed part that carries people would throw them.)
]]
local function mover(m: Model, body: BasePart, solid: { [string]: boolean }?)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= body then
			local walks = solid ~= nil and solid[p.Name] == true
			p.CanCollide, p.CanQuery = walks, walks
			p.CanTouch = false
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = body, p
			w.Parent = p
			p.Anchored = false
		end
	end
	body.CanTouch = false
	m.PrimaryPart = body
	m:SetAttribute("Home", body.CFrame) -- (where it stood when it was built: whoever comes late finds it elsewhere)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
end

-- One shard of the pale crystal: out of its place along its -Z, with a slanted end.
local function shard(parent: Instance, where: CFrame, long: number, thick: number): { BasePart }
	local tip = math.min(long * 0.5, thick * 2.2)
	local tone = Color3.fromRGB(172, 196, 190)
	local a = part(parent, "Shard", V(thick, thick, long - tip), where * CFrame.new(0, 0, -(long - tip) / 2), "stone", tone)
	local b = wedge(parent, "ShardTip", V(thick, thick, tip), where * CFrame.new(0, 0, -(long - tip) - tip / 2), "stone", tone)
	for _, p in { a, b } do
		p.Material = Enum.Material.Glass
		p.MaterialVariant = ""
		p.Color = tone
		p.Transparency = 0.12
		p.Reflectance = 0.1
	end
	return { a, b }
end

-- Every part of it goes the way `from` goes to `to`. (Done before it is made a mover.)
local function turnAll(m: Model, from: CFrame, to: CFrame)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = to * from:ToObjectSpace(p.CFrame)
		end
	end
end

-- A fire in an iron basket: seen from far (Client/Controllers/GlintController).
local function basket(parent: Instance, where: Vector3, scale: number, range: number, far: number?): Model
	local m = model(parent, "FireBasket")
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		beam(m, "Rib", where + V(math.cos(a) * 0.5, -0.9, math.sin(a) * 0.5) * scale, where + V(math.cos(a) * 1.0, 0.5, math.sin(a) * 1.0) * scale, 0.16 * scale, 0.16 * scale, "ironDark")
	end
	local ring = part(m, "Ring", V(0.2, 2.1, 2.1) * scale, CFrame.new(where + V(0, 0.45, 0) * scale) * CFrame.Angles(0, 0, rad(90)), "ironDark")
	;(ring :: Part).Shape = Enum.PartType.Cylinder
	local coals = ball(m, "Coals", V(1.5, 0.8, 1.5) * scale, CFrame.new(where + V(0, -0.3, 0) * scale), "ember")
	coals.Color = Color3.fromRGB(150, 76, 28) -- (a glow, not a red lamp)
	local core = K.fireAt(m, where + V(0, 0.7, 0) * scale, scale, range)
	if far then
		core:SetAttribute("Glint", "candle")
		core:SetAttribute("GlintFar", far)
		CollectionService:AddTag(core, "TLK_Glint")
	end
	return m
end
local function firePost(parent: Instance, foot: Vector3, far: number?): Model
	local m = model(parent, "FirePost")
	beam(m, "Post", foot - V(0, 0.6, 0), foot + V(jit(0.15), 5.4, jit(0.15)), 0.55, 0.55, "oakDark")
	for _, s in { -1, 1 } do
		beam(m, "Foot", foot + V(s * 1.1, 0.1, 0), foot + V(0, 1.8, 0), 0.3, 0.3, "oakDark")
		beam(m, "Foot", foot + V(0, 0.1, s * 1.1), foot + V(0, 1.8, 0), 0.3, 0.3, "oakDark")
	end
	basket(m, foot + V(0, 6.2, 0), 0.72, 34, far)
	for _, d in m:GetDescendants() do
		if d:IsA("PointLight") then
			d.Brightness, d.Range = 1.25, 30
		end
	end
	return m
end
-- A miner's lantern on a nail or a hook: a small warm light, no fire. `hook`: where it hangs from.
local function lamp(parent: Instance, hook: Vector3, bright: number?, range: number?, far: number?): Model?
	local source = (assets.Props :: any):FindFirstChild("Lantern")
	local m = model(parent, "MinersLantern")
	light(pole(m, "Cord", hook, hook - V(0, 0.5, 0), 0.05, "ironDark"))
	if source then
		local l = source:Clone() :: Model
		local box, size = l:GetBoundingBox()
		l:PivotTo(CFrame.new(hook - V(0, 0.5 + size.Y / 2, 0)) * CFrame.Angles(0, rad(rand(0, 90)), 0) * box:ToObjectSpace(l:GetPivot()))
		l.Parent = m
		for _, d in l:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				light(d)
			end
		end
	end
	local flame = light(part(m, "Flame", V(0.18, 0.34, 0.18), CFrame.new(hook - V(0, 1.45, 0)), "ember", Color3.fromRGB(214, 140, 66)))
	K.pointLight(flame, Color3.fromRGB(255, 168, 92), bright or 0.9, range or 19, false)
	if far then
		flame:SetAttribute("Glint", "candle")
		flame:SetAttribute("GlintFar", far)
		CollectionService:AddTag(flame, "TLK_Glint")
	end
	return m
end

-- where the earth is under a point (the builder's own things are not asked)
local function groundUnder(p: Vector3, up: number?, down: number?): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Terrain }
	params.IgnoreWater = true
	local from = up or 3
	local hit = workspace:Raycast(p + V(0, from, 0), V(0, -(from + (down or 60)), 0), params)
	return if hit then hit.Position.Y else nil
end

--==========================================================================
-- ROAD: sleepers and rails
--==========================================================================
-- Rails along a line from s0 to s1; `ties`: with their sleepers.
local function rails(f: Instance, line: any, s0: number, s1: number, ties: boolean)
	local s = s0
	while s < s1 - 0.05 do
		local e = if s1 - s < 7.5 then s1 else s + 5.2
		for _, side in { -GAUGE, GAUGE } do
			local a, b = (line:at(s) * CFrame.new(side, RAIL - 0.2, 0)).Position, (line:at(e) * CFrame.new(side, RAIL - 0.2, 0)).Position
			light(beam(f, "Rail", a - (b - a).Unit * 0.04, b + (b - a).Unit * 0.04, 0.26, 0.4, "iron"))
		end
		s = e
	end
	if ties then
		s = s0 + 0.7
		while s < s1 - 0.3 do
			local c = line:at(s) * CFrame.new(jit(0.18), 0.14, 0) * CFrame.Angles(0, jit(0.05), jit(0.01))
			light(part(f, "Sleeper", V(5.2 + jit(0.4), 0.38, 0.85), c, "oakDark"))
			s += 3.05
		end
	end
end

local S1, S2 = road:sAt(GAP.From), road:sAt(GAP.To) -- the bridge's gap
local SP = road:sAt(P.Crane.Points) -- the points
local BLADE = 9.6 -- how long their two tongues are
local SEND = road:sAt(720)

local function rail()
	local f = section("Road")
	K.seed(5101)
	rails(f, road, 5, S1 - 1, true)
	rails(f, road, S2 + 0.8, SP - 0.4, true)
	rails(f, road, SP + BLADE + 0.3, SEND + P.Road.Tail - 3, true)
	-- the stop at the top
	local top = road:at(4.4)
	for _, side in { -1.9, 1.9 } do
		beam(f, "Stop", (top * CFrame.new(side, -0.8, 0)).Position, (top * CFrame.new(side, 2.6, 0)).Position, 0.8, 0.8, "oakDark")
		light(beam(f, "Stop", (top * CFrame.new(side, 0.2, 2.6)).Position, (top * CFrame.new(side, 2, 0.2)).Position, 0.5, 0.5, "oakDark"))
	end
	beam(f, "Stop", (top * CFrame.new(-2.7, 1.9, -0.6)).Position, (top * CFrame.new(2.7, 1.9, -0.6)).Position, 0.8, 0.9, "oakDark")
	-- where the road is broken off, its rails hang over the hole
	for _, e in { { S1 - 1, -1 }, { S2 + 0.8, 1 } } do
		for _, side in { -GAUGE, GAUGE } do
			local c = road:at(e[1]) * CFrame.new(side, RAIL - 0.2, 0)
			light(beam(f, "Rail", c.Position, (c * CFrame.new(jit(0.5), -rand(0.5, 1.1), e[2] * rand(1.2, 2.4))).Position, 0.26, 0.4, "iron"))
		end
	end
	-- the blind way at the points: rails that go on toward the wall, to a stop of logs before the rock
	local out = road:at(SP) * CFrame.Angles(0, rad(21), 0)
	for _, side in { -GAUGE, GAUGE } do
		light(beam(f, "Rail", (out * CFrame.new(side, RAIL - 0.2, -BLADE - 0.3)).Position, (out * CFrame.new(side, RAIL - 0.2, -BLADE - 6.4)).Position, 0.26, 0.4, "iron"))
	end
	for k = 0, 2 do
		light(part(f, "Sleeper", V(5, 0.38, 0.85), out * CFrame.new(0, 0.14, -BLADE - 1 - k * 2.4), "oakDark"))
	end
	for k = 0, 2 do
		light(pole(f, "StopLog", (out * CFrame.new(-2.6, 1 + k * 1.1, -BLADE - 6.8 - (k % 2) * 0.3)).Position, (out * CFrame.new(2.4, 1 + k * 1.1 + jit(0.1), -BLADE - 6.8)).Position, 0.56, "oakDark"))
	end
	say(("road: %.0f studs of it, %d parts"):format(road.length, #f:GetDescendants()))
end

--==========================================================================
-- TIMBER: what stands along the road
--==========================================================================
-- A frame that holds a passage up: two props, a cap, and boards behind them. `c`: the middle of its foot, -Z the way in.
local function frame(f: Instance, c: CFrame, wide: number, high: number, roofBack: number?)
	local m = model(f, "Frame")
	for _, s in { -1, 1 } do
		beam(m, "Prop", (c * CFrame.new(s * (wide / 2 + 0.25), -0.8, 0)).Position, (c * CFrame.new(s * (wide / 2 - 0.05), high, 0)).Position, 0.9, 0.8, "oakDark", c.LookVector)
	end
	beam(m, "Cap", (c * CFrame.new(-wide / 2 - 0.9, high + 0.45, 0)).Position, (c * CFrame.new(wide / 2 + 0.9, high + 0.45 + jit(0.15), 0)).Position, 0.95, 0.95, "oakDark")
	if roofBack then
		for k = 0, math.floor(wide / 1.5) do
			local x = -wide / 2 + 0.4 + k * 1.5
			beam(m, "RoofBoard", (c * CFrame.new(x, high + 1.05, 0.7)).Position, (c * CFrame.new(x + jit(0.2), high + 1.05 + jit(0.12), -roofBack)).Position, 1.36, 0.24, "planks")
		end
	end
	return m
end

-- A screen of boards on the edge: whoever is behind it, on the side of the wall, is in the dark.
local function screen(f: Instance, degrees: number, wide: number, high: number)
	local m = model(f, "Screen")
	local c = by(degrees, 4.7) * CFrame.Angles(0, 0, rad(-3))
	for _, z in { -wide / 2 + 0.3, 0, wide / 2 - 0.3 } do
		beam(m, "Post", (c * CFrame.new(0.35, -2.6, z)).Position, (c * CFrame.new(0.35, high + rand(-0.1, 0.5), z)).Position, 0.6, 0.6, "oakDark", Vector3.xAxis)
	end
	local rows = 5
	for k = 1, rows do
		local y = (k - 0.5) * high / rows
		local short = if k == rows then rand(0, 2.2) else 0
		local b = part(m, "Board", V(0.32, high / rows - 0.1, wide - short), c * CFrame.new(-0.12, y, (if chance(0.5) then 1 else -1) * short / 2) * CFrame.Angles(jit(0.012), 0, jit(0.03)), "planks")
		b.CastShadow = true
	end
	for _, z in { -wide / 2 + 1, wide / 2 - 1 } do
		light(beam(m, "Strut", (c * CFrame.new(-0.4, 3.9, z)).Position, (c * CFrame.new(-1.5, -0.1, z + jit(0.3))).Position, 0.4, 0.4, "oakDark"))
	end
	-- (no ray of the server's may slip through a crack that nobody could hide in)
	local solid = unseen(m, "Solid", V(0.3, high - 0.3, wide), c * CFrame.new(0.05, high / 2 - 0.15, 0))
	solid.CanTouch = false
end

local G0, G1 = road:sAt(P.Gallery.From), road:sAt(P.Gallery.To)
local GALLERY = { high = 9.4, pit = 4.7, wall = -7.4 }

local function gallery(f: Instance)
	local m = model(f, "Gallery")
	local n = math.round((G1 - G0) / 4.7)
	for i = 0, n do
		local c = road:at(G0 + (G1 - G0) * i / n)
		beam(m, "Post", (c * CFrame.new(GALLERY.pit + 0.35, -2.4, 0)).Position, (c * CFrame.new(GALLERY.pit + 0.2, GALLERY.high, 0)).Position, 0.8, 0.8, "oakDark", c.LookVector)
		beam(m, "Post", (c * CFrame.new(GALLERY.wall, -0.8, 0)).Position, (c * CFrame.new(GALLERY.wall + 0.1, GALLERY.high, 0)).Position, 0.8, 0.8, "oakDark", c.LookVector)
		beam(m, "Cap", (c * CFrame.new(GALLERY.wall - 0.7, GALLERY.high + 0.4, 0)).Position, (c * CFrame.new(GALLERY.pit + 1.1, GALLERY.high + 0.4, 0)).Position, 0.9, 0.9, "oakDark")
	end
	-- the roof: boards along the road, here and there one of them gone
	for i = 0, n - 1 do
		local a, b = road:at(G0 + (G1 - G0) * i / n), road:at(G0 + (G1 - G0) * (i + 1) / n)
		for k = 0, 7 do
			local x = GALLERY.wall - 0.2 + k * 1.62
			if not chance(0.07) then
				beam(m, "RoofBoard", (a * CFrame.new(x, GALLERY.high + 0.98 + jit(0.06), 0.1)).Position, (b * CFrame.new(x + jit(0.12), GALLERY.high + 0.98 + jit(0.06), -0.1)).Position, 1.5, 0.24, "planks")
			end
		end
		-- (what the server's rays meet: the whole side, and the roof)
		local mid = a:Lerp(b, 0.5)
		local long = (b.Position - a.Position).Magnitude + 0.3
		unseen(m, "Solid", V(0.3, GALLERY.high + 2, long), mid * CFrame.new(GALLERY.pit + 0.1, GALLERY.high / 2 - 0.6, 0)).CanCollide = true
		unseen(m, "Solid", V(GALLERY.pit - GALLERY.wall + 1, 0.3, long), mid * CFrame.new((GALLERY.pit + GALLERY.wall) / 2, GALLERY.high + 1, 0))
	end
	-- the side of the pit: upright boards with cracks between them, through which his light comes in stripes
	local s = G0 + 0.3
	while s < G1 - 0.5 do
		local wide = rand(1.25, 1.75)
		local c = road:at(s + wide / 2)
		local high = GALLERY.high + rand(-0.5, 0.3)
		if not chance(0.05) then
			local b = part(m, "Board", V(0.28, high + 1.4, wide), c * CFrame.new(GALLERY.pit - 0.2, high / 2 - 0.7, 0) * CFrame.Angles(jit(0.012), 0, jit(0.01)), "planks")
			b.CanCollide = false
			b.CanQuery = false
		end
		s += wide + rand(0.12, 0.34)
	end
	return m
end

local function ladder(f: Instance)
	-- from the lower round to the upper, on the face of the rock
	local m = model(f, "Ladder")
	local foot, head = at(P.Ladder.At, -OUTER + 0.9, -0.3), at(P.Ladder.Top, INNER + 0.8, 3.4)
	local mid = (foot + head) / 2
	local along = (head - foot)
	local flat = V(along.X, 0, along.Z).Unit
	local side = flat:Cross(Vector3.yAxis)
	local up = along.Unit
	local cf = CFrame.fromMatrix(mid, side, up, side:Cross(up))
	for _, s in { -0.95, 0.95 } do
		light(beam(m, "Pole", foot + side * s, head + side * s, 0.34, 0.34, "oakDark", side))
	end
	local n = math.floor(along.Magnitude / 1.25)
	for k = 1, n - 1 do
		local p = foot + along * (k / n)
		light(pole(m, "Rung", p - side * 1.05, p + side * 1.05, 0.14, "oak"))
	end
	-- (what one climbs)
	local truss = Instance.new("TrussPart")
	truss.Name = "Climb"
	truss.Anchored = true
	truss.Size = V(2, math.floor(along.Magnitude / 2) * 2, 2)
	truss.CFrame = cf * CFrame.new(0, 0, 0.7)
	truss.Transparency = 1
	truss.Parent = m
	mark("LadderFoot", CFrame.lookAt(foot + V(0, 3, 0) - flat * 2, foot + V(0, 3, 0)))
	mark("LadderHead", CFrame.lookAt(at(P.Ladder.Top, 1, 3), at(P.Ladder.Top, 6, 3)))
end

local function timber()
	marks = folder(root, "Marks")
	local f = section("Timber")
	K.seed(5102)
	for _, degrees in P.Screens do
		screen(f, degrees, rand(7.6, 8.4), rand(6.4, 7))
	end
	gallery(f)
	ladder(f)
	-- the pockets: three posts and a cap before the hollow, boards over one half of it: behind them it is dark
	for i, degrees in P.Pockets do
		local s = if i % 2 == 0 then 1 else -1
		local m = model(f, "Pocket")
		local c = by(degrees, -OUTER + 0.7)
		local high = 6.9
		for _, z in { -5.6, 0, 5.6 } do
			beam(m, "Prop", (c * CFrame.new(0, -0.9, z)).Position, (c * CFrame.new(-0.1, high, z)).Position, 0.8, 0.8, "oakDark", c.LookVector)
		end
		beam(m, "Cap", (c * CFrame.new(-0.1, high + 0.4, -6.4)).Position, (c * CFrame.new(-0.1, high + 0.4, 6.4)).Position, 0.9, 0.9, "oakDark")
		for k = 0, 4 do
			local wide = 5.9 + (if k == 4 then -1.6 else 0)
			part(m, "Board", V(0.3, 1.26, wide), c * CFrame.new(0.42, 0.62 + k * 1.34, -s * (2.9 - (if k == 4 then 0.7 else 0))) * CFrame.Angles(jit(0.02), 0, jit(0.02)), "planks")
		end
		unseen(m, "Solid", V(0.3, high, 5.8), c * CFrame.new(0.2, high / 2, -s * 2.9))
		if shape.y(degrees) > -8 then
			for k = 0, 7 do
				local z = -5.3 + k * 1.52
				beam(m, "RoofBoard", (c * CFrame.new(0.9, high + 0.95, z)).Position, (c * CFrame.new(-7.2, high + 1.25 + jit(0.15), z + jit(0.2))).Position, 1.42, 0.24, "planks")
			end
		end
		mark("Pocket" .. i, c * CFrame.new(-3.2, 2.6, -s * 3.1))
	end
	-- the three side tunnels
	local function tunnelFrames(from: Vector3, to: Vector3, wide: number, high: number, every: number)
		local long = (to - from) * V(1, 0, 1)
		local n = math.max(1, math.round(long.Magnitude / every))
		for k = 0, n do
			local p = from:Lerp(to, k / n)
			frame(f, CFrame.lookAt(p, p + long), wide, high)
		end
	end
	local a = ADIT.A
	local cut = lower(at(P.Bridge.Adit, -OUTER - 3), a.y - 1)
	frame(f, by(P.Bridge.Adit, -OUTER - 0.6) * CFrame.Angles(0, rad(90), 0), 6.2, 7, 6)
	tunnelFrames(cut:Lerp(a.bend, 0.45), cut:Lerp(a.bend, 0.46), 6.2, 6.8, 5)
	tunnelFrames(a.bend:Lerp(a.winch, 0.22), a.bend:Lerp(a.winch, 0.72), 6.1, 6.6, 6)
	tunnelFrames(a.bend:Lerp(a.back, 0.35), a.bend:Lerp(a.back, 0.36), 6.1, 6.6, 6)
	local b = ADIT.B
	frame(f, by(P.Crane.Adit, -OUTER - 0.6) * CFrame.Angles(0, rad(90), 0), 6.2, 7)
	tunnelFrames(b.bend:Lerp(b.back, 0.4), b.bend:Lerp(b.back, 0.41), 6.6, 6.6, 6)
	local c = ADIT.C
	frame(f, by(P.Rock.Adit, -OUTER - 0.6) * CFrame.Angles(0, rad(90), 0), 6.4, 7)
	tunnelFrames(c.bend:Lerp(c.left, 0.5), c.bend:Lerp(c.left, 0.51), 6.4, 6.6, 6)
	tunnelFrames(c.bend:Lerp(c.right, 0.45), c.bend:Lerp(c.right, 0.46), 6.6, 6.6, 6)
	-- the fallen tunnel
	for _, k in { 3.2, 9.4, 15.6 } do
		frame(f, CFrame.lookAt(MOUTH + V(0, 0, k), MOUTH + V(0, 0, k + 1)), P.Tunnel.Wide - 1.6, P.Tunnel.High - 1.9)
	end
	for _, k in { 22, 32 } do
		frame(f, CFrame.lookAt(MOUTH + V(0, 0, k), MOUTH + V(0, 0, k + 1)), ROOM.Wide - 2.4, ROOM.High - 2.2)
	end
	-- the slit between the winch and the bridge: boards over the hole, with one missing at the height of the eyes
	local w = a.window
	local look = CFrame.lookAt(w, V(a.winch.X + 4.5, w.Y, a.winch.Z + 3))
	for _, row in { { -0.4, 1.7 }, { 1.35, 1.7 }, { 5.3, 1.8 }, { 7, 1.5 } } do
		part(f, "WindowBoard", V(7 + jit(0.4), row[2], 0.4), look * CFrame.new(jit(0.2), row[1], jit(0.08)) * CFrame.Angles(0, 0, jit(0.02)), "planks")
	end
	for _, s in { -2.8, 2.8 } do
		beam(f, "WindowPost", (look * CFrame.new(s, -1.2, -0.45)).Position, (look * CFrame.new(s, 7.4, -0.45)).Position, 0.7, 0.6, "oakDark")
	end
	say(("timber: %d parts"):format(#f:GetDescendants()))
end

--==========================================================================
-- STATIONS: what is worked at, and the cart itself. All that moves is a mover: configs/Pit and Shared/World/PitMoves say how.
--==========================================================================
local STONE = Color3.fromRGB(118, 114, 108)

local function bridge(f: Instance)
	local a, b = road:at(S1), road:at(S2)
	local over = 1.3
	local lies = CFrame.lookAt((a.Position + b.Position) / 2, b.Position) -- (its zero: the middle of the gap, at the height of the road)
	local long = (b.Position - a.Position).Magnitude + 2 * over
	local m = model(f, "Bridge")
	local body = unseen(m, "Body", V(P.Bridge.Wide, 0.8, long), lies * CFrame.new(0, -0.35, 0))
	for _, x in { -3.6, -1.7, 1.7, 3.6 } do
		beam(m, "Joist", (lies * CFrame.new(x, -0.75, -long / 2)).Position, (lies * CFrame.new(x, -0.75, long / 2)).Position, 0.7, 0.8, "oakDark")
	end
	local n = math.floor(long / 1.42)
	for k = 0, n - 1 do
		local z = -long / 2 + (k + 0.5) * long / n
		part(m, "Plank", V(P.Bridge.Wide + jit(0.3), 0.34, long / n - 0.07), lies * CFrame.new(jit(0.1), -0.13, z) * CFrame.Angles(0, jit(0.01), 0), "planks")
	end
	for _, x in { -GAUGE, GAUGE } do
		beam(m, "Rail", (lies * CFrame.new(x, RAIL - 0.2, -long / 2 + 0.4)).Position, (lies * CFrame.new(x, RAIL - 0.2, long / 2 - 0.4)).Position, 0.26, 0.4, "iron")
	end
	for _, z in { -long / 2 + 1.2, long / 2 - 1.2 } do
		part(m, "Band", V(P.Bridge.Wide + 0.5, 0.16, 0.7), lies * CFrame.new(0, 0.1, z), "ironDark")
	end
	-- two rings at its loose end, for the ropes
	for _, x in { -4.2, 4.2 } do
		part(m, "Ring", V(0.3, 0.9, 0.9), lies * CFrame.new(x, 0.35, long / 2 - 0.9), "ironDark")
	end
	-- it turns about its far end; upright it leans against the two posts that stand there
	local hinge = lies * CFrame.new(0, -0.5, -long / 2 + 0.6)
	m:SetAttribute("Lies", body.CFrame)
	m:SetAttribute("Hinge", hinge)
	turnAll(m, hinge, hinge * CFrame.Angles(rad(-P.Bridge.Up), 0, 0))
	mover(m, body)
	body.CanCollide = true

	local g = model(f, "BridgePosts")
	local c = road:at(S2 + 3.2)
	for _, s in { -1, 1 } do
		beam(g, "Post", (c * CFrame.new(s * 5.3, -2.4, 0)).Position, (c * CFrame.new(s * 5.2, 14.6, 0.6)).Position, 1.05, 1.05, "oakDark", c.LookVector)
		light(beam(g, "Brace", (c * CFrame.new(s * 5.3, 0.4, -5)).Position, (c * CFrame.new(s * 5.2, 9.4, 0)).Position, 0.7, 0.7, "oakDark"))
	end
	beam(g, "Head", (c * CFrame.new(-6.2, 14.9, 0.6)).Position, (c * CFrame.new(6.2, 15, 0.6)).Position, 1.1, 1.1, "oakDark")
	for _, s in { -1, 1 } do
		light(piece("WorksKit", "RamWheel_Wood", c * CFrame.new(s * 4.3, 14.9, 1.6), g, 0.55) :: BasePart)
	end
	-- the two broken ends of the road are shored up with planks
	for _, e in { { S1, -1 }, { S2, 1 } } do
		for k = 0, 2 do
			local s = e[1] + e[2] * (0.75 + k * 1.45)
			part(g, "Shore", V(10.4 + jit(0.8), 0.5, 1.38), road:at(s) * CFrame.new(-0.6 + jit(0.2), -0.24, 0), "planks")
		end
		for _, x in { -4.6, -1.6, 1.4, 4.2 } do
			beam(g, "Pile", (road:at(e[1] + e[2] * 0.5) * CFrame.new(x, 0, 0)).Position, (road:at(e[1] + e[2] * 0.9) * CFrame.new(x + jit(0.3), -rand(5, 8), 0)).Position, 0.8, 0.8, "oakDark")
		end
	end
	-- a trestle to lean over: nobody is meant to run into the hole with the cart
	mark("BridgeEdge", road:at(S1) * CFrame.new(0, 3, 0))
end

-- The winch, in the dark: the pieces of the camps' winches, half as large. Whoever turns it looks north, at the slit.
local function winch(f: Instance)
	local foot = CFrame.new(ADIT.A.turn)
	local m = model(f, "Winch")
	local k = 0.5
	piece("RuinKit", "WinchFrame_Wood", foot, m, k, true)
	piece("RuinKit", "WinchFrame_Iron", foot, m, k)
	local axle = foot * CFrame.new(0, 6.4 * k, 0)
	local drum = model(m, "Drum")
	local body = light(unseen(drum, "Body", V(3, 1, 1), axle))
	for _, name in { "WinchDrum_Wood", "WinchDrum_Rope", "WinchDrum_Iron", "WinchCrank_Iron", "WinchCrank_Wood" } do
		piece("RuinKit", name, axle, drum, k)
	end
	mover(drum, body)
	-- the rope: up to the roof, and out through the slit
	local w = ADIT.A.window
	light(pole(m, "Rope", (axle * CFrame.new(0.2, 0.9, 0.4)).Position, V(foot.X + 0.6, foot.Y + 6.9, foot.Z + 1.6), 0.09, "burlap"))
	light(pole(m, "Rope", V(foot.X + 0.6, foot.Y + 6.9, foot.Z + 1.6), w + V(-0.8, 3.6, -0.4), 0.09, "burlap"))
	light(pole(m, "Rope", w + V(-0.8, 3.6, -0.4), (road:at(S2 + 3.2) * CFrame.new(-4.3, 14.6, 1.6)).Position, 0.09, "burlap"))
	mark("Winch", foot * CFrame.new(0, 3.2, -1.7))
	mark("WinchLook", w + V(0, 3.4, 0))
end

-- The crane: two posts on the edge, a boom over the drop, and under it a walk of planks with the lever at its end.
local function crane(f: Instance)
	local m = model(f, "Crane")
	local d = P.Crane.At
	local out = INNER + P.Crane.Out
	local function c(side: number, up: number, along: number): Vector3
		return at(d, side, up, along)
	end
	for _, z in { -2.5, 2.5 } do
		beam(m, "Mast", c(5.6, -3, z), c(5.4, 13.6, z * 0.62), 1.05, 1.05, "oakDark", Vector3.xAxis)
		light(beam(m, "Brace", c(5.5, 8.6, z * 0.75), c(11.5, 14.1, 0), 0.6, 0.6, "oakDark"))
	end
	beam(m, "Head", c(5.4, 13.8, -2.9), c(5.4, 13.8, 2.9), 1.1, 1.1, "oakDark")
	light(beam(m, "Cross", c(5.5, 6.4, -2.2), c(5.5, 6.6, 2.2), 0.7, 0.7, "oakDark"))
	beam(m, "Boom", c(-2, 14.2, 0), c(out + 1.6, 15.6, 0), 1.2, 1.3, "oakDark")
	-- it is held back by two ropes from the rock
	for _, z in { -3.4, 3.4 } do
		light(pole(m, "Stay", c(-1.6, 14.4, 0), c(-OUTER - 3.4, 9.4, z), 0.11, "burlap"))
	end
	light(piece("WorksKit", "RamWheel_Wood", by(d, out + 0.8, 14.2) * CFrame.Angles(0, rad(90), 0), m, 0.8) :: BasePart)
	-- the walk
	for _, z in { -1.15, 1.15 } do
		beam(m, "Joist", c(3.7, -0.2, z), c(out + 1.1, -0.2, z), 0.6, 0.8, "oakDark")
		light(beam(m, "Prop", c(5.9, -7.4, z), c(11.4, -0.7, z), 0.7, 0.7, "oakDark"))
	end
	local x = 4.1
	while x < out + 0.8 do
		local wide = rand(1.05, 1.4)
		part(m, "Plank", V(wide - 0.08, 0.26, 3.1 + jit(0.4)), by(d, x + wide / 2, 0.33) * CFrame.new(0, 0, jit(0.12)) * CFrame.Angles(0, jit(0.03), jit(0.012)), "planks")
		x += wide
	end
	-- (one end of it hangs from the boom)
	for _, z in { -1.5, 1.5 } do
		light(pole(m, "Chain", c(out + 0.8, 13.6, 0), c(out + 0.7, 0.4, z), 0.1, "ironDark"))
	end
	-- the lever, on a post; a rag tied to it (green is the way on, everywhere in this castle)
	local foot = by(d, out + 0.35, 0.4)
	beam(m, "LeverPost", (foot * CFrame.new(0.2, -0.2, 0)).Position, (foot * CFrame.new(0.2, 2.9, 0)).Position, 0.7, 0.7, "oakDark")
	local lever = model(f, "Lever")
	local hinge = foot * CFrame.new(-0.28, 2.3, 0)
	local body = light(unseen(lever, "Body", V(0.4, 0.4, 0.4), hinge))
	beam(lever, "Bar", (hinge * CFrame.new(0, -0.5, 0)).Position, (hinge * CFrame.new(0, 2.3, 0)).Position, 0.24, 0.3, "ironDark")
	pole(lever, "Grip", (hinge * CFrame.new(0, 1.6, 0)).Position, (hinge * CFrame.new(0, 2.6, 0)).Position, 0.2, "oak")
	part(lever, "Rag", V(0.1, 0.9, 0.7), hinge * CFrame.new(-0.08, 1.05, 0.42) * CFrame.Angles(rad(12), 0, 0), "linen", Color3.fromRGB(74, 104, 70))
	lever:SetAttribute("Hinge", hinge)
	turnAll(lever, hinge, hinge * CFrame.Angles(rad(P.Crane.Lean), 0, 0))
	mover(lever, body)
	-- the chain from the lever to the points
	light(pole(m, "Chain", c(out + 0.4, 0.1, 1.6), c(4, 0.1, 1.6), 0.08, "ironDark"))
	light(pole(m, "Chain", c(4, 0.1, 1.6), (road:at(SP - 0.4) * CFrame.new(3, 0.2, 0)).Position, 0.08, "ironDark"))
	mark("Lever", foot * CFrame.new(-0.5, 3, 0))
	-- the points: two tongues of iron, that lie to the blind way
	for i, side in { -GAUGE, GAUGE } do
		local t = model(f, "Tongue" .. i)
		local heel = road:at(SP) * CFrame.new(side, RAIL - 0.2, 0)
		-- (`Main`: along the road, by its curve; `Side`: to the wall)
		local to = (road:at(SP + BLADE) * CFrame.new(side, RAIL - 0.2, 0)).Position
		local main = CFrame.lookAt(heel.Position, to)
		local off = (road:at(SP) * CFrame.Angles(0, rad(21), 0) * CFrame.new(side, RAIL - 0.2, -BLADE)).Position
		local blind = CFrame.lookAt(heel.Position, off)
		local b = light(unseen(t, "Body", V(0.3, 0.3, 0.3), main))
		beam(t, "Rail", heel.Position, to, 0.26, 0.4, "iron")
		t:SetAttribute("Main", main)
		t:SetAttribute("Side", blind)
		turnAll(t, main, blind)
		mover(t, b)
	end
	mark("Points", road:at(SP + 2) * CFrame.new(0, 1, 0))
end

-- The rock on the rails; over it, on the slope of what fell from the road above, the ore bucket on its rope.
local function rock(f: Instance)
	local d = P.Rock.At
	local place = by(d, 0.2)
	local m = model(f, "Boulder")
	local r = P.Rock.Radius
	local body = unseen(m, "Body", V(r * 1.7, r * 1.7, r * 1.7), place * CFrame.new(0, r * 0.86, 0))
	;(body :: Part).Shape = Enum.PartType.Ball
	local stone = piece("WorksKit", "Boulder_3", body.CFrame * CFrame.new(0, -r * 0.93, 0) * CFrame.Angles(0, rad(40), 0), m, r * 1.16)
	if stone then
		stone.Color = STONE
		stone.CastShadow = true
	end
	mover(m, body)
	body.CanCollide = true
	-- smaller ones about it, that stay
	for _, s in { { "Boulder_1", -3.2, 1.9, -3.4 }, { "Boulder_2", 3.4, 1.7, 3.9 }, { "Boulder_4", -4.6, 1.8, 3.4 }, { "Boulder_1", -6.6, 2.5, -1 } } do
		local p = piece("WorksKit", s[1] :: string, place * CFrame.new(s[2] :: number, -0.3, s[4] :: number) * CFrame.Angles(0, rand(0, 6), 0), f, s[3] :: number, true)
		if p then
			p.Color = STONE
		end
	end
	-- the hoist: a post at the broken edge above, a boom from its foot
	local h = model(f, "Hoist")
	local post = by(GAP.To + 1.6, INNER + 0.4)
	local tip = V(place.X, P.Rock.Pivot, place.Z)
	beam(h, "Post", (post * CFrame.new(0, -3, 0)).Position, (post * CFrame.new(0, 11.5, 0)).Position, 1.1, 1.1, "oakDark")
	beam(h, "Boom", (post * CFrame.new(0.4, 0.6, 0)).Position, tip + (tip - post.Position).Unit * 1.4, 1.05, 1.15, "oakDark")
	light(pole(h, "Stay", (post * CFrame.new(0, 11.2, 0)).Position, tip, 0.12, "burlap"))
	light(pole(h, "Stay", (post * CFrame.new(0, 11.2, 0)).Position, (by(GAP.To + 1.6, -OUTER - 2, 5.4)).Position, 0.12, "burlap"))
	light(piece("WorksKit", "RamWheel_Wood", CFrame.new(tip - V(0, 0.9, 0)) * place.Rotation, h, 0.6) :: BasePart)
	-- the bucket: a tub of staves; its zero is the pivot up there, so whoever swings it only turns it
	local b = model(f, "Bucket")
	local pivot = CFrame.new(tip) * place.Rotation
	local hang = P.Rock.Rope
	local own = light(unseen(b, "Body", V(0.5, 0.5, 0.5), pivot))
	light(pole(b, "Rope", pivot.Position, (pivot * CFrame.new(0, -hang + 2.2, 0)).Position, 0.13, "burlap"))
	local mid = pivot * CFrame.new(0, -hang - 1.7, 0)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		part(b, "Stave", V(0.32, 3.4, 1.16), mid * CFrame.Angles(0, -a, 0) * CFrame.new(1.95, 0, 0) * CFrame.Angles(0, 0, rad(-5)), "oakDark")
	end
	local bottom = part(b, "Floor", V(0.4, 3.7, 3.7), mid * CFrame.new(0, -1.5, 0) * CFrame.Angles(0, 0, rad(90)), "planks")
	;(bottom :: Part).Shape = Enum.PartType.Cylinder
	for _, y in { -1.1, 1.1 } do
		for k = 0, 11 do
			local a = (k + 0.5) / 12 * math.pi * 2
			part(b, "Hoop", V(0.14, 0.4, 1.2), mid * CFrame.Angles(0, -a, 0) * CFrame.new(2.12 + y * 0.09, y, 0), "ironDark")
		end
	end
	for _, z in { -1, 1 } do
		light(pole(b, "Bail", (mid * CFrame.new(0, 1.4, z * 2)).Position, (mid * CFrame.new(0, 3.9, 0)).Position, 0.12, "ironDark"))
	end
	for _ = 1, 5 do
		local o = piece("WorksKit", "Boulder_" .. math.random(1, 4), mid * CFrame.new(jit(0.9), 1.1 + jit(0.2), jit(0.9)) * CFrame.Angles(0, rand(0, 6), 0), b, 0.8)
		if o then
			o.Color = STONE
		end
	end
	b:SetAttribute("Pivot", pivot)
	-- (+X is the pit: held back, it hangs over the slope, on the side of the wall)
	turnAll(b, pivot, pivot * CFrame.Angles(0, 0, rad(-P.Rock.Back)))
	mover(b, own)
	-- what holds it back: a rope up to a ring in the rock, and from the ring down to a post by the road
	local tub = (own.CFrame * CFrame.new(-2, -hang + 0.6, 0)).Position
	local ring = by(GAP.From + 6, -OUTER + 1.2, -2.6).Position
	local stake = by(d - 4.4, -OUTER + 1.6)
	local r1 = model(f, "HoldRope")
	light(pole(r1, "Rope", tub, ring, 0.13, "burlap"))
	light(pole(r1, "Rope", ring, (stake * CFrame.new(0, 3, 0)).Position, 0.13, "burlap"))
	light(ball(r1, "Knot", V(0.7, 0.8, 0.7), stake * CFrame.new(0, 3, 0), "burlap"))
	beam(f, "Stake", (stake * CFrame.new(0, -1.5, 0)).Position, (stake * CFrame.new(-0.2, 3.7, 0)).Position, 0.75, 0.75, "oakDark")
	light(part(f, "RingIron", V(0.3, 1, 1), CFrame.new(ring) * place.Rotation, "ironDark"))
	mark("Rope", stake * CFrame.new(0.3, 3, 0))
	mark("Rock", place * CFrame.new(0, r, 0))
end

-- The mouth of the tunnel: what fell before it, and has to go.
local function fallen(f: Instance)
	local m = model(f, "Fallen")
	local face = MOUTH + V(0, 0, 0.6)
	local block = unseen(m, "Block", V(P.Tunnel.Wide + 2, P.Tunnel.High + 1, 2.4), CFrame.new(face + V(0, P.Tunnel.High / 2, 0.9)))
	block.CanTouch = false
	local s = piece("RuinKit", "Scree_Stone", CFrame.new(face + V(0.3, -0.5, 2.6)) * CFrame.Angles(0, rad(180), 0), m, 0.42, true)
	if s then
		s.Color = STONE
	end
	local rows = {
		{ 3, -4.2, 1.2, -0.4, 3.0 }, { 1, 0.4, 0.8, -1.6, 2.9 }, { 2, 4.4, 1, -0.6, 3.2 }, { 4, -2, 0.9, -1.4, 2.6 },
		{ 2, -4.9, 2.6, 0.9, 3 }, { 1, 5, 3.2, 1, 3 }, { 4, 1.6, 2.2, 0.4, 3.3 }, { 3, -1, 2.4, 0.8, 3.2 }, { 4, 0.6, 5.2, 1.3, 3.2 },
		{ 1, -2.4, 7.9, 1.6, 2.9 }, { 3, 2.6, 8, 1.7, 2.9 }, { 2, 4.7, 5, 1.6, 3 }, { 4, -4.9, 4.9, 1.6, 3 },
		{ 3, -2.9, 3.9, 0.5, 2.6 }, { 1, 2.4, 3.6, 0.1, 2.8 }, { 2, -0.3, 6, 0.8, 2.5 }, { 3, 3.7, 6.3, 1, 2.1 }, { 4, -4, 6.6, 1.1, 2.4 }, { 1, 0.9, 8.4, 1.2, 2 },
	}
	for _, b in rows do
		local p = piece("WorksKit", "Boulder_" .. b[1], CFrame.new(face + V(b[2], b[3] - 1.4, b[4])) * CFrame.Angles(rand(-0.3, 0.3), rand(0, 6), rand(-0.3, 0.3)), m, b[5], true)
		if p then
			local t = rand(0.82, 1.08)
			p.Color = Color3.new(STONE.R * t, STONE.G * t, STONE.B * t)
			p.CastShadow = true
		end
	end
	beam(m, "Beam", face + V(-5.4, 0.2, -2.6), face + V(1.4, 7.4, 0.8), 0.9, 0.9, "oakDark")
	beam(m, "Beam", face + V(5.8, -0.3, -1.6), face + V(2.6, 8.6, 0.9), 0.85, 0.85, "oakDark")
	mark("Fallen", CFrame.new(face + V(0, 4, 0)))
	-- the frame of its mouth, that stays
	frame(f, CFrame.lookAt(MOUTH + V(0, 0, 0.9), MOUTH + V(0, 0, 5)), P.Tunnel.Wide - 0.9, P.Tunnel.High - 0.6)
end

--[[
	A cart's lower half, for both of them: wheels, axles, frame, floor. `C`: its zero, on the line of the road, -Z the way it goes.
]]
local function chassis(m: Model, C: CFrame, long: number, wide: number, floorAt: number)
	for _, z in { -long * 0.32, long * 0.32 } do
		light(pole(m, "Axle", (C * CFrame.new(-2.1, RAIL + 0.95, z)).Position, (C * CFrame.new(2.1, RAIL + 0.95, z)).Position, 0.2, "ironDark"))
		for _, x in { -GAUGE - 0.1, GAUGE + 0.1 } do
			piece("WorksKit", "RamWheel_Wood", C * CFrame.new(x, RAIL + 0.95, z), m, 0.63)
			piece("WorksKit", "RamWheel_Iron", C * CFrame.new(x, RAIL + 0.95, z), m, 0.63)
		end
	end
	for _, x in { -1.25, 1.25 } do
		beam(m, "Sill", (C * CFrame.new(x, floorAt - 0.45, -long / 2)).Position, (C * CFrame.new(x, floorAt - 0.45, long / 2)).Position, 0.55, 0.6, "oakDark")
	end
	local n = 4
	for k = 1, n do
		part(m, "FloorPlank", V(wide / n - 0.06, 0.24, long - 0.3 + jit(0.2)), C * CFrame.new((k - (n + 1) / 2) * wide / n, floorAt, jit(0.08)), "planks")
	end
end

-- THE CART OF POWDER
local function powder(f: Instance)
	local size = P.Cart.Size
	local C = road:at(P.Cart.Start)
	local m = model(f, "Cart")
	local body = unseen(m, "Body", size, C * CFrame.new(0, RAIL - 0.2 + size.Y / 2, 0))
	local floorAt = 2.75
	chassis(m, C, size.Z, size.X - 0.5, floorAt)
	-- stakes and boards at its sides
	for _, x in { -2.25, 2.25 } do
		for _, z in { -4.2, -1.4, 1.4, 4.2 } do
			beam(m, "StakePost", (C * CFrame.new(x, floorAt - 0.5, z)).Position, (C * CFrame.new(x * 1.03, floorAt + 2.75, z)).Position, 0.34, 0.34, "oakDark")
		end
		for k = 0, 2 do
			beam(m, "SideBoard", (C * CFrame.new(x * 0.95, floorAt + 0.55 + k * 0.92, -4.5)).Position, (C * CFrame.new(x * 0.95, floorAt + 0.55 + k * 0.92 + jit(0.06), 4.5)).Position, 0.18, 0.8, "planks")
		end
	end
	-- six barrels, and two on top of them
	local barrel = (assets.Props :: any):FindFirstChild("Barrel")
	local function put(x: number, y: number, z: number, lying: boolean?)
		if not barrel then
			return
		end
		local b = barrel:Clone() :: Model
		b:ScaleTo(b:GetScale() * 0.72)
		local box, s = b:GetBoundingBox()
		local up = if lying then CFrame.Angles(0, 0, rad(90)) else CFrame.new(0, s.Y / 2, 0) * CFrame.Angles(0, rand(0, 6), 0)
		b:PivotTo(C * CFrame.new(x, y, z) * up * box:ToObjectSpace(b:GetPivot()))
		b.Parent = m
	end
	for _, z in { -3.1, -0.75, 1.6 } do
		put(-1.06, floorAt + 0.1, z)
		put(1.06, floorAt + 0.1, z)
	end
	put(0, floorAt + 1.05, 3.75, true)
	-- a cloth over them, tied down
	for k, z in { -3.2, -0.6, 1.9 } do
		part(m, "Cloth", V(4.5, 0.12, 2.75), C * CFrame.new(jit(0.05), size.Y - 0.5 - (if k == 3 then 0.18 else 0), z) * CFrame.Angles(rad(if k == 3 then 7 else jit(2)), 0, rad(jit(2))), "burlap")
	end
	for _, x in { -2.27, 2.27 } do
		part(m, "Cloth", V(0.1, 1.15, 7.6), C * CFrame.new(x, size.Y - 1, -0.7) * CFrame.Angles(0, 0, rad(x * -3)), "burlap")
	end
	for _, z in { -2.6, 1.2 } do
		pole(m, "Cord", (C * CFrame.new(-2.36, size.Y - 0.36, z)).Position, (C * CFrame.new(2.36, size.Y - 0.36, z)).Position, 0.07, "burlap")
	end
	-- the bar one pushes
	beam(m, "PushBar", (C * CFrame.new(-2.2, 4.1, 4.95)).Position, (C * CFrame.new(2.2, 4.1, 4.95)).Position, 0.34, 0.34, "oakDark")
	-- the fuse: out of the first barrel, over the front
	pole(m, "Fuse", (C * CFrame.new(0.2, 5.4, -4.3)).Position, (C * CFrame.new(0.9, 3.6, -4.85)).Position, 0.08, "linen")
	mover(m, body)
	body.CanCollide = true
	m:SetAttribute("Lift", RAIL - 0.2 + size.Y / 2) -- (its middle over the line of the road)
	mark("Fuse", C * CFrame.new(0.9, 3.9, -4.9))
	mark("Cart", C * CFrame.new(0, 3, 0))
end

local function stations()
	marks = folder(root, "Marks")
	local f = section("Stations")
	K.seed(5103)
	bridge(f)
	winch(f)
	crane(f)
	rock(f)
	fallen(f)
	powder(f)
	say(("stations: %d parts"):format(#f:GetDescendants()))
end

--==========================================================================
-- THINGS
--==========================================================================
-- Those whom his light has caught before anybody came: men of stone, in the middle of a step. (Degrees for each joint: tools/PoseBody.)
local STILLS: { [string]: any } = {
	shield = { Waist = { 9, -14, 0 }, Neck = { -12, 26, 0 }, RightShoulder = { 118, 24, 0 }, RightElbow = { 78, 0, 0 }, LeftShoulder = { -24, 0, -28 }, LeftElbow = { 34, 0, 0 }, RightHip = { 28, 0, 0 }, RightKnee = { -24, 0, 0 }, LeftHip = { -20, 0, -4 }, LeftKnee = { -22, 0, 0 } },
	run = { Waist = { -16, 8, 0 }, Neck = { 6, 44, 0 }, RightShoulder = { -46, 0, 8 }, RightElbow = { 84, 0, 0 }, LeftShoulder = { 62, 0, -8 }, LeftElbow = { 88, 0, 0 }, RightHip = { 58, 0, 0 }, RightKnee = { -62, 0, 0 }, LeftHip = { -32, 0, 0 }, LeftKnee = { -46, 0, 0 } },
	kneel = { Waist = { -12, 0, 0 }, Neck = { 28, 0, 0 }, RightShoulder = { 74, 0, -14 }, RightElbow = { 96, 0, 0 }, LeftShoulder = { 74, 0, 14 }, LeftElbow = { 96, 0, 0 }, RightHip = { 92, 0, 0 }, RightKnee = { -92, 0, 0 }, LeftHip = { -4, 0, 0 }, LeftKnee = { -88, 0, 0 } },
	crouch = { Waist = { -34, 0, 0 }, Neck = { -24, 0, 0 }, RightShoulder = { 152, 0, -24 }, RightElbow = { 112, 0, 0 }, LeftShoulder = { 152, 0, 24 }, LeftElbow = { 112, 0, 0 }, RightHip = { 112, 0, 6 }, RightKnee = { -132, 0, 0 }, LeftHip = { 104, 0, -6 }, LeftKnee = { -128, 0, 0 }, RightAnkle = { 24, 0, 0 }, LeftAnkle = { 24, 0, 0 } },
	reach = { Waist = { -8, 22, 0 }, Neck = { 14, 18, 0 }, RightShoulder = { 96, 0, 12 }, RightElbow = { 12, 0, 0 }, LeftShoulder = { 12, 0, -22 }, LeftElbow = { 28, 0, 0 }, RightHip = { 22, 0, 0 }, RightKnee = { -18, 0, 0 }, LeftHip = { -16, 0, 0 }, LeftKnee = { -14, 0, 0 } },
	look = { Waist = { 12, 0, 0 }, Neck = { 34, 0, 0 }, RightShoulder = { 10, 0, 16 }, RightElbow = { 18, 0, 0 }, LeftShoulder = { 8, 0, -14 }, LeftElbow = { 22, 0, 0 }, RightHip = { 6, 0, 4 }, LeftHip = { -6, 0, -4 } },
}
local Pose: any = nil
local function stoneMan(parent: Instance, still: string, foot: CFrame, who: string?)
	local store = assets:FindFirstChild("Undead")
	local source = store and store:FindFirstChild(who or "living_man")
	if not (source and source:IsA("Model")) then
		return
	end
	local m = source:Clone()
	m.Name = "StoneMan"
	for _, d in m:GetDescendants() do
		if d:IsA("SurfaceAppearance") or d:IsA("Humanoid") or d:IsA("Script") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	local tone = rand(0.86, 1.06)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.5 then
			if p:IsA("MeshPart") then
				p.TextureID = ""
			end
			p.Material = Enum.Material.Slate
			p.Color = Color3.new(0.49 * tone, 0.48 * tone, 0.455 * tone)
			p.Reflectance = 0
		end
	end
	m.Parent = parent
	Pose(m, foot, STILLS[still])
	-- (nothing of it needs to hold together any more)
	for _, d in m:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	return m
end

-- a cluster of pale crystal in the rock: what he found down here, and what his lamp is made of
local function crystals(parent: Instance, where: Vector3, out: Vector3, scale: number)
	local m = model(parent, "Crystals")
	local base = CFrame.lookAt(where, where + out)
	for _ = 1, 4 do
		local long = rand(1.2, 3) * scale
		local thick = rand(0.3, 0.6) * scale
		for _, p in shard(m, base * CFrame.Angles(rad(rand(-46, 46)), rad(rand(-46, 46)), rand(0, 3)) * CFrame.new(0, 0, long * 0.18), long, thick) do
			light(p)
		end
	end
end

local function toyKnight(parent: Instance, foot: CFrame)
	local m = model(parent, "ToyKnight")
	local WOODY, PAINT = Color3.fromRGB(150, 112, 78), Color3.fromRGB(74, 104, 70)
	local function p(size: Vector3, cf: CFrame, tint: Color3?)
		return light(part(m, "Wood", size, foot * cf, "oak", tint or WOODY))
	end
	p(V(0.8, 0.12, 0.6), CFrame.new(0, 0.06, 0), Color3.fromRGB(96, 70, 48))
	p(V(0.18, 0.44, 0.2), CFrame.new(-0.13, 0.34, 0))
	p(V(0.18, 0.44, 0.2), CFrame.new(0.13, 0.34, 0))
	p(V(0.5, 0.52, 0.3), CFrame.new(0, 0.8, 0), PAINT)
	p(V(0.14, 0.5, 0.16), CFrame.new(0.32, 0.82, 0) * CFrame.Angles(rad(-18), 0, 0))
	p(V(0.14, 0.5, 0.16), CFrame.new(-0.32, 0.82, -0.02) * CFrame.Angles(rad(24), 0, 0))
	p(V(0.3, 0.3, 0.3), CFrame.new(0, 1.22, 0))
	p(V(0.34, 0.16, 0.34), CFrame.new(0, 1.38, 0), Color3.fromRGB(96, 96, 98))
	p(V(0.06, 0.44, 0.36), CFrame.new(-0.42, 0.72, -0.14) * CFrame.Angles(0, rad(90), 0), Color3.fromRGB(124, 116, 92))
	p(V(0.06, 0.9, 0.06), CFrame.new(0.36, 0.78, -0.3) * CFrame.Angles(rad(66), 0, 0), Color3.fromRGB(112, 108, 100))
	return m
end

local function pick(parent: Instance, where: CFrame)
	local m = model(parent, "Pick")
	light(pole(m, "Haft", where.Position, (where * CFrame.new(0, 3.1, 0)).Position, 0.11, "oak"))
	light(beam(m, "Head", (where * CFrame.new(-1.05, 2.72, 0)).Position, (where * CFrame.new(0, 3, 0)).Position, 0.16, 0.22, "iron"))
	light(beam(m, "Head", (where * CFrame.new(0, 3, 0)).Position, (where * CFrame.new(1.05, 2.72, 0)).Position, 0.16, 0.22, "iron"))
end

local function stoneHeap(parent: Instance, where: Vector3, n: number, spread: number, big: number)
	for _ = 1, n do
		local a, r = rand(0, 6.28), spread * math.sqrt(rand(0, 1))
		local p = V(where.X + math.cos(a) * r, where.Y, where.Z + math.sin(a) * r)
		local y = groundUnder(p, 6, 30)
		if y then
			local s = piece("WorksKit", "Boulder_" .. math.floor(rand(1, 4.99)), CFrame.new(p.X, y - 0.3, p.Z) * CFrame.Angles(0, rand(0, 6), 0), parent, big * rand(0.5, 1), true)
			if s then
				local t = rand(0.84, 1.08)
				s.Color = Color3.new(STONE.R * t, STONE.G * t, STONE.B * t)
			end
		end
	end
end

local function things()
	marks = folder(root, "Marks")
	local f = section("Things")
	K.seed(5104)
	if not Pose then
		Pose = PoseBody or (loadstring((ServerStorage :: any).TLK_Tools.PoseBody.Source) :: any)()
	end
	--------------------------------------------------------------------------
	-- the yard at the top
	--------------------------------------------------------------------------
	firePost(f, V(-132, GROUND, -1022), 300)
	firePost(f, V(-62, GROUND, -1012), 300)
	firePost(f, V(128, GROUND, -1206), 420) -- (by the gate out: one sees it from below)
	-- the page, on a crate by the cart
	local crate = by(146, -7.6)
	K.prop(f, "Crate", CFrame.new(crate.X, GROUND, crate.Z) * CFrame.Angles(0, rad(20), 0), 0.86)
	mark("Page", CFrame.lookAt(V(crate.X, GROUND + 2.35, crate.Z), at(147, 0) * V(1, 0, 1) + V(0, GROUND + 2.35, 0)))
	K.prop(f, "Barrel", CFrame.new(at(141.5, -6.5)) * CFrame.Angles(0, 1, 0), 0.8)
	K.prop(f, "Barrel", CFrame.new(at(140.6, -9)) * CFrame.Angles(0, 2, 0), 0.8)
	K.prop(f, "Sacks", CFrame.new(V(-122, GROUND, -1038)) * CFrame.Angles(0, 2.2, 0), 0.9)
	K.prop(f, "Wheelbarrow", CFrame.new(V(-112, GROUND, -1024)) * CFrame.Angles(0, 0.7, 0), 1)
	K.prop(f, "Cart", CFrame.new(V(-52, GROUND, -1004)) * CFrame.Angles(0, 2.6, 0), 1.2)
	-- the board: burnt into old planks, where the road begins to go down
	do
		local m = model(f, "Board")
		local c = by(163, INNER + 2.6)
		local y = groundUnder(c.Position, 6, 12) or c.Y
		local foot = CFrame.lookAt(V(c.X, y, c.Z), at(150, -2) * V(1, 0, 1) + V(0, y, 0))
		for _, x in { -3.3, 3.3 } do
			beam(m, "Post", (foot * CFrame.new(x, -1.4, 0.3)).Position, (foot * CFrame.new(x + jit(0.1), 6.6, 0.3)).Position, 0.5, 0.5, "oakDark")
		end
		for k = 0, 2 do
			part(m, "Plank", V(8.4 + jit(0.5), 1.42, 0.3), foot * CFrame.new(jit(0.15), 2.6 + k * 1.5, 0) * CFrame.Angles(0, 0, rad(jit(1.6))), "planks")
		end
		local face = light(unseen(m, "Words", V(8, 4.4, 0.05), foot * CFrame.new(0, 4.1, -0.2)))
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 1
		gui.MaxDistance = 90
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.Merriweather
		text.TextScaled = true
		text.TextWrapped = true
		text.TextColor3 = Color3.fromRGB(24, 17, 12)
		text.TextTransparency = 0.08
		text.Text = P.Board
		text.Parent = gui
		gui.Parent = face
		mark("Board", foot * CFrame.new(0, 4, 0))
	end
	-- stones, picks, ore, where they were let fall
	stoneHeap(f, V(-70, 2, -1024), 9, 9, 3)
	stoneHeap(f, V(36, 2, -1006), 8, 12, 3.4)
	stoneHeap(f, V(126, 2, -1060), 8, 10, 3.2)
	stoneHeap(f, V(-118, 2, -1150), 8, 11, 3.4)
	stoneHeap(f, V(62, 2, -1206), 7, 12, 3)
	for _, d in { 262, 300, 355, 431, 485, 552, 640, 676 } do
		stoneHeap(f, at(d, -OUTER + 1.6), 3, 1.4, 1.7)
	end
	for _, q in { { 172, -6.6, 0.3 }, { 293, -7.4, -0.25 }, { 429, -7.2, 0.2 }, { 512, -7.3, -0.3 }, { 600, -7.4, 0.25 } } do
		pick(f, by(q[1], q[2]) * CFrame.Angles(0, rand(0, 3), q[3]))
	end
	K.prop(f, "Wheelbarrow", by(301, -6.4) * CFrame.Angles(0, 1.1, 0), 0.95)
	K.prop(f, "Wheelbarrow", by(566, -6.3) * CFrame.Angles(0, 2.4, 0), 0.95)
	--------------------------------------------------------------------------
	-- small lights: where it is good to be
	--------------------------------------------------------------------------
	local a, b, c = ADIT.A, ADIT.B, ADIT.C
	lamp(f, by(P.Bridge.Adit, -OUTER - 0.9, 7).Position, 0.8, 18, 200)
	lamp(f, a.bend + V(0.6, 6.4, 0), 0.8, 18)
	lamp(f, a.winch + V(-2.5, 7.4, 1), 0.7, 17)
	lamp(f, (road:at(G0 + 5) * CFrame.new(GALLERY.wall + 1, GALLERY.high - 0.1, 0)).Position, 0.6, 15)
	lamp(f, (road:at(G1 - 5) * CFrame.new(GALLERY.wall + 1, GALLERY.high - 0.1, 0)).Position, 0.6, 15)
	lamp(f, by(P.Crane.Adit, -OUTER - 0.9, 7).Position, 0.8, 18, 200)
	lamp(f, b.back + V(0, 6.6, 0), 0.7, 16)
	lamp(f, at(P.Crane.At, INNER + P.Crane.Out + 0.4, 6.4, -1.2), 0.7, 15, 260)
	lamp(f, by(P.Rock.Adit, -OUTER - 0.9, 7).Position, 0.8, 18, 200)
	lamp(f, c.bend + V(0.4, 7, 0.3), 0.7, 17)
	lamp(f, MOUTH + V(3.2, 7.6, 9.4), 0.8, 18)
	lamp(f, MOUTH + V(-5.4, 9.2, 22), 0.9, 22)
	lamp(f, MOUTH + V(5.6, 9.2, 32), 0.9, 22)
	--------------------------------------------------------------------------
	-- crystal in the rock
	--------------------------------------------------------------------------
	for i, q in { { 207, 4.5 }, { 268, 3 }, { 284, 5.5 }, { 318, 4 }, { 340, 6 }, { 383, 5 }, { 437, 6.4 }, { 458, 4 }, { 476, 7 }, { 503, 5 }, { 534, 7 }, { 561, 4 }, { 584, 6.6 }, { 628, 6 }, { 654, 8 }, { 686, 5 } } do
		local from = by(q[1], -3, q[2])
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Terrain }
		local hit = workspace:Raycast(from.Position, -from.RightVector * 14, params)
		if hit then
			crystals(f, hit.Position, (from.RightVector + V(0, 0.2, 0)).Unit, if i % 3 == 0 then 1.3 else 0.9)
		end
	end
	crystals(f, a.back + V(-6, 3.4, 5), V(1, 0.1, -0.4).Unit, 1.2)
	crystals(f, c.right + V(0, 4, 0) - by(P.Rock.Adit, 0).RightVector * 3.4, by(P.Rock.Adit, 0).RightVector, 1.1)
	--------------------------------------------------------------------------
	-- the men of stone
	--------------------------------------------------------------------------
	local still = { "shield", "run", "reach", "kneel", "shield", "run", "crouch", "look" }
	for i, d in P.Miners do
		-- on the road, by turns at the wall and at the edge; their faces to the pit, or away from it
		local side = if i % 2 == 0 then -5.9 else -5.2
		local where = by(d, side)
		local y = groundUnder(where.Position, 3, 5) or where.Y
		local turn = if still[i] == "run" then where * CFrame.Angles(0, rad(180), 0) else CFrame.lookAt(where.Position, V(CX, where.Y, CZ))
		stoneMan(f, still[i], CFrame.new(where.X, y - 0.05, where.Z) * turn.Rotation, if i % 4 == 3 then "living_archer" else nil)
	end
	-- and those at the bottom, round the heap he stands on
	for _, q in { { 24, 31, "run" }, { 128, 35, "shield" }, { 171, 40, "look" }, { 214, 33, "kneel" }, { 262, 25, "crouch" }, { 336, 34, "reach" } } do
		local an = rad(q[1])
		local p = V(CX + math.cos(an) * q[2] * 1.15, FLOOR, CZ + math.sin(an) * q[2] * 0.85)
		local y = groundUnder(p, 6, 8) or FLOOR
		local toward = if q[3] == "run" then p + (p - P.Centre) else P.Centre
		stoneMan(f, q[3], CFrame.lookAt(V(p.X, y - 0.05, p.Z), V(toward.X, y - 0.05, toward.Z)))
	end
	--------------------------------------------------------------------------
	-- up at the gate out: a wooden knight on a stone, and a picture
	--------------------------------------------------------------------------
	local rest = piece("WorksKit", "Boulder_2", CFrame.new(141.5, GROUND - 0.5, -1201) * CFrame.Angles(0, 0.6, 0), f, 2.6, true)
	if rest then
		rest.Color = STONE
	end
	toyKnight(f, CFrame.new(141.2, GROUND + 1.72, -1201) * CFrame.Angles(0, rad(140), 0))
	mark("Toy", V(141.2, GROUND + 2.4, -1201))
	--------------------------------------------------------------------------
	-- where everything is
	--------------------------------------------------------------------------
	mark("DeadA1", a.bend:Lerp(a.winch, 0.5) + V(0, 0.2, 0))
	mark("DeadA2", a.winch + V(5.5, 0.2, -2.4))
	mark("DeadA3", a.back + V(3, 0.2, 0))
	mark("DeadG1", road:at(G0 + 11) * CFrame.new(-4.8, 0, 0))
	mark("DeadG2", road:at(G0 + 17) * CFrame.new(3.4, 0, 0))
	mark("DeadG3", road:at(G1 - 5) * CFrame.new(-5, 0, 0))
	mark("DeadC1", c.left + V(0, 0.2, 0))
	mark("DeadC2", c.right + V(0, 0.2, 0))
	mark("DeadC3", c.bend + V(0, 0.2, 0))
	-- (whoever has been taken wakes in the dark, round the corner, with the way out before them)
	mark("RespawnA", CFrame.lookAt(a.bend:Lerp(a.back, 0.34) + V(0, 3, 0), a.bend + V(0, 3, 0)))
	mark("RespawnB", CFrame.lookAt(b.bend:Lerp(b.back, 0.6) + V(0, 3, 0), b.bend + V(0, 3, 0)))
	mark("RespawnC", CFrame.lookAt(c.bend:Lerp(c.right, 0.6) + V(0, 3, 0), c.bend + V(0, 3, 0)))
	mark("Chest1", CFrame.lookAt(a.back + V(-3.4, 0, 4.6), a.back + V(4, 0, 0)))
	mark("Chest2", CFrame.lookAt(b.back, b.bend))
	mark("GateLine", V(153, GROUND, -1222))
	-- four pictures of the child's album: a picture looks the way its mark does
	mark("picture_a", CFrame.lookAt(a.back + V(-5.4, 1.1, 1.6), a.back + V(4, 1.6, 0)))
	mark("picture_b", CFrame.lookAt(b.back + V(0, 0.8, 0) + (b.back - b.bend).Unit * 2.2, b.bend + V(0, 1.2, 0)))
	mark("picture_c", CFrame.lookAt(c.right + V(0, 0.9, 0) + (c.right - c.bend).Unit * 2.4, c.bend + V(0, 1.2, 0)))
	mark("picture_d", CFrame.lookAt(V(144.6, GROUND + 0.9, -1199.6), V(136, GROUND + 1.4, -1204)))
	-- the light of the place
	local zone = light(unseen(f, "Zone", V(X1 - X0, 100, Z1 - Z0 + 8), CFrame.new((X0 + X1) / 2, 2, (Z0 + Z1) / 2)))
	zone:SetAttribute("Profile", P.LightProfile)
	zone:SetAttribute("Priority", 2)
	CollectionService:AddTag(zone, "TLK_LightZone")
	say(("things: %d parts and marks"):format(#f:GetDescendants() + #marks:GetChildren()))
end

--==========================================================================
-- THE WAY OUT: the miners' cart, the trestle over the drop, the straw at its end
--==========================================================================
local function wagon(f: Instance)
	local size = P.Ride.Size
	local C = ride:at(P.Ride.Start)
	local m = model(f, "Wagon")
	local body = unseen(m, "Body", size, C * CFrame.new(0, RAIL - 0.2 + size.Y / 2, 0))
	local floorAt = 2.2
	chassis(m, C, size.Z, size.X - 0.4, floorAt)
	for _, x in { -2.3, 2.3 } do
		for _, z in { -4.7, -1.6, 1.6, 4.7 } do
			beam(m, "StakePost", (C * CFrame.new(x, floorAt - 0.5, z)).Position, (C * CFrame.new(x * 1.03, floorAt + 1.75, z)).Position, 0.36, 0.36, "oakDark")
		end
		for k = 0, 1 do
			beam(m, "SideBoard", (C * CFrame.new(x * 0.96, floorAt + 0.5 + k * 0.84, -4.9)).Position, (C * CFrame.new(x * 0.96, floorAt + 0.5 + k * 0.84 + jit(0.05), 4.9)).Position, 0.18, 0.76, "planks")
		end
	end
	for _, z in { -4.9, 4.9 } do
		part(m, "EndBoard", V(4.4, 1.5, 0.18), C * CFrame.new(0, floorAt + 0.8, z), "planks")
	end
	-- four planks to sit on
	for _, z in P.Ride.Rows do
		part(m, "Seat", V(4.2, 0.2, 1), C * CFrame.new(0, P.Ride.SeatAt - 0.1, z), "planks")
	end
	-- iron at its corners, a ring for the rope, a lantern on a crook at the front
	for _, x in { -2.42, 2.42 } do
		for _, z in { -4.7, 4.7 } do
			part(m, "Corner", V(0.12, 1.7, 0.5), C * CFrame.new(x, floorAt + 0.75, z), "ironDark")
		end
	end
	part(m, "Ring", V(0.7, 0.7, 0.2), C * CFrame.new(0, floorAt - 0.4, -5.1), "ironDark")
	beam(m, "Crook", (C * CFrame.new(2.1, floorAt + 1.2, -4.9)).Position, (C * CFrame.new(2.1, floorAt + 4.2, -5.1)).Position, 0.2, 0.2, "ironDark")
	beam(m, "Crook", (C * CFrame.new(2.1, floorAt + 4.1, -5.1)).Position, (C * CFrame.new(1.3, floorAt + 4.2, -5.4)).Position, 0.16, 0.16, "ironDark")
	local l = lamp(m, (C * CFrame.new(1.3, floorAt + 4.1, -5.4)).Position, 1.3, 30)
	mover(m, body)
	m:SetAttribute("Lift", RAIL - 0.2 + size.Y / 2)
	mark("Wagon", C * CFrame.new(0, 3.4, 0))
	-- the balance: a great stone in ropes under the roof; the rope that holds it is tied to a post by the cart
	local up = ROOM.High - 1.5
	local hang = MOUTH + V(5.4, up, ROOM.To - 5)
	beam(f, "BalanceBeam", hang + V(-9, 0.2, 0), hang + V(1.6, 0.2, 0), 0.9, 0.9, "oakDark")
	local w = model(f, "Weight")
	local own = unseen(w, "Body", V(3, 3.4, 3), CFrame.new(hang - V(0, 3.6, 0)))
	local block = part(w, "Block", V(2.9, 3.2, 2.9), own.CFrame * CFrame.Angles(0, 0.2, 0.02), "stone", STONE)
	block.CastShadow = true
	for _, x in { -1.5, 1.5 } do
		pole(w, "Rope", (own.CFrame * CFrame.new(x, -1.6, 0)).Position, (own.CFrame * CFrame.new(x, 1.7, 0)).Position, 0.12, "burlap")
		pole(w, "Rope", (own.CFrame * CFrame.new(x, 1.7, 0)).Position, (own.CFrame * CFrame.new(0, 3.2, 0)).Position, 0.12, "burlap")
	end
	pole(w, "Rope", (own.CFrame * CFrame.new(-1.6, 1.7, 0)).Position, (own.CFrame * CFrame.new(1.6, 1.7, 0)).Position, 0.12, "burlap")
	mover(w, own)
	w:SetAttribute("Up", own.CFrame)
	w:SetAttribute("Falls", 3.6)
	local post = C * CFrame.new(P.Ride.PostSide, 0, -3.4)
	local y = groundUnder(post.Position, 3, 6) or post.Y
	beam(f, "GoPost", V(post.X, y - 1, post.Z), V(post.X, y + 3.8, post.Z), 0.75, 0.75, "oakDark")
	local rope = model(f, "GoRope")
	light(pole(rope, "Rope", V(post.X, y + 3, post.Z), hang + V(-7.6, -0.2, 0), 0.13, "burlap"))
	light(ball(rope, "Knot", V(0.7, 0.8, 0.7), CFrame.new(post.X, y + 3, post.Z), "burlap"))
	light(pole(f, "Rope", hang + V(-7.6, -0.2, 0), hang + V(0, -0.1, 0), 0.13, "burlap"))
	-- and the long rope that pulls: from the balance to the cart's nose, and out by the mouth
	light(pole(f, "PullRope", (C * CFrame.new(0, 1.5, -5.4)).Position, (ride:at(P.Ride.From + 3) * CFrame.new(0, 0.9, 0)).Position, 0.12, "burlap"))
	mark("Go", CFrame.new(post.X, y + 3, post.Z))
	return l
end

--[[
	The trestle: two posts and a cap every seven studs, under a floor of long beams, sleepers and rails. Its posts go down to the earth
	wherever that is; where the road runs under it they stand at the road's two sides.
]]
local function trestle(f: Instance, s0: number, s1: number)
	rails(f, ride, s0, s1, false)
	local s = s0 + 0.6
	while s < s1 - 0.2 do
		light(part(f, "Sleeper", V(5 + jit(0.3), 0.36, 0.8), ride:at(s) * CFrame.new(jit(0.1), 0.14, 0) * CFrame.Angles(0, jit(0.03), 0), "oakDark"))
		s += 2.6
	end
	s = s0
	while s < s1 - 0.2 do
		local e = math.min(s + 6.5, s1)
		for _, x in { -GAUGE, GAUGE } do
			light(beam(f, "Stringer", (ride:at(s) * CFrame.new(x, -0.5, 0)).Position, (ride:at(e) * CFrame.new(x, -0.5, 0)).Position, 0.7, 0.9, "oakDark"))
		end
		s = e
	end
end
local function bents(f: Instance, s0: number, s1: number)
	local n = math.max(1, math.round((s1 - s0) / 6.8))
	for i = 0, n do
		local c = ride:at(s0 + (s1 - s0) * i / n)
		local heads, feet = {}, {}
		local sr, side, up = road:near(c.Position - V(0, 6, 0))
		if up > -7 and math.abs(side) < 9 then
			-- the road runs under it: a gate over the road, wide enough for the cart
			local over = road:at(sr)
			for k, x in { math.min(-7.4, side - 3.6), math.max(5.6, side + 3.6) } do
				local foot = (over * CFrame.new(x, 0, 0)).Position
				feet[k], heads[k] = foot, V(foot.X, c.Y - 1.6, foot.Z)
			end
		else
			for k, x in { -1, 1 } do
				heads[k] = (c * CFrame.new(x * 2.6, -1.6, 0)).Position
				feet[k] = (c * CFrame.new(x * 3.8, 0, 0)).Position
			end
		end
		local across = (heads[2] - heads[1]).Unit
		light(beam(f, "Cap", heads[1] - across * 0.8 + V(0, 0.3, 0), heads[2] + across * 0.8 + V(0, 0.3, 0), 0.9, 0.95, "oakDark"))
		local legs = {}
		for k = 1, 2 do
			local head, foot = heads[k], feet[k]
			local y = groundUnder(V(foot.X, head.Y - 1, foot.Z), 0, 60)
			if y then
				local low = V(foot.X, y - 1.2, foot.Z)
				beam(f, "Leg", low, head, 0.85, 0.85, "oakDark", c.LookVector)
				table.insert(legs, { low, head })
			end
		end
		if #legs == 2 and (heads[2] - heads[1]).Magnitude < 7 then
			local tall = math.min(legs[1][2].Y - legs[1][1].Y, legs[2][2].Y - legs[2][1].Y)
			local levels = math.floor(tall / 9)
			for k = 1, levels do
				local t0, t1 = (k - 1) / math.max(1, levels) * 0.92 + 0.05, k / math.max(1, levels) * 0.92 + 0.03
				light(beam(f, "Brace", legs[1][1]:Lerp(legs[1][2], t0), legs[2][1]:Lerp(legs[2][2], t1), 0.45, 0.5, "oakDark"))
				light(beam(f, "Brace", legs[2][1]:Lerp(legs[2][2], t0), legs[1][1]:Lerp(legs[1][2], t1), 0.45, 0.5, "oakDark"))
			end
		end
	end
end

-- how far along the ride it passes those degrees (on the ramp too)
local function rideAtDegrees(degrees: number): number
	local s = Track.rideAt(P, road, P.Ride.Leaves)
	while s < ride.length do
		local p = ride:at(s).Position
		local _, d = shape.polar(p.X, p.Z)
		if d < 180 then
			d += 360
		end
		if d <= degrees then
			return s
		end
		s += 0.25
	end
	return ride.length
end

local function rideOut()
	marks = folder(root, "Marks")
	local f = section("Ride")
	K.seed(5105)
	wagon(f)
	local leaves, switch = Track.rideAt(P, road, P.Ride.Leaves), rideAtDegrees(P.Ride.Switch)
	local ends, begins = rideAtDegrees(P.Ride.Leap[1]), rideAtDegrees(P.Ride.Leap[2])
	-- the first bay lies across the rails of the road: it is laid only when the ride begins (Trial/Pit)
	local bay = model(f, "Bay")
	trestle(bay, leaves, switch)
	bents(bay, leaves + 9, switch - 5)
	bay:SetAttribute("Laid", false)
	local t = model(f, "Trestle")
	trestle(t, switch, ends)
	bents(t, switch + 0.5, ends - 1)
	-- its last sleepers hang loose over the gap
	for k = 1, 2 do
		local c = ride:at(ends) * CFrame.new(jit(0.6), -0.4 * k, -1.1 * k) * CFrame.Angles(rad(-14 * k), rad(jit(10)), rad(jit(8)))
		light(part(t, "Sleeper", V(5, 0.36, 0.8), c, "oakDark"))
	end
	-- the beam in the gallery, that comes down over the rails when the cart comes through: it lies on the roof until then
	local b = model(f, "FallenBeam")
	local c = road:at(road:sAt(P.Ride.Beats[4].deg))
	local down = CFrame.lookAt((c * CFrame.new(-1.2, P.Ride.Under + 0.9, 0)).Position, (c * CFrame.new(5, P.Ride.Under + 0.2, 0)).Position)
	local lies = CFrame.lookAt((c * CFrame.new(-1.4, GALLERY.high + 1.7, 0.4)).Position, (c * CFrame.new(5, GALLERY.high + 1.7, 0.2)).Position)
	local own = light(unseen(b, "Body", V(1, 1, 1), lies))
	part(b, "Beam", V(1.1, 1.15, 13.4), lies, "oakDark")
	part(b, "Splinter", V(0.4, 0.3, 1.8), lies * CFrame.new(0.2, 0.1, -7.2) * CFrame.Angles(0.1, 0.12, 0), "oak")
	b:SetAttribute("Lies", lies)
	b:SetAttribute("Down", down)
	mover(b, own)
	-- the straw it comes to rest in
	local last = P.Ride.Rim[#P.Ride.Rim]
	local dir = (last - P.Ride.Rim[#P.Ride.Rim - 1]).Unit
	local straw = model(f, "Straw")
	local stop = last + dir * (P.Ride.Size.Z / 2 + 2.6)
	for k, q in { { -3.4, 0, 0.4 }, { 0.4, 0.4, 0 }, { 4, 0.1, 0.3 }, { -1.7, 3, 1.1 }, { 2.3, 3.1, 1 }, { 0.2, 5.7, 1.6 }, { -4.2, 3.6, 0.6 }, { 4.6, 3.8, 0.7 } } do
		local p = stop + dir * q[2] + V(-dir.Z, 0, dir.X) * q[1]
		K.prop(straw, "HayBaleMesh", CFrame.lookAt(V(p.X, GROUND + (if k > 5 then 2 else 0), p.Z), V(p.X, GROUND + (if k > 5 then 2 else 0), p.Z) + dir) * CFrame.Angles(0, rad(jit(24)), 0), 1)
	end
	for _ = 1, 16 do
		local p = stop + dir * rand(-7, 7) + V(-dir.Z, 0, dir.X) * rand(-6, 6)
		light(part(straw, "Hay", V(rand(1.8, 3.6), 0.16, rand(1.4, 3)), CFrame.new(p.X, GROUND + rand(0.04, 0.16), p.Z) * CFrame.Angles(0, rand(0, 6), 0), "hay"))
	end
	mark("Straw", CFrame.lookAt(last + V(0, 3, 0), last + V(0, 3, 0) + dir))
	mark("Rest", CFrame.lookAt(V(136, GROUND + 3, -1208), V(153, GROUND + 3, -1226)))
	say(("ride: %.0f studs, leaves the road at %.0f, in the air from %.0f to %.0f; %d parts"):format(ride.length, leaves, ends, begins, #f:GetDescendants()))
end

--==========================================================================
-- HE
--==========================================================================
--[[
	The Overseer: the gravedigger's great body, four times as large, with crystal grown out of his back, his shoulder and his skull; his
	mast, and the lamp at the end of it. All three stand in `Assets.Undead.the_overseer`; every screen moves them
	(Client/Controllers/OverseerController). The mast's zero is its TIP, and it lies back from it (+Z); the lamp's zero is the
	middle of the crystal, its chain goes up to the tip, its hook hangs under it.
]]
-- where the crystal has come through: { part, place, way out, how long, how thick } (the body's own space, a man's size)
local GROWN = {
	{ "UpperTorso", V(0.12, 3.42, 0.2), V(0.05, 0.62, 0.8), 1.5, 0.34 },
	{ "UpperTorso", V(0.5, 3.36, 0.24), V(0.34, 0.5, 0.8), 1.2, 0.3 },
	{ "UpperTorso", V(0.8, 3.38, 0.04), V(0.62, 0.72, 0.32), 0.95, 0.26 },
	{ "UpperTorso", V(-0.32, 3.24, 0.24), V(-0.3, 0.44, 0.85), 0.8, 0.24 },
	{ "UpperTorso", V(0.3, 2.94, 0.3), V(0.24, 0.12, 0.96), 0.78, 0.24 },
	{ "UpperTorso", V(-0.05, 2.62, 0.34), V(-0.1, -0.05, 1), 0.5, 0.2 },
	{ "UpperTorso", V(0.66, 2.66, 0.26), V(0.5, 0, 0.86), 0.46, 0.18 },
	{ "RightUpperArm", V(1.24, 3.08, 0.04), V(0.86, 0.42, 0.3), 0.62, 0.2 },
	{ "RightUpperArm", V(1.32, 2.66, 0.02), V(0.96, -0.05, 0.26), 0.4, 0.15 },
	{ "RightLowerArm", V(1.16, 2.02, 0.04), V(0.95, 0.1, 0.3), 0.3, 0.12 },
	{ "Head", V(0.08, 4.4, -0.74), V(0.72, 0.68, 0.02), 0.56, 0.17 },
	{ "Head", V(-0.02, 4.52, -0.6), V(0.24, 0.95, 0.2), 0.5, 0.15 },
	{ "Head", V(0.14, 4.18, -0.72), V(0.96, 0.2, 0.1), 0.36, 0.13 },
}

local function body()
	local store = assets:FindFirstChild("Undead")
	local source = store and store:FindFirstChild("dead_gravedigger")
	if not (store and source and source:IsA("Model") and source.PrimaryPart) then
		warn("[Pit] no Undead.dead_gravedigger: he has no body")
		return
	end
	local old = store:FindFirstChild("the_overseer")
	if old then
		old:Destroy()
	end
	K.seed(5106)
	local m = source:Clone()
	m.Name = "the_overseer"
	m:SetAttribute("Type", "the_overseer")
	local at = (m.PrimaryPart :: BasePart).CFrame
	-- paler than the others, grey as the stone he makes of people
	for _, look in m:GetDescendants() do
		if look:IsA("SurfaceAppearance") then
			look.Color = Color3.fromRGB(214, 220, 216)
		end
	end
	local function hang(on: BasePart, p: BasePart)
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = on, p
		w.Parent = p
		p.Anchored = false
	end
	for _, g in GROWN do
		local on = m:FindFirstChild(g[1] :: string)
		if on and on:IsA("BasePart") then
			local place, out, long, thick = g[2] :: Vector3, (g[3] :: Vector3).Unit, g[4] :: number, g[5] :: number
			for k = 1, 4 do
				local s = if k == 1 then 1 else rand(0.4, 0.75)
				local lean = if k == 1 then CFrame.identity else CFrame.Angles(rad(rand(-46, 46)), rad(rand(-46, 46)), 0)
				local base = at * CFrame.lookAt(place - out * 0.12, place + out) * lean * CFrame.Angles(0, 0, rand(0, 3))
				for _, p in shard(m, base, long * s, thick * (if k == 1 then 0.86 else rand(0.5, 0.74))) do
					p.CastShadow = false
					hang(on, p)
				end
			end
		end
	end
	-- two small pale eyes, far back
	local head = m:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		for _, x in { 0, -0.25 } do
			local e = ball(m, "EyeGlow", V(0.05, 0.05, 0.05), at * CFrame.new(x, 4.05, -1.19), "dark")
			e.Material = Enum.Material.Neon
			e.Color = Color3.fromRGB(196, 214, 206)
			e.CastShadow = false
			hang(head, e)
		end
	end
	m:ScaleTo(P.Overseer.Scale)
	-- he is moved by nobody but the screens
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		end
	end
	(m.PrimaryPart :: BasePart).Anchored = true
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	--------------------------------------------------------------------------
	-- the mast: three trunks bound one to the other
	--------------------------------------------------------------------------
	local mast = model(m, "Mast")
	local far = CFrame.new(0, 400, 0)
	local own = unseen(mast, "Body", V(1, 1, 1), far)
	local long = P.Overseer.Mast
	local cuts = { { 0, 0.42 }, { long * 0.36, 0.56 }, { long * 0.7, 0.68 }, { long, 0.6 } }
	for i = 1, #cuts - 1 do
		local a, b = cuts[i], cuts[i + 1]
		local r = (a[2] + b[2]) / 2
		pole(mast, "Trunk", (far * CFrame.new(jit(0.05), jit(0.05), a[1] - (if i > 1 then 1.6 else 0))).Position, (far * CFrame.new(jit(0.05), jit(0.05), b[1])).Position, r, "oakDark")
		if i > 1 then
			for k = 0, 2 do
				local z = a[1] - 1.5 + k * 0.75
				pole(mast, "Lashing", (far * CFrame.new(0, 0, z - 0.16)).Position, (far * CFrame.new(0, 0, z + 0.16)).Position, r + 0.16, "burlap")
			end
		end
	end
	for _, z in { 0.5, long * 0.2, long - 0.7 } do
		pole(mast, "Band", (far * CFrame.new(0, 0, z - 0.3)).Position, (far * CFrame.new(0, 0, z + 0.3)).Position, 0.62, "ironDark")
	end
	part(mast, "Eye", V(0.24, 0.9, 0.7), far * CFrame.new(0, -0.35, 0.2), "ironDark")
	mover(mast, own, {})

	--------------------------------------------------------------------------
	-- the lamp: a crystal as large as a man in a cage of iron, on a chain; and the hook under it
	--------------------------------------------------------------------------
	local cage = model(m, "Lamp")
	local mid = CFrame.new(0, 430, 0)
	local hub = unseen(cage, "Body", V(1, 1, 1), mid)
	local function p3(x: number, y: number, z: number): Vector3
		return (mid * CFrame.new(x, y, z)).Position
	end
	-- the crystal: one great shard up, one down, and small ones round it
	local stone = model(cage, "Crystal")
	local function glow(list: { BasePart })
		for _, p in list do
			p.Material = Enum.Material.Neon
			p.Color = P.Lamp.Colour
			p.Transparency = 0
			p.CastShadow = false
		end
	end
	glow(shard(stone, mid * CFrame.new(0, -0.2, 0) * CFrame.Angles(rad(90), 0, 0), 2, 1.1))
	glow(shard(stone, mid * CFrame.new(0, 0.2, 0) * CFrame.Angles(rad(-90), 0, 0.7), 1.9, 1.05))
	for k = 0, 4 do
		glow(shard(stone, mid * CFrame.Angles(0, k * 1.2566 + 0.3, 0) * CFrame.Angles(rad(if k % 2 == 0 then 52 else -44), 0, 0), 1.35, 0.55))
	end
	local RINGS = { { 2.25, 0.75 }, { 1.2, 1.7 }, { -0.4, 1.95 }, { -1.7, 1.35 }, { -2.3, 0.5 } } -- { height, radius }
	for k = 0, 5 do
		local a = k / 6 * 2 * math.pi
		for i = 1, #RINGS - 1 do
			local u, v = RINGS[i], RINGS[i + 1]
			beam(cage, "Bar", p3(math.cos(a) * u[2], u[1], math.sin(a) * u[2]), p3(math.cos(a) * v[2], v[1], math.sin(a) * v[2]), 0.16, 0.2, "ironDark")
		end
	end
	for _, i in { 1, 3, 5 } do
		local y, r = RINGS[i][1], RINGS[i][2]
		for k = 0, 7 do
			local a, b = k / 8 * 2 * math.pi, (k + 1.08) / 8 * 2 * math.pi
			beam(cage, "Hoop", p3(math.cos(a) * r, y, math.sin(a) * r), p3(math.cos(b) * r, y, math.sin(b) * r), 0.15, 0.24, "ironDark")
		end
	end
	pole(cage, "Lid", p3(0, 2.2, 0), p3(0, 2.6, 0), 0.8, "ironDark")
	-- the chain to the tip
	local top, links = P.Overseer.Chain, 4
	for k = 0, links - 1 do
		local y = 2.7 + (top - 2.7) * (k + 0.5) / links
		part(cage, "Link", V(0.3, (top - 2.7) / links * 1.35, 0.1), mid * CFrame.new(0, y, 0) * CFrame.Angles(0, if k % 2 == 0 then 0 else rad(90), 0), "ironDark")
	end
	-- the hook
	local h = -P.Overseer.Hook
	pole(cage, "Rod", p3(0, -2.3, 0), p3(0, h + 0.5, 0), 0.13, "ironDark")
	local BENT = { V(0, h + 0.55, 0), V(0.42, h + 0.1, 0), V(0.42, h - 0.36, 0), V(0, h - 0.66, 0), V(-0.46, h - 0.4, 0), V(-0.52, h + 0.06, 0) }
	for i = 1, #BENT - 1 do
		beam(cage, "Hook", (mid * CFrame.new(BENT[i])).Position, (mid * CFrame.new(BENT[i + 1])).Position, 0.24, 0.24, "ironDark")
	end
	mover(cage, hub, {})
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and (p:IsDescendantOf(mast) or p:IsDescendantOf(cage)) then
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		end
	end
	-- (what throws the light must not throw shadows of its own cage over the whole pit)
	for _, p in cage:GetDescendants() do
		if p:IsA("BasePart") then
			p.CastShadow = false
		end
	end
	m.Parent = store
	say(("body: the_overseer, %g times a man, %d parts"):format(P.Overseer.Scale, #m:GetDescendants()))
end

--==========================================================================
local PARTS: { [string]: () -> () } = {
	shelf = shelf,
	earth = earth,
	road = rail,
	timber = timber,
	stations = stations,
	things = things,
	ride = rideOut,
	body = body,
}

return function(what: string?): string
	table.clear(said)
	local recording = ChangeHistoryService:TryBeginRecording("BuildPit")
	local before = K.count()
	for _, name in if what == nil or what == "all" then { "shelf", "earth", "road", "timber", "stations", "things", "ride", "body" } else what:split(" ") do
		assert(PARTS[name], "no such part: " .. name)()
		task.wait()
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	table.insert(said, ("%d parts made"):format(K.count() - before))
	return table.concat(said, "\n")
end
