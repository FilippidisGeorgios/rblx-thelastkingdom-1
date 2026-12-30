--!strict
--[[
	DrownedMotion (2026-12-30)
	How the Drowned One moves (docs/systems/DrownedYards.md): a starved body half as large again as a man, that has lived in black
	water for years. The server carries its middle and says what it does (`Do`); this is what that looks like, worked out live from
	the skeleton, picture by picture.

	  Swim    hand over hand, slowly, as if it climbed through the water; the body rolls with every reach
	  Hunt    its arms lie back along it and the whole body goes in waves; only its crown and its eyes cut the water. Near you, its
	          hands come up out of the water, before its face
	  Rear    it stands up out of the water before the ledge, as high as a man on a horse, and its arms go up: the warning
	  Wave    they come down, and it with them
	  Knock   from below, with both palms, against what floats
	  Take    its hands are on both sides of your face; and it goes down with you
	  Lie     in its last pool: a back, a crown, hair on the water
	  Rise    on its hands, its head hanging; and then the head comes up
	  Crawl   it runs on its hands. Each stays where it struck the ground until the body has gone over it; the legs are dragged. The
	          head never moves: it looks at you
	  Bars    it strikes the bars, and looks through between two of them

	The middle of the body is always carried upright (its root only turns about the upright): how it lies is in `pose.LowerTorso`.

	    local s = DrownedMotion.new(rig)
	    local pose, open = DrownedMotion.step(s, dt, at, { does = "Crawl", since = 0.4, speed = 18, look = eyes, ground = f, level = nil })

	Location: ReplicatedStorage.Shared.Anim.DrownedMotion. Pure arithmetic on a pose table. Used by
	Client/Controllers/DrownedController; looked at offline with tools/luau/checks/drowned_look.js.
]]

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Springs = require(script.Parent.Springs)

local DrownedMotion = {}

-- At the bars: so long from one blow to the next, and so long it strikes them. (Its sounds ask: Controllers/DrownedController.)
DrownedMotion.BEAT = 0.46
DrownedMotion.STRIKES = 3.6

local rad = math.rad
local V = Vector3.new
local SIDES: { [string]: number } = { Right = 1, Left = -1 }

