--!strict
--[[
	Theme
	The game's UI design system: the SINGLE source of every colour, font, size and
	motion timing the interface uses. Screens never hard-code a Color3 or a
	TweenInfo — they read them from here, so the whole game restyles from one file.

	Art direction: realistic medieval luxury, in WARM colour: walnut and leather browns over near-black,
	golden brown and antique gold for rules and borders, beige for text. Two colours are for meaning and are
	never swapped: BORDEAUX RED for every way out (leave, close, abandon) and GREEN for every way forward
	(depart, buy, confirm). Nothing cartoon, nothing flat: every surface is a gradient and every border is metal.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.Theme
]]

local TweenService = game:GetService("TweenService")

local Theme = {}

--============================================================================
-- Colour
--============================================================================

Theme.Color = {
	-- Surfaces, darkest to lightest: warm black, walnut, leather. Panels layer these to fake depth.
	-- (The names are the old blue ones: Navy is now the walnut. Every screen restyles from here.)
	Void = Color3.fromRGB(12, 8, 6),
	Ink = Color3.fromRGB(27, 19, 13),
	Navy = Color3.fromRGB(52, 36, 24),
	NavyLight = Color3.fromRGB(104, 72, 44),

	-- Bordeaux: the royal red, DEEP burgundy (it was a bright red on a button and read like an arcade).
	-- Every way OUT (leave, close, abandon) is this, whatever the screen. Light is the top of a button,
	-- Soft is only for red TEXT on a dark panel (a warning, "Hard"), never for a fill.
	Bordeaux = Color3.fromRGB(58, 8, 18),
	BordeauxLight = Color3.fromRGB(108, 20, 38),
	BordeauxSoft = Color3.fromRGB(206, 74, 84),
	BordeauxMid = Color3.fromRGB(82, 14, 28),

	-- Gold, and the golden brown that sits between it and the walnut.
	GoldDim = Color3.fromRGB(128, 88, 30),
	Gold = Color3.fromRGB(218, 170, 72),
	GoldBright = Color3.fromRGB(255, 228, 148),
	Bronze = Color3.fromRGB(176, 118, 48),
	BronzeDark = Color3.fromRGB(108, 66, 26),

	-- Text: beige, and a warm cream for text on strong colour.
	Parchment = Color3.fromRGB(244, 230, 198),
	Cream = Color3.fromRGB(253, 243, 218),
	White = Color3.fromRGB(255, 255, 255),
	Grey = Color3.fromRGB(184, 170, 148), -- the "Normal" mode grey, warm
	Muted = Color3.fromRGB(176, 156, 126),

	-- The one green: every way FORWARD (depart, buy, confirm). DEEP forest green, never lime: Green is the foot of a
	-- button and GreenTop its top. GreenLight/GreenBright are for green TEXT and thin lines on a dark panel only.
	Green = Color3.fromRGB(16, 50, 28),
	GreenTop = Color3.fromRGB(36, 90, 52),
	GreenLight = Color3.fromRGB(88, 170, 94),
	GreenBright = Color3.fromRGB(150, 226, 150),

	-- The forge. Warm ember tones for heat, cost and upgrading.
	Ember = Color3.fromRGB(204, 94, 32),
	EmberLight = Color3.fromRGB(244, 140, 56),
	EmberBright = Color3.fromRGB(255, 198, 112),

	-- Bronze and tan for blades and stat readouts (they were cold steel blue: the whole palette is warm now).
	Steel = Color3.fromRGB(150, 118, 84),
	SteelLight = Color3.fromRGB(220, 192, 150),

	Shadow = Color3.fromRGB(0, 0, 0),
}

--============================================================================
-- Iron and leather: the HUD's surfaces (2026-11-15)
--============================================================================

--[[
	The developer, 2026-11-14: "a much better, realistic UI: it looks fake now; darker, not for little children".
	So the HUD (the bars, the edge buttons, the weapon places, the pack) stands on RENDERED surfaces instead of flat
	frames: a blackened iron plate with a rivet in each corner, and a page of dark oiled leather with stitching and
	an iron bracket at each corner (tools/blender/make_hud.py, assets/Icons/hud). Both are 9-sliced, so they take
	any size and their riveted corners never stretch.
]]
Theme.Art = {
	Steel = "rbxassetid://101678516878685", -- 128 px, its corners 18 px: the HUD's plate since 2026-12-25 (Theme.steelPlate)
	Plate = "rbxassetid://102806322016688", -- 128 px, its corners 24 px
	Page = "rbxassetid://103628929372549", -- 512 px, its corners 96 px
	Boss = "rbxassetid://76284544684449", -- 256 px, round: the key of a prompt, a groove at 0.75..0.885 of its radius
}

