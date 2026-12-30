--!strict
--[[
	Stills (2026-12-30)
	How somebody stands who never moves while he is looked at: ONE pose, worked out once. What he looks like is a row of numbers
	(configs/Forest.Huntsman.Stills): how far he leans, how low his hips are, how his head lies, where his hands are.

	It is the live motion of the dead (ZombieMotion) come to rest, with his face, his arms and his hands laid on top of it: his face
	turned straight to your eyes whatever his back does, his hands on both sides of your face, on the ground before you, on the trunk
	that hides half of him.

	Location: ReplicatedStorage.Shared.Anim.Stills. Pure arithmetic on a pose table: no body is touched, but the row of its feet is
	asked of `ground`. Used by Client/Controllers/HuntsmanController.
]]

local ClipPlayer = require(script.Parent.ClipPlayer)
local ZombieMotion = require(script.Parent.ZombieMotion)
local Walkers = require(script.Parent.Parent.Opening.Walkers)

local Stills = {}

local rad = math.rad

type Pose = { [string]: CFrame }
export type Trunk = { at: Vector3, radius: number }
export type Still = { rig: ClipPlayer.Rig, motion: ZombieMotion.Motion, k: number }
export type Row = {
	pitch: number, -- degrees his back leans forward
	crouch: number, -- how much lower his hips are (studs on a common body)
	twist: number?, -- the chest turned to one side
	tilt: number?, -- the head laid to its right side
	nod: number?, -- the head bowed (-) or raised (+), when it does not look at you
	look: number?, -- 0..1: how much his face is turned to your eyes
	R: { number }, -- an arm that hangs: forward of straight down, out from the side, the elbow's bend
	L: { number },
	hands: string?, -- "seize", "reach", "ground", "trunk"
	foot: string?, -- "Right", "Left": this foot is off the ground, caught in its step
	wide: number?, -- the feet so much further apart
}

local OPEN: { [string]: number } = { seize = -0.55, reach = -0.75, ground = -0.8, trunk = 0.12 }
local SIDES: { [string]: number } = { Right = 1, Left = -1 }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Stills.new(rig: ClipPlayer.Rig, root: BasePart, kind: string): Still
	return { rig = rig, motion = ZombieMotion.new(rig, root, kind, 1, 17), k = Walkers.reach(rig) }
end

local function styleOf(row: Row): ZombieMotion.Style
	return {
		pitch = row.pitch / 0.75, -- (one who stands takes three quarters of it: ZombieMotion.body)
		crouch = row.crouch,
		stride = 1,
		stance = 0.62,
		lift = 0.3,
		roll = 0,
		yaw = 0,
		sway = 0,
		impact = 0,
		arms = 0,
		loose = 12,
		R = { 0, 0, 0 },
		L = { 0, 0, 0 },
		headTilt = 0,
		headPitch = row.nod or 0,
		limp = 0.5,
		twist = row.twist or 0,
		living = true, -- (nothing twitches while it comes to rest)
		hr = row.R,
		hl = row.L,
	}
end

