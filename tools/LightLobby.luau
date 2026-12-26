--!strict
--[[
	LightLobby.luau (2026-12-26)

	WHERE  the lobby place, Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.LightLobby.Source)()      (safe to run again: see below)

	The developer: "some places are a bit darker: put light there, not those wooden hangers, but what stood at altars, a kind of
	tripod with a bowl and a fire in it"; "and do not fill the place with lamps".

	  ServerStorage.Assets.LobbyKit["Fire Bowl"]   the model (tools/blender/make_firebowl.py), to be dragged out by hand as well
	  workspace.Lobby.Dressing["Fire Bowls"]       the ones that burn: six, each in a place no lamp reached (measured on a grid)

	The lobby is the developer's (attribute `ByHand`). So this makes the folder ONCE: if "Fire Bowls" is there, whatever is in it
	(moved, turned, some of them deleted) stays as it is and only the kit's copy is made afresh. To place them all again, delete
	the folder first.

	How strong they burn is not said here: configs/Hub -> Lights, group "FireBowls" (Server/Hub/LightService).
	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local lobby = (workspace :: any).Lobby
local kit = (ServerStorage :: any).Assets.LobbyKit
local recording = ChangeHistoryService:TryBeginRecording("LightLobby")
local V, c = Vector3.new, Color3.fromRGB

local MODEL = 102542283096751
-- x, z on the ground, a turn: where, and what was dark there
local PLACES: { { number } } = {
	{ -13, 32, 20 }, --  the square, on the left as one sets out from the spawn toward the train
	{ 18, 33, 75 }, --   the square, on the right
	{ -41, 0, 40 }, --   the practice yard beside the smithy
	{ -63, 45, 10 }, --  the passage between the smithy and the inn
	{ 71, 6, 55 }, --    behind the stable, by the cart
	{ 51, 45, 90 }, --   the lane between the stable and the house in the east
}

local LOOK: { [string]: { any } } = {
	Bowl_Bronze = { Enum.Material.Metal, c(122, 92, 54), "" },
	Bowl_Iron = { Enum.Material.Metal, c(112, 106, 100), "TLK_OldIron" },
	Bowl_Coal = { Enum.Material.Slate, c(38, 33, 30), "" },
}

local function emitter(name: string, texture: string, set: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture = name, texture
	e.LightEmission, e.LightInfluence = 1, 0
	for key, value in set do
		(e :: any)[key] = value
	end
	return e
end

local function build(): Model
	local m = Instance.new("Model")
	m.Name = "Fire Bowl"
	local raw = InsertService:LoadAsset(MODEL)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild("Firebowl" .. name, true) :: BasePart).Position
	end
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for name, look in LOOK do
		local found = raw:FindFirstChild(name, true) :: Instance
		local d = (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name, p.TextureID = name, ""
		p.Material, p.Color, p.MaterialVariant = look[1], look[2], look[3]
		p.CFrame = frame:ToObjectSpace(d.CFrame)
		p.Anchored, p.CanCollide, p.CanTouch = true, false, false
		p.CanQuery = true
		p.CastShadow = name ~= "Bowl_Coal"
		p.Parent = m
	end
	raw:Destroy()

	local solid = Instance.new("Part")
	solid.Name = "Solid"
	solid.Shape = Enum.PartType.Cylinder
	solid.Size, solid.CFrame = V(3.7, 2.5, 2.5), CFrame.new(0, 1.85, 0) * CFrame.Angles(0, 0, math.rad(90))
	solid.Transparency, solid.Anchored, solid.CastShadow, solid.CanTouch = 1, true, false, false
	solid.Parent = m

	-- what glows between the coals
	local ember = Instance.new("Part")
	ember.Name = "Ember"
	ember.Shape = Enum.PartType.Cylinder
	ember.Size, ember.CFrame = V(0.12, 2.3, 2.3), CFrame.new(0, 3.59, 0) * CFrame.Angles(0, 0, math.rad(90))
	ember.Material, ember.Color = Enum.Material.Neon, c(236, 84, 20)
	ember.Anchored, ember.CastShadow = true, false
	ember.CanCollide, ember.CanQuery, ember.CanTouch = false, false, false
	ember.Parent = m

	local core = Instance.new("Part")
	core.Name = "FireCore"
	core.Size, core.CFrame = V(1.0, 0.2, 1.0), CFrame.new(0, 3.75, 0)
	core.Transparency, core.Anchored, core.CastShadow = 1, true, false
	core.CanCollide, core.CanQuery, core.CanTouch = false, false, false
	emitter("Flames", "rbxasset://textures/particles/fire_main.dds", {
		-- (seen beside Roblox's own Fire, 2026-12-26: this one fills the bowl from rim to rim)
		Rate = 50, Lifetime = NumberRange.new(0.5, 0.95), Speed = NumberRange.new(2.2, 4.2), Acceleration = V(0, 3, 0),
		SpreadAngle = Vector2.new(6, 6), Color = ColorSequence.new(c(255, 172, 74), c(255, 92, 32)),
		Brightness = 2.6, LightEmission = 0.7, ZOffset = 0.3,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.65), NumberSequenceKeypoint.new(0.4, 1.4), NumberSequenceKeypoint.new(1, 0.3) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.15, 0.05), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 1),
		}),
	}).Parent = core
	emitter("Sparks", "rbxasset://textures/particles/sparkles_main.dds", {
		Rate = 3, Lifetime = NumberRange.new(1.4, 2.8), Speed = NumberRange.new(2, 5), Acceleration = V(0.5, 2, 0),
		SpreadAngle = Vector2.new(28, 28), Color = ColorSequence.new(c(255, 160, 60)), Size = NumberSequence.new(0.1),
	}).Parent = core
	local at = Instance.new("Attachment")
	at.Name, at.Position = "TLK_Flame", V(0, 1.1, 0)
	at.Parent = core
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Shadows = 30, 1.1, c(255, 160, 80), false
	light.Parent = at
	core.Parent = m

	m.WorldPivot = CFrame.identity
	return m
end

local old = kit:FindFirstChild("Fire Bowl")
if old then
	old:Destroy()
end
local bowl = build()
bowl.Parent = kit

local said = "the kit's bowl is made afresh; the lobby's own were left alone"
if not lobby.Dressing:FindFirstChild("Fire Bowls") then
	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances, rp.FilterType = { workspace.Terrain }, Enum.RaycastFilterType.Include
	local folder = Instance.new("Folder")
	folder.Name = "Fire Bowls"
	for i, p in PLACES do
		local hit = workspace:Raycast(V(p[1], 60, p[2]), V(0, -120, 0), rp)
		assert(hit, "no ground at place " .. i)
		local m = bowl:Clone()
		m.Name = "Fire Bowl " .. i
		m:PivotTo(CFrame.new(hit.Position - V(0, 0.04, 0)) * CFrame.Angles(0, math.rad(p[3]), 0))
		m.Parent = folder
	end
	folder.Parent = lobby.Dressing
	said = #PLACES .. " bowls burn in Lobby.Dressing"
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return "LightLobby: " .. said
