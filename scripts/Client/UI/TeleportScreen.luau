--!strict
--[[
	TeleportScreen
	The screen a player sees while Roblox moves them between the two places: the valley of the loading screen, with the
	castle, the road and the name (ReplicatedFirst.RoadHome), and one line.

	Without it Roblox shows its own grey screen, at the most cinematic moment of the game.

	IT IS FROZEN. Roblox copies the gui and shows it without running any script, so nothing here can move. Everything stands
	where the loading screen (ReplicatedFirst.TitleScreen) has it on its first frame: on arrival that one keeps this gui up
	until it has drawn its own picture, and then goes on from it.

	Built once at boot and handed to TeleportService:SetTeleportGui (Controllers/TeleportScreenController).

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.TeleportScreen
]]

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Workspace = game:GetService("Workspace")

local RoadHome = require(ReplicatedFirst:WaitForChild("RoadHome") :: ModuleScript) :: any
local Theme = require(script.Parent.Theme)

local TeleportScreen = {}

export type Copy = {
	Line: string?,
	Footer: string?,
	Developer: string?,
}

local function picture(parent: Instance, name: string, id: string, z: number): ImageLabel
	local p = Instance.new("ImageLabel")
	p.Name = name
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.Image = id
	p.ZIndex = z
	p.Parent = parent
	return p
end

local function line(parent: Instance, name: string, text: string, role: any, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = color
	l.TextSize = size
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.ZIndex = 5
	Theme.applyFont(l, role)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.new()
	edge.Thickness = 1.4
	edge.Transparency = 0.45
	edge.Parent = l
	l.Parent = parent
	return l
end

function TeleportScreen.build(copy: Copy?): ScreenGui
	local text: Copy = copy or {}
	local camera = Workspace.CurrentCamera
	local screen = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local tall = screen.X / math.max(1, screen.Y) < 1.3

	local gui = Instance.new("ScreenGui")
	gui.Name = "TeleportScreen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local back = Instance.new("Frame")
	back.Name = "Black"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.new()
	back.BorderSizePixel = 0
	back.ZIndex = 1
	back.Parent = gui

	local valley = picture(back, "Valley", RoadHome.Valley.id, 1)
	valley.Size = UDim2.fromScale(1, 1)
	valley.ScaleType = Enum.ScaleType.Crop
	local veil = picture(back, "Veil", RoadHome.Veil, 2)
	veil.Size = UDim2.fromScale(1, 1)
	veil.ImageTransparency = 0.35

	local foot = Instance.new("Frame")
	foot.Name = "Foot"
	foot.AnchorPoint = Vector2.new(0, 1)
	foot.Position = UDim2.fromScale(0, 1)
	foot.Size = UDim2.fromScale(1, 0.5)
	foot.BackgroundColor3 = Color3.new()
	foot.BorderSizePixel = 0
	foot.ZIndex = 2
	foot.Parent = back
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.62), NumberSequenceKeypoint.new(1, 0.12) })
	fade.Rotation = 90
	fade.Parent = foot

	local title = picture(back, "Title", RoadHome.Title.id, 5)
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = if tall then UDim2.fromScale(0.5, 0.05) else UDim2.fromScale(RoadHome.TitleAt.X, RoadHome.TitleAt.Y)
	title.Size = UDim2.fromScale(if tall then 0.86 else RoadHome.TitleWide, 1)
	local shape = Instance.new("UIAspectRatioConstraint")
	shape.AspectRatio = RoadHome.Title.shape
	shape.DominantAxis = Enum.DominantAxis.Width
	shape.Parent = title

	local size = math.clamp(screen.Y * 0.047, 17, 62)
	local said = line(back, "Line", text.Line or "Forty winters later, you go back.", Theme.Role.Logo, size, Theme.Color.Cream)
	pcall(function()
		said.FontFace = Font.new("rbxasset://fonts/families/Fondamento.json")
	end)
	said.Position = UDim2.fromScale(if tall then 0.06 else 0.05, if tall then 0.52 else 0.575)
	said.Size = UDim2.fromScale(0.9, 0.08)

	local small = math.clamp(screen.Y * 0.024, 12, 30)
	local foots = line(back, "Footer", text.Footer or "", Theme.Role.Body, small, Theme.Color.Muted)
	foots.Position = UDim2.new(if tall then 0.06 else 0.05, 0, 0.93, 0)
	foots.Size = UDim2.fromScale(0.6, 0.05)
	local by = line(back, "Developer", text.Developer or "by Cookies11f", Theme.Role.Body, small, Theme.Color.Muted)
	by.AnchorPoint = Vector2.new(1, 0)
	by.Position = UDim2.fromScale(if tall then 0.94 else 0.965, 0.93)
	by.Size = UDim2.fromScale(0.3, 0.05)
	by.TextXAlignment = Enum.TextXAlignment.Right

	return gui
end

return TeleportScreen
