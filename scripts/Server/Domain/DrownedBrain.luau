--!strict
--[[
	DrownedBrain
	What the Drowned One of the Drowned Yards DECIDES while there is water (docs/systems/DrownedYards.md), as plain rules. It
	moves nothing and looks at nothing: the world (Server/World/Trial/Drowned) tells it who is in the water, who is dry, who
	stands on what floats, whether the wheel is turned and what fell in; and carries the body where it says.

	THE RULE: IT FEELS THE WATER.
	  * Whoever is IN the water is hunted, from wherever it is, and taken. Nobody who is dry is ever touched.
	  * What falls in is felt too: it comes, goes round the place, and goes away again.
	  * Whoever stands long on something that FLOATS is felt through it: it comes, and strikes it from below.
	  * The WHEEL of a sluice is felt: it comes and goes round before the ledge, and throws a wave over it.

	AND WHAT KEEPS IT FAIR
	  * After a blow of its own (a float, a wave) it turns away for `Rest` seconds and takes nobody: whoever fell has so long to
	    climb out.
	  * After it has had somebody it is gone for `Away`.
	  * Wandering, it never comes near anybody who is dry (`Shy`).
	  * An arrow or a barrel in the water draws it off for a while (`Lure`): from everything but somebody who swims.

	STATES
	  Away    it is not there
	  Roam    it wanders, slowly, far from everybody
	  Off     it is nearer to somebody dry than it likes: it goes farther
	  Come    to a sound, a float, the wheel
	  Search  round the place where something fell in
	  Lured   round an arrow or a barrel
	  Circle  before the ledge of the wheel
	  Rear    it lies still before the ledge: a wave is coming (the warning)
	  Wave    now (once)
	  Knock   a float is struck (once)
	  Turn    it turns away after a blow of its own
	  Hunt    somebody is in the water
	  Hold    it has somebody

	All distances are flat (x and z): how deep it swims is the world's to say.

	Place: both places (pure; Server/Domain).
]]

local DrownedBrain = {}
DrownedBrain.__index = DrownedBrain

