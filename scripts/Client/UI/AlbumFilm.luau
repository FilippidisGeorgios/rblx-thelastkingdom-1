--!strict
--[[
	AlbumFilm
	The pictures of the album come alive (docs/systems/Album.md, docs/systems/Films.md). One chapter, or the whole story:

	  black, a candle, and the name of the chapter  ->  the old print lies there, its line under it  ->  it comes nearer until
	  it is all there is, and the two black bars close in  ->  the same moment stands behind it (Shared/Album/Scene, seen by the
	  same eye it was photographed with), still brown, with the grain and the hairs of an old film  ->  a warm light goes over it,
	  the colour comes, and the people move: a film of several shots  ->  black, and the next one

	Everything else on the screen is put away meanwhile (UI/PutAway) and given back. A small bordeaux X comes up when the mouse
	moves or the screen is touched, and leaves. Whatever goes wrong, the end is the same: the light, the camera and the
	player are as they were.

	Location: StarterPlayerScripts.Client.UI.AlbumFilm (a library, used by Controllers/AlbumController).
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Lens = require(ReplicatedStorage.Shared.Film.Lens)
local Scene = require(ReplicatedStorage.Shared.Album.Scene)
local Components = require(script.Parent.Components)
local Fetch = require(script.Parent.Fetch)
local PutAway = require(script.Parent.PutAway)
local Theme = require(script.Parent.Theme)

local AlbumFilm = {}

export type Chapter = { name: string, pictures: { { id: string, line: string, image: string } } }
export type Options = {
	film: any, -- configs/AlbumFilm
	chapters: { Chapter },
	whole: boolean, -- all of it, with its own beginning and end
	kit: () -> Instance?, -- waits for the stage to come from the server
	began: () -> (), -- the view is ours: ViewController.sceneBegan
	ended: () -> (),
}

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local LETTERS = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Regular)
local WORDS = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)

-- the print: 1024 x 768 with a border of 34 all round (tools/ui/album.js). At FULL its picture is as tall as the screen,
-- as tall as the camera saw it.
local FULL = 768 / 700
local SMALL = 0.74
local FRAME = 1 / 14 -- an old film has so many pictures a second: its grain and its dust change no oftener

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
-- { { second, share }, … } at second `t`; 1 without any
local function keyed(keys: { { number } }?, t: number): number
	if not keys or #keys == 0 then
		return 1
	end
	local a = keys[1]
	for i = 2, #keys do
		local b = keys[i]
		if t < b[1] then
			return a[2] + (b[2] - a[2]) * smooth((t - a[1]) / math.max(1e-3, b[1] - a[1]))
		end
		a = b
	end
	return a[2]
end

-- `clean`: what has to be put back, the last thing first. `curtain.fall`: before any of it, the black comes down over the picture.
-- a cut that time passes in is black for a moment: how black it is at second `t`
local function blackAt(shots: { any }, t: number): number
	for i = 2, #shots do
		local b = shots[i].black
		if b then
			local cut = shots[i - 1].to
			if t > cut - b[1] and t < cut then
				return smooth((t - cut + b[1]) / b[1])
			elseif t >= cut and t < cut + b[2] + b[3] then
				return 1 - smooth((t - cut - b[2]) / b[3])
			end
		end
	end
	return 0
end

