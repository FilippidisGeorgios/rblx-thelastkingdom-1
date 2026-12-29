--!strict
--[[
	DoctorBrain
	What the big blind one DECIDES, as a plain state machine: where to walk, how fast, whom he has caught. It does not move
	anything and does not see anything; `Server/World/Trial/Doctor` tells it what he heard and which bodies are near, and
	walks him where it says.

	STATES
	  Prowl        walks his round, from stop to stop, and stands at each for a breath (`Listen`).
	  Investigate  has heard something: goes to where it was.
	  Chase        keeps hearing the same walking body close by: follows its very steps.
	  Search       arrived and found nothing: stands and listens for `SearchSeconds`, then goes back to his round.
	  Hold         has TOUCHED somebody. There is no blow and no windup (2026-12-27, the developer: "he kills at once"): the
	               one he touches is his. He stands over them for `HoldSeconds`, then goes home and begins his round again.

	THE HUNT. After the last lever he hunts (`hunt`): he is faster, his ears are sharper (Trial/Doctor), he never stands long.

	HE ONLY HEARS. A body that stands still makes nothing: he comes to the middle of the passage where the last sound was, not
	to the body. By the wall it is out of his reach (`KillReach` is less than half a passage). While he hears step after step,
	though, he goes to the very place of the last one.

	The loudest noise he remembers wins (Domain/Hearing), and his round is only what he does when there is nothing to hear.

	HE COMES AND HE GOES (2026-12-30, `Pull`). A round of random stops was seldom frightening: some never met him, others had him
	at their heels without a rest. Fear needs both, a long quiet and then his step. So where his round leads is weighed: the
	longer nobody has been near him, the surer his next stop is a few cells from somebody (he does not know it, the world does);
	and when he has been about them long enough without a catch his next stop is the farthest there is, and one can breathe.
	Nothing of this touches what he HEARS: a sound beats every round.

	Place: both places (pure; Server/Domain).
]]

local Hearing = require(script.Parent.Hearing)

local DoctorBrain = {}
DoctorBrain.__index = DoctorBrain

export type Cell = { c: number, r: number }
export type Body = { id: string, distance: number } -- a living body that can be taken, and its straight distance in studs

export type Action = {
	state: string,
	walk: Cell?, -- the cell to walk toward (nil: stand)
	at: { x: number, z: number }?, -- the very place in it, while he hears the steps
	speed: number, -- studs a second
	catch: string?, -- the id of the body he has touched, on the one update when he does
}

export type Brain = typeof(setmetatable(
	{} :: {
		cfg: any,
		noise: any,
		stops: { Cell },
		home: Cell?,
		rng: () -> number,
		lure: (() -> Cell?)?, -- a stop a few cells from somebody
		away: (() -> Cell?)?, -- a stop as far from everybody as there is
		alone: number, -- seconds since anybody was near him
		among: number, -- seconds he has been about somebody (it fades while he is alone)
		memory: Hearing.Memory,
		state: string,
		goal: Cell?,
		spot: { x: number, z: number }?,
		heardAt: number,
		timer: number,
		stopIndex: number,
		fresh: boolean,
		goHome: boolean,
		huntUntil: number,
	},
	DoctorBrain
))

local STEPS_FRESH = 1.0 -- seconds a step tells him the very place it was made

function DoctorBrain.new(cfg: any, noise: any, stops: { Cell }, home: Cell?, rng: (() -> number)?): Brain
	return setmetatable({
		cfg = cfg,
		noise = noise,
		stops = stops,
		home = home,
		rng = rng or function()
			return math.random()
		end,
		lure = nil :: any,
		away = nil :: any,
		alone = 0,
		among = 0,
		memory = Hearing.newMemory(noise.Remember),
		state = "Prowl",
		goal = nil :: any,
		spot = nil :: any,
		heardAt = -math.huge,
		timer = 0,
		stopIndex = 0,
		fresh = false,
		goHome = false,
		huntUntil = -math.huge,
	}, DoctorBrain)
end

-- The world says: this was heard (it has already been checked against the plan).
function DoctorBrain.hear(self: Brain, noise: Hearing.Noise, now: number)
	if self.state == "Hold" then
		return -- he has what he wanted
	end
	if Hearing.hear(self.memory, noise, now) then
		self.fresh = true
	end
end

-- He hunts for this many seconds from now.
function DoctorBrain.hunt(self: Brain, seconds: number, now: number)
	self.huntUntil = now + seconds
	if self.state == "Search" or self.state == "Listen" then
		self.timer = 0
	end
end

function DoctorBrain.hunting(self: Brain, now: number): boolean
	return now < self.huntUntil
end

-- He cannot get where he wanted to go: he stands and listens.
function DoctorBrain.giveUp(self: Brain)
	self.goal, self.spot = nil, nil
	self.state = "Search"
	self.timer = self.cfg.SearchSeconds
	Hearing.forgetAll(self.memory)
end

