--!strict
--[[
	Frights.FeetBehind (2026-12-30)
	THE FEET BEHIND THE TRUNK. In the Hollow a great tree lies along their way, and one sees under it. On its other side, in a strip
	of pale light, stand two bare feet, the hem of a long shirt, two hanging hands. The rest is behind the trunk. When they go along
	it, the feet go with them, a little ahead, as fast as they do. When they stop it stops, half a step late; then it comes back until
	it stands just opposite, and its toes turn to them. When they go on, it goes on. Whoever only walks on comes round the end of the
	trunk and finds nobody; seconds later two bare steps stop close behind.

	THE FIRST TIME, whoever crouches to see who it is, or stands there and looks:
	    0.00     it stands just opposite; no sound any more
	    0.40     it falls on its hands. The face is there, under the trunk, between them, and looks
	    1.30     it draws itself nearer, one hand and then the other
	    2.15     it is out on their side and lays its head on one shoulder
	    2.90     it comes: head first, both hands open, up to their eyes
	    3.35     black
	    3.90     light. Nobody; it has run past them, and one hears whither
	THE SECOND TIME it only stands there, the toes to them, and never takes a step. Look away: nothing. Keep looking: their lantern sinks
	and the pale strip with it, and when a little light comes back it lies on two feet on THEIR side of the trunk. It climbs up
	the shirt; the head hangs, and is lifted; and the light is gone.
	THE THIRD TIME it goes up: without a step, out of sight. Something heavy is on the trunk, bark falls, and when they raise their eyes
	a face has been hanging there, the crown down, for a while.
	THE FOURTH TIME it stands opposite and does nothing at all. The steps that come are behind them. Whoever turns round finds it there.

	With "less motion" nothing comes at them and nothing is thrown: it lies there and looks, and the light goes softly.
	It crosses the trunk only as one tells above, and nobody can be caught by it: it is not there.

	Location: ReplicatedStorage.Shared.Fear.Frights.FeetBehind
]]

local Fear = script.Parent.Parent
local ZombieMotion = require(Fear.Parent.Anim.ZombieMotion)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local FeetBehind = {}

local BODY = "dead_buried" -- a long shirt, bare feet, and one of the two that may come near
local TRUNK = "Places.Hollow.FallenTrunk" -- (each is three parts turned about one line; there are two such trunks)
local PALE = Color3.fromRGB(170, 186, 208) -- the night on the mist behind it
local RUN = ZombieMotion.styleOf("undead_runner", 1)
local UP, LEVEL = Vector3.yAxis, Vector3.new(1, 0, 1)

-- the place, in studs
local BESIDE = 11.5 -- no farther from the middle of the trunk than this they go along it
local BEFORE = 14 -- it may begin so long before its end,
local STILL = 19 -- and as long as so much of it lies before them
local BEHIND = 4.6 -- the feet go so far from the middle of the trunk, on its other side
local OPEN = 2.4 -- so much must be free under it, or no feet are seen
local FIRST = 16 -- it stands so far ahead when it is put there
local END = 6 -- it goes no nearer to the ends of the trunk

-- how it goes with them (seconds; studs a second)
local LONGEST = 18 -- whatever they do
local FASTEST = 27
local ONE_MORE = 0.22 -- it stops so much later than they do
local WAITS = 0.6 -- and stands so long before it comes back,
local BACK = 6.5 -- so fast,
local HURRIES = 14 -- or so fast when they have crouched
local RUNS = 10 -- faster than this it does not walk any more
local WATCHED = 1 -- so long they look at it, standing, until something comes of it
local DUCKED = 0.25 -- and so soon when they crouch
local TOO_NEAR = 7 -- or when they go to it

-- 1: it falls on its hands, it looks, it comes
local STANDS, DROPS, LOOKS = 0.4, 0.36, 0.55
local PULL, PULLS = 0.42, 2 -- how long it takes to draw itself nearer once, and how often it does
local LEFT = 4.9 -- so much is left then between its face and their eyes
local ASKS, TILT = 0.75, 58 -- there it lays its head on one side (degrees)
local PITCH, HIPS, ARMS = 70, 1.1, 1.55 -- how it lies: degrees forward, how high its hips are, and its shoulders at most
local NECK = 18 -- its chest rises when it looks up at them: a neck stops so many degrees short of a right angle
local COMES, SHAKES = 0.28, 0.16 -- the way to their eyes, and how long it is before them
local NEAR, NEARER = 1.9, 1.05
local GONE = 0.55 -- how long it is black then

-- 2: on their side
local STARED = 2.4 -- so long they look at its feet
local LOST = 0.6 -- so long they have not, and it is gone
local BLIND = 0.5 -- the lights sink
local BARE = 1.6 -- and so long a little light climbs up it;
local LIFTS = 0.34 -- and so long before that goes its head is lifted
local BEFORE_THEM = 5.6

-- 3: on the trunk
local UPWARD, RISES = 0.6, 9 -- so long it takes to be gone, so many studs up
local OVER = 0.75 -- how long its head takes to come over the edge
local BENDS = 34 -- it lies on its back there, and its back is bent
local HUNG = 0.55 -- so long nothing moves after they have found it

