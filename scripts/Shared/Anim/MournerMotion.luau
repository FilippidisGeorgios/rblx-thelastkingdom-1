--!strict
--[[
	MournerMotion (2026-12-31)
	How the women of the Weeping Rows sit, listen, rise, run and hold somebody (docs/plans/designs/weeping-rows.md).

	Every way of sitting is one list of angles and a height of the hips over the floor. What she does (`doing`, from Domain/MournerBrain by
	way of the attribute `Doing`) picks the list and how fast she comes to it; her steps come out of how fast she really goes. While she weeps
	her shoulders go; when she LISTENS nothing of her moves but her head. That stillness is the warning.

	Angles are degrees about X, Y, Z of a joint as the game's bodies have them: a trunk bows with less than 0, an arm and a thigh go forward
	with more than 0, a knee bends with less than 0. Written for the right side; the left is its mirror.

	Pure arithmetic on tables: nothing in the world is read or written.
	Location: ReplicatedStorage.Shared.Anim.MournerMotion (used by Client/Controllers/MournerController; scripts/Tests/MournerMotion.spec).
]]

local ClipPlayer = require(script.Parent.ClipPlayer)

local MournerMotion = {}

type Angles = { [string]: Vector3 }
export type Sitting = { hip: number?, body: Angles }
export type Motion = {
	rig: ClipPlayer.Rig,
	sole: number, -- her root over the floor
	stands: number, -- her hips over the floor when she stands
	seed: number,
	now: Angles,
	hip: number,
	t: number,
	phase: number,
	last: Vector3?,
	speed: number,
	yaw: number,
	pitch: number,
	fresh: boolean,
}
export type Told = { doing: string, seat: string, look: Vector3? }

local V = Vector3.new
local rad, sin, max, clamp = math.rad, math.sin, math.max, math.clamp

