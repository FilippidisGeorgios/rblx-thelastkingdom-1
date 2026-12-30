--!strict
--[[
	Frights.BeforeCandle (2026-12-30)
	SOMEBODY STANDS BEFORE THE CANDLE. Far down the passage a small light burns, on a desk, on a heap of skulls. It is where they want
	to go: where a candle burns there is something to read. It is the one thing down here that is on their side.

	THE FIRST TIME: IT BURNS AGAIN. Nobody is there. They come to it, and it goes out, and their own light with it.

	    0           a breath on the flame. Black
	    0.5         the candle burns again; theirs does not. Between it and them stands somebody, black, five studs from their eyes
	    0.8         he comes, with his hands before him
	    1.1         out. Nobody touches them
	    1.2 to 2.6  their light comes back. There is nobody. And then the candle burns again, by itself

	THE SECOND TIME: HIS BACK. The far light goes out before they are there: something has stepped before it. A man stands at the desk and
	looks into the flame. At 11 studs, or when they have looked at his back for a while, his neck cracks and his head comes round to them.
	Only the head: right round. He runs at them so, backward, barefoot, his face to them. 0.16 s before their eyes; black; nobody.
	Whoever turns away from him instead hears the neck behind them; and there is nobody.

	THE THIRD TIME: A HAND ABOUT THE FLAME. A woman is bent low over the candle, her face lit from below. She lifts it to them. She does
	not take her eyes from them while her hand comes over the flame, and shuts on it. It is dark; it is light again: nobody. And then
	somebody blows at theirs, at their ear, and that is out too.

	Nobody stands in the way: the paper can be read at once. With less motion nobody comes at them, and the light only sinks.

	It belongs to a candle: `spot` finds one that is seen from afar, with room for somebody to stand. Not those in the small rooms behind
	the holes.

	Location: ReplicatedStorage.Shared.Fear.Frights.BeforeCandle
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local BeforeCandle = {}

local ORDER = { "again", "back", "hand" }
local WHO = {
	again = { "dead_guard", "dead_buried" },
	back = { "dead_buried" },
	hand = { "dead_scullion", "dead_guard" },
}
local FROM, TO, HALF = 24, 64, 32 -- studs from which the small light is seen when it begins; degrees about the middle of the picture
local WAITS, TURNED = 15, 14 -- seconds, or studs they have gone away again: then they are not coming
local SEEN = 17 -- studs: nearer than this the dark lets them see somebody
local LEAST = 2.5 -- studs from their eyes: nearer than this nobody comes
local LIGHT = { range = 13, power = 2.1 } -- of the flame on the walls round it, so that whoever stands there is black before it

-- it burns again
local OUT = 12 -- studs from the candle, for one who stands (who walks: sooner)
local STANDS = 5.4 -- studs from their eyes
local RUNS = 12 -- studs a second

-- his back
local BACK, PATIENT = 11.5, 1.4 -- studs, and seconds of looking at it: then the head turns
local TURNS = { 0.35, 1.1 } -- seconds that takes: they come fast, or stand
local COMES = 8 -- studs: nearer than this they are not let come
local BACKWARD, RUSH = { 12, 20 }, 0.55 -- studs a second; seconds he wants to need
local HOLD = 0.16 -- seconds of his face
local SINKS = 0.66 -- seconds the light needs to sink, with less motion (Fear/Dark)

-- a hand about the flame
local FACE = { range = 5.5, power = 2.2 } -- the light on a face above it; the walls stay dark
local OVER, BEYOND = 0.35, 0.45 -- studs over the flame, and behind it, where that face is

--==========================================================================
-- THE CANDLE, AND ROOM FOR SOMEBODY
--==========================================================================
local FLAT = Vector3.new(1, 0, 1)

type Spot = { key: string, g: Fright.Glint, part: BasePart, light: PointLight, floor: Vector3, bow: number, which: string }

local function level(v: Vector3): Vector3
	local flat = v * FLAT
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
end

-- (the one thing here that a ray goes through: nobody stands in a chair)
local function inChair(w: Fright.World, p: Vector3): boolean
	local chair = w.find("Halls.Chair")
	return chair ~= nil and chair:IsA("Model") and ((chair:GetPivot().Position - p) * FLAT).Magnitude < 2.2
end

-- The ground `far` studs from the flame toward `way`, if somebody can stand there.
local function stand(w: Fright.World, flame: Vector3, way: Vector3, far: number): Vector3?
	local p = flame + way * far
	local y = w.ground(Vector3.new(p.X, flame.Y + 1, p.Z))
	if not y or flame.Y - y < 1 or flame.Y - y > 5.5 or inChair(w, p) then
		return nil
	end
	local floor = Vector3.new(p.X, y, p.Z)
	local chest = floor + Vector3.new(0, 4.1, 0)
	local side = way:Cross(Vector3.yAxis)
	for _, d in { side * 0.95, side * -0.95, way * 0.9 } do
		if w.cast(chest, d) then
			return nil
		end
	end
	return floor
end

-- Where somebody can be, and how far he is bent there.
local function room(w: Fright.World, flame: Vector3, which: string): (Vector3?, number)
	if which == "again" then
		return flame, 0 -- (nobody stands there)
	end
	local eye = w.eye().Position
	local to = level(eye - flame)
	if which == "back" then
		for _, far in { 2.6, 3.4, 2, 4.4 } do
			local floor = stand(w, flame, to, far)
			if floor then
				return floor, 0
			end
		end
		return nil, 0
	end
	-- beyond it, or at its side; and seen from here
	local side = to:Cross(Vector3.yAxis)
	for _, d in { -to, (side - to * 2).Unit, (-side - to * 2).Unit, (side - to * 0.5).Unit, (-side - to * 0.5).Unit } do
		local near = stand(w, flame, d, 2.7)
		if near then
			-- (measured: how high a head is that is bent so far, and how far before the feet)
			local bow = math.clamp(30 * (5.04 - (flame.Y + OVER - near.Y)) + 3, 5, 70)
			local far = 1.25 + 1.1 * math.sin(math.rad(math.min(bow * 1.9, 90))) + BEYOND
			local floor = if math.abs(far - 2.7) < 0.15 then near else stand(w, flame, d, far) or near
			if w.cast(eye, floor + Vector3.new(0, 4.6, 0) - eye) == nil then
				return floor, bow
			end
		end
	end
	return nil, 0
end

local refused = { key = "", till = 0 }

function BeforeCandle.spot(w: Fright.World): Spot?
	local g = w.glint(FROM, TO, HALF)
	local part: Instance? = if g and type(g.any) == "table" then g.any.part else nil
	if not (g and part and part:IsA("BasePart") and part.Name == "Flame") or g.any.kind == "lantern" then
		return nil -- (a friend's lantern has a flame too)
	end
	local key = ("%d %d"):format(g.at.X, g.at.Z)
	if refused.key == key and w.now() < refused.till and w.now() > refused.till - 10 then
		return nil -- (looked at a moment ago: there was no room)
	end
	local light = part:FindFirstChildOfClass("PointLight")
	local which = ORDER[w.seen % #ORDER + 1]
	local floor: Vector3?, bow = nil, 0
	if light and not part:FindFirstAncestor("Ways") then
		floor, bow = room(w, part.Position, which)
	end
	if not (light and floor) then
		refused.key, refused.till = key, w.now() + 2
		return nil
	end
	return { key = key, g = g, part = part, light = light, floor = floor, bow = bow, which = which }
end

--==========================================================================
function BeforeCandle.begin(w: Fright.World, given: any?): Reel.Reel?
	local spot = (given or BeforeCandle.spot(w)) :: Spot?
	if not spot then
		return nil
	end
	local s: any = nil
	for _, name in (WHO :: any)[spot.which] do
		s = s or w.shades.body(name)
	end
	if not s then
		return nil
	end
	local r = Reel.new()
	local flame, floor = spot.part.Position, spot.floor

	--======================================================================
	-- the candle
	--======================================================================
	local shine: any = nil
	local function burns(how: { range: number, power: number }, share: number?)
		if not shine then
			shine = w.shades.glow(flame, spot.light.Color, how.range, how.power * (share or 1), true)
		end
	end
	local function dead(seconds: number)
		if shine then
			shine.off(seconds)
			shine = nil
		end
	end
	-- (its wax shines too: when the flame is out it does not)
	local wax: { [BasePart]: number } = {}
	for _, p in (spot.part.Parent :: Instance):GetChildren() do
		if p ~= spot.part and p:IsA("BasePart") and p.Material == Enum.Material.Neon then
			wax[p] = p.Transparency
		end
	end
	local function shines(on: boolean)
		for p, was in wax do
			p.Transparency = if on then was else 1
		end
	end
	r:always(function()
		shines(true)
		dead(0.3)
		w.shades.away(s)
	end)
	-- It is out for so many seconds, and burns again by itself.
	local function out(seconds: number)
		w.dark.one(spot.light, 0, seconds, 0.7, 0.05)
		w.cross(spot.g, 0.5)
		dead(0.05)
		r:during(r.t, r.t + seconds + 1, function()
			shines(spot.part.Transparency < 0.5)
		end)
		w.say("Puff", flame)
	end

	--======================================================================
	-- whoever stands there
	--======================================================================
	local function off(p: Vector3): number
		return ((p - w.eye().Position) * FLAT).Magnitude
	end
	-- He goes `far` studs along `way`; `look`: which way his body is turned.
	local function step(way: Vector3, far: number, look: CFrame)
		local at = s.at.Position
		local p = at + way * far
		local y = w.ground(p)
		s.at = look + Vector3.new(p.X, if y and math.abs(y + s.sole - at.Y) < 1.2 then y + s.sole else at.Y, p.Z)
	end
	-- What is seen of the flame from afar is hidden behind him who stands before it.
	local covered = 0
	local function covers()
		if w.now() < covered or not s.used then
			return
		end
		local eye = w.eye().Position
		local line = (flame - eye) * FLAT
		local to = (s.at.Position - eye) * FLAT
		local along = to:Dot(line.Unit)
		if along < line.Magnitude and (to - line.Unit * along).Magnitude < 0.95 then
			covered = w.now() + 0.2
			w.cross(spot.g, 0.35)
		end
	end
	-- They have seen him and look away: there is nobody there any more.
	local function gone(): boolean
		local at = s.at.Position
		return Fright.unseen(w, at, 68) and off(at) > 4
	end

	--======================================================================
	-- they come (`near`), or they do not
	--======================================================================
	local least = math.huge
	local function waits(near: () -> boolean, yes: () -> ())
		r:during(0, WAITS, function(k)
			least = math.min(least, off(flame))
			covers()
			if near() then
				yes()
			elseif k >= 1 or off(flame) > least + TURNED then
				-- (far off in the dark nobody sees him go)
				if not s.used or off(s.at.Position) > SEEN + 5 or Fright.unseen(w, s.at.Position) then
					r:ends(r.t)
				end
			end
		end)
	end
	local function shows(): boolean
		return off(s.at.Position) < SEEN and Fright.sees(w, s.at.Position + Vector3.new(0, 1.5, 0), 44)
	end

	if spot.which == "again" then
		--==================================================================
		-- IT BURNS AGAIN
		--==================================================================
		r:at(0, function()
			burns(LIGHT, 0.8)
		end)
		waits(function()
			return off(flame) < OUT + w.speed() * 0.55 and Fright.sees(w, flame, 34)
		end, function()
			r:cut()
			r:at(0, function()
				out(2.6)
				-- (theirs stays out longer than the candle: so he is black, and nothing is seen of him but that he is there)
				w.dark.dim(0, if w.calm then 0.8 else 1.15, 1.4, 0.05)
			end)
			r:at(2.9, function()
				w.say("ColdAir", w.eye().Position + w.eye().LookVector * 3)
			end)
			r:ends(3.8)
			if w.calm then
				return
			end
			local there, over = false, false
			r:at(0.5, function()
				local eye = w.eye().Position
				local way = level(flame - eye)
				local far = math.min(STANDS + w.speed() * 0.6, off(flame) - 1.6)
				if not Fright.sees(w, eye + way * 3, 50) then
					return
				end
				-- (on the floor, not on a desk; and nothing between his knees and them)
				while far > 3.4 do
					local p = w.feet() + way * far
					local y = w.ground(p)
					if y and math.abs(y - p.Y) < 1 and not inChair(w, p) and not w.cast(eye, way * (far + 0.8)) and not w.cast(p + Vector3.new(0, 1.4, 0), way * -(far - LEAST)) then
						w.shades.put(s, Vector3.new(p.X, y, p.Z), eye, "undead_shambler", 4)
						s.stare = 1
						s.tilt = -8
						there = true
						w.say("BreathIn", eye + way * far)
						burns(LIGHT, 1.5)
						return
					end
					far -= 1.5
				end
			end)
			-- he stands. He comes. And it is out before he is there
			local pace = 0
			r:during(0.52, 1.1, function(k, t, dt)
				if not there or over then
					return
				end
				local stops = LEAST + w.speed() * 0.04 -- (they run on while it goes out)
				if t > 0.26 then
					local way = level(w.eye().Position - s.at.Position)
					pace = math.min(pace + dt * 70, RUNS)
					step(way, math.min(pace * dt, math.max(0, off(s.at.Position) - stops)), CFrame.lookAlong(Vector3.zero, way))
				end
				if k >= 1 or off(s.at.Position) < stops + 0.02 then
					over = true
					dead(0.04)
					w.say("Whoosh", w.shades.head(s))
					Fright.strike(w, 2.2, -1.2, 0.8)
					r:at(r.t + 0.05, function()
						w.shades.away(s)
					end)
				end
			end)
		end)
	elseif spot.which == "back" then
		--==================================================================
		-- HIS BACK, AND HIS FACE
		--==================================================================
		r:at(0, function()
			w.shades.put(s, floor, Vector3.new(flame.X, floor.Y, flame.Z), "undead_shambler", 2)
			s.looks = false
			burns(LIGHT)
		end)
		local function dark()
			r:cut()
			r:at(0, function()
				out(2.4)
				w.dark.dim(0, 0.5, 1.1, 0.03)
				w.say("ColdAir", w.eye().Position + w.eye().LookVector * 2)
			end)
			r:at(0.12, function()
				w.say("Breath", w.eye().Position + w.eye().LookVector * 1.6, 1.6)
			end)
			if w.calm then
				-- (his head still comes round while it sinks)
				local stare, tilt = s.stare, s.tilt
				r:during(0, 0.4, function(k)
					s.stare, s.tilt = stare + (1 - stare) * Fright.ease(k), tilt + (9 - tilt) * k
				end)
			end
			-- (with less motion the light only sinks: then he goes with it, and sooner before one who runs on)
			r:when(if w.calm then 0.05 else 0.07, if w.calm then 0.7 else 0.08, function()
				return off(s.at.Position) < 3.4
			end, function()
				w.shades.away(s)
			end, function()
				w.shades.away(s)
			end)
			r:ends(3.4)
		end
		local function backward()
			r:cut()
			r:at(0, function()
				w.say("BreathIn", w.shades.head(s))
				s.onStep = function(at: Vector3)
					w.say("BareStep", at, 1.4)
				end
			end)
			local from = s.at.Rotation
			local pace = math.clamp((off(s.at.Position) - LEAST) / RUSH - w.speed() * 0.6, BACKWARD[1], BACKWARD[2])
			local there = 0
			r:during(0, 1.1, function(k, t, dt)
				local far = off(s.at.Position)
				local stops = LEAST + w.speed() * (HOLD * 0.9 + 0.03) -- (they come: then sooner, and he is never in their face)
				local way = level(w.eye().Position - s.at.Position)
				-- (his back to them: his body looks away from where he goes)
				step(way, math.max(0, math.min(pace * dt, far - stops)), from:Lerp(CFrame.lookAlong(Vector3.zero, -way), math.min(1, t / 0.25)))
				far = off(s.at.Position)
				if there == 0 and (far <= stops + 0.1 or w.cast(s.at.Position, way * 1.2)) then
					there = t
					w.say("Whoosh", w.shades.head(s))
					Fright.strike(w, 2.2, 1.2, 0.8)
				end
				if k >= 1 or (there > 0 and t - there >= HOLD) or far < 2.2 then
					dark()
				end
			end)
		end
		waits(shows, function()
			r:cut()
			local looked, t, cracks = 0, 0, 0
			r:during(0, 16, function(_, _, dt)
				covers()
				local far = off(s.at.Position)
				local sinks = if w.calm then w.speed() * SINKS else 0 -- (so far they go on while the light sinks)
				looked += dt
				if t > 0 or far < BACK + sinks or looked > PATIENT then
					-- (as fast as it must to be round when they are there)
					t += dt / math.clamp(math.max(far - COMES - sinks, 0.5) / math.max(w.speed(), 0.1), TURNS[1], TURNS[2])
					if cracks == 0 or (cracks == 1 and t > 0.62) then
						cracks += 1
						w.say("Neck", w.shades.head(s), 1.3, 1.1 - 0.15 * cracks)
					end
				end
				-- (it does not glide round: it goes, and stays, and goes)
				local k = math.clamp(t, 0, 1)
				s.stare = if k < 0.45 then Fright.ease(k / 0.45) * 0.4 elseif k < 0.62 then 0.4 else 0.4 + 0.6 * Fright.ease((k - 0.62) / 0.38)
				s.tilt = 9 * k
				if gone() then
					-- (now he is behind them. They hear his neck there; and there is nobody)
					w.shades.away(s)
					r:cut()
					r:at(0.55, function()
						w.say("Neck", "behind", 1.6)
					end)
					r:at(0.95, function()
						w.say("Neck", "behind", 2, 0.85)
					end)
					r:ends(1.6)
				elseif w.calm then
					if (t >= 1 and (far < COMES + sinks or t > 1.65)) or far < 3.4 + sinks then
						dark()
					end
				elseif t >= 1 and (far < COMES or t > 1.65) then
					backward()
				end
			end)
		end)
	else
		--==================================================================
		-- A HAND ABOUT THE FLAME
		--==================================================================
		r:at(0, function()
			w.shades.put(s, floor, Vector3.new(flame.X, floor.Y, flame.Z), "undead_shambler", 2)
			s.looks = false
			s.bow = spot.bow
			burns(FACE)
		end)
		-- The hand they see best comes over the flame (`k` 0..1) and shuts on it (`shut` 0..1).
		local hand: string? = nil
		local function reaches(k: number, shut: number)
			local at: CFrame = s.at
			local side = hand or (if (w.eye().Position - at.Position):Dot(at.RightVector) > 0 then "Right" else "Left")
			hand = side
			local to = level(at.Position - flame)
			local wrist = flame + to * (0.5 - 0.12 * shut) + Vector3.new(0, 0.7 - 0.4 * shut, 0)
			s.hands[side] = {
				at = wrist,
				fingers = (flame + Vector3.new(0, 0.1, 0) - to * 0.25 - wrist).Unit,
				palm = (Vector3.new(0, -1, 0) + to * 0.6).Unit,
				weight = Fright.ease(math.clamp(k, 0, 1)),
			}
			s.open = { [side] = 0.7 - 1.6 * shut }
		end
		waits(shows, function()
			r:cut()
			local t = 0
			r:during(0, 16, function(_, _, dt)
				local far = off(s.at.Position)
				-- (first the face, and then the hand; all of it sooner for who comes fast)
				t += dt / math.clamp(math.max(far - COMES + 1.5, 0.5) / math.max(w.speed(), 0.1), 0.6, 1.5)
				s.stare = Fright.ease(math.clamp(t / 0.5, 0, 1))
				reaches((t - 0.45) / 0.55, 0)
				if gone() then
					-- (they look away: behind them it goes out)
					w.shades.away(s)
					r:cut()
					r:at(0, function()
						out(2.2)
					end)
					r:ends(3)
				elseif (t >= 1 and (far < COMES - 1.5 or t > 1.5)) or far < 3.4 + w.speed() * 0.3 then
					local from = (t - 0.45) / 0.55 -- (for who runs it is not there yet)
					r:cut()
					r:during(0, 0.24, function(k)
						reaches(math.max(from, k), Fright.ease(k))
					end)
					r:at(0.2, function()
						out(2.8)
						w.dark.dim(0, 0.55, 1.1, 0.05)
					end)
					r:at(if w.calm then 0.9 else 0.3, function()
						w.shades.away(s)
					end)
					-- and theirs, at their ear
					r:at(2.3, function()
						w.say("Puff", if Fright.side(w) > 0 then "right" else "left", 1.4)
						w.dark.dim(0, 0.6, 1.4, 0.06)
					end)
					r:at(3.1, function()
						w.say("Breath", "behind", 0.8)
					end)
					r:ends(4.8)
				end
			end)
		end)
	end
	return r
end

return BeforeCandle :: Fright.Module