-- 4: behind them
local STOOD = 5.6

type Log = { part: BasePart, at: Vector3, way: Vector3, rise: number, half: number, thick: number }
type Spot = { key: string, log: Log, way: Vector3, far: Vector3 }
type Scene = { w: Fright.World, r: Reel.Reel, s: any, l: Log, way: Vector3, far: Vector3, side: number, lights: { any }, walks: any }

--==========================================================================
-- THE TRUNK
--==========================================================================
local logs: { Log } = {}
local again = 0 -- (the second one may come into the world later than the first: they are looked for once more when they are near)
local function known(w: Fright.World): { Log }
	if logs[1] and logs[1].part:IsDescendantOf(workspace) then
		if w.now() < again or (w.feet() - logs[1].at).Magnitude > 120 then
			return logs
		end
	end
	logs, again = {}, w.now() + 10
	local first = w.find(TRUNK)
	local hollow = first and first.Parent
	if not (first and hollow) then
		return logs
	end
	for _, p in hollow:GetChildren() do
		if p.Name ~= first.Name or not p:IsA("BasePart") then
			continue
		end
		local have = false
		for _, l in logs do
			have = have or (l.at - p.Position).Magnitude < 1
		end
		local size, turn = p.Size, p.CFrame
		local long = math.max(size.X, size.Y, size.Z)
		local line = if long == size.X then turn.RightVector elseif long == size.Y then turn.UpVector else turn.LookVector
		local level = line * LEVEL
		if not have and level.Magnitude > 0.5 then
			-- (three square beams turned about one line are as thick as their corners)
			local thick = (size.X + size.Y + size.Z - long) / 4 * 1.35
			table.insert(logs, { part = p, at = p.Position, way = level.Unit, rise = line.Y / level.Magnitude, half = long / 2, thick = thick })
		end
	end
	return logs
end

-- Level, square to the trunk, away from `from`; and how far `from` is from its middle.
local function across(l: Log, from: Vector3): (Vector3, number)
	local side = Vector3.new(-l.way.Z, 0, l.way.X)
	local off = (from - l.at):Dot(side)
	return side * (if off > 0 then -1 else 1), math.abs(off)
end

-- The trunk they go along just now.
local function here(w: Fright.World): Spot?
	local feet, look = w.feet(), w.around.way
	for _, l in known(w) do
		local far, off = across(l, feet)
		local toward = look:Dot(l.way)
		if off < l.thick + 0.6 or off > BESIDE or math.abs(toward) < 0.55 or math.abs(feet.Y - l.at.Y) > 14 then
			continue
		end
		local way = if toward > 0 then l.way else -l.way
		local x = (feet - l.at):Dot(way)
		if x < -l.half - BEFORE or x > l.half - STILL then
			continue
		end
		-- (a friend on the other side would stand among the feet)
		local alone = true
		for _, p in w.others() do
			local d = p - l.at
			alone = alone and not (d:Dot(far) > -1 and d.Magnitude < l.half + 10)
		end
		if alone then
			return { key = "trunk", log = l, way = way, far = far }
		end
	end
	return nil
end

function FeetBehind.spot(w: Fright.World): any?
	return if w.speed() > 2.5 then here(w) else nil
end

-- They are near it: nothing great from the clock now.
function FeetBehind.waits(w: Fright.World): boolean
	local l = known(w)[1]
	return l ~= nil and (w.feet() - l.at).Magnitude < 60
end

local function crouched(w: Fright.World): boolean
	return w.facts.crouched == true or w.eye().Position.Y - w.feet().Y < 3.6
end

--==========================================================================
-- WHAT ALL ENDINGS NEED
--==========================================================================
local function along(c: Scene, p: Vector3): number
	return (p - c.l.at):Dot(c.way)
end

-- The middle of the trunk, `x` studs along it.
local function middle(c: Scene, x: number): Vector3
	return c.l.at + c.way * x + UP * (c.l.rise * x * c.way:Dot(c.l.way))
end

-- The ground behind it, `x` studs along it; nil where the trunk lies too low.
local function line(c: Scene, x: number): Vector3?
	local m = middle(c, x)
	local p = m + c.far * BEHIND
	local y = c.w.ground(Vector3.new(p.X, m.Y - 1.5, p.Z))
	return if y and m.Y - c.l.thick - y > OPEN then Vector3.new(p.X, y, p.Z) else nil
end

local function shin(c: Scene): Vector3
	local p = c.s.at.Position
	return Vector3.new(p.X, p.Y - c.s.sole + 0.9, p.Z)
end

-- The pale strip: one light low before it, for the feet, and one high behind it, for the ground. It comes down out of the dark, so
-- that nothing is lit from one picture to the next.
local function light(c: Scene)
	for _, row in { { -1.8, 1.2, 8, 1.9 }, { 3, 4, 12, 1.6 } } do
		local g = c.w.shades.glow(c.s.at.Position + UP * 14, PALE, row[3], row[4]) :: any
		g.far, g.up, g.high = row[1], row[2], 12
		table.insert(c.lights, g)
	end
