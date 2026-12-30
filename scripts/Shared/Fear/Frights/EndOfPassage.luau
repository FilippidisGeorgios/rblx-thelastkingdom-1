--!strict
--[[
	Frights.EndOfPassage (2026-12-30)
	THE FACE AT THE END. A long way lies before them, and its end is black. In the black two white eyes open, and under them, from the
	middle outward, a crooked row of teeth. ("Put those faces on the walls again.") It is as broad as a door. It has no head that one
	could see: it stands farther off than any lantern reaches, and is drawn on their own screen (Fear/FarFace).

	It lives in that black and nowhere else: when they are twenty studs from the end of the passage, it shuts its eyes; the teeth stay
	for a third of a second longer, and go out from the corners to the middle. At the wall there is bare earth; and inside it
	something scratches. Nothing is heard while it is there: the sounds of the place are gone.

	    THE FIRST TIME   it waits for them
	    0.00   two slits open
	    0.40   the grin spreads from its middle, until 1.0
	           when they come nearer, or after 2.6 s: black points come into its eyes, and it lays its head to one side
	    4.60   it blinks, once
	    5.50   (to whoever only stands and looks) the jaw goes down, slowly
	           it is gone: twenty studs before them; when they have looked away; or after 8 s

	    THE SECOND       it comes nearer each time the flame sinks
	    0.00   it is there within a quarter of a second, teeth and all
	    1.30   the flame sinks, and it shuts its eyes; the flame is back, and it opens them, a third of the way nearer
	    2.90   and again
	    4.40   the light is out for two thirds of a second. In the black it is nine studs before them, its jaw goes down to its breast,
	           it draws in its breath and comes. Then the light is there again, and nobody

	    THE THIRD        it is afraid
	    0.00   it is there, nearer than the first time, and grins at them. Whoever walks toward it does not come nearer: it goes
	           before them
	    1.70   its eyes go away from theirs, to something behind them; its head goes with them; the grin dies
	    2.90   it starts back, deeper into the black, and its eyes are wide open
	    3.50   it looks at them once more, and back again to that
	    4.40   it shuts them. Then one bare foot, and a breath, at their back
	           (whoever turns round before that: there is nobody, and the breath is at their back then too)

	    THE FOURTH       it does not help to turn away
	    0.00   it is there. Whoever looks away from it and down another way finds it at the end of that one, nearer; and of the
	           next. The fourth time it opens its mouth, and the breath is at their ear

	With less motion the flame only sinks, softly, it does not come out of the black, and nothing about it is sudden.

	It is also the one of whom somebody warns them on the lids of the coffins (Frights/Words, "do not turn round"): `glimpse`.

	Location: ReplicatedStorage.Shared.Fear.Frights.EndOfPassage
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local EndOfPassage = {}

--==========================================================================
-- THE NUMBERS
--==========================================================================
-- studs
local GONE = 20 -- sight ends here: nearer than this one would see that there is no head to the face
local NEED = { 36, 32, 28 } -- so far off the end must be: the first time in a visit, the second, every later one
local MOST = 60
local FAR = 42 -- farther off than this it is not drawn (a phone is small): it goes before them until the wall is so near
local BROAD = 2.6 -- half as broad as it is
local SIGHT = 21 -- farther off than this nothing is seen but itself
local FRIEND = 3.6 -- so near to the line from their eyes to it nobody may stand (it is drawn over everything)
local CLOSE = 5.2 -- never nearer to their eyes than this
local APART = 9 -- so far it keeps from the face that lies in the walls (Watcher)
-- degrees
local BEFORE = 24 -- from the middle of what they see: there it opens its eyes
local WIDE = 54 -- farther than this it is out of the picture
-- seconds
local FREE = 0.5 -- so long the way must have lain open before their eyes

local AT_THEM = Vector2.new(0, 0.2) -- its look: at whoever stands before it
local LID = 0.26 -- so much of its eyes is covered then (FarFace)

type Row = { any } -- x, y, z, "N": the place between its eyes, and whither the wall looks

--==========================================================================
-- WHERE
--==========================================================================
local function walls(w: Fright.World): { Row }
	local own = w.rows and w.rows.Walls
	if own then
		return own
	end
	local area = Config.get("Frights").Areas[w.area]
	return area and area.Walls or {}
end

-- What stands between their eyes and it? 0: nothing; 1: something at its edge; 2: something before its middle. Three rays.
-- (It is drawn over everything. A pillar that stands farther off than they can see is black before black: it covers nothing.)
local function between(w: Fright.World, from: Vector3, at: Vector3): number
	local to = at - from
	local far = to.Magnitude
	local hit = w.cast(from, to)
	if hit and hit.far < far - 1.5 then
		return 2
	end
	local across = Sense.level(to):Cross(Vector3.yAxis) * BROAD
	for _, side in { -1, 1 } do
		hit = w.cast(from, to + across * side)
		if hit and hit.far < SIGHT and hit.far < far - 3.5 then
			return 1
		end
	end
	return 0
end

-- Nobody of the others stands between (or would seem to stand behind it).
local function nobody(w: Fright.World, from: Vector3, at: Vector3): boolean
	local to = at - from
	local long = math.max(to:Dot(to), 1)
	for _, feet in w.others() do
		local breast = feet + Vector3.new(0, 3, 0)
		local k = (breast - from):Dot(to) / long
		if k > 0 and k < 1.3 and (from + to * k - breast).Magnitude < FRIEND then
			return false
		end
	end
	return true
end

-- The other face is not there.
local function alone(w: Fright.World, at: Vector3): boolean
	local other = w.wallFace()
	return not (other.hits and (other.middle - at).Magnitude < APART)
end

-- The place that lies most in the middle of what they see, if the way to it is free: its point, and its name.
local function ahead(w: Fright.World): (Vector3?, string)
	local eye = w.eye()
	local from, look = eye.Position, eye.LookVector
	local need = NEED[math.min(w.times("face") + 1, #NEED)]
	local best, least = nil :: Vector3?, math.huge
	local key = ""
	for i, row in walls(w) do
		local at = Vector3.new(row[1], row[2], row[3])
		local to = at - from
		local far = to.Magnitude
		if far >= need and far <= MOST then
			local off = math.deg(math.acos(math.clamp(look:Dot(to / far), -1, 1)))
			if off < BEFORE and off < least then
				best, least, key = at, off, "wall" .. i
			end
		end
	end
	if best and between(w, from, best) == 0 and nobody(w, from, best) and alone(w, best) then
		return best, key
	end
	return nil, ""
end

--[[
	Where it can stand in the black they are looking into. Of five ways a little beside their look those that go far enough: it is in the
	middle of them. Nil: a wall is too near, a friend is there, or the other face.
]]
local function black(w: Fright.World): Vector3?
	local eye = w.eye()
	local dir = eye.LookVector
	if math.abs(dir.Y) > 0.4 then
		return nil
	end
	local sum, many = 0, 0
	for i = -2, 2 do
		if not w.cast(eye.Position, Fright.turned(dir, i * 7) * (GONE + 3)) then
			sum, many = sum + i, many + 1
		end
	end
	if many == 0 then
		return nil
	end
	dir = Fright.turned(dir, sum / many * 7)
	local hit = w.cast(eye.Position, dir * MOST)
	local at = eye.Position + dir * ((if hit then hit.far else MOST) - 1)
	return if between(w, eye.Position, at) == 0 and nobody(w, eye.Position, at) and alone(w, at) then at else nil
end

-- which place has lain before them, and since when
local before, since = "", 0

function EndOfPassage.spot(w: Fright.World): any?
	local at, key = ahead(w)
	if not at then
		before = ""
		return nil
	end
	local now = w.now()
	if key ~= before or now < since then
		before, since = key, now
	end
	return if now - since >= FREE then { key = key, at = at } else nil
end

--==========================================================================
-- WHAT IT DOES
--==========================================================================
local function near(from: number, to: number, k: number): number
	return from + (to - from) * math.clamp(k, 0, 1)
end

--[[
	FOR ANOTHER FRIGHT: it has stood behind them all the time. As soon as their look comes to rest in the black, in the next `wait`
	seconds of the reel's chapter, it opens its eyes. They look past them; then they find them, and are wide. It shuts them, and the
	teeth are there a little longer. Then `done` is told whether there was anything to be seen. What it answers makes an end of it.
]]
function EndOfPassage.glimpse(w: Fright.World, r: Reel.Reel, wait: number, done: (seen: boolean) -> ()): () -> ()
	local far = w.farFace()
	local side = Fright.side(w)
	local soft = if w.calm then 2.4 else 1
	local stay = if w.calm then 1.5 else 1.05
	local at = nil :: Vector3?
	local there, ask, looked, over = 0, 0, Vector3.zero, false
	local function gone()
		over = true
		w.far.hide(far)
	end
	r:always(gone)
	r:during(0, wait + 4, function(_, t, dt)
		if over then
			return
		end
		local eye = w.eye()
		local wall = at
		if not wall then
			if t > wait then
				gone()
				done(false)
			elseif t >= ask then
				ask = t + 0.1
				if eye.LookVector:Dot(looked) > 0.985 then -- (ten degrees in a tenth of a second)
					at = black(w)
				end
				looked = eye.LookVector
			end
			return
		end
		there += dt
		local to = wall - eye.Position
		if to.Magnitude < GONE and there > 0.45 then
			there = math.max(there, stay)
		end
		local hidden = eye.LookVector:Dot(to.Unit) < math.cos(math.rad(WIDE))
		if t >= ask then
			ask = t + 0.1
			hidden = hidden or between(w, eye.Position, wall) > 0 or not nobody(w, eye.Position, wall)
		end
		local shuts = (there - stay) / soft
		if hidden or shuts > 0.55 then
			gone()
			done(true)
			return
		end
		local found = there - 0.4
		local sees = near(0, 1, found / (0.07 * soft))
		w.far.at(far, eye.Position + to.Unit * math.min(GONE + 4, to.Magnitude))
		w.far.set(far, {
			eyes = (near(0, 0.75, there / (0.1 * soft)) + 0.35 * sees) * (1 - near(0, 1, shuts / 0.1)),
			grin = near(0, 1, (there - 0.05) / (0.14 * soft)) * (1 - near(0, 1, (shuts - 0.3) / 0.22)),
			gape = 0,
			gaze = Vector2.new(-side, 0.1):Lerp(AT_THEM, sees),
			pupil = 1,
		}, side * 13 * Fright.ease(math.clamp(found / (0.18 * soft), 0, 1)), 1, LID * (1 - 0.7 * sees))
	end)
	return gone
end

function EndOfPassage.begin(w: Fright.World, spot: any?): Reel.Reel?
	local first = if spot then spot.at else ahead(w) -- (asked for by its name it looks for itself)
	if not first then
		return nil
	end
	local far = w.farFace()
	local n = w.random
	local wall: Vector3 = first -- the end of the passage
	local long = FAR -- so far from their eyes it stands, on the way to that wall: at the wall itself, if that is nearer
	local r = Reel.new()

	-- How they look at it: studs to its wall; and for how long it has not been to be seen.
	local ask, clear, edge, unseen = 0, true, false, 0
	local function regard(dt: number): number
		local eye = w.eye()
		local to = wall - eye.Position
		local studs = math.max(to.Magnitude, 0.1)
		if r.all >= ask then
			ask = r.all + 0.1
			local is = between(w, eye.Position, wall)
			clear, edge = is < 2 and nobody(w, eye.Position, wall), is == 1
		end
		local off = math.deg(math.acos(math.clamp(eye.LookVector:Dot(to / studs), -1, 1)))
		unseen = if clear and off < WIDE then 0 else unseen + dt
		if not clear then
			w.far.hide(far) -- (something is before it, and it is drawn over everything)
		end
		return studs
	end

	-- the face as it is drawn just now
	local eyes, grin, gape, pupil, turn, tilt = 0, 0, 0, 0, 0, 0
	local gaze, lid = AT_THEM, LID
	local function look()
		w.far.set(far, { eyes = eyes, grin = grin, gape = gape, gaze = gaze, pupil = pupil, turn = turn }, tilt, 1, lid)
	end
	local function draw()
		if clear then
			local from = w.eye().Position
			local to = wall - from
			w.far.at(far, from + to.Unit * math.min(long, to.Magnitude))
			look()
		end
	end

	r:always(function()
		w.far.hide(far)
		w.hush(false)
	end)

	-- Bare earth, and something inside it: when they stand before it, or else (they have gone another way) behind them.
	local function scratches(from: number)
		r:when(from, from + 5.5, function(): boolean
			return (wall - w.eye().Position).Magnitude < 9.5
		end, function()
			r:cut()
			r:at(n:NextNumber(0.5, 1.2), function()
				w.say("Scratch", wall, 1)
			end)
			-- (where its mouth was, a little earth comes out of the wall)
			r:at(1.5, function()
				w.shades.crumbs(wall - Vector3.new(0, 2, 0) + Sense.level(w.eye().Position - wall) * 0.3, 9, nil, 0.5)
				w.say("Crumbs", wall, 0.7)
			end)
			r:ends(2.8)
		end, function()
			w.say("ScratchOne", wall, 1.2)
			r:at(r.t + 0.32, function()
				w.say("ScratchOne", wall, 0.9)
			end)
		end)
	end

	-- It shuts its eyes. The teeth are there a little longer.
	local function shut()
		r:cut()
		local wasEyes, wasGrin, wasGape = eyes, grin, gape
		r:during(0, 0.1, function(k)
			eyes, gape = wasEyes * (1 - k), wasGape * (1 - k)
			draw()
		end)
		r:during(0.36, 0.6, function(k)
			grin = wasGrin * (1 - k)
			draw()
		end)
		r:at(0.62, function()
			w.far.hide(far)
		end)
		r:at(1.5, function()
			w.hush(false)
		end)
		scratches(1)
	end
	-- They have turned away from it, or something is before it: there is nothing when they look again.
	local function lost()
		r:cut()
		w.far.hide(far)
		r:at(0.7, function()
			w.hush(false)
		end)
		scratches(1)
	end

	--======================================================================
	-- it waits for them
	--======================================================================
	local function waits()
		local was = (wall - w.eye().Position).Magnitude
		local side = Fright.side(w)
		local found = nil :: number?
		r:during(0, 8.4, function(_, t, dt)
			local studs = regard(dt)
			if studs < GONE or t > 8 or (edge and t > 0.5) then
				shut()
				return
			elseif unseen > 0.8 then
				lost()
				return
			end
			eyes = near(0, 0.5, t / 0.3) + near(0, 0.2, (t - 0.4) / 0.6)
			grin = near(0, 1, (t - 0.4) / 0.6)
			if not found and t > 1 and (studs < was - 5 or t > 2.6) then
				found = t
			end
			if found then
				local k = math.clamp((t - found) / (if w.calm then 0.8 else 0.35), 0, 1)
				pupil = near(0, 1, k * 2.5)
				tilt = side * 14 * Fright.ease(k)
			end
			gape = 0.5 * Fright.ease(math.clamp((t - 5.5) / 2, 0, 1))
			local blink = math.abs(t - 4.7)
			if blink < 0.1 then
				eyes *= blink / 0.1
			end
			draw()
		end)
	end

	--======================================================================
	-- nearer, each time the flame sinks
	--======================================================================
	local function comesNearer()
		local nearest = if w.calm then 14 else 9
		local function opens(from: number, seconds: number)
			r:during(from, from + 0.2, function(k)
				eyes, grin, pupil = 0.8 * k, k, k
				draw()
			end)
			r:during(from + 0.2, from + seconds, draw)
		end
		local function shuts(from: number)
			r:during(from, from + 0.12, function(k)
				eyes, grin = 0.8 * (1 - k), 1 - k
				draw()
			end)
		end
		local function sinks(from: number, share: number)
			-- the flame goes down, and its eyes with it; when it stands again they are open, there
			r:at(from, function()
				w.dark.dim(share, 0.3, 0.35, 0.3)
			end)
			shuts(from + 0.16)
			r:at(from + 0.34, function()
				long = math.max(nearest + 4, math.min(long, (wall - w.eye().Position).Magnitude) * 0.68)
				tilt = -tilt - n:NextNumber(2, 5)
			end)
			opens(from + 0.62, 0.68)
		end
		r:during(0, 4.38, function(_, _, dt)
			local studs = regard(dt)
			if studs < nearest + 5 then
				shut()
			elseif unseen > 0.5 then
				lost()
			end
		end)
		tilt = n:NextNumber(3, 6)
		opens(0, 1.46)
		sinks(1.3, 0.35)
		sinks(2.9, 0.3)
		-- and then it is black
		r:at(4.4, function()
			r:cut()
			w.dark.out(0.66, 0.55)
			shuts(0)
			r:at(0.14, function()
				w.far.hide(far)
			end)
			if w.calm then
				-- (nothing of all this in a light that only sinks: when it stands again there is nobody)
				r:at(0.5, function()
					w.say("BreathIn", wall, 0.8)
				end)
			else
				local studs, room = nearest, 0
				-- (a little higher than their eyes: it is its mouth that is before them)
				local function stand()
					local eye = w.eye()
					w.far.at(far, eye.Position + eye.LookVector * studs + Vector3.new(0, studs / 6, 0))
				end
				r:at(0.15, function()
					local eye = w.eye()
					local hit = w.cast(eye.Position, eye.LookVector * (nearest + 2))
					studs = math.max(CLOSE, if hit then math.min(nearest, hit.far - 1.5) else nearest)
					room = studs - CLOSE
					stand()
					w.say("BreathIn", far.part.Position, 1.2)
				end)
				r:during(0.17, 0.56, function(k)
					eyes, grin, pupil = 0.75, 1, 1
					gape = near(0.12, 0.62, k * 1.7)
					tilt = near(-9, 6, k)
					studs = CLOSE + room * (1 - k ^ 4) -- (and at the last it comes)
					stand()
					look()
				end)
				r:at(0.57, function()
					w.far.hide(far)
				end)
			end
			r:at(2.2, function()
				w.hush(false)
			end)
			scratches(2.4)
		end)
	end

	--======================================================================
	-- it is afraid of what stands behind them
	--======================================================================
	local function isAfraid()
		local side = Fright.side(w)
		local past = Vector2.new(side, 0.45)
		local function atTheirBack(from: number)
			r:at(from, function()
				local flat = Sense.level(w.eye().LookVector)
				w.say("BareStep", w.feet() - flat * 3.4 + flat:Cross(Vector3.yAxis) * side * 1.2, 0.8)
			end)
			r:at(from + 0.62, function()
				w.say("Breath", "behind", 1.2)
			end)
			r:at(from + 1.6, function()
				w.hush(false)
			end)
			r:ends(from + 2.4)
		end
		r:during(0, 4.38, function(_, t, dt)
			local studs = regard(dt)
			if unseen > 0.4 and t > 1.9 then
				-- they have turned round, as it did: there is nobody. And now this is at their back
				r:cut()
				w.far.hide(far)
				atTheirBack(n:NextNumber(0.9, 1.5))
				return
			elseif unseen > 0.8 then
				lost()
				return
			elseif studs < GONE then
				shut()
				return
			end
			-- it grins at them; its eyes go; the grin dies
			local away = Fright.ease(math.clamp((t - 1.7) / 0.45, 0, 1))
			eyes = near(0, 0.7, t / 0.3)
			grin = near(0, 1, (t - 0.35) / 0.5) * (1 - near(0, 1, (t - 2.2) / 0.5))
			pupil = near(0, 1, (t - 0.8) / 0.3)
			-- it starts back, and its eyes are wide open: no lid lies on them any more
			local start = Fright.ease(math.clamp((t - 2.9) / (if w.calm then 0.7 else 0.13), 0, 1))
			lid = LID * (1 - start)
			eyes += 0.4 * start
			long = 25 + 5 * start + 1.5 * math.max(0, t - 3.03)
			-- once more it looks at them: do they not see it?
			if t > 3.5 then
				away = if t < 3.95 then 1 - Fright.ease(math.clamp((t - 3.5) / 0.1, 0, 1)) else Fright.ease(math.clamp((t - 3.95) / 0.08, 0, 1))
			end
			gaze = AT_THEM:Lerp(past, away)
			turn = side * 24 * away
			draw()
		end)
		r:at(4.4, function()
			r:cut()
			local was = eyes
			r:during(0, 0.07, function(k)
				eyes = was * (1 - k)
				draw()
			end)
			r:at(0.09, function()
				w.far.hide(far)
			end)
			atTheirBack(0.9)
		end)
	end

	--======================================================================
	-- wherever they turn
	--======================================================================
	local function isEverywhere()
		local REACH = { FAR, 36, 29, 23 } -- each time nearer
		local count, shown, there, away = 1, true, 0, 0
		local way, looked = Sense.level(wall - w.eye().Position), Vector3.zero
		r:during(0, 18, function(_, _, dt)
			if shown then
				there += dt
				local studs = regard(dt)
				local last = count == #REACH
				eyes, grin, pupil = near(0, 0.75, there / 0.18), near(0, 1, there / 0.18 - 0.5), 1
				if last then
					-- the last time: it lays its head aside and opens its mouth
					tilt = near(0, 18, (there - 0.3) / 0.4)
					gape = 0.6 * Fright.ease(math.clamp((there - 0.5) / 0.7, 0, 1))
				end
				if studs < GONE - 2 or there > (if count == 1 then 7 elseif last then 1.7 else 5) or (last and unseen > 0.12) then
					if last then
						r:cut()
						w.far.hide(far)
						w.say("Breath", if tilt > 0 then "right" else "left", 1.3)
						r:at(1, function()
							w.hush(false)
						end)
						r:ends(1.8)
					else
						shut()
					end
				elseif unseen > 0.12 then
					shown, away = false, 0
					w.far.hide(far)
				else
					draw()
				end
				return
			end
			-- they look elsewhere. How far does it go there, and how black is it?
			away += dt
			if away > 6 then
				r:cut()
				w.hush(false)
				scratches(0.1)
				return
			elseif r.all < ask then
				return
			end
			ask = r.all + 0.1
			local eye = w.eye()
			local dir = eye.LookVector
			local rests = dir:Dot(looked) > 0.997 -- (less than five degrees in a tenth of a second)
			looked = dir
			-- (whoever only looks to it again finds nothing: it is where they turn)
			local where = if rests and way:Dot(Sense.level(dir)) <= 0.77 then black(w) else nil
			if not where then
				return
			end
			count += 1
			shown, there, unseen, clear, edge, ask = true, 0, 0, true, false, 0
			wall, way, long = where, Sense.level(where - eye.Position), REACH[count]
			eyes, grin, gape, tilt = 0, 0, 0, 0
		end)
	end

	r:at(0, function()
		w.hush(true)
	end)
	local which = w.seen % 4
	if which == 0 then
		waits()
	elseif which == 1 then
		comesNearer()
	elseif which == 2 then
		isAfraid()
	else
		isEverywhere()
	end
	return r
end

return EndOfPassage :: Fright.Module
