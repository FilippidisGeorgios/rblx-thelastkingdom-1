--!strict
--[[
	Fear.FarFace (2026-12-30)
	The face at the end of a long passage: two white eyes and a crooked grin, in a dark where nothing else is to be seen. Sight ends
	at twenty studs below the ground (configs/LightZones), so what is meant to be seen farther off is hung near this player's eyes, as
	far flames are (Shared/Nearer): it is where it would be on the wall, as large as it would be there, and whoever shows it must ask by
	a ray of his own whether something stands between. `draw` belongs at the end of every picture, after the camera.

	The same pieces as the face that lies IN a wall near by (Fear/WallFace.pieces), without the hollows: they are black on black. It has
	a head too, though nobody sees it: what of the face there is goes round it when it turns (`turn` of the look), so that at forty
	studs one can tell whether it looks at you or past you.

	It is for the black: far off, or near by when every light is out. There it must be no drawing: its eyes are balls between two
	heavy lids, in the shadow of the upper one; its teeth are many and thin, and each grows out of the dark. (The lids are black, so
	before a wall in the light one would see them.)

	Location: ReplicatedStorage.Shared.Fear.FarFace (client only)
]]

local Nearer = require(script.Parent.Parent.Nearer)
local WallFace = require(script.Parent.WallFace)

local FarFace = {}

export type Far = {
	part: Part, -- where it hangs
	goal: Vector3, -- and where it is
	small: number, -- how much smaller it is drawn there
	gui: BillboardGui,
	frames: { [number]: { Frame } }, -- by the number of their piece: an eye and its two lids; a pupil; two teeth
	jaw: { [number]: boolean }, -- these are teeth of the jaw
	shown: boolean,
}

-- the sheet it is drawn on, in studs, and where the middle between the eyes lies on it
local WIDE, HIGH = 6, 8
local DOWN = 1.4
-- (in a black that has no measure it is larger than the one near by: at forty studs a tooth must still be a tooth)
local LARGE = 2
-- (and its pupils must still be seen, and seen to go)
local PUPIL, ROLL = 1.2, 1.15
-- Two round eyes in the dark are an owl. A heavy lid, a little lower at the nose, makes them look at you: so much of the opening it
-- covers, so steep it is (the lower one less), and so far its shadow falls (of its own height).
local LID, SLANT, UNDER = 0.26, 12, 5
local LID_WIDE, LID_HIGH, SHADE = 1.5, 0.8, 0.3
-- half as broad as the head it lies on
local ROUND = 2.3
-- studs from the middle of its mouth to the corners
local CORNER = 1.45

