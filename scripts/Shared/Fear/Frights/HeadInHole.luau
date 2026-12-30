--!strict
--[[
	Frights.HeadInHole (2026-12-30)
	THE HEAD IN THE HOLE. The small rooms with the chests are the one place where nothing hunts them. They have opened the chest, they
	turn round to creep out, and the hole is the only way.

	    0.0     it is quiet all at once. Crumbs of earth fall in the throat, just behind the hole.
	    0.4     white hair comes down out of the roof there, as long as an arm, and hangs. Without a sound.
	    1.3     it comes after its hair: head first, in three pushes, the wrong way up, until its eyes are as high as a child's
	    2.7     it hangs still, turned a little away
	    3.1     a neck cracks: the face is turned to them
	    3.5     the flame is out; in the dark somebody screams
	    3.8     half the light is there again: it hangs before their eyes to the waist, and has both arms out to them
	    4.15    it is torn up into the roof, hair and all
	    4.3     earth falls; something scrapes away over their heads, softer and softer. They still have to go out under there.

	  They creep at it while it comes: the light goes out at once, and it is before them.
	  They look away: it hangs there and waits; a little earth, a breath. When they look again it turns its face to them. After eight
	  seconds it is drawn up, and they hear only the earth.

	THE SECOND TIME only the hair comes, and hangs in the hole, and does nothing. Whoever looks at it for long sees it turn, as if what
	it grows on had turned its head. Whoever comes near sees it drawn up, quickly; and over the roof somebody breathes.

	THE THIRD TIME the hair is drawn up again as soon as they have seen it. Something scrapes over their heads, from the hole to the
	chest; earth falls behind them; a neck cracks. When they turn round it hangs there, and swings to them with both arms out. Then it is
	black. Whoever does not turn round but creeps out hears it breathe where he stood.

	After that any of the three.

	For somebody who has asked for less motion: it does not come near. It hangs there, turns its face to them, and is drawn up while the
	light sinks slowly and comes back.

	WHICH HOLE. Never the first of a visit, never on the way in, and only when they turn to go out: the chest has been opened, and the
	hole has just come before their eyes. On the first visit surely the second; later the second or the third.

	Location: ReplicatedStorage.Shared.Fear.Frights.HeadInHole
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)
local Rooms = require(script.Parent.LooksIn) :: any -- (it knows the small rooms)

local HeadInHole = {}

local BODY = "dead_buried"
local PLACE = 2.3 -- studs outside the hole's mark: there it comes out of the roof
local EYES = 3.4 -- studs over the floor: so far its eyes come down
local WAITS = 8 -- seconds it hangs there for one who looks away
local SOON = 4 -- studs: whoever is so near to it need not wait any longer
local BEFORE = 1.3 -- studs before their eyes it hangs, when the light is there again
local NEVER = 1.2 -- and never nearer, even if they walk into it
local STRANDS = 56
local SINKS = 0.45 -- so much is left of the lantern's light meanwhile
local WARM = Color3.fromRGB(226, 192, 144) -- (as warm as the lantern itself it was as brown as the beams: seen in Studio, 30 Dec 2026)
local PALE, GREY = Color3.fromRGB(172, 167, 158), Color3.fromRGB(98, 94, 88)

local UP = Vector3.yAxis
local LEVEL = Vector3.new(1, 0, 1)

--==========================================================================
-- THE HAIR: thin strands that hang straight down from a head that is the wrong way up. (Its own hair is one skin with it and would
-- stand on end; these hide that.)
--==========================================================================
type Strand = { part: BasePart, off: Vector3, long: number, lean: Vector3, beat: number }
type Hair = { strands: { Strand }, folder: Folder }

-- `more`: studs longer than it grows on a head (out of a high roof only its ends would be seen).
local function newHair(random: Random, parent: Instance, more: number?): Hair
	local folder = Instance.new("Folder")
	folder.Name = "Hair"
	local strands: { Strand } = {}
	for i = 1, STRANDS do
		local e = i / STRANDS * 2 * math.pi + random:NextNumber(-0.15, 0.15)
		-- (its beginning lies in the skull: it comes out of the crown wherever that is)
		local wide = 0.3 * math.sqrt(random:NextNumber(0.02, 1))
		local long = random:NextNumber(1.3, 2.6) + (more or 0)
		local p: BasePart = Instance.new("WedgePart") -- (they end in a point)
		p.Name = "Strand"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = GREY:Lerp(PALE, random:NextNumber())
		p.Size = Vector3.new(random:NextNumber(0.01, 0.02), long, random:NextNumber(0.014, 0.032))
		p.CFrame = CFrame.new(0, -5000, 0)
		p.Parent = folder
		table.insert(strands, {
			part = p,
			off = Vector3.new(math.cos(e) * wide, -0.05 - 0.2 * (1 - wide / 0.3), math.sin(e) * wide),
			long = long,
			lean = Vector3.new(random:NextNumber(-4, 4), random:NextNumber(0, 180), random:NextNumber(-4, 4)),
			beat = random:NextNumber(0, 6.28),
		})
	end
	folder.Parent = parent
	return { strands = strands, folder = folder }
end

-- `at`: the middle of the head; `turn`: degrees it has turned; `swing`: degrees all of it has swung toward `toward`.
local function drawHair(hair: Hair, at: Vector3, t: number, turn: number, toward: Vector3, swing: number)
	local side = toward:Cross(UP)
	local all = if math.abs(swing) > 0.1 and side.Magnitude > 0.1 then CFrame.fromAxisAngle(side.Unit, math.rad(swing)) else CFrame.identity
	local base = CFrame.new(at) * all * CFrame.Angles(0, math.rad(turn), 0)
	for _, s in hair.strands do
		local sway = math.sin(t * 1.1 + s.beat) * 1.2
		s.part.CFrame = base
			* CFrame.new(s.off)
			* CFrame.Angles(math.rad(s.lean.X + sway), math.rad(s.lean.Y), math.rad(s.lean.Z))
			* CFrame.new(0, -s.long / 2, 0)
			* CFrame.Angles(math.pi, 0, 0)
	end
end

--==========================================================================
-- WHERE
--==========================================================================
local mine = { visit = "", list = {}, dice = 0 }

function HeadInHole.spot(w: Fright.World): any?
	local n, which, since = Rooms.opened(w, mine)
	if not n or which < 2 or since < 0.5 or since > 45 then
		return nil
	end
	if which == 2 and not w.fresh and mine.dice > 0.65 then
		return nil
	end
	local h = Rooms.small(w, n)
	if not h then
		return nil
	end
	local deep, aside = Rooms.deep(h, w.feet())
	if deep < 1.4 or deep > 9 or aside > 4 then
		return nil
	end
	-- they turn to go out
	if not Fright.sees(w, h.mouth - h.into * PLACE + UP * EYES, 38) then
		return nil
	end
	return { key = "pocket" .. n, n = n }
end

--==========================================================================
-- WHAT HAPPENS
--==========================================================================
function HeadInHole.begin(w: Fright.World, spot: any?): Reel.Reel?
	local h = if spot and spot.n then Rooms.small(w, spot.n, true) else Rooms.within(w)
	if not h or Rooms.deep(h, w.feet()) < 1 then
		return nil
	end
	local mouth: Vector3, into: Vector3, floor: number = h.mouth, h.into, h.floor
	-- How high the roof is over the floor, so many studs in from the mark. (Asked once for every fifth of a stud.)
	local roofs: { [number]: number } = {}
	local function roofAt(deep: number): number
		local i = math.round(deep * 5)
		local have = roofs[i]
		if not have then
			local hit = w.cast(mouth + into * (i / 5) + UP * 2, UP * 7)
			have = if hit then hit.far + 2 else 9
			roofs[i] = have
		end
		return have
	end
	local place = mouth - into * PLACE
	local high = roofAt(-PLACE)
	if high > 8 or high < 4.4 then
		return nil
	end

	local which = w.seen
	if which > 2 then
		local d = w.random:NextNumber()
		which = if d < 0.45 then 0 elseif d < 0.7 then 1 else 2
	end
	local body = if which ~= 1 then w.shades.body(BODY) else nil
	if which ~= 1 and not body then
		return nil
	end
	local s = body :: any

	local r = Reel.new()
	local hair: Hair? = nil
	local glow: any = nil
	local function shine(at: Vector3, range: number, brightness: number)
		if glow then
			glow.off(0.05)
		end
		glow = w.shades.glow(at, WARM, range, brightness)
	end
	local function unlit(seconds: number)
		if glow then
			glow.off(seconds)
			glow = nil
		end
	end
	local function shorn()
		if hair then
			hair.folder:Destroy()
			hair = nil
		end
	end
	r:always(function()
		w.hush(false)
		unlit(0.05)
		shorn()
		if s then
			w.shades.away(s)
		end
	end)

	local across = into:Cross(UP) -- (to the right of one who looks in)
	local hand = Fright.side(w)
	local function candle(share: number, seconds: number, back: number, fall: number)
		if h.light then
			w.dark.one(h.light, share, seconds, back, fall)
		end
	end
	local function deepOf(at: Vector3): number
		return (at - mouth):Dot(into)
	end
	-- Earth falls out of the roof over `at`, two crumbs at a time: those that wait for their turn would be seen hanging there. (From a
	-- hand under the roof: a ray that begins in the rock would find the rock. And not right before their eyes: there a crumb is as
	-- large as a brick.)
	local function earth(at: Vector3, many: number, seconds: number)
		local times = math.ceil(many / 2)
		for i = 1, times do
			r:at(r.t + seconds * (i - 1) / times, function()
				local off = (at - w.eye().Position) * LEVEL
				local from = at + (if off.Magnitude > 0.1 then off.Unit * math.max(0, 2.3 - off.Magnitude) else into * -2.3)
				w.shades.crumbs(from + UP * (roofAt(deepOf(from)) - 0.35), 2, nil, 0.04)
			end)
		end
	end
	local function peace(when: number)
		r:at(when, function()
			w.hush(false)
			w.dark.lift(1.2)
		end)
		r:ends(when + 1.3)
	end
	-- something scrapes away over their heads, softer and softer
	local function scrapes(first: number, from: number): number
		for i = 1, 4 do
			r:at(first + (i - 1) * 0.42, function()
				w.say("Scratch", mouth + into * (from + i * 2.6) + across * hand * i * 0.8 + UP * (high + 1), 1 - 0.2 * i, 0.85)
			end)
		end
		return first + 4 * 0.42
	end

	--======================================================================
	-- how it hangs
	--======================================================================
	-- (where the head sits on it, seen from the hips: measured, for it sways)
	local neck = Vector3.new(0, 2.3, 0)
	local head = place + UP * (high + 0.8) -- where its head is, or would be
	-- `at`: where on the floor; `eyes`: how high the middle of its head; `faces`: whither its breast looks (level); `swung`: degrees
	-- its lower end, the head, has swung that way
	local function hang(at: Vector3, eyes: number, faces: Vector3, swung: number?)
		if s.real then
			local now = s.real:PointToObjectSpace(w.shades.head(s))
			neck = Vector3.new(math.clamp(now.X, -0.8, 0.8), math.clamp(now.Y, 1.5, 3), math.clamp(now.Z, -1.2, 0.8))
		end
		head = Vector3.new(at.X, floor + eyes, at.Z)
		local turn = CFrame.fromAxisAngle(faces:Cross(UP).Unit, math.rad(swung or 0)) * CFrame.fromMatrix(Vector3.zero, UP:Cross(faces), -UP, -faces)
		s.real = turn + head - turn:VectorToWorldSpace(neck)
	end
	local function putUp(at: Vector3, eyes: number, faces: Vector3)
		w.shades.put(s, at, at + faces, "undead_shambler", 2)
		s.looks = false
		hang(at, eyes, faces)
	end
	-- its face before theirs, a hand on either side: `t` seconds since it was there
	local function reaches(at: Vector3, eyes: number, t: number, shakes: boolean)
		local eye = w.eye()
		local toward = Sense.level(eye.Position - at)
		local shake = if shakes then Vector3.new(w.random:NextNumber(-0.05, 0.05), 0, w.random:NextNumber(-0.05, 0.05)) else Vector3.zero
		local faces = if shakes then Fright.turned(toward, w.random:NextNumber(-5, 5)) else toward
		hang(at + shake, eyes, faces, -14 + (if shakes then w.random:NextNumber(-3, 3) else 0))
		s.stare, s.open = 0, { Right = -1, Left = -1 }
		-- (its arms come from above: the fingers down)
		local far = math.max(0.95, ((eye.Position - at) * LEVEL).Magnitude - 0.35)
		for name, x in { Right = 1, Left = -1 } :: { [string]: number } do
			s.hands[name] = {
				at = eye * Vector3.new(0.78 * x, 0.2, -far),
				fingers = eye:VectorToWorldSpace(Vector3.new(-0.12 * x, -0.95, 0.3)),
				palm = eye:VectorToWorldSpace(Vector3.new(-0.35 * x, 0.15, 1)),
				weight = math.clamp(t / 0.2, 0, 1),
			}
		end
		-- (its light: from where its breast is, so that it falls on the face from the chin)
		if glow then
			glow.point.WorldPosition = head + UP * 0.75 + toward * 0.75
		end
	end

	-- the hair follows the head
	local clock, turn = 0, 0
	local swing, swings = 0, into
	local function follow() -- (every new chapter forgets it)
		r:during(0, 60, function(_, _, dt)
			clock += dt
			if hair then
				drawHair(hair, if s and s.used and s.real then w.shades.head(s) else head, clock, turn, swings, swing)
			end
		end)
	end
	local function chapter()
		r:cut()
		follow()
	end

	-- it grows quiet; earth falls, and hair comes down out of the roof
	local function hairComes()
		chapter()
		r:at(0, function()
			w.hush(true)
			-- (both come back by themselves, whatever happens)
			candle(0.4, 26, 1.5, 1.2)
			w.dark.dim(SINKS, 26, 1.5, 1.4)
			earth(place, 9, 1.5)
			w.say("Crumbs", place + UP * high)
			shine(place + into * 1.2 + UP * 2, 5, 0.9)
		end)
		r:at(0.4, function()
			hair = newHair(w.random, w.shades.folder(), if which == 0 then 0 else math.clamp(high - 5.3, 0, 1.2))
		end)
		r:during(0.4, 1.2, function(k)
			head = place + UP * (high + 2.6 - 2.2 * Fright.ease(k))
		end)
		-- (meanwhile the roof is felt, a little at a time)
		local i = -15
		r:during(0, 1.2, function()
			if i < 40 then
				roofAt(i / 5)
				i += 1
			end
		end)
	end
	-- and is gone the same way: `long` seconds
	local function hairGoes(from: number, long: number)
		local start = head.Y
		r:during(from, from + long, function(k)
			if k < 0.01 then
				start = head.Y
			end
			head = Vector3.new(head.X, start + (floor + high + 2.8 - start) * k * k, head.Z)
		end)
		r:at(from + long, shorn)
	end

	-- It has been drawn up at `from`: earth falls, and it goes away over their heads.
	local function gone(from: Vector3)
		chapter()
		r:at(0, function()
			unlit(0.2)
			shorn()
			if s then
				w.shades.away(s)
			end
			earth(from, 10, 1.1)
			w.say("Crumbs", from + UP * high)
		end)
		peace(scrapes(0.35, deepOf(from)) + 0.5)
	end
	-- drawn up slowly, from where it hangs
	local function drawnUp(from: number, long: number, at: Vector3, faces: Vector3)
		local eyes = head.Y - floor
		r:during(from, from + long, function(k)
			hang(at, eyes + (high + 2.8 - eyes) * Fright.ease(k), faces)
		end)
		r:at(from + long + 0.02, function()
			gone(at)
		end)
	end
	-- (whoever walks into it has it before him, not in his face)
	local function clear(at: Vector3): Vector3
		return at - into * math.max(0, NEVER - (deepOf(w.eye().Position) - deepOf(at)))
	end
	-- torn up, at one stroke
	local function tornUp(from: number, at: Vector3, eyes: number)
		local faces = into
		r:at(from, function()
			faces = Sense.level(w.eye().Position - at)
			w.say("Whoosh", at + UP * 4)
			unlit(0.2)
			s.hands = {}
		end)
		r:during(from, from + 0.2, function(k)
			at = clear(at)
			hang(at, eyes + (high + 3 - eyes) * k * k, faces)
		end)
		r:at(from + 0.21, function()
			gone(at)
		end)
	end

	--======================================================================
	-- before their eyes
	--======================================================================
	-- Is the roof free over a body that hangs `deep` studs in from the mark and looks further in? (No timber runs through its breast.
	-- One that touches its back is hidden by it.)
	local function free(deep: number): boolean
		return roofAt(deep - 0.15) > 5.3 and roofAt(deep + 0.45) > 5.3
	end
	-- As near to `BEFORE` studs before them as the timbers let it be.
	local function nearPlace(): Vector3
		local eye = w.eye().Position
		local theirs, aside = deepOf(eye), (eye - mouth):Dot(across)
		for _, more in { 0, -0.15, -0.3, 0.25, 0.5, 0.75, 1, 1.3, 1.6, 2 } do
			local deep = theirs - BEFORE - more
			if deep > -3 and free(deep) then
				return mouth + into * deep + across * math.clamp(aside, -1.6, 1.6)
			end
		end
		return place
	end
	-- How high its face must hang to be seen by them: before their eyes, or as low as the timber between lies.
	local function facing(at: Vector3): number
		local eye = w.eye().Position
		local eyes = math.min(eye.Y - floor - 0.1, high - 0.9)
		for _ = 1, 5 do
			local chin = at + UP * (eyes + 0.6)
			if not w.cast(eye, chin - eye) then
				break
			end
			eyes -= 0.25
		end
		return eyes
	end

	local function comesNear()
		local faces = Sense.level(w.eye().Position - place)
		chapter()
		if w.calm then
			-- it does not come: it is drawn up while the light sinks
			r:at(0, function()
				w.dark.dim(0.25, 0.7, 1.2, 0.8)
				unlit(0.8)
				w.say("CrySoft", head, 0.8)
			end)
			drawnUp(0.5, 0.9, place, faces)
			return
		end
		local at, eyes = place, EYES
		r:at(0, function()
			w.dark.dim(0, 0.24, 0.05, 0.04)
			candle(0, 1.3, 1.5, 0.04)
			unlit(0.03)
			w.say("Puff", w.eye() * Vector3.new(0, 0, -1))
		end)
		r:at(0.1, function()
			at = nearPlace()
			eyes = facing(at)
			w.say("Cry", at + UP * eyes, 1.1)
		end)
		-- in the dark it is taken to them
		r:during(0.17, 0.64, function(_, t)
			at = clear(at)
			-- (it drops the last bit, and shakes)
			swings, swing = Sense.level(w.eye().Position - at), 26 * math.exp(-t * 4) * math.cos(t * 9)
			reaches(at, eyes + 0.7 * (1 - Fright.ease(math.clamp((t - 0.03) / 0.16, 0, 1))), t + 0.05, t > 0.18)
		end)
		r:at(0.26, function()
			shine(head + UP * 0.75, 3, 1.6)
		end)
		r:at(0.3, function()
			w.say("Blow", at + UP * eyes)
			Fright.strike(w, 3, 1.5 * hand, 1)
		end)
		r:at(0.64, function()
			swing = 0
			tornUp(0.65, at, eyes)
		end)
	end

	--======================================================================
	-- the first time: head first
	--======================================================================
	local function headFirst()
		hairComes()
		-- three pushes
		local top = high + 0.7
		local faces = Fright.turned(into, 78 * hand)
		r:at(1.25, function()
			putUp(place, top, faces)
		end)
		r:during(1.26, 2.7, function(_, t)
			local part = t / 0.48
			local whole = math.floor(part)
			local k = math.clamp((whole + Fright.ease(math.clamp((part - whole) / 0.62, 0, 1))) / 3, 0, 1)
			hang(place, top + (EYES - top) * k, faces)
		end)
		for i = 0, 2 do
			r:at(1.27 + i * 0.48, function()
				w.say("Grains", place + UP * high, 0.6 + 0.2 * i)
				earth(place, 4, 0.3)
			end)
		end
		local turned = math.huge
		r:during(2.7, 2.7 + WAITS + 1.5, function()
			hang(place, EYES, faces)
			s.stare = math.clamp((r.t - turned) / 0.07, 0, 1)
			s.tilt = 8 * s.stare
		end)
		-- (they look away: it lets them hear that it is there)
		for when, name in { [5.4] = "Grains", [8.2] = "Breath" } do
			r:at(when, function()
				if turned == math.huge and not Fright.sees(w, head, 56) then
					w.say(name, head)
				end
			end)
		end
		-- it hangs still; then it turns its face to them. Who looks away has time: it waits.
		r:when(3.05, 3.05 + WAITS, function()
			return Fright.sees(w, head, 40)
		end, function()
			turned = r.t
			w.say("Neck", head)
			r:at(r.t + (if w.calm then 1 else 0.42), comesNear)
		end, function()
			chapter()
			drawnUp(0, 0.9, place, faces)
		end)
		-- who creeps at it need not wait; who backs into it never meets it
		r:when(0.6, 3.05 + WAITS, function()
			return deepOf(w.eye().Position) + PLACE < SOON
		end, function()
			if Fright.sees(w, place + UP * EYES, 56) then
				if not s.used then
					putUp(place, top, faces)
				end
				comesNear()
			elseif s.used then
				chapter()
				drawnUp(0, 0.4, place, faces)
			else
				gone(place)
			end
		end)
	end

	--======================================================================
	-- the second time: only the hair
	--======================================================================
	local function onlyHair()
		hairComes()
		-- they stand and look at it: it turns, as if what it grows on had turned its head
		r:when(3.4, 12, function()
			return Fright.sees(w, place + UP * (high - 1.8), 40)
		end, function()
			local from = r.t
			w.say("Neck", place + UP * (high + 0.5), 0.8)
			r:during(from, from + 0.09, function(k)
				turn = 80 * hand * k
			end)
		end)
		r:when(1.3, 15, function()
			return deepOf(w.eye().Position) + PLACE < 3.4
		end, function()
			-- drawn up before their eyes; and over the roof somebody breathes
			chapter()
			r:at(0, function()
				w.say("Whoosh", place + UP * high, 0.6, 1.2)
				unlit(0.3)
			end)
			hairGoes(0, 0.24)
			r:at(0.26, function()
				earth(place, 7, 0.7)
			end)
			r:at(0.95, function()
				w.say("BreathIn", place + UP * (high + 0.4), 1.3)
			end)
			peace(2.2)
		end, function()
			chapter()
			hairGoes(0, 1.6)
			r:at(1.2, function()
				w.say("Grains", place + UP * high, 0.7)
				unlit(0.6)
			end)
			peace(scrapes(1.9, -PLACE) + 0.5)
		end)
	end

	--======================================================================
	-- the third time: the hair before them, and the rest behind them
	--======================================================================
	local function behindThem()
		hairComes()
		-- it is drawn up again, quickly
		r:at(2.1, function()
			w.say("Whoosh", place + UP * high, 0.55, 1.25)
			unlit(0.3)
		end)
		hairGoes(2.1, 0.24)
		r:at(2.36, function()
			earth(place, 6, 0.5)
		end)
		-- something scrapes over the roof, from there over their heads to behind them
		local at, eyes = place, EYES
		for i = 1, 3 do
			r:at(2.45 + i * 0.36, function()
				w.say("Scratch", place:Lerp(mouth + into * 6, i / 3) + UP * (high + 1), 0.55 + 0.15 * i, 0.9)
			end)
		end
		local faces = -into
		local comes = false
		r:at(3.75, function()
			-- over the chest, or as far behind them as it must be
			local theirs = deepOf(w.eye().Position)
			at = mouth + into * math.clamp(theirs + 2.7, 5.4, 7.4)
			eyes = math.min(w.eye().Position.Y - floor - 0.1, roofAt(deepOf(at)) - 0.9)
			earth(at, 8, 0.5)
			w.say("Crumbs", at + UP * 5)
		end)
		r:when(3.8, 9, function()
			-- (not while they look there)
			return Fright.unseen(w, at + UP * 4, 62) and ((w.eye().Position - at) * LEVEL).Magnitude > 2.2
		end, function()
			comes = true
			hair = newHair(w.random, w.shades.folder())
			putUp(at, high + 0.7, faces)
			local from = r.t
			r:during(from, from + 14, function(_, t)
				hang(at, eyes + (high + 0.7 - eyes) * (1 - Fright.ease(math.min(1, t / 0.5))), faces)
			end)
			r:at(from + 0.75, function()
				w.say("Neck", at + UP * eyes, 1.2)
			end)
		end)
		-- (nothing was seen of it: it goes the way it came)
		local function goes()
			chapter()
			if s.used then
				w.shades.away(s)
			end
			shorn()
			r:at(0, function()
				unlit(0.3)
			end)
			r:at(0.5, function()
				w.say("BreathIn", w.eye().Position + into * 2, 1.2)
			end)
			peace(scrapes(1.1, 2) + 0.4)
		end
		-- they turn round
		r:when(3.9, 14, function()
			return comes and Fright.sees(w, head, 34)
		end, function()
			local start = head
			chapter()
			local shown = eyes
			if w.calm then
				r:during(0, 1.6, function()
					hang(at, shown, Sense.level(w.eye().Position - at))
				end)
				r:at(0.5, function()
					w.dark.dim(0.25, 0.8, 1.2, 0.8)
					w.say("CrySoft", start, 0.8)
				end)
				r:at(1.35, function()
					gone(at)
				end)
				return
			end
			-- it is there, for as long as it takes to know it; then it swings to them
			r:at(0, function()
				shine(head + UP * 0.75, 3.4, 1.5)
			end)
			r:during(0, 0.55, function(_, t)
				local eye = w.eye().Position
				local k = math.clamp((t - 0.16) / 0.14, 0, 1)
				local toward = (eye - at) * LEVEL
				local nearer = at + toward.Unit * math.max(0, toward.Magnitude - 1.35) * k * k
				reaches(nearer, shown, t - 0.1, t > 0.3)
			end)
			r:at(0.16, function()
				w.say("Cry", start, 1.1)
			end)
			r:at(0.3, function()
				w.say("Blow", start)
				Fright.strike(w, 3, 1.5 * hand, 1)
			end)
			r:at(0.55, function()
				w.dark.dim(0, 0.4, 0.6, 0.04)
				candle(0, 1, 1.4, 0.04)
				unlit(0.03)
			end)
			r:at(0.62, function()
				gone(at)
			end)
		end, goes)
		-- or they go
		r:when(2.4, 14, function()
			return deepOf(w.eye().Position) + PLACE < 3.4
		end, goes)
	end

	r:when(0, 14, function()
		return Fright.sees(w, place + UP * EYES, 40)
	end, if which == 0 then headFirst elseif which == 1 then onlyHair else behindThem, function()
		r:ends(r.t)
	end)
	return r
end

-- They are in one of the small rooms: nothing else that is big is to come just now.
function HeadInHole.waits(w: Fright.World): boolean
	return Rooms.waits(w)
end

return HeadInHole :: Fright.Module
