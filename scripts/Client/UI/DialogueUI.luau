--!strict
--[[
	DialogueUI
	The panel an NPC speaks through. One screen serves every character in the
	lobby — the storyteller now, the blacksmith and merchant next — because what
	changes between them is words, not interface.

	The text is typed out rather than dropped in: a wall of text appearing at once
	reads as a sign, and these are meant to read as somebody talking. Clicking
	while it types finishes the line instead of skipping it, so an impatient
	player is never punished.

	Built from the same Theme as everything else: dark panel, gold rules, serif
	type, action at the bottom.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.DialogueUI
]]

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Theme)
local Components = require(script.Parent.Components)
local Config = require(ReplicatedStorage.Shared.Config)

local DialogueUI = {}

export type Script = {
	Title: string?,
	Lines: { string },
}

local cfg: any = nil
local typeSound: Sound? = nil
local voice: Sound? = nil
local synthVoice: AudioTextToSpeech? = nil

local panel: Frame? = nil
local titleLabel: TextLabel? = nil
local bodyLabel: TextLabel? = nil
local nextButton: TextButton? = nil
local closeButton: TextButton? = nil

local lines: { string } = {}
local index = 0
local typing = false
local typeToken = 0
local onClosed: (() -> ())? = nil

--============================================================================
-- Typing
--============================================================================

local function stopTyping()
	typeToken += 1
	typing = false
end

--[[
	A line is either a plain string or a table carrying a recording with it.
	Everything below reads a line through these two, so both shapes work and the
	config can gain voice one line at a time.
]]
local function textOf(entry: any): string
	return if type(entry) == "table" then tostring(entry.Text) else tostring(entry)
end

local function soundOf(entry: any): string?
	if type(entry) ~= "table" then
		return nil
	end
	local id = entry.Sound
	return if type(id) == "string" and id ~= "" then id else nil
end

-- Reads a line aloud with the built-in text-to-speech and reports how long it
-- runs, or 0 if it could not be made. This is the stand-in voice: it only ever
-- speaks a line that has no recording of its own.
local function speakSynth(text: string): number
	local synth = synthVoice
	if not synth then
		return 0
	end
	local ok = pcall(function()
		synth.Text = text
		synth.TimePosition = 0
		synth:LoadAsync()
		synth:Play()
	end)
	if not ok then
		return 0
	end
	return synth.TimeLength
end

-- Starts a recording and reports how long it runs, or 0 if there is none.
-- TimeLength is zero until the asset arrives, so it is given a moment — but
-- never more than a moment, because a missing sound must not stall the scene.
-- A line with no recording falls back to the synthesised voice, if enabled.
local function speak(id: string?, text: string): number
	local player = voice
	if not player then
		return 0
	end
	player:Stop()
	if synthVoice then
		pcall(function()
			(synthVoice :: AudioTextToSpeech):Pause()
		end)
	end
	if not id then
		return speakSynth(text)
	end

	player.SoundId = id
	local deadline = os.clock() + 2
	while player.TimeLength <= 0 and os.clock() < deadline do
		task.wait(0.05)
	end

	player:Play()
	return player.TimeLength
end

local showLine: (position: number) -> ()

