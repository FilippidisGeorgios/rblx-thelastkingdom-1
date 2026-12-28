--!strict
--[[
	OpeningUI
	What lies over the picture while the opening film plays: the black before, between and after, the white of the well's
	light, the two bars of a film, the words small in the lower bar, and the name of the game at the end. No button: this
	film is not skipped (the developer, 2026-12-25).

	Everything is worked out from the second of the film (`draw(t)`), nothing runs by itself: a slow frame can never leave
	the words behind the picture.

	THE NAME is set letter by letter in the calligraphic gold of the loading screen; the letters come up from the middle
	outward and go on drifting apart, very slowly, while they stand.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.OpeningUI (used by Client/Controllers/OpeningController)
]]

local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local Theme = require(script.Parent.Theme)

local OpeningUI = {}

export type Handle = {
	draw: (t: number) -> (),
	destroy: () -> (),
}

local BLACK = Color3.new(0, 0, 0)
local DARK, BRIGHT = Color3.fromRGB(20, 10, 4), Color3.fromRGB(255, 240, 206)
local BAR = 0.11 -- each bar, a share of the screen's height
local LETTERS = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Bold)
local WORDS = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function frame(parent: Instance, name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = BLACK
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

-- How black the screen is at second `t`: 1 before the first picture and after the last, and in each picture's dips.
function OpeningUI.blackAt(cfg: any, t: number): number
	if t <= 0 then
		return 1
	end
	local function of(shot: any): number
		local into = if shot.dip[1] > 0 then 1 - smooth((t - shot.at - (shot.hold or 0)) / shot.dip[1]) else 0
		local out = if shot.dip[2] > 0 then 1 - smooth((shot.to - t) / shot.dip[2]) else 0
		return math.max(into, out)
	end
	for _, shot in cfg.Shots do
		if t >= shot.at and t < shot.to then
			return of(shot)
		end
	end
	if t >= cfg.Home.at and t < cfg.Home.to then
		return of(cfg.Home)
	end
	return 1
end

function OpeningUI.create(cfg: any): Handle
	local gui = Instance.new("ScreenGui")
	gui.Name = "OpeningUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 900 -- over everything but the loading screen
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("TLK_NoMouse", true)

	local black = frame(gui, "Black", 20)
	black.Size = UDim2.fromScale(1, 1)
	local white = frame(gui, "White", 19)
	white.Size = UDim2.fromScale(1, 1)
	white.BackgroundColor3 = Color3.fromRGB(226, 240, 250)
	white.BackgroundTransparency = 1
	for i, side in { "BarTop", "BarBottom" } do
		local bar = frame(gui, side, 21)
		bar.AnchorPoint = Vector2.new(0, i - 1)
		bar.Position = UDim2.fromScale(0, i - 1)
		bar.Size = UDim2.fromScale(1, BAR)
	end

	-- what an old lens does to every picture of the album too: darker toward the corners, a little grain
	local function over(name: string, id: string, z: number): ImageLabel
		local i = Instance.new("ImageLabel")
		i.Name = name
		i.BackgroundTransparency = 1
		i.Size = UDim2.fromScale(1, 1)
		i.Image = id
		i.ZIndex = z
		i.Parent = gui
		return i
	end
	local veil = over("Veil", cfg.Look.veil, 5)
	veil.ImageTransparency = cfg.Look.dark
	local grain = over("Grain", cfg.Look.grain, 6)
	grain.ScaleType = Enum.ScaleType.Tile
	grain.TileSize = UDim2.fromOffset(512, 512)
	grain.Size = UDim2.new(1, 512, 1, 512)
	grain.ImageTransparency = cfg.Look.rough
	-- the light behind the name
	local halo = over("Halo", cfg.Look.glow, 11)
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.ImageColor3 = Color3.fromRGB(255, 176, 92)
	halo.ImageTransparency = 1

	-- the words
	local said = Instance.new("TextLabel")
	said.Name = "Said"
	said.AnchorPoint = Vector2.new(0.5, 0.5)
	said.Position = UDim2.fromScale(0.5, 1 - BAR / 2)
	said.Size = UDim2.fromScale(0.92, BAR)
	said.BackgroundTransparency = 1
	said.FontFace = WORDS
	said.TextColor3 = Theme.Iron.Bone
	said.TextTransparency = 1
	said.TextWrapped = true
	said.Text = ""
	said.ZIndex = 22
	said.Parent = gui

	-- the name: a soft dark band behind it, its letters, a thin rule, the line under it
	local shade = frame(gui, "Shade", 10)
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.44)
	shade.Size = UDim2.fromScale(1, 0.5)
	shade.BackgroundTransparency = 1
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.25),
		NumberSequenceKeypoint.new(0.65, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = shade

	type Letter = { label: TextLabel, edge: UIStroke, at: number, late: number } -- at: from the middle, in ems
	local letters: { Letter } = {}
	local name: string = cfg.Title.text
	do
		local function wide(text: string): number
			local ask = Instance.new("GetTextBoundsParams")
			ask.Text = text
			ask.Font = LETTERS
			ask.Size = 100
			ask.Width = 1e5
			local ok, bounds = pcall(function()
				return TextService:GetTextBoundsAsync(ask)
			end)
			return if ok then bounds.X / 100 else #text * 0.6
		end
		local whole = wide(name)
		for i = 1, #name do
			local c = string.sub(name, i, i)
			if c ~= " " then
				local own = wide(c)
				local l = Instance.new("TextLabel")
				l.Name = "Letter"
				l.AnchorPoint = Vector2.new(0.5, 0.5)
				l.BackgroundTransparency = 1
				l.FontFace = LETTERS
				l.Text = c
				l.TextTransparency = 1
				l.ZIndex = 12
				Theme.metalText(l)
				local edge = Instance.new("UIStroke")
				edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
				edge.Color = Color3.fromRGB(20, 10, 4)
				edge.Transparency = 1
				edge.Parent = l
				l.Parent = gui
				local at = wide(string.sub(name, 1, i)) - own / 2 - whole / 2
				table.insert(letters, { label = l, edge = edge, at = at, late = math.abs(at) / whole })
			end
		end
	end
	local rule = frame(gui, "Rule", 12)
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.BackgroundColor3 = Theme.Color.Gold
	rule.BackgroundTransparency = 1
	local ends = Instance.new("UIGradient")
	ends.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	ends.Parent = rule
	local under = Instance.new("TextLabel")
	under.Name = "Under"
	under.AnchorPoint = Vector2.new(0.5, 0.5)
	under.BackgroundTransparency = 1
	under.FontFace = WORDS
	under.TextColor3 = Theme.Iron.Bone
	under.TextTransparency = 1
	under.Text = cfg.Title.sub
	under.ZIndex = 12
	under.Parent = gui

	-- a few words alone on the black
	local card = Instance.new("TextLabel")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.BackgroundTransparency = 1
	card.FontFace = LETTERS
	card.Text = cfg.Card.text
	card.TextTransparency = 1
	card.ZIndex = 23
	Theme.metalText(card)
	card.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local size = Vector2.zero
	local em = 60
	local function fit()
		size = gui.AbsoluteSize
		em = math.floor(math.clamp(math.min(size.Y * 0.15, size.X * 0.085), 24, 190))
		for _, l in letters do
			l.label.TextSize = em
			l.label.Size = UDim2.fromOffset(em * 1.6, em * 1.5)
			l.edge.Thickness = math.max(1, em / 48)
		end
		said.TextSize = math.floor(math.clamp(size.Y * 0.031, 14, 30))
		under.TextSize = math.floor(math.clamp(em * 0.27, 14, 40))
		card.TextSize = math.floor(em * 0.62)
		card.Size = UDim2.fromOffset(size.X * 0.9, em * 1.4)
		under.Size = UDim2.fromOffset(size.X * 0.9, under.TextSize * 1.8)
	end
	fit()
	local resized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local lineNow: any = nil
	local self = {} :: any

	function self.draw(t: number)
		black.BackgroundTransparency = 1 - OpeningUI.blackAt(cfg, t)
		local w = cfg.White
		white.BackgroundTransparency = 1 - (if t < w[2] then smooth((t - w[1]) / (w[2] - w[1])) ^ 1.6 else 1 - smooth((t - w[2]) / (w[3] - w[2])))

		local jump = math.floor(t * 14)
		grain.Position = UDim2.fromOffset(-((jump * 197) % 512), -((jump * 311) % 512))

		-- who speaks, and what
		local line: any = nil
		for _, l in cfg.Voice.Lines do
			if t >= (l.shown or l.at) - 0.1 and t < l.at + l.seconds + 0.45 then
				line = l
			end
		end
		if line ~= lineNow then
			lineNow = line
			said.Text = if line then line.text else ""
		end
		if line then
			said.TextTransparency = 1 - 0.92 * math.min(smooth((t - (line.shown or line.at) + 0.1) / 0.3), smooth((line.at + line.seconds + 0.45 - t) / 0.35))
		end

		local K = cfg.Card
		card.TextTransparency = 1 - 0.95 * math.min(smooth((t - K.at) / 0.6), smooth((K.to - t) / 0.5))

		-- the name
		local T = cfg.Title
		local on = t > T.at - 0.2 and t < T.to + 0.8
		if on or shade.BackgroundTransparency < 1 then
			local since = t - T.at
			local gone = 1 - smooth((t - T.to) / 0.7)
			shade.BackgroundTransparency = 1 - 0.62 * smooth(since / 0.9) * gone
			-- a gleam that runs along the letters, once, when they are all there
			local gleam = -9 + (since - 1.15) / 0.9 * 18
			halo.Position = UDim2.new(0.5, 0, 0.42, 0)
			halo.Size = UDim2.fromOffset(em * 13, em * 4.6)
			halo.ImageTransparency = 1 - 0.34 * smooth((since - 0.2) / 1.4) * gone
			local apart = 1 + 0.05 * math.clamp(since / (T.to - T.at), 0, 1.3)
			for _, l in letters do
				local here = smooth((since - l.late * 0.9) / 0.8) * gone
				l.label.Position = UDim2.new(0.5, l.at * em * apart, 0.42, (1 - smooth((since - l.late * 0.9) / 1)) * em * 0.06)
				l.label.TextTransparency = 1 - here
				local lit = math.exp(-((l.at - gleam) / 0.8) ^ 2)
				l.edge.Color = DARK:Lerp(BRIGHT, lit)
				l.edge.Transparency = 1 - (0.75 + 0.25 * lit) * here
			end
			local drawn = smooth((since - 0.5) / 1.1)
			rule.Position = UDim2.new(0.5, 0, 0.42, em * 0.78)
			rule.Size = UDim2.fromOffset(em * 5.4 * drawn, 2)
			rule.BackgroundTransparency = 1 - 0.8 * drawn * gone
			under.Position = UDim2.new(0.5, 0, 0.42, em * 0.78 + under.TextSize * 1.25)
			under.TextTransparency = 1 - 0.95 * smooth((since - 0.95) / 0.7) * gone
		end
	end

	function self.destroy()
		resized:Disconnect()
		gui:Destroy()
	end

	self.draw(-1)
	return self
end

return OpeningUI
