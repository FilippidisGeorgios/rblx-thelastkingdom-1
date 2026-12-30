--!strict
--[[
	Frights.TiredEyes (2026-12-30)
	THEN I CLOSED MY EYES. Tom Hollis wrote it on his page: "I watched him till dawn. Then I closed my eyes." He who hunts in the
	King's Wood stands as long as somebody looks at him, and nobody can look for ever: after seven seconds he has one breath in which
	he walks although they look (Server/Domain/HuntsmanBrain, `Gutter`). This is how that breath feels. They hold him with their eyes,
	and their eyes will not stay open.

	    3.0 s   the lids sink a third of the way, as those of somebody who has watched for two nights; at 4.1 they start, and are awake
	    4.7     lower: his face is gone, only his hands are left. They start. He stands where he stood
	    6.4     the wind goes silent. The lids come down and stay down, all but a slit; who lifts his chin still has him in it
	    7.5     `Gutter` counts up on his model: SHUT. The lantern is out, and in the silence he takes his steps (they are his own)
	    8.5     he stands again. The lids come up as they always do, from below: his feet, his hands. There they stop. Then they start
	            wide open, and it is his face, and nearer. (If he crouches it is his face that is in the slit, and they start at once)

	The second time in one night only the lower one comes before it. From the third time on none does: only the last, and they fight it.

	HOW IT ENDS, EACH TIME
	  they look away        the lids are up at once. That is the rest their eyes wanted, and that is when he walks
	  a friend holds him    his seconds count (the server counts them too). Nobody's lids sink but theirs who look at him; when the
	                        breath comes, everybody who has him before them blinks
	  he is not to come     (they stand in a fire's light, or he is on his way off): the lids come up again by themselves

	THE LIDS ARE NEVER SHUT BUT IN THAT BREATH. While it lasts every screen takes him off the picture and stands him anew when he has
	come (Client/Controllers/HuntsmanController); the lids are down as long as he is off it, so nobody ever sees that he is. A clock
	of ours only makes them heavy, and half shut they change nothing: the server asks whither somebody faces (Shared/World/Sight), not
	how much they see. No key is taken, nobody is turned.

	With less motion nothing sinks and starts: the edges of the picture grow dark, slowly, and clear again.

	A thread: it lasts as long as they are in the wood, and does nothing at all but when he stands before them.

	Location: ReplicatedStorage.Shared.Fear.Frights.TiredEyes
]]

local Fear = script.Parent.Parent
local Config = require(Fear.Parent.Config)
local Sight = require(Fear.Parent.World.Sight)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local TiredEyes = {}

local LOOK_EVERY = 0.1 -- seconds between two looks whether they have him: as often as the server looks
local PACE = 0.93 -- the server counts a tenth of a second for each of its looks, and they lie a little farther apart
-- how long before the breath (seconds of the server's count) each of them begins
local FIRST, LOWER, LAST = 4.2, 2.65, 1.05
local ALONE = 1.9 -- (the last one, when no other came before it)
local AWAKE = 1.4 -- seconds: whoever has only just looked up is not tired, however long a friend has held him
local LATE = 1.7 -- so long after its moment the breath is not coming any more
local UP = 0.12 -- seconds in which they open when the look goes elsewhere
local DOWN = 0.08 -- and in which they shut
local LEAST, LONGEST = 0.2, 1.1 -- seconds they are shut, whatever he does
local GLIMPSE = 0.34 -- seconds in which a slit is open: his face is in it, and they start

-- How far the lids are down (0 open .. 1 shut: ViewController.lids) at which second; `start`: when they start out of it. At 0.38 the
-- upper one has covered a third of the picture, at 0.74 a face in the middle of it.
type Sinking = { points: { { number } }, start: number? }
local SINK: Sinking = { points = { { 0, 0 }, { 0.5, 0.2 }, { 0.6, 0.16 }, { 0.98, 0.37 }, { 1.1, 0.38 }, { 1.19, 0.02 }, { 1.32, 0.1 }, { 1.5, 0 } }, start = 1.1 }
local SINK_LOWER: Sinking = { points = { { 0, 0 }, { 0.38, 0.34 }, { 0.47, 0.28 }, { 0.86, 0.72 }, { 1.12, 0.76 }, { 1.2, 0.05 }, { 1.33, 0.2 }, { 1.5, 0 } }, start = 1.12 }
local SINK_LAST: Sinking = { points = { { 0, 0 }, { 0.3, 0.4 }, { 0.4, 0.33 }, { 0.75, 0.7 }, { 0.85, 0.64 }, { 1.15, 0.8 } } }
-- (whoever knows it by now fights it: up once more, and down again)
local SINK_ALONE: Sinking = { points = { { 0, 0 }, { 0.6, 0.5 }, { 0.72, 0.4 }, { 1.15, 0.74 }, { 1.28, 0.32 }, { 1.4, 0.4 }, { 1.9, 0.8 } } }
local SHUT: Sinking = { points = { { 0, 1 } } }
local WAKE: Sinking = { points = { { 0, 1 }, { 0.14, 0.86 }, { 0.5, 0.72 }, { 0.7, 0.76 }, { 0.8, 0.06 }, { 0.94, 0.2 }, { 1.25, 0 } }, start = 0.7 }

-- less motion: how dark the edges grow, one after another, and how quickly (a second)
local EDGES = { 0.16, 0.24, 0.34 }
local SLOWLY = 0.3

local FLAT = Vector3.new(1, 0, 1)

local function lidsAt(points: { { number } }, t: number): number
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if t < b[1] then
			return a[2] + (b[2] - a[2]) * Fright.ease((t - a[1]) / (b[1] - a[1]))
		end
	end
	return points[#points][2]
end

local function apart(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- How often the server has let him go so far.
local function breathsOf(m: Model): number
	local n = m:GetAttribute("Gutter")
	return if type(n) == "number" then n else 0
end

local function headOf(m: Model): BasePart?
	local head = m:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head else nil
end

function TiredEyes.begin(w: Fright.World): Reel.Reel?
	local forest = Config.get("Forest")
	local H = forest.Huntsman
	local after, within = H.Gutter.After, H.Gutter.Within
	local r = Reel.new()

	-- him, as they have him
	local him: Model? = nil
	local has, plain = false, false -- he is before them; and his face is
	local looked = 0
	local stared = 0 -- how long somebody has looked at him, as the server counts it
	local mine = 0 -- how long it was they
	local gutters = 0
	local breath = math.huge -- seconds since the server let him go
	-- the lids
	local cover, shown = 0, 0
	local state = "open" -- "sink", "last", "shut", "wake"
	local sinking: Sinking? = nil
	local from, since = 0, 0 -- how far down they were when it began, and how long ago that is
	local stage = 0 -- how many of them have come in this look
	local often = math.max(0, w.seen - 1) -- how often they have been through it (one visit may have passed without him)
	local hushed = false

	local function hush(on: boolean)
		if on ~= hushed then
			hushed = on
			w.hush(on)
		end
	end
	r:always(function()
		w.lids(0)
		hush(false)
	end)
	local function begin(what: string, how: Sinking?)
		state, sinking, from, since = what, how, cover, 0
	end
	-- (their own breath, a hand's breadth before their mouth)
	local function breathe(name: string, share: number, speed: number)
		local eye = w.eye()
		w.say(name, eye.Position + eye.LookVector * 0.6 - Vector3.new(0, 0.6, 0), share, speed)
	end

	--======================================================================
	-- WHAT IS SO
	--======================================================================
	local function look(m: Model)
		local eye, at, head = w.eye(), m:GetPivot(), headOf(m)
		has, plain = false, false
		if w.page() or not head or not Sight.has(H.See, eye.Position, eye.LookVector, at.Position) then
			return
		end
		for i, mark in Sight.marks(at, head.Position) do
			if not w.cast(eye.Position, mark - eye.Position) then
				has = true
				-- (they know nothing of his back in the dark: it is the two points of his eyes that they hold)
				plain = i == 1 and head.CFrame.LookVector:Dot((eye.Position - head.Position) * FLAT) > 0
				break
			end
		end
	end
	local function inFirelight(feet: Vector3): boolean
		if (w.facts.fires or 0) == 0 then
			return false
		end
		local marks = w.find("Marks")
		for _, f in forest.Fires do
			local mark = marks and marks:FindFirstChild("Fire_" .. f.id)
			if mark and mark:GetAttribute("Burns") and apart(f.at, feet) <= forest.Fire.Glow then
				return true
			end
		end
		return false
	end
	-- How long he has been looked at, by whomever: as the server reckons it (HuntsmanBrain.update).
	local function count(m: Model, dt: number)
		local at, feet = m:GetPivot().Position, w.feet()
		local held = m:GetAttribute("Frozen") == true
		local near = apart(at, feet)
		for _, o in w.others() do
			near = math.min(near, apart(at, o))
		end
		for _, h in H.Hides do
			if apart(h, at) < 4.5 then
				near = math.huge -- (where he waits when he has gone away nothing is counted)
			end
		end
		local counts = held and near <= within
		stared = if counts then stared + dt * PACE else math.max(0, stared - dt * (if held then 1 else 0.5))
		mine = if counts and plain and not inFirelight(feet) then mine + dt else math.max(0, mine - dt)
		if stared < after - FIRST - 0.6 then
			stage = 0
		end
	end

	--======================================================================
	-- THE LIDS
	--======================================================================
	-- Which of them is due?
	local function sink()
		if mine < AWAKE then
			return
		end
		if stared >= after - (if often >= 2 then ALONE else LAST) then
			begin("last", if often >= 2 then SINK_ALONE else SINK_LAST)
			hush(true)
			breathe("Breath", 0.8, 0.85)
		elseif stage < 1 and often == 0 and stared >= after - FIRST then
			stage = 1
			begin("sink", SINK)
			breathe("Breath", 0.5, 0.95)
		elseif stage < 2 and often <= 1 and stared >= after - LOWER then
			stage = 2
			begin("sink", SINK_LOWER)
		end
	end
	-- They start: the head comes up, air is drawn in. After the breath it is because of him.
	local function start()
		local wakes = state == "wake"
		breathe("BreathIn", if wakes then 1 else 0.6, 1.5)
		w.jolt(if wakes then 1.8 else 0.8, 0)
		if not wakes then
			return
		end
		hush(false)
		w.rumble(0.6)
		local head = him and headOf(him)
		local far = if head then apart(head.Position, w.feet()) else math.huge
		if head and far <= H.Sting.Full then
			w.say("Cry", head.Position, 0.8)
		elseif head and far <= H.Sting.Soft and often <= 2 then
			w.say("CrySoft", head.Position)
		end
	end
	-- Is his face in the lower half of the picture, where the slit is?
	local function faceLow(): boolean
		local head = him and headOf(him)
		local p = if head then w.eye():PointToObjectSpace(head.Position) else Vector3.zero
		return p.Z < 0 and p.Y < p.Z * 0.02
	end
	local function lids(gone: boolean, dt: number)
		since += dt
		if not has then
			if state ~= "open" then
				begin("open")
				hush(false)
			end
		elseif gone then
			if state ~= "shut" then
				begin("shut", SHUT)
			end
		elseif state == "shut" then
			begin("wake", WAKE)
		elseif state == "open" then
			sink()
		elseif state == "last" and stared > after + LATE then
			begin("open")
			hush(false)
			stared = -after -- (he is not to come: they are left in peace for a while)
		end

		local s = sinking
		if not s then
			cover = math.max(0, cover - dt / UP)
			return
		end
		if state == "wake" and s.start and since > GLIMPSE and since < s.start and faceLow() then
			since = s.start
		end
		cover = from + (lidsAt(s.points, since) - from) * math.min(1, since / DOWN)
		if state == "last" then
			cover += 0.02 * math.sin(since * 5) -- (they tremble)
		end
		if s.start and since >= s.start and since - dt < s.start then
			start()
		end
		if since >= s.points[#s.points][1] and (state == "sink" or state == "wake") then
			begin("open")
		end
	end
	-- Less motion: only the edges, and slowly.
	local function edges(gone: boolean, dt: number)
		local want = 0
		if has and gone then
			want = EDGES[3]
		elseif has and mine >= AWAKE and stared <= after + LATE and stared >= after - FIRST then
			want = if stared >= after - LAST then EDGES[2] else EDGES[1]
			if want == EDGES[2] and not hushed then
				breathe("Breath", 0.8, 0.85)
			end
		end
		hush(want >= EDGES[2])
		local step = dt * SLOWLY
		cover += math.clamp(want - cover, -step, step)
	end

	r:during(0, math.huge, function(_, _, dt)
		local hunter = w.hunting()
		local m = if hunter and hunter:IsA("Model") and hunter.Parent then hunter else nil
		if m ~= him then
			him = m
			gutters = if m then breathsOf(m) else 0
			stared, mine, stage, breath = 0, 0, 0, math.huge
			has, plain = false, false
		end
		local gone = false
		if m then
			looked -= dt
			breath += dt
			-- (whoever turns away is seen to do so at once)
			if looked <= 0 or (has and not Sight.has(H.See, w.eye().Position, w.eye().LookVector, m:GetPivot().Position)) then
				looked = LOOK_EVERY
				look(m)
			end
			count(m, dt)
			local n = breathsOf(m)
			if n > gutters and has then
				often += 1
				hush(true)
			end
			if n ~= gutters then
				gutters = n
				breath, stared, mine, stage = 0, 0, 0, 0
			end
			if breath < LONGEST then
				local head = headOf(m)
				local off = head ~= nil and head.LocalTransparencyModifier > 0.5
				gone = breath < LEAST or off or m:GetAttribute("Frozen") ~= true
				breath = if gone then breath else math.huge
			end
		end
		if w.calm then
			edges(gone, dt)
		else
			lids(gone, dt)
		end
		if math.abs(cover - shown) > 0.002 or (cover == 0 and shown ~= 0) then
			shown = cover
			w.lids(cover)
		end
	end)
	return r
end

return TiredEyes :: Fright.Module