local LIMBS = { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" }
local function body(trunk: Vector3, chest: Vector3, head: Vector3, limbs: Angles, left: Angles?): Angles
	local a: Angles = { LowerTorso = trunk, UpperTorso = chest, Head = head }
	for _, name in LIMBS do
		local r = limbs[name] or V(0, 0, 0)
		a["Right" .. name] = r
		a["Left" .. name] = if left and left[name] then left[name] else V(r.X, -r.Y, -r.Z)
	end
	return a
end

-- (`hip` nil: as high as she stands)
local SEATS: { [string]: Sitting } = {
	-- in the road, sitting back on her heels, her hands in her lap
	heels = { hip = 1, body = body(V(-6, 0, 0), V(-20, 0, 0), V(-32, 0, 0), {
		UpperArm = V(30, 0, -10), LowerArm = V(48, 0, -26), UpperLeg = V(92, 0, 6), LowerLeg = V(-152, 0, 0), Foot = V(-40, 0, 0),
	}) },
	-- on her knees, bowed to the ground
	bowed = { hip = 1.45, body = body(V(-38, 0, 0), V(-42, 0, 0), V(-18, 0, 0), {
		UpperArm = V(112, 0, -6), LowerArm = V(52, 0, -14), Hand = V(-30, 0, 0), UpperLeg = V(96, 0, 6), LowerLeg = V(-134, 0, 0), Foot = V(-40, 0, 0),
	}) },
	-- against a wall, her knees drawn up, her hands about them
	wall = { hip = 0.62, body = body(V(8, 0, 0), V(-16, 0, 0), V(-36, 0, 0), {
		UpperArm = V(58, 0, -4), LowerArm = V(42, 0, -34), UpperLeg = V(122, 0, 4), LowerLeg = V(-118, 0, 0), Foot = V(-4, 0, 0),
	}) },
	rock = { hip = 0.74, body = body(V(0, 0, 0), V(-26, 0, 0), V(-30, 0, 0), {
		UpperArm = V(70, 0, -8), LowerArm = V(40, 0, -46), UpperLeg = V(126, 0, 2), LowerLeg = V(-130, 0, 0), Foot = V(-2, 0, 0),
	}) },
	-- on a low stone, her face in her hands
	step = { hip = 1.2, body = body(V(-14, 0, 0), V(-30, 0, 0), V(-26, 0, 0), {
		UpperArm = V(62, 0, -8), LowerArm = V(112, 0, -18), Hand = V(16, 0, 0), UpperLeg = V(120, 0, 8), LowerLeg = V(-118, 0, 0), Foot = V(10, 0, 0),
	}) },
	-- on a bench, her hands open in her lap
	bench = { hip = 2.1, body = body(V(-4, 0, 0), V(-14, 0, 0), V(-28, 0, 0), {
		UpperArm = V(22, 0, -4), LowerArm = V(58, 0, -20), Hand = V(-10, 0, 0), UpperLeg = V(74, 0, 5), LowerLeg = V(-70, 0, 0), Foot = V(0, 0, 0),
	}) },
	-- on her feet, her forehead against the wall, one hand on it
	stand = { body = body(V(-7, 0, 0), V(-9, 0, 0), V(-20, 0, 0), {
		UpperArm = V(96, 0, 8), LowerArm = V(48, 0, 0), Hand = V(30, 0, 0), UpperLeg = V(7, 0, 0), LowerLeg = V(-2, 0, 0),
	}, { UpperArm = V(8, 0, -4), LowerArm = V(16, 0, 8) }) },
	-- on the ground, her cheek on the stone rim
	well = { hip = 0.74, body = body(V(-10, 0, 0), V(-24, 0, 8), V(-14, 0, 34), {
		UpperArm = V(104, 0, -4), LowerArm = V(30, 0, -34), UpperLeg = V(98, 0, 10), LowerLeg = V(-160, 0, 0), Foot = V(-34, 0, 0),
	}) },
}
-- at the table of her own house, her hands beside the candle
local HOME: Sitting = { hip = 2.06, body = body(V(-3, 0, 0), V(-9, 0, 0), V(-8, 0, 0), {
	UpperArm = V(44, 0, 2), LowerArm = V(52, 0, -30), Hand = V(-12, 0, 0), UpperLeg = V(74, 0, 4), LowerLeg = V(-71, 0, 0),
}) }
local UP: Sitting = { body = body(V(-2, 0, 0), V(-6, 0, 0), V(-6, 0, 0), { UpperArm = V(4, 0, 3), LowerArm = V(12, 0, 0), UpperLeg = V(0, 0, 0), LowerLeg = V(-3, 0, 0) }) }
local KNOCK: Sitting = { body = body(V(-6, 0, 0), V(-8, 0, 0), V(2, 0, 0), { UpperArm = V(112, 0, 4), LowerArm = V(66, 0, 0), UpperLeg = V(6, 0, 0), LowerLeg = V(-4, 0, 0) }) }
-- her arms about somebody: as one holds a man who has come home
local HOLD: Sitting = { body = body(V(-4, 0, 0), V(-10, 0, 0), V(-10, 0, 14), { UpperArm = V(74, 0, 12), LowerArm = V(34, 0, -62), Hand = V(0, 0, -20), UpperLeg = V(4, 0, 0), LowerLeg = V(-4, 0, 0) }) }
-- at the open gate, which none of them goes through
local LONG: Sitting = { body = body(V(-5, 0, 0), V(-10, 0, 0), V(8, 0, 0), { UpperArm = V(84, 0, 5), LowerArm = V(12, 0, -4), Hand = V(-14, 0, 0), UpperLeg = V(5, 0, 0), LowerLeg = V(-6, 0, 0) }) }
-- the old woman (Trial/OldWoman): the lantern in her right hand, and what the left one does
local function maud(trunk: number, head: number, up: number, low: number, left: Angles, hip: number?): Sitting
	left.UpperLeg, left.LowerLeg = left.UpperLeg or V(2, 0, 0), left.LowerLeg or V(-4, 0, 0)
	return { hip = hip, body = body(V(trunk * 0.5, 0, 0), V(trunk * 0.5, 0, 0), V(head, 0, 0), { UpperArm = V(up, 0, 6), LowerArm = V(low, 0, 0), UpperLeg = left.UpperLeg, LowerLeg = left.LowerLeg }, left) }
end
local MAUD: { [string]: Sitting } = {
	wander = maud(-14, -4, 26, 66, { UpperArm = V(20, 0, -6), LowerArm = V(64, 0, 30) }), -- (the loaf in the crook of her arm)
	gaze = maud(-6, 2, 88, 4, { UpperArm = V(18, 0, -6), LowerArm = V(64, 0, 30) }),
	lay = maud(-74, -8, 84, 66, { UpperArm = V(92, 0, 0), LowerArm = V(12, 0, 0), UpperLeg = V(74, 0, 6), LowerLeg = V(-108, 0, 0) }, 1.9),
	hand = maud(-26, -14, 36, 66, { UpperArm = V(58, 0, 4), LowerArm = V(16, 0, 0) }),
	key = maud(-12, -10, 30, 62, { UpperArm = V(52, 0, 2), LowerArm = V(52, 0, 0) }),
}

MournerMotion.SEATS = SEATS

-- how fast she comes to a pose (a share of the way, a second)
local RATE: { [string]: number } = { weep = 3.4, listen = 9, stare = 9, rise = 5.4, rouse = 2.6, run = 11, show = 8, knock = 10, sit = 3.8, hold = 9, after = 3, long = 4, inside = 3.2, look = 6 }
local WEEPS = { weep = true, after = true }

function MournerMotion.new(rig: ClipPlayer.Rig, sole: number, seed: number): Motion
	return {
		rig = rig,
		sole = sole,
		stands = sole + ClipPlayer.link(rig, {}, "LowerTorso").Position.Y,
		seed = seed,
		now = {},
		hip = 0,
		t = 0,
		phase = 0,
		last = nil,
		speed = 0,
		yaw = 0,
		pitch = 0,
		fresh = true,
	}
end

-- A sob: three quick breaths in, one long one out; 0 .. 1, never two women together.
function MournerMotion.sob(t: number, seed: number): number
	local long = 3.1 + (seed * 0.37) % 1.4
	local p = ((t + seed * 1.7) % long) / long
	if p < 0.42 then
		local s = sin(p / 0.42 * math.pi * 3)
		return s * s * (0.6 + p)
	end
	return 0.35 * (1 - (p - 0.42) / 0.58)
end

-- The list of angles for what she does.
local function goalOf(doing: string, seat: string): Sitting
	if seat == "carry" then
		return MAUD[doing] or MAUD.wander
	elseif doing == "inside" then
		return HOME
	elseif doing == "knock" then
		return KNOCK
	elseif doing == "hold" then
		return HOLD
	elseif doing == "long" then
		return LONG
	elseif doing == "after" then
		return SEATS.heels
	elseif doing == "weep" or doing == "listen" or doing == "stare" or doing == "sit" then
		return SEATS[seat] or SEATS.heels
	end
	return UP
end

local function turnTo(m: Motion, dt: number, at: CFrame, look: Vector3?, wide: number)
	local yaw, pitch = 0, 0
	if look then
		local d = at:PointToObjectSpace(look) - V(0, m.hip - m.sole + 2.1, 0)
		yaw = clamp(math.atan2(-d.X, -d.Z), -rad(wide), rad(wide))
		pitch = clamp(math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z)), -0.6, 0.7)
	end
	local k = 1 - math.exp(-dt * 7)
	m.yaw += (yaw - m.yaw) * k
	m.pitch += (pitch - m.pitch) * k