export type Swimmer = { id: string, at: Vector3, since: number, free: boolean } -- since: seconds in the water
export type Rider = { float: string, at: Vector3, since: number } -- somebody stands on a float, for so long
export type Facts = {
	swimmers: { Swimmer },
	dry: { Vector3 }, -- where the living are who are not in the water
	riders: { Rider },
	wheel: { at: Vector3, hands: number }?,
}
export type Action = {
	state: string,
	goal: Vector3?, -- where it swims (nil: it lies still)
	speed: number,
	take: string?, -- it has this one
	knock: string?, -- it strikes this float, now
	wave: Vector3?, -- a wave goes over this ledge, now
}
-- What the lake is like, asked of the config: is it water there; four numbers of its box
export type Water = { wet: (x: number, z: number) -> boolean, X0: number, X1: number, Z0: number, Z1: number }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function apart(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

export type Brain = typeof(setmetatable(
	{} :: {
		cfg: any,
		water: Water,
		rng: Random,
		shy: number,
		state: string,
		awayTill: number,
		restTill: number,
		turnTo: Vector3?,
		prey: string?,
		lured: { at: Vector3, till: number, found: boolean }?,
		nextLure: number,
		noise: { at: Vector3, till: number?, seenTill: number, near: number? }?,
		wheelAt: Vector3?,
		wheelTill: number,
		waveAt: number?,
		rearTill: number?,
		way: Vector3?,
		wayTill: number,
		turn: number, -- 1 or -1: which way round it goes
	},
	DrownedBrain
))

--[[
	`cfg`: configs/Yards.Drowned (its speeds already those of this run). `hard`: a hard run (it wanders nearer).
]]
function DrownedBrain.new(cfg: any, water: Water, hard: boolean?, seed: number?): Brain
	return setmetatable({
		cfg = cfg,
		water = water,
		rng = if seed then Random.new(seed) else Random.new(),
		shy = if hard then cfg.HardShy else cfg.Shy,
		state = "Away",
		awayTill = 0,
		restTill = 0,
		turnTo = nil,
		prey = nil,
		lured = nil,
		nextLure = 0,
		noise = nil,
		wheelAt = nil,
		wheelTill = 0,
		waveAt = nil,
		rearTill = nil,
		way = nil,
		wayTill = 0,
		turn = 1,
	}, DrownedBrain)
end

--======================================================================
-- What the world tells it
--======================================================================

-- It is gone until `now + seconds`.
function DrownedBrain.leave(self: Brain, now: number, seconds: number)
	self.awayTill = math.max(self.awayTill, now + seconds)
	self.prey, self.lured, self.noise, self.way = nil, nil, nil, nil
	self.waveAt, self.rearTill, self.wheelAt = nil, nil, nil
end

-- It is there again, now.
function DrownedBrain.back(self: Brain)
	self.awayTill = 0
end

-- Something fell into the water at `at` (one of the dead, whatever else).
function DrownedBrain.splash(self: Brain, now: number, at: Vector3)
	self.noise = { at = flat(at), till = nil, seenTill = now + 14, near = nil }
end

-- An arrow, a barrel. Returns whether it goes to it.
function DrownedBrain.lure(self: Brain, now: number, here: Vector3, at: Vector3): boolean
	local L = self.cfg.Lure
	if now < self.awayTill or now < self.nextLure or apart(here, at) > L.Within then
		return false
	end
	self.nextLure = now + L.Every
	self.lured = { at = flat(at), till = now + L.Way, found = false }
	self.noise = nil
	return true
end

--======================================================================
-- Deciding
--======================================================================

-- The next point of a ring round `at`, a little ahead of where it is; only where there is water.
local function round(self: Brain, here: Vector3, at: Vector3, ring: number): Vector3
	local out = flat(here - at)
	local angle = if out.Magnitude > 0.1 then math.atan2(out.Z, out.X) else 0
	for _ = 1, 2 do
		for step = 1, 4 do
			local a = angle + self.turn * step * 0.42
			local p = Vector3.new(at.X + math.cos(a) * ring, 0, at.Z + math.sin(a) * ring)
			if self.water.wet(p.X, p.Z) then
				return p
			end
		end
		self.turn = -self.turn -- a wall: the other way round
	end
	return flat(here)
end

-- After a blow of its own: off it goes, away from `from`.
local function rest(self: Brain, now: number, here: Vector3, from: Vector3)
	self.restTill = now + self.cfg.Rest
	local out = flat(here - from)
	out = if out.Magnitude > 0.5 then out.Unit else Vector3.new(1, 0, 0)
	local best: Vector3? = nil
	for _, turn in { 0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, math.pi } do
		local d = CFrame.Angles(0, turn, 0):VectorToWorldSpace(out)
		local p = flat(here) + d * 50
		if self.water.wet(p.X, p.Z) then
			best = p
			break
		end
	end
	self.turnTo = best or flat(here)
end

-- Whom it is after: the one it was after already, or whoever is nearest. Only who has been in the water long enough.
local function choose(self: Brain, here: Vector3, swimmers: { Swimmer }): Swimmer?
	local best: Swimmer?, nearest = nil, math.huge
	for _, s in swimmers do
		if s.free and s.since >= self.cfg.Notice then
			local far = apart(s.at, here) * (if s.id == self.prey then 0.6 else 1)
			if far < nearest then
				best, nearest = s, far
			end
		end
	end
	self.prey = if best then best.id else nil
	return best
end

local function nearestOf(points: { Vector3 }, at: Vector3): number
	local best = math.huge
	for _, p in points do
		best = math.min(best, apart(p, at))
	end
	return best
end

-- A new place to wander to: far enough from everybody dry, near enough to be seen by somebody.
local function wander(self: Brain, here: Vector3, dry: { Vector3 }): Vector3
	local w, cfg = self.water, self.cfg
	local best, bestScore = flat(here), -math.huge
	for _ = 1, 16 do
		local p = Vector3.new(self.rng:NextNumber(w.X0 + 8, w.X1 - 8), 0, self.rng:NextNumber(w.Z0 + 8, w.Z1 - 8))
		if w.wet(p.X, p.Z) then
			local far = nearestOf(dry, p)
			-- (and the way there: it must not lead past somebody's feet)
			local by = math.min(nearestOf(dry, flat(here):Lerp(p, 0.35)), nearestOf(dry, flat(here):Lerp(p, 0.7)))
			local score = 0
			if #dry > 0 then
				score -= math.max(0, self.shy - far) * 4 + math.max(0, self.shy * 0.8 - by) * 3
				score -= math.max(0, far - cfg.Leash) * 0.5
			end
			score -= math.max(0, apart(here, p) - 120) * 0.1
			if score > bestScore then
				best, bestScore = p, score
			end
		end
	end
	return best
end

function DrownedBrain.update(self: Brain, now: number, here: Vector3, facts: Facts): Action
	local cfg = self.cfg
	local S = cfg.Speeds
	local function act(state: string, goal: Vector3?, speed: number): Action
		self.state = state
		return { state = state, goal = goal, speed = speed }
	end

	if now < self.awayTill then
		return act("Away", nil, 0)
	end

	-- After a blow of its own it takes nobody.
	if now < self.restTill then
		return act("Turn", self.turnTo, S.Turn)
	end

	-- 1. Somebody is in the water.
	local prey = choose(self, here, facts.swimmers)
	if prey then
		self.noise, self.rearTill, self.way = nil, nil, nil
		if apart(prey.at, here) <= cfg.KillReach then
			self:leave(now, cfg.Away)
			local got = act("Hold", nil, 0)
			got.take = prey.id
			return got
		end
		return act("Hunt", flat(prey.at), S.Hunt)
	end

	-- 2. An arrow, a barrel.
	local lured = self.lured
	if lured then
		if now < lured.till then
			self.rearTill = nil
			-- to the thing itself first, and then round the place where it was
			if not lured.found then
				if apart(here, lured.at) >= 4 then
					return act("Lured", lured.at, S.Come)
				end
				lured.found, lured.till = true, now + cfg.Lure.Seconds
			end
			return act("Lured", round(self, here, lured.at, cfg.SearchRing), S.Roam * 1.6)
		end
		self.lured = nil
	end

	-- 3. The wheel turns (or was turned a moment ago).
	local W = cfg.Wheel
	local wheel = facts.wheel
	if wheel and wheel.hands > 0 then
		self.wheelAt = flat(wheel.at)
		self.wheelTill = now + 3.4
	end
	local ledge = self.wheelAt
	if ledge and now < self.wheelTill then
		self.noise = nil
		local rearTill = self.rearTill
		if rearTill then
			if now < rearTill then
				return act("Rear", nil, 0)
			end
			self.rearTill = nil
			self.waveAt = now + W.Between
			rest(self, now, here, ledge)
			local wave = act("Wave", nil, 0)
			wave.wave = ledge
			return wave
		end
		local far = apart(here, ledge)
		if far > W.Ring + 5 then
			self.waveAt = nil
			return act("Come", ledge, S.Come)
		end
		if not self.waveAt then
			self.waveAt = now + W.Before
		elseif now >= self.waveAt :: number then
			self.rearTill = now + W.Rear
			return act("Rear", nil, 0)
		end
		return act("Circle", round(self, here, ledge, W.Ring), S.Turn)
	elseif ledge then
		self.wheelAt, self.waveAt, self.rearTill = nil, nil, nil
	end

	-- 4. Somebody stands on what floats, and has stood there long.
	local rider: Rider?, longest = nil, cfg.Hears.After
	for _, r in facts.riders do
		if r.since >= longest and apart(r.at, here) <= cfg.Hears.Within then
			rider, longest = r, r.since
		end
	end
	if rider then
		self.way = nil
		if apart(rider.at, here) <= cfg.KnockReach then
			if rider.since >= cfg.Knock then
				rest(self, now, here, rider.at)
				local knock = act("Knock", nil, 0)
				knock.knock = rider.float
				return knock
			end
			return act("Come", flat(rider.at), S.Roam)
		end
		return act("Come", flat(rider.at), S.Come)
	end

	-- 5. Something fell in.
	local noise = self.noise
	if noise then
		if now > noise.seenTill or (noise.till and now >= noise.till) then
			self.noise = nil
		elseif apart(here, noise.at) > cfg.SearchRing + 4 then
			return act("Come", noise.at, S.Come)
		else
			if not noise.till then
				-- to the very place first: what fell in may float there still (unless a raft or a wall is before it)
				noise.near = noise.near or now
				if apart(here, noise.at) >= 4 and now - (noise.near :: number) < 0.9 then
					return act("Come", noise.at, S.Come)
				end
				noise.till = now + cfg.Search
			end
			return act("Search", round(self, here, noise.at, cfg.SearchRing), S.Roam * 1.6)
		end
	end

	-- 6. Nothing: it wanders.
	local near = nearestOf(facts.dry, here)
	local way = self.way
	if not way or now >= self.wayTill or apart(here, way) < 6 then
		way = wander(self, here, facts.dry)
		self.way, self.wayTill = way, now + 22
	end
	if near < self.shy * 0.75 then
		return act("Off", way, S.Turn)
	end
	return act("Roam", way, S.Roam)
end

return DrownedBrain
