--!strict
--[[
	Fear.Chalk (2026-12-30)
	WHAT A HAND HAS LEFT: strokes of chalk on earth and stone, scratches, the prints of bare feet in the dust.
	They are thin plates that lie on whatever is there, a little crooked and never all of one width, so that one sees a hand in them.

	WHERE THEY LIE is a board: a point before the wall, which way is right, which way is up, and which way the wall is. Every end of a
	stroke is laid on the wall by a ray of its own, so a drawing goes over the bumps of the earth as chalk does.

	    local board = Chalk.wall(w, before, into, 6, 1.6, 0.8)   -- a piece of wall 1.6 wide and 0.8 high that can carry it. Nil: none
	    local d = Chalk.new(w)                                   -- a drawing: nothing yet
	    for _, line in Chalk.tally(w.random, 5) do               -- right and up of the board's middle, in studs
	        table.insert(strokes, Chalk.line(d, board, line))    -- it is there, but nothing is to be seen of it
	    end
	    Chalk.grow(strokes[1], 0.4)                              -- as much of a stroke as the hand has got to: 0 .. 1
	    Chalk.dust(d, strokes[1], 4)                             -- white dust, which floats down
	    Chalk.step(d, dt)                                        -- (that dust: at every picture as long as there is any)
	    Chalk.away(d)                                            -- in `reel:always`

	The little drawings (`tally`, `fourHundred`, `sun`, `small`, `man`, `tall`) are lists of lines: a child has made them.

	Location: ReplicatedStorage.Shared.Fear.Chalk (used by Frights/Counts, Runs, Watcher, Words)
]]

local Fear = script.Parent
local Fright = require(Fear.Fright)
local Sense = require(Fear.Sense)

local Chalk = {}

export type Board = {
	at: Vector3, -- the middle of it, before the wall
	right: Vector3,
	up: Vector3,
	into: Vector3, -- to the wall
	reach: number,
	cast: Sense.Cast,
}
type Piece = { part: BasePart, a: Vector3, b: Vector3, out: Vector3, wide: number, from: number, long: number }
export type Stroke = { pieces: { Piece }, long: number, k: number }
type Speck = { part: BasePart, at: Vector3, v: Vector3, left: number }
export type Drawing = { w: Fright.World, model: Model, strokes: { Stroke }, specks: { Speck }, color: Color3, stuff: Enum.Material, thick: number }
export type Line = { Vector2 }

Chalk.WHITE = Color3.fromRGB(205, 200, 186)
Chalk.DUST = Color3.fromRGB(38, 30, 23) -- a wet foot on dry earth

local AWAY = CFrame.new(0, -320, 0)
local WIDE = 0.075 -- studs: a stroke of chalk
-- (Smooth and as white as chalk is, it shone in the lantern like a lamp of its own. Rough, it is chalk: eight kinds beside each other on a wall
-- of the Catacombs, looked at in play on 30 Dec 2026.)
local ROUGH = Enum.Material.Concrete

