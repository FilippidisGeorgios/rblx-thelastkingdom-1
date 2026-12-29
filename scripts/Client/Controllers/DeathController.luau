--!strict
--[[
	DeathController
	What happens on your screen when somebody falls. The server decides everything (World/DeathService: who is down, who
	gets up, when the run is lost) and tells it here, over DeathEvent:

	    downed       you are down: the screen of UI/DeathUi, with your gold and what getting up costs
	    party        who is in the run and how they stand (the list on the left; the skull over a fallen friend)
	    waiting      you wait for a friend: the picture follows one who still stands
	    lifting      a friend is lifting you (no name: they stepped away)
	    lift         you are lifting a friend
	    reviveDenied no gold, or too soon
	    revived      you are on your feet, looking along `look`
	    leftRun      you leave: the card of the run follows (EndingEvent)
	    wiped        nobody is left: the card follows

	The rest of the screen (the bars, the weapons, the pack) is put away while you lie there. Keys 1, 2, 3 are the
	buttons, top to bottom.

	Place: client (boots in both places; only the World server ever sends to it).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DeathUi = require(Client.UI.DeathUi)
local ViewController = require(script.Parent.ViewController)

local DeathController = {}

DeathController.Name = "DeathController"

local screen: DeathUi.Screen? = nil
local friends: DeathUi.Friends? = nil
local rows: { DeathUi.Row } = {}
local down = false
local waiting = false
local putAway: { ScreenGui } = {}

-- our own screens, and what must stay: the unseen button that frees the mouse, the settings, the card of the end
local STAYS = { DeathUi = true, EndingUi = true, MouseFree = true, SettingsUI = true, FallenFriends = true, TLK_TitleScreen = true }

local function hideRest()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and not STAYS[gui.Name] then
			gui.Enabled = false
			table.insert(putAway, gui)
		end
	end
end

local function showRest()
	for _, gui in putAway do
		if gui.Parent then
			gui.Enabled = true
		end
	end
	table.clear(putAway)
end

local function placeName(): string?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("AreaHud")
	local name = hud and hud:GetAttribute("Area")
	return if typeof(name) == "string" and name ~= "" then name else nil
end

local function close()
	local s = screen
	screen = nil
	down, waiting = false, false
	if s then
		s.close()
	end
	showRest()
end

-- While you wait the picture is with a friend who stands; when that one falls too, with the next.
local function follow()
	if not (down and waiting) then
		return
	end
	local me = Players.LocalPlayer
	for _, row in rows do
		if row.userId ~= me.UserId and row.status == "Alive" then
			local friend = Players:GetPlayerByUserId(row.userId)
			if friend then
				ViewController.watch(friend)
				if screen then
					screen.waiting(row.name)
				end
				return
			end
		end
	end
	ViewController.watch(nil)
	if screen then
		screen.waiting(nil)
	end
end

local function choose(choice: string)
	Net.getEvent("RequestDeathChoice"):FireServer(choice)
end

local handlers: { [string]: (payload: any) -> () } = {
	downed = function(payload)
		close()
		down = true
		hideRest()
		local made = DeathUi.open({
			gold = tonumber(payload.gold) or 0,
			cost = tonumber(payload.reviveCost) or 0,
			canAfford = payload.canAfford == true,
			canWait = payload.canWait == true,
			seconds = tonumber(payload.spectateSeconds) or 60,
		}, placeName(), choose)
		screen = made
		made.party(rows)
	end,
	party = function(payload)
		if typeof(payload.rows) ~= "table" then
			return
		end
		rows = payload.rows
		if screen then
			screen.party(rows)
		end
		if friends then
			friends.update(rows, not down)
		end
		follow()
	end,
	waiting = function()
		waiting = true
		follow()
	end,
	lifting = function(payload)
		if screen then
			screen.lifting(if typeof(payload.name) == "string" then payload.name else nil, tonumber(payload.seconds))
		end
	end,
	lift = function(payload)
		if friends then
			friends.lift(if typeof(payload.name) == "string" then payload.name else nil, tonumber(payload.seconds))
		end
	end,
	reviveDenied = function(payload)
		if screen then
			local wait = Config.get("Economy").Revive.CooldownSeconds
			screen.say(if payload.reason == "gold" then "You do not have the gold for it." else ("Too soon. Wait %d seconds after you last got up."):format(wait or 15))
		end
	end,
	revived = function(payload)
		close()
		ViewController.risen(if typeof(payload.look) == "Vector3" then payload.look else nil)
		if friends then
			friends.update(rows, true)
		end
	end,
	leftRun = function()
		ViewController.watch(nil)
		if screen then
			screen.black()
		end
	end,
	wiped = function()
		ViewController.watch(nil)
		if screen then
			screen.black()
		end
	end,
}

function DeathController.Init() end

function DeathController.Start()
	friends = DeathUi.friends()
	Net.getEvent("DeathEvent").OnClientEvent:Connect(function(payload)
		if typeof(payload) == "table" then
			local handler = handlers[payload.kind]
			if handler then
				handler(payload)
			end
		end
	end)

	local KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local index = KEYS[input.KeyCode]
		if index and down and screen and not processed then
			screen.press(index)
		end
	end)
end

return DeathController
