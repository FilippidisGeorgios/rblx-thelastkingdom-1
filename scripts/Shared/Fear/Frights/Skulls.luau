--!strict
--[[
	Frights.Skulls (2026-12-30)
	THEY ALL LOOK AT YOU. The lever in the room of bones is stiff: one stands before the wall for a second and a half with nothing but
	the wall to look at. In that time every skull of the room that is out of the picture turns its face to the one who pulls. The lever
	falls. Nothing. Then, at the left shoulder, something of bone rocks on a board and comes to rest: five faces on the shelf, a yard
	away, all turned to them, the last of them still rocking.

	A skull turns only while nobody sees it: whoever looks at one sees a dead thing that lies still. That is so until they have a shelf or
	the heap of thirty-eight before them, near. Then these do something, another thing at each visit:

	THE FIRST TIME: THEY LOOK AT WHAT IS BEHIND YOU.
	    0.00     a clatter of bone: all of them at once look PAST you, at something that stands beside you, just outside the
	             picture; the sounds of the place are gone
	    0.95     their faces go with it: it walks round behind you, three bare steps
	    2.55     they look at you again. No: at what is close behind you now
	    3.00     a breath, at the nape of the neck
	    turned   there is nobody. Only the heap, by the light of its own candle, and all of it looks at you

	THE SECOND TIME: THEY HAVE COME DOWN. The flame sinks; it is black for seven tenths of a second and bone runs over the floor from all
	sides; then the light is back, and the floor before you is full of them, row behind row, the first a yard from your feet, and every
	one looks up at you. Nearly two seconds; black; a clatter that runs away; they lie where they have always lain.

	THE THIRD TIME: THEY HAVE TURNED THEIR BACKS. Nothing but bare crowns, on every shelf. A second later they are thrown round, all at
	once, to your face.

	THE FOURTH TIME: ONE HAS FOLLOWED. At the lever nothing happens, wherever they look. Later, in a passage where there is no bone far and
	wide, something hollow rolls over the floor behind them. They go: it rolls after them. They stop: it rocks, and lies still. They turn
	round: one skull, alone, in the middle of the way, and it looks up at them. Whoever looks away has it behind them once more, and
	nearer. Then the flame sinks, it is black, bone is set upon bone; and before them stands a pillar of seven, as high as they are:
	the face at its top is at the height of their own. Black: it falls, and one of them rolls off into the dark, slower and slower.
	(Whoever never turns round has it in their way in the end.)

	From the second visit on the ten on the shelf in the hall of the gate, at the height of the eyes, may do what these did the first
	time, to somebody who looks at them for long.

	Whoever never looks round hears a little bone, and no more. For somebody who has asked for less motion nothing is thrown and nothing
	is black for long; what turns in the picture turns slowly.

	Location: ReplicatedStorage.Shared.Fear.Frights.Skulls
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local Skulls = {}

local LEVER = "Lever_lever_ossuary"

local REACH = 26 -- studs: the skulls that take part
local LINK = 1.35 -- studs: those that lie so near one another are one shelf, or one heap
local NEAR = 9 -- studs: from here on they do more than look
local OUT = math.cos(math.rad(62)) -- out of the picture, with some to spare
local EACH = 0.3 -- seconds from one look round to the next
local BACK = 0.52 -- radians: one that lies on its jaw can lean back no farther
local TAU = 2 * math.pi

type Skull = {
	part: BasePart,
	rest: CFrame, -- as it has always lain
	at: Vector3,
	yaw: number, -- how it looks now
	pitch: number,
	roll: number,
	tilt: number, -- each holds its head a little otherwise
	late: number, -- 0..1: some are slower than others
	moved: boolean,
}
type Group = { list: { Skull }, at: Vector3, top: Vector3, seen: number } -- a shelf or a heap; for how long they have had it before them

local function skull(w: Fright.World, p: BasePart): Skull
	local pitch, yaw, roll = p.CFrame:ToOrientation()
	local tilt = w.random:NextNumber(-0.1, 0.1)
	if w.random:NextNumber() < 0.2 then
		tilt *= 3
	end
	return { part = p, rest = p.CFrame, at = p.Position, yaw = yaw, pitch = pitch, roll = roll, tilt = tilt, late = w.random:NextNumber(), moved = false }
end

local function gather(w: Fright.World, near: Vector3): { Skull }
	local list: { Skull } = {}
	local bones = w.find("Bones")
	if bones then
		for _, p in bones:GetChildren() do
			if p.Name == "Skull" and p:IsA("BasePart") and (p.Position - near).Magnitude < REACH then
				table.insert(list, skull(w, p))
			end
		end
	end
	return list
end

local function groupsOf(list: { Skull }): { Group }
	local groups: { Group } = {}
	local taken: { [Skull]: boolean } = {}
	for _, first in list do
		if taken[first] then
			continue
		end
		taken[first] = true
		local g = { first }
		local sum, top = Vector3.zero, -math.huge
		local i = 1
		while i <= #g do
			local a = g[i]
			sum += a.at
			top = math.max(top, a.at.Y)
			for _, b in list do
				if not taken[b] and (a.at - b.at).Magnitude < LINK then
					taken[b] = true
					table.insert(g, b)
				end
			end
			i += 1
		end
		if #g >= 4 then
			local at = sum / #g
			table.insert(groups, { list = g, at = at, top = Vector3.new(at.X, top + 0.6, at.Z), seen = 0 })
		end
	end
	return groups
end

-- How one must lie to look at `point`: yaw and pitch.
local function toward(k: Skull, point: Vector3): (number, number)
	local to = point - k.at
	return math.atan2(-to.X, -to.Z), math.clamp(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), -0.2, BACK)
end

local function lay(k: Skull, yaw: number, pitch: number, rocks: number?)
	k.yaw, k.pitch, k.moved = yaw, pitch, true
	k.part.CFrame = CFrame.new(k.at) * CFrame.fromOrientation(pitch, yaw, k.roll + (rocks or 0))
end

local function back(k: Skull)
	k.moved, k.at = false, k.rest.Position
	k.pitch, k.yaw, k.roll = k.rest:ToOrientation()
	k.part.CFrame = k.rest
end

-- The shorter way round, from one yaw to another.
local function short(a: number): number
	return (a + math.pi) % TAU - math.pi
end

-- 0 to 1 as something goes that is thrown round: there in a seventh of a second, a little past it, and it comes to rest.
local function thrown(t: number): number
	return if t <= 0 then 0 else 1 - math.exp(-t * 9) * math.cos(t * 11)
end

-- A round thing that rocks on a board: from one side to the other, each time lower and sooner, and it knocks each time. (-1 to 1.)
local ROCKS = { 0, 0.28, 0.5, 0.67, 0.8, 0.9 }
local function rocking(t: number): number
	for i = 1, #ROCKS - 1 do
		local a, b = ROCKS[i], ROCKS[i + 1]
		if t >= a and t < b then
			return (if i % 2 == 1 then 1 else -1) * 0.6 ^ (i - 1) * math.sin((t - a) / (b - a) * math.pi)
		end
	end
	return 0
end

-- Where one can lie on the floor, under `p` (which is at the height of the eyes): not in a wall, nor behind a shelf.
local function floorAt(w: Fright.World, k: Skull, p: Vector3): Vector3?
	local y = w.ground(p)
	if not y or math.abs(y - w.feet().Y) > 1.2 then
		return nil
	end
	local at = Vector3.new(p.X, y + k.part.Size.Y * 0.48, p.Z)
	local eye = w.eye().Position
	local hit = w.cast(eye, at - eye)
	return if hit and hit.far < (at - eye).Magnitude - 0.8 then nil else at
end

-- It lies at `at` and looks at them.
local function set(k: Skull, at: Vector3, eye: Vector3)
	k.at, k.roll = at, k.tilt
	local yaw, pitch = toward(k, eye)
	lay(k, yaw, pitch)
end

local function hidden(w: Fright.World, at: Vector3): boolean
	local eye = w.eye()
	return eye.LookVector:Dot((at - eye.Position).Unit) < OUT
end

-- Well inside the picture.
local function before(w: Fright.World, at: Vector3): boolean
	local p = w.eye():PointToObjectSpace(at)
	return p.Z < -0.5 and math.abs(p.X) < -p.Z * 0.75 and math.abs(p.Y) < -p.Z * 0.75
end

-- One knock of bone.
local function knock(w: Fright.World, at: Vector3, share: number, i: number)
	w.say(if i % 3 == 1 then "Neck" else "Tick", at, share, w.random:NextNumber(0.85, 1.2))
end

--==========================================================================
-- WHERE
--==========================================================================
local lever: PVInstance? = nil
local leverAt: Vector3? = nil
local function theLever(w: Fright.World): (Instance?, Vector3?)
	if not (lever and lever.Parent) then
		local thing = w.find("Marks.lever_ossuary")
		lever = if thing and thing:IsA("PVInstance") then thing else nil
		leverAt = if lever then lever:GetPivot().Position else nil
	end
	return lever, leverAt
end

-- (a prompt that has no name of its own is known by where it hangs)
local function isLever(w: Fright.World, hand: Fright.Hand?): boolean
	if not hand then
		return false
	elseif hand.name == LEVER then
		return true
	end
	local _, at = theLever(w)
	return at ~= nil and (hand.at - at).Magnitude < 3.5
end

-- The shelf in the hall of the gate: its skulls lie at the height of the eyes, those of the other rooms lower.
local shelf: { BasePart } = {}
local shelfAt: Vector3? = nil
local shelfAsked = -math.huge
local lookedSince = 0

local function gateShelf(w: Fright.World): Vector3?
	local first = shelf[1]
	if first and first.Parent then
		return shelfAt
	end
	local now = w.now()
	if now >= shelfAsked and now - shelfAsked < 5 then
		return nil
	end
	shelf, shelfAt, shelfAsked = {}, nil, now
	local bones = w.find("Bones")
	local sum = Vector3.zero
	local floor = w.feet().Y
	local all: { Instance } = if bones then bones:GetChildren() else {}
	for _, p in all do
		if p.Name == "Skull" and p:IsA("BasePart") and p.Position.Y > floor + 4.4 and p.Position.Y < floor + 7 then
			table.insert(shelf, p)
			sum += p.Position
		end
	end
	if #shelf >= 6 then
		shelfAt = sum / #shelf
	end
	return shelfAt
end

function Skulls.spot(w: Fright.World): any?
	if w.seen % 4 == 3 then
		-- the lever was pulled, the bones are far behind, and they are in a passage with room before and behind them
		local a = w.around
		if not a or a.walls > 6 or a.behind < 8 or a.ahead < 9 or w.speed() < 2 then
			return nil
		end
		local thing, at = theLever(w)
		if thing and at and (at - w.feet()).Magnitude > 34 and (thing:GetAttribute("Turned") or thing:GetAttribute("At")) then
			return { key = "passage" }
		end
		return nil
	end
	if isLever(w, w.hold()) then
		return { key = "lever" }
	end
	if w.seen > 0 then
		local at = gateShelf(w)
		local now = w.now()
		if at and (at - w.eye().Position).Magnitude < NEAR and w.speed() < 9 and Fright.sees(w, at, 30) then
			if lookedSince == 0 or now < lookedSince then
				lookedSince = now
			elseif now - lookedSince > 0.7 then
				lookedSince = 0
				return { key = "gate", at = at }
			end
		else
			lookedSince = 0
		end
	end
	return nil
end

--==========================================================================
-- WHAT
--==========================================================================
--[[
	THE FOURTH TIME: one has followed. It is a copy, and so are the five that come to it: the bones themselves lie where they lie.
	It goes only while it is out of the picture; whoever turns round finds it lying there.
]]
local MANY = 7 -- one upon the other they are as high as a man's eyes
local AWAY = CFrame.new(0, -330, 0)

local function follows(w: Fright.World): Reel.Reel?
	local model = w.find("Bones.Skull")
	if not (model and model:IsA("BasePart")) or w.around.behind < 6 then
		return nil
	end
	local r = Reel.new()
	local all: { Skull } = {}
	r:always(function()
		for _, k in all do
			w.shades.drop(k.part)
		end
		w.hush(false)
	end)
	for _ = 1, MANY do
		local p = w.shades.copy(model)
		if p and p:IsA("BasePart") then
			p.CFrame = AWAY
			table.insert(all, skull(w, p))
		end
	end
	if #all < MANY then
		r:stop()
		return nil
	end
	w.hush(true)
	local one = all[1]
	local lies = false

	-- in the dark it is seven, one upon the other, before them, wherever they look just then
	local function pillar()
		r:cut()
		-- (for less motion the light only sinks, and slowly: what comes then comes when it is lowest)
		local LIGHT, AGAIN = if w.calm then 1.2 else 1.1, if w.calm then 4 else 2.75
		r:at(0, function()
			w.dark.dim(0.6, 0.12, 0.6, 0.35)
		end)
		r:at(0.45, function()
			w.dark.dim(0, LIGHT - 0.45, 0.08, 0.04)
		end)
		local foot: Vector3? = nil
		local way = Sense.level(w.eye().LookVector)
		-- (as high as they are themselves; for somebody who looks down at the one on the floor no higher than their picture)
		local many = MANY
		r:at(0.45, function()
			local up = math.asin(math.clamp(w.eye().LookVector.Y, -0.8, 0)) + math.rad(29)
			many = math.clamp(math.round((w.eye().Position.Y - w.feet().Y + 3.1 * math.tan(math.min(0, up))) / (one.part.Size.Y * 0.92)), 4, MANY)
		end)
		for i = 1, MANY do
			r:at(0.45 + i * 0.075, function()
				if i <= many then
					w.say("Tick", w.eye().Position + way * 3.6 - Vector3.new(0, 4.4 - i * 0.6, 0), 1.9, 0.85 + i * 0.06)
				end
			end)
		end
		r:at(LIGHT - 0.07, function()
			-- (at the last moment: where they look now, and as far on as they go in the time it takes them to stop)
			local eye = w.eye().Position
			way = Sense.level(w.eye().LookVector)
			local hit = w.cast(eye - Vector3.new(0, 1.5, 0), way * 10)
			local at = floorAt(w, one, eye + way * math.clamp(3.1 + w.speed() * 0.25, 2.4, math.max(2.4, (if hit then hit.far else 10) - 0.8)))
			one.part.CFrame = AWAY
			if not at then
				return
			end
			foot = at
			for i = 1, many do
				local k = all[i]
				set(k, at + Vector3.new(w.random:NextNumber(-0.07, 0.07), (many - i) * k.part.Size.Y * 0.92, w.random:NextNumber(-0.07, 0.07)), eye)
			end
		end)
		r:at(LIGHT, function()
			if foot then
				w.say("BlowSoft", foot, 1)
				Fright.strike(w, -2.5, 1.5 * Fright.side(w), 0.8)
			end
		end)
		local function fall()
			r:cut()
			r:at(0, function()
				w.dark.dim(0, 0.55, 0.8, 0.05)
			end)
			r:at(if w.calm then 0.7 else 0.12, function()
				for _, k in all do
					k.part.CFrame = AWAY
				end
			end)
			-- (it falls, and something round rolls off into the dark, slower and slower)
			for i, t in { 0.08, 0.14, 0.18, 0.25, 0.36, 0.5, 0.67, 0.88, 1.14, 1.45 } do
				r:at(t, function()
					knock(w, (foot or w.feet()) + way * math.max(0, i - 3) * 1.7, math.max(0.5, 2 - i * 0.14), i)
				end)
			end
			r:ends(1.9)
		end
		-- (whoever runs into it, runs into nothing)
		r:when(LIGHT + 0.35, AGAIN, function()
			return foot ~= nil and (foot - w.feet()).Magnitude < 2.2 and w.dark.share() > 0.9
		end, fall, fall)
	end

	-- out of the picture it rolls after them; where they stand still it rocks, and lies still
	local step, still, seen, away, turns, moved = 0.35, 0, 0, 0, 0, 0
	local rockedAt = -10
	r:during(0, 7.5, function(_, t, dt)
		local eye = w.eye()
		local gone = not lies or hidden(w, one.at)
		if lies then
			lay(one, one.yaw, one.pitch, 0.26 * rocking(t - rockedAt))
		end
		if gone then
			away += dt
			if seen > 0.5 and away > 0.5 then
				seen, turns = 0, turns + 1
			end
			step += dt
			local far = if lies then ((one.at - eye.Position) * Vector3.new(1, 0, 1)).Magnitude else 99
			if step >= 0.34 and (far > 5.8 - turns or (turns > moved and away > 0.5)) then
				step, moved = 0, turns
				local way = Sense.level(eye.LookVector)
				for _, turned in { 180, 165, 195, 150, 210, 130, 230 } do
					local at = floorAt(w, one, eye.Position + Fright.turned(way, turned) * (4.9 - turns * 0.6))
					if at then
						lies, still = true, 0
						set(one, at, eye.Position)
						knock(w, at, 1.7, turns + math.floor(t * 3))
						break
					end
				end
			elseif lies and still >= 0 then
				-- (it has come up to them)
				still += dt
				if still > 0.42 then
					still, rockedAt = -1, t
					for i = 2, #ROCKS do
						r:at(t + ROCKS[i], function()
							w.say("Tick", one.at, 1.9 * 0.72 ^ (i - 2), 0.95 + i * 0.05)
						end)
					end
				end
			end
		else
			away = 0
			if before(w, one.at) then
				seen += dt
			end
		end
	end)
	r:when(0.5, 7.5, function()
		return seen > (if turns > 0 then 0.9 else 2)
	end, pillar, pillar)
	return r
end

function Skulls.begin(w: Fright.World, spot: any?): Reel.Reel?
	if w.seen % 4 == 3 and not (type(spot) == "table" and spot.key == "gate") then
		return follows(w)
	end
	local gate = type(spot) == "table" and spot.key == "gate"
	local began = w.now()
	local list = gather(w, w.eye().Position)
	local groups = groupsOf(list)
	if #groups == 0 then
		return nil -- (that part of the place has not come yet)
	end
	local heap = groups[1]
	for _, g in groups do
		if #g.list > #heap.list then
			heap = g
		end
	end
	if gate then
		-- (a post divides that shelf: they are one all the same)
		local whole: { Skull } = {}
		for _, k in list do
			if (k.at - spot.at).Magnitude < 6 and math.abs(k.at.Y - spot.at.Y) < 1 then
				table.insert(whole, k)
			end
		end
		if #whole == 0 then
			return nil
		end
		heap = { list = whole, at = spot.at, top = spot.at + Vector3.new(0, 0.6, 0), seen = 0 }
	end
	local which = if gate then 0 else w.seen % 4
	local r = Reel.new()
	local hushed = false
	r:always(function()
		for _, k in list do
			if k.moved and k.part.Parent then
				back(k)
			end
		end
		if hushed then
			w.hush(false)
		end
	end)
	local function silence()
		if not hushed then
			hushed = true
			w.hush(true)
		end
	end

	-- `many` knocks of bone round `at`, within so many seconds
	local function clatter(at: Vector3, many: number, seconds: number, share: number)
		for i = 0, many - 1 do
			local s = share * w.random:NextNumber(0.6, 1)
			r:at(r.t + seconds * i / many + w.random:NextNumber(0, 0.03), function()
				knock(w, at + Vector3.new(w.random:NextNumber(-1.2, 1.2), 0, w.random:NextNumber(-1.2, 1.2)), s, i)
			end)
		end
	end
	-- turned from where they looked to `point`, in the picture: `t` seconds after it began
	local from: { [Skull]: { number } } = {}
	local function hold(all: { Skull })
		for _, k in all do
			from[k] = { k.yaw, k.pitch }
		end
	end
	local function turn(all: { Skull }, point: Vector3, t: number)
		for _, k in all do
			local was = from[k]
			local yaw, pitch = toward(k, point)
			local g = if w.calm then Fright.ease(math.clamp((t - k.late * 0.25) / 0.9, 0, 1)) else thrown(t - k.late * 0.12)
			lay(k, was[1] + short(yaw - was[1]) * g, was[2] + (pitch - was[2]) * g)
		end
	end

	local down: { [Skull]: boolean } = {} -- those that have left their places

	-- while nobody sees it, a skull does what it wants: it looks at them ("you"), away from them ("backs"), or as ever ("home")
	local mode = if which == 2 then "backs" else "you"
	local done: { [Skull]: boolean } = {} -- those that have had their turn: as ever, whatever the others do
	local since = EACH
	local function creep(dt: number)
		since += dt
		if since < EACH then
			return
		end
		since = 0
		local eye = w.eye().Position
		for _, k in list do
			if not hidden(w, k.at) then
				continue
			elseif down[k] then
				local yaw, pitch = toward(k, eye)
				lay(k, yaw, pitch)
			elseif mode == "home" or done[k] then
				if k.moved then
					back(k)
				end
			else
				local yaw, pitch = toward(k, eye)
				if mode == "backs" then
					yaw, pitch = yaw + math.pi, 0
				end
				k.roll = k.tilt
				lay(k, yaw, pitch)
			end
		end
	end

	--======================================================================
	-- THE END OF EVERY ONE: they lie as they have always lain. Whoever is not seen, at once; and those that are stared at, and stared
	-- at, turn away by themselves, slowly, all together.
	--======================================================================
	local function asEver(stare: number)
		r:cut()
		mode, since = "home", EACH
		table.clear(down)
		local start: { [Skull]: CFrame } = {}
		r:during(0, stare + 2.2, function(_, t, dt)
			creep(dt)
			if t < stare then
				return
			end
			for _, k in list do
				if k.moved then
					local was = start[k] or k.part.CFrame
					start[k] = was
					local s = math.clamp((t - stare - k.late * 0.5) / 1.5, 0, 1)
					if s >= 1 then
						back(k)
					else
						k.part.CFrame = was:Lerp(k.rest, Fright.ease(s))
					end
				end
			end
		end)
		r:when(0.6, stare + 2.2, function()
			for _, k in list do
				if k.moved then
					return false
				end
			end
			return true
		end, function()
			r:cut()
			r:at(0.4, function() end)
		end)
	end

	--======================================================================
	-- THE FIRST TIME: they look past them, at what stands beside them, and go with it with their faces
	--======================================================================
	local function past(g: Group)
		r:cut()
		silence()
		local a = w.around
		local way = Sense.level(w.eye().LookVector)
		local side = if a.side > a.left + 1 then 1 elseif a.left > a.side + 1 then -1 else Fright.side(w)
		local wide = math.clamp((if side > 0 then a.side else a.left) - 1.2, 2.5, 7)
		-- where it is: 0 beside them, just out of the picture; 1 close behind them
		local function it(k: number): Vector3
			return w.eye().Position + Fright.turned(way, side * (100 + 78 * k)) * (wide + (2.2 - wide) * k) + Vector3.new(0, 0.7, 0)
		end
		clatter(g.at, 7, 0.2, 1.7)
		hold(g.list)
		r:during(0, 4.4, function(_, t)
			turn(g.list, it(Fright.ease(math.clamp((t - 0.95) / 1.6, 0, 1))), t)
		end)
		for i, at in { 1.05, 1.6, 2.15 } do
			r:at(at, function()
				w.say("BareStep", it(i / 3) - Vector3.new(0, 5, 0), 0.4 + i * 0.12)
			end)
		end
		local breathed = false
		local function breath()
			breathed = true
			w.say("Breath", "behind", 1.3)
			w.rumble(0.35)
		end
		r:at(3, breath)
		local function nobody()
			-- there is nobody (whoever turned round before it had breathed hears it now: it is behind them again); and the heap looks
			for _, k in g.list do
				done[k] = true
			end
			r:cut()
			since, heap.seen = EACH, 0
			if not breathed then
				r:at(0.5, breath)
			end
			if g == heap then
				r:during(0, 1.1, function(_, _, dt)
					creep(dt)
				end)
				r:at(1.1, function()
					asEver(0.5)
				end)
				return
			end
			for i = 2, #ROCKS do
				r:at(1.1 + ROCKS[i], function()
					if heap.seen == 0 then
						w.say("Tick", heap.at, 2 * 0.72 ^ (i - 2), 1 + i * 0.05)
					end
				end)
			end
			r:during(0, 5, function(_, _, dt)
				creep(dt)
				heap.seen = if before(w, heap.at) then heap.seen + dt else 0
			end)
			r:when(0.2, 5, function()
				return heap.seen > 1.6
			end, function()
				asEver(0.3)
			end, function()
				asEver(0.6)
			end)
		end
		r:when(0.4, 4.4, function()
			return hidden(w, g.at)
		end, nobody, nobody)
	end

	--======================================================================
	-- THE SECOND TIME: they have come down
	--======================================================================
	local function comeDown(_: Group)
		r:cut()
		silence()
		-- who comes: the shelves, and the lowest ring of the heap (the others carry its candle)
		local low = math.huge
		for _, k in heap.list do
			low = math.min(low, k.rest.Y)
		end
		local come: { Skull } = {}
		for _, k in list do
			if k.rest.Y < low + 0.3 or not table.find(heap.list, k) then
				table.insert(come, k)
			end
		end
		-- whither: rows before them, from the lower edge of the picture on; and then round about them (who has a wall before him has
		-- them at his back)
		local look = w.eye().LookVector
		local way = Sense.level(look)
		local first = math.clamp(4.2 / math.tan(math.rad(31) - math.asin(math.clamp(look.Y, -0.5, 0.2))), 3.2, 5.7)
		local places: { { number } } = {}
		local function row(far: number, from: number, to: number, apart: number)
			local step = math.deg(apart / far)
			local many = math.floor((to - from) / step) + 1
			for i = 1, many do
				table.insert(places, { far + w.random:NextNumber(-0.3, 0.3), (from + to) / 2 + (i - (many + 1) / 2) * step + w.random:NextNumber(-0.2, 0.2) * step })
			end
		end
		for i = 0, 3 do
			row(first + i * (1.25 + 0.1 * i), -48, 48, 1.4)
		end
		for i = 0, 2 do
			row(3.8 + i * 1.5, 60, 300, 1.7)
		end
		-- (for less motion the light only sinks, and slowly: they come down when it is lowest)
		local LIGHT = if w.calm then 1.75 else 1.15
		r:at(0, function()
			w.dark.dim(0.6, 0.12, 0.6, 0.35)
			knock(w, heap.at, 1.6, 0)
		end)
		r:at(0.45, function()
			w.dark.dim(0, 0.7, 0.1, 0.04)
		end)
		-- (bone over the floor: from the heap, and then nearer and nearer, on every side)
		for i = 0, 11 do
			r:at(0.5 + i * 0.05, function()
				local k = i / 11
				knock(w, heap.at:Lerp(w.eye().Position + Fright.turned(way, i * 137) * 4 - Vector3.new(0, 4.4, 0), k), 1.1 + 0.9 * k, i)
			end)
		end
		local put, tried = 0, 0
		r:during(if w.calm then 1.1 else 0.52, LIGHT - 0.03, function(k)
			-- (a few in each picture: every one asks for the floor under it and for a free way to the eyes)
			if tried == 0 then
				way = Sense.level(w.eye().LookVector)
			end
			local eye = w.eye().Position + way * (w.speed() * (1 - k) * (LIGHT - 0.55))
			while tried < #places * k and put < #come do
				tried += 1
				local p = places[tried]
				local one = come[put + 1]
				local at = floorAt(w, one, eye + Fright.turned(way, p[2]) * p[1])
				if at then
					put += 1
					down[one] = true
					set(one, at, eye)
				end
			end
		end)
		r:at(LIGHT, function()
			since = EACH
			for k in down do
				set(k, k.at, w.eye().Position)
			end
			if put > 0 then
				w.say("BlowSoft", w.eye().Position + way * 6, 1)
				Fright.strike(w, -2.5, 1.5 * Fright.side(w), 0.8)
			end
		end)
		-- they stay until they have been looked at (whoever had the shelf before him sees first that it is empty)
		local seen = 0
		r:during(LIGHT, LIGHT + 4, function(_, _, dt)
			creep(dt)
			for k in down do
				if before(w, k.at) then
					seen += dt
					break
				end
			end
		end)
		local function again()
			r:cut()
			r:at(0, function()
				w.dark.dim(0, 0.5, 0.7, 0.05)
			end)
			for i = 0, 9 do
				r:at(0.06 + i * 0.055, function()
					knock(w, (w.eye().Position - Vector3.new(0, 4.4, 0)):Lerp(heap.at, i / 9), 1.8 - i * 0.14, i)
				end)
			end
			r:at(if w.calm then 0.7 else 0.15, function()
				table.clear(down)
				for _, k in list do
					if k.moved then
						back(k)
					end
				end
			end)
			r:ends(1.9)
		end
		r:when(LIGHT + 0.6, LIGHT + 4, function()
			return seen > 1.7
		end, again, again)
	end

	--======================================================================
	-- THE THIRD TIME: bare crowns; and then they are thrown round
	--======================================================================
	local function round(g: Group)
		r:cut()
		silence()
		hold(g.list)
		clatter(g.at, 8, 0.12, 2)
		r:at(0.02, function()
			w.say("Blow", g.at, 0.9)
			Fright.strike(w, -3, 2 * Fright.side(w), 0.9)
			w.dark.dim(0.45, 0.03, 0.2, 0.05)
		end)
		r:during(0, 1.4, function(_, t)
			turn(g.list, w.eye().Position, t)
		end)
		r:at(1.4, function()
			asEver(1.2)
		end)
	end

	local acts: { [number]: (Group) -> () } = { [0] = past, [1] = comeDown, [2] = round }

	-- THE GATE: they look into the hall as ever; then at whoever looks at them; and then past them
	if gate then
		mode = "home"
		clatter(heap.at, 5, 0.16, 1.4)
		hold(heap.list)
		r:during(0, 1.15, function(_, t)
			turn(heap.list, w.eye().Position, t)
		end)
		r:at(1.15, function()
			if hidden(w, heap.at) then
				asEver(1.2)
			else
				past(heap)
			end
		end)
		return r
	end

	-- the lever has fallen (or they have let go of it): it is quiet; and then something of bone comes to rest beside them
	local function after(quiet: number)
		r:cut()
		local rocks: Skull? = nil
		local rockedAt = 0
		local function rock(at: number, share: number)
			r:at(at, function()
				local eye = w.eye().Position
				-- (the second time it is the heap that knocks: it is there that they are to look)
				local best: Skull? = nil
				local those: { Group } = if which == 1 then { heap } else groups
				for _, g in those do
					for _, k in g.list do
						if hidden(w, k.at) and (not best or (k.at - eye).Magnitude < (best.at - eye).Magnitude) then
							best = k
						end
					end
				end
				if best then
					rocks, rockedAt = best, r.t
				end
			end)
			for i = 2, #ROCKS do
				r:at(at + ROCKS[i], function()
					if rocks then
						w.say("Tick", rocks.at, share * 0.72 ^ (i - 2), 1 + i * 0.05)
					end
				end)
			end
		end
		rock(quiet, 1.7)
		rock(quiet + 2.6, 1.9)
		r:during(0, 8, function(_, t, dt)
			creep(dt)
			local eye = w.eye().Position
			for _, g in groups do
				g.seen = if (g.at - eye).Magnitude < NEAR and before(w, g.at) then g.seen + dt else 0
			end
			if rocks and rocks.moved then
				lay(rocks, rocks.yaw, rocks.pitch, 0.24 * rocking(t - rockedAt))
			end
		end)
		local found: Group? = nil
		r:when(0.1, 8, function()
			for _, g in groups do
				if g.seen > 0.75 and g.seen > (if found then found.seen else 0) and Fright.sees(w, g.top, 70) then
					found = g
				end
			end
			return found ~= nil
		end, function()
			if found then
				acts[which](found)
			end
		end, function()
			asEver(1.2)
		end)
	end

	local letGo = 0
	r:during(0, 6, function(_, _, dt)
		creep(dt)
		letGo = if w.hold() then 0 else letGo + dt
	end)
	r:when(0, 6, function()
		local o = w.opened()
		return o ~= nil and o.since >= began - 0.2 and isLever(w, o)
	end, function()
		after(1.2)
	end, function()
		after(0.4)
	end)
	r:when(0.3, 6, function()
		return letGo > 0.45
	end, function()
		after(0.5)
	end)
	return r
end

return Skulls :: Fright.Module
