--!strict
--[[
	EngineMotion
	How the siege engine of area 8 moves: a counterweight engine, a great beam on an axle with a box of stones hung from its
	short end and a sling on its long one. Only numbers and frames: the server uses it to know how long each act lasts and
	where to leave the pieces (Server/World/Trial/Mangonel), the client to draw every frame between (Controllers/
	EngineController). Both read the same acts, so nobody sees another throw than the one that is counted.

	THE ACTS (the model's attribute `Engine`, and `EngineAt`, the server's clock when it began)
	  broken   the long arm lies on the ground beside the frame, its sling on the grass
	  seat     two pairs of hands walk it up; it stands over the axle, drops into it and shakes the frame
	  rest     the weight hangs straight down, so the arm stands straight up
	  wind     the windlass pulls the arm down to the back, a tooth of the ratchet at a time
	  cocked   held down; the pouch lies forward in the trough
	  loose    the pin is out: the box falls, the arm goes over, the sling drags its stone back along the trough, round and
	           over; it lets go at RELEASE; then the whole beam rocks about its weight until it stands still

	Angles are in the plane across the axle (y up, z the way it throws): 0 forward, 90 up, 180 back. Lengths in studs.
	Models: tools/blender/make_wards.py, set up by tools/DressWards.luau.

	Location: ReplicatedStorage.Shared.Anim.EngineMotion
]]

local EngineMotion = {}

local rad = math.rad

-- the machine
local PIVOT = Vector3.new(0, 8.6, 0.6) -- the axle's middle, from the ground under the frame
local LONG, SHORT = 11.2, 4.4 -- the two ends of the beam
local HANG = 2.55 -- the box's middle under the pin it hangs from
local CORD = 4.55 -- from the arm's finger to the stone
local DRUM = Vector3.new(0, 3.0, -13.2)
local WOUND = 0.9 -- the drum's radius with the rope on it
local TROUGH = 2.15 -- how high the stone's middle is while it lies in the trough
local SLACK = Vector3.new(0, 1.35, -9.4) -- where the rope's end lies when it is let go

local REST, COCKED, LETGO = rad(88), rad(215), rad(128)

EngineMotion.SEAT = 3.1 -- seconds
EngineMotion.LAND = 2.35 -- when, in SEAT, the arm drops into the axle
EngineMotion.CLICKS = 18
EngineMotion.HOOK = 0.8 -- the first part of a winding: the rope's end is thrown up and caught
EngineMotion.DRUM = DRUM
EngineMotion.PIVOT = PIVOT

-- the long arm on the ground beside the frame (its own frame: the middle, -Z toward the finger)
local LYING = CFrame.new(-6.9, 0.52, -6.4) * CFrame.Angles(rad(0.6), rad(7), 0)

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function way(angle: number): Vector3
	return Vector3.new(0, math.sin(angle), math.cos(angle))
end

--==========================================================================
-- The fall of the weight: worked out once, the way a weight on a beam falls
--==========================================================================
local PULL = 6.5 -- how hard the weight pulls (a heavy thing starts slowly)
local GIVEN = 0.55 -- what is left of the arm's speed once the stone has gone with the rest of it
local DRAG = 1.1
local STEP = 1 / 240
local STILL = 5.4 -- after this it stands

local fall: { number } = {}
do
	local at, speed, gone = COCKED, 0, false
	for i = 0, math.floor(STILL / STEP) do
		fall[i + 1] = at
		speed += (PULL * math.cos(at) - (if gone then DRAG * speed else 0)) * STEP
		at += speed * STEP
		if not gone and at <= LETGO then
			gone = true
			speed *= GIVEN
			EngineMotion.RELEASE = (i + 1) * STEP
		end
	end
end
EngineMotion.STILL = STILL

local RELEASE = EngineMotion.RELEASE :: number

