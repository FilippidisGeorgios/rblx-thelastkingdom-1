--!strict
--[[
	AudioController
	The game's quiet sounds (configs/Audio), on each client: the server only ever says what happened (an attribute on a
	body), and every client hears it from where it stands.

	  AMBIENT  a low drone and a far wind under everything, barely there, faded in after loading. One SoundGroup
	           "TLK_Ambience" so a later volume setting has one knob.
	  HIT      one of the dead takes a wound (its HitCount goes up: EnemyService/MeleeCombatService write it): a muffled
	           thud AT THAT BODY, a 3D sound heard by whoever is near, quietly, WHEN THE EDGE GETS THERE
	           (BodyAnimController.blowDelay). Two hits on one body inside Hit.Gap are one sound. On plate, iron rings.
	  THE DEAD the voices of the dead (Audio.DeadVoices says who has one): a tired one near you now and then, one that has
	           just seen you, the breath knocked out of one that is struck, the last breath of one that falls; and a
	           small wet sound under a blow that is not on plate.
	  HURT, FALL   a blow you take, a body coming down on the ground: asked for by name (`AudioController.at`) by
	           HitFeelController, which knows when.
	  DRAW     a player's sword comes out (the character's "WeaponDrawn" goes true while "Weapon" is a sword:
	           WeaponVisualService): steel on leather, light, at that player.
	  THE BOW  the stave creaks while the string is drawn, exactly as long as the draw takes, and the string knocks when it
	           is let go (BodyAnimController.onBow), at whoever holds it.

	  VOLUME   how loud the player wants the game (SettingsUI: the attribute "SoundVolume", 0 to 100). Every sound of the
	           game is in one of the groups below; the ones that stand in the place with no group of their own (a fire,
	           a mill, a well) are put in "TLK_Place" as they are met, so the one figure turns everything.
	  A HUSH   `AudioController.hush(true)`: what is always there (the drone, the wind) sinks away within a second, and nothing
	           of the dead is heard for a while; `hush(false)` lets it come back slowly. Steps, fires and above all the one who
	           hunts are never made quieter: whoever listens for him must be able to (Client/Controllers/FrightController).

	(Named AudioController, not "AudioService": server singletons are Services, client singletons are Controllers.)

	Place: shared client. Phase: Polish / Atmosphere (2026-11-14: was a skeleton until now).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local BodyAnimController = require(script.Parent.BodyAnimController)

local AudioController = {}

AudioController.Name = "AudioController"

local UNDEAD_TAG = "TLK_Undead"

local HUSH = { Left = 0.08, Down = 0.9, Up = 3.4 } -- what is left of the ambience in a hush, seconds to go and to come back

local effects: SoundGroup? = nil
local ambience: SoundGroup? = nil
local place: SoundGroup? = nil -- the sounds that stand in the place itself
local silent: SoundGroup? = nil -- what is never heard: Roblox's own body sounds the game has its own for

local function group(name: string, volume: number): SoundGroup
	local g = SoundService:FindFirstChild(name)
	if g and g:IsA("SoundGroup") then
		return g
	end
	local new = Instance.new("SoundGroup")
	new.Name = name
	new.Volume = volume
	new.Parent = SoundService
	return new
end

-- A one-shot 3D sound at `part` (a part, or a point on one), cleaned up when it ends.
-- `from`: seconds of the clip to skip; `cut`: seconds after which it dies away.
local function oneShot(id: string, part: BasePart | Attachment, volume: number, speed: number, rollOff: number, near: number?, from: number?, cut: number?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = near or 6
	s.RollOffMaxDistance = rollOff
	s.SoundGroup = effects
	s.Parent = part
	s.Ended:Once(function()
		s:Destroy()
	end)
	if from then
		s.TimePosition = from
	end
	s:Play()
	if cut then
		task.delay(cut, function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.35), { Volume = 0 }):Play()
				task.wait(0.4)
				s:Destroy()
			end
		end)
	end
	task.delay(9, function()
		if s.Parent then
			s:Destroy()
		end
	end)
	return s
