--!strict
--[[
	Frights.Words (2026-12-30)
	SOMEBODY IS NOT DONE WRITING. Five lids of coffins stand by the walls, words scratched on the side that was inside: HELP M-. Whoever
	cut them lay under it. He is never seen, he writes when nobody looks, and after the first time he writes to them.

	THE FIRST TIME: HE CALLS AGAIN. They have read a lid and look away from it.
	    0        nails in wood, at their back. In fresh pale strokes, under the old words: HELP ME. HELP ME
	    LOOK     the nail stops in the middle of a letter. Nobody is there
	    1.1      and he is dragged off it: four nails go down the wood into the ground, before their eyes; something falls
	  They never look round: he cuts it to the end, and they hear how he is dragged away.

	From the second time on, whoever has read a lid and looks away is called back by three strokes of a nail.

	THE SECOND TIME: BEHIND YOU
	    LOOK     the old words are gone. It says: BEHIND YOU
	    TURNED   nobody. 1.1 a nail, at the lid
	    LOOK     STILL BEHIND YOU
	    0.55     a breath in their neck, and the flame shrinks from it
	  They do not turn round: STILL is cut over it before their eyes, and then the breath.
	  A friend stands near them: THAT IS NOT YOUR FRIEND. And when they look again: DO NOT TELL IT.

	THE THIRD TIME: DO NOT TURN ROUND
	    LOOK     the lid is bare. Then nails, before their eyes, letter by letter: DO NOT. TURN. ROUND
	    0.9      after the last stroke somebody draws breath, close behind them. 2.3 at the one ear. 3.6 at the other
	  TURNED     it has stood there all the time, far off in the black: the eyes open, find them, and shut (EndOfPassage.glimpse).
	             (Where a wall is behind them: nobody.) And nails at the lid: IT SAW YOU
	  They stand and do not turn round, for five seconds: GOOD

	THE FOURTH TIME: YOU CAME BACK, says the lid. They look away, and nails; they look again: WHY. A sigh, out of the wood.
	(The third and the fourth may also wait for them at a lid they walk toward and have not read yet: then nothing calls.)

	After that the second, the third and the fourth in turn. In the end the old words are there again: when nobody looks at the lid any
	more, or in the moment in which the flame sinks, for whoever cannot take their eyes off it.

	Nobody comes to them here, and nothing is loud. For somebody who has asked for less motion the four nails go down slowly, and the
	flame does not go out, it sinks. What he says is never advice that could kill: not RUN, and nothing of the one who hunts.

	What it stands on: the words are found by their name in the area's folder "Words" (the plates before the lids: tools/BuildTombs).
	The letters are strokes (Fear/Chalk) on this screen only; a friend reads the old words.

	Location: ReplicatedStorage.Shared.Fear.Frights.Words
]]

local Fear = script.Parent.Parent
local Chalk = require(Fear.Chalk)
local EndOfPassage = require(script.Parent.EndOfPassage) :: any
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)

local Words = {}

Words.says = {} :: { string } -- what he has cut into the lid, or is cutting: row by row (asked by the tests)

type Lid = { plate: BasePart, label: TextLabel }
export type Spot = { key: any, lid: Lid, ahead: boolean } -- `ahead`: they walk toward it, and have not read it
type Row = { text: string, y: number, high: number } -- `y`: so many studs over the middle of the old words

local FOLDER, PLATE = "Words", "Words"
local MANY = 5 -- so many are in the place; until all are here it is looked for more of them
local READ = 8.5 -- studs: from there one reads it
local DARK = 13.5 -- studs: farther off than this the lantern shows nothing of it
local FRIEND = 14 -- studs: so near a friend is meant

local FRESH = Color3.fromRGB(172, 145, 108) -- wood that has just been cut (lighter shone like a lamp in the light of the lantern)
local DEEP = Color3.fromRGB(44, 31, 24) -- the dark side of a cut
local CUT = Enum.Material.SmoothPlastic
local WOOD = -0.04 -- the boards are so far behind the middle of the plate
local EDGE = 0.2 -- so far from the edge of the wood he keeps
local STROKE, THICK = 0.055, 0.03

