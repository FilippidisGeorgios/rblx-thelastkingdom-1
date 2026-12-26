--!strict
--[[
	HitFeelController
	A blow, felt (2026-12-24). Three things, all of them only a picture on this player's own screen (configs/HitFeel):

	  ON THE BODY   where the edge went in, dust and shreds of rotten cloth fly the way the blow went; from plate, sparks.
	                Everybody near sees it, whoever struck. No blood.
	  YOUR BLOW     for a few hundredths of a second your arm stays in the body and the body hangs still, and the picture
	                dips: then the body is thrown (Shared/Anim/ZombieMotion.hit). A heavier blow stops longer.
	  YOU, STRUCK   the picture is thrown away from whoever did it, and its edges go dark for a moment.

	WHEN. The server decides a blow at the click; the edge gets there about a quarter of a second later. Everything that
	shows a blow (this, the body's throw and fall in ZombieAnimController, the thud in AudioController) waits for the edge:
	`BodyAnimController.blowDelay(model)` says how long.

	Place: client (boots in both places; there is nothing to strike in the Hub). Phase: Combat / Polish.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local AudioController = require(script.Parent.AudioController)
local BodyAnimController = require(script.Parent.BodyAnimController)
local ViewController = require(script.Parent.ViewController)
local ZombieAnimController = require(script.Parent.ZombieAnimController)

local HitFeelController = {}

HitFeelController.Name = "HitFeelController"

local UNDEAD_TAG = "TLK_Undead"
local log = Logger.new("HitFeelController")
local player = Players.LocalPlayer

local cfg: any = nil

--==========================================================================
-- What comes off a body
--==========================================================================
type Burst = { at: Attachment, dust: ParticleEmitter, shreds: ParticleEmitter, sparks: ParticleEmitter, glow: PointLight }

local POOL = 5 -- this many blows can be in the air at once
local bursts: { Burst } = {}
local nextBurst = 0

local function emitter(parent: Attachment, name: string, set: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Front
	for k, v in set do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function build()
	local holder = Instance.new("Part")
	holder.Name = "TLK_HitFeel"
	holder.Anchored = true
	holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(0, 0, 0)
	holder.Parent = Workspace
	for i = 1, POOL do
		local at = Instance.new("Attachment")
		at.Name = "Burst" .. i
		at.Parent = holder
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 190, 110)
		glow.Range = 9
		glow.Brightness = 0
		glow.Shadows = false
		glow.Parent = at
		bursts[i] = {
			at = at,
			glow = glow,
			dust = emitter(at, "Dust", {
				Texture = "rbxasset://textures/particles/smoke_main.dds",
				Color = ColorSequence.new(Color3.fromRGB(128, 118, 104), Color3.fromRGB(92, 86, 78)),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.35, 1.1), NumberSequenceKeypoint.new(1, 1.9) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.4, 0.72), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.35, 0.85),
				Speed = NumberRange.new(2.5, 8),
				SpreadAngle = Vector2.new(38, 38),
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-60, 60),
				Drag = 5,
				Acceleration = Vector3.new(0, 1.2, 0),
				LightInfluence = 1,
			}),
			shreds = emitter(at, "Shreds", {
				Texture = "rbxasset://textures/particles/smoke_main.dds",
				Color = ColorSequence.new(Color3.fromRGB(58, 50, 44), Color3.fromRGB(34, 30, 28)),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16, 0.08), NumberSequenceKeypoint.new(1, 0.1, 0.05) }),
				Squash = NumberSequence.new(0.6, -0.4),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.15), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.4, 0.9),
				Speed = NumberRange.new(6, 15),
				SpreadAngle = Vector2.new(34, 34),
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-500, 500),
				Drag = 1.2,
				Acceleration = Vector3.new(0, -30, 0),
				LightInfluence = 1,
			}),
			sparks = emitter(at, "Sparks", {
				Texture = "rbxasset://textures/particles/sparkles_main.dds",
				Color = ColorSequence.new(Color3.fromRGB(255, 226, 170), Color3.fromRGB(255, 140, 50)),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16, 0.06), NumberSequenceKeypoint.new(1, 0.04) }),
				Squash = NumberSequence.new(1.6),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.12, 0.42),
				Speed = NumberRange.new(12, 28),
				SpreadAngle = Vector2.new(55, 55),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Drag = 2,
				Acceleration = Vector3.new(0, -38, 0),
				LightEmission = 1,
				LightInfluence = 0,
				Brightness = 3,
			}),
		}
	end