Theme.Iron = {
	Black = Color3.fromRGB(10, 10, 11), -- under a plate while its picture loads
	Edge = Color3.fromRGB(70, 68, 66), -- the dark-grey edge of the edge buttons (the developer's rule, 2026-10-30)
	EdgeLit = Color3.fromRGB(136, 132, 126),
	Trough = Color3.fromRGB(5, 5, 6), -- the groove a bar runs in
	Ember = Color3.fromRGB(206, 112, 52), -- the edge of the weapon in hand: iron hot from the forge
	Bone = Color3.fromRGB(226, 214, 188), -- small numbers and keys on iron
}

-- The iron plate under a button or a place: fills `parent`, under everything else in it. `corner` is how many
-- pixels each riveted corner takes on screen (the picture's are 24: 12 draws them at half size).
function Theme.ironPlate(parent: Instance, corner: number?): ImageLabel
	local plate = Instance.new("ImageLabel")
	plate.Name = "Iron"
	plate.BackgroundTransparency = 1
	plate.Size = UDim2.fromScale(1, 1)
	plate.Image = Theme.Art.Plate
	plate.ScaleType = Enum.ScaleType.Slice
	plate.SliceCenter = Rect.new(24, 24, 104, 104)
	plate.SliceScale = (corner or 12) / 24
	plate.ZIndex = if parent:IsA("GuiObject") then parent.ZIndex else 1
	plate.Parent = parent
	return plate
end

--[[
	STEEL (2026-12-25). The developer: the iron, the rivets and the helm were "hard on the eye; we want something easy: a
	nice, realistic dark grey". Of three looks they chose this one for the boxes of the HUD: a plain plate of grained grey
	steel, lit from above, with a dark edge; the weapon in hand has a line of gold round it. Its picture is even, and the
	light is laid on it here (a sliced picture would stretch a light of its own).
]]
Theme.Steel = {
	Edge = Color3.fromRGB(20, 20, 22),
	EdgeLit = Color3.fromRGB(150, 152, 158),
	Gold = Color3.fromRGB(214, 170, 84), -- the edge of the weapon in hand, of a button that is switched on
	Words = Color3.fromRGB(226, 222, 212), -- small numbers on steel
	Count = Color3.fromRGB(244, 218, 154), -- how many arrows
}

local function steel(parent: Instance, name: string, scale: number, top: Color3, foot: Color3): ImageLabel
	local plate = Instance.new("ImageLabel")
	plate.Name = name
	plate.BackgroundTransparency = 1
	plate.Size = UDim2.fromScale(1, 1)
	plate.Image = Theme.Art.Steel
	plate.ScaleType = Enum.ScaleType.Slice
	plate.SliceCenter = Rect.new(18, 18, 110, 110)
	plate.SliceScale = scale
	plate.ZIndex = if parent:IsA("GuiObject") then parent.ZIndex else 1
	local light = Instance.new("UIGradient")
	light.Color = ColorSequence.new(top, foot)
	light.Rotation = 90
	light.Parent = plate
	plate.Parent = parent
	return plate
end

-- The steel under a button or a weapon's place. (Its corners are round of themselves: no UICorner on it.)
function Theme.steelPlate(parent: Instance): ImageLabel
	return steel(parent, "Steel", 0.55, Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 152))
end

-- The same steel, darker, as the page of a panel; `inset` is the panel's own padding.
function Theme.steelPage(parent: Instance, inset: number?): ImageLabel
	local page = steel(parent, "Page", 0.7, Color3.fromRGB(210, 210, 212), Color3.fromRGB(128, 128, 130))
	local pad = inset or 0
	page.Position = UDim2.fromOffset(-pad, -pad)
	page.Size = UDim2.new(1, pad * 2, 1, pad * 2)
	return page
end

-- The rim round the bars of health and breath: hardly there, a dark glass with a thin light edge (the third look).
function Theme.glassRim(parent: Instance): Frame
	local rim = Instance.new("Frame")
	rim.BackgroundColor3 = Color3.fromRGB(30, 31, 34)
	rim.BackgroundTransparency = 0.38
	rim.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = rim
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.new(1, 1, 1)
	edge.Thickness = 1
	edge.Transparency = 0.84
	edge.Parent = rim
	rim.Parent = parent
	return rim
end

-- The leather page under a panel, with its iron corners `corner` pixels wide. `inset` is the panel's own padding:
-- the page reaches out past it to the panel's real edge.
function Theme.leatherPage(parent: Instance, corner: number?, inset: number?): ImageLabel
	local pad = inset or 0
	local page = Instance.new("ImageLabel")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.Position = UDim2.fromOffset(-pad, -pad)
	page.Size = UDim2.new(1, pad * 2, 1, pad * 2)
	page.Image = Theme.Art.Page
	page.ScaleType = Enum.ScaleType.Slice
	page.SliceCenter = Rect.new(96, 96, 416, 416)
	page.SliceScale = (corner or 48) / 96
	page.ZIndex = if parent:IsA("GuiObject") then parent.ZIndex else 1
	page.Parent = parent
	return page
end

-- A sunk place in the leather: what a card, a tile or a picture lies in (2026-12-25: they were glossy brown slabs).
function Theme.sunk(frame: GuiObject, edge: number?): UIStroke
	frame.BackgroundColor3 = Theme.Color.Shadow
	frame.BackgroundTransparency = 0.46
	frame.BorderSizePixel = 0
	Theme.corner(frame, Theme.Size.CornerSmall)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(104, 80, 50)
	stroke.Thickness = edge or 1.2
	stroke.Transparency = 0.35
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	return stroke
end

-- Letters that look struck in metal: lit at the top, dark at the foot. The label's own colour is set to white and
-- the gradient gives it its colours (a UIGradient multiplies what it sits on).
function Theme.metalText(label: TextLabel, top: Color3?, bottom: Color3?): UIGradient
	label.TextColor3 = Color3.new(1, 1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top or Theme.Color.GoldBright),
		ColorSequenceKeypoint.new(0.55, Theme.Color.Gold),
		ColorSequenceKeypoint.new(1, bottom or Theme.Color.GoldDim),
	})
	gradient.Rotation = 90
	gradient.Parent = label
	return gradient
