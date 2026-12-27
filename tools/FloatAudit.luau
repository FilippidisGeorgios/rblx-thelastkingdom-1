--!nonstrict
--[[
	FloatAudit — finds what hangs in the air (EDIT MODE, loaded from the sync bundle).

	THE PROBLEM (developer, 2026-12-27): "in the inner area many things, a cart and the like, are in the air".

	HOW. Every visible part of a folder is joined to the parts its box touches (grown by `reach`). Whatever is joined, by however
	many steps, to the ground, a wall or the terrain stands. What is left over floats: it is reported as heaps of parts that
	hold on to one another and to nothing else.

	  FloatAudit.scan(folder, opts) -> { { names, count, centre, size, below } }   `below`: studs of air under it
	  opts: reach (0.12), skip ({ [name]: true } left out on purpose: flames, ropes ...)

	The boxes of meshes are larger than the meshes: a mesh that only almost touches passes. It finds what is plainly in the air.
]]

local Workspace = game:GetService("Workspace")

local FloatAudit = {}

local CELL = 12

-- the world box round a turned part (half sizes)
local function half(p: BasePart): Vector3
	local cf, s = p.CFrame, p.Size / 2
	return Vector3.new(
		math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
		math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z,
		math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
	)
end

-- Do two turned boxes touch, each grown by `reach`? (Separating axes. Workspace's own query is no use here: it does not
-- see a part whose CanQuery is off, and that is most of the dressing.)
local function touch(p: BasePart, q: BasePart, reach: number): boolean
	local a, b = p.CFrame, q.CFrame
	local d = b.Position - a.Position
	local pa, sa = { a.RightVector, a.UpVector, a.LookVector }, { p.Size.X / 2 + reach, p.Size.Y / 2 + reach, p.Size.Z / 2 + reach }
	local pb, sb = { b.RightVector, b.UpVector, b.LookVector }, { q.Size.X / 2 + reach, q.Size.Y / 2 + reach, q.Size.Z / 2 + reach }
	local function apart(n: Vector3): boolean
		local r = 0
		for k = 1, 3 do
			r += sa[k] * math.abs(pa[k]:Dot(n)) + sb[k] * math.abs(pb[k]:Dot(n))
		end
		return math.abs(d:Dot(n)) > r
	end
	for k = 1, 3 do
		if apart(pa[k]) or apart(pb[k]) then
			return false
		end
	end
	for i = 1, 3 do
		for j = 1, 3 do
			local n = pa[i]:Cross(pb[j])
			if n.Magnitude > 0.01 and apart(n.Unit) then
				return false
			end
		end
	end
	return true
end