end

local function lit(c: Scene, dt: number)
	for _, g in c.lights do
		if g.high then
			g.high *= math.exp(-dt * 4)
			g.point.WorldPosition = c.s.at.Position + UP * (g.up - c.s.sole + g.high) + c.far * g.far
		end
	end
end

local function dark(c: Scene, seconds: number)
	for _, g in c.lights do
		g.off(seconds)
	end
	table.clear(c.lights)
end

-- Beyond a walk it runs (the six ways of the dead were made for a few studs a second: at sixteen they are one long lunge).
local function gait(c: Scene, fast: number)
	local motion = c.s.motion
	if motion then
		c.walks = c.walks or motion.style
		motion.style = if fast > RUNS then RUN else c.walks
	end
end

-- Turns it to them, as it stands (its feet follow, one after the other).
local function faces(c: Scene, dt: number, quick: number)
	local at, to = c.s.at.Position, c.w.eye().Position
	c.s.at = CFrame.new(at) * c.s.at.Rotation:Lerp(CFrame.lookAt(at, Vector3.new(to.X, at.Y, to.Z)).Rotation, 1 - math.exp(-dt * quick))
end

-- Two bare steps close behind them, and silence.
local function behindYou(c: Scene, at: number, share: number)
	for i, d in { 4.4, 2.8 } do
		c.r:at(at + (i - 1) * 0.37, function()
			c.w.say("BareStep", c.w.feet() - c.w.around.way * d, share)
		end)
	end
end

-- They have gone by, or away: there is nobody.
local function nobody(c: Scene)
	c.r:cut()
	c.w.shades.away(c.s)
	dark(c, 0.8)
	c.w.hush(false)
	local wait = c.w.random:NextNumber(2.4, 3.8)
	behindYou(c, wait, 1)
	c.r:ends(wait + 1.4)
end

-- Degrees above the level at which their eyes stand, seen from its neck.
local function eyesAbove(c: Scene, neck: Vector3): number
	return math.deg(math.asin(math.clamp((c.w.eye().Position - neck).Unit.Y, -1, 1)))
end