end

-- The shading of a bar's fill whatever its colour: full at the top, a light line, darker at the foot.
function Theme.barShade(fill: GuiObject): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.18, Color3.fromRGB(235, 235, 235)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(170, 170, 170)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(92, 92, 92)),
	})
	gradient.Rotation = 90
	gradient.Parent = fill
	return gradient
end

--============================================================================
-- Contrast
--============================================================================

--[[
	THE RULE, and it is not negotiable: text on a dark surface is mostly WHITE.

	The temptation is to tint a label with the surface's own colour — green text
	on green, red on red — because it looks tasteful in isolation. On a dark
	button it is unreadable, and the darker and richer the surface, the worse it
	gets.

	So a label takes 70-80% white and keeps only a fifth of its colour: enough to
	belong to the button, never enough to disappear into it. `onDark` is how every
	foreground colour in this game is produced — reach for it before typing a
	Color3 for anything sitting on a dark background.
]]
function Theme.onDark(accent: Color3, whiteRatio: number?): Color3
	return accent:Lerp(Theme.Color.White, whiteRatio or 0.8)
end

--============================================================================
-- Type
--============================================================================

-- Merriweather is the closest built-in match to Century Schoolbook / Times: a
-- sturdy, sharp serif that stays legible at a distance. Fondamento is reserved
-- for the logo alone — the wordmark may be calligraphic, the interface may not.
local FAMILY = {
	Serif = "rbxasset://fonts/families/Merriweather.json",
	Display = "rbxasset://fonts/families/Fondamento.json",
}

local FALLBACK = {
	Serif = Enum.Font.Merriweather,
	Display = Enum.Font.Fondamento,
}

Theme.Role = {
	Logo = "Logo",
	Heading = "Heading",
	Body = "Body",
	Strong = "Strong",
}

local ROLES = {
	Logo = { family = FAMILY.Display, fallback = FALLBACK.Display, weight = Enum.FontWeight.Bold },
	Heading = { family = FAMILY.Serif, fallback = FALLBACK.Serif, weight = Enum.FontWeight.Bold },
	Body = { family = FAMILY.Serif, fallback = FALLBACK.Serif, weight = Enum.FontWeight.Regular },
	Strong = { family = FAMILY.Serif, fallback = FALLBACK.Serif, weight = Enum.FontWeight.Bold },
}

-- Applies a type role. FontFace carries real weights (the enum Font property has
-- no bold for these families); if the family asset is ever unavailable we fall
-- back to the plain enum rather than rendering nothing.
function Theme.applyFont(target: TextLabel | TextButton, role: string)
	local spec = ROLES[role] or ROLES.Body
	local ok = pcall(function()
		target.FontFace = Font.new(spec.family, spec.weight)
	end)
	if not ok then
		target.Font = spec.fallback
	end
end

