--!strict
--[[
	Frights.InCoffin (2026-12-30)
	THE COFFINS LEAN OPEN AGAINST THE WALLS, two by two: in one stands somebody wrapped in linen, the other is empty. They have looked
	into it, there was nothing, they are going past.

	THE FIRST TIME: IT WAS EMPTY. They have seen that it was, and now it is at their back.
	    0        every sound of the place goes away; wood creaks behind them, as it does when it has to bear somebody
	    LOOK     he stands in it, his hands crossed on his breast, his head sunk. He is dead, that is all
	    0.75     a neck cracks: his head comes up, and he looks at them
	    1.05     one hand comes round the edge of the coffin, 1.25 the other
	    1.50     he pulls himself out of it, head first; the flame sinks; he draws breath
	    2.25     he springs. A third of a second, and his face is before theirs, a hand on either side of it
	    2.80     black; a body falls at their feet
	    3.50     the light comes back. The coffin is empty
	    5.00     a breath, close behind them
	  They look away in the middle of it: the coffin is empty, and a bare foot is set down at their own back.
	  They never look round: he climbs out of it; three steps after them, a breath in their neck, and nobody.

	THE SECOND TIME: HE IS IN IT when they come, dead, his hands crossed; and nothing stirs. He moves only when nobody looks. Each
	time they have looked and looked away something is heard, and he is one further on:
	    a neck cracks              his head is up, and turned to them
	    two hands strike wood      he hangs out of the coffin, held by both his hands
	    two bare feet              he stands before them on the ground, half way. He lets them look at him for a third of a second
	  Then he springs. Black. And when the light is back he is in the coffin as he was, dead, his hands crossed.
	  They come too near to him: he springs out of the wood. They stare at him for four seconds: he does it before their eyes.

	THE THIRD TIME: THE WRAPPED ONE, in the other coffin. They look at him.
	    0        he breathes in: the linen swells, slowly. Every sound goes away
	    1.5      the linen falls together at the foot of the coffin. There is nobody in it
	    2.2      behind them: bare feet, three steps, and a breath
	    TURNED   he stands there, wrapped, without a face, a head taller than they are
	    0.55     and falls on them, stiff, like a board. Black. Nobody; and in the coffin he stands as ever

	For somebody who has asked for less motion nobody springs and nobody falls: the light sinks while he looks at them, and when it is
	there again it is as if nothing had been.

	What it stands on: the coffins and the linen are found by their names in the area's folder "Halls". The body is laid in the coffin
	(Shades' `real`), its back on the boards; a solid box that nobody sees keeps the players two studs off.

	Location: ReplicatedStorage.Shared.Fear.Frights.InCoffin
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local InCoffin = {}

type Coffin = { wood: BasePart, linen: BasePart? }
type Place = {
	coffin: Coffin,
	up: Vector3, -- toward its head
	out: Vector3, -- out of it, into the room
	right: Vector3, -- the right side of one who lies in it
	before: Vector3, -- a point before it that can be seen from the room
}
export type Spot = { key: any, how: string, at: Place }

local COFFIN, LINEN, FOLDER = "Coffin_Wood", "Shroud_Linen", "Halls"
local MANY = 6 -- so many are in the place; until all are here it is looked for more of them
local BODY = "dead_buried"
local COLD = Color3.fromRGB(196, 206, 222)
local UP = Vector3.yAxis
local FAR_UNDER = CFrame.new(0, -320, 0)

-- (What is known in one visit: `visit` is its table of facts.)
local coffins: { Coffin } = {}
local lookedAt = -math.huge
local visit: any = nil
-- When each was last seen, and for how long.
local known: { [Instance]: { last: number, long: number } } = {}

local function level(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end

-- The coffins that lean by the walls, and who lies in them. (Looked for once; Knocks asks it too.)
function InCoffin.coffins(w: Fright.World): { Coffin }
	if visit ~= w.facts then
		visit = w.facts
		table.clear(known)
		table.clear(coffins)
		lookedAt = -math.huge
	end
	for i = #coffins, 1, -1 do
		if not coffins[i].wood.Parent then
			table.remove(coffins, i)
		end
	end
	local now = w.now()
	if #coffins < MANY and math.abs(now - lookedAt) > 4 then
		lookedAt = now
		local halls = w.find(FOLDER)
		if halls then
			local linens: { BasePart } = {}
			table.clear(coffins)
			for _, d in halls:GetChildren() do
				if d:IsA("BasePart") then
					-- (on its foot, not on its back)
					if d.Name == COFFIN and d.CFrame.LookVector.Y < -0.7 then
						table.insert(coffins, { wood = d, linen = nil })
					elseif d.Name == LINEN then
						table.insert(linens, d)
					end
				end
			end
			for _, c in coffins do
				for _, l in linens do
					if (l.Position - c.wood.Position).Magnitude < 0.8 then
						c.linen = l
					end
				end
			end
		end
	end
	return coffins
end

function InCoffin.place(c: Coffin): Place
	local cf = c.wood.CFrame
	local up, out = -cf.LookVector, cf.UpVector
	return { coffin = c, up = up, out = out, right = out:Cross(up), before = cf.Position + out * 1.8 + up * 1.2 }
end

--==========================================================================
-- HIM
--==========================================================================
type Him = {
	s: any,
	base: CFrame, -- where his root is while he lies in it
	side: number, -- which way his head falls (1: to his right)
	glow: any,
	dark: boolean?, -- no light on him just now
}

local function newHim(w: Fright.World, r: Reel.Reel): Him?
	local s = w.shades.body(BODY)
	if not s then
		return nil
	end
	local him: Him = { s = s, base = CFrame.identity, side = Fright.side(w), glow = nil }
	r:always(function()
		if him.glow then
			him.glow.off(0.05)
			him.glow = nil
		end
		w.shades.away(s)
		w.hush(false)
	end)
	return him
end

-- A cold light close before his face, so that he is known for what he is.
local function lit(w: Fright.World, him: Him, at: Vector3)
	if him.dark then
		return
	elseif him.glow then
		him.glow.point.WorldPosition = at
	else
		him.glow = w.shades.glow(at, COLD, 5.5, 1.1)
	end
end

local function unlit(him: Him, seconds: number)
	if him.glow then
		him.glow.off(seconds)
		him.glow = nil
	end
end

-- What his hands do: crossed on his breast (0) .. round the edges of the coffin (1), each for itself.
local function hands(p: Place, him: Him, right: number, left: number, high: number)
	local root: CFrame, k = him.s.real, him.s.k
	local wood = p.coffin.wood.Position
	local list: { [string]: any } = {}
	for name, x in { Right = 1, Left = -1 } :: { [string]: number } do
		local g = if name == "Right" then right else left
		local breast = root:PointToWorldSpace(Vector3.new(-0.34 * x, 1.6, -0.7) * k)
		local edge = wood + p.right * (1.24 * x) + p.up * high + p.out * 0.72
		list[name] = {
			-- (round the board, not through it)
			at = breast:Lerp(edge, g) + p.out * (0.4 * math.sin(math.pi * g)),
			fingers = root:VectorToWorldSpace(Vector3.new(-x, 0.45, 0.1)):Lerp(p.right * (0.2 * x) + p.up * 0.1 - p.out, g),
			palm = root:VectorToWorldSpace(Vector3.new(0, 0, 1)):Lerp(-p.right * x - p.out * 0.2, g),
			weight = 1,
		}
	end
	him.s.hands = list
end

--[[
	How he is in it. `lifts`: his head (0 sunk on his breast .. 1 up, his eyes on them); `first`, `second`: his hands (the one on the side
	his head falls to, and the other); `comes`: how far he hangs out of it.
]]
local function lies(w: Fright.World, p: Place, him: Him, lifts: number, first: number, second: number, comes: number)
	local s = him.s
	s.real = him.base * CFrame.new(0, -s.sole, 0) * CFrame.Angles(math.rad(-16 * comes), 0, 0) * CFrame.new(0, s.sole, -0.95 * comes)
	s.bow = -24 + 14 * lifts + 18 * comes
	s.stare, s.tilt = lifts * (1 - 0.22 * comes), 14 * lifts * him.side
	local right, left = if him.side > 0 then first else second, if him.side > 0 then second else first
	hands(p, him, right, left, 0.95 - 0.2 * comes)
	lit(w, him, w.shades.head(s) + p.out * 1.15 - p.up * 0.6)
end

-- Into the coffin with him, as the dead lie: his back on the boards, his feet at its foot.
local function lay(w: Fright.World, p: Place, him: Him)
	local s, wood = him.s, p.coffin.wood
	w.shades.put(s, wood.Position - UP * (wood.Size.Z / 2), w.eye().Position, "undead_shambler", 3)
	him.base = CFrame.fromMatrix(wood.Position - p.up * (wood.Size.Z / 2 - 0.2 - s.sole) + p.out * 0.1, p.right, p.up, -p.out)
	s.looks = false
	lies(w, p, him, 0, 0, 0, 0)
end

-- Is it out of the picture? (Its edges too: it is as wide as a door.)
local function away(w: Fright.World, at: Vector3): boolean
	return Fright.unseen(w, at, 74)
end

local function gapTo(w: Fright.World, at: Vector3): number
	return level(at - w.eye().Position).Magnitude
end

-- Black, and he is gone in it. (For those who want less motion the light sinks, and until it is down he is still there.)
local function sinks(w: Fright.World, r: Reel.Reel, him: Him, dark: () -> ())
	r:cut()
	w.dark.dim(0, 0.5, 1, 0)
	local down = if w.calm then 0.66 else 0.03
	unlit(him, down)
	r:at(down, function()
		r:cut()
		w.shades.away(him.s)
		dark()
	end)
end

--[[
	HE SPRINGS, from where he is, up to their face. As long as his feet can stay in the coffin they do; from farther off all of him
	comes. `dark` is told when it is black and he is gone.
]]
local function springs(w: Fright.World, r: Reel.Reel, him: Him, dark: () -> ())
	r:cut()
	local s = him.s
	local from: CFrame = s.real or s.at
	local gap = level(from.Position - w.eye().Position).Magnitude
	local long = math.clamp(gap / 34, 0.13, 0.34) -- seconds until he is there
	local foot0 = from:PointToWorldSpace(Vector3.new(0, -s.sole, 0))
	local hands0, open = s.hands, { Right = -0.8, Left = -0.8 }
	local bow0, stare0, tilt0 = s.bow, s.stare, s.tilt
	r:at(0, function()
		local head = s.model and s.model:FindFirstChild("Head")
		w.say("Cry", head or w.shades.head(s), 1.5, 0.95)
	end)
	r:at(long * 0.75, function()
		Fright.strike(w, 3.5, -2.5 * him.side, 1)
		w.say("Whoosh", w.eye().Position + UP, 0.8)
	end)
	r:during(0, long + 0.35, function(_, t)
		local e = w.eye()
		local k = math.min(1, t / long)
		k = 1 - (1 - k) * (1 - k)
		local ahead = 1 - (1 - math.min(1, t / long)) ^ 4 -- (his hands are there before him)
		local on = math.clamp((t - long) / 0.24, 0, 1)
		-- into the middle of the picture, wherever they look by now, as far as he can reach
		local to, look = level(from.Position - e.Position), level(e.LookVector)
		local dir = if to.Magnitude > 0.1 then to.Unit else look.Unit
		if look.Magnitude > 0.1 and look.Unit:Dot(dir) > 0.2 then
			dir = (dir + look.Unit * 2 * k).Unit
		end
		local want = e.Position + dir * (1.5 - 0.4 * on) + UP * 0.06
		-- (as if he hung on a line from his feet to his head)
		local up = want - foot0
		if up.Magnitude > 5.4 then
			up = UP * 0.62 - dir * 0.78
		end
		up = up.Unit
		local back = (dir - up * dir:Dot(up)).Unit
		local turn = CFrame.fromMatrix(Vector3.zero, up:Cross(back), up, back)
		-- (where his head hangs just now: it comes forward as he bends)
		local hangs = (s.real or from):PointToObjectSpace(w.shades.head(s))
		local there = turn + (want - turn:VectorToWorldSpace(hangs))
		s.real = from:Lerp(there, k)
		s.bow, s.stare = bow0 + (14 - bow0) * k, stare0 + (0.73 - stare0) * k
		s.tilt = tilt0 + (11 * him.side - tilt0) * k + 3 * math.sin(t * 71) * on
		-- both his hands, past their cheeks
		local right = dir:Cross(UP)
		local list: { [string]: any } = {}
		for name, x in { Right = -1, Left = 1 } :: { [string]: number } do
			local at = e.Position + dir * (1.05 - 0.35 * on) + right * (x * (0.66 + 0.14 * on)) - UP * (0.32 - 0.22 * on)
			local was = hands0 and hands0[name]
			list[name] = {
				at = if was then was.at:Lerp(at, ahead) else at,
				fingers = -dir - right * (x * 0.3) + UP * (0.25 * (1 - on)),
				palm = -right * x - UP * (0.2 * (1 - on)),
				elbow = Vector3.new(-0.9 * x, 0.5, 0.1),
				weight = if was then 1 else math.min(1, t / 0.08),
			}
		end
		s.hands, s.open = list, open
		-- (the light goes with him, and lies under his jaw in the end)
		lit(w, him, (w.shades.head(s) - dir * 1.1 - UP * 0.5):Lerp(e.Position + dir * 0.42 - UP * 0.2, k))
	end)
	r:at(long + 0.24, function()
		w.dark.out(0.65, 0.75)
	end)
	-- (not before it is black)
	r:at(long + 0.35, function()
		r:cut()
		unlit(him, 0.03)
		w.shades.away(s)
		dark()
	end)
end

--[[
	HE WAKES before their eyes; and springs. `from`: the seconds of it that are behind them already (0: he is dead .. 0.98: his head is
	up .. 2.1: he hangs out of the coffin). `lost`: they have looked away.
]]
local function wakes(w: Fright.World, r: Reel.Reel, p: Place, him: Him, from: number, lost: () -> (), dark: () -> ())
	r:cut()
	local s, wood = him.s, p.coffin.wood
	local function at(t: number, fn: () -> ())
		if t >= from then
			r:at(t - from, fn)
		end
	end
	local function comes()
		if w.calm then
			sinks(w, r, him, dark)
		else
			springs(w, r, him, dark)
		end
	end
	if from == 0 then
		him.side = if (p.before - w.eye().Position):Cross(p.out).Y > 0 then 1 else -1
	end
	r:during(0, 2.24 - from, function(_, t)
		local function go(a: number, b: number): number
			return Fright.ease(math.clamp((t + from - a) / (b - a), 0, 1))
		end
		lies(w, p, him, go(0.75, 0.97), go(0.92, 1.08), go(1.12, 1.28), go(1.5, 2.1))
	end)
	at(0.75, function()
		w.say("Neck", w.shades.head(s), 1.9, 0.9)
	end)
	for i, t in { 1.06, 1.26 } do
		at(t, function()
			w.say("KnockWood", wood.Position + p.right * (1.2 * him.side * (if i == 1 then 1 else -1)) + p.up, 0.55, 1.25)
		end)
	end
	at(1.45, function()
		w.dark.dim(0.55, 0.7, 0.6, 0.7)
		w.say("Creak", wood.Position + p.up * 2, 1.3, 1.2)
	end)
	at(1.75, function()
		w.say("BreathIn", w.shades.head(s), 2.6)
	end)
	r:at(2.25 - from, comes)
	r:when(0, 2.24 - from, function()
		return gapTo(w, p.before) < 1.9
	end, comes)
	r:when(0.2, 2.24 - from, function()
		return away(w, p.before)
	end, lost)
end

-- He is out, and behind them; there is nothing to be seen. `steps` of him, and a breath.
local function isBehind(w: Fright.World, r: Reel.Reel, him: Him, steps: number)
	r:cut()
	w.shades.away(him.s)
	unlit(him, 0.05)
	local side = him.side * 0.45
	for i = 1, steps do
		r:at(0.3 + (i - 1) * 0.55, function()
			local look = level(w.eye().LookVector)
			local way = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
			w.say("BareStep", w.feet() - way * (2.4 + 1.3 * (steps - i)) + way:Cross(UP) * side, 2)
		end)
	end
	local last = 0.3 + steps * 0.55
	r:at(last + 0.35, function()
		w.say("Breath", "behind", 1.8)
	end)
	r:at(last + 1.2, function()
		w.hush(false)
	end)
end

--==========================================================================
-- THE FIRST TIME: IT WAS EMPTY
--==========================================================================
local function wasEmpty(w: Fright.World, p: Place): Reel.Reel?
	local r = Reel.new()
	local him = newHim(w, r)
	if not him then
		return nil
	end
	local wood = p.coffin.wood
	r:at(0, function()
		w.hush(true)
		lay(w, p, him)
	end)
	r:at(0.15, function()
		w.say("Creak", wood.Position, 1.3)
	end)
	r:during(0.02, 6, function()
		lies(w, p, him, 0, 0, 0, 0)
	end)
	r:at(2.6, function()
		w.say("KnockWood", wood.Position + p.up, 0.7, 1.1)
	end)
	r:at(4.6, function()
		w.say("Creak", wood.Position, 1.3, 1.15)
	end)
	r:when(0.15, 6, function()
		return Fright.sees(w, p.before, 47)
	end, function()
		wakes(w, r, p, him, 0, function()
			isBehind(w, r, him, 1)
		end, function()
			-- it is black, and he has fallen at their feet
			r:at(0.02, function()
				w.say("BodyDown", w.feet() + level(w.eye().LookVector) * 0.6, 0.9)
			end)
			r:at(2.2, function()
				w.say("Breath", "behind", 1.9)
			end)
			r:at(3, function()
				w.hush(false)
			end)
		end)
	end, function()
		-- they have not looked round
		w.say("Creak", wood.Position, 1.2, 1.3)
		isBehind(w, r, him, 3)
	end)
	return r
end

--==========================================================================
-- THE SECOND TIME: HE MOVES WHEN NOBODY LOOKS
--==========================================================================
local function liesIn(w: Fright.World, p: Place): Reel.Reel?
	local r = Reel.new()
	local him = newHim(w, r)
	if not him then
		return nil
	end
	local s, wood = him.s, p.coffin.wood
	local left = 18 -- seconds of all of it

	local function gone()
		r:cut()
		w.shades.away(s)
		unlit(him, 0.05)
	end
	-- it is over, and he is in the coffin as he was
	local function deadAgain()
		him.dark = true
		lay(w, p, him)
		r:at(0.7, function()
			him.dark = nil
		end)
		r:at(0.05, function()
			w.say("KnockWood", wood.Position + p.up * 2, 1, 0.8)
		end)
		r:at(1.3, function()
			w.say("Creak", wood.Position, 0.9, 1.3)
			w.hush(false)
		end)
		r:during(0, 7, function()
			lies(w, p, him, 0, 0, 0, 0)
		end)
		r:when(1.4, 7, function()
			return away(w, p.before) or gapTo(w, p.before) > 17
		end, gone, function()
			sinks(w, r, him, gone)
		end)
		-- (nearer than that nobody has a second look at him)
		r:when(1.4, 7, function()
			return gapTo(w, p.before) < 1.9
		end, function()
			sinks(w, r, him, gone)
		end)
	end
	local function comes()
		if w.calm then
			sinks(w, r, him, deadAgain)
		else
			springs(w, r, him, deadAgain)
		end
	end

	-- He has got so far: 0 dead, 1 his head is up, 2 he hangs out of it, 3 he is on his feet.
	local function as(n: number)
		r:cut()
		local seenAt = p.before
		if n == 1 then
			w.hush(true)
			w.say("Neck", w.shades.head(s), 2, 0.9)
		elseif n == 2 then
			for i, t in { 0, 0.17 } do
				r:at(t, function()
					w.say("KnockWood", wood.Position + p.right * (if i == 1 then 1.2 else -1.2), 0.8, 1.2)
				end)
			end
			r:at(0.4, function()
				w.say("Creak", wood.Position, 1.1, 1.2)
			end)
		elseif n == 3 then
			local eye = w.eye().Position
			local to = level(p.before - eye)
			local floor = if to.Magnitude > 3 then Fright.stand(w, eye, to.Unit, math.clamp(to.Magnitude * 0.55, 3.3, 6.5), 0.9) else nil
			if not floor or level(floor - eye).Magnitude < 2.8 then
				isBehind(w, r, him, 2)
				return
			end
			unlit(him, 0.05)
			w.shades.put(s, floor, eye, "undead_shambler", 3)
			s.stare, s.tilt, s.bow = 1, 16 * him.side, 8
			seenAt = floor + UP * 4
			for _, t in { 0.05, 0.42 } do
				r:at(t, function()
					w.say("BareStep", floor, 2)
				end)
			end
		end
		local looked, unseen = 0, 0
		r:during(0, math.max(left, 0.5), function(k, _, dt)
			left -= dt
			if n < 3 then
				lies(w, p, him, math.min(n, 1), if n > 1 then 1 else 0, if n > 1 then 1 else 0, if n > 1 then 1 else 0)
			else
				local to = level(w.eye().Position - s.at.Position)
				lit(w, him, w.shades.head(s) + (if to.Magnitude > 0.1 then to.Unit else UP) * 1.1 - UP * 0.6)
			end
			local gap = gapTo(w, seenAt)
			local sees = Fright.sees(w, seenAt, 44)
			looked += if sees and gap < 13 then dt else 0
			unseen = if away(w, seenAt) then unseen + dt else 0
			if n == 3 then
				if looked > 0.33 then
					comes()
				elseif unseen > 4 or k >= 1 then
					isBehind(w, r, him, 2)
				end
			elseif sees and looked > 0.3 and gap < 4.4 then
				comes()
			elseif looked > 4 then
				wakes(w, r, p, him, ({ 0, 0.98, 2.1 })[n + 1], function()
					as(3)
				end, deadAgain)
			elseif unseen > 0.35 and looked > 0.35 then
				as(n + 1)
			elseif gap > 22 or k >= 1 then
				if n == 0 then
					gone()
				else
					isBehind(w, r, him, 3)
				end
			end
		end)
	end

	r:at(0, function()
		lay(w, p, him)
		as(0)
	end)
	return r
end

--==========================================================================
-- THE THIRD TIME: THE WRAPPED ONE
--==========================================================================
-- Where one can stand at their back, while they look into the coffin: straight behind them, or a little to a side.
local function behind(w: Fright.World, p: Place): Vector3?
	local eye = w.eye().Position
	local to = level(p.before - eye)
	if to.Magnitude < 0.1 then
		return nil
	end
	for _, deg in { 0, 40, -40, 75, -75 } do
		local f = Fright.stand(w, eye, Fright.turned(-to.Unit, deg), 3.5, 0.8)
		if f and level(f - eye).Magnitude > 2.7 and away(w, f + UP * 4) then
			return f
		end
	end
	return nil
end

local function wrapped(w: Fright.World, p: Place): Reel.Reel?
	local linen = p.coffin.linen
	if not linen then
		return nil
	end
	local r = Reel.new()
	local size, was = linen.Size, linen.CFrame
	-- (he is as long as its X, and as thick as its Y, which points out of the coffin)
	local headward = if was.RightVector:Dot(p.up) > 0 then 1 else -1
	local along = was.RightVector * headward
	local copy: any = nil
	local glow: any = nil
	local function over()
		linen.Size, linen.CFrame = size, was
		w.shades.drop(copy)
		copy = nil
		if glow then
			glow.off(0.05)
			glow = nil
		end
	end
	r:always(function()
		over()
		w.dark.lift(0.7)
		w.hush(false)
	end)
	-- its foot and its back stay where they are
	local function shape(long: number, thick: number, wide: number)
		linen.Size = Vector3.new(size.X * long, size.Y * thick, size.Z * wide)
		linen.CFrame = was - along * (size.X * (1 - long) / 2) + was.UpVector * (size.Y * (thick - 1) / 2)
	end

	r:at(0, function()
		w.hush(true)
		w.say("BreathIn", was.Position + p.up * 1.8, 2.8, 0.85)
		copy = w.shades.copy(linen)
		if copy then
			copy.CFrame = FAR_UNDER
		end
	end)
	r:during(0, 1.5, function(_, t)
		local k = Fright.ease(math.clamp(t / 1.1, 0, 1))
		shape(1 + 0.012 * k, 1 + 0.26 * k, 1 + 0.1 * k)
	end)
	r:at(1.5, function()
		w.say("BlowSoft", was.Position, 1.1)
		w.say("Breath", was.Position + p.up * 1.5, 2)
	end)
	r:during(1.5, 1.95, function(k)
		-- (what falls is slow at first)
		local gone = math.clamp(k / 0.8, 0, 1) ^ 1.7
		local rests = 1 + 0.12 * math.sin(math.clamp((k - 0.8) / 0.2, 0, 1) * math.pi)
		shape(1.012 - 0.83 * gone * rests, 1.26 - 0.3 * gone, 1.1 + 0.12 * gone)
	end)
	r:at(1.85, function()
		w.say("Grains", was.Position - p.up * 2.5, 2.5)
		w.shades.crumbs(was.Position - p.up * 2.2 + p.out * 0.6, 8, p.out)
	end)

	-- AND HE IS BEHIND THEM
	local floor: Vector3? = nil -- where he stands
	local front = -p.out -- whither he looks
	local function stands(falls: number, thick: number)
		local f = floor
		if not copy then
			return
		end
		if not f then
			copy.CFrame = FAR_UNDER
			return
		end
		local up = (UP * math.cos(math.rad(falls)) + front * math.sin(math.rad(falls))).Unit
		local before = (front - up * front:Dot(up)).Unit
		local x = up * headward
		copy.Size = Vector3.new(size.X, size.Y * thick, size.Z)
		copy.CFrame = CFrame.fromMatrix(f + up * (size.X / 2 - 0.05), x, before, x:Cross(before))
	end
	-- as soon as nobody looks into the coffin he stands in it again
	local function backInIt()
		r:cut()
		w.dark.lift(1)
		w.shades.drop(copy)
		copy = nil
		r:when(0, 6, function()
			return away(w, p.before)
		end, function()
			over()
			r:cut()
			r:at(0.9, function()
				w.say("KnockWood", p.coffin.wood.Position + p.up, 0.8)
				w.hush(false)
			end)
		end, function()
			-- (they cannot take their eyes off it: then the flame does it)
			r:cut()
			w.dark.dim(0, 0.5, 0.8, 0)
			r:at(if w.calm then 0.7 else 0.05, over)
		end)
	end
	local function fallsOnThem(f: Vector3)
		r:cut()
		local tall = 0.55 -- so long he only stands there
		local to = level(w.eye().Position - f)
		front = if to.Magnitude > 0.1 then to.Unit else front
		r:at(0, function()
			if not w.calm then
				w.jolt(1.6, 0.8)
			end
			w.say("BlowSoft", f + UP * 4, 1.1)
			-- (a cold light behind him, so that he is a black shape before it)
			glow = w.shades.glow(f - front * 1.5 + UP * 5, COLD, 7, 1.2)
		end)
		r:at(0.12, function()
			w.say("BreathIn", f + UP * 4.6, 2.6, 0.85)
		end)
		local function dark()
			r:cut()
			over()
			r:at(0.62, function()
				w.dark.lift(0.8)
			end)
			r:at(0.03, function()
				w.say("BodyDown", w.feet() - front * 0.5, 1)
			end)
			r:at(1.9, function()
				w.say("Creak", p.coffin.wood.Position, 1)
				w.hush(false)
			end)
		end
		if w.calm then
			r:during(0, 1.55, function(_, t)
				stands(0, 1 + 0.24 * Fright.ease(math.min(1, t / 0.9)))
			end)
			r:at(0.9, function()
				w.dark.dim(0, 0.6, 1, 0)
			end)
			r:at(1.56, dark)
			return
		end
		r:during(0, tall + 0.4, function(_, t)
			local k = math.max(0, t - tall) / 0.36
			stands(5 * Fright.ease(math.clamp((t - 0.25) / 0.3, 0, 1)) + 36 * k * k, 1 + 0.22 * Fright.ease(math.min(1, t / tall)))
		end)
		r:at(tall, function()
			w.say("Whoosh", f + UP * 5, 0.9, 0.8)
		end)
		r:at(tall + 0.31, function()
			w.dark.out(0.65, 0.75)
			Fright.strike(w, 4, 1.5 * Fright.side(w), 1)
		end)
		r:at(tall + 0.36, dark)
	end
	r:at(1.95, function()
		r:cut()
		local side = Fright.side(w)
		-- (they stand between him and the coffin. As long as he is out of the picture he keeps his distance; then he stays)
		local tried = -1
		local function follows(t: number)
			local eye = w.eye().Position
			local f = floor
			if f then
				local gap = level(f - eye).Magnitude
				if (gap > 3 and gap < 4.6) or not away(w, f + UP * 4) then
					return
				end
			end
			if t - tried < 0.15 then
				return
			end
			tried = t
			f = behind(w, p)
			floor = f
			if f then
				front = level(eye - f).Unit
			end
		end
		for i, back in { 7.5, 5.4, 3.5 } do
			r:at(0.15 + i * 0.4, function()
				w.say("BareStep", w.feet() - front * back + Fright.turned(front, 90) * (0.4 * side), 2.3)
			end)
		end
		r:at(0.75, function()
			w.dark.dim(0.4, 9.5, 0.8, 1.2)
		end)
		r:at(2, function()
			local f = floor
			w.say("Breath", if f then f + UP * 4.6 else "behind", 2.4)
		end)
		local edge = 0 -- seconds he has been at the edge of the picture
		r:during(0.2, 10, function(k, t, dt)
			follows(t)
			if t > 1.35 then
				stands(0, 1)
				local f = floor
				if f and copy and Fright.sees(w, f + UP * 4, 60) then
					edge += dt
					if edge > 0.45 or Fright.sees(w, f + UP * 4, 42) then
						fallsOnThem(f)
						return
					end
				end
				if t > 5 and f and away(w, f + UP * 4) and gapTo(w, f) > 9 then
					backInIt()
					return
				end
			end
			if k >= 1 then
				backInIt()
			end
		end)
	end)
	return r
end

--==========================================================================
-- WHERE, AND WHICH
--==========================================================================
-- Is there nothing between their eyes and it?
local function openTo(w: Fright.World, at: Vector3): boolean
	local to = at - w.eye().Position
	local hit = w.cast(w.eye().Position, to)
	return not hit or hit.far > to.Magnitude - 1
end

function InCoffin.spot(w: Fright.World): Spot?
	local list = InCoffin.coffins(w)
	local eye = w.eye().Position
	local now, which = w.now(), w.seen % 3
	for _, c in list do
		local gap = level(c.wood.Position - eye).Magnitude
		if gap > 17 or math.abs(c.wood.Position.Y - eye.Y) > 8 then
			continue
		end
		local p = InCoffin.place(c)
		-- (from behind or from the side one does not see who is in it)
		if (eye - c.wood.Position):Dot(p.out) < 2.2 then
			continue
		end
		local sees = gap < 11 and Fright.sees(w, p.before, 36)
		local have = known[c.wood]
		if sees then
			if not have then
				have = { last = now, long = 0 }
				known[c.wood] = have
			end
			have.long += 0.2
			have.last = now
		end
		if which == 0 and not c.linen then
			if have and have.long >= 0.4 and now - have.last < 12 and gap > 3 and gap < 10.5 and away(w, p.before) and openTo(w, p.before) then
				return { key = c.wood, how = "was empty", at = p }
			end
		elseif which == 1 and not c.linen then
			if (not have or now - have.last > 20) and gap > 6 and (gap > 15 or away(w, p.before)) and openTo(w, p.before) then
				return { key = c.wood, how = "lies in it", at = p }
			end
		elseif which == 2 and c.linen then
			if have and have.long >= 0.4 and sees and gap > 3 and gap < 8.5 and behind(w, p) then
				return { key = c.wood, how = "wrapped", at = p }
			end
		end
	end
	return nil
end

function InCoffin.begin(w: Fright.World, spot: any?): Reel.Reel?
	local at: Spot? = spot or InCoffin.spot(w)
	if not at or not at.at.coffin.wood.Parent then
		return nil
	end
	if at.how == "was empty" then
		return wasEmpty(w, at.at)
	elseif at.how == "lies in it" then
		return liesIn(w, at.at)
	end
	return wrapped(w, at.at)
end

return InCoffin :: Fright.Module
