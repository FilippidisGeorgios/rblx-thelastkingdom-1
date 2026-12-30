--!strict
--[[
	YardWays
	The ways over open ground round what stands on it: a grid of square cells, each free or not, and the shortest way between
	two points of it, pulled straight. Pure: whether a cell is free is asked once of a function (`blocked`), when the grid is
	made.

	For the Drowned One on land (Server/World/Trial/Drowned): when the water is gone it runs on its hands round houses, wagons
	and walls after somebody who runs too. PathfindingService answers in tenths of a second, for a body that walks on two legs
	and knows nothing of a pool; this answers in the same frame, and can be tried without Studio.

	    ways = YardWays.new({ X0, X1, Z0, Z1 }, cell, blocked)
	    ways:way(from, to)      the points to go by (the last is `to`, or the nearest free place to it), nil if there is no way
	    ways:clear(from, to)    is the straight line between them free

	Place: both places (pure; Server/Domain).
]]

local YardWays = {}
YardWays.__index = YardWays

export type Box = { X0: number, X1: number, Z0: number, Z1: number }
export type Ways = typeof(setmetatable({} :: { box: Box, cell: number, cols: number, rows: number, free: { boolean } }, YardWays))

function YardWays.new(box: Box, cell: number, blocked: (x: number, z: number) -> boolean): Ways
	local cols = math.max(1, math.floor((box.X1 - box.X0) / cell))
	local rows = math.max(1, math.floor((box.Z1 - box.Z0) / cell))
	local free: { boolean } = table.create(cols * rows, false)
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			free[r * cols + c + 1] = not blocked(box.X0 + (c + 0.5) * cell, box.Z0 + (r + 0.5) * cell)
		end
	end
	return setmetatable({ box = box, cell = cell, cols = cols, rows = rows, free = free }, YardWays)
end

local function cellOf(self: Ways, x: number, z: number): (number, number)
	return math.clamp(math.floor((x - self.box.X0) / self.cell), 0, self.cols - 1), math.clamp(math.floor((z - self.box.Z0) / self.cell), 0, self.rows - 1)
end

function YardWays.isFree(self: Ways, x: number, z: number): boolean
	if x < self.box.X0 or x > self.box.X1 or z < self.box.Z0 or z > self.box.Z1 then
		return false
	end
	local c, r = cellOf(self, x, z)
	return self.free[r * self.cols + c + 1]
end

-- The free cell nearest to c, r (itself, if it is free), at most `reach` cells away.
local function nearestFree(self: Ways, c: number, r: number, reach: number): number?
	for ring = 0, reach do
		local best: number?, bestFar = nil, math.huge
		for dr = -ring, ring do
			for dc = -ring, ring do
				if math.max(math.abs(dr), math.abs(dc)) == ring then
					local cc, rr = c + dc, r + dr
					if cc >= 0 and cc < self.cols and rr >= 0 and rr < self.rows then
						local i = rr * self.cols + cc + 1
						local far = dr * dr + dc * dc
						if self.free[i] and far < bestFar then
							best, bestFar = i, far
						end
					end
				end
			end
		end
		if best then
			return best
		end
	end
	return nil
end

-- Is the straight line between the two free? (Asked every third of a cell, and a little to both sides of it.)
function YardWays.clear(self: Ways, from: Vector3, to: Vector3): boolean
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local long = flat.Magnitude
	if long < 0.01 then
		return true
	end
	local side = Vector3.new(-flat.Z, 0, flat.X) / long * self.cell * 0.3
	for step = 0, math.ceil(long / (self.cell / 3)) do
		local p = from + flat * math.min(1, step * (self.cell / 3) / long)
		if not (self:isFree(p.X + side.X, p.Z + side.Z) and self:isFree(p.X - side.X, p.Z - side.Z)) then
			return false
		end
	end
	return true
end

local STEPS = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.4142 }, { 1, -1, 1.4142 }, { -1, 1, 1.4142 }, { -1, -1, 1.4142 } }

--[[
	The way from `from` to `to`, as points to go by. A small Dijkstra with buckets (a cell is 1 or 1.41 from its neighbours),
	from the goal outward, and it stops at the start: a yard of 5,000 cells costs about a thousandth of a second. A corner is
	never cut: a slanting step needs both cells beside it.
]]
function YardWays.way(self: Ways, from: Vector3, to: Vector3): { Vector3 }?
	if self:clear(from, to) then
		return { to }
	end
	local cols, rows, free = self.cols, self.rows, self.free
	local c0, r0 = cellOf(self, from.X, from.Z)
	local c1, r1 = cellOf(self, to.X, to.Z)
	local start = nearestFree(self, c0, r0, 3)
	local goal = nearestFree(self, c1, r1, 6)
	if not (start and goal) then
		return nil
	end
	local cost: { number } = table.create(cols * rows, math.huge)
	local back: { number } = table.create(cols * rows, 0)
	-- buckets half a cell wide: near enough to the shortest, and no heap
	local buckets: { { number } } = { { goal } }
	cost[goal] = 0
	local b, last = 1, 1
	local reached = false
	while b <= last and not reached do
		local list = buckets[b]
		local i = 1
		while list and i <= #list do
			local at = list[i]
			i += 1
			local here = cost[at]
			if math.floor(here * 2) + 1 < b then
				continue -- (it has been reached by a shorter way since)
			end
			if at == start then
				reached = true
				break
			end
			local r = (at - 1) // cols
			local c = at - 1 - r * cols
			for _, step in STEPS do
				local cc, rr = c + step[1], r + step[2]
				if cc >= 0 and cc < cols and rr >= 0 and rr < rows then
					local n = rr * cols + cc + 1
					if free[n] and (step[1] == 0 or step[2] == 0 or (free[r * cols + cc + 1] and free[rr * cols + c + 1])) then
						local total = here + step[3]
						if total < cost[n] - 1e-6 then
							cost[n], back[n] = total, at
							local k = math.floor(total * 2) + 1
							while last < k do
								last += 1
								buckets[last] = buckets[last] or {}
							end
							table.insert(buckets[k], n)
						end
					end
				end
			end
		end
		b += 1
	end
	if not reached then
		return nil
	end

	local function centre(i: number): Vector3
		local r = (i - 1) // cols
		return Vector3.new(self.box.X0 + (i - 1 - r * cols + 0.5) * self.cell, to.Y, self.box.Z0 + (r + 0.5) * self.cell)
	end
	local cells: { Vector3 } = {}
	local at = start
	while at ~= goal do
		table.insert(cells, centre(at))
		at = back[at]
	end
	table.insert(cells, centre(goal))
	if free[r1 * cols + c1 + 1] then
		cells[#cells] = to
	end

	-- pulled straight: from each point on to the farthest that can be gone to in one line
	local out: { Vector3 } = {}
	local here = Vector3.new(from.X, to.Y, from.Z)
	local i = 1
	while i <= #cells do
		local far = i
		for j = math.min(#cells, i + 24), i + 1, -1 do
			if self:clear(here, cells[j]) then
				far = j
				break
			end
		end
		table.insert(out, cells[far])
		here = cells[far]
		i = far + 1
	end
	return out
end

return YardWays