local BLACK = Color3.new()
local WHITE = Color3.fromRGB(255, 255, 255)
local BONE = Color3.fromRGB(214, 208, 188)
local function fades(...: { number }): NumberSequence
	local list = {}
	for _, p in { ... } do
		table.insert(list, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(list)
end
local ROOT = fades({ 0, 0.92 }, { 0.32, 0.3 }, { 0.62, 0 }, { 1, 0.08 }) -- a tooth, from its root to its end
local EDGE = fades({ 0, 0 }, { 1 - SHADE, 0 }, { 1, 1 }) -- a lid, from above to its edge

local ALL: WallFace.Look = { eyes = 1, grin = 1, gape = 1, gaze = Vector2.zero, pupil = 1 }

local function frame(gui: BillboardGui, name: string, color: Color3, order: number, round: number, fade: NumberSequence?, turned: boolean?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Visible = false
	f.ZIndex = order
	if round > 0 then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(round, 0)
		corner.Parent = f
	end
	if fade then
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = if turned then -90 else 90
		gradient.Transparency = fade
		gradient.Parent = f
	end
	f.Parent = gui
	return f
end

function FarFace.new(parent: Instance, screen: Instance): Far
	local part = Instance.new("Part")
	part.Name = "FarFace"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = parent
	local gui = Instance.new("BillboardGui")
	gui.Name = "FarFace"
	gui.Adornee = part
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromScale(WIDE, HIGH)
	-- (the middle of the sheet lies under the middle between the eyes)
	gui.StudsOffsetWorldSpace = Vector3.new(0, DOWN - HIGH / 2, 0)
	gui.Enabled = false
	local frames: { [number]: { Frame } }, jaw: { [number]: boolean } = {}, {}
	for i, piece in WallFace.pieces(ALL) do
		if piece.kind == "eye" then
			frames[i] = { frame(gui, "eye", WHITE, 1, 0.5), frame(gui, "lid", BLACK, 3, 0, EDGE), frame(gui, "lid", BLACK, 3, 0, EDGE, true) }
		elseif piece.kind == "pupil" then
			frames[i] = { frame(gui, "pupil", BLACK, 2, 0.5) }
		elseif piece.kind == "tooth" then
			-- (those in the corners of the mouth are deeper in the dark; those of the jaw stand the other way up)
			local deep = math.min(1, math.abs(WallFace.SPOTS[piece.spot].X) / CORNER) ^ 2
			jaw[i] = piece.drop > 0
			frames[i] = {}
			for j = 1, 2 do
				frames[i][j] = frame(gui, "tooth", BONE:Lerp(BLACK, 0.45 * deep + 0.07 * ((i * 7 + j * 5) % 3)), 4, 0.42, ROOT, jaw[i])
			end
		end
	end
	gui.Parent = screen
	return { part = part, goal = Vector3.zero, small = 1, gui = gui, frames = frames, jaw = jaw, shown = false }
end

-- At this place of a wall (between the eyes).
function FarFace.at(far: Far, at: Vector3)
	far.goal = at
end

-- At the end of every picture, when the camera stands where it will be drawn from.
function FarFace.draw(far: Far, eye: Vector3)
	if not far.shown then
		return
	end
	local k = Nearer.put(far.part, eye, far.goal)
	if math.abs(k - far.small) > 1e-3 * k then
		far.small = k
		far.gui.Size = UDim2.fromScale(WIDE * k, HIGH * k)
		far.gui.StudsOffsetWorldSpace = Vector3.new(0, (DOWN - HIGH / 2) * k, 0)
	end
end

--[[
	`tilt`: degrees the whole face is laid to one side; `much`: how much of it is there (0..1), for something that goes past;
	`lid`: how much of its eyes the lids cover (nil: as when it looks at somebody; 0: wide open, it is afraid itself).
]]
function FarFace.set(far: Far, look: WallFace.Look, tilt: number?, much: number?, lid: number?)
	local all = math.clamp(much or 1, 0, 1)
	local aside = tilt or 0
	local c, s = math.cos(math.rad(aside)), math.sin(math.rad(aside))
	local turn = math.rad(math.clamp(look.turn or 0, -50, 50))
	local cover = (lid or LID) * (1 - 0.6 * math.clamp(look.gape, 0, 1))
	-- x, y: from between its eyes, in studs of the face near by, right and up; `lean`: degrees to the left
	local function put(f: Frame, x: number, y: number, wide: number, high: number, lean: number, show: number)
		x, y = x * LARGE, y * LARGE
		f.Position = UDim2.fromScale(0.5 + (x * c - y * s) / WIDE, (DOWN - x * s - y * c) / HIGH)
		f.Size = UDim2.fromScale(wide * LARGE / WIDE, high * LARGE / HIGH)
		f.Rotation = -lean - aside
		f.BackgroundTransparency = 1 - show
		f.Visible = true
	end
	local any, open = false, 0
	-- (it has a head: without this its eyes, when it shuts its mouth, would be the cracks in a bare wall that they are near by)
	local whole = table.clone(look)
	whole.sleep = 0.1
	for i, piece in WallFace.pieces(whole) do
		local own = far.frames[i]
		if not own then
			continue
		end
		-- (seen from the front: what is right for the face is right on the sheet too, WallFace says why)
		local spot = WallFace.SPOTS[piece.spot]
		local x, y = spot.X + piece.off.X * (if piece.kind == "pupil" then ROLL else 1), spot.Y + piece.off.Y
		local wide, high = piece.size.X, piece.size.Y
		local drawn, narrow = piece.show * all > 0.02, 1
		if turn ~= 0 then
			-- round the head it goes: what comes to the edge of it is seen from its side
			local from = math.asin(math.clamp(x / ROUND, -0.95, 0.95))
			local to = from + turn
			drawn = drawn and math.abs(to) < 1.45
			x = math.sin(to) * ROUND
			narrow = math.clamp(math.cos(to) / math.cos(from), 0.12, 1.4)
		end
		if not drawn then
			for _, f in own do
				f.Visible = false
			end
			continue
		end
		any = true
		local show = piece.show * all
		if piece.kind == "eye" then
			open = high
			local ball = math.max(wide, high)
			local slope = if piece.spot == 1 then -1 else 1
			put(own[1], x, y, ball * narrow, ball, 0, show)
			-- the upper lid hangs to so much under the top of the opening, the lower one stands to its bottom (half their shadow counts)
			local half = LID_HIGH * (0.5 - SHADE * 0.5)
			put(own[2], x, y + high * (0.5 - cover) + half, LID_WIDE * narrow, LID_HIGH, slope * SLANT, 1)
			put(own[3], x, y - high * 0.5 - half, LID_WIDE * narrow, LID_HIGH, slope * UNDER, 1)
		elseif piece.kind == "pupil" then
			put(own[1], x, y - open * cover * 0.35, wide * PUPIL * narrow, math.min(high * PUPIL, open), 0, show)
		else
			-- where one tooth is near by, two thin ones are here, and no two of a length
			local lean = math.rad(piece.turn)
			local up = if far.jaw[i] then -1 else 1 -- (they stand in a row at their roots)
			for j, f in own do
				local long = high * (0.72 + 0.14 * ((i * 5 + j * 3) % 4))
				local dx, dy = (j - 1.5) * wide * 0.52 * narrow, up * (high - long) * 0.5
				put(f, x + dx * math.cos(lean) - dy * math.sin(lean), y + dx * math.sin(lean) + dy * math.cos(lean), wide * 0.46 * narrow, long, piece.turn + (j - 1.5) * 6, show)
			end
		end
	end
	far.shown = any
	far.gui.Enabled = any
end

function FarFace.hide(far: Far)
	far.shown = false
	far.gui.Enabled = false
end

return FarFace