end

local function startAmbient(cfg: any)
	local g = ambience :: SoundGroup
	for i, layer in cfg.Ambient or {} do
		local s = Instance.new("Sound")
		s.Name = "Ambient" .. i
		s.SoundId = layer.Id
		s.Looped = true
		s.Volume = 0
		s.PlaybackSpeed = layer.Speed or 1
		s.SoundGroup = g
		s.Parent = SoundService
		s:Play()
		TweenService:Create(s, TweenInfo.new(cfg.AmbientFadeSeconds or 6, Enum.EasingStyle.Sine), { Volume = layer.Volume }):Play()
	end
end

-- One of the sounds of configs/Audio by its name ("Hurt", "Fall", "Iron"), once, at `part` (or at a point on one).
function AudioController.at(name: string, part: BasePart | Attachment, share: number?)
	local def = Config.get("Audio")[name]
	if not (def and def.Ids and #def.Ids > 0) then
		return
	end
	oneShot(def.Ids[math.random(1, #def.Ids)], part, def.Volume * (share or 1), def.PitchMin + math.random() * (def.PitchMax - def.PitchMin), def.RollOffMax or 45, nil, def.Start, def.Cut)
end

--[[
	A sound that another config names ({ Id, Speed, Volume, Reach, From?, To? }: configs/Yards.Sounds and its like, as
	Server/World/Trial/Cue plays them for everyone), heard on this screen only. `at`: a part, a point on one, or a place in the
	world. `share`: how loud of its own loudness; `pace`: how quick of its own speed.
]]
function AudioController.cue(spec: any, at: Vector3 | BasePart | Attachment, share: number?, pace: number?)
	local place: BasePart | Attachment
	if typeof(at) == "Vector3" then
		local made = Instance.new("Attachment")
		made.Name = "TLK_Cue"
		made.Parent = Workspace.Terrain
		made.WorldPosition = at
		task.delay(9.5, function()
			made:Destroy()
		end)
		place = made
	else
		place = at
	end
	local speed = (spec.Speed or 1) * (pace or 1)
	oneShot(spec.Id, place, spec.Volume * (share or 1), speed, spec.Reach or 90, 8, spec.From, if spec.To then (spec.To - (spec.From or 0)) / speed else nil)
end

-- A hush: how much of the ambience is left just now, and whether one is on.
local quiet, quietRun, hushed = 1, 0, false

-- The dead that have a voice, and how high each one's is (its own for good).
local voices: { [Model]: number } = {}
local lastSeen = 0

local function unitOf(model: Instance): string?
	local unit = model:GetAttribute("Unit") or model:GetAttribute("Type")
	return if typeof(unit) == "string" then unit else nil
end

local function mouth(model: Model): BasePart?
	local at = model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model.PrimaryPart
	return if at and at:IsA("BasePart") then at else nil
end

local function speak(model: Model, def: any)
	local at = mouth(model)
	local pitch = voices[model]
	if at and pitch and def and #def.Ids > 0 then
		oneShot(def.Ids[math.random(1, #def.Ids)], at, def.Volume, pitch * (def.PitchMin + math.random() * (def.PitchMax - def.PitchMin)), def.RollOffMax, 5)
	end
end

local function watchVoice(model: Model, cfg: any)
	local unit = unitOf(model)
	local base = unit and cfg.DeadVoices and cfg.DeadVoices[unit]
	if not base then
		return
	end
	voices[model] = base * (0.93 + math.random() * 0.14)
	model.Destroying:Once(function()
		voices[model] = nil
	end)
	model:GetAttributeChangedSignal("State"):Connect(function()
		local state = model:GetAttribute("State")
		if state == "Aggro" then
			local def = cfg.DeadMoan
			local now = os.clock()
			if now - lastSeen >= def.SeenGap and math.random() < def.SeenChance then
				lastSeen = now
				speak(model, def)
			end
		elseif state == "Death" then
			-- (with the blow that did it, not when the server hears of it)
			local wait = BodyAnimController.blowDelay(model)
			if wait > 0 then
				task.wait(wait)
			end
			speak(model, cfg.DeadLast)
		end
	end)
end

-- Now and then one of those near you is heard.
local function murmur(cfg: any)
	local def = cfg.DeadMoan
	while true do
		task.wait(def.EveryMin + math.random() * (def.EveryMax - def.EveryMin))
		while hushed do
			task.wait(0.5)
		end
		local camera = workspace.CurrentCamera
		local ears = camera and camera.CFrame.Position
		local near: { Model } = {}
		for model in voices do
			local at = mouth(model)
			if ears and at and model.Parent and model:GetAttribute("State") ~= "Death" and (at.Position - ears).Magnitude <= def.Near then
				table.insert(near, model)
			end
		end
		if #near > 0 then
			speak(near[math.random(1, #near)], def)
		end
	end
end

local function watchUndead(model: Instance, cfg: any)
	if not model:IsA("Model") then
		return
	end
	watchVoice(model, cfg)
	local hit = cfg.Hit
	if not hit or #hit.Ids == 0 then
		return
	end
	local last = model:GetAttribute("HitCount")
	local lastAt = 0
	model:GetAttributeChangedSignal("HitCount"):Connect(function()
		local n = model:GetAttribute("HitCount")
		local up = typeof(n) == "number" and typeof(last) == "number" and n > last
		last = n
		if not up then
			return
		end
		local now = os.clock()
		if now - lastAt < (hit.Gap or 0.06) then
			return
		end
		lastAt = now
		local wait = BodyAnimController.blowDelay(model)
		if wait > 0 then
			task.wait(wait)
		end
		local at = model:FindFirstChild("UpperTorso") or model.PrimaryPart
		if at and at:IsA("BasePart") then
			local unit = unitOf(model)
			if unit and Config.get("HitFeel").Burst.Iron[unit] then
				AudioController.at("Iron", at)
			elseif voices[model] then
				AudioController.at("DeadWet", at)
			end
			task.wait() -- (whether it was the last blow is known a moment after the blow)
			if voices[model] and model:GetAttribute("State") ~= "Death" and math.random() < cfg.DeadHurt.Chance then
				speak(model, cfg.DeadHurt)
			end
			local id = hit.Ids[math.random(1, #hit.Ids)]
			local speed = hit.PitchMin + math.random() * (hit.PitchMax - hit.PitchMin)
			oneShot(id, at, hit.Volume, speed, hit.RollOffMax or 45)
		end
	end)
end

local function watchCharacter(character: Model, cfg: any)
	local draw = cfg.Draw
	if not draw then
		return
	end
	local weapons = Config.get("Gear").Weapons
	local function kind(): string?
		local id = character:GetAttribute("Weapon")
		local def = typeof(id) == "string" and weapons[id] or nil
		return def and def.Kind or nil
	end
	local drawn = character:GetAttribute("WeaponDrawn") == true
	-- (2026-11-15, the developer: "at the start you hear a blade: take it away". The game draws the starter sword by
	-- itself when a body appears and when the arrival scene ends; only a sword the player draws makes the sound.)
	local born = os.clock()
	local sceneLeft = -math.huge
	character:GetAttributeChangedSignal("ScenePose"):Connect(function()
		if character:GetAttribute("ScenePose") == nil then
			sceneLeft = os.clock()
		end
	end)
	-- Roblox's own footstep, jump and landing (plain ones, loud) give way to the game's boots. They are put in a group
	-- whose volume is 0 rather than turned down themselves: Roblox's script sets a landing's volume at each landing.
	task.spawn(function()
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not root then
			return
		end
		for _, name in { "Running", "Jumping", "Landing", "Splash", "Swimming" } do -- (the last two: Controllers/YardsController)
			local own = root:WaitForChild(name, 10)
			if own and own:IsA("Sound") then
				own.SoundGroup = silent
			end
		end
	end)
	character:GetAttributeChangedSignal("WeaponDrawn"):Connect(function()
		local now = character:GetAttribute("WeaponDrawn") == true
		local byItself = os.clock() - born < 6 or os.clock() - sceneLeft < 4 or character:GetAttribute("ScenePose") ~= nil
		if now and not drawn and not byItself then
			local k = kind()
			local at = character:FindFirstChild("HumanoidRootPart")
			if k and draw.Kinds[k] and at and at:IsA("BasePart") then
				oneShot(draw.Id, at, draw.Volume, 0.95 + math.random() * 0.1, draw.RollOffMax or 30)
			end
		end
		drawn = now
	end)
end

-- The player's own volume, on every group.
local function loudness()
	local chosen = Players.LocalPlayer:GetAttribute("SoundVolume")
	local share = if typeof(chosen) == "number" then math.clamp(chosen / 100, 0, 1) else 1
	-- (the ear hears halves, not steps: half way down the bar sounds half as loud)
	local volume = share ^ 1.6
	for _, name in { "TLK_Effects", "TLK_Ambience", "TLK_Ui", "TLK_Place" } do
		group(name, 1).Volume = if name == "TLK_Ambience" then volume * quiet else volume
	end
end

-- What is always heard here goes away (true), or comes back (false).
function AudioController.hush(on: boolean)
	if on == hushed then
		return
	end
	hushed = on
	quietRun += 1
	local mine, from, to = quietRun, quiet, if on then HUSH.Left else 1
	local long = if on then HUSH.Down else HUSH.Up
	task.spawn(function()
		local t = 0
		while mine == quietRun and t < long do
			t += task.wait()
			local k = math.min(1, t / long)
			quiet = from + (to - from) * k * k * (3 - 2 * k)
			loudness()
		end
	end)
end

local function adopt(thing: Instance)
	if thing:IsA("Sound") and not thing.SoundGroup then
		thing.SoundGroup = place
	end
end

function AudioController.Init()
	effects = group("TLK_Effects", 1)
	ambience = group("TLK_Ambience", 1)
	place = group("TLK_Place", 1)
	silent = group("TLK_Silent", 0)
	loudness()
	Players.LocalPlayer:GetAttributeChangedSignal("SoundVolume"):Connect(loudness)
	for _, where in { workspace :: Instance, SoundService :: Instance } do
		where.DescendantAdded:Connect(adopt)
		task.spawn(function()
			for i, thing in where:GetDescendants() do
				adopt(thing)
				if i % 4000 == 0 then
					task.wait()
				end
			end
		end)
	end
end

function AudioController.Start()
	local ok, cfg = pcall(Config.get, "Audio")
	if not ok or not cfg then
		return
	end
	-- the ambience waits for the game to be on screen (the loading screen sets this when it lifts)
	task.spawn(function()
		local first = game:GetService("ReplicatedFirst")
		local waited = 0
		while first:GetAttribute("TLKScreenGone") ~= true and waited < 400 do -- (a first join sees the opening film before that)
			waited += task.wait(0.5)
		end
		startAmbient(cfg)
	end)
	-- boots on the earth at every footfall, anyone's, very quiet
	local st = cfg.Steps
	if st and #st.Ids > 0 then
		local nextFoot: { [Model]: boolean } = {}
		BodyAnimController.onStep(function(character: Model, run: number, duck: number)
			local left = not nextFoot[character]
			nextFoot[character] = left
			local foot = character:FindFirstChild(if left then "LeftFoot" else "RightFoot") or character:FindFirstChild("HumanoidRootPart")
			if foot and foot:IsA("BasePart") then
				local loud = st.Volume * (1 + (st.RunMult - 1) * run) * (1 + (st.DuckMult - 1) * duck)
				local id = st.Ids[math.random(1, #st.Ids)]
				oneShot(id, foot, loud, st.PitchMin + math.random() * (st.PitchMax - st.PitchMin), st.RollOffMax or 26, st.RollOffMin or 3)
			end
		end)
	end
	-- a jump and the landing after it, anyone's: the same boots
	if st and #st.Ids > 0 then
		BodyAnimController.onAir(function(character: Model, air: number)
			local at = character:FindFirstChild("RightFoot") or character:FindFirstChild("HumanoidRootPart")
			if not (at and at:IsA("BasePart")) then
				return
			end
			local id = st.Ids[math.random(1, #st.Ids)]
			if air <= 0 then
				oneShot(id, at, st.Volume * (st.JumpMult or 0.8), st.PitchMax, st.RollOffMax or 26, st.RollOffMin or 3)
			else
				-- a step off a stone is light, a long fall lands hard (an ordinary jump is about 0.6 s)
				local hard = math.clamp(air / 0.6, 0.6, 1.6)
				oneShot(id, at, st.Volume * (st.LandMult or 1.7) * hard, st.LandPitch or 0.68, st.RollOffMax or 26, st.RollOffMin or 3)
			end
		end)
	end
	-- a blade through the air at every swing, anyone's
	local sw = cfg.Swing
	if sw and #sw.Ids > 0 then
		BodyAnimController.onSwing(function(character: Model, move: string)
			local at = character:FindFirstChild("RightHand") or character:FindFirstChild("HumanoidRootPart")
			if at and at:IsA("BasePart") then
				local id = sw.Ids[math.random(1, #sw.Ids)]
				local own = (sw.Moves and sw.Moves[move]) or 1
				oneShot(id, at, sw.Volume, own * (sw.PitchMin + math.random() * (sw.PitchMax - sw.PitchMin)), sw.RollOffMax or 40)
			end
		end)
	end
	-- a bow: the stave creaks as long as the draw takes; let go or let down, it is quiet at once
	local creak: { [Model]: Sound } = setmetatable({}, { __mode = "k" }) :: any
	BodyAnimController.onBow(function(character: Model, state: string, seconds: number)
		local was = creak[character]
		creak[character] = nil
		if was and was.Parent then
			TweenService:Create(was, TweenInfo.new(0.06), { Volume = 0 }):Play()
			task.delay(0.08, function()
				was:Destroy()
			end)
		end
		local at = character:FindFirstChild("LeftHand") or character:FindFirstChild("HumanoidRootPart")
		if not (at and at:IsA("BasePart")) then
			return
		end
		local def = if state == "draw" then cfg.BowDraw elseif state == "loose" then cfg.BowLoose else nil
		if not def or #def.Ids == 0 then
			return
		end
		local id = def.Ids[math.random(1, #def.Ids)]
		if state == "draw" then
			-- as fast as the arms: its last creak comes with the full draw
			creak[character] = oneShot(id, at, def.Volume, math.clamp(def.Long / math.max(seconds, 0.2), 0.6, 1.8), def.RollOffMax)
		else
			oneShot(id, at, def.Volume, def.PitchMin + math.random() * (def.PitchMax - def.PitchMin), def.RollOffMax)
		end
	end)
	for _, m in CollectionService:GetTagged(UNDEAD_TAG) do
		watchUndead(m, cfg)
	end
	task.spawn(murmur, cfg)
	CollectionService:GetInstanceAddedSignal(UNDEAD_TAG):Connect(function(m)
		watchUndead(m, cfg)
	end)
	local function onPlayer(p: Player)
		if p.Character then
			watchCharacter(p.Character, cfg)
		end
		p.CharacterAdded:Connect(function(c)
			watchCharacter(c, cfg)
		end)
	end
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerAdded:Connect(onPlayer)
end

return AudioController
