--!strict
--[[
	MendService
	A player's life comes back by itself, slowly, when nobody is fighting (2026-12-30; the rule is Domain/Mending, the figures
	configs/Combat.Mend). Nobody has to look for a fire any more; a camp's fire is only quicker (World/CampService).

	WHAT IS A FIGHT. A blow that the combat core counted, with the player on either side of it: one he gave, one he took, one
	his shield took for him (the shield lets a little through, so it is counted as well). Anything that hurts him over and over
	(a fire, the cold) is one blow after another, so nothing mends in it. Being hunted is not a fight: whoever gets away gets
	their breath back.

	The mode is the run's own (`RunMode` on the workspace: World/RunDifficultyService).

	Place: Forgotten Lands ONLY (Server/World). Phase: Combat.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Server = script.Parent.Parent
local Mending = require(Server.Domain.Mending)
local GameService = require(Server.Services.GameService)
local CombatService = require(script.Parent.CombatService)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local MendService = {}

MendService.Name = "MendService"

local log = Logger.new("MendService")

local TICK = 0.25

-- by the player's combat entity, so a new body begins its own four seconds
local states: { [string]: Mending.State } = {}

local function idOf(player: Player): string
	return Constants.CombatId.PlayerPrefix .. player.UserId
end

function MendService.Init() end

function MendService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end
	local rules = Config.get("Combat").Mend

	CombatService.DamageDealt:connect(function(result: any)
		local now = os.clock()
		for _, id in { result.targetId, result.sourceId } do
			local state = states[id]
			if state then
				Mending.fight(state, now)
			end
		end
	end)
	local function begin(player: Player)
		player.CharacterAdded:Connect(function()
			states[idOf(player)] = Mending.new(os.clock())
		end)
		states[idOf(player)] = Mending.new(os.clock())
	end
	Players.PlayerAdded:Connect(begin)
	for _, player in Players:GetPlayers() do
		begin(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		states[idOf(player)] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(TICK)
			local now = os.clock()
			local mode = Workspace:GetAttribute("RunMode")
			for id, state in states do
				local entity = CombatService.getEntity(id)
				if entity and entity:isAlive() then
					local share = Mending.due(state, now, rules, if typeof(mode) == "string" then mode else nil)
					if share > 0 and entity.health.current < entity.health.max then
						entity.health:heal(entity.health.max * share)
					end
				end
			end
		end
	end)
	log:info("ready")
end

return MendService