end

-- Dust, shreds or sparks from `model`, struck along `push` as hard as `power`.
local function burst(model: Model, push: Vector3, power: number)
	local camera = Workspace.CurrentCamera
	local chest = model:FindFirstChild("UpperTorso") or model.PrimaryPart
	if not (camera and chest and chest:IsA("BasePart")) then
		return
	end
	if (chest.Position - camera.CFrame.Position).Magnitude > cfg.Burst.Far then
		return
	end
	nextBurst = nextBurst % POOL + 1
	local b = bursts[nextBurst]
	if not b then
		return
	end
	local point = chest.Position - push * math.min(chest.Size.Z, chest.Size.X) * 0.55 + Vector3.new(0, chest.Size.Y * 0.15, 0)
	-- off the front of the body: back toward the one who struck, and up
	b.at.WorldCFrame = CFrame.lookAt(point, point - push * 0.55 + Vector3.new(math.random() - 0.5, 0.55, math.random() - 0.5) * 0.7)
	local unit = model:GetAttribute("Unit") or model:GetAttribute("Type")
	local iron = typeof(unit) == "string" and cfg.Burst.Iron[unit] == true
	local much = math.clamp(power, 0.5, 1.5)
	if iron then
		b.sparks:Emit(math.floor(cfg.Burst.Sparks * much))
		b.dust:Emit(2)
		b.glow.Brightness = 2.2 * much
		task.delay(0.07, function()
			b.glow.Brightness = 0
		end)
	else
		b.dust:Emit(math.floor(cfg.Burst.Dust * much))
		b.shreds:Emit(math.floor(cfg.Burst.Shreds * much))
	end
end

--==========================================================================
-- Your own blow
--==========================================================================
local lastOwn = -math.huge

local function mine(model: Model, power: number, killed: boolean)
	local stop, view = cfg.Stop, cfg.View
	local heavy = math.clamp(0.7 + 0.45 * power, 0.7, 1.5) * (if killed then stop.Kill else 1)
	ZombieAnimController.hold(model, math.min(stop.Most, stop.Body * heavy))
	local now = os.clock()
	if now - lastOwn < 0.15 then
		return -- one cut through two bodies is one blow to the arm
	end
	lastOwn = now
	if model:GetAttribute("HitFlying") == true then
		return -- an arrow: there is nothing in the hand to stop
	end
	BodyAnimController.stop(math.min(stop.Most, stop.Arm * heavy))
	ViewController.jolt(view.Pitch * heavy, view.Roll * heavy * BodyAnimController.cutSide())
end

local function watch(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	local last = model:GetAttribute("HitCount")
	model:GetAttributeChangedSignal("HitCount"):Connect(function()
		local n = model:GetAttribute("HitCount")
		local up = typeof(n) == "number" and n > (if typeof(last) == "number" then last else 0)
		last = n
		if not up then
			return
		end
		local by, dir, power = model:GetAttribute("HitBy"), model:GetAttribute("HitDir"), model:GetAttribute("HitPower")
		local wait = BodyAnimController.blowDelay(model)
		if wait > 0 then
			task.wait(wait)
		end
		if not model.Parent then
			return
		end
		local much = if typeof(power) == "number" then power else 0.7
		if typeof(dir) == "Vector3" then
			burst(model, dir, much)
		end
		if by == player.UserId then
			mine(model, much, model:GetAttribute("State") == "Death")
		end
	end)
end

--==========================================================================
-- You, struck
--==========================================================================
local edges: { Frame } = {}
local edgeUntil, edgeFrom = 0, 0

local function buildEdges()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HurtEdges"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	for i, spec in {
		{ UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0.66), -90 },
		{ UDim2.fromScale(0.26, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.26, 1), UDim2.fromScale(0.74, 0), 180 },
	} do
		local f = Instance.new("Frame")
		f.Name = "Edge" .. i
		f.Size, f.Position = spec[1] :: UDim2, spec[2] :: UDim2
		f.BackgroundColor3 = Color3.fromRGB(12, 5, 4)
		f.BorderSizePixel = 0
		local g = Instance.new("UIGradient")
		g.Rotation = spec[3] :: number
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.62), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
		f.BackgroundTransparency = 1
		f.Parent = gui
		edges[i] = f
	end
	return gui
end

