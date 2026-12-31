--!strict
--[[
	DreadController
	What the dark places do to the player's own senses (docs/systems/Catacombs.md "Fear", docs/systems/Forest.md). Only the
	player's own screen, ears and hands: nothing here changes what the server knows, so it can never be unfair.

	  * THE HEART. Whoever hunts you is felt before he is seen: a heart begins at `Dread.HeartFrom` studs and quickens as he
	    comes. With every beat the edges of the picture close in (Client/UI/ScreenEdges), the picture draws together by a
	    hair, the flame in the hand dips and the phone or the gamepad knocks (2026-12-30, the developer: "stronger beats, and
	    let one feel it on his screen"). In this game a heart that is HEARD means only this: something hunts you and is near.
	  * THE LANTERN BREATHES. Under the ground (below `configs/Catacombs.DarkBelow`) and in the King's Wood the light of the
	    held lantern wavers a little all the time, and near the one who hunts it wavers more, shrinks and sinks (slowly: a light
	    that flickers hard can hurt people). What a fright does to it (Shared/Fear/Dark) is laid on top of that. Nobody can
	    stare at the Huntsman for ever: when his attribute `Gutter` counts up, the lantern is out for
	    `Forest.Huntsman.Gutter.Seconds`, and he comes nearer in that breath.
	  * A DRONE. A low, constant, unsettling sound while the player is below the ground, so the silence is never empty. It
	    belongs to the sounds of the place: when they go away for a moment (AudioController.hush), it does too.

	WHO HUNTS: a model that stands straight in the Workspace with the attribute `Doctor` (below the ground), `Hunter` (in the
	wood) or `Hunts` (anywhere: the studs from which he is felt).

	A player who has asked for less motion (their device, or Roblox's settings) gets the dark at the edges without its beating,
	and the picture does not draw together.

	Sounds are named in `configs/Catacombs.Dread` (Roblox's own library; a sound that does not load is simply silent).
	Place: client (boots in both places; active only in the dark places of the Forgotten Lands).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local UI = script.Parent.Parent.UI
local Rumble = require(UI.Rumble)
local ScreenEdges = require(UI.ScreenEdges)
local Config = require(ReplicatedStorage.Shared.Config)
local Dark = require(ReplicatedStorage.Shared.Fear.Dark)
local Senses = require(ReplicatedStorage.Shared.Senses)
local ViewController = require(script.Parent.ViewController)

local DreadController = {}

DreadController.Name = "DreadController"

local LOOK_EVERY = 0.25 -- seconds between two looks for who hunts here

local function makeSound(spec: any, name: string, group: string?): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = spec.Id
	s.Looped = true
	s.Volume = 0
	local of = if group then SoundService:FindFirstChild(group) else nil
	if of and of:IsA("SoundGroup") then
		s.SoundGroup = of
	end
	s.Parent = SoundService
	return s
end

--==========================================================================
-- The heart: 0..1, how much of a beat there is at this moment
--==========================================================================
-- (the second number is its first blow alone: Senses.first)
type Heart = { step: (dt: number, now: number, near: number, caught: boolean) -> (number, number) }
type Hunter = { model: Model, from: number, where: string } -- `from`: studs from which he is felt; `where`: "" anywhere

-- With a clip of ONE beat: each is played by itself, and the picture is the same beat.
local function heartOfBeats(def: any): Heart
	local clip = def.Beat
	local voices: { Sound } = {}
	for i = 1, 2 do -- (two, so a beat is not cut off by the next one)
		local s = makeSound({ Id = clip.Id }, "HeartBeat" .. i)
		s.Looped = false
		if clip.Cut then
			s.PlaybackRegion = NumberRange.new(clip.Start or 0, (clip.Start or 0) + clip.Cut)
			s.PlaybackRegionsEnabled = true
		end
		voices[i] = s
	end
	local phase, count, last, before = 0, 0, -math.huge, -math.huge
	return {
		step = function(dt: number, now: number, near: number, caught: boolean): (number, number)
			if near <= 0.02 or caught then
				phase = 0.85 -- (the first beat comes soon after he is near)
			else
				phase += dt * Senses.rate(near, def.Rate[1], def.Rate[2]) / 60
				if phase >= 1 then
					phase %= 1
					count += 1
					before, last = last, now
					local s = voices[count % 2 + 1]
					s.Volume = clip.Volume * (0.35 + 0.65 * near)
					s:Play()
					Rumble.play("heart", 0.3 + 0.7 * near)
				end
			end
			return math.max(Senses.beat(now - last), Senses.beat(now - before)), math.max(Senses.first(now - last), Senses.first(now - before))
		end,
	}
end

-- With the library's long clip: it runs, quicker the nearer he is, and the picture follows how loud it is just now.
local function heartOfLoop(def: any): Heart
	local loop = makeSound(def, "CatacombHeart")
	local top, now01, rose, before = 20, 0, -math.huge, -math.huge
	return {
		step = function(dt: number, now: number, near: number, caught: boolean): (number, number)
			local want = if caught then 0 else near * def.Volume
			loop.Volume += (want - loop.Volume) * math.min(1, dt * (if caught then 14 else 3))
			loop.PlaybackSpeed = def.Speed + near * def.Quicken
			if near > 0.02 and not loop.IsPlaying then
				loop:Play()
			elseif near <= 0.02 and loop.IsPlaying and loop.Volume < 0.01 then
				loop:Stop()
			end
			if not loop.IsPlaying then
				now01 = 0
				return 0, 0
			end
			-- (how loud a beat is depends on the clip and on the volume just now: it is weighed against the loudest lately)
			local loud = loop.PlaybackLoudness
			top = math.max(loud, top * math.exp(-dt / 2.5), 8)
			local x = (loud / top) ^ 1.5
			now01 += (x - now01) * (1 - math.exp(-dt * (if x > now01 then 45 else 10)))
			if now01 > 0.6 and now - rose > 0.42 then
				before, rose = rose, now
				Rumble.play("heart", 0.3 + 0.7 * near)
			end
			return now01, math.max(Senses.first(now - rose), Senses.first(now - before))
		end,
	}
end

--==========================================================================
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
	local drone = makeSound(dread.Drone, "CatacombDrone", "TLK_Ambience")
	local heart = if dread.Heart.Beat then heartOfBeats(dread.Heart) else heartOfLoop(dread.Heart)
	local dark = ScreenEdges.layer("Dread", Color3.new(0, 0, 0), dread.Edges.Depth)
	local closed = false -- is anything of the dark at the edges drawn
	local t = 0

	local gutters = 0 -- how often the lantern has gone out for the Huntsman
	local outUntil = 0

	--[[
		Who hunts here, and how near he is: 0 far .. 1 at your feet. A model is asked where it stands at every picture, but the
		looking for them is done four times a second.
	]]
	local hunters: { Hunter } = {}
	local lookAgain = 0
	local function lookForHunters(now: number)
		if now < lookAgain then
			return
		end
		lookAgain = now + LOOK_EVERY
		table.clear(hunters)
		for _, m in Workspace:GetChildren() do
			if m:IsA("Model") then
				local hunts = m:GetAttribute("Hunts")
				if typeof(hunts) == "number" then
					table.insert(hunters, { model = m, from = hunts, where = "" })
				elseif m:GetAttribute("Doctor") then
					table.insert(hunters, { model = m, from = dread.HeartFrom, where = "below" })
				elseif m:GetAttribute("Hunter") then
					table.insert(hunters, { model = m, from = dread.HeartFrom, where = "wood" })
				end
			end
		end
	end

	RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		local now = os.clock()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local below = root.Position.Y < cfg.DarkBelow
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
		local near = 0
		lookForHunters(now)
		for _, h in hunters do
			if h.model.Parent and (h.where == "" or (h.where == "below" and below) or (h.where == "wood" and inWood)) then
				local d = (h.model:GetPivot().Position - root.Position).Magnitude
				near = math.max(near, Senses.nearness(d, h.from, dread.HeartTo))
				local n = h.model:GetAttribute("Gutter")
				if typeof(n) == "number" and n ~= gutters then
					if n > gutters and d < forest.Huntsman.See.Reach + 6 then
						outUntil = now + forest.Huntsman.Gutter.Seconds
					end
					gutters = n
				end
			end
		end

		-- the heart, and what it does to the picture
		local beat, first = heart.step(dt, now, near, caught)
		local felt = if caught then 0 else near
		if felt > 0.01 then
			local still = ScreenEdges.still()
			local e = dread.Edges
			dark.all(felt * (if still then e.Steady + e.Beat * 0.35 else e.Steady + e.Beat * first))
			if not still then
				ViewController.throb(dread.Throb * felt * beat)
			end
			closed = true
		elseif closed then
			closed = false
			dark.all(0)
		end

		-- the lantern
		local held = character and character:FindFirstChild("HeldLantern")
		local light = held and held:FindFirstChild("LanternLight", true) :: PointLight?
		if light and not caught then
			local baseRange, baseBright = cfg.Lantern.Range, cfg.Lantern.Brightness
			local covered = held:GetAttribute("Covered") == true
			if covered then
				baseRange, baseBright = cfg.Lantern.Cover.Range, baseBright * cfg.Lantern.Cover.Share
			end
			if cfg.isDark(root.Position) or inWood then
				local waver = math.noise(t * 2.3, 7) * 0.5 + math.noise(t * 9, 3) * 0.25
				-- when he is near it sinks and comes back, each time otherwise, about once in a second
				local gutter = near * (math.noise(t * 3.2, 5) * 0.5 + 0.5) ^ 2
				local dip = 1 - dread.Dip * near * (if ScreenEdges.still() then 0 else first)
				light.Range = math.max(if covered then 3 else cfg.Lantern.Least, baseRange * (1 + waver * dread.Waver) * (1 - near * dread.Shrink) * (1 - gutter * 0.25))
				light.Brightness = if now < outUntil then 0 else baseBright * (1 + waver * dread.Waver * 1.5) * (1 - gutter * 0.7) * dip * Dark.share()
			else
				-- among other lights (the yards, a house) it gives a third of itself: see LanternShadeController
				light.Range = baseRange
				light.Brightness += (baseBright * cfg.Lantern.Outside - light.Brightness) * math.min(1, dt * (if covered then 9 else 1.5))
			end
		end
	end)
end

return DreadController
