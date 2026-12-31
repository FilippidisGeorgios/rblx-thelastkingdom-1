--!strict
--[[
	Lamp
	The Overseer of the Great Pit and his light, for both sides (docs/systems/GreatPit.md). The server never moves him: it writes on
	his model what he has begun to do, when (server time), and from where; everybody works out from that where he stands at this
	moment, which way he looks, where the lamp hangs and what it lights. So what you see is what catches you.

	    Lamp.write(model, state) / Lamp.read(model)      the state, as attributes (`Seq` is written last)
	    Lamp.pose(P, road, state, now, cartY)            Pose: feet, yaw, lamp, beam, near, walk, reach, ...
	    Lamp.lights(P, pose, point)                      does the light fall there, if nothing is in the way
	    Lamp.clear(boxes, from, to)                      is none of these boxes in the way (the cart, the stone dead)
	    Lamp.marks(root, light, crouched)                the four marks of a body the light is asked for
	    Lamp.stand(P, shape, point)                      where his feet go when he comes to somebody there
	    Lamp.reaches(P, road, shape, s)                  is his mast long enough for that place of the road
	    Lamp.comes(P, state)                             how long he takes to come (state "Fetch")
	    Lamp.ledge(P, road, s)                           where the lamp hangs over the road there
	    Lamp.azimuth(P, point)                           which way a point lies from the middle of the pit

	`P` = configs/Pit, `road` = Track.spiral(P). Angles are radians, level: 0 east, a quarter turn north. Pure, but for read and write.

	Location: ReplicatedStorage.Shared.World.Lamp
]]

local Lamp = {}

local TAU = math.pi * 2

export type State = {
	mode: string, -- Still Round Halt Point Fetch Take Search Back Kneel Ride Gone
	t: number, -- since when (server time)
	yaw: number, -- which way he looked then
	from: Vector3, -- where his feet were then
	lamp: Vector3, -- and his lamp
	spin: number?, -- Round, Halt: how fast he turns (radians a second; + = the way the road goes down)
	to: number?, -- Point: which way he turns
	s: number?, -- Fetch, Take, Search: where on the road
	stand: Vector3?, -- where his feet go
	there: boolean?, -- Fetch: his lamp hung over that place already
	red: boolean?,
	seq: number?,
}
export type Pose = {
	feet: Vector3,
	yaw: number,
	lamp: Vector3,
	beam: number, -- which way the fan looks
	near: boolean, -- it hangs over a ledge and lights all round itself
	fan: boolean, -- the fan is there
	walk: number, -- how far he has walked in this state
	speed: number, -- and how fast he walks
	reach: number, -- 0: he carries the mast before him; 1: he holds it out as far as he can
	kneel: number, -- 0..1
	holds: boolean, -- somebody hangs on the hook
	red: boolean,
}
export type Box = { cf: CFrame, size: Vector3 }

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function wrap(a: number): number
	return (a + math.pi) % TAU - math.pi
end
Lamp.wrap = wrap

local function way(yaw: number): Vector3
	return Vector3.new(math.cos(yaw), 0, math.sin(yaw))
end
Lamp.way = way

