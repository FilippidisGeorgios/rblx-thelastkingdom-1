--!strict
--[[
	Frights.PutDown (2026-12-30)
	THEY PUT THEM DOWN HERE. "No ground left for them. We put them down here instead", says the gravedigger's page. The stair goes down
	round an open well, two and a half times about; and somewhere high above, on the first way down, a rope begins to run over wood.
	What goes by in the well is a man wrapped in linen, as they were buried here. He has no face. He has weight.

	THE FIRST TIME: ONE FALLS PAST YOU.
	    0.00     every sound of the place is gone; far above a rope runs over wood
	    1.20     it stops
	    1.70     it snaps, as soon as they look into the well (to somebody who does not it creaks once more, nearer)
	    2.20     out of the dark above, head first, turning slowly, as long as the picture is high: half a second in the light; the rope
	             after it. The flame is drawn down behind it
	    +1.2     far below it strikes the ground
	    +3.0     down there something is dragged away, and stops

	THE SECOND TIME: IT COMES DOWN THE STAIR. The rope, the snap; and they wait for it to fall past.
	    2.30     it strikes the steps behind them, above them. Dust on their light
	    3.00     it begins to slide: head first, from step to step, slowly and then faster and faster, nearer and nearer behind them
	    +1.7     whoever does not look round is overtaken: it goes by, two studs from them, and on down the stair before them, round the
	             bend, its rope after it; and far below it strikes the ground
	             whoever does sees it come, and it stops before their feet. It lies there. The linen lifts over its breast. Then the rope
	             at its feet grows tight, and somebody up there pulls it back

	THE THIRD TIME: IT GOES DOWN AS YOU DO. It lies in two slings, as they let them down, behind the thin pillar where nobody sees it.
	They come round, and there it hangs, level with their eyes. They go on; they come round again: level with their eyes. They stop: it
	stops. To whoever looks at it there it draws a breath; and the sling at its head snaps.

	THE FOURTH TIME: IT IS PULLED UP. Two ropes run down into the dark. Somebody up there hauls it out of the well, by jerks, past them. It
	is still. The rope snaps, and it comes past once more, the quick way.

	THE FOOT, after each of them. There lies nothing. But in the coffin on the left, on the way out of the room, stands a wrapped one, the
	rope still at its feet. They are past it, and wood knocks behind them: it is empty, and the rope lies there. (After the ones who
	were pulled up it is the other coffin, the full one, that is empty.)

	Whoever leaves the stair in the meantime has heard it only. With less motion the picture is not kicked.

	Location: ReplicatedStorage.Shared.Fear.Frights.PutDown
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local PutDown = {}

local HIGH, LOW = 55, 38 -- studs over the foot of the well: between these it begins
local WIDE = 15 -- studs from the axis: farther out nobody is on the stair
local HALF = 2.85 -- half a wrapped man; his head is the linen's -X end
local KNOCK = 0.262 -- from one step to the next (radians round the axis)
local AWAY = CFrame.new(0, -330, 0)
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi

--==========================================================================
-- THE PLACE
--==========================================================================
type Well = { axis: Vector3, foot: number, inner: number, ring: number }

local core: BasePart? = nil
local function theCore(w: Fright.World): BasePart?
	if not (core and core.Parent) then
		local p = w.find("Stairs.Down.Core")
		core = if p and p:IsA("BasePart") then p else nil
	end
	return core
end

local function theWell(w: Fright.World): Well?
	local pillar = theCore(w)
	if not pillar then
		return nil
	end
	local wall = w.find("Stairs.Down.WellWall")
	local inner = pillar.Size.Y / 2
	local outer = if wall and wall:IsA("BasePart") then wall.Size.Y / 2 else 6.4
	return { axis = pillar.Position * FLAT, foot = pillar.Position.Y - pillar.Size.X / 2, inner = inner, ring = math.max(inner + 1.6, outer - 1.4) }
end

-- The two coffins on the way into the room at the foot: the one with a wrapped man in it, and the one without.
type Coffins = { empty: BasePart?, full: BasePart?, linen: BasePart }
local function theCoffins(w: Fright.World, well: Well): Coffins?
	local halls = w.find("Halls")
	if not halls then
		return nil
	end
	local wood: { BasePart }, linen: { BasePart } = {}, {}
	for _, p in halls:GetChildren() do
		if p:IsA("BasePart") and ((p.Position - well.axis) * FLAT).Magnitude < 45 then
			if p.Name == "Coffin_Wood" then
				table.insert(wood, p)
			elseif p.Name == "Shroud_Linen" and math.max(p.Size.X, p.Size.Z) > 5 then
				table.insert(linen, p)
			end
		end
	end
	if #linen == 0 then
		return nil
	end
	local all: Coffins = { empty = nil, full = nil, linen = linen[1] }
	for _, c in wood do
		local held: BasePart? = nil
		for _, l in linen do
			if (l.Position - c.Position).Magnitude < 1.5 then
				held = l
			end
		end
		if held then
			all.full, all.linen = c, held
		else
			all.empty = c
		end
	end
	return all
end

local wasY, wasAt = 0, -math.huge

function PutDown.spot(w: Fright.World): any?
	local pillar = theCore(w)
	if not pillar then
		return nil
	end
	local feet, now = w.feet(), w.now()
	local down = now > wasAt and now - wasAt < 1 and wasY - feet.Y > 0.12
	wasY, wasAt = feet.Y, now
	local up = feet.Y - (pillar.Position.Y - pillar.Size.X / 2)
	if not down or up > HIGH or up < LOW or ((feet - pillar.Position) * FLAT).Magnitude > WIDE then
		return nil
	end
	return { key = "well" }
end

--==========================================================================
-- WHAT
--==========================================================================
function PutDown.begin(w: Fright.World, _: any?): Reel.Reel?
	local found = theWell(w)
	if not found then
		return nil
	end
	local well: Well = found
	local start = w.feet()
	if ((start - well.axis) * FLAT).Magnitude > WIDE or start.Y - well.foot < 22 then
		return nil
	end
	local these = theCoffins(w, well)
	if not these then
		return nil
	end
	local coffins: Coffins = these

	local r = Reel.new()
	local things: { PVInstance } = {}
	local gone: BasePart? = nil -- the one of the place itself that is out of its coffin
	local goneWas = 0
	local hushed = false
	r:always(function()
		for _, c in things do
			w.shades.drop(c)
		end
		if gone then
			gone.Transparency = goneWas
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
	local function copy(of: Instance?): BasePart?
		local c = if of then w.shades.copy(of) else nil
		if not c then
			return nil
		end
		table.insert(things, c)
		local p = if c:IsA("BasePart") then c else c:FindFirstChildWhichIsA("BasePart", true)
		if p then
			p.CFrame = AWAY
		end
		return p
	end
	-- a piece of rope, so long
	local function rope(long: number): BasePart?
		local p = copy(w.thing("Rope") or w.find("Marks.bell1.Pull.Rope.BellRope_Rope"))
		if p then
			p.Size = Vector3.new(0.24, long, 0.24)
		end
		return p
	end
	local body = copy(coffins.linen)
	if not body then
		r:stop()
		return nil
	end
	local linen: BasePart = body
	local size = linen.Size

	-- a place in the open ring of the well
	local function at(angle: number, y: number): Vector3
		return Vector3.new(well.axis.X + math.sin(angle) * well.ring, y, well.axis.Z + math.cos(angle) * well.ring)
	end
	-- That place of the ring which is nearest to the middle of their picture (in `lead` seconds, if they go on as they go), and not behind
	-- the pillar.
	local function ahead(lead: number): number
		local eye = w.eye()
		local from = (eye.Position - well.axis) * FLAT
		local look = Sense.level(eye.LookVector)
		local round = CFrame.Angles(0, (if from:Cross(look).Y > 0 then 1 else -1) * w.speed() * lead / math.max(4, from.Magnitude), 0)
		from, look = round:VectorToWorldSpace(from), round:VectorToWorldSpace(look)
		local best, least = 0, math.huge
		for i = 0, 23 do
			local a = i * TAU / 24
			local to = Vector3.new(math.sin(a), 0, math.cos(a)) * well.ring - from
			local far = to.Magnitude
			local way = to / far
			local along = math.clamp(-from:Dot(way), 0, far)
			if far > 4 and (from + way * along).Magnitude > well.inner + 0.9 then
				local much = math.deg(math.acos(math.clamp(look:Dot(way), -1, 1))) + math.abs(far - 6.4) * 3
				if much < least then
					best, least = a, much
				end
			end
		end
		return best
	end

	-- a piece of rope from here to there
	local function span(p: BasePart, from: Vector3, to: Vector3)
		p.Size = Vector3.new(p.Size.X, math.max(0.3, (to - from).Magnitude), p.Size.Z)
		p.CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(math.rad(-90), 0, 0)
	end
	local tail = nil :: BasePart?
	local curl = nil :: BasePart?

	--======================================================================
	-- THE FOOT: somebody stands in the coffin that was empty (or the other one is empty). Seen, and then not looked at: as it was.
	--======================================================================
	local function foot(turnedRound: boolean)
		r:cut()
		linen.CFrame, linen.Size = AWAY, size
		local box = if turnedRound then coffins.full else coffins.empty
		if not box then
			r:ends(0.2)
			return
		end
		local here: BasePart = box
		local face = here.Position + here.CFrame.UpVector * 1.4 + Vector3.new(0, 1.6, 0) -- (before its opening)
		-- (what stands in this room is as far away now as the stair is long: nobody sees it change)
		r:at(0.1, function()
			if turnedRound then
				gone, goneWas = coffins.linen, coffins.linen.Transparency
				coffins.linen.Transparency = 1
				return
			end
			local full = coffins.full
			linen.CFrame = here.CFrame * (if full then full.CFrame:ToObjectSpace(coffins.linen.CFrame) else CFrame.new(0, 0.1, 0.2) * CFrame.Angles(0, math.rad(90), 0))
			-- the rope from its feet over the floor, toward the stair it was dragged from
			local feet = (linen.CFrame * CFrame.new(HALF - 0.2, 0, 0)).Position
			local way = Sense.level(well.axis - here.Position)
			local one = feet + way * 2.6 + here.CFrame.RightVector * 0.7
			local two = one + way * 2.4 - here.CFrame.RightVector * 1.1
			local y1, y2 = w.ground(one + Vector3.new(0, 1.5, 0)), w.ground(two + Vector3.new(0, 1.5, 0))
			tail, curl = tail or rope(3), curl or rope(3)
			if tail and curl and y1 and y2 then
				one, two = Vector3.new(one.X, y1 + 0.12, one.Z), Vector3.new(two.X, y2 + 0.12, two.Z)
				span(tail, feet, one)
				span(curl, one, two)
			end
		end)
		local seen, away = 0, 0
		r:during(0.2, 24, function(_, _, dt)
			if (face - w.eye().Position).Magnitude < 17 and Fright.sees(w, face, 48) then
				seen += dt
				away = 0
			elseif seen > 0.3 then
				away = if Fright.unseen(w, face, 64) then away + dt else 0
			end
		end)
		r:when(0.5, 24, function()
			return away > 0.45
		end, function()
			r:cut()
			r:at(0, function()
				linen.CFrame = AWAY
				if gone then
					gone.Transparency = goneWas
					gone = nil
				end
				-- (behind them: whoever looks round finds it as it has always been. Only the rope lies there)
				w.say("KnockWood", here.Position, 0.9)
			end)
			r:when(1.5, 8, function()
				return Fright.unseen(w, face, 64)
			end, function()
				r:ends(0)
			end)
		end)
	end

	--======================================================================
	-- IT FALLS PAST THEM (and what is heard of it below)
	--======================================================================
	-- How far from the middle of their picture (degrees) that is which falls now.
	local function off(): number
		local eye = w.eye()
		local a = ahead(0.6)
		return math.deg(math.acos(math.clamp(Sense.level(eye.LookVector):Dot(Sense.level(at(a, 0) - eye.Position)), -1, 1)))
	end
	-- Far below it strikes the ground, and is dragged away.
	local function below(after: number, turnedRound: boolean)
		local ground = at(0, well.foot + 2)
		r:at(after, function()
			w.say("BodyDown", ground, 1.35)
			w.rumble(0.35)
		end)
		r:at(after + 2, function()
			w.say("Drag", ground, 1.5)
		end)
		r:at(after + 4.9, function()
			hush(false)
			foot(turnedRound)
		end)
	end
	-- It strikes the ground where they can see it: there it lies until they look away.
	local function lies(turnedRound: boolean, slid: boolean?)
		r:cut()
		local p = linen.Position
		if not slid then
			linen.CFrame = CFrame.new(p.X, well.foot + 0.6, p.Z) * CFrame.Angles(0, w.random:NextNumber(0, TAU), math.rad(3))
		end
		r:at(0, function()
			w.say(if slid then "KnockDull" else "BodyDown", linen, 1.3)
			w.rumble(if slid then 0.3 else 0.6)
			w.shades.crumbs(linen.Position + Vector3.new(0, 1, 0), 10)
			if tail and not slid then
				tail.CFrame = AWAY
			end
		end)
		local function taken()
			r:cut()
			r:at(0, function()
				w.say("Drag", p, 1.4)
				linen.CFrame = AWAY
				if tail then
					tail.CFrame = AWAY
				end
			end)
			r:at(2.9, function()
				hush(false)
				foot(turnedRound)
			end)
		end
		r:when(0.6, 9, function()
			return Fright.unseen(w, linen.Position + Vector3.new(0, 1, 0), 62)
		end, taken, function()
			-- (they stand there and look: the light goes)
			w.dark.dim(0, 0.35, 0.2, 0.12)
			r:at(if w.calm then 9.7 else 9.2, taken)
		end)
	end
	-- It has left the light, and falls on.
	local function onDown(y: number, v: number, turnedRound: boolean)
		r:cut()
		r:at(0, function()
			linen.CFrame = AWAY
			if tail then
				tail.CFrame = AWAY
			end
		end)
		below(math.max(0.1, (y - well.foot) / (v + 14)), turnedRound)
	end
	local function fall(turnedRound: boolean)
		r:cut()
		tail = tail or rope(6)
		if tail then
			tail.Size = Vector3.new(tail.Size.X, 6, tail.Size.Z)
		end
		local eye = w.eye().Position
		local y, v = eye.Y + 14, 13
		local a = ahead(0.7)
		local turn = w.random:NextNumber(0, TAU)
		local heard, passed = false, false
		r:during(0, 4, function(_, t, dt)
			local now = w.eye().Position
			v += 24 * dt
			y -= v * dt
			if y > now.Y + 9 then
				-- (it is above the light still: it comes down where they look)
				a = ahead(math.max(0, y - now.Y) / 24)
			end
			-- head first, and it tips a little more all the time
			local cf = CFrame.new(at(a, y)) * CFrame.Angles(0, turn + t * 1.7, 0) * CFrame.Angles(0, 0, math.rad(78 + 12 * t))
			linen.CFrame = cf
			if tail then
				tail.CFrame = CFrame.new((cf * CFrame.new(HALF, 0, 0)).Position) * CFrame.Angles(0.24 * math.sin(t * 9), 0, 0.2 * math.sin(t * 7 + 1)) * CFrame.new(0, 3, 0)
			end
			if not heard and y - HALF < now.Y + 6 then
				heard = true
				w.say("Whoosh", linen, 1.6)
			end
			if not passed and y < now.Y + 1.5 then
				-- (the flame is drawn down after it)
				passed = true
				w.dark.dim(0.5, 0.14, 0.35, 0.07)
				w.rumble(0.6)
				if not w.calm then
					-- (the air of it: they start back from the rail)
					w.kick(Sense.level(now - at(a, y)) * 0.11, 0.35)
				end
			end
			if y < well.foot + 2 then
				lies(turnedRound)
			elseif y < now.Y - 18 then
				onDown(y, v, turnedRound)
			end
		end)
	end
	-- the rope above them: it runs, it stops, it snaps
	local function above(): Vector3
		return Vector3.new(well.axis.X, w.eye().Position.Y + 22, well.axis.Z)
	end

	--======================================================================
	-- THE SECOND TIME: it comes down the stair
	--======================================================================
	local round = 0 -- where they are on their way round (radians; it grows and falls with them, and never leaps)
	local function mine(): number
		local f = (w.feet() - well.axis) * FLAT
		local a = math.atan2(f.X, f.Z)
		round += (a - round + math.pi) % TAU - math.pi
		return round
	end
	-- How high the edges of the steps are, at an angle: one straight line for the whole stair, for all its steps are alike.
	local line: { a: number, y: number, m: number }? = nil
	local function measure()
		local a0, here = mine(), w.feet()
		local walk = math.clamp(((here - well.axis) * FLAT).Magnitude, 7.5, 11.5)
		local n, sa, sy, saa, say = 0, 0, 0, 0, 0
		for i = -5, 5 do
			local d = i * 0.19
			local p = Vector3.new(well.axis.X + math.sin(a0 + d) * walk, here.Y + 7, well.axis.Z + math.cos(a0 + d) * walk)
			local y = w.ground(p)
			if y and math.abs(y - here.Y) < 6.5 then
				n, sa, sy, saa, say = n + 1, sa + d, sy + y, saa + d * d, say + d * y
			end
		end
		local under = n * saa - sa * sa
		if n >= 6 and under > 0.1 then
			local m = (n * say - sa * sy) / under
			if math.abs(m) > 2 and math.abs(m) < 8 then
				line = { a = a0, y = (sy - m * sa) / n, m = m }
			end
		end
	end
	local function onTheStair()
		r:cut()
		measure()
		if not line then
			fall(false)
			return
		end
		local steps = line
		local up = math.sign(steps.m) -- which way round the stair goes up
		local function edge(a: number, lane: number, over: number): Vector3
			local y = math.max(steps.y + steps.m * (a - steps.a) + 0.5, well.foot) + over
			return Vector3.new(well.axis.X + math.sin(a) * lane, y, well.axis.Z + math.cos(a) * lane)
		end
		tail = tail or rope(5)
		local f = ((w.feet() - well.axis) * FLAT).Magnitude
		local lane = if f < 9.7 then 11.9 else 7.3 -- (beside them: where there is more room)
		-- Where its head is on the way round, and how fast it goes down (studs a second, as they walk). `gap`: studs of the way that it
		-- is behind them; and before them, when it has passed.
		local head = mine() + up * 9 / 9.5
		local stop = steps.a + (well.foot - 0.5 - steps.y) / steps.m - up * 5 / 9.5 -- (it slides out over the floor of the well a little)
		local goes, theirs = 0, 0
		local was = mine()
		local sliding, still, held, knocked, away = 0, false, 0, -10, 0
		local headAt = Vector3.zero
		local last = 0
		local function gap(): number
			return (head - mine()) * up * 9.5
		end
		local function put()
			local feet = head + up * 5.3 / lane
			-- (from one step to the next it falls a hand's breadth)
			local k = (head / KNOCK) % 1
			local a, b = edge(head, lane, 0.45 + 0.16 * math.sin(k * math.pi)), edge(feet, lane, 0.45)
			local x = (b - a).Unit
			local z = x:Cross(Vector3.yAxis).Unit
			local breath = if held > 1 then math.sin(math.clamp((held - 1) / 1.4, 0, 1) * math.pi) else 0
			linen.Size = Vector3.new(size.X, size.Y * (1 + 0.18 * breath), size.Z)
			linen.CFrame = CFrame.fromMatrix((a + b) / 2, x, z:Cross(x), z)
			headAt = a
			if tail then
				span(tail, b, edge(feet + up * 5 / lane, lane, 0.1))
			end
			local step = math.floor(head / KNOCK)
			if step ~= last then
				last = step
				if r.all - knocked > 0.17 then
					knocked = r.all
					w.say("KnockDull", linen, math.clamp(1.5 - math.abs(gap()) * 0.06, 0.6, 1.3))
				end
			end
		end
		local function takeAway()
			linen.CFrame, linen.Size = AWAY, size
			if tail then
				tail.CFrame = AWAY
			end
		end
		local function onward()
			-- round the bend and down: it is heard for a while yet
			r:cut()
			r:at(0, takeAway)
			below(1.1, false)
		end
		local function pulledBack()
			-- the rope at its feet grows tight, and up it goes
			r:cut()
			local v = 0
			r:at(0, function()
				w.say("Rope", linen, 1.2).stop(1.6)
				w.say("Creak", linen, 1).stop(0.8)
			end)
			r:at(0.45, function()
				w.say("Drag", linen, 1.6)
			end)
			r:during(0.45, 4, function(_, _, dt)
				v = math.min(17, v + 26 * dt)
				head += up * v * dt / 9.5
				held = 0
				put()
				if gap() > 18 then
					r:cut()
					r:at(0, takeAway)
					r:at(1.4, function()
						hush(false)
						foot(true)
					end)
				end
			end)
		end
		r:at(0, function()
			-- (it strikes where nobody looks: behind them, or beyond the light)
			if not Fright.unseen(w, edge(head, lane, 1), 62) then
				head += up * 10 / 9.5
			end
			last = math.floor(head / KNOCK)
			put()
			w.say("BodyDown", linen, 1.3)
			w.rumble(0.8)
			if not w.calm then
				w.jolt(-1.6, 0.6)
			end
			w.dark.dim(0.65, 0.06, 0.4, 0.05)
			w.shades.crumbs(w.eye().Position + w.eye().LookVector * 2.5 + Vector3.new(0, 3.2, 0), 14)
			w.say("Grains", w.eye().Position + Vector3.new(0, 3, 0), 0.9)
		end)
		r:at(0.55, function()
			w.say("Drag", linen, 1.4)
		end)
		r:during(0, 18, function(_, t, dt)
			-- how fast they go down themselves
			local m = mine()
			if dt > 0 then
				theirs += (math.clamp((was - m) * up * 9.5 / dt, 0, 22) - theirs) * math.min(1, 6 * dt)
			end
			was = m
			local far = gap()
			if t < 0.55 then
				goes = 0
			elseif not still then
				-- it is the stair that makes it quick: slowly, then faster and faster, always faster than they are
				sliding += dt
				local want = theirs + math.min(8.5, 3 + 5 * sliding)
				if far > 2.4 and far < 13 and Fright.sees(w, headAt + Vector3.new(0, 0.9, 0), 46) then
					-- before somebody who looks it comes to rest, hard, a step from their feet
					want = math.min(want, math.sqrt(math.max(0, 2 * 14 * (far - 3))))
					goes = math.min(goes, want)
					still = goes < 0.9
				end
				goes += math.clamp(want - goes, -30 * dt, 22 * dt)
				-- (and at the foot of the stair)
				goes = math.min(goes, math.sqrt(2 * 24 * math.max(0, (head - stop) * up * 9.5)))
				if still then
					goes, held, away = 0, 0, 0
					w.say("KnockDull", linen, 1.3)
					w.shades.crumbs(headAt, 6)
				end
			elseif Fright.unseen(w, headAt, 66) then
				away += dt
				if away > 0.6 then
					-- (they have turned their back on it: it comes on)
					still, sliding, held = false, 0.4, 0
					w.say("Drag", linen, 1.3)
				end
			else
				away = 0
				local before = held
				held += dt
				if before < 1 and held >= 1 then
					w.say("BreathIn", linen, 1.4)
				end
			end
			head -= up * goes * dt / 9.5
			put()
			if held > 2.7 then
				pulledBack()
			elseif (head - stop) * up < 0.02 then
				lies(false, true)
			elseif far < -14.5 or t > 17 then
				onward()
			end
		end)
	end

	--======================================================================
	-- LYING IN TWO SLINGS, let down or pulled up
	--======================================================================
	local slings: { BasePart } = {}
	local side, sideV = 0, 0
	-- It hangs loose, and turns on its ropes: slowly, and always until its whole length is to them.
	local function turns(angle: number, dt: number)
		local to = (w.eye().Position - at(angle, 0)) * FLAT
		local off = (math.atan2(to.X, to.Z) - side + math.pi / 2) % math.pi - math.pi / 2
		sideV = math.clamp(sideV + (off * 5 - sideV * 2.6) * dt, -1.3, 1.3)
		side += sideV * dt
	end
	local function hang(angle: number, y: number, t: number, tip: number)
		local cf = CFrame.new(at(angle, y)) * CFrame.Angles(0, side + 0.05 * math.sin(t * 0.7), 0) * CFrame.Angles(0.05 * math.sin(t * 1.3), 0, tip + 0.035 * math.sin(t * 1.9 + 1))
		linen.CFrame = cf
		for i, p in slings do
			local on = (cf * CFrame.new(if i == 1 then -HALF * 0.52 else HALF * 0.52, 0, 0)).Position
			p.CFrame = CFrame.new(on + Vector3.new(0, p.Size.Y / 2 + 0.2, 0))
		end
	end
	local function twoSlings()
		for _ = 1, 2 do
			local p = rope(12)
			if p then
				table.insert(slings, p)
			end
		end
	end
	local function noSlings()
		for _, p in slings do
			p.CFrame = AWAY
		end
	end

	-- THE THIRD TIME: level with their eyes, each time they come round
	local function goesDownToo()
		r:cut()
		twoSlings()
		local eye = w.eye()
		local y = eye.Position.Y - 1.1
		local way = if ((eye.Position - well.axis) * FLAT):Cross(eye.LookVector).Y > 0 then 1 else -1
		local a = mine() + way * math.pi -- behind the thin pillar
		side = a
		local v, bob, bobV = 0, 0, 0
		local seen, rounds, breath = 0, 0, -1
		local lastSaid = -10
		local was, wasY, theirs = mine(), eye.Position.Y, 0
		local function snaps()
			-- the sling at its head goes; it hangs in the other for as long as a blink, tips out of it, and falls
			r:cut()
			local y0 = y
			local free, drop, tip = 0, 0, 0
			local struck = false
			r:at(0, function()
				linen.Size = size
				w.say("Snap", linen, 1.2)
				if slings[1] then
					slings[1].CFrame = AWAY
				end
				if not w.calm then
					w.jolt(-1.2, 0.5)
				end
				w.rumble(0.5)
			end)
			r:during(0, 3, function(_, t, dt)
				tip = math.min(math.rad(84), 9.5 * t * t)
				if t > 0.24 then
					free += 34 * dt
					drop += free * dt
				end
				-- (it turns about the sling that holds)
				local held = 1 - math.clamp((t - 0.24) / 0.3, 0, 1)
				hang(a, y0 - drop - math.sin(tip) * HALF * 0.52 * held, t, tip)
				if slings[1] then
					slings[1].CFrame = AWAY
				end
				if slings[2] and t > 0.3 then
					-- (the other springs up, empty)
					slings[2].CFrame = CFrame.new(at(a, y0 + 6 + (t - 0.3) * 30)) * CFrame.Angles(0.3 * math.sin(t * 14), 0, 0.2)
				end
				if not struck and drop > 1.2 then
					struck = true
					w.say("Whoosh", linen, 1.5)
					w.dark.dim(0.55, 0.12, 0.3, 0.06)
				end
				if y0 - drop < well.foot + 2 then
					noSlings()
					lies(false)
				elseif drop > 17 then
					noSlings()
					onDown(y0 - drop, free, false)
				end
			end)
		end
		r:during(0, 16, function(_, t, dt)
			local now = w.eye().Position
			-- as they go down, hand over hand; and it gives where the ropes are stopped
			local gap = y - (now.Y - 1.1)
			if dt > 0 then
				theirs += ((wasY - now.Y) / dt - theirs) * math.min(1, 5 * dt)
			end
			wasY = now.Y
			local want = math.clamp(theirs * 0.9 + gap * 2.4, 0, 14)
			local before = v
			v += math.clamp(want - v, -18 * dt, 16 * dt)
			y = math.max(y - v * dt, well.foot + 1.5)
			bobV += ((before - v) * 0.4 / math.max(dt, 1e-3) * 0.03 - bob * 55 - bobV * 3) * dt
			bob = math.clamp(bob + bobV * dt, -0.4, 0.4)
			turns(a, dt)
			hang(a, y - bob, t, 0)
			if v > 1 and t - lastSaid > 2.1 then
				lastSaid = t
				w.say("Rope", linen.Position + Vector3.new(0, 4, 0), 0.8)
			elseif v < 0.5 and before >= 0.5 or t < dt * 1.5 then
				w.say("Creak", linen.Position + Vector3.new(0, 3, 0), 1)
			end
			-- how often they have gone by it
			local m = mine()
			if math.floor((m - a) / TAU) ~= math.floor((was - a) / TAU) then
				rounds += 1
			end
			was = m
			local near = (linen.Position - now).Magnitude < 10.5 and math.abs(gap) < 2.5
			if near and Fright.sees(w, linen.Position, 44) then
				seen += dt
				if breath < 0 and ((seen > 0.9 and w.speed() < 2.5) or rounds >= 1) then
					breath = 0
					w.say("BreathIn", linen, 1.4)
				end
			end
			if breath >= 0 then
				-- (its breast lifts, once)
				breath += dt
				local k = math.sin(math.clamp(breath / 1.1, 0, 1) * math.pi)
				linen.Size = Vector3.new(size.X, size.Y * (1 + 0.24 * k), size.Z * (1 + 0.06 * k))
			end
		end)
		r:when(1, 14, function()
			return breath > (if w.speed() < 2.5 then 1.5 else 0.3)
		end, snaps, snaps)
	end

	-- THE FOURTH TIME: somebody up there pulls it out of the well, by jerks
	local function pulledUp()
		r:cut()
		twoSlings()
		local from = w.eye().Position.Y - 13
		local a = ahead(3)
		local JERK, UP = 0.85, 4.2
		local pulls = 0
		side = a
		r:during(0, 12, function(_, t, dt)
			local now = w.eye().Position
			local n = math.floor(t / JERK)
			local k = math.clamp((t / JERK - n) / 0.55, 0, 1)
			-- (a pull: quick, and it hangs; and it sinks back a little before the next)
			local y = from + UP * (n + Fright.ease(k) - 0.07 * math.sin(math.clamp((t / JERK - n - 0.55) / 0.45, 0, 1) * math.pi))
			if y < now.Y - 9 then
				a = ahead(1)
			end
			turns(a, dt)
			hang(a, y, t, 0)
			if n >= pulls then
				pulls = n + 1
				w.say("Rope", linen.Position + Vector3.new(0, 5, 0), 1).stop(0.5)
				if n % 2 == 1 then
					w.say("Creak", above(), 0.8).stop(0.6)
				end
			end
			if y > now.Y + 13 then
				r:cut()
				r:at(0, function()
					linen.CFrame = AWAY
					noSlings()
				end)
				r:at(1.5, function()
					w.say("Snap", above(), 1.2)
				end)
				r:at(1.9, function()
					fall(true)
				end)
			end
		end)
		r:at(12, function()
			fall(true)
		end)
	end

	--======================================================================
	-- IT BEGINS: far above a rope runs over wood
	--======================================================================
	local which = w.seen % 4
	r:at(0, function()
		hush(true)
		if which ~= 3 then
			w.say("Rope", above(), 1).stop(1.2)
		end
	end)
	if which == 0 then
		-- It snaps when they look into the well; whoever does not hears it run again, nearer.
		local function snap()
			r:cut()
			r:at(0, function()
				w.say("Snap", above(), 1.2)
			end)
			r:at(0.5, function()
				fall(false)
			end)
		end
		r:at(3, function()
			w.say("Rope", at(ahead(1), w.eye().Position.Y + 12), 1.2).stop(0.7)
		end)
		r:at(4.1, function()
			w.say("Creak", at(ahead(0.5), w.eye().Position.Y + 9), 1).stop(0.9)
		end)
		r:when(1.7, 5.5, function()
			return off() < 47
		end, snap, snap)
	elseif which == 1 then
		r:at(1.7, function()
			w.say("Snap", above(), 1.2)
		end)
		r:at(2.3, onTheStair)
	elseif which == 2 then
		r:at(0.9, goesDownToo)
	else
		r:at(0.6, pulledUp)
	end
	return r
end

return PutDown :: Fright.Module
