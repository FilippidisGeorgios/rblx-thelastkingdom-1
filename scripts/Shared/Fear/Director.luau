--!strict
--[[
	Fear.Director (2026-12-30)
	WHEN something frightens a player, and WHICH thing. The developer: "ten times more frightening", "enough jump scares, from where
	you do not expect it", "hard for the nerves". What makes a fright work is not the fright but the waiting before it, so this
	is a clock of dread and not a list of traps in fixed places:

	  * DREAD fills up while nothing happens: slowly, quicker for somebody who is alone, or stands still, or creeps. A small
	    fright needs a little of it, a big one all of it. So the longer it is quiet, the bigger the thing that ends it.
	  * AFTER ONE there is always peace, longer after a bigger one, and never of the same length: nobody can count it out.
	  * MOST ARE NOTHING. A step, a scrape, a breath, and nothing comes of it. That is what makes the next one work.
	  * A HUSH comes before a big one: for a few seconds every sound of the place goes away. Whoever has played for an hour knows
	    what that means, and it is worse for them.
	  * SOMETIMES IT COMES LATE: the sounds come back, the shoulders go down, and THEN it comes. And SOMETIMES IT DOES NOT COME AT
	    ALL: one hush in five ends in nothing, so nobody ever learns what a silence means.
	  * SOME BELONG TO A PLACE, not to the clock (weight 0): a face at the end of a passage, somebody behind you when you put a page
	    down. When their place comes before the player, the Director is only asked whether this is a moment for it (`offer`).
	  * NEVER THE SAME ONE TWICE RUNNING, and the more often one has come the seldomer it comes.
	  * IT KEEPS OUT OF THE WAY: nothing in a fight, nothing while the hunter himself is near (he is the fright then), nothing
	    while the hands are at a lever or a page is being read, nothing in the first seconds of a place.

	Pure: it is told the time and what is so (`facts`) and answers what is to happen. It makes no sound and no part. One for each
	player, on their own machine (Client/Controllers/FrightController); the numbers are configs/Frights.

	Location: ReplicatedStorage.Shared.Fear.Director
]]

local Director = {}
Director.__index = Director

-- What must be so for one to come: true or false: exactly that; a number: at least that; { most = n }: at most that.
export type Needs = { [string]: any }

export type Kind = {
	size: string, -- "small", "mid" or "big"
	weight: number, -- how often, beside the others of its size; 0: the clock never brings it, only its place does (`offer`)
	most: number?, -- how many times in one visit
	from: number?, -- not before so many seconds of a visit
	needs: Needs?,
}

export type Rules = {
	Quiet: number, -- seconds of peace when a place is entered
	Fill: number, -- seconds until the dread is full, for somebody who walks among others
	Alone: number, -- times as quick for somebody who is alone
	Slow: number, -- times as quick for somebody who stands still or creeps
	Need: { [string]: number }, -- how full it must be for one of each size
	Lean: { [string]: number }, -- when one of a size may come: how surely it is that one and not a smaller one
	Left: { [string]: number }, -- how much of the dread is left after one
	Rest: { [string]: { number } }, -- seconds of peace after one: from, to
	Hush: { number }, -- seconds of silence before a big one: from, to
	Wait: number, -- and so many more, if nothing fits at that moment
	Late: number, -- how often it comes only after the sounds are back
	LateBy: { number }, -- by how many seconds: from, to
	Stale: number, -- its weight times this for every time it has come
	Empty: number, -- how many hushes end in nothing (0..1)
	EmptyLeft: number, -- how much of the dread such a one leaves
	Spare: number, -- something real (the hunter near, a fight) leaves half of the dread, and never less than this
	Gap: number, -- seconds between a loud one (mid, big) and the next that belongs to a place
	GapSure: number, -- the same for one that is certain to come
	GapSmall: number, -- and for a small one, after anything at all
}

export type Facts = { [string]: any }

type Coming = {
	at: number, -- not before
	till: number, -- and not after
	asked: boolean, -- it is settled whether it comes late
	calm: boolean, -- the sounds are back already
	empty: boolean, -- nothing comes of it
}

