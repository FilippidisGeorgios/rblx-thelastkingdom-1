--!strict
--[[
	TeleportScreenController
	Registers the game's own loading screen with Roblox so that every teleport —
	lobby to world and back again — is covered by our art instead of the default
	grey one.

	It must be registered BEFORE any teleport happens, so it is done once at boot
	rather than at the moment of departure.

	Runs in both places: the return trip out of the Forgotten Lands deserves the
	same screen as the trip in.

	raise() (2026-12-28) puts the very same picture up at once, before Roblox shows it: when the train leaves, the
	player's screen is dark within a third of a second however slow their connection is. lower() takes it away again if the
	teleport did not happen.

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.TeleportScreenController
]]

local EngineTeleport = game:GetService("TeleportService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Client = script:FindFirstAncestor("Client")
local TeleportScreen = require(Client.UI.TeleportScreen)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local TeleportScreenController = {}

TeleportScreenController.Name = "TeleportScreenController"

local log = Logger.new("TeleportScreenController")

local RAISE_SECONDS = 0.32

local registered: ScreenGui? = nil
local curtain: ScreenGui? = nil

-- The picture of the road, now: black closes, and out of the black comes the same screen Roblox will show.
function TeleportScreenController.raise()
	if curtain then
		return
	end
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local mine = Instance.new("ScreenGui")
	mine.Name = "DepartureCurtain"
	mine.IgnoreGuiInset = true
	mine.ResetOnSpawn = false
	mine.DisplayOrder = 1001
	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new()
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.Active = true -- nothing behind it can be pressed
	black.Parent = mine
	mine.Parent = playerGui
	curtain = mine
	TweenService:Create(black, TweenInfo.new(RAISE_SECONDS, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
	task.delay(RAISE_SECONDS + 0.05, function()
		if curtain ~= mine then
			return
		end
		local picture = registered and registered:Clone()
		if picture then
			picture.Name = "Picture"
			picture.DisplayOrder = 1000
			picture.Parent = playerGui
			mine.Destroying:Once(function()
				picture:Destroy()
			end)
			TweenService:Create(black, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
		end
	end)
end

function TeleportScreenController.lower()
	local mine = curtain
	curtain = nil
	if mine then
		mine:Destroy()
	end
end

function TeleportScreenController.Init() end

function TeleportScreenController.Start()
	local hub = Config.get("Hub")
	local copy = if game.PlaceId == Constants.PlaceIds.ForgottenLands then hub.Teleport.Back else hub.Teleport.There

	local gui = TeleportScreen.build({
		Developer = hub.Brand.Developer,
		Line = copy.Line,
		Footer = copy.Footer,
	})

	local ok, err = pcall(function()
		EngineTeleport:SetTeleportGui(gui)
	end)
	registered = gui
	if ok then
		log:info("ready")
	else
		log:warn("could not register the teleport screen: " .. tostring(err))
	end
end

return TeleportScreenController
