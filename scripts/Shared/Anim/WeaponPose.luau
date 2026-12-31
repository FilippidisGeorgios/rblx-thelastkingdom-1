--!strict
--[[
	WeaponPose
	Puts both hands ON a weapon. Given a body's rig, the pose so far (the walk, the chest's turn) and where a track says
	the weapon is (Shared/Anim/PlayerActionAnims: the holding hand, where it points, how far along the other hand
	closes, how far the string is drawn), it works out the shoulders, elbows and wrists so that:

	  SPEAR  the holding hand has the shaft at `hand`, pointing along `aim`; the other hand closes on the shaft `support`
	         studs further on. Each fist is turned round the shaft to wherever its own forearm comes from, so no wrist is
	         broken.
	  BOW    the bow hand has the grip at `hand`, the arrow's line along `aim`, the stave's top toward `up`; the drawing
	         hand is on the string, `draw` of the way back (or going to the quiver).
	  BLADE  (2026-12-29) the hilt is where Shared/Anim/SwordMoves says, its edge the way it goes, and the whole body
	         under it: the chest turned and leaned, the hips, and the feet that step into the cut (`stance`).
	  SHIELD the shield stands where it is told, the forearm behind it, the elbow as far from the shoulder as an arm is long.
	  TORCH  (2026-12-31) the stick stands before the left shoulder, held out from the face, whatever the legs do.

	Everything is worked out in the body's own space from the pose itself (Shared/Anim/ClipPlayer `chest`, `link`,
	`reach`), not from where the parts were last frame, so the hands do not lag a running body by a frame.

	THE LOOK. A weapon follows the eyes up and down: its place and its aim are turned about a point at the base of the
	neck by the look's angle times the track's `look` (a carried bow follows a little, a drawn one wholly: the arrow
	goes where the eyes are).

	Pure arithmetic on tables: nothing in the world is read or written.

	Location: ReplicatedStorage.Shared.Anim.WeaponPose
]]

local ClipPlayer = require(script.Parent.ClipPlayer)

local WeaponPose = {}

export type Hold = {
	kind: string, -- "spear" | "bow"
	side: string, -- the hand that holds it: "Right" | "Left"
	hiltInHand: CFrame, -- the hilt's frame in that hand's own space (its +Y runs along the weapon)
	otherGrip: CFrame, -- the OTHER hand's grip point, in that hand's space
	stringBack: number, -- (bow) studs from the grip back to the string at rest
	stringDraw: number, -- (bow) studs the string comes back at a full draw
	rest: number, -- (bow) how far up the stave the arrow lies: on top of the fist, not through it
}

local IDENTITY = CFrame.new()
local NECK = Vector3.new(0, 1.15, 0) -- the point a held weapon turns about as the eyes go up and down (root space)

-- which way each elbow points (root space)
local ELBOW = {
	Right = Vector3.new(0.55, -0.75, 0.4),
	Left = Vector3.new(-0.55, -0.75, 0.35),
}
local ELBOW_BOW_ARM = Vector3.new(-0.35, -0.9, 0.15)
local ELBOW_DRAWING = Vector3.new(0.7, 0.25, 0.7) -- high and back, as an archer's is

