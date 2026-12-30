--!strict
--[[
	DrownedController (2026-12-30)
	What the Drowned One of the Drowned Yards looks like and sounds like on THIS player's screen (docs/systems/DrownedYards.md).

	The server carries its middle through the water, upright, and says what it does (`Do`, `DoAt`: Server/World/Trial/Drowned).
	Everything else is worked out here at every picture: how its long body lies and swims, how it rises, how it runs on its hands
	(Shared/Anim/DrownedMotion, through ZombieAnimController's `stand`), the wake it draws, and what is heard:

	  the water before its breast, louder the faster and the shallower it comes; the low going-by of something large when it
	  passes beneath your feet; its voice when it stands up out of its pool; its hands on the mud; its hands on the bars.

	WHOM IT LOOKS AT is everybody's own to work out: in the water whoever swims, on the land whoever is nearest. When that is you,
	it looks into your eyes.

	Place: client, both places (nothing carries `Do` in the lobby). Folder: Client/Controllers, booted by the Loader; it only draws.
	Numbers and sounds: configs/Yards.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local ViewController = require(script.Parent.ViewController)
local ZombieAnimController = require(script.Parent.ZombieAnimController)

local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local Config = require(ReplicatedStorage.Shared.Config)
local DrownedMotion = require(ReplicatedStorage.Shared.Anim.DrownedMotion)
local Lake = require(ReplicatedStorage.Shared.World.Lake)
local LakeFx = require(ReplicatedStorage.Shared.World.LakeFx)

local DrownedController = {}

DrownedController.Name = "DrownedController"

local TAG = "TLK_Undead"
local KIND = "the_drowned"
local STEP = "TLK_Drowned"
local LOOKS = 36 -- from the deep it looks at nobody farther than this

local player = Players.LocalPlayer
local cfg: any = nil

local it: Model? = nil
local stand: ZombieAnimController.Stand? = nil
local motion: DrownedMotion.Drowned? = nil
local wake: LakeFx.Wake? = nil
local mouth: Part? = nil -- where its sounds come from
local rush: Sound? = nil

local lastAt: CFrame? = nil
local lastTime = 0
local speed, turn = 0, 0
local madeAt = 0
local heard: { [string]: any } = {} -- what was heard for the `DoAt` of just now
local slaps = 0
local underAt = -math.huge

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function ownEyes(): Vector3?
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if camera and humanoid and humanoid.Health > 0 and camera.CameraType == Enum.CameraType.Custom and ViewController.watching() == nil then
		return camera.CFrame.Position
	end
	return nil
end

-- Whoever is nearest to `at` (only who swims, when `wet`): their eyes, and how far they are on the flat.
local function nearest(at: Vector3, wet: boolean): (Vector3?, number)
	local level = Lake.level()
	local best: Vector3?, far = nil, math.huge
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local head = character and character:FindFirstChild("Head")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if head and head:IsA("BasePart") and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			if not wet or Lake.has(root.Position, level) then
				local d = flat(root.Position - at).Magnitude
				if d < far then
					best, far = if p == player then ownEyes() or head.Position else head.Position, d
				end
			end
		end
	end
	return best, far
end

--==========================================================================
-- Its pose
--==========================================================================
local function make(rig: ClipPlayer.Rig, at: CFrame): ({ [string]: CFrame }, { [string]: number })
	local m = it :: Model
	local s = motion
	if not s or s.rig ~= rig then
		s = DrownedMotion.new(rig)
		motion = s
	end
	local now = os.clock()
	local dt = math.clamp(now - madeAt, 0, 0.1)
	madeAt = now
	local does = m:GetAttribute("Do")
	local since = m:GetAttribute("DoAt")
	local level = Lake.level()
	local wet = Lake.stands(level)
	local what = if type(does) == "string" then does else "Swim"
	local look: Vector3?, far = nil, math.huge
	if what == "Hunt" then
		look, far = nearest(at.Position, true)
	elseif what ~= "Lie" then
		look, far = nearest(at.Position, false)
		if what == "Swim" and far > LOOKS then
			look = nil
		end
	end
	return DrownedMotion.step(s :: DrownedMotion.Drowned, dt, at, {
		does = what,
		since = math.max(0, Workspace:GetServerTimeNow() - (if type(since) == "number" then since else 0)),
		speed = speed,
		turn = turn,
		level = if wet then level else nil,
		near = far,
		look = look,
		ground = ZombieAnimController.ground,
	})
end

--==========================================================================
-- What is heard
--==========================================================================
local function voice(spec: any, at: Instance?, loud: number?, pace: number?)
	local from = at or mouth
	if not from then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = spec.Id
	s.Volume = spec.Volume * (loud or 1)
	s.PlaybackSpeed = (spec.Speed or 1) * (pace or 1)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = spec.Reach or 90
	local group = SoundService:FindFirstChild("Effects")
	if group and group:IsA("SoundGroup") then
		s.SoundGroup = group
	end
	if spec.To then
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(spec.From or 0, spec.To)
	end
	s.PlayOnRemove = false
	s.Parent = from
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(9, function()
		s:Destroy()
	end)
end

local function setUp(m: Model)
	local part = Instance.new("Part")
	part.Name = "TLK_DrownedMouth"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = m:GetPivot()
	part.Parent = Workspace
	mouth = part
	local spec = cfg.Sounds.Rush
	local loop = Instance.new("Sound")
	loop.Name = "Rush"
	loop.SoundId = spec.Id
	loop.Looped = true
	loop.Volume = 0
	loop.RollOffMode = Enum.RollOffMode.InverseTapered
	loop.RollOffMinDistance = 9
	loop.RollOffMaxDistance = spec.Reach
	loop.Parent = part
	rush = loop
	wake = LakeFx.wake()
	lastAt, speed, turn, slaps = nil, 0, 0, 0
	table.clear(heard)
end

local function letGo()
	local w, p = wake, mouth
	if w then
		w.gone()
	end
	if p then
		p:Destroy()
	end
	it, stand, motion, wake, mouth, rush, lastAt = nil, nil, nil, nil, nil, nil, nil
end

--==========================================================================
-- At every picture
--==========================================================================
-- What it does has just changed: what is heard and seen of that once.
local function began(does: string, at: Vector3, level: number?, wet: boolean)
	local S = cfg.Sounds
	if does == "Rear" and wet and level then
		LakeFx.splash(Vector3.new(at.X, level, at.Z), 1.5)
		voice(S.Splash, nil, 0.8, 0.7)
	elseif does == "Take" then
		if wet and level then
			LakeFx.splash(Vector3.new(at.X, level, at.Z), 2.4)
			voice(S.Burst)
		end
	end
end

local function step(dt: number)
	local m = it
	if not m then
		return
	end
	local root = m.PrimaryPart
	if not (m.Parent and root) then
		letGo()
		return
	end
	-- (the body of the dead that ZombieAnimController has may come a moment later than its mark)
	if not stand then
		local new: ZombieAnimController.Stand = { at = nil, again = true, make = make }
		if ZombieAnimController.stand(m, new) then
			stand = new
			madeAt = os.clock()
		end
	end
	local s = stand
	if s then
		s.again = true
	end

	-- how fast it goes, from what is drawn
	local now = os.clock()
	local at = root.CFrame
	local before = lastAt
	if before and now > lastTime then
		local long = now - lastTime
		local moved = flat(at.Position - before.Position).Magnitude
		if moved < 14 then
			local k = 1 - math.exp(-9 * long)
			speed += (moved / long - speed) * k
			local side = before.RightVector:Dot(at.LookVector)
			turn += (-math.asin(math.clamp(side, -1, 1)) / long - turn) * k
		end
	end
	lastAt, lastTime = at, now

	local level = Lake.level()
	local wet = Lake.stands(level)
	local does = m:GetAttribute("Do")
	local doAt = m:GetAttribute("DoAt")
	if heard.at ~= doAt then
		heard = { at = doAt }
		if type(does) == "string" and type(doAt) == "number" and Workspace:GetServerTimeNow() - doAt < 1 then
			began(does, at.Position, level, wet)
		end
	end
	local since = if type(doAt) == "number" then Workspace:GetServerTimeNow() - doAt else 0

	-- the wake, and the water before its breast
	local deep = if wet then (level :: number) - at.Position.Y else math.huge
	local shallow = math.clamp((4.4 - deep) / 3, 0, 1)
	local w = wake
	if w then
		local upright = does == "Rear" or does == "Wave" or does == "Take"
		w.at(Vector3.new(at.X, level or at.Y, at.Z) + at.LookVector * 2, at.LookVector, if wet and not upright then math.clamp((speed - 5) / 26, 0, 1) * shallow else 0)
	end
	local p, loop = mouth, rush
	if p and loop then
		p.CFrame = CFrame.new(at.X, if wet then level :: number else at.Y - 1, at.Z)
		local spec = cfg.Sounds.Rush
		local want = if wet then spec.Volume * math.clamp((speed - 6) / 30, 0, 1) * shallow else 0
		loop.Volume += (want - loop.Volume) * math.min(1, dt * 5)
		loop.PlaybackSpeed = spec.Speed * (0.8 + 0.4 * math.clamp(speed / 44, 0, 1))
		if want > 0.02 and not loop.IsPlaying then
			loop:Play()
		elseif loop.IsPlaying and want <= 0.02 and loop.Volume < 0.01 then
			loop:Stop()
		end
	end

	-- it goes by beneath you
	local eyes = ownEyes()
	if wet and eyes and deep > 1.3 and speed > 7 and now - underAt > 6 and flat(eyes - at.Position).Magnitude < 9 then
		underAt = now
		voice(cfg.Sounds.Under)
	end

	if does == "Rise" and since > 1.12 and not heard.voice then
		heard.voice = true
		voice(cfg.Sounds.Voice)
	elseif does == "Crawl" then
		local s1 = motion
		if s1 and s1.slaps ~= slaps then
			slaps = s1.slaps
			local eye = Workspace.CurrentCamera
			if p and s1.slapAt and eye and (eye.CFrame.Position - s1.slapAt).Magnitude < cfg.Sounds.Slap.Reach then
				voice(cfg.Sounds.Slap, nil, 0.75 + 0.5 * math.random(), 0.86 + 0.28 * math.random())
			end
		end
	elseif does == "Bars" then
		local beat = math.floor(since / DrownedMotion.BEAT)
		if since < DrownedMotion.STRIKES and heard.beat ~= beat then
			heard.beat = beat
			voice(cfg.Sounds.Bars, nil, 0.7 + 0.3 * math.random(), 0.92 + 0.16 * math.random())
			if eyes and (eyes - at.Position).Magnitude < 26 then
				ViewController.jolt(0.35, 0.3 * (if beat % 2 == 0 then 1 else -1))
			end
		end
	end
end

local function lookForIt()
	local m = it
	if m and m.Parent then
		return
	end
	if m then
		letGo()
	end
	for _, d in CollectionService:GetTagged(TAG) do
		if d:IsA("Model") and d.PrimaryPart and d:IsDescendantOf(Workspace) and (d:GetAttribute("Unit") == KIND or d:GetAttribute("Type") == KIND) and d:GetAttribute("Do") then
			it = d
			setUp(d)
			return
		end
	end
end

-- What is so just now, for a check (nothing in the game asks).
function DrownedController.state(): any
	return { model = it, stands = stand ~= nil, speed = speed, turn = turn, slaps = slaps }
end

function DrownedController.Init() end

function DrownedController.Start()
	cfg = Config.get("Yards")
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, step)
	task.spawn(function()
		while true do
			lookForIt()
			task.wait(0.4)
		end
	end)
end

return DrownedController
