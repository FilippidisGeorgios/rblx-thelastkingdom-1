--!strict
--[[
	Frights.Crowns (2026-12-30)
	THE TREES HE PASSES. He who hunts in the King's Wood walks only while nobody looks at him, so nobody ever sees him walk. But he is
	eight studs tall, and the trees stand close. Where he comes past one it gives way: a branch cracks, and its crown goes to and fro,
	black against the night sky, where nothing else moves. Then the next one. A row of crowns comes toward them, and stops.

	    0.0 s   he comes past a trunk, twenty to eighty studs from them: a crack from there, and the tree leans aside
	    0.3     it has gone over two or three degrees, across their picture, and swings back
	    1.0     (at the soonest) the next tree, wherever he is by then
	    2.0     the first one still goes: who turns round at the crack sees which it was, and whither the row runs
	    4.4     it stands as it stood
	    After five trees the wood keeps still for twenty seconds, whatever he does.

	IT IS ALWAYS TRUE. No tree moves where he is not. Farther off than he can be seen (42 studs) no look stops him, so there the row
	comes on before their eyes; nearer it is heard, behind them. The trees are the same for everybody: one can call to a friend whom he
	is after.

	HOW IT ENDS
	  they look at him      no further tree. The last one comes to rest over the spot, and under it he stands
	  he has hold of one    (from the second row on, once in a row) they look, and all is quiet; then a long creak, and the tree
	                        beside him bends, slowly, and stays bent as long as they look. They look away, and it springs back: a
	                        crack behind them, for now he comes
	  he comes nearer       than twenty studs, and no tree tells of him any more
	  he is elsewhere       (gone away, put behind somebody, he has had somebody): the trees come to rest

	LATER ROWS. Every other one is silent as long as he is far: who knows of it looks up. AFTER THE THIRD FIRE, on the way out, the trees
	go half as far again, and the wood keeps still no longer than four seconds.

	With less motion nothing sways: the tree bows once, slowly, and comes up again.

	A thread: it lasts as long as they are in the wood. Only what is seen of a tree is moved, on this screen; its true trunk
	(`Trunk`, unseen) stays where it is.

	Location: ReplicatedStorage.Shared.Fear.Frights.Crowns
]]

local Fear = script.Parent.Parent
local Config = require(Fear.Parent.Config)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Crowns = {}

local NEAR, FAR = 20, 80 -- studs from them to him
local REACH = 11 -- studs from him to a trunk that he comes past ...
local AHEAD, PASSED = 3, 6 -- ... and he is level with it: it is no farther before him, or behind him, than this
local LIT = 14 -- a tree nearer to them than this stands in their lantern's light: it keeps still
local UNSEEN: number = Config.get("Forest").Huntsman.See.Reach -- 42: farther off he cannot be seen, nor held
local SOONEST = 1 -- seconds from one tree to the next
local ROW, REST, REST_OUT = 5, 20, 4 -- so many trees, then so many seconds none; and after the third fire
local PAUSE = 8 -- seconds without a tree: the next one begins a new row

local LEAN = math.rad(2.6) -- so far goes a tree of HIGH studs; a lower or thinner one goes farther
local STRONG = { 1, 1.1, 1.25, 1.6 } -- times this, while 0, 1, 2, 3 fires burn
local BENT = 1.25 -- and times this while he has hold of it
local HIGH = 38 -- studs: a tree of the middle size
local BEAT = 6.4 -- how quickly that one swings (radians a second); a higher one is slower
local SLACK, SLACK_CALM = 0.85, 6 -- how soon that dies away (1: to a third in a second)
local BENDS = 0.035 -- radians a second: a tree that is bent by a hand
local SWAYS = 4.4 -- seconds until it stands as it stood
local TWIST = 0.6 -- it turns a little about itself as it swings
local HOLDS = 1.2 -- seconds he has been looked at before the creak

local LOOK_EVERY = 0.1 -- seconds between two looks where he is
local JUMP = 8 -- studs between two looks: he did not walk that

type Tree = { model: Instance, foot: Vector3, long: number, thick: number, leaves: boolean } -- (long, thick: of its trunk)
type Sway = {
	tree: Tree,
	parts: { BasePart },
	was: { CFrame }, -- exactly as they stood
	from: { CFrame }, -- the same, seen from the foot of the tree
	foot: CFrame, -- it faces away from whoever looks: to lean is to go to the left or right of their picture
	lean: number, -- how far one of its size goes
	side: number, -- 1: to the right
	x: number, -- how far it leans (radians, + to the right)
	v: number,
	pull: number, -- how far something bends it just now, and shall
	want: number,
	beat: number,
	since: number, -- seconds since it was last pushed
}

