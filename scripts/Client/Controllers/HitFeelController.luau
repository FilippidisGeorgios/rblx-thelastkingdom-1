--!strict
--[[
	HitFeelController
	A blow, felt (2026-12-24, 2026-12-30). Four things, all of them only a picture, a sound and a shake on this player's own
	side (the numbers: configs/HitFeel). There is no blood in any of them (the developer's rule).

	  ON THE BODY   where the edge went in, dust and shreds of rotten cloth fly the way the blow went; from plate, sparks.
	                Everybody near sees it, whoever struck.
	  YOUR BLOW     for a few hundredths of a second your arm stays in the body and the body hangs still, and the picture
	                dips: then the body is thrown (Shared/Anim/ZombieMotion.hit). A heavier blow stops longer.
	  STONE         your blade meets nobody but the wall: it rings, it is thrown back, sparks fly and it leaves a scratch
	                (Shared/Combat/Struck says what it met; Client/UI/Scratch draws the line). A friend's blade too: the
	                server says where (the CombatEvent's `stone`).
	  YOU, STRUCK   the picture is thrown away from whoever did it, and its edges redden for a few seconds, most on the side
	                it came from (Shared/Senses says how much, Client/UI/ScreenEdges draws it). With little life left they stay
	                faintly red and breathe: without a sound, because a heart that is HEARD means that you are hunted.

	WHEN. The server decides a blow at the click; the edge gets there about a quarter of a second later. Everything that
	shows a blow (this, the body's throw and fall in ZombieAnimController, the thud in AudioController) waits for the edge:
	`BodyAnimController.blowDelay(model)` says how long.

	Place: client (boots in both places; there is nothing to strike in the Hub). Phase: Combat / Polish.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local UI = script.Parent.Parent.UI
local Rumble = require(UI.Rumble)
local Scratch = require(UI.Scratch)
local ScreenEdges = require(UI.ScreenEdges)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Senses = require(ReplicatedStorage.Shared.Senses)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local Struck = require(ReplicatedStorage.Shared.Combat.Struck)
local PlayerActionAnims = require(ReplicatedStorage.Shared.Anim.PlayerActionAnims)
local SwordMoves = require(ReplicatedStorage.Shared.Anim.SwordMoves)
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
-- What flies
--==========================================================================
type Burst = { at: Attachment, dust: ParticleEmitter, shreds: ParticleEmitter, sparks: ParticleEmitter, glow: PointLight }

local POOL = 8 -- this many blows can be in the air at once
local bursts: { Burst } = {}
local nextBurst = 0

local OLD_DUST = ColorSequence.new(Color3.fromRGB(128, 118, 104), Color3.fromRGB(92, 86, 78)) -- off a body
local OLD_CLOTH = ColorSequence.new(Color3.fromRGB(58, 50, 44), Color3.fromRGB(34, 30, 28))
-- off the place: the dust of what was struck, and its splinters
local DUST: { [string]: ColorSequence } = {
	stone = ColorSequence.new(Color3.fromRGB(156, 151, 142), Color3.fromRGB(112, 108, 102)),
	iron = ColorSequence.new(Color3.fromRGB(96, 78, 64), Color3.fromRGB(70, 60, 52)),
	wood = ColorSequence.new(Color3.fromRGB(126, 104, 78), Color3.fromRGB(88, 74, 58)),
	earth = ColorSequence.new(Color3.fromRGB(88, 74, 58), Color3.fromRGB(60, 52, 42)),
	cloth = ColorSequence.new(Color3.fromRGB(134, 124, 108), Color3.fromRGB(98, 90, 80)),
}
local SPLINTER = ColorSequence.new(Color3.fromRGB(148, 116, 80), Color3.fromRGB(104, 80, 54))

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
				Color = OLD_DUST,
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
				Color = OLD_CLOTH,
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

-- The next of the pool, in the colours asked for.
local function take(dust: ColorSequence, shreds: ColorSequence): Burst?
	nextBurst = nextBurst % POOL + 1
	local b = bursts[nextBurst]
	if b then
		b.dust.Color = dust
		b.shreds.Color = shreds
	end
	return b
end

-- the light of the sparks, for the blink of an eye
local function flash(b: Burst, bright: number)
	b.glow.Brightness = bright
	task.delay(0.07, function()
		b.glow.Brightness = 0
	end)
end

local function farFrom(at: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (at - camera.CFrame.Position).Magnitude else math.huge
end

-- Dust, shreds or sparks from `model`, struck along `push` as hard as `power`.
local function burst(model: Model, push: Vector3, power: number)
	local chest = model:FindFirstChild("UpperTorso") or model.PrimaryPart
	if not (chest and chest:IsA("BasePart")) or farFrom(chest.Position) > cfg.Burst.Far then
		return
	end
	local b = take(OLD_DUST, OLD_CLOTH)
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
		flash(b, 2.2 * much)
	else
		b.dust:Emit(math.floor(cfg.Burst.Dust * much))
		b.shreds:Emit(math.floor(cfg.Burst.Shreds * much))
	end
end

--==========================================================================
-- Your own blow
--==========================================================================
local lastOwn = -math.huge -- when it was felt
local struckAt = -math.huge -- when the server said that a blow of yours met somebody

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
	Rumble.play("body", math.min(1, 0.55 * heavy))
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
		if by == player.UserId then
			struckAt = os.clock()
		end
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
-- Stone, and wood, and iron
--==========================================================================

-- What `hit` looks and sounds like, struck by the cut `move` of somebody whose eyes look along `eyes`.
local function ring(hit: Struck.Hit, move: string?, eyes: CFrame, past: { Instance })
	local row = cfg.Stone[hit.kind]
	if not row or farFrom(hit.at) > cfg.Stone.Far then
		return
	end
	local b = take(DUST[hit.kind] or OLD_DUST, if hit.kind == "wood" then SPLINTER else OLD_CLOTH)
	if not b then
		return
	end
	-- the way the edge was going: the sparks go on that way, off the face
	local way = eyes:VectorToWorldSpace((move and SwordMoves.stroke(move)) or Vector3.new(0, 0, -1))
	local on = way - hit.normal * way:Dot(hit.normal)
	b.at.WorldCFrame = CFrame.lookAt(hit.at + hit.normal * 0.06, hit.at + hit.normal + on * 0.9 + Vector3.new(0, 0.15, 0))
	if row.Sparks > 0 then
		b.sparks:Emit(row.Sparks)
		flash(b, row.Glow)
	end
	if row.Dust > 0 then
		b.dust:Emit(row.Dust)
	end
	if row.Shreds then
		b.shreds:Emit(row.Shreds)
	end
	for _, name in row.Sounds do
		AudioController.at(name, b.at)
	end
	if row.Mark and hit.flat then
		Scratch.draw(hit.at, hit.normal, way, hit.kind, row.Mark, past)
	end
end

-- Is one of the dead near ahead, with nothing between? Then the blow is meant for him, and the stone behind him is nothing.
local function meantForSomebody(eyes: CFrame, character: Model): boolean
	local stone = cfg.Stone
	local at, look = eyes.Position, eyes.LookVector
	for _, m in CollectionService:GetTagged(UNDEAD_TAG) do
		if m:IsA("Model") and m:GetAttribute("State") ~= "Death" then
			local to = m:GetPivot().Position - at
			local far = to.Magnitude
			if far < stone.Crowd and (far < 2 or to.Unit:Dot(look) > stone.Ahead) and Struck.clear(at, m, character) then
				return true
			end
		end
	end
	return false
end

-- One of your own cuts has begun: when its edge gets there, what does it meet?
local function onOwnCut(move: string, rate: number)
	local contact = PlayerActionAnims.CONTACT[move]
	if not contact then
		return
	end
	local _, _, began = BodyAnimController.localCut()
	local wait = contact / math.max(rate, 0.2)
	task.delay(wait, function()
		local character, camera = player.Character, Workspace.CurrentCamera
		if not (character and camera) or os.clock() - struckAt < wait + 0.1 then
			return
		end
		local name, _, now = BodyAnimController.localCut()
		if began and (name ~= move or now ~= began) then
			return -- something else was begun, or he fell
		end
		local eyes = camera.CFrame
		if meantForSomebody(eyes, character) then
			return
		end
		local stone = cfg.Stone
		local hit = Struck.cast(eyes.Position, eyes.LookVector, stone.Reach, stone.Thick, character)
		local row = hit and stone[hit.kind]
		if not (hit and row) then
			return
		end
		ring(hit, move, eyes, { character })
		if row.Back then
			if not BodyAnimController.rebound() then
				BodyAnimController.stop(0.08) -- (a weapon without a blade is not thrown back: it only stops)
			end
		elseif row.Stop then
			BodyAnimController.stop(row.Stop)
		end
		ViewController.jolt(row.Pitch, row.Roll * BodyAnimController.cutSide())
		if row.Rumble then
			Rumble.play(row.Rumble)
		end
	end)
end

-- Somebody else's blade has met the place (the server says where): the same, when THEIR edge gets there on this screen.
local function onSwing(payload: any)
	if typeof(payload) ~= "table" or payload.kind ~= "MeleeSwing" or typeof(payload.stone) ~= "table" then
		return
	end
	local stone = payload.stone
	if typeof(stone.at) ~= "Vector3" or typeof(stone.normal) ~= "Vector3" or typeof(stone.kind) ~= "string" then
		return
	end
	local userId = tonumber(string.match(tostring(payload.attackerId), "^player_(%-?%d+)$"))
	local who = userId and Players:GetPlayerByUserId(userId)
	local character = who and who ~= player and who.Character
	if not character or farFrom(stone.at) > cfg.Stone.Far then
		return
	end
	task.wait() -- (the picture of their cut begins with this same piece of news)
	local move, wait = BodyAnimController.contactOf(character)
	if wait > 0 then
		task.wait(wait)
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local row = cfg.Stone[stone.kind]
	if not (row and root and root:IsA("BasePart")) then
		return
	end
	ring({ at = stone.at, normal = stone.normal, kind = stone.kind, flat = stone.flat == true }, move, root.CFrame, { character })
	if row.Back then
		BodyAnimController.rebound(character)
	end
end

--==========================================================================
-- You, struck
--==========================================================================
local red: ScreenEdges.Layer? = nil
local wounds: { Senses.Wound } = {}
local life = 1 -- how much of a full life is left (0 for the dead: they feel nothing)
local lowNow = 0 -- how near the end, eased
local breath = 0 -- where in its beat the faint red is, 0..1
local shown = false

local function stepEdges(dt: number)
	local layer = red
	if not layer then
		return
	end
	local h = cfg.Hurt
	local want = if player:GetAttribute("Caught") then 0 else Senses.low(life, h.Low.From)
	lowNow += (want - lowNow) * (1 - math.exp(-dt * 3))
	if #wounds == 0 and lowNow < 0.005 and want == 0 then
		if shown then
			shown = false
			layer.all(0)
		end
		return
	end
	shown = true
	local top, right, bottom, left = Senses.edges(wounds, os.clock(), h.Edge)
	-- little life left: faint, all round, and it breathes
	local faint = 0
	if lowNow >= 0.005 then
		faint = (h.Low.Faint + (h.Low.Full - h.Low.Faint) * lowNow) * math.min(1, lowNow * 8)
		if not ScreenEdges.still() then
			breath = (breath + dt * Senses.rate(lowNow, h.Low.Rate[1], h.Low.Rate[2]) / 60) % 1
			faint *= 1 - h.Low.Breath * (0.5 - 0.5 * math.cos(2 * math.pi * breath))
		end
	end
	layer.set(math.max(top, faint), math.max(right, faint), math.max(bottom, faint), math.max(left, faint))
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
	local side = if from then camera.CFrame:VectorToObjectSpace(from - root.Position) else nil
	side = side and Vector3.new(side.X, 0, side.Z)
	local d = if side and side.Magnitude > 0.01 then side.Unit else Vector3.new(math.random() - 0.5, 0, -1).Unit
	ViewController.jolt(-h.Pitch * much * d.Z, h.Roll * much * (if math.abs(d.X) > 0.25 then d.X else (if math.random() < 0.5 then 0.4 else -0.4)))
	ViewController.kick(-d * h.Push * much, 0.09)
	Rumble.play("hurt", math.clamp(0.45 + share * 2, 0.5, 1))
	if #wounds >= 8 then
		table.remove(wounds, 1)
	end
	table.insert(wounds, Senses.wound(os.clock(), share, side, h.Edge))
end

local function follow(character: Model)
	table.clear(wounds)
	life = 1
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
		if player.Character ~= character then
			return
		end
		life = math.clamp(now / math.max(1, humanoid.MaxHealth), 0, 1)
		if life <= 0 then
			table.clear(wounds)
		end
		local lost = (last - now) / math.max(1, humanoid.MaxHealth)
		last = now
		task.wait() -- (the news of the shield comes with the same frame, in no fixed order)
		if os.clock() - onShield < 0.25 then
			return
		end
		if lost >= cfg.Hurt.Least then
			if life > 0 then
				hurt(character, lost)
			end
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
	if not (hips and hips:IsA("BasePart")) or farFrom(hips.Position) > cfg.Burst.Far then
		return
	end
	AudioController.at("Fall", hips)
	local b = take(OLD_DUST, OLD_CLOTH)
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
	red = ScreenEdges.layer("Hurt", cfg.Hurt.Edge.Color, cfg.Hurt.Edge.Depth)
	RunService.RenderStepped:Connect(stepEdges)
	ZombieAnimController.onFell = fell
	BodyAnimController.onFell = fell -- a player going down is the same weight on the same ground
	BodyAnimController.onLocalSwing(onOwnCut)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(onSwing)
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
