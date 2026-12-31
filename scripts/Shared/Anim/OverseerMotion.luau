--!strict
--[[
	OverseerMotion (2026-12-31)
	How the Overseer of the Great Pit moves (docs/systems/GreatPit.md): a giant, thirty studs high, who turns on his heap of stones
	with a mast of fifty-four studs on his shoulder and a lamp at the end of it.

	WHERE he stands, which way he looks and where the lamp hangs is not decided here: that is Shared/World/Lamp, the same on the
	server and on every screen, for it is what catches people. This makes a body of it, picture by picture:

	  * his FEET never slide. He turns by stepping round, one foot after the other; walking, each stays where it was set down;
	  * the MAST goes from the lamp past his right shoulder. When the lamp hangs high its other end drags over the ground behind him;
	    when he reaches out over a ledge he holds it by its very end;
	  * his HANDS are on the mast wherever it happens to lie: the right one by the shoulder, the left one as far ahead as it can;
	  * his FACE looks where the light falls, and into the face of whoever hangs on the hook;
	  * at the tunnel he kneels, leans down, and lays his left arm over its mouth.

	    local s = OverseerMotion.new(rig, P)
	    local root, pose, mast, lamp = OverseerMotion.step(s, dt, { pose = Lamp.pose(…), way = …, look = …, now = … })

	`mast`: where its TIP is, the wood lies back from it along +Z. `lamp`: the middle of the crystal, upright.

	Location: ReplicatedStorage.Shared.Anim.OverseerMotion. Pure arithmetic on a pose table. Used by
	Client/Controllers/OverseerController; looked at offline with tools/luau/checks/overseer_look.js.
]]

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Lamp = require(script.Parent.Parent.World.Lamp)
local Springs = require(script.Parent.Springs)

local OverseerMotion = {}

local rad = math.rad
local V = Vector3.new
local UP = Vector3.yAxis
local SIDES: { [string]: number } = { Right = 1, Left = -1 }

-- he steps round once in so many degrees with each foot, and the foot is in the air for this share of them
local ROUND = rad(50)
local STEPS = 0.42
-- walking: a foot stands on the ground for this share of its way
local STANDS = 0.62

export type Pose = { [string]: CFrame }
export type Given = {
	pose: Lamp.Pose,
	way: Vector3?, -- the way he walks (level); nil: forwards
	look: Vector3, -- what his face seeks
	now: number,
}
type Foot = { at: Vector3, up: number, down: boolean }
export type Overseer = {
	rig: ClipPlayer.Rig,
	P: any,
	k: number, -- how many times a man he is
	arm: number, -- how long his arms are, shoulder to wrist
	yaw: number?, -- which way he looks, counted on past a whole turn
	gait: Springs.Num,
	reach: Springs.Num,
	turn: Springs.Num,
	feet: { [string]: Foot },
	steps: number, -- how often a foot has come down (for its sound), and where the last time
	stepAt: Vector3?,
}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function OverseerMotion.new(rig: ClipPlayer.Rig, P: any): Overseer
	local a0, a1 = rig.a0, rig.a1
	local arm = (a0.RightLowerArm.Position - a1.RightUpperArm.Position).Magnitude + (a0.RightHand.Position - a1.RightLowerArm.Position).Magnitude
	return {
		rig = rig,
		P = P,
		k = P.Overseer.Scale,
		arm = arm,
		yaw = nil,
		gait = Springs.num(),
		reach = Springs.num(),
		turn = Springs.num(),
		feet = { Right = { at = Vector3.zero, up = 0, down = true }, Left = { at = Vector3.zero, up = 0, down = true } },
		steps = 0,
		stepAt = nil,
	}
end

--==========================================================================
-- Small helpers
--==========================================================================
-- A part of the trunk turned away from how it is on a body that stands quite straight; `shift`: and moved (the hips).
local function bend(s: Overseer, pose: Pose, part: string, turn: CFrame, shift: Vector3?)
	local a0, a1 = s.rig.a0[part], s.rig.a1[part]
	if a0 and a1 then
		pose[part] = CFrame.new(shift or Vector3.zero) * a0.Rotation:Inverse() * turn * a1.Rotation
	end
end

