--!strict
--[[
	Frights.BothWalls (2026-12-30)
	NO GROUND LEFT. A narrow passage. A few crumbs fall out of the wall before them, nothing more. Then the wall cracks, and an arm
	breaks out of it, straight across their light; one out of the other wall; a third, a fourth, always just before whoever walks on.
	They feel about for the flame. And then those they belong to come after them: shoulders, faces, half a body each, straining out
	of black holes in the earth from the hips up and turned to him, all of them.

	    0.00     crumbs from one wall, a few studs ahead; the sounds of the place are gone
	    0.30     the first, an arm and then all of it, out of one wall; the second out of the other: he stops between them
	    -        whoever has stopped: 0.8 s later one more, right beside his face; the same for whoever turns round to run, before him
	    -        whoever goes on: they stretch after him, and more break out before him, seven in all
	    9.00     or when he is through: they are dragged back in, as if somebody pulled at their feet; the holes fall shut; bare walls

	They never touch, never slow, and give way to his body. His flame has sunk to the half of itself as long as they are there.

	THE SECOND TIME crumbs fall from both walls, and nothing comes. He goes on. But from then on they are behind him, out of whatever
	wall there is, a few studs from his back, and keep up with him, and not a sound of it but a breath. Whoever looks back has the
	way he came closed with their arms, all their palms and faces turned to him, quite still, and pale. His flame sinks. It is black for
	a blink; and one of them is right before his face, and cries; it is black again, and there are bare walls. Whoever does not look
	back never knows.
	THE THIRD TIME the holes are there already, black, on both sides, as if nobody had shut them again. He has to walk between them. Over
	the edge of one lie four fingers; they are drawn in as he comes. Nothing else, unless he stops and looks into one for long.
	THE FOURTH TIME there are the crumbs, from both walls, and a breath drawn in inside the wall. That is all.

	For somebody who has asked for less motion: they come out slowly, and nothing is thrown; and those behind him are drawn back into the
	walls while he looks at them.

	Belongs to: any straight piece of passage whose walls stand no farther apart than two arms reach (6.4 to 8.2 studs: the maze has five).

	Location: ReplicatedStorage.Shared.Fear.Frights.BothWalls
]]

local Fear = script.Parent.Parent
local Arms = require(Fear.Arms)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local BothWalls = {}

local BODIES = { "dead_buried", "dead_starved", "dead_guard", "dead_buried" }
local NEAR: { [string]: number } = { dead_buried = 2.35, dead_guard = 2.35 } -- how near its face comes to their eyes
local FAR = 3.4 -- (the others)
local KEEP = 1.8 -- and a wrist to the middle of their body
local UPPER = { "Head", "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" }
local NARROW = 8.6 -- studs from wall to wall where it begins: in a wider one he could simply walk past
local WIDE = 10.8 -- and where it goes on
local MOST = 7 -- of them in one passage
local HIGH = { 4.9, 3.7, 5.2, 3.5, 4.6, 5.4, 4 } -- how high over the floor each has its shoulder
local FACE = 4.35 -- and the one that comes beside him
local LONGEST = 9 -- seconds
local OUT = 0.75 -- studs its shoulders come before the wall: any farther, and one would see where it ends
local BESIDE = 1.5 -- (the one beside him comes farther: it points at him, and hides its end behind itself)
local BEFORE = 1.9 -- (and the one that comes out before him the farthest)
local LOOKS = 1.25 -- seconds for that one; then it is over
local BACK = { 3, 5, 7, 8 } -- studs behind him, the second time: where they are
local SUNK = 0.5 -- of his flame, as long as they are there

local LIGHT = Color3.fromRGB(196, 200, 190) -- (on its face, and all but cold: in a warm one it is a living man)
local COLD = Color3.fromRGB(150, 172, 178) -- (and behind those who are behind him)

local flat = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

type Way = { at: Vector3, along: Vector3, right: Vector3 } -- the middle line of the passage: a point of it, and whither
type One = {
	a: Arms.Arm,
	b: Arms.Breach,
	at: number, -- studs along the way
	t: number, -- seconds since it broke out (below 0: the wall is only cracking)
	wait: number, -- when it throws itself out at the latest, if it is one that does
	heaves: number, -- when it did
	quick: number, -- how fast (whoever walks is past it in half a second)
	out: number, -- how far its shoulders come then
	goal: number, -- (and how far they are to come: one that is out already may throw itself at him once more)
	wall: number, -- how far the wall is from the middle of the passage
	give: number, -- how far it has drawn back from him
	back: number?, -- seconds since it was called back (below 0: not yet)
	from: number, -- how deep it was then
	seed: number,
	hole: number, -- how wide the wall is open
	gone: boolean,
}

--==========================================================================
-- THE PLACE
--==========================================================================
-- The passage before them, if its walls stand near enough to one another. `more`: studs that it may be wider.
local function passage(w: Fright.World, more: number): Way?
	local a = w.around
	if not a or a.ahead < 9 then
		return nil
	end
	local eye = w.eye().Position
	local mids: { Vector3 } = {}
	for i, far in { 4.5, 8.5 } do
		local at = eye + a.way * far
		local r, l = w.cast(at, a.right * 7), w.cast(at, a.right * -7)
		if not (r and l) or r.far + l.far > more + (if i == 1 then NARROW else WIDE) or math.min(r.far, l.far) < 2 then
			return nil
		end
		mids[i] = (r.at + l.at) / 2
	end
	-- (the passages are dug along the points of the compass; where the walls are uneven their middle is not)
	local along = a.way
	for _, straight in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		along = if a.way:Dot(straight) > 0.9 then straight else along
	end
	return { at = mids[1], along = along, right = along:Cross(Vector3.yAxis) }
end

