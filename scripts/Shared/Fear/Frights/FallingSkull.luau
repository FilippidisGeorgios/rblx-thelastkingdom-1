--!strict
--[[
	Frights.FallingSkull (2026-12-30)
	SOMEBODY SITS IN THE TREES AND HAS A ROPE. On the rope is a stag's skull, with its antlers. Nobody is ever seen; one hears the
	branches, one sees what he lets down, and how it is pulled up again.

	THE FIRST TIME, while they walk:
	    0.00     a branch creaks above them, bark falls into their light
	    0.55     the skull falls out of the dark,
	    0.77     and hangs before their eyes, a moment; the rope cries out
	    1.10     it swings away from them, turning, until the light hardly reaches it,
	    2.00     and comes back, straight at them, and grows,
	    2.80     and does not swing away again. It hangs there, two studs before their face, and lays its head on one side
	    3.40     three pulls, and it is gone, up into the dark. The branches creak, over them and away
	THE SECOND TIME a rope hangs over the way, with nothing on it, and sways. They go past; or they stand and wonder, and it is drawn up.
	It falls BEHIND them, hangs there, and has all the time until they turn round.
	THE THIRD TIME it stands on the way, on the ground, its rope goes off between the trees. When they come to it the rope is drawn tight,
	the skull turns its face to them, and is dragged away into the dark: once, twice, and then as fast as one can run. It is quiet.
	Then it comes back from there through the air, at their face.
	THE FOURTH TIME the branches creak along above them and bark falls, and nothing comes. Behind them something is let down, far behind.

	With "less motion" it does not fall and does not swing at them: it is let down slowly, turns its face to them, and is drawn up.
	One could walk through it. There is never a neck, nor a loop: only bone, and the rope is knotted between the antlers.

	Location: ReplicatedStorage.Shared.Fear.Frights.FallingSkull
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local FallingSkull = {}

local PALE = Color3.fromRGB(178, 186, 200)
local UP, LEVEL = Vector3.yAxis, Vector3.new(1, 0, 1)
local AWAY = CFrame.new(0, -400, 0)

-- the thing itself
local SIZE = 0.7 -- of the skull on the shelf (that is 3.8 wide and 4 high with its antlers)
local CROWN, FACE = 0.08, 0.22 -- so much of its height under its middle: where the rope is knotted, and the middle of its face
local PIECES, STRETCH = 4, 1.4 -- the rope: four pieces of the one on the shelf (3.2 long), each a little longer
local NODS = 14 -- its muzzle hangs so many degrees
local TILTS = 24 -- and so far it lays its head on one side

-- 1: it falls and swings
local WARNS = 0.55 -- the branch creaks so long before
local FALL, HIGH, LEAST = 0.22, 17, 7 -- how long it falls, from how high; and from no lower
local REACH, HOLDS = 2.9, 0.32 -- so far before their eyes it stops (they walk on meanwhile), and hangs there so long
local BESIDE = 0.5
local SWINGS, WIDE = 1.75, 3 -- away from them and back: so long, and twice so far
local NEAR = 2.3 -- where it stays the second time, before their eyes
local STAYS = 0.6
local SOFTLY, SOFT_FAR = 1.6, 6 -- less motion: how long it is let down, and how far from them

-- the pulls: seconds, how high the rope has come then; between them it hangs still
local PULL, REST = 0.13, 0.17
local PULLS = { 1.5, 3.4 }
local GONE = 0.42 -- and the last one, all the way

-- 2: the empty rope
local HANGS_AT = 17 -- so far ahead
local PAST = 4.5 -- they are past it
local WONDERS = 2.6 -- or have looked at it so long; then it goes up first:
local UPWARD, THEN = 0.3, 0.55 -- so quickly, and so long nothing
local BACK = 3.4 -- so close behind them it falls
local PATIENCE = 4.5 -- it waits so long to be seen

-- 3: on the way
local LIES_AT = 17
local COME_NEAR, STARED = 11.5, 2 -- it is dragged off when they are so near, or have looked at it so long
local TAUT, LOOKS = 0.14, 0.5
local DRAG = { { 0.16, 1.7, 0.3 }, { 0.2, 4.4, 0.24 } } -- a pull: seconds, how far it is then, how long it rests
local RUNS, OFF = 24, 15 -- and off: studs a second, and how far
local QUIET = 1.3 -- so long nothing
local COMES, FROM, TOUCH = 0.8, 11, 0.16 -- it swings at them: how long, from how far, and how long it stays there

-- 4: far behind
local FAR_BACK = 10.5

type Hang = { skull: BasePart, height: number, ropes: { BasePart }, piece: number, copies: { Instance }, glow: any }
type Scene = { w: Fright.World, r: Reel.Reel, h: Hang, side: number }

--==========================================================================
-- THE SKULL AND ITS ROPE
--==========================================================================
local function firstPart(thing: Instance?): BasePart?
	return if not thing then nil elseif thing:IsA("BasePart") then thing else thing:FindFirstChildWhichIsA("BasePart", true)
end

local function level(v: Vector3): Vector3
	local flat = v * LEVEL
	return if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
end

-- Copies of the two things on the shelf, far away under the earth.
local function make(w: Fright.World): Hang?
	local bone, rope = w.thing("StagSkull"), w.thing("Rope")
	if not (bone and rope) then
		return nil
	end
	local h = { ropes = {}, copies = {}, glow = nil, piece = 0, height = 0 } :: any
	local function copy(thing: Instance): BasePart?
		local c = w.shades.copy(thing)
		if c then
			table.insert(h.copies, c)
		end
		return firstPart(c)
	end
	local skull = copy(bone)
	if skull then
		skull.Size *= SIZE
		skull.CFrame = AWAY
		h.skull, h.height = skull, skull.Size.Y
	end
	for _ = 1, PIECES do
		local p = copy(rope)
		if p then
			h.piece = p.Size.Y * STRETCH
			p.Size = Vector3.new(p.Size.X, h.piece + 0.12, p.Size.Z)
			p.CFrame = AWAY
			table.insert(h.ropes, p)
		end
	end
	return h
end

-- One piece of rope, its middle at `at`, along `line`.
local function lay(p: BasePart, at: Vector3, line: Vector3)
	local right = line:Cross(if math.abs(line.Z) < 0.9 then Vector3.zAxis else Vector3.xAxis).Unit
	p.CFrame = CFrame.fromMatrix(at, right, line)
end

-- The skull with its crown at `crown`, upright along `up`, its face toward `look`, its muzzle `nod` degrees down, its head `tilt` degrees
-- on one side.
local function bone(h: Hang, crown: Vector3, up: Vector3, look: Vector3, nod: number, tilt: number?)
	local right = look:Cross(up).Unit
	h.skull.CFrame = CFrame.fromMatrix(crown, right, up) * CFrame.Angles(0, 0, math.rad(tilt or 0)) * CFrame.Angles(math.rad(-nod), 0, 0) * CFrame.new(0, CROWN * h.height, 0)
end

-- All of it: the rope comes down from `top` to the crown.
local function hang(h: Hang, crown: Vector3, top: Vector3, look: Vector3, nod: number?, tilt: number?, empty: boolean?)
	local up = (top - crown).Unit
	for i, p in h.ropes do
		lay(p, crown + up * ((i - 0.5) * h.piece), up)
	end
	if not empty then
		bone(h, crown, up, look, nod or NODS, tilt)
		if h.glow then
			h.glow.point.WorldPosition = crown + look * 1.7 - UP * 1.6
		end
	end
end

-- How high the crown is above the middle of its face.
local function overFace(h: Hang): number
	return (FACE - CROWN) * h.height
end

local function long(h: Hang): number
	return PIECES * h.piece
end

-- A weak light of its own: whoever has no lantern in the hand sees it too.
local function shine(c: Scene, at: Vector3, more: number?)
	c.h.glow = c.w.shades.glow(at, PALE, 5 * (more or 1), 0.7 * (more or 1))
end

local function put(c: Scene, seconds: number)
	local h = c.h
	if h.glow then
		h.glow.off(seconds)
		h.glow = nil
	end
	h.skull.CFrame = AWAY
	for _, p in h.ropes do
		p.CFrame = AWAY
	end
end

-- Where the crown is now.
local function crown(h: Hang): Vector3
	return (h.skull.CFrame * CFrame.new(0, -CROWN * h.height, 0)).Position
end

-- Bark and dry leaves come down out of the branches over `at`. (The clods find the ground when they begin not higher than this.)
local function bark(w: Fright.World, at: Vector3, many: number, seconds: number)
	w.shades.crumbs(Vector3.new(at.X, w.feet().Y + 5.8, at.Z), many, nil, seconds, 12)
end

-- Free of trunks and roofs above `at`: how many studs.
local function sky(w: Fright.World, at: Vector3): number
	local hit = w.cast(at, UP * (HIGH + 1))
	return if hit then hit.far - 1 else HIGH
end

--==========================================================================
-- UP AGAIN, AND AWAY OVER THEIR HEADS
--==========================================================================
-- `low`: where its crown is now, `look`: where its face is turned; `rest`: where the rope would let it hang (nil: there).
local function hauled(c: Scene, low: Vector3, look: Vector3, rest: Vector3?)
	local w, r, h = c.w, c.r, c.h
	local soft = w.calm
	r:cut()
	local under = rest or low
	local top = under + UP * long(h)
	local at, was = 0, 0
	local function pull(seconds: number, high: number, last: boolean)
		local from, begins = was, at
		r:at(begins, function()
			w.say("Rope", low + UP * (from + 1), if last then 1 else 0.8)
			if last then
				bark(w, under, 8, 0.7)
			end
		end)
		r:during(begins, begins + seconds, function(k)
			local y = from + (high - from) * (if last then k * k elseif soft then Fright.ease(k) else 1 - (1 - k) ^ 3)
			local turned = Fright.turned(look, (y / 2) * 9 * c.side)
			hang(h, low:Lerp(under, math.min(1, y / 3.4)) + UP * y, top + UP * y, turned, NODS + 6 * math.min(1, y))
		end)
		at, was = begins + seconds + (if last then 0 else REST), high
	end
	if soft then
		pull(1.5, HIGH, true)
	else
		for _, high in PULLS do
			pull(PULL, high, false)
		end
		pull(GONE, HIGH, true)
	end
	r:at(at + 0.02, function()
		put(c, 0.3)
	end)
	-- and he goes on, up there, before them
	for i, d in { 7, 15 } do
		r:at(at + 0.7 + (i - 1) * 1.15, function()
			w.say("Creak", w.eye().Position + w.around.way * d + UP * 11, 0.8 - i * 0.15)
			bark(w, w.feet() + w.around.way * (d - 1), 4, 0.4)
		end)
	end
	r:at(at + 1.2, function()
		w.hush(false)
	end)
	r:ends(at + 2.6)
end

--==========================================================================
-- THE FIRST: it falls before them, and comes back at them
--==========================================================================
local function falls(c: Scene)
	local w, r, h = c.w, c.r, c.h
	local eye = w.eye()
	local before, going = eye.Position, level(eye.LookVector) * w.speed()
	local axis = level(eye.LookVector)
	local side = axis:Cross(UP) * (BESIDE * c.side)
	-- where the rope's end would be if everything hung still. (It does not: it is let fall slanting, toward them)
	local far = if w.calm then SOFT_FAR else REACH + WIDE
	local rest = eye.Position + axis * far + side + UP * overFace(h)
	local free = w.cast(eye.Position, axis * (far + WIDE + 1.5 + w.speed() * FALL))
	local high = math.min(HIGH, sky(w, rest))
	r:cut()
	if free or high < LEAST then
		-- (there is no room any more: a branch has creaked, and that was all)
		r:at(0.6, function()
			w.hush(false)
		end)
		r:ends(1)
		return
	end
	shine(c, rest + UP * high)

	-- It keeps before them, unless they turn from it: the point it hangs from goes where it has to be (nobody sees that point).
	local clear, asked = true, 0
	local function follow(dt: number, quick: number, apart: number)
		local now = w.eye()
		going += ((now.Position - before) / math.max(dt, 1e-3) * LEVEL - going) * (1 - math.exp(-dt * 10))
		before = now.Position
		local look, to = level(now.LookVector), (rest - now.Position) * LEVEL
		if to.Magnitude < 0.5 or look:Dot(to.Unit) < 0.45 then
			return
		end
		asked -= dt
		if asked <= 0 then
			asked = 0.15
			clear = w.cast(now.Position, look * (NEAR + 2 * WIDE)) == nil
		end
		local goal = now.Position + going / quick + (if clear then look else to.Unit) * apart + UP * overFace(h)
		rest += (goal - rest) * (1 - math.exp(-dt * quick))
		local new = (rest - now.Position) * LEVEL
		if new.Magnitude > 0.5 then
			axis = new.Unit
		end
	end
	-- `off` studs away from them (on the circle that the rope allows), its face turned by `turn` degrees from their eyes
	local function swung(off: number, slack: number, turn: number, nod: number, tilt: number?)
		local l = long(h)
		local low = rest + axis * off + UP * (l - math.sqrt(l * l - off * off) - slack)
		hang(h, low, rest + UP * l, Fright.turned(-axis, turn), nod, tilt)
	end
	local lost = 0
	local function gone(dt: number): boolean
		lost = if Fright.unseen(w, h.skull.Position, 66) then lost + dt else 0
		return lost > 0.4
	end

	if w.calm then
		r:during(0, SOFTLY, function(k, _, dt)
			follow(dt, 3, SOFT_FAR)
			local y = high * (1 - Fright.ease(k))
			hang(h, rest + UP * y, rest + UP * (y + long(h)), Fright.turned(-axis, 120 * (1 - k)), NODS)
		end)
		r:at(SOFTLY - 0.4, function()
			w.say("Rope", rest + UP * 3, 0.6)
		end)
		r:during(SOFTLY, SOFTLY + 1.5, function(_, t, dt)
			follow(dt, 2, SOFT_FAR)
			swung(0, 0, 6 * math.sin(t * 2), NODS * (1 - Fright.ease(math.clamp(t / 0.8, 0, 1))))
			if gone(dt) then
				hauled(c, crown(h), -axis)
			end
		end)
		r:at(SOFTLY + 1.5, function()
			hauled(c, rest, -axis)
		end)
		return
	end

	r:at(0, function()
		w.say("Whoosh", rest + UP * 4, 0.9)
	end)
	r:during(0, FALL, function(k, _, dt)
		follow(dt, 5, REACH + WIDE)
		swung(-WIDE, -high * (1 - k * k), 0, NODS)
	end)
	r:at(FALL, function()
		w.say("KnockWood", crown(h), 1)
		w.say("Rope", crown(h) + UP * 2, 1)
		w.say("Cry", crown(h), 0.85)
		Fright.strike(w, 4, -2 * c.side, 0.8)
		bark(w, crown(h) + axis, 8, 0.5)
	end)
	-- it hangs there, and its antlers shake
	r:during(FALL, FALL + HOLDS, function(_, t, dt)
		follow(dt, 7, REACH + WIDE)
		swung(-WIDE, 0.4 * math.exp(-t * 8) * math.sin(t * 26), 9 * math.exp(-t * 5) * math.sin(t * 34), NODS + 12 * math.exp(-t * 7) * math.sin(t * 22))
	end)
	-- away from them, round about itself, and back: its face is toward them just when it is there
	local leaves = FALL + HOLDS
	r:at(leaves + 0.35, function()
		w.say("Rope", rest + UP * 2, 0.7)
	end)
	r:during(leaves, leaves + SWINGS, function(k, _, dt)
		follow(dt, 5, NEAR + WIDE)
		swung(-WIDE * math.cos(k * math.pi * 2), 0, 360 * c.side * Fright.ease(math.clamp(k / 0.88, 0, 1)), NODS + 10 * math.sin(k * math.pi * 2))
		if gone(dt) then
			hauled(c, crown(h), -axis, rest)
		end
	end)
	r:at(leaves + SWINGS - 0.4, function()
		w.say("Whoosh", crown(h), 0.6)
	end)
	-- there it stays, where no rope would let it stay
	local back = leaves + SWINGS
	r:at(back + 0.14, function()
		w.say("Neck", crown(h), 1)
		w.say("BreathIn", h.skull.Position, 1.6)
		Fright.strike(w, 0, 1.5 * c.side, 0.5)
	end)
	r:during(back, back + STAYS, function(_, t, dt)
		follow(dt, 9, NEAR + WIDE)
		swung(-WIDE, 0, 0, NODS + 6, TILTS * c.side * Fright.ease(math.clamp((t - 0.12) / 0.22, 0, 1)))
	end)
	r:at(back + STAYS, function()
		hauled(c, crown(h), -axis, rest)
	end)
end

local function first(c: Scene)
	local w, r = c.w, c.r
	local at = w.eye().Position + w.around.way * (5 + w.speed() * 0.4) + UP * 8
	r:at(0, function()
		w.hush(true)
		w.say("Creak", at + UP * 3, 1)
		bark(w, at, 6, 0.35)
	end)
	r:at(WARNS, function()
		falls(c)
	end)
end

--==========================================================================
-- THE SECOND: an empty rope, and it falls behind them
--==========================================================================
-- It hangs `apart` studs from them, at the height of their face, where they do not look; until they do, or it has waited long enough.
local function hangsBehind(c: Scene, back: Vector3, apart: number, more: number, found: (low: Vector3, look: Vector3) -> ())
	local w, r, h = c.w, c.r, c.h
	local eye = w.eye().Position
	local rest = eye + back * apart + UP * overFace(h)
	local look = -back
	shine(c, rest, more)
	r:during(0, PATIENCE, function(_, t, dt)
		-- (for a moment it comes after them, if they walk on)
		local now = w.eye().Position
		local goal = now + level(rest - now) * apart + UP * overFace(h)
		rest += (goal - rest) * (1 - math.exp(-dt * 5)) * (if t < 0.8 then Vector3.one else UP)
		local to = level(now - rest)
		look = level(look + to * (dt * 4))
		local sway = math.sin(t * 3.4) * 0.8 * math.exp(-t * 0.5)
		local low = rest + to:Cross(UP) * sway - UP * (0.4 * math.exp(-t * 7) * math.cos(t * 21))
		hang(h, low, rest + UP * long(h), look, NODS)
		if t > 0.05 and Fright.sees(w, h.skull.Position, 42) then
			r:cut()
			found(low, look)
		end
	end)
	r:at(PATIENCE, function()
		hauled(c, rest, look)
	end)
end

local function second(c: Scene, at: Vector3, way: Vector3)
	local w, r, h = c.w, c.r, c.h
	local rest = at + UP * (4.6 + overFace(h))
	local side = way:Cross(UP)
	local function falling()
		r:cut()
		local eye = w.eye()
		local back = -level(eye.LookVector)
		local free = w.cast(eye.Position, back * (BACK + 1.2))
		if free or sky(w, eye.Position + back * BACK) < LEAST then
			put(c, 0)
			r:at(0.3, function()
				w.say("KnockWood", eye.Position + back * 5 + UP * 5, 0.8)
				w.hush(false)
			end)
			r:ends(1.4)
			return
		end
		w.say("Whoosh", eye.Position + back * BACK + UP * 3, if w.calm then 0.4 else 1)
		r:at(0.1, function()
			w.say("KnockWood", w.eye().Position + back * BACK, if w.calm then 0.5 else 1)
			w.say("Rope", w.eye().Position + back * BACK + UP * 2, 1)
			if not w.calm then
				w.say("Cry", w.eye().Position + back * BACK, 0.7)
				Fright.strike(w, 2, 1.5 * c.side, 0.6)
			end
		end)
		hangsBehind(c, back, if w.calm then SOFT_FAR else BACK, 1, function(low, look)
			-- they have turned round to it
			w.say("BreathIn", h.skull.Position, 1.6)
			Fright.strike(w, -2, 0, 0.7)
			local comes = if w.calm then 0 else math.max(0, ((low - w.eye().Position) * LEVEL).Magnitude - NEAR)
			r:during(0, 0.3 + STAYS, function(_, t)
				local k = Fright.ease(math.clamp(t / 0.3, 0, 1))
				local off = comes * k
				local l = long(h)
				hang(h, low + look * off + UP * (l - math.sqrt(l * l - off * off)), low + UP * l, look, NODS + 6 * k, TILTS * c.side * Fright.ease(math.clamp((t - 0.42) / 0.22, 0, 1)))
			end)
			r:at(0.44, function()
				w.say("Neck", crown(h), 1)
			end)
			r:at(0.3 + STAYS, function()
				hauled(c, crown(h), look, low)
			end)
		end)
	end
	local function drops(low: Vector3)
		r:cut()
		if Fright.sees(w, low + UP, 56) then
			w.say("Rope", low + UP * 3, 0.9)
			r:during(0, UPWARD, function(k)
				local up = low + UP * (HIGH * k * k)
				hang(h, up, up + UP * long(h), way, 0, 0, true)
			end)
			r:at(UPWARD, function()
				put(c, 0)
			end)
			r:at(UPWARD + THEN, falling)
		else
			r:at(0, falling)
		end
	end
	local looked, unseen, creaked = 0, 0, 0
	r:at(0, function()
		w.hush(true)
	end)
	r:during(0.02, 14, function(_, t, dt)
		-- it sways over the way, and there is nothing on it
		local off = math.sin(t * 2.1) * 0.9
		local l = long(h)
		local low = rest + side * off + UP * (l - math.sqrt(l * l - off * off))
		hang(h, low, rest + UP * l, way, 0, 0, true)
		if math.floor(t * 2.1 / math.pi) > creaked then
			creaked += 1
			w.say("Rope", rest + UP * 4, 0.45)
		end
		local eye = w.eye().Position
		local to = (rest - eye) * LEVEL
		local seen = Fright.sees(w, low, 48)
		looked = if seen and to.Magnitude < 12 then looked + dt else looked
		unseen = if seen or to.Magnitude > 13 then 0 else unseen + dt
		if to:Dot(way) < -PAST or looked > WONDERS or unseen > 0.7 then
			drops(low)
		elseif to.Magnitude > 34 or (t > 13.8 and not seen) then
			-- (they have gone another way)
			r:cut()
			put(c, 0)
			w.hush(false)
			r:ends(0.1)
		end
	end)
	r:at(14, function()
		drops(rest)
	end)
end

--==========================================================================
-- THE THIRD: it stands on the way, and is dragged off
--==========================================================================
-- It comes back, on a long rope, from where it went (`off`): out of the dark at their face, and into the dark again.
local function comesBack(c: Scene, off: Vector3)
	local w, r, h = c.w, c.r, c.h
	r:cut()
	local eye = w.eye()
	local from = eye.Position + off * FROM + UP * overFace(h)
	local look = level(eye.LookVector)
	local to = eye.Position + look * NEAR + UP * overFace(h)
	if w.cast(eye.Position, off * FROM) or w.cast(eye.Position, look * (NEAR + 1)) or sky(w, eye.Position) < LEAST then
		w.say("KnockWood", from + UP * 3, 0.7)
		w.hush(false)
		r:ends(1)
		return
	end
	shine(c, from, 0.8)
	-- `k` 0: there; 1: at their face
	local function swung(k: number, tilt: number)
		local l, half = long(h), (to - from) / 2
		local a = math.clamp((half * LEVEL).Magnitude, 0.1, l * 0.8)
		local x = -math.cos(k * math.pi)
		local high = math.sqrt(l * l - a * a)
		local top = (from + to) / 2 + UP * high
		local low = top + half * x - UP * math.sqrt(l * l - (a * x) ^ 2)
		-- (and its face is toward them all the way)
		hang(h, low, top, level(w.eye().Position - low), NODS + 10 * math.sin(k * math.pi), tilt)
	end
	local function follow(dt: number)
		local now = w.eye()
		local new = level(now.LookVector)
		to += (now.Position + new * NEAR + UP * overFace(h) - to) * (1 - math.exp(-dt * 12))
	end
	r:at(COMES - 0.42, function()
		w.say("Whoosh", crown(h), 1)
	end)
	r:during(0, COMES, function(k, _, dt)
		follow(dt)
		swung(k, 0)
	end)
	r:at(COMES, function()
		w.say("Rope", to + UP * 2, 1)
		w.say("Cry", to, 0.85)
		Fright.strike(w, 4, 2 * c.side, 0.8)
	end)
	r:during(COMES, COMES + TOUCH, function(_, t, dt)
		follow(dt)
		swung(1, 14 * math.exp(-t * 6) * math.sin(t * 34))
	end)
	r:during(COMES + TOUCH, 2 * COMES + TOUCH, function(k)
		swung(1 - k, 0)
	end)
	r:at(2 * COMES + TOUCH, function()
		put(c, 0.2)
	end)
	r:at(2 * COMES + TOUCH + 0.5, function()
		w.say("Creak", from + UP * 11, 0.9)
		w.say("Branch", from + UP * 9, 0.7)
		w.hush(false)
	end)
	r:ends(2 * COMES + TOUCH + 1.6)
end

local function third(c: Scene, at: Vector3, way: Vector3, off: Vector3)
	local w, r, h = c.w, c.r, c.h
	local over = (0.5 - CROWN) * h.height - 0.12 -- (its crown, when it stands on its jaw)
	-- the ground that it is dragged over, two studs apart
	local ground: { [number]: number } = {}
	for i = 0, 11 do
		local p = at + off * (i * 2.4)
		ground[i] = w.ground(p + UP * 1.5) or (if i > 0 then ground[i - 1] else at.Y)
	end
	local function onGround(x: number): Vector3
		local i = math.clamp(x / 2.4, 0, 10.99)
		local a = math.floor(i)
		return Vector3.new(at.X, ground[a] + (ground[a + 1] - ground[a]) * (i - a), at.Z) + off * x
	end
	-- `x`: how far it has been dragged; `taut` 0..1: the rope lies on the ground, or is a line
	local tip = off:Cross(UP)
	local function stands(x: number, look: Vector3, lean: number, taut: number, hop: number)
		local crown = onGround(x) + UP * (over + hop)
		bone(h, crown, (UP + tip * math.tan(math.rad(lean))).Unit, level(look), 4)
		local from = crown
		for i, p in h.ropes do
			local to = onGround(x + 1.2 + i * h.piece * 0.94) + UP * 0.14 + tip * (0.8 * math.sin(i * 2.1))
			local line = crown + (onGround(x + 1.2 + PIECES * h.piece) + UP * 1.2 - crown) * (i / PIECES)
			to = to:Lerp(line, taut)
			lay(p, (from + to) / 2, (to - from).Unit)
			from = to
		end
	end
	local looks = Fright.turned(-way, 125 * c.side) -- (it looks into the wood)
	local function drags()
		r:cut()
		local toThem = looks
		r:at(0, function()
			w.say("Rope", at + off * 3 + UP, 1)
			w.hush(true)
		end)
		r:at(TAUT, function()
			w.say("KnockDull", at + UP, 0.9)
			if not w.calm then
				w.rumble(0.5)
			end
		end)
		r:during(0, TAUT + LOOKS, function(_, t)
			local k = Fright.ease(math.clamp((t - TAUT * 0.5) / 0.16, 0, 1))
			toThem = level(w.eye().Position - at)
			stands(0, looks:Lerp(toThem, k) + toThem:Cross(UP) * (0.4 * math.sin(k * math.pi)), 12 * c.side * (1 - k), math.min(1, t / TAUT), 0)
		end)
		local begins, x = TAUT + LOOKS, 0
		for _, pull in DRAG do
			local from, seconds, to = x, pull[1], pull[2]
			r:at(begins, function()
				w.say("Drag", onGround(from), 1)
				w.say("Leaves", onGround(from), 1.4)
			end)
			r:during(begins, begins + seconds + pull[3], function(_, t)
				local k = 1 - (1 - math.clamp(t / seconds, 0, 1)) ^ 2
				stands(from + (to - from) * k, toThem, -16 * math.sin(k * math.pi), 1, 0.25 * math.sin(k * math.pi))
			end)
			begins, x = begins + seconds + pull[3], to
		end
		-- and off
		local away = (OFF - x) / RUNS + 0.18
		r:at(begins, function()
			w.say("Drag", onGround(x), 1)
			w.say("Whoosh", onGround(x), 0.6)
		end)
		for i = 1, 4 do
			r:at(begins + away * i / 5, function()
				w.say("Leaves", onGround(x + i * 2.5), 1.5)
			end)
		end
		r:during(begins, begins + away, function(_, t)
			local gone = math.min(OFF - x, RUNS * math.max(0, t - 0.09) + t * t * 8)
			stands(x + gone, toThem, 20 * math.sin(t * 21), 1, math.abs(math.sin(t * 17)) * 0.35)
		end)
		r:at(begins + away, function()
			put(c, 0.2)
			w.say("Branch", at + off * (OFF + 4), 0.8)
		end)
		r:at(begins + away + (if w.calm then 1.4 else QUIET), function()
			if w.calm or (at - w.feet()).Magnitude > 24 then
				w.hush(false)
				w.say("KnockWood", at + off * (OFF + 9) + UP * 3, 0.7)
				r:cut()
				r:ends(0.6)
			else
				comesBack(c, off)
			end
		end)
	end
	local seen = 0
	r:at(0, function()
		stands(0, looks, 12 * c.side, 0, 0)
	end)
	r:during(0.05, 16, function(_, _, dt)
		local to = at - w.feet()
		seen = if Fright.sees(w, at + UP * 1.4, 44) and to.Magnitude < 15 then seen + dt else seen
		if to.Magnitude < COME_NEAR and Fright.sees(w, at + UP * 1.4, 52) or seen > STARED then
			drags()
		elseif to.Magnitude > 30 or (to:Dot(way) < -3 and Fright.unseen(w, at + UP * 1.4)) then
			-- they have gone another way, or past it with their eyes elsewhere: when they turn there is nothing, but one hears it
			r:cut()
			put(c, 0)
			w.say("Drag", at + off * 6, 0.9)
			r:ends(1.5)
		end
	end)
	r:at(16, drags)
end

--==========================================================================
-- THE FOURTH: nothing comes
--==========================================================================
local function fourth(c: Scene)
	local w, r, h = c.w, c.r, c.h
	for i, d in { 3, 7, 11 } do
		r:at((i - 1) * 1.05, function()
			w.hush(true)
			local way = w.around.way
			w.say("Creak", w.eye().Position + way * d + UP * 10, 0.7 + i * 0.1)
			bark(w, w.feet() + way * (d + 2), 5, 0.4)
		end)
	end
	r:at(4.2, function()
		local eye = w.eye()
		local back = -level(eye.LookVector)
		local free = w.cast(eye.Position, back * (FAR_BACK + 1))
		local apart = if free then free.far - 1.4 else FAR_BACK
		r:cut()
		if apart < 6 then
			w.hush(false)
			r:ends(0.5)
			return
		end
		w.say("KnockWood", eye.Position + back * apart, 0.8)
		w.say("Rope", eye.Position + back * apart + UP * 3, 0.9)
		hangsBehind(c, back, apart, 1.7, function(low, look)
			-- somebody has looked round: it turns away from them, and is drawn up
			w.say("Rope", low + UP * 3, 0.6)
			r:during(0, 1.3, function(k)
				hang(h, low, low + UP * long(h), Fright.turned(look, 150 * c.side * Fright.ease(k)), NODS)
			end)
			r:at(1.3, function()
				hauled(c, low, Fright.turned(look, 150 * c.side))
			end)
		end)
	end)
end

--==========================================================================
function FallingSkull.begin(w: Fright.World): Reel.Reel?
	local eye, way = w.eye().Position, level(w.eye().LookVector)
	if not (w.thing("StagSkull") and w.thing("Rope")) then
		return nil
	end
	-- (all of them need the free sky over the way, and most of them some way)
	local free = w.cast(eye, way * (HANGS_AT + 1.5))
	local ahead = if free then free.far - 1.5 else HANGS_AT
	if ahead < 8 or sky(w, eye + way * math.min(ahead, 8)) < LEAST then
		return nil
	end
	local side = if w.random:NextNumber() < 0.5 then -1 else 1
	local which = w.seen % 4
	local place: Vector3? = nil
	local off = way:Cross(UP) * side
	if (which == 1 or which == 2) and ahead >= 13 then
		-- a place on the way, still in the dark
		local flat = way:Cross(UP)
		local p = eye + way * (if which == 1 then ahead else math.min(ahead, LIES_AT)) + flat * (if which == 1 then 1.3 * side else 0.8 * -side)
		local y = w.ground(p)
		if y and math.abs(y - w.feet().Y) < 4 then
			place = Vector3.new(p.X, y, p.Z)
		end
		if place and which == 2 then
			-- and a free way off it, to one side or the other
			local knee = place + UP * 1.6
			local function open(to: Vector3): boolean
				return w.cast(knee, to * (OFF + 1.5)) == nil
			end
			off = Fright.turned(off, -20 * side)
			if not open(off) then
				off = Fright.turned(-way:Cross(UP) * side, 20 * side)
				place = if open(off) then place else nil
			end
		elseif place and sky(w, place + UP * 4) < LEAST then
			place = nil
		end
	end

	local r = Reel.new()
	local c = nil :: Scene?
	r:always(function()
		w.hush(false)
		if c then
			if c.h.glow then
				c.h.glow.off(0.2)
			end
			for _, copy in c.h.copies do
				w.shades.drop(copy)
			end
		end
	end)
	r:at(0, function()
		local h = make(w)
		if not h then
			r:stop()
			return
		end
		local scene: Scene = { w = w, r = r, h = h, side = side }
		c = scene
		if not h.skull or #h.ropes < PIECES then
			r:cut()
			r:ends(0.05)
			return
		end
		r:cut()
		if which == 1 and place then
			second(scene, place, way)
		elseif which == 2 and place then
			third(scene, place, way, off)
		elseif which == 3 then
			fourth(scene)
		else
			first(scene)
		end
	end)
	return r
end

return FallingSkull :: Fright.Module
