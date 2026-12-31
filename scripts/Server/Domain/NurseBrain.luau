--!strict
--[[
	NurseBrain
	What the Nurse of the Pest House DECIDES and where that takes her (docs/systems/PestHouse.md), as plain rules. It moves no body and
	asks no service: the world (Server/World/Trial/Nurse) tells it who is in the house, who holds a burning torch and where every ring of
	light is, and puts the body where it says. The numbers are `configs/PestHouse`, the walls are `Shared/World/PestPlan`.

	THE RULE: SHE FEARS FIRE. She is never in a ring of light and never goes through one. A light that comes to her drives her back, by the
	way that leads into the dark; where there is none, or where it comes quicker than she can go, she shrieks and is not there any more.

	THE FIRES THEY LIGHT BURN FOR GOOD, and each of them stands in a way through the house: behind it is another side (PestPlan.sides).
	When nobody is left on hers, she goes as soon as nobody sees it, and comes up on theirs. (A friend's torch is no such light: who stands
	behind it is safe as long as it is there.)

	STATES
	  Wait    the corridor has not begun: she is not there.
	  Scene   the corridor: she stands between the last candle that burns and the dark, comes with it, stops twenty from the torch; a step of
	          theirs forward is a step of hers back. That is `gesture`: nobody is taken before it was made.
	  Leave   she turns the corner, and is gone.
	  Far     everybody has kept his fire: from one dark place to another, never nearer than `Keep`.
	  Edge    she goes to the edge of somebody's ring and stands there, looking at them; then she is away for a while.
	  Come    somebody has been without a ring for `Dark` seconds: she comes for that one, quicker and quicker.
	  Run     the wind has every flame: she is behind the last of them, and nearer the nearer he is to the star; whoever stands still is hers.
	  Gone    not there: after a catch, after she was burnt, after a fever fire caught.

	`step` returns what happened in it: stopped, gesture, corner, stand, take (id), burnt (at), back.

	Place: both places (pure; Server/Domain).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PestPlan = require(ReplicatedStorage.Shared.World.PestPlan)

local NurseBrain = {}
NurseBrain.__index = NurseBrain

export type Ring = { at: Vector3, r: number }
export type Person = { id: any, at: Vector3, look: Vector3, lit: boolean } -- lit: a burning torch in his hand
export type Sight = {
	people: { Person }, -- the living, in the house or before it
	rings: { Ring }, -- every ring of light there is
	fires: { Ring }?, -- those of them that stay where they are: the fever fires that burn now
	next: Vector3?, -- the fever fire they have to go to next
	front: number?, -- the corridor: x of the last candle that went out
}
export type Event = { kind: string, id: any?, at: Vector3? }

local REPLAN = 0.4 -- seconds a way is kept
local TURN = 4.6 -- radians a second she turns

export type Brain = typeof(setmetatable(
	{} :: {
		house: any,
		cfg: any,
		plan: any, -- where she can go now
		all: any, -- and from the gust on
		random: () -> number,
		pace: number,
		state: string,
		at: Vector3,
		face: Vector3,
		here: boolean,
		speed: number, -- how fast she went in the last step
		gesture: boolean,
		over: boolean,
		till: number,
		goal: Vector3?,
		path: { Vector3 }?,
		planned: number,
		target: any,
		dark: { [any]: number },
		fires: { Ring }, -- the fever fires that the house is cut by
		sides: { number }?, -- the sides they have cut the house in (nil: none burns)
		among: { [number]: boolean }, -- on which of them somebody is, in this step
		hers: number, -- on which she is (0: all the same)
		alone: boolean, -- and nobody is on hers
		barred: number, -- until then she has found no way to him who has no fire
		lost: number, -- for so long she has found no way to anywhere
		rest: number, -- until then she stands where she came up
		backed: boolean, -- she has gone back from a light in this step already
		thrown: number, -- until then a flame that was lit over her throws her back and does not burn her
		-- Edge
		standing: boolean,
		chosenAt: Vector3?,
		chosen: number,
		tries: number,
		-- Far
		hurry: number, -- until then she goes quickly, looking back at them
		-- Come
		came: number,
		-- Scene
		gap: number,
		slip: number, -- her pace along the corridor (-: back)
		leadWas: number?,
		leadPace: number,
		most: number?, -- how far in the foremost torch has been
		from: number?, -- where she was when she stopped before it
		still: number,
		made: number,
		-- Run
		star: Vector3,
		toStar: { number }, -- how far it is to the star from everywhere (PestPlan.field)
		began: number,
		whole: number,
		dawdled: number,
		leftWas: { [any]: number },
	},
	NurseBrain
))

--[[
	THE DARK COMES WITH HER: by this rule the candles of the corridor go out, the farthest pair first, then one after the other towards
	whoever carries fire. It stops before the ring of his torch: what burns in there burns on.
	`step(now, lead)`: `lead` is x of the foremost burning torch in the corridor (nil: there is none); it returns the number of the pair that
	goes out now, or nil. `front` is x of the last one that went out: `Sight.front`.
]]
export type Dusk = { pair: number, due: number, front: number?, step: (Dusk, number, number?) -> number? }

function NurseBrain.dusk(house: any): Dusk
	local C = house.Corridor
	local dusk: Dusk = {
		pair = #house.Pairs + 1,
		due = -math.huge,
		front = nil,
		step = function(self: Dusk, now: number, lead: number?): number?
			if self.pair <= 1 or now < self.due then
				return nil
			end
			local to = house.Pairs[self.pair - 1]
			if self.front and lead and to >= lead - house.Torch.Ring then
				return nil
			end
			self.pair -= 1
			-- (the very first is alone for a moment: they must see it)
			self.due = now + (if self.front then C.Every else C.First)
			self.front = to
			return self.pair
		end,
	}
	return dusk
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function apart(a: Vector3, b: Vector3): number
	local x, z = a.X - b.X, a.Z - b.Z
	return math.sqrt(x * x + z * z)
end

local function turned(v: Vector3, degrees: number): Vector3
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(v.X * c + v.Z * s, 0, v.Z * c - v.X * s)
end

--[[
	`house`: configs/PestHouse. `random`: 0..1. `pace`: how much quicker she is in this run (Shared/Scaling.hunterPace).
]]
function NurseBrain.new(house: any, random: () -> number, pace: number?): Brain
	local cfg = house.Nurse
	local before: { [string]: boolean } = { wash = true }
	for id in house.Gust.Shut do
		before[id] = true
	end
	local all = PestPlan.new(house, cfg.Radius, { shut = { wash = true } })
	local star = house.Fires[#house.Fires].at
	for _, c in house.Candles do
		if c.id == house.Gust.Star then
			star = c.at
		end
	end
	return setmetatable({
		house = house,
		cfg = cfg,
		-- (the rooms behind the shut door are not there for her either, until the wind has opened it)
		plan = PestPlan.new(house, cfg.Radius, { shut = before }),
		all = all,
		random = random,
		pace = pace or 1,
		state = "Wait",
		at = house.Corridor.Corner,
		face = Vector3.xAxis,
		here = false,
		speed = 0,
		gesture = false,
		over = false,
		till = 0,
		goal = nil,
		path = nil,
		planned = -math.huge,
		target = nil,
		dark = {},
		fires = {},
		sides = nil,
		among = {},
		hers = 0,
		alone = false,
		barred = -math.huge,
		lost = 0,
		rest = -math.huge,
		backed = false,
		thrown = -math.huge,
		standing = false,
		chosenAt = nil,
		chosen = -math.huge,
		tries = 0,
		hurry = -math.huge,
		came = -math.huge,
		gap = house.Corridor.Stop,
		slip = 0,
		leadWas = nil,
		leadPace = 0,
		most = nil,
		from = nil,
		still = 0,
		made = math.huge,
		star = star,
		toStar = all:field(star.X, star.Z),
		began = 0,
		whole = 1,
		dawdled = 0,
		leftWas = {},
	}, NurseBrain) :: any
end

--==========================================================================
-- What she knows
--==========================================================================
-- Nobody can be taken here: some ring is over him, or he is where she cannot come (the washing room, the yard).
function NurseBrain.isSafe(self: Brain, at: Vector3, rings: { Ring }): boolean
	return not self.house.isDark(at) or PestPlan.inRing(at.X, at.Z, rings)
end

-- The nearest of those she can come for (`side`: only of those on this side of the fires).
function NurseBrain.nearest(self: Brain, people: { Person }, side: number?): (Person?, number)
	local best: Person?, bestFar = nil, math.huge
	for _, p in people do
		if self.house.isDark(p.at) and not NurseBrain.parted(self, p.at, side or 0) then
			local far = apart(p.at, self.at)
			if far < bestFar then
				best, bestFar = p, far
			end
		end
	end
	return best, bestFar
end

-- On which side of the burning fires `at` is. 0: nothing burns, or it is in the light itself.
local function sideOf(self: Brain, at: Vector3): number
	return if self.sides then self.plan:sideOf(self.sides, at.X, at.Z) else 0
end

-- Whether a fire that burns is between `at` and that side.
function NurseBrain.parted(self: Brain, at: Vector3, side: number): boolean
	if side == 0 then
		return false
	end
	local its = sideOf(self, at)
	return its ~= 0 and its ~= side
end

-- The fires that burn are not those of the last time (one was lit, the wind took one): the house is cut anew.
local function cut(self: Brain, fires: { Ring })
	local same = #fires == #self.fires
	for i, f in fires do
		same = same and self.fires[i].at == f.at
	end
	if not same then
		self.fires = table.clone(fires)
		self.sides = if #fires > 0 then self.plan:sides(fires) else nil
	end
end

-- Who is where, for this step.
local NONE: { Ring } = {}
local function sort(self: Brain, sight: Sight)
	local people = sight.people
	cut(self, sight.fires or NONE)
	table.clear(self.among)
	self.hers, self.alone = 0, false
	if not self.sides then
		return
	end
	self.hers = sideOf(self, self.at)
	local some = false
	for _, p in people do
		local side = if self.house.isDark(p.at) then sideOf(self, p.at) else 0
		if side ~= 0 then
			self.among[side] = true
			some = true
		end
	end
	self.alone = some and self.hers ~= 0 and not self.among[self.hers]
end

local function person(people: { Person }, id: any): Person?
	for _, p in people do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- how far she is from the edge of the nearest ring, and which that is
local function edgeOf(at: Vector3, rings: { Ring }): (number, Ring?)
	local least, which: Ring? = math.huge, nil
	for _, ring in rings do
		local far = apart(at, ring.at) - ring.r
		if far < least then
			least, which = far, ring
		end
	end
	return least, which
end

-- Whoever has come to her without fire is hers, whatever she was doing and however short a time it is out: a touch is a touch. Nobody before
-- the first step back in the corridor, and nobody through a wall.
local function touched(self: Brain, sight: Sight): Person?
	if not (self.here and self.gesture) then
		return nil
	end
	for _, p in sight.people do
		if
			apart(p.at, self.at) <= self.cfg.Reach
			and not self:isSafe(p.at, sight.rings)
			and (self.plan:isClear(self.at.X, self.at.Z, p.at.X, p.at.Z) or self.plan:sees(self.at.X, self.at.Z, p.at.X, p.at.Z))
		then
			return p
		end
	end
	return nil
end

--==========================================================================
-- How she moves
--==========================================================================
local function lookAt(self: Brain, at: Vector3, dt: number)
	local to = flat(at - self.at)
	if to.Magnitude < 0.05 then
		return
	end
	local now, want = math.atan2(self.face.X, self.face.Z), math.atan2(to.X, to.Z)
	local off = (want - now + math.pi) % (2 * math.pi) - math.pi
	local a = now + math.clamp(off, -TURN * dt, TURN * dt)
	self.face = Vector3.new(math.sin(a), 0, math.cos(a))
end

-- Goes on towards `goal`, round what stands in the way and round every ring. True: she is there. Nil: there is no way.
local function go(self: Brain, goal: Vector3, speed: number, now: number, dt: number, rings: { Ring }): boolean?
	if apart(goal, self.at) < 0.4 then
		self.path = nil
		return true
	end
	local old = self.goal
	if not self.path or not old or apart(old, goal) > 1 or now - self.planned >= REPLAN then
		self.path = self.plan:way(self.at.X, self.at.Z, goal.X, goal.Z, rings)
		self.goal, self.planned = goal, now
	end
	local path = self.path
	if not path then
		return nil
	end
	local left = speed * dt
	while left > 0 and #path > 0 do
		local to = path[1]
		local way = flat(to - self.at)
		local long = way.Magnitude
		local there = if long <= left then to else self.at + way.Unit * left
		if PestPlan.inRing(there.X, there.Z, rings) and not PestPlan.inRing(self.at.X, self.at.Z, rings) then
			self.path = nil
			return false
		end
		self.at = Vector3.new(there.X, self.house.Floor, there.Z)
		left -= long
		if long <= speed * dt and self.at == Vector3.new(to.X, self.house.Floor, to.Z) then
			table.remove(path, 1)
		end
	end
	return #path == 0
end

--[[
	Back from a light: straight away from it if she can, a little to one side of that if not, and else to the farthest dark she can get to.
	False: there is nowhere to go.
]]
local function back(self: Brain, ring: Ring, speed: number, now: number, dt: number, rings: { Ring }): boolean
	self.backed = true
	local out = flat(self.at - ring.at)
	out = if out.Magnitude > 0.05 then out.Unit else -self.face
	local before = edgeOf(self.at, rings)
	for _, off in { 0, 22, -22, 45, -45 } do
		local way = turned(out, off)
		local there, further = self.at + way * speed * dt, self.at + way * (speed * dt + 1.6)
		if self.plan:isClear(self.at.X, self.at.Z, further.X, further.Z) and edgeOf(there, rings) > before then
			self.at = Vector3.new(there.X, self.house.Floor, there.Z)
			self.path = nil
			return true
		end
	end
	local dark, far = self.plan:flee(self.at.X, self.at.Z, rings, 26)
	if not dark or far < before + 1 then
		return false
	end
	go(self, dark, speed, now, dt, rings)
	return true
end

--==========================================================================
-- Gone, and here again
--==========================================================================
-- Whether anybody has `at` before his eyes: he looks that way, and nothing is between.
local function watched(self: Brain, sight: Sight, at: Vector3): boolean
	local least = math.cos(math.rad(self.cfg.Skip.Look))
	for _, p in sight.people do
		local to, look = flat(at - p.at), flat(p.look)
		if to.Magnitude > 0.1 and look.Magnitude > 0.1 and to.Unit:Dot(look.Unit) > least and self.plan:sees(p.at.X, p.at.Z, at.X, at.Z) then
			return true
		end
	end
	return false
end

local function vanish(self: Brain, now: number, seconds: number)
	self.state = "Gone"
	self.here = false
	self.till = now + seconds
	self.target = nil
	self.path = nil
	self.standing = false
end

-- She has somebody: the world shows it; to herself she is gone already.
function NurseBrain.caught(self: Brain, now: number, id: any)
	self.dark[id] = nil
	vanish(self, now, self.cfg.Gone.Catch)
end

-- A fever fire has caught at `at`. True: it caught her too (she cries out).
function NurseBrain.fired(self: Brain, now: number, at: Vector3): boolean
	if self.state == "Wait" or self.over then
		return false
	end
	local hit = self.here and apart(self.at, at) < self.house.Fire.Ring + 14
	vanish(self, now, self.cfg.Gone.Fire)
	return hit
end

-- The last fire burns: she does not come any more.
function NurseBrain.finish(self: Brain, now: number)
	vanish(self, now, math.huge)
	self.over = true
end

local function away(self: Brain, now: number, quick: boolean?)
	local range = self.cfg.Edge.Away
	self.state = "Far"
	self.till = now + range[1] + (range[2] - range[1]) * self.random()
	self.hurry = if quick == false then -math.huge else now + 2.6
	self.goal, self.path, self.target = nil, nil, nil
	self.standing = false
end

--[[
	One of her dark places: at least `least` from everybody, in no ring, and rather some forty studs from the nearest of them, on the side
	of the fire they have to go to. No fire is between it and them, and (what is near over a wall may be far to go) of the best few it is one
	from which it is no long walk to them. (`unseen`: nobody has it before his eyes; there she may come up.) Nil: none.
]]
type Pick = { at: Vector3, score: number, who: Person? }
local function haunt(self: Brain, sight: Sight, least: number, unseen: boolean?): Vector3?
	local some = next(self.among) ~= nil
	local picks: { Pick } = {}
	for _, h in self.cfg.Haunts do
		if PestPlan.inRing(h.X, h.Z, sight.rings, 3) or not self.plan:isFree(h.X, h.Z) then
			continue
		end
		if (some and not self.among[sideOf(self, h)]) or (unseen and watched(self, sight, h)) then
			continue
		end
		local far, who: Person? = math.huge, nil
		for _, p in sight.people do
			if self.house.isDark(p.at) then
				local d = apart(p.at, h)
				if d < far then
					far, who = d, p
				end
			end
		end
		if far < least then
			continue
		end
		local score = -math.abs(math.min(far, 200) - (least + 8)) + self.random() * 16
		if sight.next then
			score -= apart(h, sight.next) * 0.2
		end
		table.insert(picks, { at = h, score = score, who = who })
	end
	table.sort(picks, function(a, b)
		return a.score > b.score
	end)
	for i = 1, math.min(#picks, 4) do
		local pick = picks[i]
		local who = pick.who
		if not who then
			return pick.at
		end
		local way = self.plan:way(pick.at.X, pick.at.Z, who.at.X, who.at.Z, self.fires)
		if way and PestPlan.long(pick.at, way) <= self.cfg.Walk then
			return pick.at
		end
	end
	return if picks[1] then picks[1].at else nil
end

--==========================================================================
-- The states
--==========================================================================
local function gone(self: Brain, now: number, sight: Sight, events: { Event })
	if self.over or now < self.till then
		return
	end
	sort(self, sight)
	local h = haunt(self, sight, self.cfg.Again, true)
	if not h then
		self.till = now + 1
		return
	end
	self.at = Vector3.new(h.X, self.house.Floor, h.Z)
	self.here = true
	local near = self:nearest(sight.people)
	if near then
		self.face = flat(near.at - self.at).Unit
	end
	away(self, now, false)
	-- (she has been gone long enough: only half as long again until she comes to the edge of the light; and for a while she only stands there)
	self.till = now + (self.till - now) * 0.5
	self.rest = now + self.cfg.Rest
	table.insert(events, { kind = "back" })
end

local function far(self: Brain, now: number, dt: number, sight: Sight)
	local cfg = self.cfg
	if self.alone then
		-- (somebody sees her: she stands behind the fire and looks at them, until nobody does)
		local anybody = self:nearest(sight.people)
		if anybody then
			lookAt(self, anybody.at, dt)
		end
		self.goal, self.path = nil, nil
		return
	end
	local near, distance = self:nearest(sight.people, self.hers)
	local quick = now < self.hurry
	if near and now >= self.till and near.lit and distance <= cfg.Edge.Seek then
		self.state = "Edge"
		self.target = near.id
		self.goal, self.path, self.chosenAt = nil, nil, nil
		self.tries, self.chosen = 0, -math.huge
		self.standing = false
		return
	end
	-- (she has just come up here: nobody near, so she stands, a shape in a corner)
	if now < self.rest and not quick and (not near or distance >= cfg.Keep - 6) then
		if near then
			lookAt(self, near.at, dt)
		end
		return
	end
	local goal = self.goal
	local bad = goal ~= nil and (PestPlan.inRing(goal.X, goal.Z, sight.rings, 2) or (near ~= nil and apart(near.at, goal) < cfg.Keep - 4))
	if not goal or bad or apart(goal, self.at) < 1 or (near and apart(near.at, goal) > 90) then
		goal = haunt(self, sight, cfg.Keep)
		self.path = nil
		-- a long way round: unseen she does not go it, she is there a breath later
		if goal and not quick and apart(goal, self.at) >= 1 and not watched(self, sight, self.at) then
			local way = self.plan:way(self.at.X, self.at.Z, goal.X, goal.Z, sight.rings)
			if way and PestPlan.long(self.at, way) > cfg.Walk then
				vanish(self, now, cfg.Skip.Gone)
				return
			end
		end
	end
	local speed = cfg.Speeds.Far
	if quick or (near and (distance < cfg.Keep - 6 or distance > 64)) then
		speed = cfg.Speeds.Back
	end
	if goal then
		local was = self.at
		if go(self, goal, speed, now, dt, sight.rings) == nil then
			self.goal = nil -- (no way there without going through a light: another one next time)
			self.lost += dt
			if self.lost > 2 and not watched(self, sight, self.at) then
				self.lost = 0
				vanish(self, now, cfg.Skip.Gone)
				return
			end
		else
			self.lost = 0
		end
		if quick and near then
			lookAt(self, near.at, dt)
		elseif apart(self.at, was) > 0.02 then
			lookAt(self, self.at + (self.at - was), dt)
		end
	end
end

-- a place at the edge of the ring that covers `p`: before him, beside him, behind him
local function place(self: Brain, p: Person, rings: { Ring }): Vector3?
	local cfg = self.cfg
	local centre, r = p.at, cfg.Edge.Near - 2
	for _, ring in rings do
		if ring.r > r and apart(p.at, ring.at) < ring.r then
			centre, r = ring.at, ring.r
		end
	end
	local look = flat(p.look)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.xAxis
	local sum = 0
	for _, side in cfg.Sides do
		sum += side[2]
	end
	for _ = 1, 12 do
		local pick, degrees = self.random() * sum, 180
		for _, side in cfg.Sides do
			pick -= side[2]
			if pick <= 0 then
				degrees = side[1]
				break
			end
		end
		degrees = (degrees + (self.random() - 0.5) * 36) * (if self.random() < 0.5 then -1 else 1)
		local far_ = r + 2.4 + self.random() * (cfg.Edge.Far - cfg.Edge.Near - 3)
		local spot = centre + turned(look, degrees) * far_
		if
			self.plan:isFree(spot.X, spot.Z)
			and not PestPlan.inRing(spot.X, spot.Z, rings, 1.6)
			and self.plan:sees(p.at.X, p.at.Z, spot.X, spot.Z)
		then
			return Vector3.new(spot.X, self.house.Floor, spot.Z)
		end
	end
	return nil
end

local function edge(self: Brain, now: number, dt: number, sight: Sight, events: { Event })
	local cfg = self.cfg
	local p = person(sight.people, self.target)
	if not p or not self.house.isDark(p.at) then
		away(self, now)
		return
	end
	local distance = apart(p.at, self.at)
	local margin, ring = edgeOf(self.at, sight.rings)
	local room = cfg.Edge.Near - self.house.Torch.Ring -- so far from a ring she stands

	if self.standing then
		lookAt(self, p.at, dt)
		if ring and margin < room then
			-- a step of theirs is a step of hers (and if there is only the wall behind her, the law below is what happens)
			back(self, ring, if now < self.thrown then self.house.Corridor.Back else cfg.Speeds.Back, now, dt, sight.rings)
		end
		local reach = cfg.Edge.Far + 5 + (if ring and ring.r > self.house.Torch.Ring then ring.r - self.house.Torch.Ring else 0)
		if now >= self.till or distance > reach then
			away(self, now)
		end
		return
	end

	-- she stops where they meet: near enough, out of the light, nothing between
	if distance <= cfg.Edge.Near + 5 and margin >= room * 0.5 and self.plan:sees(p.at.X, p.at.Z, self.at.X, self.at.Z) then
		self.standing = true
	else
		local moved = self.chosenAt and apart(self.chosenAt, p.at) or math.huge
		if not self.goal or (moved > 5 and now - self.chosen > 0.8) then
			self.goal, self.path = nil, nil
			self.tries += 1
			local spot = if self.tries <= 14 then place(self, p, sight.rings) else nil
			if not spot then
				if self.tries > 14 then
					away(self, now)
				end
				return
			end
			self.goal, self.chosenAt, self.chosen = spot, p.at, now
		end
		local goal = self.goal :: Vector3
		local done = go(self, goal, cfg.Speeds.Edge, now, dt, sight.rings)
		if self.path and PestPlan.long(self.at, self.path) > cfg.Walk then
			-- (he is near, but over a wall)
			away(self, now)
			return
		end
		lookAt(self, p.at, dt)
		if done == nil then
			self.goal = nil
		elseif done and distance <= cfg.Edge.Far + 24 then
			self.standing = true
		end
	end
	if self.standing then
		self.till = now + cfg.Edge.Stand[1] + (cfg.Edge.Stand[2] - cfg.Edge.Stand[1]) * self.random()
		self.path = nil
		table.insert(events, { kind = "stand", id = p.id })
	end
end

local function come(self: Brain, now: number, dt: number, sight: Sight)
	local cfg = self.cfg
	local p = person(sight.people, self.target)
	if not p or self:isSafe(p.at, sight.rings) then
		-- he has fire again: she stands at the edge of it for a breath, if she was near
		if p and apart(p.at, self.at) < cfg.Edge.Far + 6 and self.house.isDark(p.at) then
			self.state, self.standing, self.till = "Edge", true, now + cfg.Edge.Stand[1]
			self.path = nil
		else
			away(self, now)
		end
		return
	end
	local distance = apart(p.at, self.at)
	lookAt(self, p.at, dt)
	if not self.gesture and distance <= cfg.Least then
		return
	end
	local share = math.clamp((now - self.came) / cfg.Grow, 0, 1)
	local speed = (cfg.Speeds.Edge + (cfg.Speeds.Come - cfg.Speeds.Edge) * share) * self.pace
	-- (his middle may be where hers cannot be, by a wall or between two beds: the nearest place she can stand)
	local goal = self.plan:near(p.at.X, p.at.Z, 4)
	if not goal then
		return
	end
	local least = if self.gesture then cfg.Reach * 0.6 else cfg.Least
	if go(self, goal, math.min(speed, math.max((distance - least) / dt, 0)), now, dt, sight.rings) == nil then
		-- (the light of his friends shuts the way: she goes about, and looks again)
		self.barred = now + 1
		away(self, now)
	end
end

-- Out of sight and far from him who has no fire: a breath later she is nearer, behind something, and comes.
local function skip(self: Brain, now: number, sight: Sight, events: { Event })
	if now < self.till then
		return
	end
	local p = person(sight.people, self.target)
	if not p or self:isSafe(p.at, sight.rings) then
		vanish(self, now, 0)
		return
	end
	-- the dark place from which it is the shortest way to him: not so near that he would only turn round and have her there, and farther off
	-- than `Near` only when there is no other
	local near = self.cfg.Skip.Near
	local far_ = self.plan:field(p.at.X, p.at.Z, sight.rings)
	local best: Vector3?, shortest = nil, math.huge
	for _, h in self.cfg.Haunts do
		local d = apart(h, p.at)
		if d >= near[1] and self.plan:isFree(h.X, h.Z) and not PestPlan.inRing(h.X, h.Z, sight.rings, 2) then
			local long = self.plan:along(far_, h.X, h.Z) + (if d > near[2] then self.cfg.Skip.Way else 0)
			if long < shortest and not watched(self, sight, h) then
				best, shortest = h, long
			end
		end
	end
	if not best then
		-- (there is no way to him from anywhere: the light of his friends has shut it meanwhile)
		self.barred = now + 1
		vanish(self, now, 0.5)
		return
	end
	self.at = Vector3.new(best.X, self.house.Floor, best.Z)
	self.face = flat(p.at - self.at).Unit
	self.here = true
	self.state, self.came = "Come", now
	table.insert(events, { kind = "back" })
end

--[[
	The corridor. Only x counts: she is on its middle line. `front` is x of the last candle that went out; she stands `Trail` behind it, and
	never nearer than `gap` to a burning torch.
]]
local function scene(self: Brain, now: number, dt: number, sight: Sight, events: { Event })
	local C, cfg = self.house.Corridor, self.cfg
	local hall
	for _, r in self.house.Rooms do
		if r.id == "corridor" then
			hall = r
		end
	end
	local front = sight.front
	if not front then
		return
	end
	-- the foremost torch, and the foremost who has none
	local lead, bare = math.huge, math.huge
	for _, p in sight.people do
		if p.at.X >= hall.X0 and p.at.X <= hall.X1 + 0.6 and p.at.Z >= hall.Z0 - 1.6 and p.at.Z <= hall.Z1 then
			if p.lit then
				lead = math.min(lead, p.at.X)
			elseif not PestPlan.inRing(p.at.X, p.at.Z, sight.rings) then
				bare = math.min(bare, p.at.X)
			end
		end
	end

	local was = self.leadWas
	self.leadPace = if lead < math.huge and was and was < math.huge then math.clamp((lead - was) / dt, -40, 40) else 0
	self.leadWas = lead
	if self.from and lead < math.huge and self.leadPace > -0.8 and self.leadPace < 0.8 then
		self.still += dt
		if self.still > C.Stand then
			self.gap = math.max(C.Nearest, self.gap - C.StepIn)
			self.still = C.Stand * 0.4
		end
	else
		self.still = 0
		if self.leadPace < -1 then
			self.gap = math.min(C.Stop, self.gap + 2 * dt)
		end
	end

	-- (behind the dark, until she has stopped before a torch; after that only the torch counts)
	local want = if self.from then math.huge else front - C.Trail
	if lead < math.huge then
		want = math.min(want, lead - self.gap)
	else
		want = math.min(want, hall.X1 - C.Nearest)
	end
	if bare < math.huge then
		want = math.min(want, bare - cfg.Least)
	end
	want = math.max(want, C.Corner.X)

	if not self.here then
		self.here = true
		self.at = Vector3.new(C.Corner.X, self.house.Floor, C.Corner.Z)
		self.face = Vector3.xAxis
	end
	local forward = if self.from then C.Follow else 20
	local aim = math.clamp((want - self.at.X) * 3.2 + math.min(self.leadPace, 0), -C.Back, forward)
	if want - self.at.X > 0 and aim < 0 then
		aim = 0
	end
	self.slip += (aim - self.slip) * math.min(1, C.Ease * dt)
	local x = self.at.X + self.slip * dt
	-- (whoever runs at her does not get her into his ring)
	if lead < math.huge then
		x = math.min(x, lead - self.house.Torch.Ring - 1.6)
	end
	x = math.max(x, C.Corner.X)
	self.at = Vector3.new(x, self.house.Floor, C.Corner.Z)

	if not self.from then
		if lead < math.huge and math.abs(x - (lead - self.gap)) < 1.4 and math.abs(self.slip) < 6 then
			self.from, self.most = x, lead
			table.insert(events, { kind = "stopped" })
		end
	elseif not self.gesture and lead < math.huge then
		-- how far they have gone forward since, and she back
		self.most = math.max(self.most :: number, lead)
		self.from = math.max(self.from :: number, x)
		if (self.most :: number) - lead >= C.Gesture and (self.from :: number) - x >= C.Gesture * 0.8 then
			self.gesture = true
			self.made = now
			table.insert(events, { kind = "gesture" })
		end
	end
	if self.gesture and (x <= C.Corner.X + 0.6 or now - self.made > 16 or (lead == math.huge and now - self.made > 4)) then
		self.state = "Leave"
		self.goal, self.path = nil, nil
		table.insert(events, { kind = "corner" })
	end
end

-- round the corner, looking at them until she turns it; and then she is not there
local function leave(self: Brain, now: number, dt: number)
	local C = self.house.Corridor
	local corner = C.Corner
	local speed = C.LeaveSpeed
	if self.at.X > corner.X + 0.5 then
		self.at = Vector3.new(math.max(corner.X, self.at.X - speed * dt), self.house.Floor, corner.Z)
		return
	end
	lookAt(self, C.Leave, dt)
	local z = self.at.Z - speed * dt
	self.at = Vector3.new(corner.X, self.house.Floor, z)
	if z <= C.Leave.Z then
		vanish(self, now, C.Gone)
	end
end

-- How far somebody still has to go to the star: by the way round the shelves and through the door, so that whoever goes it comes nearer with
-- every step.
function NurseBrain.left(self: Brain, at: Vector3): number
	local far = self.all:along(self.toStar, at.X, at.Z)
	return if far < 1e5 then far else apart(at, self.star)
end

--[[
	The dark run. Behind the last of them who has no fire: `Behind.From` at first, `Behind.To` when he is at the star. Whoever does not come
	nearer to it loses `Dawdle` studs of that in every second.
]]
local function run(self: Brain, now: number, dt: number, sight: Sight, events: { Event })
	local G, cfg = self.house.Gust, self.cfg
	local last: Person?, left = nil, -1
	local fire: Person? = nil
	for _, p in sight.people do
		if not self.house.isDark(p.at) then
			continue
		end
		if self:isSafe(p.at, sight.rings) then
			fire = p
		else
			local r = self:left(p.at)
			if r > left then
				last, left = p, r
			end
		end
	end
	if not last or now - self.began > G.Seconds then
		-- nobody is without fire any more: it throws her back to its edge, and there she stands until the last fire is lit
		if fire and not last then
			self.state, self.target, self.standing = "Edge", fire.id, true
			self.till = now + G.Wait
			self.thrown = now + 1
			self.path = nil
		else
			away(self, now, false)
		end
		return
	end
	lookAt(self, last.at, dt)
	if now - self.began < G.Grace then
		return
	end
	local was = self.leftWas[last.id]
	self.leftWas[last.id] = left
	local near = left < G.AtStar.Within
	if near then
		self.dawdled += G.AtStar.Rate * dt
	elseif was and was - left < G.Steady * dt then
		self.dawdled += G.Dawdle * dt
	else
		self.dawdled = math.max(0, self.dawdled - 3 * dt)
	end
	local want = G.Behind.To + (G.Behind.From - G.Behind.To) * math.clamp(left / self.whole, 0, 1) - self.dawdled
	local distance = apart(last.at, self.at)
	local met = touched(self, sight)
	if met then
		table.insert(events, { kind = "take", id = met.id, at = self.at })
		return
	end
	if distance > want then
		local most = (if distance > want + 7 then G.Haste else G.Speed) * self.pace
		local goal = self.plan:near(last.at.X, last.at.Z, 4)
		if goal and go(self, goal, math.min(most, (distance - math.max(want, cfg.Reach * 0.6)) / dt), now, dt, sight.rings) == nil then
			away(self, now, false) -- (a fire is between them: she comes as she always does)
		end
	end
end

--==========================================================================
-- What the world tells her
--==========================================================================
-- The corridor begins (a burning torch is in it).
function NurseBrain.enter(self: Brain)
	if self.state == "Wait" then
		self.state = "Scene"
	end
end

-- The wind has every flame: she stands so far behind them, in the dark, and comes.
function NurseBrain.gust(self: Brain, now: number, star: Vector3, sight: Sight)
	if self.over then
		return
	end
	local behind = self.plan -- (what is on this side of the door)
	self.plan = self.all
	self.fires, self.sides = {}, nil -- (there is more of the house now: cut anew when she next asks)
	self.state = "Run"
	self.gesture = true
	if apart(star, self.star) > 2 then
		self.toStar = self.all:field(star.X, star.Z)
	end
	self.star = star
	self.began = now
	self.dawdled = 0
	self.leftWas = {}
	self.path, self.goal, self.standing = nil, nil, false
	local near = self:nearest(sight.people)
	local from = if near then near.at else star
	self.whole = math.max(if near then self:left(from) else 1, 1)
	-- one of her places on this side of the door that has flown open: by the way round the shelves so far from them as it says
	local want = self.house.Gust.Behind.From
	local best: Vector3?, bestOff = nil, math.huge
	for _, h in self.cfg.Haunts do
		local d = apart(h, from)
		if d > 24 and d < want * 1.8 and behind:isFree(h.X, h.Z) and not PestPlan.inRing(h.X, h.Z, sight.rings, 2) then
			local way = behind:way(h.X, h.Z, from.X, from.Z, sight.rings)
			local off = if way then math.abs(PestPlan.long(h, way) - want) else math.huge
			if off < bestOff then
				best, bestOff = h, off
			end
		end
	end
	if best then
		self.at = Vector3.new(best.X, self.house.Floor, best.Z)
	end
	self.here = true
	self.face = flat(from - self.at).Unit
end

--[[
	One step of time. `sight` is what is true now; what she did is in `at`, `face`, `here`, `state`, and what happened is returned.
]]
function NurseBrain.step(self: Brain, now: number, dt: number, sight: Sight): { Event }
	local events: { Event } = {}
	local was, wasHere = self.at, self.here
	self.backed = false

	-- how long each of them has been without a ring
	local alive: { [any]: boolean } = {}
	local longest: any, seconds = nil, 0
	for _, p in sight.people do
		alive[p.id] = true
		if self:isSafe(p.at, sight.rings) then
			self.dark[p.id] = nil
		else
			local t = (self.dark[p.id] or 0) + dt
			self.dark[p.id] = t
			if t > seconds then
				longest, seconds = p.id, t
			end
		end
	end
	for id in self.dark do
		if not alive[id] then
			self.dark[id] = nil
		end
	end

	if self.state == "Wait" then
		return events
	elseif self.state == "Gone" then
		gone(self, now, sight, events)
	elseif self.state == "Scene" then
		scene(self, now, dt, sight, events)
	elseif self.state == "Leave" then
		leave(self, now, dt)
	elseif self.state == "Run" then
		run(self, now, dt, sight, events)
	else
		sort(self, sight)
		local met = touched(self, sight)
		if met then
			table.insert(events, { kind = "take", id = met.id, at = self.at })
			self.speed = 0
			return events
		end
		if
			longest ~= nil
			and seconds >= self.cfg.Dark
			and self.state ~= "Skip"
			and now >= self.barred
			and (self.state ~= "Come" or person(sight.people, self.target) == nil)
		then
			local p = person(sight.people, longest) :: Person
			local behindFire = self:parted(p.at, self.hers)
			local unseen = not watched(self, sight, self.at)
			local way = if behindFire then nil else self.plan:way(self.at.X, self.at.Z, p.at.X, p.at.Z, sight.rings)
			local far_ = if way then PestPlan.long(self.at, way) else math.huge
			if unseen or not behindFire then
				self.state = "Come"
				self.target = longest
				self.came = now
				self.path, self.standing = nil, false
			end
			-- (where the light of his friends shuts the way to him, it shuts it: she does not get round it like this)
			if
				unseen
				and (
					behindFire
					or far_ > self.cfg.Skip.Over and far_ < math.huge
				)
			then
				self.state, self.here = "Skip", false
				self.till = now + self.cfg.Skip.Gone
			end
		elseif self.alone and self.state ~= "Skip" and not watched(self, sight, self.at) then
			vanish(self, now, self.cfg.Skip.Gone)
			self.speed = 0
			return events
		end
		if self.state == "Skip" then
			skip(self, now, sight, events)
		elseif self.state == "Come" then
			come(self, now, dt, sight)
		elseif self.state == "Edge" then
			edge(self, now, dt, sight, events)
		else
			far(self, now, dt, sight)
		end
	end

	-- THE LAW: she is in no ring. A light that has come to her drives her out of it, or she is burnt
	if self.here and self.state ~= "Scene" and self.state ~= "Leave" then
		local margin, ring = edgeOf(self.at, sight.rings)
		if ring and margin < 0.1 then
			local thrown = now < self.thrown
			local out = true
			if not self.backed then
				out = back(self, ring, if thrown then self.house.Corridor.Back else self.cfg.Speeds.Back, now, dt, sight.rings)
			end
			if not out or (not thrown and edgeOf(self.at, sight.rings) < -self.cfg.Burn) then
				table.insert(events, { kind = "burnt", at = self.at })
				vanish(self, now, self.cfg.Gone.Burnt)
			end
		end
	end
	self.speed = if self.here and wasHere then apart(self.at, was) / math.max(dt, 1e-3) else 0
	return events
end

return NurseBrain
