--!strict
--[[
	Frights.Shoulder (2026-12-30)
	THE HAND ON YOUR SHOULDER. He stands before one of the levers that open the gate and holds on, both eyes on the iron. They want the gate
	open as much as he does. One of them helps him pull.

	    0.25     (of the pull) a breath is drawn, close behind his right ear
	    0.45     a grey hand comes into the picture from the right, over his shoulder: its fingers are spread
	    0.98     it comes down. He goes down a little under it.
	    1.02     its fingers shut, one after another
	    1.40     (the pull is done, the bar goes down) and it presses down with him
	    1.90     the iron strikes its stop: the hand is gone as if it had been burnt, the flame sinks for a moment
	    2.20     five clods of earth fall down behind him, where somebody has stood

	WHOEVER TURNS HIS HEAD while it lies there, by more than a little: his flame is out for a breath, and there is nobody. WHOEVER LETS GO of
	the lever: it slides off his shoulder, slowly, and somebody breathes out. (Nobody has pulled it then; it does not come again.)

	THE SECOND TIME there is the breath, and he waits for the hand; and it does not come. When the iron has struck, bare feet go away
	from him, from close behind him. They stop when he turns round.
	THE THIRD TIME it does not let go. The bar is down, he turns to leave: it lies on his shoulder still, whichever way he looks, and other
	feet walk in his steps. Some seconds; then it grips, the flame goes out, and it is gone. (Whoever runs tears himself away.)
	THE FOURTH TIME a breath at the other ear, and the clods.

	For somebody who has asked for less motion: the picture does not go down under it, it is drawn back and not snatched away, and the
	flame only sinks.

	Never both hands, never the throat; it slows nothing and holds nothing. Not with a friend beside him (configs/Frights: `friend = false`):
	who else would he think it was?

	Location: ReplicatedStorage.Shared.Fear.Frights.Shoulder
]]

local Workspace = game:GetService("Workspace")

local Fear = script.Parent.Parent
local Arms = require(Fear.Arms)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Shoulder = {}

-- The levers it comes to. (At the one of the cells there is somebody else: Frights/Cell.)
local LEVERS = { "lever_ossuary", "lever_study" }
local PROMPT = Vector3.new(0, 1.6, 0) -- a lever's prompt hangs so high over the middle of it
local HELD = 1.4 -- seconds a lever is held (only for when it is asked for without one)
local STOP = 0.5 -- and so long after that its iron strikes (Client/Controllers/FixtureMotion)
local LATE = 0.7 -- seconds of the pull that may be gone already

local BREATH, COMES, FALLS, LIES, SHUTS, SHUT = 0.25, 0.45, 0.84, 0.98, 1.02, 1.4
local TURNS = 22 -- degrees he may turn his head under it
local STAYS = 3.2 -- seconds it goes along with him

-- Where the hand is, in the space of his eyes (x to the side it comes from, y up, z back), and how it lies there. (Nearer than half a stud
-- ahead of the eyes nothing is drawn: all of it that is in the picture is farther off.)
type Key = { at: Vector3, fingers: Vector3, palm: Vector3 }
local OUT: Key = { at = Vector3.new(1.32, -0.3, 0.2), fingers = Vector3.new(-0.22, -0.02, -0.97), palm = Vector3.new(0.2, -1, 0) }
local OVER: Key = { at = Vector3.new(0.74, -0.13, -0.6), fingers = Vector3.new(-0.5, 0.02, -0.86), palm = Vector3.new(0.2, -1, 0) }
local ON: Key = { at = Vector3.new(0.78, -0.27, -0.56), fingers = Vector3.new(-0.55, -0.22, -0.8), palm = Vector3.new(0.25, -0.95, 0) }
local DOWN: Key = { at = Vector3.new(0.78, -0.36, -0.54), fingers = Vector3.new(-0.55, -0.29, -0.78), palm = Vector3.new(0.25, -0.95, 0) }
local JOINT = Vector3.new(1.36, -0.5, 0.72) -- its own shoulder, behind his
local ASLANT = 27 -- degrees its chest is turned from the way he looks (its head stays the farther from his)