local function fallen(t: number): number
	local at = fall[math.clamp(math.floor(t / STEP) + 1, 1, #fall)]
	return at + (REST - at) * smooth((t - (STILL - 1.6)) / 1.6)
end

--==========================================================================
-- The sling: where it points
--==========================================================================
-- while the pouch still lies on the boards: straight down from the finger, or slanting forward once the finger is low
local function dragged(arm: number): number
	local high = PIVOT.Y + LONG * math.sin(arm) - TROUGH
	return -math.asin(math.clamp(high / CORD, -1, 1))
end

local LIFTS = rad(189) -- the arm's angle when the stone leaves the trough

local function slung(t: number): number
	if t < RELEASE then
		local arm = fallen(t)
		if arm > LIFTS then
			return dragged(arm)
		end
		local p = math.clamp((LIFTS - arm) / (LIFTS - LETGO), 0, 1)
		return rad(-90 - 140 * p ^ 1.6)
	end
	-- empty: it flies on over the top, down in front, and swings itself still (a whole turn on from where it began)
	local s = t - RELEASE
	return rad(-450) + rad(220) * math.exp(-1.7 * s) * math.cos(4.6 * s)
end

--==========================================================================
-- The pieces
--==========================================================================
export type Pose = {
	long: CFrame, -- the long arm's middle, -Z toward its finger
	short: CFrame,
	counter: CFrame,
	sling: CFrame, -- the finger, -Z toward the pouch
	stone: CFrame, -- where a stone in the pouch is
	drum: CFrame,
	ropeFrom: Vector3,
	ropeTo: Vector3,
	sag: number, -- studs the rope hangs below a straight line
}

local function beam(from: Vector3, toward: Vector3, long: number, side: number): CFrame
	-- (not CFrame.lookAt: the beam stands straight up on its way, where lookAt would turn it half round)
	local right = Vector3.new(side, 0, 0)
	local back = -toward
	return CFrame.fromMatrix(from + toward * (long / 2), right, back:Cross(right), back)
end

-- with the arm low the box would hang into it: it lies against its underside, swung a little forward
local function leant(arm: number): number
	return -rad(13) * smooth((arm - rad(172)) / rad(38))
end

local function build(arm: number, cord: number, sway: number, turned: number, hooked: number, sag: number): Pose
	local u = way(arm)
	local tip = PIVOT + u * LONG
	local pin = PIVOT - u * SHORT
	local d = way(cord)
	local right = Vector3.new(-1, 0, 0)
	local sling = CFrame.fromMatrix(tip, right, (-d):Cross(right), -d)
	return {
		long = beam(PIVOT, u, LONG, 1),
		short = beam(PIVOT, -u, SHORT, -1),
		counter = CFrame.new(pin) * CFrame.Angles(sway, 0, 0) * CFrame.new(0, -HANG, 0),
		sling = sling,
		stone = sling * CFrame.new(0, 0.1, -CORD),
		drum = CFrame.new(DRUM) * CFrame.Angles(turned, 0, 0),
		ropeFrom = DRUM + Vector3.new(0, WOUND, 0.1),
		ropeTo = SLACK:Lerp(tip, hooked),
		sag = sag,
	}
end

local function far(arm: number): number
	return (PIVOT + way(arm) * LONG - DRUM).Magnitude
end

-- how much of a winding is done at `a` (0..1): it goes by teeth, each a pull and a stop
function EngineMotion.toothed(a: number): (number, number)
	local n = EngineMotion.CLICKS
	local whole = math.floor(math.clamp(a, 0, 1) * n)
	local part = math.clamp(a, 0, 1) * n - whole
	return math.min(1, (whole + smooth(part * 1.9)) / n), whole
end

--[[
	The engine at `t` seconds into `act`. `wind` is how long a winding lasts. Frames are from the ground under the
	engine's middle (the model's pivot).
]]
function EngineMotion.pose(act: string, t: number, wind: number): Pose
	if act == "broken" then
		local p = build(REST, rad(-90), 0, 0, 0, 0.2)
		p.long = LYING
		local tip = LYING * CFrame.new(0, 0, -LONG / 2)
		p.sling = CFrame.new(tip.Position + Vector3.new(0, -0.44, 0)) * CFrame.Angles(0, rad(21), rad(180))
		return p
	elseif act == "seat" then
		if t >= EngineMotion.SEAT then
			return EngineMotion.pose("rest", 0, wind)
		end
		local p = build(REST, rad(-90), 0, 0, 0, 0.2)
		local over = p.long + Vector3.new(0, 1.5, 0)
		local a = smooth(t / 1.95)
		-- its heel stays low while the finger is walked up; then the whole of it is lifted across
		local up = LYING:Lerp(over, a)
		local rise = math.sin(a * math.pi)
		up += Vector3.new(-1.1 * rise, 1.2 * rise, 0)
		up *= CFrame.Angles(0, 0, math.sin(t * 7) * rad(1.1) * rise) -- not steady: it is a tree
		local drop = math.clamp((t - 1.95) / (EngineMotion.LAND - 1.95), 0, 1)
		up += Vector3.new(0, -1.5 * drop * drop, 0)
		local s = t - EngineMotion.LAND
		if s > 0 then
			-- it is in: the box takes the shock and everything shivers
			local shake = math.exp(-5 * s) * math.sin(s * 27)
			up *= CFrame.Angles(rad(1.5) * shake, 0, 0)
			p.counter *= CFrame.Angles(rad(4) * shake, 0, 0)
		end
		p.long = up
		local finger = up * CFrame.new(0, 0, -LONG / 2)
		local first = EngineMotion.pose("broken", 0, wind).sling
		local hung = CFrame.new(finger.Position) * p.sling.Rotation * CFrame.Angles(math.sin(t * 3.4) * rad(9) * math.exp(-0.5 * t), 0, 0)
		p.sling = first:Lerp(hung, smooth(a * 1.6)).Rotation + (finger.Position - Vector3.new(0, 0.44 * (1 - smooth(a * 3)), 0))
		return p
	elseif act == "wind" then
		local hook = math.clamp(t / EngineMotion.HOOK, 0, 1)
		local a = EngineMotion.toothed((t - EngineMotion.HOOK) / math.max(wind - EngineMotion.HOOK, 0.1))
		local arm = REST + (COCKED - REST) * a
		return build(arm, dragged(arm), leant(arm) + rad(1.5) * math.sin(t * 5) * (1 - a), -(far(REST) - far(arm)) / WOUND, smooth(hook), 0.2 + 2.6 * (1 - smooth(hook)) * smooth(hook * 3) + 0.5 * math.max(0, 1 - a * 8))
	elseif act == "cocked" or act == "loaded" then
		return build(COCKED, dragged(COCKED), leant(COCKED), -(far(REST) - far(COCKED)) / WOUND, 1, 0.12)
	elseif act == "loose" then
		local arm = fallen(t)
		-- its pin is snatched back and down from over it: the box lags, forward, then swings with the beam
		local sway = leant(COCKED) * (1 - smooth(t / 0.45)) - rad(17) * math.exp(-0.75 * t) * math.sin(3.4 * t) * (1 - smooth((t - (STILL - 1.6)) / 1.6))
		local free = 1 - smooth(t / 0.4)
		local p = build(arm, slung(t), sway, -(far(REST) - far(COCKED)) / WOUND, 0, 0.2)
		-- the rope's end is let go: it drops where it was, it does not follow the arm
		p.ropeTo = SLACK:Lerp(PIVOT + way(COCKED) * LONG, free)
		return p
	end
	return build(REST, rad(-90), 0, 0, 0, 0.2)
end

--==========================================================================
-- The stone in the air
--==========================================================================
local GRAVITY = 90 -- a little less than the world's: a stone this big should be seen to go

-- seconds the stone flies from its letting go to `target` (both from the ground under the engine's middle)
function EngineMotion.flightTime(target: Vector3): number
	local from = EngineMotion.pose("loose", RELEASE, 1).stone.Position
	local flat = Vector3.new(target.X - from.X, 0, target.Z - from.Z).Magnitude
	return math.clamp(math.sqrt(2 * flat * 0.85 / GRAVITY), 0.8, 2.2)
end

function EngineMotion.flight(target: Vector3, s: number): Vector3
	local from = EngineMotion.pose("loose", RELEASE, 1).stone.Position
	local long = EngineMotion.flightTime(target)
	local v = (target - from) / long + Vector3.new(0, GRAVITY * long / 2, 0)
	return from + v * s - Vector3.new(0, GRAVITY * s * s / 2, 0)
end

return EngineMotion
