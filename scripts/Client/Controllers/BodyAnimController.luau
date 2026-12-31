--!strict
--[[
	BodyAnimController
	Moves the body of every player this client can see (you too): the walk under everything, and on top of it whatever
	the hands are doing (docs/systems/Animation.md, docs/systems/Movement.md, docs/systems/Gear.md).

	Every frame, before the physics step (Roblox's upgraded joints only take a pose written there), each body's pose is
	put together in this order:

	  1. THE FEET   idle, the walk and the run EVERY WAY (forward, back, sidesteps, blended by the way the feet are really
	                going, because the body faces where the eyes look), ducked versions of them, jump, fall, sit, climb, and in
	                the lake of the Drowned Yards swimming, each fading into the next over a fifth of a second
	                (Shared/Anim/PlayerMoveAnims).
	  2. THE HANDS  the weapon held (a sword's guard; a spear in two hands; a bow), the lantern held up, then the one
	                thing being DONE: a cut, a thrust, the draw and the loose (Shared/Anim/PlayerActionAnims). A sword is
	                moved by where its blade is, with the hips and the feet under it (Shared/Anim/SwordMoves, 2026-12-29).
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
local SwordMoves = require(ReplicatedStorage.Shared.Anim.SwordMoves)
local ViewArms = require(ReplicatedStorage.Shared.Anim.ViewArms)
local ZombieAnims = require(ReplicatedStorage.Shared.Anim.ZombieAnims)
local ZombieMotion = require(ReplicatedStorage.Shared.Anim.ZombieMotion)
local Lake = require(ReplicatedStorage.Shared.World.Lake)

local BodyAnimController = {}

BodyAnimController.Name = "BodyAnimController"

local log = Logger.new("BodyAnimController")

local player = Players.LocalPlayer
local moveCfg: any = nil
local viewCfg: any = nil
local gearCfg: any = nil
local weaponsCfg: any = nil
local shieldCfg: any = nil
local torchCfg: any = nil -- configs/PestHouse.Torch: how a burning stick is held

local IDENTITY = CFrame.new()
local viewOffset: (any, { [string]: CFrame }, number) -> { [string]: CFrame }
local FADE = 0.18 -- seconds one state of the feet takes to become the next
local RUN_ABOVE = 19.5 -- studs a second along the ground: faster than any walk
local IDLE_BELOW = 0.8
local TREAD_BELOW = 2.5 -- in the water: slower than that and one stays where one is
local FALL_AFTER = 0.16 -- seconds off the ground before a step down becomes a fall
local ROLL_IN, ROLL_OUT = 0.04, 0.07
local HOLD_FADE = 0.22 -- seconds a weapon's hold takes to come on or go off
local EASE_IN = 0.09 -- seconds a new move is eased in from the pose that was showing
local REST_AFTER = 3.5 -- seconds after the last cut (or a raised shield) before the point of a sword goes down
local BLADE_LOOK = 0.85 -- how much of the up-and-down look a blade follows, seen from outside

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
	length: number, -- (0: a cut of a blade, whose keys are in body.blade)
	start: number,
	rate: number, -- seconds of the move played each second
	stay: boolean, -- stays on its last key until something else is played (a drawn bow)
	after: string?, -- a track to go to when this one ends (the draw goes into the aim)
}

-- A sword (or an axe, a mace) in the hand: where it is (Shared/Anim/SwordMoves), for the eyes and for the body.
type Blade = {
	eye: SwordMoves.Hand,
	body: SwordMoves.Hand,
	eyeGuard: SwordMoves.Hand, -- where it would be with nothing being done
	bodyGuard: SwordMoves.Hand,
	eyeRun: SwordMoves.Run?, -- the cut being made
	bodyRun: SwordMoves.Run?,
	mood: SwordMoves.Mood,
	at: number, -- when the last cut began, and how fast it goes
	rate: number,
	began: number, -- when the move being made began (a cut, the draw, a rebound)
	busy: number, -- when something was last done with it
	carried: Vector3, -- how far the chest is from where it stands
	sway: ViewArms.Sway,
	calm: number, -- how much of the sway and the step it has: less in a cut
	wall: number, -- how near a wall is before your eyes (0..1)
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
	taken: number, -- when this client took the body on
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
	torch: number, -- how far a burning torch is in the left hand (World/TorchService)
	shield: number, -- how far the shield is on the arm (0 on the back .. 1)
	guard: number, -- how far it is raised (0 .. 1)
	knock: number, -- a blow on it: 1 at the blow, dies away
	shieldHit: number?,
	action: Action?,
	attack: number,
	blade: Blade?,
	shieldSway: ViewArms.Sway,
	torchSway: ViewArms.Sway,
	bump: number, -- a landing the hands have not felt yet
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
	spear = { yaw = -9, pitch = -11 },
}
--[[
	A SWORD AND A SHIELD ARE PUT WHERE THEY SHOULD BE (2026-12-29). The arms are not swung aside any more: SwordMoves.EYE and
	configs/Shield.Places.Eye say where the blade and the shield are in your picture, moment by moment, and the arm is laid to
	it from a shoulder that may be anywhere, since nobody sees it (Shared/Anim/ViewArms). They hang back a little when you
	turn, sink when you jump and go with your step (`ViewArms.Sway`).
]]
local SHOULDER = Vector3.new(0.85, -1.05, 0.25) -- where the sword arm would like to come from, in the space of the eyes
local ELBOW = Vector3.new(0.6, -0.8, 0.2) -- and the way its elbow points
local STEP_WALK, STEP_RUN, STEP_DUCK = 0.035, 0.075, 0.03 -- studs the hands go with the step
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

local function smooth(a: number): number
	return a * a * (3 - 2 * a)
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
	o = o or body.viewLast or VIEW_OFFSET.bow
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
	-- the sword and the shield, laid where they are to be seen
	local rig = body.rig
	local toChest = chest:Inverse() * eyes * CFrame.Angles(ownLook, 0, 0)
	local laid: { [string]: { seat: CFrame, weight: number } } = {}
	local blade: Blade? = body.blade
	local moving = body.moving * (if player:GetAttribute("ViewBob") == false then 0.3 else 1)
	local step = ((STEP_WALK + (STEP_RUN - STEP_WALK) * body.run) * (1 - body.duck) + STEP_DUCK * body.duck) * moving
	local look = cam.CFrame.LookVector
	local going: ViewArms.Going = {
		yaw = math.atan2(-look.X, -look.Z),
		pitch = ownLook,
		aside = body.aside * body.moving,
		rise = body.root.AssemblyLinearVelocity.Y,
		stiff = 1,
	}
	if body.bump > 0 then
		local hard = math.clamp(body.bump / 45, 0.25, 1)
		if blade then
			ViewArms.knock(blade.sway, 0, -46 * hard, 10 * hard, 2.6 * hard, 0.5 * hard)
		end
		ViewArms.knock(body.shieldSway, 0, -40 * hard, -8 * hard, 2.4 * hard, 0.6 * hard)
		ViewArms.knock(body.torchSway, 0, -40 * hard, -8 * hard, 2.2 * hard, 0.5 * hard)
		body.bump = 0
	end
	if blade and body.hold and body.holdOn > 0 and insideWeight > 0 then
		ViewArms.step(blade.sway, going, dt)
		local hand = blade.eye
		local want = ViewArms.carried(blade.sway, SwordMoves.frame(hand.p, hand.d, hand.x), body.phase, step * blade.calm, 0.35)
		local seat = ViewArms.place(rig, shown, "Right", body.hold.hiltInHand, toChest * want, toChest * SHOULDER, toChest:VectorToWorldSpace(ELBOW))
		if seat then
			laid.Right = { seat = seat, weight = insideWeight * math.min(1, body.holdOn * 3) }
		end
	end
	if body.shield > 0 and insideWeight > 0 then
		going.stiff = 0.7 -- (a heavy thing)
		ViewArms.step(body.shieldSway, going, dt)
		local at = shieldCfg.Places.Eye
		local up = smooth(body.guard)
		local want: CFrame = at.Hang:Lerp(at.Low:Lerp(at.Run, smooth(body.run * body.moving)), smooth(body.holdOn)):Lerp(at.Up, up)
		-- (in its corner of the screen, clear of the bag, whichever board it is)
		local board = body.character:FindFirstChild("Shield")
		local size = board and board:GetAttribute("Size")
		local corner = if typeof(size) == "Vector3" then Vector3.new(size.X / 2, size.Y / 2, 0) else shieldCfg.Places.Corner
		local gui = player:FindFirstChildOfClass("PlayerGui")
		local bag = gui and gui:GetAttribute("PackLeft")
		local clear = if typeof(bag) == "number" then (bag + shieldCfg.Places.Gap) / math.max(200, cam.ViewportSize.Y / 2) else 0
		-- (its places are given from the camera; `eyes` is the point the camera turns about, half a stud before it)
		local before = (cam.Focus.Position - cam.CFrame.Position).Magnitude
		want = CFrame.new(0, 0, if before < 1 then before else 0) * ViewArms.framed(want, shieldCfg.Places.Corner, corner, cam.FieldOfView, clear)
		-- a blow on it: driven back at you, its top first, and out again
		local k = body.knock * body.knock
		want = CFrame.new(0.05 * k, -0.06 * k, 0.42 * k) * want * CFrame.Angles(math.rad(11) * k, math.rad(-5) * k, math.rad(3) * k)
		want = ViewArms.carried(body.shieldSway, want, body.phase + 0.5, step * (1 - 0.5 * up), 0.3)
		local seat = ViewArms.placeLower(rig, shown, "Left", shieldCfg.Arm.At, toChest * want)
		if seat then
			laid.Left = { seat = seat, weight = insideWeight * smooth(body.shield) }
		end
	end
	if body.torch > 0 and insideWeight > 0 then
		-- a burning torch: low at the left, the fist under the edge of the picture, the flame just inside it
		going.stiff = 0.8
		ViewArms.step(body.torchSway, going, dt)
		local size = cam.ViewportSize
		local at = ViewArms.cornered(torchCfg.Eye.At, cam.FieldOfView, size.X / math.max(1, size.Y))
		local up: Vector3 = torchCfg.Eye.Way.Unit
		local back = (Vector3.zAxis - up * up.Z).Unit
		-- (its place is given from the camera, as the shield's is)
		local before = (cam.Focus.Position - cam.CFrame.Position).Magnitude
		local want = CFrame.fromMatrix(at + Vector3.new(0, 0, if before < 1 then before else 0), up:Cross(back), up, back)
		want = ViewArms.carried(body.torchSway, want, body.phase + 0.5, step, 0.3)
		local shoulder = Vector3.new(-SHOULDER.X, SHOULDER.Y, SHOULDER.Z)
		local seat = ViewArms.place(rig, shown, "Left", torchCfg.InHand, toChest * want, toChest * shoulder, toChest:VectorToWorldSpace(torchCfg.Eye.Elbow))
		if seat then
			laid.Left = { seat = seat, weight = insideWeight * smooth(body.torch) }
		end
	end
	for _, side in { "Right", "Left" } do
		local part = side .. "UpperArm"
		local a0 = rig.a0[part]
		if a0 then
			local put = laid[side]
			local share = if put then put.weight else 0
			-- (the arm swings about its own shoulder: only the turn of `q` is taken, as the joint always took it)
			local swung = (a0:Inverse() * q * a0).Rotation * (pose[part] or IDENTITY)
			local seat = follow * a0
			if put and share > 0 then
				if share < 1 then
					shown[part] = swung:Lerp(shown[part] or IDENTITY, share)
					for _, more in { side .. "LowerArm", side .. "Hand" } do
						shown[more] = (pose[more] or IDENTITY):Lerp(shown[more] or IDENTITY, share)
					end
				end
				seatShoulder(rig, part, seat:Lerp(put.seat, share))
			else
				seatShoulder(rig, part, seat)
				shown[part] = swung
				for _, more in { side .. "LowerArm", side .. "Hand" } do
					shown[more] = pose[more]
				end
			end
		end
	end
	return shown
end

-- Told of every foot coming down, any body's (AudioController plays a step, FrightController may let it be followed by another):
-- how much it runs and how ducked it is.
type StepHeard = (character: Model, run: number, duck: number) -> ()
local stepHeard: { StepHeard } = {}
function BodyAnimController.onStep(fn: StepHeard)
	table.insert(stepHeard, fn)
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
	if body.character:GetAttribute("ScenePose") ~= nil then
		-- (held where it is by whoever gave it the pose: on the hill, or in a cart with nothing under it for a moment)
		body.airAt = nil
		return "idle"
	end
	local state = if body.mine then humanoid:GetState() else nil
	if humanoid.Sit then
		body.airAt = nil
		return "sit"
	end
	if state == Enum.HumanoidStateType.Climbing then
		body.airAt = nil
		return "climb"
	end
	if state == Enum.HumanoidStateType.Swimming or Lake.has(body.root.Position, Lake.level()) then
		body.airAt = nil
		return if along < TREAD_BELOW then "tread" else "swim"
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
			body.bump = body.landed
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
			-- (in the miners' cart one ducks where one sits)
			if body.scenePose == "ride" and body.duck > 0.001 then
				table.clear(scratchB)
				ClipPlayer.sample(clips.pose_duck, layer.time, scratchB, 1)
				mix(out, scratchB, sceneW * body.duck)
			end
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
		if name == "swim" then
			-- (one swims the way one goes, wherever one looks: the whole of the body is turned)
			out.LowerTorso = CFrame.Angles(0, math.atan2(-body.aside, body.ahead), 0) * (out.LowerTorso or IDENTITY)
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
	if #stepHeard > 0 and want == "move" and body.moving > 0.5 and onGround(body) then
		if (before < 0.5 and body.phase >= 0.5) or body.phase < before then
			for _, fn in stepHeard do
				task.spawn(fn, body.character, body.run, body.duck)
			end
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
-- A blade in this body's hand, held as it is held at rest.
local function newBlade(now: number): Blade
	local function hand(eye: boolean): SwordMoves.Hand
		local h = SwordMoves.hand()
		SwordMoves.guard(eye, now, {}, h)
		return h
	end
	return {
		eye = hand(true),
		body = hand(false),
		eyeGuard = hand(true),
		bodyGuard = hand(false),
		eyeRun = nil,
		bodyRun = nil,
		mood = {},
		at = -math.huge,
		rate = 1,
		began = 0,
		busy = now,
		carried = Vector3.zero,
		sway = ViewArms.sway(),
		calm = 1,
		wall = 0,
	}
end

-- One of SwordMoves' moves, begun wherever the blade is.
local function bladeMove(body: Body, name: string, rate: number, now: number)
	local b = body.blade
	local eye, own = SwordMoves.EYE[name], SwordMoves.BODY[name]
	if not (b and eye and own) then
		return
	end
	b.eyeRun = SwordMoves.begin(eye, b.eye)
	b.bodyRun = SwordMoves.begin(own, b.body)
	b.busy, b.began = now, now
	body.action = { name = name, clip = nil, track = nil, length = 0, start = now, rate = rate, stay = false, after = nil }
end

local function readWeapon(body: Body, now: number)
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
		body.blade = nil
	end
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	if kind and kind.blade and body.blade == nil then
		body.blade = newBlade(now)
	end
	if drawn ~= body.drawn then
		body.drawn = drawn
		if not drawn then
			body.action = nil
		elseif kind and kind.blade and body.blade and now - body.taken > 1.5 then
			-- out of the scabbard, up behind and over into the guard (not a body that is first seen with it drawn)
			local b = body.blade :: Blade
			for _, h in { b.eye, b.body } do
				h.p = if h == b.eye then SwordMoves.HIP_EYE else SwordMoves.HIP_BODY
				h.d = SwordMoves.HIP_LOOK.Unit
				h.x = Vector3.new(0, 0.86, 0.5).Unit
				h.vp, h.vd = Vector3.zero, Vector3.zero
			end
			bladeMove(body, "sword_draw", 1, now)
		end
	end
	-- what a weapon that is laid in the hand needs to know about the hands (made once the weapon is there)
	local def = body.weaponId and gearCfg.Weapons[body.weaponId]
	if def and body.hold == nil and kind and (kind.tracks or kind.blade) then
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
	local length = if clip then clip.length else (track :: PlayerActionAnims.Track).length
	body.action = { name = name, clip = clip, track = track, length = length, start = os.clock(), rate = rate, stay = stay, after = after }
end

local function attackRate(body: Body, kind: any): number
	local def = body.weaponId and weaponsCfg[body.weaponId]
	local cooldown = (def and def.Cooldown) or kind.pace
	return math.clamp(kind.pace / math.max(cooldown, 0.2), 0.45, 1.6)
end

-- Told of every swing of every body, when the blade is heard in the air and not at the click (AudioController).
local swingHeard: ((character: Model, move: string) -> ())? = nil
function BodyAnimController.onSwing(fn: (character: Model, move: string) -> ())
	swingHeard = fn
end

--[[
	THE STREAK of the blade: only while it strikes. Every weapon has one now: the stand-ins and the practice swords bring
	their own ("Swing"); one the developer made by hand gets one on this screen, along its real blade.
	It takes the light of the place it is in (in the dark there is nothing to see), and it is short: a blade moving too fast
	for the eye, not a ribbon.
]]
local STREAK = "SwingHere"

local function streakOf(body: Body): Trail?
	local model = body.weaponId and body.character:FindFirstChild("Weapon_" .. body.weaponId)
	local hilt = model and model:FindFirstChild("Hilt")
	if not (model and hilt and hilt:IsA("BasePart")) then
		return nil
	end
	local have = hilt:FindFirstChild(STREAK)
	if have and have:IsA("Trail") then
		return have
	end
	-- how far the blade goes from the hilt
	local tip = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local at = hilt.CFrame:ToObjectSpace(part.CFrame)
			local half = part.Size / 2
			tip = math.max(tip, at.Position.Y + math.abs(at.XVector.Y) * half.X + math.abs(at.YVector.Y) * half.Y + math.abs(at.ZVector.Y) * half.Z)
		end
	end
	if tip < 1 then
		return nil -- (still streaming in)
	end
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Name, to.Name = STREAK .. "From", STREAK .. "To"
	from.Position = Vector3.new(0, tip * 0.38, 0)
	to.Position = Vector3.new(0, tip * 0.985, 0)
	from.Parent, to.Parent = hilt, hilt
	local trail = Instance.new("Trail")
	trail.Name = STREAK
	trail.Attachment0, trail.Attachment1 = from, to
	trail.Color = ColorSequence.new(Color3.fromRGB(214, 220, 228))
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.4, 0.86), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 0.09
	trail.MinLength = 0.02
	trail.FaceCamera = false
	trail.LightInfluence = 1
	trail.LightEmission = 0.12
	trail.Enabled = false
	trail.Parent = hilt
	return trail
end

-- The sound and the streak of a cut, at the moment the blade is let go.
local function strike(body: Body, action: Action, heard: number, length: number)
	local rate = math.max(action.rate, 0.2)
	task.delay(heard / rate, function()
		if body.action ~= action or not body.character.Parent then
			return -- something else was begun, or he fell
		end
		if swingHeard then
			task.spawn(swingHeard, body.character, action.name)
		end
		local own = body.weaponId and body.character:FindFirstChild("Weapon_" .. body.weaponId)
		local old = own and own:FindFirstChild("Swing", true)
		local trail = if old and old:IsA("Trail") then old else streakOf(body)
		if trail then
			trail.Enabled = true
			task.delay(length / rate, function()
				if trail.Parent then
					trail.Enabled = false
				end
			end)
		end
	end)
end

local function swing(body: Body)
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	if not (kind and kind.attacks) then
		return
	end
	local rate = attackRate(body, kind)
	local now = os.clock()
	local b = body.blade
	if kind.blade and b then
		body.attack = SwordMoves.next(kind.attacks, body.attack, (now - b.at) * b.rate)
		b.at, b.rate = now, rate
		local name = kind.attacks[body.attack]
		bladeMove(body, name, rate, now)
		local move = SwordMoves.BODY[name]
		if body.action then
			strike(body, body.action, move.heard, 0.2)
		end
		return
	end
	body.attack = body.attack % #kind.attacks + 1
	play(body, kind.attacks[body.attack], rate, false, nil)
	if body.action then
		strike(body, body.action, 0.12, 0.3)
	end
end

-- Told of every bow drawn, loosed or let down, anybody's (AudioController). `seconds`: how long the full draw takes.
local bowHeard: ((character: Model, state: string, seconds: number) -> ())? = nil
function BodyAnimController.onBow(fn: (character: Model, state: string, seconds: number) -> ())
	bowHeard = fn
end

local function bow(body: Body, state: string)
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	if not (kind and kind.draw) then
		return
	end
	local def = body.weaponId and weaponsCfg[body.weaponId]
	local seconds = (def and def.DrawSeconds) or kind.pace
	if state == "draw" then
		play(body, kind.draw, kind.pace / math.max(seconds, 0.2), true, kind.aim)
	elseif state == "loose" then
		play(body, kind.loose, 1, false, nil)
	elseif state == "lower" then
		if body.action and (body.action.name == kind.draw or body.action.name == kind.aim) then
			play(body, kind.lower, 1, false, nil)
		end
	end
	if bowHeard then
		bowHeard(body.character, state, seconds)
	end
end

local scratchValues: { [string]: any } = {}

local wallRay = RaycastParams.new()
wallRay.FilterType = Enum.RaycastFilterType.Exclude

-- How near stone (or wood, or earth) is before your own eyes, in the way of a blade held out: 0 nothing .. 1 right there.
-- Bodies do not count: those are what the blade is for.
local function wallAhead(body: Body): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	wallRay.FilterDescendantsInstances = { body.character }
	local eyes = camera.CFrame
	local least = 6
	for _, way in { Vector3.new(0, 0, -6), Vector3.new(2.6, 0.6, -5.4) } do
		local hit = Workspace:Raycast(eyes.Position, eyes:VectorToWorldSpace(way), wallRay)
		if hit and hit.Instance.CanCollide then
			local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
			if not (model and model:FindFirstChildWhichIsA("Humanoid")) then
				least = math.min(least, hit.Distance)
			end
		end
	end
	return math.clamp((5.4 - least) / 2.6, 0, 1)
end

-- The blade, one frame on: where it is for your eyes and for everybody else's, and the hips and the feet under it.
-- `t` is how far the cut being made has got (nil: it is only held).
local function stepBlade(body: Body, b: Blade, dt: number, now: number, t: number?, pose: { [string]: CFrame })
	if t or body.guard > 0 then
		b.busy = now
	end
	local mood = b.mood
	mood.rest = moveToward(mood.rest or 0, if now - b.busy > REST_AFTER then 1 else 0, dt / 0.8)
	mood.duck = smooth(body.duck)
	mood.run = smooth(body.run * body.moving)
	mood.shield = smooth(body.guard)
	if body.mine and insideWeight > 0 then
		b.wall += (wallAhead(body) - b.wall) * math.min(1, dt * 9)
		mood.wall = smooth(b.wall)
	end
	b.calm = moveToward(b.calm, if t and t < 0.75 then 0.2 else 1, dt / 0.15)
	local function one(hand: SwordMoves.Hand, guard: SwordMoves.Hand, run: SwordMoves.Run?, eye: boolean)
		SwordMoves.guard(eye, now, mood, guard)
		local wasP, wasD = hand.p, hand.d
		if t and run then
			SwordMoves.sample(run, t, guard, hand)
		else
			hand.p, hand.d, hand.x = guard.p, guard.d, guard.x
			for field, value in guard.body do
				hand.body[field] = value
			end
		end
		SwordMoves.pace(hand, wasP, wasD, dt)
	end
	one(b.body, b.bodyGuard, b.bodyRun, false)
	if body.mine then
		one(b.eye, b.eyeGuard, b.eyeRun, true)
	end
	-- how far the walk and the crouch have taken the chest: the blade goes with it
	b.carried = ClipPlayer.chest(body.rig, pose).Position - ClipPlayer.chest(body.rig, {}).Position
	local on = smooth(body.holdOn)
	local standing = if body.state == "idle" or body.state == "move" then (1 - body.moving) * (1 - body.duck) * (1 - (body.scene or 0)) else 0
	WeaponPose.stance(body.rig, pose, b.body.body, on * (1 - (body.scene or 0)), standing)
end

local function stepHands(body: Body, dt: number, now: number, pose: { [string]: CFrame })
	readWeapon(body, now)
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
	local wet = body.state == "swim" or body.state == "tread" -- (the hands have the water to see to)
	body.lantern = moveToward(body.lantern, if inHand and not twoHands and not wet then 1 else 0, dt / 0.25)
	-- and a burning torch (the lantern is on the belt then, the shield on the back: World/TorchService)
	body.torch = moveToward(body.torch, if body.character:FindFirstChild("HeldTorch") and not wet then 1 else 0, dt / 0.25)

	-- the shield (World/ShieldService says where it is, and whether it is up)
	local character = body.character
	local onArm = character:GetAttribute("Shield") == "arm"
	body.shield = moveToward(body.shield, if onArm and not twoHands and not wet then 1 else 0, dt / 0.25)
	body.guard = moveToward(body.guard, if onArm and character:GetAttribute("Guarding") == true then 1 else 0, dt / shieldCfg.RaiseSeconds)
	body.knock = moveToward(body.knock, 0, dt / 0.28)
	local hits = character:GetAttribute("ShieldHit")
	if typeof(hits) == "number" and hits ~= body.shieldHit then
		if body.shieldHit ~= nil or hits == 1 then
			body.knock = 1
		end
		body.shieldHit = hits
	end

	body.holdOn = moveToward(body.holdOn, if body.drawn and body.kind ~= nil and not wet then 1 else 0, dt / HOLD_FADE)
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]

	-- the one move being done: has it ended?
	local action = body.action
	local t = 0
	if action then
		t = elapsed(action, now) * action.rate
		local ofBlade = action.clip == nil and action.track == nil
		local length = if ofBlade and body.blade and body.blade.bodyRun then body.blade.bodyRun.length else action.length
		if t >= length then
			if action.after then
				local nextTrack = PlayerActionAnims.track(action.after)
				body.action = if nextTrack then { name = action.after, track = nextTrack, length = nextTrack.length, start = now, rate = 1, stay = true } else nil
				action = body.action
				t = 0
			elseif action.stay or (action.track and action.track.looped) then
				-- held on its last key (or going round)
			else
				if not ofBlade then
					easeFromNow(body, EASE_IN) -- (a cut of a blade ends in the guard by itself)
				end
				body.action = nil
				action = nil
			end
		end
	end

	-- a blade
	local blade = body.blade
	if kind and kind.blade and blade and body.holdOn > 0 then
		stepBlade(body, blade, dt, now, if action and not (action.clip or action.track) then t else nil, pose)
	end
	if body.lantern > 0 then
		local clip = PlayerActionAnims.clip("lantern_hold")
		if clip then
			ClipPlayer.sample(clip, now, pose, smooth(body.lantern))
		end
	end
	if body.shield > 0 and body.knock > 0 then
		-- a blow on it: the chest gives (the arm: stepTwoHands)
		local k = body.knock * body.knock
		pose.UpperTorso = (pose.UpperTorso or IDENTITY) * CFrame.Angles(math.rad(5) * k, 0, 0)
	end
end

-- after the look: what is laid in the hands (a blade, the shield, a weapon for two hands), and the lantern's level hand
local function stepTwoHands(body: Body, now: number, pose: { [string]: CFrame })
	local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
	local hold = body.hold
	local blade = body.blade
	if kind and kind.blade and blade and hold and body.holdOn > 0 then
		local h = blade.body
		WeaponPose.blade(body.rig, pose, SwordMoves.frame(h.p, h.d, h.x), hold, body.pitch, BLADE_LOOK, blade.carried, smooth(body.holdOn))
	end
	if body.shield > 0 then
		local at = shieldCfg.Places.Body
		local up = smooth(body.guard)
		local want: CFrame = at.Low:Lerp(at.Run, smooth(body.run * body.moving)):Lerp(at.Up, up)
		local carried = if blade then blade.carried else ClipPlayer.chest(body.rig, pose).Position - ClipPlayer.chest(body.rig, {}).Position
		-- it breathes; a blow drives it back at the chest, and it comes out again; raised, it goes where the eyes go
		local k = body.knock * body.knock
		local breath = Vector3.new(0, 0.02 * math.sin(now * 1.3), 0)
		want = CFrame.new(carried + breath) * CFrame.new(0, 1.1, 0) * CFrame.Angles(body.pitch * (0.35 + 0.5 * up), 0, 0) * CFrame.new(0, -1.1, 0.4 * k) * want * CFrame.Angles(math.rad(12) * k, 0, 0)
		WeaponPose.shield(body.rig, pose, shieldCfg.Arm.At, want, smooth(body.shield))
	end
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
	if body.torch > 0 then
		local carried = if blade then blade.carried else ClipPlayer.chest(body.rig, pose).Position - ClipPlayer.chest(body.rig, {}).Position
		local breath = Vector3.new(0, 0.025 * math.sin(now * 1.1), 0)
		WeaponPose.torch(body.rig, pose, torchCfg.InHand, torchCfg.Carry.At + breath, torchCfg.Carry.Way, body.pitch, carried, smooth(body.torch))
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
	if body.state == "sit" or body.state == "climb" or body.state == "swim" then
		pitch *= 0.3
	end
	local lead = math.clamp(body.turn * look.LeadSeconds, -math.rad(look.LeadMax), math.rad(look.LeadMax))
	pose.UpperTorso = CFrame.Angles(pitch * look.Waist, 0, 0) * (pose.UpperTorso or IDENTITY)
	pose.Head = CFrame.Angles(pitch * look.Neck, lead, 0) * (pose.Head or IDENTITY)
	-- (a blade and a shield follow the look where they are laid in the hand: stepTwoHands)
	if body.lantern > 0 then
		pose.LeftUpperArm = CFrame.Angles(pitch * look.ArmShare * 0.8 * body.lantern, 0, 0) * (pose.LeftUpperArm or IDENTITY)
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
	-- a body of stone stands as it was when the light took it (Server/World/Trial/Stone)
	if body.character:GetAttribute("Stone") ~= nil and next(body.last) ~= nil then
		shouldersHome(body)
		ClipPlayer.write(body.rig, body.last, nil)
		return
	end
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
			torch = 0,
			shield = 0,
			guard = 0,
			knock = 0,
			shieldHit = nil,
			action = nil,
			attack = 0,
			blade = nil,
			shieldSway = ViewArms.sway(),
			torchSway = ViewArms.sway(),
			bump = 0,
			taken = os.clock(),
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
-- Told of each of your own cuts (ViewController: the picture follows the blade; HitFeelController: what it meets): which cut
-- of the weapon's row it is, by name, and how fast it goes. A callback, not a require: ViewController already requires this
-- module.
local ownCuts: { (move: string, rate: number, attack: number) -> () } = {}
function BodyAnimController.onLocalSwing(fn: (move: string, rate: number, attack: number) -> ())
	table.insert(ownCuts, fn)
end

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

-- Which way your last cut goes across the picture: 1 to the left .. -1 to the right (0: straight ahead).
function BodyAnimController.cutSide(): number
	local body = myBody()
	local kind = body and body.kind and PlayerActionAnims.KINDS[body.kind]
	if body and kind and kind.blade and body.attack > 0 then
		return SwordMoves.side(kind.attacks[body.attack])
	end
	return if body and body.attack % 2 == 0 then -1 else 1
end

-- The move your own blade is making: its name, how far it has got (seconds of it, less what it stood still in a body) and
-- when it began. Nil when it is only held.
function BodyAnimController.localCut(): (string?, number, number?)
	local body = myBody()
	local action = body and body.action
	if not (body and action and body.blade) or action.clip or action.track then
		return nil, 0, nil
	end
	local at = elapsed(action, os.clock()) * action.rate
	return action.name, at, body.blade.began
end

--[[
	A cut has met stone and nobody: the blade rings and is thrown back (HitFeelController sees it). Your own, or that of
	`character`. False if there is no cut being made just now.
]]
function BodyAnimController.rebound(character: Model?): boolean
	local body = if character then bodies[character] else myBody()
	local b = body and body.blade
	if not (body and b and body.action and PlayerActionAnims.CONTACT[body.action.name]) then
		return false
	end
	bladeMove(body, "sword_stone", 1, os.clock())
	return true
end

-- The cut `character` is making and the seconds until its edge gets there (0: it is there already). Nil when it makes none.
function BodyAnimController.contactOf(character: Model): (string?, number)
	local body = bodies[character]
	local action = body and body.action
	local at = action and PlayerActionAnims.CONTACT[action.name]
	if not (action and at) then
		return nil, 0
	end
	return action.name, math.clamp(at / math.max(action.rate, 0.2) - elapsed(action, os.clock()), 0, 0.9)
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
		local kind = body.kind and PlayerActionAnims.KINDS[body.kind]
		if kind and kind.attacks then
			for _, told in ownCuts do
				told(kind.attacks[body.attack], attackRate(body, kind), body.attack)
			end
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
	torchCfg = Config.get("PestHouse").Torch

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
