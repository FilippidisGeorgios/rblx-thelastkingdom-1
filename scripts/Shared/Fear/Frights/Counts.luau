--!strict
--[[
	Frights.Counts (2026-12-30)
	THE CHILD WHO COUNTS. "400 steps to the door", says the chalk low on the wall by the table of the kitchens. He is still down here.
	Nobody ever sees him, and nothing bad comes to him: he is the only one down here for whom it ends well. This is a thread: it goes on
	for the whole of a visit, beside everything else, and is quiet almost always.

	HIS STEPS. They have walked alone for half a minute. Ten studs behind them, where they themselves have just come from, small bare
	feet: two steps for every one of theirs, for his legs are short. Six to ten times. When they stand still there is one more, a third
	of a second late. When they turn round there is nothing; and if they go back after him he runs.

	HIS STROKES. They stand still for three seconds, over a page, at a lever, to listen. Behind them somebody scratches on the wall: once,
	and again; four strokes, and one across. As soon as they stir it stops, in the middle of a stroke, and small feet run off into the
	dark. On the wall it stands in chalk, the white dust still falling: five. The next time there will be ten. The next visit goes on
	from where he stopped.

	WHAT HE HAS SEEN. The second time it is no strokes. On the wall stands a little man with a lantern: that is you.
	    they look at it       small feet run off to one side; whoever looks after them, or anywhere else,
	    they look away        hears it again behind him, quick now, in haste: seven strokes in a second
	    they look back        and behind the little man with the lantern stands one who is far too tall, bent over him, and his long
	                          hands reach round him. The flame sinks. Every sound goes away. A breath, behind you.
	    who turns round       sees him: he bends down over you, both his hands round you, for a third of a second; then it is black,
	                          and then there is nobody. Small feet run away, they too
	    who does not          hears the breath once more, and has it at his back all the way
	The second visit: only the breath. Whoever turns finds nobody.

	HE GETS OUT. On the way up, small quick steps come from below, nearer and nearer, past them on the inner side, so close that the
	flame leans after them, and on, up, round and round. From up there somebody hums a song. When they come to the last wall before the
	open air it breaks off and he runs. There stands in chalk: 400; and a sun, and somebody small who has thrown up his arms.

	For somebody who has asked for less motion: the one who is too tall stays on the wall.

	What it is made of: each thing he does is a reel of its own (\`c.job\`), and the thread steps it. The numbers can be given as \`With\`.

	Location: ReplicatedStorage.Shared.Fear.Frights.Counts
]]

local Fear = script.Parent.Parent
local Config = require(Fear.Parent.Config)
local Chalk = require(Fear.Chalk)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Counts = {}

type Numbers = {
	Lasts: number, -- seconds, if nobody ever comes out of there
	Walk: number, -- studs they walk before he dares to follow them, and again from one time to the next
	Stand: number, -- seconds they stand still before he scratches
	Rest: number, -- seconds from one thing of his to the next
}
local NUMBERS: Numbers = { Lasts = 5400, Walk = 330, Stand = 3, Rest = 34 }

local FOLLOWS = 5 -- times in one visit, at most
local CHALKS = 4
local LIGHT = 1.22 -- his feet are small: so much higher than a grown man's
local HEARS = 45 -- studs to the hunter: nearer than that he holds his breath
local BODY = "dead_buried" -- the one who is too tall
local COLD = Color3.fromRGB(196, 206, 222)
local TALLY = 1.7 -- how large he makes his strokes
-- degrees from where they look: where a wall is looked for, on the one side or the other
local WALLS = { 126, 112, 140, -126, -112, -140, 156, -156, 100, -100, 180, 170, -170 }

-- The way up: a stair that goes round and round an open hole.
local UP = Config.get("Catacombs").Stairs.Up
local TURN = UP.Turns * math.pi * 2 -- radians from its foot to its top
local RISE = (UP.Top - UP.Bottom) / TURN -- studs up for every one of them
local HAND = if UP.Clockwise then 1 else -1
local LAST = (-10 - UP.Bottom) / RISE -- so far round, eight studs under the open air, is the last wall

type Kept = {
	of: any,
	visit: number,
	strokes: number, -- on the walls so far
	follows: number,
	chalks: number,
	out: boolean, -- he has gone up
}
type Child = {
	w: Fright.World,
	n: Numbers,
	kept: Kept,
	job: Reel.Reel?,
	over: Reel.Reel?, -- the one who bends over them: somebody else steps it, as the one fright there is
	drawings: { Chalk.Drawing },
	walls: { Vector3 }, -- where they are
	trail: { Vector3 }, -- where they have walked, a stud apart
	still: number, -- seconds they have stood
	walking: number, -- seconds they have walked without a stop
	gone: number, -- studs, since he last followed them
	rest: number, -- nothing of his before this time
	none: boolean, -- there was no wall for him
	card: boolean, -- somebody is still to stand behind them when they put a page down
	taken: boolean, -- and this is the page
	last: number, -- how far round the stair they were
	pace: number, -- radians of it in a second
	written: boolean, -- 400
	tries: number,
	again: number, -- when the next try is
}

-- What he has done in this visit stays, even if they are caught in between and it all begins again.
local kept: Kept? = nil

local function memory(w: Fright.World): Kept
	local k = kept
	if k and k.of == w.facts and k.visit == w.visit then
		return k
	end
	local new: Kept = { of = w.facts, visit = w.visit, strokes = math.min(w.seen, 2) * 15, follows = 0, chalks = 0, out = false }
	kept = new
	return new
end

local function level(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

local function looks(w: Fright.World): Vector3
	local flat = level(w.eye().LookVector)
	return if flat.Magnitude > 0.05 then flat.Unit else w.around.way
end

-- `studs` back on the way they have come.
local function behind(c: Child, studs: number): Vector3?
	local at = #c.trail - math.floor(studs + 0.5)
	return if at >= 1 then c.trail[at] else nil
end

local function step(c: Child, at: Vector3, share: number)
	c.w.say("BareStep", at, share, LIGHT * c.w.random:NextNumber(0.96, 1.05))
end

-- He runs off, away from `from` along `way`: little steps, farther and farther.
local function flees(c: Child, r: Reel.Reel, from: Vector3, way: Vector3, at: number, many: number)
	for i = 0, many - 1 do
		r:at(at + i * 0.135, function()
			step(c, from + way * (1.5 + i * 2.1), 2.3 - i * 0.2)
		end)
	end
end

--==========================================================================
-- HIS STEPS
--==========================================================================
local function follows(c: Child): Reel.Reel
	local w, r, k = c.w, Reel.new(), c.kept
	local which = k.follows % 3 -- how it ends: 0: one step more; 1: two, and backwards; 2: he hums, to have less fear
	k.follows += 1
	c.gone = 0
	local many = w.random:NextInteger(6, 10)
	local far = w.random:NextNumber(9.5, 12)
	local came = 0
	local due: { number } = {}
	local way = looks(w)
	r:always(w.onStep(function(_, duck: number)
		if duck > 0.5 or came >= many then
			return
		end
		came += 1
		way = looks(w)
		-- (a grown step takes so long; his second one falls into the middle of it)
		local half = math.clamp(2.2 / math.max(w.speed(), 6), 0.11, 0.2)
		table.insert(due, 0.09)
		table.insert(due, 0.09 + half)
	end))
	r:during(0, 12, function(_, _, dt)
		for i = #due, 1, -1 do
			due[i] -= dt
			if due[i] <= 0 then
				table.remove(due, i)
				local at = behind(c, far)
				if at then
					-- (the first ones are so low that one is not sure)
					step(c, at, 1.2 + 0.9 * math.min(1, came / 4))
				end
			end
		end
	end)
	-- they turn round: nothing. They go back after him: he runs
	r:when(0.3, 12, function()
		return came > 0 and looks(w):Dot(way) < 0.1
	end, function()
		r:cut()
		r:when(0, 5, function()
			return w.speed() > 5 and looks(w):Dot(way) < -0.4
		end, function()
			r:cut()
			flees(c, r, w.feet() - way * far, -way, 0.05, 7)
		end)
	end)
	-- they stand still
	r:when(0.3, 12, function()
		return came >= 2 and w.speed() < 1.2
	end, function()
		r:cut()
		local at = behind(c, far) or w.feet() - way * far
		r:at(0.33, function()
			step(c, at, 2.2)
		end)
		if which == 1 then
			r:at(1.5, function()
				step(c, at - way * 1.2, 1.8)
			end)
			r:at(1.95, function()
				step(c, at - way * 2.4, 1.5)
			end)
		elseif which == 2 then
			local hum: any = nil
			r:always(function()
				if hum then
					hum.stop(0.25)
				end
			end)
			r:at(1.7, function()
				hum = w.say("Hum", at, 1.5)
			end)
			-- (it breaks off as soon as they stir)
			r:when(1.9, 4.6, function()
				return w.speed() > 2 or looks(w):Dot(way) < 0.3
			end, function()
				r:cut()
			end)
		end
	end)
	r:when(0.3, 12, function()
		return w.quiet()
	end, function()
		r:cut() -- (something else begins, or the hunter is near: he is as still as a mouse)
	end)
	return r
end

--==========================================================================
-- HIS HAND
--==========================================================================
type Hand = { list: { Chalk.Stroke }, at: number, t: number, wait: number, each: number, least: number, most: number, dust: number, loud: number }

-- `each`: seconds to a stroke; between two of them the hand rests from `least` to `most`.
local function hand(list: { Chalk.Stroke }, each: number, least: number, most: number, loud: number): Hand
	return { list = list, at = 1, t = 0, wait = 0, each = each, least = least, most = most, dust = 0, loud = loud }
end

-- It draws on. True: all is there.
local function draws(c: Child, d: Chalk.Drawing, h: Hand, dt: number): boolean
	local s = h.list[h.at]
	if not s then
		return true
	end
	if h.wait > 0 then
		h.wait -= dt
		return false
	end
	if h.t == 0 then
		Chalk.grow(s, 0.02)
		local at = Chalk.tip(s)
		if at then
			c.w.say("ScratchOne", at, h.loud, c.w.random:NextNumber(0.9, 1.08) * (if h.each < 0.2 then 1.22 else 1))
		end
	end
	h.t += dt
	Chalk.grow(s, math.min(1, h.t / h.each))
	h.dust -= dt
	if h.dust <= 0 then
		h.dust = 0.05
		Chalk.dust(d, s, 1)
	end
	if h.t >= h.each then
		h.at += 1
		h.t = 0
		-- (the fifth goes across the four: for that he takes breath)
		h.wait = c.w.random:NextNumber(h.least, h.most) + (if h.at % 5 == 0 and h.each > 0.2 then 0.2 else 0)
	end
	return h.at > #h.list
end

-- All of it is there now.
local function done(h: Hand)
	for _, s in h.list do
		Chalk.grow(s, 1)
	end
	h.at = #h.list + 1
end

--[[
	A piece of wall behind them, `angle` degrees from where they look, that can carry something `wide` and `high` whose middle is `up`
	studs over the floor; and all of it can be seen from where they stand, once they turn.
]]
local function wallAt(c: Child, angle: number, wide: number, high: number, up: number): Chalk.Board?
	local w = c.w
	local eye, floor = w.eye().Position, w.feet().Y
	local way = Fright.turned(looks(w), angle)
	local hit = w.cast(Vector3.new(eye.X, floor + up, eye.Z), way * 7)
	if not hit or hit.far < 2.8 or math.abs(hit.normal.Y) > 0.5 then
		return nil
	end
	local into = -level(hit.normal).Unit
	if into:Dot(way) < 0.42 then
		return nil -- (they would see it from the side)
	end
	local board = Chalk.wall(w, hit.at - into * 1.5, into, 3.2, wide, high)
	if not board then
		return nil
	end
	for _, at in c.walls do
		if (at - board.at).Magnitude < 4.5 then
			return nil -- (something of his is there already)
		end
	end
	local look = looks(w)
	for _, corner in { Vector2.new(-0.5, -0.5), Vector2.new(0.5, -0.5), Vector2.new(-0.5, 0.5), Vector2.new(0.5, 0.5) } do
		local at = Chalk.at(board, Vector2.new(corner.X * wide, corner.Y * high))
		if not at then
			return nil
		end
		local to = at.at - eye
		if level(to).Unit:Dot(look) > 0.42 then
			return nil -- (a piece of it is in the picture)
		end
		local free = w.cast(eye, to)
		if free and free.far < to.Magnitude - 0.35 then
			return nil
		end
	end
	return board
end

-- The strokes of a drawing are laid on the wall, a few in each picture: a ray to every point.
local function lays(r: Reel.Reel, d: Chalk.Drawing, board: Chalk.Board, lines: { Chalk.Line }, wide: number, strokes: { Chalk.Stroke }, ready: () -> ())
	r:during(0, 10, function()
		for _ = 1, 3 do
			local line = lines[#strokes + 1]
			if not line then
				r:cut()
				ready()
				return
			end
			table.insert(strokes, Chalk.line(d, board, line, wide))
		end
	end)
end

-- He draws, and stops in the middle of it as soon as they stir. Then `after`.
local function writes(c: Child, r: Reel.Reel, d: Chalk.Drawing, h: Hand, board: Chalk.Board, after: () -> ())
	local w = c.w
	local look, feet = looks(w), w.feet()
	-- (he runs the way that is freer: along their backs, or to a side)
	local best, away = 0, -look
	for _, way in { -look, Fright.turned(look, 125), Fright.turned(look, -125), Fright.turned(look, 90), Fright.turned(look, -90) } do
		local hit = w.cast(w.eye().Position, way * 26)
		local free = (if hit then hit.far else 26) * (if way:Dot(look) < -0.9 then 1.3 else 1)
		if free > best then
			best, away = free, way
		end
	end
	r:during(0, 90, function(k, t, dt)
		draws(c, d, h, dt)
		if k >= 1 or (t > 0.1 and (looks(w):Dot(look) < 0.95 or level(w.feet() - feet).Magnitude > 1 or w.speed() > 3)) then
			r:cut()
			local from = board.at + board.into * 0.4
			flees(c, r, Vector3.new(from.X, w.feet().Y, from.Z), away, 0.04, 7)
			after()
		end
	end)
end

--==========================================================================
-- HIS STROKES: 5, 10, 15
--==========================================================================
local function counts(c: Child, r: Reel.Reel, board: Chalk.Board, groups: number)
	local w = c.w
	local d = Chalk.new(w)
	table.insert(c.drawings, d)
	local strokes: { Chalk.Stroke } = {}
	lays(r, d, board, Chalk.tally(w.random, groups * 5, TALLY), 0.09, strokes, function()
		local new: { Chalk.Stroke } = {}
		for i, s in strokes do
			if i <= (groups - 1) * 5 then
				Chalk.grow(s, 1)
			else
				table.insert(new, s)
			end
		end
		c.kept.strokes += 5
		local h = hand(new, 0.25, 0.16, 0.3, 2.2)
		writes(c, r, d, h, board, function()
			local at = board.at
			r:when(0, 14, function()
				return Fright.sees(w, at, 44)
			end, function()
				-- (the dust still falls)
				Chalk.dust(d, new[math.min(h.at, #new)], 7)
			end)
		end)
	end)
end

--==========================================================================
-- WHAT HE HAS SEEN
--==========================================================================
--[[
	It is as he drew it: whoever turns round from the wall has him there. He stands behind them while they look at the drawing (nobody
	can see it), and bends down over them when they turn. Nil: there is no room for him.
]]
local function bendsOver(c: Child): Reel.Reel?
	local w = c.w
	local eye, look = w.eye().Position, looks(w)
	local at = Fright.stand(w, eye, -look, 3.1, 0.8)
	if not at or level(at - eye).Magnitude < 2.3 then
		return nil
	end
	local s = w.shades.body(BODY)
	if not s then
		return nil
	end
	local r = Reel.new()
	local glow: any = nil
	r:always(function()
		if glow then
			glow.off(0.05)
		end
		w.shades.away(s)
		w.hush(false)
	end)
	r:at(0, function()
		w.hush(true)
		w.shades.put(s, at, eye, "undead_shambler", 5)
		s.looks, s.stare = false, 1
	end)
	r:at(1, function()
		w.say("Breath", w.shades.head(s), 2)
	end)
	local function toward(): Vector3
		return level(at - w.eye().Position).Unit
	end
	local function bends()
		r:cut()
		local far = level(at - w.eye().Position).Magnitude
		local side = math.sign(looks(w):Cross(toward()).Y)
		r:at(0, function()
			local head = s.model and s.model:FindFirstChild("Head")
			w.say("Cry", head or w.shades.head(s), 1.5, 0.92)
			Fright.strike(w, 3, -2 * side, 1)
		end)
		r:during(0, 0.46, function(_, t)
			local e = w.eye()
			local ahead = looks(w)
			local k = Fright.ease(math.min(1, t / 0.17))
			local on = Fright.ease(math.clamp((t - 0.08) / 0.32, 0, 1)) -- (and nearer still, as long as there is light)
			-- out of where he stands into the middle of the picture, and down from above
			local off = math.deg(math.acos(math.clamp(ahead:Dot(toward()), -1, 1))) * -math.sign(ahead:Cross(toward()).Y)
			local dir = Fright.turned(ahead, off * (1 - k))
			local y = math.clamp(e.LookVector.Y, -0.5, 0.5)
			local from = e.Position + Vector3.new(0, 1.35 * (1 - k) + 0.16, 0)
			w.shades.face(s, CFrame.lookAt(from, from + dir * math.sqrt(1 - y * y) + Vector3.new(0, y, 0)), far + (1.7 - far) * k - 0.6 * on)
			-- (his neck is below them: a head that looked straight at them would be thrown back. It hangs over them, and looks at them
			-- from under its brows)
			s.bow, s.stare = 38, 1 - 0.38 * k
			s.tilt = 14 * side * k + 3 * on * math.sin(t * 70)
			local hands: { [string]: any } = {}
			local right = dir:Cross(Vector3.yAxis)
			for name, x in { Right = -1, Left = 1 } :: { [string]: number } do
				-- (they come up from below and past both their cheeks, and are about to close)
				hands[name] = {
					at = e.Position + dir * (1.35 - 0.6 * on) + right * x * (0.62 + 0.18 * on) - Vector3.new(0, 0.6 - 0.5 * on, 0),
					fingers = -dir - right * x * 0.3 * on + Vector3.new(0, 0.7 * (1 - on), 0),
					palm = -right * x - Vector3.new(0, 0.4 * (1 - on), 0),
					elbow = Vector3.new(-0.9 * x, 0.5 * on - 0.5 * (1 - on), 0.1), -- (a long straight arm: bent it would show its end)
					weight = k,
				}
			end
			s.hands = hands
			s.open = { Right = -0.8, Left = -0.8 }
			-- (a cold light close before his face and a little under it: the top of his skull stays black)
			local under = e.Position + dir * 0.42 - Vector3.new(0, 0.2, 0)
			if glow then
				glow.point.WorldPosition = under
			else
				glow = w.shades.glow(under, COLD, 6, 1.1)
			end
		end)
		r:at(0.36, function()
			w.dark.out(0.62, 0.7)
		end)
		r:at(0.45, function()
			w.shades.away(s)
			if glow then
				glow.off(0.03)
				glow = nil
			end
		end)
		r:at(1.15, function()
			w.hush(false)
		end)
		flees(c, r, w.feet() + look * 3, look, 1.6, 6)
		r:ends(3.2)
	end
	r:when(0.15, 6.5, function()
		return looks(w):Dot(toward()) > 0.5
	end, bends, function()
		-- they dare not. Then it is behind them still
		r:cut()
		r:at(0, function()
			w.say("Breath", "behind", 1.5)
			w.shades.away(s)
		end)
		r:at(1.2, function()
			w.hush(false)
		end)
	end)
	-- (whoever walks off has nobody there any more)
	r:when(0.3, 6.5, function()
		return level(at - w.eye().Position).Magnitude > 5.5
	end, function()
		r:cut()
		r:at(0, function()
			w.shades.away(s)
			w.hush(false)
			w.say("Breath", "behind", 1.5)
		end)
		r:ends(1)
	end)
	return r
end

local function warns(c: Child, r: Reel.Reel, board: Chalk.Board)
	local w = c.w
	local d = Chalk.new(w)
	table.insert(c.drawings, d)
	local lines = Chalk.man(w.random, -0.62, -1.3, 1.3)
	local man = #lines
	for _, line in Chalk.tall(w.random, 0.58, -1.3, 2.7, -1) do
		table.insert(lines, line)
	end
	local strokes: { Chalk.Stroke } = {}
	local at = board.at

	local function seen(half: number): boolean
		return Fright.sees(w, at, half)
	end
	-- he is on the wall, behind the little man. They look at it; and it is behind them that something breathes
	local function isThere()
		r:cut()
		w.dark.dim(0.5, 1.5, 1.3, 1)
		local tried = -1
		r:when(0, 1.3, function()
			if w.calm or w.seen % 2 == 1 or w.now() < tried + 0.2 then
				return false
			end
			-- (it asks to be the one fright there is; if some small thing was heard a moment ago, it asks again)
			tried = w.now()
			local over = bendsOver(c)
			if over and (w.loud("over", over) or w.loud("child", over)) then
				c.over = over
				return true
			end
			if over then
				Reel.stop(over)
			end
			return false
		end, function()
			r:cut()
			r:at(10, function() end)
		end, function()
			r:cut()
			r:at(0, function()
				w.say("Breath", "behind", 1.8)
			end)
			r:at(3, function() end)
		end)
	end
	-- they have looked at it, and now they look elsewhere
	local function again()
		r:cut()
		local tall: { Chalk.Stroke } = {}
		for i = man + 1, #strokes do
			table.insert(tall, strokes[i])
		end
		local h = hand(tall, 0.13, 0.02, 0.06, 2.6)
		local held = 0
		r:during(0, 25, function(k, _, dt)
			if seen(74) then
				done(h) -- (before the first of it comes into the picture)
				held += if seen(42) then dt else 0
				if held > 0.2 then
					isThere()
				end
			else
				draws(c, d, h, dt)
				if k >= 1 or (at - w.eye().Position).Magnitude > 24 then
					done(h)
					r:cut()
				end
			end
		end)
	end
	lays(r, d, board, lines, 0.08, strokes, function()
		local him: { Chalk.Stroke } = {}
		for i = 1, man do
			table.insert(him, strokes[i])
		end
		local h = hand(him, 0.27, 0.08, 0.2, 2.2)
		writes(c, r, d, h, board, function()
			-- (this one he has finished, however quick they were)
			done(h)
			local held = 0
			r:during(0, 20, function(k, _, dt)
				held += if seen(40) then dt else 0
				if held > 0.55 then
					r:cut()
					Chalk.dust(d, him[#him], 6)
					-- whoever goes on staring hears him once more, on the other side
					for i, t in { 2.2, 2.38, 5.5, 5.7 } do
						r:at(t, function()
							step(c, w.feet() - looks(w) * (4 + i * 0.6), 2)
						end)
					end
					r:when(0.2, 16, function()
						return not seen(74)
					end, again)
				end
			end)
		end)
	end)
end

-- He looks for a wall behind them, and writes on it.
local function scratches(c: Child): Reel.Reel
	local w, r, k = c.w, Reel.new(), c.kept
	local warn = k.chalks == 1
	local side = if w.random:NextNumber() < 0.5 then 1 else -1
	local groups = math.min(k.strokes // 5 + 1, 10)
	local i = 0
	r:during(0, 5, function()
		i += 1
		local angle = WALLS[i]
		if not angle then
			if not warn and groups > 1 then
				-- (no wall here is wide enough for so many: only the last of them, then)
				groups = groups // 2
				i = 0
				return
			end
			c.none = true
			r:cut()
			return
		end
		local wide, high = 2.6, 2.7
		if not warn then
			wide, high = Chalk.room(groups * 5, TALLY)
		end
		local board = wallAt(c, angle * side, wide, high, if warn then 3.1 else 2.7)
		if board then
			k.chalks += 1
			table.insert(c.walls, board.at)
			r:cut()
			if warn then
				warns(c, r, board)
			else
				counts(c, r, board, groups)
			end
		end
	end)
	return r
end

--==========================================================================
-- HE GETS OUT
--==========================================================================
-- How far round the stair somebody is, in radians from its foot; nil: he is not on it.
local function climbed(p: Vector3): number?
	local x, z = p.X - UP.X, p.Z - UP.Z
	if x * x + z * z > (UP.Radius + 1) ^ 2 or p.Y < UP.Bottom + 3 or p.Y > UP.Top - 1 then
		return nil
	end
	local by = (p.Y - UP.Bottom) / RISE
	local angle = HAND * (math.atan2(z, x) - math.rad(UP.Door))
	-- (the height says which time round it is, the angle where)
	return by + (angle - by + math.pi) % (2 * math.pi) - math.pi
end

-- The point of the stair so far round, `out` studs from its middle.
local function onStair(by: number, out: number): Vector3
	local a = math.rad(UP.Door) + HAND * by
	return Vector3.new(UP.X + math.cos(a) * out, UP.Bottom + by * RISE, UP.Z + math.sin(a) * out)
end

-- 400, on the last wall, long before they come there. (That wall may not have been sent to them yet: then it is tried again.)
local function writesLast(c: Child)
	local w = c.w
	c.tries += 1
	local by = LAST + ({ 0, 0.14, -0.14, 0.28, -0.28, 0.42 })[(c.tries - 1) % 6 + 1]
	-- (as large as he can reach; smaller only if that wall is too crooked for it)
	local k = if c.tries <= 12 then 1.5 else 1
	local from = onStair(by, UP.Radius - 3) + Vector3.new(0, 4.1, 0)
	local into = level(from - Vector3.new(UP.X, 0, UP.Z)).Unit
	local board = Chalk.wall(w, from, into, 6, 4.2 * k, 1.7 * k)
	if not board then
		return
	end
	c.written = true
	local d = Chalk.new(w)
	table.insert(c.drawings, d)
	local r = w.random
	for _, line in Chalk.fourHundred(r, 1.35 * k) do
		for i, p in line do
			line[i] = p + Vector2.new(-0.65 * k, 0)
		end
		Chalk.grow(Chalk.line(d, board, line, 0.12 * k), 1)
	end
	for _, line in Chalk.sun(r, 1.7 * k, 0.62 * k, 0.5 * k) do
		Chalk.grow(Chalk.line(d, board, line, 0.075 * k), 1)
	end
	for _, line in Chalk.small(r, 1.62 * k, -0.85 * k, 0.85 * k) do
		Chalk.grow(Chalk.line(d, board, line, 0.075 * k), 1)
	end
end

local function getsOut(c: Child): Reel.Reel
	local w, r = c.w, Reel.new()
	c.kept.out = true
	local his = c.last - 2.3
	local next_, passed = 0, false
	local hum: any = nil
	r:always(function()
		if hum then
			hum.stop(0.25)
		end
	end)
	r:during(0, 16, function(_, _, dt)
		his += (if passed then 2.7 else c.pace + 1.45) * dt
		next_ -= dt
		if next_ <= 0 then
			next_ = w.random:NextNumber(0.14, 0.175)
			step(c, onStair(his, UP.Well + 1.3), 2.2)
		end
		if not passed and his > c.last - 0.1 then
			passed = true
			w.dark.dim(0.62, 0.15, 0.55, 0.12)
			w.say("Puff", onStair(his, UP.Well + 1.3) + Vector3.new(0, 3, 0))
			w.rumble(0.25)
		end
		if his >= LAST then
			r:cut()
			-- he is up there, and hums; and as soon as they come near he is off
			local there = onStair(LAST, UP.Radius - 2) + Vector3.new(0, 3, 0)
			r:at(0.7, function()
				hum = w.say("Hum", there, 1.8)
			end)
			r:when(0.9, 9, function()
				return c.last > LAST - 1.5
			end, function()
				r:cut()
				if hum then
					hum.stop(0.2)
				end
				for i = 0, 6 do
					r:at(0.3 + i * 0.14, function()
						step(c, onStair(math.min(LAST + 0.4 + i * 0.42, TURN), UP.Well + 2), 2.2 - i * 0.15)
					end)
				end
			end)
		end
	end)
	return r
end

--==========================================================================
-- WHAT NEXT
--==========================================================================
local function minds(c: Child, dt: number)
	local w = c.w
	local feet, speed = w.feet(), w.speed()
	if speed > 5 then
		c.walking += dt
		c.gone += speed * dt
	elseif speed < 1.5 then
		c.walking = 0
	end
	c.still = if speed < 1.5 then c.still + dt else 0
	local last = c.trail[#c.trail]
	if not last or (feet - last).Magnitude >= 1 then
		if last and (feet - last).Magnitude > 12 then
			table.clear(c.trail) -- (they were put somewhere else)
		end
		table.insert(c.trail, feet)
		if #c.trail > 26 then
			table.remove(c.trail, 1)
		end
	end
	-- (somebody is to stand behind them when they put down one page of this visit: that page is his)
	local card, page = w.card("turn"), w.page()
	if page == nil then
		c.taken = false
	elseif c.card and not card then
		c.taken = true
	end
	c.card = card
	-- how far up
	local by = climbed(feet)
	if by then
		c.pace += (math.clamp((by - c.last) / math.max(dt, 1e-3), 0, 2.6) - c.pace) * math.min(1, dt * 2.5)
		c.last = by
		-- (the last of what he writes is on the wall long before they come there, whatever else goes on)
		if not c.written and by > LAST - 9 and by < LAST - 2 and w.now() >= c.again then
			c.again = w.now() + 0.2
			writesLast(c)
		end
	else
		c.last, c.pace = -1, 0
	end
end

local function mayScratch(c: Child): boolean
	local w = c.w
	local _, far = w.hunter()
	if far < HEARS or w.facts.friend == true or c.kept.chalks >= CHALKS then
		return false
	end
	local page = w.page()
	if page then
		return page ~= "" and not c.card and not c.taken -- (over the map somebody else may stand)
	end
	return not w.quiet()
end

local function nextOf(c: Child): Reel.Reel?
	local w, k = c.w, c.kept
	local _, far = w.hunter()
	if c.last > 0 then
		-- they are on their way up
		if not k.out and c.last > 2.3 and c.last < LAST - 5 and c.pace > 0.35 and far > HEARS then
			return getsOut(c)
		end
		return nil
	end
	if w.now() < c.rest then
		return nil
	end
	if c.still > c.n.Stand and mayScratch(c) then
		return scratches(c)
	end
	if c.walking > 2.5 and c.gone > c.n.Walk and k.follows < FOLLOWS and w.facts.alone ~= false and #c.trail >= 14 and not w.quiet() then
		return follows(c)
	end
	return nil
end

function Counts.begin(w: Fright.World): Reel.Reel?
	local given = w.rows or {}
	local c: Child = {
		w = w,
		n = {
			Lasts = given.Lasts or NUMBERS.Lasts,
			Walk = given.Walk or NUMBERS.Walk,
			Stand = given.Stand or NUMBERS.Stand,
			Rest = given.Rest or NUMBERS.Rest,
		},
		kept = memory(w),
		job = nil,
		over = nil,
		drawings = {},
		walls = {},
		trail = {},
		still = 0,
		walking = 0,
		gone = 0,
		rest = 0,
		none = false,
		card = false,
		taken = false,
		last = -1,
		pace = 0,
		written = false,
		tries = 0,
		again = 0,
	}
	local r = Reel.new()
	r:always(function()
		local job = c.job
		c.job = nil
		for _, d in c.drawings do
			Chalk.away(d)
		end
		if job then
			Reel.stop(job)
		end
		if c.over then
			Reel.stop(c.over)
		end
	end)
	r:during(0, c.n.Lasts, function(_, _, dt)
		minds(c, dt)
		for _, d in c.drawings do
			Chalk.step(d, dt)
		end
		local job = c.job
		if not job then
			c.job = nextOf(c)
		elseif Reel.step(job, dt) then
			c.job = nil
			c.rest = w.now() + (if c.none then 2.5 else c.n.Rest * w.random:NextNumber(0.8, 1.4))
			c.none = false
		end
	end)
	return r
end

return Counts :: Fright.Module
