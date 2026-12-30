--!strict
--[[
	Fear.Reel (2026-12-30)
	What happens when, written as one reads it: a fright is a few seconds long, and every part of a second in it is chosen.

	    local r = Reel.new()
	    r:at(0.6, function() dark.out(0.9) end)                 -- once
	    r:during(0, 1.5, function(k) lean(k) end)               -- at every picture; k goes from 0 to 1, and is 1 at the last
	    r:when(2, 9, looksAtIt, function()                      -- the first time it is so, between second 2 and second 9
	        r:cut()                                             -- a new chapter: what was still to come does not come, and
	        r:at(0.12, function() cry() end)                    -- time begins at 0 again
	    end, function() goAway() end)                           -- it never was
	    r:always(function() putAway() end)                      -- however it ends: at its end, or broken off in the middle

	Whoever runs it says `step(dt)` at every picture until that answers true, or `stop()`: then everything is put back at once.
	Pure: it knows no clock, no part and no sound.

	Location: ReplicatedStorage.Shared.Fear.Reel
]]

local Reel = {}
Reel.__index = Reel

type Cue = {
	from: number,
	to: number,
	order: number,
	once: (() -> ())?,
	each: ((k: number, t: number, dt: number) -> ())?,
	test: (() -> boolean)?,
	yes: (() -> ())?,
	no: (() -> ())?,
	done: boolean,
}
type State = {
	t: number, -- seconds of this chapter
	all: number, -- seconds since it began
	cues: { Cue },
	chapter: number,
	made: number,
	endAt: number?,
	last: { () -> () },
	over: boolean,
}
export type Reel = typeof(setmetatable({} :: State, Reel))

function Reel.new(): Reel
	return setmetatable({
		t = 0,
		all = 0,
		cues = {},
		chapter = 0,
		made = 0,
		endAt = nil,
		last = {},
		over = false,
	} :: State, Reel)
end

local function add(self: Reel, from: number, to: number): Cue
	self.made += 1
	local cue: Cue = { from = from, to = to, order = self.made, once = nil, each = nil, test = nil, yes = nil, no = nil, done = false }
	local list = self.cues
	local i = #list
	while i > 0 and list[i].from > from do
		i -= 1
	end
	table.insert(list, i + 1, cue)
	return cue
end

function Reel.at(self: Reel, t: number, fn: () -> ())
	add(self, t, t).once = fn
end

function Reel.during(self: Reel, from: number, to: number, fn: (k: number, t: number, dt: number) -> ())
	add(self, from, to).each = fn
end

function Reel.when(self: Reel, from: number, to: number, test: () -> boolean, yes: () -> (), no: (() -> ())?)
	local cue = add(self, from, to)
	cue.test, cue.yes, cue.no = test, yes, no
end

-- A new chapter: whatever was still to come does not come, and time begins at 0 again. (`always` stays.)
function Reel.cut(self: Reel)
	self.chapter += 1
	self.cues = {}
	self.endAt = nil
	self.t = 0
end

-- It is over at `t`, whatever else is written (else: when nothing is left to come).
function Reel.ends(self: Reel, t: number)
	self.endAt = t
end

function Reel.always(self: Reel, fn: () -> ())
	table.insert(self.last, fn)
end

-- Ends it now. What was put into the world goes away, last things first. (One that fails does not keep the others.)
function Reel.stop(self: Reel)
	if self.over then
		return
	end
	self.over = true
	self.cues = {}
	local fault: any = nil
	for i = #self.last, 1, -1 do
		local ok, why = pcall(self.last[i])
		if not ok then
			fault = fault or why
		end
	end
	if fault then
		error(fault, 0)
	end
end

-- `dt` seconds later. True: it is over (and everything is put back).
function Reel.step(self: Reel, dt: number): boolean
	if self.over then
		return true
	end
	self.t += dt
	self.all += dt
	local t, chapter = self.t, self.chapter
	local left = false
	local list = self.cues
	for i = 1, #list do
		local cue = list[i]
		if cue.done then
			continue
		end
		if cue.from > t then
			left = true
			break -- (they stand in the order of their beginning)
		end
		if cue.once then
			cue.done = true
			cue.once()
		elseif cue.each then
			local long = cue.to - cue.from
			local k = if long > 1e-6 then math.min(1, (t - cue.from) / long) else 1
			cue.done = k >= 1
			left = left or not cue.done
			cue.each(k, t - cue.from, dt)
		elseif cue.test then
			if cue.test() then
				cue.done = true
				if cue.yes then
					cue.yes()
				end
			elseif t >= cue.to then
				cue.done = true
				if cue.no then
					cue.no()
				end
			else
				left = true
			end
		end
		if self.over then
			return true -- (it was stopped from within)
		end
		if self.chapter ~= chapter then
			return false -- (a new chapter: it begins with the next picture)
		end
	end
	-- (a cue that was written while the others were being read may lie before them)
	if not left then
		for _, cue in self.cues do
			if not cue.done then
				left = true
				break
			end
		end
	end
	local ends = self.endAt
	if (ends and t >= ends) or not (left or ends) then
		Reel.stop(self)
		return true
	end
	return false
end

return Reel
