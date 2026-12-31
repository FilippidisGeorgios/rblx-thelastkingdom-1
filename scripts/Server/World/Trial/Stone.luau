--!strict
--[[
	Trial.Stone
	Who is stone in the Great Pit (docs/systems/GreatPit.md §Stone). His light falls on somebody: after less than half a second they
	stand there as stone, in the middle of a step. They break out by themselves (E, again and again), or a friend breaks them out
	(E, held), or he comes and takes them.

	WHAT IT SAYS TO THE SCREENS (Client/Controllers/StoneController draws it), on the CHARACTER:
	  Stone      since when (server time); nil: flesh
	  Cracks     how many of `Stone.Presses` they have made
	  StoneSafe  until when the light does nothing to them
	  Caught     "overseer": the hook has them
	and on one of the dead: Stone, for good.

	The light on somebody is asked for by Trial/Pit (`feel`, with how many marks of the body it reaches). The greying of the picture and
	the slower steps before one is stone are each player's own game's: it knows the lamp as well as the server does.

	Place: Forgotten Lands ONLY (Server/World/Trial), a helper of Trial/Pit: not booted.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.Parent.CombatService)
local EnemyAIService = require(script.Parent.Parent.EnemyAIService)
local Net = require(ReplicatedStorage.Shared.Net)
local Util = require(script.Parent.Util)

local Stone = {}

type Soul = {
	character: Model,
	root: BasePart,
	over: number, -- how far it has come over them: 0..1
	since: number?, -- stone since
	cracks: number,
	budget: number, -- presses that may still be counted now
	safe: number,
	prompt: ProximityPrompt?,
	taken: boolean,
}

export type Hooks = {
	turned: (player: Player) -> (), -- somebody has turned to stone
	free: (player: Player, by: Player?) -> (), -- somebody is free again, by a friend's hands or their own
}

function Stone.create(ctx: any, P: any, hooks: Hooks): any
	local S = P.Stone
	local souls: { [Player]: Soul } = {}
	local dead: { [string]: number } = {} -- how far over each of the dead
	local handle = {}

	local function soulOf(player: Player): Soul?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (character and root and root:IsA("BasePart")) then
			souls[player] = nil
			return nil
		end
		local soul = souls[player]
		if not soul or soul.character ~= character then
			if soul and soul.prompt and soul.prompt.Parent then
				(soul.prompt.Parent :: Instance):Destroy()
			end
			local new: Soul = { character = character, root = root, over = 0, since = nil, cracks = 0, budget = 0, safe = 0, prompt = nil, taken = false }
			souls[player] = new
			return new
		end
		return soul
	end

	local function noPrompt(soul: Soul)
		local prompt = soul.prompt
		soul.prompt = nil
		if prompt and prompt.Parent then
			prompt.Parent:Destroy()
		end
	end

	local function break_(player: Player, soul: Soul, by: Player?)
		if not soul.since or soul.taken then
			return
		end
		soul.since, soul.over, soul.cracks = nil, 0, 0
		local t = Workspace:GetServerTimeNow()
		soul.safe = t + S.Safe
		noPrompt(soul)
		soul.character:SetAttribute("StoneSafe", soul.safe)
		soul.character:SetAttribute("Cracks", nil)
		soul.character:SetAttribute("Stone", nil)
		soul.root.Anchored = false
		hooks.free(player, by)
	end

	-- A stone that hangs in the air falls: to the ground, no farther than that.
	local function drop(soul: Soul)
		local root = soul.root
		local humanoid = soul.character:FindFirstChildOfClass("Humanoid")
		local over = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local leave: { Instance } = {}
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(leave, p.Character)
			end
		end
		params.FilterDescendantsInstances = leave
		params.RespectCanCollide = true
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params)
		if not hit then
			return
		end
		local to = hit.Position.Y + over
		if root.Position.Y - to < 0.25 then
			return
		end
		task.spawn(function()
			local v = 0
			while soul.since and root.Parent and root.Position.Y > to do
				local dt = task.wait()
				v += 90 * dt
				local y = math.max(to, root.Position.Y - v * dt)
				root.CFrame += Vector3.new(0, y - root.Position.Y, 0)
			end
		end)
	end

	local function turn(player: Player, soul: Soul, t: number)
		soul.since, soul.over, soul.cracks, soul.budget = t, 1, 0, 2
		local look = soul.root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		soul.root.Anchored = true
		soul.root.AssemblyLinearVelocity = Vector3.zero
		if flat.Magnitude > 0.05 then
			soul.root.CFrame = CFrame.lookAlong(soul.root.Position, flat.Unit) -- (one who slides or falls does not lean for ever)
		end
		soul.character:SetAttribute("Cracks", 0)
		soul.character:SetAttribute("Stone", t)
		drop(soul)
		-- for a friend's hands. (On the stone one's own screen no E is offered: Client/Controllers/PromptController)
		if #Players:GetPlayers() > 1 then
			local words = P.Prompts.Friend
			local prompt = Util.prompt(ctx.folder, soul.root.Position + Vector3.new(0, 0.7, 0), "Stone_" .. player.UserId, words[1], words[2], S.Friend, S.FriendNear)
			soul.prompt = prompt
			prompt.Triggered:Connect(function(by: Player)
				local mine = by.Character
				if by ~= player and not (mine and mine:GetAttribute("Stone")) then
					break_(player, soul, by)
				end
			end)
		end
		hooks.turned(player)
	end

	--[[
		The light reaches `marks` of the four marks of this player's body, for `dt` seconds. `after`: so long until they are stone;
		`most`: no farther than that (the first round of all only shows what it does). Returns true while they are stone.
	]]
	function handle.feel(player: Player, marks: number, dt: number, t: number, after: number, most: number?): boolean
		local soul = soulOf(player)
		if not soul then
			return false
		end
		if soul.since then
			-- (nothing hurts a stone but he)
			soul.budget = math.min(3, soul.budget + S.MostPresses * dt)
			local entity = CombatService.getEntityByInstance(soul.character)
			if entity then
				entity:grantInvulnerability(0.3)
			end
			return true
		end
		if soul.taken or soul.character:GetAttribute("ScenePose") ~= nil or t < soul.safe then
			soul.over = 0
			return false
		end
		if marks >= S.Marks then
			soul.over = math.min(most or 1, soul.over + dt / after)
			if soul.over >= 1 then
				turn(player, soul, t)
				return true
			end
		else
			soul.over = math.max(0, soul.over - dt / after * S.Fades)
		end
		return false
	end

	-- E, once more. (The client says each press; more than a hand can do are not counted.)
	function handle.press(player: Player)
		local soul = souls[player]
		if not soul or not soul.since or soul.taken or soul.character ~= player.Character or soul.budget < 1 then
			return
		end
		soul.budget -= 1
		soul.cracks += 1
		soul.character:SetAttribute("Cracks", soul.cracks)
		if soul.cracks >= S.Presses then
			break_(player, soul, nil)
		end
	end

	function handle.isStone(player: Player): boolean
		local soul = souls[player]
		return soul ~= nil and soul.since ~= nil and not soul.taken and soul.character == player.Character
	end

	--[[
		The hook has them. `by`: his model. They see his face for `seconds`, and that is the end; the body lies where it stood.
	]]
	function handle.take(player: Player, by: Model, kind: string, seconds: number): boolean
		local soul = souls[player]
		if not soul or not soul.since or soul.taken then
			return false
		end
		local character = soul.character
		soul.taken = true
		noPrompt(soul)
		character:SetAttribute("Caught", kind)
		Net.getEvent("CaughtEvent"):FireClient(player, { kind = kind, by = by, seconds = seconds })
		task.delay(seconds, function()
			if souls[player] == soul then
				souls[player] = nil
			end
			if not character.Parent then
				return
			end
			character:SetAttribute("Caught", nil)
			character:SetAttribute("Cracks", nil)
			character:SetAttribute("Stone", nil)
			local entity = CombatService.getEntityByInstance(character)
			if entity and entity:isAlive() then
				CombatService.applyDamage({
					sourceId = nil,
					targetId = entity.id,
					amount = entity.health.current,
					damageType = "Physical",
					flags = { slay = true, ignoreInvulnerability = true },
				} :: any)
			end
			-- (a body that is still up after that is let go; one that fell is held where it lies by DeathService)
			if entity and entity:isAlive() then
				soul.root.Anchored = false
			end
		end)
		return true
	end

	-- They have gone out of the game.
	function handle.left(player: Player)
		local soul = souls[player]
		if soul then
			noPrompt(soul)
			souls[player] = nil
		end
	end

	-- Everybody is flesh again (the blast has done with them; the place is given up).
	function handle.freeAll()
		for player, soul in souls do
			if soul.since and not soul.taken then
				break_(player, soul, nil)
			end
		end
	end

	--======================================================================
	-- The dead
	--======================================================================
	function handle.feelDead(id: string, model: Model, marks: number, dt: number, t: number): boolean
		local over = dead[id] or 0
		if over >= 1 then
			return true
		end
		over = if marks >= S.Marks then over + dt / P.Dead.After else math.max(0, over - dt / P.Dead.After * S.Fades)
		dead[id] = over
		if over < 1 then
			return false
		end
		EnemyAIService.hold(id, true)
		local entity = CombatService.getEntity(id)
		if entity then
			entity:grantInvulnerability(math.huge)
		end
		model:SetAttribute("Frozen", true) -- (nobody moves him any more: Client/Controllers/ZombieAnimController)
		model:SetAttribute("Stone", t)
		return true
	end
	function handle.deadIsStone(id: string): boolean
		return (dead[id] or 0) >= 1
	end
	function handle.forgetDead(id: string)
		dead[id] = nil
	end

	function handle.stop()
		handle.freeAll()
		for player, soul in souls do
			noPrompt(soul)
			soul.character:SetAttribute("StoneSafe", nil)
		end
		table.clear(souls)
		table.clear(dead)
	end

	return handle
end

return Stone