-- The holes in the walls where real ones crawl out: not beside those.
local function nestsOf(w: Fright.World): { Vector3 }
	local list = {}
	for i = 1, 10 do
		local nest = w.find("Marks.nest" .. i)
		if nest and nest:IsA("BasePart") then
			table.insert(list, nest.Position)
		end
	end
	return list
end

-- Where one comes out of the wall on the side `way` points to, from `middle` (a point of the passage), its shoulder `high` over the
-- floor. Nil: no wall there that will do.
local function wallAt(w: Fright.World, middle: Vector3, way: Vector3, high: number, nests: { Vector3 }): Sense.Hit?
	local floor = w.ground(middle) or w.feet().Y
	local hit = w.cast(Vector3.new(middle.X, floor + high, middle.Z), way * 6)
	if not hit or hit.far < 2.2 or hit.far > 6.4 then
		return nil
	end
	for _, nest in nests do
		if ((nest - hit.at) * flat).Magnitude < 2.6 then
			return nil
		end
	end
	for _, friend in w.others() do
		if ((friend - hit.at) * flat).Magnitude < 4 then
			return nil -- (nobody else is to stand in a hand that he cannot see)
		end
	end
	return hit
end

local lastAsked = Vector3.zero

function BothWalls.spot(w: Fright.World): any?
	if w.speed() < 6 then
		return nil
	end
	local a = w.around
	if not a or a.ahead < 9 then
		return nil
	end
	-- (four rays, and only when they have gone on since the last time)
	local feet = w.feet()
	if (feet - lastAsked).Magnitude < 1 then
		return nil
	end
	lastAsked = feet
	local way = passage(w, 0)
	if not way then
		return nil
	end
	return { key = ("%d %d"):format(math.floor(way.at.X / 12), math.floor(way.at.Z / 12)), way = way }
end

--==========================================================================
-- ONE OF THEM
--==========================================================================
-- How far to the side of where they look (degrees).
local function aside(w: Fright.World, at: Vector3): number
	local eye = w.eye()
	return math.deg(math.acos(math.clamp(Sense.level(eye.LookVector):Dot(Sense.level(at - eye.Position)), -1, 1)))
end

-- Which of its hands are out.
local function handsOf(a: Arms.Arm): { string }
	return if a.come > 0 then { "Right", "Left" } else { a.side }
end

local function onlyArm(a: Arms.Arm)
	Arms.bare(a, { a.side .. "UpperArm", a.side .. "LowerArm", a.side .. "Hand" })
end

-- A new one behind the wall at `hit`; `out` straight out of that wall. Nil: no body is free.
local function newOne(w: Fright.World, name: string, at: number, hit: Sense.Hit, out: Vector3): One?
	-- (as the wall stands just there, and not only as the passage goes)
	local normal = Sense.level(hit.normal)
	local a = Arms.new(w, name, hit.at, if normal:Dot(out) > 0.6 then (out + normal).Unit else out, w.eye().Position)
	if not a then
		return nil
	end
	onlyArm(a)
	a.s.tilt = w.random:NextNumber(-20, 20)
	return {
		a = a,
		b = Arms.breach(w, hit.at, hit.normal),
		at = at,
		t = -0.2,
		wait = math.huge,
		heaves = math.huge,
		quick = 1,
		out = math.clamp(hit.far - 2.7, 0.3, OUT),
		goal = math.clamp(hit.far - 2.7, 0.3, OUT),
		wall = hit.far,
		give = 0,
		back = nil,
		from = 0,
		seed = w.random:NextNumber(0, 90),
		hole = 0,
		gone = false,
	}
end

-- Earth that falls before the wall (a little out of it: else the floor under it is not found).
local function falls(w: Fright.World, a: Arms.Arm, many: number, up: number?)
	w.shades.crumbs(a.mouth + a.out * 0.8 + Vector3.new(0, up or 0, 0), many, a.out)
end

local function putAway(w: Fright.World, one: One)
	if not one.gone then
		one.gone = true
		Arms.away(w, one.a)
		Arms.shut(one.b)
	end
end

-- The great one, its face to his: a pale light on it, the cry; whatever else there is to be seen sinks. (The light stands before its
-- brow: from under its jaw it draws a black band over the eyes, and that looks like dark glasses.)
local function cries(w: Fright.World, one: One): any
	local at = one.a.mouth + one.a.out
	w.say("Cry", at)
	w.say("Whoosh", at, 0.8)
	Fright.strike(w, 2, if one.a.out:Dot(w.eye().RightVector) > 0 then 3.5 else -3.5, 1)
	if w.dark.share() > 0.4 then
		w.dark.dim(0.22, LOOKS, 0.9, if w.calm then 0.7 else 0.05)
	end
	return w.shades.glow(at, LIGHT, 3, 1.1)
end
-- (`before`: it comes out of the wall some steps before him, and not right beside him: then there is room for it)
local function comesAtHim(one: One, before: boolean?)
	one.goal = if before then math.clamp(one.wall - 1.25, 0.4, BEFORE) else math.clamp(one.wall - 2.2, 0.4, BESIDE)
	one.a.bow = if before then 62 else 72
end

type Place = { far: number, side: number, worth: number }
-- Where the great one can come out before him, the best places first: those from where its face comes to stand near the middle of his
-- picture, two and a half studs from his own. `on`: which way the passage goes from him; `look`: which way he looks, or will look;
-- `gone`: studs he will have gone on by then. (`side`: 1 the right hand of that way.)
local function places(w: Fright.World, on: Vector3, look: Vector3, gone: number): { Place }
	local from, right = w.eye().Position, on:Cross(UP)
	local list: { Place } = {}
	for _, side in { -1, 1 } do
		local hit = w.cast(from, right * side * 6)
		if hit then
			local wall = right * side * hit.far
			local out = right * side * math.clamp(hit.far - 1.25, 0.4, BEFORE)
			for i = 0, 5 do
				local far = 2.3 + 0.6 * i
				local mouth = wall + on * far
				local face = mouth - out - mouth.Unit * 1.3
				local angle = math.deg(math.acos(math.clamp(face.Unit:Dot(look), -1, 1)))
				table.insert(list, { far = far + gone, side = side, worth = angle / 10 + math.abs(face.Magnitude - 2.5) })
			end
		end
	end
	table.sort(list, function(p: Place, q: Place): boolean
		return p.worth < q.worth
	end)
	return list
