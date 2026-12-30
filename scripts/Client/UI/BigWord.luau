--!strict
--[[
	BigWord (2026-12-30)
	One word in the middle of the screen, once in a great while: "Run." (Shared/Fear/Frights/LastRoad). It is there at once, not typed
	out: there is no time to read. Then it goes quietly.

	It is no part of the HUD: nothing stands there at any other time, and nothing behind the letters.

	    BigWord.show("Run.", 1.4)

	Location: StarterPlayerScripts.Client.UI.BigWord (a library; FrightController hands it to the frights as `w.word`).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local BigWord = {}

local GOES = 0.5 -- seconds it takes to go
local HIGH = 0.36 -- of the screen's height: over the middle, where the eyes are and the way still is

local label: TextLabel? = nil
local token = 0

local function made(): TextLabel
	local have = label
	if have and have.Parent then
		return have
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BigWord"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local text = Instance.new("TextLabel")
	text.Name = "Word"
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, HIGH)
	text.Size = UDim2.fromScale(0.8, 0.13)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.TextColor3 = Theme.Color.Cream
	text.TextTransparency = 1
	text.Text = ""
	text.Parent = gui
	Theme.applyFont(text, Theme.Role.Heading)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(14, 11, 9)
	edge.Thickness = 2.4
	edge.Transparency = 1
	edge.Parent = text
	text:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		edge.Transparency = 0.2 + 0.8 * text.TextTransparency
	end)
	label = text
	return text
end

function BigWord.show(word: string, seconds: number)
	local text = made()
	token += 1
	local mine = token
	text.Text = word
	text.TextTransparency = 0
	task.delay(seconds, function()
		if token == mine then
			TweenService:Create(text, TweenInfo.new(GOES, Enum.EasingStyle.Quad), { TextTransparency = 1 }):Play()
		end
	end)
end

-- At once.
function BigWord.clear()
	token += 1
	if label then
		label.TextTransparency = 1
	end
end

return BigWord
