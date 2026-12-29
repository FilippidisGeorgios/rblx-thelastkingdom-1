--!strict
--[[
	FolkController
	The people of the lobby, on this player's screen: everybody tagged TLK_Folk (stood there by tools/PlacePeople, the Veteran
	by Server/Hub/NpcService) is moved here, every frame, by Shared/Anim/FolkMotion. Nothing of it goes over the network.

	  WHO THEY LOOK AT   the nearest player within configs/LobbyPeople LookRange
	  WHAT THEY SAY      one line over the head when THIS player comes near, not again for a while; the next time, the next line
	  THE SMITH          his hammer rings and throws sparks where it lands
	  THE VETERAN        speaks with his hands while his words are on this player's screen

	Far away they are moved less often, and beyond FAR not at all. There are none of them in the Forgotten Lands.

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.FolkController
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local Config = require(ReplicatedStorage.Shared.Config)
local FolkMotion = require(ReplicatedStorage.Shared.Anim.FolkMotion)
local PoseStep = require(ReplicatedStorage.Shared.Anim.PoseStep)
local AudioController = require(script.Parent.AudioController)
local DialogueUI = require(Client.UI.DialogueUI)
local Theme = require(Client.UI.Theme)

local FolkController = {}

FolkController.Name = "FolkController"

local TAG = "TLK_Folk"
local NEAR, MID, FAR = 45, 95, 190

type Body = {
	model: Model,
	number: number,
	rig: ClipPlayer.Rig?,
	folk: FolkMotion.Folk?,
	pose: { [string]: CFrame },
	nextTry: number,
	waited: number,
	says: { string }?,
	line: number,
	quietUntil: number,
	anvil: BasePart?,
}

local bodies: { [Model]: Body } = {}
local cfg: any = nil
local player = Players.LocalPlayer
local frame = 0

--==========================================================================
-- What they say
--==========================================================================
local function speak(body: Body)
	local says = body.says
	local head = body.model:FindFirstChild("Head")
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not (says and #says > 0 and head and head:IsA("BasePart") and gui) then
		return
	end
	body.line = body.line % #says + 1
	body.quietUntil = os.clock() + cfg.SpeakAgain
	local board = Instance.new("BillboardGui")
	board.Name = "FolkLine"
	board.Adornee = head
	board.Size = UDim2.fromOffset(330, 74)
	board.StudsOffsetWorldSpace = Vector3.new(0, 1.35, 0)
	board.SizeOffset = Vector2.new(0, 0.5)
	board.MaxDistance = 30
	board.LightInfluence = 0
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.AutoLocalize = true
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	Theme.applyFont(label, "Body")
	label.TextSize = 18
	label.TextWrapped = true
	label.TextYAlignment = Enum.TextYAlignment.Bottom
	label.TextColor3 = Theme.Color.White
	label.TextTransparency = 1
	label.Text = says[body.line]
	label.Parent = board
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.Color.Shadow
	edge.Thickness = 1.6
	edge.Transparency = 1
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	edge.Parent = label
	board.Parent = gui
	local into = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(label, into, { TextTransparency = 0 }):Play()
	TweenService:Create(edge, into, { Transparency = 0.25 }):Play()
	task.delay(cfg.SpeakSeconds, function()
		local out = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(label, out, { TextTransparency = 1 }):Play()
		TweenService:Create(edge, out, { Transparency = 1 }):Play()
		task.wait(0.9)
		board:Destroy()
	end)
end

--==========================================================================
-- The hammer on the iron
--==========================================================================
local sparks: ParticleEmitter? = nil
local flash: PointLight? = nil

local function blow(body: Body, folk: FolkMotion.Folk, root: BasePart, away: number)
	local anvil = body.anvil
	if not anvil or not anvil.Parent then
		local made = Instance.new("Part")
		made.Name = "SmithSpark"
		made.Size = Vector3.new(0.2, 0.2, 0.2)
		made.Transparency = 1
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
		made.Position = root.CFrame:PointToWorldSpace(folk.spot) + Vector3.new(0, 0.12, 0)
		made.Parent = Workspace
		local e = Instance.new("ParticleEmitter")
		e.Rate = 0
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 160)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 160, 62)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 44, 14)),
		})
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Brightness = 3
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(1, 0.02) })
		e.Squash = NumberSequence.new(1.4)
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Lifetime = NumberRange.new(0.22, 0.6)
		e.Speed = NumberRange.new(5, 13)
		e.SpreadAngle = Vector2.new(75, 75)
		e.Acceleration = Vector3.new(0, -34, 0)
		e.Parent = made
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 170, 84)
		l.Range = 7
		l.Brightness = 0
		l.Shadows = false
		l.Parent = made
		sparks, flash = e, l
		body.anvil = made
		anvil = made
	end
	AudioController.at("SmithBlow", anvil :: BasePart, 0.85 + math.random() * 0.3)
	if away < MID and sparks and flash then
		sparks:Emit(math.random(5, 11))
		flash.Brightness = 1.1
		TweenService:Create(flash, TweenInfo.new(0.16), { Brightness = 0 }):Play()
	end
