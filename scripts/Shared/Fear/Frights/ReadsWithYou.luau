--!strict
--[[
	Frights.ReadsWithYou (2026-12-30)
	SOMEBODY READS WITH YOU. They stand at the pier in the hall and hold the map before their eyes; behind the sheet it is dark, and
	whoever holds a map does not look round. The first look of a visit is honest. The next ones, forty seconds apart at the least:

	THE FIRST TIME a shadow falls upon the sheet.
	    0.0      the sounds of the place sink away, and slowly the light behind the sheet
	    1.2      a breath, at the right ear
	    1.7      from the right the shadow of a head comes over the map, and of a shoulder: somebody leans in to see it better
	    3.2      the shadow of a hand comes up from below. Its fingers fold, all but one, and that one goes to a lever
	    4.4 4.7  it taps on it, twice. It is TRUE: a lever that nobody has pulled yet (all three are: the gate)
	    5.5      a neck cracks. The head turns from the map to them; one sees its nose, and how its mouth opens; a breath is drawn in
	    6.9      both are drawn back; behind them one bare foot is set down; the light comes again

	THE SECOND TIME nothing comes over the sheet: only a breath, at the left ear. It is when they put it down.
	    0.0      half behind the corner of the pier, just beside where the map was, somebody stands and looks at them, a hand about the
	             edge of the stone. It does not stir; only its head sinks to one side
	    0.8      it goes back behind the stone, its fingers last; a low blow, and the light goes with it for a breath
	    3.0      far on the other side of the pier a nail goes over the stone. Whoever walks round it finds nobody
	  They come toward it: it goes at once.
	  They have turned away already: it looks after them without a sound, and goes back when they look round, or after seven seconds.
	  (It has to stand there before the sheet is off the screen, and so it begins while they read: `goesOn`. As long as its row in the
	  config does not let it, it begins when the sheet is down: the light sinks for a breath, and as it comes back somebody stands there.)

	THE THIRD TIME the shadow of the finger lies on the map already when they open it, and rests on a lever. It taps. Then it glides over
	the passages to the square where they are standing themselves, taps there, twice. The hand opens, comes on over it, and clenches.
	  (If something was in the way as they opened it, it does not leap upon the sheet under their eyes: it grows out of the paper.)

	After that any of the three. Whenever they put the map down before its end there is nobody, and only the candles rise.

	IT NEVER HIDES THE MAP: nowhere darker than a third, never over more than a third of the sheet, and it never points wrong.
	For somebody who has asked for less motion the shadow does not tremble with the flame, everything comes and goes slower, and the
	light only sinks where else it goes.

	Location: ReplicatedStorage.Shared.Fear.Frights.ReadsWithYou
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local ReadsWithYou = {}

local SHADOW, STONE, FINGER = 0, 1, 2 -- the first, the second, the third time
local REST = 40 -- seconds between two looks that count
local READ = 2.5 -- seconds the map must have been open before somebody stands behind the pier
local LATE = 0.5 -- seconds without a question: whatever they did meanwhile was not seen as it happened

--==========================================================================
-- WHICH LOOK AT THE MAP
--==========================================================================
type Looks = {
	visit: string,
	asked: number, -- when it was asked last
	many: number, -- how many looks of this visit have counted
	last: number, -- when the last of them was
	open: boolean,
	since: number, -- since when it is open
	counts: boolean, -- does this one count?
	which: number, -- what would come of it
}
local looks: Looks = { visit = "", asked = 0, many = 0, last = -math.huge, open = false, since = 0, counts = false, which = SHADOW }

-- May it go on while the sheet goes down? (The mouse is free for a moment then, and to the controller that is a "panel".)
local function goesOn(): boolean
	local through = Config.get("Frights").Areas.tombs.Kinds.reads.Through
	return through ~= nil and table.find(through, "panel") ~= nil
end

function ReadsWithYou.spot(w: Fright.World): any?
	local now, visit, l = w.now(), w.area .. w.visit, looks
	if l.visit ~= visit then
		l.visit, l.many, l.last, l.open, l.counts = visit, 0, -math.huge, false, false
	end
	local was, open, since = l.open, w.page() == "", now - l.asked
	l.open, l.asked = open, now
	if open and not was then
		l.since = now
		l.counts = now - l.last >= REST
		if l.counts then
			l.many += 1
			l.last = now
			l.which = if w.seen <= FINGER then w.seen else w.random:NextInteger(SHADOW, FINGER)
		end
	end
	if not l.counts or l.many < 2 then
		return nil
	end
	local due: boolean
	if l.which ~= STONE then
		due = open and not was -- upon the sheet: at the moment it opens
	elseif goesOn() then
		due = open and now - l.since >= READ -- behind the pier: before it comes down
	else
		due = was and not open and now - l.since >= READ and since < LATE * 3 -- or as soon as it is down
	end
	return if due then { key = "map" .. l.many, which = l.which, late = since > LATE } else nil
end

--==========================================================================
-- A SHADOW ON PAPER
--==========================================================================
--[[
	It is a heap of thin strips, one below the other. Each is dark where one of the shapes crosses it, and soft at the edges (one
	gradient does both), so what lies over itself (a finger over the palm) is not darker there. A shape is a list of { height,
	its left edge, its right edge }, downward; the numbers are those of the sheet, which is 1066 wide and 800 high.
]]
type Shape = { { number } }
type Strip = { frame: Frame, gradient: UIGradient, y: number, high: number, is: number }
type Shadow = { box: Frame, strips: { Strip }, scale: UIScale }

local DARK = 0.34
local INK = Color3.fromRGB(20, 12, 6)
local MIDDLE = 100 -- (the box is turned about its middle: there is the point the shapes are measured from)

local function newShadow(on: GuiObject, name: string, parts: { { number } }): Shadow
	local box = Instance.new("Frame")
	box.Name = name
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Size = UDim2.fromOffset(MIDDLE * 2, MIDDLE * 2)
	box.BackgroundTransparency = 1
	box.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = box
	local strips: { Strip } = {}
	for _, p in parts do
		for y = p[1], p[2] - 1, p[3] do
			local frame = Instance.new("Frame")
			frame.BackgroundColor3 = INK
			frame.BorderSizePixel = 0
			local gradient = Instance.new("UIGradient")
			gradient.Parent = frame
			frame.Parent = box
			table.insert(strips, { frame = frame, gradient = gradient, y = y, high = p[3], is = 0 })
		end
	end
	box.Parent = on
	return { box = box, strips = strips, scale = scale }
end

-- The left and the right edge of a shape at a height (nil: it is not there).
local function edges(shape: Shape, y: number): (number?, number?)
	for i = 2, #shape do
		local a, b = shape[i - 1], shape[i]
		if y >= a[1] and y <= b[1] then
			local k = (y - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
		end
	end
	return nil, nil
end

-- One strip: `dark` between the edges of each of `spans` (from left to right), and soft over `soft` on both sides of every edge.
local function lay(s: Strip, spans: { { number } }, soft: number, dark: number)
	local is = dark * 900
	for i, span in spans do
		is += (span[1] * 1.7 + span[2] + 1000) * i
	end
	if math.abs(is - s.is) < 0.2 then
		return -- (it is as it was: only what changes is drawn again)
	end
	s.is = is
	s.frame.Visible = #spans > 0 and dark > 0.004
	if not s.frame.Visible then
		return
	end
	local half = soft / 2
	local left, right = spans[1][1] - half, spans[#spans][2] + half
	local keys: { NumberSequenceKeypoint } = {}
	local last = -1
	local function key(x: number, share: number)
		local t = if last < 0 then 0 else math.min(math.max((x - left) / (right - left), last + 1e-3), 0.999)
		last = t
		table.insert(keys, NumberSequenceKeypoint.new(t, 1 - dark * share))
	end
	key(left, 0)
	for i, span in spans do
		local wide = span[2] - span[1]
		local full = math.min(1, wide / soft)
		key(span[1] + math.min(half, wide / 2), full)
		if wide > soft then
			key(span[2] - half, full)
		end
		local after = spans[i + 1]
		if after then
			local gap = after[1] - span[2]
			if gap < soft then
				key((span[2] + after[1]) / 2, 1 - gap / soft)
			else
				key(span[2] + half, 0)
				key(after[1] - half, 0)
			end
		end
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	s.frame.Position = UDim2.fromOffset(MIDDLE + left, MIDDLE + s.y)
	s.frame.Size = UDim2.fromOffset(right - left, s.high)
	s.gradient.Transparency = NumberSequence.new(keys)
end

-- What several shapes are together at one height: spans that do not touch, from left to right. Five at the most, a hand's: of more
-- a gradient would need more points than it may have (twenty).
local function together(all: { { number } }): { { number } }
	table.sort(all, function(a, b)
		return a[1] < b[1]
	end)
	local out: { { number } } = {}
	for _, s in all do
		local before = out[#out]
		if before and s[1] <= before[2] + 1 then
			before[2] = math.max(before[2], s[2])
		elseif #out < 5 then
			table.insert(out, s)
		end
	end
	return out
end

local function smooth(k: number): number
	return Fright.ease(math.clamp(k, 0, 1))
end

--==========================================================================
-- THE HEAD: measured from the foot of its neck
--==========================================================================
local FRONT: Shape = {
	{ -320, -6, 4 }, { -317, -24, 22 }, { -311, -42, 40 }, { -300, -60, 58 }, { -282, -77, 75 }, { -258, -88, 87 }, { -228, -94, 93 },
	{ -195, -93, 93 }, { -160, -87, 86 }, { -125, -76, 75 }, { -92, -61, 60 }, { -68, -44, 43 }, { -54, -35, 35 }, { -20, -33, 36 },
	{ 0, -44, 50 }, { 22, -88, 98 }, { 50, -136, 158 }, { 85, -168, 210 }, { 150, -185, 240 },
}
-- its face to the left: the brow, the hollow of the eye, the nose, the lips, the chin
local SIDE: Shape = {
	{ -320, 26, 34 }, { -317, 5, 54 }, { -311, -15, 72 }, { -300, -37, 90 }, { -282, -59, 108 }, { -258, -79, 121 }, { -228, -92, 128 },
	{ -207, -99, 129 }, { -198, -96, 128 }, { -190, -76, 127 }, { -180, -68, 125 }, { -170, -78, 122 }, { -156, -103, 118 },
	{ -143, -128, 113 }, { -135, -136, 109 }, { -128, -122, 106 }, { -121, -82, 102 }, { -111, -86, 96 }, { -101, -90, 91 },
	{ -92, -88, 86 }, { -80, -76, 78 }, { -66, -94, 68 }, { -54, -92, 62 }, { -44, -74, 57 }, { -34, -36, 52 }, { -16, -29, 47 },
	{ 0, -44, 52 }, { 22, -88, 98 }, { 50, -136, 158 }, { 85, -168, 210 }, { 150, -185, 240 },
}
local MOUTH = -99 -- where the lips meet
-- hair, in strands (their places as one sees them from the front, and how far each goes back when the head turns)
local HAIR: { { any } } = {
	{ { { -236, -101, -95 }, { -150, -115, -106 }, { -50, -106, -99 }, { 8, -98, -94 } }, 90 },
	{ { { -240, 92, 100 }, { -140, 108, 117 }, { -30, 101, 109 }, { 6, 98, 102 } }, 34 },
	{ { { -226, 95, 100 }, { -120, 126, 132 }, { -24, 134, 138 } }, 40 },
}

-- `turn`: 0 it looks at the map, 1 at them; `open`: how far its mouth is open.
local function drawHead(s: Shadow, turn: number, open: number)
	for _, strip in s.strips do
		local y = strip.y + strip.high / 2
		-- (the jaw goes down, and the neck gives way)
		local inside = y > MOUTH and y < MOUTH + open
		local chin = if y <= MOUTH then y elseif y < 0 then MOUTH + math.max(0, y - MOUTH - open) * MOUTH / (MOUTH + open) else y
		local a, b = edges(FRONT, y)
		local c, d = edges(SIDE, chin)
		local spans: { { number } } = {}
		if a and b and c and d then
			if inside then
				c = -26 - 26 * (2 * (y - MOUTH) / open - 1) ^ 2
			end
			table.insert(spans, { a + (c - a) * turn, b + (d - b) * turn })
		end
		for _, h in HAIR do
			local l, r = edges(h[1], y)
			if l and r then
				local back = h[2] * turn
				table.insert(spans, { l + back, r + back })
			end
		end
		lay(strip, together(spans), if y > 0 then 28 else 18, DARK * smooth((y + 324) / 26) * (1 - smooth((y - 26) / 100)))
	end
end

--==========================================================================
-- THE HAND: measured from the tip of its long finger, down along the arm
--==========================================================================
local ARM: { Shape } = {
	{ { 196, -13, 30 }, { 215, -17, 52 }, { 240, -25, 62 }, { 270, -33, 60 }, { 300, -33, 50 }, { 330, -28, 40 }, { 360, -24, 34 }, { 430, -27, 37 }, { 520, -32, 42 } },
	{
		{ 466, 20, 26 }, { 480, 6, 34 }, { 492, -34, 40 }, { 506, -52, 62 }, { 545, -60, 74 }, { 610, -56, 66 }, { 690, -74, 88 }, { 780, -70, 84 },
		{ 870, -92, 106 }, { 960, -94, 110 },
	},
}
-- the long finger: as it points, and as it is folded into the fist
local LONG: { Shape } = {
	{ { -8, -1, 1 }, { -2, -4.5, 4 }, { 8, -6.5, 6 }, { 32, -7.5, 7 }, { 62, -9.5, 10 }, { 92, -8, 9 }, { 126, -9.5, 12.5 }, { 160, -9, 13 }, { 200, -13, 15 } },
	{ { 116, -10, -2 }, { 119, -16, 3 }, { 125, -20, 7 }, { 134, -23, 10 }, { 145, -24, 12 }, { 157, -23, 13 }, { 170, -21, 14 }, { 184, -18, 15 }, { 200, -13, 15 } },
}
-- the others: as they lie folded, and as they are spread
local FINGERS: { { Shape } } = {
	{ -- the middle one
		{ { 122, 26, 34 }, { 128, 20, 42 }, { 143, 16, 46 }, { 165, 13, 45 }, { 185, 11, 41 }, { 205, 8, 36 } },
		{ { -22, 71, 76 }, { -13, 65, 82 }, { 42, 56, 72 }, { 112, 37, 55 }, { 175, 16, 38 }, { 205, 8, 34 } },
	},
	{ -- the ring finger
		{ { 138, 55, 63 }, { 144, 49, 71 }, { 160, 45, 73 }, { 182, 38, 69 }, { 205, 30, 62 }, { 225, 22, 54 } },
		{ { 20, 129, 135 }, { 28, 122, 140 }, { 80, 101, 118 }, { 140, 66, 86 }, { 200, 34, 58 }, { 225, 22, 50 } },
	},
	{ -- the little one
		{ { 164, 79, 86 }, { 170, 73, 93 }, { 186, 67, 93 }, { 208, 57, 86 }, { 234, 44, 75 }, { 255, 34, 64 } },
		{ { 88, 171, 176 }, { 95, 163, 180 }, { 140, 131, 148 }, { 190, 86, 106 }, { 236, 46, 72 }, { 255, 34, 62 } },
	},
	{ -- the thumb
		{ { 152, -42, -36 }, { 159, -47, -27 }, { 184, -46, -22 }, { 216, -42, -16 }, { 248, -37, -10 }, { 275, -30, 0 } },
		{ { 110, -111, -105 }, { 118, -115, -97 }, { 160, -92, -72 }, { 208, -60, -36 }, { 248, -40, -12 }, { 275, -30, 0 } },
	},
}

-- One shape on its way to another.
local function between(f: { Shape }, k: number): Shape
	local is: Shape = {}
	for j, p in f[1] do
		local q = f[2][j]
		is[j] = { p[1] + (q[1] - p[1]) * k, p[2] + (q[2] - p[2]) * k, p[3] + (q[3] - p[3]) * k }
	end
	return is
end

-- `spread`: 0 all but the long finger are folded, 1 all are spread; `fist`: how far that one is folded too; `full`: 0 there is none
-- of it yet, 1 it is as dark as it gets.
local function drawHand(s: Shadow, spread: number, fist: number, full: number)
	local fingers: { Shape } = { between(LONG, fist) }
	for _, f in FINGERS do
		table.insert(fingers, between(f, spread))
	end
	for _, strip in s.strips do
		local y = strip.y + strip.high / 2
		local spans: { { number } } = {}
		for _, list in { ARM, fingers } do
			for _, shape in list do
				local a, b = edges(shape, y)
				if a and b then
					table.insert(spans, { a, b })
				end
			end
		end
		lay(strip, together(spans), 6 + 20 * smooth(y / 700), DARK * full)
	end
end

--==========================================================================
-- WHERE IT POINTS (as they are painted: assets/UI/paper/map.png)
--==========================================================================
-- (the farthest from the elbow first)
local LEVERS: { { name: string, at: Vector2 } } = {
	{ name = "lever_ossuary", at = Vector2.new(454, 133) },
	{ name = "lever_study", at = Vector2.new(454, 414) },
	{ name = "lever_gaol", at = Vector2.new(796, 587) },
}
local GATE = Vector2.new(179, 508)
local HERE = Vector2.new(707, 238) -- the pier this map hangs on
local ELBOW = Vector2.new(1060, 880) -- from there the arm comes, below the sheet

-- A lever that is not pulled yet (of several never the nearest: a long arm frightens more than a hand in the corner of the sheet);
-- the gate, when all are; nil, when nobody can tell.
local function untouched(w: Fright.World): Vector2?
	local left: { Vector2 } = {}
	local pulled = 0
	for _, l in LEVERS do
		local lever = w.find("Marks." .. l.name)
		if lever and lever:GetAttribute("Turned") then
			pulled += 1
		elseif lever then
			table.insert(left, l.at)
		end
	end
	return if #left > 0 then left[w.random:NextInteger(1, math.max(1, #left - 1))] elseif pulled == #LEVERS then GATE else nil
end

--==========================================================================
-- UPON THE SHEET
--==========================================================================
-- `lies`: the finger lies there already; `late`: they have been looking at the sheet for a while.
local function uponTheSheet(w: Fright.World, sheet: GuiObject, lies: boolean, late: boolean): Reel.Reel
	local slow = if w.calm then 1.5 else 1
	local target = untouched(w)
	local tip = target or HERE

	-- (a CanvasGroup, because the shadows are turned: a plain frame does not cut off at its edge what is turned)
	local layer = Instance.new("CanvasGroup")
	layer.Name = "ShadowOnMap"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.ClipsDescendants = true
	layer.ZIndex = 8
	local head = if lies then nil else newShadow(layer, "Head", { { -320, -272, 4 }, { -272, -32, 6 }, { -32, 128, 8 } })
	local hand = if target or lies then newShadow(layer, "Hand", { { -24, 284, 7 }, { 284, 964, 17 } }) else nil

	local r = Reel.new()
	r:always(function()
		layer:Destroy()
		w.hush(false)
	end)

	-- how it is just now
	local far, turn, open = 1, 0, 0 -- the head: 1 it is not over the sheet, 0 it is; how far it has turned to them; its mouth
	local back, spread, lift = if lies then 0 else 1, if lies then 0 else 1, 0 -- the hand: 1 it is below the sheet; its tip, lifted
	local over, fist = 0, 0 -- how far it has come on, over the place where they stand; and clenched there
	local full = if lies and late then 0 else 1 -- (and how dark it is)
	local drawn = { -1, -1, -1, -1, -1 }
	local function show()
		local t = r.t
		-- (the flame they hold is never quite still, and so no shadow is)
		local flame = if w.calm then 0 else 2.6
		local x, y = math.noise(t * 3.1, 7) * flame, math.noise(t * 3.7, 3) * flame
		if head then
			head.box.Visible = far < 1
			head.box.Position = UDim2.fromOffset(952 + 390 * far + 4 * turn + x * 1.6, 372 - 90 * far + 5 * math.sin(t * 1.9) + y * 1.6)
			head.box.Rotation = -16 + 9 * far + 6 * turn + 1.4 * math.sin(t * 1.3)
			head.scale.Scale = 1 + 0.03 * turn
			if head.box.Visible and (drawn[1] ~= turn or drawn[2] ~= open) then
				drawn[1], drawn[2] = turn, open
				drawHead(head, turn, open)
			end
		end
		if hand then
			local arm = ELBOW - tip
			local way = arm.Unit
			local at = tip + way * (14 + 14 * lift - 165 * over + (arm.Magnitude + 240) * back) + Vector2.new(-way.Y, way.X) * 5 * lift
			hand.box.Visible = back < 1
			hand.box.Position = UDim2.fromOffset(at.X + x, at.Y + y)
			hand.box.Rotation = math.deg(-math.atan2(way.X, way.Y)) + 0.7 * math.sin(t * 1.7) * (1 - lift)
			if hand.box.Visible and (drawn[3] ~= spread or drawn[4] ~= fist or drawn[5] ~= full) then
				drawn[3], drawn[4], drawn[5] = spread, fist, full
				drawHand(hand, spread, fist, full)
			end
		end
	end

	-- (heard where it is seen: the sheet is before their eyes)
	local function tap(at: number)
		r:during(at - 0.17, at, function(k)
			lift = math.sin(k * math.pi)
		end)
		r:at(at, function()
			local place = Vector3.new((tip.X / 1066 - 0.5) * 2.4, (0.5 - tip.Y / 800) * 1.8, -1.7)
			w.say("Tick", w.eye():PointToWorldSpace(place), 0.7)
		end)
	end
	local function lightAgain(at: number)
		r:at(at, function()
			w.dark.lift(1.4)
			w.hush(false)
		end)
		r:ends(at + 1.4)
	end

	r:at(0, function()
		w.hush(true)
		w.dark.dim(0.45, 26, 1.4, 3.5)
	end)
	r:when(0, 60, function()
		return w.page() ~= ""
	end, function()
		-- they have put it down: there is nobody
		r:cut()
		r:at(0.2, function()
			layer.Visible = false
		end)
		lightAgain(0)
	end)
	local ending: number
	if lies then
		-- it lies there as if it had always lain there
		if late then
			r:during(0, 1.3, function(k)
				full = smooth(k)
			end)
		end
		tap(1.7)
		tap(2.0)
		if target then
			r:at(2.6, function()
				w.say("ScratchOne", w.eye().Position + w.eye().LookVector * 1.7, 0.45)
			end)
			r:during(2.6, 2.6 + 1.5 * slow, function(k)
				tip = target:Lerp(HERE, smooth(k))
			end)
		end
		local there = 2.6 + 1.5 * slow
		tap(there + 0.45)
		tap(there + 0.75)
		r:at(there + 1.3, function()
			w.say("Breath", "right")
		end)
		-- the hand opens and comes on, over the place where they stand; and clenches on it
		r:during(there + 1.4, there + 1.4 + 0.65 * slow, function(k)
			spread, over = smooth(k), smooth(k)
		end)
		r:at(there + 2.4, function()
			w.say("Neck", "right", 0.9)
		end)
		r:during(there + 2.4, there + 2.4 + 0.2 * slow, function(k)
			spread, fist = 1 - smooth(k), smooth(k)
		end)
		ending = there + 3.3
	else
		r:at(1.2, function()
			w.say("Breath", "right")
		end)
		r:during(1.7, 1.7 + 1.2 * slow, function(k)
			far = 1 - smooth(k)
		end)
		r:during(3.2, 3.2 + 1.0 * slow, function(k)
			back = (1 - k) ^ 2.4
			spread = 1 - smooth((k - 0.55) / 0.45)
		end)
		if hand then
			tap(3.4 + slow)
			tap(3.7 + slow)
		end
		local turns = 4.5 + slow
		r:at(turns, function()
			w.say("Neck", "right", 0.8)
		end)
		r:during(turns, turns + 0.42 * slow, function(k)
			turn = smooth(k)
		end)
		r:at(turns + 0.35, function()
			w.say("BreathIn", "right")
		end)
		r:during(turns + 0.4, turns + 1.1, function(k)
			open = 64 * smooth(k)
		end)
		ending = turns + 1.45
	end
	r:during(ending, ending + 0.45 * slow, function(k)
		far = if head then math.max(far, k * k) else 1
		back = math.max(back, k * k)
	end)
	r:at(ending + 0.3, function()
		w.say("BareStep", "behind", 0.6)
	end)
	lightAgain(ending + 0.5 * slow)
	r:during(0, 60, show)
	layer.Parent = sheet
	show()
	return r
end

--==========================================================================
-- BEHIND THE PIER
--==========================================================================
local UP = Vector3.yAxis
local BODY = "dead_buried"
local WIDE = 1.9 -- from its middle to the hand that hangs outside
local BACK = 1.4 -- so far it steps back before it goes aside: nothing of it comes through the face of the stone
local OUT = 0.15 -- its middle stands so far beyond what the stone hides: one sees half of it, and the whole face
local SHEET = 0.17 -- seconds until a sheet that was put down is off the screen (UI/DocumentUi)
local STANDS = 0.6 -- so long it stands there before their eyes
local WARM = Color3.fromRGB(255, 176, 96)

type Edge = {
	side: number, -- 1 to their right, -1 to their left
	way: Vector3, -- from the middle of the pier to that side
	out: Vector3, -- from the pier toward the reader
	corner: Vector3, -- on the floor
	other: Vector3, -- and the one on the other side
	stands: Vector3, -- there it stands, half of it to be seen ...
	hides: number, -- ... and when it is so much farther in, and BACK, nothing
}

-- The corner of the pier it can look round: the one that is nearer to where the map was, if there is room.
local function edgeOf(w: Fright.World, map: BasePart): Edge?
	local out, eye = map.CFrame.LookVector, w.eye().Position
	local right = (-out):Cross(UP)
	local from = eye - map.Position
	local before, aside = from:Dot(out), from:Dot(right)
	if before < 2.2 or before > 9 then
		return nil
	end
	local deep = math.clamp(4.6 - before, 0.9, 1.6) -- so far behind the face of the stone it stands
	local first = if math.abs(aside) > 0.4 then math.sign(aside) else Fright.side(w)
	for _, side in { first, -first } do
		local way, off = right * side, aside * side
		local hit = w.cast(map.Position - out * 0.8 + way * 6, way * -6)
		local half = if hit then 6 - hit.far else 0
		-- (so far to the side the stone hides whatever stands so deep, and what stands deeper yet)
		local past = off + (half - off) * (before + deep) / before
		local more = (half - off) * BACK / before
		if half > 1 and half < 4 and off < half - 0.4 and past - off < before + deep then
			local floor = w.ground(map.Position - out * deep + way * (past + 0.4)) or w.feet().Y
			local face = Vector3.new(map.Position.X, floor, map.Position.Z)
			local e: Edge = {
				side = side,
				way = way,
				out = out,
				corner = face + way * half,
				other = face - way * half,
				stands = face - out * deep + way * (past + OUT),
				hides = OUT + WIDE - more,
			}
			local free = math.abs(floor - w.feet().Y) < 1.2
				and not Fright.sees(w, e.stands - out * BACK - way * e.hides + UP * 4.4, 180)
				and not w.cast(e.corner - out * deep + way * 0.1 + UP * 3, way * (past - half + 1.4))
			for _, o in w.others() do
				free = free and (o - e.stands).Magnitude > 3.5
			end
			if free then
				return e
			end
		end
	end
	return nil
end

local function behindThePier(w: Fright.World): Reel.Reel?
	local marks = w.find("Marks.map")
	local map = if marks and marks:IsA("BasePart") then marks else nil
	local reads = w.page() == "" -- they are reading still: it stands there when the sheet goes down
	local e = if map then edgeOf(w, map) else nil
	local s = if e and not reads then w.shades.body(BODY) else nil
	if not (map and e) or not (s or reads) then
		return nil
	end
	local slow = if w.calm then 1.8 else 1
	local glow: any = nil
	local r = Reel.new()
	r:always(function()
		w.hush(false)
		if glow then
			glow.off(0.05)
		end
		if s then
			w.shades.away(s)
		end
	end)

	-- how far it is out, its hand round the edge, its head to one side (0..1)
	local out, grip, laid = 1, 1, 0
	local stood = CFrame.identity
	local breath = -math.huge -- when the light went last (it may not go again within a second)
	local function pose()
		if not (e and s) then
			return
		end
		local inner = if e.side > 0 then "Right" else "Left" -- (it faces them)
		local edge = e.corner + UP * 4.3
		s.at = stood - e.way * (e.hides * (1 - out)) - e.out * (BACK * math.min(1, (1 - out) * 1.8))
		s.lean = -e.side * 14 * out
		s.bow = 14 * out
		s.stare = 1
		s.tilt = -e.side * (12 + 30 * laid) * out
		local from, over, to = edge - e.out + e.way * 0.1, edge + e.way * 0.6 + e.out * 0.1, edge - e.way * 0.15 + e.out * 0.16
		s.hands = {
			[inner] = {
				at = from:Lerp(over, grip):Lerp(over:Lerp(to, grip), grip),
				fingers = (-e.way - UP * 0.15).Unit,
				palm = -e.out,
				weight = 1,
			},
		}
		s.open = { [inner] = -0.5 }
	end

	-- it goes back behind the stone, its fingers last, and is gone
	local function goes(seen: boolean)
		if not (e and s) then
			return
		end
		local corner, other, body = e.corner, e.other, s
		r:cut()
		r:during(0, 0.27 * slow, function(k)
			out = 1 - smooth(k)
			pose()
		end)
		r:during(0.14 * slow, 0.36 * slow, function(k)
			grip = 1 - smooth(k)
			pose()
		end)
		if seen then
			r:at(0.22 * slow, function()
				w.say("BlowSoft", corner + UP * 4)
				if w.now() - breath > 1.1 then
					w.dark.dim(if w.calm then 0.4 else 0.12, 0.25, if w.calm then 1.4 else 0.7, if w.calm then 0.5 else 0.1)
				end
				w.rumble(0.35)
				glow.off(0.1)
			end)
			-- (and it has not gone far)
			r:at(2.2, function()
				w.say("ScratchOne", other + UP * 3.6, 0.7)
			end)
		end
		r:at(0.38 * slow, function()
			w.shades.away(body)
			glow.off(0.3)
		end)
		r:at(2.6, function()
			w.hush(false)
		end)
	end

	-- it stands there: under the sheet that goes down, or in the dark; `shown` seconds later one sees it
	local function stands(shown: number)
		if not (e and s) then
			r:ends(r.t)
			return
		end
		local corner, way, body = e.corner, e.way, s
		r:cut()
		w.shades.put(body, e.stands, w.eye().Position, "undead_shambler", 2)
		stood = body.at
		-- (the candles at the foot of the pier are upon its face)
		glow = w.shades.glow(corner + way * 2.4 + e.out * 0.6 + UP * 2.6, WARM, 6, 1.1, true)
		pose()
		r:at(shown, function()
			w.say("Nails", corner + UP * 4.3, 0.5)
		end)
		r:during(shown, shown + STANDS * slow, function(k)
			laid = smooth(k)
			pose()
		end)
		-- they come toward it, or round it
		r:when(0.1, 9, function()
			local to = w.eye().Position - corner
			return to:Dot(way) > -0.3 or (to * Vector3.new(1, 0, 1)).Magnitude < 2.4
		end, function()
			goes(true)
		end)
		r:when(shown, 7.5, function()
			return Fright.sees(w, w.shades.head(body), 52)
		end, function()
			r:at(r.t + STANDS * slow, function()
				goes(true)
			end)
		end, function()
			goes(false)
		end)
	end

	r:at(0, function()
		w.hush(true)
	end)
	if reads then
		r:at(0.5, function()
			w.say("Breath", "left")
		end)
		r:when(0, 60, function()
			return w.page() ~= ""
		end, function()
			e = edgeOf(w, map)
			s = if e then w.shades.body(BODY) else nil
			stands(SHEET)
		end, function()
			r:ends(r.t)
		end)
	else
		r:at(0, function()
			breath = w.now()
			w.say("BlowSoft", e.corner + UP * 4, 0.6)
			w.dark.dim(0.08, if w.calm then 0.4 else 0.3, if w.calm then 1.2 else 0.5, if w.calm then 0.5 else 0.08)
		end)
		r:at(if w.calm then 0.7 else 0.2, function()
			stands(0.25)
		end)
	end
	return r
end

--==========================================================================
function ReadsWithYou.begin(w: Fright.World, spot: any?): Reel.Reel?
	local which = if spot then spot.which elseif w.seen <= FINGER then w.seen else w.random:NextInteger(SHADOW, FINGER)
	if which == STONE then
		return behindThePier(w)
	end
	local sheet = if w.page() == "" then w.sheet() else nil
	return if sheet then uponTheSheet(w, sheet, which == FINGER, spot ~= nil and spot.late == true) else nil
end

return ReadsWithYou :: Fright.Module