export type Pose = { [string]: CFrame }
export type Given = {
	does: string, -- what the server says it does
	since: number, -- for how long
	speed: number, -- studs a second
	turn: number?, -- radians a second (left is +)
	level: number?, -- how high the water stands (nil: none)
	near: number?, -- how far whoever it is after is
	look: Vector3?, -- what its face seeks
	ground: ((Vector3) -> number?)?,
}
type Hand = { at: Vector3, from: Vector3, planted: boolean, was: boolean }
export type Drowned = {
	rig: ClipPlayer.Rig,
	k: number, -- how long its arms are (1 = a common body's, 2.15 studs)
	u: number, -- how large it is
	middle: Vector3, -- where the middle of its breast is in the breast's own space (a body of one skin has its origin anywhere)
	stroke: number, -- where in its stroke or its gait it is
	wave: number, -- where in the wave of its body
	was: string,
	last: Pose,
	from: Pose?,
	arms: { [string]: { hand: CFrame, elbow: Vector3 } }, -- where its hands and elbows were when the state changed (the chest's space)
	blend: number,
	long: number,
	hands: { [string]: Hand },
	feet: { [string]: Vector3 },
	roll: Springs.Num,
	speed: Springs.Num,
	near: Springs.Num,
	sunk: number, -- how far its hips went to bring its face before yours
	slaps: number, -- how often a hand has struck the ground (for its sound)
	slapAt: Vector3?,
}

-- so long one state goes over into the next
local INTO: { [string]: number } = { Hunt = 0.4, Rear = 0.55, Wave = 0.09, Knock = 0.22, Take = 0.22, Rise = 0.5, Crawl = 0.3, Bars = 0.25, Lie = 1.1 }

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local smooth = Springs.smooth

function DrownedMotion.new(rig: ClipPlayer.Rig): Drowned
	local a0, a1 = rig.a0, rig.a1
	local arm = (a0.RightLowerArm.Position - a1.RightUpperArm.Position).Magnitude + (a0.RightHand.Position - a1.RightLowerArm.Position).Magnitude
	local leg = (a0.RightLowerLeg.Position - a1.RightUpperLeg.Position).Magnitude + (a0.RightFoot.Position - a1.RightLowerLeg.Position).Magnitude
	local function hand(): Hand
		return { at = Vector3.zero, from = Vector3.zero, planted = false, was = false }
	end
	return {
		rig = rig,
		k = arm / 2.15,
		u = leg / 2,
		middle = V((a0.RightUpperArm.Position.X + a0.LeftUpperArm.Position.X) / 2, 0, 0),
		stroke = 0,
		wave = 0,
		was = "",
		last = {},
		from = nil,
		arms = {},
		blend = 1,
		long = 0.3,
		hands = { Right = hand(), Left = hand() },
		feet = {},
		roll = Springs.num(),
		speed = Springs.num(),
		near = Springs.num(),
		sunk = 0,
		slaps = 0,
		slapAt = nil,
	}
end

--==========================================================================
-- Small helpers
--==========================================================================
-- a closed curve through these points (0..1 once round)
local function round(points: { Vector3 }, x: number): Vector3
	local n = #points
	local f = (x % 1) * n
	local i = math.floor(f)
	local t = f - i
	local a, b, c, d = points[(i - 1) % n + 1], points[i % n + 1], points[(i + 1) % n + 1], points[(i + 2) % n + 1]
	return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t)
end

--[[
	Turns a part of the trunk or of a leg by `turn` away from how it is on a body that stands quite straight. (The dead are saved in
	their stoop: a joint at rest is not straight.) `shift`: and moves it, for the hips.
]]
local function bend(s: Drowned, pose: Pose, part: string, turn: CFrame, shift: Vector3?)
	local a0, a1 = s.rig.a0[part], s.rig.a1[part]
	if a0 and a1 then
		pose[part] = CFrame.new(shift or Vector3.zero) * a0.Rotation:Inverse() * turn * a1.Rotation
	end
end

-- Where a hand is in the chest's space, and which way from the shoulder its elbow lies.
local function armOf(s: Drowned, pose: Pose, side: string): { hand: CFrame, elbow: Vector3 }
	local rig = s.rig
	local elbow = ClipPlayer.link(rig, pose, side .. "UpperArm") * rig.a0[side .. "LowerArm"].Position
	return { hand = ClipPlayer.hand(rig, pose, side), elbow = elbow - rig.a0[side .. "UpperArm"].Position }
end

-- A hand to `at` in the CHEST's space, its fingers and its palm so (chest space too).
local function put(s: Drowned, pose: Pose, side: string, at: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3)
	local rig = s.rig
	local shoulder = rig.a0[side .. "UpperArm"].Position
	local way = at - shoulder
	local most = 2.05 * s.k
	if way.Magnitude > most then
		at = shoulder + way.Unit * most
	end
	ArmIK.solve(rig, pose, side, Springs.hand(at, fingers, palm) * ClipPlayer.palm(rig, side), elbow, 0.4)
end

-- The same, but `at` is said from the MIDDLE of its breast: x is how far to the side.
local function reach(s: Drowned, pose: Pose, side: string, at: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3)
	put(s, pose, side, at + s.middle, fingers, palm, elbow)
end

-- The same, but everything is said in the WORLD.
local function reachWorld(s: Drowned, pose: Pose, root: CFrame, side: string, at: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3)
	local chest = root * ClipPlayer.chest(s.rig, pose)
	put(s, pose, side, chest:PointToObjectSpace(at), chest:VectorToObjectSpace(fingers), chest:VectorToObjectSpace(palm), chest:VectorToObjectSpace(elbow))
end

-- Its face seeks `look` (world), as far as a neck goes: `most` degrees away from straight on.
local function face(s: Drowned, pose: Pose, root: CFrame, look: Vector3, most: number, tilt: number)
	local rig = s.rig
	if not (rig.a0.Head and rig.a1.Head) then
		return
	end
	local neck = root * ClipPlayer.chest(rig, pose) * rig.a0.Head
	local way = look - neck.Position
	if way.Magnitude < 0.3 then
		return
	end
	local want = neck.Rotation:Inverse() * CFrame.lookAt(Vector3.zero, way).Rotation * CFrame.Angles(0, 0, rad(tilt))
	local axis, angle = want:ToAxisAngle()
	local turned = if angle > rad(most) then CFrame.fromAxisAngle(axis, rad(most)) else want
	pose.Head = turned * rig.a1.Head.Rotation
end

-- How high the middle of its hips is to be over what it stands on, whatever height the root is carried at.
local function hipsAt(root: CFrame, y: number): number
	return y - root.Position.Y
end

local function groundAt(given: Given, p: Vector3, other: number): number
	local f = given.ground
	return f and f(p) or other
end

-- The legs in the water: a slow kick, one after the other, the feet pointed.
local function kick(s: Drowned, pose: Pose, much: number, knees: number)
	for side, x in SIDES do
		local a = math.sin(s.wave * 2 * math.pi + (if x > 0 then 0 else math.pi))
		local b = math.sin(s.wave * 2 * math.pi + (if x > 0 then 0 else math.pi) - 1.1)
		bend(s, pose, side .. "UpperLeg", CFrame.Angles(rad(a * much + knees * 0.45), 0, rad(4 * x)))
		bend(s, pose, side .. "LowerLeg", CFrame.Angles(rad(-knees - math.max(0, -b) * much * 1.1), 0, 0))
		bend(s, pose, side .. "Foot", CFrame.Angles(rad(-48 - b * 12), 0, 0))
	end
end

--==========================================================================
-- In the water
--==========================================================================
-- one stroke, in the chest's space, for the right hand (x is mirrored for the left): far ahead, out and down, back to the hip, and
-- close along the body to the front again. (Along the body is Y; Z is its back.)
local STROKE = { V(0.42, 2.0, -0.25), V(0.95, 1.25, -1.0), V(1.0, -0.1, -1.25), V(0.72, -1.25, -0.5), V(0.62, -0.75, 0.15), V(0.5, 0.7, 0.1) }

local function swim(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local speed = s.speed.x
	-- (one stroke carries it so far; a body that only drifts still moves)
	s.stroke += dt * math.clamp(speed / (15 * s.u / 1.5), 0.16, 1.25)
	s.wave += dt * math.clamp(0.35 + speed / 26, 0.35, 1.7)
	local rolls = math.sin(s.stroke * 2 * math.pi)
	local roll = Springs.ease(s.roll, 13 * rolls + math.clamp((given.turn or 0) * 9, -20, 20), 7, dt)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-84), 0, 0) * CFrame.Angles(0, rad(roll * 0.8), rad(-4 * rolls)))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(7), rad(roll * 0.5), rad(5 * rolls)))
	for side, x in SIDES do
		local p = round(STROKE, s.stroke + (if x > 0 then 0 else 0.5))
		local ahead = round(STROKE, s.stroke + (if x > 0 then 0 else 0.5) + 0.05) - p
		local fingers = V(0, 1, -0.15) * 0.8 + ahead.Unit * 0.35
		reach(s, pose, side, V(p.X * x, p.Y, p.Z) * s.k, V(fingers.X * x, math.max(0.15, fingers.Y), fingers.Z), V(-0.2 * x, -0.25, -1), V(1 * x, -0.15, 0.35))
	end
	kick(s, pose, 13, 12)
	face(s, pose, root, given.look or root * V(0, -3, -20), 82, 5 * math.sin(s.wave * 1.7))
	return { Right = -0.35, Left = -0.35 }