type State = {
	rules: Rules,
	kinds: { [string]: Kind },
	names: { string },
	random: () -> number,
	began: number,
	last: string?,
	restUntil: number,
	coming: Coming?,
	count: { [string]: number },
	dread: number,
	any: number, -- when the last one of all came
	loud: number, -- and the last that was more than small
	held: boolean, -- only small ones: something waits in this very room
}
export type Director = typeof(setmetatable({} :: State, Director))

export type Say = {
	fright: string?, -- this one, now
	hush: number?, -- everything goes quiet for so long; something comes after it
	calm: boolean?, -- the hush is over, whatever comes of it
}

local SIZES = { "big", "mid", "small" }

-- `random` gives 0..1 (a test gives its own).
function Director.new(rules: Rules, kinds: { [string]: Kind }, now: number, random: () -> number): Director
	local names: { string } = {}
	for name in kinds do
		table.insert(names, name)
	end
	table.sort(names) -- (the order of a table is not the same twice)
	return setmetatable({
		rules = rules,
		kinds = kinds,
		names = names,
		random = random,
		began = now,
		last = nil,
		restUntil = now + rules.Quiet,
		coming = nil,
		count = {},
		dread = 0,
		any = -math.huge,
		loud = -math.huge,
		held = false,
	} :: State, Director)
end

-- Is `facts` what `needs` asks for?
function Director.meets(needs: Needs?, facts: Facts): boolean
	if not needs then
		return true
	end
	for name, want in needs do
		local is = facts[name]
		if type(want) == "boolean" then
			if (is == true) ~= want then
				return false
			end
		elseif type(want) == "number" then
			if type(is) ~= "number" or is < want then
				return false
			end
		elseif type(is) == "number" and is > want.most then
			return false
		end
	end
	return true
end

local function between(self: Director, range: { number }): number
	return range[1] + (range[2] - range[1]) * self.random()
end

-- May this one come at all in this visit, now? (Whether it FITS, here and at this moment, is `meets`.)
local function allowed(self: Director, name: string, now: number): boolean
	local kind = self.kinds[name]
	if kind.weight <= 0 then
		return false
	end
	if name == self.last or (kind.most and (self.count[name] or 0) >= kind.most) then
		return false
	end
	return not (kind.from and now - self.began < kind.from)
end

