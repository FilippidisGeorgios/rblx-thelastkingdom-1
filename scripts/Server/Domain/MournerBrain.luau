--!strict
--[[
	MournerBrain
	The seven women of the Weeping Rows (area 7, docs/plans/designs/weeping-rows.md): what each of them notices, when she stops weeping, whom she
	runs after and what ends it, and how a candle in her window brings her home. No Instances and no services: it is told what is true now
	(`step`) and says what happened; `Trial/Mourner` carries it out in the world.

	THE RULE: "Do not wake them. No light. Crouch."

	HER ATTENTION goes from 0 to 1. A light she sees, quick feet, somebody at her elbow fill it (configs/Rows.Wake); left alone it sinks. At
	`Listen` she is still and turns her head: that silence is the warning. At 1 she gets up, and runs to the one who woke her, for whoever
	carries a light must be he.

	WHAT ENDS IT: a door shut in her face, two seconds without seeing or hearing him, her arms round somebody; and a candle in her own window,
	at any time: she lets go of everything and goes home.

	WHAT SHE DOES (`doing`)
	  weep listen stare   on her seat; `stare`: the window of the boy's house, all of them at once
	  rise run look knock sit       awake, and going down again
	  hold after          her arms round somebody; then she kneels there
	  long                at the open gate: she does not go through it
	  rouse wander home inside      getting up without hurry, to her other seat, or home to her candle
	  show                the first showing (Anne, once)

	Location: ServerScriptService.Server.Domain.MournerBrain (pure; Trial/Mourner, scripts/Tests/Mourner.spec, checks).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PestPlan = require(ReplicatedStorage.Shared.World.PestPlan)

export type Person = {
	id: any,
	at: Vector3,
	speed: number,
	light: boolean, -- an open lantern
	free: boolean, -- somebody who can be taken now
	stood: number, -- so long in one place
}
export type Seat = { x: number, z: number, face: number, pose: string }
export type Event = { kind: string, who: string, at: Vector3?, id: any?, door: string? }
export type Sight = { people: { Person }, shut: { [string]: boolean } }

export type Woman = {
	id: string,
	def: any,
	at: Vector3, -- the ground she is on
	face: Vector3,
	doing: string,
	since: number,
	seat: Seat, -- where she sits, or sat last
	number: number, -- which of her seats that is; 0: none of them
	attention: number,
	held: number, -- nothing sinks before
	dull: number, -- half as sensitive until
	notice: Vector3?, -- where her head is turned
	by: any?, -- who woke her
	last: { at: Vector3, when: number }?, -- where she knew him last
	goal: Vector3?,
	way: { Vector3 },
	looked: number, -- when the way was looked for
	door: string?, -- the one she beats on
	lit: boolean, -- a candle burns in her window
	calm: boolean, -- she takes nobody
	waited: number,
	step: number, -- of the first showing
}

local MournerBrain = {}
MournerBrain.__index = MournerBrain

export type Brain = typeof(setmetatable(
	{} :: {
		H: any,
		plan: PestPlan.Plan,
		women: { Woman },
		byId: { [string]: Woman },
		pace: number,
		random: () -> number,
		doors: { any },
		houses: { [string]: { any } }, -- the doors of each house
		still: number, -- until then nobody notices anything (the film of the toy)
		nextWalk: number,
		shown: boolean,
		events: { Event },
	},
	MournerBrain
))

local function apart(a: Vector3, b: Vector3): number
	local x, z = a.X - b.X, a.Z - b.Z
	return math.sqrt(x * x + z * z)
end

-- the way somebody looks whose seat faces `degrees` (180 north, 0 south, -90 east, 90 west: as in the builders)
local function facing(degrees: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(-math.sin(a), 0, -math.cos(a))
end
local function degreesOf(face: Vector3): number
	return math.deg(math.atan2(-face.X, -face.Z))
end
MournerBrain.facing = facing

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else nil
end

local function turned(from: Vector3, to: Vector3, most: number): Vector3
	local a, b = math.atan2(from.X, from.Z), math.atan2(to.X, to.Z)
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	a += math.clamp(d, -most, most)
	return Vector3.new(math.sin(a), 0, math.cos(a))
end

--==========================================================================
function MournerBrain.new(H: any, random: (() -> number)?): Brain
	local rng = random or math.random
	local self = setmetatable({
		H = H,
		plan = PestPlan.new(H, H.Run.Body),
		women = {},
		byId = {},
		pace = 1,
		random = rng,
		doors = H.Doors,
		houses = {},
		still = -math.huge,
		nextWalk = -1,
		shown = false,
		events = {},
	}, MournerBrain) :: Brain
	for _, d in H.Doors do
		if d.house then
			local list = self.houses[d.house] or {}
			table.insert(list, d)
			self.houses[d.house] = list
		end
	end
	for _, def in H.Women do
		local seat = def.seats[1]
		local w: Woman = {
			id = def.id,
			def = def,
			at = Vector3.new(seat.x, H.Ground, seat.z),
			face = facing(seat.face),
			doing = "weep",
			since = 0,
			seat = seat,
			number = 1,
			attention = 0,
			held = 0,
			dull = 0,
			notice = nil,
			by = nil,
			last = nil,
			goal = nil,
			way = {},
			looked = -1,
			door = nil,
			lit = false,
			calm = false,
			waited = 0,
			step = 0,
		}
		table.insert(self.women, w)
		self.byId[def.id] = w
	end
	return self
end

--==========================================================================
-- Small things
--==========================================================================
local function tell(self: Brain, kind: string, w: Woman, more: { at: Vector3?, id: any?, door: string? }?)
	table.insert(self.events, {
		kind = kind,
		who = w.id,
		at = (more and more.at) or w.at,
		id = more and more.id,
		door = more and more.door,
	})
end

local function begin(w: Woman, doing: string, now: number)
	w.doing, w.since = doing, now
end

-- The ground under (x, z): a house has a floor.
local function floorAt(self: Brain, x: number, z: number): number
	local room = self.plan:roomAt(x, z)
	local r = room and self.H.room(room)
	return if r and r.kind == "house" then self.H.Floor else self.H.Ground
end

-- a shut door is a small ring nobody goes through (her own she opens, on her way home)
local function shutRings(self: Brain, shut: { [string]: boolean }, own: string?): { PestPlan.Ring }
	local rings: { PestPlan.Ring } = {}
	for _, d in self.doors do
		if shut[d.id] and d.house ~= own then
			table.insert(rings, { at = Vector3.new(d.x, 0, d.z), r = 1.6 })
		end
	end
	return rings
end

-- whether the straight line from `a` to `b` goes through a doorway
local function crosses(self: Brain, d: any, a: Vector3, b: Vector3): boolean
	local from, to = if d.along == "x" then a.Z - d.z else a.X - d.x, if d.along == "x" then b.Z - d.z else b.X - d.x
	if from * to > 0 or from == to then
		return false
	end
	local t = from / (from - to)
	local by = if d.along == "x" then a.X + (b.X - a.X) * t - d.x else a.Z + (b.Z - a.Z) * t - d.z
	return math.abs(by) <= self.H.Door.Wide / 2 + 0.3
end

-- does she see that place, through no wall and no shut door?
local function sees(self: Brain, w: Woman, at: Vector3, shut: { [string]: boolean }): boolean
	if not self.plan:sees(w.at.X, w.at.Z, at.X, at.Z) then
		return false
	end
	for _, d in self.doors do
		if shut[d.id] and crosses(self, d, w.at, at) then
			return false
		end
	end
	return true
end

local function personOf(sight: Sight, id: any): Person?
	for _, p in sight.people do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- behind the gate nobody is run after any more
local function through(self: Brain, at: Vector3): boolean
	return at.Z < self.H.Gate.Z
end

-- One step along her way. True: she is there.
local function walk(self: Brain, w: Woman, speed: number, dt: number, turn: number): boolean
	local left = speed * dt
	while left > 0 do
		local to = w.way[1]
		if not to then
			return true
		end
		local x, z = to.X - w.at.X, to.Z - w.at.Z
		local far = math.sqrt(x * x + z * z)
		if far <= left then
			w.at = Vector3.new(to.X, w.at.Y, to.Z)
			left -= far
			table.remove(w.way, 1)
		else
			local dir = Vector3.new(x / far, 0, z / far)
			w.at += dir * left
			w.face = turned(w.face, dir, turn * dt)
			left = 0
		end
	end
	w.at = Vector3.new(w.at.X, floorAt(self, w.at.X, w.at.Z), w.at.Z)
	return #w.way == 0
end

-- Looks for a way to `goal`; nil in `way` leaves her where she is. False: there is none.
local function seek(self: Brain, w: Woman, goal: Vector3, now: number, rings: { PestPlan.Ring }): boolean
	w.looked, w.goal = now, goal
	local to = if self.plan:isFree(goal.X, goal.Z) then goal else self.plan:near(goal.X, goal.Z, 7)
	if not to then
		return false
	end
	local way = self.plan:way(w.at.X, w.at.Z, to.X, to.Z, rings)
	if not way then
		return false
	end
	w.way = way
	return true
end

-- two that run side by side do not run in one another
local function keepApart(self: Brain, w: Woman, dt: number)
	for _, o in self.women do
		if o ~= w and o.doing ~= "inside" and (o.doing == "run" or o.doing == "long" or o.doing == "look") then
			local x, z = w.at.X - o.at.X, w.at.Z - o.at.Z
			local far = math.sqrt(x * x + z * z)
			if far < 2.6 then
				local push = (2.6 - far) * math.min(dt * 5, 1)
				local dx, dz = if far > 0.05 then x / far else 1, if far > 0.05 then z / far else 0
				local nx, nz = w.at.X + dx * push, w.at.Z + dz * push
				if self.plan:isFree(nx, nz) then
					w.at = Vector3.new(nx, w.at.Y, nz)
				end
			end
		end
	end
end

-- Where she is now becomes her seat: against a wall if one is near, else in the road.
local function seatHere(self: Brain, w: Woman, face: Vector3?): Seat
	local best: Vector3?, bestFar = nil, 3.2
	for i = 0, 7 do
		local a = i / 8 * 2 * math.pi
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		for far = 1, bestFar, 0.5 do
			if not self.plan:sees(w.at.X, w.at.Z, w.at.X + dir.X * far, w.at.Z + dir.Z * far) then
				if far < bestFar then
					best, bestFar = dir, far
				end
				break
			end
		end
	end
	if face then
		return { x = w.at.X, z = w.at.Z, face = degreesOf(face), pose = "bowed" }
	elseif best then
		return { x = w.at.X, z = w.at.Z, face = degreesOf(-best), pose = "wall" }
	end
	return { x = w.at.X, z = w.at.Z, face = degreesOf(w.face), pose = "heels" }
end

local function goDown(self: Brain, w: Woman, now: number, face: Vector3?)
	w.seat, w.number = seatHere(self, w, face), 0
	w.way, w.goal, w.by, w.last, w.door, w.notice = {}, nil, nil, nil, nil, nil
	w.attention = 0
	w.dull = now + self.H.Wake.Dull.Seconds
	begin(w, "sit", now)
	tell(self, "sit", w)
end

local function wake(self: Brain, w: Woman, now: number, by: any?)
	w.attention, w.by, w.last = 1, by, nil
	w.way, w.goal = {}, nil
	begin(w, "rise", now)
	tell(self, "wake", w, { id = by })
end

local WEEPS: { [string]: boolean } = { weep = true, listen = true, wander = true }
-- what she brings to an end before she goes home to her candle
local ENDS: { [string]: boolean } = { home = true, hold = true, after = true, show = true }
-- on her feet already: she needs no time to get up
local UPRIGHT: { [string]: boolean } = { run = true, look = true, knock = true, long = true, wander = true }

--==========================================================================
-- What she notices
--==========================================================================
local function notice(self: Brain, w: Woman, now: number, dt: number, sight: Sight)
	local W = self.H.Wake
	local rate, most, at, by = 0, 0, nil :: Vector3?, nil :: any
	if now >= self.still then
		for _, p in sight.people do
			local far = apart(w.at, p.at)
			if not p.free or far > W.Light.Far or math.abs(p.at.Y - w.at.Y) > 9 then
				continue
			end
			local open = sees(self, w, p.at, sight.shut)
			local share = if open then 1 else 0.55 -- a wall lets a sound through, but not so far
			local mine = 0
			if p.light and open then
				mine = 1 / (if far < W.Light.Near then W.Light.NearFill else W.Light.Fill)
			end
			if p.speed >= W.Run.Over and far <= W.Run.Far * share then
				mine = math.max(mine, 1 / W.Run.Fill)
			elseif p.speed >= W.Walk.Over and far <= W.Walk.Far * share then
				mine = math.max(mine, 1 / W.Walk.Fill)
			end
			if open and far <= W.Soft.Far then
				mine = math.max(mine, 1 / W.Soft.Fill)
				if far <= W.Touch then
					mine = math.huge
				end
			end
			if mine > 0 then
				rate += mine
				if mine > most then
					most, at, by = mine, p.at, p.id
				end
			end
		end
	end
	if rate > 0 then
		w.attention = math.min(w.attention + rate * dt * (if now < w.dull and rate < math.huge then W.Dull.Share else 1), 1)
		w.held = now + W.Hold
		w.notice, w.by = at, by
	elseif now > w.held then
		w.attention = math.max(w.attention - W.Fade * dt, 0)
	end
end

-- She weeps, walks weeping, or is still and listens: which of the two it is after what she has noticed.
local function attend(self: Brain, w: Woman, now: number, dt: number, sight: Sight): boolean
	local W = self.H.Wake
	notice(self, w, now, dt, sight)
	if w.attention >= 1 then
		wake(self, w, now, w.by)
		return true
	end
	if w.doing == "listen" then
		if w.attention <= W.Calm then
			w.notice = nil
			-- (somebody who stood up to walk goes on walking)
			begin(w, if #w.way > 0 then "wander" else "weep", now)
			tell(self, "weep", w)
		end
	elseif w.attention >= W.Listen then
		begin(w, "listen", now)
		tell(self, "hush", w)
	end
	return false
end

--==========================================================================
-- Running
--==========================================================================
-- The shut door between her and `at`: the nearest one of that house she can get to.
local function doorTo(self: Brain, w: Woman, at: Vector3, rings: { PestPlan.Ring }): (any?, Vector3?)
	local room = self.plan:roomAt(at.X, at.Z)
	local list: { any } = (room and self.houses[room]) or {}
	local best, bestAt, bestLong = nil, nil, math.huge
	for _, d in list do
		-- the side of it that is not in the house
		local out = if d.along == "x" then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
		local a, b = Vector3.new(d.x, 0, d.z) + out * 2.2, Vector3.new(d.x, 0, d.z) - out * 2.2
		local stand = if self.plan:roomAt(a.X, a.Z) == room then b else a
		local way = self.plan:way(w.at.X, w.at.Z, stand.X, stand.Z, rings)
		if way then
			local long = PestPlan.long(w.at, way)
			if long < bestLong then
				best, bestAt, bestLong = d, stand, long
			end
		end
	end
	return best, bestAt
end

local function run(self: Brain, w: Woman, now: number, dt: number, sight: Sight)
	local R, W = self.H.Run, self.H.Wake
	local p = if w.by ~= nil then personOf(sight, w.by) else nil
	if not p and w.by == nil then
		-- (a bell, or the gate: she runs to whoever is nearest; if all are through already, as far as the gate)
		local least = math.huge
		for _, o in sight.people do
			local far = apart(o.at, w.at) + (if through(self, o.at) then 1000 else 0)
			if o.free and far < least then
				p, least = o, far
			end
		end
		w.by = p and p.id
	end
	if not p or not p.free then
		begin(w, "look", now)
		tell(self, "lost", w)
		return
	end
	if through(self, p.at) then
		-- he is through the gate: she goes as far as it, and no farther
		w.door = nil
		begin(w, "long", now)
		local x = math.clamp(p.at.X, 142, 164)
		if not seek(self, w, Vector3.new(x + (self.random() - 0.5) * 12, 0, self.H.Gate.Z + 1.6), now, shutRings(self, sight.shut)) then
			begin(w, "look", now)
		end
		return
	end

	local far = apart(w.at, p.at)
	local open = far <= R.Sees and sees(self, w, p.at, sight.shut)
	local heard = (p.speed >= W.Run.Over and far <= W.Run.Far) or (p.speed >= W.Walk.Over and far <= W.Walk.Far)
	if open or heard or not w.last then
		w.last = { at = p.at, when = now }
	end
	local last = w.last :: { at: Vector3, when: number }
	if now - last.when > R.Lose then
		begin(w, "look", now)
		tell(self, "lost", w)
		return
	end
	if open and far <= R.Take and math.abs(p.at.Y - w.at.Y) <= R.Reach and not w.calm then
		tell(self, "take", w, { id = p.id, at = p.at })
		return
	end

	-- the way: straight when nothing is between, else looked for anew every so often
	if open and self.plan:isClear(w.at.X, w.at.Z, p.at.X, p.at.Z) then
		w.way, w.goal, w.door = { p.at }, p.at, nil
	elseif now - w.looked >= R.Again or (#w.way == 0 and not w.door) then
		local rings = shutRings(self, sight.shut)
		w.door = nil
		if not seek(self, w, last.at, now, rings) then
			local d, stand = doorTo(self, w, last.at, rings)
			if d and stand then
				seek(self, w, stand, now, rings)
				w.door = d.id
			end
		end
	end
	local there = walk(self, w, R.Speed * self.pace, dt, R.Turn)
	keepApart(self, w, dt)
	if w.door and (there or #w.way == 0) then
		local d = nil
		for _, o in self.doors do
			if o.id == w.door then
				d = o
			end
		end
		if d and sight.shut[d.id] then
			w.face = flat(Vector3.new(d.x, 0, d.z) - Vector3.new(w.at.X, 0, w.at.Z)) or w.face
			begin(w, "knock", now)
			tell(self, "knock", w, { door = d.id, at = Vector3.new(d.x, w.at.Y + 4, d.z) })
		else
			w.door = nil
		end
	end
end

--==========================================================================
-- Home
--==========================================================================
local function homeward(self: Brain, w: Woman, now: number, dt: number, sight: Sight)
	local C = self.H.Candle
	-- somebody stands in her way: she waits for him a little, and then goes on
	for _, p in sight.people do
		local to = flat(p.at - w.at)
		if apart(p.at, w.at) < 2.2 and to and to:Dot(w.face) > 0.6 and w.waited < C.Wait then
			w.waited += dt
			return
		end
	end
	if #w.way == 0 or now - w.looked > 1.5 then
		local chair = self.H.chair(w.def.house)
		seek(self, w, chair, now, shutRings(self, sight.shut, w.def.house))
	end
	-- her own doors she opens as she comes to them, and shuts behind her
	local mine: { any } = self.houses[w.def.house] or {}
	for _, d in mine do
		local at = Vector3.new(d.x, 0, d.z)
		local far = apart(at, w.at)
		if sight.shut[d.id] and far < 3.6 and #w.way > 0 then
			-- (as far as the corner after the next one: a corner may lie in the doorway itself)
			local from, on = w.at, false
			for i = 1, math.min(#w.way, 2) do
				on = on or crosses(self, d, from, w.way[i])
				from = w.way[i]
			end
			if on then
				tell(self, "open", w, { door = d.id })
				return
			end
		end
	end
	local there = walk(self, w, C.Speed, dt, 5)
	if there then
		local chair, look = self.H.chair(w.def.house)
		w.at = chair
		w.face = facing(look)
		w.seat = { x = chair.X, z = chair.Z, face = look, pose = "table" }
		w.number, w.attention, w.notice, w.calm = 0, 0, nil, true
		begin(w, "inside", now)
		for _, d in mine do
			if not sight.shut[d.id] then
				tell(self, "shut", w, { door = d.id })
			end
		end
		tell(self, "in", w)
	end
end

--==========================================================================
-- The first showing (configs/Rows.Show): once, before anybody has gone by her
--==========================================================================
local function show(self: Brain, w: Woman, now: number, dt: number, sight: Sight)
	local S = self.H.Show
	local t = now - w.since
	local window = self.H.window(w.def.house)
	local out = self.H.out(window.out)
	local sill = Vector3.new(window.x, 0, window.z)
	if w.step == 0 then
		w.step = 1
		w.notice = Vector3.new(window.x, self.H.Floor + 5, window.z)
		tell(self, "shutter", w, { at = w.notice })
	elseif w.step == 1 and t >= S.Rise - 0.8 then
		w.step = 2
		tell(self, "wake", w)
	elseif w.step == 2 and t >= S.Run then
		w.step = 3
		seek(self, w, sill + out * 2.4, now, shutRings(self, sight.shut))
	elseif w.step == 3 then
		if walk(self, w, S.Speed, dt, 12) then
			w.step = 4
			w.waited = now
			w.face = -out
			tell(self, "there", w)
		end
	elseif w.step == 4 and now - w.waited >= S.Out then
		w.step = 5
		tell(self, "blown", w, { at = w.notice })
	elseif w.step == 5 and now - w.waited >= S.Stand then
		w.step = 6
		w.waited = 0
		w.notice = nil
		w.seat, w.number = w.def.seats[2], 2
		begin(w, "sit", now)
		tell(self, "sit", w)
	end
end

--==========================================================================
-- She gets up and walks to her other seat; or somebody only stands there, and she comes and sits down by him
--==========================================================================
local function sendOne(self: Brain, now: number, sight: Sight)
	local H = self.H
	local A = H.Wander
	if self.nextWalk < 0 then
		self.nextWalk = now + A.From + (A.To - A.From) * self.random()
	end
	local stander: Person? = nil
	for _, p in sight.people do
		if p.free and p.stood > 25 and not through(self, p.at) then
			stander = p
		end
	end
	if now < self.nextWalk and not (stander and now > self.nextWalk - A.From * 0.6) then
		return
	end
	local free: { Woman } = {}
	for _, w in self.women do
		if w.doing == "wander" or w.doing == "rouse" then
			return -- (one at a time)
		end
		if w.doing == "weep" and not w.lit and w.attention <= 0 and now - w.since > 12 and (w.id ~= H.First.house or self.shown) then
			table.insert(free, w)
		end
	end
	self.nextWalk = now + A.From + (A.To - A.From) * self.random()
	if #free == 0 then
		return
	end
	local rings = shutRings(self, sight.shut)
	local chosen: Woman?, seat: Seat?, number = nil, nil, 0
	if stander then
		-- the nearest of them, to a place a few steps from him; before the door, if he is in a house
		local least = 90
		for _, w in free do
			local far = apart(w.at, stander.at)
			if far < least and far > 9 then
				chosen, least = w, far
			end
		end
		if chosen then
			local way: { Vector3 } = self.plan:way(chosen.at.X, chosen.at.Z, stander.at.X, stander.at.Z, rings) or {}
			local from = chosen.at
			local by: Vector3? = nil
			for _, corner in way do
				-- the first place on the way that is six studs from him
				local long = apart(from, corner)
				for s = 0, long, 1 do
					local at = from:Lerp(Vector3.new(corner.X, from.Y, corner.Z), s / math.max(long, 0.1))
					if not by and apart(at, stander.at) <= 6.2 and self.plan:isFree(at.X, at.Z) then
						by = at
					end
				end
				from = Vector3.new(corner.X, from.Y, corner.Z)
			end
			if by then
				seat = { x = by.X, z = by.Z, face = degreesOf(flat(by - stander.at) or Vector3.zAxis), pose = "heels" }
			else
				chosen = nil
			end
		end
	end
	if not chosen then
		local w = free[math.clamp(math.ceil(self.random() * #free), 1, #free)]
		number = if w.number == 1 then 2 else 1
		seat = w.def.seats[number]
		if not seat then
			return
		end
		chosen = w
	end
	local w, s = chosen :: Woman, seat :: Seat
	-- (she sits down where nobody else sits)
	for _, o in self.women do
		if o ~= w and apart(o.at, Vector3.new(s.x, 0, s.z)) < 5 then
			return
		end
	end
	if not seek(self, w, Vector3.new(s.x, 0, s.z), now, rings) then
		return
	end
	w.seat, w.number = s, number
	begin(w, "rouse", now)
	tell(self, "walk", w)
end

--==========================================================================
-- One step
--==========================================================================
--[[
	`sight`: who is where and what they do, and which doors are shut. Returns what happened, in the order it did:
	  hush weep          she has stopped weeping; she weeps again
	  wake lost          she gets up; she has lost him
	  take (id)          she touches him: if he can be taken, say so with `took`
	  knock (door)       she beats on it
	  sit walk           she goes down; she gets up to go to her other seat
	  open shut (door)   her own door, on her way home
	  in                 she sits at her table
	  shutter there blown        the first showing
	  gate               she stands in the open gate
]]
function MournerBrain.step(self: Brain, now: number, dt: number, sight: Sight): { Event }
	self.events = {}
	local H = self.H
	local R, A, C = H.Run, H.Wander, H.Candle
	for _, w in self.women do
		local doing: string, t: number = w.doing, now - w.since
		if doing == "inside" then
			continue
		elseif w.lit and not ENDS[doing] and not (doing == "rouse" and w.goal == nil) then
			-- her candle burns: whatever she was doing, she lets go of it
			w.way, w.goal, w.by, w.last, w.door, w.notice, w.attention = {}, nil, nil, nil, nil, nil, 0
			w.waited = 0
			begin(w, if UPRIGHT[doing] then "home" else "rouse", now)
			tell(self, "homeward", w)
		elseif doing == "weep" or doing == "listen" then
			attend(self, w, now, dt, sight)
		elseif doing == "stare" then
			if t >= H.HomeStill then
				w.notice = nil
				begin(w, "weep", now)
				tell(self, "weep", w)
			end
		elseif doing == "rise" then
			if w.by ~= nil then
				local p = personOf(sight, w.by)
				local to = p and flat(p.at - w.at)
				if p and to then
					w.notice = p.at
					w.face = turned(w.face, to, 6 * dt)
				end
			end
			if t >= R.Rise then
				begin(w, "run", now)
				tell(self, "run", w, { id = w.by })
			end
		elseif doing == "run" then
			run(self, w, now, dt, sight)
		elseif doing == "look" then
			-- she stands and looks about her: whoever moves near her now is seen at once
			for _, p in sight.people do
				if p.free and now >= self.still and not w.calm and sees(self, w, p.at, sight.shut) then
					local far = apart(p.at, w.at)
					if far < 7 or (p.light and far < H.Wake.Light.Far) or (p.speed >= H.Wake.Walk.Over and far < 16) then
						w.by, w.last, w.way = p.id, nil, {}
						begin(w, "run", now)
						tell(self, "run", w, { id = p.id })
						break
					end
				end
			end
			if w.doing == "look" and t >= R.Look then
				goDown(self, w, now)
			end
		elseif doing == "knock" then
			if w.door and not sight.shut[w.door] then
				w.door, w.last, w.way = nil, nil, {}
				begin(w, "run", now)
				tell(self, "run", w, { id = w.by })
			elseif t >= R.Knock then
				goDown(self, w, now, w.face)
			end
		elseif doing == "long" then
			if #w.way > 0 then
				walk(self, w, R.Speed * self.pace, dt, R.Turn)
				keepApart(self, w, dt)
				if #w.way == 0 then
					w.since = now
					tell(self, "gate", w)
				end
			else
				w.face = turned(w.face, Vector3.new(0, 0, -1), 4 * dt)
				-- somebody who is still on this side
				for _, p in sight.people do
					if p.free and not through(self, p.at) and apart(p.at, w.at) < 14 and sees(self, w, p.at, sight.shut) then
						w.by, w.last = p.id, nil
						begin(w, "run", now)
						tell(self, "run", w, { id = p.id })
						break
					end
				end
				if w.doing == "long" and t >= H.Gate.Longing then
					goDown(self, w, now)
				end
			end
		elseif doing == "hold" then
			if t >= R.Hold then
				w.seat, w.number = { x = w.at.X, z = w.at.Z, face = degreesOf(w.face), pose = "bowed" }, 0
				begin(w, "after", now)
				tell(self, "after", w)
			end
		elseif doing == "after" then
			if t >= R.After then
				w.dull = now + H.Wake.Dull.Seconds
				w.by, w.last, w.attention = nil, nil, 0
				begin(w, "weep", now)
				tell(self, "weep", w)
			end
		elseif doing == "sit" then
			w.face = turned(w.face, facing(w.seat.face), 4 * dt)
			local to = Vector3.new(w.seat.x, w.at.Y, w.seat.z)
			w.at = w.at:Lerp(to, math.min(dt * 5, 1))
			if t >= R.Sit then
				w.at, w.face = to, facing(w.seat.face)
				begin(w, "weep", now)
				tell(self, "weep", w)
				if w.id == H.First.house and w.step == 6 then
					w.step = 7
					self.shown = true
				end
			end
		elseif doing == "rouse" then
			if t >= (if w.lit then C.Rise else A.Rise) then
				begin(w, if w.lit then "home" else "wander", now)
			end
		elseif doing == "wander" then
			if not attend(self, w, now, dt, sight) and w.doing == "wander" then
				if walk(self, w, A.Speed, dt, 3.5) then
					w.way, w.goal = {}, nil
					begin(w, "sit", now)
					tell(self, "sit", w)
				end
			end
		elseif doing == "home" then
			homeward(self, w, now, dt, sight)
		elseif doing == "show" then
			show(self, w, now, dt, sight)
		end
	end
	if now >= self.still then
		sendOne(self, now, sight)
	end
	return self.events
end

--==========================================================================
-- What is done to them
--==========================================================================
-- A sound at a place: `kind` is Blow, Shut or Slam (configs/Rows.Wake).
function MournerBrain.noise(self: Brain, now: number, at: Vector3, kind: string, by: any?)
	local N = self.H.Wake[kind]
	if not N or now < self.still then
		return
	end
	for _, w in self.women do
		if WEEPS[w.doing] and not w.lit then
			local far = apart(w.at, at)
			local open = self.plan:sees(w.at.X, w.at.Z, at.X, at.Z)
			if far <= N.Far * (if open then 1 else 0.7) then
				w.attention = math.min(w.attention + N.Add * (if now < w.dull then self.H.Wake.Dull.Share else 1), 1)
				w.held = now + self.H.Wake.Hold
				w.notice, w.by = at, by
			end
		end
	end
end

-- A bell, or the gate: whoever still sits outside gets up. Returns how many.
function MournerBrain.wakeAll(self: Brain, now: number): number
	local n = 0
	for _, w in self.women do
		if not w.lit and w.doing ~= "inside" and w.doing ~= "show" and w.doing ~= "hold" and w.doing ~= "after" and not (w.doing == "rise" or w.doing == "run") then
			w.calm = false
			wake(self, w, now, nil)
			n += 1
		end
	end
	return n
end

-- A candle burns in the window of `house`. False: it is nobody's, or she is home already.
function MournerBrain.light(self: Brain, house: string): boolean
	for _, w in self.women do
		if w.def.house == house and not w.lit then
			w.lit, w.calm = true, true
			return true
		end
	end
	return false
end

-- The window of the boy's house: all of them are still, and turn their heads to it.
function MournerBrain.stare(self: Brain, now: number, at: Vector3)
	for _, w in self.women do
		if WEEPS[w.doing] and not w.lit then
			w.notice, w.attention, w.way = at, 0, {}
			if w.doing == "wander" then
				w.seat, w.number = seatHere(self, w), 0
			end
			begin(w, "stare", now)
			tell(self, "hush", w)
		end
	end
end

-- She has her arms round him.
function MournerBrain.took(self: Brain, now: number, who: string, at: Vector3, face: Vector3)
	local w = self.byId[who]
	if w then
		w.at = Vector3.new(at.X, floorAt(self, at.X, at.Z), at.Z)
		w.face = flat(face) or w.face
		w.way, w.goal, w.door, w.notice = {}, nil, nil, nil
		begin(w, "hold", now)
	end
end

-- For `seconds` nobody notices anything, and whoever was running stands still and goes down (the film of the toy).
function MournerBrain.hush(self: Brain, now: number, seconds: number)
	self.still = now + seconds
	for _, w in self.women do
		if w.doing == "run" or w.doing == "rise" or w.doing == "knock" or w.doing == "look" then
			goDown(self, w, now)
		end
	end
end

-- The first showing begins. False: it was shown already.
function MournerBrain.show(self: Brain, now: number): boolean
	local w = self.byId[self.H.First.house]
	if not w or w.step > 0 or w.lit or w.doing == "show" then
		return false
	end
	begin(w, "show", now)
	return true
end

-- How many of them are home.
function MournerBrain.home(self: Brain): number
	local n = 0
	for _, w in self.women do
		n += if w.lit then 1 else 0
	end
	return n
end

-- Whether one of them is after somebody, or on her feet.
function MournerBrain.awake(self: Brain): number
	local n = 0
	for _, w in self.women do
		n += if w.doing == "rise" or w.doing == "run" or w.doing == "look" or w.doing == "knock" then 1 else 0
	end
	return n
end

-- What the screens are to draw her doing (the first showing is made of the same movements as all the rest).
local SHOWN = { "listen", "rise", "run", "stand", "stand", "sit" }
function MournerBrain.drawn(w: Woman): string
	return if w.doing == "show" then SHOWN[w.step] or "weep" else w.doing
end

return MournerBrain
