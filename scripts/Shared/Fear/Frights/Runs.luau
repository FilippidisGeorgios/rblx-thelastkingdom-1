--!strict
--[[
	Frights.Runs (2026-12-30)
	IT RUNS. In a long straight passage, in the silence, two bare feet far ahead in the dark, and then nothing: something there has
	stopped, for it has heard them. Then it runs. Nearer and nearer, on small feet that are far too quick, and still there is nothing to
	see; and then there is a face at the height of their own, straight before them, with both its arms out for them, and it leaps; its
	wind takes the flame. In the dark it is past their shoulder. Seven studs behind them the steps stop dead.

	    0.00, 0.42     two bare steps, as far ahead as the way goes
	    1.35           it runs, 26 studs a second
	    about 2.4      out of the dark: the face. It cries out, and the cry comes with it
	    about 2.7      it leaps, both hands before it: a quarter of a second in which it can be seen for what it is
	    about 2.95     the flame is down to a tenth; past the ear, a breath away; the picture leans from it
	    + 0.3          behind them the steps stop. Not a sound; the flame creeps back
	    who turns      finds nobody. In the dust stand the prints of two bare feet, side by side, the toes toward them; and out of
	                   the roof, right above, a little earth still trickles

	THE SECOND TIME the two steps are behind them, and it comes from wherever they do not look: past the other shoulder, on into the
	dark before them, and as it runs away its face is turned back to them. What was it running from? A breath, behind them.
	THE THIRD TIME it comes from ahead and stops: it stands before them, still, and lays its head to one side, and the flame sinks and
	sinks. Then it comes, and there is no light at all; and in the dark it runs past their ear. When there is light again nobody is there.
	THE FOURTH TIME there are only the steps. They come up from behind at a run and stop right behind them. Whoever turns finds nobody,
	and hears one more step behind him.

	For somebody who has asked for less motion: it runs slower, passes farther off, keeps its arms to itself, and nothing is thrown.

	Location: ReplicatedStorage.Shared.Fear.Frights.Runs
]]

local Fear = script.Parent.Parent
local Chalk = require(Fear.Chalk)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Runs = {}

local BODY = "dead_buried" -- (it comes nearer than three studs: it, and the bare skull, may)
local COLD = Color3.fromRGB(196, 206, 222)
local SPEED, CALM_SPEED = 26, 18 -- studs a second
local BESIDE, CALM_BESIDE = 2.3, 3.3 -- studs from their eyes to the middle of it, when it goes past
local FARTHEST = 46 -- it sets off no farther away than this
local LEAPS = 7.5 -- studs before them: from there on both its hands are out for them
local LEAP = 0.62 -- and it is so much slower: they are to see it
local FACE_FROM = 17 -- studs: so far off its face begins to be seen
local DARK_AT = 2.6 -- studs before them its wind takes the flame
local STOPS = 7 -- studs behind them the steps stop: there the light still falls on the ground
local STRIDE = 3.4 -- studs from one of its steps to the next: small ones, far too quick

local SIDES: { [string]: number } = { Right = 1, Left = -1 }

type Go = {
	s: any,
	dir: Vector3, -- the way it runs
	to: Vector3, -- to the side of them it passes on
	speed: number,
	beside: number,
	glow: any,
	flare: any, -- a second light, full in its face
	last: Vector3, -- where its last step was
	was: Vector3, -- where it stood a picture ago
	trod: number, -- studs since its last step
	stride: number,
}