end

-- (every picture of it: it is turned to him, its head shakes as if it were being shaken, and the light goes with its face)
local function toHim(w: Fright.World, one: One, glow: any)
	one.a.faces = Sense.level(w.eye().Position - one.a.mouth)
	if not w.calm then
		one.a.s.tilt = math.noise(w.now() * 8.5, one.seed) * 46
	end
	if glow then
		local face, eye = w.shades.head(one.a.s), w.eye().Position
		glow.point.WorldPosition = face + (eye - face).Unit * 1.1 + UP * 0.2
	end
end

local function flame(w: Fright.World): Vector3
	return w.eye().Position - UP * 0.75
end

-- One picture of one of them. `across`: a point in the middle of the passage before it; `hard`: how it strains (0..1). False: it is
-- back in the earth, and nothing of it is to be seen any more.
local function move(w: Fright.World, one: One, dt: number, across: Vector3, hard: number): boolean
	local a = one.a
	local s = a.s
	one.t += dt
	local t = one.t
	local eye = w.eye().Position
	-- the wall cracks, and then it is through
	local quick = if w.calm then 0.5 else 0.12
	local k = math.clamp(t / quick, 0, 1)
	local deep = 1.5 + (0.04 - 1.5) * (1 - (1 - k) * (1 - k))
	local wide = 0.72 * math.clamp(t / (quick * 0.6) + 0.3, 0, 1)
	one.out += (one.goal - one.out) * (1 - math.exp(-dt * (if w.calm then 5 else 20)))
	local h = (t - one.heaves) * one.quick / (if w.calm then 3 else 1)
	if h > 0 then
		if a.come == 0 then
			Arms.bare(a, UPPER)
		end
		-- it throws itself out: once, a rest, and once more
		a.come = math.max(0.001, 0.45 * Arms.smooth(h / 0.15) + 0.55 * Arms.smooth((h - 0.28) / 0.2))
		deep += (-one.out - 0.04) * a.come
		wide += 0.8 * a.come
		-- and strains
		local pull = math.max(0, math.sin(t * 5.2 + one.seed))
		deep -= 0.16 * pull * pull * pull * Arms.smooth((h - 0.5) / 0.4) * (if w.calm then 0.4 else 1)
		-- never its face nearer to theirs than it may
		one.give = math.clamp(one.give + ((NEAR[s.name] or FAR) - (w.shades.head(s) - eye).Magnitude) * math.min(1, dt * 20), 0, 2.4)
	end
	deep += one.give
	if one.back then
		one.back += dt
		local b = one.back / (if w.calm then 2 else 1)
		if b <= 0 then
			one.from = deep
		else
			-- dragged in by the feet: a jerk, and then it goes
			deep = one.from + 0.5 * Arms.smooth(b / 0.09) + 11 * math.max(0, b - 0.16) ^ 2
			wide *= math.clamp(1 - (deep - 1.1) / 1.2, 0, 1)
			if deep > 2.6 then
				return false
			end
		end
	end
	a.deep = deep
	Arms.place(a)
	one.hole += (wide - one.hole) * math.min(1, dt * 30)
	Arms.widen(one.b, one.hole, math.clamp((t + 0.2) / 0.16, 0, 1) * math.clamp(one.hole * 2.5, if t < 0.1 then 0.5 else 0, 1))
	s.tilt += (math.noise(t * 0.9, one.seed) * 34 - s.tilt) * math.min(1, dt * 3)
	-- first across the way, then after the flame
	local want = across:Lerp(flame(w), Arms.smooth((t - 0.25) / 0.35))
	local shut = Arms.feel(a, a.side, dt, want, eye, KEEP, hard)
	if h > 0.05 then
		shut = Arms.feel(a, if a.side == "Right" then "Left" else "Right", dt, want, eye, KEEP, hard) or shut
	end
	if shut and w.random:NextNumber() < 0.16 then
		w.say("ScratchOne", a.mouth, 0.7)
	end
	return true
end

