--!strict
--[[
	PromptController
	Shows the game's own "press E" (UI/PromptUi) for every prompt in reach, in place of Roblox's grey box.

	With `Style = Custom` Roblox keeps the reach, the key and the hold, and leaves the drawing to this. The prompts the
	server makes (World/Trial/Util.prompt and the few services with one of their own) say so themselves; one that was made
	without it (the weapon racks and the doors of the Hub, anything from the toolbox) is told so here, on this client only:
	what it does when it is pressed is its own business and does not change.

	Place: shared client (both places).

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.PromptController
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Client = script.Parent.Parent
local PromptUi = require(Client.UI.PromptUi)

local PromptController = {}

PromptController.Name = "PromptController"

local function ours(prompt: ProximityPrompt): boolean
	return prompt.Style == Enum.ProximityPromptStyle.Custom
end

-- a prompt that would wear Roblox's box wears ours instead
local function adopt(thing: Instance)
	if thing:IsA("ProximityPrompt") and thing.Style == Enum.ProximityPromptStyle.Default then
		thing.Style = Enum.ProximityPromptStyle.Custom
	end
end

function PromptController.Init() end

function PromptController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Prompts"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- measured from the true middle of the screen, where the dot is
	gui.DisplayOrder = 5 -- under every panel
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local ui = PromptUi.create(gui)

	workspace.DescendantAdded:Connect(adopt)
	for _, thing in workspace:QueryDescendants("ProximityPrompt") do
		adopt(thing)
	end

	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if ours(prompt) then
			ui.show(prompt, inputType)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if ours(prompt) then
			ui.hide(prompt)
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt, player: Player)
		if ours(prompt) and player == Players.LocalPlayer then
			ui.holdBegan(prompt)
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt: ProximityPrompt, player: Player)
		if ours(prompt) and player == Players.LocalPlayer then
			ui.holdEnded(prompt)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if ours(prompt) and player == Players.LocalPlayer then
			ui.done(prompt)
		end
	end)
end

return PromptController
