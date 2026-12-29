--!strict
--[[
	FpsMeter
	How many pictures a second this player's machine draws, now. (The developer, 2026-12-28: "a live number, with no
	highest one".) It counts the frames that were really drawn in the last half second and says that number; nothing here
	holds it down or cuts it off. (Roblox itself stops at the player's own "Maximum Frame Rate", 60 until they change it.)

	  watch(label, form)  keeps a label's text the live number while the label is on the screen; `form` like "%d FPS"
	  the corner          while the player attribute `ShowFps` is on (Settings, Performance) the same number stands small
	                      and quiet at the right edge of the screen, in both places

	Costs a counter a frame, and writes a label twice a second.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.FpsMeter
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Theme = require(script.Parent.Theme)

local FpsMeter = {}

local EVERY = 0.5 -- seconds between two readings

local watched: { [TextLabel]: string } = {}
local started = false
local now = 0

local function seen(label: GuiObject): boolean
	local at: Instance? = label
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

local function run()
	if started then
		return
	end
	started = true
	local frames, since = 0, os.clock()
	RunService.RenderStepped:Connect(function()
		frames += 1
		local time = os.clock()
		if time - since < EVERY then
			return
		end
		now = math.floor(frames / (time - since) + 0.5)
		frames, since = 0, time
		for label, form in watched do
			if seen(label) then
				label.Text = form:format(now)
			end
		end
	end)
end

function FpsMeter.read(): number
	return now
end

function FpsMeter.watch(label: TextLabel, form: string)
	run()
	watched[label] = form
	label.Destroying:Once(function()
		watched[label] = nil
	end)
end

-- the small number at the edge of the screen
function FpsMeter.corner()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "FpsCorner"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.Name = "Number"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(1, 0)
	label.Position = UDim2.new(1, -14, 0, 10)
	label.Size = UDim2.fromOffset(110, 22)
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.TextSize = 17
	label.TextColor3 = Theme.Color.Parchment
	label.TextTransparency = 0.15
	label.Text = ""
	Theme.applyFont(label, Theme.Role.Strong)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.new()
	edge.Transparency = 0.45
	edge.Thickness = 1.2
	edge.Parent = label
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	FpsMeter.watch(label, "%d FPS")
	local function draw()
		gui.Enabled = player:GetAttribute("ShowFps") == true
	end
	player:GetAttributeChangedSignal("ShowFps"):Connect(draw)
	draw()
end

return FpsMeter
