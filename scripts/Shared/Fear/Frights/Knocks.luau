--!strict
--[[
	Frights.Knocks (2026-12-30)
	SOMEBODY KNOCKS. In one of the coffins that lean by the walls stands somebody wrapped in linen from head to foot, his arms bound to his
	body. They have looked at him, they are going past.

	THE FIRST TIME, at their back:
	    0        he leans out of the coffin, and is thrown back against its boards: a knock. 0.55 another, 1.1 a third
	    LOOK     it stops in the middle of a knock: he hangs there, his feet in the coffin, his head far out in the room, and does not stir
	    1.2      of looking: the boards creak. Does he sink toward them?
	    3        or two steps toward him: he is snatched back before their eyes. The boards bang. A dead man in a coffin
	  They look away before that: the knock comes at once, behind them, and he stands as he always stood.
	  They never look round: it is quiet, long enough to believe it; then one knock more.

	THE SECOND TIME: two knocks; they look round, and the coffin is empty.
	    0.9      of looking: two knocks more. It is the empty one that knocks: it jerks with them, and dust falls
	    TURNED   they have seen enough. He stands before them, wrapped, where it begins to be dark. He was behind them all the time
	    0.9      black, for a breath; there is nobody. Behind them, in the coffin, a knock
	  They look away from him, or never turn that way: a knock, and he is in his coffin.

	THE THIRD TIME he does it before their eyes, three times. Then he is still.
	    2.9      from far behind them, out of the dark, three knocks answer
	    LOOK     round, there is nobody. And back: he hangs far out of the coffin, and listens. Then as the first time
	  They do not take their eyes off him: then they see how he leans out to listen.

	Nobody comes to them here, and nothing is thrown at them. For somebody who has asked for less motion he goes back slowly, and the light
	does not go out, it sinks.

	What it stands on: the coffins (InCoffin finds them). The linen itself is moved, on this screen only, and put back.

	Location: ReplicatedStorage.Shared.Fear.Frights.Knocks
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Coffins = require(script.Parent.InCoffin) :: any -- (it knows them)

local Knocks = {}

export type Spot = { key: any, his: any }

local EVERY = 0.55 -- seconds from knock to knock
local KNOCKS = 9 -- degrees he leans out for a knock
local HANGS, OVER = 33, 24 -- ...and so far from upright he hangs in the room, and so far over to a side
local NEAR = 3.4 -- studs: nearer than that his head does not come to theirs
local COLD = Color3.fromRGB(196, 206, 222)
local FAR_UNDER = CFrame.new(0, -320, 0)

local known: { [Instance]: { last: number, long: number } } = {} -- the wrapped ones they have looked at in this visit
local knownOf: any = nil

local function gapTo(w: Fright.World, at: Vector3): number
	return ((at - w.eye().Position) * Vector3.new(1, 0, 1)).Magnitude
end

-- Is it out of the picture, its edges too?
local function away(w: Fright.World, at: Vector3): boolean
	return Fright.unseen(w, at, 66)
end

--==========================================================================
-- HIM
--==========================================================================
type Him = {
	leans: (degrees: number, over: number?) -> (), -- out of his coffin (and over to its right); his foot stays where it is
	hangs: (k: number) -> (), -- 0 upright .. 1 far out in the room
	stands: (floor: Vector3?) -> (), -- there, and looks at them (nil: he is nowhere)
	head: () -> Vector3,
}

local function newHim(w: Fright.World, r: Reel.Reel, place: any): Him
	local linen: BasePart = place.coffin.linen
	local was = linen.CFrame
	local half = linen.Size.X / 2 -- (he is as long as its X; its Y points out of the coffin)
	local headward = if was.RightVector:Dot(place.up) > 0 then 1 else -1
	local foot = CFrame.new(was.Position - place.up * half)
	local him = {} :: Him
	function him.leans(degrees: number, over: number?)
		local turn = CFrame.fromAxisAngle(place.right, -math.rad(degrees)) * CFrame.fromAxisAngle(place.out, math.rad(over or 0))
		linen.CFrame = foot * turn * foot:Inverse() * was
	end
	-- (away from the side they stand on: across the picture, for who hangs straight toward them is not seen to hang)
	local over: number? = nil
	function him.hangs(k: number)
		local to = over or (if (w.eye().Position - place.before):Dot(place.right) > 0 then -OVER else OVER)
		over = to
		him.leans((HANGS + math.deg(math.asin(place.out.Y))) * k, to * k)
	end
	function him.stands(floor: Vector3?)
		if floor then
			local up = Vector3.yAxis * headward
			local front = ((w.eye().Position - floor) * Vector3.new(1, 0, 1)).Unit
			linen.CFrame = CFrame.fromMatrix(floor + Vector3.new(0, half - 0.05, 0), up, front, up:Cross(front))
		else
			linen.CFrame = FAR_UNDER
		end
	end
	function him.head(): Vector3
		return linen.Position + linen.CFrame.RightVector * ((half - 0.5) * headward)
	end
	r:always(function()
		linen.CFrame = was
		w.hush(false)
	end)
	return him
end

local function knock(w: Fright.World, place: any)
	w.say("KnockDull", place.coffin.wood.Position + place.up * 1.6, 1.2)
end

-- He knocks, `many` times: out, slowly, and back against the boards.
local function knocks(w: Fright.World, r: Reel.Reel, him: Him, place: any, many: number, far: number)
	r:during(0, many * EVERY, function(k, t)
		local on = if k >= 1 then 1 else t % EVERY / EVERY
		him.leans(far * (if on < 0.86 then Fright.ease(on / 0.86) else 1 - ((on - 0.86) / 0.14) ^ 2))
	end)
	for i = 1, many do
		r:at(i * EVERY, function()
			knock(w, place)
		end)
	end
end

-- It is over: he stands as he always stood, and knocks once more behind them.
local function once(w: Fright.World, r: Reel.Reel, him: Him, place: any)
	r:cut()
	him.leans(0)
	r:at(0.12, function()
		knock(w, place)
		w.hush(false)
	end)
end

--[[
	HE HANGS THERE, far out of the coffin, while they look at him. `comes`: seconds in which he leans out before their eyes (0: he hangs
	there already).
]]
local function hangs(w: Fright.World, r: Reel.Reel, him: Him, place: any, comes: number)
	r:cut()
	w.hush(true)
	him.hangs(if comes > 0 then 0 else 1)
	local glow = w.shades.glow(him.head() + place.out * 1.6 - place.up * 1.4, COLD, 8, 0.9)
	r:always(function()
		glow.off(0.3)
	end)
	if comes > 0 then
		w.say("Creak", place.coffin.wood.Position, 1.3)
		r:during(0, comes, function(k)
			him.hangs(Fright.ease(k))
			glow.point.WorldPosition = him.head() + place.out * 1.6 - place.up * 1.4
		end)
	end
	local gap, looked, sinks = gapTo(w, place.before), 0, 0
	r:during(comes, comes + 14, function(k, _, dt)
		local sees = Fright.sees(w, him.head(), 50)
		looked += if sees then dt else 0
		if looked > 1.2 then
			-- (does he move?)
			if sinks == 0 then
				w.say("Creak", place.coffin.wood.Position, 1, 0.9)
			end
			sinks = Fright.ease(math.min(1, (looked - 1.2) / 1.8)) * 0.2 + 1e-4
			him.hangs(1 + sinks)
		end
		if looked > 3 or (sees and (gapTo(w, place.before) < gap - 3 or gapTo(w, him.head()) < NEAR)) then
			-- snatched back, before their eyes
			r:cut()
			local long = if w.calm then 0.7 else 0.13
			r:during(0, long, function(on)
				him.hangs((1 + sinks) * (1 - on * on))
			end)
			r:during(long, long + 0.35, function(on)
				him.leans(2.2 * math.sin(on * math.pi) * (1 - on))
			end)
			r:at(long, function()
				w.say("KnockWood", him.head(), 1.2, 0.85)
				w.shades.crumbs(him.head() + place.out * 1.5, 6, place.out)
				glow.off(0.5)
			end)
			r:at(long + 1.4, function()
				w.hush(false)
			end)
		elseif (looked > 0.2 and away(w, him.head())) or k >= 1 then
			glow.off(0.05)
			once(w, r, him, place)
		end
	end)
end

--==========================================================================
-- THE THREE TIMES
--==========================================================================
local function atTheirBack(w: Fright.World, r: Reel.Reel, him: Him, his: any)
	knocks(w, r, him, his, 3, KNOCKS)
	r:when(0.3, 3.8, function()
		return not away(w, his.before)
	end, function()
		hangs(w, r, him, his, 0)
	end, function()
		once(w, r, him, his)
	end)
end

-- The farthest place behind them (they look at `from`), on their own floor: he stands there, and from there he is answered.
local function farBehind(w: Fright.World, from: Vector3, most: number): Vector3?
	local eye, best = w.eye().Position, nil :: Vector3?
	local back = ((eye - from) * Vector3.new(1, 0, 1)).Unit
	for _, deg in { 0, 30, -30, 60, -60 } do
		local f = Fright.stand(w, eye, Fright.turned(back, deg), most, 1)
		if f and math.abs(f.Y - w.feet().Y) < 1 and gapTo(w, f) > (if best then gapTo(w, best) + 1 else 6) then
			best = f
		end
	end
	return best
end

local function itIsEmpty(w: Fright.World, r: Reel.Reel, him: Him, his: any)
	local wood: BasePart = his.coffin.wood
	local stood = wood.CFrame
	local foot = CFrame.new(0, 0, -wood.Size.Z / 2)
	r:always(function()
		wood.CFrame = stood
	end)
	local function back()
		once(w, r, him, his)
	end
	-- they have turned away from the coffin
	local function thereHeIs(floor: Vector3)
		r:cut()
		wood.CFrame = stood
		him.stands(floor)
		r:when(0, 5, function()
			return Fright.sees(w, him.head(), 50)
		end, function()
			r:cut()
			local to = ((w.eye().Position - floor) * Vector3.new(1, 0, 1)).Unit
			local glow = w.shades.glow(floor + to * 2.2 + Vector3.new(0, 1.8, 0), COLD, 8, 1.2)
			r:always(function()
				glow.off(0.05)
			end)
			w.say("BlowSoft", him.head(), 1.2)
			local function black()
				r:cut()
				w.dark.dim(0, 0.4, 0.7, 0)
				r:at(if w.calm then 0.7 else 0.05, function()
					glow.off(0.05)
					him.leans(0)
				end)
				r:at(1.3, back)
			end
			r:at(0.9, black)
			r:when(0, 0.9, function()
				return gapTo(w, floor) < 5
			end, black)
			r:when(0.1, 0.9, function()
				return away(w, him.head())
			end, back)
		end, back)
	end
	knocks(w, r, him, his, 2, KNOCKS)
	r:when(0.3, 4.5, function()
		return not away(w, his.before)
	end, function()
		r:cut()
		w.hush(true)
		him.stands(nil)
		local looked, since = 0, 99 -- seconds of looking; seconds since the last knock
		r:during(0, 12, function(k, _, dt)
			local was = looked
			looked += if Fright.sees(w, his.before, 44) then dt else 0
			since += dt
			for _, at in { 0.9, 0.9 + EVERY } do
				if was < at and looked >= at then
					since = 0
					knock(w, his)
					w.shades.crumbs(stood.Position + his.up * 2.6 + his.out * 1.5, 5, his.out)
				end
			end
			-- (its head springs from the wall, and falls back on it)
			local lean = (if w.calm then 2 else 7) * math.exp(-since * 7) * math.abs(math.sin(since * 14))
			wood.CFrame = stood * foot * CFrame.Angles(-math.rad(lean), 0, 0) * foot:Inverse()
			if looked > 0.2 and away(w, his.before) then
				local floor = farBehind(w, his.before, 11)
				if floor and away(w, floor + Vector3.new(0, 4, 0)) then
					thereHeIs(floor)
				else
					wood.CFrame = stood
					back()
				end
			elseif k >= 1 then
				-- (when they cannot take their eyes off it, the flame does it)
				r:cut()
				w.dark.dim(0, 0.5, 0.8, 0)
				r:at(if w.calm then 0.7 else 0.05, back)
			end
		end)
	end, back)
end

local function itIsAnswered(w: Fright.World, r: Reel.Reel, him: Him, his: any)
	w.hush(true)
	knocks(w, r, him, his, 3, KNOCKS * 1.5)
	local from = 3 * EVERY + 1.3
	local there: any = "behind"
	r:at(from - 0.1, function()
		local far = farBehind(w, his.before, 16)
		there = if far then far + Vector3.new(0, 4, 0) else there
	end)
	for i = 0, 2 do
		r:at(from + i * EVERY, function()
			w.say("KnockDull", there, 1.2, 0.9)
		end)
	end
	-- they look for whoever it was
	r:when(from, from + 3 * EVERY + 0.7, function()
		return away(w, his.before)
	end, function()
		r:cut()
		him.hangs(1)
		r:when(0, 6, function()
			return not away(w, him.head())
		end, function()
			hangs(w, r, him, his, 0)
		end, function()
			once(w, r, him, his)
		end)
	end, function()
		hangs(w, r, him, his, 1.5)
	end)
end

--==========================================================================
-- WHERE
--==========================================================================
function Knocks.spot(w: Fright.World): Spot?
	if knownOf ~= w.facts then
		knownOf = w.facts
		table.clear(known)
	end
	local eye, now = w.eye().Position, w.now()
	for _, c in Coffins.coffins(w) do
		if not c.linen or gapTo(w, c.wood.Position) > 11 or math.abs(c.wood.Position.Y - eye.Y) > 8 then
			continue
		end
		local his = Coffins.place(c)
		local gap = gapTo(w, his.before)
		local sees = gap < 9 and Fright.sees(w, his.before, 40)
		local have = known[c.linen]
		if sees then
			have = { last = now, long = (if have then have.long else 0) + 0.2 }
			known[c.linen] = have
		end
		-- (from behind or from the side one does not see who is in it)
		if not have or have.long < 0.4 or (eye - c.wood.Position):Dot(his.out) < 2 then
			continue
		end
		if w.seen % 3 == 2 then
			if sees and gap > 3.5 then
				return { key = c.linen, his = his }
			end
		elseif now - have.last < 10 and gap > 3.5 and away(w, his.before) then
			local hit = w.cast(eye, his.before - eye)
			if not hit or hit.far > (his.before - eye).Magnitude - 1 then
				return { key = c.linen, his = his }
			end
		end
	end
	return nil
end

function Knocks.begin(w: Fright.World, spot: any?): Reel.Reel?
	local at: Spot? = spot or Knocks.spot(w)
	if not at or not at.his.coffin.linen.Parent then
		return nil
	end
	local r = Reel.new()
	local him = newHim(w, r, at.his)
	if w.seen % 3 == 2 then
		itIsAnswered(w, r, him, at.his)
	elseif w.seen % 3 == 1 then
		itIsEmpty(w, r, him, at.his)
	else
		atTheirBack(w, r, him, at.his)
	end
	return r
end

return Knocks :: Fright.Module
