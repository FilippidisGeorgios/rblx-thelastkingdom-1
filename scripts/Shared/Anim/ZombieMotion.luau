--!strict
--[[
	ZombieMotion (2026-12-24)
	How a dead body stands, walks, runs, looks at you and takes a blow, worked out LIVE every frame instead of played from
	a clip. (Attacks, cries and falls are still clips: Shared/Anim/ZombieAnims. They are laid over this.)

	WHY. The old walks were loops of a fixed length: at 7 studs a second a body covered ten studs in the time its legs took
	two steps of under one stud each, so it skated. A loop also knows nothing of the ground, of a turn, of a stop, or of the
	blade that has just gone into it. Here:

	  THE FEET LEAD. Each foot is a place in the WORLD. While it is planted it stays exactly there and the body travels over
	  it; when its turn comes it leaves the ground heel first, swings to where the body WILL be, and lands heel first. So
	  nothing slides, at any speed, in a turn, walking backwards, or on steps (the ground is asked for under each landing).
	  A body that stands and is turned picks its feet up and turns them, one at a time.

	  THE BODY FOLLOWS THE FEET. The hips go over the foot that carries the weight, drop on the side that does not, and sink
	  as far as the legs need to reach. The chest turns against the hips, the arms swing against the legs, the head comes
	  late: springs, so every footfall jolts up through the body and dies away, and nothing ever moves in step with anything.

	  NOTHING REPEATS. Standing still is breathing, slow drift (noise), a shift of the weight now and then, a twitch.

	  A BLOW PUSHES. `hit` kicks a second set of springs from the side the blow came from: the chest is thrown, the head
	  whips after it, the arms fly, and a standing body has to put a foot out to catch itself. It adds up over an attack.

	  IT LOOKS AT YOU. The head (and a little of the chest) follows the nearest player, as far as a neck goes.

	Location: ReplicatedStorage.Shared.Anim.ZombieMotion. Pure arithmetic on a pose table: the caller gives the time, the
	root and (if it wants steps and slopes) a function for the ground. Used by ZombieAnimController and tools/UndeadFilm.
]]

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Springs = require(script.Parent.Springs)

local ZombieMotion = {}

local rad = math.rad
local IDENTITY = CFrame.new()
local TAU = 2 * math.pi

type Pose = { [string]: CFrame }
type Spring = { x: number, v: number }

