--!strict
--[[
	EquipmentPage
	What the player carries, and what it looks like (docs/systems/ProfilePass.md, the developer's own drawing of 2026-12-26):

	  on the left   a list of squares, one for each weapon, with its grey shape and its name; one that is not in the game
	                yet has a padlock and says "Locked"
	  beside each   a square a little smaller with a plus. It opens a row, scrolled sideways, with every look of that weapon,
	                each in the colour of its rarity
	  on the right  the look that is pressed, turning, with its name, its rarity, where it is found, and "Wear"

	A look (skin) changes nothing but the look. The server decides whether it may be worn (Services/WardrobeService).

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.ProfilePages.EquipmentPage
]]

local UI = script.Parent.Parent
local Kit = require(script.Parent.Kit)
local Icons = require(UI.Icons)
local SkinArt = require(UI.SkinArt)
local Theme = require(UI.Theme)

local EquipmentPage = {}

local C = Kit.Colour
local T = Kit.Text

local SIDE = 94 -- a weapon's square
local PLUS = 91 -- the one with the plus: "slightly smaller, 2 to 4 pixels, no more"
local LOOK = 85 -- one look in the row (its bar of scrolling runs under it)
local GAP = 10
local DETAIL = 286

local function find(ctx: Kit.Context): (any, any)
	local views = ctx.card.skins
	local weapon: any = nil
	local skin: any = nil
	for _, w in views do
		for _, s in w.skins do
			if s.id == ctx.state.skin then
				weapon, skin = w, s
			end
		end
	end
	if skin then
		return weapon, skin
	end
	for _, w in views do
		if w.id == ctx.state.weapon then
			weapon = w
		end
	end
	weapon = weapon or views[1]
	for _, s in weapon.skins do
		if s.worn then
			skin = s
		end
	end
	return weapon, skin
end

local function drawWeapon(parent: Instance, ctx: Kit.Context, weapon: any, order: number, chosenWeapon: any, chosenSkin: any)
	local row = Kit.holder(parent, UDim2.new(1, 0, 0, SIDE), { Order = order, Name = weapon.id })
	local open = ctx.state.open[weapon.id] == true and not weapon.locked

	-- the weapon
	local b = Kit.square(row, SIDE, 1, chosenWeapon ~= nil and chosenWeapon.id == weapon.id, function()
		ctx.state.weapon = weapon.id
		ctx.state.skin = weapon.worn
		ctx.redraw()
	end)
	b.Name = "Weapon"
	Icons.shape(weapon.icon, {
		Size = 60,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 7),
		Tint = if weapon.locked then Color3.fromRGB(70, 70, 74) else Color3.fromRGB(184, 186, 191),
		Parent = b,
	})
	Kit.words(b, weapon.name, T.Small, {
		Align = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -4),
		Role = Theme.Role.Strong,
		Colour = if weapon.locked then C.Faint else C.Words,
	})

	if weapon.locked then
		Icons.shape("lock", { Size = 30, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 37), Tint = Color3.fromRGB(196, 198, 202), Parent = b })
		local words = Kit.holder(row, UDim2.new(1, -(SIDE + GAP + 6), 1, 0), { Position = UDim2.fromOffset(SIDE + GAP + 6, 0) })
		Kit.words(words, "Locked", T.Strong, { Role = Theme.Role.Heading, Colour = C.Quiet, Position = UDim2.fromOffset(0, 18) })
		Kit.words(words, weapon.locked, T.Small, { Colour = C.Faint, Position = UDim2.fromOffset(0, 46), Fit = true })
		return
	end

	-- the plus
	local plus = Kit.square(row, PLUS, 2, false, function()
		ctx.state.open[weapon.id] = not open
		ctx.redraw()
	end)
	plus.Name = "Plus"
	plus.Position = UDim2.fromOffset(SIDE + GAP, (SIDE - PLUS) / 2)
	for i = 1, if open then 1 else 2 do
		local arm = Instance.new("Frame")
		arm.Name = "Arm" .. i
		arm.BorderSizePixel = 0
		arm.BackgroundColor3 = Color3.fromRGB(168, 170, 175)
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = if i == 1 then UDim2.fromOffset(34, 4) else UDim2.fromOffset(4, 34)
		arm.Parent = plus
	end

	local left = SIDE + GAP + PLUS + GAP
	if not open then
		local worn: any = nil
		for _, s in weapon.skins do
			if s.worn then
				worn = s
			end
		end
		local words = Kit.holder(row, UDim2.new(1, -(left + 6), 1, 0), { Position = UDim2.fromOffset(left + 6, 0), Name = "Closed" })
		if worn then
			Kit.words(words, worn.name, T.Strong, { Role = Theme.Role.Heading, Position = UDim2.fromOffset(0, 9), Fit = true })
			Kit.words(words, worn.rarity, T.Small, { Colour = Kit.rarityWords(worn.rarity), Role = Theme.Role.Strong, Position = UDim2.fromOffset(0, 37) })
		end
		Kit.words(words, ("%d of %d found"):format(weapon.owned, weapon.total), T.Small, { Colour = C.Quiet, Position = UDim2.fromOffset(0, 60) })
		return
	end

	-- every look of it, sideways: the ones that are theirs first, then the ones still out there
	local scroll = Kit.scroll(row, UDim2.new(1, -left, 1, 0), "X", ctx.keep, "skins_" .. weapon.id)
	scroll.Position = UDim2.fromOffset(left, 0)
	Kit.row(scroll, 8, Enum.VerticalAlignment.Top)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 3)
	pad.PaddingRight = UDim.new(0, 3)
	pad.PaddingTop = UDim.new(0, 2)
	pad.Parent = scroll
	for i, skin in weapon.skins do
		Kit.skinSquare(scroll, LOOK, if skin.owned then i else 100 + i, skin, {
			owned = skin.owned,
			worn = skin.worn,
			chosen = chosenSkin ~= nil and chosenSkin.id == skin.id,
		}, function()
			ctx.state.weapon = weapon.id
			ctx.state.skin = skin.id
			ctx.redraw()
		end)
	end