end

local function hunt(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local speed = s.speed.x
	s.wave += dt * math.clamp(0.7 + speed / 22, 0.7, 2.6)
	local w = s.wave * 2 * math.pi
	local close = Springs.ease(s.near, if given.near and given.near < 13 then 1 else 0, 9, dt)
	local roll = Springs.ease(s.roll, math.clamp((given.turn or 0) * 10, -26, 26), 8, dt)
	-- a wave from the breast to the feet, from side to side (it lies on its belly: that is about its own back-to-front line)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-90 + 17 * close), 0, 0) * CFrame.Angles(0, rad(roll), rad(9 * math.sin(w - 1.1))))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(3 + 15 * close), 0, rad(-13 * math.sin(w - 0.3))))
	for side, x in SIDES do
		-- back along the body, the palms up; near you they are before its face, out of the water
		local back = V(0.72 * x, -1.72, 0.22) + V(0.08 * math.sin(w - 1.6), 0, 0)
		local up = V(0.85 * x, 1.72 + 0.12 * math.sin(w * 0.5 + x), 0.5)
		local at = back:Lerp(V(1.45 * x, 0.2, 0.3), smooth(math.clamp(close * 2, 0, 1))):Lerp(up, smooth(math.clamp(close * 2 - 1, 0, 1)))
		reach(s, pose, side, at * s.k, V(0, -1, 0.1):Lerp(V(-0.1 * x, 1, 0.45), close), V(-0.35 * x, 0, 1):Lerp(V(-0.45 * x, 0.35, -1), close), V(1 * x, -0.2, 0.5))
	end
	for side, x in SIDES do
		bend(s, pose, side .. "UpperLeg", CFrame.Angles(rad(6 * math.sin(w - 2)), 0, rad(2.5 * x + 12 * math.sin(w - 2.1))))
		bend(s, pose, side .. "LowerLeg", CFrame.Angles(rad(-10 - 6 * math.sin(w - 2.6)), 0, 0))
		bend(s, pose, side .. "Foot", CFrame.Angles(rad(-55), 0, 0))
	end
	face(s, pose, root, given.look or root * V(0, 0.6, -20), 84, 0)
	return { Right = 0.1 - 0.85 * close, Left = 0.1 - 0.85 * close }
