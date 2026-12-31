--!strict
--[[
	MeleeCombatService
	The first attack "source" wired onto the combat core. It owns the
	server-authoritative melee swing flow:

	  client fires RequestMeleeAttack (intent + aim + where the eyes look)
	    -> resolve the attacker's EQUIPPED weapon (via EquipmentService)
	    -> validate: attacker exists & alive, swing cooldown (Domain/Combat/SwingClock)
	    -> server-side hit detection: enemy entities within range AND swing arc, with no wall between
	    -> CombatService.applyDamage for each valid target
	    -> nobody there: what the blade meets instead (Shared/Combat/Struck). `Rang` tells whoever hunts by ear
	    -> broadcast a CombatEvent for (minimal) client feedback

	The client never says who was hit or how much — the server decides everything.
	The weapon is whatever the player has equipped in their MainHand; its stats are
	read from configs/Weapons. There is NO hard-coded weapon here.

	Place: Forgotten Lands ONLY (Server/World). Phase: Combat + Inventory.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local CombatService = require(script.Parent.CombatService)
local CombatEntity = require(Server.Domain.Combat.CombatEntity)
local SwingClock = require(Server.Domain.Combat.SwingClock)
local WeaponVisualService = require(script.Parent.WeaponVisualService)
local RunModService = require(script.Parent.RunModService)
local EquipmentService = require(Server.Services.EquipmentService)
local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Signal = require(ReplicatedStorage.Shared.Core.Signal)
local Struck = require(ReplicatedStorage.Shared.Combat.Struck)
local Held = require(ReplicatedStorage.Shared.Util.Held)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local MeleeCombatService = {}

MeleeCombatService.Name = "MeleeCombatService"

-- A blade has met the place itself: fires (player: Player, hit: Struck.Hit).
MeleeCombatService.Rang = Signal.new()

local log = Logger.new("MeleeCombatService")

type WeaponStats = {
	Damage: number,
	Range: number,
	Arc: number, -- degrees
	Cooldown: number,
	DamageType: string,
}

local ready: { [Player]: number } = {} -- when each one's weapon is ready again
local combatEvent: RemoteEvent? = nil

-- Reads combat stats for a weapon definition id from the Weapons config.
local function resolveWeaponStats(weaponId: string): WeaponStats?
	local weapons = Config.get("Weapons")
	local def = weapons[weaponId]
	if not def or (def.Class ~= nil and def.Class ~= "Melee") then
		return nil -- a bow is not swung: World/RangedCombatService looses it
	end
	return {
		Damage = def.Damage,
		Range = def.Range,
		Arc = def.Arc,
		Cooldown = def.Cooldown,
		DamageType = def.DamageType,
	}
end

local CHEST = Vector3.new(0, 1.2, 0) -- from the middle of a body to where its arms begin
local AT_YOUR_FEET = 1.2 -- studs along the ground: this near, there is no behind

local function playerEntityId(player: Player): string
	return Constants.CombatId.PlayerPrefix .. player.UserId
end

-- Server-authoritative target selection: alive, non-allied entities within the
-- weapon's range AND within its swing arc in front of the attacker, that no wall
-- stands before (2026-12-30: a blade went through one).
function MeleeCombatService.resolveHits(
	attacker: CombatEntity.CombatEntity,
	origin: Vector3,
	forward: Vector3,
	stats: WeaponStats
): { CombatEntity.CombatEntity }
	local hits: { CombatEntity.CombatEntity } = {}
	local cosThreshold = math.cos(math.rad(stats.Arc) / 2)
	for _, entity in CombatService.getAllEntities() do
		if entity.faction ~= attacker.faction and entity:isAlive() then
			local model = entity.model
			if model and model:IsA("Model") then
				local offset = model:GetPivot().Position - origin
				local distance = offset.Magnitude
				-- the arc lies along the ground: a crawler at your feet is in front of you however far below your chest it is
				-- (measured with its height, one nearer than two studs could not be struck at all: 2026-12-30)
				local flat = Vector3.new(offset.X, 0, offset.Z)
				local ahead = flat.Magnitude < AT_YOUR_FEET or forward:Dot(flat.Unit) >= cosThreshold
				if distance <= stats.Range and ahead and Struck.clear(origin + CHEST, model, attacker.model) then
					table.insert(hits, entity)
				end
			end
		end
	end
	return hits
end

local function onAttack(player: Player, aim: any, look: any)
	if not combatEvent then
		return
	end

	local attacker = CombatService.getEntity(playerEntityId(player))
	if not attacker or not attacker:isAlive() or Held.is(player.Character) then
		return
	end

	-- Weapon comes from the player's equipped MainHand — not a hard-coded id.
	local weaponId = EquipmentService.getEquippedWeaponId(player)
	if not weaponId then
		return -- unarmed
	end
	local base = resolveWeaponStats(weaponId)
	if not base then
		return
	end
	-- What this player has become this run (the forge's temper): damage, reach, swing time.
	local weapon: WeaponStats = {
		Damage = base.Damage * RunModService.damage(player),
		Range = base.Range + RunModService.reach(player),
		Arc = base.Arc,
		Cooldown = base.Cooldown * RunModService.cooldown(player),
		DamageType = base.DamageType,
	}

	--[[
		A sheathed sword does not cut. Checked HERE and not on the client,
		because "am I holding my weapon" is exactly the kind of thing a client
		would like to be wrong about — and because it makes the 1 key a real
		decision rather than a cosmetic one.
	]]
	if not WeaponVisualService.isDrawn(player) then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	-- Swing cooldown (server-authoritative anti-spam / anti-cheat).
	local counts, after = SwingClock.try(ready[player], os.clock(), weapon.Cooldown)
	if not counts or not after then
		return
	end
	ready[player] = after
	-- the client draws its own arm at once: it has to know when the weapon is ready again (the forge can change it)
	if player:GetAttribute("SwingCooldown") ~= weapon.Cooldown then
		player:SetAttribute("SwingCooldown", weapon.Cooldown)
	end

	--[[
		The arm is swung by the CLIENT, off the CombatEvent broadcast at the end
		of this function — see Client/Controllers/BodyAnimController for why
		the server cannot win that fight with the animator.

		Which means the animation plays on exactly the swings the server
		counted: a whiff looks like a whiff, and a swing eaten by the cooldown
		correctly shows nothing at all, because no event goes out for it.
	]]

	-- Facing: accept a sane client aim, else the character's look direction. The
	-- server still owns hit resolution regardless of what the client sends.
	local forward = root.CFrame.LookVector
	if typeof(aim) == "Vector3" and aim.Magnitude > 0 and aim.Magnitude < 1e6 then
		forward = aim.Unit
	end
	forward = Vector3.new(forward.X, 0, forward.Z)
	forward = if forward.Magnitude > 0.01 then forward.Unit else Vector3.new(0, 0, -1)

	local results: { any } = {}
	local targets = MeleeCombatService.resolveHits(attacker, root.Position, forward, weapon)
	for _, target in targets do
		local result = CombatService.applyDamage({
			sourceId = attacker.id,
			targetId = target.id,
			amount = weapon.Damage,
			damageType = weapon.DamageType,
		})
		if not result.blocked then
			table.insert(results, result)
			log:info(("%s hit %s for %s (health %s/%s)"):format(
				attacker.id,
				target.id,
				tostring(result.amount),
				tostring(target.health.current),
				tostring(target.health.max)
			))
		end
	end

	-- nobody was there: the blade meets whatever stands before the eyes. (The one who strikes has seen it already, on his own
	-- side; this is for everybody else, and for the ears of whoever hunts them.)
	local stone: Struck.Hit? = nil
	if #targets == 0 then
		local eyes = if typeof(look) == "Vector3" and look.Magnitude > 0.5 and look.Magnitude < 1.5 and look.Unit:Dot(forward) > -0.2 then look.Unit else forward
		local rules = Config.get("HitFeel").Stone
		stone = Struck.cast(root.Position + Vector3.new(0, 1.5, 0), eyes, rules.Reach, rules.Thick, character)
		if stone then
			MeleeCombatService.Rang:fire(player, stone)
		end
	end

	combatEvent:FireAllClients({
		kind = "MeleeSwing",
		attackerId = attacker.id,
		weaponId = weaponId,
		hits = results,
		stone = stone,
	})
end

function MeleeCombatService.Init() end

function MeleeCombatService.Start()
	combatEvent = Net.getEvent("CombatEvent")

	local requestAttack = Net.getEvent("RequestMeleeAttack")
	requestAttack.OnServerEvent:Connect(function(player, aim, look)
		onAttack(player, aim, look)
	end)

	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
	end)

	log:info("ready")
end

return MeleeCombatService