--==========================================================================
-- THE FIRST: it falls on its hands, and comes
--==========================================================================
local function comes(c: Scene)
	local w, r, s, side = c.w, c.r, c.s, c.side
	r:cut()
	s.trip = nil
	gait(c, 0)
	w.hush(true)
	local feet = s.at.Position - UP * s.sole
	local level = (w.eye().Position - feet) * LEVEL
	local ahead = level.Unit
	local turned = CFrame.lookAt(Vector3.zero, ahead).Rotation
	-- (on its hands its head is five studs before its feet)
	local rest = math.clamp(level.Magnitude - 5 - LEFT, 0, 4.6)
	if w.calm or rest < 0.8 then
		rest = 0
	end
	-- the ground there: under its hands, and where it ends
	local function mud(x: number): number
		local p = feet + ahead * x
		return math.clamp(w.ground(Vector3.new(p.X, feet.Y + 0.5, p.Z)) or feet.Y, feet.Y - 2.5, feet.Y + 1)
	end
	local first, last = mud(3.6), mud(3.6 + rest)
	local falls = if w.calm then 1.1 else DROPS
	local pulls = if rest > 0 then PULLS else 0
	local face: any = nil

	-- how far forward it may lie, that its face still finds their eyes
	local pitch = PITCH
	local function chest(dt: number)
		local high = eyesAbove(c, w.shades.head(s) - ahead * 0.4 - UP * 0.35)
		pitch += (math.clamp(90 - NECK - high, 25, PITCH) - pitch) * (1 - math.exp(-dt * 14))
	end
	-- a hand in the mud, its elbow out and up
	local function hand(name: string, x: number, high: number, weight: number)
		local out = if name == "Right" then 1 else -1
		local y = first + (last - first) * math.clamp((x - 4.2) / math.max(rest, 0.1), 0, 1)
		s.hands[name] = {
			at = Vector3.new(feet.X, y + 0.14 + high, feet.Z) + ahead * x + turned.RightVector * out * 1.05,
			fingers = ahead + turned.RightVector * out * 0.35,
			palm = -UP,
			elbow = Vector3.new(0.9 * out, -0.2, 0.7),
			weight = weight,
		}
	end
	-- so it is, `t` seconds after it began to fall
	local function lies(t: number)
		local k = math.clamp(t / falls, 0, 1)
		k = if w.calm then Fright.ease(k) else k * k
		local dip = if t > falls and not w.calm then 0.3 * math.exp(-(t - falls) * 11) * math.sin((t - falls) * 26) else 0
		local come = 0
		local reach, lifted = { Right = 4.2, Left = 4.2 }, { Right = 0, Left = 0 }
		for i = 1, pulls do
			-- a hand goes forward, and the body after it
			local p = math.clamp((t - falls - LOOKS - (i - 1) * PULL) / PULL, 0, 1)
			local name = if (i % 2 == 1) == (side > 0) then "Right" else "Left"
			local goes = math.clamp(p / 0.42, 0, 1)
			reach[name] += (rest / pulls * i + 0.3) * Fright.ease(goes)
			lifted[name] = math.sin(math.pi * goes) * 0.45
			come += rest / pulls * Fright.ease(math.clamp((p - 0.28) / 0.72, 0, 1))
		end
		local angle, steep = math.rad(pitch) * k, math.cos(math.rad(pitch))
		local floor = feet.Y + (first - feet.Y) * k + (if rest > 0 then (last - first) * come / rest else 0)
		local lift = (math.min(HIPS, ARMS - 1.35 * steep) - s.sole * steep) * k
		local at = Vector3.new(feet.X, floor + s.sole * math.cos(angle) + lift - dip, feet.Z) + ahead * (s.sole * math.sin(angle) + come)
		s.real = CFrame.new(at) * turned * CFrame.Angles(-angle, 0, 0)
		local weight = math.clamp(k * 2.4 - 0.4, 0, 1)
		hand("Right", reach.Right, lifted.Right, weight)
		hand("Left", reach.Left, lifted.Left, weight)
	end

	local asks = STANDS + falls + LOOKS + pulls * PULL
	local begins = asks + ASKS
	r:at(STANDS - 0.1, function()
		w.say("Neck", s.at.Position)
	end)
	r:at(STANDS, function()
		-- (the low light goes, and its face has one of its own)
		face = w.shades.glow(w.shades.head(s) + ahead * 2 - UP * 3, PALE, 3.5, 1.9)
		if c.lights[1] then
			c.lights[1].off(0.4)
			table.remove(c.lights, 1)
		end
		table.insert(c.lights, face)
	end)
	r:at(STANDS + falls, function()
		w.say("BodyDown", s.at.Position + ahead * 4, 0.8)
		w.say("BreathIn", w.shades.head(s), 1.2)
		if not w.calm then
			w.shades.crumbs(Vector3.new(feet.X, first, feet.Z) + ahead * 4.2, 8, ahead, 0.4)
		end
	end)
	for i = 1, pulls do
		r:at(STANDS + falls + LOOKS + (i - 0.75) * PULL, function()
			w.say("Drag", s.at.Position + ahead * (3 + i), 0.9)
		end)
	end
	r:at(asks + 0.1, function()
		w.say("Neck", w.shades.head(s), 0.8)
	end)
	r:during(0, STANDS, function(_, _, dt)
		faces(c, dt, 9)
		lit(c, dt)
	end)

	local function rushes()
		r:cut()
		local from = w.shades.head(s)
		local function hangs(): Vector3 -- where its head is, seen from its root
			return (if s.root then s.root.CFrame else (s.real or s.at)):PointToObjectSpace(w.shades.head(s))
		end
		local hung = hangs() -- (its head hangs a little otherwise in every picture: that is followed slowly, or it shakes itself out of sight)
		r:at(0, function()
			w.say("Cry", from)
			w.say("Whoosh", from, 0.7)
		end)
		r:during(0, COMES + SHAKES, function(_, t, dt)
			chest(dt)
			local eye = w.eye()
			local to = from - eye.Position
			local k, shakes = math.clamp(t / COMES, 0, 1), math.clamp((t - COMES) / SHAKES, 0, 1)
			-- straight at them, low as it was, its face between its hands; and there it shakes
			local goal = eye.Position + (eye.LookVector + to.Unit * 0.3).Unit * (NEAR + (NEARER - NEAR) * shakes)
			local at = from:Lerp(goal, k ^ 1.5)
			if shakes > 0 then
				at += Vector3.new(w.random:NextNumber(-0.05, 0.05), w.random:NextNumber(-0.05, 0.05), 0)
				s.tilt = side * TILT * 0.4 + w.random:NextNumber(-7, 7)
			else
				s.tilt = side * TILT * (1 - 0.6 * k)
			end
			local flat = -(to * LEVEL).Unit
			local facing = CFrame.lookAt(Vector3.zero, flat).Rotation
			hung += (hangs() - hung) * (1 - math.exp(-dt * 16))
			s.real = CFrame.new(at) * facing * CFrame.Angles(-math.rad(pitch), 0, 0) * CFrame.new(-hung)
			-- (it looks from its neck, which is under its face: so near, the chin has to come down)
			s.stare = 1 - math.clamp(math.deg(math.atan(0.32 / (at - eye.Position).Magnitude)) / (pitch + 25), 0, 0.5)
			for name, out in { Right = 1, Left = -1 } :: { [string]: number } do
				s.hands[name] = {
					at = at + facing.RightVector * out * (1.15 - 0.3 * shakes) + flat * 0.6 - UP * 0.25,
					fingers = UP + flat * 0.7 + facing.RightVector * out * 0.3,
					palm = flat - UP * 0.5,
					elbow = Vector3.new(0.9 * out, -0.2, 0.7),
					weight = 1,
				}
			end
			s.open = { Right = -1 + shakes * 1.4, Left = -1 + shakes * 1.4 }
			if face then
				face.point.WorldPosition = at + flat * 0.8 - UP * 0.8
			end
		end)
		r:at(COMES, function()
			Fright.strike(w, -5, 3 * side, 1)
		end)
		r:at(COMES + SHAKES, function()
			w.dark.dim(0, GONE, 0.45, 0)
			dark(c, 0.02)
		end)
		r:at(COMES + SHAKES + 0.05, function()
			w.shades.away(s)
		end)
		-- it has gone past them
		for i, d in { 2, 5, 9 } do
			r:at(COMES + SHAKES + 0.08 + i * 0.16, function()
				w.say("BareStep", w.feet() - w.around.way * d, 1.1 - i * 0.2)
			end)
		end
		r:at(COMES + 2.6, function()
			w.hush(false)
		end)
		r:ends(COMES + 3)
	end

	local lost = 0
	r:during(STANDS, begins + (if w.calm then 2 else 0.2), function(_, t, dt)
		s.looks = false
		chest(dt)
		lies(t)
		lit(c, dt)
		if face then
			face.point.WorldPosition = w.shades.head(s) + ahead * 1.1 - UP * 0.4
		end
		s.stare = math.clamp(t / 0.2, 0, 1)
		s.tilt = side * TILT * Fright.ease(math.clamp((t + STANDS - asks) / 0.5, 0, 1))
		-- they have turned from it: it is not there when they look again
		lost = if t > falls and Fright.unseen(w, w.shades.head(s), 62) then lost + dt else 0
		if lost > 0.2 then
			nobody(c)
		elseif not w.calm and t > falls + 0.3 and (w.shades.head(s) - w.eye().Position).Magnitude < 4.2 then
			rushes() -- (they go toward it)
		end
	end)
	if w.calm then
		-- it looks for a while longer; then the light behind the trunk goes, softly, and theirs sinks, and it has gone
		r:at(begins + 0.5, function()
			dark(c, 0.7)
			w.dark.dim(0.3, 0.7, 1.3, 0.7)
		end)
		r:at(begins + 1.4, function()
			w.shades.away(s)
		end)
		behindYou(c, begins + 2.6, 0.9)
		r:ends(begins + 4)
	else
		r:at(begins, rushes)
	end