local function unit(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-4 then v.Unit else fallback
end

local function across(v: Vector3, along: Vector3, fallback: Vector3): Vector3
	return unit(v - along * v:Dot(along), fallback)
end

-- What every track may do to the body under the arms: turn and lean the chest, push the hips forward.
local function body(pose: { [string]: CFrame }, v: { [string]: any }, weight: number)
	local yaw, lean, lunge = v.yaw or 0, v.lean or 0, v.lunge or 0
	if yaw ~= 0 or lean ~= 0 then
		local turn = CFrame.Angles(math.rad(-lean), math.rad(yaw), 0)
		pose.UpperTorso = (pose.UpperTorso or IDENTITY) * (if weight >= 1 then turn else IDENTITY:Lerp(turn, weight))
		-- the head keeps looking where the eyes look, not where the chest was turned
		local back = CFrame.Angles(math.rad(lean * 0.6), math.rad(-yaw * 0.85), 0)
		pose.Head = (pose.Head or IDENTITY) * (if weight >= 1 then back else IDENTITY:Lerp(back, weight))
	end
	if lunge ~= 0 then
		local push = lunge * weight
		pose.LowerTorso = CFrame.new(0, -math.abs(push) * 0.12, -push) * (pose.LowerTorso or IDENTITY)
		-- the feet stay where they are: both legs swing the other way, the feet stay flat
		local swing = math.rad(-push * 19)
		for _, side in { "Right", "Left" } do
			pose[side .. "UpperLeg"] = (pose[side .. "UpperLeg"] or IDENTITY) * CFrame.Angles(swing, 0, 0)
			pose[side .. "Foot"] = (pose[side .. "Foot"] or IDENTITY) * CFrame.Angles(-swing * 0.9, 0, 0)
		end
	end
end

--[[
	Sets one arm so that the frame `inHand` (given in that hand's own space: a hilt, or the hand's grip point) sits at
	`at` turned as `rot` (root space). With `free`, the hand may be turned ROUND the frame's +Y (a shaft) to wherever its
	forearm comes from, so the wrist stays straight.
]]
local function grasp(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, side: string, inHand: CFrame, at: Vector3, rot: CFrame, pole: Vector3, weight: number, free: boolean)
	if weight <= 0 then
		return
	end
	local upper, lower, hand = side .. "UpperArm", side .. "LowerArm", side .. "Hand"
	local w0, w1 = rig.a0[hand], rig.a1[hand]
	if not (w0 and w1) then
		return
	end
	local before = pose[hand] or IDENTITY
	local chest = ClipPlayer.chest(rig, pose)
	local poleIn = chest:VectorToObjectSpace(pole)
	local handRot = rot * inHand.Rotation:Inverse()
	for pass = 1, if free then 2 else 1 do
		local handAt = at - handRot:VectorToWorldSpace(inHand.Position)
		local wristAt = handAt + handRot:VectorToWorldSpace(w1.Position)
		ClipPlayer.reach(rig, pose, side, chest:PointToObjectSpace(wristAt), poleIn, 1, true)
		if free and pass == 1 then
			-- turn the fist round the shaft until the hand's own "up the arm" axis points back along the forearm
			local forearm = (chest * ClipPlayer.link(rig, pose, upper) * ClipPlayer.link(rig, pose, lower)).Rotation
			local shaft = rot.YVector
			local toElbow = across(forearm.YVector, shaft, rot.ZVector)
			local nowUp = across(handRot.YVector, shaft, rot.ZVector)
			local angle = math.atan2(nowUp:Cross(toElbow):Dot(shaft), nowUp:Dot(toElbow))
			handRot = CFrame.fromAxisAngle(shaft, angle) * handRot
		end
	end
	local forearm = (chest * ClipPlayer.link(rig, pose, upper) * ClipPlayer.link(rig, pose, lower)).Rotation
	local wrist = w0.Rotation:Inverse() * (forearm:Inverse() * handRot) * w1.Rotation
	pose[hand] = wrist
	if weight < 1 then
		-- (the shoulder and elbow were set outright above: blend all three back toward what the pose had)
		pose[hand] = before:Lerp(wrist, weight)
	end
end

-- The same, but blended by `weight` from the arm the pose already has.
local function grasped(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, side: string, inHand: CFrame, at: Vector3, rot: CFrame, pole: Vector3, weight: number, free: boolean)
	if weight <= 0 then
		return
	end
	if weight >= 1 then
		grasp(rig, pose, side, inHand, at, rot, pole, 1, free)
		return
	end
	local upper, lower, hand = side .. "UpperArm", side .. "LowerArm", side .. "Hand"
	local u, l, h = pose[upper] or IDENTITY, pose[lower] or IDENTITY, pose[hand] or IDENTITY
	grasp(rig, pose, side, inHand, at, rot, pole, 1, free)
	pose[upper] = u:Lerp(pose[upper] or IDENTITY, weight)
	pose[lower] = l:Lerp(pose[lower] or IDENTITY, weight)
	pose[hand] = h:Lerp(pose[hand] or IDENTITY, weight)
end

local function lookTurn(v: { [string]: any }, pitch: number): CFrame
	return CFrame.Angles(pitch * (v.look or 0), 0, 0)
end

--[[
	THE SPEAR. `v` is a sampled spear track, `pitch` the look (radians, + up), `weight` how much the hold is on (0..1: a
	weapon being taken in hand blends in). Returns the hilt's frame in the root's space (for anything that wants to know
	where the point is).
]]
function WeaponPose.spear(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, v: { [string]: any }, hold: Hold, pitch: number, weight: number): CFrame
	body(pose, v, weight)
	local turn = lookTurn(v, pitch)
	local at = NECK + turn:VectorToWorldSpace((v.hand :: Vector3) - NECK)
	local aim = turn:VectorToWorldSpace(unit(v.aim, Vector3.new(0, 0, -1)))
	-- the hilt's frame: +Y along the shaft; the rest is free (a shaft is round), so start with "up" and let each fist turn
	local z = across(Vector3.yAxis, aim, Vector3.zAxis)
	local rot = CFrame.fromMatrix(Vector3.zero, aim:Cross(z), aim, z)
	local other = if hold.side == "Right" then "Left" else "Right"
	grasped(rig, pose, hold.side, hold.hiltInHand, at, rot, ELBOW[hold.side], weight, true)
	grasped(rig, pose, other, hold.otherGrip, at + aim * (v.support or 1.2), rot, ELBOW[other], weight, true)
	return CFrame.new(at) * rot
end

--[[
	THE BOW. Returns how far the string is back from its rest (studs), for the string and the nocked arrow.
]]
function WeaponPose.bow(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, v: { [string]: any }, hold: Hold, pitch: number, weight: number): number
	body(pose, v, weight)
	local turn = lookTurn(v, pitch)
	local at = NECK + turn:VectorToWorldSpace((v.hand :: Vector3) - NECK)
	local aim = turn:VectorToWorldSpace(unit(v.aim, Vector3.new(0, 0, -1)))
	local up = turn:VectorToWorldSpace(v.up or Vector3.yAxis)
	-- the hilt's frame: the arrow leaves along -Z, the stave stands along +Y
	local z = -aim
	local y = across(up, z, Vector3.yAxis)
	local rot = CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
	local drawer = if hold.side == "Left" then "Right" else "Left"
	grasped(rig, pose, hold.side, hold.hiltInHand, at, rot, ELBOW_BOW_ARM * Vector3.new(if hold.side == "Left" then 1 else -1, 1, 1), weight, false)

	local pull = (v.draw or 0) * hold.stringDraw
	local onString = (v.string or 0) * weight
	local chest = ClipPlayer.chest(rig, pose)
	local elbow = ELBOW_DRAWING * Vector3.new(if drawer == "Right" then 1 else -1, 1, 1)
	local reachOn = (v.reachOn or 0) * weight
	if reachOn > 0 and v.reach then
		ClipPlayer.reach(rig, pose, drawer, chest:PointToObjectSpace(v.reach), chest:VectorToObjectSpace(elbow), reachOn)
	end
	if onString > 0 then
		local nock = at + y * hold.rest + z * (hold.stringBack + pull)
		ClipPlayer.reach(rig, pose, drawer, chest:PointToObjectSpace(nock), chest:VectorToObjectSpace(elbow), onString)
	end
	return pull
end

--==========================================================================
-- The sword and the shield (2026-12-29)
--==========================================================================
-- From the hip's joint to the ankle's, the leg straight.
local function legLength(rig: ClipPlayer.Rig): number
	local h1, k0, k1, f0 = rig.a1.RightUpperLeg, rig.a0.RightLowerLeg, rig.a1.RightLowerLeg, rig.a0.RightFoot
	if h1 and k0 and k1 and f0 then
		return math.abs(k0.Position.Y - h1.Position.Y) + math.abs(f0.Position.Y - k1.Position.Y)
	end
	return 1.93
end

-- One leg so that its ankle is at `ankle` (root space), the foot flat on the ground, blended by `weight`.
local function legTo(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, side: string, ankle: Vector3, weight: number)
	local upper, lower, foot = side .. "UpperLeg", side .. "LowerLeg", side .. "Foot"
	local h0, h1 = rig.a0[upper], rig.a1[upper]
	local k0, k1 = rig.a0[lower], rig.a1[lower]
	local f0 = rig.a0[foot]
	if not (h0 and h1 and k0 and k1 and f0) then
		return
	end
	local hips = ClipPlayer.link(rig, pose, "LowerTorso")
	local to = hips:PointToObjectSpace(ankle) - h0.Position
	local thigh = math.abs(k0.Position.Y - h1.Position.Y)
	local shin = math.abs(f0.Position.Y - k1.Position.Y)
	local out = math.atan2(to.X, -to.Y) -- to the side
	local down, ahead = math.sqrt(to.X * to.X + to.Y * to.Y), -to.Z
	local far = math.clamp(math.sqrt(down * down + ahead * ahead), 0.5, thigh + shin - 0.002)
	-- the knee, which bends back
	local bend = math.pi - math.acos(math.clamp((thigh * thigh + shin * shin - far * far) / (2 * thigh * shin), -1, 1))
	local lift = math.atan2(ahead, down) + math.acos(math.clamp((thigh * thigh + far * far - shin * shin) / (2 * thigh * far), -1, 1))
	local u = CFrame.Angles(0, 0, out) * CFrame.Angles(lift, 0, 0)
	local l = CFrame.Angles(-bend, 0, 0)
	-- the foot stays flat whatever is over it
	local f = (hips.Rotation * u * l):Inverse()
	pose[upper] = (pose[upper] or IDENTITY):Lerp(u, weight)
	pose[lower] = (pose[lower] or IDENTITY):Lerp(l, weight)
	pose[foot] = (pose[foot] or IDENTITY):Lerp(f, weight)
end

--[[
	The body under a blade: `v` holds degrees and studs (SwordMoves: yaw, lean, side, lunge, dip, step), `weight` how much of
	it, `still` how much the feet are free for it (1 standing, 0 walking: then the walk has the legs, and only the hips and the
	chest go into the blow).
]]
function WeaponPose.stance(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, v: { [string]: number }, weight: number, still: number)
	if weight <= 0 then
		return
	end
	local yaw, lean, side = (v.yaw or 0) * weight, (v.lean or 0) * weight, (v.side or 0) * weight
	local lunge, dip, step = (v.lunge or 0) * weight, (v.dip or 0) * weight, (v.step or 0) * weight
	-- a third of the turn is the hips', the rest the chest's; the head keeps looking where the eyes look
	local hipTurn = CFrame.Angles(0, math.rad(yaw * 0.3 * still), 0)
	local chest = CFrame.Angles(math.rad(-lean), math.rad(yaw * (1 - 0.3 * still)), 0) * CFrame.Angles(0, 0, math.rad(-side))
	pose.UpperTorso = (pose.UpperTorso or IDENTITY) * chest
	pose.Head = (pose.Head or IDENTITY) * CFrame.Angles(math.rad(lean * 0.62), math.rad(-yaw * 0.88), math.rad(side * 0.6))
	-- the feet: where they stand, one before the other
	local spread = 0.52 * still
	local ahead = lunge * still
	local right = Vector3.new(0.54, 0, -(spread * step + ahead * math.max(0, step)))
	local left = Vector3.new(-0.54, 0, spread * step + ahead * math.max(0, -step))
	-- the hips over them, no higher than both legs reach
	local push = lunge * (0.35 + 0.25 * still)
	local reach = math.max(math.abs(right.Z + push), math.abs(left.Z + push))
	local tall = legLength(rig)
	local need = tall - math.sqrt(math.max(0.5, (tall - 0.012) ^ 2 - reach * reach))
	local down = math.max(dip, need * still)
	pose.LowerTorso = CFrame.new(0, -down, -push) * (pose.LowerTorso or IDENTITY) * hipTurn
	if still > 0.01 then
		local w = weight * still
		local hips = rig.a0.LowerTorso
		local floor = (if hips then hips.Position.Y else -1) - tall
		legTo(rig, pose, "Right", Vector3.new(right.X, floor, right.Z), w)
		legTo(rig, pose, "Left", Vector3.new(left.X, floor, left.Z), w)
	end
end

local ELBOW_BLADE = Vector3.new(0.5, -0.8, 0.35)

--[[
	THE BLADE. `at` is the hilt's frame (root space, the body standing), `pitch` the look, `share` how much of it the blade
	follows, `carried` how far the chest is from where it stands (a crouch, the step): the blade goes with it.
]]
function WeaponPose.blade(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, at: CFrame, hold: Hold, pitch: number, share: number, carried: Vector3, weight: number)
	if weight <= 0 then
		return
	end
	local turn = CFrame.new(NECK) * CFrame.Angles(pitch * share, 0, 0) * CFrame.new(-NECK)
	local want = CFrame.new(carried) * turn * at
	grasped(rig, pose, hold.side, hold.hiltInHand, want.Position, want.Rotation, ELBOW_BLADE, weight, false)
end

--[[
	THE SHIELD. `inLower` is where it sits on the left forearm (configs/Shield.Arm.At), `want` where it is to stand (root space;
	its face is its -Z). An arm has one length: the shield is moved toward or away from the shoulder until the elbow fits.
	Returns where it stands in truth.
]]
function WeaponPose.shield(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, inLower: CFrame, want: CFrame, weight: number): CFrame
	local s0, s1 = rig.a0.LeftUpperArm, rig.a1.LeftUpperArm
	local e0, e1 = rig.a0.LeftLowerArm, rig.a1.LeftLowerArm
	if weight <= 0 or not (s0 and s1 and e0 and e1) then
		return want
	end
	local chest = ClipPlayer.chest(rig, pose)
	local shoulder = chest * s0.Position
	local lowerAt = want * inLower:Inverse()
	local bone = e0.Position - s1.Position
	local to = (lowerAt * e1.Position) - shoulder
	local dir = unit(to, Vector3.new(0, -1, 0))
	local shift = dir * bone.Magnitude - to
	lowerAt = CFrame.new(shift) * lowerAt
	-- the upper arm: along that line, its own hinge as near as may be to the forearm's
	local a = bone.Unit
	local b = across(Vector3.xAxis, a, Vector3.zAxis)
	local hinge = across(lowerAt.XVector, dir, Vector3.xAxis)
	local inArm = CFrame.fromMatrix(Vector3.zero, a, b, a:Cross(b))
	local inRoot = CFrame.fromMatrix(Vector3.zero, dir, hinge, dir:Cross(hinge))
	local upperRot = inRoot * inArm:Inverse()
	local u = (chest.Rotation * s0.Rotation):Inverse() * upperRot * s1.Rotation
	local l = e0.Rotation:Inverse() * (upperRot:Inverse() * lowerAt.Rotation) * e1.Rotation
	pose.LeftUpperArm = (pose.LeftUpperArm or IDENTITY):Lerp(u, weight)
	pose.LeftLowerArm = (pose.LeftLowerArm or IDENTITY):Lerp(l, weight)
	pose.LeftHand = (pose.LeftHand or IDENTITY):Lerp(IDENTITY, weight)
	return CFrame.new(shift) * want
end

--[[
	THE TORCH, in the left hand. `inHand` is the stick in the fist (its +Y runs along it), `at` where the fist holds it and `way` which way it goes
	(root space, the body standing), `pitch` the look: it follows a third of it, so that whoever looks at his feet does not burn them.
	`carried`: how far the chest is from where it stands (a crouch, the step).
]]
local TORCH_LOOK = 0.34
function WeaponPose.torch(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, inHand: CFrame, at: Vector3, way: Vector3, pitch: number, carried: Vector3, weight: number)
	if weight <= 0 then
		return
	end
	local turn = CFrame.Angles(pitch * TORCH_LOOK, 0, 0)
	local up = unit(turn:VectorToWorldSpace(way), Vector3.yAxis)
	local z = across(Vector3.zAxis, up, Vector3.xAxis)
	local rot = CFrame.fromMatrix(Vector3.zero, up:Cross(z), up, z)
	grasped(rig, pose, "Left", inHand, NECK + carried + turn:VectorToWorldSpace(at - NECK), rot, ELBOW.Left, weight, true)
end

--[[
	What a body needs to know about the weapon in its hand to be posed (`Hold`), from configs/Gear and the body's own
	hands. `gripFrame` is the six-number grip as a CFrame.
]]
function WeaponPose.hold(character: Model, kind: string, side: string, gripFrame: CFrame, stringBack: number?, stringDraw: number?, rest: number?): Hold?
	local other = if side == "Right" then "Left" else "Right"
	local hand = character:FindFirstChild(side .. "Hand")
	local otherHand = character:FindFirstChild(other .. "Hand")
	local grip = hand and hand:FindFirstChild(side .. "GripAttachment")
	local otherGrip = otherHand and otherHand:FindFirstChild(other .. "GripAttachment")
	if not (grip and grip:IsA("Attachment") and otherGrip and otherGrip:IsA("Attachment")) then
		return nil
	end
	return {
		kind = kind,
		side = side,
		hiltInHand = grip.CFrame * gripFrame,
		otherGrip = otherGrip.CFrame,
		stringBack = stringBack or 0,
		stringDraw = stringDraw or 0,
		rest = rest or 0,
	}
end

return WeaponPose