end

--==========================================================================
-- Every frame
--==========================================================================
local function headOf(who: Player): BasePart?
	local character = who.Character
	local head = character and character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head else nil
end

local function nearest(at: Vector3): BasePart?
	local best: BasePart?, least = nil, cfg.LookRange
	for _, who in Players:GetPlayers() do
		local head = headOf(who)
		if head then
			local d = (head.Position - at).Magnitude
			if d < least then
				best, least = head, d
			end
		end
	end
	return best
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	frame += 1
	local eye = camera.CFrame
	local now = os.clock()
	local mine = headOf(player)
	for model, body in bodies do
		body.waited += dt
		local root = model:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			continue
		end
		local to = root.Position - eye.Position
		local away = to.Magnitude
		if away > FAR then
			body.waited = 0
			continue
		end
		-- behind the player's back only the smith's hammer has to go on
		local behind = away > 12 and to:Dot(eye.LookVector) < 0
		local every = if behind then 6 elseif away > MID then 4 elseif away > NEAR then 2 else 1
		if (frame + body.number) % every ~= 0 then
			continue
		end
		local rig = body.rig
		if not rig or not ClipPlayer.alive(rig) then
			body.rig, body.folk = nil, nil
			if now < body.nextTry then
				continue
			end
			body.nextTry = now + 0.5
			rig = ClipPlayer.rig(model)
			if not rig or not rig.complete then
				continue
			end
			body.rig = rig
			body.folk = FolkMotion.new(model, rig, body.number * 1.37)
			if body.folk then
				FolkMotion.settle(body.folk, rig, body.pose, root.CFrame)
			end
		end
		local folk = body.folk
		if not (folk and rig) then
			continue
		end
		if folk.work == "tell" or folk.work == "fallen" then
			local talking = DialogueUI.isOpen() and mine ~= nil and (mine.Position - root.Position).Magnitude < 24
			if model:GetAttribute("Talking") ~= talking then
				model:SetAttribute("Talking", talking) -- (this player's own copy)
			end
		end
		local listener = nearest(root.Position)
		-- (a slow picture must not step over the moment the hammer lands: it is told in small steps)
		local left = math.min(body.waited, 0.25)
		body.waited = 0
		local struck = false
		while left > 1e-4 do
			local part = math.min(left, 0.05)
			left -= part
			table.clear(body.pose)
			FolkMotion.compose(folk, rig, body.pose, part, root.CFrame, if listener then listener.Position else nil)
			struck = struck or folk.struck
		end
		ClipPlayer.write(rig, body.pose)
		if struck then
			blow(body, folk, root, away)
		end
		if body.says and mine and now > body.quietUntil and (mine.Position - root.Position).Magnitude < cfg.SpeakRange and folk.hail > 0.9 and folk.hail < 5 then
			speak(body)
		end
	end
end

local function added(instance: Instance)
	if not instance:IsA("Model") or bodies[instance] then
		return
	end
	local number = instance:GetAttribute("Number")
	local says: { string }? = nil
	for _, person in cfg.People do
		if person.Name == instance.Name then
			says = person.Says
		end
	end
	bodies[instance] = {
		model = instance,
		number = if typeof(number) == "number" then number else 17,
		rig = nil,
		folk = nil,
		pose = {},
		nextTry = 0,
		waited = 0,
		says = says,
		line = math.random(0, 2),
		quietUntil = 0,
		anvil = nil,
	}
end

function FolkController.Init()
	cfg = Config.get("LobbyPeople")
end

function FolkController.Start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(added)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(instance)
		bodies[instance :: any] = nil
	end)
	for _, instance in CollectionService:GetTagged(TAG) do
		added(instance)
	end
	-- nobody of this trade in the Forgotten Lands: nothing runs until one is seen
	if next(bodies) == nil then
		local first: RBXScriptConnection
		first = CollectionService:GetInstanceAddedSignal(TAG):Connect(function()
			first:Disconnect()
			PoseStep.connect(step)
		end)
	else
		PoseStep.connect(step)
	end
end

-- (kept for tools that want to see one of them at a chosen moment)
function FolkController.count(): number
	local n = 0
	for _ in bodies do
		n += 1
	end
	return n
end

return FolkController
