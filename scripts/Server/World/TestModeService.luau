--!strict
--[[
	TestModeService
	Who is a tester (configs/Testing), asked by the few places that treat one differently: World/RangedCombatService (the
	arrow that ends anything, the quiver that never empties) and World/DeathService (getting up where they fell).

	A tester is whoever plays in Studio, or the owner of the experience in the real game; and only while Testing.On is
	true. A client can neither ask for it nor change it: it is worked out here, on the server.

	Place: Forgotten Lands ONLY (Server/World). Phase: Testing. Turn it off (Testing.On = false) before publishing.
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local TestModeService = {}

TestModeService.Name = "TestModeService"

local log = Logger.new("TestModeService")

local known: { [Player]: boolean } = {}

local function owns(player: Player): boolean
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, group = pcall(GroupService.GetGroupInfoAsync, GroupService, game.CreatorId)
	return ok and group.Owner ~= nil and group.Owner.Id == player.UserId
end

-- Whether `player` is testing. Never waits: until it is known, the answer is no.
function TestModeService.isTester(player: Player): boolean
	return known[player] == true
end

-- Whether `player` is testing and that switch of configs/Testing is on.
function TestModeService.has(player: Player, switch: string): boolean
	return known[player] == true and Config.get("Testing")[switch] == true
end

local function onPlayer(player: Player)
	local tester = RunService:IsStudio() or owns(player)
	if tester and player.Parent then
		known[player] = true
		log:warn(("TEST MODE is on for %s (configs/Testing: turn it off before publishing)"):format(player.Name))
	end
end

function TestModeService.Init() end

function TestModeService.Start()
	if not Config.get("Testing").On then
		return
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return TestModeService
