--!strict
--[[
	InfoPage
	The first page of the profile: who the player is, how far they have come, and what waits for them.

	  who they are      the face, the name, the Company number, the rank, the title they wear
	  the level         with its experience, and the gold in the purse
	  the road          the eight prizes of the levels (configs/Experience.Milestones); one that waits has a green button
	  Renown, Might     what they are worth, and how hard they strike
	  the charm worn

	A prize is claimed in the lobby only (Server/Hub/HubInventoryService); in the castle the page says so.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.ProfilePages.InfoPage
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Kit = require(script.Parent.Kit)
local Icons = require(UI.Icons)
local ItemArt = require(UI.ItemArt)
local Theme = require(UI.Theme)
local Config = require(ReplicatedStorage.Shared.Config)

local InfoPage = {}

local C = Kit.Colour
local T = Kit.Text

local FACE = 124
local STOP = 150 -- the height of a prize of the road

local function drawWho(parent: Instance, ctx: Kit.Context, order: number)
	local c = ctx.card
	local place = Kit.place(parent, UDim2.new(1, 0, 0, FACE + 28), { Order = order, Name = "Who", Pad = 14 })

	-- the face
	local frame = Kit.place(place, UDim2.fromOffset(FACE, FACE), { Name = "Face" })
	local face = Instance.new("ImageLabel")
	face.Name = "Picture"
	face.BackgroundTransparency = 1
	face.Size = UDim2.fromScale(1, 1)
	face.Image = ctx.face or ""
	face.Parent = frame
	Theme.corner(face, UDim.new(0, 5))

	-- the names
	local names = Kit.holder(place, UDim2.new(0.5, -(FACE + 34), 1, 0), { Position = UDim2.fromOffset(FACE + 20, 0), Name = "Names" })
	Kit.column(names, 3)
	local who = c.account
	local me = Players.LocalPlayer
	local nick = if who.displayName ~= "" then who.displayName else me.DisplayName
	local user = if who.name ~= "" then who.name else me.Name
	Kit.words(names, nick, T.Large, { Role = Theme.Role.Heading, Order = 1, Fit = true, Name = "Nick" })
	Kit.words(names, "@" .. user, T.Small, { Colour = C.Quiet, Order = 2, Fit = true })
	if who.id ~= "" then
		Kit.words(names, "Company number " .. who.id, T.Small, { Colour = C.Quiet, Order = 3, Fit = true })
	end
	Kit.words(names, c.title, T.Strong, { Role = Theme.Role.Heading, Colour = C.Gold, Order = 4, Fit = true, Name = "Rank" })

	-- the level
	local level = Kit.holder(place, UDim2.new(0.5, 0, 1, 0), { Position = UDim2.fromScale(0.5, 0), Name = "Level" })
	Kit.column(level, 7)
	local top = Kit.holder(level, UDim2.new(1, 0, 0, 40), { Order = 1 })
	Kit.words(top, ("Level %d"):format(c.level), T.Figure, { Role = Theme.Role.Heading, Size = UDim2.new(0.55, 0, 1, 0) })
	local purse = Kit.holder(top, UDim2.new(0.45, 0, 1, 0), { Position = UDim2.fromScale(0.55, 0) })
	local amount = Kit.words(purse, Kit.thousands(c.gold), T.Strong, {
		Role = Theme.Role.Strong,
		Colour = Theme.Steel.Count,
		Align = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, -32, 1, 0),
	})
	amount.Name = "Purse"
	Icons.create("coin", { Size = 24, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Parent = purse })
	Kit.bar(level, c.xpFraction, C.Gold, 14, 2)
	Kit.words(
		level,
		if c.xpToNext > 0
			then ("%s experience to level %d"):format(Kit.thousands(math.ceil(c.xpToNext)), c.level + 1)
			else "The highest level there is",
		T.Small,
		{ Colour = C.Quiet, Order = 3 }
	)
	if c.nextTitle then
		Kit.words(level, ("Next rank: %s, at level %d"):format(c.nextTitle.name, c.nextTitle.level), T.Small, { Colour = C.Quiet, Order = 4 })
	end
end

-- What a prize is, in one line.
local function saysOf(stop: any): string
	local parts: { string } = {}
	for _, item in stop.items do
		table.insert(parts, item.name)
	end
	for _, skin in stop.skins do
		table.insert(parts, ("%s (%s)"):format(skin.name, skin.rarity))
	end
	if stop.title then
		table.insert(parts, ("the title “%s”"):format(stop.title))
	end
	if stop.gold > 0 then
		table.insert(parts, Kit.thousands(stop.gold) .. " gold")
	end
	return table.concat(parts, ", ")
end

local function drawStop(parent: Instance, ctx: Kit.Context, stop: any, index: number, count: number, chosen: boolean)
	local waits = stop.reached and not stop.claimed
	local b = Kit.square(parent, STOP, index, chosen, function()
		-- the whole square claims a prize that waits: a thumb needs more than a small button
		ctx.state.stop = stop.level
		if waits and ctx.hub then
			ctx.act.claimPrize(stop.level)
		else
			ctx.redraw()
		end
	end)
	b.Name = "Level" .. stop.level
	b.Size = UDim2.new(1 / count, -math.ceil(10 * (count - 1) / count), 0, STOP)

	Kit.words(b, tostring(stop.level), T.Strong, {
		Role = Theme.Role.Heading,
		Align = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 6),
		Colour = if stop.reached then C.Words else C.Quiet,
	})
	local picture = Kit.holder(b, UDim2.fromOffset(74, 74), { Position = UDim2.new(0.5, -37, 0, 34), Name = "Picture" })
	if #stop.skins > 0 then
		-- the finest of them: the first one written
		Kit.skinSquare(picture, 74, 1, stop.skins[1], { owned = stop.reached })
	elseif #stop.items > 0 then
		local art = ItemArt.mount(stop.items[1].id, { Parent = picture, Size = UDim2.fromScale(1, 1), Zoom = 1.2 })
		if not stop.reached then
			art.Ambient = Color3.fromRGB(52, 50, 48)
			art.LightColor = Color3.fromRGB(70, 68, 64)
		end
	else
		Icons.create("coin", { Size = 44, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = picture })
	end

	if waits then
		if ctx.hub then
			local go = Kit.go(b, "Claim", UDim2.new(1, -12, 0, 30), function()
				ctx.state.stop = stop.level
				ctx.act.claimPrize(stop.level)
			end)
			go.AnchorPoint = Vector2.new(0.5, 1)
			go.Position = UDim2.new(0.5, 0, 1, -6)
		else
			Kit.words(b, "Waits for you", T.Small, {
				Align = Enum.TextXAlignment.Center,
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 0, 1, -8),
				Colour = Theme.Color.GreenBright,
			})
		end
	else
		local away = stop.level - ctx.card.level
		Kit.words(b, if stop.claimed then "Yours" else ("in %d %s"):format(away, if away == 1 then "level" else "levels"), T.Small, {
			Align = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -8),
			Colour = if stop.claimed then C.Gold else C.Faint,
		})
	end