function FloatAudit.scan(root: Instance, opts: { [string]: any }?)
	opts = opts or {}
	local reach = opts.reach or 0.12
	local skip = opts.skip or {}
	local parts: { BasePart } = {}
	local index: { [BasePart]: number } = {}
	local lowest, highest = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and not d:IsA("Terrain") and d.Transparency < 0.95 and not skip[d.Name] then
			table.insert(parts, d)
			index[d] = #parts
			local h = half(d)
			lowest, highest = lowest:Min(d.Position - h), highest:Max(d.Position + h)
		end
	end
	-- everything there is round about, in boxes of CELL studs (what is very large is kept apart and asked every time)
	local cells: { [string]: { BasePart } } = {}
	local large: { BasePart } = {}
	local n = 0
	for _, q in Workspace:GetDescendants() do
		if q:IsA("BasePart") and not q:IsA("Terrain") and (index[q] or (q.Transparency < 0.95 and not skip[q.Name])) then
			local h = half(q)
			local lo, hi = q.Position - h, q.Position + h
			if lo.X < highest.X + 2 and hi.X > lowest.X - 2 and lo.Y < highest.Y + 2 and hi.Y > lowest.Y - 2 and lo.Z < highest.Z + 2 and hi.Z > lowest.Z - 2 then
				if math.max(h.X, h.Y, h.Z) > CELL * 4 then
					table.insert(large, q)
				else
					for x = math.floor((lo.X - reach) / CELL), math.floor((hi.X + reach) / CELL) do
						for y = math.floor((lo.Y - reach) / CELL), math.floor((hi.Y + reach) / CELL) do
							for z = math.floor((lo.Z - reach) / CELL), math.floor((hi.Z + reach) / CELL) do
								local key = x .. "," .. y .. "," .. z
								local list = cells[key]
								if not list then
									list = {}
									cells[key] = list
								end
								table.insert(list, q)
							end
						end
					end
				end
			end
		end
		n += 1
		if n % 20000 == 0 then
			task.wait()
		end
	end
	local near: { { number } } = {}
	local stands: { [number]: boolean } = {}
	local edge: { number } = {}
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { Workspace.Terrain }
	for i, p in parts do
		local list = {}
		local h = half(p)
		local lo, hi = p.Position - h, p.Position + h
		local asked: { [BasePart]: boolean } = { [p] = true }
		local function ask(q: BasePart)
			if asked[q] then
				return
			end
			asked[q] = true
			local j = index[q]
			if (j or not stands[i]) and touch(p, q, reach) then
				if j then
					table.insert(list, j)
				else
					stands[i] = true
				end
			end
		end
		for _, q in large do
			ask(q)
		end
		for x = math.floor((lo.X - reach) / CELL), math.floor((hi.X + reach) / CELL) do
			for y = math.floor((lo.Y - reach) / CELL), math.floor((hi.Y + reach) / CELL) do
				for z = math.floor((lo.Z - reach) / CELL), math.floor((hi.Z + reach) / CELL) do
					for _, q in cells[x .. "," .. y .. "," .. z] or {} do
						ask(q)
					end
				end
			end
		end
		near[i] = list
		-- the terrain under it (or it is sunk in it)
		if not stands[i] and Workspace:Raycast(p.Position + Vector3.new(0, 1, 0), Vector3.new(0, -(h.Y + 1 + reach + 0.15), 0), ground) then
			stands[i] = true
		end
		if stands[i] then
			table.insert(edge, i)
		end
		if i % 250 == 0 then
			task.wait()
		end
	end
	-- (touching is taken both ways: a big part does not always list all its small neighbours)
	for i, list in near do
		for _, j in list do
			if not table.find(near[j], i) then
				table.insert(near[j], i)
			end
		end
	end
	while #edge > 0 do
		local i = table.remove(edge) :: number
		for _, j in near[i] do
			if not stands[j] then
				stands[j] = true
				table.insert(edge, j)
			end
		end
	end
	local heaps = {}
	local seen: { [number]: boolean } = {}
	for i in parts do
		if not stands[i] and not seen[i] then
			local heap, queue = {}, { i }
			seen[i] = true
			while #queue > 0 do
				local k = table.remove(queue) :: number
				table.insert(heap, parts[k])
				for _, j in near[k] do
					if not seen[j] then
						seen[j] = true
						table.insert(queue, j)
					end
				end
			end
			local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
			local names, order = {}, {}
			for _, p in heap do
				local e = half(p)
				lo, hi = lo:Min(p.Position - e), hi:Max(p.Position + e)
				local name = (if p.Parent and p.Parent ~= root then p.Parent.Name .. "." else "") .. p.Name
				if not names[name] then
					names[name] = 0
					table.insert(order, name)
				end
				names[name] += 1
			end
			local rp = RaycastParams.new()
			rp.FilterDescendantsInstances = heap
			local centre = (lo + hi) / 2
			local hit = Workspace:Raycast(Vector3.new(centre.X, lo.Y + 0.05, centre.Z), Vector3.new(0, -60, 0), rp)
			local words = {}
			for _, n in order do
				table.insert(words, names[n] .. "x" .. n)
			end
			table.insert(heaps, { parts = heap, count = #heap, names = table.concat(words, " "), centre = centre, size = hi - lo, below = if hit then hit.Distance else -1 })
		end
	end
	table.sort(heaps, function(a, b)
		return a.size.X * a.size.Y * a.size.Z > b.size.X * b.size.Y * b.size.Z
	end)
	return heaps, #parts
end

return FloatAudit