-- Whoever is striking right now, near enough to be the one.
local function whoDidIt(at: Vector3): Vector3?
	local best, from = cfg.Hurt.Near, nil
	for _, m in CollectionService:GetTagged(UNDEAD_TAG) do
		local state = m:GetAttribute("State")
		if m:IsA("Model") and m.PrimaryPart and (state == "Strike" or state == "Windup" or state == "Recover") then
			local away = (m.PrimaryPart.Position - at).Magnitude * (if state == "Strike" then 0.6 else 1)
			if away < best then
				best, from = away, m.PrimaryPart.Position
			end
		end
	end
	return from
end

local function hurt(character: Model, share: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not (camera and root and root:IsA("BasePart")) then
		return
	end
	local h = cfg.Hurt
	local much = math.clamp(0.55 + share * 3, 0.6, 1.5)
	local from = whoDidIt(root.Position)
	-- the way it came from, as the eyes see it: x to the right, z behind
	local d = if from then camera.CFrame:VectorToObjectSpace(from - root.Position) else Vector3.new(math.random() - 0.5, 0, -1)
	d = Vector3.new(d.X, 0, d.Z)
	d = if d.Magnitude > 0.01 then d.Unit else Vector3.new(0, 0, -1)
	ViewController.jolt(-h.Pitch * much * d.Z, h.Roll * much * (if math.abs(d.X) > 0.25 then d.X else (if math.random() < 0.5 then 0.4 else -0.4)))
	ViewController.kick(-d * h.Push * much, 0.09)
	edgeFrom = os.clock()
	edgeUntil = edgeFrom + h.EdgeSeconds * math.min(1.2, much)
	local shade = h.Edge * math.min(1.2, much)
	local gui = edges[1] and edges[1].Parent
	if not (gui and gui:IsA("ScreenGui")) then
		return
	end
	if gui.Enabled then
		return -- the loop below is already running and reads the new times
	end
	gui.Enabled = true
	task.spawn(function()
		while true do
			local now = os.clock()
			local left = math.clamp((edgeUntil - now) / math.max(0.05, edgeUntil - edgeFrom), 0, 1)
			local up = math.clamp((now - edgeFrom) / 0.04, 0, 1)
			for _, f in edges do
				f.BackgroundTransparency = 1 - shade * left * left * up
			end
			if left <= 0 then
				break
			end
			task.wait()
		end
		gui.Enabled = false
	end)
end

local function follow(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	local last = humanoid.Health
	-- a blow that a raised shield took is the shield's (Controllers/ShieldController), not a wound
	local onShield = -math.huge
	character:GetAttributeChangedSignal("ShieldHit"):Connect(function()
		onShield = os.clock()
	end)
	humanoid.HealthChanged:Connect(function(now: number)
		local lost = (last - now) / math.max(1, humanoid.MaxHealth)
		last = now
		task.wait() -- (the news of the shield comes with the same frame, in no fixed order)
		if os.clock() - onShield < 0.25 then
			return
		end
		if lost >= cfg.Hurt.Least then
			hurt(character, lost)
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				AudioController.at("Hurt", root, math.clamp(0.7 + lost * 2, 0.7, 1.2))
			end
		end
	end)
end

-- A body comes down on the ground: a dull weight, and the dust it lifts.
local function fell(model: Model)
	local hips = model:FindFirstChild("LowerTorso") or model.PrimaryPart
	local camera = Workspace.CurrentCamera
	if not (hips and hips:IsA("BasePart") and camera) or (hips.Position - camera.CFrame.Position).Magnitude > cfg.Burst.Far then
		return
	end
	AudioController.at("Fall", hips)
	nextBurst = nextBurst % POOL + 1
	local b = bursts[nextBurst]
	if b then
		b.at.WorldCFrame = CFrame.lookAt(hips.Position - Vector3.new(0, 0.3, 0), hips.Position + Vector3.new(0, 3, 0), Vector3.xAxis)
		b.dust:Emit(cfg.Burst.Fall)
	end
end

--==========================================================================
function HitFeelController.Init() end

function HitFeelController.Start()
	cfg = Config.get("HitFeel")
	build()
	buildEdges()
	ZombieAnimController.onFell = fell
	BodyAnimController.onFell = fell -- a player going down is the same weight on the same ground
	for _, m in CollectionService:GetTagged(UNDEAD_TAG) do
		watch(m)
	end
	CollectionService:GetInstanceAddedSignal(UNDEAD_TAG):Connect(watch)
	player.CharacterAdded:Connect(follow)
	if player.Character then
		task.spawn(follow, player.Character)
	end
	log:info("ready")
end

return HitFeelController
