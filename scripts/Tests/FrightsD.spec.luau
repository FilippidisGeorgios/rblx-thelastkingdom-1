--!strict
--[[
	FrightsD.spec
	The frights that are made of light (Shared/Fear/Frights): the light that is no friend's (Stranger), what goes by before a candle
	(Crossing), whoever stands before one (BeforeCandle), and Edwin's lantern in the King's Wood. Each is asked for the rules that
	hold for all of them (Tests/FrightStage), and for what it is there for: that it is seen when it should be and not before, and that
	it answers who turns round, who runs into it, who does nothing at all.

	Location: TestService.Tests.FrightsD.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fear = ReplicatedStorage.Shared.Fear
local Frights = Fear.Frights
local Stage = require(script.Parent.FrightStage)

local BeforeCandle = require(Frights.BeforeCandle)
local Lamp = require(Fear.Lamp)
local Stranger = require(Frights.Stranger)

local spotOf: (any) -> any = BeforeCandle.spot :: any
local FLAT = Vector3.new(1, 0, 1)
local FLOOR, ROOF = -70, -60.4

-- The hollow of a way: a box round each piece of it, eight studs wide.
local function dug(points: { Vector3 }): { any }
	local all = {}
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		table.insert(all, {
			Vector3.new(math.min(a.X, b.X) - 4, FLOOR, math.min(a.Z, b.Z) - 4),
			Vector3.new(math.max(a.X, b.X) + 4, ROOF, math.max(a.Z, b.Z) + 4),
		})
	end
	return all
end

-- The points of light that are burning just now, and where they are.
local function burning(s: any): { Vector3 }
	local all = {}
	for _, p in s.root:GetDescendants() do
		if p.Name == "LampPoint" and not p:GetAttribute("GlintShut") then
			table.insert(all, p.Position)
		end
	end
	return all
end

local function toward(s: any, p: Vector3)
	local d = (p - s.feet) * FLAT
	if d.Magnitude > 0.1 then
		s.look = d.Unit
	end
end

local function off(s: any, p: Vector3): number
	return ((p - s.feet) * FLAT).Magnitude
end

-- How many bodies stand about, and the nearest of them.
local function standing(s: any): (number, number)
	local n, near = 0, math.huge
	for _, b in s.bodies do
		if b.used and b.at.Position.Y > -200 then
			n += 1
			near = math.min(near, off(s, b.at.Position))
		end
	end
	return n, near
end

--==========================================================================
-- a candle on a desk at the end of a way, as in the Catacombs: a flame with its light, and wax that shines
--==========================================================================
local function candle(o: any): any
	local solids = { { Vector3.new(-1.6, FLOOR, -31), Vector3.new(1.6, FLOOR + 1.6, -29.2) } }
	for _, box in o.solids or {} do
		table.insert(solids, box)
	end
	o.solids = solids
	local s = Stage.new(o)
	local path = o.where or "Marks.Paper1.PaperCandle"
	local flame = Stage.put(s, path .. ".Flame", CFrame.new(0, FLOOR + 3.7, -30), Vector3.new(0.2, 0.4, 0.2))
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range = Color3.new(1, 0.72, 0.44), 1.2, 7
	light.Parent = flame
	local wax = Stage.put(s, path .. ".Candle_2_Glow", CFrame.new(0, FLOOR + 3.3, -30), Vector3.new(0.3, 0.4, 0.3))
	flame.Material, wax.Material = Enum.Material.Neon, Enum.Material.Neon
	s.flame, s.wax = flame, wax
	s.glint = { any = { part = flame }, at = flame.Position, far = 30 }
	return s
end

-- They go to it, and stop `stop` studs before it.
local function walksTo(pace: number, stop: number?): (s: any, t: number) -> ()
	return function(s: any)
		if s.flame then
			toward(s, s.flame.Position)
			local far = off(s, s.flame.Position)
			s.glint.far = far
			s.walk = if far > (stop or 3.4) then pace else 0
		end
	end
end

--==========================================================================
-- the way from a bend of the Catacombs to the lever of the ossuary, as it is in the game
--==========================================================================
local WAY = {
	Vector3.new(92, FLOOR, -788), Vector3.new(76, FLOOR, -787), Vector3.new(60, FLOOR, -789), Vector3.new(44, FLOOR, -788), Vector3.new(28, FLOOR, -788),
	Vector3.new(28, FLOOR, -772), Vector3.new(13, FLOOR, -769), Vector3.new(-6, FLOOR, -775), Vector3.new(-20, FLOOR, -772), Vector3.new(-36, FLOOR, -772),
	Vector3.new(-36, FLOOR, -756),
}

local function maze(o: any): any
	o.at, o.look = o.at or WAY[2], o.look or Vector3.new(-1, 0, 0)
	o.hollows = dug(WAY)
	if o.more then
		table.insert(o.hollows, o.more)
	end
	local s = Stage.new(o)
	Stage.put(s, "Marks.lever_ossuary", CFrame.new(-38.7, -66, -756))
	return s
end

-- Somebody who follows the way at `speed` from its point `i` on.
local function follows(speed: number): (s: any) -> ()
	local at: { [any]: number } = {}
	return function(s: any)
		local i = at[s] or 3
		local to = WAY[i]
		if to and off(s, to) < 1.6 then
			i += 1
			to = WAY[i]
		end
		at[s] = i
		if to then
			toward(s, to)
			s.walk = speed
		else
			s.walk = 0
		end
	end
end

-- And who turns round as soon as a light burns behind him and is near.
local function turnsRound(speed: number): (s: any) -> ()
	local go = follows(speed)
	local since: { [any]: number } = {}
	return function(s: any)
		if not since[s] then
			go(s)
			for _, p in burning(s) do
				if off(s, p) < 12 and ((p - s.feet) * FLAT).Unit:Dot(s.look) < 0 then
					since[s] = s.t
				end
			end
		elseif s.t > since[s] + 0.4 then
			s.walk = 0
			local all = burning(s)
			if all[1] then
				toward(s, all[1])
			end
		end
	end
end

local LONG = { { Vector3.new(-4, FLOOR, 60), Vector3.new(4, ROOF, -80) } }

return function(t: any)
	--======================================================================
	-- Stranger
	--======================================================================
	t.test("Stranger: the rules, all four times, for who turns round and for who goes on", function()
		for seen = 0, 3 do
			local function make(calm: boolean): (any, any)
				local s = if seen == 0 or seen == 3 then maze({ seen = seen, seed = 3 + seen, calm = calm }) else Stage.new({ seen = seen, seed = 3 + seen, calm = calm, hollows = LONG, walk = 9 })
				return s, function()
					return Stranger.begin(s.w)
				end
			end
			if seen == 0 or seen == 3 then
				Stage.rules("Stranger " .. seen .. ", turns round", make, turnsRound(16), 30)
				Stage.rules("Stranger " .. seen .. ", goes on", make, follows(11), 40)
			else
				Stage.rules("Stranger " .. seen .. ", goes on", make, nil, 32)
				Stage.rules("Stranger " .. seen .. ", stands and turns", make, function(s: any, at: number)
					s.walk = if at < 1.5 then 9 else 0
					s.look = Vector3.new(0, 0, if at < 6.2 or at > 11 then -1 else 1)
				end, 32)
			end
		end
	end)

	t.test("Stranger, the first time: it goes before them to the lever, lets nobody come near, and there is nobody", function()
		local s = maze({ seed = 3 })
		local reel = Stranger.begin(s.w)
		local go = follows(16)
		local first: Vector3? = nil
		local nearest, last = math.huge, nil :: Vector3?
		Stage.run(s, reel, 9, function(x, at)
			go(x)
			local p = burning(x)[1]
			if p and at < 7 and (not last or (p - last).Magnitude < 4) then
				first = first or p
				last = p
				nearest = math.min(nearest, off(x, p))
			end
		end)
		assert(first and last, "nobody saw a light")
		assert(off({ feet = WAY[2] }, first :: Vector3) > 26, "it was near from the start: " .. off({ feet = WAY[2] }, first :: Vector3))
		assert(nearest > 13, "they nearly had it: " .. nearest)
		assert((last :: Vector3).X < 20, "it led them nowhere: " .. tostring(last))
		local heard = {}
		for _, one in s.all do
			table.insert(heard, ("%.1f %s"):format(one.t - 103, one.name))
		end
		assert(s.said.Hum and s.said.BootStep, "nobody carried it: " .. table.concat(heard, ", "))
		assert(standing(s) == 0, "somebody stands there")
		Stage.close(s)
	end)

	t.test("Stranger, the first time: whoever turns round has it thrust into his face, by nobody", function()
		local s = maze({ seed = 3 })
		local reel = Stranger.begin(s.w)
		local go = turnsRound(16)
		local closest, dark = math.huge, 0
		local over = Stage.run(s, reel, 30, function(x)
			go(x)
			for _, p in burning(x) do
				closest = math.min(closest, off(x, p))
			end
			dark += if x.w.dark.share() < 0.12 then 1 / 60 else 0
		end)
		assert(over < 30, "it does not end")
		assert(closest < 2.9, "it only came to " .. closest)
		assert(dark > 0.3 and dark <= 1.2, "dark for " .. dark)
		assert(s.said.Whoosh and s.said.Breath and s.jolts == 1)
		assert(#s.bodies == 0, "there is somebody after all")
		Stage.close(s)
	end)

	t.test("Stranger, the first time: whoever does not turn round is passed by it", function()
		-- (the passage goes on behind the lever's bend: there is way enough before them)
		local s = maze({ seed = 3, more = { Vector3.new(-120, FLOOR, -776), Vector3.new(-36, ROOF, -768) } })
		local reel = Stranger.begin(s.w)
		local go = follows(9)
		local behind, before = false, false
		Stage.run(s, reel, 40, function(x, at)
			if x.feet.X > -30 then
				go(x)
			else
				x.look, x.walk = Vector3.new(-1, 0, 0), 9
			end
			for _, p in burning(x) do
				local d = (p - x.feet) * FLAT
				if d.Magnitude < 12 then
					if d:Dot(x.look) < -3 then
						behind = true
					elseif behind and d:Dot(x.look) > 5 then
						before = true
					end
				end
			end
		end)
		assert(behind, "it never stood behind them")
		assert(before, "it did not go past them")
		Stage.close(s)
	end)

	t.test("Stranger, the second time: he stands before their eyes once, and walks away behind them", function()
		local s = Stage.new({ seen = 1, seed = 4, hollows = LONG })
		local reel = Stranger.begin(s.w)
		local showed, near, faced = 0, math.huge, true
		local behind = false
		Stage.run(s, reel, 30, function(x)
			local n, d = standing(x)
			if n == 1 and x.w.dark.share() < 0.1 and d < 8 then
				showed += 1 / 60
				near = math.min(near, d)
				local b = x.bodies[1]
				faced = faced and b.at.LookVector:Dot(x.look) < -0.95 and #burning(x) == 1
			elseif n == 1 and x.bodies[1].at.Position.Z > x.feet.Z + 5 then
				behind = true
				assert(x.bodies[1].at.LookVector.Z > 0.9, "he does not walk away")
			end
		end)
		assert(showed > 0.6 and showed < 0.85, "seen for " .. showed)
		assert(near > 3.5 and near < 4.6, "at " .. near .. " studs")
		assert(faced, "he does not look at them, or his lantern is out")
		assert(behind, "he did not go on behind them")
		Stage.close(s)
	end)

	t.test("Stranger, the second time: who walks into him finds the dark, and who has asked for less motion finds nobody", function()
		for _, speed in { 16, 24 } do
			local s = Stage.new({ seen = 1, seed = 4, hollows = { { Vector3.new(-4, FLOOR, 60), Vector3.new(4, ROOF, -400) } }, walk = speed })
			local reel = Stranger.begin(s.w)
			local touched = math.huge
			local showed = 0
			Stage.run(s, reel, 30, function(x)
				local n, d = standing(x)
				if n == 1 and x.bodies[1].at.Position.Z < x.feet.Z then
					touched = math.min(touched, d)
					showed += 1 / 60
				end
			end)
			assert(showed > 0.2, "they saw nothing of him: " .. showed)
			assert(touched > 1.7, "they went through him: " .. touched)
			Stage.close(s)
		end
		local s = Stage.new({ seen = 1, seed = 4, hollows = LONG, calm = true })
		local reel = Stranger.begin(s.w)
		Stage.run(s, reel, 30, function(x)
			local _, d = standing(x)
			assert(d > 5, "he is near: " .. d)
			assert(x.w.dark.share() > 0.2, "it is black")
		end)
		Stage.close(s)
	end)

	t.test("Stranger, the third time: a row of them, before whoever turns round and before whoever does not", function()
		for _, turns in { true, false } do
			local s = Stage.new({ seen = 2, seed = 5, hollows = LONG })
			local reel = Stranger.begin(s.w)
			local most, first, back = 0, math.huge, false
			local two = false
			Stage.run(s, reel, 20, function(x, at)
				two = two or #burning(x) == 2
				if turns then
					x.look = Vector3.new(0, 0, if at > 4 then 1 else -1)
				end
				local n, d = standing(x)
				if n > most then
					most, first = n, d
					back = x.bodies[1].at.Position.Z > x.feet.Z
					for _, b in x.bodies do
						assert(b.at.LookVector:Dot(x.look) < -0.8 and (b.at.Position - x.feet):Dot(x.look) > 0, b.name .. " does not look at them")
					end
				end
			end)
			assert(two, "there is none behind them")
			assert(most == 3, most .. " stand there")
			assert(first > 3 and first < 5, "the first at " .. first)
			assert(back == turns, "they stand where nobody looks")
			Stage.close(s)
		end
	end)

	t.test("Stranger: without room, without a lever, or with him at the lever nothing is touched", function()
		local function nothing(s: any, why: string)
			local before = #s.root:GetDescendants()
			assert(Stranger.begin(s.w) == nil, why)
			assert(#s.root:GetDescendants() == before and #s.copies == 0 and #s.bodies == 0, why .. ": something was put there")
			Stage.close(s)
		end
		for seen = 0, 3 do
			nothing(Stage.new({ seen = seen, hollows = { { Vector3.new(-4, FLOOR, 30), Vector3.new(4, ROOF, -30) } } }), "too short a passage")
		end
		local pulled = maze({ seed = 3 })
		pulled.root:FindFirstChild("lever_ossuary", true):SetAttribute("Turned", true)
		nothing(pulled, "every lever is pulled")
		local his = maze({ seed = 3 })
		his.hunterAt, his.hunterFar = Vector3.new(-20, FLOOR + 3, -772), 110
		nothing(his, "it leads them to him")
	end)

	--======================================================================
	-- before the candle
	--======================================================================
	t.test("BeforeCandle: the rules, for one who walks to it, who runs, who stops on the way and who never comes", function()
		for seen = 0, 3 do
			for i, comes in { walksTo(16), walksTo(24), walksTo(9, 14), walksTo(5, 28) } do
				Stage.rules(("BeforeCandle %d, %d"):format(seen, i), function(calm)
					local s = candle({ seen = seen, calm = calm, seed = seen * 4 + i })
					return s, function()
						return BeforeCandle.begin(s.w)
					end
				end, comes, 25)
			end
		end
	end)

	t.test("BeforeCandle: the first time nobody is there until it is dark; then he is between them and the light", function()
		for _, pace in { 9, 16, 24 } do
			local s = candle({})
			local reel = BeforeCandle.begin(s.w)
			local comes = walksTo(pace)
			local out, back, seen_, sets, odd = 0, 0, 0, 0, 0
			Stage.run(s, reel, 20, function(x, now)
				comes(x, now)
				local n, near = standing(x)
				local burns = x.flame.Transparency < 0.5
				odd += if burns == (x.wax.Transparency < 0.5) then 0 else 1
				if not burns and out == 0 then
					out = now
				elseif burns and out > 0 and back == 0 then
					back = now
				end
				if n > 0 then
					seen_ += 1
					assert(out > 0 and now > out + 0.3, ("%d: he is there at %.2f, it is out since %.2f"):format(pace, now, out))
					assert(x.w.dark.share() < 0.05, "their own light burns, and shows him")
					local b = x.bodies[1]
					assert((b.at.Position - x.feet):Dot(x.look) > 0 and off(x, x.flame.Position) > near, "he is not between them and the candle")
					assert(b.at.LookVector:Dot(-x.look) > 0.95, "he does not look at them")
					if seen_ == 1 then
						sets = near
					end
				end
			end)
			assert(out > 0 and back > out + 2.5 and back < out + 3.5, "it is out from " .. out .. " to " .. back)
			assert(odd < 6, "the wax shines without the flame for " .. odd .. " pictures")
			assert(seen_ > 17 and seen_ < 42, pace .. ": he is seen for " .. seen_ .. " pictures")
			assert(sets > 4.4 + pace * 0.15 and s.nearest > 1.8 and s.nearest < 3.6, ("%d: from %.1f to %.1f"):format(pace, sets, s.nearest))
			assert(s.jolts == 1 and s.said.Whoosh and s.said.Puff and s.said.BreathIn)
			Stage.close(s)
		end
		-- where a chest stands across the way he is on this side of it, not in it and not behind it
		local s = candle({ solids = { { Vector3.new(-4, FLOOR, -20), Vector3.new(4, FLOOR + 3, -18) } } })
		local comes = walksTo(16)
		Stage.run(s, BeforeCandle.begin(s.w), 20, function(x, now)
			comes(x, now)
			for _, b in x.bodies do
				assert(not b.used or b.at.Position.Y < -200 or b.at.Position.Z > -18, "he stands in it, at " .. b.at.Position.Z)
			end
		end)
		Stage.close(s)
	end)

	t.test("BeforeCandle: the second time his back, then only his head, then all of him; who looks away hears it behind", function()
		local s = candle({ seen = 1 })
		local comes = walksTo(9)
		local b: any, turned, came = nil, 0, 0
		Stage.run(s, BeforeCandle.begin(s.w), 25, function(x, now)
			comes(x, now)
			b = b or x.bodies[1]
			if b and b.used then
				-- (his back is toward them, all the time: it is the head that goes round)
				assert(b.at.LookVector:Dot(x.look) > 0.8, "he has turned round")
				if b.stare == 0 then
					assert(off(x, b.at.Position) > 11, "he does not hear them")
					assert(x.said.Neck == nil)
				end
				turned = math.max(turned, b.stare)
				if off(x, b.at.Position) < 5 then
					came += 1
					assert(b.stare > 0.99, "he comes and has not looked")
				end
			end
		end)
		assert(turned == 1 and came > 5, "he never came")
		assert(s.crossed > 3, "the far light was seen through him")
		assert(s.nearest > 2 and s.nearest < 3, "his face at " .. s.nearest)
		assert(s.jolts == 1 and s.said.Neck and s.said.Breath)
		Stage.close(s)

		local away = candle({ seen = 1 })
		local went = 0
		Stage.run(away, BeforeCandle.begin(away.w), 25, function(x, now)
			if x.said.Neck and went == 0 then
				went = now
				x.look, x.walk = -x.look, 0
			elseif went == 0 then
				comes(x, now)
			end
		end)
		assert(went > 0 and away.jolts == 0 and away.said.Neck.where == "behind" and not away.said.Whoosh, "he came though they looked away")
		assert(away.flame.Transparency < 0.5 and away.dims == 0, "the light failed")
		Stage.close(away)
	end)

	t.test("BeforeCandle: the third time her face over the flame, her hand, and theirs is blown out", function()
		for _, pace in { 9, 16, 24 } do
			local s = candle({ seen = 2 })
			local comes = walksTo(pace, 9)
			local bent, dark = false, 0
			Stage.run(s, BeforeCandle.begin(s.w), 25, function(x, now)
				comes(x, now)
				local b = x.bodies[1]
				if b and b.used and x.dims == 0 then
					local head = x.Shades.head(b)
					bent = bent or (b.bow > 5 and math.abs(head.Y - x.flame.Position.Y) < 1.6)
					assert(off(x, x.flame.Position) < off(x, b.at.Position), "she stands before it")
				end
				if x.dims > 0 and dark == 0 then
					dark = now
				end
			end)
			assert(bent, "she is not bent over it")
			assert(s.nearest > 3, "so near she may not be: " .. s.nearest)
			assert(dark > 0 and s.dims == 2 and s.jolts == 0, s.dims .. " times dark")
			assert(s.said.Puff.where == "left" or s.said.Puff.where == "right", "it is not at their ear")
			Stage.close(s)
		end
	end)

	t.test("BeforeCandle: a place is a candle far down the way, with room; and otherwise nothing is touched", function()
		local s = candle({})
		local spot = spotOf(s.w)
		assert(spot and spot.key == "0 -30", tostring(spot and spot.key))
		walksTo(16)(s, 0)
		s.feet = Vector3.new(0, FLOOR, -8)
		s.glint.far = 22
		assert(spotOf(s.w) == nil, "it begins before their eyes")
		s.glint = nil
		assert(spotOf(s.w) == nil)
		Stage.close(s)

		local function nothing(x: any, why: string)
			local before = #x.root:GetDescendants()
			assert(spotOf(x.w) == nil, why)
			assert(BeforeCandle.begin(x.w) == nil, why)
			assert(#x.root:GetDescendants() == before and #x.copies == 0 and #x.bodies == 0 and #x.glows == 0, why .. ": something was put there")
			Stage.close(x)
		end
		for seen = 0, 2 do
			nothing(candle({ seen = seen, where = "Ways.Candle" }), "a candle in a small room behind a hole")
		end
		-- (a lantern far off is no candle)
		local other = candle({})
		other.flame.Name = "LampPoint"
		nothing(other, "not a flame")
		-- no room to stand
		nothing(candle({ seen = 1, solids = { { Vector3.new(-4, FLOOR, -28.5), Vector3.new(4, FLOOR + 3.4, -24) } } }), "a wall of things before it")
	end)

	t.test("Lamp: it hangs from its ring, swings when that is moved, and comes to rest", function()
		local s = Stage.new({})
		local lamp = Lamp.new(s.w) :: any
		local ring = s.feet + Vector3.new(0, 4, -6)
		Lamp.hold(lamp, ring)
		assert((Lamp.flame(lamp) - (ring - Vector3.new(0, 1.13, 0))).Magnitude < 0.01, "it does not hang under its ring")
		Lamp.light(lamp)
		assert(#burning(s) == 1 and #s.glows == 1)
		local most = 0
		for i = 1, 600 do
			if i < 30 then
				ring += Vector3.new(0.12, 0, 0)
			end
			Lamp.hold(lamp, ring, 1 / 60)
			local swung = ((Lamp.flame(lamp) - ring) * FLAT).Magnitude
			most = math.max(most, swung)
			assert(math.abs((Lamp.flame(lamp) - ring).Magnitude - 1.13) < 0.02, "the string is longer than it is")
		end
		assert(most > 0.15 and most < 0.7, "it swung " .. most)
		assert(((Lamp.flame(lamp) - ring) * FLAT).Magnitude < 0.03, "it never comes to rest")
		Lamp.out(lamp)
		assert(#burning(s) == 0 and not s.glows[1].on)
		Lamp.away(lamp)
		assert(s.root:FindFirstChild("LampPoint", true) == nil)
		Stage.close(s)
	end)
end
