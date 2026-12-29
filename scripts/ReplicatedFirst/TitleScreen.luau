--!strict
--[[
	TitleScreen
	The loading screen, the first thing any player sees. Made again on 2026-12-29: the developer did not want the red name any
	more, but "something far more impressive: the game has to win the player in its first 30 to 40 seconds, and they have to
	understand from the outside what they must do".

	WHAT IS SEEN. A dark room, a candle, a child's wooden horse in a window. As the game loads the picture draws back: the
	house, the village, and at last the whole valley, the castle under the moon, and somebody with a lantern on the road
	(ReplicatedFirst.RoadHome: one place, five lenses). Three short lines tell why; the name stands over it in forged steel.
	  leave   the player has just come: from the window to the castle
	  road    into the Forgotten Lands: from the valley toward the castle
	  home    back from there: from the valley to the window, where the candle still burns

	WHAT THEY MUST DO is drawn in chalk, three small pictures with a few words each, and they are there within the first
	five seconds, however fast everything loads.

	HOW FAR IT IS is a sword lying flat: dark steel, and the light runs along it from the hilt to the point.

	AT THE GATE of the Forgotten Lands (a party waits for each other): how many have come, and an hourglass with the seconds.

	The first frame is wholly black and lets nothing through: until 2026-12-28 the screen came in from nothing, and whoever
	had a slow machine saw the world half built behind it (and the dead that Loading keeps in front of the camera).

	A picture that has not come yet is never missed: the view does not leave what is there before the next is there too, and
	if none comes, the words stand on black.

	WHY THIS FILE REPEATS THE COLOURS instead of using Client.UI.Theme: ReplicatedFirst comes BEFORE everything else, which is
	what lets this appear on the first frame, so nothing else may exist yet when it runs.

	Location: ReplicatedFirst.TitleScreen (used by ReplicatedFirst.Loading)
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local RoadHome = require(script.Parent.RoadHome)

local TitleScreen = {}

--==========================================================================
-- Tuning
--==========================================================================
local BLACK = Color3.new(0, 0, 0)
local CREAM = Color3.fromRGB(236, 226, 206)
local ASH = Color3.fromRGB(172, 168, 160)
local STEEL = Color3.fromRGB(140, 152, 170)
local FIRE = Color3.fromRGB(255, 158, 74)

local HAND = "rbxasset://fonts/families/Fondamento.json"
local SERIF = "rbxasset://fonts/families/Merriweather.json"

local DRAW_SECONDS = 6 -- the least the way from one end of the picture to the other may take
local LINE_SECONDS = 0.9 -- a line of the story comes in this long
local MARK_AT, MARK_EVERY = 1.3, 0.95 -- the chalk drawings: when the first comes, and how long after it the next
local CLOSE_SECONDS, OPEN_SECONDS = 0.42, 0.9 -- at the end: the picture sinks into black, and the black lifts from the world
local PATIENCE = 9 -- a picture that has not come after this long is done without

type Mode = "leave" | "road" | "home"

-- when: how far the picture has gone when the line comes (0 at the start, 1 at the end)
local STORY: { [Mode]: { { when: number, text: string } } } = {
	leave = {
		{ when = 0.02, text = "You were a child when you left home." },
		{ when = 0.42, text = "You followed your father to war." },
		{ when = 0.78, text = "Forty winters later, you go back." },
	},
	road = {
		{ when = 0.02, text = "For forty winters the castle has been silent." },
		{ when = 0.4, text = "Not everything inside it sleeps." },
	},
	home = {
		{ when = 0.05, text = "The road back is long." },
		{ when = 0.7, text = "The candle is still burning." },
	},
}

local TODO: { [Mode]: { { mark: string, text: string } } } = {
	leave = {
		{ mark = "train", text = "Take the train" },
		{ mark = "horse", text = "Find what was left behind" },
		{ mark = "beak", text = "Hide from what hunts you" },
	},
	road = {
		{ mark = "lantern", text = "Keep your light close" },
		{ mark = "horse", text = "Find what was left behind" },
		{ mark = "beak", text = "Not everything can be killed. Hide." },
	},
	home = {
		{ mark = "train", text = "Take the train" },
		{ mark = "horse", text = "Find what was left behind" },
		{ mark = "beak", text = "Hide from what hunts you" },
	},
}

--==========================================================================
export type Gate = { state: string?, ready: number?, expected: number?, endsAt: number? }

export type Handle = {
	setProgress: (fraction: number) -> (),
	setStatus: (text: string) -> (),
	setGate: (gate: Gate?) -> (),
	dismiss: () -> (),
	-- is the picture itself there (so that what covered it until now may go)?
	drawn: () -> boolean,
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function frame(parent: Instance, name: string, z: number, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color or BLACK
	f.BackgroundTransparency = transparency or 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function picture(parent: Instance, name: string, id: string, z: number): ImageLabel
	local p = Instance.new("ImageLabel")
	p.Name = name
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Image = id
	p.ImageTransparency = 1
	p.ZIndex = z
	p.Parent = parent
	return p
end

local function words(parent: Instance, name: string, text: string, family: string, color: Color3, align: Enum.TextXAlignment): (TextLabel, UIStroke)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = color
	l.TextXAlignment = align
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextTransparency = 1
	l.ZIndex = 10
	pcall(function()
		l.FontFace = Font.new(family, Enum.FontWeight.Regular)
	end)
	local edge = Instance.new("UIStroke")
	edge.Color = BLACK
	edge.Thickness = 1.4
	edge.Transparency = 1
	edge.Parent = l
	l.Parent = parent
	return l, edge
end

local function shade(f: Frame, rotation: number, points: { { number } })
	local g = Instance.new("UIGradient")
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	g.Transparency = NumberSequence.new(keys)
	g.Rotation = rotation
	g.Parent = f
end

--==========================================================================
function TitleScreen.show(mode: Mode): Handle
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "TLK_TitleScreen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("TLK_NoMouse", true)

	local root = frame(gui, "Root", 1, BLACK, 0) -- black from the first frame on
	root.Active = true
	root.ClipsDescendants = true

	--------------------------------------------------------------------------
	-- The picture
	--------------------------------------------------------------------------
	local stage = frame(root, "Stage", 1)
	type Shot = { label: ImageLabel, near: number, at: Vector2, askedAt: number, seen: number }
	local shots: { [string]: Shot } = {}
	local function shot(name: string, from: RoadHome.Picture, z: number)
		shots[name] = { label = picture(stage, name, from.id, z), near = from.near, at = from.at, askedAt = os.clock(), seen = 0 }
	end
	shot("Valley", RoadHome.Valley, 1)
	if mode == "road" then
		shot("Castle", RoadHome.Castle, 2)
	else
		shot("Village", RoadHome.Village, 2)
		shot("House", RoadHome.House, 3)
		shot("Window", RoadHome.Window, 4)
	end
	local candle = picture(stage, "Candlelight", RoadHome.Glow, 5)
	candle.ImageColor3 = FIRE
	local lantern = picture(stage, "Lanternlight", RoadHome.Glow, 5)
	lantern.ImageColor3 = FIRE

	-- the edges sink into the dark, and the words have something dark to stand on
	local veil = picture(root, "Veil", RoadHome.Veil, 6)
	veil.Position = UDim2.fromScale(0.5, 0.5)
	veil.Size = UDim2.fromScale(1, 1)
	veil.ImageTransparency = 0.35
	local foot = frame(root, "Foot", 6, BLACK, 0)
	foot.AnchorPoint = Vector2.new(0, 1)
	foot.Position = UDim2.fromScale(0, 1)
	foot.Size = UDim2.fromScale(1, 0.5)
	shade(foot, 90, { { 0, 1 }, { 0.45, 0.62 }, { 1, 0.12 } })

	--------------------------------------------------------------------------
	-- The words
	--------------------------------------------------------------------------
	local title = picture(root, "Title", RoadHome.Title.id, 10)
	title.AnchorPoint = Vector2.new(0.5, 0)
	local spare, spareEdge = words(root, "Name", "The Last Kingdom", HAND, STEEL, Enum.TextXAlignment.Center) -- if the steel does not come
	local waiting, waitingEdge = words(root, "Waiting", "", SERIF, CREAM, Enum.TextXAlignment.Center)
	local glass = picture(root, "Hourglass", RoadHome.Marks.id, 10)
	glass.ImageRectOffset = Vector2.new(RoadHome.Marks.glass * 256, 0)
	glass.ImageRectSize = Vector2.new(256, 256)
	local countdown, countdownEdge = words(root, "Countdown", "", SERIF, ASH, Enum.TextXAlignment.Left)

	type Line = { label: TextLabel, edge: UIStroke, when: number, from: number? }
	local story: { Line } = {}
	for i, line in STORY[mode] do
		local label, edge = words(root, "Story" .. i, line.text, HAND, CREAM, Enum.TextXAlignment.Left)
		table.insert(story, { label = label, edge = edge, when = line.when })
	end

	type Todo = { mark: ImageLabel, label: TextLabel, edge: UIStroke }
	local todo: { Todo } = {}
	for i, item in TODO[mode] do
		local mark = picture(root, "Mark" .. i, RoadHome.Marks.id, 10)
		mark.ImageRectOffset = Vector2.new((RoadHome.Marks :: any)[item.mark] * 256, 0)
		mark.ImageRectSize = Vector2.new(256, 256)
		mark.AnchorPoint = Vector2.new(0.5, 1)
		local label, edge = words(root, "Do" .. i, item.text, SERIF, CREAM, Enum.TextXAlignment.Center)
		label.TextWrapped = true
		label.AnchorPoint = Vector2.new(0.5, 0)
		table.insert(todo, { mark = mark, label = label, edge = edge })
	end

	local sword = picture(root, "Sword", RoadHome.Sword.cold, 9)
	local lit = picture(root, "SwordLit", RoadHome.Sword.lit, 10)
	local run = Instance.new("UIGradient")
	run.Parent = lit
	local spark = picture(root, "Spark", RoadHome.Glow, 11)
	spark.ImageColor3 = FIRE
	local percent, percentEdge = words(root, "Percent", "0%", SERIF, CREAM, Enum.TextXAlignment.Left)
	local status, statusEdge = words(root, "Status", "", SERIF, ASH, Enum.TextXAlignment.Left)

	local cover = frame(root, "Cover", 50, BLACK, 1)

	--------------------------------------------------------------------------
	-- Where everything stands (in points, so that the letters can be read on a phone too)
	--------------------------------------------------------------------------
	local W, H = 1280, 720
	local stageW, stageH = 1280, 720
	local glassAt = Vector2.zero
	local swordAt, swordWide = Vector2.zero, 500
	local function px(x: number, y: number): UDim2
		return UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
	end
	local function layout()
		local size = gui.AbsoluteSize
		if size.X < 2 or size.Y < 2 then
			return
		end
		W, H = size.X, size.Y
		stageW = math.max(W, H * RoadHome.Shape)
		stageH = stageW / RoadHome.Shape
		stage.AnchorPoint = Vector2.new(0.5, 0.5)
		stage.Position = UDim2.fromScale(0.5, 0.5)
		stage.Size = px(stageW, stageH)

		local tall = W / H < 1.3 -- a phone held upright: everything one under the other
		local body = math.clamp(H * 0.026, 12, 34)
		local left = if tall then W * 0.06 else W * 0.05

		local titleWide = if tall then W * 0.86 else W * RoadHome.TitleWide
		local titleX = if tall then W * 0.5 else W * RoadHome.TitleAt.X
		local titleY = if tall then H * 0.05 else H * RoadHome.TitleAt.Y
		title.Position = px(titleX, titleY)
		title.Size = px(titleWide, titleWide / RoadHome.Title.shape)
		spare.AnchorPoint = Vector2.new(0.5, 0)
		spare.Position = title.Position
		spare.Size = title.Size
		spare.TextSize = titleWide * 0.12
		local under = titleY + titleWide / RoadHome.Title.shape + body * 0.6
		waiting.AnchorPoint = Vector2.new(0.5, 0)
		waiting.Position = px(titleX, under)
		waiting.Size = px(titleWide, body * 1.8)
		waiting.TextSize = body * 1.25
		local glassWide = body * 1.9
		glassAt = Vector2.new(titleX, under + body * 2.9)
		glass.Size = px(glassWide, glassWide)
		countdown.AnchorPoint = Vector2.new(0, 0.5)
		countdown.TextYAlignment = Enum.TextYAlignment.Center
		countdown.Size = px(titleWide / 2, body * 1.6)
		countdown.TextSize = body

		local lineSize = math.clamp(H * 0.047, 17, 62)
		local storyY = if tall then H * 0.52 else H * 0.575
		for i, line in story do
			line.label.Position = px(left, storyY + (i - 1) * lineSize * 1.32)
			line.label.Size = px(W * 0.6, lineSize * 1.3)
			line.label.TextSize = lineSize
		end

		swordWide = if tall then W * 0.88 else math.min(W * 0.43, 900)
		local swordTall = swordWide / RoadHome.Sword.shape
		swordAt = Vector2.new(left + swordWide / 2, if tall then H * 0.755 else H * 0.855)
		sword.Position = px(swordAt.X, swordAt.Y)
		sword.Size = px(swordWide, swordTall)
		lit.Position = sword.Position
		lit.Size = sword.Size
		spark.Size = px(swordTall * 1.1, swordTall * 1.1)
		percent.Position = px(left + swordWide * 0.30, swordAt.Y + swordTall * 0.24)
		percent.Size = px(body * 5, body * 1.6)
		percent.TextSize = body * 1.15
		status.Position = px(left + swordWide * 0.30 + body * 4.2, swordAt.Y + swordTall * 0.24 + body * 0.17)
		status.Size = px(swordWide * 0.6, body * 1.4)
		status.TextSize = body * 0.92

		local from, to = if tall then W * 0.04 else W * 0.535, if tall then W * 0.96 else W * 0.965
		local each = (to - from) / #todo
		local markTall = math.clamp(H * 0.125, 44, 170)
		local markY = if tall then H * 0.915 else H * 0.905
		for i, item in todo do
			local x = from + each * (i - 0.5)
			item.mark.Size = px(markTall, markTall)
			item.mark.Position = px(x, markY)
			item.label.Position = px(x, markY + body * 0.35)
			item.label.Size = px(each * 0.94, body * 2.8)
			item.label.TextSize = body
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	gui.Parent = playerGui
	layout()

	--------------------------------------------------------------------------
	-- What is fetched first is what is seen first
	--------------------------------------------------------------------------
	task.spawn(function()
		local order: { Instance }
		if mode == "road" then
			order = { shots.Valley.label, title, todo[1].mark, sword, lit, shots.Castle.label }
		elseif mode == "home" then
			order = { shots.Valley.label, title, todo[1].mark, sword, lit, shots.Village.label, shots.House.label, shots.Window.label }
		else
			order = { shots.Window.label, todo[1].mark, sword, lit, shots.House.label, shots.Village.label, shots.Valley.label, title }
		end
		for _, thing in order do
			task.spawn(function()
				pcall(function()
					ContentProvider:PreloadAsync({ thing })
				end)
			end)
			task.wait()
		end
	end)

	--------------------------------------------------------------------------
	-- What is heard: the wind over the valley, and under it, for whoever has just come, the tune of the house
	--------------------------------------------------------------------------
	local loud = 1
	local sounds: { { sound: Sound, volume: number, after: number } } = {}
	local function sound(id: string, volume: number, after: number, looped: boolean, speed: number)
		local s = Instance.new("Sound")
		s.Name = "TLK_Loading"
		s.SoundId = id
		s.Volume = 0
		s.Looped = looped
		s.PlaybackSpeed = speed
		s.Parent = SoundService
		s:Play()
		table.insert(sounds, { sound = s, volume = volume, after = after })
	end
	sound("rbxassetid://9125742262", 0.34, 0, true, 0.7)
	if mode ~= "road" then
		sound("rbxassetid://82326405271273", 0.42, 0.8, false, 1)
	end

	--------------------------------------------------------------------------
	-- The life of it
	--------------------------------------------------------------------------
	local startedAt = os.clock()
	local dismissed = false
	local progress, shown = 0, 0 -- how far the loading is; how far the light on the sword has run (it does not jump)
	local way = 0 -- how far the picture has gone
	local gate: Gate? = nil
	local gateSeen = 0

	local NEAR = 1 / RoadHome.Window.near -- the narrowest the view gets (of the widest picture's width)
	local MIDDLE = Vector2.new(0.5, 0.5)
	local function look(t: number): (number, Vector2) -- how wide the view is, and where its middle lies, in the widest picture
		if mode == "road" then
			local v = 1 - 0.40 * t
			return v, RoadHome.Castle.at:Lerp(MIDDLE, v) -- (the castle keeps its place on the screen and only grows)
		end
		local back = if mode == "home" then 1 - t else t
		local v = NEAR ^ (1 - back)
		return v, RoadHome.Window.at:Lerp(MIDDLE, (v - NEAR) / (1 - NEAR))
	end
	local function there(name: string): boolean
		local s = shots[name]
		return s == nil or s.label.IsLoaded or os.clock() - s.askedAt > PATIENCE
	end
	-- the farthest the view may go with the pictures that have come
	local function furthest(): number
		if mode == "road" then
			return if there("Valley") then 1 else 0
		elseif mode == "home" then
			return if not there("Valley") then 0 elseif not there("Village") then 0.1 elseif not there("House") then 0.36 elseif not there("Window") then 0.66 else 1
		end
		return if not there("Window") or not there("House") then 0 elseif not there("Village") then 0.12 elseif not there("Valley") then 0.42 else 1
	end

	local function wordsFor()
		local g = gate
		if not g or g.state == nil then
			waiting.Text = ""
			countdown.Text = ""
			return
		end
		if g.state == "starting" or g.state == "open" then
			waiting.Text = "The gates open"
			countdown.Text = ""
			return
		end
		waiting.Text = if g.expected and g.expected > 0 then ("Waiting for players   %d / %d"):format(g.ready or 0, g.expected) else "Waiting for players"
		local left = if g.endsAt then math.max(0, math.ceil(g.endsAt - Workspace:GetServerTimeNow())) else 0
		countdown.Text = ("Starting in %d"):format(left)
	end

	local function flicker(now: number, seed: number): number
		return 0.86 + 0.20 * math.noise(now * 3.1, seed) + 0.12 * math.noise(now * 9.7, seed + 7)
	end

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt: number)
		dt = math.min(dt, 0.1)
		local now = os.clock()
		local age = now - startedAt

		-- how far
		shown += math.clamp((progress - shown) * 2.6 * dt, 0, dt / 2.2)
		if progress >= 1 and shown > 0.995 then
			shown = 1
		end
		-- the picture follows, never faster than DRAW_SECONDS for the whole of it; and on a slow line it creeps on by itself
		local wish = math.max((shown - 0.06) / 0.80, 0.45 * (1 - math.exp(-math.max(0, age - 2) / 26)))
		if mode == "road" then
			wish = 0.5 * shown + 0.5 * (1 - math.exp(-age / 22))
		end
		wish = math.min(math.clamp(wish, 0, 1), furthest())
		way += math.clamp((wish - way) * 1.5 * dt, 0, dt / DRAW_SECONDS)
		local t = smooth(way)
		local v, middle = look(t)
		v = math.min(1, v * (1 - 0.012 * math.sin(age * 0.21))) -- it never stands wholly still

		for name, s in shots do
			local wide = stageW / s.near / v
			local on = s.label.IsLoaded and wide < stageW * 9 and wide > stageW * 0.02
			s.seen = math.clamp(s.seen + (if on then dt / 0.5 else -dt / 0.1), 0, 1)
			s.label.Visible = s.seen > 0
			s.label.ImageTransparency = 1 - smooth(s.seen)
			s.label.Size = UDim2.fromOffset(wide, wide / RoadHome.Shape)
			local off = (s.at - middle) / v
			s.label.Position = UDim2.new(0.5, off.X * stageW, 0.5, off.Y * stageH)
			-- the room behind the window is lit by the candle alone: it moves with it
			if name == "Window" then
				local warm = 0.90 + 0.10 * flicker(now, 1)
				s.label.ImageColor3 = Color3.new(warm, warm, warm)
			end
		end

		-- two small flames: from near a soft round light, from afar only a point that glitters
		for i, light in { candle, lantern } do
			local at = if i == 1 then RoadHome.Candle else RoadHome.Lantern
			local size = if i == 1 then math.max(0.62 * NEAR / v, 0.052) else 0.085 / v ^ 0.6
			local off = (at - middle) / v
			local f = flicker(now, i * 3)
			local with = if i == 1 then (shots.Window and shots.Window.seen or 0) + (if v > 0.2 then shots.Valley.seen else 0) else shots.Valley.seen * smooth((v - 0.35) / 0.3)
			light.Visible = with > 0.02
			light.Position = UDim2.new(0.5, off.X * stageW, 0.5, off.Y * stageH)
			light.Size = UDim2.fromOffset(size * stageW * (0.94 + 0.10 * f), size * stageW * (0.94 + 0.10 * f))
			light.ImageTransparency = 1 - math.clamp(with, 0, 1) * (if i == 1 then 0.42 else 0.36) * f
		end

		-- the name: with the valley (and from the start where the picture begins with it)
		local named = if mode == "leave" then smooth((way - 0.72) / 0.16) else smooth(age / 0.3)
		local steel = title.IsLoaded
		title.ImageTransparency = if steel then 1 - named else 1
		local plain = if steel then 0 elseif age > PATIENCE or mode ~= "leave" and age > 3 then smooth((age - PATIENCE) / 1) else 0
		spare.TextTransparency = 1 - plain
		spareEdge.Transparency = 1 - 0.5 * plain

		-- the story
		for _, line in story do
			if not line.from and way >= line.when and age > 0.7 then
				line.from = now
			end
			local a = if line.from then smooth((now - line.from) / LINE_SECONDS) else 0
			line.label.TextTransparency = 1 - a
			line.edge.Transparency = 1 - 0.55 * a
		end

		-- what to do
		for i, item in todo do
			local a = smooth((age - MARK_AT - (i - 1) * MARK_EVERY) / 0.7)
			item.label.TextTransparency = 1 - a
			item.edge.Transparency = 1 - 0.55 * a
			item.mark.ImageTransparency = 1 - 0.92 * a
		end

		-- the sword
		local come = smooth((age - 0.4) / 0.8)
		sword.ImageTransparency = 1 - come
		lit.ImageTransparency = 1 - come
		local edge = 0.27 + 0.725 * shown
		run.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(math.clamp(edge - 0.05, 0.001, 0.996), 0),
			NumberSequenceKeypoint.new(math.clamp(edge, 0.002, 0.998), 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		spark.Position = UDim2.fromOffset(swordAt.X + swordWide * (edge - 0.525), swordAt.Y)
		spark.ImageTransparency = 1 - come * (if shown >= 1 then 0 else 0.30 * flicker(now, 11))
		percent.Text = ("%d%%"):format(math.floor(shown * 100 + 0.5))
		percent.TextTransparency = 1 - come
		percentEdge.Transparency = 1 - 0.55 * come
		status.TextTransparency = 1 - 0.85 * come
		statusEdge.Transparency = 1 - 0.45 * come

		-- the gate
		if gate and gate.state then
			gateSeen = math.min(1, gateSeen + dt / 0.6)
			wordsFor()
		end
		local g = smooth(gateSeen)
		waiting.TextTransparency = 1 - g
		waitingEdge.Transparency = 1 - 0.55 * g
		local counting = countdown.Text ~= ""
		glass.Visible = counting
		countdown.TextTransparency = 1 - g
		countdownEdge.Transparency = 1 - 0.5 * g
		if counting then
			local wide = countdown.TextBounds.X
			local glassWide = glass.AbsoluteSize.X
			local x = glassAt.X - (glassWide + wide) / 2
			glass.Position = UDim2.fromOffset(x + glassWide * 0.4, glassAt.Y)
			countdown.Position = UDim2.fromOffset(x + glassWide * 1.05, glassAt.Y)
			glass.ImageTransparency = 1 - 0.9 * g
			-- it is turned over every fourth second
			glass.Rotation = 180 * math.floor(now / 4) + 180 * smooth((now % 4) / 0.7)
		end

		-- the sounds
		local set = player:GetAttribute("SoundVolume")
		loud = if dismissed then math.max(0, loud - dt / (CLOSE_SECONDS + OPEN_SECONDS)) else 1
		for _, s in sounds do
			s.sound.Volume = s.volume * loud * smooth((age - s.after) / 2.5) * (if typeof(set) == "number" then set / 100 else 1)
		end
	end)

	local function dismiss()
		if dismissed then
			return
		end
		dismissed = true
		TweenService:Create(cover, TweenInfo.new(CLOSE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
		task.delay(CLOSE_SECONDS + 0.03, function()
			root.BackgroundTransparency = 1
			for _, thing in root:GetChildren() do
				if thing:IsA("GuiObject") and thing ~= cover then
					thing.Visible = false
				end
			end
			TweenService:Create(cover, TweenInfo.new(OPEN_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 }):Play()
			task.wait(OPEN_SECONDS + 0.05)
			conn:Disconnect()
			for _, s in sounds do
				s.sound:Destroy()
			end
			gui:Destroy()
		end)
	end

	return {
		setProgress = function(fraction: number)
			progress = math.max(progress, math.clamp(fraction, 0, 1))
		end,
		setStatus = function(text: string)
			status.Text = text
		end,
		setGate = function(g: Gate?)
			gate = g
		end,
		dismiss = dismiss,
		drawn = function(): boolean
			local first = if mode == "leave" then shots.Window else shots.Valley
			return first.seen >= 1
		end,
	}
end

return TitleScreen
