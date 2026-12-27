--!strict
--[[
	AlbumFilm
	The pictures of the album come alive (docs/systems/Album.md). One chapter, or the whole story:

	  black, and the name of the chapter  ->  the old print lies there, its line under it  ->  it comes nearer until it is all
	  there is  ->  the same moment stands behind it (Shared/Album/Scene, seen by the same eye it was photographed with), still
	  brown  ->  the colour comes into it, and the people move  ->  black, and the next one

	Everything else on the screen is put away meanwhile (UI/PutAway) and given back. A small bordeaux X comes up when the mouse
	moves or the screen is touched, and leaves. Whatever goes wrong, the end is the same: the light, the camera and the
	player are as they were.

	Location: StarterPlayerScripts.Client.UI.AlbumFilm (a library, used by Controllers/AlbumController).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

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
local LETTERS = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Regular)
local WORDS = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)

-- the print: 1024 x 768 with a border of 34 all round (tools/ui/album.js). At FULL its picture is as tall as the screen,
-- as tall as the camera saw it.
local FULL = 768 / 700
local SMALL = 0.74

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function play(options: Options, clean: { () -> () }): boolean
	local film = options.film
	local gui = Instance.new("ScreenGui")
	gui.Name = "AlbumFilm"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 60
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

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
	local floor = frame("Catch", 1) -- a click on the film is a click on nothing
	floor.BackgroundTransparency = 1
	floor.Active = true
	local back = frame("Back", 2) -- the black the print lies on
	local print = Instance.new("ImageLabel")
	print.Name = "Print"
	print.AnchorPoint = Vector2.new(0.5, 0.5)
	print.Position = UDim2.fromScale(0.5, 0.5)
	print.BackgroundTransparency = 1
	print.ImageTransparency = 1
	print.ZIndex = 3
	print.Parent = gui
	local shade = frame("Shade", 4) -- under the words, while the scene is behind them
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0.24)
	shade.BackgroundTransparency = 1
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(1, 0.15)
	fade.Parent = shade
	local cover = frame("Cover", 6) -- the black between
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
		return t
	end
	local said = words("Said", WORDS, Theme.Color.Cream, 5, 0.925, 0.12)
	local card = words("Card", LETTERS, Theme.Color.GoldBright, 7, 0.47, 0.3)
	local under = words("Under", WORDS, Theme.Color.Parchment, 7, 0.6, 0.14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = BLACK
	stroke.Transparency = 1
	stroke.Thickness = 1.6
	stroke.Parent = said

	-- the way out: up for three seconds whenever somebody looks for it
	local stop = false
	local out = Components.closeButton(gui, function()
		stop = true
	end)
	out.AnchorPoint = Vector2.new(1, 0)
	out.Position = UDim2.new(1, -26, 0, 26)
	out.Size = UDim2.fromOffset(52, 52)
	out.ZIndex = 9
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
		for _, thing in { print, back, shade, said, card, under } :: { GuiObject } do
			thing.Visible = false
		end
		TweenService:Create(cover, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		task.delay(0.55, function()
			gui:Destroy()
		end)
	end)
	cover.BackgroundTransparency = 1
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function size()
		local v = gui.AbsoluteSize
		said.TextSize = math.clamp(v.Y * 0.042, 17, 58)
		card.TextSize = math.clamp(v.Y * 0.13, 40, 170)
		under.TextSize = math.clamp(v.Y * 0.042, 17, 58)
	end
	-- Runs `step(share, seconds)` every frame for `seconds`; nothing more once somebody wants to leave.
	local function run(seconds: number, step: (share: number, t: number) -> ())
		local t = 0
		while t < seconds and not stop do
			t += math.min(RunService.RenderStepped:Wait(), 0.1)
			size()
			out.Visible = os.clock() - shownAt < 3
			step(math.min(1, t / seconds), t)
		end
		if not stop then
			step(1, seconds)
		end
	end
	local function lay(k: number)
		local tall = gui.AbsoluteSize.Y * k
		print.Size = UDim2.fromOffset(tall * 4 / 3, tall)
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
	local lute = sound(film.Music.lute)
	local hum = sound(film.Music.hum)
	lute.Looped = true
	-- each picture's own: a wind, a fire, the bells
	local heard: { [string]: { { s: Sound, def: any, rung: boolean } } } = {}
	for _, chapter in options.chapters do
		for _, p in chapter.pictures do
			local list = {}
			for _, def in film.Heard[p.id] or {} do
				local s = sound(def.id, def.speed)
				s.Looped = def.at == nil
				table.insert(list, { s = s, def = def, rung = false })
			end
			heard[p.id] = list
		end
	end
	local loud, goal = 0, 0 -- the lute's own volume, and where it is going
	local humming = false
	table.insert(clean, function()
		sounds:Destroy()
	end)
	local music = RunService.Heartbeat:Connect(function(dt)
		loud += math.clamp(goal - loud, -dt * 0.35, dt * 0.35)
		lute.Volume = if humming then math.max(0, lute.Volume - dt * 0.3) else loud
		if humming then
			hum.Volume = math.min(film.Music.humVolume, hum.Volume + dt * 0.3)
		end
	end)
	table.insert(clean, function()
		music:Disconnect()
	end)

	--======================================================================
	-- the black, and the name on it, while the stage is made ready
	--======================================================================
	-- whatever comes, it ends in black
	table.insert(clean, function()
		local from, t = cover.BackgroundTransparency, 0
		while from > 0 and t < 0.3 do
			t += RunService.RenderStepped:Wait()
			cover.BackgroundTransparency = from * (1 - math.min(1, t / 0.3))
			loud *= 0.9
		end
	end)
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
			local more: { Instance } = { lute, hum }
			for _, list in heard do
				for _, h in list do
					table.insert(more, h.s)
				end
			end
			for _, chapter in options.chapters do
				for _, p in chapter.pictures do
					local label = Instance.new("ImageLabel")
					label.Image = p.image
					table.insert(more, label)
				end
			end
			Fetch.all(made.roots(), more)
			-- each once behind the black: what is drawn for the first time costs a hitch, and the skins of the people come only
			-- when they are drawn
			for _, chapter in options.chapters do
				for _, p in chapter.pictures do
					if torn then
						return
					end
					made.color(1)
					made.update(p.id, 0)
					task.wait(if options.whole then 0.25 else 0.4) -- (twelve of them under one name)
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

	local function title(name: string, line: string, seconds: number, wait: boolean)
		card.Text, under.Text = name, line
		run(0.9, function(k)
			card.TextTransparency = 1 - smooth(k)
			under.TextTransparency = 1 - smooth(k * 1.6 - 0.6)
		end)
		run(seconds, function() end)
		while wait and not ready and not stop do
			run(0.2, function() end)
		end
		run(0.6, function(k)
			card.TextTransparency = smooth(k)
			under.TextTransparency = smooth(k)
		end)
		card.TextTransparency, under.TextTransparency = 1, 1
	end

	lute.TimePosition = 0
	lute:Play()
	goal = film.Music.luteVolume * 0.6
	if options.whole then
		title("You were a child once", "", 2.2, true)
	else
		title(options.chapters[1].name, "", 1.6, true)
	end
	if stop then
		return false
	end
	assert(scene and not failed, failed or "no scene")
	local stage = scene :: Scene.Scene

	--======================================================================
	-- one picture
	--======================================================================
	local function one(p: any, last: boolean)
		local pic = film.Pictures[p.id]
		local list = heard[p.id]
		print.Image = p.image
		print.ImageTransparency = 1
		said.Text = p.line
		said.TextTransparency = 1
		stage.color(1)
		stage.update(p.id, 0)
		lay(SMALL)
		back.BackgroundTransparency = 0
		cover.BackgroundTransparency = 1
		-- it lies there
		run(if options.whole then 1.5 else 1.9, function(_, t)
			print.ImageTransparency = 1 - smooth(t / 0.6)
			said.TextTransparency = 1 - smooth((t - 0.5) / 0.7)
			lay(SMALL)
			stage.update(p.id, 0)
		end)
		-- it comes nearer
		if last and options.whole then
			humming = true
			hum.TimePosition = 0
			hum:Play()
		end
		run(1.5, function(k)
			lay(SMALL + (FULL - SMALL) * smooth(k))
			shade.BackgroundTransparency = 1 - smooth(k)
			stage.update(p.id, 0)
		end)
		for _, h in list do
			if h.def.at == nil then
				h.s:Play()
			end
		end
		-- the same moment stands behind it
		run(0.8, function(k)
			lay(FULL)
			print.ImageTransparency = smooth(k)
			back.BackgroundTransparency = smooth(k)
			stage.update(p.id, 0)
			for _, h in list do
				if h.def.at == nil then
					h.s.Volume = h.def.volume * k
				end
			end
		end)
		-- and lives
		run(pic.seconds, function(_, t)
			stage.color(1 - smooth((t - 0.1) / 2.6))
			stage.update(p.id, t)
			local gone = smooth((t - 4.6) / 0.9)
			said.TextTransparency = gone
			shade.BackgroundTransparency = gone
			local close = smooth((t - pic.seconds + 0.9) / 0.9)
			cover.BackgroundTransparency = 1 - close
			for _, h in list do
				if h.def.at == nil then
					h.s.Volume = h.def.volume * (1 - close)
				elseif not h.rung and t >= h.def.at then
					h.rung = true
					h.s.Volume = h.def.volume
					h.s:Play()
				end
			end
		end)
		for _, h in list do
			if h.def.at == nil then
				h.s:Stop()
			end
		end
	end

	goal = film.Music.luteVolume
	for c, chapter in options.chapters do
		if options.whole then
			cover.BackgroundTransparency = 0
			title(chapter.name, "", 0.9, false)
		end
		for i, p in chapter.pictures do
			if stop then
				return false
			end
			one(p, c == #options.chapters and i == #chapter.pictures)
		end
	end
	if stop then
		return false
	end
	said.TextTransparency = 1
	if options.whole then
		title("You came home", film.Last, 5, false)
	end
	goal = 0
	return not stop
end

-- Plays it, and comes back when it is over. True when it was seen to its end. The second result says what went wrong.
function AlbumFilm.play(options: Options): (boolean, string?)
	local clean: { () -> () } = {}
	local ok, whole = xpcall(play, function(err)
		return debug.traceback(tostring(err))
	end, options, clean)
	-- the last thing made is the first taken away; the black screen goes last of all
	local trouble = if ok then nil else tostring(whole)
	for i = #clean, 1, -1 do
		local fine, err = pcall(clean[i])
		if not fine then
			trouble = trouble or tostring(err)
		end
	end
	return ok and whole == true, trouble
end

return AlbumFilm
