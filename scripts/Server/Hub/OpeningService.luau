--!strict
--[[
	OpeningService
	The server's part of the opening film (docs/systems/Opening.md): decides who sees it, hands them its stage, and writes
	down that they saw it. The film itself is played on the player's own machine (Client/Controllers/OpeningController);
	nobody else in the lobby notices anything but a person standing still.

	  ReplicatedStorage attribute TLK_HasOpening   this place has the film: the loading screen waits for the next line
	  player attribute TLK_Opening                 "play" or "none", as soon as the profile is there; "done" when it is over
	  PlayerGui.OpeningSet                         the stage (ServerStorage.Assets.Opening): what lies in a player's own
	                                               PlayerGui is sent to that player and to nobody else

	IN STUDIO nobody is new or old: the film plays only while the Workspace attribute `PlayOpening` is ticked, and the
	profile is left alone.

	Place: Kingdom Hub only (the place everyone joins first).
	Location: ServerScriptService.Server.Hub.OpeningService
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Server = script.Parent.Parent
local DataService = require(Server.Services.DataService)
local Opening = require(Server.Domain.Opening)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local OpeningService = {}

OpeningService.Name = "OpeningService"

local log = Logger.new("OpeningService")

local PROFILE_SECONDS = 40 -- the longest to wait for a profile; without one the player goes straight in
local KEEP_SECONDS = 420 -- a stage nobody gave back is taken away after this

local cfg: any = nil
local stage: Instance? = nil
local playing: { [Player]: boolean } = {}

local function takeBack(player: Player)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local set = gui and gui:FindFirstChild("OpeningSet")
	if set then
		set:Destroy()
	end
end

local function handOver(player: Player)
	local source = stage
	if not source then
		return
	end
	local gui = player:WaitForChild("PlayerGui", 20)
	if not gui then
		return
	end
	local holder = Instance.new("ScreenGui")
	holder.Name = "OpeningSet"
	holder.Enabled = false
	holder.ResetOnSpawn = false
	source:Clone().Parent = holder
	holder.Parent = gui
end

local function wanted(player: Player): boolean
	if RunService:IsStudio() then
		return Workspace:GetAttribute("PlayOpening") == true
	end
	local waited = 0
	while player.Parent and not DataService.get(player) and waited < PROFILE_SECONDS do
		waited += task.wait(0.2)
	end
	local profile = DataService.get(player)
	return profile ~= nil and Opening.shouldPlay(profile.opening, cfg.Tries, cfg.Version)
end

local function serve(player: Player)
	if not (cfg.Enabled and stage and wanted(player)) then
		player:SetAttribute("TLK_Opening", "none")
		return
	end
	if not player.Parent then
		return
	end
	playing[player] = true
	player:SetAttribute("TLK_Opening", "play")
	if not RunService:IsStudio() then
		Opening.begin(DataService.get(player).opening, cfg.Version)
	end
	handOver(player)
	log:info(("the opening plays for %s"):format(player.Name))
	task.delay(KEEP_SECONDS, function()
		if playing[player] then
			playing[player] = nil
			takeBack(player)
		end
	end)
end

function OpeningService.Init()
	cfg = Config.get("Opening")
	local assets = ServerStorage:FindFirstChild("Assets")
	stage = assets and assets:FindFirstChild("Opening")
	if cfg.Enabled and not stage then
		log:warn("ServerStorage.Assets.Opening is missing (tools/LoadOpening): nobody sees the opening")
	end
	ReplicatedStorage:SetAttribute("TLK_HasOpening", true)
end

function OpeningService.Start()
	Net.getEvent("OpeningOver").OnServerEvent:Connect(function(player: Player, whole: unknown)
		if not playing[player] then
			return
		end
		playing[player] = nil
		player:SetAttribute("TLK_Opening", "done")
		takeBack(player)
		local profile = DataService.get(player)
		if whole == true and profile and profile.opening and not RunService:IsStudio() then
			Opening.finish(profile.opening, os.time())
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		playing[player] = nil
	end)
	Players.PlayerAdded:Connect(serve)
	for _, player in Players:GetPlayers() do
		task.spawn(serve, player)
	end
end

return OpeningService
