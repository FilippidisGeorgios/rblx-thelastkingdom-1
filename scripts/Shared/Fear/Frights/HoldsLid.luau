--!strict
--[[
	Frights.HoldsLid (2026-12-30)
	IT HOLDS THE LID. The third chest of a visit, in one of the small rooms behind a hole. He takes hold of its lid as he has done with the
	others; and there is somebody in it. The hold is no longer than it was, it opens when it is done, and what is his lies in it. That is
	all that lies in it.

	THE FIRST TIME: IT HOLDS IT SHUT.
	    0.00     (of the hold) nails, twice, on the inner side of the wood
	    0.24     the lid comes up by a finger, as it should. 0.46: it is pulled shut
	    0.56     it comes up farther. Under it is black; fingers come out of the black, and a grey hand lies over the edge
	    0.67     that one pulls, and he pulls: the lid trembles between them
	    0.90     it is shut, with a blow
	    1.00     it opens, as every chest does. Linen, and nobody
	    +1.60    something trickles in it. On the inner side of the lid are four fresh scratches, side by side
	    When he has crept into the hole the lid falls shut behind him; and something scratches on it, once.

	THE SECOND TIME: IT LOOKS OUT. His hand has hardly touched it when the lid goes up by itself, no farther than a hand is wide. In the black
	under it is a face, and it looks at him; it breathes, and lays itself to one side. Then it goes down, and the lid with it; it is shut;
	and it opens, and there is nobody.

	THE THIRD TIME: IT SHUTS IT. Nails, and nothing more: it opens, he takes what is his. When he has turned away, wood creaks behind him.
	Whoever looks round: the lid has come down a little, and out of the linen stands an arm, straight up, the hand open. It does not move.
	Then it leans back to the edge, the fingers close round it, and it draws the lid shut over itself. (Before one who does not turn away
	the lid comes down a little by itself and stops; and then the arm comes up, the fingers first.)

	WHOEVER LETS GO: what is up goes down, and then it scratches in there, slowly. Whoever takes hold again has the last pull once more.

	With less motion nothing jerks and nothing strikes: the lid gives a little, the hand lies on its edge, and it sinks back; and what
	falls shut does so in its own time. If one of the big frights waits for this room (`room`, `hole`) this one is over as soon as he
	turns round. It is only on his own screen: for a friend beside him the lid is still until it opens.

	Location: ReplicatedStorage.Shared.Fear.Frights.HoldsLid
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fear = script.Parent.Parent
local Arms = require(Fear.Arms)
local Fright = require(Fear.Fright)
local Motion = require(ReplicatedStorage.Shared.Anim.FixtureMotion)
local Reel = require(Fear.Reel)
local Rooms = require(script.Parent.LooksIn) :: any

local HoldsLid = {}

local UP = Vector3.yAxis
local WHO = "dead_buried"
local BEFORE = 2 -- so many chests have been opened before this one
local LATE = 0.35 -- seconds: a hand that has lain on it for longer is not answered any more
local GONE = 9.5 -- studs from it: he is in the hole
local THICK = 0.105 -- studs: the wood of the lid
local HALF = 62 -- degrees: an arm that stands up out of the linen reaches the edge of a lid that has come down so far
local RAW = Color3.fromRGB(176, 141, 98) -- fresh wood

--==========================================================================
-- THE CHEST
--==========================================================================
type Chest = {
	name: string, -- as the prompt over it is called
	thing: Instance,
	hinge: CFrame, -- its lid turns about the X of this
	full: number, -- degrees, when it is open
	way: number, -- 1, -1: which way it turns
	lid: { [BasePart]: CFrame }, -- how each piece of the lid lies to the hinge while it is shut
	wood: BasePart,
	top: CFrame, -- the chest's own space: X along the hinge, Y up from the rim, Z from the hinge to him
	deep: number, -- from the hinge to the edge he takes hold of
}

local function chestOf(w: Fright.World, name: string): Chest?
	local n = string.match(name, "^Pocket(%d+)$")
	local thing = if n then w.find("Marks.pocket" .. n) else nil
	local lid = if thing then thing:FindFirstChild("Lid") else nil
	if not (thing and lid) or thing:GetAttribute("Turned") then
		return nil
	end
	local hinge = thing:GetAttribute("Hinge")
	local wood = lid:FindFirstChild("ChestLid_Wood") or lid:FindFirstChildWhichIsA("BasePart")
	if typeof(hinge) ~= "CFrame" or not (wood and wood:IsA("BasePart")) then
		return nil
	end
	local far = hinge:PointToObjectSpace(wood.Position).Z
	if math.abs(far) < 0.3 then
		return nil
	end
	local out = Vector3.new(hinge.ZVector.X, 0, hinge.ZVector.Z).Unit * math.sign(far)
	local full = tonumber(thing:GetAttribute("Full")) or 100
	local c: Chest = {
		name = name,
		thing = thing,
		hinge = hinge,
		full = math.abs(full),
		way = if full < 0 then -1 else 1,
		lid = {},
		wood = wood,
		top = CFrame.fromMatrix(hinge.Position, UP:Cross(out), UP, out),
		deep = math.abs(far) * 2,
	}
	for _, p in lid:GetChildren() do
		if p:IsA("BasePart") then
			c.lid[p] = hinge:ToObjectSpace(p.CFrame)
		end
	end
	return c
end

--==========================================================================
-- WHAT IT IS PLAYED WITH
--==========================================================================
type Set = {
	w: Fright.World,
	r: Reel.Reel,
	c: Chest,
	which: number, -- 1 it holds it shut, 2 it looks out, 3 it shuts it
	since: number, -- when he took hold of it
	held: number, -- and when he was last seen to hold it
	deg: number, -- so far this fright has opened the lid
	mine: boolean, -- it lies where this fright has laid it, not where the chest's own clock wants it
	arm: Arms.Arm?,
	shown: string?, -- what is seen of him: "Right", "Left": an arm; "Head"
	black: Part, -- what is under the lid: nothing
	lines: { { part: Part, lies: CFrame } }, -- the scratches, as they lie to the hinge while it is shut
	x: number, -- where along the lid it happens
}

local function at(s: Set, x: number, y: number, z: number): Vector3
	return s.c.top * Vector3.new(x, y, z)
end

-- In the wood of the lid, on its inner side.
local function inside(s: Set): Vector3
	return at(s, s.x, 0.2, s.c.deep * 0.6)
end

local function glue(s: Set)
	local turned = s.c.wood.CFrame * s.c.lid[s.c.wood]:Inverse()
	for _, l in s.lines do
		l.part.CFrame = turned * l.lies
	end
end

-- The lid stands open by `deg`.
local function lay(s: Set, deg: number)
	s.deg = deg
	local turned = s.c.hinge * CFrame.Angles(math.rad(deg * s.c.way), 0, 0)
	for p, lies in s.c.lid do
		p.CFrame = turned * lies
	end
	glue(s)
end

-- What is seen of the one who lies in it.
local function show(s: Set, what: string?)
	if s.arm and s.shown ~= what then
		s.shown = what
		Arms.bare(s.arm, if what then { what } else {})
	end
end

-- A new chapter. The scratches go with the lid, whoever moves it; and nothing of this waits for ever.
local function chapter(s: Set)
	s.r:cut()
	s.r:during(0, 80, function(k)
		glue(s)
		if k >= 1 then
			s.r:stop()
		end
	end)
end

-- Four of them, side by side, as one hand makes them: thin plates on the hollow of the lid, which is half an ellipse.
local function scratches(s: Set)
	local c, random = s.c, s.w.random
	local size = c.wood.Size
	local low = c.top:PointToObjectSpace(c.wood.Position).Y - size.Y / 2
	local middle = Vector3.new(0, low, c.deep / 2)
	-- (`a`: degrees from its front edge over the crown)
	local function skin(x: number, a: number): Vector3
		return middle + Vector3.new(x, (size.Y - THICK) * math.sin(math.rad(a)), (size.Z / 2 - THICK) * math.cos(math.rad(a)))
	end
	for i = 1, 4 do
		local x = -s.x * 0.7 + (i - 2.5) * 0.12 -- (beside the place where its hand comes)
		local from, to = 42 + random:NextNumber(-4, 4) + math.abs(i - 2.4) * 5, 122 + random:NextNumber(-12, 6)
		local last = skin(x, from)
		for j = 1, 3 do
			local p = skin(x + 0.05 * j, from + (to - from) * j / 3)
			local along, mid = (p - last).Unit, (p + last) / 2
			local out = ((middle + Vector3.new(mid.X, 0, 0)) - mid).Unit
			out = (out - along * out:Dot(along)).Unit
			local line = Instance.new("Part")
			line.Name = "Scratch"
			line.Anchored = true
			line.CanCollide, line.CanQuery, line.CanTouch, line.CastShadow = false, false, false, false
			line.Material = Enum.Material.Wood
			line.Color = RAW
			line.Size = Vector3.new(({ 0.036, 0.056, 0.028 })[j], (p - last).Magnitude + 0.02, 0.015)
			line.Parent = s.black.Parent
			table.insert(s.lines, { part = line, lies = c.hinge:ToObjectSpace(c.top * CFrame.fromMatrix(mid, along:Cross(out), along, out)) })
			last = p
		end
	end
	glue(s)
end

--==========================================================================
-- THE ONE IN IT
--==========================================================================
-- Its hand at the edge of the lid, wherever that is: the fingers go up before the wood, the palm lies on it. `out` 0..1: so far it has come
-- out from under it. `tight`: -1 the fingers spread .. 1 a fist. `risen` 0..1: the whole arm comes up out of the linen, straight, and then
-- leans to the edge.
local function hooks(s: Set, out: number, tight: number, risen: number?)
	local a, c, k = s.arm, s.c, math.clamp(out, 0, 1)
	if not a then
		return
	end
	local turn = math.rad(s.deg)
	local up, before = Vector3.new(0, math.cos(turn), -math.sin(turn)), Vector3.new(0, math.sin(turn), math.cos(turn))
	local standing, rise = math.clamp((s.deg - 20) / (HALF - 20), 0, 1), risen or 1
	-- (its shoulder is always under the linen; under a lid that is nearly shut it lies deeper, and nearer to him)
	local shoulder = Vector3.new(s.x, -0.9 + 0.48 * standing, 1.05 - 0.5 * standing) - UP * 2.3 * (1 - Arms.smooth(rise / 0.7))
	a.mouth = c.top * shoulder
	a.deep = 0
	a.s.k = 0.95 -- (Walkers.lead: no hand goes farther than twice that)
	Arms.place(a)
	-- (over the edge of one that stands open it comes from the hollow side, and only the fingers go round it)
	local palm = Vector3.new(s.x, 0, 0) + before * (c.deep + 0.12 - 0.24 * standing) + up * (0.06 - 0.16 * standing)
	-- (through the gap it comes with the fingers first, and they bend up over the edge when they are out)
	palm = Vector3.new(s.x, before.Y * c.deep * 0.45, c.deep - 0.6):Lerp(palm, k)
	local bends = Arms.smooth((rise - 0.6) / 0.4)
	palm = (shoulder + UP * 1.85):Lerp(palm, bends)
	local points = Vector3.new(0, 0.3, 1):Lerp(up, Arms.smooth((k - 0.45) / 0.55))
	local where, fingers = c.top * palm, c.top:VectorToWorldSpace(UP:Lerp(points, bends).Unit)
	Arms.lead(a, a.side, where, where + fingers * 2, tight, c.top:VectorToWorldSpace(Vector3.new(0, 0.55 - 0.55 * standing, -1)))
	if standing == 0 and k > 0.9 then
		-- (flat on the wood)
		local h = a.s.hands[a.side]
		h.at, h.fingers, h.palm = where, fingers, c.top:VectorToWorldSpace(-before)
	end
end

-- Its face, half out of the black and beside the hasp, where he sees it under the lid. `k` 0..1: so far it has come up.
local function face(s: Set): Vector3
	return Vector3.new(0.5 * math.sign(s.x), 0.1, s.c.deep * 0.66)
end

local function looksOut(s: Set, k: number, askew: number)
	local a, c = s.arm, s.c
	if not a then
		return
	end
	local b, w = a.s, s.w
	local where = c.top * (face(s) - Vector3.new(0, 0.75, 0.2) * (1 - k))
	local root = if b.root then b.root.CFrame else b.real or b.at
	local stands = CFrame.lookAt(where, w.eye().Position).Rotation
	b.hands, b.bow, b.stare, b.tilt = {}, 0, 1, askew
	b.real = stands + (where - stands:VectorToWorldSpace(root:PointToObjectSpace(w.shades.head(b))))
end

-- So far the lid has to stand open for its eyes to be seen under it: the steeper he looks down, the farther.
local function wide(s: Set): number
	local at, eye = face(s), s.c.top:PointToObjectSpace(s.w.eye().Position)
	return math.clamp(11 + 16 * (eye.Y - at.Y) / math.max(0.1, eye.Z - at.Z), 15, 30)
end

--==========================================================================
-- WHEN IT HAS OPENED
--==========================================================================
local function away(s: Set): boolean
	return Fright.unseen(s.w, at(s, 0, 0.6, s.c.deep / 2))
end

local function knock(s: Set, share: number)
	s.w.say("KnockWood", at(s, 0, 0, s.c.deep), share)
end

-- There is nothing more to come. What has been put into the world goes when he does not look; and a lid that has fallen shut stands open
-- again, as the server knows it. (If he looks at it for so long, it comes up by itself.)
local function peace(s: Set, from: number)
	local w, r = s.w, s.r
	r:when(from, from + 30, function()
		return away(s)
	end, function()
		r:stop()
	end, function()
		local far = if s.mine then s.c.full - s.deg else 0
		chapter(s)
		if far > 1 then
			w.say("Creak", at(s, 0, 0, 0), 0.6)
		end
		r:during(0, 1.6, function(k)
			if far > 1 then
				lay(s, s.c.full - far * (1 - Arms.smooth(k)))
			end
		end)
		r:at(1.6, function()
			r:stop()
		end)
	end)
end

-- It lies shut again: by itself, or drawn by that hand.
local function hasShut(s: Set, t: number, again: string)
	local w, r = s.w, s.r
	r:at(t, function()
		lay(s, 0)
		show(s, nil)
		knock(s, if w.calm then 0.6 else 1.15)
		if (w.feet() - s.c.top.Position).Magnitude < 7 then
			Fright.strike(w, 0.9, 0.4, 0.6)
		end
	end)
	r:at(t + 1.5, function()
		w.say(again, inside(s), 1.2)
		w.hush(false)
	end)
	peace(s, t + 2.2)
end

-- He is in the hole, and it falls shut behind him.
local function falls(s: Set)
	local w, r, full = s.w, s.r, s.c.full
	chapter(s)
	s.mine = true
	local slow = if w.calm then 1.6 else 1
	w.say("Creak", at(s, 0, 1, 0), 0.6).stop(0.5)
	r:during(0, Motion.LID_SHUT_KNOCK * slow, function(_, t)
		lay(s, Motion.lidShut(math.min(t / slow, Motion.LID_SHUT_KNOCK), full))
	end)
	hasShut(s, Motion.LID_SHUT_KNOCK * slow, "ScratchOne")
end

local function draws(s: Set)
	local w, r, from = s.w, s.r, s.deg
	chapter(s)
	local long = if w.calm then 1.5 else 0.6
	r:during(0, long, function(k)
		lay(s, from * (1 - (if w.calm then Arms.smooth(k) else k * k)))
		show(s, if s.arm and s.deg > 3 then s.arm.side else nil)
		hooks(s, (s.deg - 4) / 9, 0.7)
	end)
	hasShut(s, long, "Scratch")
end

-- An arm out of the linen. `there`: he has turned away; the lid has come down a little behind him, and the arm stands there, straight up, its
-- hand open. It does not move until he has seen it; then it leans back to the edge, and the fingers close. If he does not turn away the
-- lid comes down so far by itself; it stops; and the arm rises before his eyes.
local function shuts(s: Set, there: boolean)
	local w, r, a, full = s.w, s.r, s.arm, s.c.full
	if not a then
		peace(s, 0)
		return
	end
	chapter(s)
	s.mine = true
	s.deg = full
	w.hush(true)
	local sinks, rises = 1.2, 1.7
	local comes = if there then 0 else rises + 1.2
	local seen: number? = nil
	r:at(if there then 0.3 else 0, function()
		w.say("Creak", at(s, 0, 0, 0), 0.8).stop(sinks)
	end)
	r:during(0, 20, function(_, t)
		lay(s, if there then HALF else full + (HALF - full) * Arms.smooth(t / sinks))
		show(s, if there or t > rises then a.side else nil)
		local since = if not there then t - comes + 0.8 elseif seen then t - seen else 0
		local risen = if there then 0.62 + 0.38 * Arms.smooth((since - 0.45) / 0.35) else (t - rises) / (comes - rises)
		hooks(s, 1, -0.7 + 1.4 * Arms.smooth((since - 0.8) / 0.16), risen)
	end)
	if not there then
		r:at(rises, function()
			w.say("Grains", inside(s), 1.2)
		end)
	end
	r:when(comes + 0.45, comes + (if there then 3 else 0.5), function()
		return there and Fright.sees(w, at(s, s.x, 1, 0.7), 38)
	end, function()
		seen = r.t
		r:at(r.t + 1.2, function()
			draws(s)
		end)
	end, function()
		draws(s)
	end)
end

local function opens(s: Set)
	local w, r = s.w, s.r
	chapter(s)
	lay(s, 0)
	s.mine = false
	s.black.Transparency = 1
	show(s, nil)
	r:at(1.6, function()
		w.hush(false)
		w.say("Grains", inside(s), 1.2)
	end)
	local function gone(): boolean
		return ((w.feet() - s.c.top.Position) * Vector3.new(1, 0, 1)).Magnitude > GONE
	end
	-- (by then the server has opened it, and its own motion is over: Motion.LID)
	local stands = Motion.LID + 0.4
	r:at(stands, function()
		if s.c.thing:GetAttribute("Turned") ~= true or w.card("room") or w.card("hole") then
			peace(s, stands)
		elseif s.which == 3 then
			r:when(stands, stands + 2.6, function()
				return away(s)
			end, function()
				if gone() then
					falls(s)
				else
					shuts(s, true)
				end
			end, function()
				shuts(s, false)
			end)
		else
			r:when(stands, 45, gone, function()
				falls(s)
			end, function()
				chapter(s)
				peace(s, 0)
			end)
		end
	end)
end

--==========================================================================
-- WHILE HE HOLDS IT
--==========================================================================
-- { second of the hold, degrees the lid is open }
type Way = { { number } }
local PULLS: Way = { { 0.24, 0 }, { 0.34, 8 }, { 0.4, 8 }, { 0.46, 0 }, { 0.56, 0 }, { 0.66, 13 }, { 0.82, 12 }, { 0.9, 0 } }
local LAST: Way = { { 0.2, 0 }, { 0.34, 14 }, { 0.8, 11 }, { 0.9, 0 } }
local GIVES: Way = { { 0.2, 0 }, { 0.45, 10 }, { 0.6, 10 }, { 0.92, 0 } } -- (less motion)
local LIFTS: Way = { { 0.05, 0 }, { 0.32, 1 }, { 0.78, 1.05 }, { 0.95, 0 } } -- (times `wide`)

-- `soft`: it goes down slowly too, and is not pulled.
local function along(way: Way, t: number, soft: boolean): number
	for i = 2, #way do
		local a, b = way[i - 1], way[i]
		if t < b[1] then
			local k = math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
			return a[2] + (b[2] - a[2]) * (if b[2] < a[2] and not soft then k * k else Arms.smooth(k))
		end
	end
	return way[#way][2]
end

local function done(s: Set): boolean
	local o = s.w.opened()
	return (o ~= nil and o.name == s.c.name and o.since >= s.since) or s.c.thing:GetAttribute("Turned") == true
end

-- His hand is not on it any more. (A prompt says that the hand has gone a moment BEFORE it says that it is done: so not at once.)
local function letGo(s: Set): boolean
	local hold, now = s.w.hold(), s.w.now()
	if hold and hold.name == s.c.name then
		s.held = now
	end
	return now - s.held > 0.12
end

local function takes(s: Set, again: boolean)
	local w, r = s.w, s.r
	chapter(s)
	s.mine = true
	s.black.Transparency = 0
	local late = w.now() - s.since -- (a place is asked five times a second: he holds it for so long already)
	local function of(second: number, fn: () -> ())
		r:at(math.max(0, second - late), fn)
	end
	local looks, soft = s.which == 2, w.calm or s.which == 2
	if not looks then
		for _, second in { 0, 0.13 } do
			r:at(second, function()
				w.say("Nails", inside(s), 1)
			end)
		end
	end
	if s.which < 3 then
		local way = if looks then LIFTS elseif w.calm then GIVES elseif again then LAST else PULLS
		-- what one hears of the lid
		for i = 2, #way do
			local a, b = way[i - 1], way[i]
			if a[2] == 0 and b[2] > 0 then
				of(a[1], function()
					w.say(if soft then "Creak" else "Squeal", at(s, 0, 0, 0), 0.8).stop(0.35)
				end)
			elseif b[2] == 0 and a[2] > 0 then
				of(b[1], function()
					local last = i == #way
					knock(s, if soft then 0.4 elseif last then 1.15 else 0.7)
					w.hush(true)
					if not soft then
						w.kick((s.c.top.Position - w.eye().Position).Unit * (if last then 0.09 else 0.04), 0.12)
						w.rumble(if last then 0.8 else 0.4)
					end
				end)
			end
		end
		if looks then
			of(0.5, function()
				w.say("Breath", s.c.top * face(s), 1.2)
			end)
		end
		local comes, gap = if again then 0.26 elseif w.calm then 0.36 else 0.6, if looks then wide(s) else 1
		r:during(0, 1.2, function(_, t)
			local h = t + late
			local deg = along(way, h, soft) * gap
			if looks then
				lay(s, math.min(deg, t * 160))
				looksOut(s, Arms.smooth((h - 0.08) / 0.22) * (1 - Arms.smooth((h - 0.78) / 0.15)), 6 + 24 * Arms.smooth((h - 0.44) / 0.26))
				show(s, if s.deg > 1.5 then "Head" else nil)
				return
			end
			local pulls = math.clamp((h - comes) / (if soft then 0.16 else 0.07), 0, 1)
			lay(s, deg + (if soft then 0 else pulls * math.min(1, deg / 6) * (0.9 * math.sin(h * 83) + 0.6 * math.sin(h * 57))))
			-- (and it is gone from the edge when that comes down on the wood)
			pulls = math.min(pulls, if h > comes + 0.15 then math.clamp((s.deg - 1) / 6, 0, 1) else 1)
			hooks(s, pulls, 0.2)
			show(s, if s.arm and pulls > 0.1 and s.deg > 2 then s.arm.side else nil)
		end)
	end
	-- and what comes of it
	r:when(0, 6, function()
		return done(s)
	end, function()
		opens(s)
	end)
	r:when(0, 6, function()
		return letGo(s)
	end, function()
		-- what is up goes down, and it is there still
		local from, long = s.deg, if s.deg < 0.5 then 0 elseif soft then 0.4 else 0.07
		chapter(s)
		r:during(0, long, function(k)
			lay(s, from * (1 - (if soft then Arms.smooth(k) else k * k)))
			if looks then
				looksOut(s, 1 - k, 30)
			elseif s.shown then
				hooks(s, (s.deg - 1) / 6, 0.6)
			end
		end)
		r:at(long, function()
			lay(s, 0)
			show(s, nil)
			if from >= 0.5 then
				knock(s, if soft then 0.4 else 1)
			end
		end)
		r:at(long + 1.1, function()
			w.say(if looks then "Breath" else "Scratch", inside(s), 1)
			w.hush(false)
		end)
		r:when(long, 9, function()
			local hold = w.hold()
			return hold ~= nil and hold.name == s.c.name
		end, function()
			s.since, s.held = (w.hold() :: Fright.Hand).since, w.now()
			takes(s, true)
		end, function()
			r:stop()
		end)
	end, function()
		r:stop()
	end)
end

--==========================================================================
-- WHEN
--==========================================================================
-- How many chests stand open already.
local function open(w: Fright.World): number
	local n = 0
	for i = 1, 5 do
		local chest = w.find("Marks.pocket" .. i)
		n += if chest and chest:GetAttribute("Turned") then 1 else 0
	end
	return n
end

function HoldsLid.spot(w: Fright.World): any?
	local hold = w.hold()
	if not hold or w.now() - hold.since > LATE or not string.match(hold.name, "^Pocket%d+$") or open(w) < BEFORE then
		return nil
	end
	return if chestOf(w, hold.name) then { key = hold.name } else nil
end

-- Nothing else begins while he is in the room of the chest that may be the one.
function HoldsLid.waits(w: Fright.World): boolean
	return open(w) >= BEFORE and Rooms.waits(w)
end

function HoldsLid.begin(w: Fright.World, _: any?): Reel.Reel?
	local hold = w.hold()
	local c = if hold then chestOf(w, hold.name) else nil
	if not (hold and c) then
		return nil
	end
	local which = w.seen % 3 + 1
	if which == 3 and (w.card("room") or w.card("hole")) then
		which = 1
	end
	local arm = Arms.new(w, WHO, c.top * Vector3.new(0, -0.9, 1), c.top.ZVector, w.eye().Position)
	if not arm then
		which = 1 -- (no body is free: the lid does it alone)
	end
	local r = Reel.new()
	local black = Instance.new("Part")
	-- (beside the hasp, on the side where he stands)
	local x = c.top:PointToObjectSpace(w.feet()).X
	local s: Set = {
		w = w,
		r = r,
		c = c,
		which = which,
		since = hold.since,
		held = w.now(),
		deg = 0,
		mine = true,
		arm = arm,
		shown = "?",
		black = black,
		lines = {},
		x = (if x < 0 then -1 else 1) * math.clamp(math.abs(x) * 0.6, 0.36, 0.7),
	}
	r:always(function()
		if s.mine then
			lay(s, if c.thing:GetAttribute("Turned") then c.full else 0)
		end
		w.hush(false)
		for _, l in s.lines do
			l.part:Destroy()
		end
		black:Destroy()
		if arm then
			Arms.away(w, arm)
		end
	end)
	show(s, nil)
	black.Name = "Black"
	black.Anchored, black.CanCollide, black.CanQuery, black.CanTouch, black.CastShadow = true, false, false, false, false
	black.Material = Enum.Material.Neon -- (black Neon is black in any light: a hole)
	black.Color = Color3.new()
	black.Size = Vector3.new(c.wood.Size.X - 0.26, 0.02, c.deep - 0.18)
	black.CFrame = c.top * CFrame.new(0, -0.05, c.deep / 2)
	black.Parent = w.shades.folder()
	scratches(s)
	takes(s, false)
	return r
end

return HoldsLid :: Fright.Module
