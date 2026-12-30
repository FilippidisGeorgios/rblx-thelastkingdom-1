--!strict
--[[
	Frights.WatchTrees (2026-12-30)
	WATCH THE TREES. "It is catching. Watch the trees." Until now nothing happened in the five seconds after these words. Now the
	wood looks back: amber eyes, in pairs, where the light of the fire ends. (A fire's mark carries `Catches` for those seconds and then
	`Burns`: Server/World/Trial/Forest.)

	WHAT THEY MEAN, and it is always true: they are afraid of HIM. Where he is, there are none; where he comes, they go out. If he stands
	near the fire himself, not one opens.

	THE FIRST TIME they come one after another. They are low, as beasts are. Then one of them stands up.

	    0.00     the wind drops
	    0.55     one pair, low, beside the middle of the picture; a twig
	    0.97     another. Then more and more, all round: two dozen by 2.4. They blink, never together. And the fire grows, and its light
	             comes to the nearest of them and shows whose eyes they are: the dead crouch there, on their hands
	    2.00     the one they look at gets up. It lays its head to one side
	    2.80     a twig, on HIS side
	    2.95     and every head in the wood turns there, all at once
	    3.30     they run. The dead run, from his side to the other, into the dark
	    4.40     nothing. A branch breaks, over there
	    5.00     it burns
	    (is he away, they stay, and all four get up, one after another; the light of the burning fire drives them off. Whoever has seen
	    that before sees all four get up at once)

	THE SECOND TIME they are nearer. The first pair opens behind them. Whenever one has been looked at and is let out of sight, it is
	four studs nearer the next time, and higher.

	    3.10     they go out, one after another
	    3.42     and one more opens, straight before them, as high as a man. The flame sinks, and it looks at them until the light is gone
	    4.40     black. Three pairs open close by. A fourth, and that one comes, it comes
	    5.00     it burns; and in that light, for half a second, there they stand, and the fourth has its face before theirs
	    5.52     black. Bare feet run away behind them. Nobody

	THE THIRD TIME nothing comes, and that is the worst of it: not one eye in the whole wood.

	    2.60     the flame ducks, as if somebody had breathed over it; and there they are, all at once, a closed ring, on their feet
	    3.25     every head is laid to the same side
	    3.50     the ring walks, all in one step
	    4.00     the flame sinks; in the black there are only the eyes, and these run in from all sides
	    5.00     it burns, just in time. There is nobody. A breath, at one ear

	The places of those that are far off are drawn from the place of the fire, so friends who stand together see the same eyes ("there!").

	For somebody who has asked for less motion no light fails and nobody comes near: the second time ends with the last pair shutting its
	eyes, the third with the ring of eyes standing where it is.

	Location: ReplicatedStorage.Shared.Fear.Frights.WatchTrees
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Shades = require(Fear.Shades)

local WatchTrees = {}

local FIRES = { "Marks.Fire_orchard", "Marks.Fire_camp", "Marks.Fire_hollow" }
local WITHIN = 24 -- studs from the fire: whoever stands farther off is outside the ring
local HIM = 24 -- studs from it: he is here himself
local SCARED = 19 -- studs from him: an eye that is so near to him goes out
local CATCHES = 5 -- seconds a fire takes (configs/Forest.Fire): only for one that is played in Studio without a fire
local LONGEST = 7.5 -- if it never burns
local NEAREST = 14 -- studs: while there is light no pair comes nearer to anybody

local AMBER = Color3.fromRGB(214, 128, 52) -- (brighter than this, Neon is no longer amber but yellow-green)
local TAG, KIND = "TLK_Glint", "beast" -- (far off they are points: Client/Controllers/GlintController)
local WIDE, GAP = 0.024, 0.05 -- how wide an eye is, and from one eye to the other, for each stud they are away
local APART = math.rad(34) -- the eyes of a head look so far to either side
local LOW, TALL = { 1.4, 2.4 }, { 4.8, 5.3 } -- studs over the ground: something that crouches, something that stands
local PICTURE = 50 -- degrees from the middle: it is in the picture
local AWAY = 64 -- and out of it, whatever the screen

-- Those whose eyes they are, when it is told: the guard is the one that may come near.
local BODIES = { "dead_villager", "dead_burned", "dead_buried", "dead_guard" }
-- where the eyes lie in each head, from the middle of it to the right one (a face looks along -Z)
local SOCKETS: { [string]: Vector3 } = {
	dead_buried = Vector3.new(0.11, 0.065, -0.39),
	dead_guard = Vector3.new(0.1, 0.05, -0.36),
	dead_villager = Vector3.new(0.1, 0.09, -0.36),
	dead_burned = Vector3.new(0.1, 0.065, -0.36),
}
local EDGE = 15.5 -- studs from the fire: there they wait, where its light does not come yet
local SINK, STOOP = 1.9, 58 -- one that crouches: so many studs lower, its back bent so many degrees
local FLIGHT, SPRINT = 18.5, 26 -- studs a second; and how fast it gets that fast (legs are not wheels)

type Pair = {
	at: Vector3, -- the ground under it
	high: number, -- the eyes over that
	goes: number, -- how high they are going
	up: number, -- and how fast just now
	eyes: { BasePart },
	holes: { BasePart }, -- the dark round them, in a skull that stands in the light
	shine: boolean, -- they are drawn from afar
	gap: number, -- from one eye to the other
	wide: number,
	tilt: number, -- degrees the head is laid to one side
	lay: number, -- and how far it is going to be
	yaw: number, -- the head is turned away from them so far (radians)
	turn: number, -- and is going to be
	open: boolean,
	lid: number, -- 0 shut .. 1 open
	blink: number, -- when it blinks next
	shut: number, -- until when a blink lasts
	since: number, -- when it was opened
	known: boolean?, -- it has been looked at
	lost: number?, -- since when it has been out of the picture
	nearer: number, -- how often it has come nearer
	-- the body they belong to, if there is one
	on: Shades.Shade?,
	low: number, -- 1 it crouches .. 0 it stands
	rises: number, -- how fast that changes
	stands: boolean, -- it is getting up
	toward: Vector3?, -- what it turns to (nil: to them)
}

type Ring = {
	w: Fright.World,
	mid: Vector3, -- the fire
	pairs: { Pair },
	turn: number, -- whose turn it is to look where the player is
	loose: boolean, -- they blink as they like
	his: Vector3?, -- where he is
	dt: number, -- how long a picture is, just now
	rustled: number, -- when the last of them was heard
}

-- What one of them does when it burns; false: nothing of its own.
type Burnt = () -> boolean

local fires: { Instance? } = {}

--==========================================================================
-- THE FIRE
--==========================================================================
local function posOf(mark: Instance): Vector3
	return (mark :: BasePart).Position
end

local function level(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- A level direction; `or_` when there is none.
local function along(v: Vector3, or_: Vector3?): Vector3
	local l = level(v)
	return if l.Magnitude > 0.05 then l.Unit else or_ or Vector3.new(0, 0, -1)
end

local function nearestFire(w: Fright.World, test: (mark: Instance) -> boolean): Instance?
	local best, least = nil :: Instance?, WITHIN
	for i, path in FIRES do
		local mark = fires[i]
		if not (mark and mark.Parent) then
			mark = w.find(path)
			fires[i] = mark
		end
		if mark and mark:IsA("BasePart") and test(mark) then
			local far = level(posOf(mark) - w.feet()).Magnitude
			if far < least then
				best, least = mark, far
			end
		end
	end
	return best
end

--==========================================================================
-- THE EYES
--==========================================================================
-- Degrees between the middle of the picture and `at`.
local function aside(w: Fright.World, at: Vector3): number
	local eye = w.eye()
	local to = at - eye.Position
	return if to.Magnitude < 0.05 then 0 else math.deg(math.acos(math.clamp(eye.LookVector:Dot(to.Unit), -1, 1)))
end

local function middle(ring: Ring, p: Pair): Vector3
	local on = p.on
	return if on then ring.w.shades.head(on) else p.at + Vector3.new(0, p.high, 0)
end

local function eyePart(color: Color3): Part
	local e = Instance.new("Part")
	e.Name = "Eye"
	e.Anchored = true
	e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow = false, false, false, false
	e.Material = Enum.Material.Neon
	e.Color = color
	e.Transparency = 1
	e.Size = Vector3.new(0.3, 0.05, 0.08)
	local mesh = Instance.new("SpecialMesh") -- (a ball is always round: a flat one is a mesh)
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = e
	return e
end

-- One more pair, shut, on the ground at `at`; `on`: in the head of that body.
local function add(ring: Ring, at: Vector3, high: number, on: Shades.Shade?): Pair
	local w = ring.w
	local tilt = w.random:NextNumber(-5, 5)
	local p: Pair = {
		at = at, high = high, goes = high, up = 0,
		eyes = {}, holes = {}, shine = false, gap = 0.6, wide = 0.25,
		tilt = tilt, lay = tilt, yaw = 0, turn = 0,
		open = false, lid = 0, blink = 0, shut = 0, since = 0,
		known = nil, lost = nil, nearer = 0,
		on = on, low = 0, rises = 0, stands = true, toward = nil,
	}
	for i = 1, 2 do
		local e = eyePart(AMBER)
		e.CFrame = CFrame.new(at + Vector3.new((i - 1.5) * p.gap, high, 0))
		e:SetAttribute("Glint", KIND)
		e:SetAttribute("GlintShut", true)
		e.Parent = w.shades.folder()
		e:AddTag(TAG)
		p.eyes[i] = e
		if on then
			local h = eyePart(Color3.new())
			h.Name = "Hole"
			h.Parent = w.shades.folder()
			p.holes[i] = h
		end
	end
	table.insert(ring.pairs, p)
	return p
end

local function open(ring: Ring, p: Pair)
	local w = ring.w
	local now = w.now()
	local far = (middle(ring, p) - w.eye().Position).Magnitude
	-- (so that it is known for a pair of eyes from where they stand; and it grows when it comes nearer)
	p.wide, p.gap = math.clamp(far * WIDE, 0.24, 0.72), math.clamp(far * GAP, 0.55, 1.6)
	p.open, p.since = true, now
	p.blink = now + w.random:NextNumber(0.9, 3)
end

local function draw(ring: Ring, p: Pair)
	local eye = ring.w.eye().Position
	local mid = middle(ring, p)
	local to = eye - mid
	local far = to.Magnitude
	if far < 0.1 then
		return
	end
	local lit = false
	local on = p.on
	if on then
		-- in the two holes of its skull. From afar what burns looks larger than it is
		local model = (on :: any).model
		local skull = model and model:FindFirstChild("Head")
		local head: CFrame = CFrame.lookAt(mid, eye)
		if skull then
			-- (the head is where the last picture had it: it is taken along with the body, or the eyes would stay behind in the skull)
			head = (on.real or on.at) * on.root.CFrame:Inverse() * skull.CFrame
			if on.trip then
				head += on.at.LookVector * on.trip.pace * ring.dt
			end
		end
		local hole = SOCKETS[on.name]
		local wide, out = math.clamp(far * 0.0125, 0.036, 0.24), math.clamp(far * 0.0096, hole.X, 0.18)
		lit = p.lid > 0.06 and head.LookVector:Dot(to / far) > 0.2
		for i, e in p.eyes do
			local side = i * 2 - 3
			local at = head * CFrame.new(side * out, hole.Y, hole.Z - math.max(0, wide - 0.11) * 0.4) * CFrame.Angles(0, 0, math.rad(side * 14))
			-- (close by it is a black hole with a point that burns in it, and the point looks straight at them)
			local h = p.holes[i]
			h.Size = Vector3.new(math.max(0.17, wide * 1.5), math.max(0.088, wide * 1.15), 0.06)
			h.CFrame = at * CFrame.Angles(0, 0, math.rad(side * 10))
			h.Transparency = if lit then 0 else 1
			e.Size = Vector3.new(wide, math.max(0.02, wide * 0.7 * p.lid), 0.05)
			e.CFrame = at + (eye - at.Position).Unit * 0.03
			e.Transparency = h.Transparency
		end
	else
		-- on a head that is not to be seen; when it turns away, one of them goes behind it
		local face = CFrame.lookAt(mid, eye) * CFrame.Angles(0, 0, math.rad(p.tilt))
		local round = p.gap / 2 / math.sin(APART)
		lit = p.lid > 0.06
		for i, e in p.eyes do
			local side = i * 2 - 3
			local a = p.yaw + side * APART
			local broad = math.cos(a) / math.cos(APART)
			e.Size = Vector3.new(p.wide * math.max(0.3, broad), math.max(0.05, p.wide * 0.62 * p.lid), 0.08)
			-- (their inner corners are low: they mean it)
			e.CFrame = face * CFrame.new(math.sin(a) * round, 0, (1 - math.cos(a)) * round) * CFrame.Angles(0, 0, math.rad(side * 18))
			e.Transparency = if lit and broad > 0.2 then 0 else 1
		end
	end
	if lit ~= p.shine then
		p.shine = lit
		for _, e in p.eyes do
			e:SetAttribute("GlintShut", not lit)
		end
	end
end

local function rustle(ring: Ring, p: Pair, name: string, share: number?)
	ring.rustled = ring.w.now()
	ring.w.say(name, p.at + Vector3.new(0, 0.6, 0), share)
end

--==========================================================================
-- THOSE THEY BELONG TO
--==========================================================================
-- (a body takes time to get up, and it does not stop short)
local function spring(x: number, v: number, goal: number, dt: number, hard: number): (number, number)
	v += ((goal - x) * hard - v * 2 * math.sqrt(hard)) * dt
	return x + v * dt, v
end

local function getUp(ring: Ring, p: Pair)
	p.stands, p.goes = true, ring.w.random:NextNumber(5, 5.4)
	p.blink = math.huge
	rustle(ring, p, "Leaves", 1.8)
end

-- It runs: away from him, or away from the fire. Not into a tree.
local function run(ring: Ring, p: Pair)
	local w, s = ring.w, p.on
	if not s or s.trip then
		return
	end
	local here = s.at.Position - Vector3.new(0, s.sole, 0)
	local out = along(here - ring.mid)
	local his = ring.his
	local away = if his then along(along(here - his) + out * 0.7, out) else out
	for _, deg in { 0, 30, -30, 60 } do
		local way = Fright.turned(away, deg)
		if not w.cast(here + Vector3.new(0, 3, 0), way * 15) then
			away = way
			break
		end
	end
	p.stands, p.toward = true, nil
	s.stare, s.looks = 0, false
	local n = 0
	s.onStep = function(at: Vector3)
		n += 1
		if n % 2 == 1 then
			w.say("BareStep", at, 0.8)
		end
	end
	w.shades.go(s, { here, here + away * 28 }, 5, false, function()
		w.shades.away(s)
		p.on = nil
	end)
end

local function gone(ring: Ring, p: Pair)
	p.open = false
	run(ring, p)
	if ring.w.now() - ring.rustled > 0.09 then
		rustle(ring, p, "Leaves", 1.5)
	end
end

local function moveBody(ring: Ring, p: Pair, s: Shades.Shade, dt: number)
	p.low, p.rises = spring(p.low, p.rises, if p.stands then 0 else 1, dt, 95)
	local low = math.clamp(p.low, 0, 1)
	local trip = s.trip
	if trip and not p.open then
		trip.speed = math.min(FLIGHT, trip.speed + SPRINT * dt)
	end
	s.real = if low > 0.01 then s.at * CFrame.new(0, -SINK * low, 0) else nil
	s.bow = STOOP * low + (if s.trip then 10 else -3)
	s.tilt = p.tilt
	p.at = s.at.Position - Vector3.new(0, s.sole, 0)
	-- its hands are on the ground as long as it crouches
	if low > 0.02 then
		for i, side in { "Left", "Right" } do
			s.hands[side] = {
				at = s.at * Vector3.new((i * 2 - 3) * 0.85, 0.12 - s.sole, -1.75),
				fingers = s.at.LookVector, palm = Vector3.new(0, -1, 0), weight = low,
			}
		end
	elseif next(s.hands) then
		s.hands = {}
	end
	local toward = p.toward
	if toward and not s.trip then
		local at = s.at.Position
		s.stare = math.max(0, s.stare - dt * 9)
		s.at = s.at:Lerp(CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)), 1 - math.exp(-dt * 14))
	end
end

-- All of them, at every picture.
local function live(ring: Ring, dt: number)
	local w = ring.w
	local now = w.now()
	local list = ring.pairs
	local his = w.hunter()
	ring.his, ring.dt = his, dt
	ring.turn = ring.turn % math.max(#list, 1) + 1
	for i, p in list do
		if p.open and his and level(his - p.at).Magnitude < SCARED then
			gone(ring, p)
		end
		if p.open and ring.loose and now >= p.blink then
			p.shut = now + 0.13
			p.blink = now + w.random:NextNumber(1.4, 3.8)
		end
		local want = if p.open and now >= p.shut then 1 else 0
		local on = p.on
		local moves = on ~= nil or math.abs(p.goes - p.high) > 0.01 or math.abs(p.lay - p.tilt) > 0.1 or math.abs(p.turn - p.yaw) > 0.01
		if want ~= p.lid then
			p.lid = if want > p.lid then math.min(1, p.lid + dt / 0.13) else math.max(0, p.lid - dt / 0.05)
			moves = true
		end
		p.tilt += (p.lay - p.tilt) * (1 - math.exp(-dt * 11))
		p.yaw += (p.turn - p.yaw) * (1 - math.exp(-dt * 20))
		if on then
			moveBody(ring, p, on, dt)
		else
			p.high, p.up = spring(p.high, p.up, p.goes, dt, 95)
		end
		if moves or (i == ring.turn and p.lid > 0) then
			draw(ring, p)
		end
	end
end

local function clear(ring: Ring)
	for _, p in ring.pairs do
		local on = p.on
		if on then
			ring.w.shades.away(on)
		end
		for i, e in p.eyes do
			e:Destroy()
			if p.holes[i] then
				p.holes[i]:Destroy()
			end
		end
	end
	table.clear(ring.pairs)
end

--==========================================================================
-- WHERE
--==========================================================================
local function floorAt(ring: Ring, at: Vector3): number?
	-- (some of them look down from the burners' mounds: from above first)
	return ring.w.ground(Vector3.new(at.X, ring.mid.Y + 18, at.Z)) or ring.w.ground(Vector3.new(at.X, ring.mid.Y + 1, at.Z))
end

-- The farthest place toward `turn` (degrees round the fire) from which the fire is seen: `far` studs off, or somewhat nearer.
local function place(ring: Ring, turn: number, far: number, high: number): Vector3?
	local way = Vector3.new(math.sin(math.rad(turn)), 0, -math.cos(math.rad(turn)))
	for _, less in { 0, 4, 8 } do
		local d = far - less
		if d < NEAREST then
			break
		end
		local at = ring.mid + way * d
		local y = floorAt(ring, at)
		if y then
			local to = Vector3.new(at.X, y + high, at.Z) - ring.mid
			local hit = ring.w.cast(ring.mid, to)
			if not hit or hit.far > to.Magnitude - 0.6 then
				return Vector3.new(at.X, y, at.Z)
			end
		end
	end
	return nil
end

-- Is it too near to anybody?
local function tooNear(w: Fright.World, at: Vector3): boolean
	if level(at - w.feet()).Magnitude < NEAREST then
		return true
	end
	for _, o in w.others() do
		if level(at - o).Magnitude < NEAREST - 3 then
			return true
		end
	end
	return false
end

-- Looks for `many` places round the fire, one at each picture: the same for everybody who stands at this fire. Those before their eyes
-- first.
local function lay(ring: Ring, r: Reel.Reel, many: number, far: { number }, high: { number })
	local w = ring.w
	local same = Random.new(math.floor(math.abs(ring.mid.X) * 7 + math.abs(ring.mid.Z)))
	local list: { { turn: number, far: number, high: number, off: number } } = {}
	for i = 1, many do
		local turn = (i + same:NextNumber(-0.28, 0.28)) * 360 / many
		local d, h = same:NextNumber(far[1], far[2]), same:NextNumber(high[1], high[2])
		local at = ring.mid + Vector3.new(math.sin(math.rad(turn)), 0, -math.cos(math.rad(turn))) * d
		table.insert(list, { turn = turn, far = d, high = h, off = aside(w, at) })
	end
	table.sort(list, function(a, b)
		return a.off < b.off
	end)
	local n = 0
	r:during(0, 2, function()
		n += 1
		local one = list[n]
		if one then
			local at = place(ring, one.turn, one.far, one.high)
			if at and tooNear(w, at) then
				at = place(ring, one.turn, one.far + 7, one.high) -- (behind whoever stands on that side of the fire: farther out)
			end
			if at and not tooNear(w, at) then
				add(ring, at, one.high)
			end
		end
	end)
end

-- How far one goes from `from` along `way` until the fire is `far` studs away; never less than `least`.
local function edge(ring: Ring, from: Vector3, way: Vector3, far: number, least: number): number
	local off = level(from - ring.mid)
	local b = off:Dot(way)
	local c = b * b - off:Dot(off) + far * far
	return math.max(least, if c > 0 then math.sqrt(c) - b else least)
end

--[[
	Puts bodies down in the dark before them, `turns` degrees from where they look, at the edge of the light: one at each picture.
	`crouch`: down on their hands.
]]
local function bodies(ring: Ring, r: Reel.Reel, from: number, turns: { number }, crouch: boolean)
	local w = ring.w
	local n, try = 1, 0
	r:during(from, from + 0.6, function()
		local deg = turns[n]
		if not deg then
			return
		end
		local eye = w.eye()
		local way = Fright.turned(along(eye.LookVector), deg + ({ 0, 7, -7, 13 })[try + 1])
		local at = Fright.stand(w, eye.Position, way, edge(ring, eye.Position, way, EDGE + n % 3, NEAREST + 1.5), 1.6)
		local s: Shades.Shade? = nil
		if at and not tooNear(w, at) and math.abs(at.Y - w.feet().Y) < 6 and not w.cast(eye.Position, at + Vector3.new(0, 1.7, 0) - eye.Position) then
			s = w.shades.body(BODIES[n])
		end
		if at and s then
			w.shades.put(s, at, w.feet(), "undead_runner", n)
			s.stare = 1
			local p = add(ring, at, if crouch then LOW[1] else TALL[1], s)
			p.stands, p.low = not crouch, if crouch then 1 else 0
			n, try = n + 1, 0
		else
			try += 1
			if try > 3 then
				n, try = n + 1, 0
			end
		end
	end)
end

-- The shut ones, the best first: `score` (small is good; nil: not that one).
local function pick(ring: Ring, score: (p: Pair) -> number?): Pair?
	local best, least = nil :: Pair?, math.huge
	for _, p in ring.pairs do
		local s = score(p)
		if s and s < least then
			best, least = p, s
		end
	end
	return best
end

-- Those whose eyes are open, beginning on his side (nobody there: beginning with the one farthest from where they look).
local function inOrder(ring: Ring, last: Pair?): { Pair }
	local his = ring.his
	local list: { { p: Pair, off: number } } = {}
	for _, p in ring.pairs do
		if p.open then
			local off = if p == last then 999 elseif his then level(p.at - his).Magnitude else 180 - aside(ring.w, middle(ring, p))
			table.insert(list, { p = p, off = off })
		end
	end
	table.sort(list, function(a, b)
		return a.off < b.off
	end)
	local order: { Pair } = {}
	for i, one in list do
		order[i] = one.p
	end
	return order
end

--==========================================================================
-- THE THREE TIMES
--==========================================================================
-- 1: one after another; one stands up; and then they are afraid.
local function gather(r: Reel.Reel, ring: Ring, all: boolean): Burnt
	local w = ring.w
	bodies(ring, r, 0, { 27, -28, 48, -49 }, true)
	lay(ring, r, 22, { 22, 28 }, LOW)
	local t, gap = 0.55, 0.42
	for n = 1, 26 do
		local whole = n == 1 or n == 3 or n == 5 or n == 7 -- (one that has a body)
		r:at(t, function()
			local function score(p: Pair, bodied: boolean): number?
				if p.open or (p.on ~= nil) ~= bodied then
					return nil
				end
				local off = aside(w, middle(ring, p))
				-- beside the middle first (there stands the fire); then anywhere, rather where they look
				return if n <= 3 then math.abs(off - 27) else w.random:NextNumber() + (if off < PICTURE then 0 else 0.5)
			end
			local p = pick(ring, function(q: Pair): number?
				return score(q, whole)
			end) or pick(ring, function(q: Pair): number?
				return score(q, not whole)
			end)
			if p then
				open(ring, p)
				if n == 1 then
					rustle(ring, p, "Twig", 1.6)
				elseif n % 3 == 0 then
					rustle(ring, p, if n % 2 == 0 then "Twig" else "Leaves", 1.2)
				end
			end
		end)
		t += gap
		gap = math.max(0.06, gap * 0.74)
	end

	-- the one they look at gets up
	local function stand(p: Pair, side: number)
		getUp(ring, p)
		r:at(r.t + 0.55, function()
			p.lay = 27 * side
			rustle(ring, p, "Neck", 1.6)
		end)
	end
	local stood: Pair? = nil
	r:when(2, 2.6, function()
		stood = pick(ring, function(p: Pair): number?
			local off = aside(w, middle(ring, p))
			local fine = p.open and w.now() - p.since > 0.3 and off < 32 and Fright.sees(w, middle(ring, p), 40)
			return if fine then off + (if p.on then 0 else 30) else nil
		end)
		return stood ~= nil
	end, function()
		stand(stood :: Pair, Fright.side(w))
		if all then
			-- (whoever has seen that before: this time it is not one)
			for _, q in ring.pairs do
				if q ~= stood and q.on then
					r:at(r.t + w.random:NextNumber(0.1, 0.35), function()
						getUp(ring, q)
					end)
				end
			end
		end
	end)

	r:at(2.8, function()
		local his = ring.his
		if not his then
			-- nobody frightens them. The others get up too
			local n = 0
			for _, p in ring.pairs do
				if p.on and not p.stands then
					r:at(2.9 + n * 0.45, function()
						stand(p, if n % 2 == 0 then 1 else -1)
					end)
					n += 1
				end
			end
			return
		end
		local eye = w.eye().Position
		local to = level(his - eye)
		local there = eye + to.Unit * math.min(30, to.Magnitude) - Vector3.new(0, 3, 0)
		w.say("Twig", there, 2.4)
		-- every head turns there, at once
		r:at(2.95, function()
			for _, p in ring.pairs do
				if p.open then
					local mid = middle(ring, p)
					local face = CFrame.lookAt(mid, w.eye().Position)
					local d = face:VectorToObjectSpace(his - mid)
					p.turn = math.clamp(math.atan2(d.X, -d.Z), -1.25, 1.25)
					p.blink = math.huge
					p.lay = 0
					p.toward = his
				end
			end
		end)
		r:at(3.3, function()
			local order = inOrder(ring)
			for i, p in order do
				r:at(3.3 + 0.5 * (i - 1) / math.max(#order - 1, 1), function()
					gone(ring, p)
				end)
			end
		end)
		r:at(4.4, function()
			w.say("Branch", there + Vector3.new(0, 2, 0), 1.3)
		end)
	end)

	-- the light of it drives off whoever is left
	return function(): boolean
		local order = inOrder(ring)
		if #order == 0 and not pick(ring, function(p: Pair): number?
			return if p.on then 0 else nil
		end) then
			return false
		end
		for i, p in order do
			r:at(0.02 + 0.4 * (i - 1) / math.max(#order - 1, 1), function()
				gone(ring, p)
			end)
		end
		r:ends(1.75)
		return true
	end
end

-- 2: nearer, each time they look away; and then the light shows whose eyes they were.
local function creep(r: Reel.Reel, ring: Ring): Burnt
	local w = ring.w
	lay(ring, r, 13, { 18, 23 }, LOW)
	for n, t in { 0.55, 1.0, 1.35, 1.6, 1.8, 1.95, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7 } do
		r:at(t, function()
			local p = pick(ring, function(q: Pair): number?
				if q.open then
					return nil
				end
				local off = aside(w, middle(ring, q))
				-- the first behind them; the others where they do not look, or where they will look next
				return if n == 1 then 180 - off elseif n % 2 == 0 then math.abs(off - 30) else w.random:NextNumber(0, 90)
			end)
			if p then
				open(ring, p)
				if n <= 2 then
					rustle(ring, p, "Twig", 2)
				elseif n % 4 == 0 then
					rustle(ring, p, "Leaves", 1.2)
				end
			end
		end)
	end

	-- looked at, let out of sight: nearer
	r:during(0.8, 3.2, function()
		local now = w.now()
		local eye = w.eye().Position
		for _, p in ring.pairs do
			if not p.open then
				continue
			end
			local off = aside(w, middle(ring, p))
			if off < PICTURE - 6 and now - p.since > 0.2 then
				p.known, p.lost = true, nil
			elseif off > AWAY and p.known then
				local lost = p.lost or now
				p.lost = lost
				if now - lost > 0.16 and p.nearer < 2 then
					p.known, p.lost = nil, nil
					local to = level(w.feet() - p.at)
					local at = p.at + to.Unit * 4
					local y = if to.Magnitude - 4 >= NEAREST then floorAt(ring, at) else nil
					if y and not tooNear(w, at) and w.cast(eye, Vector3.new(at.X, y + 4, at.Z) - eye) == nil then
						p.nearer += 1
						p.at = Vector3.new(at.X, y, at.Z)
						p.high = math.min(p.high + 1.5, 5)
						p.goes = p.high
						draw(ring, p)
					end
				end
			end
		end
	end)

	-- they go out. And while they do, one more opens, straight before them, as high as a man
	local last: Pair? = nil
	r:at(3.1, function()
		local order = inOrder(ring)
		for i, p in order do
			r:at(3.1 + 0.5 * (i - 1) / math.max(#order - 1, 1), function()
				gone(ring, p)
			end)
		end
	end)
	r:at(3.42, function()
		local eye = w.eye()
		for _, deg in { 13, -13, 24, -24 } do
			local way = Fright.turned(along(eye.LookVector), deg)
			local at = Fright.stand(w, eye.Position, way, edge(ring, eye.Position, way, EDGE, NEAREST + 1), 0.4)
			if at and not tooNear(w, at) and math.abs(at.Y - w.feet().Y) < 6 then
				local p = add(ring, at, TALL[1])
				open(ring, p)
				p.wide, p.gap = p.wide * 1.3, p.gap * 1.3
				p.blink = math.huge
				last = p
				rustle(ring, p, "Neck", 1.4)
				break
			end
		end
	end)
	local function dark(): boolean
		-- (only close by does the fire go with the lantern: Fear/Dark's `Candles`)
		return not w.calm and (w.eye().Position - ring.mid).Magnitude < 12
	end
	local black = false
	r:when(3.42, 3.43, dark, function()
		black = w.dark.dim(0, 1.15, 0.05, 0.86)
	end)
	r:at(4.4, function()
		if last and black then
			last.open = false
		end
	end)

	-- black: they come
	local stand: { Pair } = {}
	local face: Pair? = nil -- the one that comes all the way
	local came = 0 -- 0..1: how far it has come
	r:at(4.42, function()
		if not (black and dark()) then
			return
		end
		local eye = w.eye()
		local way = along(eye.LookVector)
		for i, deg in { -25, 27, -44 } do
			local at = Fright.stand(w, eye.Position, Fright.turned(way, deg), ({ 6.6, 7.4, 8 })[i], 1.4)
			if at and level(at - w.feet()).Magnitude > 4.6 and level(at - ring.mid).Magnitude > 2.7 and math.abs(at.Y - w.feet().Y) < 3 then
				local s = w.shades.body(BODIES[i])
				if s then
					w.shades.put(s, at, w.feet(), "undead_runner", i)
					s.stare = 1
					local p = add(ring, at, TALL[1], s)
					p.lay = ({ 24, -20, 14 })[i]
					table.insert(stand, p)
				end
			end
		end
		if not w.cast(eye.Position, eye.LookVector * 3.6) then
			local s = w.shades.body(BODIES[4])
			if s then
				w.shades.put(s, w.feet() + way * 9, w.feet(), "undead_runner", 2)
				s.stare = 1
				face = add(ring, w.feet() + way * 9, TALL[1], s)
			end
		end
	end)
	local function comes(dt: number, near: number)
		local p = face
		local s = p and p.on
		if p and s then
			came = math.min(1, came + dt / 0.27)
			w.shades.face(s, w.eye(), 9 - (9 - near) * came * came)
			draw(ring, p) -- (it has just been moved: its eyes with it)
		end
	end
	for i, t in { 4.48, 4.53, 4.58 } do
		r:at(t, function()
			if stand[i] then
				open(ring, stand[i])
				rustle(ring, stand[i], "Leaves", 2)
			end
		end)
	end
	r:at(4.56, function()
		if face then
			open(ring, face)
			w.say("BreathIn", w.eye().Position + w.eye().LookVector * 5, 2)
		end
	end)
	r:during(4.6, 8, function(_, _, dt)
		comes(dt, 2.1)
	end)

	-- what the light shows, once it burns
	return function(): boolean
		if last then
			last.open = false
		end
		if #stand == 0 and not face then
			if black then
				w.dark.lift(0.5)
			end
			return false
		end
		for _, p in stand do
			p.open = true
		end
		if face then
			face.open = true
		end
		local side = Fright.side(w)
		w.dark.lift(0.04)
		w.say("Blow", w.eye().Position + w.eye().LookVector * 5, 0.85)
		w.say("Cry", w.eye().Position + w.eye().LookVector * 4, 0.9, 1.12)
		Fright.strike(w, -1.9, 1.5 * side, 1)
		r:during(0, 0.52, function(_, t, dt)
			-- (it was not where it wanted to be yet)
			local k = 1 - math.clamp((t - 0.04) / 0.1, 0, 1)
			comes(dt, 1.1 + k * k)
			local s = face and face.on
			if s then
				-- its hands come up on both sides of their face
				local eye = w.eye()
				for i, hand in { "Left", "Right" } do
					local x = (3 - i * 2) * 0.62
					s.hands[hand] = {
						at = eye * Vector3.new(x, -0.24, -0.95), fingers = eye:VectorToWorldSpace(Vector3.new(-x * 0.3, 0.5, 0.85)),
						palm = eye:VectorToWorldSpace(Vector3.new(-x, 0, 0.3)), weight = 1,
					}
				end
				s.open = { Left = -0.6, Right = -0.6 }
			end
		end)
		r:at(0.05, function()
			for i, p in stand do
				if p.on then
					w.shades.act(p.on, if i % 2 == 0 then "seize" else "lunge", 1.5)
				end
				p.lay = -p.lay
			end
		end)
		r:at(0.1, function()
			if face then
				face.lay = 21 * side
				w.say("Neck", w.eye().Position + w.eye().LookVector * 3, 1.9)
			end
		end)
		r:at(0.52, function()
			w.dark.dim(0, 0.34, 1.35, 0)
		end)
		r:at(0.57, function()
			clear(ring)
		end)
		local behind = -along(w.eye().LookVector)
		for i = 0, 5 do
			r:at(0.85 + i * 0.16, function()
				w.say("BareStep", w.feet() + behind * (7 + i * 4), 0.9 - i * 0.12)
			end)
		end
		r:ends(2.4)
		return true
	end
end

-- 3: nothing. Then all.
local function ringed(r: Reel.Reel, ring: Ring): Burnt
	local w = ring.w
	local function dark(): boolean
		return not w.calm and (w.eye().Position - ring.mid).Magnitude < 13
	end
	lay(ring, r, 17, { 18, 20 }, TALL)
	local a = w.random:NextNumber(0, 6)
	for i, t in { 1, 1.95 } do
		r:at(t, function()
			w.say("Twig", ring.mid + Vector3.new(math.sin(a + i * 2.6), 0, math.cos(a + i * 2.6)) * 28, 0.8)
		end)
	end
	local walks, runs = false, false
	local side = Fright.side(w)
	-- the flame ducks, as if something had breathed over it. And there they stand
	r:when(2.6, 2.61, dark, function()
		if w.dark.dim(0, 0.17, 0.1, 0.1) then
			bodies(ring, r, 2.71, { 15, -17, 37, -40 }, false)
		end
	end)
	r:at(2.62, function()
		local eye = w.eye()
		for i = 0, 2 do
			w.say("BreathIn", eye.Position + Fright.turned(along(eye.LookVector), 40 + i * 120) * 7, 1.8)
		end
	end)
	r:at(2.86, function()
		ring.loose = false -- (now nobody blinks)
		for _, p in ring.pairs do
			p.tilt, p.lay = 0, 0
			open(ring, p)
		end
	end)
	r:at(3.25, function()
		for _, p in ring.pairs do
			p.lay = 24 * side -- (all to the same side)
		end
		w.say("Neck", w.eye().Position + w.eye().LookVector * 6, 1.9)
	end)
	-- all in one step
	r:at(3.5, function()
		walks = not w.calm
		if walks then
			for _, p in ring.pairs do
				local s = p.on
				if s then
					w.shades.go(s, { p.at, w.feet() }, 4.6)
				end
			end
		end
	end)
	for i = 0, 2 do
		r:at(3.58 + i * 0.36, function()
			if walks then
				for k = 0, 3 do
					w.say("Leaves", w.feet() + Fright.turned(along(w.eye().LookVector), 20 + k * 90) * (13 - i), 2)
				end
			end
		end)
	end
	local black = false
	r:when(4, 4.01, dark, function()
		black = w.dark.dim(0, 1.15, 0.05, 0.4)
	end)
	r:at(4.46, function()
		if black then
			-- (in the black there is nothing of them but the eyes, and these can run as no body can)
			for _, p in ring.pairs do
				local s = p.on
				if s then
					local at = w.shades.head(s)
					p.high = at.Y - p.at.Y
					p.goes = p.high
					p.on = nil
					w.shades.away(s)
					open(ring, p)
				end
			end
			runs = true
			for i = 0, 2 do
				w.say("Leaves", w.feet() + Fright.turned(along(w.eye().LookVector), 60 + i * 120) * 7, 2.4)
			end
		end
	end)
	local n = 0
	r:during(3.5, LONGEST, function(_, t, dt)
		if not walks then
			return
		end
		local feet = w.feet()
		for _, p in ring.pairs do
			local to = level(feet - p.at)
			local least = if runs then 4.5 else NEAREST - 2
			if p.open and not p.on and to.Magnitude > least then
				p.at += to.Unit * math.min(dt * (if runs then 30 else 4.6 * math.min(1, t * 3)), to.Magnitude - least)
				if runs then
					-- (what burns looks larger from afar than it is)
					local less = math.exp(-dt * 2.2)
					p.wide *= less
					p.gap *= less
				else
					p.high = TALL[1] + 0.2 + 0.17 * math.sin(t * 8.7)
					p.goes = p.high
				end
				draw(ring, p)
			end
		end
		-- (the ground under one of them, at each picture)
		n = n % math.max(#ring.pairs, 1) + 1
		local p = ring.pairs[n]
		if p and not p.on and not runs then
			local y = floorAt(ring, p.at)
			if y then
				p.at = Vector3.new(p.at.X, y, p.at.Z)
			end
		end
	end)
	return function(): boolean
		walks = false
		if black then
			-- there is nobody
			clear(ring)
			w.dark.lift(0.05)
			w.say("Puff", ring.mid, 1.4)
			w.rumble(0.5)
		else
			for _, p in ring.pairs do
				gone(ring, p)
			end
		end
		r:at(0.85, function()
			w.say("Breath", if side < 0 then "left" else "right", 1.4)
		end)
		r:ends(2.3)
		return true
	end
end

--==========================================================================
function WatchTrees.spot(w: Fright.World): any?
	local mark = nearestFire(w, function(m: Instance): boolean
		return m:GetAttribute("Catches") == true
	end)
	if not mark then
		return nil
	end
	local his = w.hunter()
	if his and level(his - posOf(mark)).Magnitude < HIM then
		return nil
	end
	return { key = mark.Name, fire = mark }
end

function WatchTrees.begin(w: Fright.World, spot: any?): Reel.Reel?
	local mark: Instance? = if spot then spot.fire else nearestFire(w, function(): boolean
		return true
	end)
	if not mark then
		return nil
	end
	local fire = mark :: Instance
	local real = fire:GetAttribute("Catches") == true
	local r = Reel.new()
	local ring: Ring = { w = w, mid = posOf(fire), pairs = {}, turn = 0, loose = true, his = w.hunter(), dt = 0, rustled = 0 }
	local which = w.seen % 3
	local function burns(): boolean
		-- (nobody stands in the dark for longer than a breath, whatever the fire does)
		return (if real then fire:GetAttribute("Catches") ~= true else r.t >= CATCHES) or (which > 0 and r.t > 5.5)
	end
	r:always(function()
		clear(ring)
		w.hush(false)
	end)
	r:at(0, function()
		w.hush(true)
	end)
	local after: Burnt? = nil
	if which == 0 then
		after = gather(r, ring, w.seen >= 3)
	elseif which == 1 then
		after = creep(r, ring)
	else
		after = ringed(r, ring)
	end
	-- (the eyes live as long as the reel does; what is written after a cut is another chapter)
	local function eyes()
		r:during(0, 30, function(_, _, dt)
			live(ring, dt)
		end)
	end
	eyes()
	local function ends()
		r:cut()
		eyes()
		w.hush(false)
		if not (after and after()) then
			for _, p in ring.pairs do
				gone(ring, p)
			end
			r:ends(1.2)
		end
	end
	r:when(0, LONGEST, burns, ends, ends)
	return r
end

return WatchTrees :: Fright.Module
