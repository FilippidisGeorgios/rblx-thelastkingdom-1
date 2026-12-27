--!strict
--[[
	Shared.Anim.WorksMotion
	How the works of the areas move (configs/Works), as plain functions of time and distance: nothing here knows of a
	place or a player. The server asks where the ram is; every player's own game asks for everything, each frame.

	  tip(t)          how far a cauldron has gone over, radians, `t` seconds after its chain was pulled
	  pull(t)         how far the chain has come down, studs
	  ring(t)         the lean of the supper bell, radians
	  way(points)     measures a way; `along(way, s)` is the place and the heading after `s` studs of it (corners are taken wide)
	  swing(t)        how far the ram's beam is from where it hangs: + back, - toward the gate

	Location: ReplicatedStorage.Shared.Anim.WorksMotion
]]

local WorksMotion = {}

--==========================================================================
-- THE CAULDRON
--==========================================================================
WorksMotion.OVER = math.rad(118)
WorksMotion.BACK = 3.4 -- when it has come back upright

local function smooth(k: number): number
	local x = math.clamp(k, 0, 1)
	return x * x * (3 - 2 * x)
end

function WorksMotion.tip(t: number): number
	if t <= 0 then
		return 0
	elseif t < 0.18 then
		return -math.rad(4) * smooth(t / 0.18) -- it is heavy: first the other way
	elseif t < 0.75 then
		local k = (t - 0.18) / 0.57
		return -math.rad(4) + (WorksMotion.OVER + math.rad(4)) * k * k
	elseif t < 1.9 then
		local k = t - 0.75
		return WorksMotion.OVER + math.rad(9) * math.exp(-k * 3.2) * math.sin(k * 14)
	elseif t < WorksMotion.BACK then
		return WorksMotion.OVER * (1 - smooth((t - 1.9) / (WorksMotion.BACK - 1.9)))
	end
	local k = t - WorksMotion.BACK
	return if k < 2.5 then math.rad(5) * math.exp(-k * 1.8) * math.sin(k * 5) else 0
end

function WorksMotion.pull(t: number): number
	if t <= 0 then
		return 0
	elseif t < 0.2 then
		return 1.1 * smooth(t / 0.2)
	elseif t < 1.9 then
		return 1.1
	end
	return 1.1 * (1 - smooth((t - 1.9) / 1.5))
end

--==========================================================================
-- THE BELL
--==========================================================================
WorksMotion.RINGS = 5.5

function WorksMotion.ring(t: number): number
	if t <= 0 or t > WorksMotion.RINGS then
		return 0
	end
	return math.rad(34) * math.exp(-t * 0.55) * math.sin(t * 5.2) * math.min(1, (WorksMotion.RINGS - t) / 0.8)
end

--==========================================================================
-- THE WAY OF THE RAM
--==========================================================================
export type Way = { points: { Vector3 }, starts: { number }, length: number }

function WorksMotion.way(points: { Vector3 }): Way
	local starts = { 0 }
	for i = 2, #points do
		starts[i] = starts[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	return { points = points, starts = starts, length = starts[#points] }
end

local function at(way: Way, s: number): Vector3
	local n = #way.points
	local x = math.clamp(s, 0, way.length)
	for i = 2, n do
		if x <= way.starts[i] or i == n then
			local long = way.starts[i] - way.starts[i - 1]
			return way.points[i - 1]:Lerp(way.points[i], if long > 0 then (x - way.starts[i - 1]) / long else 1)
		end
	end
	return way.points[n]
end

local SOFT = 9 -- a corner is begun this many studs before it and left as many after

-- The middle of the ram on the ground after `s` studs, heading along its way.
function WorksMotion.along(way: Way, s: number): CFrame
	local x = math.clamp(s, 0, way.length)
	local reach = math.min(SOFT, x + 0.01, way.length - x + 0.01)
	-- its two axles each on the way: the body lies between them, so it cuts no corner and turns as a cart does
	local front, back = at(way, x + reach), at(way, x - reach)
	local mid = (front + back) / 2
	local near = at(way, x)
	local spot = mid:Lerp(near, 0.5)
	local look: Vector3
	if x < SOFT then
		look = way.points[2] - way.points[1]
		look = look.Unit:Lerp((at(way, x + SOFT) - at(way, math.max(0, x - SOFT))).Unit, x / SOFT)
	elseif way.length - x < SOFT then
		local n = #way.points
		look = way.points[n] - way.points[n - 1]
		look = look.Unit:Lerp((at(way, way.length) - at(way, x - SOFT)).Unit, (way.length - x) / SOFT)
	else
		look = front - back
	end
	look = Vector3.new(look.X, 0, look.Z)
	return CFrame.lookAt(spot, spot + look.Unit)
end

--==========================================================================
-- THE BEAM
--==========================================================================
WorksMotion.HIT = 1.02 -- the moment of the blow, after the beam is let go
WorksMotion.SWING = 3.2

function WorksMotion.swing(t: number): number
	if t <= 0 or t >= WorksMotion.SWING then
		return 0
	elseif t < 0.72 then
		return 3.4 * smooth(t / 0.72) -- drawn back
	elseif t < WorksMotion.HIT then
		local k = (t - 0.72) / (WorksMotion.HIT - 0.72)
		return 3.4 - 6.4 * k * k
	end
	local k = t - WorksMotion.HIT
	return -3.0 * math.exp(-k * 2.1) * math.cos(k * 4.4)
end

--==========================================================================
-- The heap over the way out (area 8): a stone thrown out of it
--==========================================================================
local WEIGHT = 110 -- studs a second, each second: big stones, a little slower than the world's

-- where a stone is, `t` seconds after it left `from` to come down on `to`; and whether it lies there yet
function WorksMotion.thrown(from: Vector3, to: Vector3, high: number, t: number): (Vector3, boolean)
	-- up by `high` over its start, then down to the ground
	local up = math.sqrt(2 * WEIGHT * high)
	local long = up / WEIGHT + math.sqrt(2 * math.max(0.1, high + from.Y - to.Y) / WEIGHT)
	if t >= long then
		return to, true
	end
	local k = t / long
	return Vector3.new(from.X + (to.X - from.X) * k, from.Y + up * t - WEIGHT * t * t / 2, from.Z + (to.Z - from.Z) * k), false
end

return table.freeze(WorksMotion)
