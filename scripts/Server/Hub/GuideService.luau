--!strict
--[[
	GuideService
	Knows who has never been in the castle. For them alone the lobby draws small black arrows on the ground, from where
	they stand to the ramp of the train (Client/Controllers/GuideController); whoever has ridden once knows the way.

	  player attribute NewToTheRoad   true while this player has never been in a run

	A run counts once a minute of it has been lived (Server/World/RunStatsService writes `stats.runsStarted`); older
	profiles are known by what a run left in them. In Studio every profile is new, so the arrows are always there.

	Asked for by the developer, 2026-12-28: "so that new players understand what they have to do; play one map and you
	remember it for good".

	Place: Kingdom Hub only.
	Location: ServerScriptService.Server.Hub.GuideService
]]

local Players = game:GetService("Players")

local Server = script.Parent.Parent
local DataService = require(Server.Services.DataService)
local PlayerStats = require(Server.Domain.PlayerStats)

local GuideService = {}

GuideService.Name = "GuideService"

local PROFILE_SECONDS = 40 -- the longest to wait for a profile; without one nothing is drawn

local function watch(player: Player)
	local waited = 0
	while player.Parent and not DataService.get(player) and waited < PROFILE_SECONDS do
		waited += task.wait(0.25)
	end
	local profile = DataService.get(player)
	if profile and player.Parent then
		player:SetAttribute("NewToTheRoad", if PlayerStats.neverRode(profile) then true else nil)
	end
end

function GuideService.Init() end

function GuideService.Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return GuideService
