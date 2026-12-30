--!strict
--[[
	Frights.LightsOut (2026-12-30)
	THE LIGHT GOES OUT. The flame leans, as if somebody had opened a door; it is black for a breath, and there is a breath, at one ear.
	Then the light is back, and in it, a hand's breadth before the eyes, a bare skull. Then it is black again, and then there is
	nobody, and quick bare feet run away behind.

	    -        (in the hush before it the flame has sunk to three quarters)
	    0.00     the flame leans to six tenths; cold air from ahead
	    0.60     black
	    0.95     a breath at one ear
	    1.50     light, and the skull before the eyes, laid to one side, lit from under its jaw; two pictures later it is at a
	             hand's breadth, and shakes there
	    1.78     black; it is gone
	    2.10     the flame creeps back
	    2.60     five bare steps run off behind

	THE SECOND TIME the light comes back to nothing at all; and when they breathe out, seconds later, the breath is at the other ear,
	and the steps go. THE THIRD TIME it stands farther off, seven studs, its back turned, and walks away into the dark.

	For somebody who has asked for less motion: the light sinks and comes back softly, the skull is seen for longer, farther off, and
	nothing is thrown about.

	Location: ReplicatedStorage.Shared.Fear.Frights.LightsOut
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local LightsOut = {}

local BODY = "dead_guard" -- a bare, clean skull: nothing else is let so near the eyes
local COLD = Color3.fromRGB(196, 206, 222)

-- Five quick steps that run off behind them.
local function runsAway(w: Fright.World, r: Reel.Reel, from: number)
	local a = w.around
	local way = Fright.turned(-a.way, w.random:NextNumber(-12, 12))
	local start = w.eye().Position - Vector3.new(0, 4.4, 0)
	for i = 0, 4 do
		r:at(from + i * w.random:NextNumber(0.17, 0.21), function()
			w.say("BareStep", start + way * (12 + i * 4), 1 - i * 0.14)
		end)
	end
end

local function breath(w: Fright.World, r: Reel.Reel, at: number, side: number, share: number?)
	r:at(at, function()
		w.say("Breath", if side < 0 then "left" else "right", share)
	end)
end

function LightsOut.begin(w: Fright.World): Reel.Reel?
	local a = w.around
	if not a or a.ahead < 5 then
		return nil
	end
	local side = Fright.side(w)
	local which = w.seen % 4 -- 0: the skull; 1: nothing, and then a breath; 2: it walks off; 3: the skull, from the side
	local shade = if which == 1 then nil else w.shades.body(BODY)
	if which ~= 1 and not shade then
		which = 1
	end
	local r = Reel.new()
	r:at(0, function()
		w.dark.dim(0.6, 0.1, 0.7, 0.45)
		w.say("ColdAir", w.eye().Position + a.way * math.min(a.ahead, 7))
	end)

	if which == 1 then
		-- it is black, it is light, and there is nothing
		local wait = w.random:NextNumber(1.8, 4.2)
		r:at(0.6, function()
			w.dark.dim(0, 0.9, 0.9, 0)
		end)
		breath(w, r, 2.4 + wait, side, 1.1)
		runsAway(w, r, 2.9 + wait)
		r:ends(4.6 + wait)
		return r
	end

	local s = shade :: any
	local glow: any = nil
	r:always(function()
		if glow then
			glow.off(0.05)
		end
		w.shades.away(s)
	end)

	if which == 2 then
		-- seven studs off, its back to them; it goes away and does not look round
		local at = Fright.stand(w, w.eye().Position, a.way, 7.5, 2)
		if not at or a.ahead < 16 then
			return nil
		end
		r:at(0.6, function()
			w.dark.dim(0, 0.8, 0.5, 0)
		end)
		breath(w, r, 0.95, side)
		r:at(1.2, function()
			w.shades.put(s, at, at + a.way * 10, "undead_shambler", 5)
			s.looks = false
		end)
		r:at(2.3, function()
			w.shades.go(s, { at, at + a.way * math.min(a.ahead - 2, 26) }, 5.2)
			s.onStep = function(foot: Vector3)
				w.say("SlowStep", foot, 0.7)
			end
		end)
		r:when(3, 7.5, function()
			return (s.at.Position - w.eye().Position).Magnitude > 19
		end, function()
			r:cut()
			r:at(0, function() end)
		end)
		return r
	end

	-- the skull
	local near, nearer = 2.4, 1
	if w.calm then
		near, nearer = 3.2, 3
	end
	local light = 1.5
	local gone = if w.calm then 2.6 else 1.78
	r:at(0.6, function()
		w.dark.dim(0, light - 0.6, 0.02, 0)
	end)
	breath(w, r, 0.95, side)
	local tilt = side * (if which == 3 then 40 else 20)
	local function under(d: number): Vector3 -- where the light is that shows its face
		return w.eye() * Vector3.new(0, -0.95, -math.max(0.4, d - 0.6))
	end
	r:at(light - 0.12, function()
		-- (it is put there in the dark: a picture before it is seen)
		w.shades.put(s, w.feet() + a.way * 3, w.eye().Position, "undead_shambler", 5)
		s.looks = false
		-- (whatever its back and its neck do, its face is turned straight to them)
		s.stare, s.tilt, s.bow = 1, tilt, -14
	end)
	r:at(light, function()
		w.say("Cry", w.eye().Position + w.eye().LookVector * near)
		w.say("Iron", w.eye().Position + w.eye().LookVector * near, 0.8)
		glow = w.shades.glow(under(near), COLD, 9, 1.3)
		Fright.strike(w, -4, 2.5 * side, 1)
	end)
	-- (it stays before them however they walk or turn, until it has been put away)
	r:during(light - 0.1, gone + 0.06, function(_, t)
		-- two pictures far enough to be known for what it is, then a leap, then it shakes before their eyes
		local k = math.clamp((t - 0.13) / 0.08, 0, 1)
		local d = near + (nearer - near) * k * k
		if k >= 1 and not w.calm then
			d += w.random:NextNumber(-0.05, 0.05)
			s.tilt = tilt + w.random:NextNumber(-5, 5)
		end
		w.shades.face(s, w.eye(), d)
		if glow then
			glow.point.WorldPosition = under(d)
		end
	end)
	r:at(gone, function()
		w.dark.dim(0, 0.34, 1.35, 0)
		if glow then
			glow.off(0.03)
		end
	end)
	r:at(gone + 0.06, function()
		w.shades.away(s)
	end)
	runsAway(w, r, gone + 0.9)
	r:ends(gone + 2.6)
	return r
end

return LightsOut :: Fright.Module
