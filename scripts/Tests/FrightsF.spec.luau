--!strict
--[[
	FrightsF.spec
	The frights of what is heard, of the child, and of the one that runs (Shared/Fear/Frights: Runs, Counts), each played in a made-up place
	(Tests/FrightStage) with the rules that hold for all of them, and then asked for what it is there for.

	Location: TestService.Tests.FrightsF.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Frights = ReplicatedStorage.Shared.Fear.Frights
local Stage = require(script.Parent.FrightStage)

local Counts = require(Frights.Counts)
local Runs = require(Frights.Runs)

local V = Vector3.new

-- a long passage along -Z, nine wide
local LONG = { { V(-4.5, -70, 60), V(4.5, -60.4, -60) } }

local function steps(s: any): number
	local n = 0
	for _, one in s.all do
		n += if one.name == "BareStep" then 1 else 0
	end
	return n
end

local function body(s: any): any
	for _, b in s.bodies do
		if b.used then
			return b
		end
	end
	return nil
end

local function said(s: any, name: string): number
	local n = 0
	for _, one in s.all do
		n += if one.name == name then 1 else 0
	end
	return n
end

-- The chalk on the walls: how many plates of it can be seen, and where their middle is; `which`: the n-th drawing (nil: the last).
local function chalk(s: any, which: number?): (number, Vector3?)
	local n, sum, i = 0, Vector3.zero, 0
	for _, d in s.root:GetChildren() do
		if d.Name == "Chalk" then
			i += 1
			if which and i ~= which then
				continue
			end
			n, sum = 0, Vector3.zero
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") and p.Position.Y > -100 and p.Size.Magnitude > 0.12 then
					n += 1
					sum += p.Position
				end
			end
		end
	end
	return n, if n > 0 then sum / n else nil
end

-- They look at `at`.
local function looksAt(s: any, at: Vector3)
	s.look = (at - s.eye().Position).Unit
end

return function(t: any)
	--======================================================================
	-- RUNS
	--======================================================================
	t.test("it runs: every ending, whatever they do", function()
		for seen = 0, 3 do
			for how, each in {
				["stands there"] = function() end,
				["walks on"] = function(s: any)
					s.walk = 12
				end,
				["runs at it"] = function(s: any)
					s.walk = 20
				end,
				["turns round, and runs"] = function(s: any, at: number)
					s.look = if at > 1.6 then V(0, 0, 1) else V(0, 0, -1)
					s.walk = if at > 1.6 then 20 else 0
				end,
				["turns round when it is past"] = function(s: any, at: number)
					s.look = if at > 3.6 then V(0, 0, 1) else V(0, 0, -1)
				end,
			} :: { [string]: any } do
				Stage.rules(("Runs %d, who %s"):format(seen, how), function(calm: boolean): (any, any)
					local s = Stage.new({ seen = seen, seed = 11 + seen, calm = calm, hollows = LONG })
					return s, Runs.begin(s.w)
				end, each, 26)
			end
		end
	end)

	t.test("it runs: out of the dark ahead, past the shoulder, and behind them it stops dead", function()
		for seed = 1, 6 do
			local s = Stage.new({ seen = 0, seed = seed, hollows = LONG })
			local reel = Runs.begin(s.w)
			local first, side, passed, held = nil :: number?, 0, false, 0
			Stage.run(s, reel, 7, function(x)
				local b = body(x)
				if b then
					local at = b.at.Position
					first = first or at.Z
					held += if at.Z < -3 and at.Z > -8 then 1 / 60 else 0
					if at.Z > 0 and not passed then
						passed, side = true, at.X
					end
				end
			end)
			assert(first and first < -40, "it does not come from far ahead: " .. tostring(first))
			assert(passed and math.abs(side) > 1.9 and math.abs(side) < 3, "it passed at " .. side)
			assert(held > 0.25, ("it was in the light for %.2f s"):format(held))
			assert(s.said.Cry and s.said.Whoosh and s.jolts == 1, "it went past without a sound")
			-- the last step, seven studs behind
			local last = nil :: any
			for _, one in s.all do
				last = if one.name == "BareStep" then one else last
			end
			assert(math.abs(last.where.Z - 7) < 0.6, "the steps stop at " .. last.where.Z)
			assert(not body(s), "it still stands there")
			assert(steps(s) > 10, "that is no running: " .. steps(s))
			Stage.close(s)
		end
	end)

	t.test("it runs: who turns round finds nobody, but two prints that point at him", function()
		local s = Stage.new({ seen = 0, seed = 3, hollows = LONG })
		local reel = Runs.begin(s.w)
		local saw, prints = false, 0
		local over = Stage.run(s, reel, 20, function(x, at)
			if at > 3.7 and at < 9 then
				x.look = V(0, -0.3, 1).Unit
				saw = saw or body(x) ~= nil
				local chalk = x.root:FindFirstChild("Chalk")
				prints = math.max(prints, if chalk then #chalk:GetChildren() else 0)
			elseif at >= 9 then
				x.look = V(0, 0, -1)
			end
		end)
		assert(not saw, "there was somebody")
		assert(prints >= 14, "no prints: " .. prints)
		assert(s.crumbs > 0 and s.said.Grains, "nothing falls out of the roof")
		assert(over > 9 and over < 9.5, "the prints went at " .. over .. ", and not when he looked away")
		Stage.close(s)
	end)

	t.test("it runs: the second time out of their back, wherever they look by then", function()
		for _, turns in { false, true } do
			local s = Stage.new({ seen = 1, seed = 5, hollows = LONG })
			local reel = Runs.begin(s.w)
			local first, faces = nil :: number?, 0
			Stage.run(s, reel, 6, function(x, at)
				if turns and at > 0.7 then
					x.look = V(0, 0, 1)
				end
				local b = body(x)
				if b then
					first = first or (b.at.Position - x.feet):Dot(x.look)
					if (b.at.Position - x.feet):Dot(x.look) > 3 then
						faces = math.max(faces, b.stare)
					end
				end
			end)
			assert(first and first < -10, "it begins before their eyes: " .. tostring(first))
			assert(faces > 0.8, "it does not look back")
			assert(s.said.Breath and s.said.Breath.where == "behind", "nothing breathes behind them")
			Stage.close(s)
		end
	end)

	t.test("it runs: the third time it stands there, then it is dark, then it is not there", function()
		local s = Stage.new({ seen = 2, seed = 5, hollows = LONG })
		local reel = Runs.begin(s.w)
		local stood, tilt, dark, after = 0, 0, false, false
		Stage.run(s, reel, 8, function(x)
			local b = body(x)
			dark = dark or x.w.dark.share() < 0.03
			if b and not b.trip then
				stood += 1 / 60
				tilt = math.max(tilt, math.abs(b.tilt))
				assert((b.at.Position - x.feet).Magnitude > 5, "it stands too near")
			end
			after = after or (dark and x.w.dark.share() > 0.2 and b ~= nil)
		end)
		assert(stood > 0.9 and tilt > 20, ("it stood for %.2f s, its head at %.0f"):format(stood, tilt))
		assert(dark and not after, "it is there when the light comes back")
		assert(s.nearest > 2, "too near: " .. s.nearest)
		Stage.close(s)
	end)

	t.test("it runs: the fourth time there is nobody, only steps that stop at their back", function()
		for _, turns in { false, true } do
			local s = Stage.new({ seen = 3, seed = 5, hollows = LONG })
			local reel = Runs.begin(s.w)
			local at_, before = 0, 0
			Stage.run(s, reel, 9, function(x, at)
				assert(not body(x), "there is somebody")
				if turns and at > 1.6 and at_ == 0 then
					x.look, at_, before = V(0, 0, 1), at, steps(x)
				end
			end)
			local last = nil :: any
			for _, one in s.all do
				last = if one.name == "BareStep" then one else last
			end
			if turns then
				assert(steps(s) == before + 1 and last.where.Z < -2, "no step behind their new back")
			else
				assert(last.where.Z > 1.5 and last.where.Z < 3 and s.said.Breath, "it stopped at " .. last.where.Z)
			end
			Stage.close(s)
		end
	end)

	t.test("it runs: where there is no room for it nothing happens at all", function()
		local function none(why: string, options: any)
			for seen = 0, 3 do
				options.seen = seen
				local s = Stage.new(options)
				local reel = Runs.begin(s.w)
				assert(not reel, why .. ", the " .. seen .. ". time")
				assert(not body(s) and #s.all == 0 and #s.glows == 0, why .. ": it has touched something")
				Stage.close(s)
			end
		end
		none("a short way", { hollows = { { V(-4.5, -70, 40), V(4.5, -60, -20) } } })
		none("a wall at their back", { hollows = { { V(-4.5, -70, 5), V(4.5, -60, -60) } } })
		-- what needs a lane finds none; the fourth, which nobody sees, needs none
		for seen = 0, 2 do
			local s = Stage.new({ seen = seen, hollows = { { V(-3, -70, 60), V(3, -60, -60) } } })
			assert(not Runs.begin(s.w), "it ran through the wall, the " .. seen .. ". time")
			Stage.close(s)
		end
		-- a pillar on one side: it takes the other
		for seed = 1, 6 do
			local s = Stage.new({ seen = 0, seed = seed, hollows = LONG, solids = { { V(1.2, -70, -4), V(4.5, -60, -5) } } })
			local reel = Runs.begin(s.w)
			local side = 0
			Stage.run(s, reel, 5, function(x)
				local b = body(x)
				if b and b.at.Position.Z > -5 and b.at.Position.Z < 0 then
					side = math.max(side, b.at.Position.X)
				end
			end)
			assert(reel and side < 0.5, "through the pillar: " .. side)
			Stage.close(s)
		end
	end)

	--======================================================================
	-- THE CHILD WHO COUNTS
	--======================================================================
	local SHORT = { Lasts = 15, Walk = 24, Stand = 1, Rest = 1 }

	t.test("the child: whatever they do, he leaves nothing behind and shows nothing he may not", function()
		for seen = 0, 3 do
			for how, each in {
				["stands still"] = function() end,
				["walks, and stands"] = function(s: any, at: number)
					s.walk = if at % 6 < 3.5 then 12 else 0
				end,
				["looks at what he writes, looks away, and turns round"] = function(s: any, at: number)
					local n, where = chalk(s)
					if where and n > 4 then
						local k = at % 6
						if k < 2 or k > 4 then
							looksAt(s, where)
						else
							s.look = V(0, 0, if k < 3 then -1 else 1)
						end
					end
					s.walk = if at > 11 then 14 else 0
				end,
			} :: { [string]: any } do
				Stage.rules(("Counts %d, who %s"):format(seen, how), function(calm: boolean): (any, any)
					local s = Stage.new({ seen = seen, seed = 21 + seen, calm = calm, hollows = LONG, rows = SHORT })
					s.memory = s.w.facts
					return s, function()
						return Counts.begin(s.w)
					end
				end, each, 26)
			end
		end
	end)

	t.test("the child: two small steps behind them for each of theirs, and one more when they stand", function()
		for seed = 1, 4 do
			local s = Stage.new({ seed = seed, hollows = { { V(-4.5, -70, 60), V(4.5, -60.4, -400) } }, rows = { Lasts = 60, Walk = 30, Stand = 90, Rest = 1 } })
			local reel = Counts.begin(s.w)
			local stood, before, mine = nil :: number?, 0, 0
			local stop = s.w.onStep(function()
				mine += 1
			end)
			local first = nil :: number?
			Stage.run(s, reel, 14, function(x, at)
				x.walk = if stood then 0 else 14
				if not first and steps(x) > 0 then
					first = mine
				end
				if first and not stood and mine >= first + 4 then
					stood, before = at, steps(x)
				end
			end)
			stop()
			assert(stood, "he never followed them")
			assert(before >= 7 and before <= 10, ("%d small steps for five of theirs"):format(before))
			for _, one in s.all do
				if one.name == "BareStep" then
					assert(one.where.Z - s.feet.Z > 5 and math.abs(one.where.X) < 0.5, "a step where they have not been: " .. tostring(one.where))
				end
			end
			-- those of his that were on their way, and the one a third of a second later
			local late = 0
			for _, one in s.all do
				if one.name == "BareStep" and one.t - (100 + seed) > (stood :: number) + 0.3 then
					late += 1
				end
			end
			assert(late >= 1 and late <= 3, "after they stood still there came " .. late)
			Stage.close(s)
		end
	end)

	t.test("the child: who turns round hears nothing; who goes back after him hears him run", function()
		local s = Stage.new({ seed = 2, hollows = { { V(-4.5, -70, 60), V(4.5, -60.4, -400) } }, rows = { Lasts = 60, Walk = 30, Stand = 90, Rest = 20 } })
		local reel = Counts.begin(s.w)
		local turned, before, quiet, there = nil :: number?, 0, 0, 0
		Stage.run(s, reel, 12, function(x, at)
			x.walk = if turned and at < turned + 1.2 then 0 else 14
			if not turned and steps(x) >= 5 then
				turned, before, there = at, steps(x), x.feet.Z
				x.look = V(0, 0, 1)
			end
			if turned and at < turned + 1.2 then
				quiet = steps(x)
			end
		end)
		assert(turned and quiet - before <= 1, "he went on, before their eyes")
		assert(steps(s) >= quiet + 6, "he did not run: " .. steps(s) - quiet)
		local last = s.all[#s.all]
		assert(last.where.Z > there + 20, ("he ran the wrong way: from %.0f to %.0f"):format(there, last.where.Z))
		Stage.close(s)
	end)

	t.test("the child: he follows nobody who is not alone, whom something else frightens, or who creeps", function()
		for why, set in {
			["with a friend"] = function(s: any)
				s.w.facts.alone = false
			end,
			["while something is going on"] = function(s: any)
				s.silent = true
			end,
			["creeping"] = function(s: any)
				s.crouched = true
			end,
		} :: { [string]: any } do
			local s = Stage.new({ seed = 2, hollows = { { V(-4.5, -70, 60), V(4.5, -60.4, -400) } }, rows = { Lasts = 60, Walk = 30, Stand = 90, Rest = 1 }, walk = 9 })
			set(s)
			local reel = Counts.begin(s.w)
			Stage.run(s, reel, 14)
			assert(#s.all == 0, why .. ": " .. #s.all .. " sounds")
			Stage.close(s)
		end
	end)

	t.test("the child: he writes where they do not look, five at a time, and not one stroke more once they stir", function()
		for seed = 1, 5 do
			local s = Stage.new({ seed = seed, hollows = LONG, rows = { Lasts = 40, Walk = 900, Stand = 2, Rest = 60 } })
			local reel = Counts.begin(s.w)
			local began, stirred, at_ = nil :: number?, nil :: number?, 0
			Stage.run(s, reel, 12, function(x, at)
				local n, where = chalk(x)
				if where and not began then
					began = at
					assert((where - x.eye().Position).Unit:Dot(x.look) < 0.4, "before their eyes")
					assert((where - x.eye().Position).Magnitude < 7.5, "too far off")
				end
				if not stirred and said(x, "ScratchOne") == 3 and n >= 3 then
					stirred, at_ = at, said(x, "ScratchOne")
					looksAt(x, where :: Vector3)
				end
			end)
			assert(began and began > 1.9, "he began after " .. tostring(began))
			assert(stirred and said(s, "ScratchOne") <= at_ + 1, "he goes on writing")
			assert(steps(s) >= 6, "he does not run")
			assert(s.crumbs >= 0 and not body(s), "somebody stands there")
			Stage.close(s)
		end
	end)

	t.test("the child: 5, then 10, then 15; and the next visit goes on from there", function()
		local facts = {}
		local had = {}
		for part = 1, 3 do
			local s = Stage.new({ seed = 4, hollows = { { V(-5.5, -70, 60), V(5.5, -60.4, -60) } }, rows = { Lasts = 30, Walk = 900, Stand = 1, Rest = 60 }, facts = facts })
			s.w.visit = 41
			if part == 2 then
				s.cards.turn = false
			end
			local reel = Counts.begin(s.w)
			local most = 0
			Stage.run(s, reel, 7, function(x)
				local n = chalk(x)
				most = math.max(most, n)
			end)
			table.insert(had, most)
			Stage.close(s)
		end
		-- (the second is no strokes, but what he has seen; the third has two groups, the old one beside the new)
		assert(had[1] >= 5 and had[3] >= had[1] * 2 - 2, table.concat(had, ", "))
		local s = Stage.new({ seed = 4, seen = 1, hollows = { { V(-5.5, -70, 60), V(5.5, -60.4, -60) } }, rows = { Lasts = 30, Walk = 900, Stand = 1, Rest = 60 } })
		local reel = Counts.begin(s.w)
		local most = 0
		Stage.run(s, reel, 9, function(x)
			most = math.max(most, (chalk(x)))
		end)
		assert(most >= had[1] * 3, "the second visit begins with " .. most)
		Stage.close(s)
	end)

	-- They stand; they look at what he drew, look away, look back. Then `turns`.
	local function warned(options: any, turns: boolean, set: ((s: any) -> ())?): any
		local facts = {}
		local s0 = Stage.new({ seed = 3, hollows = LONG, rows = { Lasts = 30, Walk = 900, Stand = 0.5, Rest = 60 }, facts = facts, seen = options.seen })
		Stage.run(s0, Counts.begin(s0.w), 4)
		Stage.close(s0)
		options.facts, options.rows, options.hollows = facts, { Lasts = 40, Walk = 900, Stand = 0.5, Rest = 90 }, LONG
		local s = Stage.new(options)
		if set then
			set(s)
		end
		local reel = Counts.begin(s.w)
		local n, m, state, since = 0, nil :: Vector3?, 0, 0
		s.first, s.grew, s.behind = 0, 0, 0
		Stage.run(s, reel, 24, function(x, at)
			local now_, where = chalk(x)
			if state == 0 and now_ >= 5 and at - since > 2.5 then
				m, state, since = where, 1, at
				looksAt(x, m :: Vector3)
			elseif state == 1 then
				x.first = math.max(x.first, now_)
				if at - since > 1.5 then
					state, since = 2, at
					x.look = -((m :: Vector3) - x.eye().Position).Unit * V(1, 0, 1)
					x.look = x.look.Unit
				end
			elseif state == 2 then
				x.grew = math.max(x.grew, now_)
				if at - since > 2.5 then
					state, since = 3, at
					looksAt(x, m :: Vector3)
				end
			elseif state == 3 then
				local b = body(x)
				if b then
					x.behind += 1 / 60
					assert((b.at.Position - x.eye().Position).Unit:Dot(x.look) < 0.3, "he stands before their eyes")
				end
				if at - since > 2.6 and turns then
					state, since = 4, at
					x.look = -x.look
				end
			end
		end)
		s.ended = state
		return s
	end

	t.test("the child: what he has seen: the little man, then the other behind him, and that only while they look away", function()
		for seed = 1, 4 do
			local s = warned({ seed = seed, seen = 0 }, true)
			assert(s.ended == 4, "they never came so far: " .. s.ended)
			assert(s.first >= 5 and s.grew > s.first + 4, ("%d plates, then %d"):format(s.first, s.grew))
			assert(s.behind > 0.8, "nobody stands behind them")
			assert(s.said.Cry and s.jolts == 1, "he does not bend down over them")
			assert(s.nearest < 1.6 and s.near < 0.6, ("%.2f studs, for %.2f s"):format(s.nearest, s.near))
			assert(not body(s) and s.hush[#s.hush] == false, "he is still there")
			Stage.close(s)
		end
	end)

	t.test("the child: who does not turn round has only the breath at his back", function()
		local s = warned({ seed = 2, seen = 0 }, false)
		assert(s.behind > 0.8 and not s.said.Cry and s.jolts == 0, "he came without being looked at")
		assert(s.said.Breath and not body(s), "no breath")
		Stage.close(s)
	end)

	t.test("the child: nobody stands there for one who wants less motion, on the second visit, or if something else is due", function()
		for why, how in {
			["less motion"] = { options = { seed = 2, seen = 0, calm = true } },
			["the second visit"] = { options = { seed = 2, seen = 1 } },
			["something else is due"] = {
				options = { seed = 2, seen = 0 },
				set = function(s: any)
					s.allowLoud = false
				end,
			},
		} :: { [string]: any } do
			local s = warned(how.options, true, how.set)
			assert(s.ended == 4 and s.behind == 0 and not s.said.Cry and s.jolts == 0, why .. ": there was somebody")
			assert(s.said.Breath, why .. ": not even a breath")
			Stage.close(s)
		end
	end)

	t.test("the child: he does not stir near the hunter, over the map, or behind the page that somebody else has", function()
		for why, set in {
			["the hunter is near"] = function(s: any)
				s.hunterAt, s.hunterFar = V(0, -70, -30), 30
			end,
			["over the map"] = function(s: any)
				s.reading, s.silent = "", true
			end,
			["the page that is somebody else's"] = function(s: any)
				s.reading, s.silent, s.cards.turn = "The baker's page", true, true
			end,
			["a friend stands there"] = function(s: any)
				s.w.facts.friend = true
			end,
		} :: { [string]: any } do
			local s = Stage.new({ seed = 2, hollows = LONG, rows = { Lasts = 40, Walk = 900, Stand = 1, Rest = 1 } })
			set(s)
			Stage.run(s, Counts.begin(s.w), 8)
			assert(#s.all == 0 and chalk(s) == 0, why .. ": he writes")
			Stage.close(s)
		end
		-- and over any other page he does
		local s = Stage.new({ seed = 2, hollows = LONG, rows = { Lasts = 40, Walk = 900, Stand = 1, Rest = 1 } })
		s.reading, s.silent = "The baker's page", true
		Stage.run(s, Counts.begin(s.w), 8)
		assert(said(s, "ScratchOne") >= 5, "he does not write while they read")
		Stage.close(s)
	end)

	t.test("the child: he gets out: past them on the way up, a song from up there, and 400 on the last wall", function()
		local up = Config.get("Catacombs").Stairs.Up
		local rise = (up.Top - up.Bottom) / (up.Turns * math.pi * 2)
		local hand = if up.Clockwise then 1 else -1
		local function point(by: number, out: number): Vector3
			local a = math.rad(up.Door) + hand * by
			return V(up.X + math.cos(a) * out, up.Bottom + by * rise, up.Z + math.sin(a) * out)
		end
		local s = Stage.new({ seed = 2, at = point(1, 10), hollows = { { V(up.X - 14.4, -72, up.Z - 14.4), V(up.X + 14.4, 8, up.Z + 14.4) } }, rows = { Lasts = 90, Walk = 900, Stand = 90, Rest = 1 } })
		local reel = Counts.begin(s.w)
		local by = 1
		local below, passed, there = false, false, nil :: Vector3?
		Stage.run(s, reel, 14, function(x)
			by = math.min(by + 1.35 / 60, 18.4)
			x.feet = point(by, 10)
			x.look = (point(by + 0.7, 11) - point(by, 10)).Unit
			x.w.speed = function()
				return 14
			end
			local last = x.said.BareStep
			if last then
				local far = last.where.Y - x.feet.Y
				below = below or far < -4
				passed = passed or (below and far > 6)
			end
			local n, where = chalk(x)
			there = if n > 10 then where else there
		end)
		assert(below and passed, "he did not come from below and pass them")
		assert(s.said.Puff and s.dims == 1, "the flame does not feel him")
		assert(s.said.Hum and s.said.Hum.where.Y > -14, "nobody sings up there")
		assert(there and there.Y > -10 and there.Y < -4, "400 stands at " .. tostring(there))
		assert(steps(s) > 25 and not body(s), "too few steps")
		Stage.close(s)
	end)
end
