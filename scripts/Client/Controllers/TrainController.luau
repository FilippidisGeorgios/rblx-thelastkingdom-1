--!strict
--[[
	TrainController
	The client half of the departure train. It owns nothing: the server decides who
	is standing at the platform, who is aboard and when the train leaves. This
	controller mounts the DepartureUI, relays the player's two intents (call/join a
	party, leave it) and renders whatever state arrives.

	It only comes alive in the Kingdom Hub — the same Client tree boots in both
	places, so it checks the PlaceId and stands down in the Forgotten Lands.

	Place: client (Kingdom Hub only in practice). Phase: Hub Systems.

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.TrainController
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script:FindFirstAncestor("Client")
local DepartureUI = require(Client.UI.DepartureUI)
local TeleportScreenController = require(Client.Controllers.TeleportScreenController)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local log = Logger.new("TrainController")

local TrainController = {}

TrainController.Name = "TrainController"

local brand: any = nil

local boardRequest: RemoteEvent
local leaveRequest: RemoteEvent
local departRequest: RemoteEvent

-- Guards the "create a party" offer: it stands for a fixed window, then folds
-- away so an abandoned panel never sits on screen forever.
local windowToken = 0

local function closeWindow()
	windowToken += 1
end

-- `stay`: when the seconds are out the face stays as it is (the server says what comes next)
local function startWindow(seconds: number, stay: boolean?)
	closeWindow()
	local token = windowToken
	task.spawn(function()
		local remaining = math.ceil(seconds)
		while remaining > 0 and token == windowToken do
			DepartureUI.setWindow(remaining)
			task.wait(1)
			remaining -= 1
		end
		if token == windowToken and not stay then
			DepartureUI.setFace("hidden")
		end
	end)
end

--[[
	A train is leaving: white steam bursts from under the wagon along its whole length, rises past the linen and thins out.
	It is drawn here, on every screen, and it is what hides the moment the travellers are gone (Server/Hub/TrainService).
]]
local function steam(at: Vector3, wide: number)
	local spot = Instance.new("Part")
	spot.Name = "DepartureSteam"
	spot.Size = Vector3.new(math.clamp(wide, 6, 40), 0.4, 9)
	spot.CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0))
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.CanTouch = false
	spot.Transparency = 1
	spot.Parent = workspace

	-- thick and low first, then a slower cloud that climbs through it
	local looks = {
		{ size = 7, grow = 15, life = NumberRange.new(1.1, 1.9), speed = NumberRange.new(5, 12), rate = 90, solid = 0.16, tint = 226, burst = 70 },
		{ size = 10, grow = 22, life = NumberRange.new(2, 3.4), speed = NumberRange.new(8, 17), rate = 34, solid = 0.42, tint = 196, burst = 26 },
	}
	for _, look in looks do
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(look.tint, look.tint, look.tint + 6))
		e.LightInfluence = 0.75
		e.LightEmission = 0.06
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, look.size),
			NumberSequenceKeypoint.new(1, look.grow),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.12, look.solid),
			NumberSequenceKeypoint.new(0.55, look.solid + 0.22),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = look.life
		e.Speed = look.speed
		e.SpreadAngle = Vector2.new(48, 48)
		e.Drag = 1.6
		e.Acceleration = Vector3.new(1.5, 2.2, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-26, 26)
		e.Rate = look.rate
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		e.Parent = spot
		e:Emit(look.burst)
		task.delay(0.9, function()
			e.Enabled = false
		end)
	end
	Debris:AddItem(spot, 6)
end

function TrainController.Init()
	brand = Config.get("Hub").Brand
end

function TrainController.Start()
	-- Hub only. In the Forgotten Lands there is no platform to stand on.
	if game.PlaceId ~= 0 and game.PlaceId ~= Constants.PlaceIds.KingdomHub then
		log:info("standing down: not the Kingdom Hub")
		return
	end

	local trainEvent = Net.getEvent("TrainEvent")
	boardRequest = Net.getEvent("RequestTrainBoard")
	leaveRequest = Net.getEvent("RequestTrainLeave")
	departRequest = Net.getEvent("RequestTrainDepart")

	DepartureUI.mount({
		onCreate = function(size, hard, startAt)
			closeWindow()
			boardRequest:FireServer(size, hard, startAt)
		end,
		onJoin = function()
			closeWindow()
			boardRequest:FireServer()
		end,
		onLeave = function()
			leaveRequest:FireServer()
		end,
		onDepartNow = function()
			departRequest:FireServer()
		end,
	}, brand)

	trainEvent.OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		local kind = payload.kind

		if kind == "prompt" then
			local mode = payload.mode
			DepartureUI.setYourLevel(payload.yourLevel)
			DepartureUI.setFar(tonumber(payload.far) or 0)
			if mode == "create" then
				DepartureUI.setFace("create")
				startWindow(tonumber(payload.windowSeconds) or 20)
			elseif mode == "join" then
				closeWindow()
				DepartureUI.setFace("join")
			elseif mode == "wait" then
				-- somebody else has this wagon's window: one line says who, and for how long still
				DepartureUI.setFace("wait")
				DepartureUI.setWaiting(tostring(payload.who or "Somebody"))
				startWindow(tonumber(payload.windowSeconds) or 20, true)
			else
				-- "full": the billboard already says so; no dead panel.
				closeWindow()
				DepartureUI.setFace("hidden")
			end
		elseif kind == "aboard" then
			closeWindow()
			DepartureUI.setNotice(nil)
			DepartureUI.setFace("aboard")
		elseif kind == "left" or kind == "dismiss" then
			closeWindow()
			DepartureUI.setFace("hidden")
		elseif kind == "departing" then
			-- the train goes now, whatever the connection does: this screen is dark before the steam has settled
			closeWindow()
			DepartureUI.setFace("hidden")
			TeleportScreenController.raise()
		elseif kind == "steam" then
			if typeof(payload.at) == "Vector3" then
				steam(payload.at, tonumber(payload.wide) or 22)
			end
		elseif kind == "failed" then
			TeleportScreenController.lower()
			-- The teleport did not happen. Say so plainly: silence here reads as
			-- the game being broken.
			DepartureUI.setNotice(
				if payload.retrying
					then "The train could not leave. Trying again…"
					else "Departure failed. Please try again."
			)
			if not payload.retrying then
				DepartureUI.setFace("hidden")
			end
		elseif kind == "denied" then
			DepartureUI.setNotice("That wagon is full.")
		elseif kind == "status" then
			DepartureUI.setStatus(payload)
		end
	end)

	log:info("ready")
end

return TrainController
