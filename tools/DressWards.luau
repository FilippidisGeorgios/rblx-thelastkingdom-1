--!strict
--[[
	DressWards.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressWards.Source)()      (safe to run again)
	       after BuildWards / BuildChambers and OptimiseCastle.

	THE GRAVES, THE SIEGE ENGINE AND THE YARD'S PLAIN THINGS, changed for modelled ones (tools/blender/make_wards.py, asset
	wards_v2):

	  Grave         232 of them: balls of earth, black boxes for holes, crosses of two boards, plain slabs. Now heaps of broken
	                clods, a bank of thrown earth round a dark hole, tied crosses, six carved stones, kerbs, split boards, a spade.
	  Mangonel      the engine of area 8, whole: frame, windlass, beam in two pieces, box of stones, sling. Its parts are models
	                that Trial/Mangonel and Client/EngineController move by name (Shared/Anim/EngineMotion).
	  LanternPost   the wayside posts: a dressed post with a braced arm and a chain. The lamp, its light and its name are kept.
	  SpearRack, Shroud, Hurdles.

	What was there is read first (place, tilt, colour), then deleted, so a second run finds nothing to do. Whatever a player or
	one of the dead could bump into keeps its old simple body, unseen: nobody's way through the areas changes.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")

local WARDS = 87215916338969

local decorations = (workspace :: any).Gameplay.Battleground.Decorations :: Instance
local GROUND = 2

local M = Enum.Material
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local rad = math.rad
type Look = { m: Enum.Material, color: Color3, v: string? }
local EARTH: Look = { m = M.Ground, color = c(96, 74, 56) } -- (Ground is a pale grey picture: brown only shows from a dark colour)
local OAK: Look = { m = M.Wood, color = c(112, 92, 76), v = "TLK_OakBeam1" }
local GREYWOOD: Look = { m = M.Wood, color = c(124, 108, 94), v = "TLK_OakBeam" }
local IRON: Look = { m = M.Metal, color = c(112, 106, 100), v = "TLK_OldIron" }
local STONE: Look = { m = M.Slate, color = c(112, 108, 100) }
local ROPE: Look = { m = M.Fabric, color = c(118, 98, 72), v = "TLK_Burlap" }
local LOOK: { [string]: Look } = {
	Mound_1 = EARTH, Mound_2 = EARTH, Mound_3 = EARTH, Pit_1 = EARTH, Pit_2 = EARTH, Clod = EARTH,
	Pit_Dark = { m = M.Slate, color = c(9, 7, 6) },
	WCross_1_Wood = GREYWOOD, WCross_2_Wood = GREYWOOD, WCross_3_Wood = GREYWOOD,
	WCross_1_Rope = ROPE, WCross_2_Rope = ROPE, WCross_3_Rope = ROPE,
	Stone_1 = STONE, Stone_2 = STONE, Stone_3 = STONE, Stone_4 = STONE, Stone_5 = STONE, Stone_6 = STONE, Kerb = STONE,
	Board_1 = OAK, Board_2 = OAK, Spade_Wood = OAK, Spade_Iron = IRON,
	Shroud_Linen = { m = M.Fabric, color = c(150, 140, 122), v = "TLK_OldLinen" }, Shroud_Cord = ROPE,
	Posy = { m = M.Fabric, color = c(120, 100, 66) },
	Engine_Wood = OAK, Engine_Iron = IRON, Engine_Rope = ROPE, Axle = IRON,
	LongArm_Wood = { m = M.Wood, color = c(134, 112, 92), v = "TLK_OakBeam3" }, LongArm_Iron = IRON,
	ShortArm_Wood = { m = M.Wood, color = c(134, 112, 92), v = "TLK_OakBeam3" }, ShortArm_Iron = IRON,
	Counter_Wood = OAK, Counter_Iron = IRON, Counter_Stone = STONE,
	Drum_Wood = OAK, Drum_Iron = IRON, Drum_Rope = ROPE,
	Sling_Rope = ROPE, Sling_Leather = { m = M.Leather, color = c(84, 58, 42) },
	Shot = { m = M.Slate, color = c(108, 104, 98) },
	Rack_Wood = OAK, Spear_Wood = GREYWOOD, Spear_Iron = IRON,
	Post_Wood = OAK, Post_Iron = IRON, Post_Stone = STONE,
	Wattle = { m = M.Wood, color = c(128, 108, 84), v = "TLK_Bark" },
}

