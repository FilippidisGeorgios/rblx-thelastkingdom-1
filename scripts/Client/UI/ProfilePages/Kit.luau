--!strict
--[[
	Kit
	The small pieces the four pages of the profile are made of (UI/ProfileUI), so they read as one thing: words, a sunk place in
	the steel, a bar, a row of a ledger, a square that shows a skin in the colour of its rarity.

	The look is the HUD's dark steel (Theme.Steel, 2026-12-25), words in cream and grey, one line of gold for what is chosen.
	Green is only for a way forward (claim, wear), bordeaux only for the way out.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.ProfilePages.Kit (a library)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Components = require(UI.Components)
local Icons = require(UI.Icons)
local SkinArt = require(UI.SkinArt)
local Config = require(ReplicatedStorage.Shared.Config)

local Kit = {}

-- What a page is drawn from. `state` and `keep` outlive a drawing: what is pressed or open, and how far each list is scrolled.
export type Context = {
	card: any, -- the player's page, as the server built it (Server/Domain/PlayerCard)
	hub: boolean, -- in the lobby (a prize of the levels is claimed only there)
	face: string?, -- the picture of the player's head
	height: number, -- how high the page may be, at its own scale
	state: { [string]: any },
	keep: { [string]: Vector2 },
	redraw: () -> (),
	act: {
		wearSkin: (skinId: string) -> (),
		wearTitle: (title: string) -> (),
		claimPrize: (level: number) -> (),
		claimPass: (step: number) -> (),
	},
}

local rgb = Color3.fromRGB

Kit.Colour = {
	Words = rgb(236, 230, 216), -- what is read first
	Quiet = rgb(182, 180, 175), -- what explains it
	Faint = rgb(126, 126, 129), -- what is not there yet
	Gold = Theme.Steel.Gold,
	Line = rgb(74, 75, 80), -- a hairline, the edge of a place
	Trough = rgb(9, 9, 10),
}

-- sizes at the page's own scale (the window is drawn smaller as a whole on a small screen)
Kit.Text = { Small = 16, Body = 18, Strong = 21, Large = 28, Figure = 34 }

--==========================================================================
-- Words
--==========================================================================
export type WordProps = {
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Order: number?,
	Colour: Color3?,
	Role: string?,
	Align: Enum.TextXAlignment?,
	Wrap: boolean?, -- more lines, growing downward
	Name: string?,
	Fit: boolean?, -- one line, cut with dots when it is too long
}

function Kit.words(parent: Instance, text: string, size: number, props: WordProps?): TextLabel
	local p: WordProps = props or {}
	local label = Instance.new("TextLabel")
	label.Name = p.Name or "Words"
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Text = text
	label.TextSize = size
	label.TextColor3 = p.Colour or Kit.Colour.Words
	label.TextXAlignment = p.Align or Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.LayoutOrder = p.Order or 0
	label.Position = p.Position or UDim2.new()
	label.AnchorPoint = p.AnchorPoint or Vector2.zero
	Theme.applyFont(label, p.Role or Theme.Role.Body)
	if p.Wrap then
		label.TextWrapped = true
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.Size = p.Size or UDim2.new(1, 0, 0, 0)
	else
		label.Size = p.Size or UDim2.new(1, 0, 0, size + 7)
		if p.Fit then
			label.TextTruncate = Enum.TextTruncate.AtEnd
		end
	end
	label.Parent = parent
	return label
end

-- the name of a part of a page
function Kit.heading(parent: Instance, text: string, order: number?): TextLabel
	return Kit.words(parent, text, Kit.Text.Strong, { Role = Theme.Role.Heading, Order = order, Name = "Heading" })
end

--==========================================================================
-- Places
--==========================================================================

-- An unseen frame that only holds things.
function Kit.holder(parent: Instance, size: UDim2, props: { Position: UDim2?, Order: number?, Name: string?, Grow: boolean? }?): Frame
	local f = Instance.new("Frame")
	f.Name = (props and props.Name) or "Holder"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = (props and props.Position) or UDim2.new()
	f.LayoutOrder = (props and props.Order) or 0
	if props and props.Grow then
		f.AutomaticSize = Enum.AutomaticSize.Y
	end
	f.Parent = parent
	return f
end

-- A place sunk in the steel: darker than the page, with a thin edge.
function Kit.place(parent: Instance, size: UDim2, props: { Position: UDim2?, Order: number?, Name: string?, Grow: boolean?, Pad: number? }?): Frame
	local f = Kit.holder(parent, size, props)
	f.BackgroundTransparency = 0.45
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	Theme.corner(f, UDim.new(0, 5))
	local edge = Instance.new("UIStroke")
	edge.Color = Kit.Colour.Line
	edge.Transparency = 0.45
	edge.Thickness = 1
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = f
	if props and props.Pad then
		Theme.padding(f, props.Pad)
	end
	return f
end

function Kit.column(parent: Instance, gap: number, align: Enum.HorizontalAlignment?): UIListLayout
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = align or Enum.HorizontalAlignment.Left
	list.Padding = UDim.new(0, gap)
	list.Parent = parent
	return list
end

function Kit.row(parent: Instance, gap: number, align: Enum.VerticalAlignment?): UIListLayout
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = align or Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, gap)
	list.Parent = parent
	return list
end

-- A frame that scrolls one way. `keep` remembers where it was scrolled to, so drawing the page again does not throw it back.
function Kit.scroll(parent: Instance, size: UDim2, along: "X" | "Y", keep: { [string]: Vector2 }, key: string): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "Scroll"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = size
	s.CanvasSize = UDim2.new()
	s.ScrollBarThickness = 4
	s.ScrollBarImageColor3 = Kit.Colour.Faint
	s.ScrollingDirection = if along == "X" then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y
	s.AutomaticCanvasSize = if along == "X" then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
	s.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	s.Parent = parent
	local at = keep[key]
	if at then
		-- (the canvas takes its size a frame after its content comes in)
		task.defer(function()
			task.wait()
			if s.Parent then
				s.CanvasPosition = at
			end
			s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				keep[key] = s.CanvasPosition
			end)
		end)
	else
		s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			keep[key] = s.CanvasPosition
		end)
	end
	return s
