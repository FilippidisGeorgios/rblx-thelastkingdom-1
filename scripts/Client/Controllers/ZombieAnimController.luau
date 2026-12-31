--!strict
--[[
	ZombieAnimController
	Moves the dead: every body the server has tagged "TLK_Undead" is posed here, every frame, from the attributes the
	server writes on it:

	    State   Idle | Walk | Run | Aggro | Windup | Strike | Recover | Death | Block
	    Seq     counts state changes, so the same state twice still replays
	    Move    its speed, to scale a walk or a run to its pace
	    Variant 1..6, which way this body walks for life
	    HitCount goes up on every wound: the body is thrown (HitDir: which way the blow pushed, HitPower: how hard)
	    Fall    1..7, which fall it takes when it dies (8 and 9 are the King's: ZombieAnims.deathClips)
	    AttackKind  a unit that fights more than one way (the King) says which blow this is

	NOTHING is sent per frame. The server writes an attribute when the state changes and every client works out the
	picture from it, which is also why a body that streams in late arrives already doing the right thing.

	PLAYED WITH CLIPPLAYER (2026-11-14). The clips (Shared/Anim/ZombieAnims) are evaluated here and written onto the
	joints' Transform at PreSimulation, the way the player's own body is moved (Shared/Anim/ClipPlayer explains why:
	ids registered with KeyframeSequenceProvider play only in Studio, so until now the dead stood still in the published
	game). Layers, lowest first:
	    motion    standing, walking, running: worked out live, the feet planted in the world (Shared/Anim/ZombieMotion).
	              A crawler has clips here instead, cross-faded when they change
	    hold      the arms of a body that carries a weapon (ZombieAnims.STYLE): the motion leaves its arms alone
	    action    aggro, an attack, a block, a death (a death holds its last frame)
	    blow      the springs a wound kicks, and the head that follows you
	then THE WEAPON'S PATH and THE SECOND HAND: a weapon held in two hands (STYLE.twoHands) has a second grip, an
	Attachment "Grip2"; the other hand is put on it every frame (ArmIK), so whatever the clip does with the weapon hand,
	the other hand stays on the haft. LAST the legs: from wherever the hips have ended up to where the feet stand.

	THE BLOW IS FELT (2026-12-24). A body that has just been struck hangs still for a few hundredths of a second
	(`ZombieAnimController.hold`, called by HitFeelController for the local player's own hits) before it is thrown.

	THE SCRIBE (2026-12-25) is the one body that works: Shared/Anim/ScribeMotion bends him over his book and puts both his
	hands where the writing needs them.

	DISTANCE. A body further than ACTIVE_RANGE from the camera is not animated (rest pose). Nearer, it is posed every
	frame within NEAR, every second frame within MID, every third beyond.

	HE WHO STANDS (2026-12-30). A body may be taken out of all this and stood somewhere in ONE pose, for as long as somebody
	wants it so (`ZombieAnimController.stand`): the Huntsman of the King's Wood, whom nobody ever sees move
	(Client/Controllers/HuntsmanController).

	SMOOTH STEPS (2026-11-05). The server moves a body by setting its anchored root a few times a second, which reaches a
	client as a jump; within ACTIVE_RANGE every frame draws the root a little behind the server, between the last two
	places it sent. Only the picture changes: hits, reach and sight stay on the server's numbers.

	Place: client (boots in both places; nothing in the Hub carries the tag). Phase: Enemy AI / Presentation.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local ArmIK = require(ReplicatedStorage.Shared.Anim.ArmIK)
local PoseStep = require(ReplicatedStorage.Shared.Anim.PoseStep)
local ScribeMotion = require(ReplicatedStorage.Shared.Anim.ScribeMotion)
local CaptiveMotion = require(ReplicatedStorage.Shared.Anim.CaptiveMotion)
local BowMotion = require(ReplicatedStorage.Shared.Anim.BowMotion)
local ZombieAnims = require(ReplicatedStorage.Shared.Anim.ZombieAnims)
local ZombieMotion = require(ReplicatedStorage.Shared.Anim.ZombieMotion)
local BodyAnimController = require(script.Parent.BodyAnimController)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local ZombieAnimController = {}

ZombieAnimController.Name = "ZombieAnimController"

-- Told when a falling body comes down on the ground (HitFeelController: its thud and its dust).
ZombieAnimController.onFell = nil :: ((model: Model) -> ())?

local log = Logger.new("ZombieAnimController")

local TAG = "TLK_Undead"
local ACTIVE_RANGE = 170
local NEAR = 55
local MID = 105
local STEP_SECONDS = 0.25
local LOOK_RANGE = 48 -- how near a player must be for a body to look at them
local LIE_ON = 1.2 -- seconds a fallen body goes on being posed after its fall has ended
local CRAWL_PACE = 6 -- the speed the first crawl clip is authored for
local FADE = 0.2
local ACTION_IN = 0.08
local ACTION_OUT = 0.18

-- smooth steps: how far behind the server a body is drawn (a share of the gap between its updates, within limits)
local SMOOTH_SHARE = 1.15
local SMOOTH_MIN = 0.02
local SMOOTH_MAX = 0.2
local SMOOTH_SNAP = 12 -- studs: a longer jump is a teleport, shown at once

local IDENTITY = CFrame.new()

type Clip = ClipPlayer.Clip
type Snapshot = { t: number, cf: CFrame }

--[[
	One who stands: `at`, where he is drawn (nil: where the server has him, a little late as all are); `make`, his pose there and
	how open his hands are (ZombieMotion.fingers), worked out once for every time `again` is set.
]]
export type Stand = {
	at: CFrame?,
	again: boolean,
	make: (rig: ClipPlayer.Rig, at: CFrame) -> ({ [string]: CFrame }, { [string]: number }),
}

type Layer = {
	clip: Clip,
	t: number,
	speed: number,
	w: number, -- its weight now
	fade: number, -- seconds to come in
	out: boolean, -- going out
	hold: boolean, -- a one-shot that stays on its last frame (a death, a block)
}

type Cloth = { joint: Motor6D, kind: string, front: number, index: number, angle: number, vel: number, side: number, sideVel: number }

type Agent = {
	model: Model,
	rig: ClipPlayer.Rig?,
	kind: string,
	variant: number,
	number: number, -- its own number, for its own rhythm
	empty: boolean, -- nothing in its hands, though it was built to hold something (attribute Unarmed)
	style: { hold: string, twoHands: string? }?,
	crawler: number, -- 0 standing, 1 the first (legless) crawler, 2 the second
	seq: number,
	hits: number,
	active: boolean,
	connections: { RBXScriptConnection },
	jitter: number, -- this body's own pace, a little off everyone else's
	nextStumble: number,
	base: Layer?,
	baseOld: Layer?,
	baseKey: string?,
	holdLayer: Layer?,
	action: Layer?,
	motion: ZombieMotion.Motion?,
	captive: CaptiveMotion.Captive?, -- one tied to a chair (Shared/Anim/CaptiveMotion): the whole body is its own
	leave: { pose: { [string]: CFrame }, t: number }?, -- the pose he had when he was let go, blended out of
	scribe: ScribeMotion.Scribe?, -- the one who writes (attribute Work = "write")
	nextTry: number,
	steps: { ZombieAnims.Step }?, -- the feet of the attack that is running
	fallen: number, -- seconds since its fall ended
	dead: boolean,
	thudded: boolean, -- it has come down on the ground
	alive: boolean, -- it is down but not dead: it goes on breathing
	heldUntil: number, -- it hangs still until then (a blow has just landed)
	watching: BasePart?, -- the head it is looking at
	pose: { [string]: CFrame },
	every: number, -- posed every this many frames
	waited: number, -- seconds since it was last posed
	-- the second hand
	grip2: Attachment?,
	gripHand: BasePart?,
	held: { ZombieMotion.Held }, -- what is in its hands, for when it falls
	-- the weapon's path during an attack or a block (per hand), and each fist's rest frame in the chest's space
	bow: BowMotion.Bow?, -- an archer's: his arms, his string and his arrow (Shared/Anim/BowMotion)
	actionGrips: { [string]: any }?,
	actionHands: { [string]: { ZombieMotion.HandKey } }?, -- where the bare hands go during an attack
	blockGrips: boolean,
	restFist: { [string]: CFrame },
	fists: { [string]: Attachment },
	-- cloth that sways (the King's skirt and cape: Motor6Ds named Cloth*), and how the body moved last frame
	cloth: { Cloth },
	lastPos: Vector3?,
	lastLook: Vector3?,
	-- smooth steps
	snaps: { Snapshot },
	gap: number,
	written: CFrame?,
	stand: Stand?, -- he is no more moved than a statue
}

local set: ZombieAnims.Set? = nil
local built = 0 -- bodies set up so far (each one's motion starts from its own number)
local sway: (Agent, number) -> ()
local guard: (Agent) -> ()
local agents: { [Model]: Agent } = {}
local frame = 0

--==========================================================================
-- Layers
--==========================================================================
local function layer(clip: Clip, speed: number?, fade: number?, hold: boolean?, desync: boolean?): Layer
	return {
		clip = clip,
		t = if desync and clip.looped and clip.length > 0 then math.random() * clip.length else 0,
		speed = speed or 1,
		w = 0,
		fade = fade or FADE,
		out = false,
		hold = hold == true,
	}
end

local function setBase(agent: Agent, key: string, clip: Clip, speed: number)
	if agent.baseKey == key and agent.base then
		agent.base.speed = speed
		return
	end
	agent.baseOld = agent.base
	agent.base = layer(clip, speed, FADE, false, true)
	agent.baseKey = key
end

local function setAction(agent: Agent, clip: Clip, hold: boolean?, fade: number?)
	agent.action = layer(clip, 1, fade or ACTION_IN, hold, false)
	agent.steps = nil
	if agent.motion then
		agent.motion.lunge = nil
	end
end

local function armed(agent: Agent): boolean
	return agent.style ~= nil
end

local function seqOf(model: Model): number
	local n = model:GetAttribute("Seq")
	return if typeof(n) == "number" then n else 0
end

--[[
	Brings the body to whatever its State says it is doing right now.
]]
local function apply(agent: Agent)
	local s = set
	if not s then
		return
	end
	local model = agent.model
	local state = model:GetAttribute("State")
	local pace = model:GetAttribute("Move")
	local move = if typeof(pace) == "number" then pace else 0
	local held = armed(agent)

	if agent.crawler > 0 and (state == "Walk" or state == "Run") then
		if agent.crawler == 2 then
			setBase(agent, "crawl2", s.crawl2, math.max(0.45, move / ZombieAnims.CRAWL2_PACE) * agent.jitter)
		else
			setBase(agent, "crawl", s.crawl, math.max(0.5, move / CRAWL_PACE) * agent.jitter)
		end
	elseif state == "Idle" and agent.crawler > 0 then
		if agent.crawler == 2 then
			setBase(agent, "idle", s.crawl2Idle, 1)
		else
			setBase(agent, "crawl", s.crawl, 0.12)
		end
	elseif state == "Aggro" then
		local cries = if held then s.aggroArmed else s.aggro
		setAction(agent, cries[(agent.number + seqOf(model)) % #cries + 1])
		agent.actionGrips, agent.actionHands = nil, nil
		agent.blockGrips = false
	elseif state == "Windup" then
		-- a unit that fights more than one way says which one it is doing right now
		local override = model:GetAttribute("AttackKind")
		local kindName = if typeof(override) == "string" then override else s.kindOf[agent.kind]
		local variants = ZombieAnims.VARIANTS[agent.kind]
		if typeof(override) ~= "string" and variants then
			-- by the server's own count, so everybody sees the same blow
			kindName = variants[(agent.variant + seqOf(model)) % #variants + 1]
		end
		local name = ZombieAnims.of(s, kindName or "shove", agent.kind)
		local clip = s.attack[name] or s.attack.shove
		setAction(agent, clip)
		agent.steps = s.steps[name]
		agent.actionGrips = s.grips[name]
		agent.actionHands = if held or agent.crawler == 1 then nil else s.hands[name]
		agent.blockGrips = false
		if agent.bow then
			BowMotion.draw(agent.bow, s.windup[name] or 0.9)
		end
	elseif state == "Death" then
		local fall = model:GetAttribute("Fall")
		local n = if typeof(fall) == "number" then math.clamp(fall, 1, #s.death) else 1
		local clip = if agent.crawler == 2 then s.crawlDeath2 elseif agent.crawler == 1 then s.crawlDeath else s.death[n]
		local before = agent.action
		local again = before ~= nil and before.hold and agent.dead
		setAction(agent, clip, true, 0.05)
		if again and agent.action then
			agent.action.w = 1 -- from one fall into the next (the King, let go): the second begins where the first ended
		end
		agent.dead = true
		agent.alive = agent.crawler == 0 and ZombieAnims.ALIVE_AFTER[n] == true
		agent.actionGrips, agent.actionHands = nil, nil
		agent.blockGrips = false
		agent.fallen = 0
		-- nothing goes on walking or holding under a fall
		agent.baseOld, agent.holdLayer = nil, nil
		if agent.base then
			agent.base.speed = 0
		end
	end
	if agent.bow then
		if state == "Strike" then
			BowMotion.loose(agent.bow)
		elseif state == "Death" then
			BowMotion.drop(agent.bow)
		end
	end
	-- Strike and Recover belong to the attack clip already running. A state the action does not belong to fades it.
	if agent.action and state ~= "Windup" and state ~= "Strike" and state ~= "Recover" and state ~= "Aggro" and state ~= "Death" and model:GetAttribute("Guard") ~= "face" then
		if agent.action.hold then
			agent.action.out = true
		end
	end
	if model:GetAttribute("Guard") == "face" then
		guard(agent) -- (it is still light: the arms stay up, or come up again)
	end
end

--[[
	The server's "Guard": true is the King's shield up, a held block over whatever the body is doing; "face" are the arms of a
	dead one with empty hands before its face, in a light it cannot bear (Server/World/Trial/PestHouse). An attack ends both.
]]
function guard(agent: Agent)
	local s = set
	if not s or not s.attack.block then
		return
	end
	local state, how = agent.model:GetAttribute("State"), agent.model:GetAttribute("Guard")
	local busy = state == "Death" or state == "Windup" or state == "Strike"
	local shade, now = s.attack.shade, agent.action
	if how == "face" and not busy then
		if now and now.clip == shade and not now.out then
			return
		end
		setAction(agent, shade, true, ZombieAnims.SHADE_IN)
		agent.actionGrips, agent.actionHands = nil, if armed(agent) then nil else s.hands.shade
		agent.blockGrips = false
	elseif how ~= "face" and now and now.clip == shade then
		now.out = true
	elseif how == true and not busy then
		setAction(agent, s.attack.block, true, ZombieAnims.BLOCK_IN)
		agent.actionGrips, agent.actionHands = nil, nil
		agent.blockGrips = true
	elseif agent.blockGrips and agent.action then
		agent.action.out = true
	end
end

-- A wound: the body is pushed the way the blow went, as hard as it was.
local function flinch(agent: Agent)
	local motion, root = agent.motion, agent.model.PrimaryPart
	if not motion or not root then
		return
	end
	local dir = agent.model:GetAttribute("HitDir")
	local power = agent.model:GetAttribute("HitPower")
	ZombieMotion.hit(motion, root.CFrame, if typeof(dir) == "Vector3" then dir else -root.CFrame.LookVector, if typeof(power) == "number" then power else 0.7)
end

-- Now and then a walking body stumbles: a knee gives, it is thrown forward and catches itself.
local function maybeStumble(agent: Agent, now: number)
	if not agent.active or agent.crawler > 0 or now < agent.nextStumble then
		return
	end
	agent.nextStumble = now + 6 + math.random() * 9
	local motion, root = agent.motion, agent.model.PrimaryPart
	if motion and root and agent.model:GetAttribute("State") == "Walk" and not motion.style.living then
		motion.springs.bob.v -= 3.2 * motion.scale
		ZombieMotion.hit(motion, root.CFrame, root.CFrame.LookVector, 0.32 + math.random() * 0.3)
	end
end

-- Advances a layer by dt; returns false when it has gone.
local function advance(l: Layer, dt: number): boolean
	l.t += dt * l.speed
	if l.out then
		l.w -= dt / ACTION_OUT
		return l.w > 0
	end
	l.w = math.min(1, l.w + dt / math.max(l.fade, 1e-3))
	if not l.clip.looped and l.t >= l.clip.length then
		if l.hold then
			l.t = l.clip.length
		else
			l.out = true
		end
	end
	return true
end

--==========================================================================
-- The second hand on the haft
--==========================================================================
--[[
	`side` hand onto the grip `grip2` of the weapon welded in the other hand. Everything in the chest's space. The hand's
	X runs along the haft (its thumb toward the tip), its Y (toward the wrist) toward the shoulder.
]]
local function secondHand(agent: Agent, side: string)
	local rig = agent.rig
	local grip2 = agent.grip2
	local holder = agent.gripHand
	if not (rig and grip2 and holder) then
		return
	end
	local pose = agent.pose
	local other = if side == "Left" then "Right" else "Left"
	local handName = side .. "Hand"
	local hand = agent.model:FindFirstChild(handName)
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	-- the weapon hand under this pose, then the grip on the haft
	local weaponHand = ClipPlayer.hand(rig, pose, other)
	local gripPart = grip2.Parent :: BasePart
	local offset = holder.CFrame:ToObjectSpace(gripPart.CFrame) * grip2.CFrame
	local grip = weaponHand * offset
	local p = grip.Position
	local along = grip.RightVector
	-- the fist's frame on the haft (tools/zombie/Grip): X along the haft toward the business end, Y away from the
	-- shoulder (the forearm comes from there); the hand follows from the "Fist" Attachment its fingers were built round
	local fist = hand:FindFirstChild("Fist")
	if not (fist and fist:IsA("Attachment")) then
		return
	end
	local shoulder = (rig.a0[side .. "UpperArm"] or IDENTITY).Position
	local away = p - shoulder
	local y = away - along * away:Dot(along)
	if y.Magnitude < 1e-3 then
		return
	end
	y = y.Unit
	local fistFrame = CFrame.fromMatrix(p, along, y, along:Cross(y))
	local handCF = fistFrame * fist.CFrame:Inverse()
	ArmIK.solve(rig, pose, side, handCF, Vector3.new(if side == "Left" then -0.7 else 0.7, -1, 0.3))
end

--==========================================================================
-- Posing
--==========================================================================
--[[
	THE CLOTH (2026-11-14, the developer: "when he moves, it moves"). Each cloth joint is a damped spring toward an angle
	that comes from how the body is moving: the cape streams back as he walks and runs and swings out on a turn, its lower
	half later and further; the skirt's front panels are kicked forward by the stride and its back panels trail. The body's
	motion is read from its own root, frame to frame (what this client draws), so nothing is sent.
]]
local CLOTH_K = 55 -- stiffness
local CLOTH_C = 8.5 -- damping

function sway(agent: Agent, dt: number)
	local root = agent.model.PrimaryPart
	if not root then
		return
	end
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	local cf = agent.written or root.CFrame -- as drawn (see compose)
	local pos, look = cf.Position, cf.LookVector
	local fwd, side, yawRate = 0, 0, 0
	if agent.lastPos and agent.lastLook then
		local v = (pos - agent.lastPos :: Vector3) / dt
		if v.Magnitude < 60 then -- not a teleport
			fwd = v:Dot(look)
			side = v:Dot(cf.RightVector)
		end
		local a = agent.lastLook :: Vector3
		yawRate = math.atan2(a:Cross(look).Y, a:Dot(look)) / dt
	end
	agent.lastPos, agent.lastLook = pos, look
	local walking = math.clamp(math.abs(fwd) / 8, 0, 1)
	local phase = os.clock() * (2 + 0.35 * math.abs(fwd))
	for _, c in agent.cloth do
		local target, sideTarget = 0, 0
		if c.kind == "capeA" then
			target = -math.clamp(fwd * 2.4, -6, 38) - 3 * walking * math.sin(phase + c.index * 0.7)
			sideTarget = math.clamp(-side * 1.8 - yawRate * 9, -20, 20)
		elseif c.kind == "capeB" then
			target = -math.clamp(fwd * 1.6, -4, 26) - 5 * walking * math.sin(phase + 1.1 + c.index * 0.9)
			sideTarget = math.clamp(-side * 1.2 - yawRate * 6, -16, 16)
		elseif c.kind == "skirt" then
			local stride = 7 * walking * math.sin(phase * 1.6 + (c.index % 2) * math.pi)
			if c.front > 0 then
				target = c.front * (math.clamp(fwd * 1.1, -4, 12) + math.max(0, stride))
			else
				target = c.front * (math.clamp(fwd * 1.4, -4, 16) + 2 * walking)
			end
			sideTarget = math.clamp(-yawRate * 4, -8, 8)
		end
		c.vel += (CLOTH_K * (target - c.angle) - CLOTH_C * c.vel) * dt
		c.angle += c.vel * dt
		c.sideVel += (CLOTH_K * (sideTarget - c.side) - CLOTH_C * c.sideVel) * dt
		c.side += c.sideVel * dt
		c.joint.Transform = CFrame.Angles(math.rad(c.angle), 0, math.rad(c.side))
	end
end

-- What a foot may stand on: the ground and the castle, nothing that moves.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.RespectCanCollide = true

local function ground(p: Vector3): number?
	local hit = Workspace:Raycast(p + Vector3.new(0, 1.3, 0), Vector3.new(0, -2.8, 0), groundParams)
	return if hit then hit.Position.Y else nil
end

-- The clips of the dead and the ground under a foot, for the bodies that only one player sees (Shared/Fear/Shades).
function ZombieAnimController.clips(): ZombieAnims.Set?
	return set
end
function ZombieAnimController.ground(p: Vector3): number?
	return ground(p)
end

local LOOK: { [string]: number } = { Idle = 0.7, Walk = 0.9, Run = 0.9, Aggro = 0.4, Windup = 0.5, Strike = 0.25, Recover = 0.5 }

local function compose(agent: Agent, dt: number)
	local rig, motion, root = agent.rig, agent.motion, agent.model.PrimaryPart
	if not rig or not motion or not root then
		return
	end
	local pose = agent.pose
	local state = agent.model:GetAttribute("State")
	local dying = agent.dead
	local a = agent.action
	if dying and a and a.w >= 1 and a.t >= a.clip.length and not agent.alive then
		-- fallen: once everything has come to rest there is nothing left to work out
		agent.fallen += dt
		if agent.fallen > LIE_ON then
			return
		end
	end
	-- WHERE IT IS DRAWN, not where its root says it is at this moment (2026-12-25). The server's next position arrives
	-- between the picture and the physics step, some 0.4 studs ahead of the picture; `smooth` puts the root back before the
	-- next picture is drawn. Read here, every second picture had its feet worked out for a body somewhere else, going at
	-- 40 studs a second: strides twice as long as the legs, and hips sunk to the ground to reach them.
	local at = agent.written or root.CFrame
	if agent.model:GetAttribute("Work") == "bound" then
		if not agent.captive and os.clock() > agent.nextTry then
			agent.nextTry = os.clock() + 0.5
			agent.captive = CaptiveMotion.new(agent.model, rig, agent.number) -- nil until his chair has streamed in
		end
		local captive = agent.captive
		if captive then
			local seen = agent.watching
			table.clear(pose)
			CaptiveMotion.compose(captive, rig, pose, dt, at, if seen and seen.Parent and (seen.Position - at.Position).Magnitude < 26 then seen.Position else nil)
			ClipPlayer.write(rig, pose)
			if #agent.cloth > 0 then
				sway(agent, dt)
			end
			return
		end
	elseif agent.captive then
		-- up and free: from here he stands and walks as anyone does
		agent.captive = nil
		agent.leave = { pose = table.clone(pose), t = 0 }
		ZombieMotion.reset(motion, at)
	end
	table.clear(pose)
	local held = armed(agent)
	if agent.crawler > 0 then
		-- a crawler: clips, cross-faded
		local old, base = agent.baseOld, agent.base
		if old then
			advance(old, dt)
			ClipPlayer.sample(old.clip, old.t, pose, 1)
		end
		if base then
			advance(base, dt)
			ClipPlayer.sample(base.clip, base.t, pose, if old then base.w else 1)
			if base.w >= 1 then
				agent.baseOld = nil
			end
		end
	elseif not (dying and a and a.w >= 1) then
		ZombieMotion.body(motion, pose, dt, at, held, if agent.every == 1 then ground else nil)
		if agent.empty or motion.hangs then
			ZombieMotion.hang(motion, rig, pose)
		end
		if dying then
			ZombieMotion.legs(motion, rig, pose, dt, at) -- the fall is blended in from how it stood
		end
	end
	-- the arms' hold
	local h = agent.holdLayer
	if h then
		advance(h, dt)
		ClipPlayer.sample(h.clip, h.t, pose, 1)
	end
	-- an action over it all, and its feet
	if a then
		local room = 1
		if advance(a, dt) then
			ClipPlayer.sample(a.clip, a.t, pose, a.w)
			local goal = agent.watching
			if agent.actionHands and motion.hangs and agent.crawler == 0 and not dying and goal and goal.Parent then
				room = ZombieMotion.room(motion, pose, at, goal.Position) -- no further forward than there is room for
			end
		else
			agent.action = nil
		end
		local steps = agent.steps
		if steps then
			for _, st in steps do
				if a.t >= st.at then
					motion.lunge = if st.forward > 0 and agent.action then { side = st.foot, forward = st.forward * motion.scale * room, dur = st.dur } else nil
				end
			end
			if not agent.action then
				agent.steps = nil
				motion.lunge = nil
			end
		end
	end
	if dying and agent.alive and a then
		-- on his knees: hard, uneven breaths
		local t = os.clock()
		local breath = (math.sin(t * 2.3) + 0.4 * math.sin(t * 5.1 + 1)) * math.clamp((a.t - 1) / 2, 0, 1)
		pose.UpperTorso = (pose.UpperTorso or CFrame.identity) * CFrame.Angles(math.rad(2.6) * breath, 0, 0)
		pose.Head = (pose.Head or CFrame.identity) * CFrame.Angles(math.rad(-1.8) * breath, 0, 0)
	end
	ZombieMotion.react(motion, pose, dt, held)
	local watching = agent.watching
	local writes = agent.model:GetAttribute("Work") == "write"
	if writes and not agent.scribe and os.clock() > agent.nextTry then
		agent.nextTry = os.clock() + 0.5
		agent.scribe = ScribeMotion.new(agent.model) -- nil until his desk has streamed in
	end
	local hides = agent.action ~= nil and set ~= nil and agent.action.clip == set.attack.shade -- (a face that is hidden looks at nobody)
	ZombieMotion.look(motion, rig, pose, dt, at, if agent.scribe or hides then nil elseif watching and watching.Parent then watching.Position else nil, if dying then (if agent.alive then 0.45 else 0) else (LOOK[state :: any] or 0.6))
	-- the weapon's path: each fist along its track (an attack) or to its guard (a block), blended by the action's weight
	local act = agent.action
	if act and (agent.actionGrips or agent.blockGrips) then
		for side, rest in agent.restFist do
			local p, yaw, pitch, roll
			if agent.blockGrips then
				local g = ZombieAnims.BLOCK_GRIP[side]
				if g then
					local f = math.clamp(act.t / ZombieAnims.BLOCK_IN, 0, 1)
					f = f * f * (3 - 2 * f)
					p, yaw, pitch, roll = g.p * f, (g.yaw or 0) * f, (g.pitch or 0) * f, (g.roll or 0) * f
				end
			else
				local keys = (agent.actionGrips :: any)[side]
				if keys then
					p, yaw, pitch, roll = ZombieAnims.sampleGrip(ClipPlayer, keys, act.t)
				end
			end
			local fist = agent.fists[side]
			if p and fist then
				local target = CFrame.new(rest.Position + p)
					* CFrame.fromAxisAngle(Vector3.yAxis, math.rad(yaw))
					* CFrame.fromAxisAngle(Vector3.xAxis, math.rad(pitch))
					* rest.Rotation
					* CFrame.Angles(math.rad(roll), 0, 0)
				local handChest = target * fist.CFrame:Inverse()
				local names = { side .. "UpperArm", side .. "LowerArm", side .. "Hand" }
				local before = { pose[names[1]] or IDENTITY, pose[names[2]] or IDENTITY, pose[names[3]] or IDENTITY }
				ArmIK.solve(rig, pose, side, handChest, Vector3.new(if side == "Left" then -0.8 else 0.8, -1, 0.3))
				if act.w < 1 then
					for i, n in names do
						pose[n] = before[i]:Lerp(pose[n] or IDENTITY, act.w)
					end
				end
			end
		end
	end
	-- the second hand
	local style = agent.style
	if style and style.twoHands and not dying then
		secondHand(agent, style.twoHands)
	end
	if agent.crawler == 0 then
		if dying then
			local before = motion.down
			ZombieMotion.lie(motion, rig, pose, if a then a.w else 1, dt, agent.held)
			if before == 0 and motion.down > 0 and not agent.thudded then
				agent.thudded = true
				local told = ZombieAnimController.onFell
				if told then
					task.spawn(told, agent.model)
				end
			end
		else
			ZombieMotion.legs(motion, rig, pose, dt, at)
		end
	end
	-- the bare hands of a blow, after the legs (they move the hips): to where you are, and the fingers with them
	local open = nil
	if agent.crawler == 2 and motion.hangs and not dying then
		-- the crawler's one hand: down on its spot of the floor while the body is dragged past it
		local crawl, old, base = set and set.crawl2, agent.baseOld, agent.base
		if crawl and base and base.clip == crawl then
			open = ZombieMotion.hands(motion, rig, pose, at, ZombieAnims.CRAWL_HAND, base.t % crawl.length, if old then base.w else 1, nil)
		elseif crawl and old and base and old.clip == crawl then
			open = ZombieMotion.hands(motion, rig, pose, at, ZombieAnims.CRAWL_HAND, old.t % crawl.length, 1 - base.w, nil)
		end
	end
	local hands = agent.actionHands
	if act and hands and not dying and motion.hangs then
		open = ZombieMotion.hands(motion, rig, pose, at, hands, act.t, act.w, if watching and watching.Parent then watching.Position - Vector3.new(0, 1.25, 0) else nil)
	end
	local bow = agent.bow
	if bow and not dying then
		open = BowMotion.compose(bow, motion, rig, pose, dt, at, if watching and watching.Parent then watching.Position - Vector3.new(0, 1.2, 0) else nil)
	end
	if agent.every == 1 then
		ZombieMotion.fingers(motion, rig, dt, open)
	end
	if writes and agent.scribe then
		-- after the legs: his hands are put on the page, so nothing under them may move any more
		local near = watching and watching.Parent and (watching.Position - at.Position).Magnitude < 30
		ScribeMotion.compose(agent.scribe, rig, pose, dt, at, if near then (watching :: BasePart).Position else nil)
	end
	local leave = agent.leave
	if leave then
		leave.t += dt / 0.55
		local k = math.clamp(leave.t, 0, 1)
		k = k * k * (3 - 2 * k)
		for bone in rig.joints do
			pose[bone] = (leave.pose[bone] or IDENTITY):Lerp(pose[bone] or IDENTITY, k)
		end
		if leave.t >= 1 then
			agent.leave = nil
		end
	end
	ClipPlayer.write(rig, pose)
	if bow and not dying then
		BowMotion.thread(bow, rig, pose)
	end
	if #agent.cloth > 0 then
		sway(agent, dt)
	end
end

--==========================================================================
-- Smooth steps
--==========================================================================
local function samePlace(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and a.LookVector:Dot(b.LookVector) > 0.99999
end

local function smooth(agent: Agent, root: BasePart, now: number)
	local current = root.CFrame
	local snaps = agent.snaps
	if not agent.written or not samePlace(current, agent.written :: CFrame) then
		local last = snaps[#snaps]
		if last then
			local dt = now - last.t
			if dt > 0.005 and dt < 1 then
				agent.gap += (dt - agent.gap) * 0.2
			end
			if (current.Position - last.cf.Position).Magnitude > SMOOTH_SNAP then
				table.clear(snaps)
			end
		end
		table.insert(snaps, { t = now, cf = current })
		if #snaps > 4 then
			table.remove(snaps, 1)
		end
	end
	local stand = agent.stand
	if stand and stand.at then
		if not samePlace(current, stand.at :: CFrame) then
			root.CFrame = stand.at :: CFrame
		end
		agent.written = root.CFrame
		return
	end
	if #snaps < 2 then
		agent.written = current
		return
	end
	local at = now - math.clamp(agent.gap * SMOOTH_SHARE, SMOOTH_MIN, SMOOTH_MAX)
	local drawn = snaps[#snaps].cf
	for i = #snaps, 2, -1 do
		local a, b = snaps[i - 1], snaps[i]
		if at >= a.t then
			local span = b.t - a.t
			drawn = if span > 0 then a.cf:Lerp(b.cf, math.clamp((at - a.t) / span, 0, 1)) else b.cf
			break
		end
		drawn = a.cf
	end
	if not samePlace(drawn, current) then
		root.CFrame = drawn
	end
	agent.written = root.CFrame
end

local function release(agent: Agent)
	local root = agent.model.PrimaryPart
	local newest = agent.snaps[#agent.snaps]
	if root and newest and agent.written and samePlace(root.CFrame, agent.written :: CFrame) then
		root.CFrame = newest.cf
	end
	table.clear(agent.snaps)
	agent.written = nil
end

--==========================================================================
-- Bodies
--==========================================================================
-- How far whatever this fist holds goes out along the haft (the farthest end of any part that lies on that line).
local function reachOf(model: Model, fist: Attachment): number
	local cf, far = fist.WorldCFrame, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not ClipPlayer.JOINTS[d.Name] and d.Name ~= "HumanoidRootPart" then
			local p = cf:PointToObjectSpace(d.Position)
			if math.abs(p.Y) < 0.5 and math.abs(p.Z) < 0.5 then
				local h = d.Size / 2
				local x = cf.XVector
				far = math.max(far, p.X + math.abs(d.CFrame.XVector:Dot(x)) * h.X + math.abs(d.CFrame.YVector:Dot(x)) * h.Y + math.abs(d.CFrame.ZVector:Dot(x)) * h.Z)
			end
		end
	end
	return far
end

local function findRig(agent: Agent): ClipPlayer.Rig?
	if agent.rig and ClipPlayer.alive(agent.rig :: ClipPlayer.Rig) then
		return agent.rig
	end
	agent.rig = ClipPlayer.rig(agent.model, agent.crawler == 1)
	local root = agent.model.PrimaryPart
	if agent.rig and root then
		local motion = ZombieMotion.new(agent.rig :: ClipPlayer.Rig, root, agent.kind, agent.variant, agent.number)
		if agent.crawler > 0 then
			motion.feet = {} -- it has none to stand on
		end
		agent.motion = motion
	end
	-- cloth joints (tools/zombie/Garb): the skirt's panels and the cape's strips
	table.clear(agent.cloth)
	for _, d in agent.model:GetDescendants() do
		if d:IsA("Motor6D") and string.sub(d.Name, 1, 5) == "Cloth" then
			local skirt = string.match(d.Name, "^ClothSkirt(%d+)$")
			local cape, part = string.match(d.Name, "^ClothCape(%d+)([AB])$")
			local kind = if skirt then "skirt" elseif part == "A" then "capeA" elseif part == "B" then "capeB" else "other"
			local index = tonumber(skirt or cape) or 0
			-- a skirt panel's front-ness: 1 at the front of the body, -1 at the back (from where its hinge sits)
			local front = 0
			if skirt then
				local p = d.C0.Position
				local flat = Vector3.new(p.X, 0, p.Z)
				front = if flat.Magnitude > 1e-3 then -flat.Unit.Z else 0
			end
			table.insert(agent.cloth, { joint = d, kind = kind, front = front, index = index, angle = 0, vel = 0, side = 0, sideVel = 0 })
		end
	end
	-- each fist's rest frame, in the chest's space (the hold baked into the joints: tools/zombie/Hold)
	table.clear(agent.restFist)
	table.clear(agent.fists)
	table.clear(agent.held)
	if agent.rig then
		for _, side in { "Right", "Left" } do
			local hand = agent.model:FindFirstChild(side .. "Hand")
			local fist = hand and hand:FindFirstChild("Fist")
			if fist and fist:IsA("Attachment") then
				agent.fists[side] = fist
				agent.restFist[side] = ClipPlayer.hand(agent.rig :: ClipPlayer.Rig, {}, side) * fist.CFrame
				local reach = reachOf(agent.model, fist)
				if reach > 1 then
					table.insert(agent.held, { side = side, at = fist.Position, along = fist.CFrame.XVector, reach = reach })
				end
			end
		end
	end
	-- the bow, the string and the arrow of an archer (tools/zombie/Cast)
	agent.bow = if agent.rig then BowMotion.new(agent.model, agent.rig) else nil
	-- the weapon's second grip, if it holds one in two hands
	local style = agent.style
	if agent.rig and style and style.twoHands then
		local other = if style.twoHands == "Left" then "RightHand" else "LeftHand"
		local holder = agent.model:FindFirstChild(other)
		agent.gripHand = if holder and holder:IsA("BasePart") then holder else nil
		local g = agent.model:FindFirstChild("Grip2", true)
		agent.grip2 = if g and g:IsA("Attachment") then g else nil
	end
	return agent.rig
end

local function activate(agent: Agent, on: boolean)
	if agent.active == on then
		return
	end
	agent.active = on
	if on then
		if agent.motion then
			agent.motion.last = nil -- its feet are wherever it stands now
		end
		apply(agent)
	else
		if agent.rig then
			ClipPlayer.write(agent.rig :: ClipPlayer.Rig, {})
		end
		release(agent)
	end
end

local function remove(model: Model)
	local agent = agents[model]
	if not agent then
		return
	end
	agents[model] = nil
	for _, c in agent.connections do
		c:Disconnect()
	end
end

local function setup(instance: Instance)
	if not instance:IsA("Model") or agents[instance] then
		return
	end
	local model = instance
	local kind = model:GetAttribute("Unit") or model:GetAttribute("Type")
	local variant = model:GetAttribute("Variant")
	local hits = model:GetAttribute("HitCount")
	local crawlerVersion = model:GetAttribute("CrawlerVersion")
	local kindName = if typeof(kind) == "string" then kind else "undead_shambler"
	built += 1
	local agent: Agent = {
		model = model,
		rig = nil,
		kind = kindName,
		variant = if typeof(variant) == "number" then math.max(1, variant) else 1,
		number = built,
		empty = model:GetAttribute("Unarmed") == true,
		style = ZombieAnims.STYLE[kindName],
		crawler = if model:GetAttribute("Crawler") == true then (if crawlerVersion == 2 then 2 else 1) else 0,
		seq = -1,
		hits = if typeof(hits) == "number" then hits else 0,
		active = false,
		connections = {},
		jitter = 0.88 + math.random() * 0.24,
		nextStumble = os.clock() + 4 + math.random() * 8,
		base = nil,
		baseOld = nil,
		baseKey = nil,
		holdLayer = nil,
		action = nil,
		motion = nil,
		captive = nil,
		leave = nil,
		scribe = nil,
		nextTry = 0,
		steps = nil,
		fallen = 0,
		dead = false,
		thudded = false,
		alive = false,
		heldUntil = 0,
		watching = nil,
		pose = {},
		every = 1,
		waited = 0,
		grip2 = nil,
		gripHand = nil,
		held = {},
		bow = nil,
		actionGrips = nil,
		actionHands = nil,
		blockGrips = false,
		restFist = {},
		fists = {},
		cloth = {},
		lastPos = nil,
		lastLook = nil,
		snaps = {},
		gap = 0.05,
		written = nil,
		stand = nil,
	}
	if agent.crawler > 0 or model:GetAttribute("Unarmed") then
		agent.style = nil -- a crawler holds nothing, nor does one who was a prisoner
	end
	local s = set
	if s and agent.style then
		agent.holdLayer = layer(s.hold[agent.style.hold] or s.hold.tool, 1, 0, false, true)
	end
	agents[model] = agent

	table.insert(
		agent.connections,
		model:GetAttributeChangedSignal("Seq"):Connect(function()
			if not agent.active then
				return
			end
			-- the blow that killed it falls when the edge gets there, not when the server hears of it
			local wait = if model:GetAttribute("State") == "Death" and not agent.dead then BodyAnimController.blowDelay(model) else 0
			if wait > 0 then
				task.delay(wait, function()
					if agents[model] == agent and agent.active and not agent.dead then
						apply(agent)
					end
				end)
			else
				apply(agent)
			end
		end)
	)
	table.insert(
		agent.connections,
		model:GetAttributeChangedSignal("Move"):Connect(function()
			-- only the pace of a walk, a run or a crawl (re-applying would restart an attack in the middle)
			local state = model:GetAttribute("State")
			if agent.active and (state == "Walk" or state == "Run") then
				apply(agent)
			end
		end)
	)
	table.insert(
		agent.connections,
		model:GetAttributeChangedSignal("Guard"):Connect(function()
			if agent.active then
				guard(agent)
			end
		end)
	)
	table.insert(
		agent.connections,
		model:GetAttributeChangedSignal("HitCount"):Connect(function()
			local n = model:GetAttribute("HitCount")
			if typeof(n) == "number" and n > agent.hits and agent.active then
				local wait = BodyAnimController.blowDelay(model)
				if wait > 0 then
					task.delay(wait, function()
						if agents[model] == agent then
							flinch(agent)
						end
					end)
				else
					flinch(agent)
				end
			end
			agent.hits = if typeof(n) == "number" then n else agent.hits
		end)
	)
	table.insert(
		agent.connections,
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				remove(model)
			end
		end)
	)
	activate(agent, true)
end

--[[
	The body hangs still for `seconds`: a blade has just gone into it (Client/Controllers/HitFeelController calls this for
	the local player's own hits). Only the picture: the server never stops.
]]
function ZombieAnimController.hold(model: Model, seconds: number)
	local agent = agents[model]
	if agent then
		agent.heldUntil = math.max(agent.heldUntil, os.clock() + seconds)
	end
end

--[[
	Stands this body in one pose (`stand`: see the type), or lets it move again (nil). False: there is no such body here.
	Whoever gives a Stand may change `at` and set `again` in it afterwards; it is read at every picture.
]]
function ZombieAnimController.stand(model: Model, stand: Stand?): boolean
	local agent = agents[model]
	if not agent then
		return false
	end
	if agent.stand and not stand and agent.motion then
		agent.motion.last = nil -- (its feet are wherever it stands now)
	end
	agent.stand = stand
	return true
end

-- Where the server last put this body, how fast it was going then (studs a second), and how many seconds ago that was.
function ZombieAnimController.placed(model: Model): (CFrame?, Vector3, number)
	local agent = agents[model]
	local snaps = if agent then agent.snaps else nil
	local new = if snaps then snaps[#snaps] else nil
	if not (snaps and new) then
		return nil, Vector3.zero, 0
	end
	local before = snaps[#snaps - 1]
	local long = if before then new.t - before.t else 0
	return new.cf, if before and long > 0.01 and long < 0.6 then (new.cf.Position - before.cf.Position) / long else Vector3.zero, os.clock() - new.t
end

function ZombieAnimController.Init() end

function ZombieAnimController.Start()
	--[[
		Clip lengths come from the same numbers the server's attacks use, by attack kind, so a swing's picture and its
		damage line up.
	]]
	-- the two that have no brain of their own in configs/Enemies say their pace where their trial is
	local timings = ZombieAnims.timings(Config.get("Enemies"), { plague_doctor = Config.get("Catacombs").Doctor, the_huntsman = Config.get("Forest").Huntsman, the_drowned = Config.get("Yards").Drowned })
	-- the King's last face fights faster (Server/World/Trial/King tunes him): his cleave is timed for it
	timings.kingCleave = { windup = 1.0, strike = 0.25, recover = 1.0 }
	local ok, built = pcall(ZombieAnims.build, ClipPlayer, timings)
	if not ok then
		log:warn("could not build the dead's clips: " .. tostring(built))
		return
	end
	set = built

	for _, instance in CollectionService:GetTagged(TAG) do
		setup(instance)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(setup)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)

	-- smooth steps, every frame, for the bodies near enough to be animated (a fallen one sinks smoothly the same way)
	RunService:BindToRenderStep("TLK_UndeadSmooth", Enum.RenderPriority.Camera.Value - 1, function()
		local now = os.clock()
		for model, agent in agents do
			local root = model.PrimaryPart
			if root and agent.active then
				smooth(agent, root, now)
			end
		end
	end)

	-- the pose, at PreSimulation (an AnimationConstraint takes its Transform inside the physics step)
	PoseStep.connect(function(dt: number)
		frame += 1
		local now = os.clock()
		for _, agent in agents do
			local stand = agent.stand
			if stand then
				local root = agent.model.PrimaryPart
				if stand.again and agent.active and root and findRig(agent) then
					stand.again = false
					local rig = agent.rig :: ClipPlayer.Rig
					local pose, open = stand.make(rig, stand.at or agent.written or root.CFrame)
					agent.pose = pose
					ClipPlayer.write(rig, pose)
					if agent.motion then
						ZombieMotion.fingers(agent.motion, rig, 2, open)
					end
				end
				continue
			end
			-- (Frozen: somebody is looking at the Huntsman. He stops in the middle of the step he was in)
			if agent.active and now >= agent.heldUntil and agent.model:GetAttribute("Frozen") ~= true then
				agent.waited += dt
				if frame % agent.every == 0 then
					if findRig(agent) then
						compose(agent, agent.waited)
					end
					agent.waited = 0
				end
			end
		end
	end)

	-- who is near, a few times a second
	task.spawn(function()
		while true do
			local camera = Workspace.CurrentCamera
			if camera then
				local eye = camera.CFrame.Position
				local now = os.clock()
				-- what is solid under them (the map can stream in after this starts), and who there is to look at
				groundParams.FilterDescendantsInstances = { Workspace.Terrain, Workspace:FindFirstChild("Gameplay") or Workspace.Terrain }
				local heads: { BasePart } = {}
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local head = character and character:FindFirstChild("Head")
					if head and head:IsA("BasePart") then
						table.insert(heads, head)
					end
				end
				for model, agent in agents do
					local root = model.PrimaryPart
					if root then
						local d = (root.Position - eye).Magnitude
						activate(agent, d <= ACTIVE_RANGE)
						agent.every = if d <= NEAR then 1 elseif d <= MID then 2 else 3
						maybeStumble(agent, now)
						local nearest, best = nil, LOOK_RANGE
						for _, head in heads do
							local away = (head.Position - root.Position).Magnitude
							if away < best then
								nearest, best = head, away
							end
						end
						agent.watching = nearest
					end
				end
			end
			task.wait(STEP_SECONDS)
		end
	end)

	log:info("ready")
end

return ZombieAnimController
