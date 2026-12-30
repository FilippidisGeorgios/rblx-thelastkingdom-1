--!strict
--[[
	Frights.BehindYou (2026-12-30)
	WHEN YOU TURN ROUND. They have read a page and put it down. The sounds of the place have gone away meanwhile, and they do not come
	back. Nothing else happens: it waits until they turn. Five steps behind the chair somebody has stood all the time.

	    page     the drone and the wind sink away. (While it is open nothing ever comes.)
	    shut     it stands behind them, barefoot in a long shirt, its head hanging. Not a sound.
	    4.2      if they still have not turned: one bare foot is set down behind them
	    TURNED   (seventy degrees and more, and it is before their eyes)
	    0.16     the face comes up, both hands come up; a low blow, a hiss
	    0.40     its face is before theirs, a hand on either side of it
	    0.60     black
	    1.00     the light comes back, and there is nobody
	    1.70     a breath, at the ear they had turned away from; then the sounds of the place are there again

	  They back into it without looking: a breath in their neck, and it is gone.
	  They walk off without turning: a foot is set down at the desk; and whoever looks back sees it stand there, small, its face lifted
	  to them, until the flame sinks.
	  They stay as they are for nine seconds: a step, a breath, and nobody.

	THE SECOND TIME they turn, and there is nobody, and it is still as quiet. Only their lantern sinks, and all the light there is now
	comes from behind them, from the candle on the desk. Whoever looks back: there it crouches over the table, between it and the wall,
	one hand on the page they have just put down, and reads. Then it lifts its face. Then the candle is out.
	(Whoever does not look back hears the table creak, as when somebody leans on it.)

	THE THIRD TIME it goes round with them: wherever they turn, two bare feet have just come to rest behind them.

	THE FOURTH TIME there is only the silence. After that any of the four may come, the great one less often.

	For somebody who has asked for less motion: nothing leaps. It stands there, lifts its face, and the light sinks and comes back.

	WHICH PAGE. Never the first of a visit. On the first visit surely the second; later the second, the third or the fourth. It begins
	when the page is down (`spot`), so that nothing which belongs to a page can break it off.

	Location: ReplicatedStorage.Shared.Fear.Frights.BehindYou
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local BehindYou = {}

local BODY = "dead_buried" -- barefoot, a long shirt, white hair that hangs before its face
local STANCE = 2 -- upright, stiff
local FAR = 4.8 -- studs behind the reader
local LEAST = 4.2 -- nearer than this it is not put down
local BOW = 18 -- how it stands there, its head hanging
local FACE = 0.95 -- studs: so near its face comes
local LOW = 1 -- studs: so deep it crouches behind the desk
local COLD = Color3.fromRGB(196, 206, 222)
local WARM = Color3.fromRGB(255, 176, 96)

-- Which page of a visit: how surely it is this one, if it was none before (45, 35 and 20 in a hundred).
local PAGE = { 0, 0.45, 0.64, 1 }
local READ = 1.6 -- seconds a page must have been open: whoever only clicks it away has not read
local LATE = 0.9 -- seconds after it was put down: later they are on their way

--==========================================================================
-- THE PAGE THAT WAS PUT DOWN
--==========================================================================
type Reading = {
	visit: string,
	pages: number, -- how many they have opened in this visit
	open: boolean, -- one is open
	since: number?, -- since when the last one was open
	last: number, -- when it was last seen open
	surely: number, -- the dice for that one
}
local reading: Reading = { visit = "", pages = 0, open = false, since = nil, last = 0, surely = 0 }

function BehindYou.spot(w: Fright.World): any?
	local now, visit = w.now(), w.area .. w.visit
	local r = reading
	if r.visit ~= visit then
		r.visit, r.pages, r.open, r.since = visit, 0, false, nil
	end
	if w.page() then
		if not r.open then
			r.open, r.since = true, now
			r.pages += 1
			r.surely = w.random:NextNumber()
		end
		r.last = now
		return nil
	end
	r.open = false
	local since = r.since
	if not since then
		return nil
	end
	if now - r.last > LATE then
		r.since = nil
		return nil
	end
	if r.last - since < READ then
		return nil
	end
	local sure = if w.fresh and r.pages == 2 then 1 else PAGE[math.min(r.pages, #PAGE)]
	return if r.surely < sure then { key = "page" .. r.pages } else nil
end

--==========================================================================
-- THE DESK
--==========================================================================
type Desk = { at: CFrame, flame: Vector3, light: Light? }

-- The desk they have just read at: its look is toward the reader. (The map hangs on a pier: there is none.)
local function deskNear(w: Fright.World): Desk?
	local feet = w.feet()
	for i = 1, 4 do
		local paper = w.find("Marks.Paper" .. i)
		local top = paper and paper:FindFirstChild("Top")
		if paper and top and top:IsA("BasePart") and ((top.Position - feet) * Vector3.new(1, 0, 1)).Magnitude < 6 then
			local candle = paper:FindFirstChild("PaperCandle")
			local flame = candle and candle:FindFirstChild("Flame")
			local desk: Desk = {
				at = top.CFrame,
				flame = if flame and flame:IsA("BasePart") then flame.Position else top.Position + Vector3.new(0, 0.9, 0),
				light = if flame then flame:FindFirstChildOfClass("PointLight") else nil,
			}
			return desk
		end
	end
	return nil
end

-- Where somebody stands behind a reader who looks along `way`: straight behind, or a little to one side.
local function behind(w: Fright.World, way: Vector3): Vector3?
	local eye = w.eye().Position
	local floor = w.feet().Y
	for _, aside in { 0, 18, -18 } do
		local back = Fright.turned(-way, aside)
		local at = Fright.stand(w, eye, back, FAR, 1.3)
		if at and math.abs(at.Y - floor) < 1.2 and ((at - eye) * Vector3.new(1, 0, 1)).Magnitude >= LEAST then
			local free = true
			for _, o in w.others() do
				free = free and (o - at).Magnitude > 4
			end
			if free then
				return at
			end
		end
	end
	return nil
end

--==========================================================================
-- WHAT HAPPENS
--==========================================================================
local function level(w: Fright.World): Vector3
	return Sense.level(w.eye().LookVector)
end

local function apart(w: Fright.World, at: Vector3): number
	return ((at - w.eye().Position) * Vector3.new(1, 0, 1)).Magnitude
end

-- `at`, thrown forward about a point: what stood comes head first, and its neck is behind its face and not under it.
local function headFirst(at: CFrame, about: Vector3, degrees: number): CFrame
	return CFrame.new(about) * at.Rotation * CFrame.Angles(math.rad(-degrees), 0, 0) * at.Rotation:Inverse() * CFrame.new(-about) * at
end

-- Which way did they turn from `was`: 1 to the right, -1 to the left?
local function turnedTo(w: Fright.World, was: Vector3): number
	return if was:Cross(level(w)).Y > 0 then -1 else 1
end

local TURNED = math.cos(math.rad(70))
local AWAY = math.cos(math.rad(105))

function BehindYou.begin(w: Fright.World): Reel.Reel?
	local way = level(w)
	if not behind(w, way) then
		return nil
	end
	local which = w.seen
	if which > 3 then
		local d = w.random:NextNumber()
		which = if d < 0.3 then 0 elseif d < 0.55 then 1 elseif d < 0.8 then 2 else 3
	end
	local desk = deskNear(w)
	if which == 1 and not desk then
		which = 2
	end
	local body = if which < 2 then w.shades.body(BODY) else nil
	if which < 2 and not body then
		return nil
	end
	local s = body :: any

	local r = Reel.new()
	local glow: any = nil
	r:always(function()
		w.hush(false)
		if glow then
			glow.off(0.05)
		end
		if s then
			w.shades.away(s)
		end
	end)

	-- Takes it out of the world: at once when nobody sees it, else in a breath of darkness. (Nothing goes while it is looked at.)
	local function vanish()
		if Fright.unseen(w, w.shades.head(s), 64) then
			w.shades.away(s)
			return
		end
		w.dark.dim(0, 0.3, 0.6, 0.06)
		if glow then
			glow.off(0.06)
		end
		r:at(r.t + (if w.calm then 0.75 else 0.1), function()
			w.shades.away(s)
		end)
	end
	local function ear(at: number, side: number, share: number?)
		r:at(at, function()
			w.say("Breath", if side < 0 then "left" else "right", share)
		end)
	end
	-- the last of it: the sounds of the place come back, and it is over
	local function peace(at: number)
		r:at(at, function()
			w.hush(false)
		end)
		r:ends(at + 0.6)
	end

	--======================================================================
	-- it comes
	--======================================================================
	local function comes(from: Vector3)
		local side = turnedTo(w, way)
		local start = s.at.Position
		r:cut()
		if w.calm then
			-- it lifts its face; then the light sinks, and comes back to nobody
			r:during(0, 1, function(k)
				s.stare = Fright.ease(k)
				s.bow = BOW - 12 * Fright.ease(k)
			end)
			r:at(0.5, function()
				w.say("Tear", from, 0.6)
			end)
			r:at(1.1, function()
				w.dark.dim(0.25, 0.4, 1.2, 0.65)
			end)
			r:at(1.95, function()
				w.shades.away(s)
			end)
			ear(3.3, -side)
			peace(4.4)
			return
		end
		r:at(0.16, function()
			w.say("Blow", start)
			w.say("Tear", start, 1.2)
			Fright.strike(w, -3.2, 2 * side, 1)
			s.open = { Right = -1, Left = -1 }
			glow = w.shades.glow(w.eye() * Vector3.new(0, -0.45, -2), COLD, 4.5, 2)
		end)
		r:during(0.16, 0.66, function(_, t)
			local eye = w.eye()
			-- from where it stands to before their eyes, quicker and quicker; then it shakes there
			local k = math.clamp(t / 0.24, 0, 1)
			local e = k * k
			-- the face first. (Near, the head is as much the body's as the eye's: it looks out from under its brow)
			local up = math.clamp(t / 0.07, 0, 1)
			s.stare, s.tilt, s.bow = up * (1 - 0.4 * e), 14 * side * up, BOW - 26 * up
			local toIt = Sense.level(start - eye.Position)
			local aim = eye.LookVector:Lerp(toIt, (1 - e) * 0.9)
			local near = FAR + (FACE - FAR) * e
			if k >= 1 then
				near += w.random:NextNumber(-0.05, 0.05)
				s.tilt = 14 * side + w.random:NextNumber(-5, 5)
			end
			if e > 0.02 then
				w.shades.face(s, CFrame.lookAt(eye.Position, eye.Position + aim), near)
				-- (on its own feet as long as they are seen; then it comes down to them, head first)
				local rise = Vector3.new(0, (start.Y - s.at.Position.Y) * (1 - e), 0)
				local down = math.deg(math.asin(math.clamp(-eye.LookVector.Y, -1, 1)))
				s.at += rise
				s.real = headFirst(s.at, eye.Position + aim.Unit * near + rise, math.clamp(36 - down, 0, 60) * e)
			end
			-- a hand on either side of their face
			local reach = math.clamp(t / 0.16, 0, 1)
			for name, x in { Right = -1, Left = 1 } :: { [string]: number } do
				s.hands[name] = {
					at = eye * Vector3.new(0.86 * x, -0.42, -math.max(near - 0.5, 0.95)),
					fingers = eye:VectorToWorldSpace(Vector3.new(-0.1 * x, 0.95, 0.25)),
					palm = eye:VectorToWorldSpace(Vector3.new(-0.35 * x, -0.1, 1)),
					weight = reach,
				}
			end
			if glow then
				glow.point.WorldPosition = eye * Vector3.new(0, -0.45, -math.max(0.38, near - 0.6))
			end
		end)
		r:at(0.6, function()
			w.dark.dim(0, 0.4, 0.5, 0)
			if desk and desk.light then
				w.dark.one(desk.light, 0, 0.7, 0.8)
			end
			if glow then
				glow.off(0.03)
			end
		end)
		r:at(0.67, function()
			w.shades.away(s)
		end)
		ear(1.7, -side, 1.1)
		peace(3.1)
	end

	--======================================================================
	-- they do not look, and it goes
	--======================================================================
	local function goes(place: Vector3)
		r:cut()
		r:at(0, function()
			vanish()
			w.say("BareStep", place)
		end)
		r:at(0.22, function()
			w.say("BareStep", place + Sense.level(place - w.eye().Position) * 1.5, 0.7)
		end)
		ear(1.3, Fright.side(w))
		peace(2.6)
	end

	-- they are off without having turned: it stands where it stood, and if they look back it is still there
	local function left(place: Vector3)
		r:cut()
		local turned = false
		local function gone()
			r:cut()
			r:at(0, function()
				vanish()
				glow.off(0.3)
			end)
			peace(0.9)
		end
		r:at(0, function()
			w.say("BareStep", place)
			-- (as if the candle of the desk reached so far: a black shape in the black is none)
			glow = w.shades.glow(place + Vector3.new(0, 3.4, 0), WARM, 7.5, 1.8, true)
		end)
		-- as long as nobody sees it, it turns after them
		r:during(0, 11, function()
			if s.used and glow and not turned and Fright.unseen(w, w.shades.head(s), 50) then
				local to = Sense.level(w.eye().Position - place)
				s.at = CFrame.lookAt(s.at.Position, s.at.Position + to)
				local aside = if desk then Sense.level(desk.flame - place) else Fright.turned(to, 60)
				glow.point.WorldPosition = place + to * 1.5 + aside * 1.2 + Vector3.new(0, 4, 0)
			end
		end)
		r:when(0.1, 5, function()
			return apart(w, place) < 16 and Fright.sees(w, w.shades.head(s), 34)
		end, function()
			turned = true
			r:cut()
			r:during(0.1, 0.45, function(k)
				s.stare = Fright.ease(k)
				s.bow = BOW - 24 * Fright.ease(k)
			end)
			r:at(0.75, function()
				w.say("BlowSoft", place)
				w.dark.dim(0, 0.35, 0.7, 0.12)
				if desk and desk.light then
					w.dark.one(desk.light, 0, 1.4, 0.8)
				end
				glow.off(0.12)
			end)
			r:at(if w.calm then 1.45 else 0.95, function()
				w.shades.away(s)
			end)
			peace(2.4)
		end, function()
			-- (whenever it is out of their sight)
			r:cut()
			r:when(0, 6, function()
				return Fright.unseen(w, w.shades.head(s))
			end, gone, gone)
		end)
	end

	--======================================================================
	-- the first time: it stands behind them
	--======================================================================
	local function stands()
		local place = behind(w, way)
		if not place then
			peace(5)
			return
		end
		r:at(0, function()
			w.shades.put(s, place, w.eye().Position, "undead_shambler", STANCE)
			s.looks = false
			s.bow = BOW
		end)
		r:when(0.05, 9, function()
			-- (its face; or its breast, for one who looks at the ground. And never while they read)
			return level(w):Dot(way) < TURNED and not w.page() and (Fright.sees(w, w.shades.head(s), 38) or Fright.sees(w, place + Vector3.new(0, 3.2, 0), 32))
		end, function()
			comes(place)
		end, function()
			goes(place)
		end)
		r:when(0.05, 9, function()
			return apart(w, place) < 3.1
		end, function()
			-- backed into it
			r:cut()
			r:at(0, function()
				vanish()
				w.say("Breath", "behind", 1.3)
			end)
			r:at(0.9, function()
				w.say("BareStep", place)
			end)
			peace(2.4)
		end)
		r:when(0.05, 9, function()
			return apart(w, place) > FAR + 3.5
		end, function()
			left(place)
		end)
		r:at(4.2, function()
			w.say("BareStep", place, 0.7)
		end)
	end

	--======================================================================
	-- the second time: behind the desk
	--======================================================================
	local function atDesk(d: Desk)
		local out = d.at.LookVector
		local place = d.at.Position - out * 1.05
		place = Vector3.new(place.X, w.feet().Y, place.Z)
		local right = out:Cross(Vector3.yAxis) -- ITS right hand, their left
		local page = d.at.Position + Vector3.new(0, 0.27, 0)
		-- how far it leans over: its head stays two studs from theirs, however near they stand
		local function leans()
			local far = ((w.eye().Position - d.at.Position) * Vector3.new(1, 0, 1)).Magnitude
			s.bow = math.deg(math.asin(math.clamp((far - 1.3) / 2.3, 0.12, 0.48)))
		end
		local function lightBack(at: number)
			r:at(at, function()
				w.dark.lift(1)
				if d.light then
					w.dark.one(d.light, 0, 2, 1.2) -- (the candle stays out a while longer)
				end
			end)
		end
		-- they look round first: there is nobody. (And what is behind them now they do not see.)
		r:when(0.05, 14, function()
			return level(w):Dot(way) < AWAY and Fright.unseen(w, place + Vector3.new(0, 4, 0), 66)
		end, function()
			r:cut()
			r:at(0, function()
				w.shades.put(s, place, place + out * 6, "undead_shambler", STANCE)
				s.looks = false
				s.hands.Right = { at = page + right * 0.95 - out * 0.1, fingers = (out - right * 0.3).Unit, palm = -Vector3.yAxis, weight = 1 }
				s.hands.Left = { at = page - right * 0.1 - out * 0.12, fingers = (out + right * 0.35).Unit, palm = -Vector3.yAxis, weight = 1 }
				s.open = { Right = -0.6, Left = -0.3 }
				leans()
				glow = w.shades.glow(page + out * 0.6 - right * 0.2 + Vector3.new(0, 0.5, 0), WARM, 4.5, 1.6, true)
				-- their own lantern sinks: what light there is comes from behind them
				w.dark.dim(0.35, 14, 1, 1.4)
			end)
			local stood: CFrame? = nil
			r:during(0.1, 0.35, function(k)
				local was = stood or s.at
				stood = was
				s.at = was - Vector3.new(0, LOW * k, 0)
			end)
			r:during(0.02, 9, leans)
			r:when(0.3, 9, function()
				return apart(w, place) < 11 and not w.page() and (Fright.sees(w, w.shades.head(s), 36) or Fright.sees(w, page, 24))
			end, function()
				-- it reads on for a moment; then it has felt them
				r:cut()
				r:during(0, 1.3, leans)
				r:at(0.42, function()
					w.say("BlowSoft", place + Vector3.new(0, 4, 0))
					w.rumble(0.5)
				end)
				local long = if w.calm then 0.7 else 0.16
				r:during(0.42, 0.42 + long, function(k)
					s.stare, s.tilt = Fright.ease(k), 13 * Fright.ease(k)
				end)
				r:at(1.25, function()
					w.say("Puff", d.flame)
					w.dark.dim(0, 0.45, 1, 0)
					if d.light then
						w.dark.one(d.light, 0, 1, 1)
					end
					glow.off(0.03)
				end)
				r:at(if w.calm then 1.95 else 1.32, function()
					w.shades.away(s)
				end)
				lightBack(if w.calm then 2.3 else 1.68)
				r:at(2.5, function()
					w.say("BareStep", "behind")
				end)
				peace(4)
			end, function()
				-- they did not look back
				r:cut()
				r:at(0, function()
					w.say("Creak", place + Vector3.new(0, 2.6, 0))
				end)
				r:when(1.2, 6, function()
					return Fright.unseen(w, w.shades.head(s))
				end, function()
					r:cut()
					r:at(0, function()
						vanish()
						glow.off(0.2)
					end)
					lightBack(0.2)
					peace(1)
				end, function()
					r:cut()
					r:at(0, vanish)
					lightBack(0.4)
					peace(1.4)
				end)
			end)
		end, function()
			peace(0.1)
		end)
	end

	--======================================================================
	-- the third time: it stays behind them
	--======================================================================
	local function goesRound()
		local last = way
		local times = 0
		local function feet(near: number, share: number)
			-- two quick steps round them, to where their back is now
			local eye = w.eye().Position
			local side = turnedTo(w, last)
			local back = -level(w)
			for i = 1, 2 do
				local at = eye + Fright.turned(back, -side * (i == 1 and 48 or 8)) * near - Vector3.new(0, 4.4, 0)
				r:at((i - 1) * 0.17, function()
					w.say("BareStep", at, share)
				end)
			end
			last = level(w)
		end
		local function again()
			r:cut()
			times += 1
			if times > 3 then
				-- so near now that it breathes
				feet(1.8, 1)
				r:at(0.45, function()
					w.say("Breath", "behind", 1.3)
					w.dark.dim(0.45, 0.5, 0.8, 0.12)
				end)
				r:at(1.7, function()
					w.say("BareStep", w.eye().Position - level(w) * 9 - Vector3.new(0, 4.4, 0), 0.8)
				end)
				peace(3)
				return
			end
			feet(5.2 - times, 0.7 + times * 0.1)
			r:when(0.4, 7, function()
				return level(w):Dot(last) < TURNED
			end, again, function()
				peace(0.3)
			end)
		end
		r:when(0.05, 9, function()
			return level(w):Dot(way) < TURNED
		end, again, function()
			peace(0.3)
		end)
		r:at(4.2, function()
			w.say("BareStep", w.eye().Position - way * 5 - Vector3.new(0, 4.4, 0), 0.7)
		end)
	end

	--======================================================================
	-- the page is down
	--======================================================================
	local function down()
		r:cut()
		way = level(w)
		if which == 0 then
			stands()
		elseif which == 1 and desk then
			atDesk(desk)
		elseif which == 2 then
			goesRound()
		else
			-- only the silence; and at the end somebody lets out a breath he has held for a long time
			local long = w.random:NextNumber(6, 9)
			ear(long, Fright.side(w), 0.9)
			peace(long + 1.4)
		end
	end
	r:at(0, function()
		w.hush(true)
	end)
	r:when(0, 90, function()
		return w.page() == nil
	end, down)
	return r
end

return BehindYou :: Fright.Module