-- A hand to `at` (world), its fingers and its palm so, the elbow on that side of the arm.
local function put(s: Overseer, pose: Pose, chest: CFrame, side: string, at: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3)
	local rig = s.rig
	local shoulder = rig.a0[side .. "UpperArm"].Position
	local to = chest:PointToObjectSpace(at)
	local way = to - shoulder
	local most = s.arm * 0.97
	if way.Magnitude > most then
		to = shoulder + way.Unit * most
	end
	ArmIK.solve(rig, pose, side, Springs.hand(to, chest:VectorToObjectSpace(fingers), chest:VectorToObjectSpace(palm)) * ClipPlayer.palm(rig, side), chest:VectorToObjectSpace(elbow), 0.4)
end

local function face(s: Overseer, pose: Pose, chest: CFrame, look: Vector3, most: number, tilt: number)
	local rig = s.rig
	if not (rig.a0.Head and rig.a1.Head) then
		return
	end
	local neck = chest * rig.a0.Head
	local way = look - neck.Position
	if way.Magnitude < 0.5 then
		return
	end
	local want = neck.Rotation:Inverse() * CFrame.lookAt(Vector3.zero, way).Rotation * CFrame.Angles(0, 0, rad(tilt))
	local axis, angle = want:ToAxisAngle()
	local turned = if angle > rad(most) then CFrame.fromAxisAngle(axis, rad(most)) else want
	pose.Head = turned * rig.a1.Head.Rotation
end

--==========================================================================
-- The feet
--==========================================================================
-- Turning: which way this foot points when he has turned to `yaw`, and how high it is just then. It stands, and stands, and is
-- carried round when he has turned away from it.
local function stair(yaw: number, off: number): (number, number)
	local q = (yaw + off) / ROUND
	local n = math.floor(q)
	local f = q - n
	local t = math.clamp((f - (1 - STEPS)) / STEPS, 0, 1)
	return ROUND * (n + Springs.smooth(t)) - off + ROUND * (0.5 - STEPS / 2), math.sin(math.pi * t)
end

-- Walking: how far before him (+) this foot is in the middle of its way, and how high. `f`: 0..1, one step of each foot.
local function pace(f: number, half: number): (number, number)
	f %= 1
	if f < STANDS then
		return half * (1 - 2 * f / STANDS), 0
	end
	local t = (f - STANDS) / (1 - STANDS)
	return half * (2 * Springs.smooth(t) - 1), math.sin(math.pi * t)
end

