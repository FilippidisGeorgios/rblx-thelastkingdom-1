--!strict
--[[
	DeathUi
	What you see when you have fallen (docs/systems/DeathSystem.md). The colour goes out of the world and the dark comes
	in from the edges; on the LEFT, on a leather page, the names of the party, a skull and a line through each who is
	down; on the right the ways on, each with its key and one plain line of what it means:

	    1  GET UP           your gold, the last camp                       green
	    2  WAIT FOR A FRIEND  (only when somebody is still standing)        brass
	    3  LEAVE THE RUN     asks once more before it does it               burgundy

	and under them the time you have to decide. While you wait the dark draws back and the picture is a friend's
	(ViewController.watch); when somebody stands by you a bar fills.

	The living have two small things of this file as well: the skull that hangs over a fallen friend, and the line that
	says what to do about it (`DeathUi.friends`).

	Location: StarterPlayerScripts.Client.UI.DeathUi (a library: Controllers/DeathController runs it).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Components = require(script.Parent.Components)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local DeathUi = {}

export type Row = { userId: number, name: string, status: string }
export type Down = { gold: number, cost: number, canAfford: boolean, canWait: boolean, seconds: number }

export type Screen = {
	party: (rows: { Row }) -> (),
	waiting: (friend: string?) -> (), -- the ways on fold away; `friend` is who the picture follows
	lifting: (name: string?, seconds: number?) -> (),
	say: (text: string) -> (), -- a word under the buttons ("Not enough gold")
	press: (index: number) -> (), -- as if the button with that number was pressed
	black: () -> (), -- the run is over: everything of ours goes, the dark stays for the card that follows
	close: () -> (),
}

local INK = Color3.fromRGB(226, 214, 188)
local QUIET = Color3.fromRGB(150, 138, 118)
local STATUS = {
	Alive = { text = "still standing", color = Color3.fromRGB(176, 190, 160) },
	Down = { text = "down", color = Color3.fromRGB(196, 120, 110) },
	Waiting = { text = "waits for a friend", color = Color3.fromRGB(196, 150, 110) },
	Left = { text = "has left", color = QUIET },
}

local function tween(object: Instance, seconds: number, goal: { [string]: any }): Tween
	local t = TweenService:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function text(parent: Instance, words: string, size: number, color: Color3, role: string): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = words
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Parent = parent
	Theme.applyFont(l, role)
	return l
end

-- Everything in here is laid out for a screen 900 high and scaled to the one there is.
local function fitted(parent: ScreenGui): (Frame, RBXScriptConnection?)
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundTransparency = 1
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = stage
	local camera = Workspace.CurrentCamera
	local function fit()
		local v = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local s = math.clamp(math.min(v.Y / 900, v.X / 1200), 0.42, 1.5)
		scale.Scale = s
		stage.Size = UDim2.fromOffset(v.X / s, v.Y / s)
	end
	fit()
	return stage, if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) else nil
end

--==========================================================================
-- You are down
--==========================================================================
function DeathUi.open(down: Down, place: string?, choose: (choice: string) -> ()): Screen
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeathUi"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 60
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- the colour goes out of the world
	local drain = Instance.new("ColorCorrectionEffect")
	drain.Name = "TLK_DeathDrain"
	drain.Parent = Lighting
	tween(drain, 2.2, { Saturation = -0.92, Contrast = 0.1, Brightness = -0.03 })

	-- the dark comes in from the edges
	local veil = Instance.new("Frame")
	veil.Name = "Veil"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.new(0, 0, 0)
	veil.BackgroundTransparency = 1
	veil.BorderSizePixel = 0
	veil.Parent = gui
	local edges: { Frame } = {}
	for i = 1, 4 do
		local f = Instance.new("Frame")
		f.Name = "Edge" .. i
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.BackgroundTransparency = 1
		f.Size = if i <= 2 then UDim2.fromScale(0.55, 1) else UDim2.fromScale(1, 0.5)
		f.AnchorPoint = if i == 2 then Vector2.new(1, 0) elseif i == 4 then Vector2.new(0, 1) else Vector2.zero
		f.Position = if i == 2 then UDim2.fromScale(1, 0) elseif i == 4 then UDim2.fromScale(0, 1) else UDim2.fromScale(0, 0)
		local g = Instance.new("UIGradient")
		g.Rotation = if i == 1 then 0 elseif i == 2 then 180 elseif i == 3 then 90 else 270
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		f.Parent = gui
		table.insert(edges, f)
	end
	local function shade(middle: number, edge: number, seconds: number)
		tween(veil, seconds, { BackgroundTransparency = 1 - middle })
		for _, f in edges do
			tween(f, seconds, { BackgroundTransparency = 1 - edge })
		end
	end
	shade(0.16, 0.8, 2.4)

	local stage, fitting = fitted(gui)
	local all = Instance.new("CanvasGroup")
	all.Name = "All"
	all.Size = UDim2.fromScale(1, 1)
	all.BackgroundTransparency = 1
	all.GroupTransparency = 1
	all.Parent = stage

	-- the words
	local title = text(all, "YOU HAVE FALLEN", 58, INK, Theme.Role.Heading)
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0.13, 0)
	title.Size = UDim2.fromOffset(1000, 70)
	title.TextXAlignment = Enum.TextXAlignment.Center
	-- bone, not gold: gold is for what is won
	title.TextColor3 = Color3.new(1, 1, 1)
	local bone = Instance.new("UIGradient")
	bone.Color = ColorSequence.new(Color3.fromRGB(238, 230, 212), Color3.fromRGB(128, 120, 108))
	bone.Rotation = 90
	bone.Parent = title
	local under = text(all, place or "", 26, QUIET, Theme.Role.Body)
	under.AnchorPoint = Vector2.new(0.5, 0)
	under.Position = UDim2.new(0.5, 0, 0.13, 72)
	under.Size = UDim2.fromOffset(1000, 34)
	under.TextXAlignment = Enum.TextXAlignment.Center

	-- the party, on the left
	local page = Instance.new("Frame")
	page.Name = "Party"
	page.BackgroundTransparency = 1
	page.Position = UDim2.new(0.07, 0, 0.36, 0)
	page.Size = UDim2.fromOffset(380, 150)
	page.Parent = all
	Theme.leatherPage(page, 40, 0)
	local head = text(page, "THE PARTY", 24, Theme.Color.Gold, Theme.Role.Heading)
	head.Position = UDim2.fromOffset(36, 26)
	head.Size = UDim2.new(1, -72, 0, 30)
	head.ZIndex = 3
	local names = Instance.new("Frame")
	names.BackgroundTransparency = 1
	names.Position = UDim2.fromOffset(36, 66)
	names.Size = UDim2.new(1, -72, 1, -90)
	names.ZIndex = 3
	names.Parent = page
	local struck: { [number]: boolean } = {}
	local function party(rows: { Row })
		names:ClearAllChildren()
		page.Size = UDim2.fromOffset(380, 96 + 58 * math.max(1, #rows))
		for i, row in rows do
			local line = Instance.new("Frame")
			line.BackgroundTransparency = 1
			line.Position = UDim2.fromOffset(0, (i - 1) * 58)
			line.Size = UDim2.new(1, 0, 0, 52)
			line.ZIndex = 3
			line.Parent = names
			local fallen = row.status == "Down" or row.status == "Waiting"
			if fallen then
				local skull = Icons.create("skull", { Size = 38, Position = UDim2.fromOffset(4, 5), Parent = line })
				if skull then
					for _, d in skull:GetDescendants() do
						if d:IsA("GuiObject") then
							d.ZIndex = 4
						end
					end
				end
			else
				local face = Instance.new("ImageLabel")
				face.Position = UDim2.fromOffset(2, 3)
				face.Size = UDim2.fromOffset(42, 42)
				face.BackgroundColor3 = Theme.Iron.Black
				face.BorderSizePixel = 0
				face.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(math.max(1, row.userId))
				face.ImageTransparency = if row.status == "Left" then 0.6 else 0
				face.ZIndex = 4
				face.Parent = line
				Theme.corner(face, UDim.new(0, 4))
			end
			local mine = row.userId == Players.LocalPlayer.UserId
			local name = text(line, row.name, 26, if fallen then QUIET elseif mine then Theme.Color.Cream else INK, Theme.Role.Strong)
			name.Position = UDim2.fromOffset(58, 0)
			name.Size = UDim2.new(1, -58, 0, 30)
			name.TextWrapped = false
			name.TextTruncate = Enum.TextTruncate.AtEnd
			name.ZIndex = 4
			local how = STATUS[row.status] or STATUS.Alive
			local state = text(line, how.text, 19, how.color, Theme.Role.Body)
			state.Position = UDim2.fromOffset(58, 28)
			state.Size = UDim2.new(1, -58, 0, 22)
			state.ZIndex = 4
			if fallen then
				-- the line through the name: drawn once, as it is learnt
				local rule = Instance.new("Frame")
				rule.BackgroundColor3 = Color3.fromRGB(150, 40, 46)
				rule.BorderSizePixel = 0
				rule.AnchorPoint = Vector2.new(0, 0.5)
				rule.Position = UDim2.new(0, -4, 0.5, 2)
				rule.ZIndex = 5
				rule.Rotation = -1.2
				rule.Parent = name
				task.defer(function()
					-- (TextBounds is in the screen's pixels, sizes in the stage's)
					local shown = math.max(0.1, line.AbsoluteSize.X / 308)
					local wide = math.min(name.TextBounds.X / shown, 250) + 10
					if struck[row.userId] then
						rule.Size = UDim2.fromOffset(wide, 3)
					else
						struck[row.userId] = true
						rule.Size = UDim2.fromOffset(0, 3)
						tween(rule, 0.7, { Size = UDim2.fromOffset(wide, 3) })
					end
				end)
			else
				struck[row.userId] = nil
			end
		end
	end

	-- the ways on, on the right
	local ways = Instance.new("Frame")
	ways.Name = "Ways"
	ways.BackgroundTransparency = 1
	ways.AnchorPoint = Vector2.new(1, 0)
	ways.Position = UDim2.new(0.93, 0, 0.36, 0)
	ways.Size = UDim2.fromOffset(470, 420)
	ways.Parent = all
	local word = text(ways, "", 21, Color3.fromRGB(214, 150, 120), Theme.Role.Body)

	type Way = { key: number, button: TextButton, note: TextLabel, act: () -> () }
	local list: { Way } = {}
	local closed = false
	local y = 0
	local function way(key: number, label: string, variant: string, note: string, act: () -> ()): Way
		local button = Components.button({
			Name = "Way" .. key,
			Text = label,
			Variant = variant,
			Size = UDim2.fromOffset(470, 58),
			Position = UDim2.fromOffset(0, y),
			TextSize = 28,
			Parent = ways,
		})
		local cap = text(button, tostring(key), 18, Theme.Iron.Bone, Theme.Role.Strong)
		cap.Size = UDim2.fromOffset(26, 26)
		cap.Position = UDim2.new(0, 14, 0.5, 0)
		cap.AnchorPoint = Vector2.new(0, 0.5)
		cap.TextXAlignment = Enum.TextXAlignment.Center
		cap.BackgroundColor3 = Theme.Iron.Black
		cap.BackgroundTransparency = 0.25
		cap.ZIndex = 5
		Theme.corner(cap, UDim.new(0, 4))
		local under2 = text(ways, note, 20, QUIET, Theme.Role.Body)
		under2.Position = UDim2.fromOffset(4, y + 62)
		under2.Size = UDim2.fromOffset(462, 44)
		under2.TextYAlignment = Enum.TextYAlignment.Top
		y += 108
		local made: Way = { key = key, button = button, note = under2, act = act }
		button.Activated:Connect(function()
			if not closed then
				act()
			end
		end)
		table.insert(list, made)
		return made
	end

	way(
		1,
		"GET UP",
		if down.canAfford then "confirm" else "ghost",
		if down.cost <= 0
			then "You wake at the last camp. It is free."
			elseif down.canAfford then ("%d of your %d gold. You wake at the last camp."):format(down.cost, down.gold)
			else ("It takes %d gold and you have %d."):format(down.cost, down.gold),
		function()
			choose("Revive")
		end
	)
	if down.canWait then
		way(2, "WAIT FOR A FRIEND", "gold", "Somebody stands by you, and you get up where you lie.", function()
			choose("Wait")
		end)
	end
	local sure = false
	local leave: Way
	leave = way(if down.canWait then 3 else 2, "LEAVE THE RUN", "exit", "You take home a quarter of the gold you found here.", function()
		if sure then
			choose("Lobby")
			return
		end
		-- it cannot be taken back: ask once
		sure = true
		Components.setText(leave.button, "LEAVE: ARE YOU SURE?")
		task.delay(3.5, function()
			if sure and not closed and leave.button.Parent then
				sure = false
				Components.setText(leave.button, "LEAVE THE RUN")
			end
		end)
	end)
	word.Position = UDim2.fromOffset(4, y + 34)
	word.Size = UDim2.fromOffset(462, 28)

	-- the time there is to decide
	local rail = Instance.new("Frame")
	rail.Position = UDim2.fromOffset(0, y + 4)
	rail.Size = UDim2.fromOffset(470, 4)
	rail.BackgroundColor3 = Theme.Iron.Trough
	rail.BorderSizePixel = 0
	rail.Parent = ways
	local sand = Instance.new("Frame")
	sand.Size = UDim2.fromScale(1, 1)
	sand.BackgroundColor3 = Theme.Color.GoldDim
	sand.BorderSizePixel = 0
	sand.Parent = rail
	TweenService:Create(sand, TweenInfo.new(down.seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	local then_ = text(ways, if down.canWait then "If you do not choose, you wait for a friend." else "If you do not choose, you wake at the last camp.", 18, QUIET, Theme.Role.Body)
	then_.Position = UDim2.fromOffset(4, y + 12)
	then_.Size = UDim2.fromOffset(462, 24)

	-- somebody is lifting you: a bar in the middle, near the foot
	local lift = Instance.new("Frame")
	lift.Name = "Lift"
	lift.AnchorPoint = Vector2.new(0.5, 1)
	lift.Position = UDim2.new(0.5, 0, 0.9, 0)
	lift.Size = UDim2.fromOffset(420, 46)
	lift.BackgroundTransparency = 1
	lift.Visible = false
	lift.Parent = stage
	local liftWord = text(lift, "", 24, INK, Theme.Role.Body)
	liftWord.Size = UDim2.new(1, 0, 0, 30)
	liftWord.TextXAlignment = Enum.TextXAlignment.Center
	local liftRail = Instance.new("Frame")
	liftRail.Position = UDim2.new(0, 0, 1, -8)
	liftRail.Size = UDim2.new(1, 0, 0, 6)
	liftRail.BackgroundColor3 = Theme.Iron.Trough
	liftRail.BorderSizePixel = 0
	liftRail.Parent = lift
	local liftFill = Instance.new("Frame")
	liftFill.Size = UDim2.fromScale(0, 1)
	liftFill.BackgroundColor3 = Theme.Color.GreenLight
	liftFill.BorderSizePixel = 0
	liftFill.Parent = liftRail

	-- who you are watching, while you wait
	local watching = text(stage, "", 24, INK, Theme.Role.Body)
	watching.AnchorPoint = Vector2.new(0.5, 1)
	watching.Position = UDim2.new(0.5, 0, 0.96, 0)
	watching.Size = UDim2.fromOffset(700, 30)
	watching.TextXAlignment = Enum.TextXAlignment.Center
	watching.Visible = false

	-- (nothing to press until the body has landed: a hand still hitting the keys of the fight does not choose)
	all.Interactable = false
	task.delay(1.5, function()
		if closed then
			return
		end
		tween(all, 0.9, { GroupTransparency = 0 })
		all.Interactable = true
	end)

	local screen: Screen
	screen = {
		party = party,
		say = function(words: string)
			word.Text = words
			word.TextTransparency = 0
			task.delay(3, function()
				if word.Parent and word.Text == words then
					tween(word, 0.8, { TextTransparency = 1 })
				end
			end)
		end,
		press = function(index: number)
			if closed or not all.Interactable or not ways.Visible then
				return
			end
			for _, w in list do
				if w.key == index and w.button.Visible then
					w.act()
				end
			end
		end,
		waiting = function(friend: string?)
			-- the ways that are left: up for gold, or out
			for _, w in list do
				if w.key == 2 and down.canWait then
					w.button.Visible = false
					w.note.Visible = false
				elseif w.key == 3 then
					-- (and the last one closes up)
					w.button.Position = UDim2.fromOffset(0, 108)
					w.note.Position = UDim2.fromOffset(4, 108 + 62)
				end
			end
			rail.Visible = false
			then_.Visible = false
			title.Visible = false
			under.Visible = false
			page.Position = UDim2.new(0.04, 0, 0.1, 0)
			ways.Position = UDim2.new(0.97, 0, 0.1, 0)
			watching.Visible = friend ~= nil
			watching.Text = if friend then "With " .. friend .. ". Stay with me." else ""
			shade(0, 0.5, 1.4)
			tween(drain, 1.4, { Saturation = -0.45, Contrast = 0.04, Brightness = 0 })
		end,
		lifting = function(name: string?, seconds: number?)
			lift.Visible = name ~= nil
			liftFill.Size = UDim2.fromScale(0, 1)
			if name then
				liftWord.Text = name .. " is lifting you up"
				TweenService:Create(liftFill, TweenInfo.new(seconds or 3, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
			end
		end,
		black = function()
			closed = true
			all.Interactable = false
			tween(all, 0.6, { GroupTransparency = 1 })
			lift.Visible = false
			watching.Visible = false
			shade(1, 1, 2.2)
		end,
		close = function()
			closed = true
			if fitting then
				fitting:Disconnect()
			end
			drain:Destroy()
			gui:Destroy()
		end,
	}
	return screen
end

--==========================================================================
-- A friend is down
--==========================================================================
export type Friends = {
	update: (rows: { Row }, iStand: boolean) -> (),
	lift: (name: string?, seconds: number?) -> (),
}

function DeathUi.friends(): Friends
	local gui = Instance.new("ScreenGui")
	gui.Name = "FallenFriends"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 12
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local stage = fitted(gui)

	local line = text(stage, "", 24, INK, Theme.Role.Body)
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.new(0.5, 0, 0.8, 0)
	line.Size = UDim2.fromOffset(800, 30)
	line.TextXAlignment = Enum.TextXAlignment.Center
	Theme.thickenText(line, 1.4, Color3.new(0, 0, 0))
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0.5, 0)
	rail.Position = UDim2.new(0.5, 0, 0.8, 8)
	rail.Size = UDim2.fromOffset(320, 6)
	rail.BackgroundColor3 = Theme.Iron.Trough
	rail.BorderSizePixel = 0
	rail.Visible = false
	rail.Parent = stage
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Theme.Color.GreenLight
	fill.BorderSizePixel = 0
	fill.Parent = rail

	local marks: { [number]: BillboardGui } = {}
	local plain = ""

	local function mark(row: Row)
		local friend = Players:GetPlayerByUserId(row.userId)
		local character = friend and friend.Character
		local hips = character and character:FindFirstChild("LowerTorso")
		if not (hips and hips:IsA("BasePart")) then
			return
		end
		local have = marks[row.userId]
		if have and have.Adornee == hips then
			return
		end
		if have then
			have:Destroy()
		end
		local board = Instance.new("BillboardGui")
		board.Name = "Fallen" .. row.userId
		board.Adornee = hips
		board.AlwaysOnTop = true
		board.LightInfluence = 0
		board.Size = UDim2.fromOffset(180, 74)
		board.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		board.MaxDistance = 400
		board.ResetOnSpawn = false
		board.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		Icons.create("skull", { Size = 36, Position = UDim2.new(0.5, -18, 0, 0), Parent = board })
		local name = text(board, row.name, 20, INK, Theme.Role.Strong)
		name.Position = UDim2.fromOffset(0, 42)
		name.Size = UDim2.new(1, 0, 0, 26)
		name.TextXAlignment = Enum.TextXAlignment.Center
		Theme.thickenText(name, 1.4, Color3.new(0, 0, 0))
		marks[row.userId] = board
	end

	return {
		update = function(rows: { Row }, iStand: boolean)
			local seen: { [number]: boolean } = {}
			local first: string? = nil
			local count = 0
			for _, row in rows do
				if row.userId ~= Players.LocalPlayer.UserId and (row.status == "Down" or row.status == "Waiting") then
					seen[row.userId] = true
					first = first or row.name
					count += 1
					mark(row)
				end
			end
			for id, board in marks do
				if not seen[id] then
					board:Destroy()
					marks[id] = nil
				end
			end
			plain = if count == 0
				then ""
				elseif count == 1 then tostring(first) .. " is down. Stand by them to lift them up."
				else ("%d of the party are down. Stand by one to lift them up."):format(count)
			gui.Enabled = iStand and count > 0
			if not rail.Visible then
				line.Text = plain
			end
		end,
		lift = function(name: string?, seconds: number?)
			rail.Visible = name ~= nil
			fill.Size = UDim2.fromScale(0, 1)
			line.Text = if name then "Lifting " .. name else plain
			if name then
				TweenService:Create(fill, TweenInfo.new(seconds or 3, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
			end
		end,
	}
end

return DeathUi
