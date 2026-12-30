--!strict
--[[
	SwordMoves
	How a player's sword is held and how it cuts (2026-12-29, the developer: "the sword's animation much more beautiful, as it
	was in real battles of old, as in films"). docs/systems/Animation.md, "The sword".

	WHAT WAS WRONG. The two old cuts were angles of an arm. Measured from the player's own eyes they were hardly there: the
	blade was wound up BEHIND the eyes, passed under the picture, and only its end came up on the other side.

	NOW A MOVE SAYS WHERE THE BLADE IS: where the fist closes, where the point looks, where the leading edge looks, moment by
	moment, and the arm is worked out from that (WeaponPose.blade for a body seen from outside, ViewArms for your own eyes).
	Each move is written twice, because the two are looked at differently:

	  EYE   in the space of your own eyes: +X right, +Y up, -Z ahead, studs. What YOU see.
	  BODY  in the space of the body (its root): what everybody else sees, with the feet, the hips and the chest that a cut
	        is really made of (a cut begins at the back foot).

	THE FOUR CUTS ARE ONE CHAIN, as a fighter in a film goes through them:
	  1 fell    from high on the right down to the low left, the whole body turning after it
	  2 back    the blade goes round behind the left shoulder and comes back flat to the right
	  3 crown   it is carried on over the head and falls straight down the middle: the heavy one
	  4 thrust  drawn back to the hip and driven home, the back foot passing
	A cut begins wherever the blade IS, with the speed it has (`begin`): cuts made one after the other flow into each other
	and the sword does not go home between them. Left alone it goes back to the guard.

	BETWEEN THE MOMENTS the blade runs on a smooth curve (a cubic through the keys, its speed taken from the times on both
	sides), so it speeds up into the blow and carries past it; `still` marks a moment where it stands (wound up, driven home).
	THE EDGE leads: where a key does not say, it looks the way the blade is going (worked out here once, at load).

	Pure data and arithmetic: nothing in the world is read or written.

	Location: ReplicatedStorage.Shared.Anim.SwordMoves
]]

local SwordMoves = {}

local V = Vector3.new

-- what the body under the arms does, besides the blade (WeaponPose.stance): degrees, studs
--   yaw    the chest turned (+ to the left)
--   lean   the chest forward (+)
--   side   the chest over to the right (+)
--   lunge  the hips pushed forward
--   dip    the hips down
--   step   which foot leads: -1 the left (the guard) .. 1 the right (it has passed)
local BODY_FIELDS = { "yaw", "lean", "side", "lunge", "dip", "step" }

export type Key = { [string]: any }

export type Hand = {
	p: Vector3, -- where the fist closes
	d: Vector3, -- where the point looks (a unit vector)
	x: Vector3, -- where the leading edge looks (a unit vector across `d`)
	vp: Vector3, -- how fast `p` goes, studs a second
	vd: Vector3, -- how fast `d` turns
	body: { [string]: number },
}

type Line = { value: { any }, slope: { any } }

export type Move = {
	name: string,
	length: number,
	hit: number, -- when the edge gets there
	back: number, -- from here on it gives way to the living guard
	heard: number, -- when the blade is heard in the air
	thrown: boolean?, -- the hand does not turn it: the edge stays as it was when the move began
	times: { number },
	still: { boolean },
	p: Line,
	d: Line,
	x: { Vector3 },
	body: { [string]: Line },
}

-- a move being made by one hand: the same keys, but begun where that hand was
export type Run = Move

local REACH = 5 -- studs from the fist to the point, near enough for every sword (4.1 .. 5.4)