-- What he goes on with: the words nobody let him finish (the others he says again).
local AGAIN: { [string]: string } = { ["HELP M-"] = "HELP ME", ["DO NOT RU-"] = "DO NOT RUN", ["HE HEARS"] = "HE HEARS ME" }

--==========================================================================
-- HIS HAND: a letter as nails cut it, in strokes (right and up, in tenths of its height)
--==========================================================================
local HAND: { [string]: string } = {
	A = "0 0 2.4 10; 2.4 10 4.8 0; 0.9 3.6 4 3.4",
	B = "0 0 0 10; 0 10 3.6 8.6 3.4 6 0 5.2; 0 5.2 4.2 4 4 1.2 0 0",
	C = "4.2 8.6 2.2 10 0 7.6 0 2.6 2 0 4.2 1.4",
	D = "0 0 0 10; 0 10 3.4 8.4 4.2 5 3.2 1.6 0 0",
	E = "0 0 0 10; 0 10 4 9.7; 0 5.2 3 5.4; 0 0 4 0.3",
	F = "0 0 0 10; 0 10 4 9.7; 0 5.2 3 5.4",
	G = "4.2 8.6 2.2 10 0 7.4 0 2.6 2 0 4.2 1.4 4.2 4.4 2.4 4.4",
	H = "0 0 0 10; 4.2 0 4.2 10; 0 5.2 4.2 4.8",
	I = "0 0 0 10",
	K = "0 0 0 10; 4 10 0 4.6; 1.4 6 4.2 0",
	L = "0 10 0 0; 0 0 3.8 0.3",
	M = "0 0 0.6 10; 0.6 10 2.8 3.4; 2.8 3.4 5 10; 5 10 5.6 0",
	N = "0 0 0 10; 0 10 4.2 0; 4.2 0 4.2 10",
	O = "2.2 10 0 7.4 0 2.6 2.2 0 4.4 2.6 4.4 7.4 2.2 10",
	P = "0 0 0 10; 0 10 4 8.8 3.8 5.6 0 4.6",
	R = "0 0 0 10; 0 10 4 8.8 3.8 6 0 5; 1.4 5.2 4.4 0",
	S = "4 8.8 2 10 0.2 8 0.8 6 3.6 4.2 4 2.2 2 0 0 1.4",
	T = "0 10 4.6 9.8; 2.3 10 2.3 0",
	U = "0 10 0 2.6 2.1 0 4.2 2.6 4.2 10",
	V = "0 10 2.2 0; 2.2 0 4.4 10",
	W = "0 10 1.4 0; 1.4 0 2.9 6.6; 2.9 6.6 4.4 0; 4.4 0 5.8 10",
	Y = "0 10 2.1 5; 4.2 10 2.1 5; 2.1 5 2.1 0",
	["-"] = "0 5 3.4 5.5",
}
local GAP, SPACE = 1.5, 3 -- between two letters, between two words

type Letter = { wide: number, lines: { Chalk.Line } }
local LETTERS: { [string]: Letter } = {}
for letter, def in HAND do
	local one: Letter = { wide = 0, lines = {} }
	for line in string.gmatch(def, "[^;]+") do
		local points: Chalk.Line = {}
		for x, y in string.gmatch(line, "([%d%.]+) ([%d%.]+)") do
			local p = Vector2.new(tonumber(x) or 0, tonumber(y) or 0)
			one.wide = math.max(one.wide, p.X)
			table.insert(points, p)
		end
		table.insert(one.lines, points)
	end
	LETTERS[letter] = one
end

-- Half the breadth of a lid, so high over the middle of the words: it is widest at the shoulders.
local function breadth(y: number): number
	return if y > 0.95 then 1.26 - 0.31 * (y - 0.95) else 1.26 - 0.092 * (0.95 - y)
end

type Cut = { pale: Chalk.Stroke, dark: Chalk.Stroke } -- fresh wood, and the dark side of it
type Nail = { points: Chalk.Line, wide: number, first: boolean, from: number, to: number, cut: Cut? } -- one stroke; `first`: of a letter
type Pen = { nails: { Nail }, next: number, t: number, long: number, ends: { number } } -- `ends`: the last stroke of each row

