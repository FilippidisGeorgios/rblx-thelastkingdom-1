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

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Constants = require(ReplicatedStorage.Shared.Constants)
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