local function plate(parent: Instance, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = "Chalk"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = material
	p.Color = color
	p.CFrame = AWAY
	p.Parent = parent
	return p
end

-- `stuff`: what a stroke is made of (nil: chalk, or dust).
function Chalk.new(w: Fright.World, color: Color3?, stuff: Enum.Material?): Drawing
	local model = Instance.new("Model")
	model.Name = "Chalk"
	model.Parent = w.shades.folder()
	return { w = w, model = model, strokes = {}, specks = {}, color = color or Chalk.WHITE, stuff = stuff or ROUGH, thick = 0.05 }
end

function Chalk.away(d: Drawing)
	d.model:Destroy()
	d.strokes, d.specks = {}, {}
end

-- It goes out of sight, all of it: `k` 0 (as it was) .. 1.
function Chalk.fade(d: Drawing, k: number)
	for _, p in d.model:GetChildren() do
		if p:IsA("BasePart") then
			p.Transparency = math.clamp(k, 0, 1)
		end
	end
end

--==========================================================================
-- WHERE IT LIES
--==========================================================================
-- A board on whatever a ray along `into` meets; `up`: which way its top is.
function Chalk.board(w: Fright.World, at: Vector3, into: Vector3, up: Vector3, reach: number): Board
	local way = into.Unit
	local right = way:Cross(up).Unit
	return { at = at, right = right, up = right:Cross(way), into = way, reach = reach, cast = w.cast }
end

--[[
	A piece of standing wall, `wide` and `high`, that a ray from `before` toward `into` meets the middle of, and that is even enough
	to be drawn on. Nil: a hole, a corner, a beam in the way.
]]
function Chalk.wall(w: Fright.World, before: Vector3, into: Vector3, reach: number, wide: number, high: number): Board?
	local x, y = wide / 2, high / 2
	local spots = { Vector2.zero, Vector2.new(-x, y), Vector2.new(x, y), Vector2.new(-x, -y), Vector2.new(x, -y) }
	local hits = Sense.onWall(w.cast, before, into, spots, reach, 0.5 + wide * 0.6)
	if not hits then
		return nil
	end
	local way = Sense.level(into)
	-- (it is drawn from close by, so nothing that stands before the wall is drawn on)
	local near = math.huge
	for _, h in hits do
		near = math.min(near, h.far)
	end
	local back = math.max(0, near - 0.8)
	return Chalk.board(w, before + way * back, way, Vector3.yAxis, reach - back)
end

-- Where a point of the board lies on the wall, and which way the wall looks there.
function Chalk.at(b: Board, p: Vector2): Sense.Hit?
	return b.cast(b.at + b.right * p.X + b.up * p.Y, b.into * b.reach)
end

--==========================================================================
-- LINES
--==========================================================================
--[[
	A line through `points`. It lies there, but nothing is seen of it until `Chalk.grow`. Where there is no wall under it, it is
	broken off.
]]
function Chalk.line(d: Drawing, b: Board, points: Line, wide: number?): Stroke
	local r = d.w.random
	local s: Stroke = { pieces = {}, long = 0, k = 0 }
	local last: Sense.Hit? = nil
	for _, p in points do
		local hit = Chalk.at(b, p)
		if hit and last then
			local along = hit.at - last.at
			if along.Magnitude > 0.02 and along.Magnitude < 2.5 then
				local shade = r:NextNumber(0.86, 1)
				local piece: Piece = {
					part = plate(d.model, Color3.new(d.color.R * shade, d.color.G * shade, d.color.B * shade), d.stuff),
					a = last.at,
					b = hit.at,
					out = (last.normal + hit.normal).Unit,
					wide = (wide or WIDE) * r:NextNumber(0.75, 1.2),
					from = s.long,
					long = along.Magnitude,
				}
				table.insert(s.pieces, piece)
				s.long += along.Magnitude
			end
		end
		last = hit
	end
	table.insert(d.strokes, s)
	return s
end

-- As much of it as the hand has got to.
function Chalk.grow(s: Stroke, k: number, thick: number?)
	s.k = k
	local done = s.long * math.clamp(k, 0, 1)
	local deep = thick or 0.05
	for _, p in s.pieces do
		local long = math.clamp(done - p.from, 0, p.long)
		if long < 0.01 then
			p.part.CFrame = AWAY
			continue
		end
		local y = (p.b - p.a).Unit
		local x = y:Cross(p.out).Unit
		p.part.Size = Vector3.new(p.wide, long + p.wide * 0.4, deep)
		p.part.CFrame = CFrame.fromMatrix(p.a + y * (long / 2) + p.out * (deep * 0.3), x, y, x:Cross(y))
	end
end

-- Where the hand is just now: the end of what is drawn.
function Chalk.tip(s: Stroke): Vector3?
	local done = s.long * math.clamp(s.k, 0, 1)
	for i = #s.pieces, 1, -1 do
		local p = s.pieces[i]
		if done >= p.from then
			return p.a + (p.b - p.a).Unit * math.min(done - p.from, p.long) + p.out * 0.06
		end
	end
	return nil
end

--==========================================================================
-- DUST
--==========================================================================
-- Some white dust from the tip of a stroke (or from a point): it floats down for a second and a half.
function Chalk.dust(d: Drawing, from: Stroke | Vector3, many: number)
	local r = d.w.random
	local at = if typeof(from) == "Vector3" then from else Chalk.tip(from :: Stroke)
	if not at then
		return
	end
	for _ = 1, many do
		local speck: Speck? = nil
		for _, s in d.specks do
			if s.left <= 0 then
				speck = s
				break
			end
		end
		if not speck then
			if #d.specks >= 24 then
				return
			end
			local new: Speck = { part = plate(d.model, d.color, d.stuff), at = Vector3.zero, v = Vector3.zero, left = 0 }
			table.insert(d.specks, new)
			speck = new
		end
		local s = speck :: Speck
		s.part.Size = Vector3.one * r:NextNumber(0.02, 0.05)
		s.part.Transparency = 0
		s.at = at + Vector3.new(r:NextNumber(-0.06, 0.06), r:NextNumber(-0.05, 0.05), r:NextNumber(-0.06, 0.06))
		s.v = Vector3.new(r:NextNumber(-0.22, 0.22), r:NextNumber(-1.5, -0.5), r:NextNumber(-0.22, 0.22))
		s.left = r:NextNumber(0.9, 1.7)
	end
end

function Chalk.step(d: Drawing, dt: number)
	for _, s in d.specks do
		if s.left > 0 then
			s.left -= dt
			s.at += s.v * dt
			if s.left > 0 then
				s.part.CFrame = CFrame.new(s.at) * CFrame.Angles(s.left * 5, s.left * 3, 0)
				s.part.Transparency = math.clamp(1 - s.left * 2.5, 0, 1)
			else
				s.part.CFrame = AWAY
			end
		end
	end
end

--==========================================================================
-- WHAT A CHILD DRAWS (lines: studs to the right and up of the middle)
--==========================================================================
-- A little off, as a small hand is.
local function off(r: Random, x: number, y: number, by: number?): Vector2
	local b = by or 0.03
	return Vector2.new(x + r:NextNumber(-b, b), y + r:NextNumber(-b, b))
end

--[[
	`many` strokes, four and one across, as he counts; five groups to a row. They come in the order he makes them. The middle of the
	board is the middle of them all. `size`: 1 = strokes 0.6 high.
]]
function Chalk.tally(r: Random, many: number, size: number?): { Line }
	local big = size or 1
	local list: { Line } = {}
	local groups = math.ceil(many / 5)
	local rows = math.ceil(groups / 5)
	local wide = math.min(groups, 5) * 0.98 - 0.42
	for i = 0, many - 1 do
		local g, j = i // 5, i % 5
		local x = (g % 5) * 0.98 - wide / 2
		local y = (rows - 1) * 0.42 - (g // 5) * 0.84
		if j < 4 then
			local lean = r:NextNumber(-0.05, 0.05)
			list[i + 1] = { off(r, x + j * 0.18 + lean, y + 0.3), off(r, x + j * 0.18, y), off(r, x + j * 0.18 - lean, y - 0.3) }
		else
			list[i + 1] = { off(r, x - 0.14, y - 0.2), off(r, x + 0.27, y), off(r, x + 0.7, y + 0.2) }
		end
		for n, p in list[i + 1] do
			list[i + 1][n] = p * big
		end
	end
	return list
end

-- How wide and how high so many are, to ask for a wall for them.
function Chalk.room(many: number, size: number?): (number, number)
	local groups, big = math.ceil(many / 5), size or 1
	return (math.min(groups, 5) * 0.98 - 0.1) * big, (math.ceil(groups / 5) * 0.84 - 0.1) * big
end

local function ring(r: Random, x: number, y: number, wide: number, high: number, shaky: number): Line
	local line: Line = {}
	local from = r:NextNumber(1.2, 1.9)
	for i = 0, 10 do
		local a = from + i / 10 * math.pi * 2.06
		line[i + 1] = off(r, x + math.cos(a) * wide, y + math.sin(a) * high, shaky)
	end
	return line
end

-- 400, `high` studs high.
function Chalk.fourHundred(r: Random, high: number): { Line }
	local h = high / 2
	local w = high * 0.34
	local step = high * 0.86
	return {
		{ off(r, -step + w * 0.2, h), off(r, -step - w, -h * 0.12), off(r, -step + w * 1.05, -h * 0.18) },
		{ off(r, -step + w * 0.42, h * 0.32), off(r, -step + w * 0.35, -h * 1.05) },
		ring(r, 0, -h * 0.05, w * 0.85, h * 0.95, high * 0.025),
		ring(r, step * 0.95, h * 0.02, w * 0.8, h * 0.9, high * 0.025),
	}
end

-- The sun, as every child draws it.
function Chalk.sun(r: Random, x: number, y: number, size: number): { Line }
	local list = { ring(r, x, y, size * 0.5, size * 0.5, size * 0.03) }
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2 + 0.2
		local from, to = size * 0.68, size * r:NextNumber(0.98, 1.2)
		table.insert(list, { off(r, x + math.cos(a) * from, y + math.sin(a) * from), off(r, x + math.cos(a) * to, y + math.sin(a) * to) })
	end
	return list
end

-- Somebody small, who carries a light: whoever is looking at it.
function Chalk.man(r: Random, x: number, foot: number, high: number): { Line }
	local h = high
	local list = {
		ring(r, x, foot + h * 0.86, h * 0.11, h * 0.13, 0.008),
		{ off(r, x, foot + h * 0.73, 0.01), off(r, x, foot + h * 0.36, 0.01) },
		{ off(r, x - h * 0.13, foot, 0.01), off(r, x, foot + h * 0.36, 0.01), off(r, x + h * 0.14, foot, 0.01) },
		{ off(r, x + h * 0.2, foot + h * 0.4, 0.01), off(r, x, foot + h * 0.64, 0.01), off(r, x - h * 0.26, foot + h * 0.52, 0.01) },
		-- his lantern
		{
			off(r, x - h * 0.26, foot + h * 0.5, 0.005),
			off(r, x - h * 0.34, foot + h * 0.42, 0.005),
			off(r, x - h * 0.34, foot + h * 0.28, 0.005),
			off(r, x - h * 0.19, foot + h * 0.28, 0.005),
			off(r, x - h * 0.18, foot + h * 0.42, 0.005),
			off(r, x - h * 0.26, foot + h * 0.5, 0.005),
		},
	}
	return list
end

-- Himself, under the sun: he has thrown up his arms.
function Chalk.small(r: Random, x: number, foot: number, high: number): { Line }
	local h = high
	return {
		ring(r, x, foot + h * 0.68, h * 0.15, h * 0.17, 0.008),
		{ off(r, x, foot + h * 0.52, 0.01), off(r, x, foot + h * 0.26, 0.01) },
		{ off(r, x - h * 0.16, foot, 0.01), off(r, x, foot + h * 0.26, 0.01), off(r, x + h * 0.17, foot, 0.01) },
		{ off(r, x - h * 0.3, foot + h * 0.8, 0.01), off(r, x, foot + h * 0.44, 0.01), off(r, x + h * 0.32, foot + h * 0.82, 0.01) },
	}
end

-- And one who is far too tall, bent over him, whose hands reach round him.
function Chalk.tall(r: Random, x: number, foot: number, high: number, toward: number): { Line }
	local h, t = high, toward
	return {
		{ off(r, x + t * h * 0.02, foot, 0.01), off(r, x, foot + h * 0.4, 0.01), off(r, x - t * h * 0.02, foot + h * 0.66, 0.01), off(r, x + t * h * 0.08, foot + h * 0.84, 0.01) },
		{ off(r, x - t * h * 0.1, foot, 0.01), off(r, x, foot + h * 0.4, 0.01) },
		ring(r, x + t * h * 0.16, foot + h * 0.9, h * 0.065, h * 0.095, 0.006),
		{ off(r, x, foot + h * 0.72, 0.01), off(r, x + t * h * 0.24, foot + h * 0.66, 0.01), off(r, x + t * h * 0.44, foot + h * 0.5, 0.01) },
		{ off(r, x - t * h * 0.01, foot + h * 0.7, 0.01), off(r, x + t * h * 0.12, foot + h * 0.5, 0.01), off(r, x + t * h * 0.3, foot + h * 0.36, 0.01) },
		-- (its fingers)
		{ off(r, x + t * h * 0.44, foot + h * 0.5, 0.005), off(r, x + t * h * 0.5, foot + h * 0.42, 0.005) },
		{ off(r, x + t * h * 0.44, foot + h * 0.5, 0.005), off(r, x + t * h * 0.45, foot + h * 0.4, 0.005) },
	}
end

--==========================================================================
-- THE PRINTS OF BARE FEET
--==========================================================================
-- right and up (to the toes) of the middle of a right foot; how wide, how long. In shares of its length
local FOOT = {
	{ 0.01, -0.35, 0.25, 0.32 }, -- the heel
	{ 0.05, -0.1, 0.19, 0.5 }, -- the outer edge
	{ 0.0, 0.14, 0.37, 0.32 }, -- the ball
	{ -0.13, 0.4, 0.14, 0.18 }, -- the toes, the great one first
	{ -0.01, 0.43, 0.095, 0.13 },
	{ 0.075, 0.4, 0.085, 0.12 },
	{ 0.145, 0.35, 0.08, 0.11 },
	{ 0.2, 0.28, 0.075, 0.1 },
}

--[[
	The print of a foot on the floor under `at`, its toes toward `toward`; `right`: of the right one. `long`: studs. It is there at once.
	False: there is no floor there.
]]
function Chalk.print(d: Drawing, at: Vector3, toward: Vector3, right: boolean, long: number?): boolean
	local size = long or 1.1
	local b = Chalk.board(d.w, at + Vector3.new(0, 1.2, 0), Vector3.new(0, -1, 0), Sense.level(toward), 3)
	if not Chalk.at(b, Vector2.zero) then
		return false
	end
	for _, f in FOOT do
		local hit = Chalk.at(b, Vector2.new(f[1] * (if right then 1 else -1), f[2]) * size)
		if hit then
			local p = plate(d.model, d.color, Enum.Material.Ground)
			local mesh = Instance.new("SpecialMesh") -- (a ball is always round: a flat one is a mesh)
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			p.Size = Vector3.new(f[3] * size, 0.05, f[4] * size)
			local z = (-b.up + hit.normal * b.up:Dot(hit.normal)).Unit
			p.CFrame = CFrame.fromMatrix(hit.at + hit.normal * 0.005, hit.normal:Cross(z), hit.normal, z)
		end
	end
	return true
end

return Chalk
