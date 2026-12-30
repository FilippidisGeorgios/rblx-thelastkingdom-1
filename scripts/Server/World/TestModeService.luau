--!strict
--[[
	TestModeService
	Who is a tester (configs/Testing), asked by the few places that treat one differently: World/RangedCombatService (the
	arrow that ends anything, the quiver that never empties) and World/DeathService (getting up where they fell).

	A tester is whoever plays in Studio, or the owner of the experience in the real game once they have written /test in the
	chat (again: off); and only while Testing.On is true. The command does nothing for anybody else: who the owner is, is
	worked out here, on the server. While it is on, a small line at the top of their own screen says so.

	/go 4 (2026-12-30) takes a tester to the camp before the fourth place (configs/Places): in Studio as well, so that a place
	can be looked at without playing all that lies before it.

	Place: Forgotten Lands ONLY (Server/World). Phase: Testing. Turn it off (Testing.On = false) before publishing.
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local TestModeService = {}

TestModeService.Name = "TestModeService"

local log = Logger.new("TestModeService")

local known: { [Player]: boolean } = {}
local owners: { [Player]: boolean } = {}
local goers: { (player: Player, place: number) -> () } = {}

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

-- `fn` is called when a tester writes /go and a number (World/JourneyService).
function TestModeService.onGo(fn: (player: Player, place: number) -> ())
	table.insert(goers, fn)
end

-- the line on the tester's own screen
local function tell(player: Player, on: boolean)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local old = gui and gui:FindFirstChild("TLK_TestMode")
	if old then
		old:Destroy()
	end
	if not gui or not on then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "TLK_TestMode"
	screen.ResetOnSpawn = false
	local line = Instance.new("TextLabel")
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0, 4)
	line.Size = UDim2.fromOffset(620, 18)
	line.BackgroundTransparency = 1
	line.Font = Enum.Font.Merriweather
	line.TextSize = 13
	line.TextColor3 = Color3.fromRGB(214, 190, 140)
	line.TextStrokeTransparency = 0.5
	line.Text = "Test: one arrow ends anything, you get up again, /go 4 takes you to the 4th place  (/test: off)"
	line.Parent = screen
	screen.Parent = gui
end

local function onPlayer(player: Player)
	if RunService:IsStudio() then
		known[player] = true
		log:warn(("TEST MODE is on for %s (configs/Testing: turn it off before publishing)"):format(player.Name))
	elseif owns(player) and player.Parent then
		owners[player] = true
		log:info(("%s may write /test"):format(player.Name))
	end
end

local function command()
	local c = Instance.new("TextChatCommand")
	c.Name = "TLK_Test"
	c.PrimaryAlias = "/test"
	c.Triggered:Connect(function(source: TextSource)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player and owners[player] then
			known[player] = not known[player]
			tell(player, known[player])
			log:warn(("TEST MODE is %s for %s"):format(if known[player] then "on" else "off", player.Name))
		end
	end)
	c.Parent = TextChatService

	local go = Instance.new("TextChatCommand")
	go.Name = "TLK_Go"
	go.PrimaryAlias = "/go"
	go.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		local place = tonumber(string.match(text, "%d+"))
		if player and place and known[player] then
			for _, fn in goers do
				task.spawn(fn, player, place)
			end
		end
	end)
	go.Parent = TextChatService
end

function TestModeService.Init() end

function TestModeService.Start()
	if not Config.get("Testing").On then
		return
	end
	command()
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		known[player] = nil
		owners[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return TestModeService