-- Where his hands are, in the world.
local function hands(s: Still, row: Row, pose: Pose, at: CFrame, eye: Vector3, trunk: Trunk?, ground: ((Vector3) -> number?)?): { [string]: Walkers.Reach }
	local out: { [string]: Walkers.Reach } = {}
	local kind = row.hands
	if not kind then
		return out
	end
	local right, look = at.RightVector, at.LookVector
	local chest = at * ClipPlayer.chest(s.rig, pose)
	if kind == "seize" then
		-- on both sides of your face, as far as his arms go
		for side, x in SIDES do
			out[side] = {
				at = eye + right * (0.62 * x) - Vector3.new(0, 0.12, 0) - look * 0.1,
				fingers = look + Vector3.new(0, 0.35, 0) - right * (0.16 * x),
				palm = -right * x + look * 0.1,
				elbow = Vector3.new(0.85 * x, -0.55, 0.1),
				weight = 1,
			}
		end
	elseif kind == "reach" then
		-- one arm straight out for you
		local shoulder = chest * s.rig.a0.LeftUpperArm.Position
		local way = (eye - Vector3.new(0, 0.5, 0) - shoulder).Unit
		out.Left = { at = shoulder + way * 9, fingers = way + Vector3.new(0, 0.12, 0), palm = Vector3.new(0, -1, 0) + right * 0.35, elbow = Vector3.new(-0.7, -0.6, 0.2), weight = 1 }
	elseif kind == "ground" then
		for side, x in SIDES do
			local p = at * Vector3.new(1.15 * x, -s.motion.ground, if x > 0 then -2.5 else -1.9)
			local y = ground and ground(p) or p.Y
			out[side] = {
				at = Vector3.new(p.X, y + 0.14, p.Z),
				fingers = look + right * (0.35 * x) + Vector3.new(0, 0.05, 0),
				palm = Vector3.new(0, -1, 0),
				elbow = Vector3.new(0.9 * x, 0.25, 0.4),
				weight = 1,
			}
		end
	elseif kind == "trunk" and trunk then
		-- the fingers of one hand come round the edge of the trunk, toward you
		local axis = Vector3.new(trunk.at.X, 0, trunk.at.Z)
		local side = if at:PointToObjectSpace(trunk.at).X < 0 then "Left" else "Right"
		local toYou, toHim = flat(eye - axis), flat(at.Position - axis)
		if toYou.Magnitude > 0.1 and toHim.Magnitude > 0.1 then
			local n = (toYou.Unit * 0.55 + toHim.Unit).Unit
			local shoulder = chest * s.rig.a0[side .. "UpperArm"].Position
			local p = axis + n * (trunk.radius + 0.1)
			local round = toYou - n * toYou:Dot(n)
			out[side] = {
				at = Vector3.new(p.X, shoulder.Y + 0.35, p.Z),
				fingers = (if round.Magnitude > 0.1 then round.Unit else look) + Vector3.new(0, 0.28, 0),
				palm = -n,
				elbow = Vector3.new(if side == "Left" then -0.7 else 0.7, -0.7, 0.3),
				weight = 1,
			}
		end
	end
	return out
end

--[[
	The pose of `row`, for somebody whose root stands at `at` and whose eyes seek `eye`; `trunk`: the one he stands behind. Returns the
	pose and how open each hand is (ZombieMotion.fingers).
]]
function Stills.pose(s: Still, row: Row, at: CFrame, eye: Vector3, trunk: Trunk?, ground: ((Vector3) -> number?)?): (Pose, { [string]: number })
	local rig, m = s.rig, s.motion
	local pose: Pose = {}
	m.style = styleOf(row)
	for _, f in m.feet do
		f.home = Vector3.new(f.s * (row.wide or 0), 0, f.home.Z)
	end
	for _, spring in m.springs do
		spring.x, spring.v = 0, 0
	end
	m.springs.weight.x = 0.5
	m.t = 1.85 -- (between two breaths)
	ZombieMotion.reset(m, at)
	for _ = 1, 40 do
		ZombieMotion.body(m, pose, 0.05, at, false, ground)
		m.t = 1.85
	end
	-- the feet on the ground that is there, and the one that is off it
	local look = flat(at.LookVector).Unit
	for _, f in m.feet do
		local y = ground and ground(f.pos)
		if y and math.abs(y - f.pos.Y) < 1.4 then
			f.pos = Vector3.new(f.pos.X, y, f.pos.Z)
		end
		if row.foot == f.side then
			f.pos += look * (0.95 * m.scale)
			f.up, f.pitch, f.swing = 0.5 * m.scale, rad(-20), true
		elseif row.foot then
			f.pos -= look * (0.35 * m.scale)
		end
	end
	m.style.living = nil
	ZombieMotion.hang(m, rig, pose)
	local want = row.look or 1
	if want > 0 and rig.a0.Head and rig.a1.Head then
		local neck = at * ClipPlayer.chest(rig, pose) * rig.a0.Head
		if (eye - neck.Position).Magnitude > 0.5 then
			local face = CFrame.lookAt(neck.Position, eye).Rotation * CFrame.Angles(0, 0, rad(-(row.tilt or 0)))
			pose.Head = (pose.Head or CFrame.identity):Lerp(neck.Rotation:Inverse() * face * rig.a1.Head.Rotation, want)
		end
	end
	m.drop = 0
	for _ = 1, 3 do -- (the hips sink until both legs reach the ground)
		local try = table.clone(pose)
		ZombieMotion.legs(m, rig, try, 0.1, at)
	end
	ZombieMotion.legs(m, rig, pose, 0.1, at)
	local led = hands(s, row, pose, at, eye, trunk, ground)
	local open: { [string]: number } = { Right = 0.05, Left = 0.05 }
	if next(led) then
		Walkers.lead(rig, pose, at, s.k, led)
		for side in led do
			open[side] = OPEN[row.hands or ""] or 0
		end
	end
	return pose, open
end

return Stills