--==========================================================================
-- THE FIRST TIME: OUT OF BOTH WALLS
--==========================================================================
local function comeOut(w: Fright.World, r: Reel.Reel, way: Way)
	local list: { One } = {}
	local nests = nestsOf(w)
	local side = Fright.side(w)
	local broke, tries = 0, 0
	local nextAt, lastHeave = 0.3, -1
	local faced: One?, facedAt = nil, 0
	local glow: any = nil
	local stood = 0 -- seconds that he has not moved
	local first = if w.eye().LookVector:Dot(way.along) < 0 then -1 else 1
	local open = 0 -- seconds since the last of them was before him
	local sunk = false -- his flame

	r:always(function()
		for _, one in list do
			putAway(w, one)
		end
		if glow then
			glow.off(0.05)
		end
		if sunk then
			w.dark.lift(0.9)
		end
		w.hush(false)
	end)

	local function along(p: Vector3): number
		return (p - way.at):Dot(way.along)
	end
	-- A body that is not out just now: one of the shelf, or the one he has left farthest behind him. (`face`: for the great one any will
	-- do that he does not see and that may come so near.)
	local function free(me: number, dir: number, from: { string }, face: boolean): string?
		local used: { [string]: number } = {}
		local oldest: One? = nil
		for _, one in list do
			if not one.gone then
				used[one.a.s.name] = (used[one.a.s.name] or 0) + 1
				local past = (me - one.at) * dir
				local spare = if face then past > -0.2 and NEAR[one.a.s.name] ~= nil else past > 1.6
				if spare and aside(w, one.a.mouth) > 64 and (not oldest or past > (me - oldest.at) * dir) then
					oldest = one
				end
			end
		end
		for i = 0, #from - 1 do
			local name = from[(if from == BODIES then broke + i else i) % #from + 1]
			local have = 0
			for _, n in BODIES do
				have += if n == name then 1 else 0
			end
			if (used[name] or 0) < have then
				return name
			end
		end
		if oldest then
			putAway(w, oldest)
			return oldest.a.s.name
		end
		return nil
	end

	-- One more, `far` studs before him, out of the wall on `side` (1: that to the right of the way). False: there is no room for it.
	local function out(name: string, at: number, high: number, near: number): One?
		for _, one in list do
			if not one.gone and one.a.out:Dot(way.right * side) < 0 and math.abs(one.at - at) < near then
				return nil
			end
		end
		local hit = wallAt(w, way.at + way.along * at, way.right * side, high, nests)
		local one = if hit then newOne(w, name, at, hit, way.right * -side) else nil
		if one then
			broke += 1
			side = -side
			one.quick = 1 + math.min(w.speed(), 24) / 10
			one.t = -0.1
			table.insert(list, one)
		end
		return one
	end

	-- The next of them, always just before whoever goes on.
	local function breakOut(t: number)
		local me, v = along(w.eye().Position), w.speed()
		local dir = if w.eye().LookVector:Dot(way.along) < 0 then -1 else 1
		local ahead, farthest = 0, 0
		for _, one in list do
			local d = (one.at - me) * dir
			if not one.gone and d > 0.5 then
				ahead += 1
				farthest = math.max(farthest, d)
			end
		end
		-- (he sees it for what it is when he is still some steps from it)
		local far = math.max(4.2, 2.2 + 0.4 * v, if farthest > 0 then farthest + 1.2 else 0)
		local name = if ahead < 3 and far < 13 then free(me, dir, BODIES, false) else nil
		if not name then
			return
		end
		for try = 1, 6 do
			local one = out(name, me + dir * far, HIGH[broke % #HIGH + 1] + w.random:NextNumber(-0.15, 0.15), 2.4)
			if one then
				nextAt = t + (if broke == 1 then 0.14 elseif v < 5 then w.random:NextNumber(0.5, 0.9) else w.random:NextNumber(0.2, 0.3))
				one.wait = if v > 5 then 0.05 else w.random:NextNumber(0.4, 0.9)
				return
			end
			-- the other side, or a little farther on
			side = -side
			if try % 2 == 0 then
				far += 1.2
			end
		end
	end

	-- The great one: it comes farther out than the others, its face to his.
	local function greatOne(t: number)
		local me, v = along(w.eye().Position), w.speed()
		local dir = if w.eye().LookVector:Dot(way.along) < 0 then -1 else 1
		local name = free(me, dir, { "dead_guard", "dead_buried" }, true)
		if name then
			-- (whoever has turned round is about to run: some steps before him, then)
			for i, p in places(w, way.along * dir, way.along * dir, 0.3 * (if dir ~= first then math.max(v, 14) else v)) do
				if i > 8 then
					break
				end
				side = p.side * dir
				local one = out(name, me + dir * p.far, FACE, 1.6)
				if one then
					faced, facedAt = one, t
					comesAtHim(one, true)
					one.out = one.goal
					one.wait = 0.05
					return
				end
			end
		end
		-- no room for one more so near: the nearest that is out already throws itself at him
		local nearest: One? = nil
		for _, one in list do
			local d = (one.at - me) * dir
			if not one.gone and d > 0.6 and d < 6 and (not nearest or d < (nearest.at - me) * dir) then
				nearest = one
			end
		end
		if nearest then
			faced, facedAt = nearest, t
			comesAtHim(nearest)
			glow = cries(w, nearest)
		end
	end

	local function burst(one: One, first: boolean)
		local at = one.a.mouth
		falls(w, one.a, 7, 0.35)
		falls(w, one.a, 6, -0.3)
		w.say("EarthBreaks", at, if first then 1 else 0.8, 1.15)
		if first then
			w.say("Tear", at)
			w.hush(false)
			sunk = w.dark.dim(SUNK, LONGEST, 0.9, if w.calm then 0.7 else 0.1)
			Fright.strike(w, 1.5, if one.a.out:Dot(w.eye().RightVector) > 0 then 2 else -2, 0.7)
		end
	end

	local function heave(one: One, t: number)
		one.heaves = one.t
		lastHeave = t
		local at = one.a.mouth + one.a.out
		falls(w, one.a, 9)
		if one == faced then
			glow = cries(w, one)
		elseif one == list[1] then
			w.say("CrySoft", at)
		else
			w.say("BreathIn", at, 1, 0.9)
		end
	end

	local function picture(dt: number, hard: number)
		for _, one in list do
			if not one.gone then
				local was = one.t
				local p = way.at + way.along * one.at
				local out = move(w, one, dt, Vector3.new(p.X, one.a.mouth.Y - 0.2, p.Z), hard)
				if one == faced then
					toHim(w, one, if out then glow else nil)
				end
				if not out then
					falls(w, one.a, 10)
					w.say("Crumbs", one.a.mouth)
					putAway(w, one)
				elseif was < 0 and one.t >= 0 then
					burst(one, one == list[1])
				end
			end
		end
	end

	-- dragged in, one after another
	local function goBack()
		r:cut()
		if glow then
			glow.off(0.4)
			glow = nil
		end
		if sunk then
			sunk = false
			w.dark.lift(1.6)
		end
		local left: { One } = {}
		for _, one in list do
			if not one.gone then
				table.insert(left, one)
			end
		end
		local eye = w.eye().Position
		table.sort(left, function(p: One, q: One): boolean
			return (p.a.mouth - eye).Magnitude > (q.a.mouth - eye).Magnitude
		end)
		for i, one in left do
			one.back = -0.16 * i
			r:at(0.16 * i, function()
				if not one.gone then
					w.say("Drag", one.a.mouth, 1, 1.5)
					w.say(if i % 2 == 1 then "Nails" else "ScratchOne", one.a.mouth)
				end
			end)
		end
		r:during(0, 0.16 * #left + (if w.calm then 1.6 else 0.9), function(_, _, dt)
			picture(dt, 1)
		end)
		r:ends(0.16 * #left + 2.4)
	end

	r:at(0, function()
		w.hush(true)
		local me = along(w.eye().Position)
		local dir = if w.eye().LookVector:Dot(way.along) < 0 then -1 else 1
		local hit = wallAt(w, way.at + way.along * (me + dir * (4.5 + 0.2 * w.speed())), way.right * side, 6, {})
		if hit then
			w.shades.crumbs(hit.at + hit.normal * 0.5, 8, hit.normal, 0.25)
			w.say("Grains", hit.at, 1.2)
		end
	end)
	r:during(0, LONGEST, function(_, t, dt)
		local eye = w.eye()
		local me, v = along(eye.Position), w.speed()
		local dir = if eye.LookVector:Dot(way.along) < 0 then -1 else 1
		stood = if v < 4 then stood + dt else 0
		if broke >= 2 and not faced and tries < 60 and (stood > 0.8 or dir ~= first) then
			tries += 10
			greatOne(t)
		elseif t >= nextAt and broke < MOST and tries < 60 then
			tries += 1
			nextAt = t + 0.1
			breakOut(t)
		end
		local hard = 0.55 + 0.4 * math.clamp(t / 4, 0, 1)
		local alive, ahead = 0, 0
		for _, one in list do
			if not one.gone then
				alive += 1
				local d = (one.at - me) * dir
				ahead += if d > -1.5 then 1 else 0
				if one.t > 0.05 and v > 5 and d < 5 then
					one.wait = 0 -- (he is as good as past it)
				end
				if one.heaves == math.huge and one.t > one.wait and t - lastHeave > 0.1 then
					heave(one, t)
				end
			end
		end
		picture(dt, hard)
		-- he is through: they are all behind him
		open = if alive > 0 and ahead == 0 and broke >= 2 then open + dt else 0
		if (broke > 0 and open > 0.6) or (broke == 0 and t > 1.5) or (faced and t - facedAt > LOOKS) or (stood > 4 and not faced) then
			goBack()
		end
	end)
	r:at(LONGEST, goBack)
end

--==========================================================================
-- THE SECOND TIME: BEHIND HIM
--==========================================================================
local function comeBehind(w: Fright.World, r: Reel.Reel, way: Way)
	local list: { One } = {}
	local nests = nestsOf(w)
	local trail: { Vector3 } = { w.feet() } -- where he has gone, a point for each stud
	local side = Fright.side(w)
	local wait, next_ = 0, 1 -- (which of the places behind him is asked for next)
	local seen = 0 -- seconds that he sees them
	local breaths, breath = 0, 0 -- how often one has breathed at his back; and when the next may
	local glows: { any } = {}

	r:always(function()
		for _, one in list do
			putAway(w, one)
		end
		for _, g in glows do
			g.off(0.05)
		end
		w.hush(false)
	end)

	-- A piece of wall for one more, `back` studs behind him on the way he came; and the way out of it.
	local function place(back: number): (Sense.Hit?, Vector3)
		local i = #trail - back
		local here, there = trail[i], trail[i + 2]
		if not (here and there) or aside(w, here) < 100 then
			return nil, UP
		end
		local right = Sense.level(there - here):Cross(UP)
		local hit = wallAt(w, here + UP * 4.5, right * side, w.random:NextNumber(3.8, 5), nests)
		side = -side -- (from here on: out of that wall)
		if hit and Fright.sees(w, hit.at + right * side, 181) then
			for _, one in list do
				if (one.a.mouth - hit.at).Magnitude < 2.4 then
					return nil, UP -- (none stands beside another)
				end
			end
			return hit, right * side
		end
		return nil, UP
	end

	-- One of them, out already as far as it comes; it does not stir.
	local function stand(hit: Sense.Hit, out: Vector3, last: One?): boolean
		if last then
			putAway(w, last)
			table.remove(list, table.find(list, last) :: number)
		end
		local have: { [string]: number } = {}
		for _, one in list do
			have[one.a.s.name] = (have[one.a.s.name] or 0) + 1
		end
		for _, name in BODIES do
			if (have[name] or 0) < (if name == "dead_buried" then 2 else 1) then
				local one = newOne(w, name, 0, hit, out)
				if one then
					Arms.bare(one.a, UPPER)
					one.a.come = 1
					one.a.deep = -one.out
					one.a.s.tilt = w.random:NextNumber(-34, 34)
					Arms.place(one.a)
					Arms.widen(one.b, 1.5, 1)
					table.insert(list, one)
					return true
				end
			end
		end
		return false
	end

	-- Quite still: one arm right across the way he came, the other up the wall, the face between them, both palms to him.
	local function hold()
		local eye = w.eye().Position
		for _, one in list do
			local a = one.a
			local to = Sense.level(eye - a.mouth)
			a.faces = (a.out + to * 0.9).Unit
			Arms.place(a)
			for _, which in handsOf(a) do
				local aim = if which == a.side then a.out + to * 0.2 - UP * 0.25 else UP * 0.85 + to * 0.4 + a.out * 0.2
				local hand = Arms.shoulder(a, which) + aim.Unit * 1.7 * a.k
				-- (its elbow is not to go into the wall)
				Arms.lead(a, which, hand, hand + aim.Unit * 2 + to * 1.6, -0.75, if which == a.side then nil else to + a.out * 0.6 - UP * 0.3)
			end
		end
	end

	-- The great one, before his eyes and out as far as it comes: he does not see it come. Nil: there is no wall for it.
	local function great(): One?
		local eye = w.eye()
		local look = Sense.level(eye.LookVector)
		local on = Sense.level(trail[math.max(1, #trail - 6)] - trail[#trail])
		on = if on:Dot(look) < 0 then -on else on
		-- (the one of its name that stands nearest makes room for it)
		for _, one in list do
			if NEAR[one.a.s.name] and ((one.a.mouth - eye.Position) * flat).Magnitude < 9 then
				putAway(w, one)
			end
		end
		for i, p in places(w, on, look, 0.3 * w.speed()) do
			local right = on:Cross(UP) * p.side
			local hit = if i <= 6 then wallAt(w, eye.Position + on * p.far, right, FACE, nests) else nil
			for _, name in { "dead_guard", "dead_buried" } do
				local one = if hit then newOne(w, name, 0, hit, -right) else nil
				if one then
					Arms.bare(one.a, UPPER)
					Arms.widen(one.b, 1.5, 1)
					one.a.come = 1
					comesAtHim(one, true)
					one.out = one.goal
					table.insert(list, one)
					return one
				end
			end
		end
		return nil
	end

	-- `t` seconds since they grasp: the great one as far as it comes, the others after it.
	local function grasp(at: One?, t: number, dt: number)
		local eye = w.eye().Position
		for _, one in list do
			if one.gone then
				continue
			end
			local a = one.a
			for _, which in handsOf(a) do
				if not a.hands[which] then
					Arms.here(a, which)
				end
			end
			if one == at then
				toHim(w, one, glows[2])
			end
			if w.calm then
				-- they are drawn back, their hands last
				a.deep = -one.out - 0.35 * Arms.smooth(t / 0.4) + 14 * math.max(0, t * 0.4 - 0.34) ^ 2
				Arms.widen(one.b, 1.5 * math.clamp(1 - (a.deep - 1) / 1.2, 0, 1), 1)
			else
				a.deep = -one.out - ((if one == at then one.goal else one.out + 0.4) - one.out) * Arms.smooth(t / 0.13)
				one.give = math.clamp(one.give + ((NEAR[a.s.name] or FAR) - (w.shades.head(a.s) - eye).Magnitude) * math.min(1, dt * 20), 0, 2.4)
				a.deep += one.give
			end
			Arms.place(a)
			for _, which in handsOf(a) do
				Arms.feel(a, which, if w.calm then dt * 0.4 else dt, flame(w), eye, KEEP, 1)
			end
			if a.deep > 2.6 then
				falls(w, a, 9)
				w.say("Crumbs", a.mouth)
				putAway(w, one)
			end
		end
	end

	-- For somebody who has asked for less motion: back into the walls with them, while he looks.
	local function drawnBack()
		r:cut()
		for i, one in list do
			if i <= 3 and not one.gone then
				r:at(0.3 * (i - 1), function()
					w.say(if i == 1 then "CrySoft" else "Drag", one.a.mouth, 1, if i == 1 then 1 else 1.5)
				end)
			end
		end
		glows[1].off(2)
		r:during(0, 2.6, function(_, t, dt)
			grasp(nil, t, dt)
		end)
		r:ends(3.4)
	end

	-- It is black for a blink, and one of them is right before his face; it is black again, and there are bare walls.
	local function atOnce()
		r:cut()
		local one: One? = nil
		local black = w.dark.out(0.24, 0.1)
		glows[1].off(0.03)
		r:during(0, 0.1, hold)
		r:at(0.1, function()
			one = if black then great() else nil
			if not one then
				-- (no wall beside him: then the nearest of those he looks at)
				local eye, best = w.eye().Position, math.huge
				for _, o in list do
					local d = (o.a.mouth - eye).Magnitude + (if aside(w, o.a.mouth) > 60 then 20 else 0)
					if not o.gone and d < best then
						one, best = o, d
					end
				end
				if one then
					comesAtHim(one)
				end
			end
		end)
		r:at(0.22, function()
			if one then
				glows[2] = cries(w, one)
			end
		end)
		r:during(0.1, 1.3, function(_, t, dt)
			grasp(one, t - 0.1, dt)
		end)
		r:at(1.06, function()
			w.dark.out(0.34, 1.4)
		end)
		r:at(1.16, function()
			local at = if one then one.a.mouth + one.a.out else w.eye().Position
			for _, o in list do
				putAway(w, o)
			end
			for _, g in glows do
				g.off(0.02)
			end
			table.clear(glows)
			w.say("Drag", at, 1, 1.5)
		end)
		r:at(1.6, function()
			for i, o in list do
				if i > #list - 2 then
					falls(w, o.a, 5)
				end
			end
			w.say("Crumbs", w.eye().Position + w.eye().LookVector * 4)
		end)
		-- (and he has his back to where he was going)
		r:at(3.2, function()
			w.say("Breath", "behind", 0.8)
		end)
		r:ends(4.6)
	end

	-- He has looked round.
	local function looked()
		r:cut()
		local eye = w.eye()
		-- (as pale as rotten wood, behind them: they stand before it, however little his own flame shows)
		glows[1] = w.shades.glow(trail[math.max(1, #trail - 9)] + UP * 2.4, COLD, 13, 1.1)
		w.say("BreathIn", eye.Position + eye.LookVector * 5, 1, 0.8)
		w.dark.dim(0.28, 2, 1, 0.62)
		local go = if w.calm then drawnBack else atOnce
		r:during(0, 4, hold)
		-- (sooner if he walks into them)
		r:when(0.2, if w.calm then 1.1 else 0.62, function(): boolean
			for _, one in list do
				if ((one.a.mouth - w.feet()) * flat).Magnitude < 3.2 and aside(w, one.a.mouth) < 70 then
					return true
				end
			end
			return false
		end, go, go)
	end

	r:at(0, function()
		w.hush(true)
		for i, d in { 5, 7.5 } do
			local hit = wallAt(w, w.eye().Position + way.along * d, way.right * (if i == 1 then side else -side), 6, {})
			if hit then
				w.shades.crumbs(hit.at + hit.normal * 0.5, 9, hit.normal, 0.5)
				w.say(if i == 1 then "Grains" else "Crumbs", hit.at, 1.2)
			end
		end
	end)
	r:at(5.2, function()
		local one = list[1]
		if one and not one.gone then
			w.say("ScratchOne", one.a.mouth)
		end
	end)
	r:during(0, 12, function(_, t, dt)
		local feet = w.feet()
		if ((feet - trail[#trail]) * flat).Magnitude >= 1 then
			table.insert(trail, feet)
		end
		local slow = w.speed() < 6
		local near = false
		local last: One?, most = nil, if slow then 9.8 else 13 -- the one who has fallen farthest behind
		for i = #list, 1, -1 do
			local one = list[i]
			local d = ((one.a.mouth - feet) * flat).Magnitude
			local angle = aside(w, one.a.mouth)
			if angle < 50 and d < 13 and Fright.sees(w, one.a.mouth + one.a.out, 50) then
				near = true
			elseif angle > 75 and d < 3.2 then
				putAway(w, one)
				table.remove(list, i)
			elseif angle > 75 and d > most then
				last, most = one, d
			end
		end
		-- he comes up again (nobody sees it), one after another, so that they are never fewer: right up to his back, once he stands
		wait -= dt
		if wait <= 0 and t > 0.5 and (#list < #BODIES or last) then
			local hit, out = place(BACK[next_])
			if hit and stand(hit, out, last) then
				wait = if slow then 0.04 else 0.16
				next_ = if slow then next_ % #BACK + 1 else 1
			else
				wait = 0.03
				next_ = next_ % #BACK + 1
			end
		end
		hold()
		-- one of them breathes, as soon as there are three: whoever turns round for it finds them there
		if #list >= 3 and t > breath and breaths < 4 then
			breaths += 1
			breath = t + 2.8
			w.say("Breath", "behind", 0.5 + 0.1 * breaths)
		end
		seen = if near then seen + dt else 0
		if seen > 0.05 then
			looked()
		end
	end)
	r:ends(12)
end

--==========================================================================
-- THE THIRD TIME: THE HOLES ARE THERE ALREADY
--==========================================================================
type Hole = { b: Arms.Breach, hit: Sense.Hit, out: Vector3, along: number, wide: number }

local DARKNESS = 10 -- studs before him: his light does not reach there, a black hole in a black wall is not seen to come
local EDGE = 1.2 -- the one whose fingers lie over the edge has its shoulder so deep behind the wall

local function openHoles(w: Fright.World, r: Reel.Reel, way: Way): boolean
	local nests = nestsOf(w)
	local side = Fright.side(w)
	local dir = if w.eye().LookVector:Dot(way.along) < 0 then -1 else 1
	local function along(p: Vector3): number
		return (p - way.at):Dot(way.along) * dir
	end
	local reached = along(w.eye().Position) + DARKNESS
	-- where the next one is to be (nil: there is no wall for it)
	local function nextHole(i: number): (Sense.Hit?, Vector3)
		local eye = w.eye().Position
		local out = way.right * -side
		local at = way.at + way.along * dir * reached
		at = Vector3.new(at.X, eye.Y, at.Z)
		side = -side
		reached += w.random:NextNumber(1.7, 2.6)
		if w.cast(eye, at - eye) then
			return nil, out
		end
		return wallAt(w, at, -out, HIGH[i % #HIGH + 1], nests), out
	end
	-- (first three walls, and only then the holes: with fewer it is nothing)
	local first: { { hit: Sense.Hit, out: Vector3 } } = {}
	for i = 1, 5 do
		local hit, out = nextHole(i)
		if hit then
			table.insert(first, { hit = hit, out = out })
		end
	end
	if #first < 3 then
		return false
	end

	local list: { Hole } = {}
	local fingers: One? = nil -- whose fingers lie over the edge of one
	local gone = -1 -- seconds since they were drawn in
	local looks = 0 -- seconds that he has looked into one
	local glow: any = nil
	r:always(function()
		for _, hole in list do
			Arms.shut(hole.b)
		end
		if fingers then
			putAway(w, fingers)
		end
		if glow then
			glow.off(0.05)
		end
		w.hush(false)
	end)
	local function open(hit: Sense.Hit, out: Vector3)
		local hole = { b = Arms.breach(w, hit.at, hit.normal), hit = hit, out = out, along = along(hit.at), wide = w.random:NextNumber(1.3, 1.65) }
		Arms.widen(hole.b, hole.wide, 1)
		table.insert(list, hole)
	end
	for _, one in first do
		open(one.hit, one.out)
	end

	-- over the edge of the last but one
	local at = list[#list - 1]
	fingers = newOne(w, "dead_buried", at.along, at.hit, at.out)
	if fingers then
		Arms.shut(fingers.b)
		fingers.b = at.b
		fingers.a.s.tilt = 0
	end
	local function lies(one: One, dt: number)
		local a = one.a
		if gone >= 0 then
			gone += dt * (if w.calm then 0.5 else 1)
		end
		local k = Arms.smooth((gone - 0.05) / 0.22)
		a.mouth = at.hit.at + Vector3.new(0, 0.3, 0)
		a.deep = EDGE + 1.4 * k * k
		Arms.place(a)
		-- (its wrist is at the skin of the wall: only a hand comes out of the dark, the fingers hang over the edge)
		local wrist = at.hit.at + a.out * (0.06 - 0.6 * k) - Vector3.new(0, 0.46 * at.wide - 0.4 * k, 0)
		Arms.lead(a, a.side, wrist, wrist + a.out - Vector3.new(0, 2, 0), 0.3 + 0.4 * k, Vector3.new(0, 1, 0))
		if k >= 1 then
			one.gone = true
			Arms.away(w, a) -- (the hole stays)
		end
	end

	-- they fall shut
	local function shutAll(after: number)
		for _, hole in list do
			r:at(after, function()
				if aside(w, hole.hit.at) < 70 then
					w.shades.crumbs(hole.hit.at + hole.hit.normal * 0.6, 7, hole.hit.normal, 0.3)
				end
			end)
		end
		r:at(after, function()
			w.say("Crumbs", list[1].hit.at)
		end)
		r:during(after, after + 0.45, function(k)
			for _, hole in list do
				Arms.widen(hole.b, hole.wide * (1 - k), 1 - k)
			end
		end)
	end

	-- He has looked into one for too long.
	local function springs(hole: Hole)
		r:cut()
		if fingers then
			putAway(w, fingers)
		end
		local one = newOne(w, "dead_guard", 0, hole.hit, hole.out)
		if not one then
			r:ends(0.1)
			return
		end
		fingers = one
		Arms.shut(one.b)
		one.b = hole.b
		comesAtHim(one)
		-- (straight at him and not straight out of the wall: so it may come as far as it needs, and hides behind itself where it ends)
		local to = (w.eye().Position - one.a.mouth) * flat
		if to.Magnitude > 2 and to.Unit:Dot(one.a.out) > 0.4 then
			one.a.out = to.Unit
			one.goal = math.clamp(to.Magnitude - 3.5, 0.4, 2.6)
		end
		one.t, one.heaves, one.out, one.quick, one.hole = 0, 0, one.goal, 1.9, hole.wide
		glow = cries(w, one)
		w.hush(false)
		local middle = Vector3.new(way.at.X, one.a.mouth.Y, way.at.Z) + way.along * dir * hole.along
		r:during(0, 3, function(_, t, dt)
			if one.gone then
				return
			end
			if t > (if w.calm then 1.6 else 0.7) and not one.back then
				one.back = 0
				w.say("Drag", one.a.mouth, 1, 1.5)
				w.say("Nails", one.a.mouth)
				glow.off(0.3)
			end
			toHim(w, one, glow)
			if not move(w, one, dt, middle, 1) then
				falls(w, one.a, 10)
				w.say("Crumbs", one.a.mouth)
				putAway(w, one)
			end
		end)
		r:at(3, function()
			w.hush(true)
		end)
		shutAll(3.2)
		r:ends(4.6)
	end

	r:at(0, function()
		w.hush(true)
		w.say("Grains", list[1].hit.at)
	end)
	r:during(0, 16, function(_, _, dt)
		local eye = w.eye()
		local me = along(eye.Position)
		if #list < MOST and reached > me + DARKNESS and reached < me + 18 then
			local hit, out = nextHole(#list)
			if hit then
				open(hit, out)
			end
		end
		if fingers and not fingers.gone then
			if gone < 0 and ((at.hit.at - eye.Position) * flat).Magnitude < 3.6 + 0.24 * w.speed() then
				gone = 0
				w.say("Nails", at.hit.at, 0.8)
				w.say("BreathIn", at.hit.at, 0.8, 0.85)
			end
			lies(fingers, dt)
		end
		-- into which does he look?
		local into: Hole? = nil
		for _, hole in list do
			local to = hole.hit.at - eye.Position
			if to.Magnitude < 6 and eye.LookVector:Dot(to.Unit) > 0.92 then
				into = hole
			end
		end
		looks = if into and w.speed() < 8 then looks + dt else 0
		if into and looks > 0.9 then
			springs(into)
		end
	end)
	-- he is through, or has gone away: nobody sees them shut
	r:when(1, 16, function()
		for _, hole in list do
			local far = ((hole.hit.at - w.feet()) * flat).Magnitude
			if far < 6 or (far < 16 and aside(w, hole.hit.at) < 66) then
				return false
			end
		end
		return true
	end, function()
		r:cut()
		r:at(0, function() end)
	end, function()
		-- he stands and looks
		r:cut()
		shutAll(0)
		r:ends(1.6)
	end)
	return true
end

--==========================================================================
function BothWalls.begin(w: Fright.World, spot: any?): Reel.Reel?
	local way: Way? = if spot then spot.way else passage(w, 1)
	if not way then
		return nil
	end
	local which = w.seen % 4
	local r = Reel.new()
	if which == 0 then
		if not w.shades.body("dead_buried") then
			return nil
		end
		comeOut(w, r, way)
	elseif which == 1 then
		comeBehind(w, r, way)
	elseif which == 2 then
		if not openHoles(w, r, way) then
			return nil
		end
	else
		local side = Fright.side(w)
		r:always(function()
			w.hush(false)
		end)
		r:at(0, function()
			w.hush(true)
		end)
		for i = 1, 3 do
			r:at(0.15 + 0.4 * i, function()
				local eye = w.eye()
				local hit = wallAt(w, eye.Position + Sense.level(eye.LookVector) * (3 + 2 * i), way.right * side, 6, {})
				side = -side
				if hit then
					w.shades.crumbs(hit.at + hit.normal * 0.5, 8, hit.normal, 0.4)
					w.say(if i == 2 then "Crumbs" else "Grains", hit.at, 1.2)
				end
			end)
		end
		r:at(2.6, function()
			local eye = w.eye().Position
			local hit = w.cast(eye, way.right * side * 7)
			w.say("BreathIn", if hit then hit.at else eye + way.right * side * 3, 1.2, 0.85)
		end)
		r:ends(4.6)
	end
	return r
end

return BothWalls :: Fright.Module