end

local function drawRoad(parent: Instance, ctx: Kit.Context, order: number)
	local c = ctx.card
	local head = Kit.holder(parent, UDim2.new(1, 0, 0, 28), { Order = order, Name = "RoadHead" })
	Kit.heading(head, "Prizes of your level")
	if c.nextReward then
		Kit.words(
			head,
			("The next is at level %d, %d %s away"):format(c.nextReward.level, c.nextReward.away, if c.nextReward.away == 1 then "level" else "levels"),
			T.Small,
			{ Colour = C.Quiet, Align = Enum.TextXAlignment.Right, Size = UDim2.fromScale(1, 1) }
		)
	end

	-- the one that is shown in words under the row: the pressed one, else the one that waits, else the next
	local shown: any = nil
	for _, stop in c.road do
		if stop.level == ctx.state.stop then
			shown = stop
		end
	end
	if not shown then
		for _, stop in c.road do
			if stop.reached and not stop.claimed then
				shown = stop
				break
			end
		end
	end
	if not shown then
		for _, stop in c.road do
			if not stop.reached then
				shown = stop
				break
			end
		end
	end
	shown = shown or c.road[#c.road]

	local row = Kit.holder(parent, UDim2.new(1, 0, 0, STOP), { Order = order + 1, Name = "Road" })
	Kit.row(row, 10)
	for i, stop in c.road do
		drawStop(row, ctx, stop, i, #c.road, shown ~= nil and stop.level == shown.level)
	end
	if shown then
		local use = if #shown.items > 0 and shown.items[1].use ~= "" then " " .. shown.items[1].use else ""
		local claim = if shown.reached and not shown.claimed and not ctx.hub then " Claim it in the lobby." else ""
		Kit.words(parent, ("Level %d: %s.%s%s"):format(shown.level, saysOf(shown), use, claim), T.Small, {
			Colour = C.Words,
			Order = order + 2,
			Wrap = true,
			Name = "Says",
		})
	end
end

local function drawTitles(parent: Instance, ctx: Kit.Context, order: number)
	local c = ctx.card
	Kit.heading(parent, "The title under your name", order)
	if #c.titles == 0 then
		Kit.words(parent, "You have none yet. Titles wait on the battle pass, and with the prizes of levels 70, 90 and 100.", T.Small, {
			Colour = C.Quiet,
			Order = order + 1,
			Wrap = true,
		})
		return
	end
	local row = Kit.holder(parent, UDim2.new(1, 0, 0, 0), { Order = order + 1, Name = "Titles", Grow = true })
	local list = Kit.row(row, 8)
	list.Wraps = true
	local function chip(name: string, title: string, chosen: boolean, i: number)
		local b = Kit.square(row, 40, i, chosen, function()
			ctx.act.wearTitle(title)
		end)
		b.Name = "Title" .. i
		b.AutomaticSize = Enum.AutomaticSize.X
		b.Size = UDim2.fromOffset(0, 40)
		local w = Kit.words(b, name, T.Body, { Colour = if chosen then C.Gold else C.Words, Size = UDim2.new(0, 0, 1, 0), Align = Enum.TextXAlignment.Center })
		w.AutomaticSize = Enum.AutomaticSize.X
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 14)
		pad.PaddingRight = UDim.new(0, 14)
		pad.Parent = w
	end
	chip("Your rank", "", c.wornTitle == nil, 1)
	for i, title in c.titles do
		chip(title.name, title.name, title.worn, i + 1)
	end
end

local function drawWorth(parent: Instance, ctx: Kit.Context, order: number)
	local c = ctx.card
	local row = Kit.holder(parent, UDim2.new(1, 0, 0, 158), { Order = order, Name = "Worth" })
	Kit.row(row, 12, Enum.VerticalAlignment.Top)
	local third = UDim2.new(1 / 3, -8, 1, 0)

	-- Renown
	local renown = Kit.place(row, third, { Order = 1, Name = "Renown", Pad = 14 })
	Kit.column(renown, 6)
	Kit.heading(renown, "Renown", 1)
	Kit.words(renown, Kit.thousands(c.renown.total), T.Figure, { Role = Theme.Role.Heading, Order = 2 })
	Kit.bar(renown, c.renown.total / math.max(1, c.renown.max), C.Gold, 10, 3)
	Kit.words(
		renown,
		if c.renown.nextTier
			then ("%s. %s more makes you %s."):format(c.renown.tier, Kit.thousands(c.renown.toNext or 0), c.renown.nextTier)
			else ("%s. There is no higher standing."):format(c.renown.tier),
		T.Small,
		{ Colour = C.Quiet, Order = 4, Wrap = true }
	)

	-- Might
	local might = Kit.place(row, third, { Order = 2, Name = "Might", Pad = 14 })
	Kit.column(might, 6)
	Kit.heading(might, "Might", 1)
	Kit.words(might, ("%s of %d"):format(Kit.plain(c.might.rating), c.might.maxRating), T.Figure, { Role = Theme.Role.Heading, Order = 2 })
	Kit.bar(might, c.might.rating / math.max(1, c.might.maxRating), Theme.Color.Bronze, 10, 3)
	Kit.words(
		might,
		if c.might.multiplier - 1 < 0.005
			then "Nothing is forged yet. The smith makes your blade strike harder."
			else ("You strike %s harder than with a fresh blade. The dead grow %s for it."):format(
				Kit.percent(c.might.multiplier - 1),
				Kit.percent(c.might.enemyGrowth)
			),
		T.Small,
		{ Colour = C.Quiet, Order = 4, Wrap = true }
	)

	-- the charm
	local charm = Kit.place(row, third, { Order = 3, Name = "Charm", Pad = 14 })
	Kit.heading(charm, "Charm")
	local item = c.charm and Config.get("Items")[c.charm]
	if item then
		ItemArt.mount(c.charm, { Parent = charm, Size = UDim2.fromOffset(76, 76), Position = UDim2.fromOffset(-4, 34), Zoom = 1.2 })
		local words = Kit.holder(charm, UDim2.new(1, -84, 1, -34), { Position = UDim2.fromOffset(84, 36) })
		Kit.column(words, 4)
		Kit.words(words, item.DisplayName, T.Body, { Role = Theme.Role.Strong, Order = 1, Wrap = true })
		Kit.words(words, item.Use or "", T.Small, { Colour = C.Quiet, Order = 2, Wrap = true })
	else
		Kit.words(charm, "You wear none. They come with the prizes of your level, and the chapel keeps them.", T.Small, {
			Colour = C.Quiet,
			Position = UDim2.fromOffset(0, 38),
			Wrap = true,
		})
	end
end

function InfoPage.draw(parent: Frame, ctx: Kit.Context)
	local scroll = Kit.scroll(parent, UDim2.fromScale(1, 1), "Y", ctx.keep, "info")
	local pad = Instance.new("UIPadding")
	pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 2)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = scroll
	Kit.column(scroll, 12)
	drawWho(scroll, ctx, 1)
	drawRoad(scroll, ctx, 10)
	drawWorth(scroll, ctx, 20)
	drawTitles(scroll, ctx, 30)
end

return InfoPage
