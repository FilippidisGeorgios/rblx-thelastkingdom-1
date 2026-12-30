--!strict
--[[
	Frights.Crossing (2026-12-30)
	SOMEBODY GOES PAST A FAR LIGHT. Beyond what their lantern shows there is nothing down here but the small flames far off: a candle at
	the end of a passage, a friend who went ahead. One of them is gone, and is there again. No draught does that. Somebody went by in
	front of it; and there was not a sound.

	THE FIRST TIME: PAST, AND BACK.
	    0.00            it is gone for 0.28 s: as wide as a man, at a walk
	    about 2 s       if they still look at it: gone again, and for longer. He has turned round

	THE SECOND TIME: HE STANDS THERE, FOR AS LONG AS THEY LOOK.
	    0.00            it is gone, and stays gone. Now and then it shows for a blink, past somebody who sways
	    they look away  at the edge of the picture it burns. They look at it: gone
	    5 s of looking, or they come near: it burns. So he is not there any more
	    + 0.9           a breath, behind them, and their own flame leans

	THE THIRD TIME: HE COMES. No step is heard; but one after another the lights on his way are gone, and each for longer.
	    0.00            the farthest (where there is only one: that one, three times)
	    about 1.1, 2.1  the nearer ones
	    about 3         the one in their own hand, for 0.3 s. It is back; nobody. Bare feet go on, behind them
	    who turns round sees his back, walking off. He stops where the light ends, and listens; he walks on, into the dark
	    who runs after him has the dark, and nobody

	THE FOURTH TIME: HE IS NOT THERE. It is gone, and they stare at where it was: two bare steps, behind them. Whoever turns round finds
	nobody, and has the next step behind him again; and when he looks back it burns.

	Whoever walks toward the light shortens it all: it goes by how far he still has to come. Nearer than 21 studs the candle itself can be
	seen, and nothing hides it. With less motion nothing blinks, and their own flame only sinks.

	It belongs to a flame: `spot` has had one before their eyes for a little more than a second.

	Location: ReplicatedStorage.Shared.Fear.Frights.Crossing
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Crossing = {}

local ORDER = { "past", "stands", "comes", "behind" }
local FROM, TO, HALF = 24, 80, 18 -- studs off, and degrees about the middle of the picture
local LOOKED, LAPSE = 1.2, 0.6 -- seconds they must have had it before their eyes; (not asked for so long: from the beginning)
local AGAIN = 150 -- seconds: a friend's lantern may be gone past again so much later (a candle: once a visit)
local BARE = 21 -- studs: nearer than this the candle itself is seen
local PAST = 0.28 -- seconds he needs who goes past it
local OFF, ON = 22, 13 -- degrees: they look away from it, they look at it
local STOOD = 5 -- seconds of looking he stands there
local BODY = "dead_buried" -- (barefoot)
local COMES = 3 -- seconds he needs to somebody who stands
local LEFT, GONE = { 1, 0.64, 0.32 }, { 0.24, 0.4, 0.62 } -- so much of his way is left when a light is gone; for so long
local ONWARD, WALKS, LOST = 4.6, 3.8, 17 -- studs behind them he is first; studs a second; and so far off nobody sees him any more
local FELT, LISTENS = 0.35, 1.3 -- seconds they have looked at his back when he stops; and seconds he stands there

--==========================================================================
type Spot = { key: any, glint: Fright.Glint }

local had = { any = nil :: any, since = 0, last = -math.huge }

function Crossing.spot(w: Fright.World): Spot?
	local g = w.glint(FROM, TO, HALF)
	if not g then
		had.any = nil
		return nil
	end
	local now = w.now()
	if g.any ~= had.any or now - had.last > LAPSE then
		had.any, had.since = g.any, now
	end
	had.last = now
	if now - had.since < LOOKED then
		return nil
	end
	return { key = if g.any.kind == "lantern" then ("lantern %d"):format(now // AGAIN) else g.any.part, glint = g }
end

local function level(v: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
end

-- The way that goes on from where they stand, about `toward`; and for how many studs (as far as a friend who stands in it).
local function open(w: Fright.World, toward: Vector3): (Vector3, number)
	local feet, friends = w.feet(), w.others()
	local best, most = toward, 0
	for _, turn in { 0, -20, 20, -40, 40 } do
		local way = Fright.turned(toward, turn)
		local hit = w.cast(feet + Vector3.new(0, 3, 0), way * 22)
		local far = if hit then hit.far else 22
		for _, friend in friends do
			local along = (friend - feet):Dot(way)
			if along > 0 and (friend - feet - way * along).Magnitude < 3 then
				far = math.min(far, along - 2)
			end
		end
		if far > most + 2 then
			best, most = way, far
		end
	end
	return best, most
end

function Crossing.begin(w: Fright.World, given: any?): Reel.Reel?
	local g: Fright.Glint? = if given then given.glint else w.glint(FROM, TO, HALF)
	if not g then
		return nil
	end
	local flame = g :: Fright.Glint
	local which = ORDER[w.seen % #ORDER + 1]
	local r = Reel.new()
	local lights = { flame }
	local s: any = if which == "comes" then w.shades.body(BODY) else nil
	r:always(function()
		for _, f in lights do
			w.cross(f, 0)
		end
		if s then
			w.shades.away(s)
		end
	end)

	-- (a friend's lantern walks)
	local function at(f: Fright.Glint): Vector3
		local part = f.any.part
		return if part and part.Parent then part.Position else f.at
	end
	local function off(p: Vector3): number
		return (p - w.eye().Position).Magnitude
	end
	-- How many degrees beside it they look.
	local function aside(): number
		local eye = w.eye()
		return math.deg(math.acos(math.clamp(eye.LookVector:Dot((at(flame) - eye.Position).Unit), -1, 1)))
	end
	local function hides(f: Fright.Glint, seconds: number)
		if off(at(f)) > BARE then
			w.cross(f, seconds)
		end
	end
	-- A bare foot, behind them.
	local function step(far: number)
		local way, free = open(w, -level(w.eye().LookVector))
		if free > 4 then
			w.say("BareStep", w.feet() + way * math.min(far, free - 1), 1.4)
		end
	end

	if which == "past" then
		--==================================================================
		-- PAST, AND BACK
		--==================================================================
		r:at(0, function()
			hides(flame, PAST)
		end)
		local function back()
			if aside() < OFF then
				hides(flame, PAST * 1.8)
				r:at(r.t + PAST * 2, function() end) -- (it is not over before he is past)
			end
		end
		r:when(0.9, w.random:NextNumber(1.6, 2.7), function()
			return off(at(flame)) < BARE + 6
		end, back, back)
	elseif which == "stands" then
		--==================================================================
		-- HE STANDS THERE, FOR AS LONG AS THEY LOOK
		--==================================================================
		local looks, since, stood = true, 1, 0
		local shows, blink = 1.3, 0
		r:during(0, 18, function(k, t, dt)
			if (aside() < (if looks then OFF else ON)) ~= looks then
				looks, since = not looks, 0
			end
			since += dt
			if looks and since > 0.15 then
				stood += dt
				if t > shows and not w.calm then
					shows, blink = t + w.random:NextNumber(1.2, 2.4), t + 0.1
				end
				if t < blink then
					w.cross(flame, 0)
				else
					hides(flame, 0.25)
				end
			elseif not looks and since > 0.1 then
				w.cross(flame, 0)
			end
			if stood > STOOD or off(at(flame)) < BARE + 2 then
				-- he is not there any more
				r:cut()
				w.cross(flame, 0)
				r:at(0.9, function()
					w.say("Breath", "behind", 1.4)
					w.dark.dim(0.5, 0.15, 0.9, 0.2)
				end)
				r:ends(2.4)
			elseif k >= 1 or (not looks and since > 5) then
				r:ends(r.t)
			end
		end)
	elseif which == "comes" then
		--==================================================================
		-- HE COMES
		--==================================================================
		local far = off(at(flame))
		lights = { w.glint(far + 3, 90, 34) or flame, flame, w.glint(FROM, far - 3, 34) or flame }
		local left, was, n = far, far, 0

		-- He is at them, and past them.
		local function passes()
			r:cut()
			local onward, on = level(w.eye().Position - at(flame)), Vector3.zero
			r:at(0, function()
				-- (who looks that way already sees him come out of the dark slowly)
				w.dark.dim(0, 0.3, if aside() > 75 then 1.4 else 0.7, 0.08)
				w.say("ColdAir", w.eye().Position - onward * 2)
			end)
			r:at(0.14, function()
				local way, free = open(w, onward)
				local from = w.feet() + way * ONWARD
				local to = w.feet() + way * math.min(free - 1.5, LOST + 2)
				local floor = w.ground(from)
				-- (where they look he is not all at once: only behind them, or while it is dark)
				if s and floor and free > ONWARD + 5 and (w.dark.share() < 0.05 or Fright.unseen(w, from + Vector3.new(0, 4, 0), 68)) then
					w.shades.put(s, Vector3.new(from.X, floor, from.Z), to, "undead_shambler", 2)
					s.looks = false
					s.bow = 12
					s.onStep = function(p: Vector3)
						w.say("BareStep", p, 1.5)
					end
					w.shades.go(s, { Vector3.new(from.X, floor, from.Z), to }, WALKS, true)
					on = to
				else
					s = nil
				end
			end)
			local looked, listens, flees = 0, 0, false
			local function away(pace: number)
				w.shades.go(s, { s.at.Position - Vector3.new(0, s.sole, 0), on }, pace)
			end
			r:during(0.2, 9, function(k, _, dt)
				local d = if s then off(w.shades.head(s)) else LOST
				if k >= 1 or d >= LOST then
					r:ends(r.t)
					return
				end
				-- he feels their eyes
				looked += if Fright.sees(w, w.shades.head(s), 40) then dt else 0
				if looked > FELT and listens < LISTENS and not flees then
					if listens == 0 then
						s.trip = nil
					end
					listens += dt
					s.stare = 0.3 * math.clamp(math.min(listens, LISTENS - listens) / 0.25, 0, 1) -- (the head, a little to the shoulder)
					if listens >= LISTENS then
						away(WALKS)
					end
				end
				if d >= 3.6 + w.speed() * (if w.calm then 0.5 else 0.08) and not flees then
					return
				elseif r.t < 1.05 then
					-- (the light has hardly come back, and may not change again so soon: till then he keeps before them)
					if not flees then
						flees = true
						away(w.speed() + 4)
					end
				else
					-- they run after him (with less motion the light sinks slowly: he is off before them, into the dark)
					r:cut()
					if w.calm then
						away(w.speed() + 8)
					end
					r:at(0, function()
						w.dark.dim(0, 0.35, 1.4, 0.05)
					end)
					r:at(if w.calm then 0.6 else 0.07, function()
						w.shades.away(s)
					end)
				end
			end)
		end

		r:during(0, 9, function(k, _, dt)
			local now = off(at(flame))
			left -= far / COMES * dt + (was - now)
			was = now
			while n < #LEFT and left <= far * LEFT[n + 1] do
				n += 1
				hides(lights[n], GONE[n])
			end
			if left < 2 or k >= 1 then
				passes()
			end
		end)
	else
		--==================================================================
		-- HE IS NOT THERE
		--==================================================================
		r:at(0.85, function()
			step(8.5)
		end)
		r:at(1.6, function()
			step(5.2)
		end)
		r:during(0, 3.8, function(k)
			hides(flame, 0.25)
			if aside() > 75 then
				r:cut()
				w.cross(flame, 0)
				r:at(1.15, function()
					if aside() > 75 then
						step(4.4)
					end
				end)
				r:ends(2.4)
			elseif k >= 1 or off(at(flame)) < BARE + 2 then
				r:cut()
				w.cross(flame, 0)
				r:at(0.3, function()
					w.say("Breath", "behind", 1.4)
				end)
				r:ends(1.8)
			end
		end)
	end
	return r
end

return Crossing :: Fright.Module
