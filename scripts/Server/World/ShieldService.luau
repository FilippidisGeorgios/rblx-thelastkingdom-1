--!strict
--[[
	ShieldService
	The shield every player carries (configs/Shield, docs/systems/Gear.md): on the left arm or on the back, raised or lowered, and
	what it takes of a blow (rules in Domain/Guard).

	The client only ASKS (`RequestShield`): { action = "take" } moves it between the arm and the back, { action = "guard", on }
	raises and lowers it. This service decides:
	  * WHERE IT IS. On the arm if the player wants it there and the weapon in hand leaves the left hand free; else on the back
	    (and on the back all through a scene: World/IntroService's waiting poses need both arms).
	    One model held by one joint that is moved, like the weapons (World/WeaponVisualService). It wears the skin the player
	    chose (Services/WardrobeService, Shared/SkinLook).
	  * THE LANTERN AND THE SHIELD want the same hand. The shield on the arm hangs the lantern on the belt; a player who takes the
	    lantern in the hand has the shield on the back.
	  * THE GUARD. Up: the body walks slower and cannot run, its breath comes back slower (Services/MovementService.setGuard), and
	    a modifier of the damage takes the shield's share of what comes from the front and spends breath for it.

	Published on the character: `Shield` ("arm" or "back"), `Guarding` (true while it is up), `ShieldHit` (counts the blows it
	took: every client plays the knock). To the owner alone, `ShieldEvent`: { kind = "blocked" } or { kind = "broken" }.

	Place: Forgotten Lands ONLY (Server/World: nobody fights in the lobby).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local Guard = require(Server.Domain.Guard)
local AvatarService = require(Server.Services.AvatarService)
local GameService = require(Server.Services.GameService)
local MovementService = require(Server.Services.MovementService)
local WardrobeService = require(Server.Services.WardrobeService)
local CombatService = require(script.Parent.CombatService)
local LanternService = require(script.Parent.LanternService)
local WeaponVisualService = require(script.Parent.WeaponVisualService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local SkinLook = require(ReplicatedStorage.Shared.SkinLook)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local ShieldService = {}

ShieldService.Name = "ShieldService"

local log = Logger.new("ShieldService")

local WEAPON = "shield" -- its name in configs/Skins
local MODEL = "Shield"
local JOINT = "ShieldGrip"

type State = {
	wanted: boolean, -- the player wants it on the arm
	onArm: boolean,
	guarding: boolean,
	brokenUntil: number,
	character: Model?, -- the body it was made for
	joint: Motor6D?,
	hits: number,
	lastTake: number,
	moving: boolean, -- this service is moving the lantern itself just now
}

local states: { [Player]: State } = {}
local event: RemoteEvent

local function cfg(): any
	return Config.get("Shield")
end

local function stateOf(player: Player): State
	local s = states[player]
	if not s then
		s = {
			wanted = cfg().OnArmAtFirst,
			onArm = false,
			guarding = false,
			brokenUntil = 0,
			character = nil,
			joint = nil,
			hits = 0,
			lastTake = 0,
			moving = false,
		}
		states[player] = s
	end
	return s
end

local function living(player: Player): Model?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then character else nil
end

-- Does the weapon in hand leave the left hand free?
local function handFree(player: Player): boolean
	local weaponId = WeaponVisualService.inHand(player)
	local def = weaponId and Config.get("Gear").Weapons[weaponId]
	return not (def and (def.TwoHanded or def.Hand == "Left"))
end

--==========================================================================
-- Raised and lowered
--==========================================================================
local function setGuard(player: Player, on: boolean)
	local state = stateOf(player)
	if state.guarding == on then
		return
	end
	state.guarding = on
	local g = cfg().Guard
	MovementService.setGuard(player, if on then g.SpeedMult else nil)
	MovementService.setRefillScale(player, if on then g.RefillScale else 1)
	if state.character and state.character.Parent then
		state.character:SetAttribute("Guarding", if on then true else nil)
	end
end

local function onGuard(player: Player, on: boolean)
	if not on then
		setGuard(player, false)
		return
	end
	local state = stateOf(player)
	if not living(player) or not state.onArm or os.clock() < state.brokenUntil then
		return
	end
	if MovementService.breath(player) < cfg().Guard.LeastToRaise then
		return
	end
	setGuard(player, true)
end

--==========================================================================
-- On the arm, on the back
--==========================================================================
local function seat(player: Player)
	local state = stateOf(player)
	local character, joint = state.character, state.joint
	if not (character and joint and character.Parent) then
		return
	end
	-- (a torch wants that hand: World/TorchService)
	local onArm = state.wanted and handFree(player) and character:GetAttribute("ScenePose") == nil and not character:FindFirstChild("HeldTorch")
	local at = if onArm then cfg().Arm else cfg().Back
	local limb = character:FindFirstChild(at.Part)
	if not (limb and limb:IsA("BasePart")) then
		return
	end
	joint.Part0 = limb
	joint.C0 = at.At
	joint.Parent = limb
	state.onArm = onArm
	character:SetAttribute("Shield", if onArm then "arm" else "back")
	if not onArm then
		setGuard(player, false)
	elseif player:GetAttribute("LanternBelt") ~= true and LanternService.has(player) then
		-- one hand, one thing: the lantern goes to the belt
		state.moving = true
		LanternService.setBelt(player, true)
		state.moving = false
	end
end

-- Makes the shield afresh on `character` (a new body, or another skin).
local function build(player: Player, character: Model)
	local state = stateOf(player)
	local old = character:FindFirstChild(MODEL)
	if old then
		old:Destroy()
	end
	if state.joint then
		state.joint:Destroy()
		state.joint = nil
	end
	local worn = WardrobeService.worn(player, WEAPON) or "shield_smith"
	local look = SkinLook.of(worn, true) or SkinLook.of("shield_smith", true)
	if not look then
		log:warn("no shield in ReplicatedStorage.WeaponModels: run tools/BuildWeaponModels in this place")
		return
	end
	local model = Instance.new("Model")
	model.Name = MODEL
	local hold = Instance.new("Part")
	hold.Name = "Hold"
	hold.Size = Vector3.new(0.2, 0.2, 0.2)
	hold.Transparency = 1
	hold.CastShadow = false
	hold.CanCollide, hold.CanQuery, hold.CanTouch, hold.Massless = false, false, false, true
	hold.CFrame = CFrame.new()
	hold.Parent = model
	model.PrimaryPart = hold
	look:PivotTo(CFrame.new())
	model:SetAttribute("Size", look:GetExtentsSize()) -- (its bearer's screen keeps its corner clear of the bag)
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			local w = Instance.new("Weld") -- (its frame written in it: see Domain/GearModels)
			w.C0 = d.CFrame
			w.Part0, w.Part1 = hold, d
			w.Parent = d
			d.Parent = model
		end
	end
	look:Destroy()
	local joint = Instance.new("Motor6D")
	joint.Name = JOINT
	joint.Part1 = hold
	state.character, state.joint = character, joint
	seat(player) -- the joint first, the model after: it is never loose
	if joint.Part0 then
		model.Parent = character
	else
		model:Destroy()
		joint:Destroy()
		state.joint = nil
	end
end

local function onTake(player: Player)
	local state = stateOf(player)
	local now = os.clock()
	if not living(player) or now - state.lastTake < 0.25 then
		return
	end
	state.lastTake = now
	state.wanted = not state.wanted
	seat(player)
end

--==========================================================================
-- A blow on it
--==========================================================================
local function modifier(context: any)
	local model = context.target.model
	local player = model and Players:GetPlayerFromCharacter(model)
	local state = player and states[player]
	if not (player and state and state.guarding and state.character == model) then
		return
	end
	local source = context.source
	local from = source and source.model
	if not from or context.request.damageType == "True" or context.amount <= 0 then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local rules = cfg().Guard
	if not Guard.covers(rules, root.CFrame.LookVector, from:GetPivot().Position - root.Position) then
		return
	end
	local through, cost, broken = Guard.take(rules, context.amount, MovementService.breath(player))
	context.amount = through
	MovementService.spend(player, cost)
	state.hits += 1
	model:SetAttribute("ShieldHit", state.hits)
	if broken then
		state.brokenUntil = os.clock() + rules.BrokenSeconds
		setGuard(player, false)
	end
	event:FireClient(player, { kind = if broken then "broken" else "blocked" })
end

-- Is `player`'s shield up right now?
function ShieldService.isGuarding(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.guarding
end

--==========================================================================
local function onCharacter(player: Player, character: Model)
	local state = stateOf(player)
	setGuard(player, false)
	state.character, state.joint, state.onArm, state.brokenUntil = nil, nil, false, 0
	task.spawn(function()
		if not AvatarService.waitReady(character) or player.Character ~= character or not character.Parent then
			return
		end
		build(player, character)
		character:GetAttributeChangedSignal("ScenePose"):Connect(function()
			if state.character == character then
				seat(player)
			end
		end)
		-- a roll or a fall lowers it
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:GetAttributeChangedSignal("RollSeq"):Connect(function()
				setGuard(player, false)
			end)
			humanoid.Died:Connect(function()
				setGuard(player, false)
			end)
		end
	end)
	-- the lantern has just come into the hand the shield is on, or a torch into it or out of it
	character.ChildAdded:Connect(function(child)
		if child.Name == "HeldLantern" and child:GetAttribute("OnBelt") ~= true and state.onArm and state.character == character then
			task.defer(seat, player)
		elseif child.Name == "HeldTorch" and state.character == character then
			task.defer(seat, player)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if child.Name == "HeldTorch" and state.character == character then
			task.defer(seat, player)
		end
	end)
end

function ShieldService.Init() end

function ShieldService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end
	event = Net.getEvent("ShieldEvent")
	CombatService.registerModifier(modifier)

	Net.getEvent("RequestShield").OnServerEvent:Connect(function(player: Player, ask: any)
		if typeof(ask) ~= "table" then
			return
		end
		if ask.action == "take" then
			onTake(player)
		elseif ask.action == "guard" and typeof(ask.on) == "boolean" then
			onGuard(player, ask.on)
		end
	end)

	-- another weapon in the hand: does it leave the arm free?
	WeaponVisualService.onChanged(function(player: Player)
		seat(player)
	end)
	WardrobeService.onWorn(function(player: Player, weaponId: string)
		local state = states[player]
		if weaponId == WEAPON and state and state.character and state.character.Parent then
			build(player, state.character)
		end
	end)

	local function watch(player: Player)
		stateOf(player)
		-- the player took the lantern in the hand: the shield goes to the back
		player:GetAttributeChangedSignal("LanternBelt"):Connect(function()
			local state = stateOf(player)
			if not state.moving and state.onArm and player:GetAttribute("LanternBelt") ~= true and LanternService.has(player) then
				state.wanted = false
				seat(player)
			end
		end)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			onCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	log:info("ready")
end

return ShieldService