end

-- upright in the water; `up` 0..1: how far its arms are up
local function upright(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given, up: number, lean: number)
	s.wave += dt * 0.55
	local breath = math.sin(s.wave * 2 * math.pi)
	Springs.ease(s.roll, 0, 5, dt)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-lean), 0, rad(2.5 * breath)))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(4 + 15 * up), 0, rad(-3 * breath)))
	for side, x in SIDES do
		local shiver = 0.05 * math.sin(os.clock() * 23 + x * 2) * up
		-- (not like somebody who gives himself up: the arms are long and wide, and the hands hang from them like hooks)
		local low, high = V(1.6 * x, -0.5, -0.7), V(1.85 * x, 1.95 + shiver, -0.55)
		reach(s, pose, side, low:Lerp(high, smooth(up)) * s.k, V(0.25 * x, 0.35 - 0.55 * up, -1), V(-0.2 * x, -1, 0.15), V(1 * x, -0.1 + 0.5 * up, 0.45))
	end
	kick(s, pose, 15, 22)
	if given.look then
		face(s, pose, root, given.look, 74, 9 * math.sin(s.wave * 3))
	end
end

local function rear(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	upright(s, pose, root, dt, given, math.clamp(given.since / 0.95, 0, 1), 4)
	return { Right = -0.75, Left = -0.75 }
end

-- the arms come down and the whole of it with them
local function wave(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local t = smooth(given.since / 0.34)
	s.wave += dt
	Springs.ease(s.roll, 0, 5, dt)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-4 - 74 * t), 0, 0), V(0, -0.5 * t * s.u, -1.1 * t * s.u))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(20 - 44 * t), 0, 0))
	for side, x in SIDES do
		local a = V(1.85 * x, 1.95, -0.55):Lerp(V(0.75 * x, 1.3, -1.35), math.min(1, t * 1.6)):Lerp(V(0.95 * x, -0.1, -1.5), math.clamp(t * 2 - 1, 0, 1))
		reach(s, pose, side, a * s.k, V(0, 0.7, -0.9), V(0, -0.75, -0.7), V(1 * x, 0, 0.3))
	end
	kick(s, pose, 20, 16)
	face(s, pose, root, given.look or root * V(0, 0, -20), 80, 0)
	return { Right = -0.7, Left = -0.7 }
end

-- from below, with both palms
local function knock(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local t = math.clamp(given.since / 0.2, 0, 1)
	local back = smooth((given.since - 0.45) / 0.6)
	s.wave += dt * 1.6
	Springs.ease(s.roll, 0, 5, dt)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-16 - 50 * back), 0, 0), V(0, 1.4 * s.u * smooth(t) * (1 - back), 0))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(14), 0, 0))
	for side, x in SIDES do
		reach(s, pose, side, (V(0.8 * x, 0.9, -0.8):Lerp(V(0.72 * x, 2.1, -0.15), smooth(t))) * s.k, V(0.3 * x, 0.35, -1), V(0, 1, 0), V(1 * x, -0.2, 0))
	end
	kick(s, pose, 18, 14)
	face(s, pose, root, root * V(0, 12, -6), 70, 0)
	return { Right = -0.6, Left = -0.6 }
end