-- The strokes of these rows, one after the other, as somebody cuts them who does `speed` studs a second.
local function plan(r: Random, list: { Row }, speed: number): Pen
	local pen: Pen = { nails = {}, next = 1, t = 0, long = 0, ends = {} }
	local t = 0
	for i, row in list do
		local units = -GAP
		for letter in string.gmatch(row.text, ".") do
			local l = LETTERS[letter]
			units += if l then l.wide + GAP else SPACE
		end
		local k = math.min(row.high / 10, 2 * (breadth(row.y) - EDGE) / units)
		local x = -units * k / 2
		local wide = math.clamp(k * 0.76, 0.034, STROKE) -- (small letters are cut finer)
		for letter in string.gmatch(row.text, ".") do
			local l = LETTERS[letter]
			if not l then
				x += SPACE * k
				t += 0.5 / speed
				continue
			end
			local size, turn = k * r:NextNumber(0.93, 1.08), math.rad(r:NextNumber(-4, 4))
			local cos, sin = math.cos(turn) * size, math.sin(turn) * size
			local middle = Vector2.new(x + l.wide * k / 2, row.y + r:NextNumber(-0.03, 0.03))
			for n, line in l.lines do
				local points: Chalk.Line, long = {}, 0
				for j, p in line do
					local a, b = p.X - l.wide / 2, p.Y - 5
					points[j] = middle + Vector2.new(a * cos - b * sin + r:NextNumber(-0.012, 0.012), a * sin + b * cos + r:NextNumber(-0.012, 0.012))
					long += if j > 1 then (points[j] - points[j - 1]).Magnitude else 0
				end
				-- (a nail does not stop where it should)
				local last = #points
				points[last] += (points[last] - points[last - 1]).Unit * r:NextNumber(0, 0.06)
				table.insert(pen.nails, { points = points, wide = wide, first = n == 1, from = t, to = t + long / speed, cut = nil })
				t += (long + 0.16) / speed
			end
			x += (l.wide + GAP) * k
		end
		pen.ends[i] = #pen.nails
		t += 0.8 / speed
	end
	pen.long = t
	return pen
end

-- One under the other; the first one `top` studs over the middle of the old words.
local function rows(top: number, high: number, texts: { string }): { Row }
	local list: { Row } = {}
	for i, text in texts do
		list[i] = { text = text, y = top - (i - 1) * high * 1.26, high = high }
	end
	return list
end

--==========================================================================
-- THE LIDS
--==========================================================================
local lids: { Lid } = {}
local askedAt = -math.huge
local visit, place = 0, nil :: any -- (what is known holds for one visit; a test has a table of facts of its own)
local known: { [Instance]: { last: number, long: number } } = {} -- when each was last read, and for how long

local function all(w: Fright.World): { Lid }
	if visit ~= w.visit or place ~= w.facts then
		visit, place = w.visit, w.facts
		table.clear(known)
		table.clear(lids)
		askedAt = -math.huge
	end
	for i = #lids, 1, -1 do
		if not lids[i].plate.Parent then
			table.remove(lids, i)
		end
	end
	local now = w.now()
	if #lids < MANY and math.abs(now - askedAt) > 4 then
		askedAt = now
		local folder = w.find(FOLDER)
		local there: { Instance } = if folder then folder:GetChildren() else {}
		table.clear(lids)
		for _, p in there do
			local label = if p.Name == PLATE and p:IsA("BasePart") then p:FindFirstChildWhichIsA("TextLabel", true) else nil
			if label then
				table.insert(lids, { plate = p :: BasePart, label = label :: TextLabel })
			end
		end
	end
	return lids
end

local function gapTo(w: Fright.World, at: Vector3): number
	return ((at - w.eye().Position) * Vector3.new(1, 0, 1)).Magnitude
end

-- Is any of it in the picture, and is there light on it?
local function inPicture(w: Fright.World, lid: Lid): boolean
	if gapTo(w, lid.plate.Position) > DARK then
		return false
	end
	for _, x in { 0, -1.1, 1.1 } do
		if Fright.sees(w, (lid.plate.CFrame * CFrame.new(x, 0, 0)).Position, 62) then
			return true
		end
	end
	return false
