--!strict
--[[
	Trial task: `scribe`
	The one living thing left in the keep: a man at a writing desk who has not put his quill down in forty
	years. He is the way up, because he has the key to the little door in the west of the hall, and he will
	not hand it over until he has said what he has to say (AreaPlan §9: "the scribe NPC gives the key, but
	only after the player has heard the whole dialogue").

	THE DIALOGUE is spoken, line by line, over his head, each held long enough to read, in the order a man
	tells it who has told it to the empty hall every night: who came, who the King was, what he brought up,
	what the bells did, who the party freed, where the way out is. It only goes on while somebody is near
	enough to hear it (the lines pause when everyone walks away and take up where they stopped), it cannot
	be hurried by pressing a key, and it cannot be started twice. At the end he gives the key.

	THE KEY is one item (`keep_key`, carried, never banked) put into the hands of whoever started the
	conversation. If that player dies with it, the scribe will give another to whoever asks, for he has
	copied it by hand. Nothing is gated by who holds it: one key opens the door for the whole party.

	Params (configs/Trials):
	  at        dotted path of the part he stands at (Interior.Desk.ScribeAt)
	  enemy     the configs/Enemies id of his body
	  name      what the nameplate says
	  lines     the dialogue
	  gestures  what his hands do with each line (Shared/Anim/ScribeMotion): "write", "open", "down", "bells", "drawer",
	            "hands", "heart", "west"; a line without one is "open"

	HE IS AT WORK (2026-12-25). His body carries the attribute `Work = "write"` and an ObjectValue `Desk` (the desk's
	model): every client moves him from those, writing in the book on it. While he speaks the attribute `Gesture` says what
	his hands do; when it is nil he writes. For `key` the key in his left hand is made visible.
	  key       the item id of the key

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BackpackService = require(script.Parent.Parent.BackpackService)
local EnemyService = require(script.Parent.Parent.EnemyService)
local Util = require(script.Parent.Util)

local Scribe = {}

local HEARING = 34 -- studs: closer than this and you can hear him
local LETTERS = 30 -- letters a second, as he talks
local HOLD_OUT = 1.7 -- seconds the key is held out before it changes hands

local GOLD = Color3.fromRGB(218, 170, 72)
local SERIF = "rbxasset://fonts/families/Merriweather.json"

--[[
	What he says, on the same page of dark leather the pack is made of (UI/Theme.Art.Page), standing over his head: his name,
	a thin rule, the words. The page is as tall as the words need and grows upward from him, and the words come one letter
	after another, as fast as an old man talks.
]]
local function speechBubble(head: BasePart, name: string): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Speech"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(460, 260)
	gui.SizeOffset = Vector2.new(0, 0.5) -- its foot is over his cap
	gui.StudsOffset = Vector3.new(0, 1.35, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Parent = head

	local page = Instance.new("ImageLabel")
	page.Name = "Page"
	page.AnchorPoint = Vector2.new(0.5, 1)
	page.Position = UDim2.fromScale(0.5, 1)
	page.Size = UDim2.fromScale(1, 0)
	page.AutomaticSize = Enum.AutomaticSize.Y
	page.BackgroundTransparency = 1
	page.Image = "rbxassetid://103628929372549"
	page.ScaleType = Enum.ScaleType.Slice
	page.SliceCenter = Rect.new(96, 96, 416, 416)
	page.SliceScale = 0.3
	page.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 26), UDim.new(0, 26)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 17), UDim.new(0, 20)
	pad.Parent = page
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 7)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = page

	local who = Instance.new("TextLabel")
	who.Name = "Who"
	who.LayoutOrder = 1
	who.Size = UDim2.new(1, 0, 0, 18)
	who.BackgroundTransparency = 1
	who.FontFace = Font.new(SERIF, Enum.FontWeight.Bold)
	who.TextSize = 14
	who.TextColor3 = GOLD
	who.Text = name
	who.Parent = page
	local rule = Instance.new("Frame")
	rule.LayoutOrder = 2
	rule.Size = UDim2.new(0.72, 0, 0, 1)
	rule.BackgroundColor3 = GOLD
	rule.BorderSizePixel = 0
	rule.Parent = page
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = rule

	local label = Instance.new("TextLabel")
	label.Name = "Words"
	label.LayoutOrder = 3
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.FontFace = Font.new(SERIF, Enum.FontWeight.Regular)
	label.TextSize = 17
	label.LineHeight = 1.12
	label.TextWrapped = true
	label.TextColor3 = Color3.fromRGB(244, 230, 198)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = ""
	label.Parent = page
	return gui, label
end

local function nameTag(head: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Nameplate"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(300, 26)
	gui.StudsOffset = Vector3.new(0, 1.7, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Parent = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new(SERIF, Enum.FontWeight.Bold)
	label.TextSize = 15
	label.TextColor3 = GOLD
	label.TextStrokeColor3 = Color3.fromRGB(10, 6, 4)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	return gui
end

function Scribe.create(ctx: any, def: any)
	local model: Model? = nil
	local prompt: ProximityPrompt? = nil
	local bubble: BillboardGui? = nil
	local line: TextLabel? = nil
	local tag: BillboardGui? = nil
	local telling: Tween? = nil
	local speaking = false
	local spoken = false
	local alive = true
	local given = false

	local function someoneNear(at: Vector3): boolean
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 and (root.Position - at).Magnitude <= HEARING then
				return true
			end
		end
		return false
	end

	local function keyHeld(): boolean
		for _, player in Players:GetPlayers() do
			if BackpackService.count(player, def.key) > 0 then
				return true
			end
		end
		return false
	end

	local function say(text: string)
		if telling then
			telling:Cancel()
			telling = nil
		end
		if line then
			line.MaxVisibleGraphemes = 0
			line.Text = text
			if text ~= "" then
				telling = TweenService:Create(line, TweenInfo.new(#text / LETTERS, Enum.EasingStyle.Linear), { MaxVisibleGraphemes = #text })
				;(telling :: Tween):Play()
			end
		end
		if bubble then
			bubble.Enabled = text ~= ""
		end
		if tag then
			tag.Enabled = text == "" -- his name is on the page while he speaks
		end
		-- and the line at the top of the screen, which would lie across his page, waits until he has finished
		ctx.hint(if text == "" then nil else "")
	end

	local function gesture(name: string?)
		if model then
			model:SetAttribute("Gesture", name)
		end
	end

	-- he holds it out over the book, and then it is in your hand
	local function giveKey(player: Player)
		local shown = model and model:FindFirstChild("Key")
		if shown and shown:IsA("BasePart") then
			shown.Transparency = 0
		end
		gesture("key")
		task.wait(HOLD_OUT)
		local taken = BackpackService.add(player, def.key, 1, true) > 0
		if taken then
			given = true
			ctx.note("He holds out a key, black with handling. You take it.", 5)
			if shown and shown:IsA("BasePart") then
				shown.Transparency = 1
			end
			task.wait(0.5)
		end
		gesture(nil)
		if shown and shown:IsA("BasePart") then
			shown.Transparency = 1
		end
		return taken
	end

	local function converse(starter: Player)
		if speaking or spoken then
			return
		end
		speaking = true
		if prompt then
			prompt.Enabled = false
		end
		local head = (model :: Model):FindFirstChild("Head") :: BasePart
		for i, text in def.lines do
			-- he waits for an audience
			while alive and not someoneNear(head.Position) do
				say("")
				gesture(nil) -- and works on meanwhile
				task.wait(0.5)
			end
			if not alive then
				return
			end
			say(text)
			gesture(if def.gestures then def.gestures[i] or "open" else "open")
			local seconds = math.max(3.8, #text / 16)
			task.wait(seconds)
		end
		say("")
		spoken = true
		speaking = false
		local who = starter
		if not (who.Character and who.Character:FindFirstChild("HumanoidRootPart")) then
			for _, p in Players:GetPlayers() do
				if p.Character then
					who = p
					break
				end
			end
		end
		giveKey(who)
		ctx.done()
		-- if the key is lost he gives another to whoever asks
		if prompt then
			prompt.ActionText = "Ask for the key"
			prompt.ObjectText = "The scribe"
			prompt.HoldDuration = 1.2
			prompt.Enabled = true
		end
	end

	return {
		start = function()
			local at = Util.find(def.at)
			if not at then
				ctx.warn("scribe: no desk spot at " .. tostring(def.at))
				return
			end
			local spot = at :: BasePart
			model = EnemyService.spawnStatic(def.enemy, spot.Position + Vector3.new(0, 1.5, 0), spot.Position + Vector3.new(0, 1.5, 40), spot.Position.Y - 1)
			if not model then
				ctx.warn("scribe: no body for " .. tostring(def.enemy))
				return
			end
			local m = model :: Model
			local desk = Instance.new("ObjectValue")
			desk.Name = "Desk"
			desk.Value = spot.Parent
			desk.Parent = m
			m:SetAttribute("Work", "write")
			local head = m:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				bubble, line = speechBubble(head, def.name)
				;(bubble :: BillboardGui).Enabled = false
				tag = nameTag(head, def.name)
			end
			prompt = Util.prompt(ctx.folder, spot.Position + Vector3.new(0, 3.2, 3.0), "SpeakPrompt", "Speak with him", "The scribe", 0.5, 12)
			local p = prompt :: ProximityPrompt
			p.Triggered:Connect(function(player: Player)
				if spoken then
					-- a second key, if nobody has the first
					if not keyHeld() then
						giveKey(player)
					else
						ctx.note("He nods at the one who already has it.", 3)
					end
					return
				end
				task.spawn(converse, player)
			end)
			ctx.note("A candle, and the scratch of a quill. Somebody is alive in here.", 5)
		end,

		stop = function()
			-- he stays at his desk, and stays speaking if he was
			alive = alive
		end,

		progress = function(): (number, number)
			return if spoken then 1 else 0, 1
		end,
	}
end

return Scribe
