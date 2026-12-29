--!strict
--[[
	ScreenEdges
	A soft colour that comes in from the four edges of the picture and thins out to nothing a little way in (2026-12-30): the
	red after a blow (Controllers/HitFeelController), the dark that closes in with each beat of the heart when something hunts
	you (Controllers/DreadController). Frames and gradients only: no picture is loaded, so there is nothing in it but colour.

	    local red = ScreenEdges.layer("Hurt", Color3.fromRGB(122, 14, 12), 0.24)
	    red.set(0.1, 0.5, 0.1, 0.1)   -- how strong on the top, right, bottom and left edge, 0..1
	    red.all(0)                     -- gone (and nothing is drawn any more)

	`depth` is a share of the SHORTER side of the screen, so on a wide monitor, a square one and a phone held upright the
	colour is as deep on the sides as it is above and below. It lies under everything else on the screen and reaches the glass
	itself, behind the notch of a phone (`ScreenInsets.None`).

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.ScreenEdges (a library: it creates nothing until asked).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local ScreenEdges = {}

export type Layer = {
	set: (top: number, right: number, bottom: number, left: number) -> (),
	all: (strength: number) -> (),
}

local LEAST = 0.004 -- under this nobody sees it: the frame is not drawn at all
local THIN = 2.4 -- how fast it thins out: at a third of its depth a third is left, at two thirds a twentieth

local gui: ScreenGui? = nil
local fits: { () -> () } = {} -- what has to be done when the screen changes its shape

-- the same curve for every edge: all of it at the edge itself, nothing at its end
local function thinning(): NumberSequence
	local keys = {}
	for i = 0, 10 do
		local x = i / 10
		keys[i + 1] = NumberSequenceKeypoint.new(x, 1 - (1 - x) ^ THIN)
	end
	return NumberSequence.new(keys)
end

local function screen(): ScreenGui
	local have = gui
	if have and have.Parent then
		return have
	end
	local made = Instance.new("ScreenGui")
	made.Name = "ScreenEdges"
	made.ResetOnSpawn = false
	made.ScreenInsets = Enum.ScreenInsets.None
	made.DisplayOrder = 2 -- over the world, under everything that is read or pressed
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	made:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for _, fit in fits do
			fit()
		end
	end)
	gui = made
	return made
end

-- Should nothing on the screen beat or flicker? (The player's own choice, in their device or in Roblox's settings.)
function ScreenEdges.still(): boolean
	local ok, calm = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and calm == true
end

function ScreenEdges.layer(name: string, color: Color3, depth: number): Layer
	local parent = screen()
	local curve = thinning()
	-- each edge: where it is fastened, which way its gradient runs (from the edge inward)
	local function edge(which: string, anchor: Vector2, turn: number): Frame
		local f = Instance.new("Frame")
		f.Name = name .. which
		f.AnchorPoint = anchor
		f.Position = UDim2.fromScale(anchor.X, anchor.Y)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Active = false
		f.Interactable = false
		f.Visible = false
		local g = Instance.new("UIGradient")
		g.Rotation = turn
		g.Transparency = curve
		g.Parent = f
		f.Parent = parent
		return f
	end
	local top = edge("Top", Vector2.new(0, 0), 90)
	local bottom = edge("Bottom", Vector2.new(0, 1), -90)
	local left = edge("Left", Vector2.new(0, 0), 0)
	local right = edge("Right", Vector2.new(1, 0), 180)

	local function fit()
		local size = parent.AbsoluteSize
		local deep = math.ceil(math.min(size.X, size.Y) * depth)
		top.Size, bottom.Size = UDim2.new(1, 0, 0, deep), UDim2.new(1, 0, 0, deep)
		left.Size, right.Size = UDim2.new(0, deep, 1, 0), UDim2.new(0, deep, 1, 0)
	end
	table.insert(fits, fit)
	fit()

	local function show(f: Frame, strength: number)
		local on = strength > LEAST
		if f.Visible ~= on then
			f.Visible = on
		end
		if on then
			f.BackgroundTransparency = 1 - math.min(1, strength)
		end
	end
	local layer = {} :: Layer
	function layer.set(t: number, r: number, b: number, l: number)
		show(top, t)
		show(right, r)
		show(bottom, b)
		show(left, l)
	end
	function layer.all(strength: number)
		layer.set(strength, strength, strength, strength)
	end
	return layer
end

return ScreenEdges