local function level(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function put(s: Sway)
	local now = s.foot * CFrame.Angles(0, s.v / s.beat * TWIST, -s.x)
	for i, p in s.parts do
		p.CFrame = now * s.from[i]
	end
end

local function putBack(s: Sway)
	for i, p in s.parts do
		p.CFrame = s.was[i]
	end
end

function Crowns.begin(w: Fright.World): Reel.Reel?
	local r = Reel.new()
	local t = 0
	local trees: { Tree } = {}
	local listed = -math.huge
	local sways: { Sway } = {}
	r:always(function()
		for _, s in sways do
			putBack(s)
		end
		table.clear(sways)
	end)

	-- him
	local looked = 0
	local path: { Vector3 } = {} -- where he was at the last looks
	local stood = 0 -- how long he has been held
	-- the rows
	local recent: { Instance } = {} -- the trees he has just passed
	local held: Sway? = nil -- the one he has hold of
	local heldIn = 0 -- in which row that was
	local last, restTill = -math.huge, -math.huge
	local count = 0
	local rows = math.min(w.seen, 2) -- (whoever has been here before knows it)

	--======================================================================
	-- THE TREES
	--======================================================================
	-- (some may not have been sent to this screen yet, so they are counted anew now and then)
	local function list()
		listed = t
		table.clear(trees)
		local folder = w.find("MeshTrees")
		local all: { Instance } = if folder then folder:GetChildren() else {}
		for _, m in all do
			local trunk = m:FindFirstChild("Trunk")
			if trunk and trunk:IsA("BasePart") then
				local long = trunk.Size.X -- (a cylinder that stands: its length is its X)
				local family = m:GetAttribute("Family")
				table.insert(trees, {
					model = m,
					foot = trunk.Position - Vector3.new(0, long / 2, 0),
					long = long,
					thick = trunk.Size.Y,
					leaves = family == "Fir" or family == "Oak",
				})
			end
		end
	end
	-- The one nearest to him; while he walks (`way`) only one that he is level with and has not just passed.
	local function nearest(at: Vector3, way: Vector3?): Tree?
		if t - listed > 5 then
			list()
		end
		local eye = w.eye().Position
		local best, least = nil :: Tree?, REACH
		for _, one in trees do
			local to = level(one.foot - at)
			if to.Magnitude < least then
				local on = if way then to:Dot(way) else 0
				local next = on < AHEAD and on > -PASSED and not (way and table.find(recent, one.model))
				if next and level(one.foot - eye).Magnitude > LIT then
					best, least = one, to.Magnitude
				end
			end
		end
		return best
	end
	-- What of it is seen, ready to be moved. nil: nothing of it is there. (Its attribute `Height` is not its height: that is measured.)
	local function swayOf(one: Tree): Sway?
		for _, s in sways do
			if s.tree.model == one.model then
				return s
			end
		end
		local foot = CFrame.lookAt(one.foot, one.foot + level(one.foot - w.eye().Position))
		local s: Sway = { tree = one, parts = {}, was = {}, from = {}, foot = foot, lean = 0, side = 1, x = 0, v = 0, pull = 0, want = 0, beat = 0, since = 0 }
		local high = one.long
		for _, p in one.model:GetChildren() do
			if p:IsA("BasePart") and p.Name ~= "Trunk" then
				local at, size = p.CFrame, p.Size
				table.insert(s.parts, p)
				table.insert(s.was, at)
				table.insert(s.from, foot:ToObjectSpace(at))
				local half = (math.abs(at.RightVector.Y) * size.X + math.abs(at.UpVector.Y) * size.Y + math.abs(at.LookVector.Y) * size.Z) / 2
				high = math.max(high, at.Y + half - one.foot.Y)
			end
		end
		if #s.parts == 0 then
			return nil
		end
		local small = math.sqrt(HIGH / high)
		s.lean = LEAN * math.clamp(small, 0.8, 1.35) * math.clamp(1.9 / one.thick, 0.7, 1.1)
		s.beat = BEAT * small
		table.insert(sways, s)
		return s
	end
	-- One picture on. True: it stands again.
	local function swing(s: Sway, dt: number): boolean
		s.since += dt
		if w.calm and s ~= held and s.since > SWAYS * 0.4 then
			s.want = 0
		end
		s.pull += math.clamp(s.want - s.pull, -BENDS * dt, BENDS * dt)
		local steps = math.ceil(dt / 0.02)
		local h = dt / steps
		for _ = 1, steps do
			s.v += ((s.pull - s.x) * s.beat * s.beat - 2 * (if w.calm then SLACK_CALM else SLACK) * s.v) * h
			s.x += s.v * h
		end
		if s ~= held and s.since > SWAYS then
			putBack(s)
			return true
		end
		put(s)
		return false
	end
	-- Where it is heard from: the true direction, half the way (from forty studs off the night would swallow it).
	local function between(one: Tree, up: number): Vector3
		return w.eye().Position:Lerp(one.foot + Vector3.new(0, up, 0), 0.5)
	end
	-- A branch of it breaks, and then something small.
	local function crack(one: Tree)
		local at = between(one, one.long * 0.9)
		local far = level(one.foot - w.eye().Position).Magnitude
		w.say("Branch", at, math.clamp(0.6 + far / 75, 0.8, 1.3), if one.thick > 2 then 0.85 else 1)
		r:at(t + 0.16, function()
			w.say(if one.leaves then "Leaves" else "Twig", at, 0.9)
		end)
	end

	--======================================================================
	-- HE PASSES ONE
	--======================================================================
	-- It goes on ahead of him, and away from the side on which he is: as much of that as goes across their picture.
	local function aside(s: Sway, at: Vector3, way: Vector3)
		local to = level(s.tree.foot - at)
		local push = way + (if to.Magnitude > 0.1 then to.Unit else Vector3.zero)
		s.side = if push:Dot(s.foot.RightVector) < 0 then -1 else 1
	end
	local function remember(one: Tree)
		table.insert(recent, 1, one.model)
		recent[4] = nil
	end
	local function pass(one: Tree, at: Vector3, way: Vector3, far: number)
		local s = swayOf(one)
		if not s then
			return
		end
		local fires = w.facts.fires or 0
		local out = fires >= #STRONG - 1
		if count == 0 or t - last > PAUSE then
			count = 0
			rows += 1
		end
		count += 1
		last = t
		if count >= ROW then
			count = 0
			restTill = t + (if out then REST_OUT else REST)
		end
		remember(one)

		aside(s, at, way)
		local lean = s.lean * STRONG[math.clamp(fires, 0, #STRONG - 1) + 1]
		s.since = 0
		if w.calm then
			s.want = s.side * lean * 0.7
		else
			s.v += s.side * lean * s.beat * 1.22 -- (it loses a fifth on its way to the farthest point)
		end
		if far < UNSEEN or out or rows <= 2 or rows % 2 == 0 then
			crack(one)
		end
	end
	-- He holds the one he stands by, bent; and lets go.
	local function hold(at: Vector3)
		local one = nearest(at)
		local s = if one then swayOf(one) else nil
		if not s then
			return
		end
		remember(s.tree)
		aside(s, at, Vector3.zero)
		held, heldIn = s, rows
		s.want = s.side * s.lean * BENT
		w.say("Creak", between(s.tree, 7))
	end
	local function letGo(springs: boolean)
		local s = held
		if not s then
			return
		end
		held = nil
		s.want, s.since = 0, 0
		if springs then
			s.pull = if w.calm then s.pull else 0
			last = t
			crack(s.tree)
		end
	end

	-- He is not where he was: he did not walk there, and what he held is free.
	local function elsewhere()
		table.clear(path)
		table.clear(recent)
		stood = 0
		letGo(false)
	end

	r:during(0, math.huge, function(_, now, dt)
		t = now
		for i = #sways, 1, -1 do
			if swing(sways[i], dt) then
				table.remove(sways, i)
			end
		end
		looked += dt
		if looked < LOOK_EVERY then
			return
		end
		looked = 0

		local him = w.hunting()
		local at = w.hunter()
		if not him or not at then
			elsewhere()
			return
		end
		local before = path[#path]
		if before and level(at - before).Magnitude > JUMP then
			elsewhere()
		end
		table.insert(path, at)
		if #path > 4 then
			table.remove(path, 1)
		end
		local frozen = him:GetAttribute("Frozen") == true
		local move = him:GetAttribute("Move")
		local way = level(at - path[1])
		local walks = not frozen and type(move) == "number" and move > 0 and #path == 4 and way.Magnitude > 1.2
		local far = level(at - w.feet()).Magnitude

		stood = if frozen then stood + LOOK_EVERY else 0
		if held then
			if not frozen then
				letGo(true)
			end
		elseif stood > HOLDS and rows >= 2 and heldIn ~= rows and t - last < PAUSE and far >= NEAR then
			hold(at)
		elseif walks and far >= NEAR and far <= FAR and t - last >= SOONEST and t >= restTill then
			local one = nearest(at, way.Unit)
			if one then
				pass(one, at, way.Unit, far)
			end
		end
	end)
	return r
end

return Crowns :: Fright.Module
