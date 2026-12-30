--!strict
--[[
	FrightsD.spec
	The frights that are made of light (Shared/Fear/Frights): the light that is no friend's (Stranger), what goes by before a candle
	(Crossing), whoever stands before one (BeforeCandle), and Edwin's lantern in the King's Wood. Each is asked for the rules that
	hold for all of them (Tests/FrightStage), and for what it is there for: that it is seen when it should be and not before, and that
	it answers who turns round, who runs into it, who does nothing at all.

	Location: TestService.Tests.FrightsD.spec
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fear = ReplicatedStorage.Shared.Fear
local Frights = Fear.Frights
local Stage = require(script.Parent.FrightStage)

local BeforeCandle = require(Frights.BeforeCandle)
local Crossing = require(Frights.Crossing)
local Dark = require(Fear.Dark)
local Edwin = require(Frights.Edwin)
local Fright = require(Fear.Fright)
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

--[[
	Nobody comes or goes before their eyes while any light falls on him: theirs, one that he carries, a candle, a fire. (Asked at every
	picture; the answer is what was wrong.)
]]
local function slips(s: any): string?
	if not s.flames then
		s.flames, s.heads, s.share = {}, {}, 1
		for _, d in s.root:GetDescendants() do
			if d:IsA("PointLight") and d.Range > 4 then
				table.insert(s.flames, { light = d, full = d.Brightness, was = 0 })
			end
		end
	end
	-- (what shines now and did in the picture before)
	local share, dim, wrong = Dark.share(), if s.w.calm then 0.42 else 0.22, nil :: string?
	for _, g in s.glows do
		g.was, g.is = g.is, g.on or s.t < (g.cools or 0) - 0.04
	end
	for _, f in s.flames do
		-- (the camp's fire: only when its mark says so)
		local cold = f.light.Name == "FlameLight" and not s.root.Marks.Fire_camp:GetAttribute("Burns")
		f.is = if f.light.Enabled and not cold then f.light.Brightness / f.full else 0
	end
	-- (how far their own light shows somebody, and how far one sees at all: under the ground the dark begins at twenty studs)
	local shows, ends = if s.w.area == "wood" then 20 else 15, if s.w.area == "wood" then 40 else 20
	for _, b in s.bodies do
		local before: any = s.heads[b] or {}
		local now: any = { head = if b.used and b.at.Position.Y > -200 then s.Shades.head(b) else nil }
		local at: Vector3? = now.head or before.head
		if at and (now.head == nil) ~= (before.head == nil) and Fright.sees(s.w, at, 40) then
			local far = (at - s.eye().Position).Magnitude
			local why = if far < shows and math.min(share, s.share) > dim then ("their light is at %.2f"):format(share) else nil
			-- (a light is weaker the farther it falls)
			for _, g in s.glows do
				if g.is and g.was and (1 - math.min((g.point.WorldPosition - at).Magnitude / g.light.Range, 1)) ^ 2 * g.light.Brightness > 0.05 then
					why = why or "a small light is on him"
				end
			end
			for _, f in s.flames do
				local falls = (1 - math.min((f.light.Parent.Position - at).Magnitude / f.light.Range, 1)) ^ 2
				if math.min(f.is, f.was) > dim and falls * math.min(f.is, f.was) * f.full > 0.05 then
					why = why or ("%s is at %.2f"):format(f.light.Parent.Name, f.is)
				end
			end
			if why and far < ends then
				wrong = ("%s %s before their eyes, %.1f studs off: %s"):format(b.name, if now.head then "comes" else "goes", far, why)
			end
		end
		s.heads[b] = now
	end
	s.share = share
	for _, f in s.flames do
		f.was = f.is
	end
	return wrong
end
-- They do what they do, and at every picture that is asked.
local function watched(does: ((s: any, t: number) -> ())?): (s: any, t: number) -> ()
	return function(s, t)
		local wrong = slips(s)
		assert(not wrong, ("%.2f s: %s"):format(t, tostring(wrong)))
		if does then
			does(s, t)
		end
	end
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

--==========================================================================
-- a small light far down a passage, and whether it is seen just now
--==========================================================================
local function farLight(o: any): any
	o.hollows = { { Vector3.new(-4, FLOOR, o.back or 44), Vector3.new(4, ROOF, -84) } }
	local s = Stage.new(o)
	s.lights, s.gone = {}, {}
	for i, far in o.lights or { 60 } do
		local flame = Stage.put(s, ("Halls.Candle%d.Flame"):format(i), CFrame.new((i - 1) * 1.5, FLOOR + 3.7, -far), Vector3.new(0.2, 0.4, 0.2))
		s.lights[i] = { part = flame, kind = o.kind or "candle", till = 0 }
	end
	-- (as Client/Controllers/GlintController answers it)
	s.w.glint = function(from: number, to: number, half: number): any
		local eye = s.eye()
		local best, most = nil :: any, math.cos(math.rad(half))
		for _, l in s.lights do
			local way = l.part.Position - eye.Position
			local mid = way.Unit:Dot(eye.LookVector)
			if way.Magnitude >= from and way.Magnitude <= to and mid > most then
				best, most = { any = l, at = l.part.Position, far = way.Magnitude }, mid
			end
		end
		return best
	end
	s.w.cross = function(g: any, seconds: number)
		s.crossed += 1
		g.any.till = s.t + seconds
		assert(seconds == 0 or (g.any.part.Position - s.eye().Position).Magnitude > 20, "a candle that is seen itself is hidden")
	end
	return s
end

-- Runs it, and answers when each light was gone: `{ i, from, seconds }`, one after another.
local function darks(s: any, reel: any, seconds: number, does: ((s: any, t: number) -> ())?): ({ any }, number)
	local list: { any }, now: { [number]: any } = {}, {}
	local over = Stage.run(s, reel, seconds, function(x, at)
		if does then
			does(x, at)
		end
		for i, l in x.lights do
			local gone = x.t < l.till
			if gone and not now[i] then
				now[i] = { i = i, from = at, seconds = 0 }
				table.insert(list, now[i])
			elseif not gone then
				now[i] = nil
			end
			if gone then
				now[i].seconds += 1 / 60
			end
		end
	end)
	return list, over
end

local function heard(s: any): string
	local all = {}
	for _, one in s.all do
		table.insert(all, one.name)
	end
	return table.concat(all, " ")
end

--==========================================================================
-- the charcoal burners' clearing in the King's Wood: a slate, a place for a fire, a hut (without walls), and trees too far off to matter
--==========================================================================
local SLATE, STOOD, HEARTH = Vector3.new(86, 2, -1450), Vector3.new(46, 2, -1442), Vector3.new(96, 2, -1436)
local DOOR, IN = Vector3.new(80.8, 2, -1449.3), Vector3.new(0.342, 0, 0.94) -- (and the way into the hut)

local function camp(o: any): any
	o.area, o.at, o.look = "wood", o.at or Vector3.new(87, 2, -1455), o.look or Vector3.new(0, 0, 1)
	o.hollows = { { Vector3.new(-60, 2, -1580), Vector3.new(240, 70, -1300) } }
	local s = Stage.new(o)
	Stage.put(s, "Marks.Fire_camp", CFrame.new(HEARTH), Vector3.new(3, 1, 3))
	Stage.put(s, "Places.CharcoalCamp.Billet", CFrame.new(100, 2.3, -1446), Vector3.new(4, 0.8, 0.8))
	-- the fire's light, as the server puts it there (Trial/Forest, Trial/Util.flame): it counts from when the mark says `Burns`
	local light = Instance.new("PointLight")
	light.Name, light.Range, light.Brightness = "FlameLight", 34, 2.4
	light.Parent = Stage.put(s, "Fire_camp", CFrame.new(HEARTH - Vector3.new(0, 0.8, 0)))
	CollectionService:AddTag(light, "TLK_Lod")
	-- (a light that goes out slowly still shines until `cools`)
	local glow = s.Shades.glow
	s.Shades.glow = function(...)
		local g = glow(...)
		local off_ = g.off
		g.off = function(seconds: number?)
			if g.on then
				g.cools = s.t + (seconds or 0.1)
			end
			off_(seconds)
		end
		return g
	end
	return s
end

-- The thread lasts as long as they are in the wood: here so many seconds.
local function thread(s: any, seconds: number): any
	local reel = Edwin.begin(s.w) :: any
	assert(reel, "there is no lantern")
	reel:ends(seconds)
	return reel
end

local function him(s: any): any
	for _, b in s.bodies do
		if b.used then
			return b
		end
	end
	return nil
end

-- Somebody who does one thing after another. (Stage.rules makes many of them: what each is at is kept with its stage.)
type Deed = (s: any, since: number) -> boolean -- true: that is done
local function one(deeds: { Deed }): (s: any, t: number) -> ()
	return function(s: any, t: number)
		s.deed, s.since = s.deed or 1, s.since or t
		local deed = deeds[s.deed]
		if deed and deed(s, t - s.since) then
			s.deed, s.since = s.deed + 1, t
		end
	end
end
local function looks(at: Vector3, seconds: number): Deed
	return function(s, since)
		toward(s, at)
		s.walk = 0
		return since >= seconds
	end
end
local function goes(at: Vector3, pace: number, stop: number?): Deed
	return function(s)
		local far = off(s, at)
		s.walk = if far > (stop or 1) then pace else 0
		if far > (stop or 1) then
			toward(s, at)
		end
		return s.walk == 0
	end
end
local function reads(s: any, since: number): boolean
	toward(s, SLATE)
	s.reading = if since < 1.5 then "Scratched on a slate" else nil
	return since > 1.6
end
-- They have him before their eyes, wherever he is.
local function looksAtHim(seconds: number): Deed
	return function(s, since)
		local is = him(s)
		if is then
			toward(s, is.at.Position)
		end
		return since >= seconds
	end
end
local function runsAtHim(seconds: number, pace: number): Deed
	return function(s, since)
		local is = him(s)
		if is then
			toward(s, is.at.Position)
		end
		s.walk = if is and since < seconds then pace else 0
		return since >= seconds or not is
	end
end
-- Both hands at the fire. `catches`: until it burns; otherwise they let go.
local function holds(seconds: number, catches: boolean): Deed
	return function(s, since)
		toward(s, HEARTH)
		s.hand = if since < seconds then { name = "FirePrompt_camp" } else nil
		if since < seconds or not catches then
			return since >= seconds
		end
		local fire = Stage.put(s, "Marks.Fire_camp")
		local burns = since > seconds + 1.5
		fire:SetAttribute("Catches", if burns then nil else true)
		fire:SetAttribute("Burns", if burns then true else nil)
		return burns
	end
end
local AWAY = Vector3.new(130, 2, -1500)
local GLANCES: { Deed } = { looks(AWAY, 0.5), reads, looks(STOOD, 1), looks(HEARTH, 1.4), looks(STOOD, 1.2), looks(HEARTH, 1.4), looks(STOOD, 1.2), looks(HEARTH, 2.6) }
local function with(more: { Deed }): { Deed }
	local all = table.clone(GLANCES)
	table.move(more, 1, #more, #all + 1, all)
	return all
end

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
				Stage.rules("Stranger " .. seen .. ", turns round", make, watched(turnsRound(16)), 30)
				Stage.rules("Stranger " .. seen .. ", goes on", make, watched(follows(11)), 40)
			else
				Stage.rules("Stranger " .. seen .. ", goes on", make, watched(), 32)
				Stage.rules("Stranger " .. seen .. ", stands and turns", make, watched(function(s: any, at: number)
					s.walk = if at < 1.5 then 9 else 0
					s.look = Vector3.new(0, 0, if at < 6.2 or at > 11 then -1 else 1)
				end), 32)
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
				end, watched(comes), 25)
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
		-- (a lantern far off is no candle: not that of the dead, and not a friend's)
		local other = candle({})
		other.flame.Name = "LampPoint"
		nothing(other, "not a flame")
		for seen = 0, 2 do
			local friend = candle({ seen = seen })
			friend.glint.any.kind = "lantern"
			nothing(friend, "a friend's lantern")
		end
		-- no room to stand
		nothing(candle({ seen = 1, solids = { { Vector3.new(-4, FLOOR, -28.5), Vector3.new(4, FLOOR + 3.4, -24) } } }), "a wall of things before it")
	end)

	--======================================================================
	-- somebody goes past a far light
	--======================================================================
	t.test("Crossing: the rules, for who stands, who walks to it, who runs, who turns round and who runs after him", function()
		local ways: { any } = {
			function() end,
			function(s: any)
				s.walk = if s.feet.Z > -54 then 16 else 0
			end,
			function(s: any)
				s.walk = if s.feet.Z > -54 then 24 else 0
			end,
			function(s: any, at: number)
				s.look = Vector3.new(0, 0, if at > 1.8 then 1 else -1)
			end,
			function(s: any, at: number)
				s.look = Vector3.new(0, 0, if at > 3.4 then 1 else -1)
				s.walk = if at > 3.6 then 16 else 0
			end,
		}
		for seen = 0, 3 do
			for i, does in ways do
				Stage.rules(("Crossing %d, %d"):format(seen, i), function(calm)
					local s = farLight({ seen = seen, calm = calm, seed = seen * 5 + i })
					return s, function()
						return Crossing.begin(s.w)
					end
				end, watched(does), 19)
			end
		end
	end)

	t.test("Crossing, the first time: past it, and back again before whoever still looks", function()
		for _, looks in { true, false } do
			local s = farLight({})
			local list = darks(s, Crossing.begin(s.w), 6, function(x, at)
				x.look = if looks or at < 0.6 then Vector3.new(0, 0, -1) else Vector3.new(1, 0, -1).Unit
			end)
			assert(#list == if looks then 2 else 1, #list .. " times")
			assert(math.abs(list[1].seconds - 0.28) < 0.04, "as wide as " .. list[1].seconds)
			assert(not looks or (list[2].from > 1.5 and list[2].seconds > 0.45), "he does not turn round")
			assert(#s.all == 0 and s.dims == 0, "it makes a sound: " .. heard(s))
			Stage.close(s)
		end
	end)

	t.test("Crossing, the second time: gone as long as they look, there when they look away; and then a breath", function()
		local s = farLight({ seen = 1, seed = 2 })
		local away, back = 0, 0
		local _, over = darks(s, Crossing.begin(s.w), 30, function(x, at)
			local off_ = at > 2 and at < 3.5
			x.look = if off_ then Vector3.new(1, 0, -1.4).Unit else Vector3.new(0, 0, -1)
			local gone = x.t < x.lights[1].till
			if off_ and at > 2.3 then
				away += if gone then 1 else 0
			elseif at > 3.8 and at < 4.8 then
				back += if gone then 1 else 0
			end
			assert(x.said.Breath == nil or not gone, "he breathes behind them, and stands there")
		end)
		assert(away == 0, "it is gone though nobody looks: " .. away)
		assert(back > 45, "it burns though they look: " .. back)
		assert(over < 12 and heard(s) == "Breath" and s.said.Breath.where == "behind", ("%.1f: %s"):format(over, heard(s)))
		Stage.close(s)

		-- they come near: he is gone before the candle itself is seen
		local near = farLight({ seen = 1, seed = 2, walk = 16 })
		local list = darks(near, Crossing.begin(near.w), 30, function(x)
			x.walk = if x.feet.Z > -54 then 16 else 0
		end)
		assert(list[1].from < 0.1 and heard(near) == "Breath", heard(near))
		Stage.close(near)
	end)

	t.test("Crossing, the third time: one light after another, then their own; and he goes on behind them", function()
		local s = farLight({ seen = 2, lights = { 48, 70, 30 } })
		local list = darks(s, Crossing.begin(s.w), 12)
		assert(#list == 3 and list[1].i == 2 and list[2].i == 1 and list[3].i == 3, "not from the farthest to the nearest")
		assert(list[1].seconds < list[2].seconds and list[2].seconds < list[3].seconds, "not each for longer")
		assert(s.dims == 1, "their own did not go out")
		local steps = 0
		for _, one in s.all do
			if one.name == "BareStep" then
				steps += 1
				assert(one.where.Z > 4, "he walks before them")
			end
		end
		assert(steps >= 3, steps .. " steps")
		Stage.close(s)

		-- one light alone is gone three times; and all of it is sooner for who comes to it
		local took = {}
		for _, pace in { 0, 16 } do
			local one = farLight({ seen = 2, walk = pace })
			local dark = 0
			local gone = darks(one, Crossing.begin(one.w), 12, function(x, at)
				x.walk = if x.feet.Z > -54 then pace else 0
				if x.dims > 0 and dark == 0 then
					dark = at
				end
			end)
			assert(#gone == 3 or pace > 0, #gone .. " times")
			table.insert(took, dark)
			Stage.close(one)
		end
		assert(took[1] > 2.6 and took[1] < 3.3 and took[2] < took[1] * 0.65, took[1] .. " and " .. took[2])
	end)

	t.test("Crossing, the third time: who turns round sees his back, and he stops; who runs after him has the dark, and nobody", function()
		for _, runs in { false, true } do
			local s = farLight({ seen = 2 })
			local seen_, near, first, stood = 0, math.huge, 0, 0
			local over = Stage.run(s, Crossing.begin(s.w), 16, function(x, at)
				first = if first == 0 and x.said.BareStep then at else first
				if first > 0 and at > first + 0.35 then
					x.look, x.walk = Vector3.new(0, 0, 1), if runs and at > first + 0.8 then 16 else 0
				end
				for _, b in x.bodies do
					if b.used and x.look.Z > 0 then
						seen_ += 1
						near = math.min(near, off(x, b.at.Position))
						stood += if b.trip then 0 else 1
						assert(b.at.LookVector.Z > 0.9 and not b.looks, "he looks round")
					end
				end
			end)
			assert(over < 16 and seen_ > 25, "they saw him for " .. seen_ .. " pictures")
			assert(near > 3, "at " .. near)
			assert(s.dims == if runs then 2 else 1, s.dims .. " times dark")
			assert(runs or (stood > 60 and stood < 90), "he stood for " .. stood .. " pictures")
			Stage.close(s)
		end
		-- a wall at their back, or a friend: nobody
		for _, friend in { false, true } do
			local s = farLight({ seen = 2, back = if friend then 44 else 7 })
			s.others = if friend then { Vector3.new(0.3, FLOOR, 6) } else {}
			Stage.run(s, Crossing.begin(s.w), 12, function(x)
				assert(standing(x) == 0, "he stands in the wall, or in a friend")
			end)
			assert(s.dims == 1 and not s.said.BareStep)
			Stage.close(s)
		end
	end)

	t.test("Crossing, the fourth time: two steps behind them; and wherever they turn, the next is behind them too", function()
		local s = farLight({ seen = 3 })
		local list = darks(s, Crossing.begin(s.w), 12, function(x, at)
			x.look = Vector3.new(0, 0, if at > 2 then 1 else -1)
		end)
		assert(#list == 1 and list[1].seconds > 1.8 and list[1].seconds < 2.3, "gone for " .. list[1].seconds)
		assert(heard(s) == "BareStep BareStep BareStep", heard(s))
		assert(s.all[1].where.Z > 6 and s.all[2].where.Z > 3 and s.all[2].where.Z < s.all[1].where.Z and s.all[3].where.Z < -3, "not behind them")
		assert(#s.bodies == 0, "there is somebody")
		Stage.close(s)

		local stays = farLight({ seen = 3 })
		darks(stays, Crossing.begin(stays.w), 12)
		assert(heard(stays) == "BareStep BareStep Breath", heard(stays))
		Stage.close(stays)
	end)

	t.test("Crossing: a place is a small light they have had before their eyes for a while; without one nothing is touched", function()
		local spot: (any) -> any = Crossing.spot :: any
		-- (asked five times a second; `does` before each)
		local function first(s: any, seconds: number, does: ((at: number) -> ())?): (any, number)
			local at = 0
			while at < seconds do
				if does then
					does(at)
				end
				local is = spot(s.w)
				if is then
					return is, at
				end
				s.t += 0.2
				at += 0.2
			end
			return nil, at
		end
		local s = farLight({})
		local is, at = first(s, 5)
		assert(is and is.key == s.lights[1].part and at >= 1 and at < 1.7, "after " .. at)
		assert(Crossing.begin(s.w, is) ~= nil)
		Stage.close(s)

		-- who only sweeps over it has not had it before his eyes
		local sweeps = farLight({})
		assert(first(sweeps, 8, function(now)
			sweeps.look = if now % 1.2 < 0.7 then Vector3.new(0, 0, -1) else Vector3.new(1, 0, 0)
		end) == nil, "he has hardly seen it")
		Stage.close(sweeps)

		-- a friend's lantern: again after some minutes, not before
		local friend = farLight({ kind = "lantern" })
		friend.t = 300
		local a = first(friend, 3)
		friend.t = 340
		local b = first(friend, 3)
		friend.t = 460
		local c = first(friend, 3)
		assert(a.key == b.key and a.key ~= c.key, "a friend's lantern")
		Stage.close(friend)

		for seen = 0, 3 do
			local none = farLight({ seen = seen, lights = { 22 } })
			local before = #none.root:GetDescendants()
			assert(first(none, 3) == nil and Crossing.begin(none.w) == nil, "there is no far light")
			assert(#none.root:GetDescendants() == before and #none.bodies == 0 and none.crossed == 0, "something was touched")
			Stage.close(none)
		end
	end)

	--======================================================================
	-- Edwin's lantern
	--======================================================================
	t.test("Edwin: the rules, for who turns round, who does not, who goes to him, who runs at him and who lights the fire", function()
		local BY_THE_FIRE = Vector3.new(97, 2, -1441)
		-- (how often he has been met before, for how long it is played, what they do)
		local ways: { { seen: number, long: number, deeds: { Deed } } } = {
			{ seen = 0, long = 24, deeds = with({ looksAtHim(5), goes(AWAY, 16) }) },
			{ seen = 0, long = 30, deeds = with({ looks(HEARTH, 14) }) },
			{ seen = 0, long = 20, deeds = with({ looksAtHim(1.2), runsAtHim(2, 16), looks(AWAY, 3) }) },
			{ seen = 0, long = 16, deeds = { looks(AWAY, 0.5), goes(STOOD, 16), looks(STOOD, 1.5), goes(AWAY, 16) } },
			{ seen = 0, long = 14, deeds = { looks(AWAY, 0.5), goes(STOOD, 24), looks(AWAY, 1), goes(AWAY, 24) } },
			{ seen = 0, long = 16, deeds = { goes(BY_THE_FIRE, 16), holds(3, false), looksAtHim(4), runsAtHim(2, 24) } },
			{ seen = 0, long = 34, deeds = { goes(BY_THE_FIRE, 16), holds(5, true), looks(STOOD, 1), looks(HEARTH, 1), looksAtHim(8), runsAtHim(3, 16) } },
			{ seen = 1, long = 26, deeds = with({ looksAtHim(6), goes(AWAY, 16) }) },
			{ seen = 1, long = 24, deeds = with({ looksAtHim(3.2), runsAtHim(2, 24) }) },
			{ seen = 2, long = 18, deeds = { goes(DOOR + IN * 4.6, 9), looks(DOOR + IN * 12, 2.5), looks(DOOR - IN * 6, 5) } },
			{ seen = 2, long = 14, deeds = { goes(DOOR + IN * 4.6, 9), looks(DOOR + IN * 12, 2.5), looks(DOOR - IN * 6, 1), runsAtHim(2, 24) } },
		}
		for i, way in ways do
			Stage.rules(("Edwin %d"):format(i), function(calm)
				local s = camp({ seen = way.seen, calm = calm, seed = i })
				return s, function()
					return thread(s, way.long)
				end
			end, watched(one(way.deeds)), way.long + 1)
		end
	end)

	t.test("Edwin: his light is nearer whenever they do not look, and never while they do; then he is behind them", function()
		local s = camp({})
		local last: Vector3? = nil
		local far: { number } = {}
		local before = math.huge
		local does = one(GLANCES)
		Stage.run(s, thread(s, 30), 14, function(x, at)
			does(x, at)
			local is = burning(x)[1]
			if is and (last == nil or (is - last :: Vector3).Magnitude > 4) then
				table.insert(far, math.round(off(x, is)))
				assert(x.look:Dot(((is - x.eye().Position) * FLAT).Unit) < 0.65, ("before their eyes, at %.1f"):format(at))
			end
			last = is or last
			local he = him(x)
			before = if he and off(x, he.at.Position) < 12 then math.min(before, x.look:Dot(((he.at.Position - x.feet) * FLAT).Unit)) else before
		end)
		assert(#far >= 4 and far[1] > 40 and math.abs(far[2] - 28) < 2 and math.abs(far[3] - 17) < 2 and far[4] <= 15, "at " .. table.concat(far, ", "))
		assert(before < -0.7, "he does not come up behind them: " .. before)
		Stage.close(s)
	end)

	t.test("Edwin: he looks into their face, and it is not she; then nobody, and the light is where it always was", function()
		for _, turns in { true, false } do
			local s = camp({})
			local near, stood = math.huge, 0
			local does = watched(one(with(if turns then { looksAtHim(4), goes(Vector3.new(130, 2, -1470), 16), looks(Vector3.new(200, 2, -1470), 8) } else { looks(HEARTH, 14) })))
			Stage.run(s, thread(s, 60), if turns then 28 else 24, function(x, at)
				does(x, at)
				local he = him(x)
				if he and x.said.BreathIn then
					near = math.min(near, off(x, he.at.Position))
					stood += if off(x, he.at.Position) < 4.6 then 1 / 60 else 0
				end
			end)
			assert(heard(s):find("Squeal BreathIn .*Breath") and #s.louds == 1, heard(s))
			assert(near > 3 and near < 4.4 and stood > 1.2 and stood < 4, ("%.1f studs, for %.1f s"):format(near, stood))
			assert(s.dims == 1 and him(s) == nil, "he does not go")
			if turns then
				local lit = burning(s)
				assert(#lit == 1 and ((lit[1] - STOOD) * FLAT).Magnitude < 3, "it does not burn where it always was")
			end
			Stage.close(s)
		end
	end)

	t.test("Edwin: while they light the fire he comes up behind them; when it burns he goes home", function()
		-- nobody turns round: a ring creaks, and there is nobody
		local s = camp({ at = Vector3.new(97, 2, -1441) })
		local door = DOOR - IN * 1.7
		local knocked, inside, most = nil :: Vector3?, 0, 0
		local does = watched(one({
			looks(HEARTH, 1), holds(5, true), looks(STOOD, 1), looksAtHim(12),
			goes(Vector3.new(88, 2, -1457), 12), looks(DOOR + IN * 4, 9),
		} :: { Deed }))
		Stage.run(s, thread(s, 99), 48, function(x, at)
			does(x, at)
			local he = him(x)
			if x.hand and he then
				most = math.max(most, off(x, he.at.Position))
				inside = math.max(inside, x.look:Dot(((he.at.Position - x.feet) * FLAT).Unit))
			end
			if x.said.KnockWood and not knocked and he then
				knocked = he.at.Position
			end
		end)
		assert(most > 5 and most <= 15 and inside < 0.5, ("%.1f studs, %.2f"):format(most, inside))
		local all = heard(s)
		assert(all:find("Squeal .*Branch .*KnockWood KnockWood Hum"), all)
		assert(knocked and ((knocked - door) * FLAT).Magnitude < 2, "he knocks somewhere else")
		assert(him(s) == nil and #burning(s) == 0 and not s.glows[1].on, "he does not go")
		local wood = 0
		for _, c in s.copies do
			if c.Name == "Billet" and (((c :: any).Position - (DOOR + IN * 4.4)) * FLAT).Magnitude < 4 then
				wood += 1
			end
		end
		assert(wood == 5, wood .. " billets in his house")
		Stage.close(s)

		-- the third fire is the Huntsman's own
		local third = camp({ at = Vector3.new(97, 2, -1441), facts = { fires = 2 } })
		Stage.run(third, thread(third, 99), 6, one({ looks(HEARTH, 1), holds(4, false) } :: { Deed }))
		assert(third.dims == 0 and him(third) == nil, "at the third fire")
		Stage.close(third)
	end)

	t.test("Edwin: who runs to him before his door finds nobody, nor in his house; when they have gone he is at home", function()
		local s = camp({ at = Vector3.new(97, 2, -1441) })
		local house = DOOR + IN * 4.4
		local ran, empty, home = 0, 0, 0
		local say, hum = s.w.say, nil :: any
		s.w.say = function(name: string, ...)
			local said = say(name, ...)
			hum = if name == "Hum" then said else hum
			return said
		end
		local does = watched(one({
			looks(HEARTH, 1), holds(5, true), looksAtHim(3), goes(Vector3.new(92, 2, -1458), 12),
			function(x) -- until somebody hums in there
				local he = him(x)
				toward(x, if he then he.at.Position else DOOR)
				return hum ~= nil
			end,
			goes(DOOR - IN * 2.5 + Vector3.new(1, 0, 0), 22), goes(DOOR + IN * 2, 22), looks(house, 3),
			goes(DOOR - IN * 3, 16), goes(Vector3.new(97, 2, -1456), 16), looks(AWAY, 3),
		} :: { Deed }))
		Stage.run(s, thread(s, 99), 50, function(x, at)
			does(x, at)
			local he = him(x)
			if x.deed == 8 and at - x.since > 0.5 then
				ran += 1
				empty += if not he and #burning(x) == 0 then 1 else 0
			elseif x.deed == 11 and at - x.since > 2.5 then
				local lit = burning(x)[1]
				home += if he and lit and ((he.at.Position - house) * FLAT).Magnitude < 1.5 and ((lit - house) * FLAT).Magnitude < 3 then 1 else 0
			end
		end)
		assert(ran > 100 and empty == ran, ("he was in there: %d of %d"):format(ran - empty, ran))
		assert(home > 20, "he has not come home")
		assert(hum and not hum.alive(), "somebody hums on")
		Stage.close(s)
	end)

	t.test("Edwin, the second time: he leaves them his lantern; the third time he knocks at his own door", function()
		local s = camp({ seen = 1, at = Vector3.new(92, 2, -1441), look = Vector3.new(0, 0, 1) })
		local does = watched(one({ looks(HEARTH, 6), looks(STOOD, 1), looks(HEARTH, 1.4), looks(STOOD, 1.2), looks(HEARTH, 1.4), looks(STOOD, 1.2), looks(HEARTH, 2.6), looksAtHim(7) } :: { Deed }))
		Stage.run(s, thread(s, 99), 24, does)
		local lit = burning(s)
		assert(heard(s):find("Squeal BreathIn Iron"), heard(s))
		assert(him(s) == nil and #lit == 1 and off(s, lit[1]) < 5 and lit[1].Y < 3, "it does not burn before their feet, alone")
		Stage.run(s, nil, 0.1)
		Stage.close(s)

		local home = camp({ seen = 2, at = Vector3.new(94, 2, -1461) })
		local sang, stopped = 0, 0
		local saw = 0
		Stage.run(home, thread(home, 99), 16, function(x, at)
			one({ looks(DOOR, 1), goes(DOOR + IN * 4.6, 8), looks(DOOR + IN * 12, 2.5), looks(DOOR - IN * 6, 7) } :: { Deed })(x, at)
			sang = if x.said.Hum and sang == 0 then at else sang
			local he = him(x)
			if he then
				stopped = if stopped == 0 then at else stopped
				saw += if x.look:Dot(-IN) > 0.9 then 1 / 60 else 0
				assert(off(x, he.at.Position) > 3.5 and ((he.at.Position - DOOR) * FLAT).Magnitude < 4, "he does not stand in the doorway")
			end
		end)
		assert(sang > 0 and stopped > sang and heard(home):find("Hum KnockWood KnockWood"), heard(home))
		assert(saw > 1.5 and saw < 4.5 and him(home) == nil and home.dims == 1, ("%.1f s"):format(saw))
		assert(#burning(home) == 0, "his lantern is not cold")
		Stage.close(home)
	end)

	t.test("Edwin: he is nowhere while the Huntsman is near; and without a lantern nothing is touched", function()
		local s = camp({})
		s.hunterFar = 40
		Stage.run(s, thread(s, 60), 14, one(with({})))
		assert(#burning(s) == 0 and him(s) == nil and #s.louds == 0 and s.dims == 0, "he is there")
		-- he comes, and in a second it is dark and empty
		local comes = camp({})
		local since = 0
		Stage.run(comes, thread(comes, 60), 12, function(x, at)
			one(GLANCES)(x, at)
			x.hunterFar = if at > 6 then 40 else 999
			if at > 7.2 then
				since += #burning(x) + (if him(x) then 1 else 0)
			elseif at > 4 and at < 6 then
				assert(#burning(x) == 1, "it does not burn")
			end
		end)
		assert(since == 0, "he stays, though the Huntsman is near")
		Stage.close(s)
		Stage.close(comes)

		local none = camp({})
		none.shelf = function()
			return nil
		end
		local before = #none.root:GetDescendants()
		assert(Edwin.begin(none.w) == nil and #none.root:GetDescendants() == before and #none.bodies == 0 and #none.glows == 0, "something was touched")
		Stage.close(none)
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