end

--==========================================================================
-- THE SECOND: it only stands there; and then it stands on their side
--==========================================================================
local function stands(c: Scene)
	local w, r, s = c.w, c.r, c.s
	-- a place between the trunk and them, on the line from its feet to theirs
	local function before(): Vector3?
		local feet = w.feet()
		local _, off = across(c.l, feet)
		local to = math.max(c.l.thick + 0.9, off - BEFORE_THEM)
		if w.calm or off - to < 2.4 or math.abs(along(c, feet)) > c.l.half then
			return nil
		end
		local p = shin(c):Lerp(feet, (to + BEHIND) / (off + BEHIND))
		local y = w.ground(Vector3.new(p.X, feet.Y + 1.5, p.Z))
		return if y and y > feet.Y - 3.6 and y < feet.Y + 2 then Vector3.new(p.X, y, p.Z) else nil
	end
	local function sinks()
		r:cut()
		w.hush(true)
		local at = before()
		dark(c, BLIND)
		if not at then
			-- the light goes, and comes back, and the ground is bare
			local was = s.at
			w.dark.dim(0.35, 0.6, 1, 0.6)
			r:at(BLIND + 0.25, function()
				w.shades.away(s)
			end)
			r:at(1.6, function()
				s.at = was
				light(c)
			end)
			r:during(1.6, 4.3, function(_, _, dt)
				lit(c, dt)
			end)
			r:at(4.3, function()
				dark(c, 1)
				w.hush(false)
			end)
			behindYou(c, 5.4, 0.9)
			r:ends(6.8)
			return
		end
		local over = BLIND + 0.3 + BARE
		w.dark.dim(0.12, over + 0.5, 0.8, BLIND)
		r:at(BLIND + 0.05, function()
			w.shades.put(s, at, w.feet(), "undead_shambler", 2)
			s.looks = false
		end)
		r:at(BLIND + 0.25, function()
			table.insert(c.lights, w.shades.glow(at + UP * 0.4, PALE, 3.6, 1.7))
			w.say("BareStep", at, 1)
		end)
		r:during(BLIND + 0.26, over, function(k, t, dt)
			-- it climbs up its shirt, slowly at first; its head hangs, and is lifted when the light comes to it
			faces(c, dt, 5)
			c.lights[1].point.WorldPosition = at + ((w.feet() - at) * LEVEL).Unit * 1.5 + UP * (0.4 + 3 * k * k)
			s.stare = Fright.ease(math.clamp((t - BARE + LIFTS) / 0.16, 0, 1))
		end)
		r:at(BLIND + 0.9, function()
			w.say("Breath", w.shades.head(s), 1.3)
		end)
		r:at(over - LIFTS, function()
			w.say("Neck", w.shades.head(s), 1)
		end)
		r:at(over, function()
			dark(c, 0.1)
		end)
		r:at(over + 0.3, function()
			w.shades.away(s)
		end)
		r:at(over + 1.6, function()
			w.hush(false)
		end)
		behindYou(c, over + 2.2, 1)
		r:ends(over + 3.6)
	end

	local seen, lost = 0, 0
	r:during(0.02, LONGEST, function(_, t, dt)
		faces(c, dt, 5)
		lit(c, dt)
		lost = if Fright.unseen(w, shin(c), 60) then lost + dt else 0
		if Fright.sees(w, shin(c), 42) then
			seen += dt
			if seen > STARED or (w.feet() - s.at.Position).Magnitude < TOO_NEAR then
				sinks()
			end
		elseif lost > LOST and (seen > 0.3 or t > 1.5) then
			nobody(c)
		end
	end)