local kit: { [string]: { p: MeshPart, own: CFrame } } = {}
do
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(WARDS)
	end)
	local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(WARDS)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild("Wards" .. name, true) :: BasePart).Position
	end
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for name, l in LOOK do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		assert(d, "DressWards: the asset has no " .. name)
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color = l.m, l.v or "", l.color
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		kit[name] = { p = p, own = frame:ToObjectSpace(d.CFrame) }
	end
	raw:Destroy()
end

-- `at`: the piece's own origin and axes, as it was built; `size`: made this much larger along its own axes
local function put(name: string, at: CFrame, parent: Instance, shadow: boolean, color: Color3?, size: Vector3?): MeshPart
	local k = kit[name]
	local p = k.p:Clone()
	if size then
		-- the mesh's axes may lie across the build's: turn the scale into them (they are square to each other)
		local r = k.own.Rotation
		local s = r:VectorToObjectSpace(size)
		s = Vector3.new(math.abs(s.X), math.abs(s.Y), math.abs(s.Z))
		p.Size *= s
		p.CFrame = at * CFrame.new(k.own.Position * size) * r
	else
		p.CFrame = at * k.own
	end
	p.CastShadow = shadow
	if color then
		p.Color = color
	end
	p.Parent = parent
	return p
end

-- an old part that stays only as a body to walk against
local function unseen(p: BasePart)
	p.Name = "Body"
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
end

local function named(parent: Instance, name: string): { BasePart }
	local l = {}
	for _, p in parent:GetDescendants() do
		if p.Name == name and p:IsA("BasePart") then
			table.insert(l, p)
		end
	end
	return l
end

local rng = Random.new(1225)
local function shade(color: Color3, from: number, to: number): Color3
	local k = rng:NextNumber(from, to)
	return Color3.new(math.min(color.R * k, 1), math.min(color.G * k, 1), math.min(color.B * k, 1))
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z).Unit
end

local recording = ChangeHistoryService:TryBeginRecording("DressWards")
local n = { graves = 0, posts = 0, shrouds = 0, racks = 0, hurdles = 0, panels = 0, engine = 0 }

local found: { [string]: { Model } } = { Grave = {}, LanternPost = {}, Shroud = {}, SpearRack = {}, Hurdles = {}, Mangonel = {} }
for i, m in decorations:GetDescendants() do
	if i % 6000 == 0 then
		task.wait()
	end
	if m:IsA("Model") and found[m.Name] then
		table.insert(found[m.Name], m)
	end
end

--==========================================================================
-- graves
--==========================================================================
-- a wooden cross: `foot` where it goes into the ground, on the ground's level
local function cross(g: Instance, foot: CFrame)
	local k = rng:NextInteger(1, 3)
	put(("WCross_%d_Wood"):format(k), foot, g, true, shade(LOOK.WCross_1_Wood.color, 0.75, 1.05))
	put(("WCross_%d_Rope"):format(k), foot, g, false, shade(ROPE.color, 0.7, 1))
end

