--!strict
--[[
	BlacksmithUI
	The forge screen: your weapons, what they hit for, and what the next level
	costs.

	Built around one question the player should be able to answer in a second —
	"is this worth my gold?" — so every row states the price and the exact damage
	it buys, side by side. No percentages, no hidden maths.

	(There was a second tab, ARMOUR, that said "nothing to fit yet": taken out on 2026-12-25. A player wears no armour in
	this game, only a shield, and a screen does not advertise what is not there.)

	Presentation only: the server decides every price and every purchase.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.BlacksmithUI
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local Components = require(script.Parent.Components)
local Icons = require(script.Parent.Icons)

local BlacksmithUI = {}

export type Entry = {
	id: string,
	name: string,
	level: number,
	maxLevel: number,
	maxed: boolean,
	damage: number,
	baseDamage: number,
	gain: number,
	cost: number,
	affordable: boolean,
	cooldown: number,
	range: number,
	invested: number,
	locked: boolean,
	requiredLevel: number,
}

export type State = { gold: number, playerLevel: number, stock: { Entry } }

local onUpgrade: ((weaponId: string) -> ())? = nil
local onClosed: (() -> ())? = nil

local screen: ScreenGui? = nil
local panel: Frame? = nil
local goldLabel: TextLabel? = nil
local levelLabel: TextLabel? = nil
local listFrame: Frame? = nil
local noticeLabel: TextLabel? = nil

--============================================================================
-- Rows
--============================================================================

local function clearList()
	local list = listFrame
	if not list then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function statLine(parent: Instance, order: number, text: string)
	Components.label({
		Name = "Stat",
		Text = text,
		TextSize = Theme.TextSize.Micro,
		TextColor = Theme.Color.SteelLight,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		Parent = parent,
	})
end

local function buildRow(entry: Entry, order: number)
	local row = Components.panel({
		Name = entry.id,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = order,
		Card = true,
		Parent = listFrame,
	})
	row.AutomaticSize = Enum.AutomaticSize.Y
	Theme.padding(row, 12)

	local columns = Instance.new("UIListLayout")
	columns.FillDirection = Enum.FillDirection.Horizontal
	columns.SortOrder = Enum.SortOrder.LayoutOrder
	columns.VerticalAlignment = Enum.VerticalAlignment.Center
	columns.Padding = UDim.new(0, 12)
	columns.Parent = row

	-- Left: the weapon and what it does.
	local details = Components.group({
		Name = "Details",
		Size = UDim2.new(1, -210, 0, 0),
		LayoutOrder = 1,
		Parent = row,
	})
	details.AutomaticSize = Enum.AutomaticSize.Y
	Components.list(details, 2, Enum.HorizontalAlignment.Left)

	Components.label({
		Name = "Name",
		Text = if entry.locked
			then ("%s   —   LOCKED"):format(entry.name:upper())
			else ("%s   +%d"):format(entry.name:upper(), entry.level),
		Role = Theme.Role.Heading,
		TextSize = Theme.TextSize.Small,
		TextColor = if entry.locked then Theme.Color.Muted else Theme.Color.GoldBright,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = details,
	})

	if entry.locked then
		statLine(details, 2, ("Requires level %d"):format(entry.requiredLevel))
	else
		statLine(details, 2, ("Damage %d      Speed %.2fs      Reach %d"):format(
			entry.damage,
			entry.cooldown,
			entry.range
		))
		statLine(details, 3, ("Forged at %d    ·    %d / %d    ·    %d gold invested"):format(
			entry.baseDamage,
			entry.level,
			entry.maxLevel,
			entry.invested or 0
		))
	end

	-- Right: the one decision.
	local action = Components.group({
		Name = "Action",
		Size = UDim2.fromOffset(196, 76),
		LayoutOrder = 2,
		Parent = row,
	})
	Components.list(action, 4)

	if entry.locked then
		Components.label({
			Name = "Gate",
			Text = "—",
			TextSize = Theme.TextSize.Body,
			TextColor = Theme.Color.Muted,
			LayoutOrder = 1,
			Parent = action,
		})
		return
	end

	if entry.maxed then
		Components.label({
			Name = "Maxed",
			Text = "FULLY FORGED",
			Role = Theme.Role.Heading,
			TextSize = Theme.TextSize.Micro,
			TextColor = Theme.Color.EmberBright,
			LayoutOrder = 1,
			Parent = action,
		})
		return
	end

	-- The gain goes ABOVE the button: what you get, then what it costs.
	Components.label({
		Name = "Gain",
		Text = ("+%d damage"):format(entry.gain),
		Role = Theme.Role.Heading,
		TextSize = Theme.TextSize.Micro,
		TextColor = Theme.Color.EmberBright,
		LayoutOrder = 1,
		Parent = action,
	})

	local button = Components.button({
		Name = "Upgrade",
		Text = tostring(entry.cost),
		Variant = if entry.affordable then "green" else "ghost",
		TextSize = Theme.TextSize.Small,
		Size = UDim2.fromOffset(190, 44),
		LayoutOrder = 2,
		Parent = action,
	})

	-- the price is a coin and a figure
	local priceLabel = button:FindFirstChild("Label")
	if priceLabel and priceLabel:IsA("TextLabel") then
		Icons.beside(priceLabel, "coin", 24)
	end

	if not entry.affordable then
		Components.setTextColor(button, Theme.Color.Muted)
	end

	button.Activated:Connect(function()
		if onUpgrade and entry.affordable then
			onUpgrade(entry.id)
		elseif not entry.affordable then
			BlacksmithUI.setNotice("Not enough gold.")
		end
	end)
end

--============================================================================
-- Build
--============================================================================

local function build(parent: ScreenGui)
	local root = Components.panel({
		Name = "ForgePanel",
		-- as tall as the screen allows (the stock scrolls), never taller than it needs to be
		Size = UDim2.new(0, 720, 0.94, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = parent,
	})

	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(480, 360)
	constraint.MaxSize = Vector2.new(820, 640)
	constraint.Parent = root

	Theme.padding(root, Theme.Size.Pad)
	Components.list(root, 10)
	Theme.shadow(root)

	-- the purse on one side, the player's level on the other, and the red X at the end
	goldLabel, levelLabel = Components.header(root, 1, "THE FORGE", function()
		BlacksmithUI.close()
	end)
	local purse = goldLabel :: TextLabel
	purse.TextColor3 = Theme.Color.GoldBright
	Icons.beside(purse, "coin", 26)
	Components.divider(root, 2)

	listFrame = Components.scroller(root, 3, 8) :: any

	noticeLabel = Components.label({
		Name = "Notice",
		Text = "",
		TextSize = Theme.TextSize.Small,
		TextColor = Theme.Color.EmberBright,
		LayoutOrder = 4,
		Parent = root,
	})
	;(noticeLabel :: TextLabel).Visible = false

	panel = root
	root.Visible = false
end

--============================================================================
-- API
--============================================================================

function BlacksmithUI.mount(handlers: { onUpgrade: (string) -> (), onClose: (() -> ())? })
	onUpgrade = handlers.onUpgrade
	onClosed = handlers.onClose

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "BlacksmithUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 19
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	screen = gui
	build(gui)
end

function BlacksmithUI.setState(state: State)
	if goldLabel then
		goldLabel.Text = tostring(state.gold)
	end
	if levelLabel then
		levelLabel.Text = ("LEVEL %d"):format(state.playerLevel)
	end
	clearList()
	for index, entry in state.stock do
		buildRow(entry, index)
	end
end

function BlacksmithUI.setNotice(message: string?)
	local label = noticeLabel
	if not label then
		return
	end
	label.Text = message or ""
	label.Visible = label.Text ~= "" -- (empty, its height belongs to the list)
end

function BlacksmithUI.open()
	local root = panel
	if not root then
		return
	end
	BlacksmithUI.setNotice(nil)
	root.Visible = true

	local scale = root:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = root
	scale.Scale = 0.94
	TweenService:Create(scale, Theme.Motion.Enter, { Scale = 1 }):Play()
end

function BlacksmithUI.close()
	if panel then
		panel.Visible = false
	end
	if onClosed then
		onClosed()
	end
end

function BlacksmithUI.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

return BlacksmithUI