local function level(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Lamp.azimuth(P: any, point: Vector3): number
	return math.atan2(point.Z - P.Centre.Z, point.X - P.Centre.X)
end

-- The ground under his feet: the heap in the middle, and the floor.
function Lamp.ground(P: any, x: number, z: number): number
	local r = math.sqrt((x - P.Centre.X) ^ 2 + (z - P.Centre.Z) ^ 2)
	local heap = P.Heap
	return heap.Top + (P.Floor - heap.Top) * smooth((r - heap.Radius * 0.45) / (heap.Radius * 0.55))
end

function Lamp.home(P: any): Vector3
	return Vector3.new(P.Centre.X, P.Heap.Top, P.Centre.Z)
end

function Lamp.ledge(P: any, road: any, s: number): Vector3
	local l = P.Lamp.Ledge
	return (road:at(math.clamp(s, 0, road.length)) * CFrame.new(l.Side, l.Up, 0)).Position
end

function Lamp.stand(P: any, shape: any, point: Vector3): Vector3
	local flat = level(point - P.Centre)
	local far = flat.Magnitude
	if far < 1 then
		return Lamp.home(P)
	end
	local _, degrees = shape.polar(point.X, point.Z)
	local edge = level(shape.point(degrees, shape.floor(degrees)) - P.Centre).Magnitude
	local out = math.max(0, math.min(far - P.Overseer.Near, edge - P.Overseer.Wall))
	local p = P.Centre + flat.Unit * out
	return Vector3.new(p.X, Lamp.ground(P, p.X, p.Z), p.Z)
end

-- Can he reach over the road there at all? (At the very top he cannot: his mast is too short by a few studs.)
function Lamp.reaches(P: any, road: any, shape: any, s: number): boolean
	local stand = Lamp.stand(P, shape, road:at(s).Position)
	local tip = Lamp.ledge(P, road, s) + Vector3.new(0, P.Overseer.Chain, 0)
	return (tip - (stand + Vector3.new(0, P.Overseer.Breast, 0))).Magnitude < P.Overseer.Mast - 0.5
end

function Lamp.comes(P: any, state: State): number
	local stand = state.stand or state.from
	local walk = level(stand - state.from).Magnitude / P.Overseer.Speed
	-- (his lamp hangs over them already: the hook has only to come down)
	return math.max(if state.there then P.Lamp.There else P.Lamp.Quickest, P.Lamp.Coming + walk + P.Lamp.Lowers)
end

-- How long he takes back to his heap.
function Lamp.returns(P: any, state: State): number
	return math.max(P.Lamp.Back, level(Lamp.home(P) - state.from).Magnitude / P.Overseer.Speed + 0.6)
end

--==========================================================================
-- WHAT HE DOES
--==========================================================================
-- where the lamp hangs while he carries it
local function carried(P: any, feet: Vector3, yaw: number, cartY: number): Vector3
	local l = P.Lamp
	local high = math.clamp(cartY + l.Over, l.Low, l.High)
	return Vector3.new(feet.X, high, feet.Z) + way(yaw) * l.Before
end

-- his feet between two places, `dt` after he set out
local function walked(P: any, from: Vector3, to: Vector3, dt: number, speed: number): (Vector3, number, number)
	local flat = level(to - from)
	local long = flat.Magnitude
	if long < 0.05 or dt <= 0 then
		return Vector3.new(from.X, Lamp.ground(P, from.X, from.Z), from.Z), 0, 0
	end
	-- (half a second to come to his speed, and to come to rest)
	local whole = long / speed + 0.5
	local gone
	if dt < 0.5 then
		gone = speed * dt * dt
	elseif dt < whole - 0.5 then
		gone = speed * (dt - 0.25)
	else
		local left = math.max(0, whole - dt)
		gone = long - speed * left * left
	end
	gone = math.clamp(gone, 0, long)
	local p = from + flat.Unit * gone
	return Vector3.new(p.X, Lamp.ground(P, p.X, p.Z), p.Z), gone, if gone < long - 0.02 then speed else 0
end

local function turned(from: number, to: number, dt: number, rate: number): number
	local d = wrap(to - from)
	local whole = math.max(0.35, math.abs(d) / rate)
	return from + d * smooth(dt / whole)
end

-- Through the keys of the ride without stopping at any (each: { seconds, … }), `t` 0..1 between the `i`th and the next.
local function through(keys: { { number } }, i: number, t: number, column: number): number
	local a, b = keys[i], keys[i + 1]
	local before, after = keys[i - 1], keys[i + 2]
	local long = b[1] - a[1]
	local p, q = a[column], b[column]
	local m = if before then (q - before[column]) / (b[1] - before[1]) * long else 0
	local n = if after then (after[column] - p) / (after[1] - a[1]) * long else 0
	local t2, t3 = t * t, t * t * t
	return (2 * t3 - 3 * t2 + 1) * p + (t3 - 2 * t2 + t) * m + (3 * t2 - 2 * t3) * q + (t3 - t2) * n
end

-- What hangs at `a` from him, brought round him to `b` (never through him: he turns with it).
local function round(a: Vector3, b: Vector3, t: number): Vector3
	local r0, r1 = level(a).Magnitude, level(b).Magnitude
	local from = math.atan2(a.Z, a.X)
	local at = from + wrap(math.atan2(b.Z, b.X) - from) * t
	return way(at) * (r0 + (r1 - r0) * t) + Vector3.new(0, a.Y + (b.Y - a.Y) * t, 0)
end

function Lamp.pose(P: any, road: any, state: State, now: number, cartY: number): Pose
	local l = P.Lamp
	local dt = math.max(0, now - state.t)
	local mode = state.mode
	local pose: Pose = {
		feet = state.from,
		yaw = state.yaw,
		lamp = state.lamp,
		beam = state.yaw,
		near = false,
		fan = true,
		walk = 0,
		speed = 0,
		reach = 0,
		kneel = 0,
		holds = false,
		red = state.red == true,
	}

	if mode == "Round" then
		local spin = state.spin or 0
		local start = 0.5
		pose.yaw = state.yaw + spin * (if dt < start then dt * dt / (2 * start) else dt - start / 2)
	elseif mode == "Halt" then
		local spin, stop = state.spin or 0, 0.3
		local t = math.min(dt, stop)
		pose.yaw = state.yaw + spin * (t - t * t / (2 * stop))
	elseif mode == "Point" then
		local d = wrap((state.to or state.yaw) - state.yaw)
		pose.yaw = state.yaw + d * smooth(dt / math.max(l.Point.Swing, math.abs(d) / l.Point.Rate))
	end

	if mode == "Still" or mode == "Round" or mode == "Halt" or mode == "Point" then
		-- (from wherever the lamp was, to where he carries it)
		local at = carried(P, pose.feet, pose.yaw, cartY)
		local was = carried(P, state.from, state.yaw, cartY)
		pose.lamp = at + (state.lamp - was) * (1 - smooth(dt / 1.2))
		pose.beam = pose.yaw
		return pose
	end

	if mode == "Fetch" then
		local stand = state.stand or state.from
		local target = Lamp.ledge(P, road, state.s or 0)
		local whole = Lamp.comes(P, state)
		pose.feet, pose.walk, pose.speed = walked(P, state.from, stand, dt - l.Coming, P.Overseer.Speed)
		local toward = level(target - pose.feet)
		local share = smooth((dt - l.Coming * 0.6) / (whole - l.Coming * 0.6))
		-- (his body turns to them first, and the lamp comes after it on its long mast)
		local d = wrap(math.atan2(toward.Z, toward.X) - state.yaw)
		pose.yaw = state.yaw + d * math.min(smooth(dt / math.max(0.35, math.abs(d) / P.Overseer.Turn)), share + 0.3)
		pose.reach = share
		-- (it swings up a little on its way, and comes down on them from above)
		pose.lamp = round(state.lamp - state.from, target - stand, share) + Vector3.new(pose.feet.X, state.from.Y + (stand.Y - state.from.Y) * share + 7 * math.sin(math.pi * share) * (0.35 + 0.65 * share), pose.feet.Z)
		pose.near = share > 0.55
		pose.fan = not pose.near
		local beam = level(target - pose.lamp)
		pose.beam = if beam.Magnitude > 3 then math.atan2(beam.Z, beam.X) else pose.yaw
		return pose
	end

	if mode == "Take" then
		local dir = way(state.yaw)
		local face = state.from + dir * 10 + Vector3.new(0, P.Overseer.Eyes + P.Overseer.Hook + 2.4, 0)
		local share = smooth(dt / 1.25)
		pose.lamp = state.lamp:Lerp(face, share) + Vector3.new(0, 5 * math.sin(math.pi * share), 0)
		pose.near, pose.fan, pose.holds = true, false, true
		pose.reach = 1 - 0.75 * share
		return pose
	end

	if mode == "Search" then
		local s = state.s or 0
		local side = l.Search.Side * math.sin(TAU * 1.25 * math.clamp(dt / l.Search.Seconds, 0, 1))
		local over = Lamp.ledge(P, road, s + side)
		pose.lamp = state.lamp:Lerp(over, smooth(dt / 1.2))
		local toward = level(pose.lamp - pose.feet)
		pose.yaw = turned(state.yaw, math.atan2(toward.Z, toward.X), dt, P.Overseer.Turn)
		pose.beam = pose.yaw
		pose.near, pose.fan, pose.reach = true, false, 1
		return pose
	end

	if mode == "Back" then
		local home = Lamp.home(P)
		local whole = Lamp.returns(P, state)
		pose.feet, pose.walk, pose.speed = walked(P, state.from, home, dt - 0.3, P.Overseer.Speed)
		-- he goes backwards at first, then turns the lamp out again
		pose.yaw = state.yaw
		pose.beam = state.yaw
		local share = smooth(dt / whole)
		pose.lamp = state.lamp:Lerp(carried(P, pose.feet, pose.yaw, cartY), share)
		pose.reach = 1 - share
		pose.near, pose.fan = dt < whole - 0.6, dt >= whole - 0.6
		return pose
	end

	if mode == "Kneel" or mode == "Ride" or mode == "Gone" then
		return Lamp.end_(P, road, state, now, pose)
	end
	return pose
end

--==========================================================================
-- THE END: he kneels at the mouth of the tunnel; the cart tears past him; he comes after it
--==========================================================================
function Lamp.end_(P: any, road: any, state: State, now: number, pose: Pose): Pose
	local E = P.End
	local dt = math.max(0, now - state.t)
	pose.red = true
	if state.mode == "Kneel" then
		pose.feet, pose.walk, pose.speed = walked(P, state.from, E.Kneel, dt, P.Overseer.Speed * 1.35)
		local there = level(E.Kneel - state.from).Magnitude / (P.Overseer.Speed * 1.35) + 0.5
		local toward = level(E.Mouth - pose.feet)
		pose.yaw = turned(state.yaw, math.atan2(toward.Z, toward.X), dt, P.Overseer.Turn)
		pose.kneel = smooth((dt - there + 0.4) / 1.6)
		pose.lamp = state.lamp:Lerp(E.LampAt, smooth(dt / (there + 0.8)))
		pose.beam = math.atan2(toward.Z, toward.X)
		pose.near, pose.fan = pose.kneel > 0.5, pose.kneel <= 0.5
		pose.reach = 0.4 * pose.kneel
		return pose
	end
	if state.mode == "Ride" then
		-- by the keys of configs/Pit.End.Ride: { seconds, feet x, feet z, yaw, lamp x, y, z, kneel, reach }
		local keys = E.Ride
		local i = 1
		while i < #keys - 1 and dt > keys[i + 1][1] do
			i += 1
		end
		local a, b = keys[i], keys[i + 1]
		local t = math.clamp((dt - a[1]) / (b[1] - a[1]), 0, 1)
		local x, z = through(keys, i, t, 2), through(keys, i, t, 3)
		pose.feet = Vector3.new(x, Lamp.ground(P, x, z), z)
		-- (how far he has walked in all: his steps go on from key to key)
		local gone = 0
		for n = 1, i - 1 do
			gone += math.sqrt((keys[n + 1][2] - keys[n][2]) ^ 2 + (keys[n + 1][3] - keys[n][3]) ^ 2)
		end
		local long = math.sqrt((b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
		pose.speed = if t < 1 then long / (b[1] - a[1]) else 0
		pose.walk = gone + long * t
		pose.yaw = math.rad(through(keys, i, t, 4))
		pose.lamp = Vector3.new(through(keys, i, t, 5), through(keys, i, t, 6), through(keys, i, t, 7))
		pose.kneel = math.clamp(through(keys, i, t, 8), 0, 1)
		pose.reach = math.clamp(through(keys, i, t, 9), 0, 1)
		pose.beam = pose.yaw
		return pose
	end
	-- Gone: the dust lies over him; far down a red light goes on, slowly round
	local at = math.atan2(state.from.Z - P.Centre.Z, state.from.X - P.Centre.X)
	local a = at + dt * 0.12
	local p = P.Centre + way(a) * 24
	-- (from wherever he was, in his own time)
	local e = smooth(dt / 5)
	local feet = Vector3.new(p.X, P.Floor, p.Z)
	local x, z = state.from.X + (feet.X - state.from.X) * e, state.from.Z + (feet.Z - state.from.Z) * e
	pose.feet = Vector3.new(x, Lamp.ground(P, x, z), z)
	pose.yaw = state.yaw + wrap(a + math.pi / 2 - state.yaw) * e
	pose.walk = dt * 0.12 * 24
	pose.speed = 0.12 * 24
	pose.lamp = state.lamp:Lerp(feet + way(pose.yaw) * 9 + Vector3.new(0, 9, 0), e)
	pose.kneel = 0.75 * (1 - smooth(dt / 2.4))
	pose.beam = pose.yaw
	pose.near, pose.fan = true, false
	return pose
end

--==========================================================================
-- WHAT IT LIGHTS
--==========================================================================
function Lamp.lights(P: any, pose: Pose, point: Vector3): boolean
	local l = P.Lamp
	local v = point - pose.lamp
	local far = v.Magnitude
	if pose.near then
		return far <= l.Close
	end
	if not pose.fan or far > l.Reach then
		return false
	end
	local flat = math.sqrt(v.X * v.X + v.Z * v.Z)
	local up = math.deg(math.atan2(v.Y, flat))
	if up > l.Up or up < -l.Down then
		return false
	end
	return math.abs(math.deg(wrap(math.atan2(v.Z, v.X) - pose.beam))) <= l.Half
end

function Lamp.clear(boxes: { Box }, from: Vector3, to: Vector3): boolean
	for _, box in boxes do
		local a, b = box.cf:PointToObjectSpace(from), box.cf:PointToObjectSpace(to)
		local half = box.size / 2
		local enter, leave = 0, 1
		local meets = true
		for _, axis in { "X", "Y", "Z" } do
			local p, d, h = (a :: any)[axis], (b :: any)[axis] - (a :: any)[axis], (half :: any)[axis]
			if math.abs(d) < 1e-6 then
				if math.abs(p) > h then
					meets = false
					break
				end
			else
				local t1, t2 = (-h - p) / d, (h - p) / d
				enter = math.max(enter, math.min(t1, t2))
				leave = math.min(leave, math.max(t1, t2))
			end
		end
		if meets and enter < leave then
			return false
		end
	end
	return true
end

-- Head, breast, and both sides, across the way the light comes. (`root`: the middle of the body, 2.6 over the ground, 2.0 crouched.)
function Lamp.marks(root: Vector3, light: Vector3, crouched: boolean): { Vector3 }
	local flat = level(root - light)
	local across = if flat.Magnitude > 0.1 then Vector3.new(-flat.Z, 0, flat.X).Unit * 0.8 else Vector3.new(0.8, 0, 0)
	local head = if crouched then 0.9 else 2.1
	local side = if crouched then -0.3 else 0.3
	return {
		root + Vector3.new(0, head, 0),
		root + Vector3.new(0, if crouched then 0 else 0.7, 0),
		root + across + Vector3.new(0, side, 0),
		root - across + Vector3.new(0, side, 0),
	}
end

--==========================================================================
-- ON HIS MODEL
--==========================================================================
function Lamp.write(model: Instance, state: State)
	model:SetAttribute("Mode", state.mode)
	model:SetAttribute("At", state.t)
	model:SetAttribute("Yaw", state.yaw)
	model:SetAttribute("From", state.from)
	model:SetAttribute("LampAt", state.lamp)
	model:SetAttribute("Spin", state.spin)
	model:SetAttribute("To", state.to)
	model:SetAttribute("S", state.s)
	model:SetAttribute("Stand", state.stand)
	model:SetAttribute("There", state.there)
	model:SetAttribute("Red", state.red)
	model:SetAttribute("Seq", ((model:GetAttribute("Seq") :: any) or 0) + 1)
end

function Lamp.read(model: Instance): State?
	local mode, at, yaw = model:GetAttribute("Mode"), model:GetAttribute("At"), model:GetAttribute("Yaw")
	local from, lamp = model:GetAttribute("From"), model:GetAttribute("LampAt")
	if typeof(mode) ~= "string" or typeof(at) ~= "number" or typeof(yaw) ~= "number" or typeof(from) ~= "Vector3" or typeof(lamp) ~= "Vector3" then
		return nil
	end
	return {
		mode = mode,
		t = at,
		yaw = yaw,
		from = from,
		lamp = lamp,
		spin = model:GetAttribute("Spin") :: any,
		to = model:GetAttribute("To") :: any,
		s = model:GetAttribute("S") :: any,
		stand = model:GetAttribute("Stand") :: any,
		there = model:GetAttribute("There") :: any,
		red = model:GetAttribute("Red") :: any,
		seq = model:GetAttribute("Seq") :: any,
	}
end

return Lamp