local function grave(g: Model)
	local earth, turf, pit = named(g, "Earth"), named(g, "Turf")[1], named(g, "Pit")[1]
	local shaft, fallen = named(g, "Cross")[1], g:FindFirstChild("Fallen")
	local soil = shade(EARTH.color, 0.86, 1.12)
	local middle = if pit then pit.Position elseif turf then turf.Position else earth[1].Position
	middle = Vector3.new(middle.X, GROUND, middle.Z)

	-- the crosses
	if shaft then
		local up, right = shaft.CFrame.UpVector, shaft.CFrame.RightVector
		if fallen then
			local foot = shaft.Position - up * (shaft.Size.Y / 2 - 0.55)
			cross(g, CFrame.fromMatrix(Vector3.new(foot.X, math.max(foot.Y - 0.22, GROUND + 0.22), foot.Z), right, up))
			fallen:Destroy()
		else
			cross(g, CFrame.fromMatrix(shaft.Position - up * ((shaft.Position.Y - GROUND) / up.Y), right, up))
		end
		for _, name in { "Cross", "CrossBar", "Lashing" } do
			for _, p in named(g, name) do
				p:Destroy()
			end
		end
	end

	-- the stones
	local heads = named(g, "Headstone")
	if #heads > 0 then
		local kind = "slab"
		local main = heads[1]
		for _, p in heads do
			if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
				kind = "round"
			elseif p.Size.X > p.Size.Y * 1.4 then
				kind = "cross"
			end
			if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Size.Y > main.Size.Y then
				main = p
			end
		end
		local up = main.CFrame.UpVector
		if up.Y < 0 then
			up = -up
		end
		local foot = main.Position - up * ((main.Position.Y - GROUND) / up.Y)
		-- the carved face looks at the one who stands at the grave's foot
		local look = middle - foot
		look = (look - up * look:Dot(up)).Unit
		local at = CFrame.lookAt(foot, foot + look, up)
		local colour = main.Color:Lerp(STONE.color, 0.35)
		for _, p in heads do
			p:Destroy()
		end
		local which = if kind == "cross" then 4 elseif kind == "round" then (if rng:NextNumber() < 0.5 then 1 else 3) elseif rng:NextNumber() < 0.55 then 2 else 5
		local s = put("Stone_" .. which, at, g, true, colour)
		s.CanCollide = true
		s.CollisionFidelity = Enum.CollisionFidelity.Box
		if which == 5 then
			-- its head broke off and lies on the grave
			put("Stone_6", CFrame.new(middle + (foot - middle) * rng:NextNumber(0.2, 0.5) + Vector3.new(0, 0.32, 0)) * CFrame.Angles(rad(rng:NextNumber(-9, 9)), rng:NextNumber(0, 6.28), rad(rng:NextNumber(-9, 9))), g, false, colour)
		end
	end
	for _, k in named(g, "Kerb") do
		local along = if k.Size.X > k.Size.Z then k.CFrame.RightVector else k.CFrame.LookVector
		local long = math.max(k.Size.X, k.Size.Z)
		local at = CFrame.lookAt(Vector3.new(k.Position.X, GROUND, k.Position.Z), Vector3.new(k.Position.X, GROUND, k.Position.Z) + flat(along))
		put("Kerb", at * CFrame.Angles(0, if rng:NextNumber() < 0.5 then math.pi else 0, 0), g, false, k.Color:Lerp(STONE.color, 0.35), Vector3.new(1, 1, long / 6.8))
		unseen(k)
	end

	-- the earth
	if turf then
		-- forty years: it has sunk almost flat
		put("Mound_" .. rng:NextInteger(1, 3), CFrame.new(middle) * turf.CFrame.Rotation, g, false, soil:Lerp(c(96, 86, 74), 0.5), Vector3.new(0.98, rng:NextNumber(0.34, 0.5), 0.92))
		unseen(turf)
	end
	for _, e in earth do
		local k = rng:NextInteger(1, 3)
		local tall = ({ 1.15, 0.95, 1.35 })[k]
		put("Mound_" .. k, CFrame.new(e.Position.X, GROUND, e.Position.Z) * e.CFrame.Rotation * CFrame.Angles(0, if rng:NextNumber() < 0.5 then math.pi else 0, 0), g, not pit, soil, Vector3.new(e.Size.X / 3.0, math.clamp(e.Size.Y / 2 / tall, 0.75, 1.25), e.Size.Z / 6.6))
		unseen(e)
	end
	if pit then
		local at = CFrame.new(middle) * pit.CFrame.Rotation
		put("Pit_" .. rng:NextInteger(1, 2), at, g, false, soil)
		put("Pit_Dark", at, g, false)
		pit:Destroy()
		for _, r in named(g, "Rim") do
			unseen(r)
		end
	end
	for _, k in named(g, "Clod") do
		put("Clod", CFrame.new(k.Position.X, GROUND - 0.06, k.Position.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), g, false, soil, Vector3.one * (k.Size.X + k.Size.Z) / 2 * rng:NextNumber(0.9, 1.4))
		k:Destroy()
	end
	for _, b in named(g, "Board") do
		local long, along = b.Size.Z, b.CFrame.LookVector
		if b.Size.X > long then
			long, along = b.Size.X, b.CFrame.RightVector
		end
		-- the splintered end is the one that stands up out of the hole
		if along.Y < 0 then
			along = -along
		end
		put(if long > 3 then "Board_1" else "Board_2", CFrame.lookAt(b.Position, b.Position + along * (if long > 3 then -1 else 1), b.CFrame.UpVector), g, false, shade(OAK.color, 0.8, 1.05))
		b:Destroy()
	end
	local sp = g:FindFirstChild("Spade")
	if sp then
		local blade = named(sp, "Blade")[1]
		if blade then
			local at = CFrame.fromMatrix(blade.Position - blade.CFrame.UpVector * 0.95, blade.CFrame.RightVector, blade.CFrame.UpVector)
			sp:ClearAllChildren()
			put("Spade_Wood", at, sp, true)
			put("Spade_Iron", at, sp, false)
		end
	end
	for _, f in named(g, "Flowers") do
		put("Posy", CFrame.new(f.Position - Vector3.new(0, 0.1, 0)) * f.CFrame.Rotation, g, false, f.Color)
		f:Destroy()
	end
