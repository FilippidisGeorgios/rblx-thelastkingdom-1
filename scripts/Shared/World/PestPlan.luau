--!strict
--[[
	PestPlan
	The ground plan of the Pest House as a thing one can ask, and nothing else (no Instances, no services): may a body stand here, may
	it go straight from here to there, what is the way round the beds and the shelves and round every ring of light, where is the dark
	when a light comes. Everything comes from the lists in `configs/PestHouse` (rooms, doors, things): the builder sets the same things
	down, so what is free here is free in the house (tools/luau/checks/pesthouse_house.js compares the two).

	A PLAN IS MADE FOR A BODY: `new(H, 1.2, { shut = { wash = true } })` is hers (she needs so much room, and the washing room is shut to
	her); the check walks its players on another one.

	HOW IT IS KEPT. Two maps of half a stud, a bit for each place: `free`, where the middle of that body may be, and `open`, where nothing
	stands that is higher than the eyes. The ways are looked for on a coarser net of two studs and then pulled straight.

	A RING is { at, r }: nobody who is planned here goes into one. Whoever finds himself in one (the light came to him) may only go outward.

	Location: ReplicatedStorage.Shared.World.PestPlan (pure; Server/Domain/NurseBrain, scripts/Tests/PestHouse.spec, the check).
]]

export type Ring = { at: Vector3, r: number }
export type Rect = { id: string, X0: number, X1: number, Z0: number, Z1: number }
export type Options = { shut: { [string]: boolean }?, more: { Rect }? }

local PestPlan = {}
PestPlan.__index = PestPlan

local FINE = 0.5 -- the maps
local NET = 2 -- the net of the ways
local EYES = 6 -- what is so high hides somebody
local MARGIN = 0.15 -- the ways keep so far off a ring

export type Plan = typeof(setmetatable(
	{} :: {
		radius: number,
		x0: number,
		z0: number,
		cols: number, -- of the maps
		rows: number,
		wide: number, -- of the net
		deep: number,
		floor: number,
		rects: { Rect },
		_free: { number },
		_open: { number },
		_links: { number }, -- the net: which of its eight neighbours one can go straight to (-1: not asked yet)
		_mark: { number },
		_cost: { number },
		_from: { number },
		_done: { number },
		_turn: number,
	},
	PestPlan
))

