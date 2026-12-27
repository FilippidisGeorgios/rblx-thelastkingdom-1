--!strict
--[[
	Trial.Catch
	One of the two that cannot be killed (the Doctor of area 4, the Huntsman of area 6) has touched somebody. There is no blow
	to dodge and no wound: the touch is the end (the developer, 2026-12-27: "when he touches you he kills you at once, in a
	beautiful way").

	`take` stands the two face to face, holds the body still, tells that player's own game (CaughtEvent: Controllers/
	CaughtController draws the last thing they see) and, `SECONDS` later, ends it (World/DeathService does the rest: the fall,
	the choices, the friend who lifts you).

	`free` says whether a body can be taken at all: alive, not in a scene, not already taken, not in the first seconds after
	getting up.

	Where it belongs: scripts/Server/World/Trial, a helper of the trials' own things (like Cue and Fixture): not booted.
	Place: Forgotten Lands ONLY.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatService = require(script.Parent.Parent.CombatService)
local Net = require(ReplicatedStorage.Shared.Net)

local Catch = {}

-- from the touch to the dark (Controllers/CaughtController is timed to it)
Catch.SECONDS = 1.05
-- how far from each other the two stand while it lasts
local APART = 2.7

local function bodyOf(player: Player): (Model?, BasePart?, any)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and root and root:IsA("BasePart")) then
		return nil, nil, nil
	end
	return character, root, CombatService.getEntityByInstance(character)
end

function Catch.free(player: Player): boolean
	local character, _, entity = bodyOf(player)
	return character ~= nil
		and entity ~= nil
		and entity:isAlive()
		and not entity:isInvulnerable()
		and character:GetAttribute("Caught") == nil
		and character:GetAttribute("ScenePose") == nil
end

--[[
	`by`: the body of the one who has caught `player`; `sourceId`: its entity. False when there is nobody to take.
]]
function Catch.take(by: Model, sourceId: string, player: Player, kind: string): boolean
	local character, root = bodyOf(player)
	if not (character and root) or not Catch.free(player) then
		return false
	end
	character:SetAttribute("Caught", kind)

	local pivot = by:GetPivot()
	local away = Vector3.new(root.Position.X - pivot.Position.X, 0, root.Position.Z - pivot.Position.Z)
	local dir = if away.Magnitude > 0.2 then away.Unit else pivot.LookVector
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	-- he comes up to them (or a step back from them): never the other way, so no wall is ever between
	local at = Vector3.new(root.Position.X, pivot.Position.Y, root.Position.Z) - dir * APART
	by:PivotTo(CFrame.lookAt(at, at + dir))
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(root.Position, root.Position - dir)

	Net.getEvent("CaughtEvent"):FireClient(player, { kind = kind, by = by, seconds = Catch.SECONDS })
	task.delay(Catch.SECONDS, function()
		if not character.Parent then
			return
		end
		character:SetAttribute("Caught", nil)
		local entity = CombatService.getEntityByInstance(character)
		if entity and entity:isAlive() then
			CombatService.applyDamage({
				sourceId = sourceId,
				targetId = entity.id,
				amount = entity.health.current,
				damageType = "Physical",
				flags = { slay = true, ignoreInvulnerability = true },
			})
		end
		-- (a body that is still up after that is let go; one that fell is held where it lies by DeathService)
		if entity and entity:isAlive() then
			root.Anchored = false
		end
	end)
	return true
end

return Catch
