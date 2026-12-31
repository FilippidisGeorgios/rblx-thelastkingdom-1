--!strict
--[[
	StoneController (2026-12-31)
	Turning to stone in the Great Pit, on THIS player's screen (docs/systems/GreatPit.md §Stone). Who is stone is the server's word
	(Server/World/Trial/Stone, on the character: `Stone`, `Cracks`, `StoneSafe`, `Caught`); this draws it, and says each press of E.

	YOURSELF
	  * his light on you: the picture loses its colours, rock grows in from its edge (Shared/World/StoneShell), and your legs get heavy.
	    It is reckoned here, at every picture, with the same arithmetic the server uses (Shared/World/Lamp), so it begins at the very
	    moment the light touches you, whatever the way to the server is; get out of it, and it goes;
	  * stone: you see out as out of a statue. E, again and again: each press knocks a piece out of the rim. (Any place of the
	    screen on a phone.) The ring round the E fills as it does for a chest.

	THE OTHERS, and the dead: grey rock from head to foot, in the middle of a step (Shared/World/StoneSkin; the body is held still by
	BodyAnimController and ZombieAnimController). When it breaks, it flies in pieces.

	WHOM HE TAKES is lifted out of sight, and a statue of them hangs on his hook (Controllers/OverseerController).

	Place: client, both places (nobody is stone in the lobby). Folder: Client/Controllers, booted by the Loader. Numbers: configs/Pit.
]]

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local AudioController = require(script.Parent.AudioController)
local OverseerController = require(script.Parent.OverseerController)
local ViewController = require(script.Parent.ViewController)
local PromptUi = require(Client.UI.PromptUi)
local Rumble = require(Client.UI.Rumble)
local ScreenEdges = require(Client.UI.ScreenEdges)

local Lamp = require(ReplicatedStorage.Shared.World.Lamp)
local Net = require(ReplicatedStorage.Shared.Net)
local PitFx = require(ReplicatedStorage.Shared.World.PitFx)
local PitMoves = require(ReplicatedStorage.Shared.World.PitMoves)
local PitSight = require(ReplicatedStorage.Shared.World.PitSight)
local StoneShell = require(ReplicatedStorage.Shared.World.StoneShell)
local StoneSkin = require(ReplicatedStorage.Shared.World.StoneSkin)

local StoneController = {}

StoneController.Name = "StoneController"

local FEEL = "TLK_StoneFeel"
local DRAW = "TLK_StoneDraw"
local GREY = Color3.fromRGB(150, 147, 140)

local player = Players.LocalPlayer

local over = 0 -- how far it has come over me (0..1)
local shown = 0 -- and how far the picture has followed
local presses, budget = 0, 0 -- of E, since I am stone
local creaked = -math.huge

local shell: StoneShell.Shell = StoneShell.new()
local tone: ColorCorrectionEffect? = nil
local edges: ScreenEdges.Layer? = nil
local ui: PromptUi.Handle? = nil
local ask: ProximityPrompt? = nil -- (it hangs on nothing: it only says what stands beside the ring)
local asking = false

type Body = { skin: StoneSkin.Skin?, stone: boolean, hidden: { BasePart }?, copy: Model?, mine: boolean, dead: boolean, at: Vector3 }
local bodies: { [Model]: Body } = {}
local deadLook = 0

local through = RaycastParams.new()
through.FilterType = Enum.RaycastFilterType.Exclude
through.IgnoreWater = true
local throughAt = -math.huge

--==========================================================================
-- Does his light reach me? (As Server/World/Trial/Overseer.lit asks it.)
--==========================================================================
local function leaveOut()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, m in Workspace:GetChildren() do
		if m.Name == "SpawnedUnit" or m.Name == "Overseer" or m.Name == "Projectiles" or m.Name == "Loot" then
			table.insert(list, m)
		end
	end
	local place = PitSight.place()
	local stations = place and place:FindFirstChild("Stations")
	for _, name in { "Cart", "Bucket", "HoldRope" } do
		local m = stations and stations:FindFirstChild(name)
		if m then
			table.insert(list, m) -- (the cart is a box of its own)
		end
	end
	through.FilterDescendantsInstances = list
