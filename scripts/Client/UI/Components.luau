--!strict
--[[
	Components
	Reusable UI widgets built from Theme tokens: panels, labels, rules, buttons and
	the numeric stepper. Screens compose these instead of building raw Instances, so
	every surface in the game shares one look and one set of interactions.

	Every widget takes a props table and returns the Instance it created (the
	stepper returns a small handle, since it owns state).

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.Components
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Components = {}

export type PanelProps = {
	Name: string?,
	Parent: Instance?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	Card: boolean?, -- a sunk place on a page (a row of a list), not a page of its own
	Corner: number?, -- how wide the page's iron corners are drawn
	Walnut: boolean?, -- the older page: near-black brown in a line of gold (the Settings keep it)
}

export type LabelProps = {
	Name: string?,
	Parent: Instance?,
	Text: string?,
	Role: string?, -- Theme.Role.*
	TextSize: number?,
	TextColor: Color3?,
	TextXAlignment: Enum.TextXAlignment?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	RichText: boolean?,
	Gradient: ColorSequence?,
}

export type ButtonProps = {
	Name: string?,
	Parent: Instance?,
	Text: string?,
	Variant: string?, -- "gold" | "green" | "ghost"
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	TextSize: number?,
}

export type StepperProps = {
	Parent: Instance?,
	Min: number,
	Max: number,
	Value: number,
	LayoutOrder: number?,
	OnChanged: ((value: number) -> ())?,
}

export type Stepper = {
	instance: Frame,
	get: () -> number,
	set: (value: number) -> (),
}

-- Widens a word into a letter-spaced inscription. Roblox has no letter-spacing,
-- and the logo has to read as engraved rather than typed.
function Components.spaced(text: string): string
	local letters = {}
	for _, code in utf8.codes(text) do
		table.insert(letters, utf8.char(code))
	end
	return table.concat(letters, " ")
end

--============================================================================
-- Surfaces
--============================================================================

-- A page of dark oiled leather with an iron corner at each end (Theme.Art.Page), the same as the pack and the scene
-- (since 2026-12-25: every screen of the lobby was still a brown gradient in a gold line). With `Card` it is a sunk
-- place on such a page. The page IS the panel (a sliced picture), so paddings and lists inside work as in any frame.
function Components.panel(props: PanelProps): Frame
	local frame: any
	if props.Card then
		frame = Instance.new("Frame")
		Theme.sunk(frame)
	elseif props.Walnut then
		-- (2026-12-25, the developer of the Settings: "keep the old one, orange, black, golden brown: it was very beautiful")
		frame = Instance.new("Frame")
		frame.BackgroundColor3 = Theme.Color.Navy
		frame.Active = true
		Theme.surface(frame, Theme.Color.NavyLight, Theme.Color.Void)
		Theme.corner(frame)
		local shine = Theme.goldStroke(frame, Theme.Size.StrokeHeavy):FindFirstChildOfClass("UIGradient")
		if shine then
			Theme.shimmer(shine)
		end
	else
		frame = Instance.new("ImageLabel")
		frame.BackgroundTransparency = 1
		frame.Image = Theme.Art.Page
		frame.ScaleType = Enum.ScaleType.Slice
		frame.SliceCenter = Rect.new(96, 96, 416, 416)
		frame.SliceScale = (props.Corner or 44) / 96
		frame.Active = true -- a press on the page is not a press on the world behind it
	end
	frame.Name = props.Name or "Panel"
	frame.Size = props.Size or UDim2.fromScale(1, 1)
	frame.Position = props.Position or UDim2.fromScale(0, 0)
	frame.AnchorPoint = props.AnchorPoint or Vector2.zero
	frame.BorderSizePixel = 0
	frame.LayoutOrder = props.LayoutOrder or 0
	frame.ZIndex = props.ZIndex or 2
	frame.Parent = props.Parent
	return frame
end

--[[
	The top line of a window: its name in the middle, a word or a figure on either side, and the way out at its end.
	Returns the two side labels, for the screen to write in.
]]
function Components.header(parent: Instance, order: number, title: string, onClose: () -> ()): (TextLabel, TextLabel)
	local line = Components.group({ Name = "Header", Size = UDim2.new(1, 0, 0, 40), LayoutOrder = order, Parent = parent })
	local name = Components.label({
		Name = "Title",
		Text = Components.spaced(title),
		Role = Theme.Role.Logo,
		TextSize = Theme.TextSize.Heading,
		TextColor = Theme.Color.GoldBright,
		Size = UDim2.fromScale(1, 1),
		Parent = line,
	})
	name.TextWrapped = false
	local function side(word: string, x: number, align: Enum.TextXAlignment): TextLabel
		local label = Components.label({
			Name = word,
			Role = Theme.Role.Heading,
			TextSize = Theme.TextSize.Small,
			TextColor = Theme.Color.Parchment,
			TextXAlignment = align,
			Position = UDim2.new(if x < 0 then 1 else 0, x, 0, 0),
			AnchorPoint = Vector2.new(if x < 0 then 1 else 0, 0),
			Size = UDim2.new(0.3, 0, 1, 0),
			Parent = line,
		})
		label.TextWrapped = false
		return label
	end
	local left = side("Left", 18, Enum.TextXAlignment.Left)
	local right = side("Right", -62, Enum.TextXAlignment.Right)
	local out = Components.closeButton(line, onClose)
	out.Position = UDim2.new(1, -6, 0, 0)
	return left, right
end

-- The list of a window: it takes all the height the other rows leave, and scrolls.
function Components.scroller(parent: Instance, order: number, padding: number, alignment: Enum.HorizontalAlignment?): ScrollingFrame
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Content"
	scroller.Size = UDim2.new(1, 0, 0, 0)
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.ScrollBarThickness = 5
	scroller.ScrollBarImageColor3 = Theme.Color.Bronze
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.CanvasSize = UDim2.new()
	scroller.LayoutOrder = order
	scroller.ZIndex = 3
	scroller.Parent = parent
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = scroller
	Components.list(scroller, padding, alignment)
	-- room for the cards' edges, and for the bar
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 3)
	pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = scroller
	return scroller
end

-- A transparent row/column container. Layout only — no paint.
function Components.group(props: PanelProps): Frame
	local frame = Instance.new("Frame")
	frame.Name = props.Name or "Group"
	frame.Size = props.Size or UDim2.new(1, 0, 0, 0)
	frame.Position = props.Position or UDim2.fromScale(0, 0)
	frame.AnchorPoint = props.AnchorPoint or Vector2.zero
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.LayoutOrder = props.LayoutOrder or 0
	frame.ZIndex = props.ZIndex or 2
	frame.Parent = props.Parent
	return frame
end

function Components.list(parent: GuiObject, padding: number, alignment: Enum.HorizontalAlignment?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = alignment or Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
	return layout
end

function Components.row(parent: GuiObject, padding: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, padding)
	layout.Parent = parent
	return layout
end

--============================================================================
-- Text
--============================================================================

function Components.label(props: LabelProps): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.Name or "Label"
	label.Text = props.Text or ""
	Theme.applyFont(label, props.Role or Theme.Role.Body)
	label.TextSize = props.TextSize or Theme.TextSize.Body
	label.TextColor3 = props.TextColor or Theme.Color.Parchment
	label.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center
	label.TextWrapped = true
	label.RichText = props.RichText == true
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = props.Size or UDim2.new(1, 0, 0, (props.TextSize or Theme.TextSize.Body) + 6)
	label.Position = props.Position or UDim2.fromScale(0, 0)
	label.AnchorPoint = props.AnchorPoint or Vector2.zero
	label.LayoutOrder = props.LayoutOrder or 0
	label.ZIndex = 3

	if props.Gradient then
		local gradient = Instance.new("UIGradient")
		gradient.Color = props.Gradient
		gradient.Rotation = 90
		gradient.Parent = label
	end

	label.Parent = props.Parent
	return label
end

-- A hairline gold rule that fades out at both ends, like a tooled edge.
function Components.divider(parent: Instance, layoutOrder: number?): Frame
	local rule = Instance.new("Frame")
	rule.Name = "Divider"
	rule.Size = UDim2.new(1, 0, 0, 1)
	rule.BackgroundColor3 = Theme.Color.Gold
	rule.BorderSizePixel = 0
	rule.LayoutOrder = layoutOrder or 0
	rule.ZIndex = 3

	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = rule

	rule.Parent = parent
	return rule
end

--============================================================================
-- Buttons
--============================================================================

-- Every label here is `Theme.onDark(...)`: mostly white, holding just enough of
-- the button's own colour to belong to it. See the rule in Theme.
local VARIANTS = {
	-- The neutral action: golden brown, like a worn brass fitting (take, wear, read).
	gold = {
		top = Color3.fromRGB(158, 112, 46),
		bottom = Color3.fromRGB(80, 48, 20),
		text = Theme.onDark(Theme.Color.GoldBright, 0.88),
	},
	-- Forward: depart, buy, confirm. Deep green, and the word on it is CREAM (white with a breath of yellow, not gold).
	green = {
		top = Theme.Color.GreenTop,
		bottom = Theme.Color.Green,
		text = Theme.Color.Cream,
	},
	-- A quiet button on a dark panel.
	ghost = {
		top = Color3.fromRGB(76, 58, 40),
		bottom = Color3.fromRGB(34, 25, 17),
		text = Theme.onDark(Theme.Color.SteelLight, 0.85),
	},
	-- The older golden brown and walnut, brighter: the buttons of the walnut page (the Settings).
	brass = {
		top = Color3.fromRGB(204, 150, 60),
		bottom = Theme.Color.BronzeDark,
		text = Theme.onDark(Theme.Color.GoldBright, 0.88),
	},
	walnut = {
		top = Color3.fromRGB(124, 90, 56),
		bottom = Color3.fromRGB(60, 42, 28),
		text = Theme.onDark(Theme.Color.SteelLight, 0.85),
	},
	-- Pure white, no tint at all: the stepper's +/- are the control the player
	-- uses most and they must never be hunted for.
	light = {
		top = Theme.Color.NavyLight,
		bottom = Theme.Color.Navy,
		text = Theme.Color.White,
	},
	-- Out: leave, close, abandon. Always deep burgundy, and the word on it is cream.
	danger = {
		top = Theme.Color.BordeauxLight,
		bottom = Theme.Color.Bordeaux,
		text = Theme.Color.Cream,
	},
	-- The forge's own action: buying a level of steel.
	ember = {
		top = Theme.Color.EmberLight,
		bottom = Theme.Color.Ember,
		text = Theme.onDark(Theme.Color.EmberBright, 0.86),
	},
}
-- The two meanings, by name: use these in a screen and the colour follows the rule.
VARIANTS.exit = VARIANTS.danger
VARIANTS.confirm = VARIANTS.green

Components.Variants = VARIANTS

--[[
	Why the label is a CHILD of the button rather than the button's own Text:

	A UIGradient tints EVERYTHING about the GuiObject it belongs to — background
	AND text. Painting a button's background with a gradient therefore multiplies
	its label by the same dark colours, so a near-white word on the gold variant
	came out golden-brown and faded downwards. No amount of correcting the text
	colour can win, because the gradient is applied afterwards.

	A UIGradient does NOT reach into children. Moving the label one level down
	lets the background keep its depth while the text renders at exactly the
	colour it was given.

	Use Components.setText / setTextColor to change it afterwards — writing to
	`button.Text` would set the (empty, invisible) text underneath the label.
]]
function Components.button(props: ButtonProps): TextButton
	local variant = VARIANTS[props.Variant or "ghost"] or VARIANTS.ghost

	local button = Instance.new("TextButton")
	button.Name = props.Name or "Button"
	button.Text = ""
	button.AutoButtonColor = false
	-- white: the gradient below is multiplied by the background, so a dark background would darken the variant
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.BorderSizePixel = 0
	button.Size = props.Size or UDim2.new(1, 0, 0, 44)
	button.Position = props.Position or UDim2.fromScale(0, 0)
	button.AnchorPoint = props.AnchorPoint or Vector2.zero
	button.LayoutOrder = props.LayoutOrder or 0
	button.ZIndex = 3

	Theme.surface(button, variant.top, variant.bottom)
	Theme.corner(button, Theme.Size.CornerSmall)

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Text = props.Text or ""
	Theme.applyFont(label, Theme.Role.Heading)
	label.TextSize = props.TextSize or Theme.TextSize.Body
	label.TextColor3 = variant.text
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = button.ZIndex + 1
	label.Parent = button

	-- Every button carries a metal border, per the art direction.
	local stroke = Theme.goldStroke(button, Theme.Size.Stroke)

	-- Scale (not Size) drives hover/press, so a button inside a UIListLayout
	-- never nudges its neighbours while animating.
	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = button

	local function tweenTo(target: number, thickness: number)
		TweenService:Create(scale, Theme.Motion.Fast, { Scale = target }):Play()
		TweenService:Create(stroke, Theme.Motion.Fast, { Thickness = thickness }):Play()
	end

	button.MouseEnter:Connect(function()
		tweenTo(1.03, Theme.Size.StrokeHeavy)
	end)
	button.MouseLeave:Connect(function()
		tweenTo(1, Theme.Size.Stroke)
	end)
	button.MouseButton1Down:Connect(function()
		tweenTo(0.97, Theme.Size.StrokeHeavy)
	end)
	button.MouseButton1Up:Connect(function()
		tweenTo(1.03, Theme.Size.StrokeHeavy)
	end)

	button.Parent = props.Parent
	return button
end

-- The label lives one level down (see the note above), so these are how a
-- button's wording and colour change after it has been built.
function Components.setText(button: TextButton, text: string)
	local label = button:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

function Components.setTextColor(button: TextButton, color: Color3)
	local label = button:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.TextColor3 = color
	end
end

-- Repaints a built button as another variant (the train's one button is "create", "join" or "leave").
function Components.setVariant(button: TextButton, name: string)
	local variant = VARIANTS[name] or VARIANTS.ghost
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = button:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(variant.top, variant.bottom)
	end
	Components.setTextColor(button, variant.text)
end

--[[
	The square X in the corner of a window (the forge, the chapel, the shops). Bordeaux, always.
	Put it as a child of a label or frame that is NOT in a list layout (the title is the usual home):
	it hangs from that parent's top-right corner, a little outside it.
]]
function Components.closeButton(parent: Instance, onClick: () -> ()): TextButton
	local button = Components.button({
		Name = "CloseX",
		Text = "X",
		Variant = "exit",
		TextSize = Theme.TextSize.Small,
		Size = UDim2.fromOffset(40, 40),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 12, 0, -12),
		Parent = parent,
	})
	button.ZIndex = 8
	local label = button:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.ZIndex = 9
	end
	button.Activated:Connect(onClick)
	return button
end

--============================================================================
-- Stepper
--============================================================================

-- The [-] N [+] control. Minus sits left, plus sits right.
function Components.stepper(props: StepperProps): Stepper
	local value = math.clamp(props.Value, props.Min, props.Max)

	local frame = Components.group({
		Name = "Stepper",
		Size = UDim2.new(1, 0, 0, 78),
		LayoutOrder = props.LayoutOrder,
		Parent = props.Parent,
	})
	Components.row(frame, 20)

	local minus = Components.button({
		Name = "Minus",
		Text = "–",
		Variant = "light",
		Size = UDim2.fromOffset(62, 62),
		TextSize = Theme.TextSize.Heading,
		LayoutOrder = 1,
		Parent = frame,
	})

	local readout = Components.label({
		Name = "Value",
		Text = tostring(value),
		Role = Theme.Role.Heading,
		TextSize = Theme.TextSize.Display,
		TextColor = Theme.Color.GoldBright,
		Size = UDim2.fromOffset(110, 74),
		LayoutOrder = 2,
		Parent = frame,
	})

	local plus = Components.button({
		Name = "Plus",
		Text = "+",
		Variant = "light",
		Size = UDim2.fromOffset(62, 62),
		TextSize = Theme.TextSize.Heading,
		LayoutOrder = 3,
		Parent = frame,
	})

	local function apply(next: number)
		local clamped = math.clamp(next, props.Min, props.Max)
		if clamped == value then
			return
		end
		value = clamped
		readout.Text = tostring(value)

		-- A small kick on change, so the number feels physical.
		local scale = readout:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = readout
		scale.Scale = 1.25
		TweenService:Create(scale, Theme.Motion.Normal, { Scale = 1 }):Play()

		if props.OnChanged then
			props.OnChanged(value)
		end
	end

	minus.Activated:Connect(function()
		apply(value - 1)
	end)
	plus.Activated:Connect(function()
		apply(value + 1)
	end)

	return {
		instance = frame,
		get = function(): number
			return value
		end,
		set = apply,
	}
end

return Components
