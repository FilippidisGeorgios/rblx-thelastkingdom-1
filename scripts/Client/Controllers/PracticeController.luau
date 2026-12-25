--!strict
--[[
	PracticeController
	The client half of the practice yard (Server/Hub/PracticeService): it turns a click into "I use what I hold", and
	draws what comes of it on this player's own screen: the straw man rocking on his stake, the straw that flies, a
	crossbow's bolt on its way and standing where it struck.

	  WHAT THE RACK SAYS   "Take" on a weapon that hangs there, "Put back" on the empty place of the one you hold, nothing
	                       on the empty place of somebody else's.
	  A BLOW   your own arm moves at once (BodyAnimController.playLocalSwing). The straw man moves when the edge GETS to
	           him (`blowDelay`), and your arm stops in him for a moment, as it does in the Forgotten Lands.
	  A BOLT   flies from the bow to where the server says it struck.

	Fighting in the Forgotten Lands is CombatController's; this stands down there, as that one does here.

	Place: client; there is a practice yard only in the Kingdom Hub.

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.PracticeController
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(ReplicatedStorage.Shared.Net)
local AudioController = require(script.Parent.AudioController)
local BodyAnimController = require(script.Parent.BodyAnimController)
local ViewController = require(script.Parent.ViewController)
local IconButton = require(Client.UI.IconButton)

local PracticeController = {}

PracticeController.Name = "PracticeController"

local player = Players.LocalPlayer
local cfg: any = nil

--==========================================================================
-- The straw men
--==========================================================================
type Piece = { part: BasePart, rest: CFrame }
type Man = {
	model: Model,
	base: CFrame, -- where his stake goes into the ground
	pieces: { Piece },
	tilt: Vector3, -- radians over, as a flat vector the way he leans
	speed: Vector3,
	turn: number,
	turnSpeed: number,
}

local men: { [Model]: Man } = {}
local moving: { [Man]: boolean } = {}
local loop: RBXScriptConnection? = nil

local function manOf(model: Model): Man
	local man = men[model]
	if man then
		return man
	end
	local base = CFrame.new(model:GetPivot().Position)
	local made: Man = { model = model, base = base, pieces = {}, tilt = Vector3.zero, speed = Vector3.zero, turn = 0, turnSpeed = 0 }
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(made.pieces, { part = d, rest = base:ToObjectSpace(d.CFrame) })
		end
	end
	men[model] = made
	return made
end

local function frameOf(man: Man): CFrame
	local angle = man.tilt.Magnitude
	local lean = if angle > 1e-4 then CFrame.fromAxisAngle(Vector3.yAxis:Cross(man.tilt.Unit), angle) else CFrame.new()
	return man.base * lean * CFrame.Angles(0, man.turn, 0)
end

local function draw(man: Man)
	local frame = frameOf(man)
	for i = #man.pieces, 1, -1 do
		local p = man.pieces[i]
		if p.part.Parent then
			p.part.CFrame = frame * p.rest
		else
			table.remove(man.pieces, i)
		end
	end
end

local function step(dt: number)
	local s = cfg.Straw
	dt = math.min(dt, 1 / 20)
	for man in moving do
		if not man.model.Parent then
			moving[man] = nil
			men[man.model] = nil
			continue
		end
		-- a stake in the earth: it springs back, over and past, and is still
		local pull = s.Stiff * s.Stiff
		local drag = 2 * s.Slack * s.Stiff
		man.speed += (man.tilt * -pull - man.speed * drag) * dt
		man.tilt += man.speed * dt
		man.turnSpeed += (man.turn * -pull * 0.6 - man.turnSpeed * drag * 1.4) * dt
		man.turn += man.turnSpeed * dt
		local most = math.rad(s.Most)
		if man.tilt.Magnitude > most then
			man.tilt = man.tilt.Unit * most
		end
		if man.tilt.Magnitude < 0.0015 and man.speed.Magnitude < 0.02 and math.abs(man.turnSpeed) < 0.02 then
			man.tilt, man.speed, man.turn, man.turnSpeed = Vector3.zero, Vector3.zero, 0, 0
			moving[man] = nil
		end
		draw(man)
	end
	if next(moving) == nil and loop then
		loop:Disconnect()
		loop = nil
	end
end

local function shove(man: Man, way: Vector3, at: Vector3, weight: number)
	local s = cfg.Straw
	-- a blow high on him moves him more than one at his knees; one off his middle turns him
	local high = math.clamp((at.Y - man.base.Y) / 5, 0.45, 1.25)
	man.speed += way * s.Shove * weight * high
	local side = (at - man.base.Position):Cross(way).Y
	man.turnSpeed += (math.clamp(side, -1, 1) + (math.random() - 0.5) * 0.8) * s.Twist * weight
	moving[man] = true
	if not loop then
		loop = RunService.RenderStepped:Connect(step)
	end
end

--==========================================================================
-- The straw that flies
--==========================================================================
type Burst = { at: Attachment, chaff: ParticleEmitter, stalks: ParticleEmitter }
local bursts: { Burst } = {}
local nextBurst = 0

local function build()
	local holder = Instance.new("Part")
	holder.Name = "TLK_Straw"
	holder.Anchored = true
	holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(0, 0, 0)
	holder.Parent = Workspace
	for i = 1, 4 do
		local at = Instance.new("Attachment")
		at.Name = "Burst" .. i
		at.Parent = holder
		local function emitter(set: { [string]: any }): ParticleEmitter
			local e = Instance.new("ParticleEmitter")
			e.Enabled = false
			e.EmissionDirection = Enum.NormalId.Front
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.LightEmission = 0
			e.LightInfluence = 1
			for k, v in set do
				(e :: any)[k] = v
			end
			e.Parent = at
			return e
		end
		bursts[i] = {
			at = at,
			chaff = emitter({
				Color = ColorSequence.new(Color3.fromRGB(186, 158, 104)),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1.5) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.4, 0.9),
				Speed = NumberRange.new(2, 6),
				SpreadAngle = Vector2.new(40, 40),
				Drag = 4,
				Rotation = NumberRange.new(0, 360),
			}),
			stalks = emitter({
				Color = ColorSequence.new(Color3.fromRGB(214, 180, 104), Color3.fromRGB(160, 128, 70)),
				-- long and thin: a stalk
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1, 0.04), NumberSequenceKeypoint.new(1, 0.08, 0.03) }),
				Squash = NumberSequence.new(1.6),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.6, 1.3),
				Speed = NumberRange.new(4, 12),
				SpreadAngle = Vector2.new(55, 55),
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-320, 320),
				Acceleration = Vector3.new(0, -22, 0),
				Drag = 1.6,
			}),
		}
	end
