--!strict
--[[
	ProfileController
	Opens the player's own page (UI/ProfileUI): from the person button beside the chat (Controllers/HudController builds it and
	calls `toggle`), or with the key P in the Hub. Every time it opens it asks the server for the page and draws what comes
	back.

	What is pressed on the page is only ever ASKED here: wear a look or a title, take a step of the battle pass
	(Services/WardrobeService answers), claim a prize of the levels (Hub/HubInventoryService). The server decides, and sends
	the page again.

	Place: shared client (the page opens in the Hub and in the castle alike). Phase: Profiles.

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.ProfileController
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local ProfileUI = require(Client.UI.ProfileUI)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(ReplicatedStorage.Shared.Net)

local ProfileController = {}

ProfileController.Name = "ProfileController"

local ask: RemoteEvent

-- Opens the page, or closes it if it is open. The person button calls this.
function ProfileController.toggle()
	if ProfileUI.isOpen() then
		ProfileUI.close()
	else
		ProfileUI.open()
		ask:FireServer()
	end
end

function ProfileController.Init() end

function ProfileController.Start()
	ask = Net.getEvent("RequestProfile")
	local function asking(name: string): (any) -> ()
		local event = Net.getEvent(name)
		return function(what: any)
			event:FireServer(what)
		end
	end
	ProfileUI.mount({
		wearSkin = asking("RequestWearSkin"),
		wearTitle = asking("RequestWearTitle"),
		claimPrize = asking("RequestClaimPrize"),
		claimPass = asking("RequestClaimPass"),
	})

	Net.getEvent("ProfileEvent").OnClientEvent:Connect(function(payload)
		if typeof(payload) == "table" then
			ProfileUI.setPayload(payload)
		end
	end)

	-- whoever falls with the page open sees what happened to them, not the page
	local function follow(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 20)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(ProfileUI.close)
		end
	end
	local me = Players.LocalPlayer
	me.CharacterAdded:Connect(follow)
	if me.Character then
		task.spawn(follow, me.Character)
	end

	-- the key P is the Hub's; in the castle the button is the way in (the key is the weapon-tuning mode's there)
	if game.PlaceId == 0 or game.PlaceId == Constants.PlaceIds.KingdomHub then
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.KeyCode == Enum.KeyCode.P then
				ProfileController.toggle()
			end
		end)
	end
end

return ProfileController