end

local function drawDetail(parent: Instance, ctx: Kit.Context, weapon: any, skin: any)
	local place = Kit.place(parent, UDim2.new(0, DETAIL, 1, 0), { Position = UDim2.new(1, -DETAIL, 0, 0), Name = "Detail" })
	if not weapon then
		return
	end
	if weapon.locked or not skin then
		Icons.shape(weapon.icon, { Size = 170, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Tint = Color3.fromRGB(64, 64, 68), Parent = place })
		Icons.shape("lock", { Size = 54, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), Tint = Color3.fromRGB(196, 198, 202), Parent = place })
		Kit.words(place, weapon.name, T.Large, { Role = Theme.Role.Heading, Align = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 226) })
		Kit.words(place, weapon.locked or "", T.Small, {
			Colour = C.Quiet,
			Align = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(14, 266),
			Size = UDim2.new(1, -28, 0, 0),
			Wrap = true,
		})
		return
	end

	-- the colour of its rarity glows a little behind it
	local r = Kit.rarity(skin.rarity)
	local stage = Kit.holder(place, UDim2.new(1, 0, 1, -196), { Name = "Stage" })
	local glow = Kit.holder(stage, UDim2.fromScale(1, 1), { Name = "Glow" })
	glow.BackgroundTransparency = 0
	glow.BackgroundColor3 = r.Colour
	Theme.corner(glow, UDim.new(0, 5))
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.86),
		NumberSequenceKeypoint.new(0.55, if skin.owned then 0.66 else 0.84),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = glow
	SkinArt.mount(skin.id, { Parent = stage, Turn = true, Dark = not skin.owned, Size = UDim2.new(1, -16, 1, -12), Position = UDim2.fromOffset(8, 8) })

	local words = Kit.holder(place, UDim2.new(1, -28, 0, 126), { Position = UDim2.new(0, 14, 1, -192), Name = "Words" })
	Kit.column(words, 3)
	Kit.words(words, skin.name, 23, { Role = Theme.Role.Heading, Order = 1, Fit = true })
	Kit.words(words, skin.rarity, T.Body, { Role = Theme.Role.Strong, Colour = Kit.rarityWords(skin.rarity), Order = 2 })
	Kit.words(words, skin.line, T.Small, { Colour = C.Quiet, Order = 3, Wrap = true })

	local foot = Kit.holder(place, UDim2.new(1, -28, 0, 44), { Position = UDim2.new(0, 14, 1, -56), Name = "Foot" })
	if skin.worn then
		Kit.words(foot, "You wear it now", T.Body, { Role = Theme.Role.Strong, Colour = C.Gold, Size = UDim2.fromScale(1, 1), Align = Enum.TextXAlignment.Center })
	elseif skin.owned then
		Kit.go(foot, "Wear", UDim2.fromScale(1, 1), function()
			ctx.act.wearSkin(skin.id)
		end)
	else
		-- where it is found, in place of the button
		local lock = Icons.shape("lock", { Size = 24, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Tint = C.Quiet, Parent = foot })
		if lock then
			lock.Name = "Lock"
		end
		local where = Kit.words(foot, skin.where, T.Body, { Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -34, 1, 0) })
		where.TextWrapped = true
	end
end

function EquipmentPage.draw(parent: Frame, ctx: Kit.Context)
	-- (the first time, the first weapon's row stands open: it shows what a plus is for)
	ctx.state.open = ctx.state.open or { [ctx.card.skins[1].id] = true }
	local weapon, skin = find(ctx)
	local list = Kit.scroll(parent, UDim2.new(1, -(DETAIL + 16), 1, 0), "Y", ctx.keep, "weapons")
	Kit.column(list, GAP)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 2)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = list
	for i, view in ctx.card.skins do
		drawWeapon(list, ctx, view, i, weapon, skin)
	end
	drawDetail(parent, ctx, weapon, skin)
end

return EquipmentPage