--==========================================================================
-- It has somebody
--==========================================================================
-- How far the hips are to be moved (in the root's space) so that its head comes before `eyes`, `gap` from them and as high.
local function toFace(s: Drowned, pose: Pose, root: CFrame, eyes: Vector3, gap: number): Vector3
	local rig = s.rig
	if not (rig.a0.Head and rig.a1.Head) then
		return Vector3.zero
	end
	pose.Head = rig.a0.Head.Rotation:Inverse() * rig.a1.Head.Rotation
	local head = (ClipPlayer.chest(rig, pose) * ClipPlayer.link(rig, pose, "Head")).Position
	local them = root:PointToObjectSpace(eyes)
	return V(0, math.clamp(them.Y + 0.1 - head.Y, -3.2 * s.u, 2 * s.u), math.clamp(them.Z + gap - head.Z, -1.2, 2))
end

local function take(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local t = given.since
	s.wave += dt * 1.3
	Springs.ease(s.roll, 0, 5, dt)
	local level = given.level
	local wet = level ~= nil and level > root.Position.Y - 4
	local eyes = given.look or root * V(0, 1.2, -3)
	if wet then
		-- up out of the water to your face, and then down with you
		local up = smooth(t / 0.16)
		local down = smooth((t - 0.34) / 0.85)
		local lean = CFrame.Angles(rad(-34 + 14 * up - 8 * down), 0, rad(9 * down))
		bend(s, pose, "LowerTorso", lean)
		bend(s, pose, "UpperTorso", CFrame.Angles(rad(-6), 0, rad(-5 * down)))
		local to = toFace(s, pose, root, eyes, 1.9)
		-- (what it has goes down with it: from here on it is not the eyes that say how high its face is)
		s.sunk = if t < 0.34 then to.Y else s.sunk
		eyes = V(eyes.X, eyes.Y - 2.3 * down * s.u, eyes.Z)
		bend(s, pose, "LowerTorso", lean, V(0, (if t < 0.34 then to.Y else s.sunk) * up - 2.3 * down * s.u, to.Z * up + 0.3 * s.u * (1 - up)))
		kick(s, pose, 22, 20)
	else
		local y = groundAt(given, root.Position, root.Position.Y - 3 * s.u)
		local up = smooth(t / 0.2)
		local lean = CFrame.Angles(rad(-62 + 30 * up), 0, 0)
		bend(s, pose, "LowerTorso", lean)
		bend(s, pose, "UpperTorso", CFrame.Angles(rad(-8), 0, 0))
		-- up from its hands to your face, on its bent legs
		local to = toFace(s, pose, root, eyes, 1.9)
		local low, high = hipsAt(root, y + 0.95 * s.u), hipsAt(root, y + 2.5 * s.u)
		bend(s, pose, "LowerTorso", lean, V(0, low + (math.clamp(to.Y, low, high) - low) * up, 0.5 * s.u + (to.Z - 0.5 * s.u) * up))
		for side, x in SIDES do
			local foot = root * V(0.55 * x * s.u, 0, 1.6 * s.u)
			local at = V(foot.X, groundAt(given, foot, y) + 0.2, foot.Z)
			local hips = root * ClipPlayer.link(s.rig, pose, "LowerTorso")
			ArmIK.leg(s.rig, pose, side, hips:ToObjectSpace(CFrame.new(at) * root.Rotation * CFrame.Angles(rad(-70), 0, 0)), hips:VectorToObjectSpace(root:VectorToWorldSpace(V(0.3 * x, -0.4, -1))))
		end
	end
	-- its hands on both sides of your face
	local right, look = root.RightVector, root.LookVector
	for side, x in SIDES do
		local shut = smooth(t / 0.22)
		local at = eyes + right * ((1.9 - 1.15 * shut) * x) - V(0, 0.25, 0) - look * (0.9 - 0.5 * shut)
		reachWorld(s, pose, root, side, at, look + V(0, 0.45, 0) - right * (0.2 * x), -right * x + look * 0.15, right * (0.9 * x) + V(0, -0.6, 0))
	end
	face(s, pose, root, eyes, 80, 10 * math.sin(t * 5))
	return { Right = -0.5 + 0.5 * smooth(t / 0.3), Left = -0.5 + 0.5 * smooth(t / 0.3) }
end

--==========================================================================
-- Without its water
--==========================================================================
-- The legs are dragged: each foot follows its hip like something on a rope.
local function drag(s: Drowned, pose: Pose, root: CFrame, given: Given, y: number)
	local rig, u = s.rig, s.u
	local hips = root * ClipPlayer.link(rig, pose, "LowerTorso")
	for side, x in SIDES do
		local hip = hips * rig.a0[side .. "UpperLeg"].Position
		local long = 1.86 * u
		local foot = s.feet[side]
		if not foot or flat(foot - hip).Magnitude > long * 2.5 or flat(foot - hip).Magnitude < 0.2 then
			foot = hip - root.LookVector * long + root.RightVector * (0.35 * x * u)
		end
		local way = flat(foot - hip)
		-- (never under the body, never wide of it)
		local own = root:VectorToObjectSpace(way.Unit)
		own = V(math.clamp(own.X, 0.1 * x - 0.42, 0.1 * x + 0.42), 0, math.max(own.Z, 0.5)).Unit
		local at = hip + root:VectorToWorldSpace(own) * long
		at = V(at.X, groundAt(given, at, y) + 0.22 * u, at.Z)
		s.feet[side] = at
		local along = flat(hip - at)
		local toes = CFrame.lookAt(at, at + along) * CFrame.Angles(rad(-78), 0, 0)
		ArmIK.leg(rig, pose, side, hips:ToObjectSpace(toes), hips:VectorToObjectSpace(V(0, -1, 0) + root.RightVector * (0.7 * x) + root.LookVector * 0.2))
	end
end

--[[
	One hand strikes the ground, and stays there while the body goes over it; then it is thrown forward. `share`: how much of its
	round a hand is on the ground.
]]
local function gait(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given, y: number, speed: number)
	local u = s.u
	local arm = 2.15 * s.k
	local front, back, share = 0.72 * arm, 0.56 * arm, 0.44
	local period = math.clamp((front + back) / math.max(speed, 1) / share, 0.3, 1.6)
	if speed > 1 then
		s.stroke += dt / period
	end
	local chest = root * ClipPlayer.chest(s.rig, pose)
	for side, x in SIDES do
		local h = s.hands[side]
		local p = (s.stroke + (if x > 0 then 0 else 0.5)) % 1
		local down = p < share
		local shoulder = chest * s.rig.a0[side .. "UpperArm"].Position
		-- where it is to strike: ahead of where the shoulder will be then
		local aim = flat(shoulder) + root.LookVector * front + root.RightVector * (0.3 * x * arm)
		aim = V(aim.X, groundAt(given, V(aim.X, y + 2, aim.Z), y) + 0.12, aim.Z)
		if down then
			if not h.planted then
				h.planted = true
				h.at = if h.was then V(h.at.X, aim.Y, h.at.Z) else aim
				h.from = h.at
				s.slaps += 1
				s.slapAt = h.at
			end
		else
			if h.planted then
				h.planted = false
				h.from = h.at
			end
			local t = (p - share) / (1 - share)
			local e = smooth(t)
			h.at = h.from:Lerp(aim, e) + V(0, 0.75 * arm * math.sin(math.pi * t), 0) + root.RightVector * (0.4 * x * arm * math.sin(math.pi * t))
		end
		h.was = true
		local lift = if down then 0 else math.sin(math.pi * (p - share) / (1 - share))
		local fingers = root.LookVector + root.RightVector * (0.3 * x) + V(0, 0.1 - 0.9 * lift, 0)
		reachWorld(s, pose, root, side, h.at, fingers, V(0, -1, 0) - root.LookVector * (0.7 * lift), root.RightVector * (1 * x) + V(0, 0.5, 0) - root.LookVector * 0.35)
	end
end

local function crawl(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local u = s.u
	local speed = s.speed.x
	local y = groundAt(given, root.Position, root.Position.Y - 3 * u)
	-- the body falls onto each hand in turn
	local beat = s.stroke * 2 * math.pi
	local much = math.clamp(speed / 14, 0.15, 1)
	local dip = math.cos(beat * 2 - 0.9) * much
	local side = math.sin(beat + 0.5) * much
	local roll = Springs.ease(s.roll, 9 * side + math.clamp((given.turn or 0) * 7, -16, 16), 14, dt)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-82 + 4 * dip), rad(5 * side), 0) * CFrame.Angles(0, rad(roll), 0), V(0.1 * side * u, hipsAt(root, y + (0.62 + 0.05 * dip) * u), 0.55 * u))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(12 - 7 * dip), rad(roll * 0.5), rad(-12 * side)))
	gait(s, pose, root, dt, given, y, speed)
	drag(s, pose, root, given, y)
	-- the head never moves
	face(s, pose, root, given.look or root * V(0, 0, -30), 92, 7 * math.sin(os.clock() * 1.3))
	local r, l = s.hands.Right.planted, s.hands.Left.planted
	return { Right = if r then -0.7 else -0.15, Left = if l then -0.7 else -0.15 }
