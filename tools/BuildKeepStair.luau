--[[
	BuildKeepStair — run in the FORGOTTEN LANDS place, in EDIT MODE, AFTER BuildKeepInterior and DressHall.
	The marshal's stair and the way out, as something a party can really climb: until 2026-12-25 nobody had walked it on
	their own feet (every test jumped to the arch), and it could hardly be climbed at all.

	  THE TURRETS   the keep's two western corner turrets are boxes 12 x 12 that came 5 studs INTO the stair: they left 1.8
	                studs to squeeze past on the first landing. Their inner corner is cut away between the floor and the
	                wall-walk; from outside nothing changes.
	  THE STEPS     modelled stones, hollowed in the middle, on the old blocks (which drop 0.16 and stay as the filling)
	  THE PARAPETS  a coursed wall with a coping beside flights B and C, and level ones where a landing ends in the air,
	                with a post at every turn. There was nothing: a step to the side was a fall of thirty-four studs
	  THE TORCHES   one in the vestibule, one at each landing, two on the turrets of the wall-walk (copies of a wall torch)
	  THE ARCH      Interior.ExitArch, ACROSS the end of the walk. (The old one stood along it: a player who came up saw the
	                side of a post.) A ring of eleven stones, the star of Asterfall on the key, and in the
	                opening the morning: it is night in the castle, and it is day outside

	`Gate` is the part Trial/Exit hangs the "Leave" on. Everything is rebuilt by a rerun; the turrets are cut once.
	The models: tools/blender/make_portal.py (portal_v1).

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local InsertService = game:GetService("InsertService")

local PORTAL = 137903863699523 -- portal_v1
local DAWN = "rbxassetid://77975556301375" -- dawn_arch

local keep = (workspace :: any).Gameplay.Battleground.Decorations.Area9.Keep
local interior = keep.Interior
local stair = interior.Stair

-- the same numbers as BuildKeepInterior
local FLOOR = 20
local TX0, TX1 = -29.9, -17.9
local Z0, Z1 = -2211.9, -2164.3
local ZA, ZE = -2203.2, -2169.0
local TOP_A, TOP_B, TOP_C = 37.1, 54.2, 71.3
local XB, XC = TX0 + 4, TX0 + 8 -- the edges between the flights
local STONE = Color3.fromRGB(109, 105, 99)
local STONE_PALE = Color3.fromRGB(124, 118, 109)

local recording = ChangeHistoryService:TryBeginRecording("BuildKeepStair")
for _, name in { "StairWorks", "ExitArch" } do
	local old = interior:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
local works = Instance.new("Model")
works.Name = "StairWorks"
works.Parent = interior

--==========================================================================
-- the turrets
--==========================================================================
for _, t in keep:GetChildren() do
	if t.Name ~= "Turret" or not t:IsA("Part") or t.Position.X > 0 then
		continue
	end
	local front = t.Position.Z > -2190
	local z0, z1 = if front then -2170 else -2212, if front then -2164 else -2206
	local bite = Instance.new("Part")
	bite.Size = Vector3.new(6, 73 - 19.9, z1 - z0)
	bite.CFrame = CFrame.new(-27, (73 + 19.9) / 2, (z0 + z1) / 2)
	bite.Parent = workspace
	local cut = t:SubtractAsync({ bite }, Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.RenderFidelity.Precise)
	bite:Destroy()
	cut.Name = "Turret"
	cut.UsePartColor = true
	cut.Color, cut.Material, cut.MaterialVariant = t.Color, t.Material, t.MaterialVariant
	cut.Anchored = true
	cut.Parent = keep
	t:Destroy()
end

--==========================================================================
-- the models
--==========================================================================
local ok, version = pcall(function()
	return InsertService:GetLatestAssetVersionAsync(PORTAL)
end)
local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(PORTAL)
local function marker(name: string): Vector3
	return (raw:FindFirstChild("Portal" .. name, true) :: BasePart).Position
end
local o = marker("_M0")
local mx = (marker("_MX") - o).Unit
local my = marker("_MY") - o
my = (my - mx * my:Dot(mx)).Unit
local frame = CFrame.fromMatrix(o, mx, my, mx:Cross(my))

local rng = Random.new(77)
local function put(name: string, at: CFrame, color: Color3, collide: boolean, parent: Instance?): MeshPart
	local found = raw:FindFirstChild(name, true)
	local d = (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart
	local p = d:Clone()
	p:ClearAllChildren()
	p.Name = name
	p.TextureID = ""
	p.Material = Enum.Material.Slate
	local shade = rng:NextNumber(0.95, 1.04)
	p.Color = Color3.new(color.R * shade, color.G * shade, color.B * shade)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = collide, collide, false
	p.CFrame = at * frame:ToObjectSpace(d.CFrame)
	p.Parent = parent or works
	return p
end
-- what a body leans on where the model is only for the eyes
local function body(size: Vector3, cf: CFrame, parent: Instance?)
	local p = Instance.new("Part")
	p.Name = "Body"
	p.Anchored, p.CanTouch, p.CastShadow = true, false, false
	p.Transparency = 1
	p.Size, p.CFrame = size, cf
	p.Parent = parent or works
end

-- the steps
for _, s in stair:GetChildren() do
	local flight = s.Name:match("^Step([ABC])$")
	if not flight or not s:IsA("BasePart") then
		continue
	end
	if not s:GetAttribute("Sunk") then
		s:SetAttribute("Sunk", true)
		s.Size -= Vector3.new(0, 0.16, 0)
		s.Position -= Vector3.new(0, 0.08, 0)
	end
	local top = Vector3.new(s.Position.X, s.Position.Y + s.Size.Y / 2 + 0.16, s.Position.Z)
	local at = CFrame.new(top) * CFrame.Angles(0, if flight == "B" then math.pi else 0, 0) * CFrame.new(0, 0, -0.03)
	put("Step_Stone", at, STONE, true).CollisionFidelity = Enum.CollisionFidelity.Box
end

-- the parapets: `up` is the way it climbs (or simply runs)
local UP = Vector3.yAxis
local function along(at: Vector3, dir: Vector3): CFrame
	return CFrame.fromMatrix(at, dir, UP, dir:Cross(UP))
end
local function flight(at: Vector3, dir: Vector3)
	local cf = along(at, dir)
	put("Rail_Flight", cf, STONE_PALE, false)
	local run, rise = ZE - ZA, TOP_B - TOP_A
	local slope = math.atan2(rise, run)
	local tall = 3.85 * math.cos(slope)
	body(Vector3.new(run / math.cos(slope), tall, 0.8), cf * CFrame.new(run / 2, rise / 2 + 1.58, 0) * CFrame.Angles(0, 0, slope))
end
local function level(at: Vector3, dir: Vector3)
	put("Rail_Flat", along(at, dir), STONE_PALE, true).CollisionFidelity = Enum.CollisionFidelity.Box
end
local function post(x: number, y: number, z: number)
	put("Newel", CFrame.new(x, y, z), STONE_PALE, true).CollisionFidelity = Enum.CollisionFidelity.Box
end
flight(Vector3.new(XB, TOP_A, ZE), -Vector3.zAxis)
flight(Vector3.new(XC, TOP_B, ZA), Vector3.zAxis)
level(Vector3.new(TX0 - 0.2, TOP_B, ZA - 0.40), Vector3.xAxis)
level(Vector3.new(XC, TOP_C, ZE + 0.30), Vector3.zAxis)
post(XB, TOP_A, ZE + 0.40)
post(XB, TOP_B, ZA - 0.40)
post(XC, TOP_B, ZA - 0.40)
post(XC, TOP_C, ZE + 0.40)

--==========================================================================
-- the torches: a wall torch of the castle, carried here
--==========================================================================
local sample: Instance? = nil
for _, t in (workspace :: any).Gameplay.Battleground.Decorations.Area1:GetDescendants() do
	if t.Name == "Torch" and t:FindFirstChild("Torch_Iron") and t:FindFirstChild("FireCore") then
		sample = t
		break
	end
end
local function torch(from: Vector3, out: Vector3)
	if not sample then
		warn("[BuildKeepStair] no dressed wall torch to copy: run DressHall first")
		return
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { works }
	local hit = workspace:Raycast(from, -out * 14, params)
	if not hit then
		warn("[BuildKeepStair] no wall behind", from)
		return
	end
	local core = (sample :: any).FireCore :: BasePart
	local iron = (sample :: any).Torch_Iron :: BasePart
	local d = core.Position - iron.Position
	d = Vector3.new(d.X, 0, d.Z).Unit
	-- DressHall: the flame stands 2.05 over and 1.98 out from the plate
	local was = CFrame.lookAt(core.Position - d * 1.98 - UP * 2.05, core.Position - UP * 2.05)
	local now = CFrame.lookAt(hit.Position, hit.Position + out)
	local t = (sample :: Instance):Clone()
	for _, p in t:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = now * was:ToObjectSpace(p.CFrame)
		elseif p:IsA("PointLight") then
			p.Brightness, p.Range = 1.3, 30
		end
	end
	t.Parent = works
end
torch(Vector3.new(-22.4, FLOOR + 6.4, -2207), Vector3.zAxis)
torch(Vector3.new(-26.6, TOP_A + 6.4, -2167.5), -Vector3.zAxis)
torch(Vector3.new(-23.9, TOP_B + 6.4, -2207), Vector3.zAxis)
torch(Vector3.new(22, TOP_C + 5.6, -2166.9), -Vector3.xAxis)
torch(Vector3.new(27.4, TOP_C + 5.6, -2203), Vector3.zAxis)

--==========================================================================
-- the arch, across the walk
--==========================================================================
local arch = Instance.new("Model")
arch.Name = "ExitArch"
arch.Parent = interior
local AX, AZ = -8.6, -2209.2
local at = CFrame.lookAt(Vector3.new(AX, TOP_C, AZ), Vector3.new(AX + 1, TOP_C, AZ)) -- it faces those who come
put("Portal_Stone", at, STONE_PALE, false, arch)
local star = put("Portal_Star", at, Color3.fromRGB(176, 148, 92), false, arch)
star.Material, star.MaterialVariant = Enum.Material.Metal, "TLK_OldIron"
for _, side in { -1, 1 } do
	body(Vector3.new(1.4, 9, 2.1), at * CFrame.new(side * 3.35, 4.5, 0), arch)
end
local function lamp(class: string, props: { [string]: any }, parent: Instance)
	local l = Instance.new(class) :: any
	for k, v in props do
		l[k] = v
	end
	l.Parent = parent
end
local glow = Instance.new("Part")
glow.Name = "Glow"
glow.Anchored, glow.CanCollide, glow.CanQuery, glow.CanTouch, glow.CastShadow = true, false, false, false, false
glow.Transparency = 1
glow.Size = Vector3.new(5.36, 7.66, 0.2)
glow.CFrame = at * CFrame.new(0, 3.84, 0.35)
glow.Parent = arch
-- what is on the other side: a morning (tools/textures/dawn.py), the shape of the opening
local face = Instance.new("SurfaceGui")
face.Name = "Dawn"
face.Face = Enum.NormalId.Front
face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
face.PixelsPerStud = 100
face.LightInfluence = 0
face.Brightness = 0.72 -- the place is seen at exposure +0.6
face.Parent = glow
local morning = Instance.new("ImageLabel")
morning.Size = UDim2.fromScale(1, 1)
morning.BackgroundTransparency = 1
morning.Image = DAWN
morning.Parent = face
lamp("SpotLight", { Face = Enum.NormalId.Front, Angle = 95, Range = 44, Brightness = 1.5, Color = Color3.fromRGB(255, 222, 172), Shadows = true }, glow)
lamp("PointLight", { Range = 13, Brightness = 1.1, Color = Color3.fromRGB(255, 226, 184), Shadows = false }, glow)
-- a little of it falls back on the arch's own face, so its stones and its star can be seen
local before = Instance.new("Attachment")
before.Position = Vector3.new(0, 1.2, -5.7)
before.Parent = glow
lamp("PointLight", { Range = 15, Brightness = 0.7, Color = Color3.fromRGB(255, 218, 166), Shadows = false }, before)
-- dust that hangs in the light and drifts out of it
lamp("ParticleEmitter", {
	Texture = "rbxasset://textures/particles/sparkles_main.dds",
	Color = ColorSequence.new(Color3.fromRGB(255, 232, 196)),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.09), NumberSequenceKeypoint.new(1, 0) }),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 1) }),
	EmissionDirection = Enum.NormalId.Front,
	Speed = NumberRange.new(0.4, 1.3),
	SpreadAngle = Vector2.new(28, 28),
	Lifetime = NumberRange.new(4, 8),
	Rate = 9,
	LightEmission = 0.8,
	LightInfluence = 0,
	Acceleration = Vector3.new(0, 0.05, 0),
}, glow)

local gate = Instance.new("Part")
gate.Name = "Gate"
gate.Anchored, gate.CanCollide, gate.CanQuery, gate.CanTouch, gate.CastShadow = true, false, false, false, false
gate.Transparency = 1
gate.Size = Vector3.new(4, 4, 4)
gate.CFrame = CFrame.new(AX + 1.2, TOP_C + 4.0, AZ)
gate.Parent = arch

raw:Destroy()
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(("[BuildKeepStair] %d pieces, arch at (%.1f, %.1f, %.1f)"):format(#works:GetChildren(), AX, TOP_C, AZ))