--==========================================================================
-- The maps: thirty-two places in a number
--==========================================================================
local function has(map: { number }, i: number): boolean
	return bit32.btest(map[i // 32 + 1], bit32.lshift(1, i % 32))
end

local function put(map: { number }, i: number, on: boolean)
	local word = i // 32 + 1
	local bit = bit32.lshift(1, i % 32)
	map[word] = if on then bit32.bor(map[word], bit) else bit32.band(map[word], bit32.bnot(bit))
end

-- how far (x, z) is from a rectangle turned by `turn` degrees; 0 inside it
local function away(x: number, z: number, s: any): number
	local dx, dz = x - s.x, z - s.z
	if s.turn then
		local a = math.rad(s.turn)
		local c, n = math.cos(a), math.sin(a)
		dx, dz = dx * c - dz * n, dx * n + dz * c
	end
	local ox, oz = math.max(math.abs(dx) - s.w / 2, 0), math.max(math.abs(dz) - s.d / 2, 0)
	return math.sqrt(ox * ox + oz * oz)
end

function PestPlan.new(H: any, radius: number, options: Options?): Plan
	local shut: { [string]: boolean } = (options and options.shut) or {}
	local rects: { Rect } = {}
	local known: { [string]: boolean } = {}
	for _, list in { H.Rooms, (options and options.more) or {} } do
		for _, r in list :: { Rect } do
			if not shut[r.id] then
				table.insert(rects, r)
				known[r.id] = true
			end
		end
	end

	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, r in rects do
		x0, x1 = math.min(x0, r.X0 - 3), math.max(x1, r.X1 + 3)
		z0, z1 = math.min(z0, r.Z0 - 3), math.max(z1, r.Z1 + 3)
	end
	local cols, rows = math.ceil((x1 - x0) / FINE), math.ceil((z1 - z0) / FINE)
	local words = math.ceil(cols * rows / 32) + 1

	local self = setmetatable({
		radius = radius,
		x0 = x0,
		z0 = z0,
		cols = cols,
		rows = rows,
		wide = math.floor((x1 - x0) / NET),
		deep = math.floor((z1 - z0) / NET),
		floor = H.Floor,
		rects = rects,
		_free = table.create(words, 0),
		_open = table.create(words, 0),
		_links = {},
		_mark = {},
		_cost = {},
		_from = {},
		_done = {},
		_turn = 0,
	}, PestPlan) :: Plan

	local function fill(map: { number }, ax: number, bx: number, az: number, bz: number)
		for row = math.max(math.ceil((az - z0) / FINE - 0.5), 0), math.min(math.floor((bz - z0) / FINE - 0.5), rows - 1) do
			for col = math.max(math.ceil((ax - x0) / FINE - 0.5), 0), math.min(math.floor((bx - x0) / FINE - 0.5), cols - 1) do
				put(map, row * cols + col, true)
			end
		end
	end
	-- the rooms, the doors between two of them, and the wide gap where two rooms are one
	for _, r in rects do
		fill(self._free, r.X0 + radius, r.X1 - radius, r.Z0 + radius, r.Z1 - radius)
		fill(self._open, r.X0, r.X1, r.Z0, r.Z1)
	end
	local function way(x: number, z: number, along: string, wide: number, deep: number)
		local across = wide / 2 - radius
		local through = deep / 2 + radius + FINE
		if along == "x" then
			fill(self._free, x - across, x + across, z - through, z + through)
			fill(self._open, x - wide / 2, x + wide / 2, z - deep / 2 - FINE, z + deep / 2 + FINE)
		else
			fill(self._free, x - through, x + through, z - across, z + across)
			fill(self._open, x - deep / 2 - FINE, x + deep / 2 + FINE, z - wide / 2, z + wide / 2)
		end
	end
	for _, d in H.Doors do
		if known[d.from] and known[d.to] then
			way(d.x, d.z, d.along, H.Door.Wide, d.deep)
		end
	end
	for _, g in H.Gaps or {} do
		if known[g.from] and known[g.to] then
			way(g.x, g.z, g.along, g.wide, g.deep)
		end
	end
	-- and what stands in them
	for _, s in H.Solids do
		local reach = math.sqrt(s.w * s.w + s.d * s.d) / 2 + radius + FINE
		for row = math.max(math.floor((s.z - reach - z0) / FINE), 0), math.min(math.ceil((s.z + reach - z0) / FINE), rows - 1) do
			for col = math.max(math.floor((s.x - reach - x0) / FINE), 0), math.min(math.ceil((s.x + reach - x0) / FINE), cols - 1) do
				local far = away(x0 + (col + 0.5) * FINE, z0 + (row + 0.5) * FINE, s)
				if far < radius then
					put(self._free, row * cols + col, false)
				end
				if far <= FINE / 2 and s.high >= EYES and s.what ~= "post" then
					put(self._open, row * cols + col, false)
				end
			end
		end
	end
	return self
end

--==========================================================================
-- Asked of one place, or of a straight line
--==========================================================================
local function at(self: Plan, map: { number }, x: number, z: number): boolean
	local col, row = math.floor((x - self.x0) / FINE), math.floor((z - self.z0) / FINE)
	if col < 0 or row < 0 or col >= self.cols or row >= self.rows then
		return false
	end
	return has(map, row * self.cols + col)
end

local function line(self: Plan, map: { number }, ax: number, az: number, bx: number, bz: number): boolean
	local dx, dz = bx - ax, bz - az
	local steps = math.max(math.ceil(math.sqrt(dx * dx + dz * dz) / (FINE * 0.8)), 1)
	for i = 0, steps do
		local t = i / steps
		if not at(self, map, ax + dx * t, az + dz * t) then
			return false
		end
	end
	return true
end

-- May the body stand with its middle here?
function PestPlan.isFree(self: Plan, x: number, z: number): boolean
	return at(self, self._free, x, z)
end

-- May it go straight from one place to the other?
function PestPlan.isClear(self: Plan, ax: number, az: number, bx: number, bz: number): boolean
	return line(self, self._free, ax, az, bx, bz)
end

-- Does somebody who stands at the one see somebody who stands at the other? (walls, sheets, shelves; not the dark)
function PestPlan.sees(self: Plan, ax: number, az: number, bx: number, bz: number): boolean
	return line(self, self._open, ax, az, bx, bz)
end

-- The room a place is in; nil: in a wall, or in a room that is shut to this body.
function PestPlan.roomAt(self: Plan, x: number, z: number): string?
	for _, r in self.rects do
		if x >= r.X0 and x <= r.X1 and z >= r.Z0 and z <= r.Z1 then
			return r.id
		end
	end
	return nil
end

-- The nearest place where the body may stand, no farther than `most`.
function PestPlan.near(self: Plan, x: number, z: number, most: number?): Vector3?
	if self:isFree(x, z) then
		return Vector3.new(x, self.floor, z)
	end
	local limit = most or 8
	local r = FINE
	while r <= limit do
		local turns = math.max(8, math.ceil(r * 8))
		for i = 0, turns - 1 do
			local a = i / turns * math.pi * 2
			local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
			if self:isFree(px, pz) then
				return Vector3.new(px, self.floor, pz)
			end
		end
		r += FINE
	end
	return nil
end

-- Whether a place is in a ring (`more`: a little wider than it is).
function PestPlan.inRing(x: number, z: number, rings: { Ring }, more: number?): boolean
	for _, ring in rings do
		local dx, dz = x - ring.at.X, z - ring.at.Z
		local r = ring.r + (more or 0)
		if dx * dx + dz * dz < r * r then
			return true
		end
	end
	return false
end

-- Whether the straight way from one place to another goes through no ring.
function PestPlan.misses(ax: number, az: number, bx: number, bz: number, rings: { Ring }, more: number?): boolean
	local dx, dz = bx - ax, bz - az
	local long = dx * dx + dz * dz
	for _, ring in rings do
		local t = if long > 0 then math.clamp(((ring.at.X - ax) * dx + (ring.at.Z - az) * dz) / long, 0, 1) else 0
		local ox, oz = ax + dx * t - ring.at.X, az + dz * t - ring.at.Z
		local r = ring.r + (more or 0)
		if ox * ox + oz * oz < r * r then
			return false
		end
	end
	return true
end

--==========================================================================
-- The net of the ways
--==========================================================================
local STEPS = { { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 } }
local LONG = { 1, math.sqrt(2), 1, math.sqrt(2), 1, math.sqrt(2), 1, math.sqrt(2) }

local function placeOf(self: Plan, node: number): (number, number)
	local n = node - 1
	return self.x0 + (n % self.wide + 0.5) * NET, self.z0 + (n // self.wide + 0.5) * NET
end

local function linksOf(self: Plan, node: number): number
	local known = self._links[node]
	if known then
		return known
	end
	local x, z = placeOf(self, node)
	local mask = 0
	if self:isFree(x, z) then
		local col, row = (node - 1) % self.wide, (node - 1) // self.wide
		for i, step in STEPS do
			local c, r = col + step[1], row + step[2]
			if c >= 0 and r >= 0 and c < self.wide and r < self.deep and self:isClear(x, z, x + step[1] * NET, z + step[2] * NET) then
				mask = bit32.bor(mask, bit32.lshift(1, i - 1))
			end
		end
	end
	self._links[node] = mask
	return mask
end

--[[
	The knot of the net one gets on at from a place: the nearest that can be reached straight (`sides`: and is on a side). In a gap between two
	sheets that no knot lies in, the nearest is some way along it: so first close by, and only then farther off.
]]
local REACHES = { 3, 10 }
local function knotAt(self: Plan, x_: number, z_: number, sides: { number }?): number?
	local x, z = x_, z_
	if not self:isFree(x, z) then
		-- (a straight way may graze the corner of a thing: whoever stands there stands a hair inside it)
		local by = self:near(x, z, 1.5)
		if by then
			x, z = by.X, by.Z
		end
	end
	local col, row = math.floor((x - self.x0) / NET), math.floor((z - self.z0) / NET)
	for _, reach in REACHES do
		local best: number?, bestFar = nil, math.huge
		for r = math.max(row - reach, 0), math.min(row + reach, self.deep - 1) do
			for c = math.max(col - reach, 0), math.min(col + reach, self.wide - 1) do
				local node = r * self.wide + c + 1
				local px, pz = placeOf(self, node)
				local far = (px - x) ^ 2 + (pz - z) ^ 2
				if far < bestFar and (if sides then sides[node] else linksOf(self, node)) ~= 0 and self:isClear(x, z, px, pz) then
					best, bestFar = node, far
				end
			end
		end
		if best then
			return best
		end
	end
	return nil
end

-- a way straightened: from each corner to the farthest that can be reached without a wall and without a ring
local function straight(self: Plan, points: { Vector3 }, rings: { Ring }): { Vector3 }
	local out: { Vector3 } = {}
	local i = 1
	while i < #points do
		local a = points[i]
		local next_ = i + 1
		for j = math.min(#points, i + 24), i + 2, -1 do
			local b = points[j]
			if self:isClear(a.X, a.Z, b.X, b.Z) and PestPlan.misses(a.X, a.Z, b.X, b.Z, rings, MARGIN) then
				next_ = j
				break
			end
		end
		table.insert(out, points[next_])
		i = next_
	end
	return out
end

--[[
	The way from one place to another: the corners to go to, the last of them the goal (or as near to it as the net comes). Nil: there is
	none that keeps out of the rings.
]]
function PestPlan.way(self: Plan, ax: number, az: number, bx: number, bz: number, rings: { Ring }?): { Vector3 }?
	local lights = rings or {}
	if self:isClear(ax, az, bx, bz) and PestPlan.misses(ax, az, bx, bz, lights, MARGIN) then
		return { Vector3.new(bx, self.floor, bz) }
	end
	local first, last = knotAt(self, ax, az), knotAt(self, bx, bz)
	if not first or not last then
		return nil
	end
	local gx, gz = placeOf(self, last)
	if PestPlan.inRing(gx, gz, lights, MARGIN) then
		return nil
	end

	self._turn += 1
	local turn, mark, cost, from, done = self._turn, self._mark, self._cost, self._from, self._done
	-- a heap of { how long it will be, which knot }
	local keys: { number }, nodes: { number }, size = {}, {}, 0
	local function push(node: number, key: number)
		size += 1
		local i = size
		while i > 1 do
			local up = i // 2
			if keys[up] <= key then
				break
			end
			keys[i], nodes[i] = keys[up], nodes[up]
			i = up
		end
		keys[i], nodes[i] = key, node
	end
	local function pop(): number
		local top = nodes[1]
		local key, node = keys[size], nodes[size]
		size -= 1
		local i = 1
		while true do
			local down = i * 2
			if down > size then
				break
			end
			if down < size and keys[down + 1] < keys[down] then
				down += 1
			end
			if keys[down] >= key then
				break
			end
			keys[i], nodes[i] = keys[down], nodes[down]
			i = down
		end
		if size > 0 then
			keys[i], nodes[i] = key, node
		end
		return top
	end

	mark[first], cost[first], from[first] = turn, 0, 0
	push(first, 0)
	while size > 0 do
		local node = pop()
		if done[node] == turn then
			continue
		end
		done[node] = turn
		if node == last then
			break
		end
		local x, z = placeOf(self, node)
		local links = linksOf(self, node)
		local col, row = (node - 1) % self.wide, (node - 1) // self.wide
		for i, step in STEPS do
			if bit32.btest(links, bit32.lshift(1, i - 1)) then
				local nx, nz = x + step[1] * NET, z + step[2] * NET
				-- (into a ring nobody goes; whoever stands in one may go outward)
				local shut = false
				for _, ring in lights do
					local r = ring.r + MARGIN
					local there = (nx - ring.at.X) ^ 2 + (nz - ring.at.Z) ^ 2
					if there < r * r and there <= (x - ring.at.X) ^ 2 + (z - ring.at.Z) ^ 2 then
						shut = true
						break
					end
				end
				if not shut then
					local to = (row + step[2]) * self.wide + col + step[1] + 1
					local g = cost[node] + LONG[i] * NET
					if mark[to] ~= turn or g < cost[to] - 1e-6 then
						mark[to], cost[to], from[to] = turn, g, node
						push(to, g + math.sqrt((nx - gx) ^ 2 + (nz - gz) ^ 2))
					end
				end
			end
		end
	end
	if done[last] ~= turn then
		return nil
	end

	local back: { Vector3 } = {}
	local node = last
	while node ~= 0 do
		local x, z = placeOf(self, node)
		table.insert(back, Vector3.new(x, self.floor, z))
		node = from[node]
	end
	local points: { Vector3 } = { Vector3.new(ax, self.floor, az) }
	for i = #back, 1, -1 do
		table.insert(points, back[i])
	end
	if self:isFree(bx, bz) then
		table.insert(points, Vector3.new(bx, self.floor, bz))
	end
	return straight(self, points, lights)
end

--[[
	How far every knot of the net is from one place, by the way round everything (`rings`: and round these): made once (some ten thousandths of what a frame has for each
	knot, so when nothing else goes on), asked as often as one likes (`along`).
]]
export type Field = { number }

function PestPlan.field(self: Plan, x: number, z: number, rings: { Ring }?): Field
	local lights = rings or {}
	local far: Field = table.create(self.wide * self.deep, math.huge)
	local first = knotAt(self, x, z)
	if not first then
		return far
	end
	local px, pz = placeOf(self, first)
	far[first] = math.sqrt((px - x) ^ 2 + (pz - z) ^ 2)
	local queue: { number }, waiting: { [number]: boolean } = { first }, { [first] = true }
	local head = 1
	while head <= #queue do
		local node = queue[head]
		head += 1
		waiting[node] = false
		local links = linksOf(self, node)
		local col, row = (node - 1) % self.wide, (node - 1) // self.wide
		for i, step in STEPS do
			if bit32.btest(links, bit32.lshift(1, i - 1)) then
				local to = (row + step[2]) * self.wide + col + step[1] + 1
				local g = far[node] + LONG[i] * NET
				if g < far[to] - 1e-6 then
					if #lights > 0 then
						local tx, tz = placeOf(self, to)
						if PestPlan.inRing(tx, tz, lights, MARGIN) then
							continue
						end
					end
					far[to] = g
					if not waiting[to] then
						waiting[to] = true
						table.insert(queue, to)
					end
				end
			end
		end
	end
	return far
end

-- How far (x, z) is from the place that `field` was made for. Without an end where there is no way.
function PestPlan.along(self: Plan, field: Field, x: number, z: number): number
	local node = knotAt(self, x, z)
	if not node then
		return math.huge
	end
	local px, pz = placeOf(self, node)
	return field[node] + math.sqrt((px - x) ^ 2 + (pz - z) ^ 2)
end

--[[
	THE SIDES. Lights that stay (the fever fires) shut doorways for ever: two places may be free and near, and there is no way from one to the
	other any more that keeps out of the rings. Every knot of the net gets the number of the side it is on (0: in a ring, or nobody can
	stand there); made when a light is lit, asked as often as one likes (`sideOf`).
]]
export type Sides = { number }

function PestPlan.sides(self: Plan, rings: { Ring }): Sides
	local knots = self.wide * self.deep
	local sides: Sides = table.create(knots, 0)
	local count = 0
	local queue: { number } = {}
	for first = 1, knots do
		local fx, fz = placeOf(self, first)
		if sides[first] ~= 0 or linksOf(self, first) == 0 or PestPlan.inRing(fx, fz, rings, MARGIN) then
			continue
		end
		count += 1
		sides[first] = count
		table.clear(queue)
		queue[1] = first
		local head = 1
		while head <= #queue do
			local node = queue[head]
			head += 1
			local links = linksOf(self, node)
			local col, row = (node - 1) % self.wide, (node - 1) // self.wide
			for i, step in STEPS do
				if bit32.btest(links, bit32.lshift(1, i - 1)) then
					local to = (row + step[2]) * self.wide + col + step[1] + 1
					if sides[to] == 0 then
						local x, z = placeOf(self, to)
						if not PestPlan.inRing(x, z, rings, MARGIN) then
							sides[to] = count
							table.insert(queue, to)
						end
					end
				end
			end
		end
	end
	return sides
end

-- On which side (x, z) is: that of the nearest knot out of the light that can be reached straight from there. 0: on none.
function PestPlan.sideOf(self: Plan, sides: Sides, x: number, z: number): number
	local node = knotAt(self, x, z, sides)
	return if node then sides[node] else 0
end

-- How long a way is, from where it begins.
function PestPlan.long(from: Vector3, way: { Vector3 }): number
	local sum, last = 0, from
	for _, p in way do
		sum += (Vector3.new(p.X, 0, p.Z) - Vector3.new(last.X, 0, last.Z)).Magnitude
		last = p
	end
	return sum
end

--[[
	A light comes: of all places she can get to from here without going through a ring, on a way no longer than `reach`, the one that lies
	farthest out in the dark. Returns it, and how far it is from the edge of the nearest ring. Nil: there is no way out at all.
]]
function PestPlan.flee(self: Plan, x: number, z: number, rings: { Ring }, reach: number): (Vector3?, number)
	local function dark(px: number, pz: number): number
		local least = math.huge
		for _, ring in rings do
			least = math.min(least, math.sqrt((px - ring.at.X) ^ 2 + (pz - ring.at.Z) ^ 2) - ring.r)
		end
		return least
	end
	local first = knotAt(self, x, z)
	if not first then
		return nil, 0
	end
	self._turn += 1
	local turn, mark, cost = self._turn, self._mark, self._cost
	local queue: { number } = { first }
	mark[first], cost[first] = turn, 0
	local best: Vector3?, bestScore, bestDark = nil, -math.huge, -math.huge
	local head = 1
	while head <= #queue do
		local node = queue[head]
		head += 1
		local px, pz = placeOf(self, node)
		local out = dark(px, pz)
		-- (what lies two studs farther out is worth a way one stud longer)
		local score = math.min(out, 26) - cost[node] * 0.45
		if out > 0 and score > bestScore then
			best, bestScore, bestDark = Vector3.new(px, self.floor, pz), score, out
		end
		if cost[node] >= reach then
			continue
		end
		local links = linksOf(self, node)
		local col, row = (node - 1) % self.wide, (node - 1) // self.wide
		for i, step in STEPS do
			if bit32.btest(links, bit32.lshift(1, i - 1)) then
				local to = (row + step[2]) * self.wide + col + step[1] + 1
				if mark[to] ~= turn then
					local nx, nz = px + step[1] * NET, pz + step[2] * NET
					local shut = false
					for _, ring in rings do
						local there = (nx - ring.at.X) ^ 2 + (nz - ring.at.Z) ^ 2
						if there < ring.r * ring.r and there <= (px - ring.at.X) ^ 2 + (pz - ring.at.Z) ^ 2 then
							shut = true
							break
						end
					end
					if not shut then
						mark[to], cost[to] = turn, cost[node] + LONG[i] * NET
						table.insert(queue, to)
					end
				end
			end
		end
	end
	return best, bestDark
end

return PestPlan
