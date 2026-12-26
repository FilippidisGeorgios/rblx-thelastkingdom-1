--[[
	Skin (2026-12-26): the pictures a body of one skin wears (tools/zombie/OneBody), made lighter and made OURS.

	The avatar maker paints every one of the fifteen pieces of a body with three pictures (colour, metal, roughness) of
	1024 or 2048 points a side: ninety million points for one of the dead, which no phone could hold for a crowd. It also
	leaves faults: skin and teeth shine like brass, and the empty ground between the pieces of a picture bleeds onto the
	cloth as white dots. This reads the pictures, works on them point by point, and gives back new ones:

	  * SMALLER. A target size per piece (512 for a limb, 1024 for the head and the chest); each new point is the mean of
	    the old points the mesh really wears.
	  * NO BLEEDING. Which points the mesh wears is worked out from its own triangles; the ground between is filled with
	    the colour of the nearest worn point.
	  * SKIN IS DULL. The roughness of skin has a floor, the metal is thrown away unless the piece wears metal.
	  * TEETH ARE OLD BONE. On the head, points round the mouth that are yellow lose the yellow.
	  * EYES GLOW. The two dark holes of the face are found, and a small pale light is painted in the middle of each: a
	    glow in the skin itself (EmissiveMaskContent), no parts, no lamps.

	    Skin.bake(model, opts)      -- a report; the new pictures as EditableImages in Skin.last
	    Skin.wear(model, name)      -- uploads them (permanent assets of the game's owner), puts them on, returns their ids
	    Skin.wear(model)            -- puts them on for this session only (a look before the upload)
	    Skin.dress(model, ids)      -- puts on pictures that were uploaded before

	A tool, not game code: Edit mode only.
]]

local AssetService = game:GetService("AssetService")

local Skin = {}

-- the plain dull cloth: one tiny picture for every piece whose roughness needs no picture of its own
Skin.ROUGH_CLOTH = "rbxassetid://83238618161621"

local BIG = { Head = 1024, UpperTorso = 1024 }
-- pieces that keep a roughness picture of their own (leather, skin, metal side by side); the rest is plain cloth
local OWN_ROUGH = { Head = 512, UpperTorso = 512, LowerTorso = 256, RightHand = 256, LeftHand = 256, RightFoot = 256, LeftFoot = 256 }

type Map = { data: buffer, size: number }

local function breathe(state: { t: number })
	if os.clock() - state.t > 0.25 then
		task.wait()
		state.t = os.clock()
	end
end

local function read(uri: string): Map?
	if uri == "" then
		return nil
	end
	local image = AssetService:CreateEditableImageAsync(Content.fromUri(uri))
	local size = image.Size
	local data = image:ReadPixelsBuffer(Vector2.zero, size)
	image:Destroy()
	return { data = data, size = size.X }
end

-- The maker paints the eyes of a face as two pools of wet black: pure black, and as smooth as glass (roughness near 0),
-- which nothing else on a body is. They are found by that, made a dull black hole, and remembered. Returns how many.
local HOLE = 0xFF08090A
local function findHoles(map: Map, rough: Map?, holes: buffer): number
	local n = 0
	for q = 0, map.size * map.size - 1 do
		local black = buffer.readu8(map.data, q * 4) + buffer.readu8(map.data, q * 4 + 1) + buffer.readu8(map.data, q * 4 + 2) < 40
		if black and rough and rough.size == map.size and buffer.readu8(rough.data, q * 4) < 40 then
			buffer.writeu32(map.data, q * 4, HOLE)
			buffer.writeu8(holes, q, 1)
			n += 1
		end
	end
	return n
end

--[[
	Walks every triangle of the piece over a picture `size` points wide and calls `touch(x, y, a, b, c, u, v, w)` for each
	point it covers: the three corners (their places in the part's own space) and their weights.
]]
local function raster(part: BasePart, size: number, state: any, touch: (number, number, Vector3) -> ())
	local mesh = AssetService:CreateEditableMeshAsync((part :: any).MeshContent)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local at: { [number]: Vector3 } = {}
	for _, id in mesh:GetVertices() do
		local p = mesh:GetPosition(id)
		at[id] = p
		low, high = low:Min(p), high:Max(p)
	end
	local centre, k = (low + high) / 2, part.Size / (high - low)
	for id, p in at do
		at[id] = (p - centre) * k
	end
	for _, face in mesh:GetFaces() do
		local vs, us = mesh:GetFaceVertices(face), mesh:GetFaceUVs(face)
		local a, b, c = at[vs[1]], at[vs[2]], at[vs[3]]
		local ua, ub, uc = mesh:GetUV(us[1]) :: Vector2, mesh:GetUV(us[2]) :: Vector2, mesh:GetUV(us[3]) :: Vector2
		local ax, ay, bx, by, cx, cy = ua.X * size, ua.Y * size, ub.X * size, ub.Y * size, uc.X * size, uc.Y * size
		local area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
		if math.abs(area) > 1e-6 then
			local x0, x1 = math.floor(math.min(ax, bx, cx)), math.ceil(math.max(ax, bx, cx))
			local y0, y1 = math.floor(math.min(ay, by, cy)), math.ceil(math.max(ay, by, cy))
			for y = math.max(0, y0), math.min(size - 1, y1) do
				for x = math.max(0, x0), math.min(size - 1, x1) do
					local px, py = x + 0.5, y + 0.5
					local w1 = ((bx - px) * (cy - py) - (cx - px) * (by - py)) / area
					local w2 = ((cx - px) * (ay - py) - (ax - px) * (cy - py)) / area
					local w3 = 1 - w1 - w2
					if w1 > -0.02 and w2 > -0.02 and w3 > -0.02 then
						touch(x, y, a * w1 + b * w2 + c * w3)
					end
				end
			end
		end
		breathe(state)
	end
	mesh:Destroy()
end

-- `map` brought down to `size`, from the points that are worn only; the ground between takes the nearest worn colour.
local function shrink(map: Map, worn: buffer, size: number, state: any): Map
	local S, k = map.size, map.size // size
	if k < 1 then
		size, k = S, 1
	end
	local out = buffer.create(size * size * 4)
	local have = buffer.create(size * size)
	local edge: { number } = {}
	local src = map.data
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local r, g, b, n = 0, 0, 0, 0
			for j = 0, k - 1 do
				local row = (y * k + j) * S
				for i = 0, k - 1 do
					local q = row + x * k + i
					if buffer.readu8(worn, q) > 0 then
						r += buffer.readu8(src, q * 4)
						g += buffer.readu8(src, q * 4 + 1)
						b += buffer.readu8(src, q * 4 + 2)
						n += 1
					end
				end
			end
			if n > 0 then
				local o = y * size + x
				buffer.writeu32(out, o * 4, 0xFF000000 + bit32.lshift(b // n, 16) + bit32.lshift(g // n, 8) + r // n)
				buffer.writeu8(have, o, 1)
				table.insert(edge, o)
			end
		end
		breathe(state)
	end
	-- the ground between: worn points spread outward, ring by ring
	while #edge > 0 do
		local nextOnes: { number } = {}
		for _, o in edge do
			local x, y = o % size, o // size
			local colour = buffer.readu32(out, o * 4)
			for d = 1, 4 do
				local nx = x + (if d == 1 then 1 elseif d == 2 then -1 else 0)
				local ny = y + (if d == 3 then 1 elseif d == 4 then -1 else 0)
				if nx >= 0 and ny >= 0 and nx < size and ny < size then
					local p = ny * size + nx
					if buffer.readu8(have, p) == 0 then
						buffer.writeu8(have, p, 1)
						buffer.writeu32(out, p * 4, colour)
						table.insert(nextOnes, p)
					end
				end
			end
		end
		edge = nextOnes
		breathe(state)
	end
	return { data = out, size = size }
end

local function image(map: Map): EditableImage
	local size = Vector2.new(map.size, map.size)
	local e = AssetService:CreateEditableImage({ Size = size })
	e:WritePixelsBuffer(Vector2.zero, size, map.data)
	return e
end

local function clamp8(x: number): number
	return math.clamp(math.floor(x + 0.5), 0, 255)
end

-- every point of a map through `f(r, g, b) -> r, g, b`
local function each(map: Map, f: (number, number, number) -> (number, number, number))
	for o = 0, map.size * map.size - 1 do
		local r, g, b = f(buffer.readu8(map.data, o * 4), buffer.readu8(map.data, o * 4 + 1), buffer.readu8(map.data, o * 4 + 2))
		buffer.writeu8(map.data, o * 4, clamp8(r))
		buffer.writeu8(map.data, o * 4 + 1, clamp8(g))
		buffer.writeu8(map.data, o * 4 + 2, clamp8(b))
	end
end

export type Baked = { color: EditableImage?, rough: EditableImage?, metal: EditableImage?, glow: EditableImage? }

Skin.last = {} :: { [string]: Baked }

--[[
	The face: where the two eyes are (the head's own space): the middle of the holes on each side of the front of the face
	(or, on a face with no holes, of its nearly black points high on the front).
]]
function Skin.eyes(head: BasePart, colour: Map, holes: buffer?, state: any, dark: number?): { Vector3 }
	local sums = { Vector3.zero, Vector3.zero }
	local n = { 0, 0 }
	local h = head.Size
	raster(head, colour.size, state, function(x, y, p)
		if p.Z < -h.Z * 0.1 and p.Y > -h.Y * 0.1 and p.Y < h.Y * 0.34 and math.abs(p.X) > h.X * 0.05 and math.abs(p.X) < h.X * 0.38 then
			local q = y * colour.size + x
			local o = q * 4
			local l = buffer.readu8(colour.data, o) + buffer.readu8(colour.data, o + 1) + buffer.readu8(colour.data, o + 2)
			if (holes and buffer.readu8(holes, q) > 0) or (not holes and l < (dark or 40)) then
				local i = if p.X > 0 then 1 else 2
				sums[i] += p
				n[i] += 1
			end
		end
	end)
	local out = {}
	for i = 1, 2 do
		if n[i] > 12 then
			table.insert(out, sums[i] / n[i])
		end
	end
	return out
end

--[[
	opts:
	  eyes      { Vector3, Vector3 }: where the eyes are, in the head's space       (found: Skin.eyes)
	  socket    how far round an eye everything is black, for a face whose eyes are grey balls
	  glow      how wide the light of an eye is, in studs                            (0.026)
	  blind     true: no light in the eyes, only the dark of the sockets
	  mouth     { low, high }: the heights of the teeth, as a share of the head      ({ -0.3, -0.1 })
	  metal     true: the metal pictures are kept (a helmet, a shirt of mail); "all": on every piece (a suit of plate)
	  keep      how much of its colour bare skin keeps: a face painted too loud wants less  (0.72)
	  keepAll   true: the same for the clothes (a body whose skin shows on the pieces of its clothes too)
	  skin      (r, g, b) -> r, g, b: a change for bare skin                         (its colour turned down by `keep`)
	  cloth     (r, g, b) -> r, g, b: a change for the rest
	  living    true: a living person: the eyes and the teeth stay as they were painted, nothing shines
	  paint     (part's name, where on it as a share of its size, r, g, b) -> r, g, b: a change that depends on the PLACE
	            (hair that came out pink at the back of a head)
	  only      { [part] = true }: bake these only
]]
function Skin.bake(model: Model, opts: any?): string
	local o = opts or {}
	local state = { t = os.clock() }
	local lines = {}
	local function dull(r: number, g: number, b: number): (number, number, number)
		local l = 0.35 * r + 0.5 * g + 0.15 * b
		local k = o.keep or 0.72
		return l + (r - l) * k, l + (g - l) * k, l + (b - l) * k + 1
	end
	for _, part in model:GetChildren() do
		local look = part:FindFirstChildOfClass("SurfaceAppearance")
		if part:IsA("MeshPart") and look and not (o.only and not o.only[part.Name]) then
			local name = part.Name
			local bare = name == "Head" or string.find(name, "Hand$") ~= nil or (o.bare and o.bare[name]) == true
			local colour = read((look :: any).ColorMap) :: Map
			local worn = buffer.create(colour.size * colour.size)
			local size = BIG[name] or 512
			local baked: Baked = {}

			local h = (part :: BasePart).Size
			local mouth = o.mouth or { -0.3, -0.1 }
			local teeth = 0
			local glow: Map? = nil
			local eyes = {}
			local holes = buffer.create(colour.size * colour.size)
			local open = if name == "Head" and not o.living then findHoles(colour, read((look :: any).RoughnessMap), holes) else 0
			if name == "Head" and not o.living then
				eyes = o.eyes or Skin.eyes(part :: BasePart, colour, if open > 0 then holes else nil, state, o.dark)
				if #eyes < 2 then
					eyes = Skin.eyes(part :: BasePart, colour, nil, state, o.dark)
				end
				glow = { data = buffer.create(512 * 512 * 4), size = 512 }
				for q = 0, 512 * 512 - 1 do
					buffer.writeu32((glow :: Map).data, q * 4, 0xFF000000)
				end
			end
			raster(part :: BasePart, colour.size, state, function(x, y, p)
				local q = y * colour.size + x
				if buffer.readu8(worn, q) == 0 then
					buffer.writeu8(worn, q, 1)
					if o.paint then
						local r, g, b = o.paint(name, p / h, buffer.readu8(colour.data, q * 4), buffer.readu8(colour.data, q * 4 + 1), buffer.readu8(colour.data, q * 4 + 2))
						buffer.writeu8(colour.data, q * 4, clamp8(r))
						buffer.writeu8(colour.data, q * 4 + 1, clamp8(g))
						buffer.writeu8(colour.data, q * 4 + 2, clamp8(b))
					end
					if name == "Head" and not o.living and p.Z < -h.Z * 0.2 and math.abs(p.X) < h.X * 0.3 and p.Y > h.Y * mouth[1] and p.Y < h.Y * mouth[2] then
						local r, g, b = buffer.readu8(colour.data, q * 4), buffer.readu8(colour.data, q * 4 + 1), buffer.readu8(colour.data, q * 4 + 2)
						-- yellow ivory to old, dirty bone: the yellower, the more; less and less toward the edge of the mouth
						local yellow = math.clamp((r - b - 14) / 34, 0, 1) * math.clamp((r - 70) / 50, 0, 1)
						local mid = h.Y * (mouth[1] + mouth[2]) / 2
						local edge = math.max(math.abs(p.X) / (h.X * 0.3), math.abs(p.Y - mid) / (h.Y * (mouth[2] - mouth[1]) / 2))
						local w = yellow * math.clamp((1 - edge) / 0.35, 0, 1)
						if w > 0.02 then
							local l = 0.4 * r + 0.45 * g + 0.15 * b
							buffer.writeu8(colour.data, q * 4, clamp8(r + (l * 0.93 - r) * w))
							buffer.writeu8(colour.data, q * 4 + 1, clamp8(g + (l * 0.88 - g) * w))
							buffer.writeu8(colour.data, q * 4 + 2, clamp8(b + (l * 0.76 - b) * w))
							teeth += 1
						end
					end
				end
			end)
			if glow and #eyes > 0 then
				-- (what shines is the colour map THROUGH the mask, so the light is painted in both: black shines black)
				local wide = o.glow or 0.026
				if o.socket then
					-- eyes that are balls of their own, painted grey: black, with a soft edge
					raster(part :: BasePart, colour.size, state, function(x, y, p)
						for _, e in eyes do
							local keep = math.clamp(((p - e).Magnitude / o.socket - 0.8) / 0.4, 0.03, 1)
							if keep < 1 then
								local q = (y * colour.size + x) * 4
								if buffer.readu8(holes, y * colour.size + x) == 0 then
									buffer.writeu8(holes, y * colour.size + x, 1)
									for i = 0, 2 do
										buffer.writeu8(colour.data, q + i, clamp8(buffer.readu8(colour.data, q + i) * keep))
									end
								end
							end
						end
					end)
				end
				if o.blind then
					eyes = {}
				end
				raster(part :: BasePart, colour.size, state, function(x, y, p)
					for _, e in eyes do
						local d = Vector3.new(p.X - e.X, p.Y - e.Y, (p.Z - e.Z) * 0.2).Magnitude / wide
						if d < 1.6 then
							local v = math.clamp(1.25 - d * d * 0.8, 0, 1)
							local q = (y * colour.size + x) * 4
							for i, c in { 214, 232, 240 } do
								local was = buffer.readu8(colour.data, q + i - 1)
								buffer.writeu8(colour.data, q + i - 1, clamp8(was + (c - was) * v))
							end
						end
					end
				end)
				local g = glow :: Map
				raster(part :: BasePart, g.size, state, function(x, y, p)
					for _, e in eyes do
						local d = Vector3.new(p.X - e.X, p.Y - e.Y, (p.Z - e.Z) * 0.2).Magnitude / wide
						if d < 1.6 then
							-- a hard little light with a soft rim
							local v = math.clamp(1.25 - d * d, 0, 1) ^ 1.5 * 255
							local q = (y * g.size + x) * 4
							local was = buffer.readu8(g.data, q)
							if v > was then
								local c = clamp8(v)
								buffer.writeu32(g.data, q, 0xFF000000 + c * 0x10101)
							end
						end
					end
				end)
				baked.glow = if o.blind then nil else image(g)
			end

			local small = shrink(colour, worn, size, state)
			each(small, if bare or o.keepAll then (o.skin or dull) else (o.cloth or function(r, g, b)
				return r, g, b
			end))
			baked.color = image(small)

			local own = OWN_ROUGH[name]
			if own then
				local rough = read((look :: any).RoughnessMap)
				if rough and rough.size == colour.size then
					local r2 = shrink(rough, worn, own, state)
					local floor = if string.find(name, "Hand$") then 186 elseif name == "Head" then 172 else 150
					each(r2, function(r)
						-- the pools of the eyes stay as wet as they were: a dull black is grey under any light
						local v = if r < 40 then 34 else math.max(r, floor + (r - floor) * 0.25)
						return v, v, v
					end)
					baked.rough = image(r2)
				end
			end
			if o.metal and (o.metal == "all" or name == "Head" or name == "UpperTorso" or name == "LowerTorso" or string.find(name, "UpperArm$")) then
				local metal = read((look :: any).MetalnessMap)
				if metal and metal.size == colour.size then
					baked.metal = image(shrink(metal, worn, 256, state))
				end
			end
			Skin.last[name] = baked
			table.insert(lines, ("%s %d -> %d%s"):format(name, colour.size, size, if name == "Head" then (" holes " .. open .. " eyes " .. #eyes .. (if eyes[1] then " " .. tostring(eyes[1]) .. " | " .. tostring(eyes[2]) else "") .. " teeth " .. teeth) else ""))
		end
	end
	return table.concat(lines, "\n")
end

local function send(img: EditableImage, name: string): string
	local by = if game.CreatorType == Enum.CreatorType.Group then Enum.AssetCreatorType.Group else Enum.AssetCreatorType.User
	local result, id = nil, nil
	for try = 1, 4 do
		local ok, a, b = pcall(function()
			return AssetService:CreateAssetAsync(img, Enum.AssetType.Image, { Name = name, Description = "The Last Kingdom", CreatorId = game.CreatorId, CreatorType = by })
		end)
		result, id = a, b
		if ok and a == Enum.CreateAssetResult.Success and id then
			return ("rbxassetid://%.0f"):format(id :: number)
		end
		task.wait(2 * try)
	end
	error("could not upload " .. name .. ": " .. tostring(result))
end

local function finish(s: any, partName: string, o: any, glows: boolean)
	if glows then
		s.EmissiveStrength = o.strength or 6
		s.EmissiveTint = o.glowTint or Color3.fromRGB(206, 226, 235)
	end
	local bare = partName == "Head" or string.find(partName, "Hand$") ~= nil or (o.bare and o.bare[partName]) == true
	s.Color = (o.tint and (o.tint[partName] or o.tint[if bare then "skin" else "cloth"])) or Color3.new(1, 1, 1)
end

-- Puts pictures that are already uploaded on a model: `ids` is what Skin.wear(model, name) gave back.
function Skin.dress(model: Model, ids: { [string]: { [string]: string } }, opts: any?)
	for partName, mine in ids do
		local part = model:FindFirstChild(partName) :: Instance
		local old = part:FindFirstChildOfClass("SurfaceAppearance")
		if old then
			old:Destroy()
		end
		local s = Instance.new("SurfaceAppearance") :: any
		s.Name = "Skin"
		s.ColorMapContent = Content.fromUri(mine.color)
		s.RoughnessMapContent = Content.fromUri(mine.rough or Skin.ROUGH_CLOTH)
		if mine.metal then
			s.MetalnessMapContent = Content.fromUri(mine.metal)
		end
		if mine.glow then
			s.EmissiveMaskContent = Content.fromUri(mine.glow)
		end
		finish(s, partName, opts or {}, mine.glow ~= nil)
		s.Parent = part
	end
end

-- Puts the baked pictures on the model: uploaded for good (`name`), or only for this session (no name: a look before).
function Skin.wear(model: Model, name: string?, opts: any?): { [string]: { [string]: string } }
	local o = opts or {}
	local ids: { [string]: { [string]: string } } = {}
	local waiting = 0
	for partName, baked in Skin.last do
		local part = model:FindFirstChild(partName)
		local old = part and part:FindFirstChildOfClass("SurfaceAppearance")
		if part and old then
			local s = Instance.new("SurfaceAppearance") :: any
			s.Name = "Skin"
			local mine: { [string]: string } = {}
			ids[partName] = mine
			local function put(kind: string, property: string, img: EditableImage?, fallback: string?)
				if img then
					if name then
						waiting += 1
						task.spawn(function()
							local id = send(img, ("%s_%s_%s"):format(name, partName, kind))
							mine[kind] = id
							s[property] = Content.fromUri(id)
							waiting -= 1
						end)
					else
						s[property] = Content.fromObject(img)
					end
				elseif fallback then
					s[property] = Content.fromUri(fallback)
				end
			end
			put("color", "ColorMapContent", baked.color)
			put("rough", "RoughnessMapContent", baked.rough, Skin.ROUGH_CLOTH)
			put("metal", "MetalnessMapContent", baked.metal)
			put("glow", "EmissiveMaskContent", baked.glow)
			finish(s, partName, o, baked.glow ~= nil)
			old:Destroy()
			s.Parent = part
		end
		while waiting >= 6 do
			task.wait(0.1)
		end
	end
	while waiting > 0 do
		task.wait(0.1)
	end
	return ids
end

return Skin