end

local function lit(root: Vector3, crouched: boolean, pose: Lamp.Pose, now: number): number
	local P = PitSight.numbers().P
	local from = pose.lamp
	local far = (root - from).Magnitude
	if far > P.Lamp.Reach + 4 or (pose.near and far > P.Lamp.Close + 4) then
		return 0
	end
	if now - throughAt > 0.5 or now < throughAt then
		throughAt = now
		leaveOut()
	end
	local boxes: { Lamp.Box } = {}
	local facts = PitSight.facts()
	if facts and not facts.blast then
		local n = PitSight.numbers()
		table.insert(boxes, { cf = PitMoves.cartFrame(n.road, (PitSight.cart(now)), PitSight.lift()), size = P.Cart.Size })
	end
	for m, b in bodies do
		if b.dead and b.stone then
			table.insert(boxes, { cf = m:GetPivot(), size = P.Dead.Box })
		end
	end
	local n = 0
	for _, mark in Lamp.marks(root, from, crouched) do
		if Lamp.lights(P, pose, mark) and Lamp.clear(boxes, from, mark) and not Workspace:Raycast(from, mark - from, through) then
			n += 1
		end
	end
	return n
end

--==========================================================================
-- Before the picture: how far it has come over me, and how heavy my legs are
--==========================================================================
local function me(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end

local function feel(dt: number)
	local character, root, humanoid = me()
	local place = PitSight.place()
	if not (character and root and humanoid and place) then
		over = 0
		return
	end
	local P = PitSight.numbers().P
	local S = P.Stone
	if character:GetAttribute("Stone") ~= nil then
		over = 1
		budget = math.min(3, budget + S.MostPresses * dt)
		humanoid:Move(Vector3.zero, false)
		return
	end
	local now = PitSight.now()
	local earnest = place:GetAttribute("ShownAt")
	local safe = character:GetAttribute("StoneSafe")
	local pose = if type(earnest) == "number" and PitSight.has(root.Position) then PitSight.pose(now) else nil
	local free = not pose or character:GetAttribute("ScenePose") ~= nil or character:GetAttribute("Caught") ~= nil or (type(safe) == "number" and now < safe)
	if free then
		over = math.max(0, over - 4 * dt)
	else
		local it = pose :: Lamp.Pose
		local after = if it.red then S.RedAfter else S.After
		-- (it is never whole here: whether I am stone is not for me to say)
		local most = if now - (earnest :: number) < P.Lamp.Rounds[1] then P.Showing.First else 0.97
		local was = over
		if lit(root.Position, player:GetAttribute("Crouching") == true, it, now) >= S.Marks then
			over = math.min(most, over + dt / after)
		else
			over = math.max(0, over - dt / after * S.Fades)
		end
		if was < 0.15 and over >= 0.15 and now - creaked > 1 then
			creaked = now
			AudioController.cue(P.Sounds.Crack, root, 0.8, 0.55)
			Rumble.play("stone", 0.35)
		end
	end
	if over > 0.02 then
		local way = humanoid.MoveDirection
		if way.Magnitude > 0.05 then
			humanoid:Move(way * (1 - (1 - S.Slow) * over), false)
		end
	end
end

--==========================================================================
-- E, once more
--==========================================================================
local function inputType(): Enum.ProximityPromptInputType
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return Enum.ProximityPromptInputType.Touch
	elseif last.Name:sub(1, 7) == "Gamepad" then
		return Enum.ProximityPromptInputType.Gamepad
	end
	return Enum.ProximityPromptInputType.Keyboard
end

local function press()
	local character = player.Character
	if not character or character:GetAttribute("Stone") == nil or character:GetAttribute("Caught") ~= nil or budget < 1 then
		return
	end
	if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
		return
	end
	local P = PitSight.numbers().P
	budget -= 1
	presses += 1
	Net.getEvent("RequestPit"):FireServer({ kind = "press" })
	local share = math.clamp(presses / P.Stone.Presses, 0, 1)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		AudioController.cue(P.Sounds.Crack, root, 0.8 + 0.6 * share, 0.8 + 0.5 * share)
	end
	shell.strike()
	ViewController.jolt((math.random() - 0.5) * 1.6, (math.random() - 0.5) * 2.4)
	Rumble.play("stone", 0.25 + 0.35 * share)
	if ui then
		ui.struck()
	end
end

local function showAsk(on: boolean, free: boolean)
	if on == asking then
		return
	end
	asking = on
	if on then
		local handle = ui
		if not handle then
			local gui = Instance.new("ScreenGui")
			gui.Name = "StonePress"
			gui.ResetOnSpawn = false
			gui.IgnoreGuiInset = true
			gui.DisplayOrder = 5
			gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			gui.Parent = player:WaitForChild("PlayerGui")
			handle = PromptUi.create(gui)
			ui = handle
		end
		local words = PitSight.numbers().P.Prompts.Press
		local prompt = ask or Instance.new("ProximityPrompt")
		ask = prompt
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.ActionText, prompt.ObjectText = words[1], words[2]
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
		prompt.HoldDuration = 1
		prompt:SetAttribute("Filled", 0)
		;(handle :: PromptUi.Handle).show(prompt, inputType())
		;(handle :: PromptUi.Handle).holdBegan(prompt)
	else
		local handle, prompt = ui, ask
		if handle and prompt then
			if free then
				handle.done(prompt)
			end
			handle.hide(prompt)
		end
	end
end

--==========================================================================
-- The bodies
--==========================================================================
local function shards(at: Vector3, size: number)
	local n = PitSight.numbers().P.Stone.Shatter
	PitFx.chips(at, n, 0.85 * size, 15)
	PitFx.dust(at - Vector3.new(0, 2, 0), 1.7 * size)
end

-- He has taken them: the body goes out of sight until it is over, and a statue of it hangs on his hook.
local function hang(m: Model, b: Body)
	local copy = StoneSkin.copy(m)
	local hidden: { BasePart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.LocalTransparencyModifier < 1 then
			d.LocalTransparencyModifier = 1
			table.insert(hidden, d)
		end
	end
	b.hidden = hidden
	if b.mine then
		-- (you look out of it: Controllers/CaughtController has your eyes there)
		b.copy = copy
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			end
		end
	end
	OverseerController.hang(copy)
end

local function look(m: Model, mine: boolean, dead: boolean)
	local stone = m:GetAttribute("Stone") ~= nil
	local caught = m:GetAttribute("Caught") == "overseer"
	local b = bodies[m]
	if not b then
		if not stone then
			return
		end
		b = { skin = nil, stone = false, hidden = nil, copy = nil, mine = mine, dead = dead, at = m:GetPivot().Position }
		bodies[m] = b
	end
	local it = b :: Body
	it.at = m:GetPivot().Position
	if stone and not it.stone then
		it.stone = true
		if mine then
			presses, budget = 0, 2
			showAsk(true, false)
			ViewController.jolt(-1.6, 1.2)
			Rumble.play("hurt", 0.7)
		else
			local pose = PitSight.pose(PitSight.now())
			it.skin = StoneSkin.on(m, pose and pose.lamp, PitSight.numbers().P.Stone.Comes)
		end
	end
	if caught and not it.hidden then
		if mine then
			showAsk(false, false)
		end
		hang(m, it)
	end
	if not stone and not caught then
		bodies[m] = nil
		if it.skin then
			StoneSkin.off(it.skin)
		end
		local hidden = it.hidden
		if hidden then
			for _, d in hidden do
				d.LocalTransparencyModifier = 0
			end
			if it.copy then
				for _, d in it.copy:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = 0
					end
				end
			end
			if mine then
				shell.clear()
			end
		else
			shards(it.at, 1)
			if mine then
				shell.burst()
				ViewController.jolt(2.4, -2.8)
				Rumble.play("stone", 1)
			end
		end
		if mine then
			showAsk(false, hidden == nil)
		end
	end
end

--==========================================================================
-- At every picture, after all who move the camera
--==========================================================================
local function draw(dt: number)
	-- who is stone
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c then
			look(c, p == player, false)
		end
	end
	local clock = os.clock()
	if clock - deadLook > 0.15 and PitSight.place() then
		deadLook = clock
		for _, m in Workspace:GetChildren() do
			if m.Name == "SpawnedUnit" and m:IsA("Model") and (m:GetAttribute("Stone") ~= nil or bodies[m]) then
				look(m, false, true)
			end
		end
	end
	for m, b in bodies do
		if not m:IsDescendantOf(Workspace) then
			bodies[m] = nil
			if b.skin then
				StoneSkin.off(b.skin)
			end
			if b.mine then
				showAsk(false, false)
				shell.clear()
			end
		end
	end

	-- my own picture
	local character = player.Character
	local stone = character ~= nil and character:GetAttribute("Stone") ~= nil
	shown += (over - shown) * (1 - math.exp(-(if over > shown then 16 else 9) * dt))
	if over == 0 and shown < 0.01 then
		shown = 0
	end
	local P = if shown > 0 or stone then PitSight.numbers().P else nil
	local cracked = 0
	if stone and character and P then
		local said = character:GetAttribute("Cracks")
		cracked = math.min(presses, (if type(said) == "number" then said else 0) + 4)
		if ask then
			ask:SetAttribute("Filled", math.clamp(cracked / P.Stone.Presses, 0, 1))
		end
	end
	local camera = Workspace.CurrentCamera
	if camera then
		shell.step(camera, if stone then 1 else shown, if P then math.floor(cracked / P.Stone.Presses * StoneShell.PIECES) else 0, dt)
	end
	local colours = tone
	if shown > 0.01 then
		if not colours or colours.Parent ~= Lighting then
			local made = Instance.new("ColorCorrectionEffect")
			made.Name = "TLK_Stone"
			made.Parent = Lighting
			tone, colours = made, made
		end
		local t = colours :: ColorCorrectionEffect
		t.Enabled = true
		t.Saturation = -0.94 * shown
		t.Contrast = 0.1 * shown
		t.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(222, 224, 220), shown)
	elseif colours then
		colours.Enabled = false
	end
	local rim = edges
	if not rim and shown > 0.01 then
		rim = ScreenEdges.layer("Stone", GREY, 0.3)
		edges = rim
	end
	if rim then
		rim.all(0.3 * shown)
	end
end

-- What is so just now, for a check (nothing in the game asks).
function StoneController.state(): any
	local n = 0
	for _ in bodies do
		n += 1
	end
	return { over = over, shown = shown, presses = presses, asking = asking, rim = shell.count(), bodies = n }
end

StoneController.press = press -- (tools/luau/checks/pit_screen.js)

function StoneController.Init() end

function StoneController.Start()
	RunService:BindToRenderStep(FEEL, Enum.RenderPriority.Character.Value + 8, feel)
	RunService:BindToRenderStep(DRAW, Enum.RenderPriority.Last.Value - 5, draw)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
			press()
		end
	end)
	UserInputService.TouchTap:Connect(press)
	Net.getEvent("PitEvent").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" and payload.kind == "shatter" and typeof(payload.at) == "Vector3" then
			shards(payload.at, tonumber(payload.size) or 1)
		end
	end)
end

return StoneController
