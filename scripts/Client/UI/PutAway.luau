--!strict
--[[
	PutAway
	For a scene that takes the whole screen (the opening film, the scenes of the album): every other screen, Roblox's own,
	the keys, the mouse and "press E" are put away, and given back exactly as they were.

	  local giveBack = PutAway.begin({ keep = { OpeningUI = true }, sink = "TLK_OpeningKeys" })
	  ...
	  giveBack()

	Location: StarterPlayerScripts.Client.UI.PutAway (a library, used by OpeningController and AlbumFilm).
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local PutAway = {}

export type Options = {
	keep: { [string]: boolean }, -- screens that stay, by name
	sink: string, -- the name the keys are held under (one for each scene that can be on)
	clicks: boolean?, -- the scene has a button of its own: the mouse's clicks are left alone
}

function PutAway.begin(options: Options): () -> ()
	local hidden: { ScreenGui } = {}
	local running = true
	local gui = player:WaitForChild("PlayerGui")
	-- (looked at again and again: a screen may still be being built while the scene is made ready)
	local function hide()
		for _, screen in gui:GetChildren() do
			if screen:IsA("ScreenGui") and screen.Enabled and not options.keep[screen.Name] then
				screen.Enabled = false
				table.insert(hidden, screen)
			end
		end
	end
	hide()
	task.spawn(function()
		while running do
			hide()
			task.wait(0.15)
		end
	end)

	-- Roblox's own (it refuses while its screens are still starting: asked until it says yes)
	local core: { [Enum.CoreGuiType]: boolean } = {}
	task.spawn(function()
		for _ = 1, 40 do
			local ok = pcall(function()
				for _, kind in { Enum.CoreGuiType.Chat, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health } do
					if core[kind] == nil then
						core[kind] = StarterGui:GetCoreGuiEnabled(kind)
					end
					if running then
						StarterGui:SetCoreGuiEnabled(kind, false)
					end
				end
			end)
			if ok or not running then
				break
			end
			task.wait(0.25)
		end
	end)

	local prompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	local icon = UserInputService.MouseIconEnabled
	UserInputService.MouseIconEnabled = false

	-- the keys: none of them does anything until the end
	local keys: { any } = if options.clicks
		then { Enum.UserInputType.MouseWheel }
		else { Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.UserInputType.MouseButton3, Enum.UserInputType.MouseWheel }
	for _, key in Enum.KeyCode:GetEnumItems() do
		if key.Value ~= 0 and key ~= Enum.KeyCode.Escape then
			table.insert(keys, key)
		end
	end
	ContextActionService:BindActionAtPriority(options.sink, function()
		return Enum.ContextActionResult.Sink
	end, false, 9000, table.unpack(keys))
	local controls: any = nil
	task.spawn(function()
		local ok, got = pcall(function()
			local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
			return (require(module) :: any):GetControls()
		end)
		if ok and got and running then
			controls = got
			controls:Disable()
		end
	end)

	return function()
		if not running then
			return
		end
		running = false
		for _, screen in hidden do
			if screen.Parent then
				screen.Enabled = true
			end
		end
		pcall(function()
			for kind, on in core do
				StarterGui:SetCoreGuiEnabled(kind, on)
			end
		end)
		ProximityPromptService.Enabled = prompts
		UserInputService.MouseIconEnabled = icon
		ContextActionService:UnbindAction(options.sink)
		if controls then
			controls:Enable()
		end
	end
end

return PutAway
