--!strict
--[[
	OpeningController
	Plays the opening film to a player who joins for the first time (docs/systems/Opening.md; content in configs/Opening).

	  1  the server says so (player attribute TLK_Opening = "play") and hands over the stage (PlayerGui.OpeningSet)
	  2  behind the loading screen the stage is built, every picture, mesh and sound of it is fetched, and each of its
	     pictures is drawn once, so that nothing has to be made ready while the film runs
	  3  the loading screen is told (TLKOpening = "ready" on ReplicatedFirst) and leaves; two seconds of black; the film
	  4  its last picture is the lobby itself: from over the camp down to the player's own back, black, and their eyes open

	The film has its own clock, which never jumps: a frame that takes long makes the film wait, it does not skip.
	Everything else is put away meanwhile (the other screens, Roblox's own, the keys, the mouse, "press E") and given back
	exactly as it was. Whatever goes wrong, the end is the same: the stage is taken away and the player is in the game.

	The attributes on ReplicatedFirst, between this and ReplicatedFirst.Loading:
	  TLKOpening     "building", "ready", "playing", "over" (written here)
	  TLKOpeningGo   true: the loading screen has gone, play; false: it waited too long, do not (written there)

	Place: client (boots in both places; does something only where the server hands over a stage: the Kingdom Hub).
	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.OpeningController
]]

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local Stage = require(ReplicatedStorage.Shared.Opening.Stage)
local OpeningUI = require(script.Parent.Parent.UI.OpeningUI)
local ViewController = require(script.Parent.ViewController)

local OpeningController = {}

OpeningController.Name = "OpeningController"

local log = Logger.new("OpeningController")
local player = Players.LocalPlayer

local STEP = "TLK_OpeningFilm"
local SINK = "TLK_OpeningKeys"
local ARRIVE_SECONDS = 60 -- the longest the stage may take to come over the network
local KEEP = { OpeningUI = true, TLK_TitleScreen = true, MouseFree = true }

--==========================================================================
-- PUT AWAY AND GIVE BACK
--==========================================================================
local function putAway(): () -> ()
	local hidden: { ScreenGui } = {}
	local running = true
	local gui = player:WaitForChild("PlayerGui")
	-- (looked at again and again: the play screen is still being built while the film is made ready)
	task.spawn(function()
		while running do
			for _, screen in gui:GetChildren() do
				if screen:IsA("ScreenGui") and screen.Enabled and not KEEP[screen.Name] then
					screen.Enabled = false
					table.insert(hidden, screen)
				end
			end
			task.wait(0.15)
		end
	end)

	-- Roblox's own (it refuses while its screens are still starting: asked until it says yes)
	local core: { [Enum.CoreGuiType]: boolean } = {}
	task.spawn(function()
		for _ = 1, 40 do
			local ok = pcall(function()
				for _, kind in { Enum.CoreGuiType.Chat, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health } do
					if core[kind] == nil then
						core[kind] = StarterGui:GetCoreGuiEnabled(kind)
					end
					if running then
						StarterGui:SetCoreGuiEnabled(kind, false)
					end
				end
			end)
			if ok or not running then
				break
			end
			task.wait(0.25)
		end
	end)

	local prompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	local icon = UserInputService.MouseIconEnabled
	UserInputService.MouseIconEnabled = false

	-- the keys: none of them does anything until the end
	local keys: { any } = { Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.UserInputType.MouseButton3, Enum.UserInputType.MouseWheel }
	for _, key in Enum.KeyCode:GetEnumItems() do
		if key.Value ~= 0 and key ~= Enum.KeyCode.Escape then
			table.insert(keys, key)
		end
	end
	ContextActionService:BindActionAtPriority(SINK, function()
		return Enum.ContextActionResult.Sink
	end, false, 9000, table.unpack(keys))
	local controls: any = nil
	task.spawn(function()
		local ok, got = pcall(function()
			local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
			return (require(module) :: any):GetControls()
		end)
		if ok and got and running then
			controls = got
			controls:Disable()
		end
	end)

	return function()
		running = false
		for _, screen in hidden do
			if screen.Parent then
				screen.Enabled = true
			end
		end
		pcall(function()
			for kind, on in core do
				StarterGui:SetCoreGuiEnabled(kind, on)
			end
		end)
		ProximityPromptService.Enabled = prompts
		UserInputService.MouseIconEnabled = icon
		ContextActionService:UnbindAction(SINK)
		if controls then
			controls:Enable()
		end
	end
end

--==========================================================================
-- WHAT IS HEARD
--==========================================================================
type Heard = { play: (t: number) -> (), sounds: { Sound }, boot: () -> (), destroy: () -> () }

local function hear(cfg: any): Heard
	local folder = Instance.new("Folder")
	folder.Name = "TLK_OpeningSounds"
	folder.Parent = SoundService
	-- the player's own volume (Settings) turns this group with the rest (AudioController)
	local group = SoundService:FindFirstChild("TLK_Effects")
	local all: { Sound } = {}
	local function sound(id: string, volume: number, speed: number?): Sound
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = volume
		s.PlaybackSpeed = speed or 1
		if group and group:IsA("SoundGroup") then
			s.SoundGroup = group
		end
		s.Parent = folder
		table.insert(all, s)
		return s
	end

	type Cue = { s: Sound, at: number, from: number, till: number, keys: { { number } }?, begun: boolean, over: boolean }
	local cues: { Cue } = {}
	for _, m in cfg.Music do
		table.insert(cues, { s = sound(m.id, 0), at = m.at, from = m.from, till = m.keys[#m.keys][1], keys = m.keys, begun = false, over = false })
	end
	for _, h in cfg.Hits do
		table.insert(cues, { s = sound(h.id, h.volume, h.speed), at = h.at, from = h.from, till = h.at + h.cut, begun = false, over = false })
	end
	for _, l in cfg.Voice.Lines do
		table.insert(cues, { s = sound(l.id, cfg.Voice.Volume), at = l.at, from = 0, till = l.at + l.seconds + 1.5, begun = false, over = false })
	end
	local boots: { Sound } = {}
	for i = 1, 12 do
		table.insert(boots, sound(cfg.Boots[(i - 1) % #cfg.Boots + 1], cfg.BootsVolume))
	end
	local nextBoot, lastBoot = 1, 0
	local duck = 1
	local before = 0

	return {
		sounds = all,
		play = function(t: number)
			-- the music steps back while someone speaks
			local speaks = false
			for _, l in cfg.Voice.Lines do
				speaks = speaks or (t > l.at - 0.2 and t < l.at + l.seconds)
			end
			local goal = if speaks then cfg.Voice.Duck else 1
			duck += (goal - duck) * math.min(1, (t - before) * 5)
			before = t
			for _, c in cues do
				if not c.begun and t >= c.at then
					c.begun = true
					c.s.TimePosition = c.from
					c.s:Play()
				end
				if c.begun and not c.over then
					if c.keys then
						c.s.Volume = Stage.keyed(c.keys, t) * duck
					end
					if t >= c.till then
						c.over = true
						c.s:Stop()
					end
				end
			end
		end,
		boot = function()
			local now = os.clock()
			if now - lastBoot < 0.055 then
				return
			end
			lastBoot = now
			local s = boots[nextBoot]
			nextBoot = nextBoot % #boots + 1
			s.PlaybackSpeed = 0.82 + math.random() * 0.22
			s.Volume = cfg.BootsVolume * (0.6 + math.random() * 0.4)
			s.TimePosition = 0
			s:Play()
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

--==========================================================================
-- MADE READY
--==========================================================================

-- Every file the stage uses, each once, fetched before the film begins.
local function fetch(roots: { Instance }, sounds: { Sound })
	local seen: { [string]: boolean } = {}
	local want: { Instance } = {}
	local function take(thing: Instance, key: string)
		if key ~= "" and not seen[key] then
			seen[key] = true
			table.insert(want, thing)
		end
	end
	for _, root in roots do
		for i, d in root:GetDescendants() do
			if d:IsA("MeshPart") then
				take(d, d.MeshId .. "|" .. d.TextureID)
			elseif d:IsA("SurfaceAppearance") then
				-- (a game script may not read which pictures these are: once for each mesh and name)
				local on = d.Parent
				take(d, "look " .. (if on and on:IsA("MeshPart") then on.MeshId .. "|" .. on.Name else d.Name))
			elseif d:IsA("SpecialMesh") then
				take(d, d.MeshId .. "|" .. d.TextureId)
			elseif d:IsA("Decal") or d:IsA("Beam") or d:IsA("ParticleEmitter") then
				take(d, (d :: any).Texture)
			elseif d:IsA("Shirt") then
				take(d, d.ShirtTemplate)
			elseif d:IsA("Pants") then
				take(d, d.PantsTemplate)
			end
			if i % 3000 == 0 then
				task.wait()
			end
		end
	end
	for _, s in sounds do
		take(s, s.SoundId)
	end
	local nextOne, running, last = 1, 0, os.clock()
	for _ = 1, 6 do
		running += 1
		task.spawn(function()
			while nextOne <= #want do
				local first = nextOne
				nextOne += 16
				pcall(function()
					ContentProvider:PreloadAsync(table.move(want, first, math.min(first + 15, #want), 1, {}))
				end)
				last = os.clock()
			end
			running -= 1
		end)
	end
	while running > 0 and os.clock() - last < 20 do
		task.wait(0.05)
	end
end

local function bodyReady()
	local waited = 0
	while waited < 15 do
		local character = player.Character
		if character and character:FindFirstChild("HumanoidRootPart") and player:HasAppearanceLoaded() then
			return
		end
		waited += task.wait(0.1)
	end
end

local function arrive(): Instance?
	local gui = player:WaitForChild("PlayerGui")
	local holder = gui:WaitForChild("OpeningSet", ARRIVE_SECONDS)
	local set = holder and holder:WaitForChild("Opening", ARRIVE_SECONDS)
	if not set then
		return nil
	end
	local count = set:GetAttribute("Count")
	local waited = 0
	while typeof(count) == "number" and #set:GetDescendants() < count and waited < ARRIVE_SECONDS do
		waited += task.wait(0.1)
	end
	return if typeof(count) ~= "number" or #set:GetDescendants() >= count then set else nil
end

--==========================================================================
-- THE LAST PICTURE: THE LOBBY ITSELF
--==========================================================================
local function homeward(cfg: any): (t: number) -> ()
	local Home = cfg.Home
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	if root and root:IsA("BasePart") then
		root.CFrame = CFrame.lookAlong(root.Position, Home.face)
	end
	local eyes = if head and head:IsA("BasePart") then head.Position else Vector3.new(-2, 6.4, 46)
	local way = { Home.way[1], Home.way[2], Home.way[3], eyes + Home.behind }
	local far, near = Home.aim[1], eyes + Home.aim[2]
	-- your own body, whole: Roblox hides it from the eyes of a first person, and does not look again while a scene has
	-- the camera
	local own: { any } = {}
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(own, d)
			end
		end
	end
	return function(t: number)
		local x = math.clamp((t - Home.at) / (Home.to - Home.at), 0, 1)
		-- it is already under way when the picture opens, and comes softly to rest behind the player
		local k = 1 - (1 - x) ^ 2.1
		local u = 1 - k
		local eye = way[1] * u ^ 3 + way[2] * (3 * u * u * k) + way[3] * (3 * u * k * k) + way[4] * k ^ 3
		local aim = far:Lerp(near, k * k * (3 - 2 * k))
		local hand = CFrame.Angles(math.rad(0.18 * math.noise(t * 0.8, 1.3)), math.rad(0.2 * math.noise(t * 0.7, 7.1)), math.rad(0.15 * math.noise(t * 0.5, 4.7)))
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(eye, aim) * hand
		camera.FieldOfView = Home.fov[1] + (Home.fov[2] - Home.fov[1]) * k
		for _, d in own do
			if d.LocalTransparencyModifier ~= 0 then
				d.LocalTransparencyModifier = 0
			end
		end
	end
end

--==========================================================================
-- THE FILM
--==========================================================================
local function state(name: string)
	ReplicatedFirst:SetAttribute("TLKOpening", name)
end

-- True when it was seen to its end.
local function film(cfg: any, clean: { () -> () }): boolean
	local ui = OpeningUI.create(cfg)
	table.insert(clean, ui.destroy)
	table.insert(clean, putAway())
	ViewController.sceneBegan()

	local set = arrive()
	if not set then
		log:warn("the stage did not arrive")
		return false
	end
	bodyReady()
	local few = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local stage = Stage.new(set, cfg, few)
	table.insert(clean, stage.destroy)
	local heard = hear(cfg)
	table.insert(clean, heard.destroy)
	stage.sound(heard.boot)
	fetch(stage.assets(), heard.sounds)

	-- each picture once, behind the loading screen: what is drawn for the first time costs a hitch
	local muted = cfg.BootsVolume
	stage.sound(function() end)
	for _, shot in cfg.Shots do
		for _, share in { 0.04, 0.9 } do
			stage.seek(shot.at + (shot.to - shot.at) * share)
			for _ = 1, 5 do
				RunService.RenderStepped:Wait()
			end
			-- (the skins of the dead are fetched only when they are drawn: they are looked at a little longer)
			task.wait(if table.find(shot.who or {}, "dead") then 1.2 else 0.12)
		end
	end
	stage.seek(cfg.Shots[1].at)
	if muted > 0 then
		stage.sound(heard.boot)
	end

	-- the loading screen goes, and two seconds after that it begins
	state("ready")
	while ReplicatedFirst:GetAttribute("TLKOpeningGo") == nil do
		ReplicatedFirst:GetAttributeChangedSignal("TLKOpeningGo"):Wait()
	end
	if ReplicatedFirst:GetAttribute("TLKOpeningGo") ~= true then
		return false
	end
	state("playing")
	task.wait(cfg.AfterLoading)

	local last = cfg.Shots[#cfg.Shots].to
	local t = 0
	local home: ((number) -> ())? = nil
	local trouble: string? = nil
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function(dt)
		if trouble or t >= cfg.Seconds then
			return
		end
		dt = math.min(dt, 0.1)
		t += dt
		local ok, err = pcall(function()
			if t < last then
				stage.update(t, dt)
			else
				if not home then
					stage.restore()
					home = homeward(cfg)
				end
				(home :: any)(t)
			end
			ui.draw(t)
			heard.play(t)
		end)
		if not ok then
			trouble = tostring(err)
		end
	end)
	table.insert(clean, function()
		RunService:UnbindFromRenderStep(STEP)
	end)
	local began = os.clock()
	while t < cfg.Seconds and not trouble and os.clock() - began < cfg.GiveUp do
		task.wait()
	end
	if trouble then
		log:warn("the film broke off: " .. trouble)
	end
	return trouble == nil
end

local function run()
	state("building")
	local cfg = Config.get("Opening")
	local clean: { () -> () } = {}
	local ok, whole = xpcall(film, function(err)
		return debug.traceback(tostring(err))
	end, cfg, clean)
	if not ok then
		log:warn("the film broke off: " .. tostring(whole))
	end
	-- the last thing made is the first taken away; the black screen itself goes when the eyes have closed over it
	for i = #clean, 2, -1 do
		local fine, err = pcall(clean[i])
		if not fine then
			log:warn("taking the stage away: " .. tostring(err))
		end
	end
	local camera = Workspace.CurrentCamera
	local character = player.Character
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = character and character:FindFirstChildOfClass("Humanoid") or camera.CameraSubject
	ViewController.sceneEnded(true)
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
	if clean[1] then
		clean[1]()
	end
	state("over")
	Net.getEvent("OpeningOver"):FireServer(ok and whole == true)
end

function OpeningController.Init() end

function OpeningController.Start()
	local begun = false
	local function look()
		if not begun and player:GetAttribute("TLK_Opening") == "play" then
			begun = true
			task.spawn(run)
		end
	end
	player:GetAttributeChangedSignal("TLK_Opening"):Connect(look)
	look()
end

return OpeningController