end

local function lie(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	s.wave += dt * 0.16
	local breath = math.sin(s.wave * 2 * math.pi)
	Springs.ease(s.roll, 0, 3, dt)
	table.clear(s.feet)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-86), 0, rad(6)) * CFrame.Angles(0, rad(5 + 2 * breath), 0), V(0, 0.25 * breath * 0.3, 0))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(-7), 0, rad(-9)))
	reach(s, pose, "Right", V(1.35, 1.35, -0.45) * s.k, V(0.4, 1, -0.1), V(0, 0, -1), V(1, -0.2, 0.3))
	reach(s, pose, "Left", V(-1.8, -0.15, -0.5) * s.k, V(-1, 0.3, -0.1), V(0, 0, -1), V(-0.6, -0.8, 0.3))
	for side, x in SIDES do
		bend(s, pose, side .. "UpperLeg", CFrame.Angles(rad(8), 0, rad(9 * x)))
		bend(s, pose, side .. "LowerLeg", CFrame.Angles(rad(-14 - 8 * x), 0, 0))
		bend(s, pose, side .. "Foot", CFrame.Angles(rad(-50), 0, 0))
	end
	pose.Head = CFrame.Angles(rad(-8), rad(22), rad(10)) * (if s.rig.a1.Head then s.rig.a1.Head.Rotation else CFrame.identity)
	return { Right = -0.2, Left = -0.2 }