end

local function fly(at: Vector3, way: Vector3, weight: number)
	nextBurst = nextBurst % #bursts + 1
	local b = bursts[nextBurst]
	-- it comes off the side the blow went in at, and over the top
	b.at.WorldCFrame = CFrame.lookAt(at, at - way * 0.6 + Vector3.new(0, 0.5, 0))
	b.chaff:Emit(math.floor(5 * weight + 0.5))
	b.stalks:Emit(math.floor(15 * weight + 0.5))
end

--==========================================================================
-- A bolt
--==========================================================================
local boltForm: Model? = nil
local stood: { Model } = {}

local function bolt(): Model
	local form = boltForm
	if not form then
		local made = Instance.new("Model")
		made.Name = "Bolt"
		-- its own -Z is the way it flies, its point at the origin
		local function piece(name: string, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material, shape: Enum.PartType?)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.CFrame = cf
			p.Color = colour
			p.Material = material
			if shape then
				p.Shape = shape
			end
			p.Anchored = true
			p.CastShadow = false
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			p.Parent = made
			return p
		end
		local along = CFrame.Angles(0, math.rad(90), 0) -- a cylinder lies along X
		made.PrimaryPart = piece("Shaft", Vector3.new(1.35, 0.08, 0.08), CFrame.new(0, 0, 0.75) * along, Color3.fromRGB(112, 84, 54), Enum.Material.Wood, Enum.PartType.Cylinder)
		piece("Head", Vector3.new(0.26, 0.13, 0.13), CFrame.new(0, 0, 0.1) * along, Color3.fromRGB(92, 92, 96), Enum.Material.Metal, Enum.PartType.Cylinder)
		for _, turn in { 0, 90 } do
			piece("Vane", Vector3.new(0.26, 0.02, 0.34), CFrame.new(0, 0, 1.2) * CFrame.Angles(0, 0, math.rad(turn)), Color3.fromRGB(196, 186, 164), Enum.Material.Fabric)
		end
		made.WorldPivot = CFrame.new()
		boltForm = made
		form = made
	end
	return (form :: Model):Clone()