local LIGHT = Color3.fromRGB(190, 190, 166) -- (pale: under a warm one it is the hand of a living man, under a blue one a glove. Seen in Studio, 30 Dec)

local UP = Vector3.yAxis
local flat = Vector3.new(1, 0, 1)

type Place = {
	key: string,
	mark: Instance?, -- the lever
	hold: Fright.Hand?, -- his hand at it (nil: it was asked for without one)
}

--==========================================================================
-- THE PLACE
--==========================================================================
local marks: { [string]: Instance } = {}

local function markOf(w: Fright.World, id: string): Instance?
	local have: Instance? = marks[id]
	if not (have and have.Parent) then
		have = w.find("Marks." .. id)
		marks[id] = have :: any
	end
	return have
end

function Shoulder.spot(w: Fright.World): any?
	local hold = w.hold()
	if not hold or w.now() - hold.since > LATE then
		return nil
	end
	for _, id in LEVERS do
		local mark = markOf(w, id)
		local here = string.find(hold.name, id, 1, true) ~= nil
			or (mark ~= nil and mark:IsA("PVInstance") and (mark:GetPivot().Position + PROMPT - hold.at).Magnitude < 2.5)
		if here then
			if id == "lever_ossuary" and w.card("skulls") then
				return nil -- (the bones of that room have something to say themselves: Frights/Skulls)
			end
			return { key = id, mark = mark, hold = hold }
		end
	end
	return nil
end