local function level(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

local function feetOf(s: any): Vector3
	return s.at.Position - Vector3.new(0, s.sole, 0)
end

-- The light under its jaw, so that it is known at once for what it is.
local function lit(w: Fright.World, go: Go)
	local head = w.shades.head(go.s)
	local to = w.eye().Position - head
	local at = head + (if to.Magnitude > 1.5 then to.Unit * 1.1 else Vector3.zero) - Vector3.new(0, 0.8, 0)
	if go.glow then
		go.glow.point.WorldPosition = at
	else
		go.glow = w.shades.glow(at, COLD, 5.5, 1.1)
	end
	if go.flare then
		go.flare.point.WorldPosition = head + (if to.Magnitude > 2 then to.Unit * 1.4 else to * 0.5)
	end
end

local function unlit(go: Go, seconds: number)
	for _, g in { go.glow or false, go.flare or false } do
		if g then
			g.off(seconds)
		end
	end
	go.glow, go.flare = nil, nil
end

-- A step whenever it has gone far enough for one. (Its own legs are longer; but nobody sees them before the end.)
local function patter(w: Fright.World, go: Go, share: number)
	local here = feetOf(go.s)
	go.trod += level(here - go.was).Magnitude
	go.was = here
	if go.trod >= go.stride then
		go.trod = 0
		go.stride = STRIDE * w.random:NextNumber(0.88, 1.12)
		go.last = here
		w.say("BareStep", here, share)
	end
end

--[[
	Both its hands go out for their face (`k` 0..1): one to either side of it and a little lower, so that its own face stands between
	them. The fingers go on where the arm points, the palms look down and to one another.
]]
local function grabs(w: Fright.World, go: Go, k: number)
	local s, eye = go.s, w.eye().Position
	if k <= 0.01 then
		s.hands, s.open = {}, nil
		return
	end
	local way = level(w.shades.head(s) - eye)
	way = if way.Magnitude > 0.05 then way.Unit else -go.dir
	local hands: { [string]: any } = {}
	for side, x in SIDES do
		local out = s.at.RightVector * x
		local shoulder = (s.at * CFrame.new(0.65 * x, 4.5 - s.sole, -0.3)).Position
		local at = eye + way * 0.8 + out * 0.8 - Vector3.new(0, 0.62, 0)
		local along = at - shoulder
		along = if along.Magnitude > 0.05 then along.Unit else go.dir
		hands[side] = { at = at, fingers = along + Vector3.new(0, 0.25, 0), palm = -out * 0.6 - Vector3.yAxis + along * 0.3, weight = k }
	end
	s.hands = hands
	s.open = { Right = -0.9 * k, Left = -0.9 * k }
end

--[[
	It runs along `go.dir` straight at them. `near` is told at every picture how many studs it still has to go until it is beside them;
	`past` is said once, when it has `at` studs to go.
]]
local function run(w: Fright.World, r: Reel.Reel, go: Go, from: number, leaps: boolean, at: number, near: (gap: number) -> (), past: () -> ())
	local s, dir = go.s, go.dir
	local was, pace = w.feet(), Vector3.zero -- how they themselves move
	local bent = false
	r:at(from, function()
		was = w.feet()
		go.was = feetOf(s)
		w.shades.go(s, { go.was, was, was + dir * 30 }, go.speed, true)
	end)
	r:during(from, from + 7, function(_, _, dt)
		local feet = w.feet()
		pace += (level(feet - was) / math.max(dt, 1e-3) - pace) * math.min(1, dt * 9)
		was = feet
		local here = feetOf(s)
		patter(w, go, 1.7)
		local gap = level(feet - here):Dot(dir)
		if not bent and gap < LEAPS then
			-- past the side of where they will be by then
			bent = true
			local quick = if leaps then go.speed * LEAP else go.speed
			local meet = feet + pace * (gap / math.max(8, quick - pace:Dot(dir)))
			local share = if leaps then 0.16 else 1 -- (one that leaps comes nearly straight at them for as long as there is light)
			w.shades.go(s, {
				here,
				meet - dir * (if leaps then DARK_AT else 1.2) + go.to * go.beside * share,
				meet - dir * 0.4 + go.to * go.beside,
				meet + dir * 26 + go.to * (go.beside * 0.4),
			}, quick, true)
		end
		near(gap)
		if gap < at then
			past()
		end
	end)
end

-- Where the side is roomier it passes, if that way is free from before them to behind them.
local function sideFor(w: Fright.World, beside: number): number?
	local a = w.around
	local wish = Fright.side(w)
	local eye = w.eye().Position
	for _, side in { wish, -wish } do
		local room = if side > 0 then a.side else a.left
		if room >= beside + 1.1 then
			local lane = eye + a.right * side * beside
			if not w.cast(lane, a.way * 7) and not w.cast(lane, a.way * -7) then
				return side
			end
		end
	end
	return nil
end

--==========================================================================
-- THE FIRST TIME: from ahead, past the shoulder
--==========================================================================
local function fromAhead(w: Fright.World, r: Reel.Reel, go: Go, start: Vector3)
	local s = go.s
	r:at(0, function()
		w.shades.put(s, start, w.feet(), "undead_runner")
		s.stare, s.bow, s.tilt = 1, -8, 10
		w.say("BareStep", start, 1.6)
	end)
	r:at(0.42, function()
		w.say("BareStep", start + go.dir * 1.6, 1.8)
	end)
	local cried = false
	run(w, r, go, 1.35, not w.calm, if w.calm then 1 else DARK_AT, function(gap)
		if gap < FACE_FROM then
			lit(w, go)
		end
		if gap < 11 and not cried then
			cried = true
			local head = s.model and s.model:FindFirstChild("Head")
			w.say("Cry", head or w.shades.head(s))
		end
		if not w.calm then
			-- it comes up out of its run, and throws itself forward
			local k = Fright.ease(math.clamp((LEAPS + 1 - gap) / 3, 0, 1))
			grabs(w, go, k)
			s.bow = -8 + 20 * k
		end
	end, function()
		r:cut()
		local right = go.to:Dot(w.around.right) > 0
		r:at(0, function()
			w.dark.dim(0.1, 0.3, 0.6, 0.02)
			w.say("Whoosh", w.eye().Position + go.to * 1.2, 1)
			w.say("Blow", w.eye().Position + go.to * 2, 0.7)
			Fright.strike(w, -1.5, if right then -3 else 3, 1)
			unlit(go, 0.02)
			if s.trip then
				s.trip.speed = go.speed
			end
		end)
		local passed = w.feet() + go.to * go.beside * 0.6 -- (where it went past: its steps are counted from there)
		local ran, trod = 0, 0
		local stood = Chalk.new(w, Chalk.DUST)
		r:always(function()
			Chalk.away(stood)
		end)
		r:during(0, 1.6, function(_, _, dt)
			local on = level(feetOf(s) - w.feet()):Dot(go.dir)
			if s.used then
				if not w.calm then
					grabs(w, go, math.clamp(1 - on / 2, 0, 1))
				end
				-- (as soon as nobody can see it, it is not there)
				if on > 3 and (on > 15 or Fright.unseen(w, w.shades.head(s))) then
					w.shades.away(s)
				end
			end
			if ran < STOPS then
				ran += go.speed * dt
				trod += go.speed * dt
				if trod > STRIDE or ran >= STOPS then
					trod = 0
					go.last = passed + go.dir * math.min(ran, STOPS)
					w.say("BareStep", go.last, if ran >= STOPS then 2 else 1.8)
				end
				if ran >= STOPS then
					-- it has turned round, and stood there
					local across = go.to * 0.33
					local prints = go.last + Vector3.new(0, w.feet().Y - go.last.Y, 0)
					Chalk.print(stood, prints + across, -go.dir, go.to:Dot(w.around.right) < 0)
					Chalk.print(stood, prints - across, -go.dir, go.to:Dot(w.around.right) > 0)
				end
			end
		end)
		r:when(0.9, 7, function()
			return Fright.sees(w, go.last + Vector3.new(0, 2, 0), 42)
		end, function()
			r:cut()
			local up = w.cast(go.last + Vector3.new(0, 2, 0), Vector3.new(0, 14, 0))
			local roof = if up then up.at else go.last + Vector3.new(0, 8, 0)
			r:at(0.35, function()
				w.say("Grains", roof, 1.6)
				w.shades.crumbs(roof, 20, nil, 1.2)
			end)
			r:at(1, function()
				w.say("Crumbs", go.last, 1.2)
			end)
			-- (the prints stay as long as they look at them; at last the dust closes over them)
			r:when(2, 14, function()
				return Fright.unseen(w, go.last, 50)
			end, function()
				r:ends(0)
			end)
			r:during(14, 17, function(k)
				Chalk.fade(stood, k)
			end)
		end, function()
			-- they walk on, or stand there and dare not: they hear it
			r:cut()
			r:at(0, function()
				w.say("Crumbs", go.last, 1.4)
			end)
			r:ends(1)
		end)
	end)
end

--==========================================================================
-- THE SECOND TIME: from behind, and on into the dark
--==========================================================================
local function fromBehind(w: Fright.World, r: Reel.Reel, go: Go)
	local s, a = go.s, w.around
	local free = math.min(a.behind - 1.5, 24)
	r:at(0, function()
		w.say("BareStep", w.feet() - a.way * free, 1.4)
	end)
	r:at(0.42, function()
		w.say("BareStep", w.feet() - a.way * (free - 1.5), 1.6)
	end)
	r:at(1.3, function()
		r:cut()
		-- (they may have turned round to those steps: then it comes from where they looked before)
		local eye = w.eye()
		go.dir = if eye.LookVector:Dot(a.way) >= 0 then a.way else -a.way
		local back = w.cast(eye.Position, go.dir * -28)
		local from = w.feet() - go.dir * math.max(6, (if back then back.far else 28) - 1.8)
		w.shades.put(s, from, w.feet(), "undead_runner")
		s.looks, s.bow = false, -4
		run(w, r, go, 0, false, 1, function(gap)
			-- (whoever turns round to it now sees what it is)
			if gap < 13 and Fright.sees(w, w.shades.head(s), 50) then
				s.stare = 1
				lit(w, go)
			end
		end, function()
			unlit(go, 0.1)
			r:cut()
			r:at(0, function()
				w.say("Whoosh", w.shades.head(s), 0.9)
				w.dark.dim(0.75, 0.15, 0.3, 0.12)
				w.rumble(0.6)
			end)
			local gone = false
			r:during(0, 3, function()
				if gone then
					return
				end
				patter(w, go, 1.7)
				local on = level(feetOf(s) - w.feet()):Dot(go.dir)
				-- its face stays with them, however it runs
				s.stare = 0.9 * Fright.ease(math.clamp((on - 0.5) / 3.5, 0, 1))
				if on > 19 then
					gone = true
					w.shades.away(s)
				end
			end)
			-- the steps grow small, and stop
			for i = 0, 6 do
				r:at(1.2 + i * 0.13, function()
					if gone then
						w.say("BareStep", w.feet() + go.dir * (22 + i * 3.4), 1.5 - i * 0.16)
					end
				end)
			end
			r:at(3.5, function()
				w.dark.dim(0.55, 0.5, 0.8, 0.5)
				w.say("Breath", "behind", 1.3)
			end)
			r:ends(5)
		end)
	end)
end

--==========================================================================
-- THE THIRD TIME: it stands at the edge of the light
--==========================================================================
local function stops(w: Fright.World, r: Reel.Reel, go: Go, start: Vector3)
	local s = go.s
	local at = 7.5 -- studs before them it stands
	local right = go.to:Dot(w.around.right) > 0
	r:at(0, function()
		w.shades.put(s, start, w.feet(), "undead_runner")
		s.stare, s.bow = 1, -8
	end)
	local function isPast()
		r:cut()
		w.shades.away(s)
		r:at(0.04, function()
			w.say("BareStep", w.feet() - go.dir * 5 + go.to * 1.5, 2)
		end)
		r:at(0.15, function()
			w.say("BareStep", w.feet() - go.dir * 2 + go.to * 1.8, 2.2)
		end)
		r:at(0.24, function()
			w.say("Breath", if right then "right" else "left", 1.6)
			w.say("Whoosh", w.eye().Position + go.to * 1.5, 0.8)
		end)
		r:at(0.27, function()
			w.say("BareStep", w.feet() + go.dir * 1.5 + go.to * 1.8, 2.2)
		end)
		r:at(0.39, function()
			w.say("BareStep", w.feet() + go.dir * 4.5 + go.to * 1.5, 2)
		end)
		-- and that was all. Or not
		r:at(2.6, function()
			w.say("BareStep", w.feet() - w.around.way * 4, 1.6)
		end)
		r:ends(3.4)
	end
	local function passes()
		r:cut()
		w.dark.dim(0, 0.6, 0.45, 0)
		-- (with less motion the light does not go out, it sinks: until it is down it still stands there)
		local sinks = if w.calm then 0.62 else 0.02
		unlit(go, sinks)
		r:when(0, sinks, function()
			return level(w.feet() - feetOf(s)).Magnitude < 2.7
		end, isPast, isPast)
	end
	-- the last that is seen of it: it throws itself forward
	local function comes()
		if w.calm then
			passes()
			return
		end
		r:cut()
		r:at(0, function()
			s.tilt = 0
			go.flare = w.shades.glow(w.shades.head(s) + go.dir * 1.4, COLD, 7, 1.7)
			w.shades.go(s, { feetOf(s), w.feet() }, go.speed, true)
		end)
		r:during(0, 0.17, function(k)
			lit(w, go)
			grabs(w, go, k)
			s.bow = -36 * k -- (whoever sets off so fast hangs forward: its face is to come at the height of theirs)
			local far = math.min(level(w.feet() - w.shades.head(s)).Magnitude, level(w.feet() - feetOf(s)).Magnitude)
			if k >= 1 or far < DARK_AT + 0.4 then
				passes()
			end
		end)
	end
	r:at(0.05, function()
		go.was = feetOf(s)
		w.shades.go(s, { go.was, w.feet() }, go.speed, true)
	end)
	local brakes = 0
	r:during(0.05, 6, function()
		local here, feet = feetOf(s), w.feet()
		local gap = level(feet - here):Dot(go.dir)
		patter(w, go, 1.7)
		if gap < FACE_FROM - 2 then
			lit(w, go)
		end
		if brakes == 0 and gap < at + 5 then
			brakes = 1
			-- (where nothing hangs before its face)
			local eye, high = w.eye().Position, w.shades.head(s).Y
			for _, far in { 7.5, 6.6, 8.3 } do
				local to = feet - go.dir * far
				if not w.cast(eye, Vector3.new(to.X, high, to.Z) - eye) then
					at = far
					break
				end
			end
			w.shades.go(s, { here, feet - go.dir * at }, go.speed * 0.55, true)
		elseif brakes == 1 and gap < at + 1.8 then
			w.shades.go(s, { here, feet - go.dir * (at - 0.4) }, go.speed * 0.2, true)
			-- it stands, and all of it still goes on for a moment
			r:cut()
			r:at(0.25, function()
				w.dark.dim(0.45, 0.4, 0.8, 0.95)
			end)
			r:during(0, 1.45, function(k, t)
				s.bow = -8 + 26 * math.exp(-t * 3.2) * math.sin(math.min(t * 7, math.pi))
				s.tilt = 26 * Fright.ease(math.clamp((t - 0.45) / 0.6, 0, 1)) * (if right then 1 else -1)
				lit(w, go)
				if k >= 1 or level(w.feet() - feetOf(s)).Magnitude < 5 then
					comes()
				end
			end)
		end
	end)
end

--==========================================================================
-- THE FOURTH TIME: only the steps
--==========================================================================
local function onlySteps(w: Fright.World, r: Reel.Reel)
	local a = w.around
	local back = -a.way
	local far = math.min(a.behind - 1, 32)
	local arrives = 0.05 + (far - 2.6) / SPEED
	local function looksBack(): boolean
		return w.eye().LookVector:Dot(back) > 0.35
	end
	-- one more, wherever their back is now; and it is gone
	local function again()
		r:cut()
		r:at(0.75, function()
			local way = level(w.eye().LookVector)
			w.say("BareStep", w.feet() - (if way.Magnitude > 0.05 then way.Unit else -back) * 3, 2)
			w.dark.dim(0.7, 0.2, 0.6, 0.15)
		end)
		r:ends(2.2)
	end
	local each = STRIDE / SPEED
	for i = 0, 20 do
		local d = far - i * STRIDE
		if d < 3.4 then
			break
		end
		r:at(0.05 + i * each, function()
			w.say("BareStep", w.feet() + back * d, 1.7)
		end)
	end
	r:at(arrives, function()
		w.say("BareStep", w.feet() + back * 2.4, 2.3)
		w.say("Puff", "behind")
		w.dark.dim(0.6, 0.35, 0.8, 0.1)
	end)
	r:when(0.15, arrives + 1.9, looksBack, again)
	r:at(arrives + 1.9, function()
		w.say("Breath", "behind", 1.4)
	end)
	r:when(arrives + 2, arrives + 4.5, looksBack, again)
	r:ends(arrives + 4.6)
end

--==========================================================================
function Runs.begin(w: Fright.World): Reel.Reel?
	local a = w.around
	if not a or a.ahead < 26 or a.behind < 10 then
		return nil
	end
	local which = w.seen % 4
	local r = Reel.new()
	if which == 3 then
		onlySteps(w, r)
		return r
	end
	local beside, speed = BESIDE, SPEED
	if w.calm then
		beside, speed = CALM_BESIDE, CALM_SPEED
	end
	local side = sideFor(w, beside)
	if not side and w.calm then
		beside = BESIDE + 0.5
		side = sideFor(w, beside)
	end
	local start = Fright.stand(w, w.eye().Position, a.way, math.min(a.ahead - 2, FARTHEST), 1)
	local s = w.shades.body(BODY)
	if not (side and start and s) then
		return nil
	end
	local go: Go = {
		s = s,
		dir = -a.way,
		to = a.right * side,
		speed = speed,
		beside = beside,
		glow = nil,
		last = start,
		was = start,
		trod = 0,
		stride = STRIDE,
	}
	r:always(function()
		unlit(go, 0.05)
		w.shades.away(s)
	end)
	if which == 0 then
		fromAhead(w, r, go, start)
	elseif which == 1 then
		fromBehind(w, r, go)
	else
		stops(w, r, go, start)
	end
	return r
end

return Runs :: Fright.Module