end

local function loose(data: any)
	local from: Vector3, to: Vector3, way: Vector3 = data.from, data.to, data.way
	local who = Players:GetPlayerByUserId(data.by)
	local character = who and who.Character
	local bow = character and character:FindFirstChildWhichIsA("Model") and character:FindFirstChild("Weapon_footman_spear")
	local stock = bow and bow:FindFirstChild("Blade")
	local at = from
	if stock and stock:IsA("BasePart") then
		at = stock.Position + way * 1.2
		AudioController.at("CrossbowLoose", stock)
	end
	local model = bolt()
	local long = math.max(0.02, (to - at).Magnitude / cfg.Bolt.Speed)
	local heading = CFrame.lookAlong(Vector3.zero, (to - at).Magnitude > 0.5 and (to - at).Unit or way)
	model:PivotTo(CFrame.new(at) * heading)
	model.Parent = Workspace
	local began = os.clock()
	while true do
		RunService.RenderStepped:Wait()
		local k = (os.clock() - began) / long
		if k >= 1 then
			break
		end
		model:PivotTo(CFrame.new(at:Lerp(to, k)) * heading)
	end
	if data.stuck ~= true then
		model:Destroy()
		return
	end
	-- a little way in, and it stands there quivering
	local home = CFrame.new(to + heading.LookVector * 0.3) * heading
	model:PivotTo(home)
	local shaft = model.PrimaryPart
	if shaft then
		AudioController.at(if data.man then "StrawHit" else "BoltHit", shaft)
	end
	table.insert(stood, model)
	if #stood > cfg.Bolt.Most then
		local oldest = table.remove(stood, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	if typeof(data.man) == "Instance" and data.man:IsA("Model") then
		local man = manOf(data.man)
		local frame = frameOf(man)
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				table.insert(man.pieces, { part = p, rest = frame:ToObjectSpace(p.CFrame) })
			end
		end
		shove(man, Vector3.new(way.X, 0, way.Z).Unit, to, data.weight * 0.6)
		fly(to, way, 0.6)
	else
		task.spawn(function()
			local start = os.clock()
			while model.Parent do
				local t = os.clock() - start
				if t > 0.5 then
					model:PivotTo(home)
					break
				end
				model:PivotTo(home * CFrame.Angles(math.rad(3.4 * math.exp(-t / 0.13) * math.sin(t * 95)), 0, 0))
				RunService.RenderStepped:Wait()
			end
		end)
	end
	task.delay(cfg.Bolt.Stays, function()
		local i = table.find(stood, model)
		if i then
			table.remove(stood, i)
		end
		model:Destroy()
	end)
end

--==========================================================================
-- A blow that got there
--==========================================================================
local function struck(data: any)
	local model = data.man
	if typeof(model) ~= "Instance" or not model:IsA("Model") or typeof(data.at) ~= "Vector3" or typeof(data.way) ~= "Vector3" then
		return
	end
	model:SetAttribute("HitBy", data.by) -- (on this screen only: `blowDelay` asks who struck)
	local wait = BodyAnimController.blowDelay(model)
	if wait > 0 then
		task.wait(wait)
	end
	if not model.Parent then
		return
	end
	local weight = tonumber(data.weight) or 1
	local man = manOf(model)
	shove(man, data.way, data.at, weight)
	fly(data.at, data.way, weight)
	local chest = man.pieces[1]
	if chest then
		AudioController.at("StrawHit", chest.part, math.clamp(0.7 + weight * 0.25, 0.7, 1.2))
	end
	if data.by == player.UserId then
		BodyAnimController.stop(0.045 * weight)
		ViewController.jolt(-0.7 * weight, 0.9 * weight * BodyAnimController.cutSide())
	end
end

--==========================================================================
-- What the racks say
--==========================================================================
local function watchRacks()
	local lobby = Workspace:WaitForChild("Lobby", 30)
	local folder = lobby and lobby:WaitForChild(cfg.Racks.Folder, 30)
	if not folder then
		return
	end
	local function weapon(model: Instance)
		if not (model:IsA("Model") and cfg.Weapons[model.Name]) then
			return
		end
		local part = model:WaitForChild(cfg.Racks.Part, 20)
		local prompt = part and part:WaitForChild("ProximityPrompt", 20)
		if not (prompt and prompt:IsA("ProximityPrompt")) then
			return
		end
		local function say()
			local by = model:GetAttribute("Holder")
			prompt.Enabled = by == nil or by == player.UserId
			prompt.ActionText = if by == player.UserId then "Put back" else "Take"
		end
		model:GetAttributeChangedSignal("Holder"):Connect(say)
		say()
	end
	local function rack(thing: Instance)
		if thing.Name ~= cfg.Racks.Name then
			return
		end
		thing.ChildAdded:Connect(function(c)
			task.spawn(weapon, c)
		end)
		for _, c in thing:GetChildren() do
			task.spawn(weapon, c)
		end
	end
	folder.ChildAdded:Connect(rack)
	for _, thing in folder:GetChildren() do
		rack(thing)
	end
end

--==========================================================================
function PracticeController.Init() end

function PracticeController.Start()
	if game.PlaceId == Constants.PlaceIds.ForgottenLands or not Workspace:FindFirstChild("Lobby") and not Workspace:WaitForChild("Lobby", 5) then
		return
	end
	cfg = Config.get("Practice")
	build()
	task.spawn(watchRacks)

	CollectionService:GetInstanceRemovedSignal(cfg.StrawTag):Connect(function(m: Instance)
		-- (streamed out: when he comes again he stands straight)
		local man = men[m :: Model]
		if man then
			moving[man] = nil
			men[m :: Model] = nil
		end
	end)

	Net.getEvent("PracticeEvent").OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.kind == "hit" then
			struck(data)
		elseif data.kind == "bolt" and typeof(data.from) == "Vector3" and typeof(data.to) == "Vector3" and typeof(data.way) == "Vector3" then
			loose(data)
		end
	end)

	local request = Net.getEvent("RequestPractice")
	local last = -math.huge
	local function use()
		local name = player:GetAttribute("Practice")
		local def = typeof(name) == "string" and cfg.Weapons[name]
		local camera = Workspace.CurrentCamera
		if not def or not camera or ViewController.isFree() or camera.CameraType ~= Enum.CameraType.Custom then
			return
		end
		local now = os.clock()
		if now - last < def.Gap then
			return
		end
		last = now
		request:FireServer("use", camera.CFrame.LookVector)
		if def.Shoots then
			ViewController.jolt(1.5, 0.3)
			ViewController.kick(-camera.CFrame.LookVector * 0.09, 0.07)
		else
			BodyAnimController.playLocalSwing()
		end
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			use()
		elseif input.KeyCode == Enum.KeyCode.One and player:GetAttribute("Practice") ~= nil then
			request:FireServer("back")
		end
	end)

	-- a phone: one button that strikes, there while something is in the hand
	if UserInputService.TouchEnabled then
		local gui = Instance.new("ScreenGui")
		gui.Name = "PracticeButton"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 6
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Parent = player:WaitForChild("PlayerGui")
		local handle = IconButton.create({
			Name = "Attack",
			Parent = gui,
			Icon = "sword",
			IconSize = 34,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -214, 1, -214),
			Size = UDim2.fromOffset(62, 62),
		})
		handle.button.MouseButton1Down:Connect(use)
		local function show()
			gui.Enabled = player:GetAttribute("Practice") ~= nil
		end
		player:GetAttributeChangedSignal("Practice"):Connect(show)
		show()
	end
end

return PracticeController
