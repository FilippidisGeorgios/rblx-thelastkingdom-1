--!strict
--[[
	Fear.Shades (2026-12-30)
	The bodies, the lights and the hand that ONE player sees and nobody else: what a fright is made of. They are nothing to the
	rest of the game: no tag, no place in a fight, no voice of the dead, nothing a blade or an arrow can meet, and the server has
	never heard of them.

	THE BODIES are those that lie on the shelf of every client already (ReplicatedStorage.TLK_Bodies: EnemyService lays them out,
	the loading screen has drawn each of them, so their pictures are there). They are made ready in the quiet seconds after a
	dark place is entered (`ready`), wait far under it, and are never put in or out of the world again: that costs a hitch, and a
	hitch before a fright tells of it.

	THEY ARE MOVED HERE, by the same live motion as the dead (Shared/Anim/ZombieMotion: feet that stand where they stand) and
	their cries (Shared/Anim/ZombieAnims). One going somewhere follows a line of points, takes time to set off, and leans into
	its corners. On top of that a fright may bend one (`bow`, `lean`), lead its hands (`hands`: an arm out of a wall is a body
	that stands in the earth behind it), and draw it elsewhere than it stands (`real`: head down out of a roof, laid in a coffin).

	EARTH THAT FALLS (`crumbs`): a few clods and a breath of dust, out of a wall or down from a roof. They lie where they fell for a
	while.

	Location: ReplicatedStorage.Shared.Fear.Shades (client only; used by Client/Controllers/FrightController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Anim = ReplicatedStorage.Shared.Anim
local ClipPlayer = require(Anim.ClipPlayer)
local Finite = require(Anim.Finite)
local PoseStep = require(Anim.PoseStep)
local Springs = require(Anim.Springs)
local ZombieMotion = require(Anim.ZombieMotion)
local Walkers = require(ReplicatedStorage.Shared.Opening.Walkers)

local Shades = {}

type Pose = { [string]: CFrame }
type Trip = {
	points: { Vector3 }, -- on the ground
	long: { number }, -- studs from the first to each
	gone: number,
	speed: number,
	pace: number, -- how fast just now
	still: boolean?, -- its feet do not hurry: it is already running when it is first seen
	done: (() -> ())?,
}

export type Shade = {
	name: string,
	model: Model,
	root: BasePart,
	rig: ClipPlayer.Rig,
	motion: ZombieMotion.Motion,
	pose: Pose,
	sole: number, -- its root's height over the ground
	at: CFrame,
	used: boolean,
	looks: boolean, -- its head follows this player's eyes, as far as a neck goes and as slowly
	stare: number, -- 0..1: how much its FACE is turned straight to their eyes, whatever its neck and its back say
	tilt: number, -- degrees such a face is laid to its right side
	trip: Trip?,
	clip: any,
	track: any,
	t: number,
	rate: number,
	onStep: ((at: Vector3) -> ())?, -- a foot came down
	landed: number,
	k: number, -- the length of its arms against a common one
	bow: number, -- degrees the back is bent forward, on top of how it stands
	lean: number, -- and to its right side
	hands: { [string]: Walkers.Reach }, -- "Right", "Left": a hand that is led somewhere (all in the world)
	open: { [string]: number }?, -- its fingers: -1 spread, 0 as they hang, 1 a fist
	real: CFrame?, -- where its root is DRAWN, if that is not where it stands (`at`)
}

type Clod = { p: Part, from: Vector3, v: Vector3, spin: Vector3, rest: number }
type Crumb = { c: Clod, s: number, lies: number } -- seconds since it broke loose (under 0: not yet); how long it lies
type Grave = {
	walker: Walkers.Walker,
	crown: number,
	clods: { Clod },
	dust: ParticleEmitter,
	point: Attachment,
	at: Vector3,
	turn: number,
	side: string,
	s: number, -- seconds since the ground broke
	long: number, -- how long it stays out
	on: boolean,
}

local AWAY = CFrame.new(0, -320, 0) -- far under everything (nothing is destroyed above -500)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local stage: Folder? = nil
local bodies: { [string]: { Shade } } = {}
local list: { Shade } = {}
local grave: Grave? = nil
local ground: ((Vector3) -> number?) = function()
	return nil
end
local clips: () -> any = function()
	return nil
end
local random = Random.new()
local started = false
local places = 0
local crumbs: { Crumb } = {}
local nextCrumb = 1
local puff: ParticleEmitter? = nil -- the dust of the crumbs

local function folder(): Folder
	local f = stage
	if f and f.Parent then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = "TLK_Shades"
	new.Parent = Workspace
	stage = new
	return new
end

local function park(): CFrame
	places += 1
	return AWAY + Vector3.new((places % 12) * 14, 0, math.floor(places / 12) * 14)
end

local function take(name: string): Model?
	local shelf = ReplicatedStorage:FindFirstChild("TLK_Bodies")
	local master = shelf and shelf:FindFirstChild(name)
	if not (master and master:IsA("Model") and master.PrimaryPart) then
		return nil
	end
	local m = master:Clone()
	local root = m.PrimaryPart :: BasePart
	root.Anchored = true
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		end
	end
	m:PivotTo(park())
	m.Parent = folder()
	return m
end

local function make(name: string): Shade?
	local m = take(name)
	local rig = if m then ClipPlayer.rig(m) else nil
	if not (m and rig and rig.complete) then
		if m then
			m:Destroy()
		end
		return nil
	end
	local root = m.PrimaryPart :: BasePart
	local seed = random:NextInteger(1, 400)
	local motion = ZombieMotion.new(rig, root, "undead_shambler", seed % 6 + 1, seed)
	return {
		name = name,
		model = m,
		root = root,
		rig = rig,
		motion = motion,
		pose = {},
		sole = motion.ground,
		at = root.CFrame,
		used = false,
		looks = true,
		trip = nil,
		clip = nil,
		track = nil,
		t = 0,
		rate = 1,
		onStep = nil,
		landed = 0,
		k = Walkers.reach(rig),
		bow = 0,
		lean = 0,
		stare = 0,
		tilt = 0,
		hands = {},
		open = nil,
		real = nil,
	}
end

--==========================================================================
-- A BODY
--==========================================================================
-- One of `name` that is not in use; nil when there is no such body on the shelf.
function Shades.body(name: string): Shade?
	local have = bodies[name]
	if not have then
		have = {}
		bodies[name] = have
	end
	for _, s in have do
		if not s.used and s.model.Parent then
			return s
		end
	end
	local s = make(name)
	if s then
		table.insert(have, s)
		table.insert(list, s)
	end
	return s
end

-- Makes bodies in advance, one after another, so that nothing stops when one is wanted. A name that stands there twice: two.
function Shades.ready(names: { string })
	local want: { [string]: number } = {}
	for _, name in names do
		want[name] = (want[name] or 0) + 1
		local have = bodies[name] or {}
		bodies[name] = have
		if #have < want[name] then
			local s = make(name)
			if s then
				table.insert(have, s)
				table.insert(list, s)
			end
			task.wait(0.4)
		end
	end
end

-- Puts one down at `floor` (a point of the ground), its face toward `toward`. `way`: how it stands and walks (ZombieMotion's kinds
-- and variants: "undead_shambler" 1 to 6, "undead_runner"...).
function Shades.put(s: Shade, floor: Vector3, toward: Vector3, kind: string?, variant: number?)
	local at = floor + Vector3.new(0, s.sole, 0)
	s.motion.style = ZombieMotion.styleOf(kind or "undead_shambler", variant or 2)
	s.motion.last = nil
	-- (Straight over it or under it there is no way to look: CFrame.lookAt then answers with numbers that are none, and whoever has one of them
	-- in him is not drawn any more. So nobody ever saw the hand out of the ground, nor whoever came after it in the same body: 2026-12-30.)
	local way = Vector3.new(toward.X - at.X, 0, toward.Z - at.Z)
	s.at = CFrame.lookAlong(at, if way.Magnitude > 1e-3 then way else Vector3.zAxis)
	s.used = true
	s.looks = true
	s.trip = nil
	s.clip, s.track = nil, nil
	s.onStep = nil
	s.landed = s.motion.landed
	s.bow, s.lean, s.stare, s.tilt, s.hands, s.open, s.real = 0, 0, 0, 0, {}, nil, nil
end

-- Where its head is (the middle of it).
function Shades.head(s: Shade): Vector3
	return (s.model:FindFirstChild("Head") :: BasePart).Position
end

-- Its FACE `near` studs before the eyes, wherever its head hangs.
function Shades.face(s: Shade, eye: CFrame, near: number)
	local head = s.model:FindFirstChild("Head") :: BasePart
	local hangs = s.root.CFrame:PointToObjectSpace(head.Position)
	local way = Vector3.new(eye.LookVector.X, 0, eye.LookVector.Z)
	way = if way.Magnitude > 0.05 then way.Unit else Vector3.new(0, 0, -1)
	local at = eye.Position + eye.LookVector * near
	s.at = CFrame.lookAt(at, at - way) * CFrame.new(-hangs)
	s.motion.last = nil
end

-- Sends it along `points` (on the ground). `running`: it is already running when it is first seen.
function Shades.go(s: Shade, points: { Vector3 }, speed: number, running: boolean?, done: (() -> ())?)
	local long = { 0 }
	for i = 2, #points do
		long[i] = long[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	s.trip = { points = points, long = long, gone = 0, speed = speed, pace = if running then speed else 0, still = running, done = done }
end

-- The place on a line of points, `gone` studs from its beginning.
function Shades.along(points: { Vector3 }, long: { number }, gone: number): Vector3
	for i = 2, #points do
		if gone <= long[i] then
			local piece = long[i] - long[i - 1]
			return points[i - 1]:Lerp(points[i], if piece > 1e-4 then math.max(0, gone - long[i - 1]) / piece else 1)
		end
	end
	return points[#points]
end

-- A cry (1 the head thrown up, 2 it cracks to one side and to the other, 3 a shudder from the hips up).
function Shades.cry(s: Shade, which: number, rate: number?)
	local set = clips()
	s.clip, s.track, s.t, s.rate = set and set.aggro[which], nil, 0, rate or 1
end

-- A blow of the bare hands (ZombieAnims' kinds: "lunge", "shove", "seize"...): it only looks like one.
function Shades.act(s: Shade, kind: string, rate: number?)
	local set = clips()
	s.clip, s.track, s.t, s.rate = set and set.attack[kind], set and set.hands[kind], 0, rate or 1
end

function Shades.away(s: Shade)
	s.used = false
	s.trip = nil
	s.clip, s.track, s.onStep, s.real = nil, nil, nil, nil
	s.at = park()
	s.root.CFrame = s.at
	s.motion.last = nil
end

local function walk(s: Shade, trip: Trip, dt: number)
	trip.pace += (trip.speed - trip.pace) * (1 - math.exp(-dt * 7))
	trip.gone += trip.pace * dt
	local total = trip.long[#trip.long]
	local here = Shades.along(trip.points, trip.long, math.min(trip.gone, total))
	-- (it looks where it will be in a moment, so it leans into a corner and does not snap round it)
	local next_ = Shades.along(trip.points, trip.long, math.min(trip.gone + 1.8, total + 0.01))
	local way = next_ - here
	way = Vector3.new(way.X, 0, way.Z)
	local y = ground(here) or here.Y
	local at = Vector3.new(here.X, y + s.sole, here.Z)
	local want = if way.Magnitude > 0.05 then CFrame.lookAt(Vector3.zero, way).Rotation else s.at.Rotation
	local settled = s.at.Position + (at - s.at.Position) * Vector3.new(1, 0, 1)
	-- (over a bump of the earth the body rises softly)
	local high = settled.Y + (at.Y - settled.Y) * (1 - math.exp(-dt * 14))
	s.at = CFrame.new(at.X, if s.motion.last then high else at.Y, at.Z) * s.at.Rotation:Lerp(want, 1 - math.exp(-dt * 12))
	if trip.gone >= total then
		s.trip = nil
		if trip.done then
			trip.done()
		end
	end
end

-- A pose with a number in it that is none: it says so once for each body, and goes on with a motion that is new.
local told: { [Shade]: boolean } = {}
local function heal(s: Shade, p: Pose)
	if not told[s] then
		told[s] = true
		warn(("[Shades] %s cannot be drawn: pose %s, motion %s, itself %s"):format(s.name, tostring(Finite.broken(p)), tostring(Finite.broken(s.motion)), tostring(Finite.broken({ at = s.at, real = s.real, hands = s.hands, bow = s.bow, lean = s.lean, k = s.k, t = s.t, trip = s.trip }))))
	end
	local at = s.at.Position
	if Finite.broken(s.at) then
		s.at = if Finite.broken(at) then AWAY else CFrame.new(at)
	end
	local style = s.motion.style
	s.motion = ZombieMotion.new(s.rig, s.root, "undead_shambler", 2, random:NextInteger(1, 400))
	s.motion.style = style
	s.landed = s.motion.landed
	table.clear(p)
end

local function pose(s: Shade, dt: number)
	if s.trip then
		walk(s, s.trip :: Trip, dt)
		if not s.used then
			return -- (`done` sent it away)
		end
	end
	local p, rig, m = s.pose, s.rig, s.motion
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else s.at.Position
	table.clear(p)
	local root = s.real or s.at
	s.root.CFrame = root
	if s.real then
		eye = s.at:PointToWorldSpace(root:PointToObjectSpace(eye)) -- (it is moved as if it stood: what it looks at is turned with it)
	end
	ZombieMotion.body(m, p, dt, s.at, false, if s.trip then ground else nil)
	if s.bow ~= 0 or s.lean ~= 0 then
		p.UpperTorso = (p.UpperTorso or CFrame.identity) * CFrame.Angles(math.rad(-s.bow), 0, math.rad(-s.lean))
	end
	ZombieMotion.hang(m, rig, p)
	local w = 0
	local open: { [string]: number }? = nil
	local clip = s.clip
	if clip then
		s.t = math.min(s.t + dt * s.rate, clip.length)
		w = math.clamp(s.t / 0.07, 0, 1) * math.clamp((clip.length - s.t) / 0.18, 0, 1)
		ClipPlayer.sample(clip, s.t, p, w)
	end
	ZombieMotion.look(m, rig, p, dt, s.at, eye, if s.looks then 1 else 0)
	if s.stare > 0 and rig.a0.Head and rig.a1.Head then
		local neck = s.at * ClipPlayer.chest(rig, p) * rig.a0.Head
		local want = CFrame.lookAt(neck.Position, eye).Rotation * CFrame.Angles(0, 0, math.rad(-s.tilt))
		p.Head = (p.Head or CFrame.identity):Lerp(neck.Rotation:Inverse() * want * rig.a1.Head.Rotation, math.min(1, s.stare))
	end
	ZombieMotion.legs(m, rig, p, dt, s.at)
	if clip and s.track then
		open = ZombieMotion.hands(m, rig, p, s.at, s.track, s.t, w, eye - Vector3.new(0, 1.25, 0))
	end
	if next(s.hands) then
		Walkers.lead(rig, p, root, s.k, s.hands)
	end
	ZombieMotion.fingers(m, rig, dt, s.open or open)
	if not Finite.pose(p) then
		heal(s, p)
	end
	ClipPlayer.write(rig, p)
	if clip and s.t >= clip.length then
		s.clip, s.track = nil, nil
	end
	if s.onStep and m.landed ~= s.landed then
		(s.onStep :: any)(s.at.Position - Vector3.new(0, s.sole, 0))
	end
	s.landed = m.landed
end

--==========================================================================
-- A HAND OUT OF THE EARTH (from the opening film: Shared/Opening/Stage)
--==========================================================================
local function earthDust(parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(Color3.fromRGB(88, 78, 70))
	e.LightInfluence = 1
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.7, 1.5)
	e.Speed = NumberRange.new(2, 6)
	e.SpreadAngle = Vector2.new(38, 38)
	e.Drag = 3
	e.Acceleration = Vector3.new(0, -3, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Enabled = false
	e.Parent = parent
	return e
end

local function newClod(): Clod
	local p = Instance.new("Part")
	p.Name = "Clod"
	local s = random:NextNumber(0.4, 1) ^ 2 * 0.2
	p.Size = Vector3.new(s * random:NextNumber(0.8, 1.5), s * 0.8, s * random:NextNumber(0.7, 1.3))
	p.Material = Enum.Material.Ground
	p.Color = Color3.fromRGB(58, 46, 36):Lerp(Color3.fromRGB(92, 74, 54), random:NextNumber())
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.CFrame = AWAY
	p.Parent = folder()
	return { p = p, from = Vector3.zero, v = Vector3.zero, spin = Vector3.zero, rest = 0 }
end

local function dig(name: string): Grave?
	local m = take(name)
	local w = if m then Walkers.new(m, "undead_shambler", "none", 41) else nil
	if not (m and w) then
		if m then
			m:Destroy()
		end
		return nil
	end
	w.bow = -12
	-- how high its hair is as it stands, bent
	for _ = 1, 3 do
		Walkers.step(w, 1 / 30, w.root.CFrame, nil)
		task.wait()
	end
	local head = m:FindFirstChild("Head") :: BasePart
	local clods: { Clod } = {}
	for _ = 1, 26 do
		table.insert(clods, newClod())
	end
	local point = Instance.new("Attachment")
	point.Parent = Workspace.Terrain
	return {
		walker = w,
		crown = head.Position.Y + head.Size.Y / 2 - w.root.Position.Y,
		clods = clods,
		dust = earthDust(point),
		point = point,
		at = Vector3.zero,
		turn = 0,
		side = "Right",
		s = 0,
		long = 2.4,
		on = false,
	}
end

--[[
	A hand breaks out of the ground at `at`, its fingers toward `toward`, feels for a foot, shuts on the earth and is drawn down
	again. False when there is no body for it (or one is out already).
]]
function Shades.hand(at: Vector3, toward: Vector3, side: string, long: number): boolean
	local g = grave
	if not g or g.on then
		return false
	end
	local way = toward - at
	g.at, g.side, g.s, g.long, g.on = at, side, 0, long, true
	g.turn = math.atan2(-way.X, -way.Z)
	g.walker.motion.last = nil
	g.point.WorldPosition = at + Vector3.new(0, 0.2, 0)
	g.dust:Emit(12)
	for _, c in g.clods do
		local e, out = random:NextNumber(0, 6.28), random:NextNumber(0.6, 3.4)
		c.from = at + Vector3.new(math.cos(e) * 0.25, -0.1, math.sin(e) * 0.25)
		c.v = Vector3.new(math.cos(e) * out, random:NextNumber(3, 9.5), math.sin(e) * out)
		c.spin = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-9, 9), random:NextNumber(-9, 9))
		c.rest = at.Y + c.p.Size.Y * 0.4
	end
	return true
end

-- Where clod `c` is, `s` seconds after the ground broke: thrown, and lying where it came down.
local function thrown(c: Clod, s: number): CFrame
	local p = c.from + c.v * s + Vector3.new(0, -16 * s * s, 0)
	if p.Y < c.rest and s > 0.05 then
		s = (c.v.Y + math.sqrt(c.v.Y ^ 2 + 64 * math.max(0, c.from.Y - c.rest + 0.2))) / 32
		p = Vector3.new((c.from + c.v * s).X, c.rest, (c.from + c.v * s).Z)
	end
	return CFrame.new(p) * CFrame.Angles(c.spin.X * s, c.spin.Y * s, c.spin.Z * s)
end

local function rise(g: Grave, dt: number)
	g.s += dt
	local s, w, at = g.s, g.walker, g.at
	for _, c in g.clods do
		c.p.CFrame = thrown(c, s)
	end
	local out = if g.side == "Right" then 1 else -1
	-- it shoots up, is laid flat upon the ground, claws it together, and goes back down the way it came
	local down = Springs.smooth((s - 0.62) / 0.4)
	local back = Springs.smooth((s - (g.long - 0.7)) / 0.7)
	local shot = 1 - math.exp(-s * 16)
	local shiver = 0.06 * math.exp(-math.max(0, s - 0.1) * 2)
	local root = CFrame.new(at.X, at.Y - g.crown - 0.12, at.Z) * CFrame.Angles(0, g.turn, 0)
	local high = ((-1.5 + 2.35 * shot) * (1 - down) + 0.24 * down) * (1 - back) - 1.7 * back
	local flat = root:VectorToWorldSpace(Vector3.new(out * (0.25 + 0.35 * down) + shiver * math.noise(s * 17, 3), 0, -(0.1 + 1.15 * down - 0.5 * back)))
	w.hands[g.side] = {
		at = Vector3.new(at.X + flat.X, at.Y + high + shiver * math.noise(s * 19, 8), at.Z + flat.Z),
		fingers = root:VectorToWorldSpace(Vector3.new(0.12 * out, 1 - 1.1 * down, -0.12 - 0.9 * down)),
		palm = root:VectorToWorldSpace(Vector3.new(0, -0.1 - 0.9 * down, -1 + 0.9 * down)),
		weight = 1,
	}
	w.open = { [g.side] = -1 + 1.5 * Springs.smooth((s - 0.16) / 0.3) - 0.9 * down + 1.3 * Springs.smooth((s - 1.15) / 0.5) }
	Walkers.step(w, dt, root, function()
		return root.Position.Y - w.sole
	end)
	if s >= g.long + 0.2 then
		g.on = false
		Walkers.park(w, park())
	end
end

--[[
	`many` crumbs of earth break loose at `at` over `seconds` (nil: at once) and fall: `out` the way they are thrown (the wall's
	normal; nil: straight down, out of a roof). They lie on the floor for `lies` seconds (nil: 18).
]]
function Shades.crumbs(at: Vector3, many: number, out: Vector3?, seconds: number?, lies: number?)
	local floor = ground(at - Vector3.new(0, 1, 0)) or at.Y - 6
	local side = if out then out.Unit else Vector3.zero
	for i = 1, math.min(many, 24) do
		local k = crumbs[nextCrumb]
		if not k then
			k = { c = newClod(), s = 0, lies = 0 }
			crumbs[nextCrumb] = k
		end
		nextCrumb = nextCrumb % 48 + 1
		local c = k.c
		local e = random:NextNumber(0, 6.28)
		local off = Vector3.new(math.cos(e), 0, math.sin(e)) * random:NextNumber(0, 0.7)
		c.from = at + off - side * off:Dot(side)
		c.v = side * random:NextNumber(0.6, 2.4) + Vector3.new(math.cos(e) * 0.4, if out then random:NextNumber(-0.5, 1.4) else 0, math.sin(e) * 0.4)
		c.spin = Vector3.new(random:NextNumber(-7, 7), random:NextNumber(-7, 7), random:NextNumber(-7, 7))
		c.rest = floor + c.p.Size.Y * 0.4
		k.s = -(seconds or 0.08) * (i - 1) / many
		k.lies = (lies or 18) + random:NextNumber(0, 4)
	end
	local have = puff
	if not (have and have.Parent and have.Parent.Parent) then
		local point = Instance.new("Attachment")
		point.Parent = Workspace.Terrain
		local new = earthDust(point)
		new.EmissionDirection = Enum.NormalId.Bottom
		new.Speed = NumberRange.new(0.6, 2.4)
		puff, have = new, new
	end
	local d = have :: ParticleEmitter
	local from = d.Parent :: Attachment
	from.WorldPosition = at
	d:Emit(math.clamp(math.ceil(many * 0.6), 2, 9))
end

-- The last clods lie where they fell until nobody is near; then this puts them away.
function Shades.tidy()
	local g = grave
	if g and not g.on then
		for _, c in g.clods do
			c.p.CFrame = AWAY
		end
	end
end

--==========================================================================
-- A LIGHT
--==========================================================================
export type Glow = { point: Attachment, light: PointLight, off: (seconds: number?) -> () }

-- A light at a point of the air: behind a body it makes a black shape of it. `flicker`: like a flame.
function Shades.glow(at: Vector3, color: Color3, range: number, brightness: number, flicker: boolean?): Glow
	local point = Instance.new("Attachment")
	point.Parent = Workspace.Terrain
	point.WorldPosition = at
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 0
	light.Shadows = false
	light.Parent = point
	local on, t = 1, random:NextNumber(0, 90)
	local seconds = 0
	task.spawn(function()
		local k = 0
		while light.Parent do
			local dt = task.wait()
			t += dt
			if seconds > 0 then
				on = math.max(0, on - dt / seconds)
				if on <= 0 then
					point:Destroy()
					return
				end
			end
			k += (on - k) * (1 - math.exp(-dt * 14))
			light.Brightness = brightness * k * (if flicker then 0.78 + 0.3 * math.noise(t * 3.1, 4) + 0.22 * math.noise(t * 11, 9) else 1)
		end
	end)
	return {
		point = point,
		light = light,
		off = function(fade: number?)
			seconds = math.max(fade or 0.12, 0.01)
		end,
	}
end

--==========================================================================
--[[
	`grounds(point)`: the height of the ground at a point, for the feet. `set()`: the clips of the dead (ZombieAnimController has
	them already).
]]
function Shades.start(grounds: (Vector3) -> number?, set: () -> any)
	ground, clips = grounds, set
	if started then
		return
	end
	started = true
	PoseStep.connect(function(dt: number)
		for _, s in list do
			if s.used then
				pose(s, dt)
			end
		end
		local g = grave
		if g and g.on then
			rise(g, dt)
		end
		for _, k in crumbs do
			if k.lies > 0 then
				k.s += dt
				k.lies -= dt
				k.c.p.CFrame = if k.lies <= 0 then AWAY elseif k.s <= 0 then CFrame.new(k.c.from) else thrown(k.c, k.s)
			end
		end
	end)
end

-- The hand, made ready (it yields).
function Shades.readyHand(name: string)
	if not grave then
		grave = dig(name)
	end
end

--==========================================================================
-- A THING OF THE PLACE, TWICE
--==========================================================================
-- A copy of something that stands in the place (a wrapped body, a skull), for this player's eyes only; it can be moved while the
-- real one stays. `drop` takes it away.
function Shades.copy(thing: Instance): PVInstance?
	local was = thing.Archivable
	thing.Archivable = true
	local copy = thing:Clone()
	thing.Archivable = was
	if not (copy and copy:IsA("PVInstance")) then
		return nil
	end
	local function still(p: Instance)
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		end
	end
	still(copy)
	-- (it is nobody's prop, candle or bell: whoever looks after such things by their tag does not know it)
	local function plain(d: Instance)
		for _, tag in d:GetTags() do
			d:RemoveTag(tag)
		end
	end
	plain(copy)
	for _, d in copy:GetDescendants() do
		still(d)
		plain(d)
	end
	copy.Parent = folder()
	return copy
end

function Shades.drop(copy: Instance?)
	if copy then
		copy:Destroy()
	end
end

-- The folder all of it stands in.
function Shades.folder(): Folder
	return folder()
end

-- Everything out of the picture at once: they are dead, or gone from the place.
function Shades.clear()
	for _, s in list do
		if s.used then
			Shades.away(s)
		end
	end
	local g = grave
	if g and g.on then
		g.on = false
		Walkers.park(g.walker, park())
	end
	for _, k in crumbs do
		k.lies = 0
		k.c.p.CFrame = AWAY
	end
	Shades.tidy()
end

return Shades
