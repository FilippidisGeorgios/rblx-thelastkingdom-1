--!strict
--[[
	ViewController
	How this player SEES the game (configs/View, docs/systems/FirstPerson.md): through the character's own eyes, in both
	places, with the mouse always held in the middle. The developer's decision of 2026-11-10 ("full screen", as DOORS).

	  FIRST PERSON   `Player.CameraMode = LockFirstPerson`: Roblox's own camera does the looking and turns the body with
	                 it (smooth: it is the engine turning it, not a script setting the body's place every frame, which is
	                 what made the old mouse lock stutter). This controller adds: the eyes' place, what you HOLD (and
	                 nothing of the body that holds it but a hand: configs/View.Body), the step of the picture with the
	                 feet, the dip of a landing and of a dash, the field of view.

	  THE MOUSE      Held in the middle under a very small dot, and its arrow is NOT SEEN while it is held (2026-12-26):
	                 the dot is all there is. L lets it go and takes it back (`View.UnlockKey`). It is
	                 also let go, by itself, whenever a panel is open (the Settings, the pack, the forge, a page, the
	                 arrival scene's SKIP...) and taken back when the panel closes. Other controllers ask with
	                 `ViewController.isFree()` before they treat a click as a blow.
	                 While L has it free, small lines of things to do with it stand at the bottom of the screen ("Hang
	                 the lantern on your belt"): `ViewController.chip`.

	  THE LOOK       Where you look (up and down) is sent a few times a second so your friends see your head and chest
	                 follow it (Services/MovementService passes it on; Controllers/BodyAnimController draws it).

	  OPENING THE EYES  The first time you have control in a place the eyes open: two slow blinks, the blur clearing, the
	                 view settling (`ViewController.wake`). After the arrival scene in the castle; after the title in the
	                 lobby.

	Scenes that take the camera (the arrival scene, a death, the train) set it to Scriptable: everything here stands
	back while the camera is not Roblox's own, and the body is held still (`pinBody`: otherwise Roblox swings it round
	after every pan of the scene's camera).

	Place: client (boots in both places).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local SwordMoves = require(ReplicatedStorage.Shared.Anim.SwordMoves)
local Theme = require(Client.UI.Theme)
local BodyAnimController = require(script.Parent.BodyAnimController)

local ViewController = {}

ViewController.Name = "ViewController"

local log = Logger.new("ViewController")

local player = Players.LocalPlayer
local cfg: any = nil

--==========================================================================
-- State
--==========================================================================
local reasons: { [string]: boolean } = {} -- why the mouse is free ("key", "panel", ...)
local sceneOn = false
local woke = false
local waking = false
local spawnedAt = os.clock()

local modal: TextButton? = nil
local dot: Frame? = nil
local hint: TextLabel? = nil
local chipHolder: Frame? = nil

type Chip = { id: string, text: () -> string?, click: () -> (), button: TextButton? }
local chips: { Chip } = {}

-- the eyes
local eyeOffset = Vector3.zero
-- crouched (2026-11-15, a real crouch): how far down the eyes are, 0 standing .. 1 crouched, eased with the hips
local crouchNow = 0
local leanNow = 0
local fovAdd = 0
local throbBy, throbAt = 0, -math.huge -- a beat of the heart (ViewController.throb)
local landGoal = 0
local dashAt = -math.huge
local dashFor = 0.5
local afloatAt = -math.huge -- in the water (Controllers/SwimController): said again at every picture
local afloatEyes: Vector3?, afloatLean = nil, 0
local wetNow, wetEyes = 0, Vector3.new(0, 1.35, 0) -- how much the eyes are a swimmer's, and where those are
local NECK = Vector3.new(0, 1.5, 0) -- from the middle of a body to where Roblox's camera sits (it adds CameraOffset to that)
local dashSide = 0
local kickOffset = Vector3.zero
-- a cut of your own (2026-11-15): the picture goes with the blade and the eyes a little into the blow, so a cut is FELT in
-- first person and not only seen. Since 2026-12-29 each cut has a picture of its own (Shared/Anim/SwordMoves.view); a
-- weapon without one (a thrust of the practice crossbow) leans the old way
local SWING_LEAN = 3.2 -- degrees at the middle of the cut
local SWING_PUSH = Vector3.new(0, -0.05, -0.12) -- the eyes into the blow, studs
local swingAt, swingFor, swingDir = -math.huge, 0.4, 0
-- pitch, yaw, roll, up, ahead: what the cut being made asks for, what is shown, and what the one before it left over (it
-- dies away under the new one, so that a cut begun in the middle of another never makes the picture jump)
local CUT_FIELDS = { "pitch", "yaw", "roll", "up", "ahead" }
local cutWants: { [string]: number } = {}
local cutShown: { [string]: number } = { pitch = 0, yaw = 0, roll = 0, up = 0, ahead = 0 }
local cutLeft: { [string]: number } = { pitch = 0, yaw = 0, roll = 0, up = 0, ahead = 0 }
local cutBegan: number? = nil
local cutOn = false
local kickUntil = 0
-- a blow given or taken (ViewController.jolt): two springs, degrees; JOLT makes 1 degree asked for about 1 degree seen
local JOLT = 38
local joltPitch, joltPitchVel, joltRoll, joltRollVel = 0, 0, 0, 0
local joltAt = os.clock()
-- the dip is only on the picture: Roblox's camera begins each frame from where the last one looked, so what was added is
-- taken off again before it looks (left on, every blow turned the eyes a little further to the ground for good)
local joltShown: CFrame? = nil
local joltClean = CFrame.identity

-- what of your own body and gear your own eyes may see (see WHAT YOU SEE OF YOURSELF)
type Worn = { part: BasePart, thing: string }
local worn: { Worn } = {}
local wornBy: Model? = nil
local wornDirty = true
local handsShown = false

--==========================================================================
-- Small helpers
--==========================================================================
local function anyReason(): boolean
	return next(reasons) ~= nil
end

local function firstPerson(): boolean
	local camera = Workspace.CurrentCamera
	return cfg.FirstPerson and camera ~= nil and camera.CameraType == Enum.CameraType.Custom
end

-- One field of view for everyone (2026-11-14: the developer took the choice out of Settings and locked it to a standard).
local function fovChosen(): number
	return cfg.Fov.Default
end

local function inWorld(): boolean
	return game.PlaceId == Constants.PlaceIds.ForgottenLands or game.PlaceId == 0
end

local function bobOn(): boolean
	return player:GetAttribute("ViewBob") ~= false
end

--==========================================================================
-- The mouse
--==========================================================================

-- Is there a button to be pressed under here (a thing that is shown, with everything above it shown)?
local function hasButton(parent: Instance): boolean
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			if child:IsA("GuiButton") and child.Active and child.AbsoluteSize.X > 6 and child.AbsoluteSize.Y > 6 then
				return true
			end
			if hasButton(child) then
				return true
			end
		end
	end
	return false
end

--[[
	Is a panel (or anything else that needs the mouse) open? A panel is a screen drawn at order 15 or above (the
	Settings, the Muster Roll, the forge, the chapel, the train's board, the arrival scene...) that is showing a BUTTON:
	the lobby keeps several such screens switched on with nothing in them (found in play, 2026-11-11: an empty strip of
	the train's screen let the mouse go for ever). And the backpack's open pack.
]]
local function panelOpen(): boolean
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return false
	end
	for _, screen in gui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and screen.DisplayOrder >= 15 and screen:GetAttribute("TLK_NoMouse") ~= true then
			if hasButton(screen) then
				return true
			end
		end
	end
	local pack = gui:FindFirstChild("BackpackHud")
	local open = pack and pack:FindFirstChild("Pack", true)
	return open ~= nil and open:IsA("GuiObject") and open.Visible
end

--[[
	THE ARROW (2026-12-26, the developer: "never show the mouse, only the dot; the mouse is there when somebody pressed
	L"). It is seen only while there is something to do with it: L let it go, or a screen with buttons is open (and
	Roblox's own menu). Asked for every frame, so that nothing that changes it leaves it standing under the dot.
]]
local function drawArrow()
	local seen = not cfg.FirstPerson
		or GuiService.MenuIsOpen
		or reasons.panel == true
		or (reasons.key == true and not sceneOn)
	if UserInputService.MouseIconEnabled ~= seen then
		UserInputService.MouseIconEnabled = seen
	end
end

local function applyMouse()
	local free = anyReason()
	if modal then
		-- a visible Modal button is how Roblox lets the mouse go in first person
		modal.Visible = free
	end
	drawArrow()
	if dot then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		dot.Visible = not free and firstPerson() and not sceneOn and not waking and humanoid ~= nil and humanoid.Health > 0 and UserInputService.MouseEnabled
	end
end

--[[
	Lets the mouse go (`on` true) or takes it back, for `reason` (any name: each reason is kept apart, and the mouse is
	held again only when none is left).
]]
function ViewController.setFree(reason: string, on: boolean)
	local was = reasons[reason] == true
	if was == on then
		return
	end
	reasons[reason] = if on then true else nil
	applyMouse()
end

-- Is the mouse free right now (a panel is open, or L let it go)? A click is then a click on the screen, not a blow.
function ViewController.isFree(): boolean
	return anyReason()
end

-- Did the player let it go with L (and not a panel)?
function ViewController.isFreeByKey(): boolean
	return reasons.key == true
end

--[[
	A small line shown at the bottom while L has the mouse free. `text` is asked a few times a second: nil hides the
	line (nothing to do just now). `click` is what pressing it does.
]]
function ViewController.chip(id: string, text: () -> string?, click: () -> ())
	for _, have in chips do
		if have.id == id then
			have.text = text
			have.click = click
			return
		end
	end
	table.insert(chips, { id = id, text = text, click = click, button = nil })
end

local function drawChips()
	local holder = chipHolder
	if not holder then
		return
	end
	local byKey = reasons.key == true and not sceneOn
	local order = 0
	for _, chip in chips do
		local label = if byKey then chip.text() else nil
		local button = chip.button
		if label and not button then
			local made = Instance.new("TextButton")
			made.Name = chip.id
			made.AutoButtonColor = false
			made.BackgroundTransparency = 1
			made.Size = UDim2.fromOffset(360, 22)
			made.TextSize = 15
			made.TextColor3 = Theme.Color.Parchment
			made.TextTransparency = 0.12
			made.Text = ""
			Theme.applyFont(made, Theme.Role.Body)
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.new(0, 0, 0)
			stroke.Thickness = 1.4
			stroke.Transparency = 0.3
			stroke.Parent = made
			local rule = Instance.new("Frame")
			rule.Name = "Rule"
			rule.AnchorPoint = Vector2.new(0.5, 1)
			rule.Position = UDim2.new(0.5, 0, 1, 0)
			rule.Size = UDim2.new(0, 0, 0, 1)
			rule.BackgroundColor3 = Theme.Color.Gold
			rule.BackgroundTransparency = 0.25
			rule.BorderSizePixel = 0
			rule.Parent = made
			made.MouseEnter:Connect(function()
				made.TextColor3 = Theme.Color.GoldBright
				TweenService:Create(rule, Theme.Motion.Fast, { Size = UDim2.new(0, made.TextBounds.X + 12, 0, 1) }):Play()
			end)
			made.MouseLeave:Connect(function()
				made.TextColor3 = Theme.Color.Parchment
				TweenService:Create(rule, Theme.Motion.Fast, { Size = UDim2.new(0, 0, 0, 1) }):Play()
			end)
			made.Activated:Connect(function()
				chip.click()
			end)
			made.Parent = holder
			chip.button = made
			button = made
		end
		if button then
			button.Visible = label ~= nil
			if label then
				order += 1
				button.LayoutOrder = order
				button.Text = label
			end
		end
	end
end

local function drawHint()
	local label = hint
	if not label then
		return
	end
	local show = false
	local text = cfg.Hint.Locked
	if UserInputService.MouseEnabled and cfg.FirstPerson and not sceneOn and not waking then
		if reasons.key then
			show = true
			text = cfg.Hint.Free
		elseif not anyReason() and os.clock() - spawnedAt < cfg.Hint.Seconds then
			show = true
		end
	end
	label.Text = text
	local goal = if show then 0.25 else 1
	if math.abs(label.TextTransparency - goal) > 0.01 and label:GetAttribute("Goal") ~= goal then
		label:SetAttribute("Goal", goal)
		TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = goal }):Play()
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			TweenService:Create(stroke, TweenInfo.new(0.5), { Transparency = if show then 0.45 else 1 }):Play()
		end
	end
end

--==========================================================================
-- WHAT YOU SEE OF YOURSELF
--==========================================================================
--[[
	NOTHING (2026-12-26, the developer: "when a player turns the camera down I do not want the body seen at all, as if it
	were not there; only a very small part of the hand and the weapon it holds, and that only in the castle").

	So: the chest, the legs, the arms are never drawn on your own screen, in either place. What is IN A HAND is (the
	weapon, the shield on the arm, the lantern, a torch, the pick), and with it the hand that holds it, where
	configs/View.Body.Hands says so (the castle; in the lobby not even that). What hangs on the body (the bow on the back,
	the sword at the hip, the quiver, the lantern on the belt) is not: it would hang in the air.
	Your friends see all of you, and so do the scenes that look at you from outside.
]]
local LIMBS: { [string]: boolean } = {}
for _, name in {
	"UpperTorso", "LowerTorso", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg",
	"LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
} do
	LIMBS[name] = true
end

local casts: { [BasePart]: boolean } = {} -- what threw a shadow before it was in your own hand (and does again when you are seen from outside)

local function gatherWorn(character: Model)
	table.clear(worn)
	for _, d in character:GetDescendants() do
		-- (the head and what is worn on it are Roblox's to hide)
		if d:IsA("BasePart") and d.Name ~= "Head" and d.Name ~= "HumanoidRootPart" and not d:FindFirstAncestorWhichIsA("Accessory") then
			local top: Instance = d
			while top.Parent and top.Parent ~= character do
				top = top.Parent
			end
			table.insert(worn, { part = d, thing = if top == d and LIMBS[d.Name] then "(body)" else top.Name })
		end
	end
	wornBy = character
	wornDirty = false
end

-- Which hand has this thing in it just now: "Left", "Right", "None" (in a hand that is not drawn), or nil (it hangs
-- somewhere on the body, or is the body).
local function handOf(thing: string, character: Model): string?
	if thing == "(body)" or thing == "Quiver" or thing == "BeltHook" then
		return nil
	end
	local weaponId = string.match(thing, "^Weapon_(.+)$")
	if weaponId then
		if character:GetAttribute("WeaponDrawn") ~= true or character:GetAttribute("Weapon") ~= weaponId then
			return nil
		end
		local def = Config.get("Gear").Weapons[weaponId]
		return if def and cfg.Body.Bare[def.Kind] then "None" elseif def then def.Hand else "Right"
	elseif thing == "Shield" then
		return if character:GetAttribute("Shield") == "arm" then "Left" else nil
	elseif thing == "HeldLantern" then
		local lantern = character:FindFirstChild(thing)
		return if lantern and lantern:GetAttribute("OnBelt") ~= true then "Left" else nil
	elseif thing == "HeldTorch" then
		return "Left" -- (the burning one of the Pest House: World/TorchService)
	end
	return "Right" -- the pick, a lamp at work: whatever else is put on a body is put in the right hand
end

-- How much of a hand is drawn (0..1): only an edge of it may show, at the bottom of the picture (configs/View.Body.Edge).
local function handShare(hand: BasePart): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	local at = camera.CFrame:PointToObjectSpace(hand.Position)
	if at.Z > -0.05 then
		return 1 -- beside or behind the eyes: not in the picture anyway
	end
	local height = 0.5 + 0.5 * (at.Y / at.Z) / math.tan(math.rad(camera.FieldOfView) / 2)
	local edge = cfg.Body.Edge
	return math.clamp((height - edge[2]) / (edge[1] - edge[2]), 0, 1)
end

local function showBody(hidden: boolean)
	local character = player.Character
	if not character then
		return
	end
	if wornBy ~= character or wornDirty then
		gatherWorn(character)
	end
	local seen: { [string]: string } = {}
	local busy: { [string]: boolean } = {}
	if not hidden then
		for _, w in worn do
			if w.thing ~= "LeftHand" and w.thing ~= "RightHand" and seen[w.thing] == nil then
				local hand = handOf(w.thing, character)
				seen[w.thing] = hand or ""
				if hand then
					busy[hand] = true
				end
			end
		end
		if handsShown then
			seen.LeftHand = if busy.Left then "Left" else ""
			seen.RightHand = if busy.Right then "Right" else ""
		end
	end
	for _, w in worn do
		local hand = seen[w.thing]
		local want = if hand ~= nil and hand ~= "" then 0 else 1
		if want == 0 and (w.thing == "LeftHand" or w.thing == "RightHand") then
			want = 1 - handShare(w.part)
		end
		if w.part.LocalTransparencyModifier ~= want then
			w.part.LocalTransparencyModifier = want
		end
		--[[
			What you hold throws no shadow on your own screen (2026-12-30): the lantern hangs on the belt, BEHIND the shield and the
			hand, and with the shield in the corner of the picture half of every passage was black. (The bars of the lantern itself
			do: they are meant to run over the walls.)
		]]
		if w.part.CastShadow and w.thing ~= "HeldLantern" then
			casts[w.part] = true
			w.part.CastShadow = false
		end
	end
end

--==========================================================================
-- The eyes, every frame
--==========================================================================

--[[
	A scene that takes the camera (the arrival, a death, the train) must not turn the body. Roblox turns a first person
	body to face wherever the camera looks, a scripted camera included, so through the arrival scene the body followed
	every pan and every cut and spun round (measured 2026-11-13: up to 100 degrees a second): the speakers seemed to be
	turning their heads all the time, and none of what they did could be watched. While the camera is not Roblox's own
	the body is pinned (`AutoRotate` off); when the camera comes back the eyes are first turned to where the body
	already faces, so nothing swings.
]]
local pinned: Humanoid? = nil
local pinnedWas = true

local function pinBody(humanoid: Humanoid?, camera: Camera?)
	local scripted = cfg.FirstPerson and camera ~= nil and camera.CameraType ~= Enum.CameraType.Custom
	if pinned and (not scripted or pinned ~= humanoid) then
		local old = pinned
		pinned = nil
		if old.Parent then
			old.AutoRotate = pinnedWas
			local root = old.RootPart
			if not scripted and old == humanoid and root and camera then
				local ahead = root.CFrame.LookVector
				local flat = Vector3.new(ahead.X, 0, ahead.Z)
				if flat.Magnitude > 0.01 then
					local at = camera.CFrame.Position
					camera.CFrame = CFrame.lookAt(at, at + flat.Unit)
				end
			end
		end
	end
	if scripted and humanoid and not pinned then
		pinned = humanoid
		pinnedWas = humanoid.AutoRotate
		humanoid.AutoRotate = false
	end
end

--[[
	YOU FALL (2026-12-24). Your eyes go down with your own head and stay where it lies: the picture tips over onto its
	side, the floor right under it, and is still but for a slow breath. It is not the head's own frame (a face pressed
	into the flagstones sees nothing): only how far down the head has come is taken from the body, the way it looks is
	chosen here for each fall. While you wait for a friend, the picture is over the shoulder of one who still stands
	(`watch`). When you get up the eyes open again, looking where the new body looks.
]]
local fallenAt: number? = nil
local fallYaw = 0
local fallEyes = Vector3.zero
local fallK = 0
local fallBody: Model? = nil
local watched: Player? = nil
local watchFrame: CFrame? = nil
local watchParams = RaycastParams.new()
watchParams.FilterType = Enum.RaycastFilterType.Exclude
-- by fall (character's `Fall`): degrees up (+) or down, and onto which side
local FALL_LOOK: { [number]: { pitch: number, roll: number, turn: number } } = {
	{ pitch = 3, roll = 62, turn = 10 }, -- on its face: the cheek on the stones
	{ pitch = 34, roll = -14, turn = 0 }, -- on its back: up along its own body
	{ pitch = 2, roll = -66, turn = -8 }, -- to its knees and over
	{ pitch = 5, roll = 70, turn = 20 },
	{ pitch = 5, roll = -70, turn = -20 },
	{ pitch = 2, roll = 56, turn = 14 }, -- folded up
	{ pitch = 2, roll = 62, turn = 0 },
}

local function wholeBody(character: Model)
	-- seen from outside: Roblox hides the head of a first person body, and ours hides what is on its back
	for _, d in character:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Decal")) and d.LocalTransparencyModifier ~= 0 then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
	for part in casts do
		if part.Parent then
			part.CastShadow = true
		end
	end
	table.clear(casts)
end

local function fallenView(dt: number, character: Model, camera: Camera)
	local head = character:FindFirstChild("Head")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (head and head:IsA("BasePart") and root and root:IsA("BasePart")) then
		return
	end
	if not fallenAt or fallBody ~= character then
		fallenAt = os.clock()
		fallBody = character
		local look = camera.CFrame.LookVector
		fallYaw = math.atan2(-look.X, -look.Z)
		fallEyes = camera.CFrame.Position
		fallK = 0
		watched, watchFrame = nil, nil
	end

	local friend = watched
	local theirs = friend and friend.Character
	local theirHead = theirs and theirs:FindFirstChild("Head")
	local theirRoot = theirs and theirs:FindFirstChild("HumanoidRootPart")
	if theirs and theirHead and theirHead:IsA("BasePart") and theirRoot and theirRoot:IsA("BasePart") then
		local look = theirRoot.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
		local at = theirHead.Position + Vector3.new(0, 0.6, 0)
		watchParams.FilterDescendantsInstances = { theirs, character }
		local back = -flat * 7.5 + Vector3.new(0, 1.7, 0) + flat:Cross(Vector3.yAxis) * 1.4
		local wall = Workspace:Spherecast(at, 0.5, back, watchParams)
		local eyes = at + back * (if wall then math.clamp(wall.Distance / back.Magnitude, 0.12, 1) else 1)
		local want = CFrame.lookAt(eyes, at + flat * 6)
		local was = watchFrame
		local now = if was and (was.Position - eyes).Magnitude < 40 then was:Lerp(want, 1 - math.exp(-dt * 6)) else want
		watchFrame = now
		camera.CFrame = now
		camera.FieldOfView = 60
		wholeBody(character)
		return
	end
	watchFrame = nil

	local ground = character:GetAttribute("FallGround")
	local floor = root.Position.Y - (if typeof(ground) == "number" then ground else 3)
	local stand = 4.4 * math.clamp(root.Size.Y / 2, 0.5, 1.3)
	local down = math.clamp((stand - (head.Position.Y - floor)) / (stand - 1), 0, 1)
	fallK += (down - fallK) * (1 - math.exp(-dt * 13))
	local which = character:GetAttribute("Fall")
	local look = FALL_LOOK[if typeof(which) == "number" then which else 3] or FALL_LOOK[3]
	local want = Vector3.new(head.Position.X, math.max(head.Position.Y + 0.15, floor + 0.75), head.Position.Z)
	-- the eyes stay on this side of the earth: in a dug passage the head may come to lie in the bank or under a heap, and
	-- from inside the ground one sees the whole castle from below
	watchParams.FilterDescendantsInstances = { character }
	local chest = Vector3.new(root.Position.X, math.max(root.Position.Y, floor + 2.6), root.Position.Z)
	local over = Vector3.new(want.X - chest.X, 0, want.Z - chest.Z)
	if over.Magnitude > 0.05 then
		local wall = Workspace:Raycast(chest, over + over.Unit * 0.9, watchParams)
		if wall then
			local kept = over.Unit * math.max(0, wall.Distance - 0.9)
			want = Vector3.new(chest.X + kept.X, want.Y, chest.Z + kept.Z)
		end
	end
	local under = Workspace:Raycast(Vector3.new(want.X, chest.Y, want.Z), Vector3.new(0, -7, 0), watchParams)
	if under then
		want = Vector3.new(want.X, math.max(want.Y, under.Position.Y + 1.05), want.Z)
	end
	fallEyes += (want - fallEyes) * (1 - math.exp(-dt * 16))
	local t = os.clock() - (fallenAt :: number)
	local breath = math.sin(t * 1.5) * math.clamp((t - 1.5) / 2, 0, 1)
	local k = fallK * fallK
	-- on the way it nods the way it is going, and comes level as it lands
	local nod = math.sin(math.pi * math.clamp(fallK, 0, 1)) * (if look.pitch > 20 then 22 else -26)
	camera.CFrame = CFrame.new(fallEyes + Vector3.new(0, breath * 0.03, 0))
		* CFrame.Angles(0, fallYaw + math.rad(look.turn * k), 0)
		* CFrame.Angles(math.rad(look.pitch * k + nod + breath * 0.5), 0, 0)
		* CFrame.Angles(0, 0, math.rad(look.roll * k + breath * 0.7))
	camera.FieldOfView = fovChosen() - 6 * k
	showBody(true)
end

-- While you lie there: look over this friend's shoulder (nil: back to your own eyes).
function ViewController.watch(friend: Player?)
	watched = friend
end

-- Over whose shoulder you look just now (nil: you see with your own eyes).
function ViewController.watching(): Player?
	return watched
end

-- You are on your feet again, facing `look`: the eyes open.
function ViewController.risen(look: Vector3?)
	fallenAt, fallBody, watched, watchFrame = nil, nil, nil, nil
	local camera = Workspace.CurrentCamera
	if camera and look and cfg.FirstPerson then
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.05 then
			local at = camera.CFrame.Position
			joltShown = nil
			camera.CFrame = CFrame.lookAt(at, at + flat.Unit)
		end
	end
	if not sceneOn then
		woke = false
		ViewController.wake(cfg.Wake.RisenSeconds)
	end
end

local turnBy = 0 -- (ViewController.turn: what carries you has turned by so much since the last picture)

-- before Roblox's camera reads them: where the eyes are, how wide they see
-- THE MOUSE STAYS HELD (2026-11-14, the developer: "in full screen with the mouse locked, the camera sticks"). After
-- Roblox's own menu, an alt-tab or a click on the window's edge in full screen, the engine can leave the mouse loose until
-- the next click: the picture then stops following the hand. While nothing asks for it free and the window has the
-- focus, the mouse is put back in the middle every frame.
local windowFocused = true

local function keepHeld()
	if not windowFocused or anyReason() or sceneOn or not firstPerson() then
		return
	end
	if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
end

local function stepBefore(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if joltShown and camera and camera.CFrame == joltShown then
		camera.CFrame = joltClean
	end
	joltShown = nil
	if turnBy ~= 0 then
		if camera and camera.CameraType == Enum.CameraType.Custom then
			camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(0, turnBy, 0) * camera.CFrame.Rotation
		end
		turnBy = 0
	end
	keepHeld()
	drawArrow()
	pinBody(humanoid, camera)
	if not (humanoid and root and root:IsA("BasePart") and camera) then
		return
	end
	if humanoid.Health <= 0 then
		return -- (fallenView, after Roblox's camera)
	end
	if not firstPerson() then
		if humanoid.CameraOffset ~= Vector3.zero and not cfg.FirstPerson then
			humanoid.CameraOffset = Vector3.zero
		end
		return
	end
	local now = os.clock()
	local bob = cfg.Bob
	local phase, moving, run, aside, landed = BodyAnimController.localStep()

	-- the step
	local want = Vector3.zero
	local lean = -aside * moving * bob.StrafeLean
	if bobOn() and moving > 0.01 and humanoid.FloorMaterial ~= Enum.Material.Air then
		local up = bob.WalkUp + (bob.RunUp - bob.WalkUp) * run
		local side = bob.WalkSide + (bob.RunSide - bob.WalkSide) * run
		local fall = 0.5 + 0.5 * math.cos(4 * math.pi * (phase - 0.07)) -- 1 just after each foot lands
		local sway = math.sin(2 * math.pi * phase)
		want = Vector3.new(side * sway, up * (0.5 - fall), 0) * moving
		lean += bob.Lean * sway * moving
	end

	-- a landing
	if landed > 0 then
		landGoal = math.max(landGoal, bob.Land * math.clamp(landed / 45, 0.3, 1))
	end
	landGoal *= math.exp(-dt * 6.5)

	-- a dash
	local dashDip, dashFov = 0, 0
	local a = (now - dashAt) / dashFor
	if a >= 0 and a < 1 then
		local arc = math.sin(math.pi * a)
		dashDip = cfg.Dash.Dip * arc
		dashFov = cfg.DashFov * (1 - a) * (1 - a)
		lean += -dashSide * cfg.Dash.Lean * arc
	end

	-- in the water
	local swims = now - afloatAt < 0.15 and afloatEyes ~= nil
	if swims then
		wetEyes = afloatEyes :: Vector3
		lean += afloatLean
	end
	wetNow += ((if swims then 1 else 0) - wetNow) * (1 - math.exp(-14 * dt))

	-- a cut: the picture goes with it (or one smooth lean that way and back, the eyes into it at the strike)
	local swingPush = Vector3.zero
	local sa = (now - swingAt) / swingFor
	local move, at, began = BodyAnimController.localCut()
	if began ~= cutBegan then
		cutBegan = began
		for _, field in CUT_FIELDS do
			cutLeft[field] = cutShown[field]
		end
	end
	cutOn = move ~= nil and SwordMoves.view(move, at, cutWants)
	for _, field in CUT_FIELDS do
		cutLeft[field] *= math.exp(-dt * 13)
		cutShown[field] = (if cutOn then cutWants[field] else 0) + cutLeft[field]
	end
	local much = if bobOn() then 1 else 0.35
	local swingNow = Vector3.new(0, cutShown.up, -cutShown.ahead) * much
	if not cutOn and sa >= 0 and sa < 1 then
		local arc = math.sin(math.pi * sa)
		lean += swingDir * SWING_LEAN * arc
		swingPush = SWING_PUSH * arc * arc
	end

	local kick = (if now < kickUntil then kickOffset else Vector3.zero) + swingPush
	local ease = math.min(1, dt * bob.Ease)
	eyeOffset += (want + Vector3.new(0, -landGoal - dashDip, 0) + kick - eyeOffset) * ease
	leanNow += (lean - leanNow) * ease

	-- (a cut's own shift is not eased: its curve is smooth already, and it must be there when the blade is)
	-- the eyes sit a little up and forward of the head's middle
	local scale = math.clamp(root.Size.Y / 2, 0.4, 1.2)
	-- crouched: down and ahead with the head, over the knees (configs/Crouch.EyeShift; the hips are already lower)
	local ducked = humanoid:GetAttribute("Crouching") == true
	crouchNow += ((if ducked then 1 else 0) - crouchNow) * math.min(1, dt * 10)
	local crouchEye = Config.get("Crouch").EyeShift * crouchNow
	local offset = Vector3.new(cfg.Eye.X, cfg.Eye.Y * scale, cfg.Eye.Z) + eyeOffset + swingNow + crouchEye
	if wetNow > 0.004 then
		-- (a swimmer lies on his belly, and what is over his head for Roblox's camera with him: so both places of the eyes are
		-- worked out in the world's directions, one goes over into the other, and that is turned back into the lying body's)
		local lies = root.CFrame.Rotation
		local ahead = Vector3.new(lies.LookVector.X, 0, lies.LookVector.Z)
		if ahead.Magnitude < 0.5 then
			ahead = Vector3.new(lies.UpVector.X, 0, lies.UpVector.Z)
		end
		local upright = if ahead.Magnitude > 0.05 then CFrame.lookAlong(Vector3.zero, ahead.Unit) else CFrame.identity
		local eyes = (upright * (NECK + offset)):Lerp(wetEyes, wetNow)
		offset = lies:Inverse() * eyes - NECK
	end
	humanoid.CameraOffset = offset

	if not waking then
		local wantAdd = cfg.RunFov * run * moving + dashFov
		fovAdd += (wantAdd - fovAdd) * math.min(1, dt * 9)
		camera.FieldOfView = fovChosen() + fovAdd - (if now - throbAt < 0.15 then throbBy else 0)
	end
end

-- after Roblox's camera: the lean of the picture, and what you hold shown
local function stepAfter()
	if not firstPerson() then
		return
	end
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	local dt = math.min(0.1, now - joltAt)
	joltAt = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health <= 0 and camera then
		joltPitch, joltPitchVel, joltRoll, joltRollVel = 0, 0, 0, 0
		joltShown = nil
		fallenView(dt, character, camera)
		return
	end
	-- (in small steps, so it is the same spring at 30 pictures a second as at 144)
	while dt > 0 do
		local h = math.min(dt, 1 / 120)
		joltPitchVel += (-330 * joltPitch - 21 * joltPitchVel) * h
		joltPitch += joltPitchVel * h
		joltRollVel += (-330 * joltRoll - 21 * joltRollVel) * h
		joltRoll += joltRollVel * h
		dt -= h
	end
	local much = if bobOn() then 1 else 0.35
	local pitch = joltPitch + cutShown.pitch * much
	local yaw = cutShown.yaw * much
	local roll = leanNow + joltRoll + cutShown.roll * much
	if camera and (math.abs(roll) > 0.01 or math.abs(pitch) > 0.01 or math.abs(yaw) > 0.01) then
		joltClean = camera.CFrame
		camera.CFrame = joltClean * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
		joltShown = camera.CFrame
	end
	local a = (os.clock() - dashAt) / dashFor
	showBody((a >= 0 and a < 1.08) or os.clock() - afloatAt < 0.15)
end

--[[
	A dash began (Controllers/MovementController): `side` is how much of it goes to the right (-1 left .. 1 right, the
	picture leans away from it), `seconds` how long it lasts. The eyes dip and come up; what you hold is not drawn until
	it is over (you are inside it, and it is busy).
]]
function ViewController.dash(side: number, seconds: number)
	dashAt = os.clock()
	dashFor = math.max(seconds, 0.1)
	dashSide = math.clamp(side, -1, 1)
end

-- One of your own cuts began (`attack` is which of the weapon's row it is: a cut without a picture of its own leans one way
-- if it is an odd one, the other way if it is even).
local function onSwing(_: string, rate: number, attack: number)
	swingAt = os.clock()
	swingFor = math.clamp(0.42 / math.max(rate, 0.2), 0.2, 0.9)
	swingDir = if attack % 2 == 1 then 1 else -1
end

-- A blow, given or taken: the picture is thrown `pitch` degrees (up is +) and `roll` degrees and springs back.
-- With the walking bob switched off in Settings only a third of it is left.
function ViewController.jolt(pitch: number, roll: number)
	local share = if bobOn() then 1 else 0.35
	joltPitchVel += pitch * share * JOLT
	joltRollVel += roll * share * JOLT
end

-- The picture draws together by `degrees` (a beat of the heart: Client/Controllers/DreadController). Said again at every
-- picture for as long as it lasts; not said, it is over.
function ViewController.throb(degrees: number)
	throbBy = degrees
	throbAt = os.clock()
end

-- In the water, or on the way out of it (Client/Controllers/SwimController): the eyes are `eyes` from the middle of the body (in the
-- world's directions; nil: where they are on land), the picture leans by `lean` degrees, and what you hold is put away. Said again
-- at every picture for as long as it lasts; not said, it is over.
function ViewController.afloat(eyes: Vector3?, lean: number)
	afloatEyes, afloatLean, afloatAt = eyes, lean, os.clock()
end

-- What you sit in turns, and your eyes with it (Client/Controllers/RideController): `radians` to the left, once more at every picture.
function ViewController.turn(radians: number)
	turnBy += radians
end

-- A knock to the eyes for a moment (a pick striking stone): `offset` in studs, for `seconds`.
function ViewController.kick(offset: Vector3, seconds: number)
	kickOffset = offset
	kickUntil = os.clock() + seconds
end

--==========================================================================
-- Opening the eyes
--==========================================================================
local function lid(parent: Instance, top: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = if top then "UpperLid" else "LowerLid"
	f.AnchorPoint = Vector2.new(0.5, if top then 0 else 1)
	f.Position = UDim2.fromScale(0.5, if top then 0 else 1)
	f.Size = UDim2.fromScale(1.2, 0.56)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = parent
	-- a soft edge where the lids meet
	local edge = Instance.new("UIGradient")
	edge.Rotation = if top then 90 else -90
	edge.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.82, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	edge.Parent = f
	return f
end

-- Eyes that will not stay open: the lids come down over the picture by `cover` (0 open .. 1 shut), the upper one farther than the
-- lower, as tired ones do. Nothing is taken from the player: they walk and look as before. (Shared/Fear/Frights/TiredEyes)
local tired: { gui: ScreenGui, upper: Frame, lower: Frame }? = nil
function ViewController.lids(cover: number)
	local have = tired
	if cover <= 0.001 then
		if have then
			have.gui.Enabled = false
		end
		return
	end
	if not have then
		local gui = Instance.new("ScreenGui")
		gui.Name = "TiredEyes"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 13 -- (under the eyes that open, under every panel)
		gui.Parent = player:WaitForChild("PlayerGui")
		have = { gui = gui, upper = lid(gui, true), lower = lid(gui, false) }
		tired = have
	end
	local l = have :: any
	local k = math.min(cover, 1)
	l.upper.Size = UDim2.fromScale(1.2, 0.82 * k)
	l.lower.Size = UDim2.fromScale(1.2, 0.36 * k)
	l.gui.Enabled = true
end

--[[
	The eyes open on the place: black, a slit, shut, half, a last small blink, open; the blur clears and the view settles
	from narrow to the player's own. Nothing is taken from the player meanwhile: they can already walk.
]]
function ViewController.wake(seconds: number?)
	local wake = cfg.Wake
	if woke or waking or not wake.Enabled or not cfg.FirstPerson then
		woke = true
		return
	end
	woke = true
	waking = true
	local total = seconds or wake.Seconds
	spawnedAt = os.clock() + total -- the key's hint is shown once the eyes are open
	task.spawn(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "WakeEyes"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 14 -- under every panel, over the play screen (and it does not ask for the mouse)
		gui.Parent = player:WaitForChild("PlayerGui")
		local upper, lower = lid(gui, true), lid(gui, false)
		local blur = Instance.new("BlurEffect")
		blur.Name = "TLK_WakeBlur"
		blur.Size = wake.Blur
		blur.Parent = Lighting

		local camera = Workspace.CurrentCamera
		if camera then
			camera.FieldOfView = wake.FromFov
		end
		-- how far the lids are apart (0 shut .. 1 open) at each share of the time, and the blur left
		local beats = {
			{ 0.00, 0.00, 1.0 },
			{ 0.10, 0.00, 1.0 },
			{ 0.24, 0.20, 1.0 },
			{ 0.31, 0.00, 0.9 },
			{ 0.50, 0.58, 0.6 },
			{ 0.56, 0.30, 0.55 },
			{ 0.80, 1.00, 0.12 },
			{ 1.00, 1.00, 0.0 },
		}
		local started = os.clock()
		while true do
			local t = (os.clock() - started) / total
			if t >= 1 then
				break
			end
			local i = 1
			while i < #beats and beats[i + 1][1] <= t do
				i += 1
			end
			local a, b = beats[i], beats[math.min(i + 1, #beats)]
			local span = b[1] - a[1]
			local k = if span > 0 then (t - a[1]) / span else 1
			k = k * k * (3 - 2 * k)
			local open = a[2] + (b[2] - a[2]) * k
			local haze = a[3] + (b[3] - a[3]) * k
			-- each lid covers a little more than half when shut and is gone when open
			local cover = 0.56 * (1 - open)
			upper.Size = UDim2.fromScale(1.2, cover)
			lower.Size = UDim2.fromScale(1.2, cover)
			blur.Size = wake.Blur * haze
			local cam = Workspace.CurrentCamera
			if cam and cam.CameraType == Enum.CameraType.Custom then
				local settle = math.clamp((t - 0.3) / 0.7, 0, 1)
				settle = 1 - (1 - settle) ^ 3
				cam.FieldOfView = wake.FromFov + (fovChosen() - wake.FromFov) * settle
			end
			RunService.RenderStepped:Wait()
		end
		gui:Destroy()
		blur:Destroy()
		waking = false
		spawnedAt = os.clock()
		applyMouse()
	end)
end

-- A scene has taken the screen (the arrival): nothing of ours is drawn over it, and the mouse is free for its button.
function ViewController.sceneBegan()
	sceneOn = true
	ViewController.setFree("scene", true)
end

-- The scene is over; `open` true opens the eyes on the place.
function ViewController.sceneEnded(open: boolean)
	sceneOn = false
	ViewController.setFree("scene", false)
	if open then
		woke = false
		ViewController.wake()
	end
end

--==========================================================================
-- Build
--==========================================================================
local function build()
	local playerGui = player:WaitForChild("PlayerGui")

	local free = Instance.new("ScreenGui")
	free.Name = "MouseFree"
	free.ResetOnSpawn = false
	free.DisplayOrder = 1
	free.Parent = playerGui
	local button = Instance.new("TextButton")
	button.Name = "Modal"
	button.Modal = true
	button.Text = ""
	button.BackgroundTransparency = 1
	-- (it has to be ON the screen to count: put outside it, at -10,-10, the mouse stayed held. Found in play 2026-11-11.)
	button.Size = UDim2.fromOffset(2, 2)
	button.Position = UDim2.fromOffset(0, 0)
	button.AutoButtonColor = false
	button.Visible = false
	button.Parent = free
	modal = button

	local dotGui = Instance.new("ScreenGui")
	dotGui.Name = "ViewDot"
	dotGui.ResetOnSpawn = false
	dotGui.IgnoreGuiInset = true -- the true middle of the screen, where the mouse is held
	dotGui.DisplayOrder = 9
	dotGui.Parent = playerGui
	local d = Instance.new("Frame")
	d.Name = "Dot"
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromScale(0.5, 0.5)
	d.Size = UDim2.fromOffset(cfg.Dot.Size, cfg.Dot.Size)
	d.BackgroundColor3 = cfg.Dot.Color
	d.BackgroundTransparency = cfg.Dot.Transparency
	d.BorderSizePixel = 0
	d.Visible = false
	d.Parent = dotGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = d
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.new(0, 0, 0)
	edge.Thickness = 1
	edge.Transparency = 0.35
	edge.Parent = d
	dot = d

	local hintGui = Instance.new("ScreenGui")
	hintGui.Name = "ViewHint"
	hintGui.ResetOnSpawn = false
	hintGui.IgnoreGuiInset = true
	hintGui.DisplayOrder = 9
	hintGui.Parent = playerGui
	local holder = Instance.new("Frame")
	holder.Name = "Lines"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -118)
	holder.Size = UDim2.fromOffset(420, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.BackgroundTransparency = 1
	holder.Parent = hintGui
	-- above the weapon bar; on a low window never so high that it lies on a prompt (UI/PromptUi: 10.5% under the middle)
	local function placeLines()
		local camera = Workspace.CurrentCamera
		local tall = if camera then camera.ViewportSize.Y else 720
		local under = tall / 2 + math.clamp(tall * 0.105, 30, 92) + 86
		holder.Position = UDim2.new(0.5, 0, 0, math.max(tall - 118, under))
	end
	placeLines()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeLines)
	end
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.Padding = UDim.new(0, 2)
	list.Parent = holder
	chipHolder = holder
	local label = Instance.new("TextLabel")
	label.Name = "Key"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(420, 18)
	label.LayoutOrder = 1000
	label.TextSize = 13
	label.TextColor3 = Theme.Color.Cream
	label.TextTransparency = 1
	label.Text = cfg.Hint.Locked
	Theme.applyFont(label, Theme.Role.Body)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1.2
	stroke.Transparency = 1
	stroke.Parent = label
	label.Parent = holder
	hint = label
end

--==========================================================================
function ViewController.Init() end

function ViewController.Start()
	-- your own cuts lean the picture (BodyAnimController tells of them: it cannot require this module)
	BodyAnimController.onLocalSwing(onSwing)
	cfg = Config.get("View")
	handsShown = if inWorld() then cfg.Body.Hands.World else cfg.Body.Hands.Hub
	build()

	if cfg.FirstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	end

	-- L: the mouse free, the mouse held
	ContextActionService:BindAction("TLKMouseFree", function(_, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin and not sceneOn and UserInputService:GetFocusedTextBox() == nil then
			ViewController.setFree("key", not reasons.key)
			drawChips()
			drawHint()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode[cfg.UnlockKey])

	UserInputService.WindowFocused:Connect(function()
		windowFocused = true
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		windowFocused = false
	end)
	RunService:BindToRenderStep("TLK_ViewEyes", Enum.RenderPriority.Camera.Value - 1, stepBefore)
	RunService:BindToRenderStep("TLK_ViewBody", Enum.RenderPriority.Camera.Value + 1, stepAfter)

	-- a few times a second: is a panel open, what do the lines say
	task.spawn(function()
		while true do
			ViewController.setFree("panel", panelOpen())
			-- Roblox's own menu frees the mouse itself; a body that died gives it back to the screens that follow
			applyMouse()
			drawChips()
			drawHint()
			task.wait(0.1) -- (0.2 until 2026-11-14: a panel that closed left the mouse loose for up to a fifth of a second)
		end
	end)

	-- where you look, for your friends' eyes
	local look = cfg.Look
	local sendLook = Net.getUnreliable("LookSync")
	local lastSent, lastAt = 0, 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lastAt < 1 / look.SendHz then
			return
		end
		local camera = Workspace.CurrentCamera
		local pitch = 0
		if camera and firstPerson() then
			pitch = math.deg(math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)))
		end
		pitch = math.floor(pitch * 2 + 0.5) / 2
		if math.abs(pitch - lastSent) >= look.SendStep or (pitch ~= lastSent and now - lastAt > 0.5) then
			lastSent, lastAt = pitch, now
			sendLook:FireServer(pitch)
		end
	end)

	local function onCharacter(character: Model)
		spawnedAt = os.clock()
		wornDirty = true
		eyeOffset = Vector3.zero
		landGoal = 0
		character.DescendantAdded:Connect(function()
			wornDirty = true
		end)
		character.DescendantRemoving:Connect(function()
			wornDirty = true
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end

	-- the eyes open once the loading screen (and, in the castle, the arrival scene) is over
	local function loaded()
		task.delay(if inWorld() then 3 else 0.4, function()
			if not sceneOn and not woke then
				ViewController.wake()
			end
		end)
	end
	-- (TLKLoaded now comes BEFORE the screen goes, while a party waits at the gate: the screen going is TLKScreenGone)
	if ReplicatedFirst:GetAttribute("TLKScreenGone") then
		loaded()
	else
		local once = false
		ReplicatedFirst:GetAttributeChangedSignal("TLKScreenGone"):Connect(function()
			if not once and ReplicatedFirst:GetAttribute("TLKScreenGone") then
				once = true
				loaded()
			end
		end)
	end

	GuiService.MenuOpened:Connect(applyMouse)
	GuiService.MenuClosed:Connect(applyMouse)

	log:info(("ready: first person %s, %s lets the mouse go, field of view %d"):format(tostring(cfg.FirstPerson), cfg.UnlockKey, fovChosen()))
end

return ViewController
