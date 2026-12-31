--!strict
--[[
	PromptUi
	What the player reads when something can be done with the hands: "E  Speak with him / The scribe".

	Roblox draws a light grey box of its own for this, floating over the thing itself; it lay across the scribe's face and
	belonged to no other surface of this game (seen on the real Studio window, 2026-12-25: the capture tool never shows it).
	Ours stands in ONE place, a little under the middle of the screen, where the eye already is, and never covers what the
	player came to look at:

	  the key     on a round iron boss (Theme.Art.Boss) with a groove round it
	  the hold    burns round in the groove from the top, ember first and gold when it closes; let go and it sinks back
	  the words   what the hands will do, large; what it is done to, small and gold; both on a soft dark band, no box

	On a phone the whole of it is a button and the boss shows a finger; with a gamepad the boss shows that pad's button.

	Presentation only: Controllers/PromptController tells it which prompt is near.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.PromptUi
]]

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)

local PromptUi = {}

export type Handle = {
	show: (prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType) -> (),
	hide: (prompt: ProximityPrompt) -> (),
	holdBegan: (prompt: ProximityPrompt) -> (),
	holdEnded: (prompt: ProximityPrompt) -> (),
	done: (prompt: ProximityPrompt) -> (),
	struck: () -> (), -- the key was struck once more (for what asks for many: Controllers/StoneController): the boss jumps
	destroy: () -> (),
}

local BOSS = 52 -- pixels; a thumb needs more (BOSS_TOUCH)
local BOSS_TOUCH = 66
local GROOVE = 0.75 -- the groove's inner edge, as a share of the boss (tools/blender/make_hud.py, boss)
local GROOVE_WIDE = 0.066
local FADE = 11 -- how fast it comes and goes (share a second)
local SINK = 9 -- how fast a hold that was let go sinks back

local COLD = Theme.Iron.Ember
local HOT = Theme.Color.GoldBright

