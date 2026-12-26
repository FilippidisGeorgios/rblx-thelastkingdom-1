--!strict
--[[
	PlayerCombatService
	Makes players combatants in the Forgotten Lands: on each character spawn it
	registers a CombatEntity (faction Players) and binds its authoritative Health
	to the character's Humanoid; on death / respawn / leave it tears that down.

	It also grants + equips a starter weapon when a player enters the World (behind
	a dev flag), so the combat slice is armed via the equipment system rather than
	a hard-coded weapon. This "starter kit" is dev scaffolding, like the test dummy.

	It uses the generic CombatService / Inventory / Equipment services — never their
	internals. Place: Forgotten Lands ONLY (Server/World). Does not touch the shared
	PlayerService. Phase: Combat + Inventory.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local CombatService = require(script.Parent.CombatService)
local HumanoidAdapter = require(Server.Domain.Combat.HumanoidAdapter)
local InventoryService = require(Server.Services.InventoryService)
local EquipmentService = require(Server.Services.EquipmentService)
local DataService = require(Server.Services.DataService)
local Enums = require(ReplicatedStorage.Shared.Combat.Enums)
local InvEnums = require(ReplicatedStorage.Shared.Inventory.Enums)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local PlayerCombatService = {}

PlayerCombatService.Name = "PlayerCombatService"

local log = Logger.new("PlayerCombatService")
local bindings: { [Player]: HumanoidAdapter.Binding } = {}

local function entityIdFor(player: Player): string
	return Constants.CombatId.PlayerPrefix .. player.UserId
end

-- DEV: grant + equip a starter weapon once, so the player is armed without an
-- inventory UI. Idempotent — skips if a MainHand weapon is already equipped.
local function ensureStarterWeapon(player: Player)
	local settings = Config.get("Settings")
	if not settings.FeatureFlags.GrantStarterWeapon then
		return
	end
	if EquipmentService.getEquipped(player, InvEnums.EquipmentSlot.MainHand) then
		return
	end
	-- every weapon of the bar (configs/Gear.Starter), the first one in the hand
	local first = true
	for _, itemId in Config.get("Gear").Starter.Weapons do
		local instance = InventoryService.addItem(player, itemId)
		if instance and first then
			first = false
			EquipmentService.equip(player, instance.uid)
		end
	end
	log:info(("granted the starter weapons to %s"):format(player.Name))
end

local function unbind(player: Player)
	local binding = bindings[player]
	if binding then
		binding.disconnect()
		bindings[player] = nil
	end
	CombatService.unregisterEntity(entityIdFor(player))
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		log:warn("no Humanoid for " .. player.Name)
		return
	end

	-- Clear any binding left by a previous character before rebinding.
	unbind(player)

	local settings = Config.get("Settings")
	local entity = CombatService.registerEntity({
		id = entityIdFor(player),
		faction = Enums.Faction.Players,
		maxHealth = settings.Combat.PlayerMaxHealth, -- TEST placeholder
		model = character,
	})

	bindings[player] = HumanoidAdapter.bind(entity.health, humanoid)

	-- Roblox puts a script of its own in every body that mends it a little each second. It mended only the bar on the
	-- screen, never the health the blows are taken from: one could fall with a full bar. Nothing mends by itself here
	-- (docs/systems/Arsenal.md), so the bar tells the truth.
	local mender = character:WaitForChild("Health", 5)
	if mender and mender:IsA("Script") then
		mender:Destroy()
	end
end

-- DEV: grant some starter gold (deferred until the profile has loaded) so self-revive
-- is testable in a solo playtest. Behind the Settings.Dev flag.
local function ensureStarterGold(player: Player)
	local dev = Config.get("Settings").Dev
	local amount = (dev and dev.StarterGold) or 0
	if amount <= 0 then
		return
	end
	task.defer(function()
		local profile = DataService.get(player)
		if profile and (profile.currency or 0) < amount then
			profile.currency = amount
			log:info(("dev: granted %d starter gold to %s"):format(amount, player.Name))
		end
	end)
end

local function onPlayerAdded(player: Player)
	ensureStarterWeapon(player)
	ensureStarterGold(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
	player.CharacterRemoving:Connect(function()
		unbind(player)
	end)
end

function PlayerCombatService.Init() end

function PlayerCombatService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(unbind)
	log:info("ready")
end

return PlayerCombatService
