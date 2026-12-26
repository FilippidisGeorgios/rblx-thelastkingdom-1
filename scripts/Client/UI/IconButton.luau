--!strict
--[[
	IconButton
	The small square buttons that sit on the edge of the screen (Settings, Profile, Inventory): a picture from `Icons`
	and NOTHING ELSE. No word, ever: the developer's rule for these buttons is that the picture says what it is.
	A plate of plain dark-grey steel (Theme.steelPlate, 2026-12-25: the riveted iron was "hard on the eye"); it lifts a
	little when the cursor is on it (the edge turns lighter) and sinks when pressed. `Bare` leaves the plate out: the
	picture stands alone on the screen (the backpack).

	Presentation only: it reports a click and nothing else. A button that stands for something switched on (crouching)
	can be lit with `setActive(true)`: its edge turns gold.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.IconButton
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local Icons = require(script.Parent.Icons)

local IconButton = {}

local EDGE = Theme.Steel.Edge
local EDGE_LIT = Theme.Steel.EdgeLit
local ACTIVE = Theme.Steel.Gold -- the gold edge of a button that is switched on
local THIN = 1 -- the edge at rest, in pixels
local THICK = 2

export type Props = {
	Name: string?,
	Parent: Instance?,
	Icon: string,
	Tint: Color3?, -- the picture's own colour, where it takes one (the cog is grey)
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	IconSize: number?,
	Bare: boolean?, -- no plate and no edge: the picture alone
	OnClick: (() -> ())?,
}

export type Handle = { button: TextButton, setBadge: (text: string?) -> (), setActive: (on: boolean) -> () }

function IconButton.create(props: Props): Handle
	local button = Instance.new("TextButton")
	button.Name = props.Name or "IconButton"
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = props.AnchorPoint or Vector2.zero
	button.Position = props.Position or UDim2.new()
	button.Size = props.Size or UDim2.fromOffset(50, 50)
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.ZIndex = 2
	button.Parent = props.Parent

	local stroke = Instance.new("UIStroke")
	stroke.Color = EDGE
	stroke.Thickness = THIN
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = not props.Bare
	stroke.Parent = button
	if not props.Bare then
		Theme.corner(button, UDim.new(0, 7))
		Theme.steelPlate(button)
	end

	local scale = Instance.new("UIScale")
	scale.Parent = button

	local icon = Icons.create(props.Icon, {
		Size = props.IconSize or 28,
		Tint = props.Tint,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = button,
	})
	if icon then
		icon.ZIndex = 3
		for _, d in icon:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 3
			end
		end
	end

	-- a small gold number in the corner (a prize waiting, say): a number, not a word
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 4, 0, -4)
	badge.Size = UDim2.fromOffset(20, 20)
	badge.BackgroundColor3 = Theme.Color.Gold
	badge.TextColor3 = Theme.Color.Void
	badge.TextSize = 12
	badge.Visible = false
	badge.ZIndex = 5
	badge.Parent = button
	Theme.applyFont(badge, Theme.Role.Strong)
	Theme.corner(badge, UDim.new(0.5, 0))

	local function pose(target: number, thickness: number, edge: Color3)
		TweenService:Create(scale, Theme.Motion.Fast, { Scale = target }):Play()
		TweenService:Create(stroke, Theme.Motion.Fast, { Thickness = thickness, Color = edge }):Play()
	end
	-- a button that is "on" (crouched, say) keeps a gold edge
	local active = false
	local function lit(): Color3
		return if active then ACTIVE else EDGE_LIT
	end
	button.MouseEnter:Connect(function()
		pose(1.07, THICK, lit())
	end)
	button.MouseLeave:Connect(function()
		pose(1, if active then THICK else THIN, if active then ACTIVE else EDGE)
	end)
	button.MouseButton1Down:Connect(function()
		pose(0.93, THICK, lit())
	end)
	button.MouseButton1Up:Connect(function()
		pose(1.07, THICK, lit())
	end)
	if props.OnClick then
		button.Activated:Connect(props.OnClick)
	end

	return {
		button = button,
		setBadge = function(text: string?)
			badge.Visible = text ~= nil
			badge.Text = text or ""
		end,
		setActive = function(on: boolean)
			active = on
			TweenService:Create(stroke, Theme.Motion.Fast, {
				Color = if on then ACTIVE else EDGE,
				Thickness = if on then THICK else THIN,
			}):Play()
		end,
	}
end

return IconButton
