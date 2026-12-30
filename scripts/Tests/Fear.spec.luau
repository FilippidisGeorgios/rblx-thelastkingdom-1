--!strict
--[[
	Fear.spec
	What the frights are made of (Shared/Fear). The clock of dread (Director): when one may come, and when never. Its rules are
	what the developer asked for: often enough, from where it is not expected, never while the hands are full, and never so that
	somebody can count it out. The timeline of one (Reel). The light that fails (Dark), with the two rules nobody may break: never
	more than two hard changes in a second, never dark for longer than a breath. And what a face in a wall is drawn from.

	Location: TestService.Tests.Fear.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dark = require(ReplicatedStorage.Shared.Fear.Dark)
local Director = require(ReplicatedStorage.Shared.Fear.Director)
local Reel = require(ReplicatedStorage.Shared.Fear.Reel)
local Sense = require(ReplicatedStorage.Shared.Fear.Sense)
local WallFace = require(ReplicatedStorage.Shared.Fear.WallFace)

local RULES: Director.Rules = {
	Quiet = 10,
	Fill = 100,
	Alone = 2,
	Slow = 1.5,
	Need = { small = 0.1, mid = 0.45, big = 0.95 },
	Lean = { mid = 1, big = 1 },
	Left = { small = 1, mid = 0.85, big = 0 },
	Rest = { small = { 5, 5 }, mid = { 20, 20 }, big = { 40, 40 } },
	Hush = { 3, 3 },
	Wait = 4,
	Late = 0,
	LateBy = { 2, 2 },
	Stale = 0.5,
	Empty = 0,
	EmptyLeft = 0.8,
	Spare = 0.2,
	Gap = 25,
	GapSure = 12,
	GapSmall = 5,
}

local KINDS: { [string]: Director.Kind } = {
	step = { size = "small", weight = 1 },
	breath = { size = "small", weight = 1 },
	face = { size = "mid", weight = 1, needs = { wall = 10 } },
	crosses = { size = "mid", weight = 1, needs = { wall = 10 } },
	rush = { size = "big", weight = 1, needs = { behind = 6 } },
	falls = { size = "big", weight = 1, needs = { behind = 6 } },
	-- (these belong to a place: the clock must never bring them)
	page = { size = "big", weight = 0, most = 1 },
	knock = { size = "small", weight = 0 },
}

-- 0.5 for ever: the middle of everything
local function half(): number
	return 0.5
end
-- a chance that can be repeated
local function dice(seed: number): () -> number
	local r = Random.new(seed)
	return function()
		return r:NextNumber()
	end
end

local function with(changes: { [string]: any }): Director.Rules
	local r: any = table.clone(RULES)
	for k, v in changes do
		r[k] = v
	end
	return r
end

type Event = { t: number, kind: string, id: string? }
-- Lets `seconds` go by, five looks a second; every fright is told as played.
local function live(d: Director.Director, from: number, seconds: number, facts: (number) -> { [string]: any }, busy: ((number) -> boolean)?): { Event }
	local list: { Event } = {}
	for i = 1, math.floor(seconds * 5) do
		local t = from + i * 0.2
		local say = Director.update(d, 0.2, t, facts(t), if busy then busy(t) else false)
		if say.hush then
			table.insert(list, { t = t, kind = "hush" })
		end
		if say.calm then
			table.insert(list, { t = t, kind = "calm" })
		end
		if say.fright then
			table.insert(list, { t = t, kind = "fright", id = say.fright })
			Director.after(d, say.fright, t, true)
		end
	end
	return list
end
local function open(): { [string]: any }
	return { wall = 20, behind = 20 }
end

return function(t: any)
	t.test("nothing comes in the first seconds of a place, and small ones come before big ones", function()
		local d = Director.new(RULES, KINDS, 0, half)
		local list = live(d, 0, 200, open)
		assert(list[1].t >= RULES.Quiet, "the first came at " .. list[1].t)
		assert(KINDS[list[1].id :: string].size == "small")
		local seen: { [string]: number } = {}
		for _, e in list do
			if e.id then
				local size = KINDS[e.id].size
				seen[size] = seen[size] or e.t
			end
		end
		assert(seen.small < seen.mid and seen.mid < seen.big, "small, then middling, then big")
	end)

	t.test("a big one never comes without a hush before it, as long as the rule says", function()
		local d = Director.new(RULES, KINDS, 0, dice(4))
		local hushed: number? = nil
		local bigs = 0
		for _, e in live(d, 0, 1500, open) do
			if e.kind == "hush" then
				assert(hushed == nil, "a hush in a hush")
				hushed = e.t
			elseif e.id and KINDS[e.id].size == "big" then
				assert(hushed, "a big one out of nothing at " .. e.t)
				assert(e.t - hushed >= RULES.Hush[1] - 1e-6 and e.t - hushed <= RULES.Hush[2] + RULES.Wait + 0.3, "after " .. e.t - hushed)
				hushed = nil
				bigs += 1
			end
		end
		assert(bigs >= 4, "only " .. bigs .. " big ones in 25 minutes")
	end)

	t.test("every hush ends: its sounds come back", function()
		-- nothing big ever fits: the hush must still be called off
		local d = Director.new(RULES, KINDS, 0, dice(9))
		local open_ = 0
		for _, e in live(d, 0, 900, function()
			return { wall = 20, behind = 0 }
		end) do
			if e.kind == "hush" then
				open_ += 1
			elseif e.kind == "calm" then
				open_ -= 1
			end
			assert(open_ == 0 or open_ == 1, "hush and calm do not go together")
			assert(not (e.id and KINDS[e.id].size == "big"), "it did not fit")
		end
	end)

	t.test("late: the sounds come back first, and then it comes", function()
		local d = Director.new(with({ Late = 1 }), KINDS, 0, half)
		local calm: number? = nil
		local found = 0
		for _, e in live(d, 0, 900, open) do
			if e.kind == "calm" then
				calm = e.t
			elseif e.id and KINDS[e.id].size == "big" then
				assert(calm and e.t - calm >= 2 - 0.01 and e.t - calm < 7, "it came " .. (e.t - (calm or 0)) .. " after the sounds")
				found += 1
			end
		end
		assert(found >= 3)
	end)

	t.test("peace after each, longer after a bigger one", function()
		local d = Director.new(RULES, KINDS, 0, dice(2))
		local last: Event? = nil
		for _, e in live(d, 0, 900, open) do
			if e.kind ~= "calm" and last and last.id then
				local rest = RULES.Rest[KINDS[last.id].size][1]
				assert(e.t - last.t >= rest - 0.01, last.id .. " was followed after " .. e.t - last.t)
			end
			if e.kind ~= "calm" then
				last = e
			end
		end
	end)

	t.test("never the same one twice running, and what has come often comes seldomer", function()
		local d = Director.new(RULES, KINDS, 0, dice(7))
		local last: string? = nil
		for _, e in live(d, 0, 1200, open) do
			if e.id then
				assert(e.id ~= last, e.id .. " twice")
				last = e.id
			end
		end
	end)

	t.test("nothing while the hands are full, and what was coming is called off", function()
		local d = Director.new(RULES, KINDS, 0, half)
		local list = live(d, 0, 600, open, function(at)
			return at > 60 and at < 400
		end)
		for _, e in list do
			assert(not (e.kind ~= "calm" and e.t > 60.01 and e.t < 400), (e.id or e.kind) .. " in the middle of a fight")
		end
		-- a hush that is broken off gives the sounds back
		local d2 = Director.new(RULES, KINDS, 0, half)
		local t0 = 0
		local say: Director.Say = {}
		while not say.hush and t0 < 900 do
			t0 += 0.2
			say = Director.update(d2, 0.2, t0, open(), false)
			if say.fright then
				Director.after(d2, say.fright, t0, true)
			end
		end
		assert(say.hush, "no hush in fifteen minutes")
		assert(Director.update(d2, 0.2, t0 + 0.2, open(), true).calm, "the sounds stay away")
	end)

	t.test("who is alone, or creeps, waits less for the big one", function()
		local function first(facts: { [string]: any }): number
			local d = Director.new(RULES, KINDS, 0, half)
			for _, e in live(d, 0, 900, function()
				return facts
			end) do
				if e.id and KINDS[e.id].size == "big" then
					return e.t
				end
			end
			return math.huge
		end
		local many = first({ wall = 20, behind = 20 })
		local alone = first({ wall = 20, behind = 20, alone = true })
		local creeping = first({ wall = 20, behind = 20, alone = true, slow = true })
		assert(creeping < alone and alone < many, ("%.0f, %.0f, %.0f"):format(creeping, alone, many))
	end)

	t.test("what must be so: yes and no, at least, at most", function()
		local m = Director.meets
		assert(m(nil, {}) and m({}, {}))
		assert(m({ dark = true }, { dark = true }) and not m({ dark = true }, {}))
		assert(m({ friend = false }, {}) and not m({ friend = false }, { friend = true }))
		assert(m({ wall = 5 }, { wall = 5 }) and not m({ wall = 5 }, { wall = 4 }) and not m({ wall = 5 }, {}))
		assert(m({ side = { most = 6 } }, { side = 6 }) and not m({ side = { most = 6 } }, { side = 7 }))
	end)

	t.test("what could not come is not spent; what the hunter does is", function()
		local d = Director.new(RULES, KINDS, 0, half)
		live(d, 0, 60, open)
		local before = Director.level(d)
		Director.after(d, "face", 60, false)
		assert(Director.level(d) == before)
		Director.spent(d, 60, 30)
		assert(math.abs(Director.level(d) - math.max(RULES.Spare, before * 0.5)) < 1e-9, "half of it is spent, and never all")
		assert(#live(d, 60, 29, open) == 0, "peace after the real one")
		Director.stir(d, 5)
		assert(Director.level(d) == 1)
	end)

	t.test("nobody can count it out: the gaps are not alike", function()
		local d = Director.new(with({ Rest = { small = { 5, 14 }, mid = { 15, 40 }, big = { 40, 80 } }, Hush = { 2, 6 }, Late = 0.3, LateBy = { 1.5, 5 } }), KINDS, 0, dice(31))
		local gaps: { number } = {}
		local last: number? = nil
		for _, e in live(d, 0, 1800, open) do
			if e.id then
				if last then
					table.insert(gaps, e.t - last)
				end
				last = e.t
			end
		end
		local mean, spread = 0, 0
		for _, g in gaps do
			mean += g / #gaps
		end
		for _, g in gaps do
			spread += (g - mean) ^ 2 / #gaps
		end
		assert(math.sqrt(spread) > mean * 0.3, ("%.1f s, and only %.1f off it"):format(mean, math.sqrt(spread)))
	end)

	t.test("a hush that ends in nothing: the sounds come back, nothing comes, and most of the dread stays", function()
		local d = Director.new(with({ Empty = 1 }), KINDS, 0, dice(11))
		local hushes, calms = 0, 0
		for _, e in live(d, 0, 900, open) do
			hushes += if e.kind == "hush" then 1 else 0
			calms += if e.kind == "calm" then 1 else 0
			assert(not (e.id and KINDS[e.id].size == "big"), "something came of it")
		end
		assert(hushes >= 4 and math.abs(hushes - calms) <= 1, hushes .. " hushes, " .. calms .. " ends")
		assert(Director.level(d) > 0.5)
	end)

	t.test("what belongs to a place never comes by the clock, and its place is asked whether it may", function()
		local d = Director.new(RULES, KINDS, 0, dice(5))
		for _, e in live(d, 0, 1200, open) do
			assert(e.id ~= "page" and e.id ~= "knock", "the clock brought it")
		end
		local fresh = Director.new(RULES, KINDS, 0, half)
		assert(not Director.open(fresh, "page", 5), "in the first seconds of a place")
		assert(Director.open(fresh, "page", 11))
		assert(not Director.open(fresh, "nothing of the kind", 11))
		assert(Director.offer(fresh, "page", 11, false, 1) and not Director.offer(fresh, "page", 11, true, 1), "not while the hands are full")
		assert(Director.offer(fresh, "page", 11, false, 0.6) and not Director.offer(fresh, "page", 11, false, 0.4), "the dice say so")
		-- after a loud one there is a while of peace: longer for one that is only likely
		Director.after(fresh, "rush", 20, true)
		assert(not Director.open(fresh, "page", 31, true) and Director.open(fresh, "page", 32.1, true))
		assert(not Director.open(fresh, "page", 44) and Director.open(fresh, "page", 45.1))
		assert(not Director.open(fresh, "knock", 24) and Director.open(fresh, "knock", 25.1), "a small one waits for nothing but the last")
		-- and only so often
		Director.after(fresh, "page", 60, true)
		assert(not Director.open(fresh, "page", 900, true) and Director.times(fresh, "page") == 1)
	end)

	t.test("while something waits in this very room, the clock brings only small ones", function()
		local d = Director.new(RULES, KINDS, 0, dice(3))
		Director.hold(d, true)
		for _, e in live(d, 0, 900, open) do
			assert(e.kind ~= "hush" and not (e.id and KINDS[e.id].size ~= "small"), "it did not wait")
		end
		Director.hold(d, false)
		local big = false
		for _, e in live(d, 900, 300, open) do
			big = big or e.id ~= nil and KINDS[e.id].size == "big"
		end
		assert(big, "and then it is over")
	end)

	--======================================================================
	-- THE TIMELINE
	--======================================================================
	local function run(r: Reel.Reel, seconds: number, dt: number?): number
		local n = 0
		local each = dt or 1 / 60
		for _ = 1, math.ceil(seconds / each) do
			n += each
			if Reel.step(r, each) then
				return n
			end
		end
		return math.huge
	end

	t.test("a reel: once, at every picture, and what is put away at the end", function()
		local r = Reel.new()
		local told: { string } = {}
		local lastK, times = -1, 0
		r:always(function()
			table.insert(told, "away 1")
		end)
		r:always(function()
			table.insert(told, "away 2")
		end)
		r:at(0.5, function()
			table.insert(told, "b")
		end)
		r:at(0.1, function()
			table.insert(told, "a")
		end)
		r:during(0.2, 0.7, function(k)
			assert(k >= lastK, "it goes only forward")
			lastK = k
			times += 1
		end)
		local over = run(r, 5)
		assert(math.abs(over - 0.7) < 0.04, "it was over after " .. over)
		assert(table.concat(told, ",") == "a,b,away 2,away 1", table.concat(told, ","))
		assert(lastK == 1 and times >= 28, "the last picture of a piece is its end")
		assert(Reel.step(r, 1) and #told == 4, "it ends once")
	end)

	t.test("a reel waits for something, begins a new chapter, or gives up", function()
		local seen = false
		local told: { string } = {}
		local function make(): Reel.Reel
			local r = Reel.new()
			r:at(3, function()
				table.insert(told, "never")
			end)
			r:when(1, 2, function()
				return seen
			end, function()
				r:cut()
				r:at(0.25, function()
					table.insert(told, "new")
				end)
			end, function()
				table.insert(told, "no")
				r:ends(2.2)
			end)
			return r
		end
		local r = make()
		run(r, 1.5)
		seen = true
		local over = run(r, 5)
		assert(table.concat(told, ",") == "new" and math.abs(over - 0.26) < 0.05, table.concat(told, ",") .. " " .. over)
		seen = false
		table.clear(told)
		assert(math.abs(run(make(), 9) - 2.2) < 0.04 and table.concat(told, ",") == "no", table.concat(told, ","))
	end)

	t.test("a reel that is stopped, in the middle or from within, puts everything back, whatever fails", function()
		local back = 0
		local r = Reel.new()
		r:always(function()
			back += 1
		end)
		r:always(function()
			error("this one fails")
		end)
		r:at(4, function() end)
		run(r, 1)
		local ok = pcall(Reel.stop, r)
		assert(not ok and back == 1 and Reel.step(r, 1), "one that fails keeps the others")
		local r2 = Reel.new()
		local after = false
		r2:always(function()
			back += 1
		end)
		r2:at(0.1, function()
			r2:stop()
		end)
		r2:at(0.1, function()
			after = true
		end)
		assert(run(r2, 1) < 0.2 and back == 2 and not after)
	end)

	--======================================================================
	-- THE LIGHT THAT FAILS
	--======================================================================
	local now = 0
	local function clock(): number
		return now
	end
	local DARK = { PerSecond = 2, Longest = 1.2, Candles = 14 }
	local function lights(calm: boolean?)
		now += 100
		Dark.clear()
		Dark.start(DARK, clock)
		Dark.calm = calm == true
	end
	local function shareAt(t2: number): number
		now = t2
		Dark.step(Vector3.zero)
		return Dark.share()
	end

	t.test("the light sinks, stays so, comes back, and is then what it was", function()
		lights()
		local t0 = now
		assert(Dark.dim(0.4, 1, 0.8, 0.5))
		assert(shareAt(t0) == 1)
		assert(math.abs(shareAt(t0 + 0.25) - 0.7) < 1e-6 and math.abs(shareAt(t0 + 1.2) - 0.4) < 1e-6)
		assert(shareAt(t0 + 1.9) > 0.4 and shareAt(t0 + 1.9) < 1 and shareAt(t0 + 2.31) == 1)
	end)

	t.test("nobody is made to walk blind: it is never dark for longer than the rule says", function()
		lights()
		local t0 = now
		assert(Dark.out(9, 0.3))
		local longest, since = 0, nil :: number?
		for i = 0, 200 do
			local s = shareAt(t0 + i * 0.05)
			if s < 0.1 then
				since = since or now
				longest = math.max(longest, now - (since :: number))
			else
				since = nil
			end
		end
		assert(longest <= DARK.Longest + 0.06, "dark for " .. longest)
	end)

	t.test("never more than two hard changes of the light in one second, whoever asks", function()
		lights()
		-- ten frights ask at once, and again and again
		local r = Random.new(8)
		local t0 = now
		-- (a change: three tenths of the light within a quarter of a second; one fall is one change, however deep)
		local jumps: { number } = {}
		local path: { number } = {}
		local last, way, flat, told = 1, 0, 0, false
		for i = 0, 6000 do
			now = t0 + i / 60
			if r:NextNumber() < 0.2 then
				Dark.dim(r:NextNumber(0, 0.7), r:NextNumber(0.02, 0.5), r:NextNumber(0, 0.4), r:NextNumber(0, 0.3))
			end
			if r:NextNumber() < 0.01 then
				Dark.lift(0.1)
			end
			Dark.step(Vector3.zero)
			local s = Dark.share()
			flat = if s == last then flat + 1 else 0
			if (s - last) * way < 0 or flat > 7 then
				path, told = { last }, false
			end
			way = if s ~= last then s - last else way
			table.insert(path, s)
			if #path > 15 then
				table.remove(path, 1)
			end
			if not told and math.abs(s - path[1]) >= 0.3 then
				table.insert(jumps, now)
				told = true
			end
			last = s
		end
		assert(#jumps > 20, "only " .. #jumps .. " in a hundred seconds")
		for i = 1, #jumps - 2 do
			assert(jumps[i + 2] - jumps[i] > 0.98, ("three in %.2f s"):format(jumps[i + 2] - jumps[i]))
		end
	end)

	t.test("for somebody who asked for less motion there is no hard change at all, and it is never black", function()
		lights(true)
		local t0 = now
		Dark.out(1, 0)
		local last = 1
		for i = 0, 300 do
			local s = shareAt(t0 + i / 60)
			assert(math.abs(s - last) < 0.06 and s >= 0.25 - 1e-6, ("%.2f to %.2f in one picture"):format(last, s))
			last = s
		end
		assert(last == 1)
		Dark.calm = false
	end)

	t.test("a fright that is broken off: the light is back within the time that is asked", function()
		lights()
		local t0 = now
		Dark.dim(0, 1.2, 2, 0)
		shareAt(t0 + 0.4)
		Dark.lift(0.3)
		assert(shareAt(t0 + 0.71) == 1)
		-- one that had not begun to sink yet never does
		Dark.dim(0.2, 5, 1, 1)
		Dark.lift(0.1)
		assert(shareAt(t0 + 1.2) > 0.95 and shareAt(t0 + 3) == 1)
	end)

	t.test("one candle alone goes out, and burns again as it did", function()
		lights()
		local flame = Instance.new("Part")
		flame.Material = Enum.Material.Neon
		flame.Transparency = 0.1
		local light = Instance.new("PointLight")
		light.Brightness = 1.7
		light.Parent = flame
		flame.Parent = workspace
		local t0 = now
		Dark.one(light, 0, 1, 0.4)
		shareAt(t0 + 0.5)
		assert(light.Brightness == 0 and not light.Enabled and flame.Transparency == 1 and light:GetAttribute("LodWant") == false)
		assert(Dark.share() == 1, "the lantern in the hand has nothing to do with it")
		shareAt(t0 + 1.5)
		assert(math.abs(light.Brightness - 1.7) < 1e-4 and light.Enabled and math.abs(flame.Transparency - 0.1) < 1e-4 and light:GetAttribute("LodWant") == nil)
		-- the place is left while it is out
		Dark.one(light, 0, 1, 0.4)
		shareAt(t0 + 1.8)
		Dark.clear()
		assert(math.abs(light.Brightness - 1.7) < 1e-4 and light.Enabled and math.abs(flame.Transparency - 0.1) < 1e-4)
		flame:Destroy()
	end)

	--======================================================================
	-- THE FACE IN THE WALL
	--======================================================================
	local function count(look: WallFace.Look): { [string]: number }
		local n: { [string]: number } = { eye = 0, pupil = 0, socket = 0, tooth = 0, maw = 0, earth = 0 }
		for _, piece in WallFace.pieces(look) do
			if piece.show > 0.05 then
				n[piece.kind] += 1
			end
		end
		return n
	end

	t.test("a face: nothing, asleep, two blank eyes, a grin, the jaw", function()
		local none = count({ eyes = 0, grin = 0, gape = 0, gaze = Vector2.zero, pupil = 0 })
		for kind, n in none do
			assert(n == 0, kind .. " in a bare wall")
		end
		local asleep = count({ eyes = 0, grin = 0, gape = 0, gaze = Vector2.zero, pupil = 0, sleep = 1 })
		assert(asleep.earth >= 6 and asleep.eye == 0 and asleep.tooth == 0, "asleep it does not shine")
		local blank = count({ eyes = 0.7, grin = 0, gape = 0, gaze = Vector2.zero, pupil = 0, sleep = 1 })
		assert(blank.eye == 2 and blank.pupil == 0 and blank.tooth == 0)
		local sees = count({ eyes = 0.9, grin = 0.6, gape = 0, gaze = Vector2.zero, pupil = 1, sleep = 1 })
		assert(sees.pupil == 2 and sees.tooth > 4)
		local all = count({ eyes = 1, grin = 1, gape = 1, gaze = Vector2.zero, pupil = 1 })
		assert(all.tooth > sees.tooth and all.maw > 8 and all.earth == 0)
		-- it always has the same number of pieces, in the same order (the parts are made once)
		local a, b = WallFace.pieces({ eyes = 0, grin = 0, gape = 0, gaze = Vector2.zero, pupil = 0 }), WallFace.pieces({ eyes = 1, grin = 1, gape = 1, gaze = Vector2.one, pupil = 1, sleep = 1 })
		assert(#a == #b)
		for i, piece in a do
			assert(piece.kind == b[i].kind and piece.spot == b[i].spot)
		end
	end)

	t.test("it lies in the wall it was given, and in none that is not fit for it", function()
		-- a wall at z = 10 that looks back at us, flat but for a hole beyond x = 6
		local function wall(from: Vector3, way: Vector3): Sense.Hit?
			if way.Z <= 0 or from.X > 6 then
				return nil
			end
			local far = 10 - from.Z
			return if far <= way.Z then { at = Vector3.new(from.X, from.Y, 10), normal = Vector3.new(0, 0, -1), far = far, material = Enum.Material.Ground } else nil
		end
		local folder = Instance.new("Folder")
		local face = WallFace.new(folder)
		assert(WallFace.fit(face, wall, Vector3.new(0, 5, 4), Vector3.new(0, 0, 1), 12))
		assert((face.middle - Vector3.new(0, 5, 10)).Magnitude < 1e-3 and face.out.Z < -0.99)
		WallFace.set(face, { eyes = 1, grin = 1, gape = 0, gaze = Vector2.zero, pupil = 1 })
		local eyes = 0
		for _, p in face.parts do
			if p.Transparency < 0.5 then
				assert(p.Position.Z < 10.05 and p.Position.Z > 9.3, "it hangs before the wall at " .. p.Position.Z)
				eyes += if p.Name == "eye" then 1 else 0
			end
		end
		assert(eyes == 2)
		-- the pupils: to the right of the face is where its right is, up is up
		local gaze = WallFace.gazeAt(face, Vector3.new(0, 9, 4))
		assert(gaze.Y > 0.3 and math.abs(gaze.X) < 1e-3)
		assert(WallFace.gazeAt(face, face.middle + face.out * 5 + face.right * 4).X > 0.3)
		WallFace.hide(face)
		for _, p in face.parts do
			assert(p.Transparency == 1 and p.Position.Y < -100)
		end
		assert(not WallFace.fit(face, wall, Vector3.new(5, 5, 4), Vector3.new(0, 0, 1), 12), "half of it over a hole")
		folder:Destroy()
	end)

	t.test("what lies round the eyes: the way on, the walls, another way that opens", function()
		-- a passage along -z, 8 wide, 40 long, with a way to the right between z -18 and -26
		local function cast(from: Vector3, way: Vector3): Sense.Hit?
			local d = way.Unit
			for i = 1, math.floor(way.Magnitude / 0.25) do
				local p = from + d * (i * 0.25)
				local free_ = (math.abs(p.X) < 4 and p.Z < 10 and p.Z > -30) or (p.X >= 4 and p.X < 24 and p.Z < -18 and p.Z > -26)
				if not free_ then
					return { at = p, normal = -d, far = i * 0.25 }
				end
			end
			return nil
		end
		local a = Sense.around(cast, Vector3.new(0, 5, 0), Vector3.new(0, -0.4, -1), 4, 30)
		assert(math.abs(a.ahead - 30) < 0.6 and math.abs(a.behind - 10) < 0.6 and math.abs(a.walls - 4) < 0.4)
		local o = a.opening
		assert(o and o.far >= 18 and o.far <= 22 and o.way.X > 0.9 and not o.through, "the way to the right")
	end)
end