end

-- on its hands: the breast comes up out of the water, the head hangs; and then it looks
local function rise(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local u, arm, t = s.u, 2.15 * s.k, given.since
	local y = groundAt(given, root.Position, root.Position.Y - 3 * u)
	local up = smooth((t - 0.25) / 1.0)
	local head = smooth((t - 1.15) / 0.28)
	Springs.ease(s.roll, 0, 4, dt)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-86 + 6 * up), 0, 0), V(0, hipsAt(root, y + (0.34 + 0.28 * up) * u), 0.55 * u))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(-12 + 28 * up), 0, rad(4 * math.sin(t * 3))))
	local chest = root * ClipPlayer.chest(s.rig, pose)
	for side, x in SIDES do
		local h = s.hands[side]
		local shoulder = chest * s.rig.a0[side .. "UpperArm"].Position
		local at = flat(shoulder) + root.LookVector * ((0.46 + 0.16 * x) * arm) + root.RightVector * (0.42 * x * arm)
		at = V(at.X, groundAt(given, V(at.X, y + 2, at.Z), y) + 0.12, at.Z)
		-- (one after the other they come up out of the water and are set down)
		local set = smooth((t - (if x > 0 then 0.1 else 0.42)) / 0.4)
		h.at = at + V(0, 0.8 * arm * math.sin(math.pi * set), 0) - V(0, 0.7 * arm * (1 - set), 0)
		h.planted, h.was, h.from = set >= 1, true, at
		reachWorld(s, pose, root, side, h.at, root.LookVector + root.RightVector * (0.35 * x) + V(0, 0.1, 0), V(0, -1, 0), root.RightVector * (1 * x) + V(0, 0.45, 0) - root.LookVector * 0.3)
	end
	drag(s, pose, root, given, y)
	-- it hangs, and hair with it; then it comes up, quickly
	local hang = root * V(0, -2.4 * u, -1.9 * u)
	face(s, pose, root, hang:Lerp(given.look or root * V(0, 0, -30), head), 92, 12 * (1 - head))
	return { Right = -0.7, Left = -0.7 }
end

-- it stands at the bars, and strikes them, and looks
local function bars(s: Drowned, pose: Pose, root: CFrame, dt: number, given: Given)
	local u, t = s.u, given.since
	local y = groundAt(given, root.Position, root.Position.Y - 3 * u)
	-- the first four seconds it strikes; then its hands close round two bars and it only looks
	local calm = smooth((t - DrownedMotion.STRIKES) / 0.8)
	Springs.ease(s.roll, 0, 5, dt)
	local beat = t / DrownedMotion.BEAT
	local hit = math.sin(beat * math.pi)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-16), 0, rad(4 * hit * (1 - calm))), V(0.1 * hit * (1 - calm) * u, hipsAt(root, y + 1.45 * u), 0))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(-4 + 3 * calm), rad(12 * hit * (1 - calm)), 0))
	for side, x in SIDES do
		-- one hand strikes while the other is drawn back
		local own = beat + (if x > 0 then 0 else 1)
		local phase, blow = own % 2 / 2, math.floor(own / 2) -- (no two of them on the same place)
		local out = if phase < 0.22 then smooth(phase / 0.22) elseif phase < 0.4 then 1 else 1 - smooth((phase - 0.4) / 0.6)
		local drawn = root * V(1.1 * x * u, -0.2 * u + 1.7 * u, -0.3 * u)
		local struck = root * V((0.75 + 0.12 * math.sin(blow * 5)) * x * u, (0.75 + 0.5 * math.sin(blow * 3 + x)) * u, -2.02 * u)
		local grip = root * V(0.62 * x * u, 0.55 * u, -1.95 * u)
		local at = drawn:Lerp(struck, out):Lerp(grip, calm)
		reachWorld(s, pose, root, side, at, V(0, 1, 0) + root.LookVector * 0.5 - root.RightVector * (0.2 * x), root.LookVector - root.RightVector * (0.15 * x), root.RightVector * (1 * x) + V(0, -0.5, 0))
		-- (it kneels)
		local foot = root * V(0.6 * x * u, 0, 1.35 * u)
		local hips = root * ClipPlayer.link(s.rig, pose, "LowerTorso")
		local on = V(foot.X, groundAt(given, foot, y) + 0.2, foot.Z)
		ArmIK.leg(s.rig, pose, side, hips:ToObjectSpace(CFrame.new(on) * root.Rotation * CFrame.Angles(rad(-75), 0, 0)), hips:VectorToObjectSpace(root:VectorToWorldSpace(V(0.35 * x, -0.5, -1))))
	end
	face(s, pose, root, given.look or root * V(0, 1, -20), 84, 14 * calm * math.sin(t * 0.7))
	return { Right = -0.6 + 1.2 * calm, Left = -0.6 + 1.2 * calm }