end

--==========================================================================
-- Figures
--==========================================================================
function Kit.bar(parent: Instance, share: number, colour: Color3, height: number, order: number?): Frame
	local trough = Kit.holder(parent, UDim2.new(1, 0, 0, height), { Order = order, Name = "Bar" })
	trough.BackgroundTransparency = 0
	trough.BackgroundColor3 = Kit.Colour.Trough
	Theme.corner(trough, UDim.new(0, 3))
	local edge = Instance.new("UIStroke")
	edge.Color = Kit.Colour.Line
	edge.Transparency = 0.5
	edge.Parent = trough
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = colour
	fill.Size = UDim2.new(math.clamp(share, 0, 1), 0, 1, 0)
	fill.Parent = trough
	Theme.corner(fill, UDim.new(0, 3))
	Theme.barShade(fill)
	return trough
end

-- One line of a ledger: what it is on the left, how much on the right, a hairline under it.
function Kit.line(parent: Instance, order: number, name: string, value: string, colour: Color3?): Frame
	local r = Kit.holder(parent, UDim2.new(1, 0, 0, 30), { Order = order, Name = name })
	Kit.words(r, name, Kit.Text.Body, { Size = UDim2.new(0.62, 0, 1, 0), Colour = Kit.Colour.Quiet, Fit = true })
	Kit.words(r, value, Kit.Text.Body, {
		Size = UDim2.new(0.38, 0, 1, 0),
		Position = UDim2.fromScale(0.62, 0),
		Align = Enum.TextXAlignment.Right,
		Role = Theme.Role.Strong,
		Colour = colour or Kit.Colour.Words,
	})
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = Kit.Colour.Line
	rule.BackgroundTransparency = 0.6
	rule.AnchorPoint = Vector2.new(0, 1)
	rule.Position = UDim2.fromScale(0, 1)
	rule.Size = UDim2.new(1, 0, 0, 1)
	rule.Parent = r
	return r