end

-- Do they look at it, near enough to read it?
local function reads(w: Fright.World, lid: Lid): boolean
	return gapTo(w, lid.plate.Position) < READ and Fright.sees(w, lid.plate.Position, 36)
end

--==========================================================================
-- HIM
--==========================================================================
type Him = {
	bare: () -> (), -- nothing stands on the wood
	small: () -> (), -- only the old words, in one row at the top, so that he has room under them
	stands: (list: { Row }) -> (), -- it is there
	begins: (list: { Row }, speed: number) -> (), -- he begins to cut it
	writes: (dt: number) -> boolean, -- and goes on. True: he has done
	done: () -> number, -- so many rows he has cut
	dragged: (k: number) -> (), -- his nails go down the wood, from where he was just writing: 0 .. 1
	nail: (many: number, share: number) -> (), -- one hears him: strokes, one after the other
	step: (dt: number) -> (), -- the dust falls
	asItWas: () -> (),
}

local function newHim(w: Fright.World, r: Reel.Reel, lid: Lid): Him
	local him = {} :: Him
	local plate, label = lid.plate, lid.label
	local was, size, place = label.TextTransparency, label.Size, label.Position
	local at, out = plate.Position, plate.CFrame.LookVector
	local face = at + out * WOOD
	local board = Chalk.board(w, at + out, -out, plate.CFrame.UpVector, 2)
	-- (no ray meets a lid: where its boards are is reckoned)
	board.cast = function(from: Vector3, way: Vector3): Sense.Hit?
		local far = (from - face):Dot(out) / math.max(-way.Unit:Dot(out), 0.01)
		local hit: Sense.Hit = { at = from + way.Unit * far, normal = out, far = far, thing = plate :: Instance }
		return hit
	end

	local pale: Chalk.Drawing?, dark: Chalk.Drawing? = nil, nil
	local pen: Pen? = nil
	local tracks: { Cut }? = nil
	function him.asItWas()
		for _, d in { pale :: any, dark } do
			Chalk.away(d)
		end
		pale, dark, pen, tracks = nil, nil, nil, nil
		table.clear(Words.says)
		label.TextTransparency, label.Size, label.Position = was, size, place
	end
	r:always(function()
		him.asItWas()
		w.hush(false)
	end)

	-- A cut in the wood: it is there, but nothing is to be seen of it.
	local function cut(points: Chalk.Line, wide: number): Cut
		local light, deep = pale or Chalk.new(w, FRESH, CUT), dark or Chalk.new(w, DEEP, CUT)
		pale, dark = light, deep
		local below: Chalk.Line = {}
		for i, p in points do
			below[i] = p + Vector2.new(0.024, -0.02)
		end
		return { pale = Chalk.line(light, board, points, wide), dark = Chalk.line(deep, board, below, wide) }
	end
	local function grow(c: Cut, k: number)
		Chalk.grow(c.pale, k, THICK)
		Chalk.grow(c.dark, k, THICK * 0.5)
	end
	local function dust(c: Cut, chance: number)
		if pale and w.random:NextNumber() < chance then
			Chalk.dust(pale, c.pale, 1)
		end
	end
	function him.bare()
		him.asItWas()
		label.TextTransparency = 1
	end
	function him.small()
		him.asItWas()
		label.Size = UDim2.new(size.X.Scale, size.X.Offset, size.Y.Scale * 0.4, size.Y.Offset * 0.4)
	end
	local function says(list: { Row })
		for _, row in list do
			table.insert(Words.says, row.text)
		end
	end
	function him.stands(list: { Row })
		says(list)
		for _, n in plan(w.random, list, 1).nails do
			grow(cut(n.points, n.wide), 1)
		end
	end
	function him.begins(list: { Row }, speed: number)
		says(list)
		pen = plan(w.random, list, speed)
	end
	function him.writes(dt: number): boolean
		local p = pen
		if not p then
			return true
		end
		p.t += dt
		while p.next <= #p.nails do
			local n = p.nails[p.next]
			if n.from > p.t then
				break
			end
			local c = n.cut or cut(n.points, n.wide)
			if n.first and not n.cut then
				w.say(if w.random:NextNumber() < 0.5 then "ScratchOne" else "Nails", at, w.random:NextNumber(0.9, 1.4))
			end
			n.cut = c
			local k = math.min(1, (p.t - n.from) / math.max(n.to - n.from, 1e-3))
			grow(c, k)
			dust(c, 0.4)
			if k < 1 then
				break
			end
			p.next += 1
		end
		return p.t >= p.long
	end
	function him.done(): number
		local p, many = pen, 0
		if p then
			for _, last in p.ends do
				many += if p.next > last then 1 else 0
			end
		end
		return many
	end
	function him.dragged(k: number)
		local p = pen
		if not p then
			return
		end
		local four: { Cut } = tracks or {}
		if not tracks then
			local n = p.nails[math.min(p.next, #p.nails)]
			local tip = if n.cut then Chalk.tip(n.cut.pale) else nil
			local x, y = n.points[1].X, n.points[1].Y
			if tip then
				x, y = (tip - at):Dot(board.right), (tip - at):Dot(board.up)
			end
			-- (a hand is broad, and it is pulled toward the middle of the wood)
			local wide = breadth(y) - 0.45
			x = math.clamp(x, -wide, wide)
			local aside = -x * 0.8 + w.random:NextNumber(-0.25, 0.25)
			for i = 1, 4 do
				local from = y - (if i == 1 or i == 4 then 0.1 else 0) - w.random:NextNumber(0, 0.05)
				local line: Chalk.Line = {}
				for s = 0, 7 do
					local on = s / 7
					local down = from + (-3.9 - from) * on
					local over = x + (i - 2.5) * 0.17 + aside * on * on + math.sin(on * 6) * 0.05 + w.random:NextNumber(-0.012, 0.012)
					local most = breadth(down) - 0.1
					line[s + 1] = Vector2.new(math.clamp(over, -most, most), down)
				end
				four[i] = cut(line, STROKE)
			end
			tracks = four
		end
		for _, c in four do
			grow(c, k)
			dust(c, if k < 1 then 0.6 else 0)
		end
	end
	function him.nail(many: number, share: number)
		for i = 0, many - 1 do
			r:at(i * 0.24, function()
				w.say("ScratchOne", at, share)
			end)
		end
	end
	function him.step(dt: number)
		if pale then
			Chalk.step(pale, dt)
		end
	end
	return him
end

--[[
	The old words come back as soon as nobody looks at the lid any more. `waits`: seconds they are given to look at all. Whoever does not
	take their eyes off it for `most` seconds sees the flame sink, and it is as it was.
]]
local function leave(w: Fright.World, r: Reel.Reel, lid: Lid, him: Him, from: number, waits: number, most: number)
	local looked, gone = 0, 0
	r:at(from + 0.8, function()
		w.hush(false)
	end)
	r:during(from, from + 60, function(_, _, dt)
		him.step(dt)
		if inPicture(w, lid) then
			looked += dt
			gone = 0
		else
			gone += dt
		end
		if gone > (if looked > 0.25 then 0.4 else waits) then
			r:cut() -- (nothing is left to come: it is over)
		elseif looked > most and w.dark.dim(0, 0.45, 0.8, 0) then
			r:cut()
			r:at(if w.calm then 0.7 else 0.05, him.asItWas)
			r:at(1.2, function() end)
		end
	end)
end

--==========================================================================
-- THE FOUR TIMES
--==========================================================================
local function heCallsAgain(w: Fright.World, r: Reel.Reel, lid: Lid, him: Him)
	him.small()
	local again = AGAIN[lid.label.Text] or lid.label.Text
	him.begins(rows(-0.1, 0.56, { again, again, again }), 8.5)
	r:during(0, 14, function(_, _, dt)
		him.step(dt)
		local caught = inPicture(w, lid)
		if not caught and not him.writes(dt) then
			return
		end
		r:cut()
		w.hush(true)
		local from = if caught then 1.1 else 0.5
		local long = if w.calm then 0.9 else 0.3
		r:during(0, from, function(_, _, dt2)
			him.step(dt2)
		end)
		r:at(from, function()
			w.say("Scratch", lid.plate.Position, 2.2, 0.9)
			w.rumble(0.4)
		end)
		r:during(from, from + long, function(k, _, dt2)
			him.dragged(k * k)
			him.step(dt2)
		end)
		r:at(from + long + 0.18, function()
			w.say("KnockDull", lid.plate.Position - Vector3.new(0, 3, 0), 1, 0.9)
		end)
		leave(w, r, lid, him, from + long, 4.5, 5)
	end)
end

local function behindYou(w: Fright.World, r: Reel.Reel, lid: Lid, him: Him)
	local friend = false
	for _, floor in w.others() do
		friend = friend or gapTo(w, floor) < FRIEND
	end
	him.stands(if friend then rows(1.4, 0.72, { "THAT IS", "NOT YOUR", "FRIEND" }) else rows(0.58, 0.76, { "BEHIND", "YOU" }))
	local function breath()
		r:cut()
		w.say("Breath", "behind", 1.6)
		w.dark.dim(0.4, 0.5, 0.9, 0.35)
		leave(w, r, lid, him, 0.6, 0.4, 3.5)
	end
	-- they have turned round, and there is nobody
	local function again()
		r:cut()
		if friend then
			him.bare()
			him.stands(rows(0.95, 0.76, { "DO NOT", "TELL IT" }))
		else
			him.stands(rows(1.5, 0.76, { "STILL" }))
		end
		r:at(1.1, function()
			w.say("ScratchOne", lid.plate.Position, 1.7)
		end)
		local read = 0
		r:during(0, 8, function(_, _, dt)
			read += if reads(w, lid) then dt else 0
			if read > 0.55 then
				breath()
			end
		end)
	end
	r:when(0, 8, function()
		return reads(w, lid)
	end, function()
		r:cut()
		w.hush(true)
		local read, begun = 0, false
		r:during(0, 30, function(_, _, dt)
			him.step(dt)
			local looks = inPicture(w, lid)
			read += if looks then dt else 0
			if not looks and not begun then
				-- (a glance is not enough: it was not read)
				if read > 0.4 then
					again()
				else
					r:cut()
				end
			elseif read > 2.8 then
				if friend then
					breath()
				elseif not begun then
					begun = true
					him.begins(rows(1.5, 0.76, { "STILL" }), 7)
				elseif him.writes(dt) then
					breath()
				end
			end
		end)
	end)
end

local function doNotTurn(w: Fright.World, r: Reel.Reel, lid: Lid, him: Him)
	him.bare()
	local function turned()
		r:cut()
		him.bare()
		him.stands(rows(0.95, 0.85, { "IT SAW", "YOU" }))
		local gone = EndOfPassage.glimpse(w, r, 2, function()
			for i = 0, 3 do
				r:at(r.t + 0.4 + i * 0.19, function()
					w.say("ScratchOne", lid.plate.Position, 1.5)
				end)
			end
		end)
		r:when(0.1, 9, function()
			return reads(w, lid)
		end, function()
			r:cut()
			gone()
			r:at(0.15, function()
				w.say("BlowSoft", lid.plate.Position, 1.1)
				w.rumble(0.5)
			end)
			leave(w, r, lid, him, 0.9, 0.4, 3)
		end)
	end
	r:when(0, 12, function()
		return reads(w, lid)
	end, function()
		r:cut()
		him.begins(rows(1.45, 0.74, { "DO NOT", "TURN", "ROUND" }), 5.6)
		-- (and then it is behind them, at the one ear, at the other)
		local ear = if Fright.side(w) < 0 then "left" else "right"
		local breaths: { { at: number, sound: string, from: string } } = {
			{ at = 0.9, sound = "BreathIn", from = "behind" },
			{ at = 2.3, sound = "Breath", from = ear },
			{ at = 3.6, sound = "Breath", from = if ear == "left" then "right" else "left" },
		}
		local since, gone, breath = 0, 0, 1
		r:during(0.5, 40, function(_, _, dt)
			him.step(dt)
			if not inPicture(w, lid) then
				gone += dt
				if him.done() >= 2 then
					turned()
				elseif gone > 4 then
					r:cut() -- (they are not here any more)
				end
				return
			end
			gone = 0
			if him.done() == 1 then
				w.hush(true)
			end
			if not him.writes(dt) then
				return
			end
			since += dt
			local one = breaths[breath]
			if one and since > one.at then
				breath += 1
				w.say(one.sound, one.from :: any, 1.6)
				w.dark.dim(0.72, 0.4, 0.6, 0.3)
			elseif since > 5 then
				r:cut()
				him.begins(rows(-1.45, 0.62, { "GOOD" }), 5)
				r:during(0, 2, function(_, _, dt2)
					him.writes(dt2)
					him.step(dt2)
				end)
				leave(w, r, lid, him, 2, 0.4, 1.2)
			end
		end)
	end)
end

local function youCameBack(w: Fright.World, r: Reel.Reel, lid: Lid, him: Him)
	him.stands(rows(1.45, 0.76, { "YOU", "CAME", "BACK" }))
	r:when(0, 12, function()
		return reads(w, lid)
	end, function()
		r:cut()
		him.begins(rows(-1.5, 0.7, { "WHY" }), 4.5)
		local read, begun = 0, false
		r:during(0, 30, function(_, _, dt)
			him.step(dt)
			local looks = inPicture(w, lid)
			read += if looks then dt else 0
			begun = begun or (not looks and read > 0.5) or read > 3
			if begun and him.writes(dt) then
				r:cut()
				r:at(0.7, function()
					w.say("Breath", lid.plate.Position, 1.8, 0.85)
				end)
				leave(w, r, lid, him, 0.2, 5, 2.4)
			elseif not begun and not looks then
				r:cut() -- (it was only a glance)
			end
		end)
	end)
end

local TIMES = { heCallsAgain, behindYou, doNotTurn, youCameBack }

--==========================================================================
-- WHERE
--==========================================================================
-- Which of the four it is: 1 .. 4, and then the last three again and again.
local function time(seen: number): number
	return if seen < 4 then seen + 1 else 2 + (seen - 4) % 3
end

function Words.spot(w: Fright.World): Spot?
	local eye, now = w.eye(), w.now()
	for _, lid in all(w) do
		local at = lid.plate.Position
		local gap = gapTo(w, at)
		if gap > 20 or math.abs(at.Y - eye.Position.Y) > 6 or (eye.Position - at):Dot(lid.plate.CFrame.LookVector) < 1.5 then
			continue
		end
		local have = known[lid.plate]
		if reads(w, lid) then
			known[lid.plate] = { last = now, long = (if have then have.long else 0) + 0.2 }
		elseif have then
			-- read, and now it is at their back
			if have.long > 0.5 and now - have.last > 0.3 and now - have.last < 9 and gap > 3 and gap < 12 and not inPicture(w, lid) then
				local hit = w.cast(eye.Position, at - eye.Position)
				if not hit or hit.far > (at - eye.Position).Magnitude - 1 then
					return { key = lid.plate, lid = lid, ahead = false }
				end
			end
		elseif time(w.seen) > 2 and gap > DARK and w.speed() > 2 and Fright.sees(w, at, 40) then
			-- they walk toward one that they have not read in this visit, and it is still in the dark
			return { key = lid.plate, lid = lid, ahead = true }
		end
	end
	return nil
end

function Words.begin(w: Fright.World, spot: any?): Reel.Reel?
	local at: Spot? = spot
	local lid = if at then at.lid else nil
	if not lid then
		local near = DARK
		for _, l in all(w) do
			local gap = gapTo(w, l.plate.Position)
			if gap < near and (w.eye().Position - l.plate.Position):Dot(l.plate.CFrame.LookVector) > 1.5 then
				lid, near = l, gap
			end
		end
	end
	if not lid or not lid.plate.Parent then
		return nil
	end
	local his = lid
	local r = Reel.new()
	-- (not before their eyes)
	r:when(0, 8, function()
		return not inPicture(w, his)
	end, function()
		r:cut()
		local him, which = newHim(w, r, his), time(w.seen)
		him.bare()
		if which > 1 and not (at and at.ahead) then
			him.nail(3, 1.5) -- he calls them
		end
		TIMES[which](w, r, his, him)
	end)
	return r
end

return Words :: Fright.Module