-- Thickens glyphs beyond what a font weight can give. A display face like
-- Fondamento has no heavy cut, so the wordmark is weighted by outlining the text
-- in its own colour — which also works on any font, whatever weights it ships.
function Theme.thickenText(target: TextLabel, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = color or target.TextColor3
	stroke.Thickness = thickness or 1.6
	stroke.Parent = target
	return stroke
end

-- Sized up across the board after the first playtest read too small on screen.
-- Every step moved by the same proportion, so the hierarchy is unchanged.
Theme.TextSize = {
	Logo = 40,
	Micro = 18, -- the developer credit
	Small = 22,
	Body = 26,
	Heading = 32,
	Display = 64, -- the player-count numeral
}

Theme.Size = {
	Corner = UDim.new(0, 4), -- medieval reads square; just enough to soften
	CornerSmall = UDim.new(0, 3),
	Stroke = 1.5,
	StrokeHeavy = 2.5,
	Pad = 22,
	PanelWidth = 520,
	PanelMin = 430,
	PanelMax = 600,
}

--============================================================================
-- Motion
--============================================================================

Theme.Motion = {
	Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Normal = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Enter = TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	Exit = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	-- Looping ambience: gold catching the light, and an urgent countdown beat.
	Shimmer = TweenInfo.new(2.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	Pulse = TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
}

--============================================================================
-- Primitives
--============================================================================

function Theme.corner(parent: GuiObject, radius: UDim?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.Size.Corner
	corner.Parent = parent
	return corner
end

function Theme.padding(parent: GuiObject, amount: number?): UIPadding
	local value = UDim.new(0, amount or Theme.Size.Pad)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = value
	padding.PaddingBottom = value
	padding.PaddingLeft = value
	padding.PaddingRight = value
	padding.Parent = parent
	return padding
end

-- A vertical surface gradient: lighter at the top, sinking to near-black. This
-- is what stops a Frame from looking like flat coloured paper.
function Theme.surface(parent: GuiObject, top: Color3, bottom: Color3): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 90
	gradient.Parent = parent
	return gradient
end

-- A gold border that actually looks like metal: a gradient runs along the stroke
-- so its edges are dim and its middle catches light.
function Theme.goldStroke(parent: GuiObject, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Color.Gold
	stroke.Thickness = thickness or Theme.Size.Stroke
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Color.GoldDim),
		ColorSequenceKeypoint.new(0.5, Theme.Color.GoldBright),
		ColorSequenceKeypoint.new(1, Theme.Color.GoldDim),
	})
	gradient.Rotation = 25
	gradient.Parent = stroke

	return stroke
end

-- Slides a gradient back and forth forever — the shimmer that sells the gold.
-- Returns the tween so a caller can stop it when the screen closes.
function Theme.shimmer(gradient: UIGradient): Tween
	gradient.Offset = Vector2.new(-1, 0)
	local tween = TweenService:Create(gradient, Theme.Motion.Shimmer, { Offset = Vector2.new(1, 0) })
	tween:Play()
	return tween
end

-- A soft drop shadow built from stacked translucent frames — no image asset, so
-- it can never fail to load.
--
-- The frames are SIBLINGS of the target, not children: Roblox's default
-- ZIndexBehavior.Sibling draws a child in front of its parent whatever its
-- ZIndex, so a shadow parented inside would sit on top of the very panel it is
-- meant to sit behind. `target` must therefore live somewhere without a layout.
function Theme.shadow(target: GuiObject, layers: number?)
	local container = target.Parent
	if not container then
		return
	end

	local count = layers or 4
	local shades: { Frame } = {}
	for i = count, 1, -1 do
		local shade = Instance.new("Frame")
		shade.Name = target.Name .. "Shadow" .. i
		shade.BackgroundColor3 = Theme.Color.Shadow
		shade.BackgroundTransparency = 0.7 + (i * 0.07)
		shade.BorderSizePixel = 0
		shade.ZIndex = target.ZIndex - 1
		shade.Parent = container
		Theme.corner(shade, UDim.new(0, 8))
		shades[i] = shade
	end

	-- The target may be AutomaticSize and may be shown/hidden, so the shadow
	-- tracks it rather than copying its geometry once at build time.
	local function sync()
		local absolute = target.AbsoluteSize
		for i, shade in shades do
			local spread = i * 4
			shade.AnchorPoint = target.AnchorPoint
			shade.Position = target.Position + UDim2.fromOffset(0, 3)
			shade.Size = UDim2.fromOffset(absolute.X + spread * 2, absolute.Y + spread * 2)
			shade.Visible = target.Visible
		end
	end

	sync()
	target:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync)
	target:GetPropertyChangedSignal("Position"):Connect(sync)
	target:GetPropertyChangedSignal("Visible"):Connect(sync)
end

return Theme