end

local HOW: { [string]: any } = { Swim = swim, Hunt = hunt, Rear = rear, Wave = wave, Knock = knock, Take = take, Lie = lie, Rise = rise, Crawl = crawl, Bars = bars }

--==========================================================================
--[[
	One picture. `root`: where its middle is carried (upright, turned about the upright only). Returns the pose and how open each
	hand is (ZombieMotion.fingers).
]]
function DrownedMotion.step(s: Drowned, dt: number, root: CFrame, given: Given): (Pose, { [string]: number })
	dt = math.clamp(dt, 0, 0.1)
	Springs.ease(s.speed, given.speed, 6, dt)
	local does = if HOW[given.does] then given.does else "Swim"
	if does ~= s.was then
		if s.was ~= "" then
			s.from, s.blend, s.long = s.last, 0, INTO[does] or 0.4
			for side in SIDES do
				s.arms[side] = armOf(s, s.last, side)
			end
		end
		if does == "Crawl" then
			-- (from its rising its hands are on the ground already)
			for _, h in s.hands do
				h.was = h.was and s.was == "Rise"
				h.planted = false
			end
			s.stroke = 0.3
		end
		s.was = does
	end
	local pose: Pose = {}
	local open = HOW[does](s, pose, root, dt, given)
	local from = s.from
	if from then
		s.blend = math.min(1, s.blend + dt / s.long)
		local k = smooth(s.blend)
		local to: { [string]: { hand: CFrame, elbow: Vector3 } } = { Right = armOf(s, pose, "Right"), Left = armOf(s, pose, "Left") }
		for part in s.rig.joints do
			pose[part] = (from[part] or CFrame.identity):Lerp(pose[part] or CFrame.identity, k)
		end
		if s.blend >= 1 then
			s.from = nil
		else
			-- the hands go straight from one to the other (each joint turned by itself would whip them round through the air)
			for side, one in to do
				local was = s.arms[side]
				ArmIK.solve(s.rig, pose, side, was.hand:Lerp(one.hand, k), was.elbow:Lerp(one.elbow, k))
			end
		end
	end
	s.last = pose
	return pose, open
end

--[[
	Somebody who cannot swim (one of the dead who has stepped into the lake: Client/Controllers/YardsController). The server has laid
	him on his face; his arms go over each other as if there were a ladder in the water, his head comes up out of it, and the whole
	of him rolls. `share` 1: with all he has; toward 0 he grows still.
]]
local CLAW = { V(0.45, 1.75, 0.95), V(0.75, 1.95, -0.35), V(0.8, 0.9, -1.3), V(0.6, -0.1, -0.95), V(0.95, 0.15, 0.35), V(0.9, 1.1, 1.15) }
function DrownedMotion.thrash(s: Drowned, dt: number, share: number): (Pose, { [string]: number })
	dt = math.clamp(dt, 0, 0.1)
	local pose: Pose = {}
	s.stroke += dt * (0.7 + 1.5 * share)
	s.wave += dt * (0.8 + 1.5 * share)
	local a = math.sin(s.stroke * 2 * math.pi)
	bend(s, pose, "LowerTorso", CFrame.Angles(rad(-4), rad(20 * share * a), rad(7 * share * math.sin(s.wave * 4.1))))
	bend(s, pose, "UpperTorso", CFrame.Angles(rad(8 + 16 * share), rad(16 * share * a), rad(9 * share * math.sin(s.wave * 5.3))))
	for side, x in SIDES do
		local t = s.stroke + (if x > 0 then 0 else 0.46)
		local p = round(CLAW, t)
		local still = V(1.1, 1.1, -0.5)
		p = still:Lerp(p, share)
		reach(s, pose, side, V(p.X * x, p.Y, p.Z) * s.k, V(0.1 * x, 1, -0.3 - 0.5 * share), V(-0.1 * x, -0.4, -1), V(1 * x, 0, 0.5))
	end
	kick(s, pose, 10 + 24 * share, 26)
	if s.rig.a0.Head and s.rig.a1.Head then
		bend(s, pose, "Head", CFrame.Angles(rad(12 + 38 * share + 14 * share * math.sin(s.wave * 6.7)), rad(22 * share * math.sin(s.wave * 3.1)), rad(10 * share * a)))
	end
	return pose, { Right = -0.7 * share, Left = -0.7 * share }
end

return DrownedMotion
