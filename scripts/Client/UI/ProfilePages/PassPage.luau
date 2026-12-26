--!strict
--[[
	PassPage
	The battle pass (configs/Pass, Server/Domain/Pass): the season, how far the player has come, and the road of its steps from
	left to right. Every step says what is on it before it is reached; one that is reached and not taken has a green button.

	It is free, it moves with every run, and nothing on it makes anybody stronger: the page says all three.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.ProfilePages.PassPage
]]

local UI = script.Parent.Parent
local Kit = require(script.Parent.Kit)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)

local PassPage = {}

local C = Kit.Colour
local T = Kit.Text

local HEAD = 128 -- the season, above the road
local HEAD_LOW = 70 -- the same on a low screen
local CARD = Vector2.new(142, 236) -- a step; where the window is high it grows, up to a third more
local CARD_LEAST = 196 -- its height on a phone
local PICTURE = 104
local GROW = 1.34
local GAP = 12

local function drawStep(parent: Instance, ctx: Kit.Context, step: any, card: Vector2, side: number)
	local waits = step.reached and not step.claimed
	local function claim()
		ctx.act.claimPass(step.step)
	end
	local b = Kit.square(parent, card.X, step.step, waits, if waits then claim else nil)
	b.Name = "Step" .. step.step
	b.Size = UDim2.fromOffset(card.X, card.Y)
	Kit.words(b, ("Step %d"):format(step.step), T.Body, {
		Role = Theme.Role.Heading,
		Align = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 8),
		Colour = if step.reached then C.Words else C.Quiet,
	})

	local picture = Kit.holder(b, UDim2.fromOffset(side, side), { Position = UDim2.new(0.5, -side / 2, 0, 38), Name = "Picture" })
	local name: string
	if #step.skins > 0 then
		Kit.skinSquare(picture, side, 1, step.skins[1], { owned = step.reached })
		name = step.skins[1].name
	elseif step.title then
		-- a title is a strip of parchment with nothing on it but the words: the words are under it
		local place = Kit.place(picture, UDim2.fromScale(1, 1), { Name = "Title" })
		Kit.words(place, "“" .. step.title .. "”", T.Body, {
			Role = Theme.Role.Heading,
			Align = Enum.TextXAlignment.Center,
			Colour = if step.reached then C.Gold else C.Faint,
			Size = UDim2.new(1, -12, 1, 0),
			Position = UDim2.fromOffset(6, 0),
			Wrap = false,
		}).TextWrapped = true
		name = "A title"
	else
		local coin = Icons.create("coin", { Size = 62, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = picture })
		local image = coin and coin:FindFirstChild("Image")
		if image and image:IsA("ImageLabel") and not step.reached then
			image.ImageColor3 = Color3.fromRGB(112, 110, 106) -- a step ahead is in the shade
		end
		name = ("%s gold"):format(Kit.thousands(step.gold))
	end
	local label = Kit.words(b, name, T.Small, {
		Align = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(6, 38 + side + 6),
		Size = UDim2.new(1, -12, 0, 40),
		Colour = if step.reached then C.Words else C.Quiet,
	})
	label.TextWrapped = true

	if waits then
		local go = Kit.go(b, "Claim", UDim2.new(1, -16, 0, 34), claim)
		go.AnchorPoint = Vector2.new(0.5, 1)
		go.Position = UDim2.new(0.5, 0, 1, -8)
	elseif step.claimed then
		Kit.words(b, "Yours", T.Body, {
			Align = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -10),
			Colour = C.Gold,
		})
	else
		Icons.shape("lock", { Size = 26, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Tint = C.Faint, Parent = b })
	end
end

function PassPage.draw(parent: Frame, ctx: Kit.Context)
	local p = ctx.card.pass
	-- on a low screen (a phone) the season says only what it must, and the steps get the rest of the height
	local low = ctx.height < HEAD + CARD.Y + 100
	local headHeight = if low then HEAD_LOW else HEAD
	local under = if low then 0 else 60 -- the words under the road
	local cardHeight = math.clamp(ctx.height - headHeight - 26 - under, CARD_LEAST, CARD.Y * GROW)
	local grow = cardHeight / CARD.Y
	local card = Vector2.new(math.floor(CARD.X * (1 + math.max(0, grow - 1) * 0.6)), math.floor(cardHeight))
	local side = math.min(card.X - 26, card.Y - (CARD.Y - PICTURE))
	Kit.column(parent, 12)

	local head = Kit.place(parent, UDim2.new(1, 0, 0, headHeight), { Order = 1, Name = "Season", Pad = if low then 10 else 14 })
	local ahead = if p.step >= p.steps
		then "You have walked the whole road."
		else ("%s of %s experience to step %d"):format(Kit.thousands(p.xpInto), Kit.thousands(p.xpPerStep), p.step + 1)
	Kit.words(head, p.name, if low then T.Strong else T.Large, { Role = Theme.Role.Heading, Size = UDim2.new(0.5, 0, 0, if low then 26 else 34), Fit = true })
	Kit.words(head, ("Step %d of %d"):format(p.step, p.steps), T.Strong, {
		Role = Theme.Role.Heading,
		Align = Enum.TextXAlignment.Right,
		Position = UDim2.fromScale(0.8, 0),
		Size = UDim2.new(0.2, 0, 0, if low then 26 else 34),
	})
	if not low then
		Kit.words(head, p.line, T.Small, { Colour = C.Quiet, Position = UDim2.fromOffset(0, 38), Fit = true })
	end
	local line = Kit.holder(head, UDim2.new(1, 0, 0, 14), { Position = UDim2.fromOffset(0, if low then 34 else 68) })
	Kit.bar(line, p.xpInto / math.max(1, p.xpPerStep), C.Gold, 14)
	Kit.words(head, ahead, T.Small, if low
		then { Colour = C.Quiet, Position = UDim2.fromScale(0.4, 0), Size = UDim2.new(0.38, 0, 0, 26), Align = Enum.TextXAlignment.Right }
		else { Colour = C.Quiet, Position = UDim2.fromOffset(0, 85) })

	-- the first time the page is opened it stands where the player stands
	if not ctx.keep.pass then
		local at = math.max(0, p.step - (if p.waiting > 0 then p.waiting else 1))
		ctx.keep.pass = Vector2.new(at * (card.X + GAP), 0)
	end
	local road = Kit.scroll(parent, UDim2.new(1, 0, 0, card.Y + 14), "X", ctx.keep, "pass")
	road.LayoutOrder = 2
	Kit.row(road, GAP, Enum.VerticalAlignment.Top)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 3)
	pad.PaddingRight = UDim.new(0, 3)
	pad.PaddingTop = UDim.new(0, 3)
	pad.Parent = road
	for _, step in p.road do
		drawStep(road, ctx, step, card, side)
	end

	if low then
		return
	end
	Kit.words(
		parent,
		"Every run takes you further, won or lost, by the same experience that raises your level. The road is free for everybody. What is on it is looks, titles and a little gold: nothing here makes you stronger.",
		T.Small,
		{ Colour = C.Quiet, Order = 3, Wrap = true }
	)
end

return PassPage
