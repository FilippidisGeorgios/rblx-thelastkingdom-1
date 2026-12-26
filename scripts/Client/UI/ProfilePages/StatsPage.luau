--!strict
--[[
	StatsPage
	What the player has done, as six short ledgers side by side: the runs, the fighting, what was brought home, what was found,
	what their Renown is made of, and how far each weapon is forged. Every number is the server's (Server/Domain/PlayerCard).

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.ProfilePages.StatsPage
]]

local UI = script.Parent.Parent
local Kit = require(script.Parent.Kit)
local Theme = require(UI.Theme)

local StatsPage = {}

local C = Kit.Colour
local T = Kit.Text

type Line = { name: string, value: string, colour: Color3? }

local function ledger(parent: Instance, order: number, title: string): Frame
	local place = Kit.place(parent, UDim2.new(1 / 3, -8, 0, 0), { Order = order, Name = title, Grow = true, Pad = 14 })
	Kit.column(place, 2)
	Kit.heading(place, title, 0)
	return place
end

local function fill(place: Frame, lines: { Line })
	for i, l in lines do
		Kit.line(place, i, l.name, l.value, l.colour)
	end
end

function StatsPage.draw(parent: Frame, ctx: Kit.Context)
	local c = ctx.card
	local s, r, k = c.stats, c.record, c.collection
	local n = Kit.thousands

	local scroll = Kit.scroll(parent, UDim2.fromScale(1, 1), "Y", ctx.keep, "stats")
	local pad = Instance.new("UIPadding")
	pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 2)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = scroll
	Kit.column(scroll, 12)
	local function row(order: number): Frame
		local f = Kit.holder(scroll, UDim2.new(1, 0, 0, 0), { Order = order, Grow = true, Name = "Row" .. order })
		Kit.row(f, 12, Enum.VerticalAlignment.Top)
		return f
	end

	local first = row(1)
	fill(ledger(first, 1, "Runs"), {
		{ name = "Won", value = n(r.runsWon) },
		{ name = "Lost", value = n(r.runsWiped) },
		{ name = "Share won", value = if s.winRate then Kit.percent(s.winRate) else "none yet" },
		{ name = "Fastest victory", value = if s.fastestWinSeconds then Kit.duration(s.fastestWinSeconds) else "none yet" },
		{ name = "Areas cleared", value = n(s.chambersCleared) },
		{ name = "Deepest area", value = if s.deepestChamber > 0 then tostring(s.deepestChamber) else "none yet" },
		{ name = "Time in the castle", value = Kit.duration(s.playSeconds) },
	})
	fill(ledger(first, 2, "Fighting"), {
		{ name = "The dead put down", value = n(s.kills) },
		{ name = "Of them, the strong", value = n(s.eliteKills) },
		{ name = "Of them, the great", value = n(s.bossKills) },
		{ name = "Damage dealt", value = n(s.damageDealt) },
		{ name = "Helped a friend's blow", value = n(s.assists) },
		{ name = "Friends raised", value = n(s.revives) },
		{ name = "Times you fell", value = n(s.downs) },
	})
	fill(ledger(first, 3, "Brought home"), {
		{ name = "Gold in the purse", value = n(c.gold), colour = Theme.Steel.Count },
		{ name = "Gold in all", value = n(s.goldBanked), colour = Theme.Steel.Count },
		{ name = "Best run", value = n(r.bestRunGold), colour = Theme.Steel.Count },
		{ name = "Experience in all", value = n(c.totalXp) },
		{ name = "Deeds done", value = n(r.deeds) },
		{ name = "Pages copied", value = ("%d of %d"):format(k.pagesFound, k.pagesTotal) },
		{
			name = if k.starRaised then "The falling star" else "Shards on the altar",
			value = if k.starRaised then "raised" else ("%d of %d"):format(k.shardsLaid, k.shardsGoal),
		},
	})

	local second = row(2)
	-- what Renown is made of: every part has a ceiling
	local renown = Kit.place(second, UDim2.new(2 / 3, -4, 0, 0), { Order = 1, Name = "Renown", Grow = true, Pad = 14 })
	Kit.column(renown, 6)
	Kit.heading(renown, ("Renown: %s of %s"):format(n(c.renown.total), n(c.renown.max)), 0)
	Kit.words(renown, "Your standing, not your strength. Each part has a ceiling, so no single thing can make a name.", T.Small, { Colour = C.Quiet, Order = 1, Wrap = true })
	for i, part in c.renown.parts do
		local line = Kit.holder(renown, UDim2.new(1, 0, 0, 24), { Order = 1 + i, Name = part.id })
		Kit.words(line, part.label, T.Small, { Size = UDim2.new(0.3, 0, 1, 0), Colour = C.Quiet, Fit = true })
		local bar = Kit.holder(line, UDim2.new(0.48, 0, 0, 9), { Position = UDim2.new(0.3, 0, 0.5, -4) })
		Kit.bar(bar, part.points / math.max(1, part.max), C.Gold, 9)
		Kit.words(line, ("%s of %s"):format(n(part.points), n(part.max)), T.Small, { Size = UDim2.new(0.22, -8, 1, 0), Position = UDim2.new(0.78, 8, 0, 0), Align = Enum.TextXAlignment.Right })
	end

	local arms = ledger(second, 2, "At the forge")
	local lines: { Line } = {}
	local carried = {}
	for _, weapon in c.skins do
		carried[weapon.id] = not weapon.locked
	end
	for _, arm in c.arms do
		if not carried[arm.id] then
			continue -- a weapon that is not in the game yet (its Equipment square has a padlock)
		end
		table.insert(lines, {
			name = arm.name,
			value = if arm.locked then ("from level %d"):format(arm.requiredLevel) else ("%d of %d"):format(arm.level, arm.maxLevel),
			colour = if arm.locked then C.Faint else nil,
		})
	end
	fill(arms, lines)
end

return StatsPage
