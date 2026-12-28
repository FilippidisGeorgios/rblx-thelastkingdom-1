--!strict
--[[
	AlbumStandService
	The album on its lectern in the lobby (docs/systems/Album.md): whoever opens it is shown THEIR OWN, out of their profile.
	A chapter whose three pictures are found can be watched: then the player is lent the stage of the scenes
	(ServerStorage.Assets.Album, tools/LoadAlbum), and it is taken back when they close the book. What the scenes are is
	configs/AlbumFilm; they are played on the player's own machine (Client/UI/AlbumFilm). Nobody else sees anything but
	somebody standing over a book.

	The lectern is the Model tagged TLK_AlbumStand (tools/BuildAlbumStand). With `configs/Testing.WholeAlbum` a tester's book
	is full, so that every scene can be looked at; nothing of that is written down.

	Place: Kingdom Hub only. Location: ServerScriptService.Server.Hub.AlbumStandService
]]

local CollectionService = game:GetService("CollectionService")
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Server = script.Parent.Parent
local Album = require(Server.Domain.Album)
local DataService = require(Server.Services.DataService)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local Net = require(ReplicatedStorage.Shared.Net)

local AlbumStandService = {}

AlbumStandService.Name = "AlbumStandService"

local TAG = "TLK_AlbumStand"
local REACH = 24 -- studs from the lectern: further away nothing is opened or lent
local log = Logger.new("AlbumStandService")

local cfg: any = nil
local event: RemoteEvent
local stage: Instance? = nil
local count = 0
local testers: { [Player]: boolean } = {}
local lent: { [Player]: boolean } = {}

local function owns(player: Player): boolean
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, group = pcall(GroupService.GetGroupInfoAsync, GroupService, game.CreatorId)
	return ok and group.Owner ~= nil and group.Owner.Id == player.UserId
end

-- The profile the book is read from: a tester's is a full one of its own, never saved.
local function profileOf(player: Player): { [string]: any }?
	local profile = DataService.get(player) :: any
	if profile and testers[player] then
		local all = Album.new()
		for _, id in Album.order(cfg) do
			all.found[id] = 1
		end
		return { album = all }
	end
	return profile
end

local function near(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return false
	end
	for _, stand in CollectionService:GetTagged(TAG) do
		if stand:IsA("Model") and (stand:GetPivot().Position - root.Position).Magnitude < REACH then
			return true
		end
	end
	return false
end

local function takeBack(player: Player)
	lent[player] = nil
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local set = gui and gui:FindFirstChild("AlbumSet")
	if set then
		set:Destroy()
	end
end

local function lend(player: Player)
	local source = stage
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not source or not gui or lent[player] then
		return
	end
	lent[player] = true
	local holder = Instance.new("ScreenGui")
	holder.Name = "AlbumSet"
	holder.Enabled = false
	holder.ResetOnSpawn = false
	local set = source:Clone()
	set:SetAttribute("Count", count)
	set.Parent = holder
	holder.Parent = gui
end

local function open(player: Player)
	local profile = profileOf(player)
	if profile then
		event:FireClient(player, { kind = "open", view = Album.view(profile, cfg) })
	end
end

local function furnish(stand: Instance)
	if not stand:IsA("Model") or stand:FindFirstChild("Mark") then
		return
	end
	-- alone on an unseen part: the client carries the mark before the eyes (Controllers/PromptController)
	local mark = Instance.new("Part")
	mark.Name = "Mark"
	mark.Size = Vector3.new(0.5, 0.5, 0.5)
	mark.Transparency = 1
	mark.Anchored, mark.CanCollide, mark.CanQuery, mark.CanTouch = true, false, false, false
	mark.CFrame = stand:GetPivot() * CFrame.new(0, 3.7, 0)
	mark.Parent = stand
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = "Open the album"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 9
	prompt.Triggered:Connect(open)
	prompt.Parent = mark
end

local function onPlayer(player: Player)
	local testing = Config.get("Testing")
	if testing.On and testing.WholeAlbum and (testing.WholeAlbumForAll or RunService:IsStudio() or owns(player)) and player.Parent then
		testers[player] = true
	end
end

function AlbumStandService.Init()
	cfg = Config.get("Album")
	local assets = ServerStorage:FindFirstChild("Assets")
	stage = assets and assets:FindFirstChild("Album")
	if stage then
		count = #(stage :: Instance):GetDescendants()
	else
		log:warn("ServerStorage.Assets.Album is missing (tools/LoadAlbum): the pictures cannot come alive")
	end
end

function AlbumStandService.Start()
	event = Net.getEvent("AlbumEvent")
	CollectionService:GetInstanceAddedSignal(TAG):Connect(furnish)
	for _, stand in CollectionService:GetTagged(TAG) do
		furnish(stand)
	end
	Net.getEvent("RequestAlbum").OnServerEvent:Connect(function(player: Player, ask: unknown)
		if typeof(ask) ~= "table" then
			return
		end
		local a = ask :: any
		local profile = profileOf(player)
		if not profile then
			return
		end
		if a.action == "close" then
			takeBack(player)
		elseif typeof(a.id) == "string" and #a.id < 24 and Album.mayWatch(profile, cfg, a.id) then
			if a.action == "watch" and near(player) then
				lend(player)
			elseif a.action == "over" and lent[player] then
				Album.watched(profile, a.id, os.time())
			end
		end
	end)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		testers[player] = nil
		lent[player] = nil
	end)
end

return AlbumStandService
