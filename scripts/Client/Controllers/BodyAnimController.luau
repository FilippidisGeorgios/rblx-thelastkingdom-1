--!strict
--[[
	BodyAnimController
	Moves the body of every player this client can see (you too): the walk under everything, and on top of it whatever
	the hands are doing (docs/systems/Animation.md, docs/systems/Movement.md, docs/systems/Gear.md).

	Every frame, before the physics step (Roblox's upgraded joints only take a pose written there), each body's pose is
	put together in this order:

	  1. THE FEET   idle, the walk and the run EVERY WAY (forward, back, sidesteps, blended by the way the feet are really
	                going, because the body faces where the eyes look), ducked versions of them, jump, fall, sit, climb,
	                each fading into the next over a fifth of a second (Shared/Anim/PlayerMoveAnims).
	  2. THE HANDS  the weapon held (a sword's guard; a spear in two hands; a bow), the lantern held up, then the one
	                thing being DONE: a cut, a thrust, the draw and the loose (Shared/Anim/PlayerActionAnims).
	  3. THE LOOK   the chest and the head follow where that player looks, up and down, and the head runs a little ahead
	                of a turning body (what you see of a friend looking round).
	  4. TWO HANDS  a spear's second hand and a bow's drawing hand are put exactly ON the weapon (Shared/Anim/WeaponPose).
	  5. THE ROLL   the tumble, the way the body is really going. (Not on your own body: you are behind its eyes, and a
	                body that turns over inside its own collision box is what made the roll catch on the ground.)
	  6. Whenever what the hands do changes, the new pose is eased in from the one that was showing, so nothing snaps.

	WHERE IT GETS ITS NEWS. Nothing is sent per frame. The server writes a few attributes and every client reads them:
	on the character `Weapon` and `WeaponDrawn` (World/WeaponVisualService); on its Humanoid `RollSeq`, `Crouching`,
	`BowSeq` + `BowState` (Services/MovementService, World/CrouchService,
	World/RangedCombatService); a swing is the `CombatEvent` "MeleeSwing"; a look is `LookSync`.
	Your OWN swing, draw and roll are drawn the moment you press (`playLocal...` below, called by the input controllers);
	the server's echo of them is then ignored.

	Roblox's own `Animate` script is switched off on your body: nothing else moves the limbs.

	Place: client (boots in both places).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local PoseStep = require(ReplicatedStorage.Shared.Anim.PoseStep)
local PlayerMoveAnims = require(ReplicatedStorage.Shared.Anim.PlayerMoveAnims)
local PlayerActionAnims = require(ReplicatedStorage.Shared.Anim.PlayerActionAnims)
local WeaponPose = require(ReplicatedStorage.Shared.Anim.WeaponPose)
local ZombieAnims = require(ReplicatedStorage.Shared.Anim.ZombieAnims)
local ZombieMotion = require(ReplicatedStorage.Shared.Anim.ZombieMotion)

local BodyAnimController = {}

BodyAnimController.Name = "BodyAnimController"

local log = Logger.new("BodyAnimController")

local player = Players.LocalPlayer
local moveCfg: any = nil
local viewCfg: any = nil
local gearCfg: any = nil
local weaponsCfg: any = nil
local shieldCfg: any = nil

local IDENTITY = CFrame.new()
local viewOffset: (any, { [string]: CFrame }, number) -> { [string]: CFrame }
local FADE = 0.18 -- seconds one state of the feet takes to become the next
local RUN_ABOVE = 19.5 -- studs a second along the ground: faster than any walk
local IDLE_BELOW = 0.8
local FALL_AFTER = 0.16 -- seconds off the ground before a step down becomes a fall
local ROLL_IN, ROLL_OUT = 0.04, 0.07
local HOLD_FADE = 0.22 -- seconds a weapon's hold takes to come on or go off
local EASE_IN = 0.09 -- seconds a new move is eased in from the pose that was showing

--==========================================================================
-- The clips
--==========================================================================
local built: { [number]: { [string]: ClipPlayer.Clip } } = {}

local function clipsFor(set: number): { [string]: ClipPlayer.Clip }
	local have = built[set]
	if have then
		return have
	end
	local made: { [string]: ClipPlayer.Clip } = {}
	for name, def in PlayerMoveAnims.clips(set) do
		made[name] = ClipPlayer.clip(PlayerMoveAnims.name(set) .. "_" .. name, def.frames, def.looped)
	end
	built[set] = made
	return made
end

local function currentSet(): number
	local s = Workspace:GetAttribute("TLK_MoveStyle")
	if typeof(s) == "number" and s >= 1 and s <= PlayerMoveAnims.COUNT then
		return math.floor(s)
	end
	return moveCfg.Style
end

--==========================================================================
-- The bodies
--==========================================================================
type Layer = { time: number, weight: number }

type Action = {
	stopFrom: number?, -- it was stopped in something then ...
	stopFor: number?, -- ... for this long (BodyAnimController.stop)
	name: string,
	clip: ClipPlayer.Clip?,
	track: PlayerActionAnims.Track?,
	start: number,
	rate: number, -- seconds of the move played each second
	stay: boolean, -- stays on its last key until something else is played (a drawn bow)
	after: string?, -- a track to go to when this one ends (the draw goes into the aim)
}

-- A body going down (World/DeathService.layDown says which way it was struck).
type Fall = {
	at: number,
	clip: ClipPlayer.Clip?, -- nil until the server has said which fall
	motion: ZombieMotion.Motion, -- sets it on the ground
	last: { [string]: CFrame }, -- the pose it fell out of
	told: boolean, -- it has touched the ground
}

type Body = {
	fall: Fall?,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	rig: ClipPlayer.Rig,
	owner: Player,
	mine: boolean,
	checked: number,
	-- the feet
	state: string,
	layers: { [string]: Layer },
	phase: number,
	run: number,
	duck: number,
	-- the arrival scene's way of waiting (the character's `ScenePose`, Server/World/IntroService) and how far in it is
	scene: number?,
	scenePose: string?,
	ahead: number, -- the way the feet go in the body's own space: ahead (+) or back (-)
	aside: number, -- right (+) or left (-)
	moving: number, -- 0 standing .. 1 walking, eased (for the eyes' step)
	airAt: number?,
	jumped: boolean,
	landed: number, -- how hard the last landing was (studs a second), read once by the view
	ray: RaycastParams,
	yaw: number,
	turn: number, -- how fast the body is turning, radians a second, eased
	-- the roll
	rollSeq: number?,
	rollAt: number?,
	rollRate: number,
	rollWay: Vector3,
	-- the look
	pitch: number,
	pitchWant: number,
	-- the hands
	weaponId: string?,
	kind: string?,
	drawn: boolean,
	hold: WeaponPose.Hold?,
	holdOn: number,
	lantern: number,
	shield: number, -- how far the shield is on the arm (0 on the back .. 1)
	guard: number, -- how far it is raised (0 .. 1)
	knock: number, -- a blow on it: 1 at the blow, dies away
	shieldHit: number?,
	action: Action?,
	attack: number,
	bowSeq: number?,
	ownAt: number, -- when this client last drew its own move on this body (the server's echo is ignored for a moment)
	pull: number, -- how far the string is back, studs
	-- the ease from one pose to the next
	last: { [string]: CFrame },
	from: { [string]: CFrame }?,
	fromAt: number,
	fromFor: number,
}

local bodies: { [Model]: Body } = {}
local looks: { [number]: number } = {} -- by UserId: where a friend looks, radians up

local function moveToward(x: number, target: number, step: number): number
	if x < target then
		return math.min(target, x + step)
	end
	return math.max(target, x - step)
end

--[[
	WHAT YOU SEE OF YOUR OWN ARMS (2026-11-14, the developer: "the weapons must not get in the player's way; with the bow
	you cannot see well. Let the hands do the real pose, but on his own screen the bow should sit a little to the right
	and the target be clear."). Every client poses every body itself, so YOUR OWN client may draw your arms differently
	from what your friends' clients draw: in first person, with a weapon out, both arms are swung together about a point
	between the shoulders, down and to the right (VIEW_OFFSET, by weapon kind). The hold between the two hands is kept (they
	turn as one), the aim, the draw and every cut still play; only where they sit in your picture changes. Friends see the
	true pose. Faded in and out over VIEW_FADE.

	WHAT YOU HOLD STAYS WHERE IT IS IN THE PICTURE (2026-12-26, the developer: "when the player looks down, only a very
	small part of the hand and the weapon"). The arms were posed on a chest that bends with the look, less than the eyes
	do: looking down, the hands came up into the middle of the picture. Your own chest is not drawn any more
	(configs/View.Body), so on your own screen it does not bend at all, and both arms are turned about YOUR EYES by the
	whole of the look: up, down or straight ahead, the weapon and the edge of the hand sit in the same corner.
	A shoulder of Roblox's upgraded body takes only the turn of its Transform and drops any shift in it (measured: until
	today every shift written here was lost). So the shoulder itself is moved: the attachment it turns about, on this
	screen only, and put back when the picture is not through your own eyes (`seatShoulder`).
]]
-- `only`: a one-handed weapon swings only its own arm aside (the free arm, hanging, is out of the picture already;
-- swung with the other it came up into the bottom-left corner as a grey block)
-- `lift`: how much higher the shoulder is held than it is (studs), so that the hilt and the edge of the fist are in the
-- picture and not only the blade (2026-12-26: "a very small part of the hand, and the weapon it holds")
local VIEW_OFFSET: { [string]: { yaw: number, pitch: number, only: string?, lift: number? } } = {
	bow = { yaw = -13, pitch = -7 },
	sword = { yaw = -17, pitch = -25, only = "Right", lift = 0.47 }, -- (2026-11-15: lower and further right; it stood in the middle)
	spear = { yaw = -9, pitch = -11 },
}
-- the shield in your own picture: lower and further off than it really is, so that you see over it (studs; low, raised)
local VIEW_SHIELD_LOW = Vector3.new(-0.12, -0.34, -0.05)
local VIEW_SHIELD_UP = Vector3.new(-0.04, -0.62, -0.38)
local VIEW_FADE = 0.18
local VIEW_PIVOT = Vector3.new(0, 0.55, 0) -- the chest's space: between the shoulders
local viewWeight = 0
local insideWeight = 0 -- 1 while the picture is through your own eyes
local ownLook = 0 -- where they look, radians up

-- Your own shoulder at `at` (in the chest's space); nil: back where it belongs.
local function seatShoulder(rig: ClipPlayer.Rig, part: string, at: CFrame?)
	local joint, home = rig.joints[part], rig.a0[part]
	if not (joint and home) then
		return
	end
	local want = at or home
	if joint:IsA("Motor6D") then
		joint.C0 = want
	elseif joint.Attachment0 and joint.Attachment0.CFrame ~= want then
		joint.Attachment0.CFrame = want
	end
end

local function shouldersHome(body: any)
	if body.mine then
		seatShoulder(body.rig, "RightUpperArm")
		seatShoulder(body.rig, "LeftUpperArm")
	end
end

function viewOffset(body: any, pose: { [string]: CFrame }, dt: number): { [string]: CFrame }
	if not body.mine then
		return pose
	end
	local character = body.character
	local camera = Workspace.CurrentCamera
	local head = character:FindFirstChild("Head")
	local kind: string? = nil
	local inside = camera ~= nil and camera.CameraType == Enum.CameraType.Custom and head ~= nil and head:IsA("BasePart") and (camera.CFrame.Position - head.Position).Magnitude < 1.6
	if inside and character:GetAttribute("WeaponDrawn") == true then
		local id = character:GetAttribute("Weapon")
		local def = if typeof(id) == "string" then Config.get("Gear").Weapons[id] else nil
		kind = def and def.Kind or nil
	end
	local o = kind and VIEW_OFFSET[kind]
	viewWeight = math.clamp(viewWeight + (if o then 1 else -1) * dt / VIEW_FADE, 0, 1)
	insideWeight = math.clamp(insideWeight + (if inside then 1 else -1) * dt / VIEW_FADE, 0, 1)
	if viewWeight <= 0 and insideWeight <= 0 then
		shouldersHome(body)
		return pose
	end
	o = o or body.viewLast or VIEW_OFFSET.sword
	body.viewLast = o
	local w = viewWeight * viewWeight * (3 - 2 * viewWeight)
	local q = CFrame.new(VIEW_PIVOT)
		* CFrame.fromAxisAngle(Vector3.yAxis, math.rad(o.yaw * w))
		* CFrame.fromAxisAngle(Vector3.xAxis, math.rad(o.pitch * w))
		* CFrame.new(-VIEW_PIVOT)
	local shown = table.clone(pose)
	-- the turn about the eyes, in the chest's space (Roblox's camera stands half a stud behind the point it turns about:
	-- its Focus. Turned about the camera's own place, the hands sank out of the picture as you looked down)
	local cam = camera :: Camera
	local pivot = if (cam.Focus.Position - cam.CFrame.Position).Magnitude < 1 then cam.Focus.Position else cam.CFrame.Position
	local eyes = CFrame.new(body.root.CFrame:PointToObjectSpace(pivot))
	local standing: CFrame? = body.standing
	local chest = ClipPlayer.chest(body.rig, pose)
	-- crouched, the eyes go ahead over the knees and the hands stayed behind, under the picture: there the chest is taken
	-- to be before the eyes as it is when you stand
	local from = chest
	if body.duck > 0.001 then
		from = chest:Lerp((if standing then eyes * standing else chest), body.duck * insideWeight)
	else
		body.standing = eyes:Inverse() * chest
	end
	local follow = chest:Inverse() * eyes * CFrame.Angles(ownLook * insideWeight, 0, 0) * eyes:Inverse() * from
	-- (the chest was drawn back out of the picture here from 2026-12-24; since 2026-12-26 it is not drawn at all:
	-- configs/View.Body)
	for _, part in { "RightUpperArm", "LeftUpperArm" } do
		local a0 = body.rig.a0[part]
		if a0 then
			local seat = a0
			if part == "LeftUpperArm" and body.shield > 0 then
				seat = CFrame.new(VIEW_SHIELD_LOW:Lerp(VIEW_SHIELD_UP, body.guard) * body.shield * insideWeight) * a0
			end
			-- (the arm swings about its own shoulder: only the turn of `q` is taken, as the joint always took it)
			local swung = o.only == nil or part == o.only .. "UpperArm"
			if swung and o.lift then
				seat = CFrame.new(0, o.lift * w, 0) * seat
			end
			seatShoulder(body.rig, part, follow * seat)
			if swung then
				shown[part] = (a0:Inverse() * q * a0).Rotation * (pose[part] or IDENTITY)
			end
		end
	end
	return shown
end

local function smooth(a: number): number
	return a * a * (3 - 2 * a)
end

-- Told of every foot coming down, any body's (AudioController plays a step): how much it runs and how ducked it is.
local stepHeard: ((character: Model, run: number, duck: number) -> ())? = nil
function BodyAnimController.onStep(fn: (character: Model, run: number, duck: number) -> ())
	stepHeard = fn
end

-- Told of a body leaving the ground in a jump (air = 0) and coming down again (air = the seconds it was off it).
local airHeard: ((character: Model, air: number) -> ())? = nil
function BodyAnimController.onAir(fn: (character: Model, air: number) -> ())
	airHeard = fn
end

local function onGround(body: Body): boolean
	local humanoid = body.humanoid
	if body.mine then
		return humanoid.FloorMaterial ~= Enum.Material.Air
	end
	local reach = humanoid.HipHeight + body.root.Size.Y / 2 + 0.9
	return Workspace:Raycast(body.root.Position, Vector3.new(0, -reach, 0), body.ray) ~= nil
end

-- Whatever was showing becomes the start of an ease into what comes next.
local function easeFromNow(body: Body, seconds: number)
	body.from = table.clone(body.last)
	body.fromAt = os.clock()
	body.fromFor = seconds
end

--==========================================================================
-- The feet
--==========================================================================
local function chooseState(body: Body, now: number, along: number, v: Vector3): string
	local humanoid = body.humanoid
	local state = if body.mine then humanoid:GetState() else nil
	if humanoid.Sit then
		body.airAt = nil
		return "sit"
	end
	if state == Enum.HumanoidStateType.Climbing then
		body.airAt = nil
		return "climb"
	end
	if state == Enum.HumanoidStateType.Swimming then
		body.airAt = nil
		return "move"
	end
	if not onGround(body) then
		if body.airAt == nil then
			body.airAt = now
			body.jumped = v.Y > 4
			if body.jumped and airHeard then
				task.spawn(airHeard, body.character, 0)
			end
		end
		local airAt = body.airAt :: number
		if body.jumped and now - airAt < 0.55 and v.Y > -6 then
			return "jump"
		end
		if body.jumped or now - airAt > FALL_AFTER then
			return "fall"
		end
		return body.state -- a step down: stay in what it was doing
	end
	if body.airAt ~= nil then
		-- down again: how hard, for the eyes
		if now - (body.airAt :: number) > 0.25 then
			body.landed = math.max(body.landed, math.abs(v.Y), 8)
			if airHeard then
				task.spawn(airHeard, body.character, now - (body.airAt :: number))
			end
		end
		body.airAt = nil
		body.jumped = false
	end
	if along < IDLE_BELOW then
		return "idle"
	end
	return "move"
end

-- one family of the walk ("walk", "run", "duck") at the body's step, the way its feet go
local scratchA: { [string]: CFrame } = {}
local scratchB: { [string]: CFrame } = {}

local function gait(clips: { [string]: ClipPlayer.Clip }, family: string, body: Body, out: { [string]: CFrame })
	local forward = clips[if body.ahead >= 0 then family else family .. "Back"]
	local side = clips[family .. (if body.aside >= 0 then "Right" else "Left")]
	local wAhead, wAside = body.ahead * body.ahead, body.aside * body.aside
	local total = wAhead + wAside
	table.clear(out)
	if total < 1e-4 then
		ClipPlayer.sample(forward, body.phase * forward.length, out, 1)
		return
	end
	ClipPlayer.sample(forward, body.phase * forward.length, out, 1)
	if wAside > 1e-4 then
		ClipPlayer.sample(side, body.phase * side.length, out, wAside / total)
	end
end

-- lays pose `b` over pose `a` by `w` (every bone either of them moves)
local function mix(a: { [string]: CFrame }, b: { [string]: CFrame }, w: number)
	if w <= 0 then
		return
	end
	for bone, cf in b do
		a[bone] = if w >= 1 then cf else (a[bone] or IDENTITY):Lerp(cf, w)
	end
	if w < 1 then
		for bone, cf in a do
			if b[bone] == nil then
				a[bone] = cf:Lerp(IDENTITY, w)
			end
		end
	end
end

local function sampleState(body: Body, name: string, layer: Layer, clips: { [string]: ClipPlayer.Clip }, out: { [string]: CFrame })
	table.clear(out)
	if name == "move" then
		-- walk and run at the same step, then the ducked walk over them
		gait(clips, "walk", body, out)
		if body.run > 0.001 then
			gait(clips, "run", body, scratchB)
			mix(out, scratchB, body.run)
		end
		if body.duck > 0.001 then
			gait(clips, "duck", body, scratchB)
			mix(out, scratchB, body.duck)
		end
	elseif name == "idle" then
		ClipPlayer.sample(clips.idle, layer.time, out, 1)
		if body.duck > 0.001 then
			table.clear(scratchB)
			ClipPlayer.sample(clips.duckIdle, layer.time, scratchB, 1)
			mix(out, scratchB, body.duck)
		end
		-- the arrival scene: a way of waiting of its own (each one in the party has another)
		local sceneW = body.scene or 0
		local pose = body.scenePose and clips["pose_" .. body.scenePose]
		if sceneW > 0.001 and pose then
			table.clear(scratchB)
			ClipPlayer.sample(pose, layer.time, scratchB, 1)
			mix(out, scratchB, sceneW)
		end
		-- turning on the spot: the feet shuffle round instead of sliding
		local shuffle = math.clamp((math.abs(body.turn) - 0.9) / 4, 0, 0.42)
		if shuffle > 0.01 then
			table.clear(scratchB)
			local walk = clips.walk
			ClipPlayer.sample(walk, body.phase * walk.length, scratchB, 1)
			for _, bone in { "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg", "RightFoot", "LeftFoot" } do
				local cf = scratchB[bone]
				if cf then
					out[bone] = (out[bone] or IDENTITY):Lerp(cf, shuffle)
				end
			end
		end
	else
		local clip = clips[name]
		if clip then
			ClipPlayer.sample(clip, layer.time, out, 1)
		end
	end
end

local function stepFeet(body: Body, dt: number, now: number, clips: { [string]: ClipPlayer.Clip }, pose: { [string]: CFrame })
	local humanoid = body.humanoid
	local v = body.root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local along = flat.Magnitude

	-- the way the feet go, in the body's own space, eased so a change of direction rolls through
	local wantAhead, wantAside = 1, 0
	if along > 1 then
		local own = body.root.CFrame:VectorToObjectSpace(flat / along)
		wantAhead, wantAside = -own.Z, own.X
	end
	local ease = math.min(1, dt * 10)
	body.ahead += (wantAhead - body.ahead) * ease
	body.aside += (wantAside - body.aside) * ease

	-- how fast the body turns (for the head's lead and the shuffle on the spot)
	local look = body.root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local dYaw = (yaw - body.yaw + math.pi) % (2 * math.pi) - math.pi
	body.yaw = yaw
	if dt > 1e-4 then
		body.turn += (math.clamp(dYaw / dt, -12, 12) - body.turn) * math.min(1, dt * 9)
	end

	local ducked = humanoid:GetAttribute("Crouching") == true
	body.duck = moveToward(body.duck, if ducked then 1 else 0, dt / 0.2)
	local scenePose = body.character:GetAttribute("ScenePose")
	if typeof(scenePose) == "string" then
		body.scenePose = scenePose
	end
	body.scene = moveToward(body.scene or 0, if typeof(scenePose) == "string" then 1 else 0, dt / 0.5)
	body.run = moveToward(body.run, if along > RUN_ABOVE and not ducked then 1 else 0, dt / 0.22)

	local want = chooseState(body, now, along, v)
	if want ~= body.state then
		local layer = body.layers[want]
		if not layer then
			layer = { time = 0, weight = 0 }
			body.layers[want] = layer
		end
		if want == "jump" then
			layer.time = 0
		end
		body.state = want
	end
	body.moving = moveToward(body.moving, if want == "move" then 1 else 0, dt / 0.2)

	-- the step: one stride of the walk is 0.76 s at 16 studs a second, of the run 0.6 at 24, ducked 0.92 at 8
	local walk, run, duck = clips.walk, clips.run, clips.duck
	local stride = walk.length + (run.length - walk.length) * body.run
	local pace = PlayerMoveAnims.WALK_PACE + (PlayerMoveAnims.RUN_PACE - PlayerMoveAnims.WALK_PACE) * body.run
	stride += (duck.length - stride) * body.duck
	pace += (PlayerMoveAnims.DUCK_PACE - pace) * body.duck
	local rate = if want == "move" then math.clamp(along / pace, 0.45, 1.4) else math.clamp(math.abs(body.turn) / 5, 0, 1)
	local before = body.phase
	body.phase = (body.phase + dt * rate / math.max(stride, 0.1)) % 1
	-- a foot comes down at the start of the stride and halfway through it
	if stepHeard and want == "move" and body.moving > 0.5 and onGround(body) then
		if (before < 0.5 and body.phase >= 0.5) or body.phase < before then
			task.spawn(stepHeard, body.character, body.run, body.duck)
		end
	end

	local total = 0
	for name, layer in body.layers do
		local here = name == body.state
		layer.weight = moveToward(layer.weight, if here then 1 else 0, dt / FADE)
		local speed = 1
		if name == "climb" then
			speed = math.clamp(math.abs(v.Y) / 8, 0.2, 1.5)
		end
		layer.time += dt * speed
		if not here and layer.weight <= 0 then
			body.layers[name] = nil
		elseif layer.weight > 0 then
			sampleState(body, name, layer, clips, scratchA)
			total += layer.weight
			mix(pose, scratchA, layer.weight / total)
		end
	end
end

--==========================================================================
-- The hands
--==========================================================================
local function readWeapon(body: Body)
	local character = body.character
	local id = character:GetAttribute("Weapon")
	local drawn = character:GetAttribute("WeaponDrawn") == true
	local weaponId = if typeof(id) == "string" and gearCfg.Weapons[id] then id else nil
	if weaponId ~= body.weaponId then
		easeFromNow(body, 0.2)
		body.weaponId = weaponId
		body.action = nil
		body.holdOn = 0
		body.pull = 0
		local def = weaponId and gearCfg.Weapons[weaponId]
		body.kind = def and def.Kind
		body.hold = nil
	end
	if drawn ~= body.drawn then
		body.drawn = drawn
		if not drawn then
			body.action = nil
		end
	end
	-- what a two-handed weapon needs to know about the hands (made once the weapon is there)
	local def = body.weaponId and gearCfg.Weapons[body.weaponId]
	if def and body.hold == nil and PlayerActionAnims.KINDS[def.Kind] and PlayerActionAnims.KINDS[def.Kind].tracks then
		local g = def.Grip
		local grip = CFrame.new(g.x, g.y, g.z) * CFrame.Angles(math.rad(g.pitch), math.rad(g.yaw), math.rad(g.roll))
		body.hold = WeaponPose.hold(character, def.Kind, def.Hand, grip, def.String and def.String.Back, def.String and def.String.Draw, def.String and def.String.Rest)
	end
end

-- Seconds since the body's move began, less the time it was stopped in something (BodyAnimController.stop).
local function elapsed(action: Action, now: number): number
	local held, from = action.stopFor, action.stopFrom
	if held and from then
		if now - from < held then
			return from - action.start
		end
		action.start += held
		action.stopFor = nil
	end
	return now - action.start
end

local function play(body: Body, name: string, rate: number, stay: boolean, after: string?)
	local clip = PlayerActionAnims.clip(name)
	local track = if clip then nil else PlayerActionAnims.track(name)
	if not (clip or track) then
		return
	end
	easeFromNow(body, EASE_IN)
	body.action = { name = name, clip = clip, track = track, start = os.clock(), rate = rate, stay = stay, after = after }
end

local function attackRate(body: Body, kind: any): number
	local def = body.weaponId and weaponsCfg[body.weaponId]
	local cooldown = (def and def.Cooldown) or kind.pace
	return math.clamp(kind.pace / math.max(cooldown, 0.2), 0.45, 1.6)
end

-- Told of every swing of every body (AudioController plays the blade through the air at it).
local swingHeard: ((character: Model) -> ())? = nil
function BodyAnimController.onSwing(fn: (character: Model) -> ())
	swingHeard = fn
end

local function swing(body: Body)
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	if not (kind and kind.attacks) then
		return
	end
	if swingHeard then
		task.spawn(swingHeard, body.character)
	end
	body.attack = body.attack % #kind.attacks + 1
	play(body, kind.attacks[body.attack], attackRate(body, kind), false, nil)
	-- the blade's streak, for as long as the cut
	local model = body.weaponId and body.character:FindFirstChild("Weapon_" .. body.weaponId)
	local trail = model and model:FindFirstChild("Swing", true)
	if trail and trail:IsA("Trail") then
		trail.Enabled = true
		task.delay(0.42, function()
			if trail.Parent then
				trail.Enabled = false
			end
		end)
	end
end

local function bow(body: Body, state: string)
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	if not (kind and kind.draw) then
		return
	end
	local def = body.weaponId and weaponsCfg[body.weaponId]
	if state == "draw" then
		local seconds = (def and def.DrawSeconds) or kind.pace
		play(body, kind.draw, kind.pace / math.max(seconds, 0.2), true, kind.aim)
	elseif state == "loose" then
		play(body, kind.loose, 1, false, nil)
	elseif state == "lower" then
		if body.action and (body.action.name == kind.draw or body.action.name == kind.aim) then
			play(body, kind.lower, 1, false, nil)
		end
	end
end

local scratchValues: { [string]: any } = {}

local function stepHands(body: Body, dt: number, now: number, pose: { [string]: CFrame })
	readWeapon(body)
	local humanoid = body.humanoid

	-- what the server says was done (your own was drawn when you pressed)
	local bowSeq = humanoid:GetAttribute("BowSeq")
	if typeof(bowSeq) == "number" and bowSeq ~= body.bowSeq then
		local first = body.bowSeq == nil
		body.bowSeq = bowSeq
		local state = humanoid:GetAttribute("BowState")
		if not first and typeof(state) == "string" and not (body.mine and now - body.ownAt < 0.5 and state ~= "lower") then
			bow(body, state)
		end
	end

	-- the lantern in the hand (not on the belt, and not while both hands are on a weapon)
	local held = body.character:FindFirstChild("HeldLantern")
	local inHand = held ~= nil and held:GetAttribute("OnBelt") ~= true
	local def = body.weaponId and gearCfg.Weapons[body.weaponId]
	local twoHands = def ~= nil and def.TwoHanded == true and body.drawn
	body.lantern = moveToward(body.lantern, if inHand and not twoHands then 1 else 0, dt / 0.25)

	-- the shield (World/ShieldService says where it is, and whether it is up)
	local character = body.character
	local onArm = character:GetAttribute("Shield") == "arm"
	body.shield = moveToward(body.shield, if onArm and not twoHands then 1 else 0, dt / 0.25)
	body.guard = moveToward(body.guard, if onArm and character:GetAttribute("Guarding") == true then 1 else 0, dt / shieldCfg.RaiseSeconds)
	body.knock = moveToward(body.knock, 0, dt / 0.28)
	local hits = character:GetAttribute("ShieldHit")
	if typeof(hits) == "number" and hits ~= body.shieldHit then
		if body.shieldHit ~= nil or hits == 1 then
			body.knock = 1
		end
		body.shieldHit = hits
	end

	body.holdOn = moveToward(body.holdOn, if body.drawn and body.kind ~= nil then 1 else 0, dt / HOLD_FADE)
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]

	-- the one move being done: has it ended?
	local action = body.action
	local t = 0
	if action then
		t = elapsed(action, now) * action.rate
		local length = if action.clip then action.clip.length else (action.track :: PlayerActionAnims.Track).length
		if t >= length then
			if action.after then
				local nextTrack = PlayerActionAnims.track(action.after)
				body.action = if nextTrack then { name = action.after, track = nextTrack, start = now, rate = 1, stay = true } else nil
				action = body.action
				t = 0
			elseif action.stay or (action.track and action.track.looped) then
				-- held on its last key (or going round)
			else
				easeFromNow(body, EASE_IN)
				body.action = nil
				action = nil
			end
		end
	end

	-- a weapon moved by clips (the sword): its guard, then the cut over it
	if kind and kind.clips and body.holdOn > 0 then
		local hold = PlayerActionAnims.clip(kind.hold)
		if hold then
			ClipPlayer.sample(hold, now, pose, body.holdOn)
		end
		if action and action.clip then
			ClipPlayer.sample(action.clip, t, pose, body.holdOn)
		end
	end
	if body.lantern > 0 then
		local clip = PlayerActionAnims.clip("lantern_hold")
		if clip then
			ClipPlayer.sample(clip, now, pose, smooth(body.lantern))
		end
	end
	if body.shield > 0 then
		local low, up = PlayerActionAnims.clip("shield_low"), PlayerActionAnims.clip("shield_up")
		if low and up then
			ClipPlayer.sample(low, now, pose, smooth(body.shield))
			if body.guard > 0 then
				ClipPlayer.sample(up, now, pose, smooth(body.guard))
			end
		end
		if body.knock > 0 then
			-- the arm gives: back toward the chest, and comes out again
			local k = body.knock * body.knock
			pose.LeftUpperArm = CFrame.Angles(-math.rad(13) * k, 0, 0) * (pose.LeftUpperArm or IDENTITY)
			pose.UpperTorso = (pose.UpperTorso or IDENTITY) * CFrame.Angles(math.rad(5) * k, 0, 0)
		end
	end
end

-- after the look: the weapons that need both hands, and the lantern's level hand
local function stepTwoHands(body: Body, now: number, pose: { [string]: CFrame })
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	local hold = body.hold
	if kind and kind.tracks and hold and body.holdOn > 0 then
		local action = body.action
		local track = if action and action.track then action.track else PlayerActionAnims.track(kind.hold)
		if track then
			local t = if action and action.track then elapsed(action, now) * action.rate else now
			table.clear(scratchValues)
			PlayerActionAnims.sample(track, t, scratchValues)
			local weight = smooth(body.holdOn)
			if hold.kind == "bow" then
				body.pull = WeaponPose.bow(body.rig, pose, scratchValues, hold, body.pitch, weight)
			else
				WeaponPose.spear(body.rig, pose, scratchValues, hold, body.pitch, weight)
			end
		end
	else
		body.pull = 0
	end
	if body.lantern > 0 then
		ClipPlayer.level(body.rig, pose, "Left", nil, smooth(body.lantern))
	end
end

-- The bow's string and its nocked arrow follow the draw (they are the server's parts; this only moves them here).
local function stepString(body: Body)
	if body.kind ~= "bow" or not body.weaponId then
		return
	end
	local def = gearCfg.Weapons[body.weaponId]
	local model = body.character:FindFirstChild("Weapon_" .. body.weaponId)
	local hilt = model and model:FindFirstChild("Hilt")
	if not (def and def.String and hilt) then
		return
	end
	local back = def.String.Back + body.pull
	local rest = def.String.Rest or 0
	local nock = hilt:FindFirstChild("Nock")
	if nock and nock:IsA("Attachment") then
		nock.Position = Vector3.new(0, rest, back)
	end
	local joint = hilt:FindFirstChild("ArrowNock")
	if joint and joint:IsA("Motor6D") then
		joint.C0 = CFrame.new(0, rest, back) * CFrame.Angles(0, math.rad(90), 0)
	end
	-- an arrow is on the string from the moment the hand is, until it is loosed
	local action = body.action
	local shown = body.drawn and action ~= nil and (action.name == "bow_draw" or action.name == "bow_aim") and (action.name == "bow_aim" or (os.clock() - action.start) * action.rate > 0.2)
	local arrow = model and model:FindFirstChild("Arrow")
	if arrow and arrow:GetAttribute("ShownHere") ~= shown then
		arrow:SetAttribute("ShownHere", shown)
		for _, d in arrow:GetChildren() do
			if d:IsA("BasePart") and d.Name ~= "Root" then
				d.Transparency = if shown then 0 else 1
			end
		end
	end
end

--==========================================================================
-- The look
--==========================================================================
local function stepLook(body: Body, dt: number, pose: { [string]: CFrame })
	local look = viewCfg.Look
	if body.mine then
		local camera = Workspace.CurrentCamera
		body.pitchWant = if camera and camera.CameraType == Enum.CameraType.Custom then math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)) else 0
		-- (through your own eyes the arms are turned as they are drawn: viewOffset)
		ownLook += (body.pitchWant - ownLook) * math.min(1, dt * 60)
		body.pitchWant *= 1 - insideWeight
	else
		body.pitchWant = looks[body.owner.UserId] or 0
	end
	-- your own look is taken at once (a weapon that lags the eyes swims); a friend's is eased between the few it is sent a
	-- second
	local rate = if body.mine then 30 else look.Smooth
	body.pitch += (body.pitchWant - body.pitch) * math.min(1, dt * rate)
	local pitch = body.pitch
	if body.state == "sit" or body.state == "climb" then
		pitch *= 0.3
	end
	local lead = math.clamp(body.turn * look.LeadSeconds, -math.rad(look.LeadMax), math.rad(look.LeadMax))
	pose.UpperTorso = CFrame.Angles(pitch * look.Waist, 0, 0) * (pose.UpperTorso or IDENTITY)
	pose.Head = CFrame.Angles(pitch * look.Neck, lead, 0) * (pose.Head or IDENTITY)
	-- one hand on a weapon: the arm follows the look more than the chest does
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	if kind and kind.clips and body.holdOn > 0 then
		pose.RightUpperArm = CFrame.Angles(pitch * look.ArmShare * body.holdOn, 0, 0) * (pose.RightUpperArm or IDENTITY)
	end
	if body.lantern > 0 then
		pose.LeftUpperArm = CFrame.Angles(pitch * look.ArmShare * 0.8 * body.lantern, 0, 0) * (pose.LeftUpperArm or IDENTITY)
	end
	-- a raised shield goes where the eyes go
	if body.guard > 0 then
		pose.LeftUpperArm = CFrame.Angles(pitch * look.ArmShare * 0.8 * body.guard, 0, 0) * (pose.LeftUpperArm or IDENTITY)
	end
end

--==========================================================================
-- One body, one frame
--==========================================================================
local function startRoll(body: Body, now: number, worldWay: Vector3?)
	body.rollAt = now
	body.rollRate = PlayerMoveAnims.ROLL_LENGTH / moveCfg.Roll.Seconds
	local way = worldWay
	if not way then
		local yaw = body.humanoid:GetAttribute("RollYaw")
		if typeof(yaw) == "number" then
			way = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		end
	end
	local own = if way then body.root.CFrame:VectorToObjectSpace(way) else Vector3.new(0, 0, -1)
	body.rollWay = Vector3.new(own.X, 0, own.Z)
	easeFromNow(body, 0.05)
end

--==========================================================================
-- A player falls
--==========================================================================
--[[
	A dead player's joints stay whole (World/DeathService) and the body goes down as the dead of the castle do: one of
	their falls, chosen by the side the blow came from, laid onto the floor limb by limb (ZombieMotion.lie). Your own body
	too: your eyes go down with its head (ViewController).

	THE JOINTS MUST BE SWITCHED ON AGAIN (measured 2026-12-24). With `BreakJointsOnDeath` off Roblox does not take the
	joints apart, it DISABLES them (AnimationConstraint.Enabled) and lets the limbs hang on their ball sockets: a rag
	tied to a root that is held still, sagging where it stands, on the server's clock. Enabled, they are kinematic again
	and the body is ours to pose. Every client does it for itself: the switch is thrown on each machine by its engine.
]]
local function takeHold(body: Body)
	for name, joint in body.rig.joints do
		if joint:IsA("AnimationConstraint") and not joint.Enabled then
			joint.Enabled = true
		end
		local part = body.character:FindFirstChild(name)
		if part and part:IsA("BasePart") and part.CanCollide then
			part.CanCollide = false -- nobody trips over the fallen
		end
	end
end

local fallClips: { ClipPlayer.Clip }? = nil

BodyAnimController.onFell = nil :: ((character: Model) -> ())? -- HitFeelController: the weight on the ground, the dust

local function stepFall(body: Body, dt: number, now: number)
	local character = body.character
	local fall = body.fall
	takeHold(body)
	if not fall then
		-- (a body that was already lying there when this client first saw it is not dropped again)
		local seen = now - body.checked > 1.5 or next(body.last) ~= nil
		local made: Fall = {
			at = if seen then now else now - 6,
			clip = nil,
			motion = ZombieMotion.new(body.rig, body.root, "shambler", 1, (body.owner.UserId % 89) / 89),
			last = body.last,
			told = not seen,
		}
		body.fall = made
		body.rollAt = nil
		body.action = nil
		fall = made
	end
	local f = fall :: Fall
	if not f.clip then
		local which = character:GetAttribute("Fall")
		if typeof(which) ~= "number" then
			if now - f.at < 0.35 then
				return -- the news is on its way
			end
			which = 3
		elseif now - f.at < 1 then
			f.at = now
		end
		local all = fallClips or ZombieAnims.falls(ClipPlayer)
		fallClips = all
		f.clip = all[which] or all[3]
	end
	local ground = character:GetAttribute("FallGround")
	f.motion.ground = if typeof(ground) == "number" then ground else body.humanoid.HipHeight + body.root.Size.Y / 2
	local t = now - f.at
	local pose: { [string]: CFrame } = {}
	ClipPlayer.sample(f.clip :: ClipPlayer.Clip, t, pose, 1)
	if t < 0.18 then
		local s = smooth(t / 0.18)
		for bone in body.rig.joints do
			pose[bone] = (f.last[bone] or IDENTITY):Lerp(pose[bone] or IDENTITY, s)
		end
	end
	ZombieMotion.lie(f.motion, body.rig, pose, math.clamp(t / 0.18, 0, 1), dt, nil)
	ClipPlayer.write(body.rig, pose, nil)
	if not f.told and f.motion.down > 0 then
		f.told = true
		local told = BodyAnimController.onFell
		if told then
			task.spawn(told, character)
		end
	end
end

local function stepBody(body: Body, dt: number, now: number, clips: { [string]: ClipPlayer.Clip })
	local humanoid = body.humanoid
	if not body.root.Parent then
		return
	end
	if humanoid.Health <= 0 then
		shouldersHome(body)
		stepFall(body, dt, now)
		return
	end
	body.fall = nil
	-- a body at work is posed by WorkPoseController
	if body.character:GetAttribute("WorkPose") ~= nil then
		shouldersHome(body)
		return
	end
	-- a body whose parts were changed (a new avatar description) has new joints; a body that was taken on before all of its
	-- joints had streamed in (a friend's, found in a two-player test 2026-11-13: the head never turned, the neck had not
	-- arrived) is looked at again until it is whole
	if now - body.checked > 0.5 then
		body.checked = now
		local alive = ClipPlayer.alive(body.rig)
		if not alive or not body.rig.complete then
			shouldersHome(body) -- (the seats are read off the body again)
			local rig = ClipPlayer.rig(body.character)
			if not rig then
				if not alive then
					return
				end
			elseif not alive or rig.count > body.rig.count then
				body.rig = rig
				body.hold = nil
			end
		end
	end

	-- a roll the server announced (your own is not drawn on your own body: see the header)
	local seq = humanoid:GetAttribute("RollSeq")
	if typeof(seq) == "number" and seq ~= body.rollSeq then
		local first = body.rollSeq == nil
		body.rollSeq = seq
		if not first and not body.mine then
			startRoll(body, now, nil)
		end
	end

	local pose: { [string]: CFrame } = {}
	stepFeet(body, dt, now, clips, pose)
	stepHands(body, dt, now, pose)
	stepLook(body, dt, pose)
	stepTwoHands(body, now, pose)

	local rollAt = body.rollAt
	if rollAt then
		local roll = clips.roll
		local t = (now - rollAt) * body.rollRate
		if t >= roll.length then
			body.rollAt = nil
			easeFromNow(body, 0.08)
		else
			local w = math.clamp(math.min(1, t / ROLL_IN, (roll.length - t) / ROLL_OUT), 0, 1)
			ClipPlayer.sample(roll, t, pose, w)
			local hips = PlayerMoveAnims.rollHips(t, body.rollWay)
			pose.LowerTorso = (pose.LowerTorso or IDENTITY):Lerp(hips, w)
		end
	end

	-- eased in from what was showing when the hands last changed what they do
	local from = body.from
	if from then
		local a = (now - body.fromAt) / body.fromFor
		if a >= 1 then
			body.from = nil
		else
			local s = smooth(math.clamp(a, 0, 1))
			for bone in body.rig.joints do
				local was = from[bone] or IDENTITY
				pose[bone] = was:Lerp(pose[bone] or IDENTITY, s)
			end
		end
	end

	ClipPlayer.write(body.rig, viewOffset(body, pose, dt), nil)
	body.last = pose
	stepString(body)
end

--==========================================================================
-- Taking a body on
--==========================================================================
local function adopt(target: Player, character: Model)
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 15)
		local root = character:WaitForChild("HumanoidRootPart", 15)
		if not (humanoid and humanoid:IsA("Humanoid") and root and root:IsA("BasePart")) then
			return
		end
		-- your own body: Roblox's own walk and idle stop, ours take over
		if target == player then
			local animate = character:WaitForChild("Animate", 5)
			if animate and animate:IsA("LocalScript") then
				animate.Enabled = false
			end
			task.defer(function()
				local animator = humanoid:FindFirstChildOfClass("Animator")
				if animator then
					for _, track in animator:GetPlayingAnimationTracks() do
						track:Stop(0.1)
					end
				end
			end)
		end
		-- the joints arrive with the body; a body that streams in late may need a moment
		local rig = ClipPlayer.rig(character)
		local tries = 0
		while (not rig or (not rig.complete and tries < 20)) and tries < 40 and character.Parent do
			task.wait(0.25)
			tries += 1
			rig = ClipPlayer.rig(character) or rig
		end
		if not rig or not character.Parent then
			return
		end
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		ray.FilterDescendantsInstances = { character }
		ray.IgnoreWater = false
		local look = root.CFrame.LookVector
		bodies[character] = {
			fall = nil,
			character = character,
			humanoid = humanoid,
			root = root,
			rig = rig,
			owner = target,
			mine = target == player,
			checked = os.clock(),
			state = "idle",
			layers = { idle = { time = math.random() * 6, weight = 1 } },
			phase = 0,
			run = 0,
			duck = 0,
			ahead = 1,
			aside = 0,
			moving = 0,
			airAt = nil,
			jumped = false,
			landed = 0,
			ray = ray,
			yaw = math.atan2(-look.X, -look.Z),
			turn = 0,
			rollSeq = nil,
			rollAt = nil,
			rollRate = 1,
			rollWay = Vector3.new(0, 0, -1),
			pitch = 0,
			pitchWant = 0,
			weaponId = nil,
			kind = nil,
			drawn = false,
			hold = nil,
			holdOn = 0,
			lantern = 0,
			shield = 0,
			guard = 0,
			knock = 0,
			shieldHit = nil,
			action = nil,
			attack = 0,
			bowSeq = nil,
			ownAt = -math.huge,
			pull = 0,
			last = {},
			from = nil,
			fromAt = 0,
			fromFor = 0.1,
		}
		character.AncestryChanged:Connect(function(_, parent)
			if not parent then
				bodies[character] = nil
			end
		end)
	end)
end

local function watch(target: Player)
	target.CharacterAdded:Connect(function(character)
		adopt(target, character)
	end)
	if target.Character then
		adopt(target, target.Character)
	end
end

local function myBody(): Body?
	local character = player.Character
	return character and bodies[character]
end

--==========================================================================
-- For the controllers that take your keys
--==========================================================================

-- Your own cut or thrust, drawn the moment you press (Controllers/CombatController). The server's word of it is then
-- not drawn a second time.
-- Told of each of your own cuts (ViewController sets it: the picture leans with the blade): which cut of the weapon's
-- row it is (1, 2, ...) and how long it lasts. A callback, not a require: ViewController already requires this module.
BodyAnimController.onLocalSwing = nil :: ((attack: number, seconds: number) -> ())?

-- Your own arm stays where it is for `seconds` (the edge is in something): Client/Controllers/HitFeelController.
function BodyAnimController.stop(seconds: number)
	local body = myBody()
	local action = body and body.action
	if action and not action.stay and seconds > 0 then
		-- (this comes a picture or two after the edge got there, and in that time the blade is already through: the arm
		-- stops where it MET the body, not where it has got to)
		local now = os.clock()
		local at = PlayerActionAnims.CONTACT[action.name]
		local met = if at then action.start + at / math.max(action.rate, 0.2) else now
		action.stopFrom = if now - met < 0.06 then math.min(now, met) else now
		action.stopFor = seconds + (now - (action.stopFrom :: number))
	end
end

-- Which way your last cut goes across the picture: 1 to the left, -1 to the right.
function BodyAnimController.cutSide(): number
	local body = myBody()
	return if body and body.attack % 2 == 0 then -1 else 1
end

--[[
	The server has just said that `model` was struck: how long until the edge that struck it GETS there, on this screen?
	The server decides at the click; the arm takes a quarter of a second to come round. 0 for an arrow, a fire or a fall.
]]
function BodyAnimController.blowDelay(model: Instance): number
	if model:GetAttribute("HitFlying") == true then
		return 0
	end
	local by = model:GetAttribute("HitBy")
	local who = typeof(by) == "number" and Players:GetPlayerByUserId(by)
	local body = who and who.Character and bodies[who.Character]
	if not body then
		return 0
	end
	local action = body.action
	local at = action and PlayerActionAnims.CONTACT[action.name]
	if action and at then
		return math.clamp(at / math.max(action.rate, 0.2) - elapsed(action, os.clock()), 0, 0.7)
	end
	-- somebody else's cut, whose picture has not begun here yet (it comes with the same news)
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	local first = kind and kind.attacks and PlayerActionAnims.CONTACT[kind.attacks[1]]
	return if first and who ~= Players.LocalPlayer then first / math.max(attackRate(body, kind), 0.2) else 0
end

function BodyAnimController.playLocalSwing()
	local body = myBody()
	if body and body.drawn then
		body.ownAt = os.clock()
		swing(body)
		local told = BodyAnimController.onLocalSwing
		local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
		if told and kind and kind.attacks then
			told(body.attack, 0.42 / math.max(attackRate(body, kind), 0.2))
		end
	end
end

-- Your own bow: "draw", "loose" or "lower".
function BodyAnimController.playLocalBow(state: string)
	local body = myBody()
	if body and body.drawn then
		body.ownAt = os.clock()
		bow(body, state)
	end
end

-- Is your own bow at (or nearly at) the full draw? (0..1 of the way.)
function BodyAnimController.localDraw(): number
	local body = myBody()
	if not body or body.kind ~= "bow" then
		return 0
	end
	local def = body.weaponId and gearCfg.Weapons[body.weaponId]
	local full = (def and def.String and def.String.Draw) or 1
	return math.clamp(body.pull / full, 0, 1)
end

--[[
	What the eyes need of your own walk (Controllers/ViewController): where the step is (0..1, two footfalls a stride),
	how much you are walking (0..1) and running (0..1), how much you go sideways (-1 left .. 1 right), and how hard you
	last landed (studs a second; handed over once, then zero).
]]
function BodyAnimController.localStep(): (number, number, number, number, number)
	local body = myBody()
	if not body then
		return 0, 0, 0, 0, 0
	end
	local landed = body.landed
	body.landed = 0
	return body.phase, body.moving, body.run, body.aside, landed
end

-- The weapon in your own hand ("sword", "spear", "bow") or nil, and whether it is out.
function BodyAnimController.localWeapon(): (string?, boolean)
	local body = myBody()
	if not body then
		return nil, false
	end
	return body.kind, body.drawn
end

--==========================================================================
function BodyAnimController.Init() end

function BodyAnimController.Start()
	moveCfg = Config.get("Movement")
	viewCfg = Config.get("View")
	gearCfg = Config.get("Gear")
	weaponsCfg = Config.get("Weapons")
	shieldCfg = Config.get("Shield")

	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		looks[p.UserId] = nil
	end)

	-- a swing, by anybody (your own was already drawn)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or payload.kind ~= "MeleeSwing" then
			return
		end
		local userId = tonumber(string.match(tostring(payload.attackerId), "^player_(%-?%d+)$"))
		local who = userId and Players:GetPlayerByUserId(userId)
		local body = who and who.Character and bodies[who.Character]
		if not body then
			return
		end
		if body.mine and os.clock() - body.ownAt < 0.5 then
			return
		end
		swing(body)
	end)

	-- where a friend looks
	Net.getUnreliable("LookSync").OnClientEvent:Connect(function(userId: any, pitch: any)
		if typeof(userId) == "number" and typeof(pitch) == "number" and pitch == pitch then
			looks[userId] = math.rad(math.clamp(pitch, -85, 85))
		end
	end)

	-- the poses go on before the physics step: Roblox's upgraded joints only take a pose written there
	PoseStep.connect(function(dt: number)
		local now = os.clock()
		local clips = clipsFor(currentSet())
		for _, body in bodies do
			stepBody(body, dt, now, clips)
		end
	end)

	log:info(("ready: set %d (%s)"):format(currentSet(), PlayerMoveAnims.name(currentSet())))
end

return BodyAnimController