local function typeLine(entry: any)
	local label = bodyLabel
	if not label then
		return
	end

	local text = textOf(entry)

	stopTyping()
	typeToken += 1
	local token = typeToken
	typing = true
	label.Text = ""

	-- If this line has a recording, the recording sets the pace: the words are
	-- spread across it so they land together, rather than the text racing ahead
	-- of the voice or trailing behind it.
	local spoken = speak(soundOf(entry), text)
	if token ~= typeToken then
		-- The player moved on while the voice was loading.
		return
	end
	local characters = utf8.len(text) or #text
	local rate = cfg.CharactersPerSecond
	if spoken > 0.2 and characters > 0 then
		-- Finish a little before the voice does; text that is still appearing
		-- after the speaker has stopped reads as lag.
		rate = characters / (spoken * 0.88)
	end

	task.spawn(function()
		-- Step by unicode character, not by byte: a multi-byte character revealed
		-- half way through renders as rubbish.
		local shown = ""
		local since = 0
		for _, code in utf8.codes(text) do
			if token ~= typeToken then
				return
			end
			shown ..= utf8.char(code)
			label.Text = shown

			since += 1
			-- The typing tick is a stand-in for a voice. When there is a real
			-- one, it would only fight it.
			if typeSound and spoken <= 0 and since >= cfg.TypeSoundEvery then
				since = 0
				typeSound:Play()
			end

			task.wait(1 / rate)
		end
		if token ~= typeToken then
			return
		end
		typing = false

		-- The scene plays itself: hold on the finished line, then move on. The
		-- opening line gets longer, because it is the one that has to land —
		-- unless a recording is still speaking, in which case it decides.
		if cfg.AutoAdvance and index < #lines then
			local hold = if index == 1 then cfg.FirstHoldSeconds else cfg.HoldSeconds
			if spoken > 0 then
				local remaining = spoken - (characters / rate)
				hold = math.max(remaining, 0) + 0.6
			else
				-- No voice: give the reader a second for every line the text
				-- wraps onto. A four-word line and a two-line one should not sit
				-- on screen for the same time.
				local wrapped = math.max(1, math.ceil(characters / cfg.CharactersPerLine))
				hold += wrapped * cfg.ExtraSecondsPerLine
			end
			task.wait(hold)
			if token == typeToken and not typing then
				showLine(index + 1)
			end
		end
	end)
end

function showLine(position: number)
	index = position
	typeLine(lines[index] or "")

	local isLast = index >= #lines
	if nextButton then
		-- The last line waits: the player leaves when they are ready, not when a
		-- timer decides they have read enough.
		Components.setText(nextButton, if isLast then "FAREWELL" else "CONTINUE")
	end
end

--============================================================================
-- Build
--============================================================================

-- A low, wide page at the foot of the screen (2026-12-25: it was a tall one, over the face of whoever was speaking):
-- the name and the words on the left, the way on and the way out one above the other on the right.
local BUTTON_W = 196

local function build(parent: ScreenGui)
	local root = Components.panel({
		Name = "DialoguePanel",
		Size = UDim2.new(0.72, 0, 0, 0),
		Position = UDim2.new(0.5, 0, 1, -18),
		AnchorPoint = Vector2.new(0.5, 1),
		Corner = 36,
		Parent = parent,
	})
	root.AutomaticSize = Enum.AutomaticSize.Y

	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(460, 0)
	constraint.MaxSize = Vector2.new(940, math.huge)
	constraint.Parent = root

	Theme.padding(root, 20)
	Theme.shadow(root)

	local words = Components.group({ Name = "Words", Size = UDim2.new(1, -(BUTTON_W + 22), 0, 0), Parent = root })
	words.AutomaticSize = Enum.AutomaticSize.Y
	Components.list(words, 4, Enum.HorizontalAlignment.Left)

	titleLabel = Components.label({
		Name = "Title",
		Text = "",
		Role = Theme.Role.Heading,
		TextSize = Theme.TextSize.Micro,
		TextColor = Theme.Color.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = words,
	})

	bodyLabel = Components.label({
		Name = "Body",
		Text = "",
		TextSize = 24,
		TextColor = Theme.Color.Parchment,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		Parent = words,
	})
	local body = bodyLabel :: TextLabel
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.TextYAlignment = Enum.TextYAlignment.Top
	-- Room for the longest line, so the panel does not jump height as it types.
	local bodyMin = Instance.new("UISizeConstraint")
	bodyMin.MinSize = Vector2.new(0, 78)
	bodyMin.Parent = body

	local actions = Components.group({
		Name = "Actions",
		Size = UDim2.new(0, BUTTON_W, 1, 0),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = root,
	})
	local column = Components.list(actions, 10)
	column.VerticalAlignment = Enum.VerticalAlignment.Center

	nextButton = Components.button({
		Name = "Next",
		Text = "CONTINUE",
		Variant = "green",
		TextSize = Theme.TextSize.Small,
		Size = UDim2.new(1, 0, 0, 46),
		LayoutOrder = 1,
		Parent = actions,
	})

	closeButton = Components.button({
		Name = "Close",
		Text = "LEAVE",
		Variant = "exit",
		TextSize = Theme.TextSize.Small,
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = 2,
		Parent = actions,
	})

	;(nextButton :: TextButton).Activated:Connect(function()
		if typing then
			-- Impatience finishes the line; it never skips it.
			stopTyping()
			if bodyLabel then
				bodyLabel.Text = textOf(lines[index] or "")
			end
			return
		end
		if index >= #lines then
			DialogueUI.close()
		else
			showLine(index + 1)
		end
	end)

	;(closeButton :: TextButton).Activated:Connect(function()
		DialogueUI.close()
	end)

	panel = root
	root.Visible = false