-- One half of the burning ring. A half is a window over a whole circle whose outline is cut in two by a gradient: turning
-- the gradient lets the outline in, from the top and clockwise.
local function halfRing(boss: GuiObject, right: boolean): (Frame, UIStroke, UIGradient)
	local window = Instance.new("Frame")
	window.Name = if right then "RingRight" else "RingLeft"
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	window.Position = UDim2.fromScale(if right then 0.5 else 0, 0)
	window.Size = UDim2.fromScale(0.5, 1)
	window.ZIndex = 3
	window.Parent = boss
	local circle = Instance.new("Frame")
	circle.Name = "Circle"
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(if right then 0 else 1, 0.5)
	circle.BackgroundTransparency = 1
	circle.Parent = window
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = COLD
	stroke.Parent = circle
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.47, 0), -- (a hair short of the half: at 0.5 a tick of it showed at the other end)
		NumberSequenceKeypoint.new(0.475, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = stroke
	return circle, stroke, gradient
end

local function text(parent: Instance, name: string, role: string, size: number, color: Color3, order: number): (TextLabel, UIStroke)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.BackgroundTransparency = 1
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	Theme.applyFont(label, role)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1.2
	stroke.Parent = label
	return label, stroke
end

function PromptUi.create(gui: ScreenGui): Handle
	local root = Instance.new("TextButton")
	root.Name = "Prompt"
	root.Text = ""
	root.AutoButtonColor = false
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.AutomaticSize = Enum.AutomaticSize.X
	root.Selectable = false
	root.Visible = false
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = root

	-- the soft dark band behind it, gone at both ends
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.new(1, 120, 1, 6)
	band.BackgroundColor3 = Color3.new(0, 0, 0)
	band.BorderSizePixel = 0
	band.ZIndex = 0
	band.Parent = root
	local bandFade = Instance.new("UIGradient")
	bandFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(0.7, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	bandFade.Parent = band

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromScale(0, 1)
	row.BackgroundTransparency = 1
	row.Parent = root
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 12)
	list.Parent = row

	local boss = Instance.new("ImageLabel")
	boss.Name = "Boss"
	boss.LayoutOrder = 1
	boss.BackgroundTransparency = 1
	boss.Image = Theme.Art.Boss
	boss.Parent = row
	local rightCircle, rightStroke, rightGradient = halfRing(boss, true)
	local leftCircle, leftStroke, leftGradient = halfRing(boss, false)

	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Position = UDim2.new(0.5, 0, 0.5, -1)
	key.Size = UDim2.fromScale(0.7, 0.7)
	key.BackgroundTransparency = 1
	key.TextColor3 = Theme.Iron.Bone
	key.ZIndex = 4
	key.Parent = boss
	Theme.applyFont(key, Theme.Role.Strong)
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(0.5, 0.5)
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Fit
	picture.ZIndex = 4
	picture.Parent = boss

	local words = Instance.new("Frame")
	words.Name = "Words"
	words.LayoutOrder = 2
	words.AutomaticSize = Enum.AutomaticSize.XY
	words.BackgroundTransparency = 1
	words.Parent = row
	local column = Instance.new("UIListLayout")
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Padding = UDim.new(0, 1)
	column.Parent = words
	local action, actionStroke = text(words, "Action", Theme.Role.Strong, 19, Theme.Color.Cream, 1)
	local object, objectStroke = text(words, "Object", Theme.Role.Body, 14, Theme.Color.Gold, 2)

	--==========================================================================
	local current: ProximityPrompt? = nil
	local watching: { RBXScriptConnection } = {}
	local shown, want = 0, 0 -- how much of it is there, and how much should be
	local held, holding, began = 0, false, 0 -- how much of the hold is done
	local flash = 0
	local pressing: ProximityPrompt? = nil

	local function place()
		local camera = Workspace.CurrentCamera
		local tall = if camera then camera.ViewportSize.Y else 720
		root.Position = UDim2.new(0.5, 0, 0.5, math.clamp(tall * 0.105, 30, 92))
	end

	local function size(px: number)
		root.Size = UDim2.fromOffset(0, px)
		boss.Size = UDim2.fromOffset(px, px)
		key.TextSize = math.floor(px * 0.4)
		local across = math.floor(px * GROOVE + 0.5)
		local thick = px * GROOVE_WIDE
		for _, circle in { rightCircle, leftCircle } do
			circle.Size = UDim2.fromOffset(across, across)
		end
		rightStroke.Thickness = thick
		leftStroke.Thickness = thick
	end

	local function draw()
		root.Visible = shown > 0.01
		local gone = 1 - shown
		scale.Scale = 0.94 + 0.06 * shown + 0.05 * flash
		boss.ImageTransparency = gone
		boss.ImageColor3 = Color3.new(1, 1, 1)
		key.TextTransparency = gone
		picture.ImageTransparency = gone
		band.BackgroundTransparency = 1 - 0.38 * shown
		action.TextTransparency, object.TextTransparency = gone, gone
		actionStroke.Transparency = 1 - 0.75 * shown
		objectStroke.Transparency = 1 - 0.75 * shown
		local angle = math.clamp(held, 0, 1) * 360
		rightGradient.Rotation = math.clamp(angle, 0, 180)
		leftGradient.Rotation = math.clamp(angle, 180, 360)
		-- a half that is full is drawn whole, and one that has not begun is not drawn (no seam where the two meet)
		rightGradient.Enabled, leftGradient.Enabled = angle < 179, angle < 359
		rightStroke.Enabled, leftStroke.Enabled = angle > 6, angle > 186
		local color = COLD:Lerp(HOT, math.clamp(held * held + flash, 0, 1))
		rightStroke.Color, leftStroke.Color = color, color
		rightStroke.Transparency, leftStroke.Transparency = gone, gone
		key.TextColor3 = Theme.Iron.Bone:Lerp(HOT, math.max(flash, held * 0.6))
	end

	local loop: RBXScriptConnection? = nil
	local function run()
		if loop then
			return
		end
		loop = RunService.RenderStepped:Connect(function(dt: number)
			shown += (want - shown) * (1 - math.exp(-FADE * dt))
			flash *= math.exp(-6 * dt)
			local prompt = current
			if holding and prompt and prompt.HoldDuration > 0 then
				-- (a thing that several hands work at says itself how far it is: `Filled`, 0 to 1)
				local filled = prompt:GetAttribute("Filled")
				held = if typeof(filled) == "number" then math.clamp(filled, 0, 1) else math.clamp((os.clock() - began) / prompt.HoldDuration, 0, 1)
			elseif flash < 0.4 then
				held *= math.exp(-SINK * dt)
			end
			draw()
			if want == 0 and shown < 0.01 then
				shown, held, flash = 0, 0, 0
				draw()
				if loop then
					loop:Disconnect()
					loop = nil
				end
			end
		end)
	end

	local function letGo()
		local prompt = pressing
		pressing = nil
		if prompt then
			prompt:InputHoldEnd()
		end
	end

	local function read(prompt: ProximityPrompt)
		action.Text = prompt.ActionText
		object.Text = prompt.ObjectText
		object.Visible = prompt.ObjectText ~= ""
	end

	local function face(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		picture.Image = ""
		key.Text = ""
		if inputType == Enum.ProximityPromptInputType.Gamepad then
			picture.Image = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
		elseif inputType == Enum.ProximityPromptInputType.Touch then
			picture.Image = "rbxasset://textures/ui/Controls/TouchTapIcon.png"
		else
			local letter = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
			key.Text = if letter ~= "" and letter ~= " " then letter:upper() else prompt.KeyboardKeyCode.Name
		end
		size(if inputType == Enum.ProximityPromptInputType.Touch then BOSS_TOUCH else BOSS)
	end

	root.InputBegan:Connect(function(input: InputObject)
		local prompt = current
		if not prompt or pressing then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressing = prompt
			prompt:InputHoldBegin()
		end
	end)
	root.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			letGo()
		end
	end)

	local function unwatch()
		for _, connection in watching do
			connection:Disconnect()
		end
		table.clear(watching)
	end

	place()
	size(BOSS)
	draw()

	return {
		show = function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
			letGo()
			unwatch()
			current = prompt
			holding, held, flash = false, 0, 0
			read(prompt)
			face(prompt, inputType)
			place()
			for _, property in { "ActionText", "ObjectText" } do
				table.insert(watching, prompt:GetPropertyChangedSignal(property):Connect(function()
					read(prompt)
				end))
			end
			want = 1
			run()
		end,
		hide = function(prompt: ProximityPrompt)
			if current ~= prompt then
				return
			end
			letGo()
			unwatch()
			current = nil
			holding = false
			want = 0
			run()
		end,
		holdBegan = function(prompt: ProximityPrompt)
			if current == prompt then
				holding, began = true, os.clock()
			end
		end,
		holdEnded = function(prompt: ProximityPrompt)
			if current == prompt then
				holding = false
			end
		end,
		done = function(prompt: ProximityPrompt)
			-- (a prompt that switches itself off is hidden before it says it was done: the light is for it all the same)
			if current == prompt or current == nil then
				holding = false
				held, flash = 1, 1
				run()
			end
		end,
		struck = function()
			flash = math.max(flash, 0.38)
			run()
		end,
		destroy = function()
			unwatch()
			if loop then
				loop:Disconnect()
				loop = nil
			end
			root:Destroy()
		end,
	}
end

return PromptUi
