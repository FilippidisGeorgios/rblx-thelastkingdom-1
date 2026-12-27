--!strict
--[[
	AlbumUi
	The player's own album, open on the screen (docs/systems/Album.md): a leather book, two cream pages, old brown pictures
	in their corners. One opening of the book for each chapter, with room for its three pictures; a last one for the whole
	story. What is not found is an empty place. A chapter that is whole has one green button: Watch.

	Large, few words, black on cream (2026-12-27, the developer: letters large, texts short, pictures before words).
	A picture that is clicked is held up before the eyes. The arrows at the edges (or the arrow keys) turn the page, the
	bordeaux X, E, or a click outside the book closes it.

	The art is ours: tools/ui/album.js. The numbers below are points of the book's own picture, 1600 x 1024.

	Location: StarterPlayerScripts.Client.UI.AlbumUi (a library, used by Controllers/AlbumController).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Components = require(script.Parent.Components)
local Sfx = require(script.Parent.Sfx)
local Theme = require(script.Parent.Theme)

local AlbumUi = {}

AlbumUi.ART = {
	open = "rbxassetid://129016761640074",
	empty = "rbxassetid://128229828546081",
	corners = "rbxassetid://133609534876522",
}
AlbumUi.ALL = "all" -- (Server/Domain/Album.ALL)

local INK = Color3.fromRGB(20, 16, 13)
local INK_SOFT = Color3.fromRGB(74, 58, 42)
local BOOK = Vector2.new(1600, 1024)
local TITLE = Font.new("rbxasset://fonts/families/Fondamento.json", Enum.FontWeight.Regular)
local WORDS = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular)

export type PictureView = { id: string, name: string, line: string, image: string, found: boolean }
export type ChapterView = { id: string, name: string, pictures: { PictureView }, found: number, whole: boolean, seen: boolean }
export type View = { chapters: { ChapterView }, found: number, total: number, whole: boolean, seenAll: boolean }

export type Handle = {
	gui: ScreenGui,
	open: (view: View) -> (),
	isOpen: () -> boolean,
	close: () -> (),
}

local function text(parent: Instance, name: string, words: string, font: Font, size: number, color: Color3, at: Vector2, box: Vector2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Position = UDim2.fromOffset(at.X, at.Y)
	t.Size = UDim2.fromOffset(box.X, box.Y)
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = color
	t.TextWrapped = true
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.LineHeight = 1.1
	t.Text = words
	t.ZIndex = 4
	t.Parent = parent
	return t
end

-- which opening the book falls open at: a scene not watched yet, else the chapter being collected
function AlbumUi.first(view: View): number
	if view.whole and not view.seenAll then
		return #view.chapters + 1
	end
	for i, c in view.chapters do
		if c.whole and not c.seen then
			return i
		end
	end
	for i, c in view.chapters do
		if not c.whole then
			return i
		end
	end
	return #view.chapters + 1
end

function AlbumUi.create(onWatch: (id: string) -> (), onClose: () -> ()): Handle
	local gui = Instance.new("ScreenGui")
	gui.Name = "AlbumUi"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local veil = Instance.new("TextButton")
	veil.Name = "Veil"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.new(0, 0, 0)
	veil.BackgroundTransparency = 0.3
	veil.AutoButtonColor = false
	veil.Text = ""
	veil.Parent = gui

	local book = Instance.new("ImageLabel")
	book.Name = "Book"
	book.AnchorPoint = Vector2.new(0.5, 0.5)
	book.Position = UDim2.fromScale(0.5, 0.5)
	book.Size = UDim2.fromOffset(BOOK.X, BOOK.Y)
	book.BackgroundTransparency = 1
	book.Image = AlbumUi.ART.open
	book.Active = true
	book.ZIndex = 2
	book.Parent = gui
	local scaler = Instance.new("UIScale")
	scaler.Parent = book

	local pages = Instance.new("Frame")
	pages.Name = "Pages"
	pages.BackgroundTransparency = 1
	pages.Size = UDim2.fromScale(1, 1)
	pages.ZIndex = 3
	pages.Parent = book

	-- a leaf of blank paper: what is seen while the page goes over
	local leaf = Instance.new("ImageLabel")
	leaf.Name = "Leaf"
	leaf.BackgroundTransparency = 1
	leaf.Image = AlbumUi.ART.open
	leaf.Visible = false
	leaf.ZIndex = 9
	leaf.Parent = book

	-- a picture held up before the eyes
	local large = Instance.new("TextButton")
	large.Name = "Large"
	large.Size = UDim2.fromScale(1, 1)
	large.BackgroundColor3 = Color3.new(0, 0, 0)
	large.BackgroundTransparency = 0.18
	large.AutoButtonColor = false
	large.Text = ""
	large.Visible = false
	large.ZIndex = 20
	large.Parent = gui
	local held = Instance.new("Frame")
	held.Name = "Held"
	held.AnchorPoint = Vector2.new(0.5, 0.5)
	held.Position = UDim2.fromScale(0.5, 0.5)
	held.Size = UDim2.fromOffset(BOOK.X, BOOK.Y)
	held.BackgroundTransparency = 1
	held.ZIndex = 21
	held.Parent = large
	local heldScale = Instance.new("UIScale")
	heldScale.Parent = held

	local function fit()
		local camera = Workspace.CurrentCamera
		if camera then
			local v = camera.ViewportSize
			local k = math.clamp(math.min(v.X * 0.965 / BOOK.X, v.Y * 0.94 / BOOK.Y), 0.25, 1.7)
			scaler.Scale, heldScale.Scale = k, k
		end
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	--======================================================================
	local view: View
	local at = 1
	local opened, openedAt = false, 0
	local turning = false

	local function lift(p: PictureView)
		held:ClearAllChildren()
		heldScale = Instance.new("UIScale")
		heldScale.Parent = held
		fit()
		local pic = Instance.new("ImageLabel")
		pic.Name = "Picture"
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromOffset(BOOK.X / 2, 412)
		pic.Size = UDim2.fromOffset(1040, 780)
		pic.BackgroundTransparency = 1
		pic.Image = p.image
		pic.ZIndex = 22
		pic.Parent = held
		local grow = Instance.new("UIScale")
		grow.Scale = 0.9
		grow.Parent = pic
		TweenService:Create(grow, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		local name = text(held, "Name", p.name, TITLE, 62, Theme.Color.Parchment, Vector2.new(BOOK.X / 2, 822), Vector2.new(1300, 74))
		local line = text(held, "Line", p.line, WORDS, 38, Theme.Color.Parchment, Vector2.new(BOOK.X / 2, 902), Vector2.new(1300, 100))
		name.ZIndex, line.ZIndex = 22, 22
		large.Visible = true
		Sfx.play("Pack", { volume = 0.4 })
	end

	local function picture(parent: Instance, p: PictureView, cx: number, cy: number, wide: number, turn: number)
		local tall = wide * 0.75
		local place = Instance.new("Frame")
		place.Name = "Place_" .. p.id
		place.AnchorPoint = Vector2.new(0.5, 0.5)
		place.Position = UDim2.fromOffset(cx, cy)
		place.Size = UDim2.fromOffset(wide, tall)
		place.BackgroundTransparency = 1
		place.Rotation = if p.found then turn else 0
		place.ZIndex = 4
		place.Parent = parent
		local function layer(name: string, image: string, over: number, z: number): ImageLabel
			local l = Instance.new("ImageLabel")
			l.Name = name
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5, 0.5)
			l.Size = UDim2.fromScale(over, over)
			l.BackgroundTransparency = 1
			l.Image = image
			l.ZIndex = z
			l.Parent = place
			return l
		end
		if not p.found then
			layer("Empty", AlbumUi.ART.empty, 1, 4)
			return
		end
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.Position = UDim2.fromOffset(4, 6)
		shade.Size = UDim2.new(1, 1, 1, 1)
		shade.BackgroundColor3 = Color3.fromRGB(40, 24, 10)
		shade.BackgroundTransparency = 0.68
		shade.BorderSizePixel = 0
		shade.ZIndex = 4
		shade.Parent = place
		layer("Print", p.image, 1, 5)
		layer("Corners", AlbumUi.ART.corners, 1.025, 6)
		local touch = Instance.new("TextButton")
		touch.Name = "Touch"
		touch.Size = UDim2.fromScale(1, 1)
		touch.BackgroundTransparency = 1
		touch.Text = ""
		touch.ZIndex = 7
		touch.Parent = place
		touch.Activated:Connect(function()
			if not turning then
				lift(p)
			end
		end)
	end

	local function watch(parent: Instance, id: string, words: string, y: number)
		local b = Components.button({
			Name = "Watch",
			Text = words,
			Variant = "confirm",
			TextSize = 38,
			Size = UDim2.fromOffset(330, 78),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(432, y),
			Parent = parent,
		})
		b.ZIndex = 5
		local label = b:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.ZIndex = 6
		end
		b.Activated:Connect(function()
			if opened and not turning then
				onWatch(id)
			end
		end)
	end

	local turn: (by: number) -> ()
	local function arrow(parent: Instance, name: string, glyph: string, x: number, by: number)
		local b = Instance.new("TextButton")
		b.Name = name
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromOffset(x, 512)
		b.Size = UDim2.fromOffset(74, 190)
		b.BackgroundTransparency = 1
		b.FontFace = WORDS
		b.Text = glyph
		b.TextSize = 104
		b.TextColor3 = INK_SOFT
		b.ZIndex = 8
		b.Parent = parent
		b.MouseEnter:Connect(function()
			b.TextColor3 = INK
		end)
		b.MouseLeave:Connect(function()
			b.TextColor3 = INK_SOFT
		end)
		b.Activated:Connect(function()
			turn(by)
		end)
	end

	-- the two pages of one opening, each in a frame of its own (they change one after the other as the leaf goes over)
	local function draw(n: number): (Frame, Frame)
		local function side(name: string): Frame
			local f = Instance.new("Frame")
			f.Name = name
			f.BackgroundTransparency = 1
			f.Size = UDim2.fromScale(1, 1)
			f.ZIndex = 3
			return f
		end
		local left, right = side("Left"), side("Right")
		local c = view.chapters[n]
		if c then
			text(left, "Title", c.name, TITLE, 84, INK, Vector2.new(432, 84), Vector2.new(640, 96))
			picture(left, c.pictures[1], 432, 418, 560, -1.1)
			text(left, "Line1", c.pictures[1].line, WORDS, 31, INK, Vector2.new(432, 656), Vector2.new(600, 84))
			picture(right, c.pictures[2], 1172, 254, 456, 0.9)
			text(right, "Line2", c.pictures[2].line, WORDS, 29, INK, Vector2.new(1172, 440), Vector2.new(640, 44))
			picture(right, c.pictures[3], 1172, 688, 456, -0.7)
			text(right, "Line3", c.pictures[3].line, WORDS, 29, INK, Vector2.new(1172, 874), Vector2.new(640, 44))
			if c.whole then
				watch(left, c.id, "Watch", 790)
			else
				local words = if view.found == 0
					then "The pictures are in the castle.\nTwo in every run. Listen for the lute."
					else ("%d of %d. The next one is in the castle."):format(c.found, #c.pictures)
				text(left, "Count", words, WORDS, 29, INK_SOFT, Vector2.new(432, 800), Vector2.new(600, 90))
			end
		else
			text(left, "Title", "The whole story", TITLE, 84, INK, Vector2.new(432, 220), Vector2.new(660, 96))
			if view.whole then
				text(left, "Line", "You were a child once.\nYou had a mother and a father.", WORDS, 35, INK, Vector2.new(432, 372), Vector2.new(620, 130))
				watch(left, AlbumUi.ALL, "Watch it all", 580)
			else
				local missing = view.total - view.found
				text(left, "Line", ("%d of %d pictures"):format(view.found, view.total), WORDS, 40, INK, Vector2.new(432, 380), Vector2.new(620, 60))
				text(left, "Count", if missing == 1 then "One is still in the castle." else ("%d are still in the castle."):format(missing), WORDS, 31, INK_SOFT, Vector2.new(432, 462), Vector2.new(620, 60))
			end
			local i = 0
			for _, chapter in view.chapters do
				for _, p in chapter.pictures do
					local col, row = i % 3, i // 3
					picture(right, p, 962 + col * 208, 176 + row * 224, 196, ((i * 37) % 5 - 2) * 0.6)
					i += 1
				end
			end
		end
		if n > 1 then
			arrow(left, "Back", "‹", 104, -1)
		end
		if n <= #view.chapters then
			arrow(right, "On", "›", 1498, 1)
		end
		return left, right
	end

	local function show(n: number)
		pages:ClearAllChildren()
		at = n
		local left, right = draw(n)
		left.Parent, right.Parent = pages, pages
	end

	-- The leaf goes over: it narrows toward the spine on one side and widens from it on the other.
	turn = function(by: number)
		local to = at + by
		if turning or not opened or to < 1 or to > #view.chapters + 1 then
			return
		end
		turning = true
		at = to
		Sfx.play("Pack", { volume = 0.55 })
		local oldLeft, oldRight = pages:FindFirstChild("Left") :: Frame, pages:FindFirstChild("Right") :: Frame
		local newLeft, newRight = draw(to)
		local forward = by > 0
		local function lay(rightSide: boolean, share: number)
			local x0, wide = if rightSide then 806 else 66, if rightSide then 728 else 728
			leaf.ImageRectOffset = Vector2.new(if rightSide then 850 else x0, 50)
			leaf.ImageRectSize = Vector2.new(if rightSide then 684 else 690, 916)
			local w = wide * share
			leaf.Position = UDim2.fromOffset(if rightSide then x0 else x0 + wide - w, 50)
			leaf.Size = UDim2.fromOffset(w, 916)
			local dark = 1 - 0.32 * (1 - share)
			leaf.ImageColor3 = Color3.new(dark, dark, dark)
		end
		lay(forward, 1)
		leaf.Visible = true
		if forward then
			oldRight:Destroy()
			newRight.Parent = pages
		else
			oldLeft:Destroy()
			newLeft.Parent = pages
		end
		task.spawn(function()
			local function run(rightSide: boolean, from: number, till: number)
				local t = 0
				while t < 1 do
					t = math.min(1, t + task.wait() / 0.17)
					local k = if from > till then t * t else 1 - (1 - t) ^ 2
					lay(rightSide, from + (till - from) * k)
				end
			end
			run(forward, 1, 0)
			run(not forward, 0, 1)
			if forward then
				oldLeft:Destroy()
				newLeft.Parent = pages
			else
				oldRight:Destroy()
				newRight.Parent = pages
			end
			leaf.Visible = false
			turning = false
		end)
	end

	local function close()
		if not opened then
			return
		end
		opened = false
		large.Visible = false
		gui.Enabled = false
		onClose()
	end

	-- (its own holder over the book: the pages are cleared, the way out is not)
	local out = Components.closeButton(book, close)
	out.AnchorPoint = Vector2.new(1, 0)
	out.Position = UDim2.fromOffset(BOOK.X - 8, 6)
	out.Size = UDim2.fromOffset(72, 72)
	out.ZIndex = 12
	local word = out:FindFirstChild("Label")
	if word and word:IsA("TextLabel") then
		word.TextSize = 36
		word.ZIndex = 13
	end

	-- beside the book is the way out, on the page is not (the picture under the hand does not stop a click: asked by its place)
	veil.Activated:Connect(function(input)
		local from, size = book.AbsolutePosition, book.AbsoluteSize
		local at = input.Position
		if at.X < from.X or at.Y < from.Y or at.X > from.X + size.X or at.Y > from.Y + size.Y then
			close()
		end
	end)
	large.MouseButton1Click:Connect(function()
		large.Visible = false
	end)
	UserInputService.InputBegan:Connect(function(input)
		if not opened or not gui.Enabled or os.clock() - openedAt < 0.3 then
			return
		end
		local key = input.KeyCode
		if large.Visible then
			if key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.ButtonA then
				large.Visible = false
			end
		elseif key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonB then
			close()
		elseif key == Enum.KeyCode.Right or key == Enum.KeyCode.ButtonR1 then
			turn(1)
		elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.ButtonL1 then
			turn(-1)
		end
	end)

	return {
		gui = gui,
		open = function(v)
			view = v
			fit()
			show(AlbumUi.first(v))
			opened, openedAt = true, os.clock()
			large.Visible = false
			gui.Enabled = true
			Sfx.play("Pack")
			book.Position = UDim2.fromScale(0.5, 0.54)
			TweenService:Create(book, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		end,
		isOpen = function()
			return opened
		end,
		close = close,
	}
end

return AlbumUi