end

--==========================================================================
-- THE THIRD: it goes up, and hangs over the edge
--==========================================================================
local function rises(c: Scene)
	local w, r, s, side = c.w, c.r, c.s, c.side
	r:cut()
	s.trip = nil
	gait(c, 0)
	w.hush(true)
	local stood = s.at
	local x = along(c, stood.Position)
	r:at(0, function()
		w.say("Nails", middle(c, x) + c.far * c.l.thick, 1)
	end)
	r:during(0, UPWARD, function(k, _, dt)
		lit(c, dt)
		s.looks = false
		s.real = stood + UP * (RISES * k * k)
	end)
	-- it lies on the trunk on its back, over against them, and its head and its hands hang down on their side
	local out = -c.far
	local over, steep = 0, 45
	local head: any = nil
	local function hangs(dt: number)
		local eye = w.eye().Position
		-- (more upright when they stand under it: its face would turn in its neck else)
		steep += (math.clamp(28 - eyesAbove(c, w.shades.head(s)), 40, 74) - steep) * (1 - math.exp(-dt * 6))
		local a = math.rad(-35 + (steep + 35) * over)
		local n = out * math.sin(a) + UP * math.cos(a)
		local down = out * math.cos(a) - UP * math.sin(a)
		local root = CFrame.fromMatrix(middle(c, x) + n * (c.l.thick + 0.7), n:Cross(down), down, -n)
		s.real = root
		s.bow, s.stare, s.looks = -BENDS * over, 1, false
		local face = w.shades.head(s)
		local toward = (eye - face) * LEVEL
		for name, right in { Right = 1, Left = -1 } :: { [string]: number } do
			s.hands[name] = {
				at = face + root.RightVector * right * 0.95 - UP * 1.2,
				fingers = -UP,
				palm = toward,
				weight = over,
			}
		end
		if head then
			head.point.WorldPosition = face + toward.Unit * 1.5 - UP * 1.1
		end
	end
	local function bark(at: number, share: number)
		w.say("KnockWood", middle(c, at) + UP * c.l.thick, share)
	end
	r:at(UPWARD + 0.06, function()
		bark(x, 1)
		w.shades.crumbs(middle(c, x) + out * (c.l.thick * 0.7) - UP * (c.l.thick * 0.5), 10, nil, 0.6, 14)
	end)
	r:at(UPWARD + 0.5, function()
		x = math.clamp(along(c, w.feet()) + side, -c.l.half + 3, c.l.half - 3)
		w.say("Creak", middle(c, x) + UP * c.l.thick, 0.8)
		head = w.shades.glow(middle(c, x) + UP * (c.l.thick + 2) + out * 4, PALE, 4.5, 1.2)
		table.insert(c.lights, head)
	end)
	r:at(UPWARD + 0.55 + OVER, function()
		w.say("KnockDull", w.shades.head(s), 0.9)
	end)
	r:during(UPWARD + 0.55, UPWARD + 7, function(_, t, dt)
		lit(c, dt)
		over = Fright.ease(math.clamp(t / OVER, 0, 1))
		hangs(dt)
	end)
	local function back()
		r:cut()
		local gone = if w.calm then 0.9 else 0.3
		r:at(HUNG, function()
			w.say("Neck", w.shades.head(s))
			w.say("BreathIn", w.shades.head(s), 1)
		end)
		r:during(0, HUNG + 0.75 + gone, function(_, t, dt)
			lit(c, dt)
			s.tilt = side * 50 * Fright.ease(math.clamp((t - HUNG) / 0.35, 0, 1))
			over = 1 - math.clamp((t - HUNG - 0.75) / gone, 0, 1) ^ 2
			hangs(dt)
		end)
		r:at(HUNG + 0.75, function()
			w.say("Nails", w.shades.head(s), 1)
			w.shades.crumbs(w.shades.head(s) - out * 0.3, 12, nil, 0.6, 14)
		end)
		r:at(HUNG + 0.75 + gone + 0.02, function()
			w.shades.away(s)
			dark(c, 0.9)
		end)
		-- and it goes on, over them, the way they go
		for i, at in { 0.2, 0.48, 0.74, 0.98 } do
			r:at(HUNG + 0.75 + gone + at, function()
				bark(x + i * 4.5, 1 - i * 0.15)
			end)
		end
		r:at(HUNG + 3.2, function()
			w.hush(false)
		end)
		r:ends(HUNG + 3.6 + gone)
	end
	r:when(UPWARD + 0.9, UPWARD + 6.8, function()
		return Fright.sees(w, w.shades.head(s), 36)
	end, back, back)
