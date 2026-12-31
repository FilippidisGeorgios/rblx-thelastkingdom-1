--!strict
--[[
	Track
	A line through the world on which something rolls: the road of the Great Pit (docs/systems/GreatPit.md) and the ride out of it.
	Both sides know it from the same numbers (configs/Pit), so the server never moves a cart: it says how fast it went and when that
	was, and everybody works out where it is.

	    Track.shape(def)                 the pit itself: w(degrees), y(degrees), polar(x, z), point(degrees, w), floor(degrees)
	    Track.spiral(def)                the road down (def = configs/Pit)
	    Track.through(points)            a line through a few points, smoothed
	    Track.ride(def, road)            the way out: back up the road, then up the ramp
	    track:at(s)                      the line's own frame there: looking along it, the pit at its right (+X)
	    track:near(point)                which s is nearest, how far to the side (+ right), how high over it
	    track:sAt(degrees), :degAt(s)    from the one count to the other (the road only)
	    Track.roll(cfg, state, now)      where a cart is that was at `s` with speed `u` when it began to change to speed `v`
	    Track.gone(def, length, t)       how far the ride has come after t seconds; Track.when(def, length, s) the other way round
	    Track.rideAt(def, road, degrees) how far along the ride a place of the road lies

	Pure.

	Location: ReplicatedStorage.Shared.World.Track
]]

local Track = {}
Track.__index = Track

local STEP = 1.5 -- studs between two points that are kept

export type Shape = {
	w: (degrees: number) -> number,
	y: (degrees: number) -> number,
	point: (degrees: number, w: number, y: number?) -> Vector3,
	polar: (x: number, z: number) -> (number, number),
	floor: (degrees: number) -> number,
	bare: (degrees: number) -> number,
	first: number,
	last: number,
}
export type Track = typeof(setmetatable(
	{} :: { length: number, points: { Vector3 }, ways: { Vector3 }, step: number, degrees: { number }? },
	Track
))
export type Roll = { s: number, u: number, v: number, t: number, to: number }

--==========================================================================
-- THE PIT
--==========================================================================
-- A smooth line through the keys, which never goes higher or lower than they do (Fritsch and Carlson).
local function smooth(keys: { { number } }, column: number): (number) -> number
	local n = #keys
	local d: { number }, m: { number } = {}, table.create(n, 0)
	for i = 1, n - 1 do
		d[i] = (keys[i + 1][column] - keys[i][column]) / (keys[i + 1][1] - keys[i][1])
	end
	m[1], m[n] = d[1], d[n - 1]
	for i = 2, n - 1 do
		m[i] = if d[i - 1] * d[i] <= 0 then 0 else (d[i - 1] + d[i]) / 2
	end
	for i = 1, n - 1 do
		if d[i] == 0 then
			m[i], m[i + 1] = 0, 0
		else
			local a, b = m[i] / d[i], m[i + 1] / d[i]
			local sum = a * a + b * b
			if sum > 9 then
				local t = 3 / math.sqrt(sum)
				m[i], m[i + 1] = t * a * d[i], t * b * d[i]
			end
		end
	end
	return function(at: number): number
		local i = 1
		while i < n - 1 and at > keys[i + 1][1] do
			i += 1
		end
		local long = keys[i + 1][1] - keys[i][1]
		local t = math.clamp((at - keys[i][1]) / long, 0, 1)
		local t2, t3 = t * t, t * t * t
		return (2 * t3 - 3 * t2 + 1) * keys[i][column]
			+ (t3 - 2 * t2 + t) * long * m[i]
			+ (3 * t2 - 2 * t3) * keys[i + 1][column]
			+ (t3 - t2) * long * m[i + 1]
	end
end

