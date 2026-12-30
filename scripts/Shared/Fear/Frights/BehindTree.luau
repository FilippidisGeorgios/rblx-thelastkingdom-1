--!strict
--[[
	Frights.BehindTree (2026-12-30)
	THE TREE THAT TURNS ITS HEAD. Beside the way stands a trunk that is thick enough, and somebody is at it.

	THE FIRST TIME somebody is behind it. Everything goes by how far they are, so it is the same for one who walks and one who runs:
	    18 studs          a face beside the trunk, laid on one side, a hand on the bark. It does not move. It looks at them
	    they walk on      13 studs: it leans out after them, over the way, as far as it can, an open hand before it. When they are past,
	                      somebody runs up behind them, four steps, and breathes. Whoever turns round sees nobody there. Only back at
	                      the tree it looks out, on the other side now, and lays its head over
	    they stand still  it draws back behind the trunk, the hand last. Two hands come round the trunk, one on either side, and hold
	                      it. Then the face again, on the other side; the light sinks over it, and nobody is at the tree. A moment
	                      later it looks round THEM as it looked round its tree: a hand, and then the face
	    they go to look   its face comes round the edge before theirs does. Black. Nobody
	THE SECOND TIME it does not hide. It stands with its back to the trunk, burned as black as the bark, and nobody sees it before its
	head goes with them.
	    they walk on      a step behind them, dry wood at their ear. Nobody is there, and nobody is at the tree
	    they stand still  it lifts an arm and points at something behind them. Whoever looks there sees nothing; and then only a tree.
	                      Whoever does not look hears it come, while the light sinks
	THE THIRD TIME it is up on the trunk, its head down, and comes down it: a pull, a rest, a pull, quicker the nearer they come. When
	its face is as high as theirs it turns it the right way up, and lets go. If they are past by then, something heavy falls behind them.
	THE FOURTH TIME three of them look out from behind one trunk.

	With "less motion" it leans slowly, and nothing comes at their face: the light sinks over it.

	The trunks are the unseen ones that are solid (`Trunk`, tools/ForestDress), of the trees whose stem is bare as high as a head.

	Location: ReplicatedStorage.Shared.Fear.Frights.BehindTree
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Shades = require(Fear.Shades)

local BehindTree = {}

local UP, LEVEL = Vector3.yAxis, Vector3.new(1, 0, 1)
local PALE = Color3.fromRGB(168, 178, 196)
local AWAY = CFrame.new(0, -320, 0)

-- which trunk
local TREES = "MeshTrees"
local STEMS = { Fir1 = true, Fir3 = true, Fir5 = true, Fir6 = true } -- (the other firs have branches down to the ground)
local THICK = 1.25 -- studs through: it hides one who stands sideways
local AHEAD, BESIDE = { 10, 23 }, { 2.4, 11 } -- where it stands from their eyes
local BEST = Vector3.new(16, 0, 5.5) -- and where it would be best
local TALL = 11 -- one that something can come down on

-- how it stands behind it
local DEEP = 0.8 -- studs behind the middle of the trunk
local HANGS = 2.35 -- from its hips to the middle of its head
local HIGH = 4.95 -- its face over the ground, as it stands and leans
local OUT, ROLL = 0.42, 19 -- the middle of its face past the edge of the trunk, and how far it leans for that (degrees)
local LAID = 14 -- and how far its head is laid on one side besides
-- and how it leans out after them: about its feet, which come to the edge of the trunk
local LONG = 5.2 -- from its feet to its face
local STEPS = 0.9
local FALLS, FORE, BENDS = 13, 16, 22 -- so much farther out, toward them, and its back bent besides (degrees)

-- when (studs from the trunk; seconds)
local SHOWS, LEANS_AT = 18, 13
local LEAN = 0.2
local NOTICED = 0.9 -- one who stands has looked at it so long
local BACK = 0.24 -- it draws back within
local MEETS = 3.4 -- so near the bark they come to look behind it
local QUICK, HELD = 0.12, 0.36
local STARES = 1.4 -- they stand and look at the trunk so long
local PICTURE, PASSED = 62, 0.2 -- degrees from the middle: it is out of the picture; so long
local PATIENCE = 8

-- the second time
local WAKES, TURNS = 14, 0.35 -- its head comes to them: so far from the trunk, within
local POINTS = 0.8 -- one who stands has looked at it so long
-- the third
local OVER = 4.4 -- its face is so high over theirs at first
local PULL, REACH, CREEPS = 0.1, 1.5, 0.95 -- one pull: seconds; studs, when they walk and when they stand

type Tree = { at: Vector3, wide: number, high: number } -- its foot, half its thickness, how high it is bare
type One = {
	s: Shades.Shade,
	side: number, -- 1: it looks out on the right of the picture, -1: on the left
	y: number, -- how high its face is
	down: boolean, -- its head is down
	roll: number,
	k: number, -- 0 behind the trunk .. 1 its face is out
	goes: number, -- where k is going, and how fast (in a second)
	quick: number,
	l: number, -- 0 .. 1 it leans out after them
	g: number, -- 0 .. 1 both its hands are on the bark
	high: number, -- how much higher than its face its hand is on the side where it looks out (the other hand: -0.6 less this)
	tilt: number,
}
type Scene = { w: Fright.World, r: Reel.Reel, tree: Tree, side: number, ones: { One }, face: Vector3, glow: any, near: number }

local last: Instance? = nil -- the tree of the last time

--==========================================================================
-- THE TREE
--==========================================================================
local function level(v: Vector3): Vector3
	local flat = v * LEVEL
	return if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
end

-- The trunk that stands best for it; and the side on which it can look out (that of the way first).
local function choose(w: Fright.World, tall: number): (Tree?, number)
	local folder = w.find(TREES)
	if not folder then
		return nil, 1
	end
	local eye = w.eye()
	local from, way = eye.Position, level(eye.LookVector)
	local right = way:Cross(UP)
	local list: { { score: number, part: BasePart, aside: number } } = {}
	for _, tree in folder:GetChildren() do
		local part = tree:FindFirstChild("Trunk")
		if part and part:IsA("BasePart") and part.Size.Y >= THICK and part.Size.X >= tall and tree ~= last then
			local to = (part.Position - from) * LEVEL
			local ahead, aside = to:Dot(way), to:Dot(right)
			local look = tree:GetAttribute("Look")
			if ahead > AHEAD[1] and ahead < AHEAD[2] and math.abs(aside) > BESIDE[1] and math.abs(aside) < BESIDE[2]
				and (type(look) ~= "string" or string.find(look, "^Oak") or STEMS[look]) then
				table.insert(list, { score = math.abs(ahead - BEST.X) + math.abs(math.abs(aside) - BEST.Z), part = part, aside = aside })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.score < b.score
	end)
	for i = 1, math.min(#list, 3) do
		local p = list[i].part
		-- (its foot stands half a stud in the ground)
		local at = Vector3.new(p.Position.X, p.Position.Y - p.Size.X / 2 + 0.5, p.Position.Z)
		if math.abs(at.Y - w.feet().Y) < 4 then
			local to = level(at - from)
			for _, side in { -math.sign(list[i].aside), math.sign(list[i].aside) } do
				local face = at + to * DEEP + to:Cross(UP) * side * (p.Size.Y / 2 + 0.7) + UP * HIGH
				if not w.cast(from, face - from) then
					last = p.Parent
					return { at = at, wide = p.Size.Y / 2, high = p.Size.X }, side
				end
			end
		end
	end
	return nil, 1
end

local function far(c: Scene): number
	return ((c.tree.at - c.w.eye().Position) * LEVEL).Magnitude
end

-- Degrees (level) between where they look and the trunk.
local function aside(c: Scene): number
	local eye = c.w.eye()
	return math.deg(math.acos(math.clamp(level(eye.LookVector):Dot(level(c.tree.at - eye.Position)), -1, 1)))
end

-- The bark, `high` studs over the ground, on the side of the eyes.
local function bark(c: Scene, high: number): Vector3
	local t = c.tree
	return t.at + level(c.w.eye().Position - t.at) * t.wide + UP * high
end

--==========================================================================
-- THOSE AT IT
--==========================================================================
-- BEHIND THE TRUNK. Where it is at this picture. It is reckoned from their eyes each time: so it is hidden from wherever they look, and
-- looks out past the edge that they see.
local function draw(c: Scene, o: One)
	local t, s = c.tree, o.s
	local eye = c.w.eye().Position
	local to = (t.at - eye) * LEVEL
	local d = math.max(to.Magnitude, t.wide + 0.6)
	local u = level(to)
	local v = u:Cross(UP) * o.side
	local k, l = Fright.ease(o.k), Fright.ease(o.l)
	local edge = math.min((d + DEEP) * t.wide / math.sqrt(d * d - t.wide * t.wide), t.wide * 2)
	local down = if o.down then -1 else 1
	local roll = if o.down then 180 - o.roll * k else o.roll * k
	local turn = CFrame.fromAxisAngle(u, math.rad(roll) * o.side)
	local up = turn:VectorToWorldSpace(UP)
	local head = t.at + u * DEEP + v * ((edge + OUT) * k) + UP * o.y
	if l > 0 then
		local foot = head - up * LONG + v * (STEPS * l)
		turn = CFrame.fromAxisAngle(u:Cross(UP), math.rad(FORE * down * l)) * CFrame.fromAxisAngle(u, math.rad(roll + FALLS * down * l) * o.side)
		up = turn:VectorToWorldSpace(UP)
		head = foot + up * LONG
	end
	head += (eye - head).Unit * 1.5 * c.near
	-- (it stands sideways behind the trunk, turns its chest to it to hold it, and to them when it looks out)
	local yaw = math.rad((75 - 75 * o.g) * (1 - k) + (35 - 20 * l) * k)
	local chest = turn:VectorToWorldSpace(v * math.sin(yaw) - u * math.cos(yaw))
	local root = head - up * HANGS
	s.real = CFrame.lookAt(root, root + chest, up)
	s.tilt, s.lean = -o.side * o.tilt, -o.side * BENDS * l
	-- the hand on the side where it looks out comes before the face, and goes after it. When it leans far out, that one is stretched
	-- out to them, and the other holds the trunk
	local near, other = if o.side > 0 then "Left" else "Right", if o.side > 0 then "Right" else "Left"
	-- (`round`: how far it has come round the trunk to their side of it, in degrees)
	local function on(side: Vector3, high: number, weight: number, round: number): any
		local a = math.rad(round)
		local out, along = side * math.cos(a) - u * math.sin(a), -u * math.cos(a) - side * math.sin(a)
		return { at = t.at + out * (t.wide + 0.2) + UP * high, fingers = along + UP * (0.25 * down), palm = -out, weight = weight }
	end
	local holds = 10 + 34 * o.g * (1 - k)
	local hand = on(v, o.y + o.high * down, math.clamp(math.max(o.k * 2, o.g), 0, 1), holds)
	s.hands = { [near] = hand }
	if l > 0 then
		-- (open, its palm to their eyes: so it is known for a hand)
		local reach = (eye - head).Unit
		hand.at = hand.at:Lerp(head - up * 0.9 + v * 1.25 + reach * 1.7, l)
		hand.fingers, hand.palm = hand.fingers:Lerp(UP * 0.8 + v * 0.35 + reach * 0.45, l), hand.palm:Lerp(reach, l)
		s.hands[other] = on(v, o.y - 1.9 * down, l, 10)
	elseif o.g > 0 then
		s.hands[other] = on(-v, o.y - (0.6 + o.high) * down, math.clamp(o.g * 1.6 - 0.6, 0, 1), holds)
	end
	s.open = { [near] = -0.35 - 0.65 * l, [other] = -0.35 }
	if o == c.ones[1] then
		c.face = head
	end
end

-- ON THE BARK, its back to it; `n`: where its chest looks. `arms`: 0 its hands hold the trunk behind it .. 1 the one of them (`one`),
-- or both, are stretched at `at`.
local function against(c: Scene, o: One, n: Vector3, roll: number, off: number, arms: number, at: Vector3, one: string?)
	local t, s = c.tree, o.s
	local down = if o.down then -1 else 1
	local up = CFrame.fromAxisAngle(n, math.rad(roll)):VectorToWorldSpace(UP * down)
	local v = n:Cross(UP) * down -- (to its left)
	local head = t.at + n * (t.wide + 0.85 + off) + UP * o.y
	local root = head - up * HANGS - n * (off * 0.7)
	s.real = CFrame.lookAt(root, root + n, (head - root - n * 0.15).Unit)
	s.tilt = o.tilt
	s.hands, s.open = {}, {}
	for name, side in { Left = v, Right = -v } :: { [string]: Vector3 } do
		local high = o.y - (if o.down then (if name == "Left" then 0.7 else 0.1) else 2.5) + (if o.down then 0.5 * math.sign(roll) * (if name == "Left" then 1 else -1) else 0)
		local hold = t.at + (side - n * 0.18).Unit * (t.wide + 0.14) + UP * high
		local share = if not one or one == name then arms else 0
		local shoulder = head - up * 0.9 + side * 0.6
		local reach = (at - shoulder).Unit
		s.hands[name] = {
			at = hold:Lerp(shoulder + reach * 2.6, share),
			fingers = (-UP * 0.6 + side * 0.4 - n * 0.4):Lerp(reach, share),
			palm = (-side):Lerp(if one then -UP else reach:Cross(side), share),
			weight = 1,
		};
		(s.open :: any)[name] = -0.3 - (if one then 0 else 0.7) * share
	end
	c.face = head
end

-- The light that shows the first of them (it stands a little before its face, and under it), or what is at `at`.
local function light(c: Scene, at: Vector3?)
	if c.glow then
		local face = at or c.face
		c.glow.point.WorldPosition = face + (c.w.eye().Position - face).Unit * 1.7 - UP * 0.8
	end
end

local function shine(c: Scene, bright: number, at: Vector3?)
	if not c.glow then
		c.glow = c.w.shades.glow(c.face, PALE, 6.5, bright)
		light(c, at)
	end
end

local function dull(c: Scene, seconds: number)
	if c.glow then
		c.glow.off(seconds)
		c.glow = nil
	end
end

-- All those behind it, a picture later.
local function step(c: Scene, dt: number)
	for _, o in c.ones do
		o.k = if o.k < o.goes then math.min(o.goes, o.k + dt * o.quick) else math.max(o.goes, o.k - dt * o.quick)
		draw(c, o)
	end
	light(c)
end

local function nobody(c: Scene, fade: number?)
	dull(c, fade or 0.1)
	for _, o in c.ones do
		c.w.shades.away(o.s)
	end
	table.clear(c.ones)
end

-- One more of them at the trunk.
local function put(c: Scene, name: string, side: number, y: number, down: boolean?): One?
	local w, t = c.w, c.tree
	local s = w.shades.body(name)
	if not s then
		return nil
	end
	w.shades.put(s, t.at + level(t.at - w.eye().Position) * DEEP, w.eye().Position, "undead_shambler", 2)
	s.looks, s.stare = false, 1
	local o: One = {
		s = s, side = side, y = y, down = down == true, roll = ROLL, k = 0, goes = 0, quick = 1 / BACK, l = 0, g = 0, high = -1.1, tilt = LAID,
	}
	table.insert(c.ones, o)
	return o
end

local function over(c: Scene, at: number)
	c.r:at(math.max(0, at - 1.2), function()
		c.w.hush(false)
	end)
	c.r:ends(at)
end

-- Black, `at` seconds from now, and in the black they go.
local function black(c: Scene, at: number, sound: string)
	local w, r = c.w, c.r
	r:at(at, function()
		w.dark.dim(0, 0.45, 1, if w.calm then 0.6 else 0.04)
	end)
	local dark = at + (if w.calm then 0.65 else 0.07)
	r:during(at, dark, function()
		-- (the light sinks slowly for some, and they walk on: into nobody)
		if (c.face - w.eye().Position).Magnitude < 3.1 and w.calm then
			nobody(c, 0.05)
		end
	end)
	r:at(dark, function()
		nobody(c, 0.05)
		w.say(sound, bark(c, 1), 1)
	end)
	over(c, at + 3)
end

-- Somebody is behind them, and comes nearer: `many` steps, from `from` on.
local function comes(c: Scene, at: number, many: number, from: Vector3)
	local w = c.w
	for i = 1, many do
		c.r:at(at + (i - 1) * 0.15, function()
			local to = w.feet() - level(w.eye().LookVector) * 3
			w.say("BareStep", from:Lerp(to, i / many), 0.7 + 0.4 * i / many)
		end)
	end
end

--==========================================================================
-- THE FIRST AND THE FOURTH: behind it
--==========================================================================
-- They have come to look behind it, or run into its arm: its face is there before theirs.
local function meets(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	shine(c, 1.6)
	-- (it is out already: then its hand is before their face, and that is enough)
	local quick = if w.calm then 0.5 else QUICK
	local held = quick + (if c.ones[1].l > 0.5 then 0 else HELD)
	local from = {}
	for i, o in c.ones do
		o.goes, o.quick = 1, 1 / quick
		from[i] = o.l
	end
	r:at(quick * 0.6, function()
		w.say("CrySoft", c.face, 1)
		Fright.strike(w, 2.2, 3 * c.side, 1)
	end)
	r:during(0, held, function(_, t, dt)
		for i, o in c.ones do
			c.near = if w.calm then 0 else math.min(1, t / quick)
			o.l = math.max(from[i], 0.35 * math.min(1, t / quick))
			o.tilt = LAID + (if t > quick and not w.calm then 8 * math.sin(t * 90 + i) else 0)
		end
		step(c, dt)
	end)
	black(c, held, "Leaves")
end

local behind: (c: Scene) -> ()
local holds: (c: Scene) -> ()

local function close(c: Scene): boolean
	return far(c) < c.tree.wide + MEETS and aside(c) < 50
end

-- It is behind the trunk, and they do not see it. What do they do?
local function waits(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	dull(c, 0.08)
	local still, past = 0, 0
	r:during(0, PATIENCE, function(k, _, dt)
		step(c, dt)
		local off = aside(c)
		still = if w.speed() < 2 and off < PICTURE then still + dt else 0
		past = if off > PICTURE then past + dt else 0
		if close(c) then
			meets(c)
		elseif past > PASSED then
			behind(c)
		elseif still > STARES then
			holds(c)
		elseif k >= 1 then
			-- (they go round and round it, and there is nobody)
			nobody(c)
			r:cut()
			r:at(0, function()
				w.say("Twig", c.tree.at + level(c.tree.at - w.eye().Position) * 14, 1)
			end)
			over(c, 1.5)
		end
	end)
end

-- It is behind THEM now; and as it looked round its tree it looks round them: a hand, and then the face.
local function rounds(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	local o = c.ones[1]
	local from, way = w.eye().Position, level(w.eye().LookVector)
	local v = way:Cross(UP) * o.side
	if w.cast(from, (v + way * 0.5) * 3.4) then
		v = -v -- (a tree beside them, or a wall)
	end
	if w.cast(from, (v + way * 0.5) * 3.4) then
		nobody(c)
		over(c, 1.3)
		return
	end
	local side = way:Cross(UP):Dot(v)
	local function round(degrees: number): Vector3
		return way * math.cos(math.rad(degrees)) + v * math.sin(math.rad(degrees))
	end
	local function show(k: number, on: number)
		local a, up = 88 - 50 * Fright.ease(k) - 9 * on, (UP - v * 0.6 - round(38) * 0.1).Unit
		local head = from + round(a) * (2.35 - 0.2 * on) + UP * 0.05
		local root = head - up * HANGS
		o.s.real = CFrame.lookAt(root, root - round(a), up)
		o.s.tilt, o.s.lean = side * 12, 0
		o.s.hands = { [if side > 0 then "Right" else "Left"] = {
			at = from + round(a - 17) * 2.3 - UP * 0.7, fingers = (UP * 0.8 - v * 0.5).Unit, palm = -round(a), weight = 1,
		} }
		c.face = head
		light(c)
	end
	show(0, 0)
	shine(c, 0.75)
	r:during(0, 0.62, function(_, t)
		show(math.min(1, t / 0.3), math.max(0, t - 0.3) / 0.32)
	end)
	r:at(0.04, function()
		w.say("BreathIn", c.face, 1.6)
	end)
	r:at(0.27, function()
		w.say("CrySoft", c.face, 1)
		Fright.strike(w, 1.4, 4 * side, 1)
	end)
	black(c, 0.62, "BareStep")
end

-- They stand and look at the trunk: two hands hold it. Then the face, on the other side.
function holds(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	r:at(0, function()
		w.say("Nails", bark(c, 4), 1)
		shine(c, 2.4, bark(c, 5))
	end)
	r:at(0.42, function()
		w.say("Nails", bark(c, 5.5), 1)
	end)
	r:at(1.6, function()
		for _, o in c.ones do
			-- (at the edge of the picture they would not see the other side. Its hands stay where they are)
			if aside(c) < 38 then
				o.side, o.high = -o.side, -0.6 - o.high
			end
			o.goes, o.quick, o.tilt = 1, 1 / 1.1, LAID + 14
		end
		w.say("Creak", bark(c, 5), 0.5)
	end)
	local seen = 0
	r:during(0, 7, function(k, t, dt)
		for _, o in c.ones do
			o.g = math.min(1, t / 0.7)
		end
		step(c, dt)
		light(c, bark(c, 5):Lerp(c.face, math.clamp((t - 1.6) / 0.8, 0, 1)))
		if t > 2.7 and Fright.sees(w, c.face, 50) then
			seen += dt
		end
		if close(c) and t > 1.6 then
			meets(c)
		elseif seen > 1 or k >= 1 then
			-- the light sinks over it, and it is not there any more
			r:cut()
			r:at(0, function()
				w.dark.dim(0.05, 0.4, 1.4, 0.8)
				w.say("Breath", c.face, 1)
				dull(c, 0.8)
			end)
			r:during(0, 0.85, function(_, _, d)
				step(c, d)
			end)
			r:at(0.86, function()
				for i = #c.ones, 2, -1 do
					w.shades.away(c.ones[i].s)
					table.remove(c.ones, i)
				end
				c.ones[1].s.real = AWAY
				if w.calm then
					nobody(c)
				end
			end)
			if w.calm then
				over(c, 3)
			else
				r:at(3.2, function()
					rounds(c)
				end)
			end
		end
	end)
end

-- They are past it, or have turned from it: somebody runs up behind them. Whoever turns round sees it, back at the tree.
function behind(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	dull(c, 0.05)
	for _, o in c.ones do
		o.side = -o.side
		o.k, o.goes, o.l, o.g, o.tilt = 1, 1, 0.35, 0, LAID
	end
	comes(c, 0.3, 4, c.tree.at)
	r:at(0.95, function()
		w.say("Breath", "behind", 1.3)
		shine(c, 1)
	end)
	local seen = 0
	r:during(0, 6, function(k, _, dt)
		step(c, dt)
		if Fright.sees(w, c.face, 56) then
			seen += dt
		end
		if k >= 1 then
			nobody(c)
			r:cut()
			r:at(0.1, function()
				w.say("BareStep", "behind", 1)
			end)
			over(c, 1.6)
		elseif seen > 0.45 then
			r:cut()
			r:at(0, function()
				w.say("Neck", c.face, 1)
			end)
			r:during(0, 0.95, function(_, t, d)
				for _, o in c.ones do
					o.tilt = LAID - (LAID + 32) * math.min(1, t / 0.14)
				end
				step(c, d)
			end)
			r:at(0.95, function()
				for _, o in c.ones do
					o.goes, o.quick = 0, 1 / BACK
				end
				w.say("ScratchOne", bark(c, 4), 1)
			end)
			r:during(0.95, 0.95 + BACK, function(p, _, d)
				for _, o in c.ones do
					o.l = 0.35 * (1 - p)
				end
				step(c, d)
			end)
			r:at(0.96 + BACK, function()
				nobody(c, 0.05)
			end)
			over(c, 3)
		end
	end)
end

-- It draws back behind the trunk, the hand last; and then waits what they do.
local function back(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	w.say("ScratchOne", bark(c, 4), 1)
	local from = c.ones[1].l
	for _, o in c.ones do
		o.goes, o.quick = 0, 1 / BACK
	end
	r:during(0, BACK, function(k, _, dt)
		for _, o in c.ones do
			o.l = from * (1 - k)
		end
		step(c, dt)
	end)
	r:at(BACK, function()
		waits(c)
	end)
end

-- They walk on: it leans out after them, as far as it can, a hand stretched out over the way.
local function leans(c: Scene)
	local w, r = c.w, c.r
	r:cut()
	r:at(0, function()
		w.say("BreathIn", c.face, 1.6)
		w.say("Branch", bark(c, 5), 0.8)
	end)
	r:at(0.1, function()
		Fright.strike(w, 0.9, 1.4 * c.side, 0.5)
	end)
	local past, stood = 0, 0
	r:during(0, PATIENCE, function(k, t, dt)
		for _, o in c.ones do
			o.goes, o.quick = 1, 1 / 0.15
			o.l = math.min(1, t / (if w.calm then 0.7 else LEAN))
			o.tilt = LAID - 10 * o.l + 30 * math.clamp((t - 0.6) / 0.16, 0, 1)
		end
		step(c, dt)
		past = if aside(c) > PICTURE and Fright.unseen(w, c.face, PICTURE) then past + dt else 0
		stood = if w.speed() < 5 then stood + dt else 0
		-- (sooner if they come straight at it: a moment later its face is out of the picture)
		if close(c) or (c.face - w.eye().Position).Magnitude < 3.5 + w.speed() * (if aside(c) < 30 then 0.25 else 0.1) then
			meets(c)
		elseif past > 0.12 then
			behind(c)
		elseif stood > 0.8 or k >= 1 then
			back(c)
		end
	end)
end

-- A face beside the trunk; the fourth time one comes after another.
local function looksOut(c: Scene)
	local w, r = c.w, c.r
	for i, o in c.ones do
		if i == 1 then
			o.k, o.goes = 1, 1
		else
			r:at(0.1 + 0.28 * (i - 1), function()
				o.goes, o.quick = 1, 1 / 0.2
				w.say("Neck", bark(c, o.y), 1)
			end)
		end
	end
	step(c, 0)
	local seen, shown = 0, false
	r:during(0, PATIENCE, function(k, t, dt)
		step(c, dt)
		local d = far(c)
		if not shown and (d < SHOWS or t > 0.9) then
			shown = true
			shine(c, 1)
			w.say("Nails", bark(c, 4), 1)
		end
		if shown and t > 0.3 * #c.ones and Fright.sees(w, c.face, 40) then
			seen += dt
		end
		if w.speed() > 5 and d < LEANS_AT then
			leans(c)
		elseif seen > NOTICED or aside(c) > PICTURE or k >= 1 then
			back(c)
		end
	end)
end

--==========================================================================
-- THE SECOND: before it
--==========================================================================
local function stands(c: Scene)
	local w, r = c.w, c.r
	local o = c.ones[1]
	-- it looks at the piece of the way that they come along
	local eye = w.eye()
	local way = level(eye.LookVector)
	local on = eye.Position + way * math.max(0, (c.tree.at - eye.Position):Dot(way) - 5)
	local n = level(on - c.tree.at)
	local arm = 0
	o.tilt = 0

	local function show(dt: number, goes: number, over: Vector3)
		arm = if arm < goes then math.min(goes, arm + dt / 0.55) else arm
		o.s.stare = Fright.ease(o.k)
		o.s.bow = 12 * (1 - o.s.stare)
		against(c, o, n, 0, 0, Fright.ease(arm), over, if c.side > 0 then "Left" else "Right")
		light(c)
	end
	-- (what it points at is behind them, on the side of the way: so its arm is seen from the side)
	local function there(): Vector3
		local to = level(w.eye().Position - c.face)
		return c.face + (to * 0.5 - to:Cross(UP) * c.side * 0.85) * 12 + UP
	end

	local function leaves()
		r:cut()
		nobody(c, 0.05)
		r:at(0.25, function()
			w.say("BareStep", w.feet() - level(w.eye().LookVector) * 5, 1.1)
		end)
		r:at(0.7, function()
			w.say("Rope", "behind", 1)
		end)
		r:at(1.15, function()
			w.say("Breath", "behind", 1.2)
		end)
		over(c, 2.6)
	end

	-- they come at it: its arms are there first
	local function grabs()
		r:cut()
		dull(c, 0)
		shine(c, 1.6)
		r:at(0.03, function()
			w.say("CrySoft", c.face, 1)
			Fright.strike(w, 2, -2.4, 1)
		end)
		r:during(0, 0.11, function(k)
			o.s.stare, o.s.bow = 1, 0
			against(c, o, n, 0, if w.calm then 0 else 0.3 * k, if w.calm then 0 else k, w.eye().Position)
			light(c)
		end)
		black(c, 0.11, "Leaves")
	end
	local function touched(): boolean
		return (c.face - w.eye().Position).Magnitude < 3.4 + w.speed() * 0.2
	end

	local function points()
		r:cut()
		dull(c, 0)
		shine(c, 1.7) -- (they stand far from it)
		r:at(0, function()
			w.say("Rope", c.face, 0.9)
		end)
		local round = 0
		r:during(0, 3.4, function(k, _, dt)
			show(dt, 1, there())
			round = if aside(c) > PICTURE then round + dt else 0
			if touched() then
				grabs()
			elseif round > 0.12 then
				-- they look there: there is nothing. And then there is only a tree
				r:cut()
				nobody(c, 0.05)
				r:at(0.9, function()
					w.say("Leaves", c.tree.at, 0.9)
				end)
				over(c, 2.6)
			elseif k >= 1 then
				-- they do not look round: it comes, while the light sinks
				r:cut()
				r:at(0, function()
					w.dark.dim(0.04, 0.7, 1.2, 0.6)
				end)
				r:during(0, 0.65, function(_, _, d)
					show(d, 1, there())
				end)
				r:at(0.66, function()
					nobody(c, 0.05)
				end)
				comes(c, 0.7, 3, w.feet() + level(w.feet() - c.tree.at) * 9)
				r:at(1.3, function()
					w.say("Breath", "behind", 1.3)
				end)
				over(c, 3.2)
			end
		end)
	end

	show(0, 0, there())
	local woke, looked, past = false, 0, 0
	r:during(0, 12, function(k, _, dt)
		local off = aside(c)
		looked = if w.speed() < 5 and off < 40 then looked + dt else 0
		if not woke and ((far(c) < WAKES and off < PICTURE - 6) or looked > 0.7) then
			woke, looked = true, 0
			w.say("Rope", bark(c, 5), 1)
		end
		if woke then
			o.k = math.min(1, o.k + dt / TURNS)
			shine(c, 0.8)
		end
		show(dt, 0, there())
		past = if off > PICTURE then past + dt else 0
		if touched() then
			grabs()
		elseif past > PASSED then
			leaves()
		elseif woke and looked > POINTS then
			points()
		elseif k >= 1 then
			r:cut()
			r:at(0, function()
				w.dark.dim(0.05, 0.5, 1.2, 0.8)
			end)
			r:at(0.85, function()
				nobody(c, 0.05)
			end)
			over(c, 2.6)
		end
	end)
end

--==========================================================================
-- THE THIRD: down it
--==========================================================================
local function climbs(c: Scene)
	local w, r = c.w, c.r
	local o = c.ones[1]
	o.tilt = 0
	local n = level(w.eye().Position - c.tree.at)
	local lean, off = 13, 0
	-- how low it comes: as high as their eyes, or a little higher
	local function lowest(): number
		return math.max(3.2, w.eye().Position.Y - c.tree.at.Y + 0.35)
	end
	local top = math.min(lowest() + OVER, c.tree.high - 1)
	o.y = top

	local function show(arms: number)
		against(c, o, n, lean, off, arms, w.eye().Position)
		light(c)
	end

	-- its face is as high as theirs: it turns it the right way up, and lets go
	local function turns()
		r:cut()
		r:at(0, function()
			w.say("Neck", c.face, 1)
		end)
		r:during(0, 0.75, function(k, t)
			o.tilt = 180 * Fright.ease(math.min(1, t / 0.24))
			show(0)
			if k >= 1 or (c.face - w.eye().Position).Magnitude < 3.2 + w.speed() * 0.2 then
				r:cut()
				r:at(0, function()
					w.say("CrySoft", c.face, 1)
					Fright.strike(w, 2.4, 3 * c.side, 1)
				end)
				r:during(0, 0.13, function(p)
					off = if w.calm then 0 else 0.9 * p
					show(if w.calm then 0 else p)
				end)
				-- it falls; and in the dark it runs at them, and by
				local dark = if w.calm then 0.7 else 0.13
				black(c, 0.13, "BodyDown")
				comes(c, dark + 0.42, 4, c.tree.at)
				r:at(dark + 1.2, function()
					w.say("Breath", "behind", 1.3)
				end)
			end
		end)
	end

	-- they are past it: something heavy falls behind them
	local function drops()
		r:cut()
		nobody(c, 0.05)
		r:at(0.12, function()
			w.say("BodyDown", c.tree.at + level(w.feet() - c.tree.at) * 2, 1.2)
			w.rumble(0.6)
		end)
		comes(c, 0.75, 3, c.tree.at)
		over(c, 3)
	end

	show(0)
	local from, to, fromN, toN, leanFrom = o.y, o.y, n, n, lean
	local p, rest, pulls, past = 1, 0.25, 0, 0
	r:during(0, 12, function(k, t, dt)
		local eye = w.eye().Position
		local d, walks = far(c), w.speed() > 5
		local low = lowest()
		if p < 1 then
			p = math.min(1, p + dt / PULL)
			o.y = from + (to - from) * Fright.ease(p)
			n = level(fromN:Lerp(toN, p))
			lean = leanFrom - 2 * leanFrom * p
			if p >= 1 then
				rest = if walks then 0.04 else 0.42
			end
		else
			rest -= dt
			-- how low it wants to be: the nearer they are, the lower; and down it comes in any case when they stand
			local want = if walks then low + (top - low) * math.clamp((d - 9) / 6.5, 0, 1) else low
			if rest <= 0 and o.y - want > 0.25 then
				p, pulls = 0, pulls + 1
				from, to, fromN, toN, leanFrom = o.y, math.max(low, o.y - (if walks then REACH else CREEPS)), n, level(eye - c.tree.at), lean
				w.say("Nails", bark(c, o.y - 1), 1)
				if pulls % 2 == 1 then
					w.shades.crumbs(bark(c, math.min(5.6, o.y - 1)), 5, level(eye - c.tree.at))
				end
			end
		end
		if d < SHOWS then
			shine(c, 1)
		end
		show(0)
		past = if aside(c) > PICTURE then past + dt else 0
		if past > 0.12 then
			drops()
		elseif (o.y <= low + 0.3 and p >= 1) or (c.face - eye).Magnitude < 3.4 + w.speed() * 0.2 or k >= 1 then
			turns()
		end
	end)
end

--==========================================================================
function BehindTree.begin(w: Fright.World): Reel.Reel?
	local which = w.seen % 4
	local tree, side = choose(w, if which == 2 then TALL else 0)
	if not tree then
		return nil
	end
	local c: Scene = { w = w, r = Reel.new(), tree = tree, side = side, ones = {}, face = tree.at + UP * HIGH, glow = nil, near = 0 }
	c.r:always(function()
		nobody(c)
		w.hush(false)
	end)
	if which == 1 then
		put(c, "dead_burned", side, HIGH)
	elseif which == 2 then
		put(c, "dead_buried", side, HIGH, true)
	else
		put(c, "dead_buried", side, HIGH)
	end
	if #c.ones == 0 then
		return nil
	end
	w.hush(true)
	if which == 1 then
		stands(c)
	elseif which == 2 then
		climbs(c)
	else
		if which == 3 then
			put(c, "dead_guard", side, HIGH + 1.8)
			put(c, "dead_burned", side, HIGH + 3.5, true)
		end
		looksOut(c)
	end
	return c.r
end

return BehindTree
