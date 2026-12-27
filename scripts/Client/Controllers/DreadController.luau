--!strict
--[[
	DreadController
	What the dark places do to the player's own senses (docs/systems/Catacombs.md "Fear", docs/systems/Forest.md). Only the
	player's own screen and ears: nothing here changes what the server knows, so it can never be unfair.

	  * THE LANTERN BREATHES. Under the ground (below `configs/Catacombs.DarkBelow`) and in the King's Wood the light of the
	    held lantern wavers a little all the time, and when the plague doctor (below) or the Huntsman (in the wood) is near it
	    flickers hard, shrinks and gutters, the nearer he is. Nobody can stare at the Huntsman for ever: when his attribute
	    `Gutter` counts up, the lantern is out for `Forest.Huntsman.Gutter.Seconds`, and he comes nearer in that breath.
	  * A HEART. A slow heartbeat grows with his nearness: silent beyond `Dread.HeartFrom` studs, loud at his feet.
	  * A DRONE. A low, constant, unsettling sound while the player is below the ground, so the silence is never empty.

	Sounds are named in `configs/Catacombs.Dread` (Roblox's own library; a sound that does not load is simply silent).
	Place: client (boots in both places; active only in the dark places of the Forgotten Lands).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local DreadController = {}

DreadController.Name = "DreadController"

local function makeSound(spec: any, name: string): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = spec.Id
	s.Looped = true
	s.Volume = 0
	s.Parent = SoundService
	return s
end

function DreadController.Init() end

function DreadController.Start()
	local ok, cfg = pcall(Config.get, "Catacombs")
	if not ok or not cfg.Dread then
		return
	end
	local dread = cfg.Dread
	local okForest, forest = pcall(Config.get, "Forest")
	if not okForest then
		forest = nil
	end
	local player = Players.LocalPlayer
	local drone = makeSound(dread.Drone, "CatacombDrone")
	local heart = makeSound(dread.Heart, "CatacombHeart")
	local t = 0

	local gutters = 0 -- how often the lantern has gone out for the Huntsman
	local outUntil = 0

	local function hunterDistance(origin: Vector3, attribute: string): (number, Model?)
		local best = math.huge
		local who: Model? = nil
		-- the Doctor carries the attribute `Doctor`, the Huntsman `Hunter`
		for _, m in Workspace:GetChildren() do
			if m:IsA("Model") and m:GetAttribute(attribute) then
				local d = (m:GetPivot().Position - origin).Magnitude
				if d < best then
					best = d
					who = m
				end
			end
		end
		return best, who
	end

	RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local below = root.Position.Y < (cfg.DarkBelow or -20)
		-- he has you: the heart stops, the dark is quiet, and the lantern is CaughtController's to put out
		local caught = player:GetAttribute("Caught") == true

		-- the drone fades in below the ground and out above it
		local want = if below and not caught then dread.Drone.Volume else 0
		drone.Volume += (want - drone.Volume) * math.min(1, dt * (if caught then 14 else 0.8))
		if below and not drone.IsPlaying then
			drone:Play()
		elseif not below and drone.IsPlaying and drone.Volume < 0.01 then
			drone:Stop()
		end

		local inWood = forest ~= nil and forest.contains(root.Position)
		local near = 0 -- 0 far .. 1 at his feet
		if below or inWood then
			local d, who = hunterDistance(root.Position, if below then "Doctor" else "Hunter")
			local n = who and who:GetAttribute("Gutter")
			if typeof(n) == "number" and n ~= gutters then
				if n > gutters and d < forest.Huntsman.See.Reach + 6 then
					outUntil = os.clock() + forest.Huntsman.Gutter.Seconds
				end
				gutters = n
			end
			near = math.clamp(1 - (d - dread.HeartTo) / (dread.HeartFrom - dread.HeartTo), 0, 1)
		end

		-- the heart: its speed and loudness follow his nearness
		local heartWant = if caught then 0 else near * dread.Heart.Volume
		heart.Volume += (heartWant - heart.Volume) * math.min(1, dt * (if caught then 14 else 3))
		heart.PlaybackSpeed = dread.Heart.Speed + near * dread.Heart.Quicken
		if near > 0.02 and not heart.IsPlaying then
			heart:Play()
		elseif near <= 0.02 and heart.IsPlaying and heart.Volume < 0.01 then
			heart:Stop()
		end

		-- the lantern
		local held = character and character:FindFirstChild("HeldLantern")
		local light = held and held:FindFirstChild("LanternLight", true) :: PointLight?
		if light and not caught then
			local baseRange, baseBright = cfg.Lantern.Range, cfg.Lantern.Brightness
			if below or inWood then
				local waver = math.noise(t * 2.3, 7) * 0.5 + math.noise(t * 9, 3) * 0.25
				-- a hard flicker when he is near: bursts, not a smooth change
				local gutter = near * (math.noise(t * 21, 5) * 0.5 + 0.5) ^ 2
				light.Range = baseRange * (1 + waver * dread.Waver) * (1 - near * dread.Shrink) * (1 - gutter * 0.25)
				light.Brightness = if os.clock() < outUntil then 0 else baseBright * (1 + waver * dread.Waver * 1.5) * (1 - gutter * 0.7)
			else
				-- among other lights (the yards, a house) it gives a third of itself: see LanternShadeController
				light.Range = baseRange
				light.Brightness += (baseBright * cfg.Lantern.Outside - light.Brightness) * math.min(1, dt * 1.5)
			end
		end
	end)
end

return DreadController