end

for i, g in found.Grave do
	if i % 40 == 0 then
		task.wait()
	end
	if #named(g, "Earth") + #named(g, "Turf") > 0 and not g:FindFirstChild("Mound_1") and not g:FindFirstChild("Mound_2") and not g:FindFirstChild("Mound_3") then
		grave(g)
		n.graves += 1
	end
end
task.wait()

--==========================================================================
-- the wayside posts
--==========================================================================
for _, m in found.LanternPost do
	local post, foot, chain, glow = m:FindFirstChild("Post"), m:FindFirstChild("Foot"), m:FindFirstChild("Chain"), m:FindFirstChild("LampGlow")
	local lamp = m:FindFirstChild("Lantern")
	if not (post and foot and chain and glow and post:IsA("BasePart") and foot:IsA("BasePart") and chain:IsA("BasePart") and glow:IsA("BasePart")) then
		continue
	end
	local ground = foot.Position - Vector3.new(0, foot.Size.Y / 2, 0)
	local out = flat(glow.Position - post.Position)
	local at = CFrame.fromMatrix(ground, out, Vector3.yAxis, out:Cross(Vector3.yAxis))
	local wood = shade(OAK.color, 0.82, 1.04)
	put("Post_Wood", at, m, true, wood)
	put("Post_Iron", at, m, false)
	put("Post_Stone", at, m, false, foot.Color:Lerp(STONE.color, 0.4))
	-- the lamp hangs from the last link, lower than it did
	local link = at * Vector3.new(2.33, 7.6, 0)
	local body = if lamp then lamp:FindFirstChildWhichIsA("BasePart", true) else nil
	local top = if body then body.Position.Y + body.Size.Y / 2 else glow.Position.Y + 1
	local drop = Vector3.new(link.X - glow.Position.X, link.Y - top + 0.12, link.Z - glow.Position.Z)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and (p == glow or (lamp and p:IsDescendantOf(lamp))) then
			p.CFrame += drop
			p.CanCollide = false -- it hangs at a head's height now
		end
	end
	for _, name in { "Arm", "Brace", "Chain", "Foot" } do
		local p = m:FindFirstChild(name)
		if p then
			p:Destroy()
		end
	end
	unseen(post)
	n.posts += 1
