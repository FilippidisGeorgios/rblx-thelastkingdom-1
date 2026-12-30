--!strict
--[[
	HuntsmanBrain
	What the Huntsman of the King's Wood DECIDES (docs/systems/Forest.md), as plain rules. It moves nothing and casts no rays:
	the world (Server/World/Trial/Huntsman) tells it who is in the wood and whether anybody is looking at him, and walks the
	body where it says.

	THE RULE (2026-12-27, the developer: "he sees you and simply comes to kill you, there is nothing interesting"):
	  HE MOVES ONLY WHEN NOBODY IS LOOKING AT HIM. Look at him and he is a dead thing standing between the trees. Look away,
	  or let a trunk come between, and he walks. One pair of eyes holds him for everybody.

	AND THE FOUR THINGS THAT GO WITH IT
	  * A burning fire's light is safe: he stands at its edge and waits (`Lurk`).
	  * He is slower than a walking body, always: you can walk away from him. What you cannot do is stand still with your back
	    to him. Each fire that is lit makes him quicker (`Speeds.Stalk`).
	  * Nobody can stare for ever: after `Gutter.After` seconds with him near, the lantern gutters for a breath and in that
	    breath he comes a few steps nearer (never nearer than `Gutter.Nearest`: a stare alone never kills).
	  * After he has had somebody he goes away (`Away`) for a while. Nobody sees him go: whoever looks holds him, and in the
	    moment when nobody looks he is gone.

	AND WHAT THE WOOD MAY ASK OF HIM (2026-12-30; Trial/Forest, Trial/Huntsman)
	  * `gentle`: for some seconds he takes nobody and comes only so near (he has walked up behind somebody who lights a fire).
	  * `waitSeen`: he stands where he was put until somebody has looked at him.
	  * `vanish`: he is gone, for so long. `back`: he is here again, now.

	STATES
	  Away    gone: at the far end of the wood until the time is up.
	  Wait    he stands and looks at them, and does not come.
	  Still   somebody is looking at him (or has just looked away: `Wake`).
	  Gutter  the breath in which the lantern is out.
	  Stalk   nobody looks: he walks to the nearest body that is not in a fire's light.
	  Lurk    everybody is in the firelight: he stands at its edge.
	  Rest    nobody is in the wood.

	Place: both places (pure; Server/Domain).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sight = require(ReplicatedStorage.Shared.World.Sight)

local HuntsmanBrain = {}
HuntsmanBrain.__index = HuntsmanBrain

export type Target = { id: string, at: Vector3, safe: boolean } -- safe: in the light of a burning fire
export type Action = {
	state: string,
	goal: Vector3?, -- where to walk (nil: stand)
	speed: number,
	face: Vector3?, -- where to look while standing
	gone: boolean?, -- nobody looks: he is at `goal` in one moment, without the way between
	gutter: boolean?, -- the lanterns go out now (true once)
	take: string?, -- he has touched this one
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function apart(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

--[[
	Whether somebody with their eyes at `eye`, looking along `look`, has him (standing at `him`) before them. Pure: the clear
	line between the two is the world's to say.
]]
HuntsmanBrain.inView = Sight.has

export type Brain = typeof(setmetatable(
	{} :: {
		cfg: any,
		hides: { Vector3 },
		state: string,
		lit: number,
		away: number, -- seconds he stays gone
		hide: Vector3?,
		target: string?,
		lastSeenAt: number, -- when somebody last had him in view
		stared: number, -- how long they have been looking at him, near
		gutterLeft: number,
		gentleNear: number, -- so near he comes, and no nearer
		gentleTill: number, -- until then he takes nobody
		only: string?, -- and goes for this one alone
		waitTill: number, -- he stands until somebody has looked at him, or until then
	},
	HuntsmanBrain
))

-- `hides`: the far places he goes away to.
function HuntsmanBrain.new(cfg: any, hides: { Vector3 }): Brain
	return setmetatable({
		cfg = cfg,
		hides = hides,
		state = "Away",
		lit = 0,
		away = cfg.FirstSeconds,
		hide = nil,
		target = nil,
		lastSeenAt = -math.huge,
		stared = 0,
		gutterLeft = 0,
		gentleNear = 0,
		gentleTill = -math.huge,
		only = nil,
		waitTill = -math.huge,
	}, HuntsmanBrain)
end

-- How many fires burn: he is quicker with each.
function HuntsmanBrain.setLit(self: Brain, n: number)
	self.lit = n
end

function HuntsmanBrain.stalkSpeed(self: Brain): number
	local steps = self.cfg.Speeds.Stalk
	return steps[math.clamp(self.lit + 1, 1, #steps)]
end

-- He goes away: to the hide farthest from everybody.
function HuntsmanBrain.leave(self: Brain, here: Vector3, targets: { Target })
	self.state = "Away"
	self.away = self.cfg.AwaySeconds
	self.target = nil
	self.stared = 0
	self.gutterLeft = 0
	local best, bestD = nil :: Vector3?, -1
	for _, h in self.hides do
		local d = math.huge
		for _, t in targets do
			d = math.min(d, apart(h, t.at))
		end
		if #targets == 0 then
			d = apart(h, here)
		end
		if d > bestD then
			best, bestD = h, d
		end
	end
	self.hide = best
end

-- He goes away for `seconds`, from the moment when nobody looks at him.
function HuntsmanBrain.vanish(self: Brain, here: Vector3, targets: { Target }, seconds: number)
	self:leave(here, targets)
	self.away = seconds
end

-- He is here again, before his time is up (the wood wants him somewhere).
function HuntsmanBrain.back(self: Brain)
	if self.state == "Away" then
		self.state = "Still"
	end
	self.away = 0
	self.hide = nil
	self.gutterLeft = 0
end

-- For `seconds` from `now` on he takes nobody and comes no nearer than `near` studs; `only`: he goes for this one, wherever they are.
function HuntsmanBrain.gentle(self: Brain, near: number, seconds: number, now: number, only: string?)
	self.gentleNear = near
	self.gentleTill = now + seconds
	self.only = only
end

-- He stands where he is until somebody has looked at him (or `seconds` are over).
function HuntsmanBrain.waitSeen(self: Brain, seconds: number, now: number)
	self.waitTill = now + seconds
end

-- The one he goes for: the nearest who is not in the firelight; he does not change his mind for a few steps.
local function choose(self: Brain, here: Vector3, targets: { Target }, only: string?): Target?
	local best: Target? = nil
	local bestD = math.huge
	if only then
		for _, t in targets do
			if t.id == only then
				return t
			end
		end
	end
	for _, t in targets do
		if not t.safe then
			local d = apart(t.at, here) - (if t.id == self.target then 12 else 0)
			if d < bestD then
				best, bestD = t, d
			end
		end
	end
	return best
end

local function nearest(here: Vector3, targets: { Target }): (Target?, number)
	local best: Target? = nil
	local bestD = math.huge
	for _, t in targets do
		local d = apart(t.at, here)
		if d < bestD then
			best, bestD = t, d
		end
	end
	return best, bestD
end

--[[
	`watched`: somebody has him in view along a clear line. `here`: his feet. `targets`: the living who are in the wood.
]]
function HuntsmanBrain.update(self: Brain, dt: number, now: number, here: Vector3, watched: boolean, targets: { Target }): Action
	local cfg = self.cfg

	if self.state == "Away" then
		local hide = self.hide
		local there = not hide or apart(hide, here) <= 4
		if not there and watched then
			return { state = "Away", speed = 0 } -- (nobody sees him go; and the time begins when he is gone)
		end
		self.away -= dt
		if self.away > 0 then
			if there then
				return { state = "Away", speed = 0 }
			end
			return { state = "Away", goal = hide, speed = cfg.Speeds.Away, gone = true }
		end
		self.state = "Still"
	end
	local gentle = now < self.gentleTill

	local near, nearD = nearest(here, targets)
	if not near then
		self.state = "Rest"
		self.stared = 0
		return { state = "Rest", speed = 0 }
	end

	-- walked into: a touch is a touch, whoever is looking
	if not near.safe and nearD <= cfg.TouchReach and not gentle then
		return { state = self.state, speed = 0, take = near.id }
	end

	local target = choose(self, here, targets, if gentle then self.only else nil)
	self.target = target and target.id

	-- the breath in which the lantern is out
	if self.gutterLeft > 0 then
		self.gutterLeft -= dt
		self.state = "Gutter"
		if target and apart(target.at, here) > math.max(cfg.Gutter.Nearest, if gentle then self.gentleNear else 0) then
			return { state = "Gutter", goal = target.at, speed = cfg.Gutter.Speed }
		end
		return { state = "Gutter", speed = 0 }
	end

	if watched then
		self.lastSeenAt = now
		self.waitTill = -math.huge
		self.state = "Still"
		if target and nearD <= cfg.Gutter.Within then
			self.stared += dt
			if self.stared >= cfg.Gutter.After then
				self.stared = 0
				self.gutterLeft = cfg.Gutter.Seconds
				return { state = "Still", speed = 0, gutter = true }
			end
		else
			self.stared = math.max(0, self.stared - dt)
		end
		return { state = "Still", speed = 0 }
	end
	self.stared = math.max(0, self.stared - dt * 0.5)

	-- a glance away is forgiven
	if now - self.lastSeenAt < cfg.Wake then
		self.state = "Still"
		return { state = "Still", speed = 0 }
	end

	if now < self.waitTill then
		self.state = "Wait"
		return { state = "Wait", speed = 0, face = near.at }
	end

	if not target then
		self.state = "Lurk"
		return { state = "Lurk", goal = near.at, speed = self:stalkSpeed() }
	end

	self.state = "Stalk"
	local d = apart(target.at, here)
	if gentle and d <= self.gentleNear then
		self.state = "Wait"
		return { state = "Wait", speed = 0, face = target.at }
	end
	if d <= cfg.KillReach then
		return { state = "Stalk", speed = 0, take = target.id }
	end
	return { state = "Stalk", goal = target.at, speed = if d > cfg.FarBeyond then cfg.Speeds.Far else self:stalkSpeed() }
end

return HuntsmanBrain
