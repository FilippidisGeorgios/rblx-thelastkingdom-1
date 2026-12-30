--!strict
--[[
	Frights.FortySecond (2026-12-30)
	THE FORTY-SECOND. "The dead sit up when I call them. 41 so far", says the physician's page. In his room two lie on their stands,
	wrapped from head to foot, stiff as boards. They have no face. They have weight: the wood speaks under them, their heels are
	dragged, they sway before they stand still, and what leans too far falls.

	THE FIRST TIME: IT GETS UP. They stand before one of them and look at it.
	    0.00     the linen over its breast lifts, and sinks. Once
	    1.70     its head comes up, by a hand, and hangs there. Wood creaks
	    2.40     it gets up, all in one piece, as if somebody pulled it up by the head: slowly, then faster, its heels dragged over the
	             slats, until it stands on that end of its stand which is nearest to them, as high as the picture
	    +0.70    it has swayed, and is still. It leans over to them; and wherever they go, it leans after them
	    +2.20    it falls on them. An arm's length from their eyes the flame is blown out: a blow
	    +0.50    there is nothing before them. It lies where it lay, and the linen sinks: a breath goes out
	  Whoever turns his back on it and runs hears it strike the ground right behind him. There it lies on its face, a step from his
	  heels and a long way from its stand, until he looks away again.

	THE SECOND TIME: THE OTHER ONE. The one they look at breathes. Its head comes up, it hangs there; and it sinks back. Nothing. But
	    behind them, all this time, the other one has got up. Wood creaks under it, and something breathes above their neck. It leans
	    over them, and waits until they turn round; and falls.

	THE THIRD TIME: IT IS NOT THERE. They come into the room, and one stand is empty. By the south wall two coffins lean, one of them was
	    empty always. Wood knocks. They come near: it leans out, as slowly as a tree, and falls out before their feet, full length.
	    It lies there. The linen lifts over its back.

	THE FOURTH TIME: ALL AT ONCE. It draws in its breath, and does not let it go. Every sound is gone. Then it stands before them,
	    from one blink to the next, and rocks with its own weight: toward them, so far that it must fall; and back, and all its length
	    down on its stand like a dropped plank.

	Whoever leaves the room in the meantime leaves it behind: it lies there as ever. With less motion the flame is not blown out and the
	picture is not thrown: it falls beside them.

	Location: ReplicatedStorage.Shared.Fear.Frights.FortySecond
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local FortySecond = {}

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local NEAR, FAR = 2.6, 9.6 -- studs from its middle: so near they look at it
local BEFORE = 5.2 -- so far from them it wants to stand: when it falls its head comes down before their eyes
local LEANS, TOO_FAR = math.rad(14), math.rad(27) -- so far it leans over to them; and so far it still does not fall
local ARM = 1.5 -- studs: nearer it does not come to their eyes, there the light goes
local QUARTER = math.pi / 2
-- how the linen is turned when it stands: its head (its -X end) up, its face (its +Y side) before it
local UPRIGHT = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(0, 0, -1))

--==========================================================================
-- THE PLACE
--==========================================================================
-- One that lies wrapped on a stand: how it lies, how large it is, and whither its feet point.
type Bed = { linen: BasePart, lies: CFrame, size: Vector3, middle: Vector3, feet: Vector3 }
-- The coffin that nobody lies in, and how a wrapped one stands in it.
type Box = { wood: BasePart, stands: CFrame }

local beds: { Bed } = {}
local box: Box? = nil
local asked = -math.huge

-- The place is looked through once; again only when what was found is no longer there (it has not come yet, or has gone from memory).
local function theBeds(w: Fright.World): { Bed }
	local whole = #beds > 0
	for _, b in beds do
		whole = whole and b.linen.Parent ~= nil
	end
	local now = w.now()
	if whole or (#beds == 0 and now >= asked and now - asked < 3) then
		return beds
	end
	asked = now
	table.clear(beds)
	box = nil
	local halls = w.find("Halls")
	if not halls then
		return beds
	end
	local wood: { BasePart }, linen: { BasePart } = {}, {}
	for _, p in halls:GetChildren() do
		if p:IsA("BasePart") then
			if p.Name == "Coffin_Wood" then
				table.insert(wood, p)
			elseif p.Name == "Shroud_Linen" and p.Size.X > 5 then
				table.insert(linen, p)
				if p.CFrame.UpVector.Y > 0.95 then
					table.insert(beds, { linen = p, lies = p.CFrame, size = p.Size, middle = p.Position, feet = Sense.level(p.CFrame.RightVector) })
				end
			end
		end
	end
	-- of two coffins that lean on one wall: he who stands in the one shows how the other one would hold him
	local first = beds[1]
	for _, c in wood do
		local held: BasePart? = nil
		for _, l in linen do
			if (l.Position - c.Position).Magnitude < 1.5 then
				held = l
			end
		end
		if first and not held and ((c.Position - first.middle) * FLAT).Magnitude < 26 then
			for _, other in wood do
				for _, l in linen do
					if other ~= c and (other.Position - c.Position).Magnitude < 8 and (l.Position - other.Position).Magnitude < 1.5 then
						box = { wood = c, stands = c.CFrame * other.CFrame:ToObjectSpace(l.CFrame) }
					end
				end
			end
		end
	end
	return beds
end

local watched: Bed? = nil
local since, before = 0, -math.huge

function FortySecond.spot(w: Fright.World): any?
	local all = theBeds(w)
	if #all == 0 then
		return nil
	end
	local eye, now, speed = w.eye(), w.now(), w.speed()
	-- the third time: they are on their way into the room, and as yet all in it is dark
	local empty = box
	if empty and w.seen % 4 == 2 and speed > 3 then
		local to = empty.wood.Position + Vector3.new(0, 1, 0) - eye.Position
		local bed = all[1]
		for _, b in all do
			if (b.middle - empty.wood.Position).Magnitude < (bed.middle - empty.wood.Position).Magnitude then
				bed = b
			end
		end
		if to.Magnitude > 15 and to.Magnitude < 36 and (bed.middle - eye.Position).Magnitude > 13 and eye.LookVector:Dot(to.Unit) > 0.5 then
			local hit = w.cast(eye.Position, to)
			if not hit or hit.far > to.Magnitude - 2.5 then
				return { key = "coffin", bed = bed }
			end
		end
	end
	-- else: they stand before one of them and look at it
	local one: Bed? = nil
	if speed < 5 then
		local best = math.cos(math.rad(40))
		for _, b in all do
			local to = b.middle + Vector3.new(0, 1.3, 0) - eye.Position
			local far = (to * FLAT).Magnitude
			local dot = eye.LookVector:Dot(to.Unit)
			if far > NEAR and far < FAR and dot > best and Fright.sees(w, b.middle + Vector3.new(0, 1.3, 0), 41) then
				one, best = b, dot
			end
		end
	end
	if one ~= watched or now < before or now - before > 1 then
		watched, since = one, now
	end
	before = now
	return if one and now - since >= 0.6 then { key = "linen", bed = one } else nil
end

--==========================================================================
-- WHAT
--==========================================================================
-- One of them, as it is just now. As long as it has not got up: `up`, the angle from lying to standing, and `goes`, how fast that grows.
-- Then: `at`, where its soles are, and `lean`, how far it leans and whither (radians, on the level).
type Board = {
	bed: Bed,
	long: number, -- half its length
	thick: number, -- half its thickness
	up: number,
	goes: number,
	draw: number, -- how far its heels are drawn along the stand until it stands
	slat: number,
	stands: boolean,
	at: Vector3,
	face: Vector3,
	lean: Vector3,
	sways: Vector3, -- how fast the lean changes
	swell: number, -- its breath: how much thicker the linen is
	floor: CFrame?, -- it lies on the ground, so
}

function FortySecond.begin(w: Fright.World, spot: any?): Reel.Reel?
	local all = theBeds(w)
	if #all == 0 then
		return nil
	end
	local turn = w.seen % 4
	local empty = box
	local fromCoffin = empty ~= nil and (if spot then spot.key == "coffin" else turn == 2)
	-- the one they look at (for the coffin: the one that lies nearest to it)
	local mine: Bed? = if spot then spot.bed else nil
	if not mine or not mine.linen.Parent then
		mine = nil
		local eye = w.eye()
		local least = if fromCoffin then 40 else 12
		for _, b in all do
			local to = (b.middle - (if fromCoffin and empty then empty.wood.Position else eye.Position)) * FLAT
			local far = to.Magnitude
			if not fromCoffin and far < 12 and far > 0.1 then
				far *= 1 - 0.6 * eye.LookVector:Dot(to / far)
			end
			if far < least then
				mine, least = b, far
			end
		end
	end
	if not mine then
		return nil
	end
	local bed: Bed = mine

	local r = Reel.new()
	local moved: { Bed } = {}
	local hushed = false
	r:always(function()
		for _, b in moved do
			b.linen.CFrame, b.linen.Size = b.lies, b.size
		end
		if hushed then
			w.hush(false)
		end
	end)
	local function hush(on: boolean)
		if on ~= hushed then
			hushed = on
			w.hush(on)
		end
	end

	local function board(b: Bed): Board
		if not table.find(moved, b) then
			table.insert(moved, b)
		end
		return {
			bed = b,
			long = b.size.X / 2,
			thick = b.size.Y / 2,
			up = 0,
			goes = 0,
			draw = 0,
			slat = 0,
			stands = false,
			at = b.middle,
			face = b.feet,
			lean = Vector3.zero,
			sways = Vector3.zero,
			swell = 0,
			floor = nil,
		}
	end
	local function put(k: Board)
		local b, long, thick = k.bed, k.long, k.thick
		b.linen.Size = Vector3.new(b.size.X, b.size.Y * (1 + k.swell), b.size.Z * (1 + k.swell * 0.3))
		if k.floor then
			b.linen.CFrame = k.floor + Vector3.new(0, thick * k.swell, 0)
			return
		end
		if not k.stands then
			-- its head goes up, and its heels are drawn along the stand to the place under it
			local heels = b.lies * CFrame.new(long, -thick, 0) - b.feet * (k.draw * (1 - math.cos(k.up)))
			b.linen.CFrame = heels * CFrame.Angles(0, 0, -k.up) * CFrame.new(-long, thick * (1 + k.swell), 0)
			return
		end
		local whole = CFrame.lookAt(Vector3.zero, k.face) * CFrame.new(0, long, 0) * UPRIGHT
		local tip = k.lean.Magnitude
		if tip > 1e-3 then
			-- (it goes over the edge of its soles)
			local way = k.lean / tip
			local edge = k.at + way * thick
			b.linen.CFrame = CFrame.new(edge) * CFrame.fromAxisAngle(UP:Cross(way), tip) * CFrame.new(-way * thick) * whole
		else
			b.linen.CFrame = CFrame.new(k.at) * whole
		end
	end
	local function headOf(k: Board): Vector3
		return (k.bed.linen.CFrame * CFrame.new(-k.long, 0, 0)).Position
	end
	-- How near its length is to their eyes.
	local function reach(k: Board): number
		local a, b = headOf(k), (k.bed.linen.CFrame * CFrame.new(k.long, 0, 0)).Position
		local eye, along = w.eye().Position, b - a
		return (a + along * math.clamp((eye - a):Dot(along) / along:Dot(along), 0, 1) - eye).Magnitude
	end
	-- Do they look at it (at its breast; or just over it, when it lies)?
	local function looks(k: Board, half: number): boolean
		local cf = k.bed.linen.CFrame
		local lies = k.floor ~= nil or (if k.stands then k.lean.Magnitude > 1 else k.up < 0.5)
		return Fright.sees(w, (cf * CFrame.new(-k.long * 0.4, 0, 0)).Position + Vector3.new(0, if lies then 1.3 else 0, 0), half)
	end
	local function toThem(k: Board): Vector3
		return Sense.level(w.eye().Position - k.at)
	end
	local function solesOf(k: Board): Vector3
		return (k.bed.lies * CFrame.new(k.long, -k.thick, 0)).Position + k.bed.feet * (k.thick - k.draw)
	end
	-- Where on its stand it comes to stand: so far from them that it would fall before their eyes, and its heels not dragged for nothing.
	local function wants(k: Board): number
		local best, least = 0, math.huge
		for i = 0, 10 do
			local d = i / 10 * (2 * k.long - k.thick)
			k.draw = d
			local far = ((solesOf(k) - w.eye().Position) * FLAT).Magnitude
			local much = math.abs(far - BEFORE) * (if far < BEFORE then 1.6 else 1) + d * 0.08
			if much < least then
				best, least = d, much
			end
		end
		return best
	end

	-- A little more upright than before; true: now it stands.
	local function gets(k: Board, dt: number, quick: boolean, still: boolean?): boolean
		local want = if quick then 9 elseif k.up < 0.16 then 0.34 elseif k.up < 1.15 then 1.75 else 0.95
		k.goes += math.clamp(want - k.goes, -9 * dt, (if quick then 80 else 3) * dt)
		k.up += k.goes * dt
		local slat = math.floor(k.draw * (1 - math.cos(math.min(k.up, QUARTER))) / 0.62)
		if slat ~= k.slat then
			-- (its heels go over the slats)
			k.slat = slat
			if not still then
				w.say("Tick", k.bed.linen, 1.6, 0.8)
			end
		end
		if k.up < QUARTER then
			return false
		end
		k.up, k.stands, k.at = QUARTER, true, solesOf(k)
		k.face, k.lean = k.bed.feet, Vector3.zero
		k.sways = k.bed.feet * math.min(k.goes, 1.3)
		k.goes = 0
		return true
	end
	-- It stands, and leans as far as `lean`: with its own weight, so it goes too far, and comes back, and is still at last.
	local function sway(k: Board, dt: number, lean: Vector3)
		k.sways += ((lean - k.lean) * 30 - k.sways * 3) * dt
		k.lean += k.sways * dt
	end
	-- It turns on its heels until its face, or its back, is to them.
	local function turns(k: Board, dt: number)
		local to = toThem(k)
		local side = k.face:Cross(to).Y * (if k.face:Dot(to) < 0 then -1 else 1)
		if math.abs(side) > 0.02 then
			k.face = Sense.level(CFrame.Angles(0, math.clamp(side * 3, -1.6, 1.6) * dt, 0):VectorToWorldSpace(k.face))
		end
	end

	--======================================================================
	-- IT LIES AS EVER
	--======================================================================
	local function lay(k: Board)
		k.up, k.goes, k.draw, k.stands, k.swell, k.floor = 0, 0, 0, false, 0, nil
		k.lean, k.sways = Vector3.zero, Vector3.zero
		put(k)
	end
	-- (and a breath goes out of the linen)
	local function asEver(k: Board, after: number)
		r:cut()
		lay(k)
		k.swell = 0.14
		put(k)
		r:at(after, function()
			hush(false)
			w.say("Breath", k.bed.linen, 1.2, 0.8)
		end)
		r:during(after, after + 1.2, function(p)
			k.swell = 0.14 * (1 - Fright.ease(p))
			put(k)
		end)
		r:ends(after + 1.4)
	end
	-- They have gone, or do not look any more: it lies there again, and wood says so.
	local function lets(k: Board, others: Board?)
		r:cut()
		r:when(0, 6, function()
			local far = ((k.bed.middle - w.eye().Position) * FLAT).Magnitude
			return far > 13 or (not looks(k, 60) and Fright.unseen(w, k.bed.middle + Vector3.new(0, 1.3, 0), 60))
		end, function()
			lay(k)
			if others then
				lay(others)
			end
			w.say("KnockWood", k.bed.middle, 0.8, 0.7)
			r:cut()
			r:ends(0.6)
		end, function()
			w.dark.dim(0, 0.35, 0.6, 0.12)
			r:at(if w.calm then 6.7 else 6.2, function()
				asEver(k, 1)
			end)
		end)
	end

	--======================================================================
	-- IT FALLS
	--======================================================================
	-- On them: the light goes before it is there.
	local function strikes(k: Board)
		r:cut()
		local there = headOf(k)
		r:at(0, function()
			w.dark.dim(0, 0.36, 0.45, 0.03)
			w.say("Blow", there, 1.2)
			Fright.strike(w, -2.6, 0.9, 1)
			if not w.calm then
				w.kick(Sense.level(w.eye().Position - there) * 0.12, 0.3)
			end
		end)
		r:at(0.1, function()
			lay(k)
			w.say("BodyDown", w.feet() + Sense.level(there - w.feet()) * 2, 1.1)
			asEver(k, 1.5)
		end)
	end
	-- They have turned their back on it: a step behind their heels, its head to them, if the ground is free there.
	local function atTheirHeels(k: Board): CFrame?
		local feet = w.feet()
		local back = Sense.level(-w.eye().LookVector)
		local near = feet + back * 2.5
		local side = if w.random:NextNumber() < 0.5 then -1 else 1
		-- (a little across the way: so its whole length is seen)
		for _, askew in { 32 * side, -32 * side, 0 } do
			local way = Fright.turned(back, askew)
			local far = near + way * (2 * k.long)
			local a, b = w.ground(near + UP), w.ground(far + UP)
			if a and b and math.abs(a - b) < 1.2 and math.abs(a - feet.Y) < 1 and not w.cast(feet + UP, back * 2.5) and not w.cast(near + UP, way * (2 * k.long + 0.5)) then
				local head, heels = near * FLAT + UP * (a + k.thick), far * FLAT + UP * (b + k.thick)
				local x = (heels - head).Unit
				local z = x:Cross(UP).Unit
				return CFrame.fromMatrix((head + heels) / 2, x, x:Cross(z), z)
			end
		end
		return nil
	end
	-- Beside them, or before them, or behind them: full length on the ground, or on its own stand.
	local function crashes(k: Board, way: Vector3, rest: number)
		r:cut()
		if not looks(k, 62) and Fright.unseen(w, k.bed.middle + Vector3.new(0, 1.3, 0), 62) then
			k.floor = atTheirHeels(k)
			put(k)
		end
		local from = headOf(k)
		r:at(0, function()
			w.say("BodyDown", k.bed.linen, 1.35)
			w.say("KnockWood", k.at, 0.8, 0.7)
			w.shades.crumbs(from + Vector3.new(0, 0.4, 0), 14)
			if (from - w.eye().Position).Magnitude < 13 then
				Fright.strike(w, if k.floor then 1.7 else -1.7, 0.6, 0.9)
			end
		end)
		-- (it springs up by a finger's breadth, and lies)
		r:during(0, 0.24, function(p)
			k.lean = way * (rest - 0.04 * math.sin(p * math.pi))
			put(k)
		end)
		local seen, away, breath = 0, 0, -1
		r:during(0.24, 7.6, function(_, _, dt)
			if looks(k, 52) then
				seen += dt
				away = 0
			elseif Fright.unseen(w, k.bed.middle + Vector3.new(0, 1.3, 0), 60) then
				away += dt
			end
			if seen > 1 and breath < 0 then
				breath = 0
				w.say("BreathIn", k.bed.linen, 1.4)
			end
			if breath >= 0 and breath < 1.6 then
				breath += dt
				k.swell = 0.16 * math.sin(math.clamp(breath / 1.6, 0, 1) * math.pi)
				put(k)
			end
		end)
		local function gone()
			w.say("KnockWood", k.bed.middle, 0.7, 0.7)
			asEver(k, 1)
		end
		r:when(0.4, 6.5, function()
			return (seen > 0.3 and away > 0.35) or away > 5
		end, gone, function()
			-- (they stand there and look at it: the light goes, and it with it)
			w.dark.dim(0, 0.35, 0.6, 0.12)
			r:at(if w.calm then 7.2 else 6.7, gone)
		end)
	end
	-- How far over it can go that way: until it lies on the ground, or against what stands there. (Its own stand is closed in by a box
	-- that nobody sees, as high as one who lies on it: he is not on it now.)
	local function restOf(k: Board, way: Vector3): number
		local rest = QUARTER + 0.6
		for i = 1, 5 do
			local far = 2 * k.long * i / 5
			local at = k.at + way * (k.thick + far)
			local there = w.ground(at + UP * 1.2) or k.at.Y
			local own = k.bed.lies:PointToObjectSpace(at)
			if math.abs(own.X) < 3.7 and math.abs(own.Z) < 1.3 then
				there = math.min(there, k.bed.middle.Y - k.thick)
			end
			rest = math.min(rest, QUARTER + math.asin(math.clamp((k.at.Y - there) / far, -0.8, 0.6)))
		end
		return rest
	end
	local function falls(k: Board, to: Vector3?)
		r:cut()
		local way = to or toThem(k)
		local far = ((w.eye().Position - k.at) * FLAT).Magnitude
		if w.calm and far < 9 then
			-- (beside them)
			way = Fright.turned(way, math.deg(math.asin(math.clamp(2.7 / math.max(far, 0.1), 0, 1))) * (if w.random:NextNumber() < 0.5 then -1 else 1))
		end
		local rest = restOf(k, way)
		local tip, speed = math.max(0.05, k.lean:Dot(way)), math.max(0.1, k.sways:Dot(way))
		local air = false
		r:during(0, 4, function(_, _, dt)
			speed += 21 * math.sin(math.min(tip, QUARTER)) * dt
			tip = math.min(tip + speed * dt, rest)
			-- (what it leaned aside it takes along)
			local aside = k.lean - way * k.lean:Dot(way)
			k.lean = way * tip + aside * math.max(0, 1 - 7 * dt)
			put(k)
			if not air and tip > 0.55 then
				air = true
				w.say("Whoosh", k.bed.linen, 1.4)
			end
			if not w.calm and reach(k) < ARM then
				strikes(k)
			elseif tip >= rest then
				crashes(k, way, rest)
			end
		end)
	end
	-- Back on its stand, the way it came, like a plank.
	local function fallsBack(k: Board)
		r:cut()
		local tip = k.lean
		local down = 0
		r:during(0, 4, function(_, t, dt)
			if t < 0.16 then
				-- (upright once more, for as long as a breath is held)
				k.lean = tip * (1 - Fright.ease(t / 0.16))
				put(k)
				return
			end
			k.stands = false
			down += (3 + 19 * math.cos(k.up)) * dt
			k.up = math.max(0, k.up - down * dt)
			put(k)
			if k.up <= 0 then
				w.say("BodyDown", k.bed.linen, 1.3)
				w.say("KnockWood", k.bed.linen, 1.1, 0.8)
				-- (dust, down through the slats)
				w.shades.crumbs(k.bed.middle - Vector3.new(0, 1.2, 0), 14)
				Fright.strike(w, 1.5, -0.5, 0.8)
				asEver(k, 1.6)
				r:during(0, 0.2, function(p)
					k.up = 0.03 * math.sin(p * math.pi)
					put(k)
				end)
			end
		end)
	end

	--======================================================================
	-- IT STANDS, and leans over to them; and then too far
	--======================================================================
	local function stands(k: Board)
		r:cut()
		local over, held, away = 0, 0, 0
		local askew = math.rad(6) * (if w.random:NextNumber() < 0.5 then -1 else 1) -- (and a little to one side, as one who listens)
		local creak: any = nil
		r:at(0, function()
			w.say("KnockDull", k.at, 1.1)
		end)
		r:at(0.75, function()
			creak = w.say("Creak", k.at, 1.1, 0.62)
			-- (and the flame grows small before it)
			w.dark.dim(0.55, 2.2, 0.8, 1.6)
		end)
		r:during(0, 12, function(_, t, dt)
			if t > 0.75 then
				over = math.min(1, over + dt / 1)
			end
			if over >= 1 then
				held += dt
			end
			turns(k, dt)
			-- it leans over to them; and when it has hung there, farther than anything can lean
			local to = toThem(k)
			sway(k, dt, to * (LEANS * Fright.ease(over) + (TOO_FAR - LEANS) * Fright.ease(math.clamp((held - 0.35) / 0.9, 0, 1))) + UP:Cross(to) * askew * Fright.ease(over))
			put(k)
			away = if looks(k, 58) then 0 else away + dt
			local far = ((w.eye().Position - k.at) * FLAT).Magnitude
			if far > 15 then
				lets(k)
			elseif held > 1.45 or away > 0.25 or reach(k) < 2.4 then
				if creak then
					creak.stop(0.1)
				end
				if away > 0 then
					w.dark.lift(0.4)
				end
				falls(k)
			end
		end)
	end
	local function rises(k: Board)
		r:cut()
		k.draw = wants(k)
		r:at(0, function()
			w.say("Creak", k.bed.linen, 1.2, 0.8)
		end)
		r:during(0, 6, function(_, _, dt)
			local up = gets(k, dt, false)
			put(k)
			if up then
				stands(k)
			end
		end)
	end
	-- Its breath: the linen lifts and sinks. (How long one takes.)
	local BREATH = 1.5
	local function breathes(k: Board, till: number)
		r:at(0, function()
			hush(true)
			w.say("BreathIn", k.bed.linen, 1.4)
		end)
		r:during(0, till, function(p)
			k.swell = 0.14 * math.sin(p * math.pi)
			put(k)
		end)
	end
	-- Its head comes up, by a hand, and hangs there.
	local LIFT = 0.13
	local function lifts(k: Board, at: number)
		r:at(at, function()
			w.say("Creak", k.bed.linen, 0.8, 1.05).stop(0.7)
		end)
		r:during(at, at + 0.32, function(p)
			k.up = LIFT * Fright.ease(p)
			put(k)
		end)
		r:during(at + 0.32, at + 0.65, function(p)
			k.up = LIFT * (1 - 0.25 * Fright.ease(p))
			put(k)
		end)
	end

	local function theFirst(k: Board)
		breathes(k, BREATH)
		lifts(k, BREATH + 0.2)
		-- (it gets up only before their eyes)
		r:when(BREATH + 0.9, BREATH + 6, function()
			return looks(k, 50)
		end, function()
			rises(k)
		end, function()
			lets(k)
		end)
	end

	local function theOther(k: Board, two: Board)
		breathes(k, BREATH)
		lifts(k, BREATH + 0.2)
		local sunk = BREATH + 1.1
		r:during(sunk, sunk + 0.35, function(p)
			k.up = LIFT * 0.75 * (1 - p * p)
			put(k)
		end)
		r:at(sunk + 0.35, function()
			w.say("KnockWood", k.bed.linen, 0.5, 0.8)
		end)
		-- and all this time, behind them:
		two.draw = wants(two)
		local over, breath = 0, false
		local stood = -1
		r:during(1.1, 21, function(_, t, dt)
			if not two.stands then
				gets(two, dt, false, true)
				if two.stands then
					stood = t
				end
			else
				if t > stood + 0.6 then
					over = math.min(1, over + dt / 1.2)
				end
				turns(two, dt)
				sway(two, dt, toThem(two) * LEANS * 1.15 * Fright.ease(over))
			end
			put(two)
			if stood > 0 and t > stood + 0.7 and t - dt <= stood + 0.7 then
				w.say("Creak", two.at, 1, 0.7)
			elseif stood > 0 and t > stood + 2.4 and not breath then
				-- (over them, at the back of their neck)
				breath = true
				w.say("Breath", headOf(two), 1.4)
			end
			local far = ((w.eye().Position - two.at) * FLAT).Magnitude
			if far > 15 then
				lets(two, k)
			elseif looks(two, 50) then
				-- they have turned round
				lay(k)
				if not two.stands then
					rises(two)
					return
				end
				r:cut()
				r:at(0, function()
					w.say("BlowSoft", two.at, 1.1)
					w.rumble(0.8)
					if not w.calm then
						w.jolt(1.6, 0.5)
					end
				end)
				r:during(0, 0.34, function(_, _, d)
					sway(two, d, toThem(two) * LEANS * 1.15)
					put(two)
				end)
				r:at(0.34, function()
					falls(two)
				end)
			elseif t > 14 or (two.stands and reach(two) < 2.4) then
				lay(k)
				falls(two)
			end
		end)
	end

	-- It stands in the coffin that was empty; its own stand is bare.
	local function theCoffin(k: Board, from: Box)
		local cf = from.stands
		local upward = -cf.RightVector
		local open = Sense.level(cf.UpVector)
		k.stands, k.up, k.face = true, QUARTER, open
		k.at = (cf * CFrame.new(k.long, 0, 0)).Position
		local from0 = math.atan2(upward:Dot(open), upward.Y) -- (as the coffin leans)
		k.lean = open * from0
		local before = from.wood.Position + from.wood.CFrame.UpVector * 1.4 + Vector3.new(0, 1.4, 0) -- (before its opening: the wood hides him)
		put(k)
		local knocked, near = false, 0
		r:during(0, 23, function(_, _, dt)
			local eye = w.eye().Position
			if not knocked and ((k.bed.middle - eye) * FLAT).Magnitude < 9 then
				-- (they stand before the bare stand)
				knocked = true
				w.say("KnockWood", from.wood, 0.9, 0.8)
			end
			local far = ((k.at - eye) * FLAT).Magnitude
			-- (they come near; or stand farther off and look at it, for longer)
			near = if far < 10.5 and Fright.sees(w, before, 46) then near + (if far < 7.8 then dt else dt * 0.22) else 0
		end)
		r:when(0.2, 22, function()
			return near > 0.35
		end, function()
			r:cut()
			r:at(0, function()
				hush(true)
				w.say("Creak", from.wood, 1.2, 0.62)
			end)
			local over = 0
			r:during(0, 4, function(_, t, dt)
				-- it comes away from the wood, stands for a moment, and goes over
				over = Fright.ease(math.min(1, t / 1.15))
				k.lean = open * (from0 + (math.max(from0 + math.rad(7), math.rad(4)) - from0) * over)
				k.sways = open * 0.1
				put(k)
				if t >= 1.3 then
					-- (it can only fall forward)
					local to = toThem(k)
					if to:Dot(open) < 0.83 then
						to = Fright.turned(open, 34 * (if open:Cross(to).Y > 0 then -1 else 1))
					end
					falls(k, to)
				end
			end)
		end, function()
			lets(k)
		end)
	end

	local function theFourth(k: Board)
		r:at(0, function()
			hush(true)
			w.say("BreathIn", k.bed.linen, 1.4)
		end)
		r:during(0, 1.1, function(p)
			k.swell = 0.17 * Fright.ease(p)
			put(k)
		end)
		r:when(2.3, 7, function()
			return looks(k, 46)
		end, function()
			r:cut()
			k.draw = wants(k)
			r:at(0, function()
				w.say("KnockWood", k.bed.linen, 1.2, 0.8)
				w.say("Whoosh", k.bed.linen, 1.6)
			end)
			local stood = -1
			r:during(0, 6, function(_, t, dt)
				if not k.stands then
					if gets(k, dt, true, true) then
						stood = t
						k.sways = toThem(k) * 3
						w.say("BlowSoft", k.at, 1.2)
						Fright.strike(w, 2, -0.7, 1)
					end
				else
					k.swell = math.max(0, k.swell - 0.2 * dt)
					turns(k, dt)
					sway(k, dt, Vector3.zero)
				end
				put(k)
				if stood >= 0 and t > stood + 1.15 then
					fallsBack(k)
				end
			end)
		end, function()
			lets(k)
		end)
	end

	if fromCoffin and empty then
		theCoffin(board(bed), empty)
		return r
	end
	if turn == 1 then
		-- is the other one behind them, and near enough?
		for _, b in all do
			if b ~= bed and Fright.unseen(w, b.middle + Vector3.new(0, 1.3, 0), 62) then
				local two = board(b)
				two.draw = wants(two)
				if ((solesOf(two) - w.eye().Position) * FLAT).Magnitude < 8.5 then
					theOther(board(bed), two)
					return r
				end
			end
		end
	end
	if turn == 0 then
		theFirst(board(bed))
	else
		theFourth(board(bed))
	end
	return r
end

return FortySecond :: Fright.Module