local function play(options: Options, clean: { () -> () }, curtain: { fall: (() -> ())? }): boolean
	local film = options.film
	local LOOK = film.Look
	local gui = Instance.new("ScreenGui")
	gui.Name = "AlbumFilm"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 60
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local over: { GuiObject } = {} -- all that lies over the picture: gone when the film goes
	local function frame(name: string, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = BLACK
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = z
		f.Parent = gui
		return f
	end
	local function image(name: string, id: string, z: number, color: Color3?): ImageLabel
		local l = Instance.new("ImageLabel")
		l.Name = name
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.5)
		l.BackgroundTransparency = 1
		l.ImageTransparency = 1
		l.Image = id
		l.ImageColor3 = color or WHITE
		l.ZIndex = z
		l.Parent = gui
		table.insert(over, l)
		return l
	end
	local floor = frame("Catch", 1) -- a click on the film is a click on nothing
	floor.BackgroundTransparency = 1
	floor.Active = true
	-- a sky that is on the screen somewhere (a dot in the corner, under the bar) is there at once when a cut asks for it
	local dots = 0
	for _, sky in film.Skies do
		for _, id in { sky.side, sky.up } do
			local dot = image("Sky", id, 1)
			dot.AnchorPoint, dot.Position, dot.Size, dot.ImageTransparency = Vector2.zero, UDim2.fromOffset(dots, 0), UDim2.fromOffset(1, 1), 0
			dots += 1
		end
	end
	local back = frame("Back", 2) -- the black the print lies on
	table.insert(over, back)
	local pool = image("Pool", LOOK.glow, 3, Color3.fromRGB(176, 118, 62)) -- and the light it lies in
	local print = image("Print", "", 4)
	local leak = image("Leak", LOOK.glow, 5, Color3.fromRGB(255, 184, 104)) -- the light that goes over it when it wakes
	local veil = image("Veil", LOOK.veil, 6)
	veil.Size = UDim2.fromScale(1, 1)
	local dust = image("Dust", LOOK.dust, 7)
	dust.ScaleType = Enum.ScaleType.Tile
	dust.Size = UDim2.fromScale(1.4, 1.4)
	local grain = image("Grain", LOOK.grain, 8)
	grain.ScaleType = Enum.ScaleType.Tile
	grain.TileSize = UDim2.fromOffset(256, 256)
	grain.AnchorPoint = Vector2.zero
	grain.Size = UDim2.new(1, 256, 1, 256)
	local blink = frame("Blink", 9) -- an old lamp is never quite steady
	blink.BackgroundTransparency = 1
	table.insert(over, blink)
	local bars: { Frame } = {}
	for i = 0, 1 do
		local bar = frame("Bar" .. i, 10)
		bar.AnchorPoint = Vector2.new(0, i)
		bar.Position = UDim2.fromScale(0, i)
		bar.Size = UDim2.new(1, 0, 0, 0)
		table.insert(bars, bar)
		table.insert(over, bar)
	end
	local shade = frame("Shade", 11) -- under the words, on a screen that has no bars
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0.24)
	shade.BackgroundTransparency = 1
	table.insert(over, shade)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(1, 0.15)
	fade.Parent = shade
	local cover = frame("Cover", 14) -- the black between
	local function words(name: string, font: Font, color: Color3, z: number, y: number, tall: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, y)
		t.Size = UDim2.fromScale(0.9, tall)
		t.BackgroundTransparency = 1
		t.FontFace = font
		t.TextColor3 = color
		t.TextTransparency = 1
		t.TextWrapped = true
		t.Text = ""
		t.ZIndex = z
		t.Parent = gui
		table.insert(over, t)
		return t
	end
	local said = words("Said", WORDS, Theme.Color.Cream, 12, 0.95, 0.12)
	local card = words("Card", LETTERS, WHITE, 17, 0.42, 0.3)
	local under = words("Under", WORDS, Theme.Color.Parchment, 17, 0.56, 0.14)
	-- the gold of the name, and the glint that goes over it once
	local gold, pale = Theme.Color.GoldBright, Color3.fromRGB(255, 250, 232)
	local glint = Instance.new("UIGradient")
	glint.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, gold), ColorSequenceKeypoint.new(0.42, gold), ColorSequenceKeypoint.new(0.5, pale),
		ColorSequenceKeypoint.new(0.58, gold), ColorSequenceKeypoint.new(1, gold),
	})
	glint.Rotation = 14
	glint.Offset = Vector2.new(-1, 0)
	glint.Parent = card
	local push = Instance.new("UIScale")
	push.Parent = card
	-- the candle under it
	local halo = image("Halo", LOOK.glow, 15, Color3.fromRGB(255, 146, 58))
	local flame = image("Flame", LOOK.flame, 16)
	flame.AnchorPoint = Vector2.new(0.5, 1)

	-- the way out: up for three seconds whenever somebody looks for it
	local stop = false
	local out = Components.closeButton(gui, function()
		stop = true
	end)
	out.AnchorPoint = Vector2.new(1, 0)
	out.Position = UDim2.new(1, -26, 0, 26)
	out.Size = UDim2.fromOffset(52, 52)
	out.ZIndex = 20
	out.Visible = false
	local shownAt = -10
	local links = {
		UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement and input.Delta.Magnitude > 1.5 then
				shownAt = os.clock()
			end
		end),
		UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.ButtonB then
				stop = true
			elseif input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.Keyboard or input.UserInputType == Enum.UserInputType.Gamepad1 then
				shownAt = os.clock()
			end
		end),
	}
	table.insert(clean, function()
		for _, link in links do
			link:Disconnect()
		end
		-- the lobby (and the open book) comes back out of the black
		out.Visible = false
		for _, thing in over do
			thing.Visible = false
		end
		TweenService:Create(cover, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		task.delay(0.55, function()
			gui:Destroy()
		end)
	end)
	cover.BackgroundTransparency = 1
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	--======================================================================
	-- how it lies on this screen, and how old it looks
	--======================================================================
	local closed = 0 -- how far the bars have come in
	local old = 0 -- 1: an old film; 0: life (a little grain, and the dark at the edges, stay)
	local lit = 0 -- how much of the candle burns
	local spoken = 1 -- how much of the shade there is under the words
	local broad = 1
	local beat = 0
	local function size(dt: number)
		local v = gui.AbsoluteSize
		broad = Lens.broad(v)
		local bar = math.max(0, (v.Y - v.X / LOOK.shape) / 2)
		for _, b in bars do
			b.Size = UDim2.new(1, 0, 0, math.ceil(bar * closed))
		end
		local letter = math.clamp(v.Y * 0.042, 17, 58)
		local room = bar >= letter * 1.7 -- the words have the lower bar to themselves
		said.TextSize = letter
		said.Position = UDim2.new(0.5, 0, 1, if room then -bar / 2 else -(bar + letter * 1.5))
		shade.BackgroundTransparency = if room then 1 else spoken
		card.TextSize = math.clamp(v.Y * 0.13, 40, 170)
		under.TextSize = letter
		dust.TileSize = UDim2.fromOffset(v.Y * 0.95, v.Y * 0.95)

		beat += dt
		if beat >= FRAME then
			beat = 0
			grain.Position = UDim2.fromOffset(-math.random(0, 255), -math.random(0, 255))
			dust.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.36, 0.5 + (math.random() - 0.5) * 0.36)
			dust.ImageTransparency = if math.random() < 0.45 then 1 - old * (0.3 + 0.4 * math.random()) else 1
			blink.BackgroundTransparency = 1 - old * 0.09 * math.random()
		end
		grain.ImageTransparency = 0.965 - 0.1 * old
		veil.ImageTransparency = 0.55 - 0.3 * old

		local now = os.clock()
		local lean = math.noise(now * 1.6, 3.3) + 0.5 * math.noise(now * 4.3, 8.1)
		local tall = v.Y * 0.105 * (0.35 + 0.65 * lit)
		flame.Size = UDim2.fromOffset(tall * 0.5 * (1 + 0.12 * math.noise(now * 3.1, 2.2)), tall * (0.94 + 0.14 * math.noise(now * 2.3, 9.7)))
		flame.Position = UDim2.fromScale(0.5, 0.8)
		flame.Rotation = lean * 6
		flame.ImageTransparency = 1 - lit
		halo.Size = UDim2.fromOffset(v.Y * 1.5, v.Y * 1.5)
		halo.Position = UDim2.fromScale(0.5, 0.75)
		halo.ImageTransparency = 1 - lit * (0.4 + 0.07 * math.noise(now * 5, 4.4))
	end
	-- Runs `step(share, seconds)` every frame for `seconds`; nothing more once somebody wants to leave.
	local function run(seconds: number, step: (share: number, t: number) -> ())
		local t = 0
		while t < seconds and not stop do
			local dt = math.min(RunService.RenderStepped:Wait(), 0.1)
			t += dt
			out.Visible = os.clock() - shownAt < 3
			step(math.min(1, t / seconds), math.min(t, seconds))
			size(dt)
		end
	end
	-- (`aside`: how far from the middle of the screen, in heights of it)
	local function lay(k: number, turn: number, aside: number)
		local high = gui.AbsoluteSize.Y
		print.Size = UDim2.fromOffset(high * k * 4 / 3, high * k)
		print.Rotation = turn
		print.Position = UDim2.new(0.5, high * aside, 0.5, 0)
	end

	--======================================================================
	-- what is heard
	--======================================================================
	local sounds = Instance.new("Folder")
	sounds.Name = "TLK_AlbumSounds"
	sounds.Parent = SoundService
	local group = SoundService:FindFirstChild("TLK_Effects")
	local function sound(id: string, speed: number?): Sound
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = 0
		s.PlaybackSpeed = speed or 1
		if group and group:IsA("SoundGroup") then
			s.SoundGroup = group
		end
		s.Parent = sounds
		return s
	end
	-- the music: one piece at a time, and the next comes up as it goes
	type Track = { s: Sound, def: any, goal: number }
	local tracks: { [string]: Track } = {}
	for name, def in film.Music.tracks do
		local s = sound(def.id)
		s.Looped = true
		tracks[name] = { s = s, def = def, goal = 0 }
	end
	local function score(name: string?, share: number?)
		for n, track in tracks do
			track.goal = if n == name then track.def.volume * (share or 1) else 0
		end
		local track = if name then tracks[name] else nil
		if track and not track.s.IsPlaying then
			track.s.TimePosition = track.def.from
			track.s:Play()
		end
	end
	-- each picture's own: a wind, a fire, steps, the bells
	type Heard = { s: Sound, def: any, next: number }
	local heard: { [string]: { Heard } } = {}
	for _, chapter in options.chapters do
		for _, p in chapter.pictures do
			local list = {}
			for _, def in film.Heard[p.id] or {} do
				local s = sound(def.id, def.speed)
				s.Looped = def.at == nil and def.every == nil
				table.insert(list, { s = s, def = def, next = def.at or def.from or 0 })
			end
			heard[p.id] = list
		end
	end
	-- `share`: all of them together (a picture that opens, a picture that closes)
	local function hear(list: { Heard }, t: number, share: number)
		for _, h in list do
			local def = h.def
			if def.at or def.every then
				if t >= h.next and (def.to == nil or t < def.to) then
					h.next = if def.every then h.next + def.every * (0.96 + 0.08 * math.random()) else math.huge
					h.s.Volume = def.volume * (if def.every then 0.75 + 0.25 * math.random() else 1) * share
					h.s.PlaybackSpeed = (def.speed or 1) * (if def.every then 0.94 + 0.12 * math.random() else 1)
					h.s.TimePosition = 0
					h.s:Play()
					if def.cut then
						task.delay(def.cut, function()
							h.s:Stop()
						end)
					end
				end
			else
				local k = share * keyed(def.keys, t)
				if def.from then
					k *= smooth((t - def.from) / 0.5)
				end
				if def.to then
					k *= 1 - smooth((t - def.to) / 0.5)
				end
				h.s.Volume = def.volume * k
				if k > 0 and not h.s.IsPlaying then
					h.s:Play()
				end
			end
		end
	end
	table.insert(clean, function()
		sounds:Destroy()
	end)
	local gone = 1 -- how much of the music is left, when it is all over
	local music = RunService.Heartbeat:Connect(function(dt)
		for _, track in tracks do
			local s = track.s
			if s.IsPlaying then
				local full = track.def.volume
				local goal = track.goal * gone
				s.Volume += math.clamp(goal - s.Volume, -dt * full * 0.6, dt * full * 0.7)
				if goal <= 0 and s.Volume <= 0.001 then
					s:Stop()
				end
			end
		end
	end)
	table.insert(clean, function()
		music:Disconnect()
	end)
	-- the lobby's own sounds are silent as long as it lasts
	for _, name in { "TLK_Ambience", "TLK_Place" } do
		local g = SoundService:FindFirstChild(name)
		if g and g:IsA("SoundGroup") then
			local volume = g.Volume
			TweenService:Create(g, TweenInfo.new(0.8), { Volume = 0 }):Play()
			table.insert(clean, function()
				TweenService:Create(g, TweenInfo.new(0.8), { Volume = volume }):Play()
			end)
		end
	end

	--======================================================================
	-- the black, and the name on it, while the stage is made ready
	--======================================================================
	-- whatever comes, it ends in black
	curtain.fall = function()
		local from, burning, t = cover.BackgroundTransparency, lit, 0
		out.Visible = false
		while (from > 0 or burning > 0) and t < 0.45 do
			local dt = RunService.RenderStepped:Wait()
			t += dt
			local k = 1 - math.min(1, t / 0.45)
			cover.BackgroundTransparency = from * k
			lit = burning * k
			gone = k
			for _, list in heard do
				for _, h in list do
					h.s.Volume = math.min(h.s.Volume, h.def.volume * k)
				end
			end
			size(dt)
		end
	end
	local ready, failed = false, nil :: string?
	local scene: Scene.Scene? = nil
	run(0.5, function(k)
		cover.BackgroundTransparency = 1 - smooth(k)
	end)
	if stop then
		return false
	end
	back.BackgroundTransparency = 0
	table.insert(clean, PutAway.begin({ keep = { AlbumFilm = true, MouseFree = true }, sink = "TLK_AlbumKeys", clicks = true }))
	options.began()
	local camera = Workspace.CurrentCamera
	local fov = camera.FieldOfView
	table.insert(clean, function()
		camera.FieldOfView = fov
		camera.CameraType = Enum.CameraType.Custom
		local character = Players.LocalPlayer.Character
		camera.CameraSubject = character and character:FindFirstChildOfClass("Humanoid") or camera.CameraSubject
		options.ended()
	end)

	local torn = false
	task.spawn(function()
		local ok, err = pcall(function()
			local kit = options.kit()
			assert(kit, "the stage did not arrive")
			if torn then
				return
			end
			local made = Scene.new(kit, film)
			scene = made
			table.insert(clean, made.destroy)
			for _, chapter in options.chapters do
				for _, p in chapter.pictures do
					made.build(p.id)
					task.wait()
				end
			end
			local more: { Instance } = {}
			for _, d in sounds:GetChildren() do
				table.insert(more, d)
			end
			for _, id in { LOOK.veil, LOOK.grain, LOOK.dust, LOOK.glow, LOOK.flame } do
				local label = Instance.new("ImageLabel")
				label.Image = id
				table.insert(more, label)
			end
			for _, sky in film.Skies do
				local s = Instance.new("Sky")
				s.SkyboxBk, s.SkyboxFt, s.SkyboxLf, s.SkyboxRt = sky.side, sky.side, sky.side, sky.side
				s.SkyboxUp, s.SkyboxDn = sky.up, sky.up
				table.insert(more, s)
			end
			for _, chapter in options.chapters do
				for _, p in chapter.pictures do
					local label = Instance.new("ImageLabel")
					label.Image = p.image
					table.insert(more, label)
				end
			end
			Fetch.all(made.roots(), more)
			-- every shot once behind the black: what is drawn for the first time costs a hitch, and the skins of the people come
			-- only when they are drawn
			for _, chapter in options.chapters do
				for _, p in chapter.pictures do
					local from = 0
					for _, shot in film.Pictures[p.id].shots do
						if torn then
							return
						end
						made.color(1)
						made.broad(broad)
						made.update(p.id, from + 0.02)
						task.wait(if options.whole then 0.07 else 0.14)
						from = shot.to
					end
				end
			end
		end)
		if not ok then
			failed = tostring(err)
		end
		ready = true
	end)
	table.insert(clean, function()
		torn = true
	end)

	-- A name in gold over the candle, a line under it. It is never quite still: it comes a hair nearer, and a glint goes over it.
	local function title(name: string, line: string, seconds: number, wait: boolean, stays: boolean)
		card.Text, under.Text = name, line
		local before = lit
		local t = 0
		local function live(dt: number)
			t += dt
			push.Scale = 1 - 0.045 * math.exp(-t * 0.55)
			glint.Offset = Vector2.new(-1 + 2 * smooth((t - 0.8) / 1.7), 0)
		end
		local last = 0
		local function step(at: number)
			live(math.max(0, at - last))
			last = at
		end
		run(1, function(k, at)
			step(at)
			lit = math.max(before, smooth(k * 1.5))
			card.TextTransparency = 1 - smooth(k * 1.4 - 0.4)
			under.TextTransparency = 1 - smooth(k * 2.2 - 1.2)
		end)
		last = 0
		run(seconds, function(_, at)
			step(at)
		end)
		while wait and not ready and not stop do
			last = 0
			run(0.2, function(_, at)
				step(at)
			end)
		end
		last = 0
		run(0.6, function(k, at)
			step(at)
			card.TextTransparency = smooth(k)
			under.TextTransparency = smooth(k)
			if not stays then
				lit = 1 - smooth(k)
			end
		end)
		card.TextTransparency, under.TextTransparency = 1, 1
	end

	local first = options.chapters[1]
	score(if options.whole then "lute" else film.Music.of[first.pictures[1].id])
	if options.whole then
		title("You were a child once", "", 2, true, true)
	else
		title(first.name, "", 1.5, true, false)
	end
	if stop then
		return false
	end
	assert(scene and not failed, failed or "no scene")
	local stage = scene :: Scene.Scene

	--======================================================================
	-- one picture
	--======================================================================
	-- how long the print lies there, comes nearer, and turns into the place itself
	local LIES, NEARS, MELTS = 1.9, 1.6, 0.9
	if options.whole then
		LIES, NEARS, MELTS = 1.1, 1.3, 0.8
	end
	local function one(p: any)
		local pic = film.Pictures[p.id]
		local list = heard[p.id]
		local piece = film.Music.of[p.id]
		local level = film.Music.level[p.id]
		local cut = pic.shots[1].to -- the line stands as long as the first shot
		print.Image = p.image
		print.ImageTransparency, pool.ImageTransparency, leak.ImageTransparency = 1, 1, 1
		said.Text = p.line
		said.TextTransparency = 1
		closed, old, spoken = 0, 1, 1
		stage.color(1)
		stage.broad(broad)
		stage.update(p.id, 0)
		lay(SMALL, -1.4, 0)
		pool.Size = UDim2.fromScale(1.7, 2.7)
		back.BackgroundTransparency = 0
		cover.BackgroundTransparency = 1
		score(piece, keyed(level, 0))
		-- it grows until it lies on the very piece of the stage it was taken of
		local cutOut = film.Cut[p.id] or { 0.5 }
		local full, off = FULL / broad / (cutOut[2] or 1), (cutOut[1] - 0.5) * film.CutFrom / broad
		-- it lies there
		run(LIES, function(k, t)
			local seen = smooth(t / 0.6)
			print.ImageTransparency = 1 - seen
			pool.ImageTransparency = 1 - 0.8 * seen
			said.TextTransparency = 1 - smooth((t - 0.4) / 0.6)
			lay(SMALL * (1 + 0.012 * k), -1.4 + 0.3 * k, 0)
			stage.broad(broad)
			stage.update(p.id, 0)
		end)
		if stop then
			return
		end
		-- it comes nearer
		run(NEARS, function(k)
			local near = smooth(k)
			lay(SMALL * 1.012 + (full - SMALL * 1.012) * near, -1.1 * (1 - near), off * near)
			pool.ImageTransparency = 0.2 + 0.8 * near
			closed = near
			spoken = 1 - near
			stage.update(p.id, 0)
		end)
		if stop then
			return
		end
		-- the same moment stands behind it
		run(MELTS, function(k)
			lay(full, 0, off)
			print.ImageTransparency = smooth(k)
			back.BackgroundTransparency = smooth(k)
			stage.update(p.id, 0)
			hear(list, 0, smooth(k))
		end)
		if stop then
			return
		end
		print.ImageTransparency, back.BackgroundTransparency = 1, 1
		-- and lives
		leak.Size = UDim2.fromScale(2, 3.4)
		run(pic.seconds, function(_, t)
			local age = 1 - smooth((t - 0.1) / 2.6)
			old = age
			stage.color(age)
			stage.broad(broad)
			stage.update(p.id, t)
			local sweep = math.clamp((t - 0.1) / 2.8, 0, 1)
			leak.Position = UDim2.fromScale(-0.35 + 1.6 * sweep, 0.42)
			leak.ImageTransparency = 1 - 0.55 * math.sin(math.pi * sweep)
			local quiet = smooth((t - cut + 0.9) / 0.8)
			said.TextTransparency = quiet
			spoken = quiet
			local close = smooth((t - pic.seconds + 0.9) / 0.9)
			cover.BackgroundTransparency = 1 - math.max(close, blackAt(pic.shots, t))
			score(piece, keyed(level, t))
			hear(list, t, 1 - close)
		end)
		if stop then
			return
		end
		for _, h in list do
			if h.s.Looped then
				h.s:Stop()
			end
		end
	end

	for c, chapter in options.chapters do
		if options.whole then
			cover.BackgroundTransparency = 0
			score(film.Music.of[chapter.pictures[1].id], keyed(film.Music.level[chapter.pictures[1].id], 0))
			title(chapter.name, "", 0.8, false, false)
		end
		for _, p in chapter.pictures do
			if stop then
				return false
			end
			one(p)
		end
		if stop then
			return false
		end
	end
	said.TextTransparency = 1
	if options.whole then
		-- the same candle, and her voice to the end of its verse
		title("You came home", film.Last, 5, false, true)
		run(1.4, function(k)
			lit = 1 - smooth(k * 1.6 - 0.6)
		end)
	end
	return not stop
end

-- The candle and its light, before anybody asks for a film: they are the first thing seen in one.
function AlbumFilm.warm(film: any)
	local pictures: { Instance } = {}
	for _, id in { film.Look.glow, film.Look.flame, film.Look.veil, film.Look.grain, film.Look.dust } do
		local label = Instance.new("ImageLabel")
		label.Image = id
		table.insert(pictures, label)
	end
	task.spawn(pcall, ContentProvider.PreloadAsync, ContentProvider, pictures)
end

-- Plays it, and comes back when it is over. True when it was seen to its end. The second result says what went wrong.
function AlbumFilm.play(options: Options): (boolean, string?)
	local clean: { () -> () } = {}
	local curtain: { fall: (() -> ())? } = {}
	local ok, whole = xpcall(play, function(err)
		return debug.traceback(tostring(err))
	end, options, clean, curtain)
	local trouble = if ok then nil else tostring(whole)
	if curtain.fall then
		pcall(curtain.fall)
	end
	-- the last thing made is the first taken away; the black screen goes last of all
	for i = #clean, 1, -1 do
		local fine, err = pcall(clean[i])
		if not fine then
			trouble = trouble or tostring(err)
		end
	end
	return ok and whole == true, trouble
end

return AlbumFilm