end

--==========================================================================
-- the wrapped dead
--==========================================================================
for _, m in found.Shroud do
	local wraps = named(m, "Wrap")
	if #wraps < 3 then
		continue
	end
	table.sort(wraps, function(a, b)
		return a.Size.X > b.Size.X
	end)
	local long, head = wraps[1], wraps[2]
	local x = (head.Position - long.Position)
	local up = long.CFrame.UpVector
	x = (x - up * x:Dot(up)).Unit
	local at = CFrame.fromMatrix(long.Position + x * 0.2 - up * 0.6, x, up)
	local tint = long.Color
	m:ClearAllChildren()
	put("Shroud_Linen", at, m, true, tint)
	put("Shroud_Cord", at, m, false)
	n.shrouds += 1
end

--==========================================================================
-- racks of spears
--==========================================================================
for _, m in found.SpearRack do
	local bars, ups, spears = named(m, "Bar"), named(m, "Upright"), named(m, "Spear")
	if #bars < 2 or #ups < 2 then
		continue
	end
	local low, high = bars[1], bars[2]
	if low.Position.Y > high.Position.Y then
		low, high = high, low
	end
	local front = flat(low.Position - high.Position)
	local ground = Vector3.new(high.Position.X, ups[1].Position.Y - 2.6, high.Position.Z)
	local at = CFrame.lookAt(ground, ground + front)
	local count = #spears
	m:ClearAllChildren()
	put("Rack_Wood", at, m, true, shade(OAK.color, 0.85, 1.05))
	-- between the pegs of the bar: six places
	local places = { -1.62, -0.97, -0.32, 0.33, 0.98, 1.63 }
	while #places > count do
		table.remove(places, rng:NextInteger(1, #places))
	end
	for _, px in places do
		local lean = at * CFrame.new(px, 0.34, -0.66) * CFrame.Angles(rad(rng:NextNumber(5.6, 6.8)), 0, rad(rng:NextNumber(-1.2, 1.2))) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		put("Spear_Wood", lean, m, false, shade(GREYWOOD.color, 0.85, 1.1))
		put("Spear_Iron", lean, m, false)
	end
	local body = Instance.new("Part")
	body.Size = Vector3.new(5.8, 5.2, 1.4)
	body.CFrame = at * CFrame.new(0, 2.6, -0.3)
	body.Anchored = true
	body.Parent = m
	unseen(body)
	n.racks += 1
end

--==========================================================================
-- woven fences
--==========================================================================
for _, m in found.Hurdles do
	local rods, stakes = named(m, "Withy"), named(m, "Sail")
	if #rods == 0 or #stakes == 0 then
		continue
	end
	local long, axis = 0, Vector3.xAxis
	local a = rods[1]
	long = math.max(a.Size.X, a.Size.Y, a.Size.Z)
	axis = if a.Size.X == long then a.CFrame.RightVector elseif a.Size.Y == long then a.CFrame.UpVector else a.CFrame.LookVector
	axis = flat(axis)
	-- the line's middle, between the rods that ran on either side of the stakes
	local sum = Vector3.zero
	for _, r in rods do
		sum += r.Position
	end
	local mid = sum / #rods
	mid = Vector3.new(mid.X, GROUND, mid.Z)
	local tall = math.max(stakes[1].Size.X, stakes[1].Size.Y, stakes[1].Size.Z)
	m:ClearAllChildren()
	local count = math.max(1, math.round(long / 4.2))
	local wide = long / count
	local at = CFrame.fromMatrix(mid, axis, Vector3.yAxis)
	for k = 1, count do
		local here = at * CFrame.new((k - 0.5) * wide - long / 2, 0, 0) * CFrame.Angles(0, if k % 2 == 0 then math.pi else 0, 0)
		put("Wattle", here, m, k % 2 == 1, shade(LOOK.Wattle.color, 0.82, 1.06), Vector3.new(wide / 4.2, tall / 3.5, 1))
		n.panels += 1
	end
	local body = Instance.new("Part")
	body.Size = Vector3.new(long, tall, 0.4)
	body.CFrame = at * CFrame.new(0, tall / 2, 0)
	body.Anchored = true
	body.Parent = m
	unseen(body)
	n.hurdles += 1
	task.wait()
end

--==========================================================================
-- the siege engine (area 8)
--==========================================================================
for _, m in found.Mangonel do
	if m:FindFirstChild("LongArm") then
		continue
	end
	local rails, axle = named(m, "Rail"), named(m, "Axle")[1]
	if #rails < 2 or not axle then
		continue
	end
	-- BuildWards.mangonel(cf): the axle lies along X at (0, 8.6, 0.6)
	local base = axle.CFrame * CFrame.new(0, -8.6, -0.6)
	m:ClearAllChildren()
	m.PrimaryPart = nil
	m.WorldPivot = base
	for _, name in { "Engine_Wood", "Engine_Iron", "Engine_Rope", "Axle" } do
		put(name, base, m, name == "Engine_Wood")
	end
	local ENGINE: { [string]: { string } } = {
		LongArm = { "LongArm_Wood", "LongArm_Iron" },
		ShortArm = { "ShortArm_Wood", "ShortArm_Iron" },
		Counter = { "Counter_Wood", "Counter_Iron", "Counter_Stone" },
		Drum = { "Drum_Wood", "Drum_Iron", "Drum_Rope" },
		Sling = { "Sling_Leather", "Sling_Rope" },
	}
	for name, pieces in ENGINE do
		local sub = Instance.new("Model")
		sub.Name = name
		sub.WorldPivot = base
		sub.Parent = m
		for i, piece in pieces do
			put(piece, base, sub, i == 1)
		end
	end
	put("Shot", base * CFrame.new(5.6, 0.98, -6.4), m, true)
	-- as the camp left it: the long arm on the ground
	local pose = require((game :: any).ReplicatedStorage.Shared.Anim.EngineMotion).pose("broken", 0, 4)
	for name, frame in { LongArm = pose.long, ShortArm = pose.short, Counter = pose.counter, Sling = pose.sling, Drum = pose.drum } do
		(m:FindFirstChild(name) :: Model):PivotTo(base * frame)
	end
	-- what a player bumps into
	local bodies = {
		{ Vector3.new(1.1, 1.2, 23), CFrame.new(-2.4, 0.6, -4) },
		{ Vector3.new(1.1, 1.2, 23), CFrame.new(2.4, 0.6, -4) },
		{ Vector3.new(1.2, 8.6, 1.3), CFrame.new(-2.4, 4.9, 0.6) },
		{ Vector3.new(1.2, 8.6, 1.3), CFrame.new(2.4, 4.9, 0.6) },
		{ Vector3.new(7.0, 3.4, 1.8), CFrame.new(0, 2.4, -13.2) },
		{ Vector3.new(3.4, 3.2, 3.2), CFrame.new(0, 1.7, 0.7) },
	}
	for _, b in bodies do
		local p = Instance.new("Part")
		p.Size = b[1] :: Vector3
		p.CFrame = base * (b[2] :: CFrame)
		p.Anchored = true
		p.Parent = m
		unseen(p)
	end
	-- it is moved by name from both sides, and its stone is seen from far: always there for everybody
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	CollectionService:AddTag(m, "TLK_Engine")
	n.engine += 1
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return ("[DressWards] %d graves, %d lantern posts, %d shrouds, %d racks, %d fences (%d panels), %d engine"):format(n.graves, n.posts, n.shrouds, n.racks, n.hurdles, n.panels, n.engine)
