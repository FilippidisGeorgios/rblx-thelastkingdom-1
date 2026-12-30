--!strict
--[[
	Frights.LooksIn (2026-12-30)
	IN THE SMALL ROOM. Behind five narrow holes a chest stands, and nothing that hunts comes in there. They have crept in, they have
	opened it, and the only way out is the one they came by.

	    opened   the candle beside the chest sinks; a breath of cold air comes in at the hole
	    0.5      bare feet, along the passage: nearer, nearer, one, two. Before the hole they stand still.
	    LOOK     somebody stands there. A long shirt, two hands, and no head: the timber over the hole hides whatever is higher.
	    0.9      it takes hold of the post, and bends down, slowly,
	    2.0      until its face comes in under the timber, laid to one side, and looks at them
	    2.5      a neck cracks: the face has fallen over to the other side, and it is nearer
	    2.9      a low soft blow; the lantern and the candle are out
	    3.4      light again. Nobody. Five bare steps go away along the passage.

	  They are crouched (then the timber hides nothing): the whole of it stands before the hole, and at once it is down on one knee,
	  its face as low as theirs.
	  They walk at it: before they are there, a breath of darkness, and nobody.
	  They never look: after ten seconds the steps go away as they came.

	THE SECOND TIME the feet come, and stand still before the hole, and there is nobody to be seen. When they creep out at last, the
	candle goes out behind them, and in the empty small room somebody draws a breath.

	THE THIRD TIME it goes past: bare legs and two hands, from one side to the other. In the middle it stops. Under the earth a neck
	cracks: it has turned its head, which cannot be seen. Then it goes on, three steps, and stands still where they cannot see it.
	There they have to creep out. (Nobody.)

	After that any of the three.

	For somebody who has asked for less motion: the same, only that nothing comes nearer at one stroke, and that the light sinks
	slowly and never quite.

	WHICH HOLE. Never the first small chest they open in a visit. On the first visit surely the second; later the second or the third.

	Location: ReplicatedStorage.Shared.Fear.Frights.LooksIn
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local LooksIn = {}

local BODY = "dead_buried" -- barefoot, a long shirt
local STANCE = 2 -- upright, stiff
local STAND = 2.9 -- studs outside the mark in the hole: so far off it stands
local BESIDE = 9 -- studs along the passage: from there it comes, and there it goes
local OUT = 7.2 -- studs outside the mark: the passage's middle
local PACE = 4.6 -- studs a second
local NEAR = 3.6 -- studs: whoever comes so near finds nobody
local WAITS = 10 -- seconds it stands there for one who does not look
local SINKS = 0.55 -- so much is left of the lantern's light meanwhile
local DEEP = 0.33 -- and so much while it looks in
local NEARER = 1.1 -- studs: so much nearer is its face when the neck has cracked
local WARM = Color3.fromRGB(255, 176, 96)

--==========================================================================
-- THE SMALL ROOMS (HeadInHole asks them too)
--==========================================================================
export type Small = {
	n: number, -- which of the five
	mouth: Vector3, -- the hole's mark, on the floor
	chest: Vector3,
	into: Vector3, -- the way in
	floor: number,
	light: Light?, -- the candle's
	flame: Vector3,
}

local function posOf(thing: Instance?): Vector3?
	if not thing then
		return nil
	elseif thing:IsA("BasePart") then
		return thing.Position
	elseif thing:IsA("Model") then
		return thing:GetPivot().Position
	end
	return nil
end

local candles: { [number]: Light } = {}

-- The candle that burns beside chest `n`. (Looked for once.)
local function candleOf(w: Fright.World, n: number, chest: Vector3): Light?
	local have = candles[n]
	if have and have:IsDescendantOf(workspace) then
		return have
	end
	candles[n] = nil
	local ways = w.find("Ways")
	if not ways then
		return nil
	end
	for _, c in ways:GetChildren() do
		if c.Name == "Candle" then
			local at = posOf(c)
			local flame = c:FindFirstChild("Flame")
			local light = flame and flame:FindFirstChildOfClass("PointLight")
			if at and light and (at - chest).Magnitude < 5.5 then
				candles[n] = light
				return light
			end
		end
	end
	return nil
end

-- The small room behind hole `n`, or nil if it is not there (yet). `lit`: its candle too.
function LooksIn.small(w: Fright.World, n: number, lit: boolean?): Small?
	local hole, chest = posOf(w.find("Marks.pocket" .. n .. "_hole")), posOf(w.find("Marks.pocket" .. n))
	if not hole or not chest or ((chest - hole) * Vector3.new(1, 0, 1)).Magnitude < 3 then
		return nil
	end
	local floor = w.ground(hole)
	if not floor then
		return nil
	end
	local light = if lit then candleOf(w, n, chest) else nil
	local flame = posOf(light and light.Parent)
	return {
		n = n,
		mouth = Vector3.new(hole.X, floor, hole.Z),
		chest = chest,
		into = Sense.level(chest - hole),
		floor = floor,
		light = light,
		flame = flame or chest,
	}
end

-- How far in from the mark somebody stands (under 0: outside), and how far to the side.
function LooksIn.deep(h: Small, at: Vector3): (number, number)
	local d = at - h.mouth
	return d:Dot(h.into), math.abs(d:Dot(h.into:Cross(Vector3.yAxis)))
end

-- Which small room do they stand in just now?
function LooksIn.within(w: Fright.World): Small?
	local feet = w.feet()
	for n = 1, 5 do
		local hole = posOf(w.find("Marks.pocket" .. n .. "_hole"))
		if hole and ((hole - feet) * Vector3.new(1, 0, 1)).Magnitude < 9 then
			local h = LooksIn.small(w, n, true)
			if h then
				local deep, aside = LooksIn.deep(h, feet)
				if deep > 1.6 and deep < 9 and aside < 4 then
					return h
				end
			end
		end
	end
	return nil
end

--[[
	The small chests they have opened in this visit, in their order. (`w.opened` tells of the last thing they did only, and a
	fright is not asked while something else is going on: so what the place itself tells counts too, if they are alone.)
]]
export type Opened = { visit: string, list: { number }, dice: number }

function LooksIn.opened(w: Fright.World, o: Opened): (number?, number, number)
	local visit = w.area .. w.visit
	if o.visit ~= visit then
		o.visit, o.dice = visit, w.random:NextNumber()
		table.clear(o.list)
	end
	local last = w.opened()
	local n = last and tonumber(string.match(last.name, "^Pocket(%d+)$"))
	if not last or not n then
		return nil, #o.list, 0
	end
	if not table.find(o.list, n) then
		local known = #o.list
		if #w.others() == 0 then
			known = 0
			for i = 1, 5 do
				local chest = if i ~= n then w.find("Marks.pocket" .. i) else nil
				if chest and chest:GetAttribute("Turned") then
					known += 1
				end
			end
		end
		while #o.list < known do
			table.insert(o.list, 0) -- (which one it was does not matter)
		end
		table.insert(o.list, n)
	end
	return n, #o.list, w.now() - last.since
end

local mine: Opened = { visit = "", list = {}, dice = 0 }

function LooksIn.spot(w: Fright.World): any?
	local n, which, since = LooksIn.opened(w, mine)
	if not n or since > 16 or which < 2 then
		return nil
	end
	-- the second surely on the first visit, and later six times in ten; else the third
	if which == 2 and not w.fresh and mine.dice > 0.6 then
		return nil
	end
	local h = LooksIn.small(w, n)
	if not h then
		return nil
	end
	local deep, aside = LooksIn.deep(h, w.feet())
	return if deep > 2.4 and deep < 9 and aside < 4 then { key = "pocket" .. n, n = n } else nil
end

-- They are in one of the small rooms, or in its hole: nothing else that is big is to come just now.
function LooksIn.waits(w: Fright.World): boolean
	local feet = w.feet()
	for n = 1, 5 do
		local hole = posOf(w.find("Marks.pocket" .. n .. "_hole"))
		if hole and ((hole - feet) * Vector3.new(1, 0, 1)).Magnitude < 9 then
			local chest = posOf(w.find("Marks.pocket" .. n))
			if chest then
				local to = feet - hole
				local into = Sense.level(chest - hole)
				local deep = to:Dot(into)
				return deep > -2 and deep < 9 and math.abs(to:Dot(into:Cross(Vector3.yAxis))) < 4
			end
		end
	end
	return false
end

--==========================================================================
-- WHAT HAPPENS
--==========================================================================
local UP = Vector3.yAxis

local function crouched(w: Fright.World): boolean
	return w.eye().Position.Y - w.feet().Y < 3.7
end

function LooksIn.begin(w: Fright.World, spot: any?): Reel.Reel?
	local found = if spot and spot.n then LooksIn.small(w, spot.n, true) else LooksIn.within(w)
	if not found then
		return nil
	end
	local h: Small = found
	if LooksIn.deep(h, w.feet()) < 1.6 then
		return nil
	end
	local which = w.seen
	if which > 2 then
		local d = w.random:NextNumber()
		which = if d < 0.4 then 0 elseif d < 0.65 then 1 else 2
	end

	-- The way it comes by: along the passage, from the one side or the other. (They wind: so a little more or less than straight
	-- to the side.)
	local passage = h.mouth - h.into * OUT
	local hand = Fright.side(w)
	local function along(side: number, far: number): Vector3?
		for _, degrees in { 90, 75, 105, 60 } do
			local d = Fright.turned(-h.into, degrees * side)
			if w.cast(passage + UP * 3, d * (far + 1)) == nil then
				return d
			end
		end
		return nil
	end
	local comes = along(hand, BESIDE)
	if not comes then
		hand = -hand
		comes = along(hand, BESIDE)
	end
	if not comes then
		return nil
	end
	local way: Vector3 = comes
	local across = Fright.turned(-h.into, 90 * hand)
	-- `out` studs outside the mark, and so far to the side it comes from
	local function at(out: number, aside: number): Vector3
		return h.mouth - h.into * out + across * aside
	end
	local from = passage + way * BESIDE
	local body = if which ~= 1 then w.shades.body(BODY) else nil
	if which ~= 1 and not body then
		return nil
	end
	local s = body :: any

	local r = Reel.new()
	local glows: { any } = {}
	local function shine(where: Vector3, range: number, brightness: number)
		table.insert(glows, w.shades.glow(where, WARM, range, brightness))
	end
	local function unlit(seconds: number)
		for _, g in glows do
			g.off(seconds)
		end
	end
	r:always(function()
		w.hush(false)
		unlit(0.05)
		if s then
			w.shades.away(s)
		end
	end)

	local function candle(share: number, seconds: number, back: number, fall: number)
		if h.light then
			w.dark.one(h.light, share, seconds, back, fall)
		end
	end
	local function step(where: Vector3, share: number)
		w.say("BareStep", where, share)
	end
	local function peace(when: number)
		r:at(when, function()
			w.hush(false)
			w.dark.lift(1.6)
		end)
		r:ends(when + 1.7)
	end
	-- bare feet that go away along the passage, softer and softer
	local function walksOff(first: number, many: number): number
		for i = 1, many do
			r:at(first + (i - 1) * 0.46, function()
				step(passage + way * (i * 2.1 - 1), 1 - 0.15 * i)
			end)
		end
		return first + many * 0.46
	end
	-- a breath of darkness, and nobody
	local function dark()
		w.dark.dim(0, 0.35, 0.8, 0.05)
		candle(0, 1.5, 1.3, 0.05)
		unlit(0.05)
	end
	-- whoever comes too near
	local near = NEAR
	local function tooNear(until_: number)
		r:when(0, until_, function()
			return s.used and ((s.at.Position - w.eye().Position) * Vector3.new(1, 0, 1)).Magnitude < near
		end, function()
			r:cut()
			r:at(0, function()
				w.say("BlowSoft", s.at.Position, 0.8)
				dark()
			end)
			r:at(if w.calm then 0.75 else 0.12, function()
				w.shades.away(s)
			end)
			peace(walksOff(1.7, 3) + 0.6)
		end)
	end

	r:at(0, function()
		w.hush(true)
		w.say("ColdAir", h.mouth + UP * 2)
		-- (both come back by themselves, whatever happens)
		candle(0.4, 26, 1.5, 1.4)
		w.dark.dim(SINKS, 26, 1.5, 1.4)
	end)

	--======================================================================
	-- the first time: it looks in
	--======================================================================
	local function looksIn()
		local arrived = false
		local stand = at(STAND, 0)
		r:at(0.4, function()
			w.shades.put(s, from, passage, "undead_shambler", STANCE)
			s.looks, s.bow = false, -5
			s.onStep = function(foot: Vector3)
				local far = (foot - stand).Magnitude
				step(foot, math.clamp(1.05 - far * 0.07, 0.35, 1))
			end
			w.shades.go(s, { from, at(STAND + 2.6, 1.6), at(STAND + 1.2, 0.1), stand }, PACE, false, function()
				arrived = true
			end)
		end)

		local bends: () -> ()
		-- they have not looked: it goes as it came
		local function goes()
			r:cut()
			r:when(0, 4, function()
				return Fright.unseen(w, s.at.Position + UP, 62)
			end, function()
				r:cut()
				r:at(0, function()
					w.shades.away(s)
					unlit(0.3)
					candle(0.4, 1.4, 1.6, 0)
				end)
				peace(walksOff(0.2, 5) + 0.5)
			end, function()
				bends()
			end)
		end

		r:when(1, 1 + 4 + WAITS, function()
			return arrived and (Fright.sees(w, s.at.Position + UP * 0.6, 36) or Fright.sees(w, s.at.Position - UP, 30))
		end, function()
			bends()
		end, goes)
		tooNear(1 + 4 + WAITS)

		function bends()
			r:cut()
			tooNear(9)
			local low = crouched(w)
			local wait = if low then 0.35 else 0.9
			local long = if low then 0.8 else 1.1
			-- (as far down as the timber or the arch lies)
			local roof = w.cast(h.mouth - h.into * 0.4 + UP * 2, UP * 5)
			local most = 58 + 45 * math.clamp(4.9 - (if roof then roof.far + 2 else 4.9), 0, 0.25)
			local sinks = if low then 1.3 else 0
			local snap = math.huge -- (when the face falls over to the other side)
			-- the post it takes hold of, on the side it came from
			local over = w.cast(h.mouth - h.into * 0.4 + UP * 3.9, across * 4)
			local grip = h.mouth - h.into * 0.75 + UP * 3.9 + across * (if over then over.far - 0.12 else 2.4)
			local name = if across:Dot(s.at.RightVector) > 0 then "Right" else "Left"
			local side = if name == "Right" then 1 else -1
			-- one step nearer, in under the timber (on its knee it comes in farther): its face stays three studs before theirs
			local theirs = LooksIn.deep(h, w.eye().Position)
			local nearer = at(math.clamp((if low then 4.35 else 4.6) - theirs, if low then -1.4 else -0.3, STAND - 0.8), 0)
			r:at(wait, function()
				w.shades.go(s, { s.at.Position - UP * s.sole, nearer }, if low then 4 else 2.1)
				w.say("Creak", grip, 0.5, 0.8)
				-- (the room grows darker, its face does not)
				w.dark.dim(DEEP, long + 1.6, 1.2, long)
			end)
			r:at(wait + long * 0.4, function()
				shine(h.mouth + UP * 1.9, 2.6, 1.2)
			end)
			local in_ = 0 -- (so far it has come in since)
			r:during(0, wait + long + 6, function(_, t)
				local k = Fright.ease(math.clamp((t - wait) / long, 0, 1))
				s.bow = -5 + (most + 5) * k
				s.tilt = 22 * side * k * (1 - 2 * math.clamp((t - snap) / (if w.calm then 0.4 else 0.07), 0, 1))
				s.stare = math.clamp((k - 0.3) / 0.5, 0, 1)
				-- (and with that it is nearer, at one stroke)
				if t > snap and not w.calm then
					local far = NEARER * Fright.ease(math.min(1, (t - snap) / 0.18))
					s.at += h.into * (far - in_)
					in_ = far
				end
				-- (down on its knees, to one who is crouched: as long as it still walks, its feet lift it again a little)
				if sinks > 0 then
					local here = s.at.Position
					local y = (w.ground(here) or h.floor) + s.sole - sinks * k * (if s.trip then 1.25 else 1)
					s.at = CFrame.new(here.X, y, here.Z) * s.at.Rotation
				end
				-- (a little light goes with its face: from before it and from below)
				if glows[2] then
					local head = w.shades.head(s)
					glows[2].point.WorldPosition = head + (w.eye().Position - head).Unit * 1.1 - UP * 0.8
				end
				s.hands[name] = {
					at = grip,
					fingers = (h.into + UP * 0.25).Unit,
					palm = across,
					weight = math.clamp((t - wait + 0.25) / 0.5, 0, 1),
				}
			end)
			local function looked()
				r:at(r.t + 0.5, function()
					snap, near = r.t, 2.3
					w.say("Neck", w.shades.head(s))
				end)
				r:at(r.t + 0.9, function()
					w.say("BlowSoft", s.at.Position)
					dark()
				end)
				r:at(r.t + 1.02, function()
					if not w.calm then
						w.shades.away(s)
					end
				end)
				r:at(r.t + 1.1, function()
					r:cut()
					r:at(if w.calm then 0.6 else 0, function()
						w.shades.away(s)
					end)
					peace(walksOff(1.2, 5) + 0.6)
				end)
			end
			r:when(wait + long, wait + long + 5, function()
				return Fright.sees(w, w.shades.head(s), 44)
			end, looked, looked)
		end
	end

	--======================================================================
	-- the second time: a breath behind them
	--======================================================================
	local function breathes()
		local stand = at(STAND, 0)
		for i, k in { 0, 0.28, 0.55, 0.82, 1 } do
			r:at(0.5 + i * 0.5, function()
				step(from:Lerp(passage, math.min(1, k * 1.8)):Lerp(stand, math.clamp(k * 1.8 - 0.8, 0, 1)), 0.35 + 0.13 * i)
			end)
		end
		r:when(3.2, 24, function()
			return LooksIn.deep(h, w.feet()) < 1
		end, function()
			r:cut()
			r:at(0.1, function()
				candle(0, 2.6, 1.5, 0.1)
				w.say("Puff", h.flame, 0.7)
			end)
			r:at(0.55, function()
				w.say("BreathIn", w.eye().Position + h.into * 2.2, 1.2)
			end)
			peace(2.6)
		end, function()
			r:cut()
			candle(0.4, 1, 1.5, 0)
			peace(walksOff(0.1, 5) + 0.5)
		end)
	end

	--======================================================================
	-- the third time: it goes past
	--======================================================================
	local function goesPast()
		local middle = at(STAND + 1.6, 0)
		-- on to the other side, or back where it came from
		local other = along(-hand, 7)
		local on = if other then passage + other * 6.8 else passage + way * 6.8
		local function past()
			w.shades.go(s, { middle, on }, 3.8, false, function()
				r:cut()
				r:when(0, 6, function()
					return Fright.unseen(w, s.at.Position + UP, 60)
				end, function()
					r:cut()
					r:at(0, function()
						w.shades.away(s)
						candle(0.4, 2, 2, 0)
						unlit(0.5)
					end)
					peace(5)
				end, function()
					r:cut()
					r:at(0, dark)
					r:at(if w.calm then 0.75 else 0.12, function()
						w.shades.away(s)
					end)
					peace(2)
				end)
				tooNear(6)
			end)
		end
		r:at(0.4, function()
			w.shades.put(s, from, middle, "undead_shambler", STANCE)
			s.looks = false
			s.onStep = function(foot: Vector3)
				step(foot, math.clamp(1 - (foot - middle).Magnitude * 0.07, 0.35, 0.9))
			end
			w.shades.go(s, { from, middle }, 3.8, false, function()
				r:at(r.t + 0.75, function()
					w.say("Neck", s.at.Position + UP * 2.3)
				end)
				r:at(r.t + 1.9, past)
			end)
		end)
		tooNear(20)
		r:ends(24)
	end

	if which == 0 then
		looksIn()
	elseif which == 1 then
		breathes()
	else
		goesPast()
	end
	-- the light in the hole: as if the lantern's reached so far
	if s then
		r:at(0.35, function()
			if which == 0 then
				shine(at(0.2, 0) + UP * 1.7, 6, 0.8)
			else
				shine(at(1.6, 0) + UP * 1.7, 7, 1.2)
			end
		end)
	end
	return r
end

return LooksIn :: Fright.Module
