--!strict
--[[
	LanternController
	The player's lantern (Server/World/LanternService, docs/systems/Gear.md). It only asks: the light is the server's.

	THE BELT. With the mouse let go (L), a small line at the bottom of the screen: "Hang the lantern on your belt". It then
	hangs at the left hip and both hands are free; "Take the lantern in your hand" brings it back. (A bow needs both hands:
	taking one in hand hangs the lantern up by itself.)

	(The shutter that closed the light went on 2026-12-27 with the Huntsman who saw by light: docs/systems/Forest.md.)

	Place: client (boots in both places; active only in the Forgotten Lands).
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local IconButton = require(script.Parent.Parent.UI.IconButton)
local ViewController = require(script.Parent.ViewController)

local LanternController = {}

LanternController.Name = "LanternController"

function LanternController.Init() end

function LanternController.Start()
	if game.PlaceId ~= 0 and game.PlaceId ~= Constants.PlaceIds.ForgottenLands then
		return
	end
	local player = Players.LocalPlayer
	local belt = Net.getEvent("RequestLanternBelt")

	local function lantern(): Instance?
		local character = player.Character
		return character and character:FindFirstChild("HeldLantern")
	end

	-- THE COVER (2026-12-31): a key, or on a phone a button beside the others that is there while there is a lantern. It is asked for;
	-- the server covers it, so that everybody sees it, and so do the women of the Weeping Rows
	local cover = Net.getEvent("RequestLanternCover")
	local function toggle()
		local held = lantern()
		if held then
			cover:FireServer(held:GetAttribute("Covered") ~= true)
		end
	end
	ContextActionService:BindAction("TLK_LanternCover", function(_, state)
		if state == Enum.UserInputState.Begin and lantern() then
			toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, (Enum.KeyCode :: any)[Config.get("Catacombs").Lantern.Cover.Key], Enum.KeyCode.DPadDown)
	if UserInputService.TouchEnabled then
		local screen = Instance.new("ScreenGui")
		screen.Name = "LanternButton"
		screen.ResetOnSpawn = false
		screen.DisplayOrder = 6
		screen.Enabled = false
		screen.Parent = player:WaitForChild("PlayerGui")
		local button = IconButton.create({
			Name = "Cover",
			Parent = screen,
			Icon = "lantern",
			IconSize = 30,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -214, 1, -214),
			Size = UDim2.fromOffset(56, 56),
			OnClick = toggle,
		})
		task.spawn(function()
			while true do
				local held = lantern()
				screen.Enabled = held ~= nil
				if held then
					button.setActive(held:GetAttribute("Covered") ~= true)
				end
				task.wait(0.25)
			end
		end)
	end

	-- the belt: a line shown while the mouse is free
	ViewController.chip("lantern", function(): string?
		local held = lantern()
		if not held or (player.Character and player.Character:FindFirstChild("HeldTorch")) then
			return nil -- (none; or a burning torch is in that hand: World/TorchService)
		end
		return if held:GetAttribute("OnBelt") == true then "Take the lantern in your hand" else "Hang the lantern on your belt"
	end, function()
		local held = lantern()
		if held then
			belt:FireServer(held:GetAttribute("OnBelt") ~= true)
		end
	end)
end

return LanternController