--==========================================================================
function OverseerMotion.step(s: Overseer, dt: number, given: Given): (CFrame, Pose, CFrame, CFrame)
	local P, k, rig = s.P, s.k, s.rig
	local O = P.Overseer
	local p = given.pose
	local now = given.now
	local kneel, holds = p.kneel, p.holds

	-- which way he looks, counted on
	local yaw = s.yaw or p.yaw
	yaw += Lamp.wrap(p.yaw - yaw)
	s.yaw = yaw
	local ahead = Lamp.way(yaw)
	local right = V(-ahead.Z, 0, ahead.X)
	local feet = p.feet
	local root = CFrame.lookAlong(feet + V(0, O.Root, 0), ahead)

	local gait = Springs.ease(s.gait, if p.speed > 1 then 1 else 0, 6, dt)
	local reach = Springs.ease(s.reach, p.reach, 7, dt)
	local breath = math.sin(now * 1.35)

	--======================================================================
	-- the feet
	--======================================================================
	local way = given.way
	local along = if way and way.Magnitude > 0.1 then flat(way).Unit else ahead
	local half = STANDS * O.Stride
	local width = 0.8 * k
	local lifts: { [string]: number } = {}
	local ankles: { [string]: CFrame } = {}
	for side, x in SIDES do
		local footYaw, up = stair(yaw, if x > 0 then 0 else ROUND / 2)
		local step, high = pace(p.walk / (2 * O.Stride) + (if x > 0 then 0 else 0.5), half)
		local out = Lamp.way(footYaw)
		local sideways = V(-out.Z, 0, out.X) * x
		local at = feet + sideways * width * (1 - 0.25 * gait) + along * step * gait
		up = math.max(up * 0.4 * k * (1 - gait), high * 0.44 * k * gait)
		-- (kneeling: both behind him)
		at += (ahead * (if x > 0 then -1.75 else -1.5) + right * 0.12 * x) * k * kneel
		local y = Lamp.ground(P, at.X, at.Z)
		local toes = Lamp.way(footYaw + x * rad(13))
		-- the heel comes up behind him, and the toes point down
		local tip = (if gait > 0.05 then math.clamp(-step / half, 0, 1) * high * 24 * gait else 0) + 62 * kneel
		local spot = V(at.X, y + up + 0.54 * k + 0.35 * k * kneel, at.Z)
		local a1 = rig.a1[side .. "Foot"]
		ankles[side] = CFrame.lookAlong(spot, toes) * CFrame.Angles(rad(-tip), 0, 0) * CFrame.new(-a1.Position)
		lifts[side] = up
		local foot = s.feet[side]
		local down = up < 0.12 * k
		if down and not foot.down then
			s.steps += 1
			s.stepAt = V(at.X, y, at.Z)
		end
		foot.at, foot.up, foot.down = V(at.X, y, at.Z), up, down
	end

	--======================================================================
	-- the mast: from the lamp past his right shoulder, never into the ground behind him
	--======================================================================
	local tip = p.lamp + V(0, O.Chain, 0)
	local hold = feet + right * mix(0.86, 0.5, reach) * k + ahead * mix(0.4, 1.0, reach) * k
	local low = O.Breast * (1 - 0.36 * kneel)
	local held = V(hold.X, feet.Y + low, hold.Z)
	do
		local away = flat(hold - tip)
		local a = away.Magnitude
		local out = if a > 0.1 then away.Unit else -ahead
		local base = Lamp.ground(P, hold.X, hold.Z)
		for i = 1, 3 do
			local h = tip.Y - base - 0.5
			if h <= 1 or h >= O.Mast - 1 then
				break
			end
			local e = math.sqrt(O.Mast * O.Mast - h * h)
			local butt = tip + out * e
			if i < 3 then
				-- (the ground lies lower where the end of it is)
				base = Lamp.ground(P, butt.X, butt.Z)
			elseif a < e and tip.Y - h * a / e > held.Y then
				-- held at his breast its end would be under the ground: it lies on it, and goes past him higher up
				held = V(butt.X, tip.Y - h, butt.Z)
			end
		end
	end
	local back = held - tip
	back = if back.Magnitude > 0.5 then back.Unit else -ahead
	local mast = CFrame.lookAt(tip, tip - back, if math.abs(back.Y) > 0.98 then ahead else UP)

	--======================================================================
	-- the trunk
	--======================================================================
	local pose: Pose = {}
	local bob = math.cos(p.walk / O.Stride * 2 * math.pi) * gait
	local sway = (lifts.Left - lifts.Right) * 0.22
	local turning = Springs.ease(s.turn, math.clamp(Lamp.wrap(p.beam - yaw), -0.6, 0.6), 4, dt)
	bend(
		s,
		pose,
		"LowerTorso",
		CFrame.Angles(rad(-4 - 4 * gait - 30 * kneel), rad(-6) + turning * 0.2, rad(-sway * 1.6)),
		V(sway, (-0.2 - 0.1 * gait + 0.08 * bob - 1.62 * kneel) * k, (0.1 * reach * (1 - kneel) - 0.35 * kneel) * k)
	)
	-- (carrying: the left shoulder comes round to the mast; reaching out he leans back against the weight of it)
	bend(
		s,
		pose,
		"UpperTorso",
		CFrame.Angles(rad(-7 + 11 * reach * (1 - kneel) + 1.1 * breath - 26 * kneel), rad(mix(-27, -13, reach) - 4 * kneel) + turning * 0.35, rad(sway * 2.4 + 2 * reach))
	)
	local chest = root * ClipPlayer.chest(rig, pose)

	--======================================================================
	-- the hands on it
	--======================================================================
	local thick = 0.62
	local function onMast(shoulder: Vector3, before: number, least: number, most: number): Vector3
		local t = (shoulder - tip):Dot(back) - before
		return tip + back * math.clamp(t, least, most)
	end
	local up = mast.UpVector
	local aside = mast.RightVector -- to the right, seen the way the mast points
	local rs = chest * rig.a0.RightUpperArm.Position
	local ls = chest * rig.a0.LeftUpperArm.Position
	-- (0: it goes past them close by; 1: so high over them that his arms only just come to it, and he takes it lower down)
	local function high(shoulder: Vector3): number
		local t = (shoulder - tip):Dot(back)
		return Springs.smooth((((tip + back * t) - shoulder).Magnitude / s.arm - 0.62) / 0.3)
	end
	local r = onMast(rs, 0.62 * k * (1 - high(rs)), 6, O.Mast - 1.2)
	put(s, pose, chest, "Right", r + aside * thick, up * 0.92 + back * -0.25, -aside, -UP * 0.9 + right * 0.8 - ahead * 0.5)
	-- as far ahead as the arm goes
	local far = (ls - tip):Dot(back)
	local off = ((tip + back * far) - ls).Magnitude
	local can = math.sqrt(math.max(0, (s.arm * 0.93) ^ 2 - off * off))
	local rt = (r - tip):Dot(back)
	local l = tip + back * math.clamp(mix(math.min(far - can * 0.85, rt - 0.7 * k), math.max(far, rt + 0.75 * k), high(ls)), 3, O.Mast - 2)
	if kneel < 0.99 then
		put(s, pose, chest, "Left", l - up * thick, aside * 0.95 - back * 0.2, up, -UP * 0.8 - right * 0.55)
	end
	if kneel > 0.01 then
		-- his left arm over the mouth of the tunnel
		local E = P.End
		local over = V(E.Hand.X, E.Hand.Y, E.Hand.Z)
		local before = pose.LeftUpperArm
		local fore, hand = pose.LeftLowerArm, pose.LeftHand
		local w = Springs.smooth(kneel)
		local out = flat(over - ls)
		put(s, pose, chest, "Left", over, (if out.Magnitude > 0.1 then out.Unit else ahead) + UP * -0.12, -UP, UP * 0.7 - ahead * 0.2 - right * 0.5)
		if w < 0.99 and before and fore and hand then
			pose.LeftUpperArm = before:Lerp(pose.LeftUpperArm, w)
			pose.LeftLowerArm = fore:Lerp(pose.LeftLowerArm, w)
			pose.LeftHand = hand:Lerp(pose.LeftHand, w)
		end
	end

	--======================================================================
	-- the legs, the face
	--======================================================================
	local hips = root * ClipPlayer.link(rig, pose, "LowerTorso")
	for side, x in SIDES do
		local knee = ahead + right * 0.22 * x + UP * 0.1
		if kneel > 0 then
			knee = knee:Lerp(ahead * 0.5 - UP, kneel)
		end
		ArmIK.leg(rig, pose, side, hips:ToObjectSpace(ankles[side]), hips:VectorToObjectSpace(knee))
	end
	face(s, pose, chest, given.look, 62, if holds then 11 + 3 * math.sin(now * 2.2) else 2 * math.sin(now * 0.6))

	-- the lamp hangs straight, and turns a little on its chain
	local lamp = CFrame.new(p.lamp) * CFrame.Angles(0, -p.beam - math.pi / 2, 0) * CFrame.Angles(rad(2.2 * math.sin(now * 1.32)), rad(5 * math.sin(now * 0.7)), rad(2 * math.cos(now * 1.1)))
	return root, pose, mast, lamp