-- One of this size that may come and fits, by weight; nil: none.
local function pick(self: Director, size: string, now: number, facts: Facts): string?
	local total = 0
	local able: { { id: string, w: number } } = {}
	for _, name in self.names do
		local kind = self.kinds[name]
		if kind.size == size and allowed(self, name, now) and Director.meets(kind.needs, facts) then
			local w = kind.weight * self.rules.Stale ^ (self.count[name] or 0)
			total += w
			table.insert(able, { id = name, w = w })
		end
	end
	if total <= 0 then
		return nil
	end
	local at = self.random() * total
	for _, one in able do
		at -= one.w
		if at < 0 then
			return one.id
		end
	end
	return able[#able].id
end

local function anyOf(self: Director, size: string, now: number): boolean
	for _, name in self.names do
		if self.kinds[name].size == size and allowed(self, name, now) then
			return true
		end
	end
	return false
end

--[[
	Told five times a second or so. `busy`: this is no moment for anything (a fight, the hunter near, hands at work, a page being
	read, caught). Answers with what is to happen now, if anything.
]]
function Director.update(self: Director, dt: number, now: number, facts: Facts, busy: boolean): Say
	local rules = self.rules
	local coming = self.coming
	if busy then
		-- what was about to come does not come; the dread stays as it is
		self.restUntil = math.max(self.restUntil, now + rules.Rest.small[1])
		self.coming = nil
		return if coming and not coming.calm then { calm = true } else {}
	end

	local by = 1
	if facts.alone then
		by *= rules.Alone
	end
	if facts.slow then
		by *= rules.Slow
	end
	self.dread = math.min(1, self.dread + dt * by / rules.Fill)

	if coming then
		if now < coming.at then
			return {}
		end
		if coming.empty then
			self.coming = nil
			self.dread *= rules.EmptyLeft
			self.restUntil = now + between(self, rules.Rest.small)
			return { calm = true }
		end
		if not coming.asked then
			coming.asked = true
			if self.random() < rules.Late then
				-- the sounds come back; it is not over
				coming.calm = true
				coming.at = now + between(self, rules.LateBy)
				coming.till = coming.at + rules.Wait
				return { calm = true }
			end
		end
		local name = pick(self, "big", now, facts)
		if name then
			self.coming = nil
			return { fright = name, calm = if coming.calm then nil else true }
		end
		if now >= coming.till then
			self.coming = nil
			self.restUntil = now + rules.Rest.small[1]
			return if coming.calm then {} else { calm = true }
		end
		return {} -- nothing fits yet (a corner, a wall at the back): the hush goes on until something does
	end

	if now < self.restUntil then
		return {}
	end

	for _, size in SIZES do
		if self.held and size ~= "small" then
			continue
		end
		if self.dread >= rules.Need[size] and (size == "small" or self.random() < rules.Lean[size]) then
			if size == "big" then
				if anyOf(self, "big", now) then
					local hush = between(self, rules.Hush)
					self.coming = { at = now + hush, till = now + hush + rules.Wait, asked = false, calm = false, empty = self.random() < rules.Empty }
					return { hush = hush }
				end
			else
				local name = pick(self, size, now, facts)
				if name then
					return { fright = name }
				end
			end
		end
	end
	-- nothing fits here: ask again in a moment, not five times a second (that would make every chance a certainty)
	self.restUntil = now + 1
	return {}
end

--[[
	It happened (`played`), or there was no room for it after all. Only what has really happened spends the dread; what could not
	come is not tried again at once.
]]
function Director.after(self: Director, name: string, now: number, played: boolean)
	local rules = self.rules
	self.last = name
	if not played then
		self.restUntil = now + 2
		return
	end
	local size = self.kinds[name].size
	self.count[name] = (self.count[name] or 0) + 1
	self.any = now
	if size ~= "small" then
		self.loud = now
	end
	self.dread *= rules.Left[size]
	self.restUntil = now + between(self, rules.Rest[size])
end

--[[
	A place has come before the player: may `name` happen here, now? `open` is the cheap half of the question (has it come too
	often, is it too soon), for whoever wants to know before he looks for a spot; `offer` throws the dice too. `chance` 1: it is
	certain, and waits a little less for the last one to be forgotten.
]]
function Director.open(self: Director, name: string, now: number, sure: boolean?): boolean
	local kind, rules = self.kinds[name], self.rules
	if not kind or self.coming or (kind.most and (self.count[name] or 0) >= kind.most) then
		return false
	end
	if now - self.began < (kind.from or rules.Quiet) then
		return false
	end
	if kind.size == "small" then
		return now - self.any >= rules.GapSmall
	end
	return now - self.loud >= (if sure then rules.GapSure else rules.Gap)
end

function Director.offer(self: Director, name: string, now: number, busy: boolean, chance: number): boolean
	return not busy and Director.open(self, name, now, chance >= 1) and self.random() < chance
end

-- Something waits here (an open page, a chest in a small room): until `on` is false the clock brings only small ones.
function Director.hold(self: Director, on: boolean)
	self.held = on
end

-- How often one has come in this visit.
function Director.times(self: Director, name: string): number
	return self.count[name] or 0
end

-- A thing the player has done brings it nearer: a lever pulled, a chest opened, a small room crept into.
function Director.stir(self: Director, by: number)
	self.dread = math.min(1, self.dread + by)
end

-- Something real has frightened them (the hunter was near, a fight, somebody was caught): peace for `seconds`, and half of the
-- dread is spent. (All of it, and two who play together would never see a big one: the hunter comes by too often.)
function Director.spent(self: Director, now: number, seconds: number)
	self.dread = math.max(self.rules.Spare, self.dread * 0.5)
	self.coming = nil
	self.restUntil = math.max(self.restUntil, now + seconds)
end

function Director.level(self: Director): number
	return self.dread
end

return Director