end

--[[
	Her pose at this picture. `at`: her root in the world, as it is drawn. Beside it: how far her fingers are spread (-1) or shut (1).
]]
function MournerMotion.step(m: Motion, dt: number, at: CFrame, told: Told): ({ [string]: CFrame }, number)
	dt = clamp(dt, 0, 0.1)
	m.t += dt
	local here = at.Position
	local last = m.last or here
	m.last = here
	if dt > 0 then
		local d = here - last
		local speed = math.sqrt(d.X * d.X + d.Z * d.Z) / dt
		m.speed += ((if speed < 60 then speed else 0) - m.speed) * (1 - math.exp(-dt * 10))
	end

	local doing = told.doing
	local goal = goalOf(doing, told.seat)
	local hip = goal.hip or m.stands
	local sits = goal.hip ~= nil
	local k = if m.fresh then 1 else 1 - math.exp(-dt * (RATE[doing] or 5))
	m.fresh = false
	m.hip += (hip - m.hip) * k

	-- her steps: nothing of them while she sits
	local moves = if sits then 0 else clamp(m.speed / 2.5, 0, 1)
	local runs = clamp((m.speed - 9) / 8, 0, 1)
	local stride = 4.4 + 4.2 * runs
	m.phase = (m.phase + m.speed * dt / stride * 2 * math.pi) % (2 * math.pi)
	local s, c = sin(m.phase), math.cos(m.phase)
	local swing, bend = 23 + 30 * runs, 24 + 44 * runs

	local sob = if WEEPS[doing] then MournerMotion.sob(m.t, m.seed) else 0
	local still = doing == "listen" or doing == "stare"
	-- (whoever listens lifts her head, and then it turns)
	turnTo(m, dt, at, if doing == "weep" or doing == "after" or doing == "inside" then nil else told.look, if sits then 78 else 62)
	if doing == "look" then
		m.yaw = sin(m.t * 1.7 + m.seed) * 0.85
	end

	local pose: { [string]: CFrame } = {}
	for name, want in goal.body do
		local cur = m.now[name] or want
		cur = cur:Lerp(want, k)
		m.now[name] = cur
		local x, y, z = cur.X, cur.Y, cur.Z
		if name == "UpperTorso" then
			x += sob * 5 - 12 * runs * moves + (if doing == "knock" then 3 * sin(m.t * 15) else 0)
			if doing == "weep" and told.seat == "rock" then
				x += 8 * sin(m.t * 1.5 + m.seed)
			end
		elseif name == "Head" then
			if still or doing == "rise" or moves > 0 or doing == "long" or doing == "hold" or doing == "look" or doing == "knock" or doing == "rouse" then
				local up = if still or runs > 0 or doing == "long" then 1 else 0.6
				x = x * (1 - up) + up * (math.deg(m.pitch) - (m.now.UpperTorso or Vector3.zero).X * 0.8)
			end
			x -= sob * 4
			y += math.deg(m.yaw)
			z += if doing == "stare" then 9 else 0
		elseif moves > 0 then
			local side = if name:sub(1, 5) == "Right" then 1 else -1
			local p = s * side
			if name:find("UpperLeg") then
				x += moves * (p * swing + 7 * runs)
			elseif name:find("LowerLeg") then
				x -= moves * (6 + bend * max(0, c * side))
			elseif name:find("Foot") then
				x += moves * 10 * p
			elseif name:find("UpperArm") then
				-- (when she runs, both her arms are stretched out to him)
				x += moves * ((1 - runs) * -9 * p + runs * (76 + 5 * p))
				z += moves * runs * -7 * side
			elseif name:find("LowerArm") then
				x += moves * runs * 8
			end
		elseif doing == "knock" and name:find("Arm") then
			local side = if name:sub(1, 5) == "Right" then 0 else math.pi
			x += (if name:find("Upper") then 24 else -18) * sin(m.t * 15 + side)
		elseif sob > 0 and name:find("UpperArm") then
			x += sob * 3
		end
		pose[name] = CFrame.Angles(rad(x), rad(y), rad(z))
	end
	local bob = moves * (0.05 + 0.1 * runs) * math.abs(c)
	pose.LowerTorso = CFrame.new(0, m.hip - m.stands + bob, 0) * pose.LowerTorso
	return pose, if runs > 0.4 or doing == "long" then -0.75 elseif doing == "knock" then 0.9 elseif doing == "hold" then 0.1 else 0.25
end

return MournerMotion
