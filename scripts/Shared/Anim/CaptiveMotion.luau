--!strict
--[[
	CaptiveMotion (2026-12-25)
	The one who sits tied to a chair in the tavern of the Rows (area 7). Client/Controllers/ZombieAnimController hands the body
	over to this module every frame while the server has given it the attribute `Work = "bound"` and an ObjectValue `Chair`
	(the chair's part SeatPoint: the middle of the top of the seat, facing the way one sits).

	TIED: the wrists to the chair's arms, the ankles to its front legs, two turns of rope round the chest and the back of the
	chair. So the body hangs in the ropes: the head down, slow heavy breaths. Now and then it tries them: the chest thrown
	against the rope, the shoulders wrenched to one side and the other, the fists drawn back along the arms of the chair, the
	heels up; then it sinks again. When somebody comes near, the head is raised and follows them, and drops when it tires.

	WHAT THE SERVER SAYS (attributes on the body; Server/World/Trial/Rescue)
	  Helped   true while somebody is at the ropes: he keeps still, breathes fast, watches them
	  Loose    how many of the four ropes are off (two at the chest, the wrists, the ankles): he leans further out each time
	  Rise     the server's time when he was free: he draws his hands in, rubs his wrists, puts them on his knees, gets up
	           over his feet and takes a step out of the chair. RISE seconds later the server makes the same body a
	           walking one, where he stands.

	SPACES. "Seat space": the SeatPoint's own, X to his right, Y up, -Z the way he faces. The body's root stands STEP studs
	before the seat, on the floor, where he will be when he is up; sitting is only a pose, so nothing jumps when he goes.
]]

local Workspace = game:GetService("Workspace")

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Springs = require(script.Parent.Springs)

local CaptiveMotion = {}

CaptiveMotion.STEP = 1.9 -- studs from the seat's middle to where he stands at the end
CaptiveMotion.RISE = 3.1 -- seconds from the last rope to the first free step

-- the time `Rise` is counted from (a test may put its own here)
function CaptiveMotion.now(): number
	return Workspace:GetServerTimeNow()
end

-- The four ropes, in the order they are undone (the chair's own parts; tools/DressPrisoner): each is off at its share of the
-- whole time. `falls`: where a loosened rope drops from and lies (seat space; the server finds the floor).
CaptiveMotion.ROPES = {
	{ name = "Rope_Chest_1", share = 0.30, falls = { { from = Vector3.new(0.1, 1.15, 1.45), to = Vector3.new(0.35, 0, 1.75), size = 0.78 } } },
	{ name = "Rope_Chest_2", share = 0.56, falls = { { from = Vector3.new(-0.1, 0.80, 1.45), to = Vector3.new(-0.62, 0, 1.55), size = 0.70 } } },
	{
		name = "Rope_Ankles",
		share = 0.80,
		falls = {
			{ from = Vector3.new(1.15, -0.85, -0.80), to = Vector3.new(1.42, 0, -0.72), size = 0.44 },
			{ from = Vector3.new(-1.15, -0.85, -0.80), to = Vector3.new(-1.40, 0, -0.85), size = 0.44 },
		},
	},
	{
		name = "Rope_Wrists",
		share = 1,
		falls = {
			{ from = Vector3.new(1.40, 0.70, -0.30), to = Vector3.new(1.70, 0, 0.02), size = 0.46 },
			{ from = Vector3.new(-1.40, 0.70, -0.30), to = Vector3.new(-1.66, 0, -0.12), size = 0.46 },
		},
	},
}

local ease, carry, smooth, hand = Springs.ease, Springs.carry, Springs.smooth, Springs.hand

type Pose = { [string]: CFrame }
type Num = Springs.Num
type Foot = { side: string, s: number, half: Vector3 }

export type Captive = {
	model: Model,
	seat: CFrame,
	rest: CFrame, -- the hips under a standing body, in the root's space
	feet: { Foot },
	R: Springs.Hand,
	L: Springs.Hand,
	lean: Num,
	twist: Num,
	side: Num,
	yaw: Num,
	pitch: Num,
	roll: Num,
	raise: Num, -- 0 the head hangs, 1 it is up
	freed: Num, -- 0 the feet are at the legs of the chair, 1 drawn in under him
	ropes: { { part: BasePart, rest: CFrame } },
	t: number,
	strain: number, -- seconds into a try at the ropes; below 0: how long until the next
	hard: number, -- how hard this one is
	look: number, -- seconds left with the head up; below 0: hanging
	seed: number,
}

local STRAIN = 1.7 -- seconds one try at the ropes lasts
local ROOT = 2.5 -- the root's middle above the soles (EnemyService: half of RIG_HEIGHT)

local function rad(n: number): number
	return n / 180 * math.pi
end

-- 0 before a, 1 after b, smooth between
local function span(t: number, a: number, b: number): number
	return smooth((t - a) / (b - a))
end

function CaptiveMotion.new(model: Model, rig: ClipPlayer.Rig, seed: number?): Captive?
	local link = model:FindFirstChild("Chair")
	local seat = link and link:IsA("ObjectValue") and link.Value
	local right, left = model:FindFirstChild("RightHand"), model:FindFirstChild("LeftHand")
	if not (seat and seat:IsA("BasePart") and right and left and right:IsA("BasePart") and left:IsA("BasePart")) then
		return nil
	end
	local feet: { Foot } = {}
	for _, side in { "Right", "Left" } do
		local part = model:FindFirstChild(side .. "Foot")
		if not (part and part:IsA("BasePart")) then
			return nil
		end
		table.insert(feet, { side = side, s = if side == "Right" then 1 else -1, half = part.Size / 2 })
	end
	local ropes = {}
	local tied = seat.Parent and seat.Parent:FindFirstChild("Ropes")
	for i, r in CaptiveMotion.ROPES do
		local part = tied and tied:FindFirstChild(r.name)
		if part and part:IsA("BasePart") then
			-- where the tool laid it: kept on the part, for it is moved below
			local rest = part:GetAttribute("Rest")
			ropes[i] = { part = part, rest = if typeof(rest) == "CFrame" then rest else part.CFrame }
		end
	end
	return {
		model = model,
		ropes = ropes,
		freed = Springs.num(),
		seat = seat.CFrame,
		rest = ClipPlayer.link(rig, {}, "LowerTorso"),
		feet = feet,
		R = { cf = right.CFrame, vel = Vector3.zero, stiff = 60 },
		L = { cf = left.CFrame, vel = Vector3.zero, stiff = 60 },
		lean = Springs.num(8),
		twist = Springs.num(),
		side = Springs.num(),
		yaw = Springs.num(),
		pitch = Springs.num(rad(-34)),
		roll = Springs.num(rad(7)),
		raise = Springs.num(),
		t = (seed or 1) * 3.7,
		strain = -4 - (seed or 1) % 3,
		hard = 1,
		look = -1,
		seed = seed or 1,
	}
end

-- where the wrists are tied, along the arms of the chair (seat space, his right)
local BOUND = Vector3.new(1.06, 0.93, -0.62)

-- One frame, the whole body into `pose`. `listener`: the head of whoever is nearest, if anyone is.
function CaptiveMotion.compose(m: Captive, rig: ClipPlayer.Rig, pose: Pose, dt: number, root: CFrame, listener: Vector3?)
	dt = math.min(dt, 0.1)
	m.t += dt
	local t = m.t
	local model, seat = m.model, m.seat
	local helped = model:GetAttribute("Helped") == true
	local looseAt = model:GetAttribute("Loose")
	local loose = if typeof(looseAt) == "number" then looseAt else 0
	local began = model:GetAttribute("Rise")
	local up = if typeof(began) == "number" then math.max(0, CaptiveMotion.now() - began) else -1
	local rising = up >= 0

	-- trying the ropes
	m.strain += dt
	if m.strain >= STRAIN then
		m.strain = -(6 + 5 * (0.5 + math.noise(t * 0.31, m.seed)))
		m.hard = 0.75 + 0.5 * math.noise(t * 0.77, m.seed + 4) + (if listener then 0.15 else 0)
	end
	if helped or rising then
		m.strain = math.min(m.strain, if m.strain >= 0 then STRAIN else -3)
	end
	local pull, wrench = 0, 0
	if m.strain > 0 and not helped and not rising then
		local s = m.strain / STRAIN
		-- in with a jerk, held against the rope, let go
		pull = math.min(1, s / 0.10) * (1 - span(s, 0.72, 1)) * m.hard
		wrench = pull * math.sin(m.strain * 8.4)
	end

	-- the head: up for a while, down for a while
	m.look -= dt
	if m.look < -(if helped then 0.5 else 2.8) and listener then
		m.look = if helped then 3.2 else 2.6 + 1.6 * math.noise(t * 0.4, m.seed + 9)
	end
	local raised = if rising then 1 elseif pull > 0.05 then 0.45 elseif m.look > 0 and listener then 1 else 0
	ease(m.raise, raised, if raised > m.raise.x then 5 else 2.6, dt)

	-- breath: slow and heavy; fast while he waits to be free
	local rate = if helped or rising then 3.3 else 1.75
	local breath = math.sin(t * rate) * (if pull > 0 then 0.3 else 1)

	--======================================================================
	-- THE HIPS (seat space): on the seat, then over the feet, then up, then out by a step
	--======================================================================
	local standing = seat:ToObjectSpace(root * m.rest)
	local sitting = CFrame.new(0.02 * wrench, 0.34 + 0.02 * pull, 0.30 - 0.06 * pull) * CFrame.Angles(rad(7 - 5 * pull), 0, 0)
	local hips = sitting
	local over, high, out = 0, 0, 0
	if rising then
		over = span(up, 1.35, 2.05)
		high = span(up, 1.55, 2.35)
		out = span(up, 2.15, CaptiveMotion.RISE)
		local z = sitting.Z + (-0.72 - sitting.Z) * over
		z += (standing.Z + 0.72) * out
		local y = sitting.Y + (standing.Y - sitting.Y) * high - 0.05 * math.sin(math.pi * out)
		hips = CFrame.new(standing.X * out, y, z) * CFrame.Angles(rad(7 * (1 - over) - 16 * over * (1 - high)), 0, 0)
	end
	local hipsRoot = root:ToObjectSpace(seat * hips)
	pose.LowerTorso = rig.a0.LowerTorso:Inverse() * hipsRoot * rig.a1.LowerTorso

	--======================================================================
	-- THE FEET (seat space): by the chair's front legs; at the end one step each
	--======================================================================
	local floor = seat:PointToObjectSpace(root.Position).Y - ROOT
	ease(m.freed, if rising or loose >= 3 then 1 else 0, 5, dt)
	for _, f in m.feet do
		local stand = standing.X + f.s * 0.46
		local at = Vector3.new(f.s * 0.62, floor, -0.80)
		local lift, toes = 0, 0
		-- untied, the feet are drawn in a little under him
		at = at:Lerp(Vector3.new(f.s * 0.52, floor, -0.66), m.freed.x)
		if rising then
			-- his right foot goes first
			local a = if f.side == "Right" then 2.15 else 2.55
			local step = span(up, a, a + 0.5)
			at = at:Lerp(Vector3.new(stand, floor, standing.Z), step)
			lift = 0.24 * math.sin(math.pi * step)
			toes = -14 * math.sin(math.pi * step)
		else
			-- the heels come up when he pulls
			toes = -(16 * pull + 3 * math.max(0, math.noise(t * 0.6, f.s * 3 + m.seed)))
		end
		local pivot = -f.half.Z * 0.86
		local yaw = rad(-f.s * (if rising then 9 else 13))
		local frame = CFrame.new(at + Vector3.new(0, lift, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, pivot) * CFrame.Angles(rad(toes), 0, 0) * CFrame.new(0, f.half.Y, -pivot)
		ArmIK.leg(rig, pose, f.side, hips:ToObjectSpace(frame), hips:VectorToObjectSpace(Vector3.new(0.20 * f.s, 0.45, -1)))
	end

	--======================================================================
	-- THE BACK
	--======================================================================
	local lean = 9 + math.min(loose, 3) * 3.5 + 5 * pull - 5 * m.raise.x + 1.3 * breath
	if rising then
		-- upright to look at his wrists, down over his knees, up
		lean = 16 + 20 * span(up, 1.15, 1.75) * (1 - span(up, 1.8, 2.5)) - 13 * span(up, 1.8, 2.6) + 1.1 * breath
	end
	ease(m.lean, lean, if pull > 0 then 16 else 5, dt)
	ease(m.twist, 11 * wrench + 2.5 * math.noise(t * 0.22, m.seed), 18, dt)
	ease(m.side, 5 * wrench + 3 * math.noise(t * 0.17, m.seed + 2), 14, dt)
	pose.UpperTorso = CFrame.Angles(rad(-m.lean.x), rad(m.twist.x), rad(m.side.x))

	--======================================================================
	-- THE HEAD
	--======================================================================
	pose.Head = CFrame.identity
	local chest = root * ClipPlayer.chest(rig, pose)
	local head = chest * ClipPlayer.link(rig, pose, "Head")
	local forward = seat.LookVector
	local target = if rising and up < 1.3 then (seat * CFrame.new(0, 0.6, -1.3)).Position elseif rising and up < 2.1 then head.Position + forward * 3 - Vector3.new(0, 1.6, 0) else listener or head.Position + forward * 6
	local to = chest:VectorToObjectSpace((target - head.Position).Unit)
	local have = chest:VectorToObjectSpace(head.LookVector)
	local yaw = math.clamp(math.atan2(-to.X, -to.Z), rad(-62), rad(62))
	local pitch = math.clamp(math.asin(math.clamp(to.Y, -1, 1)) - math.asin(math.clamp(have.Y, -1, 1)), rad(-42), rad(46))
	local w = m.raise.x
	-- hanging: the chin on the chest, over to one side; it rolls a little with the breath
	local hang = rad(-33 + 2 * breath + 7 * math.noise(t * 0.13, m.seed + 6))
	if helped and w > 0.6 then
		pitch += rad(3.5) * math.max(0, math.sin(t * 7.5)) * math.clamp(math.noise(t * 0.5, 3.3) * 3, 0, 1) -- "yes, yes"
	end
	ease(m.yaw, yaw * w + rad(16) * wrench * (1 - w), if pull > 0 then 16 else 7, dt)
	ease(m.pitch, pitch * w + hang * (1 - w) + rad(20) * pull, if pull > 0 then 14 else 7, dt)
	ease(m.roll, rad(8 * (1 - w) * (if m.seed % 2 < 1 then 1 else -1)) + rad(9) * wrench, 6, dt)
	pose.Head = CFrame.Angles(0, m.yaw.x, 0) * CFrame.Angles(m.pitch.x, 0, 0) * CFrame.Angles(0, 0, m.roll.x)

	--======================================================================
	-- THE HANDS
	--======================================================================
	local inverse = chest:Inverse()
	for _, side in { "Right", "Left" } do
		local s = if side == "Right" then 1 else -1
		local h = if side == "Right" then m.R else m.L
		local want: CFrame
		local elbow = Vector3.new(0.75 * s, -0.4, 0.75)
		if not rising then
			-- tied: the fist slides back a hand's breadth and is stopped by the rope
			local at = Vector3.new(BOUND.X * s, BOUND.Y + 0.03 * pull, BOUND.Z + 0.16 * pull + 0.015 * breath)
			want = hand(at, Vector3.new(-0.10 * s, -0.10 - 0.25 * pull, -1), Vector3.new(0, -1, 0.05))
			h.stiff = 40
		elseif up < 0.45 then
			want = hand(Vector3.new(0.95 * s, 1.25, -0.95), Vector3.new(-0.35 * s, 0.05, -0.9), Vector3.new(-0.2 * s, -1, 0))
			h.stiff = 9
		elseif up < 1.3 then
			-- he rubs one wrist, then the other, over his lap
			local first = up < 0.9
			local rubs = if first then side == "Right" else side == "Left"
			local slide = 0.10 * math.sin(up * 17)
			if rubs then
				want = hand(Vector3.new(-0.10 * s + slide * s, 1.16, -1.02), Vector3.new(-0.92 * s, -0.22, -0.30), Vector3.new(0, -0.95, 0.25))
			else
				want = hand(Vector3.new(0.02 * s, 0.98, -1.20), Vector3.new(-0.72 * s, -0.10, -0.68), Vector3.new(0, -1, 0.1))
			end
			h.stiff = 13
		elseif up < 1.95 then
			want = hand(Vector3.new(0.58 * s, 0.82, -0.92), Vector3.new(-0.15 * s, -0.42, -0.9), Vector3.new(0, -0.92, 0.38))
			h.stiff = 12
		else
			local by = hips * CFrame.new(1.20 * s, -0.34, -0.12)
			want = hand(by.Position, Vector3.new(0, -0.97, -0.22), Vector3.new(-s, 0, 0))
			elbow = Vector3.new(0.6 * s, -0.3, 0.9)
			h.stiff = 7
		end
		carry(h, seat * want, dt)
		ArmIK.solve(rig, pose, side, inverse * h.cf * ClipPlayer.palm(rig, side), chest:VectorToObjectSpace(seat:VectorToWorldSpace(elbow)), if model:GetAttribute("OneBody") then 0.5 else nil)
	end

	--======================================================================
	-- THE ROPES: drawn along when he throws himself against them; the one that hands are on works loose
	--======================================================================
	for i, r in m.ropes do
		if i > loose then
			local moved = CFrame.new(0.015 * wrench, 0, -0.035 * pull)
			if helped and i == loose + 1 then
				local tug = math.max(0, math.sin(t * 5.3)) ^ 3
				moved *= CFrame.new(0.012 * math.sin(t * 13), 0.035 * tug, 0.02 * tug) * CFrame.Angles(0, rad(1.6) * math.sin(t * 2.1), rad(0.9) * tug)
			end
			-- turned about its own middle, along the seat's axes
			local own = seat:ToObjectSpace(r.rest)
			r.part.CFrame = seat * CFrame.new(own.Position) * moved * own.Rotation
		end
	end
end

return CaptiveMotion