--==========================================================================
-- WHAT ALL OF THEM SHARE
--==========================================================================
local function yawOf(eye: CFrame): number
	return math.atan2(-eye.LookVector.X, -eye.LookVector.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- The space of his eyes, level.
local function frame(eye: CFrame, yaw: number): CFrame
	return CFrame.new(eye.Position) * CFrame.Angles(0, yaw, 0)
end

-- Is there room behind him for one who reaches over his shoulder on that side (1 right, -1 left)?
local function room(w: Fright.World, side: number): boolean
	local eye = w.eye()
	local f = frame(eye, yawOf(eye))
	for _, to in { Vector3.new(1.9 * side, -0.4, -0.2), Vector3.new(2.4 * side, 0, 1.1), Vector3.new(0.6 * side, 0, 1.8) } do
		if w.cast(eye.Position, f:VectorToWorldSpace(to)) then
			return false
		end
	end
	return true
end

-- What his hand does: is the pull done, was it let go; and in how many seconds does the iron strike?
type Pull = { state: "holds" | "done" | "let go", stops: number }
local function pullOf(w: Fright.World, place: Place, began: number): () -> Pull
	local done: number? = nil -- when the iron will strike
	local empty: number? = nil -- since when his hand is not at it
	return function(): Pull
		local now = w.now()
		if not done then
			local hold = place.hold
			local opened = w.opened()
			if not hold then
				done = if now - began > HELD then now + STOP else nil
			elseif opened and opened.name == hold.name and opened.since >= hold.since then
				done = opened.since + STOP + 0.06
				local at = if place.mark then place.mark:GetAttribute("At") else nil
				if type(at) == "number" then
					-- (by the lever's own clock, if it has told already)
					local left = at + STOP - Workspace:GetServerTimeNow()
					if left > -0.2 and left < 1 then
						done = now + left
					end
				end
			else
				-- (a prompt says that the hand has gone a moment BEFORE it says that the pull is done: so not at once)
				local still = w.hold()
				if still and still.name == hold.name then
					empty = nil
				else
					local since = empty or now
					empty = since
					if now - since > 0.1 then
						return { state = "let go", stops = 0 }
					end
				end
			end
		end
		return if done then { state = "done", stops = done - now } else { state = "holds", stops = 9 }
	end
end

-- Earth falls from somebody who is not there any more.
local function clods(w: Fright.World, at: Vector3)
	w.shades.crumbs(at, 5, nil, 0.35)
	w.say("Crumbs", at - UP * 2.5, 1, 0.9)
end

--==========================================================================
-- THE HAND
--==========================================================================
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function mix(a: Key, b: Key, k: number): Key
	return { at = a.at:Lerp(b.at, k), fingers = a.fingers:Lerp(b.fingers, k), palm = a.palm:Lerp(b.palm, k) }
end

type Hand = {
	s: any,
	arm: any, -- (the same body, as Fear/Arms knows one)
	side: number,
	name: string, -- which of its hands
	yaw: number, -- where he looks, as far as it has followed
	key: Key,
	grip: number, -- -1 the fingers spread .. 0 as they hang
	shut: number, -- 0..1: how far they have shut, one after another
	hard: number, -- 0..1: how hard they hold
	low: number, -- studs its hand is lower (his steps under it)
	axes: { [any]: Vector3 }, -- (how each finger bends, as it was)
	k: number,
	glow: any,
}

local function newHand(w: Fright.World, s: any, side: number): Hand
	local eye = w.eye()
	local yaw = yawOf(eye)
	local f = frame(eye, yaw)
	local at = f * Vector3.new(side * 1.9, 0, 1.4)
	w.shades.put(s, Vector3.new(at.X, w.ground(at) or eye.Position.Y - 4.6, at.Z), eye.Position, "undead_shambler", 2)
	s.looks = false
	local h: Hand = {
		s = s,
		arm = { s = s, out = Vector3.zAxis, unseen = {} },
		side = side,
		name = if side > 0 then "Left" else "Right",
		yaw = yaw,
		key = OUT,
		grip = -0.4,
		shut = 0,
		hard = 0,
		low = 0,
		axes = {},
		k = s.k,
		glow = nil,
	}
	s.k = h.k * 1.06 -- (its arm is all but straight)
	Arms.bare(h.arm, { h.name .. "UpperArm", h.name .. "LowerArm", h.name .. "Hand" }) -- (of the rest nothing shows itself beside it)
	return h
end

-- Its fingers shut one after another. (A body shuts a hand as one: so each finger is told how much of that is its share.)
local function fingers(h: Hand)
	local motion = h.s.motion
	local list = motion and motion.fingers and motion.fingers[h.name]
	if not list then
		return
	end
	local now = math.max(0.05, motion.open[h.name] or 0)
	for _, f in list do
		local axis = h.axes[f] or f.axis
		h.axes[f] = axis
		local mine = 0.05 + (0.36 + 0.45 * h.hard) * smooth(h.shut * 2.4 - 0.35 * (f.late - 1))
		f.axis = axis * (if h.shut > 0 then math.clamp(mine / now, 0.02, 1.2) else 1)
	end
end

local function draw(w: Fright.World, h: Hand, dt: number)
	local s, eye, side = h.s, w.eye(), h.side
	-- it is on his shoulder: it turns with him, a little late
	local off = wrap(yawOf(eye) - h.yaw)
	off = math.clamp(off, -0.24, 0.24) * math.exp(-dt * 15) + (if math.abs(off) > 3 then off else 0)
	h.yaw = yawOf(eye) - off
	local f = frame(eye, h.yaw)
	local function there(v: Vector3): Vector3
		return f:VectorToWorldSpace(Vector3.new(v.X * side, v.Y, v.Z))
	end
	local stands = CFrame.Angles(0, h.yaw - math.rad(ASLANT) * side, 0)
	s.real = stands
	s.real = stands + (f * Vector3.new(JOINT.X * side, JOINT.Y, JOINT.Z) - Arms.shoulder(h.arm, h.name))
	s.stare = 1
	local along = there(h.key.fingers).Unit
	local palm = there(h.key.palm)
	s.hands[h.name] = {
		at = eye.Position + there(h.key.at) - UP * h.low,
		fingers = along,
		palm = (palm - along * palm:Dot(along)).Unit,
		elbow = Vector3.new(0.6 * -side, -0.8, 0.2),
		weight = 1,
	}
	s.open = s.open or {}
	s.open[h.name] = if h.shut > 0 then 1 else h.grip
	fingers(h)
	-- (his own flame is before him and does not reach the back of it: a little light goes with it, for it alone)
	if not h.glow then
		h.glow = w.shades.glow(eye.Position, LIGHT, 2, 1.1, false)
	end
	h.glow.point.WorldPosition = eye.Position + there(Vector3.new(0.2, 0.36, -0.5))
end

local function letGo(w: Fright.World, h: Hand)
	for f, axis in h.axes do
		f.axis = axis
	end
	table.clear(h.axes)
	Arms.bare(h.arm, nil)
	h.s.k = h.k
	if h.glow then
		h.glow.off(0.04)
		h.glow = nil
	end
	if h.s.used then
		w.shades.away(h.s)
	end
end

--[[
	The first time, and the third (`stays`: it does not let go when the iron has struck).
]]
local function lays(w: Fright.World, r: Reel.Reel, place: Place, s: any, side: number, gone: number, stays: boolean)
	local ear = if side > 0 then "right" else "left"
	local h: Hand? = nil
	local pull = pullOf(w, place, w.now())
	local from = yawOf(w.eye())
	local phase: string, since = "comes", 0
	local pressed = 0
	local breathed = false
	local walks: (() -> ())? = nil -- (stops listening to his feet)
	local steps: { number } = {}
	local e = gone -- seconds of the pull
	r:always(function()
		if h then
			letGo(w, h)
		end
		if walks then
			walks()
		end
		w.hush(false)
	end)
	local function go(to: string)
		phase, since = to, 0
	end
	local function hand(): Vector3
		local eye = w.eye()
		return eye.Position + frame(eye, yawOf(eye)):VectorToWorldSpace(Vector3.new(0.7 * side, -0.4, -0.8))
	end
	local function where(): Vector3 -- where the one it belongs to stands
		local eye = w.eye()
		return (h and h.s.real and h.s.real.Position + UP * 0.8) or (eye * CFrame.new(1.9 * side, -1.5, 1.4)).Position
	end
	-- there is nobody
	local function ends(after: number)
		r:cut()
		r:at(0, function() end)
		r:ends(after)
	end
	local function gonein(dark: number)
		local at = where()
		local slow = if w.calm then 0.4 else 0.07 -- (with less motion it is not dark: the hand goes back)
		if w.calm then
			w.dark.dim(0.35, 0.3, 1, 0.65)
		else
			w.dark.out(dark, 0.55)
		end
		w.say("BreathIn", ear, 1, 0.8)
		r:cut()
		local key = if h then h.key else ON
		r:during(0, slow, function(k, _, dt)
			if h then
				if w.calm then
					h.key = mix(key, OUT, smooth(k))
				end
				draw(w, h, dt)
			end
		end)
		r:at(slow + 0.01, function()
			if h then
				letGo(w, h)
				h = nil
			end
		end)
		r:at(0.7, function()
			clods(w, at)
		end)
		r:ends(2)
	end

	r:at(0, function()
		w.hush(true)
	end)
	r:during(0, 40, function(_, _, dt)
		e += dt
		since += dt
		local eye = w.eye()
		if e >= BREATH and not breathed then
			breathed = true
			w.say("BreathIn", ear, 1, 0.92)
		end
		if e < COMES and phase == "comes" then
			if pull().state == "let go" then
				ends(0.5) -- (it has not come yet)
			end
			return
		end
		if phase == "over" then
			if since > 2.2 then
				ends(0)
			end
			return -- (there is no hand any more: none may be made)
		end
		local now: Hand = h or newHand(w, s, side)
		h = now

		if phase == "comes" or phase == "lies" then
			local p = pull()
			if not stays and math.abs(wrap(yawOf(eye) - from)) > math.rad(TURNS) then
				gonein(0.22)
				return
			end
			if p.state == "let go" then
				go("slides")
				w.say("Breath", ear, 1, 0.8)
			else
				if e < FALLS then
					-- over his shoulder, its fingers spread
					local k = smooth((e - COMES) / (FALLS - COMES - 0.06))
					now.key = mix(OUT, OVER, k)
					now.key.at += UP * (0.06 * math.sin(math.pi * k))
					now.grip = -0.3 - 0.5 * k
				else
					-- and down on it, as something heavy falls
					local k = math.min(1, (e - FALLS) / (LIES - FALLS))
					now.key = mix(OVER, ON, k * k)
					now.grip = -0.8 + 0.8 * k
					if phase == "comes" and k >= 1 then
						go("lies")
						w.say("Puff", hand(), 0.9)
						w.rumble(0.4)
						if not w.calm then
							w.kick(Vector3.new(0, -0.05, 0), 0.4)
						end
					end
				end
				if e > SHUTS then
					local was = now.shut
					now.shut = math.min(1, (e - SHUTS) / (SHUT - SHUTS))
					for i = 1, 4 do
						if was < i * 0.23 - 0.1 and now.shut >= i * 0.23 - 0.1 then
							w.say("Neck", hand(), 0.32, 1.35 + 0.1 * i) -- (a finger)
						end
					end
				end
				if p.state == "done" and p.stops < STOP then
					pressed = math.max(pressed, math.clamp(1 - p.stops / STOP, 0, 1) ^ 2)
					now.key = mix(now.key, DOWN, pressed)
				end
				if p.state == "done" and p.stops <= 0 then
					w.rumble(0.7)
					if not w.calm then
						w.kick(Vector3.new(0, -0.08, 0), 0.3)
					end
					if stays then
						go("stays")
						now.shut = 1
						walks = w.onStep(function()
							table.insert(steps, 0.17)
						end)
						from = yawOf(eye)
					else
						go("flies")
						w.say("Whoosh", hand(), 0.6, 1.35)
						w.dark.dim(0.4, 0.25, 0.45)
						local at = where()
						r:at(r.t + 0.4, function()
							clods(w, at)
						end)
					end
				end
			end
		elseif phase == "flies" then
			-- as if it had burnt itself
			local k = math.min(1, since / (if w.calm then 0.5 else 0.12))
			now.key = mix(DOWN, OUT, k)
			now.key.at += UP * (0.22 * math.sin(math.pi * k))
			now.shut = math.max(0.01, 1 - k * 1.5)
			if k >= 1 then
				letGo(w, now)
				h = nil
				go("over")
			end
		elseif phase == "slides" then
			local k = smooth(since / 0.42)
			now.key = mix(mix(ON, now.key, 1 - k), OUT, k * k)
			now.shut = if now.shut > 0 then math.max(0.01, now.shut - dt * 4) else 0
			if since > 0.44 then
				letGo(w, now)
				h = nil
				ends(0.8)
				return
			end
		elseif phase == "stays" then
			-- it goes along, and bears down a little at each of his steps; other feet walk in them
			now.key = mix(DOWN, ON, smooth(since / 0.5))
			now.low *= math.exp(-dt * 7)
			for i = #steps, 1, -1 do
				steps[i] -= dt
				if steps[i] <= 0 then
					table.remove(steps, i)
					now.low = 0.05
					local back = eye.Position - Vector3.new(eye.LookVector.X, 0, eye.LookVector.Z).Unit * 2
					w.say("BareStep", Vector3.new(back.X, w.feet().Y, back.Z), 0.6, 0.95)
				end
			end
			if w.speed() > 19 then
				go("torn")
				w.say("Whoosh", hand(), 0.5, 1.2)
				w.say("Breath", "behind", 1, 0.8)
			else
				-- (its time runs from when he turns to go)
				if math.abs(wrap(yawOf(eye) - from)) < math.rad(35) and w.speed() < 2 and since < 4 then
					pressed = since
				end
				if since - pressed > STAYS then
					go("grips")
					w.rumble(0.8)
					w.say("BreathIn", ear, 1, 0.75)
					for i = 1, 3 do
						r:at(r.t + 0.07 * i, function()
							w.say("Neck", hand(), 0.4, 1.2 + 0.1 * i)
						end)
					end
					if not w.calm then
						w.kick(Vector3.new(0.05 * side, -0.09, 0), 0.4)
					end
				end
			end
		elseif phase == "torn" then
			local k = since / 0.2
			now.key = mix(ON, OUT, math.min(1, k * k))
			now.shut = math.max(0.01, 1 - k)
			if k >= 1 then
				letGo(w, now)
				h = nil
				ends(1)
				return
			end
		elseif phase == "grips" then
			now.key = mix(ON, DOWN, math.min(1, since / 0.12))
			now.hard = math.min(1, since / 0.12)
			if since > 0.42 then
				gonein(0.4)
				return
			end
		end
		if h then
			draw(w, h, dt)
		end
	end)
end

--==========================================================================
-- THE SECOND TIME, AND THE FOURTH: NO HAND
--==========================================================================
local function only(w: Fright.World, r: Reel.Reel, place: Place, side: number, gone: number, goes: boolean)
	local ear = if side > 0 then "right" else "left"
	local pull = pullOf(w, place, w.now())
	r:always(function()
		w.hush(false)
	end)
	r:at(0, function()
		w.hush(true)
	end)
	r:at(math.max(0, BREATH + 0.2 - gone), function()
		w.say("BreathIn", ear, 1, 0.92)
	end)
	r:when(0.3, 12, function()
		local p = pull()
		return p.state == "let go" or (p.state == "done" and p.stops <= -0.25)
	end, function()
		r:cut()
		local eye = w.eye()
		local feet = w.feet()
		local back = Fright.turned(-(eye.LookVector * flat).Unit, 12 * side)
		if pull().state == "let go" or not goes then
			r:at(0.1, function()
				clods(w, feet + back * 2 + UP * 3)
			end)
			r:ends(1.4)
			return
		end
		-- somebody goes away
		local free = w.cast(feet + UP * 2, back * 15)
		local far = if free then free.far - 1 else 14
		local quiet = false
		for i = 0, 5 do
			local at = feet + back * math.min(far, 1.8 + 2.1 * i)
			r:at(0.05 + 0.4 * i, function()
				if quiet then
					return
				end
				if Fright.sees(w, at + UP * 2, 42) then
					quiet = true -- he has turned round. It stands still. There is nobody.
					return
				end
				w.say("BareStep", at, 1 - 0.1 * i, 0.9)
			end)
		end
		r:ends(3)
	end, function() end)
end

--==========================================================================
function Shoulder.begin(w: Fright.World, spot: any?): Reel.Reel?
	local place: Place = spot or { key = "", mark = nil, hold = nil }
	local gone = if place.hold then w.now() - place.hold.since else 0
	local which = w.seen % 4
	-- (not over the shoulder of somebody who sits on his heels)
	if gone > LATE + 0.2 or w.eye().Position.Y - w.feet().Y < 3.6 then
		return nil
	end
	local side = if which == 3 then -1 else 1
	if not room(w, side) then
		side = -side
		if not room(w, side) then
			return nil
		end
	end
	local r = Reel.new()
	if which == 0 or which == 2 then
		local s = w.shades.body("dead_buried")
		if not s then
			return nil
		end
		lays(w, r, place, s, side, gone, which == 2)
	else
		only(w, r, place, side, gone, which == 1)
	end
	return r
end

return Shoulder :: Fright.Module
