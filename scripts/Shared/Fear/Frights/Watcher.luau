--!strict
--[[
	Frights.Watcher (2026-12-30), a thread: it lasts as long as they are down there
	THE WALL LOOKS BACK. "The earlier times, when we had put those faces on the walls, it was more frightening." They hung there for
	good then, and were the same each time one came by. This is ONE face, in the earth itself (Fear/WallFace: a head seven times as
	large as a man's), and it goes with them through the whole of the Catacombs: from wall to wall, always a little ahead; and to
	whoever stands still it comes by itself.

	ITS ONE RULE: IT NEVER STIRS WHILE THEY LOOK AT IT. At the edge of the eye it moves, slowly, with the noise of earth on earth: the
	head turns after whoever goes by. Out of sight it does everything at once. So nobody ever sees it move, and everybody knows that it
	has. (Its pupils follow, and now and then it blinks: that it does under their very eyes.)

	THE FIRST VISIT, it wakes. Each time it has been seen and is out of sight again it is one further on:
	    asleep           a brow, two shut lids, a mouth that is one line and much too long
	    awake            its eyes are open. They are white
	    it has found you black points in them, that go with you; the lips are apart; it breathes as you pass
	    it is glad       the whole crooked row of teeth; as you look away, nails on stone
	    it is OUT        no face: a hole in the wall as large as a head, and crumbs still fall from its rim. The place goes silent,
	                     and then it comes (the kind `leap`, asked for with `w.loud`), one of three ways:
	        the shoulder   some earth runs down the wall on one side of them; out of the OTHER wall, half a yard before their eyes
	        the stare      whoever looks it in the teeth for two seconds: the jaw goes down, slowly, much too far, and it draws breath
	        the hole       whoever stands and looks into the hole looks a second too long
	    afterwards       it is met asleep, with its mouth hanging open; and sometimes one eye is not quite shut
	THE SECOND, it only pretends: from the corner of the eye its eyes are open; whoever turns to it finds it asleep. Look long enough at
	those lids, when you have caught it twice, and they go up.
	THE THIRD, nothing comes: there is the hole, the silence, and then hands run along the wall, from behind them, past their shoulder,
	on into the dark, and stop. Nobody is there. But the earth beside them tears open, four furrows and four furrows, the one hand
	higher than the other, faster than they can walk, and crumbs run out of them. They are there when one looks back. And in the next wall there is a hole again, and in the next. It is out, and it never shows itself.
	Whoever walks up to it, in any of them, to touch it, sees it go back into the earth before his hand. The wall is bare. And then,
	an arm's length from his nose, two eyes open in the bare wall, look at him, and shut.

	    the shoulder, from the moment the wall is right:
	    0.00  the wall breaks open, a cry; the head is before the eyes in 0.13 s, its jaw on its breast; the picture is thrown
	    0.13  it shakes, and goes along with whoever runs
	    0.40  the flames are out for a third of a second
	    0.70  bare wall. Earth runs down it
	With less motion the head stays in its wall, some steps ahead of them, and only opens its mouth; the light sinks softly; and it goes
	back into the earth, its eyes last.

	Location: ReplicatedStorage.Shared.Fear.Frights.Watcher
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Fear = script.Parent.Parent
local Chalk = require(Fear.Chalk)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)
local WallFace = require(Fear.WallFace)

local Watcher = {}

--==========================================================================
-- THE NUMBERS
--==========================================================================
-- degrees from the middle of what they see
local STRAIGHT = 20 -- nearer than this (and a third of its own half width) they look AT it: it does not stir
local EDGE = 8 -- so much inside the edge of the picture they have still seen it
-- studs
local EYES = 17 -- white eyes and teeth are known so far off
local EARTH = 8.5 -- what is only earth no farther than the lantern reaches
local BEYOND = 25 -- sight ends at twenty: here it may come and go before their eyes
-- seconds
local SEEN, UNSEEN = 0.5, 0.4 -- so long it must have been seen, and so long not, before it is another
local WAKE = { 10, 38, 68, 98 } -- of the thread: not before this does each look give way to the next (the end needs 90)
local STARE = 2.2 -- whoever looks it in the teeth for so long
local STAND = 2.8 -- whoever stands for so long: it comes to them
local TURN = 22 -- degrees: its head goes no farther round
local HOUR = 3600

local BEFORE = 2.3 -- studs before their eyes a leap ends

-- the hands that go by: from so many studs behind them to so far ahead, studs a second (and as fast as they walk), seconds for each hand
local BACK, ON, FAST, HAND = 6, 12, 11, 0.19
local NEAR = 7.5 -- studs: a wall farther off than this is not beside them
type Along = { way: Vector3, into: Vector3, far: number } -- the way along a wall, the way to it, and how far off it is
-- the four nails of one: how high (studs), and where it goes in and leaves (shares of the way from this hand to the next)
local NAILS = { { 0.6, 0.14, 0.8 }, { 0.22, 0, 0.94 }, { -0.16, 0.05, 0.9 }, { -0.5, 0.2, 0.7 } }
local TORN = Color3.fromRGB(28, 20, 14)

type State = { eyes: number, grin: number, gape: number, pupil: number, sleep: number }
local LOOKS: { State } = {
	{ eyes = 0, grin = 0, gape = 0, pupil = 0, sleep = 0.8 },
	{ eyes = 0.6, grin = 0, gape = 0, pupil = 0, sleep = 0.88 },
	{ eyes = 0.88, grin = 0.42, gape = 0, pupil = 1, sleep = 0.94 },
	{ eyes = 1, grin = 1, gape = 0, pupil = 1, sleep = 1 },
}
local HOLE = 5 -- the look after the last
local PRETENDS: State = { eyes = 0.9, grin = 0, gape = 0, pupil = 1, sleep = 0.86 }
local SLEEPS: State = { eyes = 0, grin = 0.7, gape = 0.45, pupil = 0, sleep = 0.85 } -- when all is over
local PEEPS: State = { eyes = 0.3, grin = 0.7, gape = 0.45, pupil = 1, sleep = 0.88 }
local BARE: State = { eyes = 0, grin = 0, gape = 0, pupil = 0, sleep = 0 }

local TOWARD: { [string]: Vector3 } = { N = Vector3.zAxis, S = -Vector3.zAxis, E = Vector3.xAxis, W = -Vector3.xAxis }

--==========================================================================
-- WHAT IT REMEMBERS OF THIS VISIT
-- (the thread ends when they are caught or go up for a moment, and is begun anew: the story goes on where it was)
--==========================================================================
export type Memory = {
	visit: number,
	story: number, -- 0 it wakes, 1 it pretends, 2 nothing comes
	look: number,
	t: number, -- seconds it has gone on
	used: { [number]: boolean }, -- the walls of the list where they have seen it
	holes: number,
	done: boolean, -- it has leapt
}
local memory: Memory = { visit = -1, story = 0, look = 1, t = 0, used = {}, holes = 0, done = false }
Watcher.memory = memory

local function remembered(w: Fright.World): Memory
	local m = memory
	if m.visit ~= w.visit then
		m.visit, m.story, m.t, m.holes, m.done = w.visit, w.seen % 3, 0, 0, false
		m.look = if m.story == 2 then 3 else 1
		table.clear(m.used)
	end
	return m
end

--==========================================================================
-- WALLS
--==========================================================================
-- How far to each side they see, in degrees: 56 on a common screen, 61 on a long telephone.
local function wide(): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	if not camera or size.Y < 1 then
		return 56
	end
	return math.deg(math.atan(math.tan(math.rad(camera.FieldOfView / 2)) * size.X / size.Y))
end

type Row = { any } -- x, y, z, "N": the place between its eyes, and whither the wall looks

local function places(w: Fright.World): { Row }
	local own = w.rows and w.rows.Walls
	if own then
		return own
	end
	local area = Config.get("Frights").Areas[w.area]
	return area and area.Walls or {}
end

-- What the place has marked: its levers, its chests, its gate.
local function marked(w: Fright.World): { Instance }
	local marks = w.find("Marks")
	return if marks then marks:GetChildren() else {}
end

-- Where they are going, as far as one can tell: to the nearest lever that nobody has pulled, and then to the gate.
local function errand(w: Fright.World, from: Vector3): Vector3?
	local best: Vector3?, least = nil, math.huge
	for _, mark in marked(w) do
		if mark:IsA("BasePart") and string.sub(mark.Name, 1, 6) == "lever_" and not mark:GetAttribute("Turned") then
			local far = (mark.Position - from).Magnitude
			if far < least then
				best, least = mark.Position, far
			end
		end
	end
	local gate = if best then nil else w.find("Marks.Gate")
	return if gate and gate:IsA("BasePart") then gate.Position else best
end

-- The walls of the list, the likeliest first: near, on the way, not used yet. Between 14 and 70 studs from them.
local function likely(w: Fright.World, rows: { Row }, used: { [number]: boolean }): { number }
	local eye = w.eye().Position
	local way = w.around.way
	local goal = errand(w, eye)
	local list: { number }, score: { [number]: number } = {}, {}
	for i, row in rows do
		local at = Vector3.new(row[1], row[2], row[3])
		local far = (at - eye).Magnitude
		if used[i] or far < 14 or far > 70 then
			continue
		end
		local s = far + 10 * (1 - way:Dot(Sense.level(at - eye)))
		if goal then
			-- (how far aside of the straight way there)
			local whole = goal - eye
			local k = math.clamp((at - eye):Dot(whole) / math.max(whole:Dot(whole), 1), 0, 1)
			s += 0.8 * (eye + whole * k - at).Magnitude
		end
		score[i] = s
		table.insert(list, i)
	end
	table.sort(list, function(a, b)
		return score[a] < score[b]
	end)
	return list
end

-- A wall that nobody has looked over beforehand: is it all earth, and nothing that belongs to the place hangs there?
local function onlyEarth(w: Fright.World, face: WallFace.Face): boolean
	local hits = face.hits
	if not hits then
		return false
	end
	for _, hit in hits do
		if hit.thing and not hit.thing:IsA("Terrain") then
			return false
		end
	end
	for _, mark in marked(w) do
		if mark:IsA("BasePart") and (mark.Position - face.middle).Magnitude < 6 then
			return false
		end
	end
	return true
end

--[[
	The wall beside them, a little ahead of the shoulder: where it is looked for from, and whither. Nil: none that would carry a face.
	`side`: 1 their right, -1 their left. (With less motion it stays in its wall: then some steps ahead, where they see it.)
]]
local SHOULDER, AHEAD = { 3.2, 2.5 }, { 9, 7.5, 6 }
function Watcher.beside(w: Fright.World, side: number): (Vector3?, Vector3?)
	local eye = w.eye()
	local way = Sense.level(eye.LookVector)
	local into = way:Cross(Vector3.yAxis) * side
	local list = SHOULDER
	if w.calm then
		list = AHEAD
	end
	for _, ahead in list do
		local from = eye.Position + way * ahead + Vector3.new(0, 0.15, 0)
		if w.cast(eye.Position, way * (ahead + 0.8)) then
			continue
		end
		local hit = w.cast(from, into * 5)
		if hit and hit.far > 1.8 and Sense.onWall(w.cast, from, into, WallFace.SPOTS, 6, 2.6) then
			return from, into
		end
	end
	return nil, nil
end

--==========================================================================
-- THE LOUD MOMENTS
--==========================================================================
-- Earth breaks loose beside the face (`x`, `y` studs from its middle) and falls.
local function fall(w: Fright.World, face: WallFace.Face, x: number, y: number, many: number)
	-- (a wall below the ground is wider at its foot: they fall from where the floor is under them, or they would hang on its slope)
	for _, out in { math.max(1.2, face.stand * 0.8), 2.4 } do
		local at = face.middle + face.out * out + face.right * x + Vector3.new(0, y, 0)
		if (w.ground(at - Vector3.new(0, 1.5, 0)) or -math.huge) < face.middle.Y - 3 then
			w.shades.crumbs(at, many, face.out)
			return
		end
	end
end
-- And from all round the place where it is, or was, one after the other.
local ROUND = { Vector2.new(-1.3, 1.1), Vector2.new(0.9, -1.3), Vector2.new(0.3, 1.9), Vector2.new(-0.6, -0.9), Vector2.new(1.5, 0.6) }
local function rain(w: Fright.World, r: Reel.Reel, face: WallFace.Face, many: number, seconds: number)
	for i, at in ROUND do
		r:at(r.t + seconds * (i - 1) / #ROUND, function()
			fall(w, face, at.X, at.Y, math.ceil(many / #ROUND))
		end)
	end
end

-- Whither its head turns to look at `eye`: so far the neck goes; the rest is for its pupils.
local function toward(face: WallFace.Face, eye: Vector3): (number, number)
	local to = eye - face.middle
	local yaw = math.deg(math.atan2(to:Dot(face.right), math.max(to:Dot(face.out), 0.3)))
	return math.clamp(yaw, -TURN, TURN), yaw
end
local function pupils(face: WallFace.Face, eye: Vector3, left: number): Vector2
	local to = eye - face.middle
	return Vector2.new(math.clamp(left / 32, -1, 1), math.clamp(to.Y / math.max(to:Dot(face.out), 1) * 1.4, -1, 1))
end

local function show(w: Fright.World, face: WallFace.Face, s: State, more: { gaze: Vector2?, turn: number?, tilt: number?, nod: number?, leap: number?, hole: number? })
	WallFace.set(face, {
		eyes = s.eyes, grin = s.grin, gape = s.gape, pupil = s.pupil, sleep = s.sleep, focus = w.eye().Position,
		gaze = more.gaze or Vector2.zero, turn = more.turn, tilt = more.tilt, nod = more.nod, leap = more.leap, hole = more.hole,
	})
end

-- The head goes back into the earth (`k` from 0 to 1): its mouth shuts first, its eyes stay, half shut, and are the last of it.
local function sink(w: Fright.World, face: WallFace.Face, was: State, k: number, lids: number, gaze: Vector2, turn: number)
	local left = 1 - Fright.ease(math.min(1, k))
	show(w, face, {
		eyes = lids * (0.5 + 0.5 * left), grin = was.grin * math.clamp(left * 3 - 2, 0, 1), gape = was.gape * math.clamp(left * 2 - 1, 0, 1), pupil = 1,
		sleep = math.max(0.03, was.sleep * left),
	}, { gaze = gaze, turn = turn * left })
end

-- With less motion: it stays in its wall and only opens its mouth. Before whoever comes near, or when it has been seen, it goes back.
local function onlyOpens(w: Fright.World, r: Reel.Reel, face: WallFace.Face)
	local was = face.look
	local gape, sleep, from = was.gape, was.sleep or 0, was.turn or 0
	local gaze, turn, now = was.gaze, from, LOOKS[#LOOKS]
	w.say("CrySoft", face.middle, 0.8)
	w.rumble(0.4)
	w.dark.dim(0.5, 1.1, 1.4, 0.7)
	r:during(0, 1.75, function(_, t)
		local at = w.eye().Position
		local up, to, all = Fright.ease(math.min(1, t * 2.2)), toward(face, at)
		turn = from + (to - from) * up
		gaze = pupils(face, at, all - turn)
		now = { eyes = math.max(was.eyes, up), grin = math.max(was.grin, up), gape = gape + (1 - gape) * Fright.ease(math.min(1, t / 1.1)), pupil = 1, sleep = sleep + (1 - sleep) * up }
		show(w, face, now, { gaze = gaze, turn = turn, hole = if up < 0.5 then was.hole else 0 })
	end)
	local function back()
		r:cut()
		r:during(0, 1.3, function(_, t)
			sink(w, face, now, t / 0.55, math.clamp((1.3 - t) / 0.14, 0, 1), gaze, turn)
		end)
		r:at(0.5, function()
			w.say("StoneShut", face.middle, 0.5)
		end)
		r:at(1.32, function()
			WallFace.hide(face)
		end)
		r:at(1.7, function()
			w.hush(false)
		end)
		r:ends(1.9)
	end
	r:when(0.1, 1.7, function(): boolean
		return (w.eye().Position - face.middle).Magnitude < face.stand + 4.2
	end, back, back)
end

--[[
	Out of the wall and before the eyes: what all three have in common, from the moment it breaks out. Called with the reel at a new
	chapter; `near`, `aside`: where it ends (WallFace.reach).
]]
local function breakOut(w: Fright.World, r: Reel.Reel, face: WallFace.Face, near: number, aside: number)
	if w.calm then
		onlyOpens(w, r, face)
		return
	end
	local was = face.look
	local gape, turn, gaze = was.gape, was.turn or 0, was.gaze
	local eye = w.eye()
	local side = if (face.middle - eye.Position):Dot(eye.RightVector) > 0 then 1 else -1
	WallFace.reach(face, eye, near, aside)
	local goal = face.goal or CFrame.new(eye.Position)
	local from = goal.Position - eye.Position
	local function before()
		-- (it goes along with whoever runs, but not with whoever turns away)
		face.goal = CFrame.new(w.eye().Position + from) * goal.Rotation
	end
	w.say("Cry", face.middle, 1)
	w.say("EarthBreaks", face.middle, 0.9)
	w.say("Tear", face.middle, 0.7)
	rain(w, r, face, 14, 0.12)
	Fright.strike(w, 3, side * -2.6)
	r:during(0, 0.13, function(k)
		before()
		show(w, face, { eyes = 1, grin = 1, gape = gape + (1 - gape) * k, pupil = 1, sleep = 1 }, { gaze = gaze * (1 - k), turn = turn * (1 - k), leap = 1 - (1 - k) ^ 2 })
	end)
	local n = w.random
	r:during(0.13, 0.5, function()
		before()
		show(w, face, { eyes = 1, grin = 1, gape = n:NextNumber(0.86, 1), pupil = 1, sleep = 1 }, { turn = n:NextNumber(-4, 4), tilt = n:NextNumber(-5, 5), nod = n:NextNumber(-3, 3), leap = 1 })
	end)
	r:at(0.4, function()
		w.dark.out(0.34, 0.5)
	end)
	r:at(0.52, function()
		WallFace.hide(face)
	end)
	r:at(0.72, function()
		w.say("Crumbs", face.middle, 1)
		rain(w, r, face, 10, 1.1)
	end)
	r:at(1.7, function()
		w.hush(false)
	end)
	r:ends(2.6)
end

-- At their shoulder. (Asked for only when a wall beside them would do; it waits for the right one while they walk.)
function Watcher.shoulder(w: Fright.World, face: WallFace.Face): Reel.Reel
	local r = Reel.new()
	r:always(function()
		WallFace.hide(face)
		w.hush(false)
	end)
	local wrong = if w.random:NextNumber() < 0.5 then -1 else 1 -- the side where nothing is
	r:at(0, function()
		WallFace.hide(face)
		w.hush(true)
		local a = w.around
		local far = if wrong > 0 then a.side else a.left
		if far > 6 then
			wrong = -wrong
			far = if wrong > 0 then a.side else a.left
		end
		local at = w.eye().Position + a.way * 2.6 + a.right * wrong * math.min(far, 5) + Vector3.new(0, 0.8, 0)
		w.say("Crumbs", at, 0.8)
		w.shades.crumbs(at, 7, a.right * -wrong, 0.6)
	end)
	local asked = 0
	r:when(0.8, 5.5, function(): boolean
		if r.t < asked then
			return false
		end
		asked = r.t + 0.09
		-- (first the other side; whoever has turned to the falling earth gets it from there)
		for i, side in { -wrong, wrong } do
			if i == 2 and r.t < 2.2 then
				break
			end
			local from, into = Watcher.beside(w, side)
			if from and into and WallFace.fit(face, w.cast, from, into, 6, w.colorOf) then
				return true
			end
		end
		return false
	end, function()
		r:cut()
		breakOut(w, r, face, BEFORE, 14)
	end, function()
		-- no wall was right: a breath, and that is worse for some
		r:cut()
		w.say("Breath", if wrong > 0 then "left" else "right", 1)
		r:at(1.2, function()
			w.hush(false)
		end)
	end)
	return r
end

--[[
	From the wall they are looking at. `how`: "stare" (it shows its teeth, and they look), "shut" (it pretends to sleep), "hole" (they
	look into the hole it has left).
]]
function Watcher.scream(w: Fright.World, face: WallFace.Face, how: string): Reel.Reel
	local r = Reel.new()
	r:always(function()
		WallFace.hide(face)
		w.hush(false)
	end)
	local wait = if how == "stare" then 1.25 elseif how == "shut" then 0.85 else 0.75
	r:at(0, function()
		w.hush(true)
		local was = face.look
		local gaze, turn = was.gaze, was.turn or 0
		if how == "stare" then
			-- the jaw comes down, as slowly as stone; it draws breath
			w.say("StoneSlide", face.middle, 0.5)
			w.say("BreathIn", face.middle, 1)
			r:during(0, wait, function(k)
				show(w, face, { eyes = 1, grin = 1, gape = 0.62 * Fright.ease(k), pupil = 1, sleep = 1 }, { gaze = gaze, turn = turn, nod = -4 * k })
			end)
		elseif how == "shut" then
			-- the lids go up, all at once; and then for a moment there is nothing but that
			w.say("Neck", face.middle, 0.9)
			r:during(0, 0.06, function(k)
				show(w, face, { eyes = k, grin = 0, gape = 0, pupil = 1, sleep = was.sleep or 0.86 }, { gaze = gaze, turn = turn })
			end)
			r:during(0.4, wait, function(k)
				show(w, face, { eyes = 1, grin = k, gape = 0, pupil = 1, sleep = 0.86 + 0.14 * k }, { gaze = gaze, turn = turn })
			end)
		else
			-- it has never been away: its eyes open in the hole
			local function out(eyes: number)
				show(w, face, { eyes = eyes, grin = 0, gape = 0, pupil = 1, sleep = 0 }, { gaze = WallFace.gazeAt(face, w.eye().Position), hole = 1 })
			end
			r:during(0, 0.05, function(k)
				out(0.45 * k)
			end)
			r:at(0.12, function()
				w.say("BreathIn", face.middle, 0.9)
			end)
			r:during(0.5, wait, function(k)
				out(0.45 + 0.55 * k)
			end)
		end
	end)
	r:at(wait, function()
		if not face.hits then
			return
		end
		r:cut()
		-- (they look straight at it and never see that it has no neck; but nothing flies through half a room)
		local far = (face.middle - w.eye().Position).Magnitude - face.stand
		breakOut(w, r, face, math.max(BEFORE, far - 5.5), 70)
	end)
	r:ends(8)
	return r
end

--==========================================================================
-- THE THREAD
--==========================================================================
local function step(is: number, want: number, by: number): number
	return if is < want then math.min(want, is + by) else math.max(want, is - by)
end

type Here = { -- since it is in this wall
	row: number?, -- of the list
	since: number,
	seen: number, -- seconds they have seen it as it is
	ever: boolean, -- they have seen it here at all
	out: number, -- seconds it has been out of the picture
	straight: number, -- seconds they have been looking at it
	at: number, -- how many degrees farther out than "looking at it" it is (less than 0: they do)
	caught: number, -- how often its eyes were open at the edge of the picture, and then not
	open: boolean,
	near: number, -- studs they are from its wall
	waits: number, -- seconds it has been all there at the edge of their eye, and they have not looked
	goes: number?, -- seconds since it began to go back, before whoever comes near
	free: { boolean }, -- is the sight free to its middle, to its right ear, to its left?
	ray: number,
	ask: number,
	told: number, -- the look that has already made its little noise
	fell: boolean,
	hole: { from: number, seen: number, crumb: number, fallen: number, hush: number?, comes: number }?,
}

function Watcher.begin(w: Fright.World): Reel.Reel?
	local m = remembered(w)
	local face = w.wallFace()
	local n = w.random
	local r = Reel.new()

	local here: Here? = nil -- nil: it is in no wall
	local now: State = table.clone(BARE)
	local turn, gaze = 0, Vector2.zero
	local rest = n:NextNumber(0, 2) -- seconds until it looks for a wall
	local tries = 0
	local stood, besideAt = 0, 14
	local askAt, grainAt = 0, 0
	local blinkIn, blink = 3, 0
	local edge = wide() -- of the picture
	local great: Reel.Reel? = nil -- its loud end, while that lasts
	local hushed = false

	local function hush(on: boolean)
		if hushed ~= on then
			hushed = on
			w.hush(on)
		end
	end
	local torn, tornAt = nil :: Chalk.Drawing?, Vector3.zero -- the furrows of the hands that went by last
	local function heals()
		if torn then
			Chalk.away(torn)
			torn = nil
		end
	end
	r:always(function()
		WallFace.hide(face)
		heals()
		hush(false)
	end)

	local function looks(): State
		if m.done then
			return if m.look <= 1 then SLEEPS else PEEPS
		end
		return if m.story == 1 then PRETENDS else LOOKS[math.min(m.look, #LOOKS)]
	end

	local function leave(seconds: number)
		local h = here
		if h then
			if h.row and not h.ever then
				m.used[h.row] = nil
			end
			WallFace.hide(face)
			here, rest, tries = nil, seconds, 0
		end
	end

	local function openHole(h: Here)
		h.hole = { from = m.t, seen = 0, crumb = 0, fallen = 0, hush = nil, comes = 0 }
		now = table.clone(BARE)
		WallFace.tear(face, w.cast)
		show(w, face, now, { hole = 1 })
	end

	-- Into the wall that `into` leads to. `bare`: they may see that wall: it is still bare, and then it grows.
	local function come(from: Vector3, into: Vector3, bare: boolean, row: number?): boolean
		if not WallFace.fit(face, w.cast, from, into, 6, w.colorOf) then
			WallFace.hide(face)
			return false
		end
		if not row and not onlyEarth(w, face) then
			WallFace.hide(face)
			return false
		end
		local h: Here = {
			row = row, since = m.t, seen = 0, ever = false, out = 0, straight = 0, at = 90, caught = 0, open = false, near = 99, waits = 0, goes = nil,
			free = { bare, bare, bare }, ray = 0, ask = 0, told = 0, fell = false, hole = nil,
		}
		here, tries, turn, gaze = h, 0, 0, Vector2.zero
		if m.look == HOLE and not m.done and not bare then
			openHole(h)
			return true
		end
		now = table.clone(if bare then BARE else looks())
		if m.story == 1 and not m.done then
			now.eyes = 0
		end
		show(w, face, now, {})
		return true
	end

	-- One wall is tried at a time: the end of the passage they are walking down, while the dark still hides it; or one of the list.
	local function seek()
		local eye, a = w.eye(), w.around
		if tries == 0 and a.ahead > BEYOND and a.ahead < 46 and n:NextNumber() < 0.4 and come(eye.Position + a.way * (a.ahead - 2.6), a.way, false) then
			return
		end
		tries += 1
		local rows = places(w)
		local list = likely(w, rows, m.used)
		local i = list[(tries - 1) % math.max(1, math.min(#list, 6)) + 1]
		if not i then
			table.clear(m.used)
			rest = 6
			return
		end
		local at, out = Vector3.new(rows[i][1], rows[i][2], rows[i][3]), TOWARD[rows[i][4]]
		if ((at - eye.Position).Magnitude > BEYOND or Fright.unseen(w, at + out, wide() + 10)) and come(at + out * 2.5, -out, false, i) then
			m.used[i] = true
		elseif tries > 8 then
			tries, rest = 0, 4
		end
	end

	-- To whoever stands: into a bare wall at the edge of their eye. There it grows, as long as they do not look.
	local function comeBeside(): boolean
		local eye = w.eye()
		local way = Sense.level(eye.LookVector)
		local first = Fright.side(w)
		local out = math.clamp(wide() - 12, 36, 50)
		for _, side in { first, -first } do
			local hit = w.cast(eye.Position, Fright.turned(way, side * out) * 8.6)
			if hit and hit.far > 4.6 and math.abs(hit.normal.Y) < 0.5 then
				local into = -Sense.level(hit.normal)
				if come(hit.at - into * 2.4 + Vector3.new(0, 0.2, 0), into, true) then
					return true
				end
			end
		end
		return false
	end

	-- How they look at it: studs, degrees from the middle of the picture to its middle, and whether anything of it can be seen.
	local function regard(h: Here, dt: number): (number, number, boolean)
		local eye = w.eye()
		local front = face.middle + face.out * 0.9
		local to = front - eye.Position
		local far = math.max(to.Magnitude, 0.05)
		h.ask -= dt
		if h.ask <= 0 then
			h.ask = 0.06
			edge = wide()
			h.ray = h.ray % 3 + 1
			local aim = to + face.right * ({ 0, 1.9, -1.9 })[h.ray]
			local hit = if far < BEYOND + 2 then w.cast(eye.Position, aim) else nil
			h.free[h.ray] = far < BEYOND + 2 and (hit == nil or hit.far > aim.Magnitude - 0.7)
		end
		local off = math.deg(math.acos(math.clamp(eye.LookVector:Dot(to / far), -1, 1)))
		local half = math.deg(math.atan2(2.4, far)) -- (near by it fills half of what they see)
		local clear = far < BEYOND and (h.free[1] or h.free[2] or h.free[3])
		h.out = if clear and off - half < edge - 1 then 0 else h.out + dt
		h.at = off - STRAIGHT - 0.35 * half
		h.straight = if clear and h.at < 0 then h.straight + dt else 0
		return far, off - 0.5 * half, clear
	end

	local function ask(reel: Reel.Reel): boolean
		askAt = m.t + 0.4
		if w.loud("leap", reel) then
			great = reel
			hushed = false -- (the great one brings the sounds back itself)
			here = nil
			return true
		end
		return false
	end

	--[[
		The wall that hands could run along: to either side of them, or before their eyes when they look at it. It does not lie as they
		look (around.way is only where they look): the way along it is from one point of it to the next. Nil: none. (14 rays, once.)
	]]
	local function along(): Along?
		local eye, a = w.eye().Position, w.around
		local best, most = nil :: Along?, 1
		for _, to in { a.right, -a.right, a.way } do
			local here = w.cast(eye, to * NEAR)
			local into = if here then Vector3.new(-here.normal.X, 0, -here.normal.Z) else Vector3.zero
			if not here or into.Magnitude < 0.5 then
				continue
			end
			into = into.Unit
			local way = into:Cross(Vector3.yAxis)
			way *= if way:Dot(a.way) < 0 then -1 else 1
			local on = w.cast(eye + way * 4, into * NEAR)
			if not on then
				continue
			end
			way = Vector3.new(on.at.X - here.at.X, 0, on.at.Z - here.at.Z).Unit
			local across = way:Cross(Vector3.yAxis)
			into = across * (if across:Dot(into) < 0 then -1 else 1)
			local many, sum = 0, 0
			for _, x in { 2.5, 9 } do
				local hit = w.cast(eye + way * x, into * NEAR)
				if hit then
					many, sum = many + 1, sum + hit.far
				end
			end
			if many > most or (best and many == most and sum / many < best.far) then
				best, most = { way = way, into = into, far = sum / many }, many
			end
		end
		return best
	end

	-- Nothing comes. Hands run along the wall, from behind them, past the shoulder and on; and stop. (No wall: they are only heard.)
	local function goBy(wall: Along?)
		local a = w.around
		local beside: Along = wall or { way = a.way, into = a.right * (if a.left < a.side then -1 else 1), far = math.min(a.walls, 5) }
		local way, into, far = beside.way, beside.into, beside.far
		local eye = w.eye().Position + Vector3.new(0, n:NextNumber(-0.3, 0.2), 0)
		local reach = (FAST + w.speed()) * HAND -- studs from one hand to the next
		local before, back = w.cast(eye, way * 40), w.cast(eye, way * -(BACK + 1))
		local from = -(if back then math.max(0, back.far - 1) else BACK)
		local to = math.clamp((if before then before.far else 40) - 1, 3, ON + w.speed() * (ON - from) / FAST)
		local many = math.max(1, math.floor((to - from) / reach))
		if torn and Fright.unseen(w, tornAt, wide()) then
			heals()
		end
		local d = if torn or not wall then nil else Chalk.new(w, TORN) -- (what they see does not go away before their eyes)
		if d then
			torn, tornAt = d, eye + way * (from + many * reach / 2) + into * far
		end

		local hands: { { Chalk.Stroke } } = {}
		-- One more nail of a hand is laid on the wall, unseen as yet: four rays. True: it has them all.
		local function lay(i: number): boolean
			local own = hands[i] or {}
			hands[i] = own
			local nail = NAILS[#own + 1]
			if not (d and nail) then
				return true
			end
			local high = if i % 2 == 0 then -0.35 else 0.45
			local board = Chalk.board(w, eye + way * (from + (i - 1) * reach) + Vector3.new(0, high, 0), into, Vector3.yAxis, far + 2.5)
			local on = if board.right:Dot(way) > 0 then reach else -reach
			local line: Chalk.Line, slides = {}, n:NextNumber(0.1, 0.4)
			for p = 0, 3 do
				local x = nail[2] + (nail[3] - nail[2]) * p / 3
				line[p + 1] = Vector2.new(x * on, nail[1] + slides * (0.5 - x) + n:NextNumber(-0.04, 0.04))
			end
			local s = Chalk.line(d, board, line, math.clamp(reach * 0.04, 0.1, 0.15))
			-- It runs to a point where the nail goes in, and where it leaves: a long flat ball, the other half of which is in the broad piece
			-- between them (unless the wall bends there).
			local broad = if #s.pieces == 3 then s.pieces[2] else nil
			for p, piece in s.pieces do
				if piece == broad then
					continue
				end
				local all = piece.b - piece.a
				if broad and all.Unit:Dot((broad.b - broad.a).Unit) > 0.98 then
					if p == 1 then
						piece.b += all
					else
						piece.a -= all
						piece.from -= piece.long
					end
					piece.long *= 2
				end
				local ball = Instance.new("SpecialMesh")
				ball.MeshType = Enum.MeshType.Sphere
				ball.Parent = piece.part
			end
			table.insert(own, s)
			return false
		end

		local last = 0
		r:during(r.t, r.t + 0.1 + many * HAND, function(_, since)
			local t = since - 0.1
			if t < 0 then
				lay(1)
				return
			end
			local i = math.min(math.floor(t / HAND) + 1, many)
			while not lay(i) do
			end
			for j, s in hands[i] do
				Chalk.grow(s, (t / HAND - i + 1 - NAILS[j][2]) / (NAILS[j][3] - NAILS[j][2]), 0.13)
			end
			if i > last then
				last = i
				local before = hands[i - 1]
				if before then
					for _, s in before do
						Chalk.grow(s, 1, 0.13)
					end
				end
				w.say("ScratchOne", eye + way * (from + (i - 0.5) * reach) + into * far, math.min(1, 0.6 + 0.06 * i))
				local low = hands[i][3]
				local on = low and low.pieces[1]
				if on then
					w.shades.crumbs(on.b + on.out * 0.2, 3, on.out, 0.15)
				end
			elseif i < many then
				lay(i + 1) -- (one ahead of it, a nail in every picture)
			end
		end)
		r:at(r.t + 2.9, function()
			w.say("Breath", if into:Dot(a.right) < 0 then "left" else "right", 0.8)
			hush(false)
		end)
	end

	local function inHole(h: Here, dt: number, quiet: boolean)
		local far, off, clear = regard(h, dt)
		local o = h.hole
		if not o then
			return
		end
		if quiet then
			hush(false)
			if h.out > UNSEEN then
				leave(n:NextNumber(4, 9))
			end
			return
		end
		if clear and off < edge - EDGE and far < EARTH + 3 then
			o.seen += dt
			h.ever = true
		end
		-- what fell out with it is still falling
		if o.fallen < 8 and m.t >= o.crumb and far < 14 then
			o.fallen += 1
			o.crumb = m.t + n:NextNumber(0.4, 1)
			fall(w, face, n:NextNumber(-1.2, 1.2), 1.3, 2)
			if o.fallen % 2 == 1 then
				w.say("Crumbs", face.middle, 0.7)
			end
		end
		if not o.hush then
			if o.seen > 0.7 or (h.ever or h.row == nil) and m.t - o.from > 3.2 then
				o.hush, o.comes = m.t, m.t + n:NextNumber(2.4, 5)
				hush(true)
			elseif not h.ever and h.out > UNSEEN and (m.t - h.since > 26 or far > 80) then
				leave(2)
			end
			return
		end
		if m.t > o.hush + 7.5 then
			hush(false)
		end
		if m.story == 2 then
			if m.t > o.comes then
				if o.comes > 0 then
					local wall = along()
					if wall or m.t > o.hush + 6.4 then
						o.comes = math.huge
						goBy(wall)
						m.holes += 1
					else
						o.comes = m.t + 0.2 -- (no wall beside them just now)
					end
				end
			elseif o.comes == math.huge and h.out > 3 then
				leave(n:NextNumber(12, 22))
				if m.holes >= 3 then
					m.done, m.look = true, 1
				end
			end
			return
		end
		if m.t < askAt then
			return
		end
		-- whoever looks into it looks a second too long
		if h.straight > 1.1 and far < 7 or h.straight > 3.4 and far < 11 then
			ask(Watcher.scream(w, face, "hole"))
		elseif m.t > o.comes and h.out > 0.3 then
			askAt = m.t + 0.25
			if Watcher.beside(w, 1) or Watcher.beside(w, -1) then
				ask(Watcher.shoulder(w, face))
			end
		end
		if here and m.t > o.comes + 36 and h.out > UNSEEN then
			-- (it could not come: something was always in its way)
			goBy(along())
			m.look = #LOOKS
			leave(n:NextNumber(12, 20))
		end
	end

	--[[
		Whoever comes to touch it finds earth.
		    0.00  the head goes back into the wall; its eyes stay, half shut, and are the last of it
		    0.37  they shut. The wall is bare
		    0.95  two cracks open in it, an arm's length from their nose, and it looks at them out of those
		    1.45  they narrow, and are shut. A breath
	]]
	local function goesBack(h: Here, was: number, dt: number)
		local t = was + dt
		h.goes = t
		if h.out > 0.3 or t > 1.7 then
			leave(n:NextNumber(5, 10))
			return
		end
		local function at(second: number): boolean
			return was < second and t >= second
		end
		if at(0.3) then
			w.say("StoneShut", face.middle, 0.5)
			rain(w, r, face, 8, 0.3)
		elseif at(0.93) then
			w.say("Grains", face.middle, 1)
		elseif at(1.4) then
			w.say("Breath", face.middle, 0.9)
		end
		if t < 0.45 then
			sink(w, face, now, t / 0.32, math.clamp((0.45 - t) / 0.08, 0, 1), gaze, turn)
		else
			local eyes = math.min((t - 0.95) / 0.07, 1, 1 - (t - 1.42) * 2.4, (1.64 - t) / 0.06)
			show(w, face, { eyes = 0.85 * math.max(0, eyes), grin = 0, gape = 0, pupil = 1, sleep = 0 }, {})
		end
	end

	local function watch(h: Here, dt: number, quiet: boolean)
		local far, off, clear = regard(h, dt)
		if quiet then
			-- (something real is near, or another fright runs: it does not stir, and is gone as soon as nobody looks)
			if h.out > UNSEEN then
				leave(n:NextNumber(3, 8))
			end
			return
		end
		if h.goes then
			goesBack(h, h.goes, dt)
			return
		end
		local eye = w.eye().Position
		local want = looks()
		local pretends = m.story == 1 and not m.done
		local straight = clear and h.at < 0
		local aside = h.out == 0 and not straight
		if clear and off < edge - EDGE and far < (if now.eyes > 0.15 or now.grin > 0.15 then EYES else EARTH) then
			h.seen += dt
			h.ever = h.ever or h.seen > SEEN
		end

		local to = eye - face.middle
		local goal, yaw = toward(face, eye)

		-- it moves: out of sight at once, at the edge of the eye slowly, before their eyes not at all
		local open = want.eyes
		if pretends then
			local was = h.open
			h.open = if h.out > 0 or h.at > 11 then true elseif h.at < 6 then false else was
			if was and not h.open and now.eyes > 0.5 then
				h.caught += 1
			end
			open = if h.open then want.eyes else 0
		end
		if h.out > 0.12 then
			now = table.clone(want)
			now.eyes, turn = open, goal
		elseif aside then
			now.sleep = step(now.sleep, want.sleep, dt * 0.36)
			local isOut = now.sleep > want.sleep * 0.85
			now.eyes = step(now.eyes, if isOut then open else 0, dt * (if pretends and open == 0 then 13 else 1.3))
			now.pupil = want.pupil
			now.grin = step(now.grin, if isOut then want.grin else 0, dt * 0.8)
			now.gape = step(now.gape, if isOut then want.gape else 0, dt * 0.5)
			if math.abs(goal - turn) > 8 and far < 12 and m.t > grainAt and now.sleep > 0.4 then
				grainAt = m.t + 4
				w.say("Grains", face.middle, 0.9)
			end
			turn = step(turn, goal, dt * 30)
			if isOut and far < 9 and not pretends then
				-- (whoever stands and will not look hears that somebody is there)
				if h.waits < 1.6 and h.waits + dt >= 1.6 then
					w.say("Breath", face.middle, 1)
				end
				h.waits += dt
			end
		elseif pretends and now.eyes > 0 then
			now.eyes = step(now.eyes, 0, dt * 13)
		end
		gaze = gaze:Lerp(pupils(face, eye, yaw - turn), math.min(1, dt * 7))

		-- the one thing it does under their very eyes
		local lids = 1
		if straight and now.eyes > 0.25 and not pretends then
			blinkIn -= dt
			if blinkIn < 0 then
				blinkIn, blink = n:NextNumber(2.4, 5), 0.17
			end
		end
		if blink > 0 then
			blink = math.max(0, blink - dt)
			lids = math.abs(blink / 0.17 * 2 - 1)
		end

		-- do they come to touch it? (Whoever goes by along its wall comes no nearer to the wall.)
		local before = to:Dot(face.out)
		local comes = if h.near > 90 then 0 else (h.near - before) / math.max(dt, 1e-3)
		h.near = before
		local room = before - face.stand
		if to.Magnitude < face.stand + 4 and (straight and comes > 1.5 and room < 3.2 or room < 1.2) then
			h.goes = 0
			return
		end
		if h.out < 0.5 then
			show(w, face, { eyes = now.eyes * lids, grin = now.grin, gape = now.gape, pupil = now.pupil, sleep = now.sleep }, { gaze = gaze, turn = turn })
		end

		-- the little noise it makes when it has just gone out of the picture, so that they look back
		if h.out > 0.2 and h.told ~= m.look and far < 11 then
			if h.ever then
				h.told = m.look
				local name = if m.done or pretends or m.look <= 2 then "Grains" elseif m.look == 3 then "Breath" else "Nails"
				w.say(name, face.middle, 0.9)
			elseif not h.fell and far < 7.5 then
				-- (they went by and have not seen it)
				h.fell = true
				w.say("Crumbs", face.middle, 0.8)
				fall(w, face, 0, 1.6, 5)
			end
		end

		-- whoever looks it in the teeth
		if not m.done and m.t > askAt and far < 12 then
			if m.story == 0 and m.look == #LOOKS and h.straight > STARE and now.grin > 0.95 and ask(Watcher.scream(w, face, "stare")) then
				return
			elseif pretends and h.caught >= 2 and h.straight > 1.7 and far < 9 and ask(Watcher.scream(w, face, "shut")) then
				return
			end
		end

		-- seen, and out of sight: it is another
		if h.seen > SEEN and h.out > UNSEEN and not pretends then
			if m.done then
				if m.look <= 1 then
					m.look, h.seen = 2, 0
				end
			elseif m.t > WAKE[m.look] and (m.look < #LOOKS or m.t > WAKE[#LOOKS]) then
				m.look += 1
				h.seen = 0
				if m.look == HOLE then
					openHole(h)
					return
				end
			end
		end

		-- on, to another wall
		if h.out > 0.6 and (if h.ever then h.out > 7 or far > 23 else m.t - h.since > 26 or far > 80) then
			if m.done then
				m.look = 1
			end
			leave(n:NextNumber(1.5, 6))
		end
	end

	r:during(0, HOUR, function(_, _, dt)
		m.t += dt
		stood = if w.speed() < 1.2 then stood + dt else 0
		if torn and (tornAt - w.eye().Position).Magnitude > 42 then
			heals()
		end
		local g = great
		if g then
			if g.over then
				great, m.done, m.look = nil, true, 1
				here, rest = nil, n:NextNumber(40, 70)
				besideAt = m.t + n:NextNumber(60, 90)
			end
			return
		end
		local quiet = w.quiet()
		local h = here
		if h then
			if h.hole then
				inHole(h, dt, quiet)
			else
				watch(h, dt, quiet)
			end
		elseif not quiet then
			rest -= dt
			if rest <= 0 then
				rest = 0.4
				seek()
			end
		end
		if quiet or great or stood < STAND or m.t < besideAt then
			return
		end
		h = here
		if (not h or h.out > 3) and (m.look < HOLE or m.done) then
			besideAt = m.t + 1.3
			leave(1)
			if comeBeside() then
				besideAt = m.t + n:NextNumber(40, 70)
			end
		end
	end)
	return r
end

return Watcher :: Fright.Module
