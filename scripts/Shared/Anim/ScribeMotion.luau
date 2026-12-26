--!strict
--[[
	ScribeMotion (2026-12-25)
	The one living man in the castle, at his desk (area 9). Client/Controllers/ZombieAnimController hands him over to this
	module every frame when the server has given his body the attribute `Work = "write"` and an ObjectValue `Desk`.

	HE REALLY WRITES. The words of configs/ScribeBook stand on the page as text whose letters appear one after another, and
	the tip of the quill is where the next letter is: the hand is put there every frame (ArmIK), the head bends after it.
	At the end of a line the quill is lifted and carried back; every second line it goes to the ink, down into the pot, a
	touch on its rim, and back; at the foot of the page he reads it over, and turns the leaf.

	AND HE TALKS. The server says what his hands do with each line of what he tells the party (attribute `Gesture`):
	  nil       nobody is speaking with him: he writes, and looks up now and then at whoever is there
	  write     he writes on while he talks, and glances up
	  open      a hand offered, the quill held off the page
	  down      under the keep                     bells   a hand by the ear, the eyes on the ceiling
	  drawer    the chest of drawers behind him    west    the little door on his right
	  hands     he does not know where to put them heart   a hand on the chest
	  key       the left hand held out over the book, with what is in it

	HOW. The work is a coroutine that is resumed with the frame's seconds: `go`, `letters`, `dip`, `turn` are written
	as they happen. It only says where the tip should be; springs carry the hand there, so any gesture can break in at any
	letter and the hand comes back to the same one.

	SPACES. "Desk space": X to his right, Y up, +Z toward him, the origin on the floor under the middle of the desk (the part
	DeskFrame). A hand is said by where its fingers point and where its palm looks; the writing hand by the quill: the
	attachment QuillTip in the hand, at the tip, Y toward the feather.

	Location: ReplicatedStorage.Shared.Anim. Client use; it writes into the pose it is given and onto the desk's own pages.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Springs = require(script.Parent.Springs)
local Config = require(ReplicatedStorage.Shared.Config)

local ScribeMotion = {}

type Pose = { [string]: CFrame }
type Leaf = { part: Part }
type Page = { part: BasePart, labels: { TextLabel } }
type Hand = Springs.Hand
type Num = Springs.Num

export type Scribe = {
	model: Model,
	desk: CFrame, -- desk space in the world
	board: CFrame, -- the open book: X right, Y off the page, Z toward him, origin in the gutter
	right: Page,
	left: Page,
	ink: Vector3,
	leaf: { Part },
	tipAt: CFrame, -- QuillTip in the hand
	work: thread,
	pause: number, -- seconds until he takes up the writing again
	-- what the work wants (world)
	tip: Vector3,
	feather: Vector3, -- desk space
	leftWant: CFrame?,
	gaze: Vector3,
	-- where things are now
	R: Hand,
	L: Hand,
	eyes: Vector3,
	lean: Num,
	twist: Num,
	roll: Num,
	reachF: Num, -- how far he bends after what his hand reaches for: forward, and to his right
	reachS: Num,
	yaw: Num,
	pitch: Num,
	t: number,
	glance: number, -- seconds left of a look up
	nextGlance: number,
	seed: number,
}

local FONT = Enum.Font.Fondamento
local PX = 200 -- pixels to a stud on the page
local TEXT = 31
local ROWS = 10
local INK = Color3.fromRGB(34, 24, 22)

local function rad(n: number): number
	return n / 180 * math.pi
end

local ease, carry, smooth, hand = Springs.ease, Springs.carry, Springs.smooth, Springs.hand

--==========================================================================
-- The page
--==========================================================================

local function makePage(part: BasePart): Page
	local old = part:FindFirstChild("Writing")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Writing"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PX
	gui.LightInfluence = 1
	gui.MaxDistance = 45
	gui.Adornee = part
	-- a gui on a Top face runs along the part's -Z: this frame turns it so that a line runs along +X
	local sheet = Instance.new("Frame")
	sheet.BackgroundTransparency = 1
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.fromOffset(part.Size.X * PX, part.Size.Z * PX)
	sheet.Rotation = 90
	sheet.Parent = gui
	local labels = {}
	for i = 1, ROWS do
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1 / ROWS)
		l.Position = UDim2.fromScale(0, (i - 1) / ROWS)
		l.Font = FONT
		l.TextSize = TEXT
		l.TextColor3 = INK
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Center
		l.Text = ""
		l.Parent = sheet
		labels[i] = l
	end
	gui.Parent = part
	return { part = part, labels = labels }
end

local function setText(page: Page, lines: { string }?, shown: boolean)
	for i, l in page.labels do
		l.Text = if lines and lines[i] then lines[i] else ""
		l.MaxVisibleGraphemes = if shown then -1 else 0
	end
end

-- where a letter starts on its line, in studs from the left edge
local widths: { [string]: number } = {}
local function widthOf(prefix: string): number
	local w = widths[prefix]
	if not w then
		w = TextService:GetTextSize(prefix, TEXT, FONT, Vector2.new(4000, 200)).X / PX
		widths[prefix] = w
	end
	return w
end

-- a point on the right-hand page: studs from its left edge, the row (1 = the first), how far off the paper
local function onPage(m: Scribe, x: number, row: number, off: number): Vector3
	local size = m.right.part.Size
	return (m.right.part.CFrame * CFrame.new(x - size.X / 2, off, (row - 0.36) * size.Z / ROWS - size.Z / 2)).Position
end

--==========================================================================
-- The work (a coroutine: each yield is a frame, and gives its seconds)
--==========================================================================

local WRITE = Vector3.new(0.35, 0.85, 0.40) -- how the quill leans on the page
local DIP = Vector3.new(0.12, 0.98, 0.12) -- and over the ink

local function wait(): number
	return coroutine.yield()
end

local function go(m: Scribe, to: Vector3, seconds: number, arc: number)
	local from, t = m.tip, 0
	while t < seconds do
		t += wait()
		local s = smooth(math.min(1, t / seconds))
		m.tip = from:Lerp(to, s) + Vector3.new(0, arc * 4 * s * (1 - s), 0)
	end
	m.tip = to
end

local function hold(m: Scribe, seconds: number)
	local t = 0
	while t < seconds do
		t += wait()
	end
end

local TALL = { b = 1, d = 1, f = 1, h = 1, k = 1, l = 1, t = 0.8, g = -1, j = -1, p = -1, q = -1, y = -1 }

local function letters(m: Scribe, label: TextLabel, text: string, row: number, second: number)
	label.MaxVisibleGraphemes = 0
	for k = 1, #text do
		local c = string.sub(text, k, k)
		local x0, x1 = widthOf(string.sub(text, 1, k - 1)), widthOf(string.sub(text, 1, k))
		local space = c == " "
		local tall = TALL[c] or (if string.match(c, "%u") then 1.1 else 0.35)
		local seconds = second * (if space then 0.75 elseif c == "." or c == "," then 1.6 else 0.7 + math.abs(tall) * 0.35)
		local t = 0
		while t < seconds do
			t += wait()
			local s = math.min(1, t / seconds)
			-- a letter is a stroke up (or down) and back, and a small loop along the line; between words the quill is lifted
			local up = if space then 0 else math.sin(s * math.pi * 2 - 0.6) * 0.035 * tall
			local along = x0 + (x1 - x0) * s + (if space then 0 else 0.012 * math.sin(s * math.pi * 3))
			m.tip = onPage(m, along, row - up / 0.18, if space then 0.045 * math.sin(s * math.pi) else 0)
		end
		label.MaxVisibleGraphemes = k
	end
end

local function dip(m: Scribe)
	m.feather = DIP
	go(m, m.ink + Vector3.new(0, 0.34, 0), 0.62, 0.14)
	go(m, m.ink + Vector3.new(0, -0.05, 0), 0.24, 0)
	hold(m, 0.16)
	go(m, m.ink + Vector3.new(0, 0.16, 0), 0.20, 0)
	-- the drop that would fall is left on the rim: two touches
	local rim = m.ink + (m.desk:VectorToWorldSpace(Vector3.new(-0.12, 0.10, 0.02)))
	go(m, rim, 0.12, 0)
	go(m, rim + Vector3.new(0, 0.05, 0), 0.09, 0)
	go(m, rim, 0.09, 0)
	m.feather = WRITE
end

-- the leaf between his fingers, over to the left: the quill hand lifts its edge, the other one receives it
local function turn(m: Scribe, after: () -> ())
	local size = m.right.part.Size
	local n = #m.leaf
	local long = (size.X + 0.26) / n
	local corner = (m.board * CFrame.new(size.X + 0.20, 0.30, 0.55)).Position
	go(m, corner, 0.7, 0.10)
	hold(m, 0.12)
	local t, seconds = 0, 1.9
	local cleared = false
	while t < seconds do
		t += wait()
		local s = smooth(math.min(1, t / seconds))
		local angle = s * math.pi
		local edge = Vector3.new(0, 0.225, 0)
		for i, p in m.leaf do
			-- the paper bends: its outer end comes after
			local a = math.clamp(angle - 0.30 * (i - 1) * math.sin(angle), 0, math.pi)
			local along = Vector3.new(math.cos(a), math.sin(a), 0)
			p.Transparency = 0
			p.Size = Vector3.new(long + 0.01, 0.012, size.Z + 0.20)
			p.CFrame = m.board * CFrame.new(edge + along * (long / 2)) * CFrame.Angles(0, 0, a)
			edge += along * long
		end
		if not cleared and s > 0.02 then
			cleared = true
			setText(m.right, nil, true) -- it goes over with the leaf
		end
		local at = (m.board * CFrame.new(edge.X, edge.Y, 0.45)).Position
		-- the quill hand lifts it as far as the top and comes back down to its own page; it does not follow it over
		local back = smooth(math.clamp((s - 0.30) / 0.45, 0, 1))
		m.tip = (at + Vector3.new(0, 0.10, 0)):Lerp(onPage(m, 1.35, 7, 0.32), back)
		if s > 0.40 then
			-- the left hand goes up to meet it and lays it flat
			local k = math.clamp((s - 0.40) / 0.2, 0, 1)
			local rest = m.board * CFrame.new(-0.95, 0.46, 0.55)
			local p = rest.Position:Lerp(at + m.board.YVector * 0.24, k)
			m.leftWant = hand(p, m.desk:VectorToWorldSpace(Vector3.new(0.35, 0.25, -0.9)), -m.board.YVector)
		end
	end
	after()
	for _, p in m.leaf do
		p.Transparency = 1
	end
	hold(m, 0.25)
	m.leftWant = nil
end

local function work(m: Scribe, book: any)
	local pages = book.Pages :: { { string } }
	local at = 1
	local since = 0
	setText(m.left, pages[#pages], true)
	while true do
		local lines = pages[at]
		setText(m.right, lines, false)
		for row, text in lines do
			if text ~= "" then
				if since >= book.LinesPerDip then
					dip(m)
					since = 0
				end
				go(m, onPage(m, 0, row, 0.02), 0.5, 0.10)
				letters(m, m.right.labels[row], text, row, book.LetterSeconds)
				since += 1
			end
		end
		-- the quill held off the page while he reads it over
		go(m, onPage(m, 1.5, 9, 0.30), 0.6, 0.05)
		hold(m, 1.7)
		turn(m, function()
			setText(m.left, lines, true)
		end)
		at = at % #pages + 1
	end
end

--==========================================================================
-- What the hands say (desk space)
--==========================================================================

type Reach = { at: Vector3, fingers: Vector3, palm: Vector3 }
type Gesture = {
	left: Reach?,
	right: Reach?, -- nil: the quill held off the page
	quill: { at: Vector3, feather: Vector3 }?,
	gaze: Vector3?, -- desk space; nil: at whoever he is speaking to
	lean: number, -- + bends forward
	twist: number, -- + to his left
	tilt: number?,
	beat: Vector3?, -- how the left hand moves with the words
	tremble: number?,
}

local HELD = { at = Vector3.new(1.30, 3.98, 0.42), feather = Vector3.new(0.30, 0.92, 0.25) }

local GESTURES: { [string]: Gesture } = {
	open = {
		left = { at = Vector3.new(-1.15, 4.10, 0.10), fingers = Vector3.new(-0.30, 0.22, -0.93), palm = Vector3.new(0.18, 0.95, 0.10) },
		lean = 5,
		twist = 3,
		beat = Vector3.new(0, 0.05, -0.05),
	},
	down = {
		left = { at = Vector3.new(-0.95, 4.02, 0.20), fingers = Vector3.new(0.10, -0.12, -1), palm = Vector3.new(0, -1, 0.1) },
		gaze = Vector3.new(-0.6, 0.5, -3.6),
		lean = 11,
		twist = 3,
		beat = Vector3.new(0, 0.13, 0),
	},
	bells = {
		left = { at = Vector3.new(-1.05, 5.05, 1.00), fingers = Vector3.new(0.12, 0.95, -0.25), palm = Vector3.new(0.85, 0, -0.45) },
		gaze = Vector3.new(1.5, 11, -7),
		lean = -3,
		twist = -4,
		tilt = 7,
		beat = Vector3.new(0.02, 0.02, 0),
		tremble = 0.012,
	},
	drawer = {
		left = { at = Vector3.new(-2.35, 4.05, 1.75), fingers = Vector3.new(-0.86, -0.16, 0.42), palm = Vector3.new(0.1, -1, 0) },
		gaze = Vector3.new(-5.7, 1.2, 5.2),
		lean = 0,
		twist = 24,
		beat = Vector3.new(-0.05, 0.04, 0.03),
	},
	hands = {
		left = { at = Vector3.new(-0.62, 4.02, 0.55), fingers = Vector3.new(0.38, 0.10, -0.92), palm = Vector3.new(0.12, 0.98, 0.15) },
		quill = { at = Vector3.new(0.35, 4.02, 0.10), feather = Vector3.new(0.80, 0.42, 0.42) },
		gaze = Vector3.new(-0.1, 3.9, 0.2),
		lean = 9,
		twist = 0,
		tilt = -5,
		beat = Vector3.new(0, 0.03, 0),
		tremble = 0.02,
	},
	heart = {
		left = { at = Vector3.new(-0.20, 3.98, 1.02), fingers = Vector3.new(0.90, 0.32, -0.10), palm = Vector3.new(0, 0, 1) },
		lean = 4,
		twist = -3,
		tilt = 5,
		beat = Vector3.new(0, 0.02, 0),
	},
	west = {
		right = { at = Vector3.new(2.25, 4.45, 1.55), fingers = Vector3.new(0.97, 0.06, 0.08), palm = Vector3.new(0, -1, -0.15) },
		gaze = Vector3.new(15.4, 3.8, 2.6),
		lean = 1,
		twist = -26,
		beat = Vector3.new(0, 0, 0),
	},
	key = {
		left = { at = Vector3.new(-0.30, 4.22, -0.55), fingers = Vector3.new(0.12, -0.34, -0.93), palm = Vector3.new(0.05, 0.93, -0.34) },
		lean = 11,
		twist = -12,
		beat = Vector3.new(0, 0.015, 0),
		tremble = 0.008,
	},
}

local WAIST = 1.75 -- from the waist to the shoulders: how far a turn there carries them

local REST: Reach = { at = Vector3.zero, fingers = Vector3.new(0.28, 0.30, -0.92), palm = Vector3.new(0, -0.94, -0.33) }

--==========================================================================

-- Nil until the desk and its book have arrived (the hall streams in) and the body has its quill.
function ScribeMotion.new(model: Model): Scribe?
	local link = model:FindFirstChild("Desk")
	local desk = link and link:IsA("ObjectValue") and link.Value
	local rightHand = model:FindFirstChild("RightHand")
	local tip = rightHand and rightHand:FindFirstChild("QuillTip")
	if not (desk and tip and tip:IsA("Attachment")) then
		return nil
	end
	local function part(name: string): BasePart?
		local p = desk:FindFirstChild(name)
		return if p and p:IsA("BasePart") then p else nil
	end
	local frame, pageR, pageL, ink = part("DeskFrame"), part("PageRight"), part("PageLeft"), part("InkAt")
	if not (frame and pageR and pageL and ink) then
		return nil
	end
	local leaf: { Part } = {}
	for i = 1, 5 do
		local name = "Leaf" .. i
		local p = desk:FindFirstChild(name) :: Part?
		if not p then
			local made = Instance.new("Part")
			made.Name = name
			made.Anchored = true
			made.CanCollide = false
			made.CanQuery = false
			made.CanTouch = false
			made.Material = Enum.Material.Plaster
			made.MaterialVariant = "TLK_Parchment"
			made.Color = Color3.fromRGB(124, 110, 88)
			made.Transparency = 1
			made.Size = Vector3.new(0.4, 0.012, 2)
			made.CFrame = pageR.CFrame
			made.Parent = desk
			p = made
		end
		leaf[i] = p :: Part
	end
	local size = pageR.Size
	local gutter = pageR.CFrame * CFrame.new(-size.X / 2 - 0.16, -0.222, 0)
	local m: Scribe = {
		model = model,
		desk = frame.CFrame,
		board = gutter,
		right = makePage(pageR),
		left = makePage(pageL),
		ink = ink.Position,
		leaf = leaf,
		tipAt = tip.CFrame,
		work = coroutine.create(function() end),
		pause = 0,
		tip = pageR.Position + Vector3.new(0, 0.2, 0),
		feather = WRITE,
		leftWant = nil,
		gaze = pageR.Position,
		R = { cf = (rightHand :: BasePart).CFrame, vel = Vector3.zero, stiff = 8 },
		L = { cf = (model:FindFirstChild("LeftHand") :: BasePart).CFrame, vel = Vector3.zero, stiff = 8 },
		eyes = pageR.Position,
		lean = { x = 0, v = 0 },
		twist = { x = 0, v = 0 },
		roll = { x = 0, v = 0 },
		reachF = { x = 0, v = 0 },
		reachS = { x = 0, v = 0 },
		yaw = { x = 0, v = 0 },
		pitch = { x = 0, v = 0 },
		t = 0,
		glance = 0,
		nextGlance = 6,
		seed = 7.3,
	}
	local book = Config.get("ScribeBook")
	m.work = coroutine.create(function()
		work(m, book)
	end)
	coroutine.resume(m.work) -- up to its first frame
	return m
end

-- One frame: his chest, his head and both arms into `pose`. `listener` is the head of whoever is nearest, if anyone is.
function ScribeMotion.compose(m: Scribe, rig: ClipPlayer.Rig, pose: Pose, dt: number, root: CFrame, listener: Vector3?)
	dt = math.min(dt, 0.1)
	m.t += dt
	local t = m.t
	local said = m.model:GetAttribute("Gesture")
	local g = if typeof(said) == "string" then GESTURES[said] else nil
	local talking = typeof(said) == "string"
	local d = m.desk

	-- the work goes on, unless his hands are talking
	if g then
		m.pause = 0.75 -- the time the hand needs to find its letter again
		m.leftWant = nil
	elseif m.pause > 0 then
		m.pause -= dt
	else
		local ok, why = coroutine.resume(m.work, dt)
		if not ok then
			warn("[ScribeMotion] " .. tostring(why))
			m.pause = math.huge
		end
	end

	-- a look up: often while he speaks, seldom otherwise
	m.glance -= dt
	m.nextGlance -= dt
	if m.nextGlance <= 0 then
		m.glance = if talking then 1.5 else 1.3
		m.nextGlance = (if talking then 3.4 else 9) + 3 * math.noise(t * 0.7, m.seed)
	end

	-- the right hand
	local size = m.right.part.Size
	local lower = (m.right.part.CFrame:PointToObjectSpace(m.tip).Z + size.Z / 2) / size.Z -- 0 at the head of the page
	local wantR: CFrame
	if g and g.right then
		local r = g.right
		wantR = hand(d:PointToWorldSpace(r.at), d:VectorToWorldSpace(r.fingers), d:VectorToWorldSpace(r.palm)) * ClipPlayer.palm(rig, "Right")
	else
		local q = if g then (g.quill or HELD) else nil
		local tip = if q then d:PointToWorldSpace(q.at) + Vector3.new(0, 0.03 * math.sin(t * 1.9), 0) else m.tip
		local y = d:VectorToWorldSpace(if q then q.feather else m.feather).Unit
		local x = d:VectorToWorldSpace(Vector3.new(0.88, -0.15, -0.45))
		x = (x - y * x:Dot(y)).Unit
		wantR = CFrame.fromMatrix(tip, x, y) * m.tipAt:Inverse()
	end
	m.R.stiff += ((if g or m.pause > 0 then 7.5 else 42) - m.R.stiff) * (1 - math.exp(-dt * 5))
	carry(m.R, wantR, dt)

	-- the left one: on the page it holds, or in the air
	local wantL: CFrame
	if g and g.left then
		local r = g.left
		local beat = (g.beat or Vector3.zero) * (math.sin(t * 3.1) + 0.6 * math.noise(t * 1.3, 4.1) * 2)
		local shake = (g.tremble or 0) * math.noise(t * 9, 2.2) * 2
		wantL = hand(d:PointToWorldSpace(r.at + beat + Vector3.new(shake, shake * 0.6, 0)), d:VectorToWorldSpace(r.fingers), d:VectorToWorldSpace(r.palm))
	elseif m.leftWant then
		wantL = m.leftWant
	else
		wantL = hand((m.board * CFrame.new(-0.95 + 0.04 * math.noise(t * 0.2, 1), 0.46, 0.55)).Position, d:VectorToWorldSpace(REST.fingers), d:VectorToWorldSpace(REST.palm))
	end
	m.L.stiff += ((if m.leftWant then 18 else 7) - m.L.stiff) * (1 - math.exp(-dt * 5))
	carry(m.L, wantL * ClipPlayer.palm(rig, "Left"), dt)

	-- the back: over the page, further for its first lines, round toward what he shows
	local lean = if g then g.lean else 7 + 9 * math.clamp(1 - lower, 0, 1)
	local twist = if g then g.twist else -5
	if not g and m.glance > 0 and listener then
		lean -= 6
	end
	local bend = CFrame.Angles(rad(-ease(m.lean, lean, 5, dt)), rad(ease(m.twist, twist, 5, dt)), 0)
	local straight = pose.UpperTorso or CFrame.identity
	pose.UpperTorso = straight * bend
	-- what lies further than his arm goes (the head of the page, the ink) he bends after: from the waist, no further than needed
	local forward, aside = 0, 0
	do
		local shoulder = (root * ClipPlayer.chest(rig, pose) * rig.a0.RightUpperArm).Position
		local wrist = (m.R.cf * rig.a1.RightHand).Position
		local long = (rig.a0.RightLowerArm.Position - rig.a1.RightUpperArm.Position).Magnitude + (rig.a0.RightHand.Position - rig.a1.RightLowerArm.Position).Magnitude
		local way = wrist - shoulder
		local missing = way.Magnitude - 0.94 * long
		if missing > 0 then
			local by = root:VectorToObjectSpace(way.Unit * missing * 1.15)
			forward, aside = math.clamp(-by.Z / WAIST, 0, 0.6), math.clamp(by.X / WAIST, -0.3, 0.4)
		end
	end
	local f, s = ease(m.reachF, forward, 7, dt), ease(m.reachS, aside, 7, dt)
	pose.UpperTorso = straight * CFrame.Angles(0, 0, -s) * CFrame.Angles(-f, 0, 0) * bend

	-- the head: the pen, the one he talks to, or what he speaks of
	local want: Vector3
	if g and g.gaze and not (m.glance > 0 and listener) then
		want = d:PointToWorldSpace(g.gaze)
	elseif (g or m.glance > 0) and listener then
		want = listener
	elseif g then
		want = d:PointToWorldSpace(Vector3.new(0, 4.8, -6))
	else
		want = m.tip
	end
	m.eyes = m.eyes:Lerp(want, 1 - math.exp(-dt * 9))
	local own = pose.Head or CFrame.identity
	pose.Head = CFrame.identity
	local chest = root * ClipPlayer.chest(rig, pose)
	local head = chest * ClipPlayer.link(rig, pose, "Head")
	local have, to = chest:VectorToObjectSpace(head.LookVector), chest:VectorToObjectSpace((m.eyes - head.Position).Unit)
	local yaw = math.clamp(math.atan2(-to.X, -to.Z), rad(-68), rad(68))
	local pitch = math.clamp(math.asin(math.clamp(to.Y, -1, 1)) - math.asin(math.clamp(have.Y, -1, 1)), rad(-38), rad(52))
	if talking then
		-- a man who talks moves his head with the words
		pitch += rad(2.4) * math.sin(t * 5.2) * (0.5 + math.noise(t * 0.9, 9.1))
	end
	ease(m.yaw, yaw, 9, dt)
	ease(m.pitch, pitch, 9, dt)
	local roll = ease(m.roll, rad(if g then (g.tilt or 0) else -4), 4, dt)
	pose.Head = CFrame.Angles(0, m.yaw.x, 0) * CFrame.Angles(m.pitch.x, 0, 0) * CFrame.Angles(0, 0, roll) * CFrame.identity:Lerp(own, 0.35)

	-- the arms last, onto a chest that will not move again
	local inverse = chest:Inverse()
	local share = if m.model:GetAttribute("OneBody") then 0.5 else nil -- on one skin the forearm turns with its hand
	ArmIK.solve(rig, pose, "Right", inverse * m.R.cf, chest:VectorToObjectSpace(d:VectorToWorldSpace(Vector3.new(0.9, -0.75, 0.35))), share)
	ArmIK.solve(rig, pose, "Left", inverse * m.L.cf, chest:VectorToObjectSpace(d:VectorToWorldSpace(Vector3.new(-0.9, -0.75, 0.35))), share)
end

return ScribeMotion