end

--============================================================================
-- API
--============================================================================

function DialogueUI.mount()
	cfg = Config.get("Interactions").Dialogue

	-- One player reused for every spoken line, so a new line always cuts the
	-- previous one off rather than talking over it.
	local speaker = Instance.new("Sound")
	speaker.Name = "DialogueVoice"
	speaker.Volume = cfg.VoiceVolume or 1
	speaker.Parent = SoundService
	voice = speaker

	-- The stand-in voice. Played to the listener directly (no 3D emitter): the
	-- storyteller is speaking to the player in a panel, not across the camp.
	local synthCfg = cfg.Voice
	if synthCfg and synthCfg.Enabled then
		local ok = pcall(function()
			local synth = Instance.new("AudioTextToSpeech")
			synth.Name = "DialogueSynth"
			synth.VoiceId = synthCfg.VoiceId
			synth.Pitch = synthCfg.Pitch
			synth.Speed = synthCfg.Speed
			synth.Parent = SoundService

			local output = Instance.new("AudioDeviceOutput")
			output.Name = "DialogueOutput"
			output.Parent = SoundService

			local wire = Instance.new("Wire")
			wire.SourceInstance = synth
			wire.TargetInstance = output
			wire.Parent = synth
			synthVoice = synth
		end)
		if not ok then
			warn("[DialogueUI] Text-to-speech is not available; dialogue stays silent.")
		end
	end

	-- Only built if a sound has actually been uploaded. A missing asset id would
	-- otherwise mean a silent Sound object ticking away for nothing.
	if cfg.TypeSoundId ~= "" then
		local sound = Instance.new("Sound")
		sound.SoundId = cfg.TypeSoundId
		sound.Volume = cfg.TypeSoundVolume
		sound.Parent = SoundService
		typeSound = sound
	end

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "DialogueUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 18
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	build(gui)
end

function DialogueUI.open(script_: Script, closed: (() -> ())?)
	local root = panel
	if not root then
		return
	end

	lines = script_.Lines
	onClosed = closed

	if titleLabel then
		titleLabel.Text = Components.spaced(script_.Title or "")
	end

	root.Visible = true
	local scale = root:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = root
	scale.Scale = 0.94
	TweenService:Create(scale, Theme.Motion.Enter, { Scale = 1 }):Play()

	-- Fetch every recording while the first line plays, so the next sentence
	-- starts the moment the last one ends instead of waiting on a download.
	task.spawn(function()
		local pending: { Instance } = {}
		for _, entry in lines do
			local id = soundOf(entry)
			if id then
				local sound = Instance.new("Sound")
				sound.SoundId = id
				table.insert(pending, sound)
			end
		end
		if #pending > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(pending)
			end)
		end
		for _, sound in pending do
			sound:Destroy()
		end
	end)

	showLine(1)
end

function DialogueUI.close()
	stopTyping()
	-- Walking away from someone stops them talking.
	if voice then
		voice:Stop()
	end
	if synthVoice then
		pcall(function()
			(synthVoice :: AudioTextToSpeech):Pause()
		end)
	end
	if panel then
		panel.Visible = false
	end
	local callback = onClosed
	onClosed = nil
	if callback then
		callback()
	end
end

function DialogueUI.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

return DialogueUI
