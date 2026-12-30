--!strict
--[[
	Frights.Stranger (2026-12-30)
	THE LIGHT THAT IS NO FRIEND'S. Far down the passage somebody walks with a lantern: a point of light that swings with his steps.
	Only that nobody else is down here. It does not lie: it goes toward the nearest lever that is not pulled yet, and never toward
	the one who hunts. What carries it is never seen; what it does with the lantern is what a man would do.

	THE FIRST TIME IT LEADS. It keeps ahead of them however fast they walk, and waits when they stand still.

	    0.00     some forty studs ahead it comes out from behind whoever carries it, and walks on, round the next bend
	    +1.1     whoever it is hums to himself, a line of a lullaby
	    at the bend  the humming stops. The light is lifted up high toward them: one does that to see who comes. And it is out
	    they go there: there is nothing, no lantern, nobody
	    they go on: iron creaks behind them, their own flame sinks, and there is another light on the walls. The humming, behind them
	    they turn round: it stands on the ground they have just walked over, and burns. Silence. A breath long nothing. Then it is
	             taken up, by nobody. It is lifted to their eyes, to see who they are; half a second it hangs there
	    and it is thrust into their face. Out; and their own with it, half a second
	             the light is back. There is nobody. A breath behind them

	  Who does not turn round is passed by it: it goes by, close to their shoulder, and hums, and nobody carries it. Nine studs before
	  them it stops, is lifted toward them, and is out. Who does not follow in the beginning sees it wait, and go out.

	THE SECOND TIME IT COMES BY ITSELF, AND THERE IS SOMEBODY. Straight at them, swinging; it is lifted up; it is out. The steps go on in
	the dark, up to the edge of their own light, and stop there. A long second. Their light goes out: and before them stands he who
	carries it, the lantern lifted beside his face, and looks who they are (0.75 s). Black. Nobody. The steps go on, behind them now. Who
	turns round sees him walk away with it; he stops, he turns, he lifts it up once more, and is out.

	THE THIRD TIME THERE IS A ROW OF THEM. A light ahead that walks when they walk and stands when they stand. A step behind them: and there
	is one behind them too, just as far off, that does the same. That one goes out while they look; then their own. And there they stand,
	one behind another down the whole passage, each with his lantern, and wait for them to go on (0.9 s). Black. Nobody. One more step.
	(Who never looks behind him sees the one before him go out, and there they stand.)

	THE FOURTH TIME it only goes round the bend, and there is nothing at all. Then all over again.

	Whoever walks toward him has him before his eyes for as long as it takes to come to two studs from him: then it is dark, and nobody.

	With less motion nothing goes out hard, he is only seen from far, and the row is only its lights. It needs forty studs of passage
	before the eyes.

	Location: ReplicatedStorage.Shared.Fear.Frights.Stranger
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CatacombMaze = require(ReplicatedStorage.Shared.World.CatacombMaze)

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Lamp = require(Fear.Lamp)
local Reel = require(Fear.Reel)

local Stranger = {}

local FIRST = { 46, 28 } -- studs ahead, where it is first seen: as far as the way allows
local LEAD = 50 -- studs of the way it goes before them, at most
local KEEPS = { 30, 48 } -- nearer than this it hurries, farther than this it waits
local WALK, HURRY = 9, 19 -- studs a second (they walk 16)
local MEETS = 32 -- studs: so near it notices them
local NIGH = 15.5 -- and nearer than this it does not let them come: just beyond what their own light shows
local PAST = 4.6 -- studs behind them, where it stands
local RAISED = 2.2 -- studs a hand is lifted to hold a light up
local FOLLOWS = 6.5 -- studs: farther behind than this it does not stay while they go on and do not look
local PATIENT = 2.2 -- seconds it waits behind them for their eyes; then it goes past them
local ROOM = 16 -- studs of passage before them, and more when they walk, that it needs for it
local BESIDE, HANDS = 2, 0.7 -- studs from them on its way past; and how far to the right a hand holds it (Fear/Lamp)
local BEFORE = 9 -- studs before them it stops, and looks back
local COMES = 17 -- studs a second, at them
local FACE = 2.5 -- studs from their eyes, where it is out
local STOPS = 9 -- studs: at the edge of their own light
local SHOWS = 3.9 -- studs before their eyes stands he who carries it
local AHEAD = 0.3 -- seconds of their own way he stands farther off, when they walk toward him
local TOUCH = 2.3 -- studs: nearer they do not come to him; the light is out before
local BLINK = 0.06 -- seconds of real black before somebody stands there
local HUNTER = 56 -- studs of passage: so near to him it leads nobody
local HEARD = 8 -- studs: a step far off is heard from this near, or nobody would hear it (only the way it comes from is true)

--==========================================================================
-- THE WAY
--==========================================================================
type Line = { points: { Vector3 }, long: { number }, total: number }

local FLAT = Vector3.new(1, 0, 1)

local function line(points: { Vector3 }): Line
	local long = { 0 }
	for i = 2, #points do
		long[i] = long[i - 1] + ((points[i] - points[i - 1]) * FLAT).Magnitude
	end
	return { points = points, long = long, total = long[#long] }
end

-- The ground under `at` (asked from higher up: beside the middle of a passage it rises); `instead`, when there is no standing there.
local function footing(w: Fright.World, at: Vector3, instead: Vector3): Vector3
	local y = w.ground(at + Vector3.new(0, 2, 0))
	return if y and math.abs(y - instead.Y) < 1.8 then Vector3.new(at.X, y, at.Z) else instead
end

-- The ground of it after `gone` studs.
local function on(w: Fright.World, l: Line, gone: number): Vector3
	local p = w.shades.along(l.points, l.long, math.clamp(gone, 0, l.total))
	return footing(w, p, p)
end

local function whither(w: Fright.World, l: Line, gone: number): Vector3
	local a = w.shades.along(l.points, l.long, math.clamp(gone - 0.6, 0, l.total - 0.1))
	local b = w.shades.along(l.points, l.long, math.clamp(gone + 0.6, 0.1, l.total))
	local way = (b - a) * FLAT
	return if way.Magnitude > 1e-3 then way.Unit else Vector3.new(0, 0, -1)
end

-- How many studs of it somebody at `p` has gone.
local function done(l: Line, p: Vector3): number
	local best, least = 0, math.huge
	for i = 2, #l.points do
		local a, b = l.points[i - 1] * FLAT, l.points[i] * FLAT
		local piece = b - a
		local k = math.clamp((p * FLAT - a):Dot(piece) / math.max(piece:Dot(piece), 1e-6), 0, 1)
		local off = (a + piece * k - p * FLAT).Magnitude
		if off < least then
			best, least = l.long[i - 1] + piece.Magnitude * k, off
		end
	end
	return best
end

local plan: CatacombMaze.Maze? = nil
local levers: { { id: string, c: number, r: number } } = {}

local function maze(): CatacombMaze.Maze
	local have = plan
	if not have then
		local data = Config.get("CatacombsMaze")
		have = CatacombMaze.new(data, Config.get("Catacombs").Layout)
		plan = have
		for _, f in data.Features do
			if f.kind == "lever" then
				table.insert(levers, { id = f.id, c = f.c, r = f.r })
			end
		end
	end
	return have :: CatacombMaze.Maze
end

-- The shortest way from their feet to a lever that is still to be pulled; nil when there is none, or when he stands about there.
local function toLever(w: Fright.World): Line?
	local m = maze()
	local feet = w.feet()
	local here = m:cellAt(feet.X, feet.Z)
	if not here then
		return nil
	end
	local his = w.hunter()
	local there = if his then m:cellAt(his.X, his.Z) else nil
	local best: { CatacombMaze.Cell }? = nil
	for _, lever in levers do
		local mark = w.find("Marks." .. lever.id)
		if mark and not mark:GetAttribute("Turned") then
			local cell = { c = lever.c, r = lever.r }
			local way = m:path(here, cell, false)
			local far = if there then m:reach(there, cell, false) else nil
			if way and #way > 1 and (not best or #way < #best) and (not far or far > HUNTER) then
				best = way
			end
		end
	end
	if not best then
		return nil
	end
	local points = { feet }
	for i = 2, #best do
		local x, z = m:centre(best[i].c, best[i].r)
		table.insert(points, Vector3.new(x, feet.Y, z))
	end
	return line(points)
end

-- Where on the way it is first seen: as far off as can be, before their eyes, with nothing between.
local function first(w: Fright.World, l: Line): number?
	local eye = w.eye().Position
	for far = FIRST[1], FIRST[2], -3 do
		if far < l.total - 8 then
			local p = on(w, l, far) + Vector3.new(0, 2.6, 0)
			if (p - eye).Magnitude > FIRST[2] - 2 and Fright.sees(w, p, 26) then
				return far
			end
		end
	end
	return nil
end

-- Where it stands and waits in the end: as far on as it leads them, seen from some way before it, with some way beyond it.
local function last(w: Fright.World, l: Line, from: number): number?
	for far = math.min(from + LEAD, l.total - PAST - 5), from + 9, -3 do
		local a, b = on(w, l, far - 25) + Vector3.new(0, 4.4, 0), on(w, l, far) + Vector3.new(0, 2.4, 0)
		if w.cast(a, b - a) == nil then
			return far
		end
	end
	return nil
end

--==========================================================================
-- WHAT IT DOES
--==========================================================================
-- True when `test` has held for so many seconds.
local function lasts(w: Fright.World, seconds: number, test: () -> boolean): () -> boolean
	local since: number? = nil
	return function(): boolean
		if test() then
			since = since or w.now()
		else
			since = nil
		end
		return since ~= nil and w.now() - (since :: number) >= seconds
	end
end

-- Where `at` is heard from: that way, but no farther than `far`.
local function from(w: Fright.World, at: Vector3, far: number?): Vector3
	local eye = w.eye().Position
	local to = at - eye
	return eye + to.Unit * math.min(to.Magnitude, far or HEARD)
end

local function apart(w: Fright.World, p: Vector3): number
	return ((p - w.eye().Position) * FLAT).Magnitude
end

-- A step of his there: the farther off, the less of it.
local function step(w: Fright.World, at: Vector3, share: number)
	w.say("BootStep", from(w, at), share * math.clamp(1.25 - apart(w, at) / 45, 0.3, 1))
end

--[[
	Whoever carries it: he goes along `l`, and at every picture `walk(dt, want)` moves him on at up to `want` studs a second (less than
	nothing: back), and his steps are heard. `lift`: how high he holds it, 0 as he walks, 1 up to see who is there; `low` 0..1: how far
	it is set down.
]]
type Carrier = {
	gone: number,
	pace: number,
	lift: number,
	low: number,
	aside: number, -- studs to the right of the middle of the way
	walk: (dt: number, want: number, stop: number?) -> (),
	put: (dt: number?) -> (),
}

local function carrier(w: Fright.World, lamp: Lamp.Lamp, l: Line, start: number, loud: number?): Carrier
	local c = { gone = start, pace = 0, lift = 0, low = 0, aside = 0 } :: any
	local steps, told = 0, 0
	c.put = function(dt: number?)
		local floor = on(w, l, c.gone)
		local way = whither(w, l, c.gone) * (if c.pace < 0 then -1 else 1)
		local ring = Lamp.hand(floor, way, steps, math.abs(c.pace)) + way:Cross(Vector3.yAxis) * c.aside
		if c.lift > 0 then
			-- (held up toward them)
			local to = (w.eye().Position - floor) * FLAT
			ring += Vector3.new(0, RAISED * c.lift, 0) + (if to.Magnitude > 0.1 then to.Unit * 0.9 * c.lift else Vector3.zero)
		end
		if c.low > 0 then
			ring = ring:Lerp(floor + Vector3.new(0, Lamp.FOOT, 0), c.low)
		end
		Lamp.hold(lamp, ring, dt, way)
	end
	c.walk = function(dt: number, want: number, stop: number?)
		c.pace += (want - c.pace) * (1 - math.exp(-dt * 5))
		local go = c.pace * dt
		if stop and (c.gone + go - stop) * math.sign(want) > 0 then
			go = stop - c.gone
			c.pace = 0
		end
		c.gone = math.clamp(c.gone + go, 0, l.total)
		steps += math.abs(go) / Lamp.stride(c.pace)
		if steps - told > 1 then
			told = steps
			step(w, on(w, l, c.gone), loud or 1)
		end
		c.put(dt)
	end
	return c :: Carrier
end

-- Out, and there is no lantern there.
local function gone(w: Fright.World, r: Reel.Reel, lamp: Lamp.Lamp, puff: boolean?)
	if puff then
		w.say("Puff", from(w, Lamp.flame(lamp)))
	end
	Lamp.out(lamp, 0.12)
	r:at(r.t + 0.2, function()
		Lamp.hide(lamp)
	end)
end

local function over(w: Fright.World, r: Reel.Reel, lamp: Lamp.Lamp, puff: boolean?)
	r:cut()
	r:at(0, function()
		gone(w, r, lamp, puff)
	end)
	r:ends(0.7)
end

-- It goes on before them; `meets` when it stands at `rest` and they are near enough, or when they have run after it; `lost` when they do
-- not follow.
local function goesOn(w: Fright.World, r: Reel.Reel, lamp: Lamp.Lamp, l: Line, c: Carrier, rest: number, meets: () -> (), lost: () -> ())
	local waits = 0
	r:at(0.05, function()
		c.put(nil)
		Lamp.light(lamp)
	end)
	r:during(0.07, 40, function(k, _, dt)
		local gap = c.gone - done(l, w.feet())
		local want = if c.gone >= rest or gap > KEEPS[2] then 0 elseif gap < KEEPS[1] then HURRY else WALK
		c.walk(dt, want, rest)
		-- (it waits, and now and then it is lifted a little: are they coming?)
		waits = if want == 0 then waits + dt else 0
		local look = if waits > 1.2 then math.clamp(math.sin((waits - 1.2) * 1.5), 0, 1) else 0
		c.lift += (look * 0.6 - c.lift) * (1 - math.exp(-dt * 6))
		local flame = Lamp.flame(lamp)
		local far = apart(w, flame)
		if (c.gone >= rest and far < MEETS or far < NIGH) and Fright.sees(w, flame, 40) then
			meets()
		elseif k >= 1 or gap > KEEPS[2] + 14 or waits > 6 or far < 10 then
			lost()
		end
	end)
end

-- It is lifted up high toward them, stays so for `seconds`, and `after`. Nobody gets at it before.
local function liftsUp(w: Fright.World, r: Reel.Reel, lamp: Lamp.Lamp, c: Carrier, seconds: number, after: () -> ())
	r:cut()
	r:during(0, seconds, function(k, _, dt)
		c.lift += (1 - c.lift) * (1 - math.exp(-dt * 8))
		c.walk(dt, 0)
		if k >= 1 or apart(w, Lamp.flame(lamp)) < NIGH then
			after()
		end
	end)
end

--==========================================================================
-- THE FIRST TIME: IT LEADS
--==========================================================================
local function leads(w: Fright.World, r: Reel.Reel, lamp: Lamp.Lamp, l: Line, start: number, rest: number)
	local c = carrier(w, lamp, l, start)
	local spot = on(w, l, rest)

	-- (whoever carries it hums to himself, as one does who is alone. When he hears them he stops)
	local hum: any = nil
	local function hums(share: number)
		if not hum or not hum.alive() then
			hum = w.say("Hum", lamp.point, share)
		end
	end
	local function silent()
		if hum then
			hum.stop(0.08)
			hum = nil
		end
	end
	r:always(silent)

	local function throughThem()
		r:cut()
		silent()
		r:at(0, function()
			Lamp.out(lamp, 0.05)
			w.dark.dim(0, 0.55, 1, 0.05)
			w.say("ColdAir", w.eye().Position + w.eye().LookVector * 2)
			w.say("Puff", w.eye().Position + w.eye().LookVector * 2)
			Fright.strike(w, 2, 1.2, 0.7)
		end)
		r:at(if w.calm then 0.5 else 0.1, function()
			Lamp.hide(lamp)
		end)
		r:at(1.25, function()
			w.say("Breath", "behind")
			w.dark.lift(1.6)
		end)
		r:ends(2.8)
	end

	-- At `t` it is lifted to their eyes, to see who they are; half a second; and into their face. (`h`: he who carries it along `way`.)
	local function atThem(h: Carrier, way: Line, t: number)
		local up = h.lift
		r:during(t, t + 0.55, function(k, _, dt)
			h.lift = up + (1 - up) * Fright.ease(k)
			h.walk(dt, 0)
		end)
		r:during(t + 0.55, t + 1.15, function(_, _, dt)
			h.walk(dt, 0)
		end)
		r:at(t + 1.1, function()
			w.say("Whoosh", Lamp.flame(lamp), 0.7)
		end)
		r:during(t + 1.15, t + 4, function(k, _, dt)
			h.walk(dt, COMES * math.sign(done(way, w.feet()) - h.gone))
			if k >= 1 or apart(w, Lamp.flame(lamp)) < FACE then
				throughThem()
			end
		end)
		-- (who runs up to it)
		r:when(0, t + 1.15, function()
			return apart(w, Lamp.flame(lamp)) < FACE
		end, throughThem)
	end

	local function takenUp()
		-- a breath long it only stands there. Then the ring goes up, and it is lifted by nobody
		r:cut()
		silent()
		r:at(0.5, function()
			w.say("Squeal", Lamp.flame(lamp), 0.8)
		end)
		r:during(0.55, 1.25, function(k, _, dt)
			c.low = 1 - Fright.ease(k)
			c.walk(dt, 0)
		end)
		atThem(c, l, 1.2)
	end

	-- They do not turn round. It is taken up behind them, and walks past them, close by their shoulder, and nobody carries it.
	local function goesPast(place: Vector3, a: any)
		r:cut()
		local feet_ = w.feet()
		local way = line({ place, feet_, feet_ + a.way * (a.ahead - 2) })
		local h = carrier(w, lamp, way, 0)
		h.low = 1
		local side = Fright.side(w)
		local seen = lasts(w, 0.15, function()
			return h.gone < done(way, w.feet()) - 1.5 and Fright.sees(w, Lamp.flame(lamp), 30)
		end)
		r:at(0.1, function()
			w.say("Squeal", Lamp.flame(lamp), 0.9)
		end)
		r:during(0, 9, function(k, t, dt)
			local feet = w.feet()
			local mine = done(way, feet)
			local off = (feet - on(w, way, mine)):Dot(whither(w, way, mine):Cross(Vector3.yAxis))
			h.low = 1 - Fright.ease(math.clamp(t / 0.7, 0, 1))
			h.lift = 0.4 * math.clamp((t - 0.7) / 0.6, 0, 1) -- (held up a little, as one does who looks for his way)
			h.aside += (math.clamp(off + side * BESIDE, -2.8, 2.8) - HANDS - h.aside) * (1 - math.exp(-dt * 4))
			h.walk(dt, w.speed() + (if t < 0.7 then 0 else 6.5))
			hums(1.2)
			if seen() then
				-- (they do, after all)
				r:cut()
				silent()
				atThem(h, way, 0.1)
			elseif h.gone > mine + BEFORE then
				-- before them it stops, and is lifted: who is that? And is out
				r:cut()
				silent()
				local up = h.lift
				r:during(0, 1.3, function(k_, _, dt_)
					h.lift = up + (1 - up) * Fright.ease(math.clamp(k_ * 2.4, 0, 1))
					h.walk(dt_, w.speed())
				end)
				r:at(1.3, function()
					w.dark.lift(0.9)
					over(w, r, lamp, true)
				end)
			elseif k >= 1 or h.gone > way.total - 1 or math.abs(off) > 9 then
				silent()
				w.dark.lift(0.8)
				over(w, r, lamp, true)
			end
		end)
	end

	local function standsBehind(at: number)
		r:cut()
		c.gone, c.pace, c.lift, c.low = at, 0, 0, 1
		local place = on(w, l, at)
		local seen = lasts(w, 0.2, function()
			return Fright.sees(w, place + Vector3.new(0, 1, 0), 32)
		end)
		r:at(0, function()
			Lamp.stand(lamp, place, whither(w, l, at))
			Lamp.light(lamp, 1.5)
			w.say("Squeal", place + Vector3.new(0, 1.4, 0))
			w.dark.dim(0.42, 9, 1.4, 0.7)
		end)
		r:at(0.8, function()
			hums(1.2)
		end)
		r:during(0.1, 7, function(k, t)
			local a = w.around
			if seen() then
				takenUp()
			elseif t > PATIENT and a and a.ahead > ROOM + w.speed() * 1.6 then
				goesPast(place, a)
			elseif k >= 1 then
				-- (there is no way before them that it could go: it is blown out behind them)
				silent()
				w.dark.lift(0.8)
				over(w, r, lamp, true)
			elseif Fright.unseen(w, place + Vector3.new(0, 1, 0), 68) then
				-- (it does not stay behind while nobody looks)
				local near = done(l, w.feet()) - FOLLOWS
				if near > c.gone then
					if math.floor(near / 5) > math.floor(c.gone / 5) then
						w.say("BootStep", place, 1.6)
					end
					c.gone = near
					place = on(w, l, near)
					Lamp.stand(lamp, place, whither(w, l, near))
				end
			end
		end)
	end

	local function nobodyThere()
		r:cut()
		local been = false
		r:at(0, function()
			gone(w, r, lamp, true)
		end)
		r:during(0.3, 24, function(k)
			local far = apart(w, spot)
			been = been or far < 6.5
			local mine = done(l, w.feet())
			local at = math.max(rest, mine - PAST)
			if been and mine > rest + PAST and Fright.unseen(w, on(w, l, at) + Vector3.new(0, 1, 0), 58) then
				standsBehind(at)
			elseif k >= 1 or (been and far > 30) or far > 60 then
				r:cut()
				r:ends(0.1)
			end
		end)
	end

	r:at(1.1, function()
		hums(1)
	end)
	goesOn(w, r, lamp, l, c, rest, function()
		silent()
		liftsUp(w, r, lamp, c, 1.25, nobodyThere)
	end, function()
		silent()
		over(w, r, lamp)
	end)
end

--==========================================================================
-- THE SECOND TIME: IT COMES, AND THERE IS SOMEBODY
--==========================================================================
-- The body on its feet at `floor`, its face to `toward`.
local function stands(w: Fright.World, s: any, floor: Vector3, toward: Vector3)
	w.shades.put(s, floor, toward, "undead_shambler", 2)
	s.stare = 1
end

-- `far` studs before their eyes, on the level, if there is room for him.
local function before(w: Fright.World, far: number): (Vector3?, Vector3)
	local eye = w.eye()
	local flat = eye.LookVector * FLAT
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	if w.cast(eye.Position, flat * (far + 1.4)) then
		return nil, flat
	end
	local feet = w.feet()
	local at = feet + flat * far
	return footing(w, at, Vector3.new(at.X, feet.Y, at.Z)), flat
end

local function comes(w: Fright.World, r: Reel.Reel, lamp: Lamp.Lamp, s: any, lit: (any) -> any, ahead: number, behind: number)
	local way, feet = w.around.way, w.feet()
	-- (the line goes from behind them to where it comes from: whoever carries it goes back along it)
	local l = line({ feet - way * math.min(behind - 2, 46), feet + way * math.min(ahead - 2, 56) })
	local c = carrier(w, lamp, l, l.total, 1.3)
	local function gap(): number
		return c.gone - done(l, w.feet())
	end
	-- (it does not run into them who go to meet it)
	local function pace(most: number): number
		local they = w.speed() * w.eye().LookVector:Dot(way)
		return -math.clamp(15 - math.max(0, they), 2.5, most)
	end

	local function goesAway()
		-- behind them, in the dark; and then it burns again
		r:cut()
		c.gone = math.max(0, done(l, w.feet()) - 3)
		c.low, c.lift = 0, 0
		if c.gone < 14 then
			r:ends(0.5)
			return
		end
		local there = false
		local seen = lasts(w, 0.4, function()
			return lamp.lit and Fright.sees(w, s.at.Position, 30)
		end)
		local function turns()
			-- he stops, he turns round, and lifts it up beside his face
			r:cut()
			local from_: CFrame = s.at
			local eye = w.eye().Position
			local to = CFrame.lookAt(from_.Position, Vector3.new(eye.X, from_.Position.Y, eye.Z))
			s.trip = nil
			r:during(0, 2.7, function(_, t, dt)
				-- (the head goes first)
				s.at = from_:Lerp(to, Fright.ease(math.clamp((t - 0.6) / 0.9, 0, 1)))
				s.stare = Fright.ease(math.clamp((t - 0.35) / 0.6, 0, 1))
				Lamp.carried(lamp, s, math.clamp((t - 1.1) / 0.6, 0, 1), dt)
			end)
			r:at(2.7, function()
				w.say("Puff", from(w, Lamp.flame(lamp)))
				w.dark.dim(0, 0.4, 1.4, 0.05)
				Lamp.out(lamp, 0.05)
			end)
			r:at(if w.calm then 3.3 else 2.85, function()
				Lamp.hide(lamp)
				w.shades.away(s)
			end)
			r:at(4, function()
				w.dark.lift(1.4)
			end)
			r:ends(4.8)
		end
		r:during(0, 10, function(k, _, dt)
			if there then
				Lamp.carried(lamp, s, 0, dt)
				local far = apart(w, s.at.Position)
				if seen() then
					turns()
				elseif k >= 1 or s.trip == nil or far > 46 then
					w.dark.lift(1.4)
					over(w, r, lamp)
					r:at(r.t + 0.3, function()
						w.shades.away(s)
					end)
				end
				return
			end
			c.walk(dt, -8)
			Lamp.dark(lamp)
			local far, floor = -gap(), on(w, l, c.gone)
			if far > 15 or (far > 5.5 and Fright.unseen(w, floor + Vector3.new(0, 3, 0), 66)) then
				-- (and its light goes over the walls before them)
				there = true
				local goes = whither(w, l, c.gone)
				stands(w, s, floor, floor - goes)
				s.stare, s.looks = 0, false
				w.shades.go(s, { floor, on(w, l, 0.5) }, 4, true)
				s.onStep = function(at: Vector3)
					step(w, at, 1.6)
				end
				Lamp.carried(lamp, s, 0, nil)
				Lamp.light(lamp, 1.5)
			elseif k >= 1 or c.gone <= 0.5 then
				over(w, r, lamp)
			end
		end)
	end

	local function looksAtThem()
		r:cut()
		local floor, flat = before(w, SHOWS + w.speed() * AHEAD)
		if not floor then
			floor, flat = before(w, SHOWS)
		end
		if floor and not w.calm then
			local shine: any = nil
			local there = false
			r:at(0, function()
				w.dark.dim(0, 1, 1.3, 0.03)
			end)
			-- (a blink of black, and in it he has come)
			r:at(BLINK, function()
				there = true
				stands(w, s, floor, floor - flat)
				s.tilt = 8
				Lamp.carried(lamp, s, 1, nil)
				Lamp.light(lamp, 1.6)
				-- (what falls on his face of it: the lantern itself is beside him)
				shine = lit(w.shades.glow(floor + Vector3.new(0, 4.6, 0) - flat * 1.6, lamp.color, 5.5, 1.3))
				w.say("BreathIn", floor + Vector3.new(0, 5, 0))
				Fright.strike(w, 2.2, -1.4, 0.8)
			end)
			local function vanishes()
				there = false
				Lamp.hide(lamp)
				shine.off(0.04)
				w.shades.away(s)
			end
			r:during(0.02, 0.74, function(_, _, dt)
				if there then
					Lamp.carried(lamp, s, 1, dt)
					if apart(w, s.at.Position) < TOUCH then
						vanishes()
					end
				end
			end)
			r:at(0.75, function()
				if there then
					vanishes()
				end
			end)
		else
			r:at(0, function()
				w.dark.dim(0.3, 0.6, 1, 0.4)
			end)
		end
		r:at(1, function()
			w.say("ColdAir", w.eye().Position + way * 3)
			w.dark.dim(0.45, 7, 1.6, 0.2)
		end)
		r:at(1.35, function()
			w.say("Breath", if Fright.side(w) > 0 then "right" else "left", 0.9)
		end)
		r:at(1.7, goesAway)
	end

	local function inTheDark()
		r:cut()
		r:at(0, function()
			w.say("Puff", from(w, Lamp.flame(lamp)))
			Lamp.out(lamp, 0.12)
		end)
		r:during(0.6, 6, function(k, _, dt)
			c.lift = 0
			c.walk(dt, pace(8.5))
			Lamp.dark(lamp)
			if gap() <= STOPS or k >= 1 then
				-- at the edge of their own light it stops
				r:cut()
				r:at(1.4, looksAtThem)
			end
		end)
	end

	r:at(0.05, function()
		c.put(nil)
		Lamp.light(lamp)
	end)
	r:during(0.07, 9, function(k, _, dt)
		-- (it is lifted while it walks)
		local left = gap()
		c.lift += ((if left < 40 then 1 else 0) - c.lift) * (1 - math.exp(-dt * 5))
		c.walk(dt, pace(10))
		if left <= 27 or k >= 1 then
			inTheDark()
		end
	end)
end

--==========================================================================
-- THE THIRD TIME: A ROW OF THEM
--==========================================================================
-- Where they stand in it, studs behind them and to the side, and who
local ROW = {
	{ far = 3.9, side = 1.2, name = "dead_guard", tilt = -7, lift = 0.85 },
	{ far = 9, side = -1.9, name = "dead_buried", tilt = 10, lift = 0.3 },
	{ far = 14, side = -0.1, name = "dead_starved", tilt = 0, lift = 0.7 },
}
local REST = { { far = 20.5, side = 0.6 }, { far = 27, side = -0.5 } } -- of these there is only the light, held up over the heads before
local HELD = 6.2 -- studs over the ground

type One = { s: any, lamp: Lamp.Lamp }

local function row(w: Fright.World, r: Reel.Reel, before_: Lamp.Lamp, after: Lamp.Lamp, all: { One }, lit: (any) -> any, ahead: number, behind: number)
	local way, feet = w.around.way, w.feet()
	local far = { math.min(ahead - 3, 40), -math.min(behind - 3, 40) }
	local l = line({ feet - way * (behind - 1), feet + way * (ahead - 1) })
	local lamps = { before_, after }
	local steps, told, pace = 0, 0, 0
	local function at(i: number): number
		return math.clamp(done(l, w.feet()) + far[i], 1, l.total - 1)
	end
	local function put(dt: number?)
		for i, lamp in lamps do
			Lamp.hold(lamp, Lamp.hand(on(w, l, at(i)), way, steps + i * 0.4, pace), dt, way)
		end
	end
	local moves = true
	r:during(0, 30, function(_, _, dt)
		if not moves then
			return
		end
		-- (they set out when these do, and stop one step later)
		pace += (w.speed() - pace) * (1 - math.exp(-dt * 6))
		steps += pace * dt / Lamp.stride(pace)
		put(dt)
		if after.lit and steps - told > 1 then
			told = steps
			step(w, on(w, l, at(2)), 1.6)
		end
	end)

	local function shows()
		-- the whole row is there, one behind another, and looks at them
		local eye = w.eye()
		local back = if eye.LookVector:Dot(way) > 0 then way else -way
		local look = eye.LookVector * FLAT
		if look.Magnitude > 0.05 and look.Unit:Dot(back) > 0.7 and w.cast(eye.Position, look.Unit * 16) == nil then
			back = look.Unit -- (right before their eyes, if the passage lets them stand so)
		end
		local right = back:Cross(Vector3.yAxis)
		local feet_ = w.feet() + back * (w.speed() * AHEAD)
		local free = w.cast(eye.Position, back * 30)
		local room = (if free then free.far - 1.5 else 30) - w.speed() * AHEAD
		local stood: { One } = {}
		local shine: { any } = {}
		for i, one in all do
			local p = ROW[i]
			if p.far < room then
				local middle = feet_ + back * p.far
				middle = footing(w, middle, Vector3.new(middle.X, feet_.Y, middle.Z))
				local aside = w.cast(middle + Vector3.new(0, 3, 0), right * (p.side + 1.1 * math.sign(p.side)))
				local floor = if aside then middle else footing(w, middle + right * p.side, middle)
				stands(w, one.s, floor, feet_)
				one.s.tilt = p.tilt
				Lamp.carried(one.lamp, one.s, p.lift, nil, if p.side > 0 then "Left" else "Right")
				Lamp.light(one.lamp, 1.3, 9)
				-- (what falls on his face of it)
				table.insert(shine, lit(w.shades.glow(floor + Vector3.new(0, 4.4, 0) - back * 1.5, one.lamp.color, 4.6, 1.1)))
				table.insert(stood, one)
			end
		end
		moves = false
		for i, lamp in lamps do
			local p = REST[i]
			if p.far < room then
				Lamp.hold(lamp, feet_ + back * p.far + right * p.side + Vector3.new(0, HELD, 0), nil, back)
				Lamp.light(lamp)
			else
				Lamp.hide(lamp)
			end
		end
		w.say("BreathIn", eye.Position + back * 5)
		Fright.strike(w, 2, 1.4, 0.8)
		local function vanish()
			for _, g in shine do
				g.off(0.04)
			end
			for _, one in stood do
				Lamp.hide(one.lamp)
				w.shades.away(one.s)
			end
			for _, lamp in lamps do
				Lamp.hide(lamp)
			end
			table.clear(shine)
			table.clear(stood)
		end
		r:during(r.t, r.t + 0.9, function(k)
			local first_ = stood[1]
			if k >= 1 or (first_ and apart(w, first_.s.at.Position) < TOUCH) then
				vanish()
			end
		end)
	end

	-- It goes along the row: the one they look at is out, then the other, and then they themselves.
	local waved = false
	local function wave(one: Lamp.Lamp, other: Lamp.Lamp)
		if waved then
			return
		end
		waved = true
		local t = r.t
		r:at(t + 0.05, function()
			w.say("Puff", from(w, Lamp.flame(one)))
			Lamp.out(one, 0.1)
		end)
		r:at(t + 1.1, function()
			Lamp.out(other, 0.1)
			w.dark.dim(0, 1.05, 1.3, 0.03)
		end)
		if not w.calm then
			r:at(t + 1.1 + BLINK, shows) -- (their own light is out: in that blink they have come)
		end
		r:at(t + 4, function()
			w.say("BootStep", "behind", 1.6)
		end)
		r:ends(t + 5)
	end
	r:at(0.05, function()
		put(nil)
		Lamp.light(before_)
	end)
	-- the one behind burns as soon as nobody looks there; they are told of it by steps that are none of theirs
	r:when(2.4, 9, function()
		return Fright.unseen(w, Lamp.flame(after))
	end, function()
		Lamp.light(after)
		told = steps
		w.say("BootStep", from(w, on(w, l, at(2)), 5), 1.5)
	end)
	local behind_ = lasts(w, 0.8, function()
		return after.lit and Fright.sees(w, Lamp.flame(after), 24)
	end)
	r:during(2.6, 9.5, function(k)
		if behind_() then
			wave(after, before_)
		elseif k >= 1 or apart(w, Lamp.flame(before_)) < NIGH then
			-- (they never look behind them: then it is the one before them that is out, and there they stand)
			wave(before_, after)
		end
	end)
end

--==========================================================================
function Stranger.begin(w: Fright.World): Reel.Reel?
	local a = w.around
	if not a or a.ahead < 40 then
		return nil
	end
	local which = w.seen % 4
	if (which == 2 and a.behind < 28) or (which == 1 and a.behind < 22) then
		which = 0
	end

	-- (the way is asked for first: without one nothing is touched)
	local l: Line? = nil
	local start, rest: number? = 0, nil
	if which == 0 or which == 3 then
		l = toLever(w)
		if not l or ((l.points[2] - l.points[1]) * FLAT).Unit:Dot(a.way) < 0.75 then
			return nil
		end
		local far = first(w, l)
		if not far then
			return nil
		end
		start = far
		rest = last(w, l, start)
		if which == 0 and not rest then
			which = 3 -- (it goes on before them, and that is all)
		end
	end

	local r = Reel.new()
	local lamps: { Lamp.Lamp } = {}
	local bodies: { any } = {}
	local shine: { any } = {}
	r:always(function()
		for _, lamp in lamps do
			Lamp.away(lamp)
		end
		for _, g in shine do
			g.off(0.04)
		end
		for _, s in bodies do
			w.shades.away(s)
		end
	end)
	local function lantern(): Lamp.Lamp?
		local lamp = Lamp.new(w)
		if lamp then
			table.insert(lamps, lamp)
		end
		return lamp
	end
	local function lit(glow: any): any
		table.insert(shine, glow)
		return glow
	end
	-- (he is only there when he is wanted; till then he waits far below)
	local function somebody(name: string): any
		local s = w.shades.body(name)
		if s then
			table.insert(bodies, s)
			s.used = true
		end
		return s
	end
	local lamp = lantern()
	if not lamp then
		return nil
	end

	if which == 1 then
		local s = somebody("dead_buried")
		if not s then
			Reel.stop(r)
			return nil
		end
		comes(w, r, lamp, s, lit, a.ahead, a.behind)
	elseif which == 2 then
		local after = lantern()
		local all: { One } = {}
		for _, p in ROW do
			local s, held = somebody(p.name), lantern()
			if s and held then
				table.insert(all, { s = s, lamp = held })
			end
		end
		if not after then
			Reel.stop(r)
			return nil
		end
		row(w, r, lamp, after, all, lit, a.ahead, a.behind)
	elseif which == 0 and l and rest then
		leads(w, r, lamp, l, start, rest)
	elseif l then
		-- it goes on, and is gone
		local way = l
		local c = carrier(w, lamp, way, start)
		local function out()
			over(w, r, lamp)
		end
		goesOn(w, r, lamp, way, c, math.min(way.total, start + 24), out, out)
	end
	return r
end

return Stranger :: Fright.Module
