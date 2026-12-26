--!strict
--[[
	BuildLobbyTrain.luau (2026-12-26)

	WHERE  the lobby place (The Last Kingdom / Kingdom Hub), Edit mode.
	RUN    from a bundle:  return loadstring(bundle.__Tools.BuildLobbyTrain.Source)()      (safe to run again)

	The train as a medieval thing (tools/blender/make_train.py, assets/Models/train): the boiler an oak cask in iron hoops, the
	chimney a castle tower, cart wheels, a portcullis and a ram before it, the driver's timbered house, four covered oak wagons.

	THE LOBBY IS THE DEVELOPER'S OWN (attribute `ByHand`). They asked for this one thing on 2026-12-26, so this tool touches the
	engine and the four wagons and nothing else in the place:
	  - `Lobby.TrainStation."Main Train"` and the four `Wagon`s go, whole, to ServerStorage.Assets.LobbySpare."Old Train"
	    with the torch that hung on the old engine's nose and the three stains that lay on its cab (they would hang in the air).
	    To have the old train back: delete the new ones and drag these to where they were (torch and stains: Lobby.Decorations).
	  - the new ones stand on the same rails under the same names, so Server/Hub/TrainService finds them: the engine carries
	    `Horn` and `Smoke`, a wagon the unseen slab `Floor` on which a boarding player is set down.
	Rails, platform, boarding zones, benches, signs: as they were.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local MODEL = 98869722879786
local RAIL_TOP, TRACK_Z = 3.3, -84.95 -- where the rails lie in the lobby
local ENGINE_X = 41.3 -- its hind buffers against the first wagon's
local WAGON_Z = -85.07
local WAGONS = { 8.092, -13.477, -35.463, -57.952 } -- the middles of the old ones: the zones, benches and signs are set to them

local lobby = workspace:FindFirstChild("Lobby") :: Instance
assert(lobby, "BuildLobbyTrain: no workspace.Lobby - is this the lobby place?")
local station = lobby:FindFirstChild("TrainStation") :: Instance
assert(station, "BuildLobbyTrain: no Lobby.TrainStation")
local recording = ChangeHistoryService:TryBeginRecording("BuildLobbyTrain")

local V, AT = Vector3.new, CFrame.new
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

--==========================================================================
-- what each piece is made of
--==========================================================================
local M = Enum.Material
type Look = { m: Enum.Material, color: Color3, v: string? }
local OAK: Look = { m = M.Wood, color = c(112, 92, 76), v = "TLK_OakBeam1" }
local UPRIGHT: Look = { m = M.Wood, color = c(118, 98, 78), v = "TLK_OakBeam" }
local IRON: Look = { m = M.Metal, color = c(96, 92, 88), v = "TLK_OldIron" }
local BRONZE: Look = { m = M.Metal, color = c(150, 112, 62) }
local BORDEAUX: Look = { m = M.Fabric, color = c(76, 25, 32), v = "TLK_OldWool" }
local OLDGOLD: Look = { m = M.Fabric, color = c(164, 124, 66), v = "TLK_OldWool" }

local LOOKS: { [string]: Look } = {
	Engine_Stave = { m = M.Wood, color = c(150, 114, 86), v = "TLK_OakBeam1" },
	Engine_Shingle = { m = M.Wood, color = c(92, 82, 74), v = "TLK_OakBeam1" },
	Engine_Bark = { m = M.Wood, color = c(112, 96, 82), v = "TLK_Bark" },
	Engine_Cut = { m = M.Wood, color = c(176, 144, 104), v = "TLK_OakBeam1" },
	Engine_Oak = OAK,
	Engine_Post = UPRIGHT,
	Engine_Wheels = UPRIGHT,
	-- the round front and the tower: cast and blackened. Not Metal: a mirror of a night sky is black, and nothing of it is seen
	Engine_Iron = { m = M.Slate, color = c(66, 64, 63) },
	Engine_Ironwork = { m = M.Slate, color = c(58, 55, 53) },
	Engine_Rivets = { m = M.Metal, color = c(120, 114, 106), v = "TLK_OldIron" },
	Engine_Tyres = IRON,
	Engine_Bronze = BRONZE,
	Engine_Glow = { m = M.Neon, color = c(196, 74, 20) },
	Engine_Cloth = BORDEAUX,
	Engine_Trim = OLDGOLD,
	Wagon_Linen = { m = M.Fabric, color = c(176, 160, 132), v = "TLK_Canvas" },
	Wagon_Oak = OAK,
	Wagon_Post = UPRIGHT,
	Wagon_Boards = { m = M.Wood, color = c(104, 88, 74), v = "TLK_OakBeam1" },
	Wagon_Iron = IRON,
	Wagon_Bronze = BRONZE,
	Wagon_Cloth = BORDEAUX,
	Wagon_Trim = OLDGOLD,
}
-- small or lying under the rest: a shadow is a second drawing
local NO_SHADOW = { Engine_Rivets = true, Engine_Glow = true, Engine_Trim = true, Engine_Cut = true, Wagon_Bronze = true, Wagon_Trim = true, Wagon_Boards = true }

type Piece = { p: MeshPart, own: CFrame }
local pieces: { [string]: Piece } = {}
do
	local raw = InsertService:LoadAsset(MODEL)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild("Train" .. name, true) :: BasePart).Position
	end
	-- the frame the models were built in (the importer turns a glTF half a turn)
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for name, l in LOOKS do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		assert(d, "BuildLobbyTrain: the model has no " .. name)
		if l.v and not MaterialService:FindFirstChild(l.v) then
			warn("BuildLobbyTrain: no surface " .. l.v .. " (run LoadLobbyKit first)")
		end
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color = l.m, l.v or "", l.color
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = not NO_SHADOW[name]
		pieces[name] = { p = p, own = frame:ToObjectSpace(d.CFrame) }
	end
	raw:Destroy()
end

--==========================================================================
-- the old train, put away whole (once)
--==========================================================================
local assets = ServerStorage:FindFirstChild("Assets") :: Instance
local spareShelf = (assets and assets:FindFirstChild("LobbySpare")) :: Instance
assert(spareShelf, "BuildLobbyTrain: no ServerStorage.Assets.LobbySpare")

local put: { string } = {}
local mine: { Instance } = {}
local old: { Instance } = {}
for _, m in station:GetChildren() do
	if m.Name == "Main Train" or m.Name == "Wagon" then
		table.insert(if m:GetAttribute("Built") == "BuildLobbyTrain" then mine else old, m)
	end
end
-- the sounds and the smoke are the developer's: taken from the old engine, wherever it is by now
local oldEngine: Instance? = nil
for _, m in old do
	if m.Name == "Main Train" then
		oldEngine = m
	end
end
if not oldEngine then
	local kept = spareShelf:FindFirstChild("Old Train")
	oldEngine = kept and kept:FindFirstChild("Main Train")
end
assert(oldEngine, "BuildLobbyTrain: the old engine is neither on the rails nor in LobbySpare (its whistle and smoke are wanted)")
local horn = (oldEngine :: Instance):FindFirstChild("Horn", true)
local smoke = (oldEngine :: Instance):FindFirstChild("Smoke", true)
local idle = (oldEngine :: Instance):FindFirstChild("Idle", true)
assert(horn and smoke, "BuildLobbyTrain: the old engine has no Horn or no Smoke")
horn, smoke, idle = horn:Clone(), smoke:Clone(), idle and idle:Clone()

if #old > 0 then
	local shelf = spareShelf:FindFirstChild("Old Train") or Instance.new("Folder")
	shelf.Name = "Old Train"
	shelf.Parent = spareShelf
	-- what hung on it: everything of Decorations lying wholly within the old engine's own box
	local box, size = ((oldEngine :: any) :: Model):GetBoundingBox()
	local decorations = lobby:FindFirstChild("Decorations")
	for _, m in if decorations then decorations:GetChildren() else {} do
		if m:IsA("Model") and (m.Name == "Torches" or m.Name == "Blood Pool") then
			local at = box:PointToObjectSpace((m:GetBoundingBox()).Position)
			if math.abs(at.X) < size.X / 2 and math.abs(at.Y) < size.Y / 2 + 1 and math.abs(at.Z) < size.Z / 2 and at.Y > -size.Y / 2 + 3 then
				table.insert(put, m.Name)
				m.Parent = shelf
			end
		end
	end
	for _, m in old do
		table.insert(put, m.Name)
		m.Parent = shelf
	end
end
for _, m in mine do
	m:Destroy()
end

--==========================================================================
-- the new one
--==========================================================================
local function solid(m: Model, name: string, frame: CFrame, size: Vector3, at: Vector3, turn: CFrame?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size, p.CFrame = size, frame * AT(at) * (turn or CFrame.identity)
	p.Transparency, p.Anchored, p.CastShadow = 1, true, false
	p.CanCollide, p.CanQuery, p.CanTouch = true, true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = m
end

local function build(name: string, stem: string, frame: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Built", "BuildLobbyTrain")
	for id, k in pieces do
		if id:sub(1, #stem) == stem then
			local p = k.p:Clone()
			p.CFrame = frame * k.own
			p.Parent = m
		end
	end
	m.WorldPivot = frame
	return m
end

local function unseen(name: string, frame: CFrame, at: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size, p.CFrame = V(0.4, 0.4, 0.4), frame * AT(at)
	p.Transparency, p.Anchored, p.CastShadow = 1, true, false
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	return p
end
local function lamp(p: Part, range: number, color: Color3)
	local l = Instance.new("PointLight") -- its strength is LightService's (configs/Hub), chosen by the part's name
	l.Brightness, l.Range, l.Color, l.Shadows = 0.9, range, color, false
	l.Parent = p
end

do -- the engine
	local f = AT(ENGINE_X, RAIL_TOP, TRACK_Z)
	local m = build("Main Train", "Engine", f)

	solid(m, "Solid", f, V(37.6, 4.2, 6.6), V(-2.7, 2.1, 0)) -- wheels and frame
	solid(m, "Solid", f, V(21.6, 7, 6.6), V(5, 8.4, 0)) -- the cask
	solid(m, "Solid", f, V(3, 6, 3), V(12.8, 14.4, 0)) -- the tower
	solid(m, "Solid", f, V(1.3, 1.9, 10.4), V(16, 4.1, 0)) -- the beam before it
	solid(m, "Solid", f, V(5, 3.6, 8), V(18.6, 2, 0)) -- the wedge
	solid(m, "Solid", f, V(6.3, 6.2, 9.2), V(-18.55, 7.2, 0)) -- the wood (it ends short of its drawn end: the way in is wider than it looks, a body is 2 wide)
	solid(m, "Solid", f, V(10.2, 0.5, 9.4), V(-10.3, 4.6, 0)) -- the footplate: one may climb up by the steps and stand in his house
	for _, s in { -1, 1 } do
		solid(m, "Solid", f, V(6.9, 3.6, 0.4), V(-9.25, 6.6, 4.45 * s))
		solid(m, "Solid", f, V(9.6, 0.4, 7.3), V(-9.6, 14.5, 2.75 * s), CFrame.Angles(math.atan2(5.05, 5.55) * s, 0, 0))
		solid(m, "Solid", f, V(2.6, 0.3, 2), V(-14.05, 1.55, 5.35 * s)) -- the steps, deeper than drawn: climbed with the low jump of 0.63.1
		solid(m, "Solid", f, V(2.6, 0.3, 1.2), V(-14.05, 3.05, 4.85 * s))
	end
	solid(m, "Solid", f, V(0.4, 7.2, 9), V(-5.7, 8.5, 0))

	local stack = unseen("Stack", f, V(12.8, 16.4, 0))
	local at = Instance.new("Attachment")
	at.Name = "Mouth"
	at.CFrame = CFrame.Angles(0, 0, math.rad(90)) -- the smoke leaves by its right side
	at.Parent = stack
	smoke.Parent = at
	horn.Parent = stack
	if idle then
		idle.Parent = stack
	end
	stack.Parent = m

	-- the lantern before the tower: its light stands a little before it, or the round iron it is on would lie in the dark
	local lantern = unseen("Engine Lantern", f, V(18.4, 12.2, 1.6))
	lamp(lantern, 20, c(255, 186, 112))
	lantern.Parent = m
	-- another hung from the corner of the driver's roof, toward the platform: it shows the cask and his house
	local prop = assets:FindFirstChild("LobbyProps") and (assets :: any).LobbyProps:FindFirstChild("Lantern")
	if prop then
		local l = prop:Clone() :: Model
		l.Name = "Engine Lantern"
		l:PivotTo(f * AT(-4.84, 10.72, 5.62))
		for _, d in l:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			end
		end
		local glow = unseen("Glow", f, V(-4.4, 10.6, 6.5))
		lamp(glow, 20, c(255, 186, 112))
		glow.Parent = l
		l.Parent = m
	end

	local fire = unseen("Forge Mouth", f, V(-7.3, 6.55, 0))
	fire.Size = V(0.3, 0.2, 1.1)
	lamp(fire, 14, c(255, 120, 40))
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fire"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Rate = 14
	e.Lifetime = NumberRange.new(0.35, 0.7)
	e.Speed = NumberRange.new(0.8, 1.6)
	e.SpreadAngle = Vector2.new(8, 8)
	e.LightEmission, e.LightInfluence = 1, 0
	e.Color = ColorSequence.new(c(255, 170, 70), c(255, 90, 30))
	e.Size = NumberSequence.new(0.75, 0.1)
	e.Transparency = NumberSequence.new(0.3, 1)
	e.Parent = fire
	fire.Parent = m
	m.Parent = station
end

for _, x in WAGONS do
	local f = AT(x, RAIL_TOP, WAGON_Z)
	local m = build("Wagon", "Wagon", f)
	solid(m, "Floor", f, V(19.8, 1.3, 8.2), V(0, 2.5, 0.22)) -- TrainService sets a boarding player down on this one
	solid(m, "Solid", f, V(19.8, 3.4, 0.5), V(0, 4.85, -3.72))
	for _, s in { -1, 1 } do
		solid(m, "Solid", f, V(0.5, 3.4, 7.7), V(9.66 * s, 4.85, 0.15))
		solid(m, "Solid", f, V(0.45, 7, 0.45), V(9.6 * s, 6.6, 4.02))
	end
	solid(m, "Solid", f, V(16, 2, 6), V(0, 1.1, 0)) -- nobody crawls beneath
	m.Parent = station
	task.wait()
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return ("BuildLobbyTrain: an engine and %d wagons; put away: %s"):format(#WAGONS, if #put > 0 then table.concat(put, ", ") else "nothing (done before)")