end

--==========================================================================
-- THE FOURTH: the feet are there, and it is behind them
--==========================================================================
local function behindThem(c: Scene)
	local w, r, s, side = c.w, c.r, c.s, c.side
	r:cut()
	s.trip = nil
	gait(c, 0)
	w.hush(true)
	local function turned()
		r:cut()
		local feet = w.feet()
		local back = ((feet - s.at.Position) * LEVEL).Unit
		dark(c, 0.3)
		local place = Fright.stand(w, feet + UP * 2.4, back, STOOD)
		if not place or (place - feet).Magnitude < 4 or Fright.sees(w, place + UP * 4, 60) then
			-- (no room for it: there is nobody, and when they look back, nobody)
			w.shades.away(s)
			r:at(0.9, function()
				w.say("KnockWood", middle(c, along(c, w.feet())), 0.8)
				w.hush(false)
			end)
			r:ends(2.4)
			return
		end
		w.shades.put(s, place, feet, "undead_shambler", 2)
		s.looks, s.stare, s.tilt = false, 1, side * 34
		r:when(0.03, 5, function()
			return Fright.sees(w, w.shades.head(s), 36)
		end, function()
			r:cut()
			Fright.strike(w, -3, 2 * side, 0.9)
			w.say("Blow", s.at.Position, 0.8)
			w.say("BreathIn", w.shades.head(s), 1.4)
			if w.calm then
				w.dark.dim(0.28, 0.8, 1.2, 0.7)
			end
			r:during(0, 0.55, function(k)
				s.tilt = side * 34 * (1 - 2 * k) -- (the head goes over to the other shoulder)
			end)
			r:at(0.5, function()
				if not w.calm then
					w.dark.dim(0, 0.55, 0.5, 0.08)
				end
			end)
			r:at(if w.calm then 1 else 0.64, function()
				w.shades.away(s)
			end)
			-- bare feet, away over the leaves, to the trunk
			local from, to = w.feet(), c.l.at
			for i = 1, 5 do
				r:at(0.75 + i * 0.17, function()
					w.say("BareStep", from:Lerp(Vector3.new(to.X, from.Y, to.Z), 0.1 + i * 0.13), 1.1 - i * 0.12)
				end)
			end
			r:at(2.6, function()
				w.hush(false)
			end)
			r:ends(3)
		end, function()
			r:cut()
			w.shades.away(s)
			w.hush(false)
			r:ends(0.2)
		end)
	end
	local last = 3.4
	r:during(0, last + 4, function(_, t, dt)
		faces(c, dt, 8)
		lit(c, dt)
		if t > 0.9 and Fright.unseen(w, shin(c), 60) then
			turned()
		end
	end)
	for i, d in { 9, 7.4, 5.8, 4.6 } do
		r:at(0.7 + i * 0.42 + (if i == 4 then 0.35 else 0), function()
			local back = ((w.feet() - s.at.Position) * LEVEL).Unit
			w.say("BareStep", w.feet() + back * d, 0.7 + i * 0.1)
		end)
	end
	r:at(last, function()
		w.say("Breath", "behind", 1.2)
	end)
	-- they never turned: then the light goes from under the trunk
	r:at(last + 2, function()
		dark(c, 0.8)
		w.dark.dim(0.45, 0.6, 1, 0.6)
	end)
	r:at(last + 2.95, function()
		w.shades.away(s)
	end)
	r:ends(last + 4)
end

