--!strict
--[[
	HuntsmanController (2026-12-30)
	What the Huntsman of the King's Wood looks like on THIS player's screen (docs/systems/Forest.md): nobody ever sees him move.

	The server walks him only while nobody has him in view (Server/World/Trial/Huntsman). But it hears late where somebody looks, and its
	word that he stands comes back late as well: for a quarter of a second he was seen walking, or he slid on after he had been
	looked at. So every screen answers the one question itself (Shared/World/Sight), for its own player, at every picture:

	  NOT SEEN   he stands in the still that the server chose (`Pose`), where the server has him, and is stood there anew some
	             times a second. He is a statue all the time; so whenever the eyes come round he is one already, in the very first
	             picture, turned to the one he goes for.
	  SEEN       nothing of him changes, not his place, not his hands, not his face, until he has been out of sight for a moment.

	When the lanterns gutter (`Gutter`) he is gone for that breath; and then he is there, nearer, and stands otherwise.

	WITH IT GOES A SOUND, if he has come a good deal nearer since he was last seen: far off the wood falls silent for a second;
	nearer it is a cry, and the picture starts.

	LET GO: while he holds somebody (Windup, Strike, Recover: Shared/Anim/ZombieAnims "seize"), and for whoever does not see with
	their own eyes (they fell and watch a friend, or a film runs). Then he walks as all the dead do, and stands when the server
	says that somebody looks at him (`Frozen`).

	Place: client, both places (nothing carries `Hunter` in the lobby). Folder: Client/Controllers, booted by the Loader; it only
	draws. The numbers: configs/Forest.Huntsman (See, Screen, Sting, Stills).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local UI = script.Parent.Parent.UI
local Rumble = require(UI.Rumble)
local ScreenEdges = require(UI.ScreenEdges)
local FrightController = require(script.Parent.FrightController)
local ViewController = require(script.Parent.ViewController)
local ZombieAnimController = require(script.Parent.ZombieAnimController)

local Config = require(ReplicatedStorage.Shared.Config)
local Stills = require(ReplicatedStorage.Shared.Anim.Stills)
local Voice = require(ReplicatedStorage.Shared.Fear.Voice)
local Sight = require(ReplicatedStorage.Shared.World.Sight)

local HuntsmanController = {}

HuntsmanController.Name = "HuntsmanController"

local TAG = "TLK_Undead"
local KIND = "the_huntsman"
local STEP = "TLK_Huntsman"

local player = Players.LocalPlayer
local H: any = nil -- configs/Forest.Huntsman
local S: any = nil -- its Screen
local rows: { [string]: any } = {}

local him: Model? = nil
local stand: ZombieAnimController.Stand? = nil
local still: Stills.Still? = nil
-- what `make` needs to know
local row: any = nil
local eyeFor = Vector3.zero -- the eyes his face seeks
local trunk: Stills.Trunk? = nil

local putAt, seenAt = -math.huge, -math.huge
local lostSince: number? = nil
local lastFar: number? = nil -- how far he was when he was last seen
local stungAt = -math.huge
local gutters: number? = nil
local darkTill = -math.huge
local hidden = false

local see = { Reach = 0, HalfAngle = 0, Half = 0 }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

-- No body hides another.
local function lookThrough()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, m in CollectionService:GetTagged(TAG) do
		table.insert(list, m)
	end
	local shades = Workspace:FindFirstChild("TLK_Shades")
	if shades then
		table.insert(list, shades)
	end
	params.FilterDescendantsInstances = list
end

--==========================================================================
-- Eyes
--==========================================================================
-- Do they see with their own eyes just now?
local function own(camera: Camera): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and character:GetAttribute("ScenePose") == nil
		and player:GetAttribute("Caught") ~= true
		and camera.CameraType == Enum.CameraType.Custom
		and ViewController.watching() == nil
end

-- Has the player him before their eyes, standing at `at`?
local function sees(camera: Camera, at: CFrame, head: Vector3): boolean
	local eye, size = camera.CFrame, camera.ViewportSize
	see.HalfAngle = math.deg(math.atan(math.tan(math.rad(camera.FieldOfView) / 2) * size.X / math.max(1, size.Y))) + S.Over
	if not Sight.has(see, eye.Position, eye.LookVector, at.Position) then
		return false
	end
	for _, mark in Sight.marks(at, head) do
		if not Workspace:Raycast(eye.Position, mark - eye.Position, params) then
			return true
		end
	end
	return false
end

-- The eyes of the one he goes for (nil: nobody).
local function preyEyes(m: Model, camera: Camera): Vector3?
	local id = m:GetAttribute("Prey")
	if id == player.UserId and own(camera) then
		return camera.CFrame.Position
	end
	local prey = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local head = prey and prey.Character and prey.Character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head.Position else nil
end

--==========================================================================
-- How he stands
--==========================================================================
local function make(rig: any, at: CFrame): ({ [string]: CFrame }, { [string]: number })
	local s = still
	if not s or s.rig ~= rig then
		local root = (him :: Model).PrimaryPart :: BasePart
		s = Stills.new(rig, root, KIND)
		still = s
	end
	return Stills.pose(s :: Stills.Still, row, at, eyeFor, trunk, ZombieAnimController.ground)
end

local function letGo()
	if stand then
		stand = nil
		lostSince = nil
		if him then
			ZombieAnimController.stand(him :: Model, nil)
		end
	end
end

-- What the server says of his still.
local function read(m: Model): any
	local name, by = m:GetAttribute("Pose"), m:GetAttribute("TrunkAt")
	local pivot = m:GetPivot().Position
	trunk = if typeof(by) == "Vector3" then { at = Vector3.new(by.X, pivot.Y, by.Z), radius = by.Y } else nil
	return rows[if type(name) == "string" then name else ""] or H.Stills[1]
end

local function groundUnder(p: Vector3): number?
	local hit = Workspace:Raycast(p, Vector3.new(0, -10, 0), params)
	return if hit then hit.Position.Y else nil
end

-- Stands him where the server has him (and a little on, if he is on his way), in the still that is chosen, turned to his prey.
local function put(m: Model, camera: Camera, now: number)
	local placed, speed, age = ZombieAnimController.placed(m)
	if not placed then
		return
	end
	local eye = camera.CFrame.Position
	local goal = placed.Position
	if age < 0.35 and speed.Magnitude > 0.5 then
		local on = goal + flat(speed) * (age + S.Ahead)
		if flat(on - eye).Magnitude > S.Least then
			local a, b = groundUnder(goal), groundUnder(on)
			goal = if a and b and math.abs(b - a) < 2 then on + Vector3.new(0, b - a, 0) else on
		end
	end
	local was = row
	row = read(m)
	local seek = preyEyes(m, camera) or goal + placed.LookVector * 20
	local to = flat(seek - goal)
	local way = if to.Magnitude > 0.1 then to.Unit else flat(placed.LookVector)
	local at = CFrame.lookAt(goal, goal + (if row.away then -way else way))
	putAt = now
	local s = stand
	if s and s.at and was == row and (s.at.Position - goal).Magnitude < 0.05 and s.at.LookVector:Dot(at.LookVector) > 0.9995 and (seek - eyeFor).Magnitude < 0.5 then
		return -- (he stands as he stood)
	end
	eyeFor = seek
	if s then
		s.at, s.again = at, true
	else
		local new: ZombieAnimController.Stand = { at = at, again = true, make = make }
		stand = new
		ZombieAnimController.stand(m, new)
	end
end

-- For those who look through somebody else's eyes: he stands where and when the server says so.
local function byTheServer(m: Model, camera: Camera)
	if m:GetAttribute("Frozen") ~= true then
		letGo()
		return
	end
	local now = read(m)
	local s = stand
	if s and not s.at and row == now then
		return
	end
	row = now
	eyeFor = preyEyes(m, camera) or m:GetPivot() * Vector3.new(0, 1, -20)
	local new: ZombieAnimController.Stand = { at = nil, again = true, make = make }
	stand = new
	ZombieAnimController.stand(m, new)
end

local function hide(m: Model, on: boolean)
	if hidden == on then
		return
	end
	hidden = on
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if on then 1 else 0
			if d.Name == "EyeGlow" then
				d:SetAttribute("GlintShut", if on then true else nil)
			end
		end
	end
end

--==========================================================================
-- He comes into view
--==========================================================================
local function found(m: Model, now: number, far: number)
	local N = H.Sting
	local before = if now - seenAt > N.Forget then nil else lastFar
	-- (close by, less is much: from ten studs to six)
	if before and before - far < math.min(N.Nearer, before * 0.35) then
		return
	end
	if far > N.Soft then
		FrightController.silence(N.Silence)
		return
	elseif now - stungAt < N.Every then
		return
	end
	stungAt = now
	-- (while a fire is lit the horn has just been blown at their neck: that is enough of a cry)
	local hard = far <= N.Full and not FrightController.silent()
	local head = m:FindFirstChild("Head")
	local at = if head and head:IsA("BasePart") then head.Position else m:GetPivot().Position
	Voice.say(if hard then "Cry" else "CrySoft", at)
	if hard then
		Voice.say("Iron", at)
		Voice.say("Blow", at)
	end
	Rumble.play("fright", if hard then 1 else 0.5)
	if not ScreenEdges.still() then
		ViewController.jolt(if hard then 1.6 else 0.6, if hard then 1.2 else 0.4)
	end
end

-- At every picture, after the eyes have been put where they are.
local function step()
	local m = him
	local camera = Workspace.CurrentCamera
	if not (m and m.Parent and camera) then
		return
	end
	local now = os.clock()
	local state = m:GetAttribute("State")
	if state == "Windup" or state == "Strike" or state == "Recover" then
		hide(m, false)
		letGo()
		return
	end
	local eye = camera.CFrame.Position
	local far = flat(m:GetPivot().Position - eye).Magnitude

	-- the breath in which the lanterns are out
	local n = m:GetAttribute("Gutter")
	local count = if type(n) == "number" then n else 0
	if gutters and count > gutters and far < H.See.Reach + 6 then
		darkTill = now + H.Gutter.Seconds + S.Dark
		hide(m, true)
	end
	gutters = count

	if not own(camera) then
		hide(m, false)
		byTheServer(m, camera)
		return
	end
	if hidden then
		if now < darkTill then
			return
		end
		put(m, camera, now)
		hide(m, false)
		lastFar = lastFar or far
	end

	local s = stand
	local at = s and s.at
	if at then
		local head = m:FindFirstChild("Head")
		if sees(camera, at, if head and head:IsA("BasePart") then head.Position else at.Position + Vector3.new(0, 2.5, 0)) then
			if now - seenAt > S.Keep then
				found(m, now, far)
			end
			seenAt, lastFar = now, far
		end
		if now - seenAt <= S.Keep then
			-- he stands. (Only when the server has had him elsewhere for a while does he take his true place.)
			local placed = ZombieAnimController.placed(m)
			if placed and flat(placed.Position - at.Position).Magnitude > S.Lost then
				lostSince = lostSince or now
				if now - (lostSince :: number) > S.Wait then
					lostSince = nil
					put(m, camera, now)
				end
			else
				lostSince = nil
			end
			return
		end
	end
	lostSince = nil
	if not at or now - putAt >= S.Every then
		put(m, camera, now)
	end
end

--==========================================================================
local function lookForHim()
	local m = him
	if m and m.Parent then
		return
	end
	him, stand, still, gutters, lastFar, hidden = nil, nil, nil, nil, nil, false
	seenAt = -math.huge
	for _, d in CollectionService:GetTagged(TAG) do
		if d:IsA("Model") and d:GetAttribute("Hunter") and d.PrimaryPart then
			him = d
			return
		end
	end
end

-- What is so just now, for a check (nothing in the game asks).
function HuntsmanController.state(): any
	local s = stand
	return { him = him, at = s and s.at, pose = row and row.name, seen = os.clock() - seenAt <= S.Keep, hidden = hidden, far = lastFar }
end

function HuntsmanController.Init() end

function HuntsmanController.Start()
	H = Config.get("Forest").Huntsman
	S = H.Screen
	see.Reach, see.Half = S.Reach, H.See.Half
	for _, r in H.Stills do
		rows[r.name] = r
	end
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, step)
	task.spawn(function()
		while true do
			lookForHim()
			if him then
				lookThrough()
			end
			task.wait(if him then 0.25 else 0.5)
		end
	end)
end

return HuntsmanController