function Track.shape(def: any): Shape
	local keys = def.Road.Keys
	local w, y = smooth(keys, 2), smooth(keys, 3)
	local a, b, centre = def.Rim.A, def.Rim.B, def.Centre
	local first, last = keys[1][1], keys[#keys][1]
	local shape = { w = w, y = y, first = first, last = last } :: any

	function shape.point(degrees: number, win: number, high: number?): Vector3
		local r = math.rad(degrees)
		return Vector3.new(centre.X + (a - win) * math.cos(r), high or 0, centre.Z + (b - win) * math.sin(r))
	end

	-- How far in from the rim a point lies, and at how many degrees (0 to 360).
	function shape.polar(x: number, z: number): (number, number)
		local dx, dz = x - centre.X, z - centre.Z
		local low, high = -200, b - 0.01
		for _ = 1, 26 do
			local mid = (low + high) / 2
			if (dx / (a - mid)) ^ 2 + (dz / (b - mid)) ^ 2 > 1 then
				high = mid
			else
				low = mid
			end
		end
		return low, math.deg(math.atan2(dz / (b - low), dx / (a - low))) % 360
	end

	-- So far in from the rim the floor begins: under the inner edge of the lowest round there; before the tunnel's shoulder.
	local shoulder = def.Tunnel and def.Tunnel.Shoulder
	function shape.floor(degrees: number): number
		local at = degrees % 360
		if shoulder and at > 0 and at < shoulder.To then
			local bare = shape.bare(at)
			local share = math.clamp((shoulder.To - at) / (shoulder.To - shoulder.Full), 0, 1)
			return bare + math.max(0, shoulder.W - bare) * share * share * (3 - 2 * share)
		end
		return shape.bare(at)
	end
	-- (the same as if there were no shoulder)
	function shape.bare(degrees: number): number
		local at = degrees % 360
		while at + 360 <= last do
			at += 360
		end
		if at < first then
			return 6 + (def.Ground - def.Floor) / 2.9
		end
		return w(at) + def.Road.Inner + math.max(0, y(at) - def.Floor) / 2.9
	end
	return shape
end

--==========================================================================
-- A LINE
--==========================================================================
-- Points at even steps along a dense line.
local function even(dense: { Vector3 }, extra: { number }?): Track
	local sums: { number } = { 0 }
	for i = 2, #dense do
		sums[i] = sums[i - 1] + (dense[i] - dense[i - 1]).Magnitude
	end
	local length = sums[#dense]
	local n = math.max(2, math.round(length / STEP))
	local step = length / n
	local points: { Vector3 }, ways: { Vector3 } = {}, {}
	local degrees: { number }? = if extra then {} else nil
	local j = 1
	for i = 0, n do
		local s = i * step
		while j < #dense - 1 and sums[j + 1] < s do
			j += 1
		end
		local long = sums[j + 1] - sums[j]
		local t = if long > 0 then math.clamp((s - sums[j]) / long, 0, 1) else 0
		points[i + 1] = dense[j]:Lerp(dense[j + 1], t)
		if extra and degrees then
			degrees[i + 1] = extra[j] + (extra[j + 1] - extra[j]) * t
		end
	end
	for i = 1, n + 1 do
		local from, to = points[math.max(1, i - 1)], points[math.min(n + 1, i + 1)]
		ways[i] = (to - from).Unit
	end
	return setmetatable({ length = length, points = points, ways = ways, step = step, degrees = degrees }, Track)
end

function Track.spiral(def: any): Track
	local shape = Track.shape(def)
	local dense: { Vector3 }, degrees: { number } = {}, {}
	for d = shape.first, shape.last, 0.25 do
		table.insert(dense, shape.point(d, shape.w(d), shape.y(d)))
		table.insert(degrees, d)
	end
	local last, before = dense[#dense], dense[#dense - 1]
	local way = ((last - before) * Vector3.new(1, 0, 1)).Unit
	for i = 1, def.Road.Tail do
		table.insert(dense, last + way * i)
		table.insert(degrees, shape.last + i * 0.001) -- (they go on, so that the count can be turned round)
	end
	return even(dense, degrees)
end

function Track.through(points: { Vector3 }): Track
	local dense: { Vector3 } = {}
	local n = #points
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = points[math.max(1, i - 1)], points[i], points[i + 1], points[math.min(n, i + 2)]
		local many = math.max(4, math.ceil((p2 - p1).Magnitude * 2))
		-- (centripetal: no loops where a short piece meets a long one)
		local t1 = math.max((p1 - p0).Magnitude, 0.01) ^ 0.5
		local t2 = t1 + math.max((p2 - p1).Magnitude, 0.01) ^ 0.5
		local t3 = t2 + math.max((p3 - p2).Magnitude, 0.01) ^ 0.5
		for k = 0, many - 1 do
			local t = t1 + (t2 - t1) * k / many
			local a1 = p0 * ((t1 - t) / t1) + p1 * (t / t1)
			local a2 = p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
			local a3 = p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
			local b1 = a1 * ((t2 - t) / t2) + a2 * (t / t2)
			local b2 = a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
			table.insert(dense, b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1)))
		end
	end
	table.insert(dense, points[n])
	return even(dense)
end

-- Back up the road and out. (Its first stud lies `Ride.From` studs inside the tunnel.)
function Track.ride(def: any, road: Track): Track
	local points: { Vector3 } = {}
	local s = road:sAt(road:lastDegrees()) + def.Ride.From
	local leaves = road:sAt(def.Ride.Leaves)
	while s > leaves do
		table.insert(points, road:at(s).Position)
		s -= 5
	end
	table.insert(points, road:at(leaves).Position)
	for _, key in def.Ride.Ramp do
		local p = (road:at(road:sAt(key[1])) * CFrame.new(key[2], 0, 0)).Position
		table.insert(points, Vector3.new(p.X, key[3], p.Z))
	end
	for _, p in def.Ride.Rim do
		table.insert(points, p)
	end
	return Track.through(points)
end

-- How far along the ride a place of the road lies (while it still runs on the road).
function Track.rideAt(def: any, road: Track, degrees: number): number
	return road:sAt(road:lastDegrees()) + def.Ride.From - road:sAt(degrees)
end

function Track.at(self: Track, s: number): CFrame
	local n = #self.points
	local k = math.clamp(s / self.step, 0, n - 1)
	local i = math.min(math.floor(k), n - 2)
	local t = k - i
	local p = self.points[i + 1]:Lerp(self.points[i + 2], t)
	local way = self.ways[i + 1]:Lerp(self.ways[i + 2], t)
	return CFrame.lookAt(p, p + way)
end

function Track.near(self: Track, point: Vector3): (number, number, number)
	local best, at = math.huge, 1
	for i, p in self.points do
		-- (height counts more than its share: two rounds of the road lie over each other)
		local off = p - point
		local d = off.X * off.X + off.Z * off.Z + off.Y * off.Y * 2.5
		if d < best then
			best, at = d, i
		end
	end
	local s = (at - 1) * self.step
	local along = (point - self.points[at]):Dot(self.ways[at])
	s = math.clamp(s + along, 0, self.length)
	local p = self:at(s):PointToObjectSpace(point)
	return s, p.X, p.Y
end

function Track.lastDegrees(self: Track): number
	local degrees = self.degrees :: { number }
	return math.floor(degrees[#degrees])
end

function Track.degAt(self: Track, s: number): number
	local degrees = self.degrees :: { number }
	local k = math.clamp(s / self.step, 0, #degrees - 1)
	local i = math.min(math.floor(k), #degrees - 2)
	return degrees[i + 1] + (degrees[i + 2] - degrees[i + 1]) * (k - i)
end

function Track.sAt(self: Track, degreesWanted: number): number
	local degrees = self.degrees :: { number }
	local low, high = 1, #degrees
	while high - low > 1 do
		local mid = (low + high) // 2
		if degrees[mid] <= degreesWanted then
			low = mid
		else
			high = mid
		end
	end
	local long = degrees[high] - degrees[low]
	local t = if long > 0 then math.clamp((degreesWanted - degrees[low]) / long, 0, 1) else 0
	return (low - 1 + t) * self.step
end

--==========================================================================
-- WHAT ROLLS ON IT
--==========================================================================
-- Where a cart is now, and how fast it goes. `cfg`: { Gain, Brake }. It never goes past `to`.
function Track.roll(cfg: any, state: Roll, now: number): (number, number)
	local dt = math.max(0, now - state.t)
	local more = state.v - state.u
	local rate = if more >= 0 then cfg.Gain else -cfg.Brake
	local changing = if more == 0 then 0 else more / rate
	local s, speed
	if dt < changing then
		s = state.s + state.u * dt + rate * dt * dt / 2
		speed = state.u + rate * dt
	else
		s = state.s + (state.u + state.v) / 2 * changing + state.v * (dt - changing)
		speed = state.v
	end
	if s >= state.to then
		return state.to, 0
	end
	return s, speed
end

-- After how many seconds the ride is at `s`.
function Track.when(def: any, length: number, s: number): number
	local low, high = 0, def.Seconds
	for _ = 1, 30 do
		local mid = (low + high) / 2
		if Track.gone(def, length, mid) < s then
			low = mid
		else
			high = mid
		end
	end
	return (low + high) / 2
end

-- How far the ride has come after `t` seconds (`def`: configs/Pit.Ride), of a way that is `length` long.
function Track.gone(def: any, length: number, t: number): (number, number)
	local pace = def.Pace
	local function area(upTo: number): (number, number)
		local sum, speed = 0, pace[1][2]
		for i = 1, #pace - 1 do
			local t0, v0, t1, v1 = pace[i][1], pace[i][2], pace[i + 1][1], pace[i + 1][2]
			if upTo <= t0 then
				break
			end
			local till = math.min(upTo, t1)
			local v = v0 + (v1 - v0) * (till - t0) / (t1 - t0)
			sum += (v0 + v) / 2 * (till - t0)
			speed = v
		end
		return sum, speed
	end
	local whole = area(def.Seconds)
	local sum, speed = area(math.clamp(t, 0, def.Seconds))
	return length * sum / whole, length * speed / whole
end

return Track