end

-- A line of gold with its coin.
function Kit.gold(parent: Instance, amount: number, size: number, order: number?): Frame
	local r = Kit.holder(parent, UDim2.new(1, 0, 0, size + 8), { Order = order, Name = "Gold" })
	Icons.create("coin", { Size = size + 4, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Parent = r })
	Kit.words(r, Kit.thousands(amount), size, {
		Position = UDim2.fromOffset(size + 12, 0),
		Size = UDim2.new(1, -(size + 12), 1, 0),
		Role = Theme.Role.Strong,
		Colour = Theme.Steel.Count,
	})
	return r
end

function Kit.thousands(n: number): string
	local out = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

function Kit.percent(share: number): string
	return ("%d%%"):format(math.floor(share * 100 + 0.5))
end

-- 3 h 20 m, 12 m 05 s, 45 s
function Kit.duration(seconds: number): string
	seconds = math.floor(seconds)
	if seconds >= 3600 then
		return ("%d h %02d m"):format(seconds // 3600, (seconds % 3600) // 60)
	elseif seconds >= 60 then
		return ("%d m %02d s"):format(seconds // 60, seconds % 60)
	end
	return ("%d s"):format(seconds)
end

function Kit.plain(n: number): string
	return if n == math.floor(n) then tostring(math.floor(n)) else ("%.1f"):format(n)
end

--==========================================================================
-- Buttons
--==========================================================================

-- The green button: a way forward ("Wear", "Claim").
function Kit.go(parent: Instance, text: string, size: UDim2, onPress: () -> (), order: number?): TextButton
	local b = Components.button({ Name = "Go", Text = text, Variant = "green", Size = size, TextSize = Kit.Text.Body, LayoutOrder = order, Parent = parent })
	b.Activated:Connect(onPress)
	return b
end

--[[
	A square of steel that can be pressed (or not: `onPress` nil). `chosen` gives it the line of gold. Returns the button; put
	what it shows in it.
]]
function Kit.square(parent: Instance, side: number, order: number, chosen: boolean, onPress: (() -> ())?): TextButton
	local b = Instance.new("TextButton")
	b.Name = "Square"
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(side, side)
	b.LayoutOrder = order
	b.Active = onPress ~= nil
	b.Selectable = onPress ~= nil
	b.Parent = parent
	Theme.corner(b, UDim.new(0, 6))
	Theme.steelPlate(b)
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.Color = if chosen then Kit.Colour.Gold else Theme.Steel.Edge
	edge.Thickness = if chosen then 2 else 1
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = b
	if onPress then
		local rest = edge.Color
		b.MouseEnter:Connect(function()
			TweenService:Create(edge, Theme.Motion.Fast, { Color = if chosen then rest else Theme.Steel.EdgeLit }):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(edge, Theme.Motion.Fast, { Color = rest }):Play()
		end)
		b.Activated:Connect(onPress)
	end
	return b
end

--==========================================================================
-- Rarities
--==========================================================================
export type Rarity = { Id: string, Colour: Color3, Sheen: Color3 }

function Kit.rarity(id: string): Rarity
	local rarities = Config.get("Skins").Rarities
	for _, r in rarities do
		if r.Id == id then
			return r
		end
	end
	return rarities[1]
end

-- the rarity's name, light enough to be read on dark steel
function Kit.rarityWords(id: string): Color3
	local r = Kit.rarity(id)
	return r.Colour:Lerp(r.Sheen, 0.6)
end

--[[
	A square that shows a skin: the square, its edge and a slight sheen take the colour of its rarity (the developer,
	2026-12-26), and the rarity is written at its foot for those who cannot tell the colours apart. One that has not been
	found is dark, with a padlock. `worn` adds the line of gold inside the edge.
]]
function Kit.skinSquare(
	parent: Instance,
	side: number,
	order: number,
	skin: { id: string, rarity: string },
	state: { owned: boolean, worn: boolean?, chosen: boolean? },
	onPress: (() -> ())?
): GuiObject
	local r = Kit.rarity(skin.rarity)
	-- one that is only a picture is no button: it would take the press meant for the card it lies on
	local b: any
	if onPress then
		b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
	else
		b = Instance.new("Frame")
	end
	b.Name = skin.id
	b.BorderSizePixel = 0
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.ClipsDescendants = true
	b.Size = UDim2.fromOffset(side, side)
	b.LayoutOrder = order
	b.Parent = parent
	Theme.corner(b, UDim.new(0, 6))
	local dark = Color3.fromRGB(16, 16, 18)
	local ground = Instance.new("UIGradient")
	ground.Rotation = 90
	ground.Color = if state.owned
		then ColorSequence.new(r.Colour:Lerp(dark, 0.62), r.Colour:Lerp(dark, 0.2))
		else ColorSequence.new(r.Colour:Lerp(dark, 0.9), r.Colour:Lerp(dark, 0.74))
	ground.Parent = b

	-- the light that lies across it
	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.BorderSizePixel = 0
	sheen.BackgroundColor3 = r.Sheen
	sheen.AnchorPoint = Vector2.new(0.5, 0.5)
	sheen.Position = UDim2.fromScale(0.34, 0.5)
	sheen.Size = UDim2.fromScale(0.5, 1.8)
	sheen.Rotation = 24
	sheen.Parent = b
	local across = Instance.new("UIGradient")
	across.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.45, if state.owned then 0.7 else 0.94),
		NumberSequenceKeypoint.new(0.6, if state.owned then 0.86 else 0.97),
		NumberSequenceKeypoint.new(1, 1),
	})
	across.Parent = sheen

	SkinArt.mount(skin.id, {
		Parent = b,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 3),
		Size = UDim2.new(1, -8, 1, -21),
		Dark = not state.owned,
	})
	local name = Kit.words(b, skin.rarity, 14, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -2),
		Size = UDim2.new(1, 0, 0, 16),
		Align = Enum.TextXAlignment.Center,
		Role = Theme.Role.Strong,
		Colour = if state.owned then Color3.fromRGB(246, 240, 228) else Kit.Colour.Faint,
	})
	name.ZIndex = 3
	if not state.owned then
		local lock = Icons.shape("lock", { Size = 22, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Tint = rgb(150, 150, 154), Parent = b })
		if lock then
			lock.ZIndex = 3
		end
	end

	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.Color = if state.owned then r.Colour:Lerp(r.Sheen, 0.25) else r.Colour:Lerp(dark, 0.5)
	edge.Thickness = 2
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = b
	if state.worn then
		-- a second line, of gold, just inside
		local ring = Kit.holder(b, UDim2.new(1, -8, 1, -8), { Position = UDim2.fromOffset(4, 4), Name = "Worn" })
		ring.ZIndex = 3
		Theme.corner(ring, UDim.new(0, 4))
		local gold = Instance.new("UIStroke")
		gold.Color = Color3.fromRGB(250, 222, 150)
		gold.Thickness = 1.5
		gold.Parent = ring
	end
	if state.chosen then
		edge.Color = Color3.fromRGB(246, 240, 228)
	end
	if onPress then
		local rest = edge.Color
		b.MouseEnter:Connect(function()
			TweenService:Create(edge, Theme.Motion.Fast, { Color = Color3.fromRGB(246, 240, 228) }):Play()
			TweenService:Create(sheen, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { Position = UDim2.fromScale(0.72, 0.5) }):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(edge, Theme.Motion.Fast, { Color = rest }):Play()
			TweenService:Create(sheen, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { Position = UDim2.fromScale(0.34, 0.5) }):Play()
		end)
		b.Activated:Connect(onPress)
	end
	return b
end

function Kit.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		child:Destroy()
	end
end

return Kit
