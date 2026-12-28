--!strict
--[[
	AlbumController
	The player's own story in old pictures, on their own screen (docs/systems/Album.md; content in configs/Album).

	IN THE CASTLE the server says where this player's pictures of this run lie, and tells nobody else ("places"). Each is
	drawn here: a brown print on its little stand, a candle by it, and the lute of the lullaby, very quiet, for whoever is
	near. A friend beside you sees none of it, and has their own elsewhere. Taking one asks the server; when it says yes
	("found") the print is gone from its place and lies on the screen with its one line.

	IN THE LOBBY the server opens the book ("open": UI/AlbumUi), and when a chapter is whole and its green button is pressed,
	hands over the stage ("watch") and the pictures come alive (UI/AlbumFilm).

	Place: client (boots in both places; does something only where the server sends).
	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.AlbumController
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local UI = script.Parent.Parent.UI
local AlbumFilm = require(UI.AlbumFilm)
local AlbumUi = require(UI.AlbumUi)
local DocumentController = require(script.Parent.DocumentController)
local ViewController = require(script.Parent.ViewController)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local Net = require(ReplicatedStorage.Shared.Net)

local AlbumController = {}

AlbumController.Name = "AlbumController"

local log = Logger.new("AlbumController")
local player = Players.LocalPlayer
local ARRIVE_SECONDS = 60 -- the longest the stage may take to come over the network
local LEAVE = 16 -- studs: who walks this far from the book has closed it

local request: RemoteEvent

--==========================================================================
-- IN THE CASTLE
--==========================================================================
local lying: { [number]: Model } = {}

local function lay(place: number, at: CFrame, image: string)
	local kit = ReplicatedStorage:FindFirstChild("AlbumKit")
	local source = kit and kit:FindFirstChild("Picture")
	if not source or lying[place] then
		return
	end
	local model = source:Clone() :: Model
	model.Name = "TLK_AlbumPicture" .. place
	model:PivotTo(at)
	for _, d in model:GetDescendants() do
		if d:IsA("Decal") and d.Name == "Print" then
			d.Texture = image
		end
	end
	local cfg = Config.get("Album")
	local heart = Instance.new("Part") -- the unseen mark of "press E" (alone on its part: Controllers/PromptController)
	heart.Name = "Mark"
	heart.Size = Vector3.new(0.4, 0.4, 0.4)
	heart.Transparency = 1
	heart.Anchored, heart.CanCollide, heart.CanQuery, heart.CanTouch = true, false, false, false
	heart.CFrame = at * CFrame.new(0, 0.6, 0)
	heart.Parent = model
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = "Take the picture"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 8
	prompt.Triggered:Connect(function()
		request:FireServer({ action = "take", place = place })
	end)
	prompt.Parent = heart
	-- the lute
	local voice = Instance.new("Part")
	voice.Name = "Lute"
	voice.Size = Vector3.new(0.2, 0.2, 0.2)
	voice.Transparency = 1
	voice.Anchored, voice.CanCollide, voice.CanQuery, voice.CanTouch = true, false, false, false
	voice.CFrame = at
	voice.Parent = model
	local lute = Instance.new("Sound")
	lute.SoundId = cfg.Song.id
	lute.Volume = cfg.Song.Volume
	lute.Looped = true
	lute.RollOffMode = Enum.RollOffMode.InverseTapered
	lute.RollOffMinDistance = 5
	lute.RollOffMaxDistance = cfg.Song.Far
	local group = SoundService:FindFirstChild("TLK_Effects")
	if group and group:IsA("SoundGroup") then
		lute.SoundGroup = group
	end
	lute.Parent = voice
	model.Parent = Workspace
	lute.TimePosition = cfg.Song.From
	lute:Play()
	lying[place] = model
end

local function onPlaces(payload: any)
	local want: { [number]: any } = {}
	for _, p in payload.places do
		want[p.place] = p
	end
	for place, model in lying do
		local p = want[place]
		-- (a new run deals new places under the same numbers)
		if not p or (model:GetPivot().Position - p.at.Position).Magnitude > 0.5 then
			model:Destroy()
			lying[place] = nil
		else
			for _, d in model:GetDescendants() do
				if d:IsA("Decal") and d.Name == "Print" then
					d.Texture = payload.image
				end
			end
		end
	end
	for place, p in want do
		lay(place, p.at, payload.image)
	end
end

local function onFound(payload: any)
	local model = lying[payload.place]
	if model then
		lying[payload.place] = nil
		model:Destroy()
	end
	local p = payload.picture
	local lines = { p.line }
	if p.whole then
		table.insert(lines, "- Your album is whole. The story waits in the lobby.")
	elseif p.chapter then
		table.insert(lines, ("- “%s” is whole. Watch it in the lobby."):format(p.chapter))
	end
	DocumentController.open({
		title = p.name,
		picture = p.image,
		pictureAspect = Config.get("Album").Aspect,
		lines = lines,
		sign = ("%d of %d"):format(p.number, p.total),
		keep = true,
	})
end

--==========================================================================
-- IN THE LOBBY
--==========================================================================
local book: AlbumUi.Handle? = nil
local view: AlbumUi.View? = nil
local playing = false
local closedAt = -10 -- (the same E that closes the book is heard by the lectern too: it must not open it again)

-- the stage: what lies in a player's own PlayerGui is sent to that player and to nobody else
local function arrive(): Instance?
	local gui = player:WaitForChild("PlayerGui")
	local holder = gui:WaitForChild("AlbumSet", ARRIVE_SECONDS)
	local set = holder and holder:WaitForChild("Album", ARRIVE_SECONDS)
	if not set then
		return nil
	end
	local waited = 0
	while waited < ARRIVE_SECONDS do
		local count = set:GetAttribute("Count")
		if typeof(count) == "number" and #set:GetDescendants() >= count then
			return set
		end
		waited += task.wait(0.1)
	end
	return nil
end

local function watch(id: string)
	local v = view
	if playing or not v then
		return
	end
	local chapters: { any } = {}
	for _, c in v.chapters do
		if id == AlbumUi.ALL or c.id == id then
			table.insert(chapters, { name = c.name, pictures = c.pictures })
		end
	end
	if #chapters == 0 then
		return
	end
	playing = true
	request:FireServer({ action = "watch", id = id })
	local seen, trouble = AlbumFilm.play({
		film = Config.get("AlbumFilm"),
		chapters = chapters,
		whole = id == AlbumUi.ALL,
		kit = arrive,
		began = ViewController.sceneBegan,
		ended = function()
			ViewController.sceneEnded(false)
		end,
	})
	if trouble then
		log:warn("the scene broke off: " .. trouble)
	end
	if seen then
		request:FireServer({ action = "over", id = id })
		for _, c in v.chapters do
			if c.id == id then
				c.seen = true
			end
		end
		v.seenAll = v.seenAll or id == AlbumUi.ALL
	end
	playing = false
end

local function onOpen(payload: any)
	view = payload.view
	local have = book
	if not have then
		have = AlbumUi.create(function(id)
			task.spawn(watch, id)
		end, function()
			closedAt = os.clock()
			request:FireServer({ action = "close" })
		end)
		book = have
	end
	if playing or (have :: AlbumUi.Handle).isOpen() or os.clock() - closedAt < 0.8 then
		return
	end
	(have :: AlbumUi.Handle).open(payload.view)
	-- whoever walks away has closed it
	task.spawn(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local from = if root and root:IsA("BasePart") then root.Position else nil
		while from and (have :: AlbumUi.Handle).isOpen() do
			task.wait(0.3)
			local now = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not playing and now and now:IsA("BasePart") and (now.Position - from).Magnitude > LEAVE then
				(have :: AlbumUi.Handle).close()
			end
		end
	end)
end

function AlbumController.Init() end

function AlbumController.Start()
	request = Net.getEvent("RequestAlbum")
	Net.getEvent("AlbumEvent").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.kind == "places" then
			onPlaces(payload)
		elseif payload.kind == "found" then
			onFound(payload)
		elseif payload.kind == "open" then
			AlbumFilm.warm(Config.get("AlbumFilm"))
			onOpen(payload)
		end
	end)
	request:FireServer({ action = "ready" })
end

return AlbumController
