--!strict
--[[
	FrightStage
	A made-up place for the frights (Shared/Fear/Frights), so that every one of them can be played in a test: passages that are
	hollow boxes in the earth, a player who walks, stands, turns and crouches, bodies that are only told where they are. What a
	fright does here is written down, and the RULES THAT HOLD FOR ALL OF THEM are asked of each one by `Stage.rules`:

	  * it ends by itself, and then everything is as it was before: no body, no light, no copy, nothing moved;
	  * the same when it is broken off, at any moment;
	  * the light never changes more often, nor stays away longer, than Fear/Dark allows: nothing it asks for is refused;
	  * nothing is louder than 0.6 (the row's volume by the clip's own peak), and every sound it asks for is there;
	  * no body is nearer to the eyes than 2 studs for longer than 0.6 s, and near ones are only those that may be;
	  * for somebody who has asked for less motion the picture is not thrown about.

	    local s = Stage.new({ seen = 1, walk = 12 })          -- a passage along -Z, 40 studs ahead, 40 behind
	    local reel = LightsOut.begin(s.w)
	    Stage.run(s, reel, 10)
	    assert(s.said.Cry)

	Location: TestService.Tests.FrightStage (used by the Frights*.spec; it is no spec itself)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Fear = ReplicatedStorage.Shared.Fear
local Dark = require(Fear.Dark)
local FarFace = require(Fear.FarFace)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)
local WallFace = require(Fear.WallFace)

local Stage = {}

export type Box = { Vector3 } -- two opposite corners
export type Said = { name: string, where: any, share: number, t: number }

export type Options = {
	area: string?, -- "tombs"
	seed: number?,
	seen: number?, -- how often this one has come before
	fresh: boolean?,
	calm: boolean?, -- less motion
	rows: any?, -- the fright's own row (`With`)
	hollows: { Box }?, -- the passages (nil: one along -Z, 8 wide, 9.6 high, 40 to either side); the floor is y -70
	solids: { Box }?, -- what stands in them
	at: Vector3?, -- where the player stands (their feet)
	look: Vector3?, -- where they look
	walk: number?, -- studs a second, the way they look
	facts: { [string]: any }?,
	stuff: Enum.Material?, -- what the walls are made of
}

local FLOOR = -70
local EYES = 4.6
local EACH = 1 / 60
local STRIDE = 4.4 -- studs from one footfall to the next

local function inside(box: Box, p: Vector3): boolean
	local a, b = box[1], box[2]
	return p.X > math.min(a.X, b.X) and p.X < math.max(a.X, b.X) and p.Y > math.min(a.Y, b.Y) and p.Y < math.max(a.Y, b.Y) and p.Z > math.min(a.Z, b.Z) and p.Z < math.max(a.Z, b.Z)
end

-- Where a ray leaves a box it is in (or comes into one it is outside of): studs, and the face's normal toward where it came from.
local function through(box: Box, from: Vector3, d: Vector3, leaving: boolean): (number?, Vector3)
	local near, farthest = -math.huge, math.huge
	local nNear, nFar = Vector3.yAxis, Vector3.yAxis
	for i, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local lo, hi = math.min(box[1]:Dot(axis), box[2]:Dot(axis)), math.max(box[1]:Dot(axis), box[2]:Dot(axis))
		local o, v = from:Dot(axis), d:Dot(axis)
		if math.abs(v) < 1e-9 then
			if o < lo or o > hi then
				return nil, Vector3.yAxis
			end
			continue
		end
		local t1, t2 = (lo - o) / v, (hi - o) / v
		if t1 > t2 then
			t1, t2 = t2, t1
		end
		if t1 > near then
			near, nNear = t1, axis * -math.sign(v)
		end
		if t2 < farthest then
			farthest, nFar = t2, axis * -math.sign(v)
		end
	end
	if near > farthest or farthest < 0 then
		return nil, Vector3.yAxis
	end
	if leaving then
		return farthest, nFar
	end
	return if near >= 0 then near else nil, nNear
end

function Stage.new(options: Options?): any
	local o: Options = options or {}
	local hollows: { Box } = o.hollows or { { Vector3.new(-4, FLOOR, 40), Vector3.new(4, FLOOR + 9.6, -40) } }
	local solids: { Box } = o.solids or {}
	local root = Instance.new("Folder")
	root.Name = "FrightStage"
	root.Parent = workspace

	local s = {
		root = root, -- the area's folder: a test puts "Marks", "Bones"... into it
		t = 100 + (o.seed or 0),
		feet = o.at or Vector3.new(0, FLOOR, 0),
		look = (o.look or Vector3.new(0, 0, -1)).Unit,
		walk = o.walk or 0,
		crouched = false,
		reading = nil :: string?,
		hand = nil :: any,
		opened = nil :: any,
		hunterAt = nil :: Vector3?,
		hunterFar = 999,
		hunter = nil :: Instance?,
		glint = nil :: any,
		cards = {} :: { [string]: boolean },
		allowLoud = true,
		silent = false,
		-- what was done
		said = {} :: { [string]: Said },
		all = {} :: { Said },
		refused = {} :: { string },
		dims = 0,
		jolts = 0,
		kicks = 0,
		rumbles = 0,
		hush = {} :: { boolean },
		crossed = 0,
		crumbs = 0,
		glows = {} :: { any },
		copies = {} :: { Instance },
		bodies = {} :: { any },
		clawed = 0,
		near = 0, -- seconds a body was nearer than 2 studs
		nearest = math.huge,
		nearestName = "",
		louds = {} :: { any },
		listeners = {} :: { any },
		w = nil :: any,
	}

	local function cast(from: Vector3, way: Vector3): Sense.Hit?
		local long = way.Magnitude
		if long < 1e-6 then
			return nil
		end
		local d = way / long
		local best, normal, thing = math.huge, Vector3.yAxis, nil :: any
		for _, box in solids do
			local far, n = through(box, from, d, false)
			if far and far < best then
				best, normal = far, n
			end
		end
		-- from hollow to hollow until there is none
		local gone = 0
		for _ = 1, 40 do
			local p = from + d * (gone + 1e-3)
			local out, n = nil :: number?, Vector3.yAxis
			for _, box in hollows do
				if inside(box, p) then
					local far, face = through(box, from, d, true)
					if far and (out == nil or far > out) then
						out, n = far, face
					end
				end
			end
			if not out then
				if gone < best then
					best, thing = gone, workspace.Terrain
				end
				break
			end
			gone, normal = out, if out < best then n else normal
			if gone > long then
				break
			end
		end
		if best > long then
			return nil
		end
		return { at = from + d * best, normal = normal, far = best, material = o.stuff or Enum.Material.Ground, thing = thing or workspace.Terrain }
	end
	s.cast = cast

	local function ground(at: Vector3): number?
		local hit = cast(at + Vector3.new(0, 1.5, 0), Vector3.new(0, -22, 0))
		return if hit then hit.at.Y else nil
	end

	local function eye(): CFrame
		local at = s.feet + Vector3.new(0, if s.crouched then 2.7 else EYES, 0)
		return CFrame.lookAt(at, at + s.look)
	end
	s.eye = eye

	--======================================================================
	-- bodies that are only told where they are
	--======================================================================
	local Shades = {}
	function Shades.body(name: string): any
		for _, b in s.bodies do
			if b.name == name and not b.used then
				return b
			end
		end
		local b = { name = name, used = false, at = CFrame.new(0, -320, 0), looks = true, bow = 0, lean = 0, stare = 0, tilt = 0, hands = {}, open = nil, real = nil, trip = nil, onStep = nil, sole = 3, k = 1, acted = {} }
		table.insert(s.bodies, b)
		return b
	end
	function Shades.put(b: any, floor: Vector3, toward: Vector3)
		local at = floor + Vector3.new(0, b.sole, 0)
		b.at = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z))
		b.used, b.looks, b.trip, b.onStep, b.bow, b.lean, b.stare, b.tilt, b.hands, b.open, b.real = true, true, nil, nil, 0, 0, 0, 0, {}, nil, nil
	end
	function Shades.head(b: any): Vector3
		-- (bent forward it comes down and before the feet)
		local bow = math.rad(b.bow)
		return ((b.real or b.at) * CFrame.new(0, 0.3 + 2 * math.cos(bow), -2 * math.sin(bow))).Position
	end
	function Shades.face(b: any, from: CFrame, near: number)
		-- (as in Fear/Shades: the head exactly there, the body hanging upright under it)
		local hangs = b.at:PointToObjectSpace(Shades.head(b))
		local at = from.Position + from.LookVector * near
		b.at = CFrame.lookAt(at, at - Sense.level(from.LookVector)) * CFrame.new(-hangs)
	end
	function Shades.go(b: any, points: { Vector3 }, speed: number, _: boolean?, done: (() -> ())?)
		local long = { 0 }
		for i = 2, #points do
			long[i] = long[i - 1] + (points[i] - points[i - 1]).Magnitude
		end
		b.trip = { points = points, long = long, gone = 0, speed = speed, done = done, step = 0 }
	end
	function Shades.along(points: { Vector3 }, long: { number }, gone: number): Vector3
		for i = 2, #points do
			if gone <= long[i] then
				local piece = long[i] - long[i - 1]
				return points[i - 1]:Lerp(points[i], if piece > 1e-4 then math.max(0, gone - long[i - 1]) / piece else 1)
			end
		end
		return points[#points]
	end
	function Shades.cry(b: any, which: number)
		table.insert(b.acted, "cry" .. which)
	end
	function Shades.act(b: any, kind: string)
		table.insert(b.acted, kind)
	end
	function Shades.away(b: any)
		b.used, b.trip, b.onStep, b.real, b.at = false, nil, nil, nil, CFrame.new(0, -320, 0)
	end
	function Shades.hand(): boolean
		s.clawed += 1
		return true
	end
	function Shades.tidy() end
	function Shades.crumbs(_: Vector3, many: number)
		s.crumbs += many
	end
	function Shades.glow(at: Vector3, color: Color3, range: number, brightness: number): any
		local point = Instance.new("Attachment")
		point.Parent = workspace.Terrain
		point.WorldPosition = at
		local g: any = { point = point, light = { Color = color, Range = range, Brightness = brightness }, on = true }
		g.off = function()
			g.on = false
		end
		table.insert(s.glows, g)
		return g
	end
	function Shades.folder(): Instance
		return root
	end
	function Shades.copy(thing: Instance): Instance?
		local copy = thing:Clone()
		copy.Parent = root
		table.insert(s.copies, copy)
		return copy
	end
	function Shades.drop(copy: Instance?)
		if copy then
			copy:Destroy()
		end
	end
	s.Shades = Shades

	local function moveBodies(dt: number)
		for _, b in s.bodies do
			local trip = b.trip
			if b.used and trip then
				trip.gone += trip.speed * dt
				local total = trip.long[#trip.long]
				local here = Shades.along(trip.points, trip.long, math.min(trip.gone, total))
				local next_ = Shades.along(trip.points, trip.long, math.min(trip.gone + 1, total + 0.01))
				local at = Vector3.new(here.X, (ground(here) or here.Y) + b.sole, here.Z)
				local way = (next_ - here) * Vector3.new(1, 0, 1)
				b.at = if way.Magnitude > 0.05 then CFrame.lookAt(at, at + way) else CFrame.new(at) * b.at.Rotation
				trip.step += trip.speed * dt
				if trip.step > 2.6 and b.onStep then
					trip.step = 0
					b.onStep(at - Vector3.new(0, b.sole, 0))
				end
				if trip.gone >= total then
					b.trip = nil
					if trip.done then
						trip.done()
					end
				end
			end
		end
	end

	--======================================================================
	-- the light, watched
	--======================================================================
	local watched = setmetatable({}, { __index = Dark }) :: any
	watched.dim = function(share: number, seconds: number, back: number, fall: number?): boolean
		s.dims += 1
		local is = Dark.dim(share, seconds, back, fall)
		if not is then
			table.insert(s.refused, ("dim(%.2f, %.2f, %.2f, %.2f) at %.2f"):format(share, seconds, back, fall or 0, s.t))
		end
		return is
	end
	watched.out = function(seconds: number, back: number): boolean
		return watched.dim(0, seconds, back, 0)
	end
	Dark.clear()
	Dark.start(Config.get("Frights").Dark, function()
		return s.t
	end)
	Dark.calm = o.calm == true

	--======================================================================
	-- the world as a fright sees it
	--======================================================================
	local wall: any, farFace: any = nil, nil
	local gui = Instance.new("Folder")
	gui.Name = "Screen"
	gui.Parent = root
	local w: any = {
		area = o.area or "tombs",
		random = Random.new(o.seed or 7),
		seen = o.seen or 0,
		fresh = o.fresh ~= false,
		visit = if o.fresh == false then 2 else 1,
		rows = o.rows,
		calm = o.calm == true,
		facts = o.facts or {},
		around = Sense.around(cast, eye().Position, s.look, 4, 28),
		card = function(name: string)
			return s.cards[name] == true
		end,
		times = function()
			return 0
		end,
		quiet = function()
			return s.silent
		end,
		loud = function(name: string, reel: any): boolean
			if not s.allowLoud then
				return false
			end
			table.insert(s.louds, { name = name, reel = reel })
			return true
		end,
		now = function()
			return s.t
		end,
		eye = eye,
		feet = function()
			return s.feet
		end,
		speed = function()
			return s.walk
		end,
		page = function()
			return s.reading
		end,
		hold = function()
			return s.hand
		end,
		opened = function()
			return s.opened
		end,
		onStep = function(fn: any)
			table.insert(s.listeners, fn)
			return function()
				local i = table.find(s.listeners, fn)
				if i then
					table.remove(s.listeners, i)
				end
			end
		end,
		cast = cast,
		ground = ground,
		colorOf = function()
			return Color3.fromRGB(80, 66, 52)
		end,
		find = function(path: string): Instance?
			local node: Instance? = root
			for part in string.gmatch(path, "[^%.]+") do
				node = node and node:FindFirstChild(part)
			end
			return node
		end,
		hunter = function()
			return s.hunterAt, s.hunterFar
		end,
		hunting = function()
			return s.hunter
		end,
		shades = Shades,
		dark = watched,
		face = WallFace,
		far = FarFace,
		wallFace = function()
			wall = wall or WallFace.new(root)
			s.wall = wall
			return wall
		end,
		farFace = function()
			farFace = farFace or FarFace.new(root, gui)
			s.farFace = farFace
			return farFace
		end,
		say = function(name: string, where: any, share: number?, _: number?)
			local one = { name = name, where = where, share = share or 1, t = s.t }
			table.insert(s.all, one)
			s.said[name] = one
			local on = true
			return {
				stop = function()
					on = false
				end,
				alive = function()
					return on
				end,
			}
		end,
		jolt = function()
			s.jolts += 1
		end,
		kick = function()
			s.kicks += 1
		end,
		rumble = function()
			s.rumbles += 1
		end,
		hush = function(on: boolean)
			table.insert(s.hush, on)
		end,
		glint = function(from: number, to: number)
			local g = s.glint
			return if g and g.far >= from and g.far <= to then g else nil
		end,
		cross = function()
			s.crossed += 1
		end,
	}
	s.w = w

	local gone, looked = 0, 0
	s.step = function(dt: number)
		s.t += dt
		local flat = Sense.level(s.look)
		if s.walk > 0 then
			local free = cast(s.feet + Vector3.new(0, 2, 0), flat * (s.walk * dt + 1.2))
			if not free then
				s.feet += flat * s.walk * dt
				gone += s.walk * dt
				if gone >= STRIDE then
					gone = 0
					for _, fn in table.clone(s.listeners) do
						fn(if s.walk > 17 then 1 else 0, if s.crouched then 1 else 0)
					end
				end
			end
		end
		looked += dt
		if looked >= 0.2 then
			looked = 0
			w.around = Sense.around(cast, eye().Position, s.look, 4, 28)
			w.facts.ahead, w.facts.behind, w.facts.walls = w.around.ahead, w.around.behind, w.around.walls
		end
		moveBodies(dt)
		Dark.step(eye().Position)
	end
	-- (measured when the picture is ready: after the fright has put everything where it belongs)
	s.measure = function(dt: number)
		local at = eye().Position
		for _, b in s.bodies do
			if b.used then
				local d = (Shades.head(b) - at).Magnitude
				if d < s.nearest then
					s.nearest, s.nearestName = d, b.name
				end
				if d < 2 then
					s.near += dt
				end
			end
		end
	end
	return s
end

-- Lets `seconds` go by with `reel` running (nil: nothing runs). `each(s, t)`: told at every picture, before it. Answers how long it was.
function Stage.run(s: any, reel: any?, seconds: number, each: ((s: any, t: number) -> ())?): number
	local t = 0
	while t < seconds do
		if each then
			each(s, t)
		end
		s.step(EACH)
		t += EACH
		local over = reel ~= nil and Reel.step(reel, EACH)
		s.measure(EACH)
		if over then
			return t
		end
		for i = #s.louds, 1, -1 do
			local l = s.louds[i]
			if not l.over and Reel.step(l.reel, EACH) then
				l.over = true
			end
		end
	end
	return math.huge
end

function Stage.close(s: any)
	Dark.clear()
	Dark.calm = false
	for _, g in s.glows do
		g.point:Destroy()
	end
	s.root:Destroy()
end

--==========================================================================
-- WHAT IS ASKED OF EVERY ONE
--==========================================================================
local KEEP = { "Transparency", "Size", "Color" }
local function photograph(root: Instance): { [Instance]: any }
	local all: { [Instance]: any } = {}
	for _, d in root:GetDescendants() do
		local one: any = { Parent = d.Parent }
		if d:IsA("BasePart") then
			for _, k in KEEP do
				one[k] = (d :: any)[k]
			end
			one.CFrame = d.CFrame
		elseif d:IsA("Light") then
			one.Brightness, one.Enabled, one.Range = d.Brightness, d.Enabled, d.Range
		elseif d:IsA("TextLabel") then
			one.Text, one.TextTransparency = d.Text, d.TextTransparency
		end
		all[d] = one
	end
	return all
end

local function same(a: any, b: any): boolean
	if typeof(a) == "CFrame" and typeof(b) == "CFrame" then
		return (a.Position - b.Position).Magnitude < 0.01 and a.LookVector:Dot(b.LookVector) > 0.9999 and a.UpVector:Dot(b.UpVector) > 0.9999
	elseif typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		return (a - b).Magnitude < 0.01
	elseif type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) < 1e-3
	end
	return a == b
end

-- What is not as it was: nil, or in words.
local function leftOver(s: any, before: { [Instance]: any }, may: { string }): string?
	for _, b in s.bodies do
		if b.used then
			return b.name .. " still stands there"
		end
	end
	for _, g in s.glows do
		if g.on then
			return "a light still burns"
		end
	end
	for _, c in s.copies do
		if c.Parent then
			return "a copy of " .. c.Name .. " is still there"
		end
	end
	if s.wall and s.wall.hits then
		return "the face is still in the wall"
	end
	if s.farFace and s.farFace.shown then
		return "the far face is still there"
	end
	if #s.listeners > 0 then
		return "it still listens to their steps"
	end
	if s.hush[#s.hush] == true then
		return "the sounds of the place are still away"
	end
	if Dark.share() < 0.999 then
		return "it is still dark"
	end
	for thing, was in before do
		if table.find(may, thing.Name) then
			continue
		end
		for key, value in was do
			local is = if key == "Parent" then thing.Parent else (thing :: any)[key]
			if not same(value, is) then
				return ("%s.%s is %s, it was %s"):format(thing:GetFullName(), key, tostring(is), tostring(value))
			end
		end
	end
	return nil
end

local NEAR = { dead_guard = true, dead_buried = true }

--[[
	All the rules, for one fright. `make(calm)` answers a new stage and the reel that was begun on it (nil: it had no room: a fault
	here); `each`: what the player does; `most`: how long it may last; `leaves`: the names of things that are meant to stay as the
	fright left them.
]]
function Stage.rules(name: string, make: (calm: boolean) -> (any, any?), each: ((s: any, t: number) -> ())?, most: number?, leaves: { string }?)
	local longest = most or 20
	local may = leaves or {}
	local sounds = Config.get("Frights").Sounds
	for _, calm in { false, true } do
		local how = name .. (if calm then " (less motion)" else "")
		local before: { [Instance]: any }
		local s, reel = make(calm)
		assert(reel, how .. ": it had no room")
		before = photograph(s.root)
		local long = Stage.run(s, reel, longest + 1, each)
		assert(long <= longest, ("%s: it does not end (%.0f s)"):format(how, longest))
		Stage.run(s, nil, 3)
		-- (what it made itself is not part of the photograph: only what was there)
		local rest = leftOver(s, before, may)
		assert(not rest, how .. ", when it is over: " .. tostring(rest))
		assert(#s.refused == 0, how .. ": the light may not change like this: " .. table.concat(s.refused, "; "))
		assert(s.near <= 0.62, ("%s: a body was nearer than 2 studs for %.2f s"):format(how, s.near))
		assert(s.nearest > 0.85, ("%s: %s came to %.2f studs"):format(how, s.nearestName, s.nearest))
		assert(s.nearest >= 3 or NEAR[s.nearestName], how .. ": " .. s.nearestName .. " may not come so near")
		assert(not calm or (s.jolts == 0 and s.kicks == 0), how .. ": the picture is thrown about")
		for _, one in s.all do
			local row = sounds[one.name]
			assert(row, how .. ": there is no sound named " .. one.name)
			local loud = row.Volume * one.share * (row.Peak or 1)
			assert(loud <= 0.61 or not row.Peak, ("%s: %s at %.2f"):format(how, one.name, loud))
			local where = one.where
			if typeof(where) == "Vector3" then
				assert(where.X == where.X and where.Magnitude < 5000, how .. ": " .. one.name .. " comes from nowhere")
			elseif type(where) == "string" then
				assert(where == "left" or where == "right" or where == "behind", how .. ": which ear is " .. where)
			else
				assert(typeof(where) == "Instance", how .. ": " .. one.name .. " from " .. typeof(where))
			end
		end
		local took = long
		Stage.close(s)

		-- broken off, at twelve moments
		for i = 1, 12 do
			local at = took * (i - 0.5) / 12
			local s2, reel2 = make(calm)
			local before2 = photograph(s2.root)
			if Stage.run(s2, reel2, at, each) == math.huge then
				Reel.stop(reel2)
				Dark.lift(0.3)
				Stage.run(s2, nil, 1.6)
				local rest2 = leftOver(s2, before2, may)
				assert(not rest2, ("%s, broken off after %.1f s: %s"):format(how, at, tostring(rest2)))
			end
			Stage.close(s2)
		end
	end
end

return Stage
