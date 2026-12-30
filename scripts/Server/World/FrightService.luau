--!strict
--[[
	FrightService (2026-12-30)
	What the server knows of the frights (docs/systems/Fear.md): how often each has come to each player, kept in their profile
	(Domain/FrightMemory), so that the second visit to a dark place is not like the first. The frights themselves are each player's own:
	Client/Controllers/FrightController makes them, and tells here the name of one that has come.

	  the player's attribute `Frights`   "dark=2,steps=5": what the client reads when the profile is there

	A client can tell nonsense: only names of configs/Frights are counted, a few in a second, and nothing depends on them but what
	this same player is frightened by.

	Place: Forgotten Lands ONLY (Server/World). Booted by the Loader.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local FrightMemory = require(Server.Domain.FrightMemory)
local DataService = require(Server.Services.DataService)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local FrightService = {}

FrightService.Name = "FrightService"

local GAP = 0.25 -- seconds that one word from a client costs; a few may come together
local BURST = 8

local names: { [string]: boolean } = {}
type Purse = { n: number, at: number }
local spare: { [Player]: Purse } = {}

-- May this client say one more thing now?
local function mayTell(player: Player): boolean
	local now = os.clock()
	local s: Purse = spare[player] or { n = BURST, at = now } :: Purse
	s.n = math.min(BURST, s.n + (now - s.at) / GAP)
	s.at = now
	spare[player] = s
	if s.n < 1 then
		return false
	end
	s.n -= 1
	return true
end

local function onTold(player: Player, name: any)
	if not mayTell(player) then
		return
	end
	local profile = DataService.get(player)
	if profile then
		FrightMemory.add(profile.frights, names, name)
	end
end

-- The profile loads a moment after the player comes.
local function onJoined(player: Player)
	for _ = 1, 60 do
		local profile = DataService.get(player)
		if profile then
			player:SetAttribute("Frights", FrightMemory.text(profile.frights, names))
			return
		end
		task.wait(0.25)
		if not player.Parent then
			return
		end
	end
end

function FrightService.Init()
	names = FrightMemory.names(Config.get("Frights"))
end

function FrightService.Start()
	Net.getEvent("FrightEvent").OnServerEvent:Connect(onTold)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoined, player)
	end
	Players.PlayerAdded:Connect(onJoined)
	Players.PlayerRemoving:Connect(function(player: Player)
		spare[player] = nil
	end)
end

return FrightService
