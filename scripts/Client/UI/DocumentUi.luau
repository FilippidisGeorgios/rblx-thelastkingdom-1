--!strict
--[[
	DocumentUi
	A page somebody wrote, laid on the screen: a letter, a roll, a picture, a map.

	A sheet of real-looking PAPYRUS (2026-12-27, the developer: "the letters are tiny, the paper cannot be read; black
	letters, cream paper, like a normal papyrus; far shorter texts, with points, air between the lines, much larger
	letters"). The sheet is one picture (tools/ui/paper.js). On it: a title, a few lines in black, each with room round it; a
	line that begins with "- " is a point of a list. A page may carry a picture above its words.

	`show` lays a whole picture down with no words of ours on it (the map of the Catacombs, which is drawn on its own sheet).

	It closes on the button, on E or Escape, on a click anywhere outside it, and when one has walked away from where it was opened. It never
	pauses the world.

	Location: StarterPlayerScripts.Client.UI.DocumentUi (a library).
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)
local Sfx = require(script.Parent.Sfx)

local DocumentUi = {}

DocumentUi.PAPYRUS = "rbxassetid://131465160666280"

local INK = Color3.fromRGB(20, 16, 13)
local INK_SOFT = Color3.fromRGB(74, 58, 42)

-- the sheet is drawn at this size and scaled to the screen: no taller than this share of it
local PAGE = Vector2.new(640, 800)
local SHARE = 0.9
local LEAVE = 9 -- studs: so far from where it was opened it is put down by itself

local TITLE, BODY, SIGN = 62, 46, 36

export type Page = {
	title: string?,
	sign: string?,
	lines: { string }?,
	picture: string?, -- an image id, laid above the words
	pictureAspect: number?,
	keep: boolean?, -- it goes with the reader (an old picture): the words under it say so
}

export type Handle = {
	gui: ScreenGui,
	sheet: GuiObject, -- the sheet itself, for something that falls upon it (Shared/Fear/Frights/ReadsWithYou)
	open: (page: Page) -> (),
	show: (image: string, aspect: number) -> (),
	isOpen: () -> boolean,
	close: () -> (),
	destroy: () -> (),
}

local function label(parent: Instance, name: string, text: string, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.TextColor3 = color
	t.TextSize = size
	t.Text = text
	t.TextWrapped = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.ZIndex = 6
	t.Parent = parent
	return t
end

function DocumentUi.create(): Handle
	local gui = Instance.new("ScreenGui")
	gui.Name = "DocumentUi"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- The veil: a click on it closes the page.
	local veil = Instance.new("TextButton")
	veil.Name = "Veil"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	veil.BackgroundTransparency = 0.35
	veil.AutoButtonColor = false
	veil.Text = ""
	veil.Parent = gui

	local page = Instance.new("ImageLabel")
	page.Name = "Page"
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromOffset(PAGE.X, PAGE.Y)
	page.BackgroundTransparency = 1
	page.Image = DocumentUi.PAPYRUS
	page.Active = true -- a click on the sheet is not a click outside it
	page.ZIndex = 2
	page.Parent = gui

	local scaler = Instance.new("UIScale")
	scaler.Parent = page
	local function fit()
		local camera = workspace.CurrentCamera
		if camera then
			local view = camera.ViewportSize
			local size = page.Size
			scaler.Scale = math.clamp(math.min(view.Y * SHARE / size.Y.Offset, view.X * 0.94 / size.X.Offset), 0.35, 1.35)
		end
	end
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	local content = Instance.new("Frame")
	content.Name = "Writing"
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(66, 58)
	content.Size = UDim2.new(1, -132, 1, -104)
	content.ZIndex = 6
	content.Parent = page

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Size = UDim2.new(1, 0, 1, -52)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 4
	body.ScrollBarImageColor3 = INK_SOFT
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ZIndex = 6
	body.Parent = content

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 20)
	list.Parent = body

	local fold = Instance.new("TextButton")
	fold.Name = "Fold"
	fold.AnchorPoint = Vector2.new(0.5, 1)
	fold.Position = UDim2.new(0.5, 0, 1, 6)
	fold.Size = UDim2.fromOffset(260, 44)
	fold.BackgroundTransparency = 1
	fold.Text = "Put it back"
	fold.TextSize = 29
	fold.TextColor3 = Theme.Color.BordeauxLight -- (a way out is bordeaux, everywhere)
	fold.Font = Enum.Font.Fondamento
	fold.ZIndex = 7
	fold.Parent = content

	--==========================================================================
	local opened = false
	local openedAt = 0
	local handle: Handle

	local function rise(tilt: number)
		fit()
		opened = true
		openedAt = os.clock()
		gui.Enabled = true
		page.Rotation = tilt
		page.Position = UDim2.fromScale(0.5, 0.545)
		Sfx.play("Pack")
		TweenService:Create(page, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, 0.5),
		}):Play()
	end

	local function close()
		if not opened then
			return
		end
		opened = false
		TweenService:Create(page, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(0.5, 0.53),
		}):Play()
		task.delay(0.17, function()
			if not opened then
				gui.Enabled = false
			end
		end)
	end

	local function clear()
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	handle = {
		gui = gui,
		sheet = page,

		open = function(what)
			clear()
			page.Image = DocumentUi.PAPYRUS
			page.Size = UDim2.fromOffset(PAGE.X, PAGE.Y)
			body.Visible = true
			body.CanvasPosition = Vector2.zero
			local order = 0
			local function row(inst: GuiObject)
				order += 1
				inst.LayoutOrder = order
			end

			if what.title and what.title ~= "" then
				local t = label(body, "Title", what.title, TITLE, INK)
				t.Font = Enum.Font.Fondamento
				t.AutomaticSize = Enum.AutomaticSize.Y
				t.Size = UDim2.new(1, -8, 0, 0)
				row(t)
			end
			if what.picture then
				local aspect = what.pictureAspect or 4 / 3
				local wide = 440
				local holder = Instance.new("Frame")
				holder.Name = "Picture"
				holder.BackgroundTransparency = 1
				holder.Size = UDim2.new(1, -8, 0, wide / aspect)
				holder.ZIndex = 6
				holder.Parent = body
				local pic = Instance.new("ImageLabel")
				pic.AnchorPoint = Vector2.new(0.5, 0)
				pic.Position = UDim2.fromScale(0.5, 0)
				pic.Size = UDim2.fromOffset(wide, wide / aspect)
				pic.BackgroundTransparency = 1
				pic.Image = what.picture
				pic.ZIndex = 6
				pic.Parent = holder
				row(holder)
			end
			for i, line in what.lines or {} do
				if line ~= "" then
					local point = string.match(line, "^%-%s+(.+)$")
					local holder = Instance.new("Frame")
					holder.Name = "Line"
					holder.BackgroundTransparency = 1
					holder.Size = UDim2.new(1, -8, 0, 0)
					holder.AutomaticSize = Enum.AutomaticSize.Y
					holder.ZIndex = 6
					holder.Parent = body
					row(holder)
					local t = label(holder, "Text", point or line, BODY, INK)
					t.FontFace = Font.fromEnum(Enum.Font.Merriweather)
					t.LineHeight = 1.12
					t.AutomaticSize = Enum.AutomaticSize.Y
					if point then
						t.Position = UDim2.fromOffset(36, 0)
						t.Size = UDim2.new(1, -36, 0, 0)
						-- a drop of ink
						local dot = Instance.new("Frame")
						dot.Name = "Point"
						dot.AnchorPoint = Vector2.new(0.5, 0.5)
						dot.Position = UDim2.fromOffset(12, math.floor(BODY * 0.72))
						dot.Size = UDim2.fromOffset(12, 12)
						dot.BackgroundColor3 = INK
						dot.BorderSizePixel = 0
						dot.ZIndex = 6
						dot.Parent = holder
						local round = Instance.new("UICorner")
						round.CornerRadius = UDim.new(1, 0)
						round.Parent = dot
					else
						t.Size = UDim2.new(1, 0, 0, 0)
					end
					-- the lines come up one after another, as a reader's eye finds them
					t.TextTransparency = 1
					TweenService:Create(t, TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, false, 0.07 * i), { TextTransparency = 0 }):Play()
				end
			end
			if what.sign and what.sign ~= "" then
				local t = label(body, "Sign", what.sign, SIGN, INK_SOFT)
				t.Font = Enum.Font.Fondamento
				t.TextXAlignment = Enum.TextXAlignment.Right
				t.AutomaticSize = Enum.AutomaticSize.Y
				t.Size = UDim2.new(1, -14, 0, 0)
				row(t)
			end
			fold.Position = UDim2.new(0.5, 0, 1, 6)
			fold.Text = if what.keep then "Keep it" else "Put it back"
			fold.TextColor3 = if what.keep then Theme.Color.GreenTop else Theme.Color.BordeauxLight
			rise((math.random() - 0.5) * 1.6)
		end,

		show = function(image, aspect)
			clear()
			body.Visible = false
			page.Image = image
			page.Size = UDim2.fromOffset(PAGE.Y * aspect, PAGE.Y)
			-- under the sheet: nothing may lie on what is drawn
			fold.Position = UDim2.new(0.5, 0, 1, 86)
			fold.Text = "Put it back"
			fold.TextColor3 = Theme.Color.Parchment
			rise(0)
		end,

		isOpen = function()
			return opened
		end,

		close = close,

		destroy = function()
			gui:Destroy()
		end,
	}

	-- Whoever walks on has put it down: a page that is still before the eyes twenty steps farther hides the way (30 Dec 2026).
	task.spawn(function()
		local from: Vector3? = nil
		while gui.Parent do
			task.wait(0.2)
			local character = Players.LocalPlayer.Character
			local root = character and character.PrimaryPart
			if not (opened and root) then
				from = nil
			elseif not from then
				from = root.Position
			elseif (root.Position - from).Magnitude > LEAVE then
				close()
			end
		end
	end)

	veil.MouseButton1Click:Connect(close)
	fold.MouseButton1Click:Connect(close)
	UserInputService.InputBegan:Connect(function(input, _processed)
		-- (the E that opened it is still going down)
		if opened and os.clock() - openedAt > 0.25 and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.E) then
			close()
		end
	end)

	return handle
end

return DocumentUi