end

--==========================================================================
-- His fingers
--==========================================================================
local FINGER = { 58, 62, 44 } -- degrees, bone by bone, for a closed hand

export type Finger = { bone: Bone, axis: Vector3, joint: number, side: string }

function OverseerMotion.bones(model: Instance): { Finger }
	local list: { Finger } = {}
	for _, side in { "Right", "Left" } do
		local hand = model:FindFirstChild(side .. "Hand")
		local bones: { Instance } = if hand then hand:GetDescendants() else {}
		for _, b in bones do
			local axis = b:GetAttribute("Curl")
			if b:IsA("Bone") and typeof(axis) == "Vector3" and axis.Magnitude > 1e-3 then
				table.insert(list, { bone = b, axis = axis, joint = tonumber(string.sub(b.Name, -1)) or 1, side = side })
			end
		end
	end
	return list
end

-- `closed`: 0..1 for each hand (round the mast nearly shut; over the mouth of the tunnel spread)
function OverseerMotion.fingers(list: { Finger }, closed: { [string]: number })
	for _, f in list do
		f.bone.Transform = CFrame.fromAxisAngle(f.axis.Unit, rad((FINGER[f.joint] or 44) * (closed[f.side] or 0.8)) * f.axis.Magnitude)
	end
end

return OverseerMotion