local function unit(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-4 then v.Unit else fallback
end

local function across(v: Vector3, along: Vector3, fallback: Vector3): Vector3
	local w = v - along * v:Dot(along)
	if w.Magnitude > 1e-3 then
		return w.Unit
	end
	w = fallback - along * fallback:Dot(along)
	return if w.Magnitude > 1e-3 then w.Unit else unit(along:Cross(V(0.3, 0.9, 0.3)), Vector3.xAxis)
end

-- The edge `x` of a blade that is brought from `u` to `v` the shortest way and not turned in the hand.
local function carried(x: Vector3, u: Vector3, v: Vector3): Vector3
	return across(x - (u + v) * (x:Dot(v) / math.max(1 + u:Dot(v), 0.05)), v, x)
end

-- The hilt's own frame: +Y along the blade, +X its leading edge.
function SwordMoves.frame(p: Vector3, d: Vector3, x: Vector3): CFrame
	local y = unit(d, Vector3.yAxis)
	local e = across(x, y, V(0, -1, 0))
	return CFrame.fromMatrix(p, e, y, e:Cross(y))
end

--==========================================================================
-- Curves
--==========================================================================
-- The speed at each key: taken from the keys on both sides, the nearer in time counting more. Nothing moves at a `still`
-- key, nor at the first and the last.
local function slopes(times: { number }, value: { any }, still: { boolean }, zero: any): { any }
	local n = #times
	local out = table.create(n, zero)
	for i = 2, n - 1 do
		if not still[i] then
			local h0, h1 = times[i] - times[i - 1], times[i + 1] - times[i]
			local s0, s1 = (value[i] - value[i - 1]) / h0, (value[i + 1] - value[i]) / h1
			out[i] = (s0 * h1 + s1 * h0) / (h0 + h1)
		end
	end
	return out
end

local function along(line: Line, i: number, h: number, s: number): any
	local s2 = s * s
	local s3 = s2 * s
	return line.value[i] * (2 * s3 - 3 * s2 + 1)
		+ line.slope[i] * (h * (s3 - 2 * s2 + s))
		+ line.value[i + 1] * (3 * s2 - 2 * s3)
		+ line.slope[i + 1] * (h * (s3 - s2))
end

local function find(times: { number }, t: number): (number, number, number)
	local n = #times
	local i = 1
	while i < n - 1 and times[i + 1] <= t do
		i += 1
	end
	local h = times[i + 1] - times[i]
	return i, h, if h > 0 then math.clamp((t - times[i]) / h, 0, 1) else 1
end

local function place(move: Move, t: number): (Vector3, Vector3)
	local i, h, s = find(move.times, t)
	return along(move.p, i, h, s), unit(along(move.d, i, h, s), Vector3.yAxis)
end

--==========================================================================
-- Making a move from its keys
--==========================================================================
local function make(name: string, guard: Key, spec: { hit: number, back: number, heard: number, thrown: boolean? }, keys: { Key }): Move
	-- it begins and ends in the guard
	local all: { Key } = { table.clone(guard) }
	all[1].t = 0
	for _, key in keys do
		table.insert(all, key)
	end
	local last = table.clone(guard)
	last.t = spec.back + 0.5
	table.insert(all, last)

	local times, still = {}, {}
	local p, d = {}, {}
	for i, key in all do
		times[i] = key.t
		still[i] = key.still == true or i == 1 or i == #all
		p[i] = key.p
		d[i] = unit(key.d, Vector3.yAxis)
	end
	local move: Move = {
		name = name,
		length = last.t,
		hit = spec.hit,
		back = spec.back,
		heard = spec.heard,
		thrown = spec.thrown,
		times = times,
		still = still,
		p = { value = p, slope = slopes(times, p, still, Vector3.zero) },
		d = { value = d, slope = slopes(times, d, still, Vector3.zero) },
		x = {},
		body = {},
	}
	-- a value a key leaves out keeps the last one before it
	for _, field in BODY_FIELDS do
		if guard[field] ~= nil then
			local row: { number } = {}
			local held = guard[field] :: number
			for i, key in all do
				if key[field] ~= nil then
					held = key[field]
				end
				row[i] = held
			end
			move.body[field] = { value = row, slope = slopes(times, row, still, 0) }
		end
	end
	-- the edge
	local n = #all
	for i, key in all do
		if key.e then
			move.x[i] = across(key.e, d[i], V(0, -1, 0))
			continue
		end
		-- the way the outer half of the blade is going here; where it stands, the way it is about to go
		local a, b = times[i] - 0.012, times[i] + 0.012
		if still[i] then
			local j = i
			while j < n and still[j + 1] do
				j += 1
			end
			a, b = times[j] + 0.012, times[j] + 0.04
		end
		local p0, d0 = place(move, math.max(a, 0))
		local p1, d1 = place(move, math.min(b, move.length))
		local go = (p1 + d1 * REACH * 0.7) - (p0 + d0 * REACH * 0.7)
		move.x[i] = across(go, d[i], if i > 1 then move.x[i - 1] else V(0, -1, 0))
	end
	return move
end

--==========================================================================
-- THROUGH YOUR OWN EYES (EYE). The picture is 80 degrees high: at z = -2 its bottom edge is at y = -1.68, its right edge
-- (on a wide screen) at x = 2.98.
--==========================================================================
-- (the guard was a hand lower from 2026-12-30, seen in the game: the point stood over the horizon, before whoever comes)
local EYE_GUARD: Key = { p = V(1.44, -1.76, -1.78), d = V(0.33, 0.52, -0.79), e = V(-0.45, -0.60, -0.66) }

local EYE_MOVES: { [string]: Move } = {
	sword_fell = make("sword_fell", EYE_GUARD, { hit = 0.268, back = 0.6, heard = 0.17 }, {
		{ t = 0.1, p = V(1.86, -1.02, -1.56), d = V(0.02, 0.99, -0.12) }, -- up to the shoulder: the blade stands at the edge of the picture
		{ t = 0.17, still = true, p = V(1.98, -0.82, -1.44), d = V(0.12, 0.98, 0.14) }, -- and leans back
		{ t = 0.206, p = V(1.80, -0.58, -1.66), d = V(0.34, 0.89, 0.28) }, -- the fist goes first, the point stays behind
		{ t = 0.24, p = V(1.32, -0.50, -2.02), d = V(0.46, 0.88, -0.12) },
		{ t = 0.268, p = V(0.80, -0.68, -2.24), d = V(0.04, 0.62, -0.78) }, -- the whole blade through the middle
		{ t = 0.292, p = V(0.30, -0.84, -2.22), d = V(-0.48, 0.32, -0.82) },
		{ t = 0.324, p = V(-0.26, -0.94, -2.08), d = V(-0.87, 0.0, -0.49) },
		{ t = 0.37, p = V(-0.76, -0.92, -1.94), d = V(-0.97, -0.18, -0.14) },
		{ t = 0.45, p = V(-1.02, -0.82, -1.86), d = V(-0.95, -0.14, 0.24) }, -- past it, over the rim of the shield
		{ t = 0.58, p = V(-0.98, -0.80, -1.86), d = V(-0.94, 0.10, 0.30) },
		{ t = 0.74, p = V(-0.42, -1.42, -1.82), d = V(-0.76, 0.10, -0.64) },
		{ t = 0.9, p = V(0.66, -1.74, -1.80), d = V(-0.08, 0.38, -0.92) }, -- home, low under the picture
	}),
	sword_back = make("sword_back", EYE_GUARD, { hit = 0.262, back = 0.62, heard = 0.165 }, {
		{ t = 0.1, p = V(-1.18, -0.70, -1.80), d = V(-0.66, 0.74, 0.08) },
		{ t = 0.165, still = true, p = V(-1.26, -0.56, -1.70), d = V(-0.44, 0.88, 0.16) }, -- up at the left shoulder
		{ t = 0.2, p = V(-1.08, -0.44, -1.86), d = V(-0.62, 0.72, 0.30) },
		{ t = 0.234, p = V(-0.60, -0.50, -2.12), d = V(-0.80, 0.58, -0.14) },
		{ t = 0.262, p = V(-0.06, -0.66, -2.26), d = V(-0.32, 0.48, -0.82) },
		{ t = 0.286, p = V(0.48, -0.78, -2.24), d = V(0.28, 0.26, -0.92) },
		{ t = 0.318, p = V(1.04, -0.84, -2.10), d = V(0.80, 0.02, -0.60) },
		{ t = 0.364, p = V(1.52, -0.82, -1.92), d = V(0.99, -0.10, -0.12) },
		{ t = 0.45, p = V(1.84, -0.74, -1.74), d = V(0.95, 0.02, 0.30) },
		{ t = 0.58, p = V(1.86, -0.86, -1.68), d = V(0.84, 0.42, 0.34) },
		{ t = 0.82, p = V(1.64, -1.50, -1.70), d = V(0.42, 0.72, -0.55) },
	}),
	sword_crown = make("sword_crown", EYE_GUARD, { hit = 0.31, back = 0.66, heard = 0.215 }, {
		{ t = 0.09, p = V(1.52, -0.62, -1.72), d = V(0.10, 0.98, -0.16), e = V(-0.30, -0.10, -0.95) },
		{ t = 0.17, p = V(1.24, 0.66, -1.42), d = V(0.0, 0.90, 0.43), e = V(-0.10, 0.43, -0.90) }, -- up and out over the head
		{ t = 0.225, still = true, p = V(1.16, 0.92, -1.30), d = V(-0.05, 0.70, 0.71), e = V(0, 0.71, -0.70) },
		{ t = 0.262, p = V(1.06, 0.78, -1.66), d = V(-0.02, 0.88, 0.47) },
		{ t = 0.288, p = V(0.86, 0.28, -2.06), d = V(0.0, 0.99, -0.10) },
		{ t = 0.31, p = V(0.66, -0.32, -2.28), d = V(-0.02, 0.62, -0.78) },
		{ t = 0.336, p = V(0.52, -0.86, -2.30), d = V(-0.05, 0.14, -0.99) },
		{ t = 0.38, p = V(0.46, -1.34, -2.16), d = V(-0.07, -0.30, -0.95) },
		{ t = 0.47, still = true, p = V(0.44, -1.56, -2.04), d = V(-0.08, -0.26, -0.96) }, -- it bites, and stands
		{ t = 0.64, p = V(0.52, -1.66, -1.98), d = V(-0.06, -0.12, -0.99) },
		{ t = 0.9, p = V(1.10, -1.74, -1.82), d = V(0.20, 0.36, -0.91), e = V(-0.45, -0.60, -0.66) }, -- (else the edge of the way home, and the guard's stands nearly opposite)
	}),
	sword_thrust = make("sword_thrust", EYE_GUARD, { hit = 0.255, back = 0.58, heard = 0.18 }, {
		{ t = 0.14, still = true, p = V(1.66, -1.16, -0.98), d = V(-0.19, 0.14, -0.97), e = V(-0.35, -0.9, 0) },
		{ t = 0.19, still = true, p = V(1.72, -1.16, -0.86), d = V(-0.19, 0.14, -0.97), e = V(-0.35, -0.9, 0) },
		{ t = 0.255, p = V(1.02, -1.0, -2.16), d = V(-0.14, 0.15, -0.98), e = V(-0.7, -0.7, 0) },
		{ t = 0.31, still = true, p = V(0.84, -0.92, -2.52), d = V(-0.115, 0.13, -0.985), e = V(-0.8, -0.6, 0) },
		{ t = 0.37, still = true, p = V(0.86, -0.94, -2.44), d = V(-0.115, 0.13, -0.985), e = V(-0.8, -0.6, 0) },
		{ t = 0.6, p = V(1.34, -1.40, -1.80), d = V(0.10, 0.28, -0.95), e = V(-0.5, -0.8, -0.2) },
	}),
}

--==========================================================================
-- SEEN FROM OUTSIDE (BODY). The root is 3.2 studs over the ground; the shoulder is at (0.97, 0.85, 0).
--==========================================================================
local BODY_GUARD: Key = {
	p = V(0.80, 0.02, -1.15), d = V(-0.10, 0.72, -0.69), e = V(-0.25, -0.68, -0.69),
	yaw = -16, lean = 4, side = 0, lunge = 0, dip = 0.07, step = -0.7,
}

local BODY_MOVES: { [string]: Move } = {
	sword_fell = make("sword_fell", BODY_GUARD, { hit = 0.268, back = 0.6, heard = 0.17 }, {
		{ t = 0.13, still = true, p = V(1.25, 1.52, 0.12), d = V(0.30, 0.56, 0.77), yaw = -38, lean = -5, side = 5, lunge = -0.15, dip = 0.1, step = -0.8 },
		{ t = 0.18, still = true, p = V(1.27, 1.55, 0.18), d = V(0.30, 0.52, 0.80), yaw = -40, lean = -6, side = 5, lunge = -0.16, dip = 0.1, step = -0.8 },
		{ t = 0.235, p = V(1.24, 1.16, -1.02), d = V(0.72, 0.54, -0.44), yaw = -8, lean = 3, side = 1, lunge = 0.12, dip = 0.12, step = 0 },
		{ t = 0.268, p = V(0.50, 0.70, -1.72), d = V(0.20, 0.12, -0.97), yaw = 14, lean = 9, side = -3, lunge = 0.36, dip = 0.16, step = 0.5 },
		{ t = 0.302, p = V(-0.30, 0.26, -1.64), d = V(-0.50, -0.20, -0.84), yaw = 28, lean = 13, side = -6, lunge = 0.5, dip = 0.2, step = 0.8 },
		{ t = 0.35, p = V(-0.94, -0.10, -1.14), d = V(-0.88, -0.36, -0.30), yaw = 38, lean = 15, side = -7, lunge = 0.56, dip = 0.22, step = 1 },
		{ t = 0.43, p = V(-1.12, -0.20, -0.62), d = V(-0.80, -0.34, 0.49), yaw = 42, lean = 14, side = -6, lunge = 0.52, dip = 0.22, step = 1 },
		{ t = 0.58, p = V(-1.06, -0.06, -0.52), d = V(-0.66, -0.08, 0.74), yaw = 35, lean = 10, side = -4, lunge = 0.36, dip = 0.18, step = 0.9 },
		{ t = 0.82, p = V(-0.05, -0.22, -1.22), d = V(-0.42, 0.36, -0.83), yaw = 8, lean = 5, side = 0, lunge = 0.1, dip = 0.1, step = 0 },
	}),
	sword_back = make("sword_back", BODY_GUARD, { hit = 0.262, back = 0.62, heard = 0.165 }, {
		{ t = 0.13, still = true, p = V(-0.72, 0.55, -0.74), d = V(-0.72, 0.42, 0.55), yaw = 38, lean = 2, side = -4, lunge = 0.1, dip = 0.14, step = 0.9 },
		{ t = 0.175, still = true, p = V(-0.75, 0.57, -0.68), d = V(-0.70, 0.42, 0.58), yaw = 40, lean = 1, side = -4, lunge = 0.08, dip = 0.14, step = 0.9 },
		{ t = 0.23, p = V(-0.16, 0.60, -1.34), d = V(-0.86, 0.20, -0.47), yaw = 20, lean = 4, side = -1, lunge = 0.2, dip = 0.14, step = 0.7 },
		{ t = 0.262, p = V(0.60, 0.62, -1.60), d = V(-0.26, 0.12, -0.96), yaw = 2, lean = 8, side = 2, lunge = 0.36, dip = 0.16, step = 0.6 },
		{ t = 0.295, p = V(1.20, 0.68, -1.46), d = V(0.50, 0.10, -0.86), yaw = -14, lean = 9, side = 4, lunge = 0.44, dip = 0.18, step = 0.5 },
		{ t = 0.342, p = V(1.70, 0.78, -0.88), d = V(0.91, 0.20, -0.36), yaw = -30, lean = 9, side = 6, lunge = 0.46, dip = 0.18, step = 0.4 },
		{ t = 0.43, p = V(1.88, 0.86, -0.24), d = V(0.80, 0.42, 0.43), yaw = -40, lean = 7, side = 6, lunge = 0.36, dip = 0.16, step = 0.3 },
		{ t = 0.58, p = V(1.74, 0.80, -0.12), d = V(0.60, 0.60, 0.53), yaw = -36, lean = 4, side = 4, lunge = 0.2, dip = 0.12, step = 0 },
		{ t = 0.82, p = V(1.16, 0.26, -0.92), d = V(0.26, 0.90, -0.35), yaw = -22, lean = 4, side = 1, lunge = 0.05, dip = 0.08, step = -0.5 },
	}),
	sword_crown = make("sword_crown", BODY_GUARD, { hit = 0.31, back = 0.66, heard = 0.215 }, {
		{ t = 0.16, still = true, p = V(0.62, 1.92, 0.10), d = V(-0.05, 0.38, 0.92), yaw = -14, lean = -10, side = 0, lunge = -0.18, dip = 0.06, step = -0.8 },
		{ t = 0.225, still = true, p = V(0.62, 1.98, 0.18), d = V(-0.06, 0.30, 0.95), yaw = -15, lean = -12, side = 0, lunge = -0.2, dip = 0.05, step = -0.8 },
		{ t = 0.277, p = V(0.58, 1.86, -0.95), d = V(0.02, 0.90, -0.43), yaw = -5, lean = 0, side = 0, lunge = 0.14, dip = 0.1, step = 0 },
		{ t = 0.31, p = V(0.44, 1.05, -1.80), d = V(0.02, 0.28, -0.96), yaw = 4, lean = 12, side = 0, lunge = 0.46, dip = 0.18, step = 0.6 },
		{ t = 0.345, p = V(0.30, 0.22, -1.74), d = V(0.0, -0.32, -0.95), yaw = 9, lean = 20, side = 0, lunge = 0.6, dip = 0.28, step = 1 },
		-- (the longest sword is 5.4: its point stops a finger over the ground)
		{ t = 0.405, p = V(0.18, -0.20, -1.42), d = V(-0.03, -0.43, -0.90), yaw = 11, lean = 25, side = 0, lunge = 0.62, dip = 0.36, step = 1 },
		{ t = 0.5, still = true, p = V(0.15, -0.24, -1.34), d = V(-0.04, -0.41, -0.91), yaw = 11, lean = 24, side = 0, lunge = 0.58, dip = 0.36, step = 1 },
		{ t = 0.64, p = V(0.18, -0.26, -1.30), d = V(-0.02, -0.36, -0.93), yaw = 8, lean = 17, side = 0, lunge = 0.42, dip = 0.26, step = 0.8 },
		{ t = 0.9, p = V(0.62, -0.10, -1.18), d = V(-0.08, 0.36, -0.93), e = V(-0.25, -0.68, -0.69), yaw = -6, lean = 7, side = 0, lunge = 0.1, dip = 0.12, step = -0.1 },
	}),
	sword_thrust = make("sword_thrust", BODY_GUARD, { hit = 0.255, back = 0.58, heard = 0.18 }, {
		{ t = 0.14, still = true, p = V(1.10, 0.04, 0.05), d = V(-0.14, 0.07, -0.99), e = V(-0.35, -0.9, 0), yaw = -50, lean = -3, side = 2, lunge = -0.24, dip = 0.18, step = -0.9 },
		{ t = 0.19, still = true, p = V(1.12, 0.04, 0.14), d = V(-0.14, 0.07, -0.99), e = V(-0.35, -0.9, 0), yaw = -53, lean = -4, side = 2, lunge = -0.27, dip = 0.18, step = -0.9 },
		{ t = 0.255, p = V(0.50, 0.60, -1.80), d = V(-0.03, 0.02, -1), e = V(-0.7, -0.7, 0), yaw = 14, lean = 13, side = -1, lunge = 0.62, dip = 0.24, step = 0.4 },
		{ t = 0.31, still = true, p = V(0.40, 0.64, -2.10), d = V(-0.02, 0.0, -1), e = V(-0.8, -0.6, 0), yaw = 26, lean = 17, side = -2, lunge = 0.95, dip = 0.32, step = 1 },
		{ t = 0.37, still = true, p = V(0.41, 0.63, -2.06), d = V(-0.02, 0.0, -1), e = V(-0.8, -0.6, 0), yaw = 25, lean = 17, side = -2, lunge = 0.93, dip = 0.32, step = 1 },
		{ t = 0.6, p = V(0.80, 0.14, -1.30), d = V(-0.10, 0.34, -0.93), e = V(-0.4, -0.85, -0.3), yaw = -2, lean = 6, side = 0, lunge = 0.24, dip = 0.14, step = 0.1 },
	}),
}

SwordMoves.EYE = EYE_MOVES
SwordMoves.BODY = BODY_MOVES

-- The chain, in order, and what may follow what.
SwordMoves.CHAIN = { "sword_fell", "sword_back", "sword_crown", "sword_thrust" }
-- from here on (seconds since the last cut began) the blade has gone home to the right: the backhand, which begins on the
-- left, is left out
local HOME_AGAIN = 0.86

--[[
	Which cut comes next: `last` is the one before (0: none), `since` the seconds since it began (at the pace the moves are
	written for), `chain` the cuts this weapon has.
]]
function SwordMoves.next(chain: { string }, last: number, since: number): number
	local n = #chain
	if last < 1 or last > n then
		return 1
	end
	local following = last % n + 1
	if chain[following] == "sword_back" and since > HOME_AGAIN then
		following = following % n + 1
	end
	return following
end

--==========================================================================
-- Holding it
--==========================================================================
type Hold = { p: Vector3, d: Vector3, x: Vector3, body: { [string]: number } }

local function hold(key: Key): Hold
	local d = unit(key.d, Vector3.yAxis)
	local body: { [string]: number } = {}
	for _, field in BODY_FIELDS do
		if key[field] ~= nil then
			body[field] = key[field]
		end
	end
	return { p = key.p, d = d, x = across(key.e, d, V(0, -1, 0)), body = body }
end

--[[
	What the body is about just now changes how the sword is carried, each by its share (0..1):
	  rest    nothing has happened for a while: the point goes down (seen from outside only)
	  duck    crouched
	  run     running: seen from outside the blade trails behind, in your own picture it sinks and points on ahead
	  shield  the shield is up: the sword is drawn back beside it, ready over the rim
	  wall    a wall is right before you: the point goes up and back (your own picture only)
]]
export type Mood = { [string]: number }

local EYE_HOLDS: { { name: string, hold: Hold } } = {
	{ name = "duck", hold = hold({ p = V(1.40, -1.66, -1.74), d = V(0.42, 0.46, -0.78), e = V(-0.45, -0.60, -0.66) }) },
	{ name = "run", hold = hold({ p = V(1.46, -1.82, -1.64), d = V(0.30, 0.42, -0.86), e = V(-0.35, -0.75, -0.55) }) },
	{ name = "shield", hold = hold({ p = V(1.72, -1.42, -1.64), d = V(0.10, 0.72, -0.69), e = V(-0.30, -0.65, -0.70) }) },
	{ name = "wall", hold = hold({ p = V(1.40, -1.62, -1.32), d = V(0.36, 0.90, 0.24), e = V(-0.55, 0.0, -0.83) }) },
}
local BODY_HOLDS: { { name: string, hold: Hold } } = {
	{ name = "rest", hold = hold({ p = V(1.02, -0.70, -0.42), d = V(0.14, -0.42, -0.90), e = V(-0.1, -0.9, 0.42), yaw = -5, lean = 1, side = 0, lunge = 0, dip = 0, step = 0 }) },
	{ name = "run", hold = hold({ p = V(1.10, -0.34, -0.14), d = V(0.22, 0.04, 0.97), e = V(0, -1, -0.05), yaw = -8, lean = 4, side = 0, lunge = 0, dip = 0, step = 0 }) },
	{ name = "shield", hold = hold({ p = V(1.14, 0.56, -0.40), d = V(-0.12, 0.52, -0.85), e = V(0, -0.85, -0.52), yaw = -20, lean = 5, side = 0, lunge = 0, dip = 0.12, step = -0.8 }) },
}
local EYE_HOLD, BODY_HOLD = hold(EYE_GUARD), hold(BODY_GUARD)

function SwordMoves.hand(): Hand
	return { p = EYE_HOLD.p, d = EYE_HOLD.d, x = EYE_HOLD.x, vp = Vector3.zero, vd = Vector3.zero, body = {} }
end

-- The guard at `now` seconds (it breathes), for the eyes or for the body, into `out`.
function SwordMoves.guard(eye: boolean, now: number, mood: Mood, out: Hand)
	local base = if eye then EYE_HOLD else BODY_HOLD
	local p, d, x = base.p, base.d, base.x
	for field, value in base.body do
		out.body[field] = value
	end
	local holds: { { name: string, hold: Hold } } = if eye then EYE_HOLDS else BODY_HOLDS
	for _, other in holds do
		local w = mood[other.name] or 0
		if w > 0 then
			p = p:Lerp(other.hold.p, w)
			d = unit(d:Lerp(other.hold.d, w), d)
			x = across(x:Lerp(other.hold.x, w), d, x)
			for field, value in other.hold.body do
				out.body[field] += (value - out.body[field]) * w
			end
		end
	end
	local breath = math.sin(now * 1.45)
	local slow = math.sin(now * 0.83 + 1)
	local much = if eye then 1 else 1.4
	p += V(0.007 * slow, 0.018 * breath, 0.006 * slow) * much
	d = unit(d + V(0.008 * slow, 0.012 * breath, 0) * much, d)
	out.p, out.d, out.x = p, d, across(x, d, V(0, -1, 0))
end

--==========================================================================
-- Making a cut
--==========================================================================
local function capped(v: Vector3, most: number): Vector3
	return if v.Magnitude > most then v.Unit * most else v
end

--[[
	A move begun by a hand that is wherever `from` is, with the speed it has: what is played (`sample`) from then on.
	A blade that is THROWN back (from stone) bounces: it goes back the way it came, whatever cut that was, with less than half the
	speed, and its first key is only half of what is written there.
]]
local BOUNCE = 0.4 -- of the speed it had
function SwordMoves.begin(move: Move, from: Hand): Run
	local run = table.clone(move)
	local vp, vd = capped(from.vp, 16), capped(from.vd, 9)
	local nextP: Vector3?, nextD: Vector3? = nil, nil
	if move.thrown then
		nextP = from.p:Lerp(move.p.value[2], 0.45) - vp * 0.02
		nextD = unit(from.d:Lerp(move.d.value[2], 0.4) - vd * 0.06, from.d)
		vp, vd = vp * -BOUNCE, vd * -BOUNCE
	end
	local function start(line: Line, value: any, speed: any, second: any?): Line
		local values, slope = table.clone(line.value), table.clone(line.slope)
		values[1], slope[1] = value, speed
		values[2] = if second ~= nil then second else values[2]
		if not move.still[2] then
			local h0, h1 = move.times[2] - move.times[1], move.times[3] - move.times[2]
			slope[2] = ((values[2] - values[1]) / h0 * h1 + (values[3] - values[2]) / h1 * h0) / (h0 + h1)
		end
		return { value = values, slope = slope }
	end
	run.p = start(move.p, from.p, vp, nextP)
	run.d = start(move.d, from.d, vd, nextD)
	run.x = table.clone(move.x)
	run.x[1] = from.x
	if move.thrown then
		-- (its keys would lead with the edge the way it is thrown: that turned the blade over in the hand in a hundredth of a second)
		for i = 2, #run.x - 1 do
			run.x[i] = carried(run.x[i - 1], run.d.value[i - 1], run.d.value[i])
		end
	end
	run.body = {}
	for field, line in move.body do
		run.body[field] = start(line, from.body[field] or line.value[1], 0)
	end
	return run
end

--[[
	Where the hand of `run` is at `t` seconds, into `out`; `guard` is where it would be if nothing were done (from
	`run.back` on the move gives way to it).
]]
function SwordMoves.sample(run: Run, t: number, guard: Hand, out: Hand)
	t = math.clamp(t, 0, run.length)
	local i, h, s = find(run.times, t)
	local p = along(run.p, i, h, s) :: Vector3
	local d = unit(along(run.d, i, h, s), Vector3.yAxis)
	-- the edge is turned from one key's to the next the short way round
	local a = SwordMoves.frame(Vector3.zero, run.d.value[i], run.x[i])
	local b = SwordMoves.frame(Vector3.zero, run.d.value[i + 1], run.x[i + 1])
	local x = across(a:Lerp(b, s * s * (3 - 2 * s)).XVector, d, run.x[i])
	for field, line in run.body do
		out.body[field] = along(line, i, h, s)
	end
	if t > run.back then
		local w = math.clamp((t - run.back) / (run.length - run.back), 0, 1)
		w = w * w * (3 - 2 * w)
		p = p:Lerp(guard.p, w)
		d = unit(d:Lerp(guard.d, w), guard.d)
		x = across(x:Lerp(guard.x, w), d, guard.x)
		for field in run.body do
			out.body[field] += ((guard.body[field] or 0) - out.body[field]) * w
		end
	end
	out.p, out.d, out.x = p, d, x
end

-- Remembers how fast a hand goes (`was` is where it was `dt` seconds ago), for the next cut to begin with.
function SwordMoves.pace(hand: Hand, wasP: Vector3, wasD: Vector3, dt: number)
	if dt > 1e-4 then
		hand.vp = (hand.p - wasP) / dt
		hand.vd = (hand.d - wasD) / dt
	end
end

--==========================================================================
-- Drawing it, striking a wall
--==========================================================================
--[[
	The sword is drawn: it leaves the right hip point downward, comes up behind and over, and falls into the guard. (No `hit`:
	nobody is struck by it.) And the blade meets stone: thrown back the way it came, the wrist taking it.
]]
EYE_MOVES.sword_draw = make("sword_draw", EYE_GUARD, { hit = 0, back = 0.42, heard = 0.04 }, {
	{ t = 0.1, p = V(1.70, -2.10, -0.80), d = V(0.38, 0.35, 0.86) },
	{ t = 0.24, p = V(1.86, -1.05, -1.18), d = V(0.42, 0.88, 0.20) },
	{ t = 0.38, p = V(1.42, -1.20, -1.62), d = V(0.10, 0.88, -0.46) },
})
BODY_MOVES.sword_draw = make("sword_draw", BODY_GUARD, { hit = 0, back = 0.42, heard = 0.04 }, {
	{ t = 0.1, p = V(1.18, -0.30, -0.10), d = V(0.10, -0.25, 0.96), yaw = -14, lean = 4, step = -0.2 },
	{ t = 0.24, p = V(1.30, 0.62, -0.30), d = V(0.34, 0.72, 0.60), yaw = -26, lean = 1, step = -0.5 },
	{ t = 0.38, p = V(1.00, 0.34, -1.00), d = V(0.04, 0.96, -0.26), yaw = -20, lean = 3, step = -0.7 },
})
EYE_MOVES.sword_stone = make("sword_stone", EYE_GUARD, { hit = 0, back = 0.2, heard = 0, thrown = true }, {
	{ t = 0.05, p = V(0.95, -0.72, -1.72), d = V(0.42, 0.50, -0.76) },
	{ t = 0.14, p = V(1.55, -0.95, -1.36), d = V(0.62, 0.74, -0.28) },
})
BODY_MOVES.sword_stone = make("sword_stone", BODY_GUARD, { hit = 0, back = 0.2, heard = 0, thrown = true }, {
	{ t = 0.05, p = V(0.72, 0.64, -1.38), d = V(0.34, 0.42, -0.84), yaw = 4, lean = 2 },
	{ t = 0.14, p = V(1.18, 0.62, -0.92), d = V(0.46, 0.80, -0.38), yaw = -20, lean = -3 },
})

--==========================================================================
-- What the picture does with it (your own eyes only)
--==========================================================================
--[[
	In a film the camera goes WITH a blow: back as it is wound up, after the edge as it falls, home behind it. Degrees and
	studs, small: the dot must stay on whoever is struck.
	  pitch  up (+)          yaw  to the left (+)          roll  the head over to the left (+)
	  up     studs up        ahead  studs forward
]]
local VIEW_FIELDS = { "pitch", "yaw", "roll", "up", "ahead" }
type Look = { times: { number }, line: { [string]: Line }, side: number }

local function look(side: number, keys: { Key }): Look
	local all: { Key } = { { t = 0 } }
	for _, key in keys do
		table.insert(all, key)
	end
	local times, still = {}, {}
	for i, key in all do
		times[i] = key.t
		still[i] = i == 1 or i == #all
	end
	local line: { [string]: Line } = {}
	for _, field in VIEW_FIELDS do
		local row: { number } = {}
		for i, key in all do
			row[i] = key[field] or 0
		end
		line[field] = { value = row, slope = slopes(times, row, still, 0) }
	end
	return { times = times, line = line, side = side }
end

local VIEW: { [string]: Look } = {
	sword_fell = look(1, {
		{ t = 0.16, pitch = 0.6, yaw = -1.0, roll = -1.0, up = 0.02, ahead = -0.05 },
		{ t = 0.33, pitch = -1.5, yaw = 1.9, roll = 2.6, up = -0.06, ahead = 0.13 },
		{ t = 0.5, pitch = -0.8, yaw = 1.0, roll = 1.4, up = -0.04, ahead = 0.06 },
		{ t = 0.92 },
	}),
	sword_back = look(-1, {
		{ t = 0.16, pitch = 0, yaw = 1.0, roll = 1.0, up = 0, ahead = -0.03 },
		{ t = 0.33, pitch = -0.6, yaw = -1.9, roll = -2.4, up = -0.03, ahead = 0.12 },
		{ t = 0.5, pitch = -0.3, yaw = -1.0, roll = -1.3, up = -0.02, ahead = 0.05 },
		{ t = 0.92 },
	}),
	sword_crown = look(0.3, {
		{ t = 0.2, pitch = 1.8, yaw = -0.3, roll = -0.4, up = 0.07, ahead = -0.08 },
		{ t = 0.37, pitch = -3.2, yaw = 0.4, roll = 0.9, up = -0.17, ahead = 0.16 },
		{ t = 0.52, pitch = -2.5, yaw = 0.3, roll = 0.6, up = -0.14, ahead = 0.12 },
		{ t = 1.0 },
	}),
	sword_thrust = look(0, {
		{ t = 0.17, pitch = 0.2, yaw = -1.0, roll = -0.7, up = -0.03, ahead = -0.12 },
		{ t = 0.3, pitch = -0.7, yaw = 0.8, roll = 0.6, up = -0.05, ahead = 0.24 },
		{ t = 0.42, pitch = -0.5, yaw = 0.5, roll = 0.4, up = -0.04, ahead = 0.2 },
		{ t = 0.88 },
	}),
	sword_stone = look(0, {
		{ t = 0.04, pitch = 0.9, yaw = -0.7, roll = -1.4, up = 0.02, ahead = -0.1 },
		{ t = 0.45 },
	}),
}

-- The picture of `name` at `t` seconds of it, into `out` (the five fields); false once it is over.
function SwordMoves.view(name: string, t: number, out: { [string]: number }): boolean
	local l = VIEW[name]
	if not l or t < 0 or t >= l.times[#l.times] then
		return false
	end
	local i, h, s = find(l.times, t)
	for _, field in VIEW_FIELDS do
		out[field] = along(l.line[field], i, h, s)
	end
	return true
end

-- Which way the edge goes across the picture: 1 to the left .. -1 to the right (0 straight ahead).
function SwordMoves.side(name: string): number
	local l = VIEW[name]
	return if l then l.side else 0
end

--[[
	The way the outer half of the blade goes at the moment of the blow, a unit vector in the space of the eyes (+X right, +Y up,
	-Z ahead): the scratch it leaves on a wall runs along it. Nil for a move that strikes nobody.
]]
function SwordMoves.stroke(name: string): Vector3?
	local move = EYE_MOVES[name]
	if not move or move.hit <= 0 then
		return nil
	end
	local p0, d0 = place(move, move.hit - 0.012)
	local p1, d1 = place(move, move.hit + 0.012)
	return unit((p1 + d1 * REACH * 0.7) - (p0 + d0 * REACH * 0.7), V(0, -1, 0))
end

-- Where a hand is before a sword is drawn.
SwordMoves.HIP_EYE = V(1.60, -2.70, -0.50)
SwordMoves.HIP_BODY = V(1.10, -0.60, 0.02)
SwordMoves.HIP_LOOK = V(0.05, -0.45, 0.89) -- (the point of the longest sword just clears the ground)

return SwordMoves