local function same(a: Cell?, b: Cell): boolean
	return a ~= nil and a.c == b.c and a.r == b.r
end

-- The world says, now and then: this far along the passages is whoever is nearest to him (nil: nobody can be walked to).
function DoctorBrain.company(self: Brain, studs: number?, dt: number)
	local pull = self.cfg.Pull
	if studs and studs <= pull.Near then
		self.alone = 0
		self.among += dt
	else
		self.alone += dt
		self.among = math.max(0, self.among - dt * pull.Forget)
	end
end

-- How likely it is that his next stop is near somebody (0..1).
function DoctorBrain.drawn(self: Brain, now: number): number
	if self:hunting(now) then
		return 1
	end
	local pull = self.cfg.Pull
	return pull.Least + (pull.Most - pull.Least) * math.clamp(self.alone / pull.Lonely, 0, 1)
end

function DoctorBrain.nextStop(self: Brain, now: number): Cell?
	if self.goHome and self.home then
		self.goHome = false
		return self.home
	end
	if self.away and self.among >= self.cfg.Pull.Enough and not self:hunting(now) then
		self.among = 0
		local cell = self.away()
		if cell then
			return cell
		end
	end
	if self.lure and self.rng() < self:drawn(now) then
		local cell = self.lure()
		if cell then
			return cell
		end
	end
	if #self.stops == 0 then
		return nil
	end
	-- not the one he is at: a random one of the others
	local n = #self.stops
	local pick = 1
	if n > 1 then
		pick = 1 + math.min(n - 2, math.floor(self.rng() * (n - 1)))
		if self.stopIndex > 0 and pick >= self.stopIndex then
			pick += 1
		end
	end
	self.stopIndex = pick
	return self.stops[pick]
end

--[[
	One step of thought. `here`: the cell he is in. `arrived`: he stands in the middle of it (or on the spot he was going to).
]]
function DoctorBrain.update(self: Brain, dt: number, now: number, here: Cell, bodies: { Body }, arrived: boolean?): Action
	local cfg = self.cfg
	local there = arrived ~= false
	local hunting = self:hunting(now)

	if self.state == "Hold" then
		self.timer -= dt
		if self.timer > 0 then
			return { state = "Hold", speed = 0 }
		end
		self.state = "Prowl"
		self.goal, self.spot = nil, nil
		self.goHome = true
		self.fresh = false
		self.huntUntil = -math.huge
		Hearing.forgetAll(self.memory)
	end

	-- a touch
	local close: Body? = nil
	for _, b in bodies do
		if close == nil or b.distance < close.distance then
			close = b
		end
	end
	if close and close.distance <= cfg.KillReach then
		self.state = "Hold"
		self.timer = cfg.HoldSeconds
		self.goal, self.spot = nil, nil
		return { state = "Hold", speed = 0, catch = close.id }
	end

	-- something heard
	if self.fresh then
		self.fresh = false
		local noise = Hearing.recall(self.memory, now)
		if noise then
			self.goal = { c = noise.c, r = noise.r }
			self.spot = nil
			local steps = math.abs(noise.c - here.c) + math.abs(noise.r - here.r)
			if noise.kind == "step" and steps <= cfg.ChaseCells then
				self.state = "Chase"
				self.heardAt = now
				if noise.x and noise.z then
					self.spot = { x = noise.x :: number, z = noise.z :: number }
				end
			else
				self.state = "Investigate"
			end
		end
	end

	if self.state == "Chase" or self.state == "Investigate" then
		local goal = self.goal
		local spot = if self.state == "Chase" and now - self.heardAt <= STEPS_FRESH then self.spot else nil
		if goal == nil or (same(goal, here) and there and spot == nil) then
			self.state = "Search"
			self.timer = if hunting then cfg.ListenSeconds else cfg.SearchSeconds
			self.goal, self.spot = nil, nil
			Hearing.forgetAll(self.memory)
			return { state = "Search", speed = 0 }
		end
		local speed = if hunting then cfg.Speeds.Hunt elseif self.state == "Chase" then cfg.Speeds.Chase else cfg.Speeds.Investigate
		return { state = self.state, walk = goal, at = spot, speed = speed }
	end

	if self.state == "Search" or self.state == "Listen" then
		self.timer -= dt
		if self.timer <= 0 then
			self.state = "Prowl"
			self.goal = nil
		else
			return { state = self.state, speed = 0 }
		end
	end

	-- Prowl: walk the round
	if self.goal == nil then
		self.goal = self:nextStop(now)
		if self.goal == nil then
			return { state = "Prowl", speed = 0 }
		end
	end
	local goal = self.goal :: Cell
	if same(goal, here) and there then
		self.state = "Listen"
		self.timer = if hunting then 0.6 else cfg.ListenSeconds
		self.goal = nil
		return { state = "Listen", speed = 0 }
	end
	return { state = "Prowl", walk = goal, speed = if hunting then cfg.Speeds.Investigate else cfg.Speeds.Prowl }
end

return DoctorBrain
