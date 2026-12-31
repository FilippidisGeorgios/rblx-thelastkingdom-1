--!strict
--[[
	OverseerBrain
	What the Overseer of the Great Pit does next (docs/systems/GreatPit.md §The Overseer). Pure: it is told the time, where the cart
	is and who is stone, and answers with a new state for him (Shared/World/Lamp), or with nothing when he goes on as he was.

	He never sees anybody with his eyes. Four things move him from his round:
	  * somebody is STONE: he comes and fetches them;
	  * a NOISE (the winch, the bridge, stones that fall): the light swings there and stays a while;
	  * whom he came for is GONE: he searches the ledge;
	  * NOTHING MOVES for a long time, or something very loud has come down (`looks`): he goes and looks where they are.
	And from the second stretch of the road on he cheats: once in a few rounds the light goes past them, stops, and comes back.

	Where it belongs: scripts/Server/Domain (pure). Used by World/Trial/Overseer; proved by scripts/Tests/Overseer.spec.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lamp = require(ReplicatedStorage.Shared.World.Lamp)

local OverseerBrain = {}
OverseerBrain.__index = OverseerBrain

local TAU = math.pi * 2

-- one of the living: where they are, where on the road that is, whether they are stone
export type Soul = { id: string, at: Vector3, s: number, stone: boolean }
export type Told = { cart: number, stretch: number, souls: { Soul } }
export type Act = { state: Lamp.State?, take: string?, say: string? }

type Self = {
	P: any,
	road: any,
	shape: any,
	rng: () -> number,
	quick: number,
	state: Lamp.State,
	sign: number, -- which way round he goes
	prey: string?,
	noiseAt: Vector3?,
	noiseSince: number,
	stays: number, -- until when he keeps the light on a noise
	stirred: number, -- when something last moved
	curious: boolean, -- he will go and look, as soon as he has nothing else to do
	red: boolean,
	kneels: boolean,
	stretch: number,
	-- the cheat
	passes: number,
	every: number,
	was: number?,
	halts: number?, -- degrees past the cart at which he stops
	pause: number, -- how long he stands now
	leg: number?, -- how far (radians) he goes back
	legFrom: number,
	then_: number, -- which way he goes after he has stood
}
export type Brain = typeof(setmetatable({} :: Self, OverseerBrain))

local function between(range: { number }, roll: number): number
	return range[1] + (range[2] - range[1]) * roll
end

function OverseerBrain.new(P: any, road: any, shape: any, rng: () -> number, quick: number?): Brain
	local home = Lamp.home(P)
	local yaw = math.rad(-52) -- his back to the gate
	local state: Lamp.State = {
		mode = "Still",
		t = 0,
		yaw = yaw,
		from = home,
		lamp = Vector3.new(home.X, P.Lamp.High, home.Z) + Lamp.way(yaw) * P.Lamp.Before,
	}
	return setmetatable({
		P = P,
		road = road,
		shape = shape,
		rng = rng,
		quick = quick or 1,
		state = state,
		sign = -1,
		noiseSince = -math.huge,
		stays = 0,
		stirred = 0,
		curious = false,
		red = false,
		kneels = false,
		stretch = 1,
		passes = 0,
		every = P.Lamp.Cheats.Every[1],
		pause = 0,
		legFrom = 0,
		then_ = -1,
	} :: Self, OverseerBrain)
end

local function height(self: Brain, told: Told): number
	return self.road:at(told.cart).Position.Y
end

function OverseerBrain.spin(self: Brain): number
	local l = self.P.Lamp
	local seconds = if self.red then l.Red else l.Rounds[math.clamp(self.stretch, 1, #l.Rounds)]
	return TAU / seconds * self.quick
end

-- He begins something new, from wherever he is at this moment.
local function go(self: Brain, now: number, cartY: number, mode: string, more: { [string]: any }?): Lamp.State
	local p = Lamp.pose(self.P, self.road, self.state, now, cartY)
	local new: any = {
		mode = mode,
		t = now,
		yaw = Lamp.wrap(p.yaw),
		from = p.feet,
		lamp = p.lamp,
		red = if self.red then true else nil,
	}
	if more then
		for key, value in more do
			new[key] = value
		end
	end
	self.state = new
	return new
end

local function round(self: Brain, now: number, cartY: number, sign: number?): Act
	self.sign = sign or self.sign
	self.was = nil
	return { state = go(self, now, cartY, "Round", { spin = self:spin() * self.sign }) }
end

--==========================================================================
-- WHAT THE TRIAL TELLS HIM
--==========================================================================
-- The first showing: he begins to turn, and the light is at `at` after so many seconds.
function OverseerBrain.show(self: Brain, now: number, at: Vector3, seconds: number, cart: number): Lamp.State
	local cartY = self.road:at(cart).Position.Y
	local d = Lamp.wrap(Lamp.azimuth(self.P, at) - self.state.yaw)
	if d > 0 then
		d -= TAU
	end
	self.stirred = now
	self.sign = -1
	return go(self, now, cartY, "Round", { spin = d / math.max(0.5, seconds - 0.25) })
end

-- From now on he goes round as he always does.
function OverseerBrain.begin(self: Brain, now: number, cart: number): Lamp.State
	self.stirred = now
	return round(self, now, self.road:at(cart).Position.Y).state :: Lamp.State
end

function OverseerBrain.noise(self: Brain, at: Vector3, now: number)
	self.noiseAt = at
	self.noiseSince = now
	self.stirred = now
end

-- Something has made him wonder: he comes and looks, when the light has done with the noise.
function OverseerBrain.looks(self: Brain)
	self.curious = true
end

-- Something moves: the cart, a wheel, a rope.
function OverseerBrain.stirs(self: Brain, now: number)
	self.stirred = now
end

function OverseerBrain.turnsRed(self: Brain, now: number, cart: number): Lamp.State
	self.red = true
	self.stirred = now
	self.leg, self.halts = nil, nil
	-- (away from the cart at first, so that whoever has lit the fuse sees it come)
	local cartY = self.road:at(cart).Position.Y
	if self.state.mode == "Take" or self.state.mode == "Fetch" then
		self.state.red = true
		return self.state
	end
	return round(self, now, cartY, 1).state :: Lamp.State
end

-- They are in the tunnel: as soon as his hands are free he kneels down before it.
function OverseerBrain.kneel(self: Brain)
	self.kneels = true
end

function OverseerBrain.ride(self: Brain, now: number, cart: number): Lamp.State
	return go(self, now, self.road:at(cart).Position.Y, "Ride")
end

function OverseerBrain.gone(self: Brain, now: number, cart: number): Lamp.State
	return go(self, now, self.road:at(cart).Position.Y, "Gone")
end

--==========================================================================
-- WHAT HE DOES
--==========================================================================
local function byId(souls: { Soul }, id: string?): Soul?
	for _, soul in souls do
		if soul.id == id then
			return soul
		end
	end
	return nil
end

-- Of those who are stone, the one nearest to his lamp.
local function nearestStone(souls: { Soul }, lamp: Vector3, within: number?): Soul?
	local best, found = within or math.huge, nil :: Soul?
	for _, soul in souls do
		if soul.stone then
			local far = (soul.at - lamp).Magnitude
			if far < best then
				best, found = far, soul
			end
		end
	end
	return found
end

local function fetch(self: Brain, now: number, cartY: number, soul: Soul, say: string?): Act
	self.leg, self.halts = nil, nil
	-- (he is there already and looks for them)
	local there = self.state.mode == "Search" and (Lamp.pose(self.P, self.road, self.state, now, cartY).lamp - soul.at).Magnitude < self.P.Lamp.Close + 6
	return {
		state = go(self, now, cartY, "Fetch", { s = soul.s, stand = Lamp.stand(self.P, self.shape, soul.at), there = if there then true else nil }),
		say = say,
	}
end

function OverseerBrain.update(self: Brain, now: number, told: Told): Act
	local P, st = self.P, self.state
	local l = P.Lamp
	local mode = st.mode
	if mode == "Still" or mode == "Kneel" or mode == "Ride" or mode == "Gone" then
		return {}
	end
	local dt = now - st.t
	local cartY = height(self, told)
	local pose = Lamp.pose(P, self.road, st, now, cartY)
	local roams = mode == "Round" or mode == "Halt" or mode == "Point"

	if self.kneels and (roams or mode == "Search" or mode == "Back") then
		self.red = true
		return { state = go(self, now, cartY, "Kneel") }
	end

	-- somebody is stone: everything else can wait
	if roams or (mode == "Back" and dt > 0.8) or (mode == "Search" and dt > 0.6) then
		local soul = nearestStone(told.souls, pose.lamp)
		if soul then
			self.prey = soul.id
			self.stirred = now
			return fetch(self, now, cartY, soul)
		end
	end

	if mode == "Fetch" then
		local prey = byId(told.souls, self.prey)
		if self.prey and not (prey and prey.stone) then
			-- gone, or free again. Another one near by will do
			local other = nearestStone(told.souls, Lamp.ledge(P, self.road, st.s or 0), 34)
			if other then
				self.prey = other.id
				return fetch(self, now, cartY, other)
			end
			self.prey = nil
			if pose.near then
				return { state = go(self, now, cartY, "Search", { s = st.s }) }
			end
			return { state = go(self, now, cartY, "Back") }
		end
		if dt >= Lamp.comes(P, st) then
			if prey and Lamp.reaches(P, self.road, self.shape, st.s or 0) then
				self.prey = nil
				return { state = go(self, now, cartY, "Take", { s = st.s }), take = prey.id }
			end
			-- (he only came to look, or his mast is too short)
			self.prey = nil
			return { state = go(self, now, cartY, "Search", { s = st.s }) }
		end
		return {}
	end

	if mode == "Take" then
		return if dt >= l.Take then { state = go(self, now, cartY, "Back") } else {}
	end
	if mode == "Search" then
		return if dt >= l.Search.Seconds then { state = go(self, now, cartY, "Back") } else {}
	end
	if mode == "Back" then
		if dt < Lamp.returns(P, st) then
			return {}
		end
		self.stirred = math.max(self.stirred, now - l.Bored * 0.6)
		-- away from the cart first
		local d = Lamp.wrap(Lamp.azimuth(P, self.road:at(told.cart).Position) - pose.yaw)
		return round(self, now, cartY, if d > 0 then -1 else 1)
	end

	-- a noise
	local noise = self.noiseAt
	if noise and now - self.noiseSince < 1.2 and not self.red then
		local to = Lamp.azimuth(P, noise)
		if mode ~= "Point" or math.abs(Lamp.wrap(to - (st.to or 0))) > 0.35 then
			self.stays = now + l.Point.Swing + l.Point.Stay
			self.leg, self.halts = nil, nil
			self.noiseAt = nil
			return { state = go(self, now, cartY, "Point", { to = to }), say = "Heard" }
		end
		self.stays = math.max(self.stays, now + l.Point.Stay)
		self.noiseAt = nil
	end
	if mode == "Point" then
		return if now >= self.stays then round(self, now, cartY) else {}
	end

	-- the look back
	if mode == "Halt" then
		if dt < self.pause then
			return {}
		end
		return round(self, now, cartY, self.then_)
	end

	-- he goes round (faster on the next stretch)
	if self.stretch ~= told.stretch and not self.leg then
		self.stretch = told.stretch
		return round(self, now, cartY)
	end

	-- nothing moves, or he wonders
	if (self.curious or now - self.stirred > l.Bored) and #told.souls > 0 and not self.red then
		self.curious = false
		local place = self.road:at(told.cart).Position
		local best, found = math.huge, told.souls[1]
		for _, soul in told.souls do
			local far = (soul.at - place).Magnitude
			if far < best then
				best, found = far, soul
			end
		end
		self.stirred = now
		self.prey = nil
		return fetch(self, now, cartY, found, "Looks")
	end

	-- he cheats
	local cheats = l.Cheats
	if self.leg then
		if math.abs(pose.yaw - self.legFrom) >= self.leg then
			self.leg = nil
			self.passes, self.every = 0, math.round(between(cheats.Every, self.rng()))
			if self.rng() >= cheats.Turns then
				self.pause, self.then_ = cheats.Again, -self.sign
				return { state = go(self, now, cartY, "Halt", { spin = self:spin() * self.sign }) }
			end
		end
		return {}
	end
	if self.red or self.stretch < cheats.From then
		return {}
	end
	local rel = Lamp.wrap(pose.yaw - Lamp.azimuth(P, self.road:at(told.cart).Position)) * self.sign
	local was = self.was
	self.was = rel
	if was and was < 0 and rel >= 0 and rel - was < 1 then
		self.passes += 1
		if self.passes >= self.every then
			self.halts = math.rad(between(cheats.Past, self.rng()))
		end
	end
	if self.halts and rel >= self.halts and rel < 2.4 then
		self.leg = rel + math.rad(between(cheats.Beyond, self.rng()))
		self.halts = nil
		self.pause, self.then_ = cheats.Halt, -self.sign
		local state = go(self, now, cartY, "Halt", { spin = self:spin() * self.sign })
		self.legFrom = Lamp.wrap(pose.yaw)
		return { state = state }
	end
	return {}
end

return OverseerBrain