--==========================================================================
-- IT GOES WITH THEM
--==========================================================================
function FeetBehind.begin(w: Fright.World, spot: any?): Reel.Reel?
	local place = (spot :: Spot?) or here(w)
	if not place then
		return nil
	end
	local r = Reel.new()
	local c: Scene = {
		w = w,
		r = r,
		s = nil,
		l = place.log,
		way = place.way,
		far = place.far,
		side = if w.random:NextNumber() < 0.5 then -1 else 1, -- the shoulder it lays its head on
		lights = {},
		walks = nil,
	}
	local half = c.l.half
	local x0 = along(c, w.feet())
	local first = math.clamp(x0 + FIRST, -half * 0.2, half - END) -- (nearer to its root it lies on the bank)
	local floor = line(c, first)
	if not floor or first - x0 < 8 then
		return nil
	end
	-- how far it can go, to both sides
	local knee = UP * 1.6
	local on = w.cast(floor + knee, c.way * (half - END - first + 1.5))
	local back = w.cast(floor + knee, -c.way * (first + half - END + 1.5))
	local hi = if on then first + on.far - 1.5 else half - END
	local lo = if back then first - back.far + 1.5 else -half + END
	local shade = w.shades.body(BODY)
	if not shade or hi < first - 0.1 then
		return nil
	end

	local s = shade :: any
	c.s = s
	local which = w.seen % 4
	r:always(function()
		dark(c, 0.1)
		w.hush(false)
		w.shades.away(s)
	end)
	r:at(0, function()
		-- (it is put there in the dark, sixteen studs off, and most of it is behind the trunk)
		w.shades.put(s, floor, floor + (if which == 1 then -c.far else c.way) * 10, "undead_shambler", 2)
		s.looks = false
		light(c)
	end)
	if which == 1 then
		stands(c)
		return r
	end

	local state, since = "waits", 0
	local x, drift, dir = x0, w.speed(), 1
	local idle, moving, watched, ducked = 0, 0, 0, 0
	local wasLow = crouched(w)
	local function be(new: string, t: number)
		state, since = new, t
	end
	local function send(to: number, speed: number, done: (() -> ())?)
		local now = along(c, s.at.Position)
		local a, b = line(c, now), line(c, to)
		if a and b and math.abs(to - now) > 0.3 then
			w.shades.go(s, { a, b }, speed, false, done)
		elseif done then
			done()
		end
	end
	local function ends()
		if which == 0 then
			comes(c)
		elseif which == 2 then
			rises(c)
		else
			behindThem(c)
		end
	end
	r:during(0.02, LONGEST, function(_, t, dt)
		local now = along(c, w.feet())
		drift += ((now - x) / math.max(dt, 1e-3) - drift) * (1 - math.exp(-dt * 8))
		x = now
		local goes = w.speed() > 2.4
		idle, moving = if goes then 0 else idle + dt, if goes then moving + dt else 0
		if math.abs(drift) > 3.5 then
			dir = math.sign(drift)
		end
		lit(c, dt)
		local at = along(c, s.at.Position)
		local _, off = across(c.l, w.feet())

		-- they are past it, or gone from it: it is not there any more
		local feet = shin(c)
		if (x * dir > half - END or off > BESIDE + 7 or t > LONGEST - 1) and Fright.unseen(w, feet, 58) then
			return nobody(c)
		end

		-- do they look at it?
		local low = crouched(w)
		wasLow = wasLow and low
		watched = if idle > 0.1 and Fright.sees(w, feet, 40) then watched + dt else math.max(0, watched - dt)
		ducked = if low and not wasLow and Fright.sees(w, feet, 52) then ducked + dt else 0
		local opposite = math.clamp(x + 1.2 * dir, lo, hi)
		if state == "hurries" then
			gait(c, if s.trip then s.trip.pace or 0 else 0)
			return
		elseif ducked >= DUCKED and math.abs(opposite - at) > 3 then
			be("hurries", t)
			send(opposite, HURRIES, ends)
			return
		elseif
			ducked >= DUCKED
			or (state == "faces" and t - since > 0.45 and watched >= WATCHED)
			or (w.feet() - s.at.Position).Magnitude < TOO_NEAR
			or (math.abs(x) > half + 1 and Fright.sees(w, feet, 30))
		then
			return ends()
		end

		-- a little ahead of them, so that it is in the picture of one who looks along his way
		local aim = math.clamp(x + math.clamp((off + BEHIND) * 0.85, 6, 13) * dir, lo, hi)
		local trip = s.trip
		if state == "waits" then
			if aim >= at - 0.5 and moving > 0 then
				be("goes", t)
			elseif idle > 0.5 then
				be("stands", t)
			end
		elseif state == "goes" then
			if idle > ONE_MORE then
				if trip then
					trip.speed = 0
					if (trip.pace or 0) > 0.8 then
						return
					end
				end
				s.trip = nil
				be("stands", t)
				w.hush(true)
				return
			end
			local to = if dir > 0 then hi else lo
			if not trip and math.abs(to - at) > 1 and (aim - at) * dir > 0.8 then
				send(to, 4)
				s.onStep = function(foot: Vector3)
					w.say("BareStep", foot, 0.9)
				end
				trip = s.trip
			elseif trip and (trip.points[2] - trip.points[1]):Dot(c.way) * dir < 0 then
				s.trip, trip = nil, nil -- (they have turned back: so does it, with the next picture)
			end
			if trip then
				-- as fast as they are, and it slows down before the end of the trunk
				local most = math.min(FASTEST, math.sqrt(50 * math.max(0.2, math.abs(to - at))))
				trip.speed = math.clamp(math.abs(drift) + (aim - at) * dir * 1.8, 1.2, most)
				gait(c, trip.pace or 0)
			end
		elseif moving > 0.15 then
			be("goes", t)
			w.hush(false)
		elseif state == "stands" and t - since > WAITS then
			-- one just opposite them
			gait(c, 0)
			if math.abs(opposite - at) > 2.5 then
				be("comes", t)
				send(opposite, BACK, function()
					be("arrived", since)
				end)
			else
				be("faces", t)
			end
		elseif state == "arrived" then
			be("faces", t)
		elseif state == "faces" then
			faces(c, dt, 5)
		end
	end)
	return r
end

return FeetBehind :: Fright.Module
