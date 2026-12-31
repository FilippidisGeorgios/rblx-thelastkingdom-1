--!strict
--[[
	RideController (2026-12-31)
	The ride out of the Great Pit, on THIS player's screen (docs/systems/GreatPit.md §The way out): who sits in the miners' cart goes with
	it, and what you see from your own seat.

	  * everybody who has a seat (`Rides` on the character, Server/World/Trial/Pit) is carried at every picture to where the cart is at
	    that moment, by this screen itself. (The server's own copy follows ten times a second, for whoever asks where they are.)
	  * your eyes turn with the cart, lean with it in its bends, and go down behind its boards when you crouch; you look about as you like;
	  * DUCK. a second before something comes over the rails; the wind of it as it goes by; the blow, for whoever sat upright;
	  * the wind, the sparks of the wheels.

	How one sits: the scene pose "ride" (Shared/Anim/PlayerMoveAnims; ducked: "duck").

	Place: client, both places (nobody rides in the lobby). Folder: Client/Controllers, booted by the Loader. Numbers: configs/Pit.Ride.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local AudioController = require(script.Parent.AudioController)
local ViewController = require(script.Parent.ViewController)
local BigWord = require(Client.UI.BigWord)
local Rumble = require(Client.UI.Rumble)

local Net = require(ReplicatedStorage.Shared.Net)
local PitFx = require(ReplicatedStorage.Shared.World.PitFx)
local PitMoves = require(ReplicatedStorage.Shared.World.PitMoves)
local PitSight = require(ReplicatedStorage.Shared.World.PitSight)

local RideController = {}

RideController.Name = "RideController"

local STEP = "TLK_Ride"
local UP, DOWN = 1.72, -0.72 -- the eyes, from the middle of a body that sits; and of one that ducks
local DUCKS = 13 -- how fast they go down
local WARNS = 1.15 -- seconds before it comes
local WIDENS = 9 -- degrees the view opens at full speed
local FULL = 34 -- studs a second

local player = Players.LocalPlayer

local yawWas: number? = nil
local eyes = UP
local wind: Sound? = nil
local sparks: { PitFx.Sparks } = {}
local sparksOn: BasePart? = nil
local warned: { [number]: number } = {} -- by the beat: the ride it was said for
local passed: { [number]: number } = {}
local bump, bumpV = 0, 0

local function yawOf(c: CFrame): number
	local v = c.LookVector
	return math.atan2(-v.X, -v.Z)
end

local function windAt(share: number)
	local s = wind
	if share < 0.02 then
		if s then
			wind = nil
			s:Destroy()
		end
		return
	end
	local spec = PitSight.numbers().P.Sounds.Wind
	if not s then
		local made = Instance.new("Sound")
		made.Name = "TLK_RideWind"
		made.SoundId = spec.Id
		made.Looped = true
		made.Volume = 0
		local group = SoundService:FindFirstChild("TLK_Effects")
		if group and group:IsA("SoundGroup") then
			made.SoundGroup = group
		end
		made.Parent = SoundService
		made:Play()
		wind = made
		s = made
	end
	local it = s :: Sound
	it.Volume = spec.Volume * share * share
	it.PlaybackSpeed = spec.Speed * (0.75 + 0.5 * share)
end

local function noSparks()
	for _, s in sparks do
		s.gone()
	end
	table.clear(sparks)
	sparksOn = nil
end

-- What comes over the rails, for whoever sits under it.
local function beats(began: number, now: number, line: CFrame)
	local n = PitSight.numbers()
	local P = n.P
	for i, beat in P.Ride.Beats do
		local at = began + PitMoves.passes(P, n.road, n.ride, beat.deg)
		if now > at - WARNS and now < at and warned[i] ~= began then
			warned[i] = began
			BigWord.show(P.Words.Duck, WARNS - 0.25)
			Rumble.play("heart", 0.8)
		end
		if now >= at - 0.12 and now < at + 0.6 and passed[i] ~= began then
			passed[i] = began
			-- (the wind of it, over your head)
			AudioController.cue(P.Sounds.Swing, line.Position + Vector3.new(0, 7, 0), 1.1, 1.35)
			bumpV -= 5
		end
	end
end

local function step(dt: number)
	local n: PitSight.Numbers? = nil
	local line: CFrame, speed = CFrame.identity, 0
	local now = 0
	local mine = false
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local index = character and character:GetAttribute("Rides")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and type(index) == "number" and root and root:IsA("BasePart") then
			if not n then
				n = PitSight.numbers()
				now = PitSight.now()
				line, speed = PitSight.wagon(now)
			end
			local P = (n :: PitSight.Numbers).P
			root.CFrame = line * PitMoves.seat(P, index, P.Ride.Sits)
			mine = mine or p == player
		end
	end
	if not n or not mine then
		yawWas = nil
		eyes = UP
		windAt(0)
		if #sparks > 0 then
			noSparks()
		end
		return
	end
	local P = n.P
	local facts = PitSight.facts()
	local began = facts and facts.ride
	local share = math.clamp(speed / FULL, 0, 1.2)

	-- the eyes: with the cart, and in it
	local yaw = yawOf(line)
	local was = yawWas
	yawWas = yaw
	if was then
		ViewController.turn((yaw - was + math.pi) % (2 * math.pi) - math.pi)
	end
	local ducked = player:GetAttribute("Crouching") == true
	eyes += ((if ducked then DOWN else UP) - eyes) * (1 - math.exp(-DUCKS * dt))
	-- the boards rattle: the faster, the harder
	local h = math.min(dt, 1 / 30)
	bumpV += (-260 * bump - 17 * bumpV) * h + (math.random() - 0.5) * 2.6 * share
	bump += bumpV * h
	local r = 0.02 * share
	local t = os.clock()
	local off = line:VectorToWorldSpace(Vector3.new(r * math.noise(t * 13, 1), eyes + 0.05 * bump + r * math.noise(t * 17, 5), 0))
	-- the lean of the cart, as much of it as lies across the way one looks
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else line.LookVector
	local bank = math.deg(math.asin(math.clamp(line.RightVector.Y, -1, 1)))
	local along = look:Dot(line.LookVector)
	ViewController.afloat(off, 0.72 * bank * along + 0.7 * share * math.noise(t * 9, 8))
	ViewController.throb(-WIDENS * share * share)

	windAt(math.min(1, share))
	if began then
		beats(began, now, line)
	end

	-- the wheels throw sparks in the bends
	local place = PitSight.place()
	local ride = place and place:FindFirstChild("Ride")
	local wagon = ride and ride:FindFirstChild("Wagon")
	local body = if wagon and wagon:IsA("Model") then wagon.PrimaryPart else nil
	if body ~= sparksOn then
		noSparks()
		if body then
			sparksOn = body
			local low = -body.Size.Y / 2 + 0.05
			for _, x in { -1.9, 1.9 } do
				for _, z in { -3.2, 3.2 } do
					table.insert(sparks, PitFx.sparks(body, Vector3.new(x, low, z)))
				end
			end
		end
	end
	local hard = math.clamp((math.abs(bank) - 3.5) / 7, 0, 1) * math.clamp(speed / 20, 0, 1)
	for i, s in sparks do
		local outer = (i <= 2) == (bank > 0) -- (the outer wheels: it leans away from them)
		s.rate(if outer then 90 * hard else 0, line.LookVector * -1 + Vector3.new(0, 0.35, 0))
	end
end

-- Something has struck you: you sat upright.
local function blow()
	ViewController.jolt(-16, if math.random() < 0.5 then 11 else -11)
	Rumble.play("hurt", 1)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		AudioController.cue(PitSight.numbers().P.Sounds.Struck, root, 0.7, 1.3)
	end
end

-- What is so just now, for a check (nothing in the game asks).
function RideController.state(): any
	local w, b = 0, 0
	for _ in warned do
		w += 1
	end
	for _ in passed do
		b += 1
	end
	return { rides = yawWas ~= nil, eyes = eyes, wind = wind ~= nil, sparks = #sparks, warned = w, passed = b }
end

function RideController.Init() end

function RideController.Start()
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value - 2, step)
	Net.getEvent("PitEvent").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" and payload.kind == "blow" then
			blow()
		end
	end)
end

return RideController