--==========================================================================
-- THE WAYS OF WALKING
--==========================================================================
--[[
	Angles in degrees, lengths in studs on a body of the common size (they are scaled to each body's legs).
	  pitch     how far the chest leans forward
	  crouch    how much lower than its full height it carries its hips
	  stride    the length of its steps, 1 = what its speed asks for
	  stance    the share of a stride a foot is on the ground
	  lift      how high a foot swings
	  roll, yaw the hips' drop to the free side, and their turn with the legs
	  sway      how far the hips go over the standing foot (1 = all the way)
	  impact    how hard a footfall jolts the chest and head
	  arms      how far the arms swing; loose = how slackly they hang (a low number trails and swings on)
	  R, L      each arm's carriage: { up forward, out to the side, elbow }
	  headTilt, headPitch  how the head sits
	  drag      the leg that is dragged; limp = when the second foot lands (0.5 = even)
	  twist     the chest carried turned
]]
export type Style = {
	pitch: number,
	crouch: number,
	stride: number,
	stance: number,
	lift: number,
	roll: number,
	yaw: number,
	sway: number,
	impact: number,
	arms: number,
	loose: number,
	R: { number },
	L: { number },
	headTilt: number,
	headPitch: number,
	drag: string?,
	limp: number,
	twist: number,
	living: boolean?, -- no twitches, no drift: a person
	-- how a body with empty, hanging arms carries each of them (`hang`): not turns away from how it was built, as R and L
	-- are, but where the arm IS: { the upper arm forward of straight down, out from the side, the elbow's bend }
	hr: { number }?,
	hl: { number }?,
}

local STYLES: { [string]: Style } = {
	-- the common dead: six ways, one for life
	lurch = { pitch = 6, crouch = 0.16, stride = 1, stance = 0.62, lift = 0.4, roll = 7, yaw = 11, sway = 0.6, impact = 1.2, arms = 14, loose = 6.5, R = { 0, 4, 10 }, L = { -4, 6, 6 }, headTilt = 10, headPitch = -6, drag = "Left", limp = 0.44, twist = 6, hr = { 6, 2, 22 }, hl = { -5, 5, 12 } },
	stiff = { pitch = 2, crouch = 0.05, stride = 1.06, stance = 0.6, lift = 0.3, roll = 3, yaw = 5, sway = 0.35, impact = 0.8, arms = 7, loose = 12, R = { 6, 2, 4 }, L = { 2, 3, 4 }, headTilt = -4, headPitch = 2, limp = 0.5, twist = 0, hr = { 12, 1, 26 }, hl = { 4, 2, 16 } },
	shuffle = { pitch = 15, crouch = 0.3, stride = 0.8, stance = 0.68, lift = 0.16, roll = 8, yaw = 7, sway = 0.7, impact = 0.9, arms = 9, loose = 5.5, R = { 12, 2, 16 }, L = { 14, 3, 20 }, headTilt = 6, headPitch = -14, limp = 0.5, twist = -5, hr = { 20, 0, 34 }, hl = { 8, 3, 18 } },
	reach = { pitch = 7, crouch = 0.14, stride = 0.95, stance = 0.62, lift = 0.36, roll = 6, yaw = 9, sway = 0.5, impact = 1.1, arms = 5, loose = 8, R = { 26, 3, 10 }, L = { 48, 2, 16 }, headTilt = -9, headPitch = 6, limp = 0.53, twist = -4, hr = { 34, 3, 44 }, hl = { 56, 1, 30 } },
	broken = { pitch = 11, crouch = 0.22, stride = 0.92, stance = 0.64, lift = 0.38, roll = 9, yaw = 10, sway = 0.65, impact = 1.5, arms = 12, loose = 5, R = { -6, 6, 4 }, L = { 20, -4, 55 }, headTilt = 24, headPitch = -10, drag = "Right", limp = 0.56, twist = 11, hr = { -4, 7, 8 }, hl = { 16, -4, 84 } },
	prowl = { pitch = 22, crouch = 0.42, stride = 1.12, stance = 0.6, lift = 0.42, roll = 5, yaw = 13, sway = 0.45, impact = 0.7, arms = 12, loose = 8, R = { 18, 12, 34 }, L = { 14, 14, 38 }, headTilt = 3, headPitch = 12, limp = 0.5, twist = 0, hr = { 24, 8, 52 }, hl = { 16, 10, 46 } },
	-- the couriers: thrown forward, arms flying behind the chest
	run = { pitch = 14, crouch = 0.24, stride = 1, stance = 0.46, lift = 0.8, roll = 4, yaw = 15, sway = 0.25, impact = 1.5, arms = 46, loose = 10, R = { 6, 8, 44 }, L = { -4, 10, 30 }, headTilt = 5, headPitch = 4, limp = 0.48, twist = 0, hr = { 10, 9, 50 }, hl = { 0, 11, 34 } },
	-- what carries iron
	heavy = { pitch = 4, crouch = 0.12, stride = 1.08, stance = 0.64, lift = 0.34, roll = 5, yaw = 7, sway = 0.5, impact = 1.7, arms = 6, loose = 11, R = { 0, 0, 0 }, L = { 0, 0, 0 }, headTilt = 2, headPitch = 0, limp = 0.5, twist = 0, hr = { 6, 8, 20 }, hl = { 2, 8, 14 } },
	waddle = { pitch = 9, crouch = 0.18, stride = 0.92, stance = 0.66, lift = 0.3, roll = 11, yaw = 9, sway = 0.75, impact = 2, arms = 8, loose = 7, R = { 0, 0, 0 }, L = { 0, 4, 0 }, headTilt = -6, headPitch = -4, limp = 0.47, twist = 3, hr = { 8, 14, 26 }, hl = { 2, 16, 18 } },
	stalk = { pitch = 9, crouch = 0.28, stride = 1.05, stance = 0.62, lift = 0.36, roll = 3, yaw = 9, sway = 0.45, impact = 0.7, arms = 8, loose = 11, R = { 0, 0, 0 }, L = { 0, 0, 0 }, headTilt = 3, headPitch = 6, limp = 0.5, twist = 0, hr = { 14, 6, 40 }, hl = { 26, 5, 46 } },
	-- the King: upright, slow in the shoulders, every step placed
	king = { pitch = 0, crouch = 0.05, stride = 0.84, stance = 0.6, lift = 0.28, roll = 2.5, yaw = 6, sway = 0.4, impact = 1.2, arms = 5, loose = 11, R = { 0, 0, 0 }, L = { 0, 0, 0 }, headTilt = 0, headPitch = -2, limp = 0.5, twist = 0, hr = { 4, 4, 18 }, hl = { 2, 4, 14 } },
	-- the cured: a person again
	living = { pitch = 2, crouch = 0.05, stride = 1.1, stance = 0.6, lift = 0.34, roll = 3, yaw = 8, sway = 0.35, impact = 0.6, arms = 24, loose = 11, R = { 0, 2, 14 }, L = { 0, 2, 14 }, headTilt = 0, headPitch = 0, limp = 0.5, twist = 0, living = true, hr = { 3, 2, 16 }, hl = { 1, 2, 13 } },
	-- the King while he still was one (the film of the first join): slower, nearly still in the shoulders, the hands at his sides
	regal = { pitch = 1, crouch = 0.05, stride = 0.96, stance = 0.62, lift = 0.3, roll = 2.5, yaw = 6, sway = 0.35, impact = 0.8, arms = 11, loose = 9, R = { 0, 2, 14 }, L = { 0, 2, 14 }, headTilt = 0, headPitch = -2, limp = 0.5, twist = 0, living = true, hr = { 4, 6, 20 }, hl = { 2, 6, 17 } },
}
ZombieMotion.STYLES = STYLES

local COMMON = { "lurch", "stiff", "shuffle", "reach", "broken", "prowl" }
ZombieMotion.COMMON = COMMON

local BY_KIND: { [string]: string } = {
	undead_runner = "run",
	undead_brute_heavy = "waddle",
	undead_spearman = "stalk",
	undead_sentinel = "heavy",
	undead_knight = "heavy",
	the_king = "king",
	the_huntsman = "stalk",
	the_drowned = "stalk", -- (its own poses are drawn by Client/Controllers/DrownedController)
	plague_doctor = "king",
	the_nurse = "king", -- (only where nobody poses her: Client/Controllers/NurseController does)
	cured_villager = "living",
	cured_villager_bow = "living",
	prisoner_villager = "living",
	villager_npc = "living",
	scribe_npc = "living",
	living_king = "regal",
}

function ZombieMotion.styleOf(kind: string, variant: number): Style
	return STYLES[BY_KIND[kind] or COMMON[(math.max(1, variant) - 1) % #COMMON + 1]]
end

--==========================================================================
-- STATE
--==========================================================================
type Foot = {
	side: string,
	s: number, -- +1 right, -1 left
	pos: Vector3, -- the middle of the sole, on the ground (world)
	yaw: number, -- which way it points (world)
	up: number, -- how high it is off the ground now
	pitch: number, -- toes up (+) or heel up (-), radians
	swing: boolean,
	left: number, -- a walking foot in the air: where in its round it left the ground, 0..1
	from: Vector3,
	fromYaw: number,
	to: Vector3,
	shift: number?, -- a single step while standing: how far through it is, 0..1
	shiftDur: number,
	home: Vector3, -- where it likes to stand, away from under its hip (x right, z back)
	-- the body's own measure
	restX: number,
	out: number, -- its turn-out at rest
	half: Vector3,
	l1: number,
	l2: number,
}

type Bulk = { size: Vector3, frame: CFrame }

type Finger = { bone: Bone, axis: Vector3, joint: number, late: number }

export type Motion = {
	style: Style,
	seed: number,
	t: number,
	scale: number,
	leg: number,
	ground: number, -- the root's height over the ground
	feet: { Foot },
	phase: number,
	walking: boolean,
	vel: Vector3,
	last: Vector3?,
	springs: { [string]: Spring },
	drop: number,
	nextShift: number,
	nextTwitch: number,
	lookAt: Vector3?,
	lookWeight: number,
	lunge: { side: string, forward: number, dur: number }?,
	landed: number, -- footfalls so far (a caller can play a sound on each)
	down: number, -- seconds its hips have been on the ground (a fall)
	bulk: { [string]: Bulk }, -- how big each limb really is (a body laid on the ground is laid by these)
	hangs: boolean, -- its arms were built hanging (tools/zombie/OneBody, attribute Hangs): `hang` carries them
	tall: number, -- its shoulders against a common body's (4.6 studs up): what the hands' paths are measured by
	ahead: number, -- a crawler: how much further back than the one the paths were written for its shoulder is
	fingers: { [string]: { Finger } }, -- per side: every bone of the hand that can close
	open: { [string]: number }, -- how open each hand is drawn now (-1 spread, 0 as it hangs, 1 a fist)
}

local SPRINGS = {
	"weight", "sway", "bob", "yaw", "roll",
	"cx", "cy", "cz", "hx", "hy", "hz",
	"rs", "ro", "re", "ls", "lo", "le",
	-- the blow's own
	"kx", "ky", "kz", "nx", "ny", "nz", "px", "pz", "ar", "al",
	"lookY", "lookP",
}

-- semi-implicit: steady up to w * dt = 2, and the caller never steps further than 1/50 s
local function pull(s: Spring, target: number, w: number, z: number, dt: number)
	s.v += (w * w * (target - s.x) - 2 * z * w * s.v) * dt
	s.x += s.v * dt
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function wrap(x: number): number
	return x - math.floor(x)
end

local function turn(a: number): number -- to -pi..pi
	return (a + math.pi) % TAU - math.pi
end

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- How big a limb really is, and where that box sits in its part. A body built of separate pieces says nothing: its parts
-- are its limbs. A body of one skin (tools/zombie/OneBody) says it in two attributes, because the box of each of its
-- parts also covers the skin that hangs over onto the next one.
local function bulkOf(part: BasePart): Bulk
	local size, frame = part:GetAttribute("Bulk"), part:GetAttribute("BulkFrame")
	if typeof(size) == "Vector3" and typeof(frame) == "CFrame" then
		return { size = size, frame = frame }
	end
	return { size = part.Size, frame = IDENTITY }
end

--[[
	A body's motion. `rig` is ClipPlayer's; nil when the body has no whole pair of legs (a crawler keeps its clips, and
	uses only `react` and `look`).
]]
function ZombieMotion.new(rig: ClipPlayer.Rig, root: BasePart, kind: string, variant: number, seed: number): Motion
	local springs = {}
	for _, n in SPRINGS do
		springs[n] = { x = 0, v = 0 }
	end
	springs.weight.x = 0.5
	local m: Motion = {
		style = ZombieMotion.styleOf(kind, variant),
		seed = seed,
		t = seed * 7.3,
		scale = 1,
		leg = 2,
		ground = root.Size.Y / 2,
		feet = {},
		phase = 0,
		walking = false,
		vel = Vector3.zero,
		last = nil,
		springs = springs,
		drop = 0,
		nextShift = 2 + (seed * 13.7) % 6,
		nextTwitch = 1 + (seed * 5.1) % 5,
		lookAt = nil,
		lookWeight = 0,
		lunge = nil,
		landed = 0,
		down = 0,
		bulk = {},
		hangs = rig.character:GetAttribute("Hangs") == true,
		tall = 1,
		ahead = 0,
		fingers = {},
		open = { Right = 0, Left = 0 },
	}
	if rig.character:GetAttribute("Crawler") and rig.a0.LeftUpperArm then
		-- its paths are written from the floor, for a shoulder this far ahead of the root (ZombieAnims.CRAWL_HAND)
		m.ahead = (ClipPlayer.chest(rig, {}) * rig.a0.LeftUpperArm).Position.Z + 0.93
	elseif rig.a0.RightUpperArm then
		m.tall = math.clamp(((ClipPlayer.chest(rig, {}) * rig.a0.RightUpperArm).Position.Y + m.ground) / 4.6, 0.7, 1.6)
	end
	for bone in ClipPlayer.JOINTS do
		local part = rig.character:FindFirstChild(bone)
		if part and part:IsA("BasePart") then
			m.bulk[bone] = bulkOf(part)
		end
	end
	local hips = ClipPlayer.link(rig, {}, "LowerTorso")
	for _, side in { "Right", "Left" } do
		local upper, lower, foot = side .. "UpperLeg", side .. "LowerLeg", side .. "Foot"
		local part = rig.character:FindFirstChild(foot)
		if not (rig.joints[upper] and rig.joints[lower] and rig.joints[foot] and part and part:IsA("BasePart")) then
			m.feet = {}
			break
		end
		local rest = hips * ClipPlayer.link(rig, {}, upper) * ClipPlayer.link(rig, {}, lower) * ClipPlayer.link(rig, {}, foot)
		local l1 = (rig.a0[lower].Position - rig.a1[upper].Position).Magnitude
		local l2 = (rig.a0[foot].Position - rig.a1[lower].Position).Magnitude
		local s = if side == "Right" then 1 else -1
		table.insert(m.feet, {
			side = side,
			s = s,
			pos = Vector3.zero,
			yaw = 0,
			up = 0,
			pitch = 0,
			swing = false,
			left = 0,
			from = Vector3.zero,
			fromYaw = 0,
			to = Vector3.zero,
			shift = nil,
			shiftDur = 0.35,
			home = Vector3.new(0, 0, math.clamp(rest.Position.Z, -0.35, 0.35)),
			restX = s * math.clamp(math.abs(rest.Position.X), 0.3, 0.9),
			out = math.clamp(turn(yawOf(rest.LookVector)), rad(-24), rad(24)),
			half = part.Size / 2,
			l1 = l1,
			l2 = l2,
		})
		m.leg = l1 + l2
	end
	m.scale = m.leg / 2
	return m
end

-- Forgets where the feet are (a teleport, a body coming back into sight): they stand under it.
function ZombieMotion.reset(m: Motion, root: CFrame)
	local frame = CFrame.new(root.Position) * CFrame.Angles(0, yawOf(root.LookVector), 0)
	for _, f in m.feet do
		local p = frame * Vector3.new(f.restX + f.home.X, -m.ground, f.home.Z)
		f.pos, f.from, f.to = p, p, p
		f.yaw = yawOf(root.LookVector) + f.out
		f.fromYaw = f.yaw
		f.swing, f.shift, f.up, f.pitch = false, nil, 0, 0
	end
	m.last = root.Position
	m.vel = Vector3.zero
	m.walking = false
	m.drop = 0
end

--==========================================================================
-- THE FEET
--==========================================================================
type Ground = (Vector3) -> number?

local function landing(m: Motion, p: Vector3, floor: number, ground: Ground?): Vector3
	local y = ground and ground(Vector3.new(p.X, floor, p.Z))
	-- a step up or down it can manage; anything else is a wall top or a hole, and it keeps to its own floor
	if y and math.abs(y - floor) < 0.9 * m.scale then
		return Vector3.new(p.X, y, p.Z)
	end
	return Vector3.new(p.X, floor, p.Z)
end

local function touch(m: Motion, f: Foot, hard: number)
	f.swing, f.shift = false, nil
	f.up = 0
	m.landed += 1
	-- the jolt: the hips sink, the chest and the head nod after them
	local s = m.springs
	local k = m.style.impact * hard
	s.bob.v -= 1.15 * k * m.scale
	s.cx.v -= 34 * k
	s.cz.v += 14 * k * f.s
	s.hx.v -= 58 * k
	s.hz.v -= 16 * k * f.s
	s.rs.v += 26 * k
	s.ls.v += 26 * k
end

local FIRST_STEP = 0.14 -- how much of a round the first step of a walk is short of an ordinary one

local function moveFeet(m: Motion, root: CFrame, dt: number, ground: Ground?)
	local style = m.style
	local look = yawOf(root.LookVector)
	local floor = root.Position.Y - m.ground
	local frame = CFrame.new(root.Position.X, floor, root.Position.Z) * CFrame.Angles(0, look, 0)
	local speed = m.vel.Magnitude
	local wide = if m.walking then 0.82 else 1

	if not m.walking and speed > 0.9 then
		m.walking = true
		-- the foot that is further behind goes first
		local dir = m.vel / speed
		local behind = 1
		for i, f in m.feet do
			if (f.pos - m.feet[behind].pos):Dot(dir) < 0 then
				behind = i
			end
		end
		for i, f in m.feet do
			if f.shift then -- one that was being moved already goes on from where it is
				behind = i
			end
			f.shift = nil
		end
		-- the first step is a short, quick one: the body is already on its way, and the other foot waits for it
		m.phase = wrap(style.stance + FIRST_STEP + (if behind == 1 then 0 else style.limp))
	elseif m.walking and speed < 0.45 then
		m.walking = false
		for _, f in m.feet do
			if f.swing then -- it puts the foot down where it stands
				f.swing = false
				f.shift = 0.4
				f.shiftDur = 0.3
				f.from = f.pos
				f.fromYaw = f.yaw
			end
		end
	end

	if m.walking then
		local dir = m.vel / math.max(speed, 1e-3)
		local quick = math.clamp((speed - 9 * m.scale) / (5 * m.scale), 0, 1)
		local stride = m.leg * (0.95 + 0.42 * speed / m.leg) * style.stride
		local D = stride / math.max(speed, 0.5)
		m.phase = wrap(m.phase + dt / D)
		for _, f in m.feet do
			local dragged = style.drag == f.side
			local st = style.stance + (0.44 - style.stance) * quick * (if style.stance > 0.5 then 1 else 0)
			-- a foot is never planted further from under the hips than its leg can manage. Past a walk that means less time
			-- on the ground, not a longer lunge: both feet leave it for a moment, and that is what running is.
			st = math.min(st, 2 * m.leg * (0.74 - 0.18 * quick) / stride)
			if dragged then
				st = math.min(0.72, st + 0.03)
			end
			local p = wrap(m.phase - (if f.s > 0 then 0 else style.limp))
			-- A foot that is left too far behind comes up before its time, once the other one is down: a body that has
			-- just set off, or that turned, has its feet anywhere. Before this (2026-12-26) it waited for its turn, and the
			-- hips went down nearly to the ground to reach it.
			if not f.swing and p < st and p > 0.12 then
				local other = m.feet[if f.s > 0 then 2 else 1]
				local under = frame.Position + frame.RightVector * (f.restX * wide)
				-- (a runner does not wait for the other one either: for a moment it is off the ground)
				if (under - f.pos):Dot(dir) > (if not other.swing then 0.76 elseif speed > 7 * m.scale then 0.9 else 9) * m.leg then
					f.swing, f.left = true, p
					f.from, f.fromYaw = f.pos, f.yaw
				end
			end
			-- once up it stays up until its round is over, whatever the pace does to the length of a step meanwhile
			if p < st and not (f.swing and p >= f.left) then
				if f.swing then
					f.pos = f.to
					touch(m, f, math.clamp(0.55 + speed / 16, 0.5, 1.4) * (if dragged then 0.6 else 1))
				end
				-- a dead foot is never quite planted: it gives a little under the weight
				f.pos += m.vel * dt * (if dragged then 0.1 else 0.03)
				local q = p / st
				local heel = if q < 0.14 then rad(11) * (1 - q / 0.14) else 0
				local off = math.clamp((q - 0.58) / 0.42, 0, 1)
				f.pitch = heel - rad(if dragged then 16 else 34) * off * off
				f.up = 0
			else
				if not f.swing then
					f.swing, f.left = true, p
					f.from = f.pos
					f.fromYaw = f.yaw
				end
				local q = (p - f.left) / math.max(1 - f.left, 0.05)
				local left = (1 - p) * D
				local ahead = speed * st * D * 0.5
				local target = frame.Position + m.vel * left + dir * ahead + frame.RightVector * (f.restX * wide + f.s * (if dragged then 0.14 else 0))
				-- the ground is asked for only as the foot comes down on it
				f.to = if q > 0.55 then landing(m, target, floor, ground) else Vector3.new(target.X, floor, target.Z)
				local e = smooth(q)
				local flatPos = f.from:Lerp(f.to, e)
				f.pos = flatPos
				local lift = style.lift * m.scale * (0.75 + 0.05 * speed)
				if dragged then
					f.up = lift * 0.22 * math.sin(math.pi * q)
					f.pitch = rad(-20) * (1 - q)
				else
					f.up = lift * math.sin(math.pi * math.min(1, q * 1.04) ^ 0.85)
					f.pitch = rad(-34) + rad(46) * smooth(q * 1.1)
				end
				f.yaw = f.fromYaw + turn(look + f.out + (if dragged then -f.s * rad(20) else 0) - f.fromYaw) * e
			end
		end
		return
	end

	-- standing: a foot that is out of place is picked up and put back, one at a time
	local busy = false
	for _, f in m.feet do
		if f.shift then
			busy = true
		end
	end
	local lunge = m.lunge
	if not busy or lunge then
		local worst: Foot?, score = nil, 1
		for _, f in m.feet do
			if not f.shift then
				local home = f.home
				if lunge and lunge.side == f.side then
					home = Vector3.new(home.X, 0, -lunge.forward - 0.3 * m.scale) -- past the other foot, wherever it stood itself
				end
				local want = frame * Vector3.new(f.restX + home.X, 0, home.Z) + Vector3.new(m.springs.px.x, 0, m.springs.pz.x) * 0
				local off = flat(want - f.pos).Magnitude / (0.42 * m.scale) + math.abs(turn(look + f.out - f.yaw)) / rad(38)
				if lunge and lunge.side == f.side then
					off = if off > 0.7 then 9 else 0
				end
				if off > score then
					worst, score = f, off
				end
			end
		end
		if worst and not (busy and not (lunge and lunge.side == worst.side)) then
			worst.shift = 0
			worst.from, worst.fromYaw = worst.pos, worst.yaw
			worst.shiftDur = if lunge and lunge.side == worst.side then lunge.dur else 0.36
		end
	end
	for _, f in m.feet do
		if f.shift then
			local home = f.home
			if lunge and lunge.side == f.side then
				home = Vector3.new(home.X, 0, -lunge.forward - 0.3 * m.scale) -- past the other foot, wherever it stood itself
			end
			local want = frame * Vector3.new(f.restX + home.X, 0, home.Z)
			f.to = landing(m, want, floor, ground)
			local q = f.shift + dt / f.shiftDur
			f.shift = q
			local e = smooth(q)
			f.pos = f.from:Lerp(f.to, e)
			f.yaw = f.fromYaw + turn(look + f.out - f.fromYaw) * e
			f.up = 0.2 * m.scale * math.sin(math.pi * math.clamp(q, 0, 1))
			f.pitch = rad(-16) * math.sin(math.pi * math.clamp(q * 1.2, 0, 1))
			if q >= 1 then
				f.pos = f.to
				touch(m, f, if lunge then 0.8 else 0.3)
			end
		else
			f.pitch += (0 - f.pitch) * math.min(1, dt * 12)
			f.up = 0
		end
	end
end

--==========================================================================
-- THE BODY OVER THE FEET
--==========================================================================
local function noise(m: Motion, f: number, k: number): number
	return math.clamp(math.noise(m.t * f, m.seed * 3.17 + k * 11.3, k) * 2, -1, 1)
end

--[[
	Advances the body by `dt` and writes how it stands or walks into `pose` (hips, chest, head, and the arms unless
	`armed`). `root`: where its root is drawn. The legs are written later (`legs`), when an attack has had its say on
	where the hips are.
]]
function ZombieMotion.body(m: Motion, pose: Pose, dt: number, root: CFrame, armed: boolean, ground: Ground?)
	if not m.last or (root.Position - m.last :: Vector3).Magnitude > 10 then
		ZombieMotion.reset(m, root)
	end
	local came = m.last :: Vector3
	local raw = flat(root.Position - came) / math.max(dt, 1e-3)
	m.last = root.Position
	m.vel += (raw - m.vel) * (1 - math.exp(-dt / 0.07))

	-- A slow computer draws ten pictures a second, and a running body goes more than a stud in each. The feet are worked
	-- out in small steps all the same, and in each of them the body is where it WAS then, not where it ends up: with the
	-- end of the picture for all of them (2026-12-25) every foot came down a stud too far ahead and the hips sank to reach it.
	local steps = math.clamp(math.ceil(dt / 0.02), 1, 10)
	local h = math.min(dt, 0.2) / steps
	local style = m.style
	local s = m.springs
	local look = yawOf(root.LookVector)
	for i = 1, steps do
		m.t += h
		if #m.feet == 2 then
			moveFeet(m, root + (came - root.Position) * (1 - i / steps), h, ground)
		end
		local speed = m.vel.Magnitude
		local r, l = m.feet[1], m.feet[2]
		local zr, zl, xr, xl, wr = 0, 0, 0, 0, 0.5
		if r and l then
			local frame = CFrame.new(root.Position) * CFrame.Angles(0, look, 0)
			local pr, pl = frame:PointToObjectSpace(r.pos), frame:PointToObjectSpace(l.pos)
			zr, zl, xr, xl = pr.Z, pl.Z, pr.X, pl.X
			local ur, ul = r.swing or r.shift ~= nil, l.swing or l.shift ~= nil
			wr = if ur and not ul then 0 elseif ul and not ur then 1 else 0.5
		end
		-- standing, the weight rests on one leg and changes over slowly
		if not m.walking and wr == 0.5 and not style.living then
			wr = 0.5 + 0.4 * noise(m, 0.13, 1)
		end
		pull(s.weight, wr, 13, 0.9, h)
		local w = math.clamp(s.weight.x, 0, 1)
		pull(s.sway, style.sway * (w * xr + (1 - w) * xl), 12, 0.8, h)
		pull(s.bob, 0, 15, 0.5, h)
		local split = math.clamp((zl - zr) / (1.5 * m.scale), -1.3, 1.3) -- + the right foot is ahead
		pull(s.yaw, style.yaw * split, 16, 0.8, h)
		pull(s.roll, style.roll * (w * 2 - 1) * (if m.walking then 1 else 0.45), 13, 0.7, h)

		local dead = if style.living then 0.25 else 1
		local breath = math.sin(m.t * 1.7 + m.seed)
		local lean = style.pitch * (if m.walking then 1 else 0.75) + math.min(speed, 16) * 0.35
		pull(s.cx, -lean + 1.4 * breath + 2.2 * dead * noise(m, 0.31, 2), 13, 0.42, h)
		pull(s.cy, style.twist - 1.7 * s.yaw.x + 4 * dead * noise(m, 0.21, 3), 12, 0.5, h)
		pull(s.cz, -1.25 * s.roll.x + 2.4 * dead * noise(m, 0.17, 4), 11, 0.45, h)
		-- the head keeps the face up, sits its own way, and is late to everything the chest does
		pull(s.hx, lean * 0.72 + style.headPitch - 0.9 * breath + 4 * dead * noise(m, 0.4, 5) - s.cx.v * 0.045, 10.5, 0.34, h)
		pull(s.hy, -0.55 * s.cy.x + 7 * dead * noise(m, 0.27, 6) - s.cy.v * 0.05, 9.5, 0.4, h)
		pull(s.hz, style.headTilt + 4 * dead * noise(m, 0.23, 7) - s.cz.v * 0.05, 9.5, 0.36, h)
		-- the arms: against the legs, slack, the forearms later still
		local R, L = style.R, style.L
		if m.hangs then
			R, L = style.hr or R, style.hl or L
		end
		local swing = style.arms * split
		pull(s.rs, R[1] - swing - s.cx.v * 0.03 + 3 * dead * noise(m, 0.33, 8), style.loose, 0.34, h)
		pull(s.ls, L[1] + swing - s.cx.v * 0.03 + 3 * dead * noise(m, 0.29, 9), style.loose, 0.34, h)
		pull(s.ro, R[2] + s.cz.x * 0.5, style.loose, 0.4, h)
		pull(s.lo, L[2] - s.cz.x * 0.5, style.loose, 0.4, h)
		pull(s.re, math.max(0, R[3] - 0.35 * swing - s.rs.v * 0.05), style.loose * 1.2, 0.36, h)
		pull(s.le, math.max(0, L[3] + 0.35 * swing - s.ls.v * 0.05), style.loose * 1.2, 0.36, h)

		-- now and then: a shift of the weight, a twitch
		if not style.living and not m.walking then
			m.nextShift -= h
			if m.nextShift <= 0 and #m.feet == 2 then
				m.nextShift = 4 + 5 * (0.5 + 0.5 * noise(m, 3.1, 10))
				local f = m.feet[if noise(m, 5.3, 11) > 0 then 1 else 2]
				f.home = Vector3.new(0.16 * f.s * (0.5 + 0.5 * noise(m, 4.7, 12)), 0, 0.42 * noise(m, 6.1, 13)) * m.scale
			end
		end
		if not style.living then
			m.nextTwitch -= h
			if m.nextTwitch <= 0 then
				m.nextTwitch = 2.5 + 5 * (0.5 + 0.5 * noise(m, 2.3, 14))
				local k = noise(m, 7.7, 15)
				s.ny.v += 190 * k
				s.nz.v += 120 * noise(m, 8.9, 16)
				s.ar.v += 90 * k
				s.al.v -= 60 * k
			end
		end
	end

	-- hips: over the standing foot, dropped on the free side, turned with the legs; back over the feet when it stops
	local r, l = m.feet[1], m.feet[2]
	local mid = 0
	if r and l and not m.walking then
		local frame = CFrame.new(root.Position) * CFrame.Angles(0, look, 0)
		mid = math.clamp((frame:PointToObjectSpace(r.pos).Z + frame:PointToObjectSpace(l.pos).Z) * 0.35, -0.6, 0.6)
	end
	pose.LowerTorso = CFrame.new(s.sway.x, -style.crouch * m.scale + s.bob.x, mid) * CFrame.Angles(rad(-0.25 * style.pitch), rad(s.yaw.x), rad(s.roll.x))
	pose.UpperTorso = CFrame.Angles(rad(s.cx.x + 0.25 * style.pitch), rad(s.cy.x), rad(s.cz.x))
	pose.Head = CFrame.Angles(rad(s.hx.x), rad(s.hy.x), rad(s.hz.x))
	if not armed then
		pose.RightUpperArm = CFrame.Angles(rad(s.rs.x), 0, rad(s.ro.x))
		pose.LeftUpperArm = CFrame.Angles(rad(s.ls.x), 0, rad(-s.lo.x))
		pose.RightLowerArm = CFrame.Angles(rad(s.re.x), 0, 0)
		pose.LeftLowerArm = CFrame.Angles(rad(s.le.x), 0, 0)
	end
end

--[[
	Empty hands. The older bodies were built with their arms held out round a weapon, so "at rest" is not "hanging": for one
	whose hands were emptied (the prisoner of area 7) the arms are hung from the shoulders here, straight down whatever the
	chest does, and swung by the same springs. The dead of one skin (`m.hangs`) are all carried by this: each way of walking
	says where its arms are (Style.hr, hl). After `body`.

	A dead hand is not held up: the further the arm is raised, the further the hand droops from the wrist, and it is late.
]]
function ZombieMotion.hang(m: Motion, rig: ClipPlayer.Rig, pose: Pose)
	local s = m.springs
	local dead = not m.style.living
	local work = if dead then 0.3 else 1
	local quick = if m.walking then math.clamp((m.vel.Magnitude - 9 * m.scale) / (5 * m.scale), 0, 1) else 0
	local chest = ClipPlayer.chest(rig, pose)
	for _, side in { "Right", "Left" } do
		local upper, lower, hand = rig.a0[side .. "UpperArm"], rig.a0[side .. "LowerArm"], rig.a0[side .. "Hand"]
		if not (upper and lower and hand) then
			return
		end
		local x = if side == "Right" then 1 else -1
		-- running, the elbows close and the arms work harder
		local elbow = rad(math.clamp((if x > 0 then s.re.x else s.le.x) + 62 * quick * work, 6, 112))
		local shoulder = rad((if x > 0 then s.rs.x else s.ls.x) * (1 + 0.5 * quick * work) - 26 * quick * work)
		local long = (lower.Position - rig.a1[side .. "UpperArm"].Position).Magnitude + (hand.Position - rig.a1[side .. "LowerArm"].Position).Magnitude
		local out = rad(7 + 0.5 * (if x > 0 then s.ro.x else s.lo.x))
		local function along(angle: number): Vector3 -- hanging, and turned forward by `angle`
			return Vector3.new(math.sin(out) * x, -math.cos(out) * math.cos(angle), -math.cos(out) * math.sin(angle))
		end
		local at = upper.Position + chest:VectorToObjectSpace(along(shoulder + elbow / 2)) * long * 0.985 * math.cos(elbow / 2)
		-- the fingers go on from the forearm, a little curled; the palm to the thigh
		local raised = shoulder + elbow
		local droop, down = 0, 0
		if dead then
			droop = rad(34) * math.clamp(raised / rad(80), 0, 1.2) + rad(math.clamp((if x > 0 then s.rs.v else s.ls.v) * 0.05, -16, 16))
			down = math.max(0, math.sin(raised))
		end
		local fingers = chest:VectorToObjectSpace(along(raised + 0.12 - droop))
		-- `at` is where the WRIST should be, and what is put there is the middle of the PALM. The dead were given their ways of
		-- walking like that and keep them; on a person it bent the elbows to 70 degrees where 16 were asked for (2026-12-26)
		if not dead then
			at += fingers * (ClipPlayer.palm(rig, side):Inverse().Position - rig.a1[side .. "Hand"].Position).Magnitude
		end
		local palm = chest:VectorToObjectSpace(Vector3.new(-x, -0.9 * down, 0.25))
		ArmIK.solve(rig, pose, side, Springs.hand(at, fingers, palm) * ClipPlayer.palm(rig, side), chest:VectorToObjectSpace(Vector3.new(0.45 * x, -0.1, 1)), if m.hangs then 0.5 else nil)
	end
end

--[[
	BARE HANDS THAT GO FOR YOU (2026-12-26). A blow of a body with nothing in its hands used to be turns of the shoulder and
	the elbow, and where the hands ended up was anybody's guess: over its own head, beside you, through its chest. Now a blow
	is a PATH for each hand (Shared/Anim/ZombieAnims.HANDS): where it is, where its fingers point and its palm looks, and the
	arm is worked out to it every frame. At the strike the path bends to where you ARE (`target`, a point on you): taller or
	lower, to one side, or nearer than an arm's length, the hands come down on you and not in front of or behind you.

	`track`: ZombieAnims.handTrack; `t`: seconds into the blow; `weight`: how much of the blow is blended in. After `legs`
	(they move the hips). Returns how open each hand is (for `fingers`).
]]
export type HandKey = { time: number, ease: ClipPlayer.Ease, w: number, p: Vector3, f: Vector3, n: Vector3, e: Vector3, open: number, aim: number }

local function sampleHand(keys: { HandKey }, t: number): HandKey
	local n = #keys
	if t <= keys[1].time then
		return keys[1]
	end
	for i = 1, n - 1 do
		local a, b = keys[i], keys[i + 1]
		if t < b.time then
			local span = b.time - a.time
			local k = if span > 0 then ClipPlayer.ease(b.ease, (t - a.time) / span) else 1
			return {
				time = t,
				ease = "flat",
				w = a.w + (b.w - a.w) * k,
				p = a.p:Lerp(b.p, k),
				f = a.f:Lerp(b.f, k),
				n = a.n:Lerp(b.n, k),
				e = a.e:Lerp(b.e, k),
				open = a.open + (b.open - a.open) * k,
				aim = a.aim + (b.aim - a.aim) * k,
			}
		end
	end
	return keys[n]
end

--[[
	THE ROOM THERE IS. The springs of the blows (ZombieAnims.ATTACKS) throw the hips up to 1.7 studs forward, for somebody at
	the far end of its reach. At somebody nearer the body went on into them and the arms had to fold up before its own face.
	Now it goes forward only as far as leaves an arm's length: near, it is the arms that reach. After the blow's clip, before
	`legs`. Returns how much of the step (0.2 to 1) the foot should take.
]]
local ARM = 3.15 -- from the hips to a hand at the end of a blow: the lean of the chest and an arm nearly straight

function ZombieMotion.room(m: Motion, pose: Pose, root: CFrame, target: Vector3): number
	local hips = pose.LowerTorso
	if not hips then
		return 1
	end
	local free = math.clamp(-root:PointToObjectSpace(target).Z - ARM * m.tall, 0.15, 3)
	if -hips.Z > free then
		pose.LowerTorso = hips + Vector3.new(0, 0, -free - hips.Z)
	end
	return math.clamp(free / 1.5, 0.2, 1)
end

local AIM_AT = Vector3.new(0, 4.1, -3.4) -- the point on you the paths are written for: your chest, an arm and a step away

function ZombieMotion.hands(m: Motion, rig: ClipPlayer.Rig, pose: Pose, root: CFrame, track: { [string]: { HandKey } }, t: number, weight: number, target: Vector3?): { [string]: number }
	local open = {}
	local chest = ClipPlayer.chest(rig, pose)
	local inverse = chest:Inverse()
	local seen = target and root:PointToObjectSpace(target)
	-- until a hand is sent out it goes with the body: the hips spring forward and the drawn-back hand comes with them, and
	-- only then does the arm go out from there
	local gone = ClipPlayer.link(rig, pose, "LowerTorso").Position - ClipPlayer.link(rig, {}, "LowerTorso").Position
	for _, side in { "Right", "Left" } do
		local keys = track[side]
		local upper, lower, hand = side .. "UpperArm", side .. "LowerArm", side .. "Hand"
		if not keys or #keys == 0 or not rig.a0[hand] then
			continue
		end
		local key = sampleHand(keys, t)
		open[side] = key.open * weight
		local w = key.w * weight
		if w <= 0.001 then
			continue
		end
		local p = Vector3.new(key.p.X * m.tall, key.p.Y * m.tall - m.ground, key.p.Z * m.tall + m.ahead)
		p += Vector3.new(gone.X, math.max(gone.Y, -0.5), gone.Z) * (1 - key.aim)
		if seen and key.aim > 0 and seen.Z < 0 then
			local off = seen - Vector3.new(0, AIM_AT.Y * m.tall - m.ground, 0)
			-- to one side or higher as far as it goes, and never THROUGH you: the hands stop where you begin
			local near = math.min(math.max(p.Z, seen.Z + 0.55), -0.9 * m.tall)
			p += Vector3.new(math.clamp(off.X, -1.5, 1.5), math.clamp(off.Y, -1.4, 1.1), near - p.Z) * key.aim
		end
		-- no further than the arm goes: reaching, the elbow is never quite locked
		local shoulder = chest * rig.a0[upper].Position
		local long = (rig.a0[lower].Position - rig.a1[upper].Position).Magnitude + (rig.a0[hand].Position - rig.a1[lower].Position).Magnitude
		local way = p - shoulder
		if way.Magnitude > long * 0.97 then
			p = shoulder + way.Unit * long * 0.97
		end
		local before = { pose[upper] or IDENTITY, pose[lower] or IDENTITY, pose[hand] or IDENTITY }
		ArmIK.solve(rig, pose, side, inverse * Springs.hand(p, key.f, key.n) * ClipPlayer.palm(rig, side), inverse:VectorToWorldSpace(key.e), 0.5)
		if w < 1 then
			for i, bone in { upper, lower, hand } do
				pose[bone] = before[i]:Lerp(pose[bone] or IDENTITY, w)
			end
		end
	end
	return open
end

--[[
	The fingers of a body of one skin (its hands have bones: tools/zombie/OneBody.close says on each what line it closes
	about). `open`: -1 spread wide, 0 as they hang, 1 a fist; they get there quickly but not at once, and a hand that hangs
	is never quite still. Returns false when this body has none.
]]
local FINGER = { { -26, 58 }, { -34, 62 }, { -26, 44 } } -- degrees at -1 and at 1, bone by bone

function ZombieMotion.fingers(m: Motion, rig: ClipPlayer.Rig, dt: number, want: { [string]: number }?): boolean
	local any = false
	for _, side in { "Right", "Left" } do
		local list = m.fingers[side]
		if not list then
			list = {}
			m.fingers[side] = list
			local hand = rig.character:FindFirstChild(side .. "Hand")
			for _, b in if hand then hand:GetDescendants() else {} do
				local axis = b:GetAttribute("Curl")
				if b:IsA("Bone") and typeof(axis) == "Vector3" then
					local name = string.match(b.Name, "Hand(%a+)%d$")
					local at = table.find({ "Pinky", "Ring", "Middle", "Index", "Thumb" }, name or "") or 1
					table.insert(list, { bone = b, axis = axis, joint = tonumber(string.sub(b.Name, -1)) or 1, late = at })
				end
			end
		end
		if #list == 0 then
			continue
		end
		any = true
		local goal = want and want[side] or 0
		local now = m.open[side]
		now += (goal - now) * (1 - math.exp(-dt * (if math.abs(goal) > 0.05 then 16 else 5)))
		m.open[side] = now
		for _, f in list do
			-- one finger after another, and each with a small life of its own
			local k = math.clamp(now + 0.12 * noise(m, 0.45, 20 + f.late + (if side == "Left" then 7 else 0)), -1, 1)
			local range = FINGER[f.joint] or FINGER[3]
			f.bone.Transform = CFrame.fromAxisAngle(f.axis.Unit, rad(if k < 0 then range[1] * -k else range[2] * k) * f.axis.Magnitude)
		end
	end
	return any
end

--==========================================================================
-- A BLOW, AND WHERE IT LOOKS
--==========================================================================
--[[
	A blow that pushes the body toward `dir` (a world direction) with `power` (0.3 a scratch, 1 a good cut, 2 a great one).
]]
function ZombieMotion.hit(m: Motion, root: CFrame, dir: Vector3, power: number)
	local d = root:VectorToObjectSpace(flat(dir))
	if d.Magnitude < 1e-3 then
		d = Vector3.new(0, 0, 1)
	end
	d = d.Unit
	local s = m.springs
	local side = if m.t % 2 < 1 then 1 else -1
	s.kx.v += 250 * power * d.Z
	s.kz.v -= 210 * power * d.X
	s.ky.v += (150 * d.X + 95 * side) * power
	-- the head is left behind, and then whips over
	s.nx.v -= 150 * power * d.Z
	s.nz.v += 150 * power * d.X
	s.ny.v -= 170 * power * side
	s.px.v += 5.2 * power * d.X * m.scale
	s.pz.v += 5.2 * power * d.Z * m.scale
	s.ar.v -= (260 * d.Z + 90) * power
	s.al.v -= (260 * d.Z - 60) * power
end

-- Lays the blow's springs over whatever `pose` holds. Call once a frame, after the clips.
function ZombieMotion.react(m: Motion, pose: Pose, dt: number, armed: boolean)
	local s = m.springs
	local steps = math.clamp(math.ceil(dt / 0.02), 1, 5)
	local h = math.min(dt, 0.1) / steps
	for _ = 1, steps do
		pull(s.kx, 0, 12, 0.42, h)
		pull(s.ky, 0, 12, 0.42, h)
		pull(s.kz, 0, 12, 0.42, h)
		pull(s.nx, s.kx.v * -0.03, 12, 0.32, h)
		pull(s.ny, s.ky.v * -0.03, 12, 0.32, h)
		pull(s.nz, s.kz.v * -0.03, 12, 0.32, h)
		pull(s.px, 0, 8, 0.6, h)
		pull(s.pz, 0, 8, 0.6, h)
		pull(s.ar, 0, 9, 0.3, h)
		pull(s.al, 0, 9, 0.3, h)
	end
	local function add(bone: string, x: number, y: number, z: number)
		if math.abs(x) + math.abs(y) + math.abs(z) > 0.05 then
			pose[bone] = (pose[bone] or IDENTITY) * CFrame.Angles(rad(x), rad(y), rad(z))
		end
	end
	local function lim(x: number, k: number): number
		return math.clamp(x, -k, k)
	end
	if math.abs(s.px.x) + math.abs(s.pz.x) > 0.004 then
		pose.LowerTorso = CFrame.new(lim(s.px.x, 0.6), 0, lim(s.pz.x, 0.8)) * (pose.LowerTorso or IDENTITY)
	end
	add("UpperTorso", lim(s.kx.x, 34), lim(s.ky.x, 30), lim(s.kz.x, 30))
	add("Head", lim(s.nx.x, 38), lim(s.ny.x, 40), lim(s.nz.x, 34))
	if not armed then
		add("RightUpperArm", lim(s.ar.x, 50), 0, lim(math.abs(s.ar.x) * 0.3, 16))
		add("LeftUpperArm", lim(s.al.x, 50), 0, -lim(math.abs(s.al.x) * 0.3, 16))
	end
end

--[[
	Turns the head (three parts) and the chest (one part) toward `target` (world), as far as a neck goes, smoothly.
	`weight` 0..1: how much it wants to (0 lets it come back).
]]
function ZombieMotion.look(m: Motion, rig: ClipPlayer.Rig, pose: Pose, dt: number, root: CFrame, target: Vector3?, weight: number)
	local s = m.springs
	local wantY, wantP = 0, 0
	if target and weight > 0 then
		local chest = root * ClipPlayer.chest(rig, pose)
		local head = chest * ClipPlayer.link(rig, pose, "Head")
		local to = target - head.Position
		if to.Magnitude > 1 then
			local have, want = chest:VectorToObjectSpace(head.LookVector), chest:VectorToObjectSpace(to.Unit)
			-- behind it: it does not turn its head round
			if want.Z < 0.35 then
				wantY = math.clamp(turn(yawOf(want) - yawOf(have)), rad(-62), rad(62)) * weight
				wantP = math.clamp(math.asin(math.clamp(want.Y, -1, 1)) - math.asin(math.clamp(have.Y, -1, 1)), rad(-32), rad(34)) * weight
			end
		end
	end
	local h = math.min(dt, 0.1)
	for _ = 1, 2 do
		pull(s.lookY, wantY, 8, 0.75, h / 2)
		pull(s.lookP, wantP, 8, 0.75, h / 2)
	end
	if math.abs(s.lookY.x) + math.abs(s.lookP.x) > 0.004 then
		pose.UpperTorso = (pose.UpperTorso or IDENTITY) * CFrame.Angles(0, s.lookY.x * 0.25, 0)
		pose.Head = CFrame.Angles(0, s.lookY.x * 0.75, 0) * CFrame.Angles(s.lookP.x, 0, 0) * (pose.Head or IDENTITY)
	end
end

--==========================================================================
-- THE LEGS: from wherever the hips have ended up to where the feet stand
--==========================================================================
local function shiftHips(rig: ClipPlayer.Rig, pose: Pose, by: Vector3)
	local a0 = rig.a0.LowerTorso
	pose.LowerTorso = CFrame.new(a0:VectorToObjectSpace(by)) * (pose.LowerTorso or IDENTITY)
end

-- The foot's frame in the world: its sole on the ground, turned about its heel (toes up) or its toes (heel up).
local function footFrame(f: Foot): CFrame
	local pivot = if f.pitch > 0 then f.half.Z * 0.8 else -f.half.Z * 0.86
	return CFrame.new(f.pos + Vector3.new(0, f.up, 0)) * CFrame.Angles(0, f.yaw, 0) * CFrame.new(0, 0, pivot) * CFrame.Angles(f.pitch, 0, 0) * CFrame.new(0, f.half.Y, -pivot)
end

function ZombieMotion.legs(m: Motion, rig: ClipPlayer.Rig, pose: Pose, dt: number, root: CFrame)
	if #m.feet ~= 2 then
		return
	end
	-- the picture is drawn a frame after this is worked out, and the root has moved on by then
	local at = root + m.vel * math.min(dt, 1 / 30)
	local hips = ClipPlayer.link(rig, pose, "LowerTorso")
	local frames = {}
	local need = 0
	for i, f in m.feet do
		local cf = at:ToObjectSpace(footFrame(f)) -- in the root's space
		frames[i] = cf
		local ankle = (cf * rig.a1[f.side .. "Foot"]).Position
		local hip = (hips * rig.a0[f.side .. "UpperLeg"]).Position
		local reach = (f.l1 + f.l2) * (if f.swing then 1.02 else 0.985)
		local out = Vector3.new(ankle.X - hip.X, 0, ankle.Z - hip.Z).Magnitude
		local up = math.sqrt(math.max(0.05, reach * reach - out * out))
		need = math.max(need, (hip.Y - ankle.Y) - up)
	end
	-- down at once (a leg cannot be longer than it is), up again smoothly
	need = math.min(need, 1.2 * m.scale)
	m.drop = if need > m.drop then m.drop + (need - m.drop) * math.min(1, dt * 30) else math.max(need, m.drop - dt * 2.2 * m.scale)
	if m.drop > 1e-3 then
		shiftHips(rig, pose, Vector3.new(0, -m.drop, 0))
		hips = ClipPlayer.link(rig, pose, "LowerTorso")
	end
	for i, f in m.feet do
		ArmIK.leg(rig, pose, f.side, hips:ToObjectSpace(frames[i]), hips:VectorToObjectSpace(Vector3.new(0.16 * f.s, 0.1, -1)))
	end
end

--==========================================================================
-- LYING DOWN
--==========================================================================
local LOW_PARTS = { "LowerTorso", "UpperTorso", "Head", "RightLowerArm", "RightHand", "LeftLowerArm", "LeftHand", "RightLowerLeg", "RightFoot", "LeftLowerLeg", "LeftFoot" }
local PARENT = { UpperTorso = "LowerTorso", Head = "UpperTorso", RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm", LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm", RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg", LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg" }

--[[
	A body that is falling, on the ground instead of through it or over it.

	First the whole of it is set down on its lowest point. Then, as the hips come over, it goes LIMP: each part turns about
	its own joint until its far end rests on the ground (the back, then the head, then the arms, the legs last), and any
	part that would be under the ground is brought up to it. So a hunched body and a straight one both end up lying flat,
	whatever the clip says, and a knee that stayed up for a moment falls over by its own weight.
	`weight` is how much of the fall is blended in; `dt` counts how long it has been down. `held`: what is still in its
	hands is laid flat too, and its point is never under the ground.
]]
type Limp = { bone: string, tip: string?, order: "body" | "arm" | "leg" | "end", most: number }

local LIMP: { Limp } = {
	{ bone = "UpperTorso", tip = "Head", order = "body", most = 60 },
	{ bone = "Head", tip = nil, order = "body", most = 50 },
	{ bone = "RightUpperArm", tip = "RightLowerArm", order = "arm", most = 170 },
	{ bone = "RightLowerArm", tip = "RightHand", order = "arm", most = 110 },
	{ bone = "RightHand", tip = nil, order = "end", most = 70 },
	{ bone = "LeftUpperArm", tip = "LeftLowerArm", order = "arm", most = 170 },
	{ bone = "LeftLowerArm", tip = "LeftHand", order = "arm", most = 110 },
	{ bone = "LeftHand", tip = nil, order = "end", most = 70 },
	{ bone = "RightUpperLeg", tip = "RightLowerLeg", order = "leg", most = 100 },
	{ bone = "RightLowerLeg", tip = "RightFoot", order = "leg", most = 90 },
	{ bone = "RightFoot", tip = nil, order = "end", most = 70 },
	{ bone = "LeftUpperLeg", tip = "LeftLowerLeg", order = "leg", most = 100 },
	{ bone = "LeftLowerLeg", tip = "LeftFoot", order = "leg", most = 90 },
	{ bone = "LeftFoot", tip = nil, order = "end", most = 70 },
}

-- What a hand holds: `at` the fist and `along` the haft in the hand's own frame, `reach` how far the point is from the fist.
export type Held = { side: string, at: Vector3, along: Vector3, reach: number }

function ZombieMotion.lie(m: Motion, rig: ClipPlayer.Rig, pose: Pose, weight: number, dt: number, held: { Held }?)
	local cf: { [string]: CFrame } = {}
	local function at(bone: string): CFrame
		local c = cf[bone]
		if c then
			return c
		end
		local link = ClipPlayer.link(rig, pose, bone)
		local up = PARENT[bone]
		c = if up then at(up) * link else link
		cf[bone] = c
		return c
	end
	local function lowest(bone: string): number
		local b = if rig.joints[bone] then m.bulk[bone] else nil
		if not b then
			return math.huge
		end
		local c, v = at(bone) * b.frame, b.size
		return c.Y - (math.abs(c.XVector.Y) * v.X + math.abs(c.YVector.Y) * v.Y + math.abs(c.ZVector.Y) * v.Z) / 2
	end
	-- how far over the hips have come: 0 standing or kneeling, 1 lying
	local over = smooth(math.clamp((0.62 - at("LowerTorso").YVector.Y) / 0.42, 0, 1)) * weight
	--[[
		ON ITS KNEES, or on its seat. A shin that has gone back under a thigh that points down is a knee on the ground: the
		body rests on the knee, the shin lies behind it and the foot is stretched out. With both knees higher than the hips
		it sits: the seat is on the ground.
	]]
	local kneel: { [string]: number } = {} -- of a shin or a foot: how much its leg kneels
	local rest: { [string]: number } = {} -- the underside of that knee
	local sit = 1
	for _, side in { "Right", "Left" } do
		local thigh, shin, foot = side .. "UpperLeg", side .. "LowerLeg", side .. "Foot"
		local b = m.bulk[shin]
		if not (b and rig.joints[thigh] and rig.joints[shin] and rig.joints[foot]) then
			sit = 0
			continue
		end
		local hip = (at("LowerTorso") * rig.a0[thigh]).Position
		local knee = (at(thigh) * rig.a0[shin]).Position
		local ankle = (at(shin) * rig.a0[foot]).Position
		local up, back = (knee - hip).Unit.Y, (ankle - knee).Unit.Y
		sit = math.min(sit, smooth(math.clamp(up / 0.45, 0, 1)))
		kneel[shin] = smooth(math.clamp((back + 0.66) / 0.4, 0, 1)) * smooth(math.clamp((-up - 0.12) / 0.3, 0, 1)) * (1 - over)
		rest[shin] = knee.Y - math.min(b.size.X, b.size.Z) / 2
		kneel[foot], rest[foot] = kneel[shin], rest[shin]
	end
	local low = math.huge
	for _, bone in LOW_PARTS do
		local l = lowest(bone)
		if l < math.huge then
			local k = kneel[bone] or 0
			low = math.min(low, if k > 0 then l + (rest[bone] - l) * k else l)
		end
	end
	if low == math.huge then
		return
	end
	local floor = -m.ground
	m.down = if over > 0.85 then m.down + dt else 0
	low += (lowest("LowerTorso") - low) * math.max(over, sit)
	shiftHips(rig, pose, Vector3.new(0, (floor - low) * weight, 0))
	table.clear(cf)
	-- things fall faster and faster
	local arms = math.clamp(m.down / 0.3, 0, 1) ^ 2
	local legs = math.clamp((m.down - 0.12) / 0.42, 0, 1) ^ 2
	-- turns `bone` about its joint until `tip` (which moves with it) is at the height `height`, `w` of the way; `toward`: which
	-- way over the ground it goes (its own, when nothing is said)
	local function swing(bone: string, joint: CFrame, origin: Vector3, tip: Vector3, height: number, w: number, most: number, toward: Vector3?)
		local d = tip - origin
		local long = d.Magnitude
		if long < 0.05 or w <= 0 then
			return
		end
		local want = math.clamp((height - origin.Y) / long, -1, 1)
		local along = toward or Vector3.new(d.X, 0, d.Z)
		if along.Magnitude < 0.08 * long then
			-- it stands straight up: it falls the way its own joint faces
			local f, x = joint.LookVector, joint.XVector
			along = Vector3.new(f.X + x.X * 0.3, 0, f.Z + x.Z * 0.3)
		end
		if along.Magnitude < 1e-3 then
			return
		end
		local to = along.Unit * math.sqrt(math.max(0, 1 - want * want)) + Vector3.new(0, want, 0)
		local axis = d.Unit:Cross(to)
		local angle = math.atan2(axis.Magnitude, d.Unit:Dot(to))
		if axis.Magnitude > 1e-4 and angle > 1e-3 then
			local by = CFrame.fromAxisAngle(axis.Unit, math.min(angle, math.rad(most)) * w)
			local r = joint.Rotation
			local p = pose[bone] or CFrame.identity
			pose[bone] = CFrame.new(p.Position) * (r:Inverse() * by * r) * p.Rotation
			table.clear(cf)
		end
	end
	-- the shin of a kneeling leg along the ground, and the foot stretched out behind it
	for _, side in { "Right", "Left" } do
		local thigh, shin, foot = side .. "UpperLeg", side .. "LowerLeg", side .. "Foot"
		local k = kneel[shin] or 0
		if k > 0 then
			local b = m.bulk[shin]
			local joint = at(thigh) * rig.a0[shin]
			local ankle = (at(shin) * rig.a0[foot]).Position
			local behind = Vector3.new(ankle.X - joint.X, 0, ankle.Z - joint.Z)
			swing(shin, joint, joint.Position, ankle, floor + math.min(b.size.X, b.size.Z) / 2, k * weight, 60, behind)
			local sole = m.bulk[foot]
			if sole then
				joint = at(shin) * rig.a0[foot]
				local here = at(foot)
				local origin = here * rig.a1[foot].Position
				local c = (here * sole.frame).Position
				swing(foot, joint, origin, c + (c - origin) * 0.9, floor + math.min(sole.size.X, sole.size.Y) / 2, k * weight, 78, behind)
			end
		end
	end
	for _, l in LIMP do
		local b, a0 = m.bulk[l.bone], rig.a0[l.bone]
		if b and a0 and rig.joints[l.bone] then
			local here, v = at(l.bone), b.size
			local up = PARENT[l.bone]
			local joint = (if up then at(up) else CFrame.identity) * a0
			local origin = here * rig.a1[l.bone].Position
			-- the far end, and how thick the part is there
			local thin = math.min(v.X, v.Y, v.Z) / 2
			local tip: Vector3
			if l.tip and rig.a0[l.tip] then
				tip = here * rig.a0[l.tip].Position
			elseif l.bone == "Head" then
				tip = here * b.frame * Vector3.new(0, v.Y / 2, 0)
				thin = math.min(v.X, v.Z) * 0.45
			else
				local c = (here * b.frame).Position
				tip = c + (c - origin) * 0.9
			end
			if l.bone == "UpperTorso" then
				-- on its side a chest is as thick as the shoulders are wide
				local over2 = math.abs(here.XVector.Y)
				thin = v.Z * 0.45 * (1 - over2) + (v.X * 0.5 + 0.3 * m.scale) * over2
			end
			local under = tip.Y < floor + thin
			local w = if under then weight elseif l.order == "body" then over elseif l.order == "arm" then arms elseif l.order == "leg" then legs else arms * 0.8
			swing(l.bone, joint, origin, tip, floor + thin, w, l.most)
		end
	end
	for _, h in held or {} do
		local bone = h.side .. "Hand"
		local a0 = rig.a0[bone]
		if a0 and rig.joints[bone] then
			local joint = at(PARENT[bone]) * a0
			local here = at(bone)
			local fist = here * h.at
			local point = fist + here:VectorToWorldSpace(h.along) * h.reach
			swing(bone, joint, fist, point, floor + 0.12, if point.Y < floor + 0.12 then weight else arms, 120)
		end
	end
end

return ZombieMotion
