--!strict
--[[
	DeathService
	Owns what happens WHEN A PLAYER FALLS in the Forgotten Lands. It controls respawn
	(CharacterAutoLoads is off in the World; this service spawns/respawns), tracks each
	run participant's death status, and drives the choices, revive, teammate revive,
	the spectate window, and the run-over (total wipe) that fails the mission.

	Party-aware: whoever is alone is only offered Back to Lobby / Revive (no teammate-dependent
	"Wait"); with friends in the run also Wait, with free teammate revives. A run-over
	does NOT auto-restart — players get a Play Again prompt (handled by ChapterService).

	WHOEVER IS ALONE WAKES FREE (2026-12-31), at the last camp, at once and always: alone from the start, or left alone by
	friends who went home. Who then does not choose wakes too. The rule and its price: Domain/DeathGroup.alone, .wakes.

	Mission = WHEN, Wave = HOW, Progression = WHAT YOU EARN, Death = WHAT HAPPENS WHEN
	YOU FALL. What the player SEES of it is the client's (Controllers/DeathController, UI/DeathUi), fed by DeathEvent.

	THE BODY FALLS, IT DOES NOT BREAK (2026-12-24). Roblox takes a dead body's joints apart and it dropped to the floor
	as six loose blocks. Here the joints stay (`BreakJointsOnDeath` off), the root is set on the ground under it and
	held there, and every client plays a fall on it (Shared/Anim/ZombieAnims.deathClips, as the dead do): on its back
	when it was struck in front, on its face from behind, to its knees when nobody in particular did it (`Fall`).
	It lies there until its player gets up, so a friend can find it.

	THE RUN IS THE CASTLE. `beginRun` .. `endRun` brackets the whole way through it (configs/Missions: its one objective
	is the arch at the top of the keep). Until 2026-12-24 the first chapter's old three steps ended the "run" in the
	second area, and from there on a party that went down was never told so: nobody could finish or start again.

	Place: Forgotten Lands ONLY (Server/World). Phase: Death System.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local GameService = require(Server.Services.GameService)
local AvatarService = require(Server.Services.AvatarService)
local CombatService = require(script.Parent.CombatService)
local DataService = require(Server.Services.DataService)
local TestModeService = require(script.Parent.TestModeService)
local DeathGroup = require(Server.Domain.DeathGroup)
local CombatEnums = require(ReplicatedStorage.Shared.Combat.Enums)
local DeathEnums = require(ReplicatedStorage.Shared.Death.Enums)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local DeathService = {}

DeathService.Name = "DeathService"

local log = Logger.new("DeathService")

local Choice = DeathEnums.DeathChoice
local Status = DeathEnums.DeathStatus

local deathEvent: RemoteEvent? = nil

-- Death status per player (Alive on spawn). Run tracking + revive bookkeeping.
local status: { [Player]: string } = {}
local downedPosition: { [Player]: Vector3 } = {}
local fallenAt: { [Player]: CFrame } = {} -- where the body lies, and which way it was facing
local lifting: { [Player]: Player } = {} -- downed player -> the friend who is lifting them now
local lastRevive: { [Player]: number } = {}
local reviveProgress: { [Player]: number } = {} -- downed player -> teammate-revive hold time

local runPlayers: { Player } = {}
local runActive = false
local onWipeCb: (() -> ())? = nil
local runOverHandlers: { (players: { Player }) -> () } = {}
local runBeginHandlers: { (resumed: boolean) -> () } = {}
local leftHandlers: { (player: Player) -> () } = {}
local raisedHandlers: { (downed: Player, reviver: Player) -> () } = {}

-- Where a fallen player is put back: the last camp the party lit (CampService), else the arrival spawn.
local respawnAt: CFrame? = nil

local function fireDeath(player: Player, payload: any)
	if deathEvent then
		deathEvent:FireClient(player, payload)
	end
end

local function entityIdFor(player: Player): string
	return Constants.CombatId.PlayerPrefix .. player.UserId
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return (root and root:IsA("BasePart")) and root or nil
end

-- True when the run has more than one participant (teammate options are relevant).
local function isMultiplayer(): boolean
	return #runPlayers > 1
end

-- What everybody in the run knows of everybody else: the list on the left of the death screen, and the mark over a
-- fallen friend (Controllers/DeathController).
local function tellParty()
	if not deathEvent then
		return
	end
	local rows: { any } = {}
	for _, player in runPlayers do
		if player.Parent then
			table.insert(rows, { userId = player.UserId, name = player.DisplayName, status = status[player] or Status.Alive })
		end
	end
	for _, player in runPlayers do
		if player.Parent then
			(deathEvent :: RemoteEvent):FireClient(player, { kind = "party", rows = rows })
		end
	end
end

-- Loads a fresh character (respawn), at `at` or where the fallen come back to. The CALLER sets the status.
local function loadCharacter(player: Player, at: CFrame?): Vector3?
	downedPosition[player] = nil
	fallenAt[player] = nil
	lifting[player] = nil
	reviveProgress[player] = nil
	AvatarService.loadCharacter(player)
	local point = at or respawnAt
	if point then
		local character = player.Character
		if character then
			character:PivotTo(point)
		end
	end
	local root = rootOf(player)
	return if point then point.LookVector elseif root then root.CFrame.LookVector else nil
end

-- After a fresh spawn, drops the player's HP to `percent` of max (revive at reduced
-- health). Waits for the new character + its CombatEntity registration.
local function setHealthPercent(player: Player, percent: number)
	task.spawn(function()
		local deadline = os.clock() + 5
		while os.clock() < deadline do
			local entity = CombatService.getEntity(entityIdFor(player))
			if entity and entity:isAlive() and entity.model then
				local target = math.max(1, math.floor(entity.health.max * percent))
				local remove = entity.health.current - target
				if remove > 0 then
					entity.health:damage(remove)
				end
				return
			end
			task.wait(0.1)
		end
	end)
end

local function runStatuses(): { [Player]: string }
	local result: { [Player]: string } = {}
	for _, player in runPlayers do
		result[player] = status[player] or Status.Alive
	end
	return result
end

-- Run-over check: nobody Alive and nobody still Down (deciding). One-shot per run: the mission fails and the run is
-- settled (World/RunSettlement closes the screen with what they keep, and asks who rides again). Nobody is put back
-- on their feet here: they lie where they fell, behind the card, until the next run begins (beginRun).
local function checkRunOver()
	if not runActive or not DeathGroup.isWipe(runStatuses()) then
		return
	end
	runActive = false
	local cb = onWipeCb
	onWipeCb = nil
	local group = table.clone(runPlayers)
	log:info("run over (party down)")

	for _, player in runPlayers do
		if player.Parent then
			fireDeath(player, { kind = "wiped" })
		end
	end

	if cb then
		task.spawn(cb) -- mission fails; ChapterService halts (Play Again is manual)
	end
	-- the run is settled: what the party keeps goes home (RunSettlement)
	for _, handler in runOverHandlers do
		task.spawn(handler, group)
	end
end

-- Revives a player at `percent` HP: by their own gold they wake at the last camp, lifted by a friend they get up where
-- they lay (`at`).
local function revive(player: Player, percent: number, at: CFrame?)
	status[player] = Status.Alive
	local look = loadCharacter(player, at)
	setHealthPercent(player, percent)
	fireDeath(player, { kind = "revived", look = look })
	tellParty()
end

-- What it costs them just now to get up by themselves, and how long after the last time.
local function price(player: Player): (number, number)
	return DeathGroup.wakes(DeathGroup.alone(runStatuses(), player), Config.get("Economy").Revive)
end

local function trySelfRevive(player: Player)
	local cost, pause = price(player)
	local now = os.clock()
	if lastRevive[player] and now - lastRevive[player] < pause then
		fireDeath(player, { kind = "reviveDenied", reason = "cooldown" })
		return
	end
	if cost > 0 then
		local profile = DataService.get(player)
		if not profile or (profile.currency or 0) < cost then
			fireDeath(player, { kind = "reviveDenied", reason = "gold" })
			return
		end
		profile.currency -= cost
	end
	lastRevive[player] = now
	revive(player, Config.get("Economy").Revive.ReviveHealthPercent or 0.5)
	log:info(("%s self-revived (-%d gold)"):format(player.Name, cost))
end

--[[
	They lie there and have a choice. What it costs them depends on who else is in the run, so whoever is left alone while he lies there is
	asked anew (`askThoseLeftAlone`). When the time is up without a choice: alone they wake as if they had chosen it, with friends they wait
	for one of them. (`turn`: this question, not an earlier one of the same fall.)
]]
local asked: { [Player]: number } = {}
local function ask(player: Player)
	status[player] = Status.Down
	local profile = DataService.get(player)
	local gold = if profile then profile.currency or 0 else 0
	local cost = price(player)
	local spectate = Config.get("Settings").Death.SpectateSeconds
	fireDeath(player, {
		kind = "downed",
		canWait = not DeathGroup.alone(runStatuses(), player), -- nobody waits for a friend who is not there
		spectateSeconds = spectate,
		reviveCost = cost,
		gold = gold,
		canAfford = cost <= 0 or (profile ~= nil and gold >= cost),
	})
	tellParty()
	local fallen = player.Character
	local turn = (asked[player] or 0) + 1
	asked[player] = turn
	task.delay(spectate, function()
		if status[player] ~= Status.Down or player.Character ~= fallen or asked[player] ~= turn then
			return
		end
		if DeathGroup.alone(runStatuses(), player) then
			trySelfRevive(player)
			return
		end
		status[player] = Status.Waiting
		fireDeath(player, { kind = "waiting" })
		tellParty()
		checkRunOver()
	end)
end

-- Somebody has gone home. Whoever lies there and has nobody else now does not wait for nobody, and does not lose the run by it.
local function askThoseLeftAlone()
	if not runActive then
		return
	end
	for player, s in runStatuses() do
		if player.Parent and (s == Status.Down or s == Status.Waiting) and DeathGroup.alone(runStatuses(), player) then
			ask(player)
		end
	end
end

local function handleChoice(player: Player, choice: string)
	-- (one who waits for a friend may still change their mind)
	if status[player] ~= Status.Down and status[player] ~= Status.Waiting then
		return -- only a downed player may choose
	end
	if choice == Choice.Revive then
		trySelfRevive(player)
	elseif choice == Choice.Lobby then
		-- Leaving: the last one to go ends the run for everybody (checkRunOver); one of several is settled alone and
		-- sent home while the others go on (RunSettlement listens to onLeft).
		status[player] = Status.Left
		fireDeath(player, { kind = "leftRun" })
		tellParty()
		askThoseLeftAlone()
		checkRunOver()
		if runActive then
			for _, handler in leftHandlers do
				task.spawn(handler, player)
			end
		end
	elseif choice == Choice.Wait and not DeathGroup.alone(runStatuses(), player) then
		status[player] = Status.Waiting
		fireDeath(player, { kind = "waiting" })
		tellParty()
		checkRunOver()
	end
	-- Whoever is alone is never offered Wait, so it is ignored here.
end

--[[
	The body is laid where it fell: its joints stay, its root is stood upright on the ground under it and held there
	(the clients play the fall from that), and it is told which fall suits the blow.
]]
local function layDown(player: Player, entity: any)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = rootOf(player)
	if not (character and humanoid and root) then
		return
	end
	local look = root.CFrame.LookVector
	local facing = Vector3.new(look.X, 0, look.Z)
	facing = if facing.Magnitude > 0.05 then facing.Unit else Vector3.new(0, 0, -1)

	-- which way the blow pushed it
	local fall = 3
	local source = entity and entity.struckBy
	local from = source and source.model and source.model:GetPivot().Position
	if from then
		local push = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z)
		if push.Magnitude > 0.05 then
			local ahead = push.Unit:Dot(facing)
			fall = if ahead < -0.4 then 2 elseif ahead > 0.4 then 1 else 6
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	-- (one who was taken in the water lies where they stood last, dry: a friend can come to them there. Trial/Yards says it)
	local lies = character:GetAttribute("LieAt")
	character:SetAttribute("LieAt", nil)
	local over = if typeof(lies) == "Vector3" then lies else root.Position
	params.IgnoreWater = true
	local hit = workspace:Raycast(over + Vector3.new(0, 1, 0), Vector3.new(0, -80, 0), params)
	local height = humanoid.HipHeight + root.Size.Y / 2
	local y = if hit then hit.Position.Y + height else over.Y
	character:SetAttribute("FallGround", height) -- studs from the root down to the floor it lies on
	character:SetAttribute("FallOnGround", hit ~= nil)
	character:SetAttribute("Fall", fall)
	local at = Vector3.new(over.X, y, over.Z)
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(at, at + facing)
	downedPosition[player] = at
	fallenAt[player] = root.CFrame

	-- Roblox switches the joints off as the body dies and lets it hang like a rag: on again, here and on every client
	-- (BodyAnimController.takeHold), so that it is one body held by its root.
	local function hold()
		for _, d in character:GetDescendants() do
			if d:IsA("AnimationConstraint") and not d.Enabled then
				d.Enabled = true
			elseif d:IsA("BasePart") and d.CanCollide then
				d.CanCollide = false
			end
		end
	end
	hold()
	task.delay(0.1, hold)
	task.delay(0.5, hold)
end

local function onPlayerDown(player: Player, entity: any)
	local s = status[player]
	if s ~= Status.Alive then
		return -- already downed / waiting / left: one death flow at a time
	end
	layDown(player, entity)
	if TestModeService.has(player, "GetUp") then
		-- one who is testing gets up where they fell, whole, for nothing (configs/Testing). They are never "down", so
		-- no run is lost by it. Under the world (no floor below them) they come back at the last camp instead.
		local testing = Config.get("Testing")
		local fallen = player.Character
		local ground = fallen and fallen:GetAttribute("FallOnGround") == true
		task.delay(testing.GetUpAfter, function()
			if not (player.Parent and status[player] == Status.Alive and player.Character == fallen) then
				return
			end
			revive(player, 1, if ground then fallenAt[player] else nil)
			local waited = 0
			while waited < 5 do
				local standing = CombatService.getEntity(entityIdFor(player))
				if standing and standing:isAlive() and standing.model == player.Character then
					standing:grantInvulnerability(testing.SafeSeconds)
					break
				end
				waited += task.wait()
			end
		end)
		return
	end
	if not runActive then
		-- no run to lose (before it begins, or after it was won): up again in a moment
		task.delay(3, function()
			if player.Parent and status[player] == Status.Alive then
				fireDeath(player, { kind = "revived", look = loadCharacter(player) })
			end
		end)
		return
	end
	ask(player)
	log:info(player.Name .. " is down")
end

-- Free teammate revive (multiplayer only): a living run-mate holding position near a
-- downed/waiting player revives them at no cost.
local function updateTeammateRevive(dt: number)
	if not runActive or not isMultiplayer() then
		return
	end
	local revCfg = Config.get("Economy").Revive
	local radius = revCfg.TeammateReviveRadius or 10
	local holdTime = revCfg.FreeTeammateReviveSeconds or 3

	for _, downed in runPlayers do
		local s = status[downed]
		local pos = downedPosition[downed]
		if (s == Status.Down or s == Status.Waiting) and pos then
			local reviverNear: Player? = nil
			for _, other in runPlayers do
				if other ~= downed and status[other] == Status.Alive then
					local root = rootOf(other)
					if root and (root.Position - pos).Magnitude <= radius then
						reviverNear = other
						break
					end
				end
			end
			if reviverNear then
				if lifting[downed] ~= reviverNear then
					lifting[downed] = reviverNear
					fireDeath(downed, { kind = "lifting", name = reviverNear.DisplayName, seconds = holdTime })
					fireDeath(reviverNear, { kind = "lift", name = downed.DisplayName, seconds = holdTime })
				end
				reviveProgress[downed] = (reviveProgress[downed] or 0) + dt
				if reviveProgress[downed] >= holdTime then
					local lay = fallenAt[downed]
					revive(downed, revCfg.ReviveHealthPercent or 0.5, lay)
					log:info(downed.Name .. " was revived by a teammate")
						-- the friend who knelt beside them is credited (experience, the roll of honour)
						for _, handler in raisedHandlers do
							task.spawn(handler, downed, reviverNear)
						end
				end
			else
				reviveProgress[downed] = 0
				local was = lifting[downed]
				if was then
					lifting[downed] = nil
					fireDeath(downed, { kind = "lifting" })
					if was.Parent then
						fireDeath(was, { kind = "lift" })
					end
				end
			end
		end
	end
end

-- Public: MissionRuntimeService marks the run's players and a run-over callback.
-- Respawns any dead players (so a Play Again / new run brings everyone back). `resumed`: a run that goes on in the SAME
-- castle (the way out of it failed, World/ChapterService): the camps already lit stay lit and are still where they wake.
function DeathService.beginRun(players: { Player }, onWipe: () -> (), resumed: boolean?)
	runPlayers = table.clone(players)
	onWipeCb = onWipe
	runActive = true
	if not resumed then
		respawnAt = nil
	end
	for _, handler in runBeginHandlers do
		task.spawn(handler, resumed == true)
	end
	for _, player in players do
		if status[player] ~= Status.Alive then
			status[player] = Status.Alive
			fireDeath(player, { kind = "revived", look = loadCharacter(player) })
		end
		status[player] = Status.Alive
	end
	tellParty()
end

-- Called when the whole party is down (a wiped run). Registered by RunSettlement.
function DeathService.onRunOver(handler: (players: { Player }) -> ())
	table.insert(runOverHandlers, handler)
end

-- One who left the run could not be sent home (RunSettlement): they are back in it, on their feet at the last camp.
function DeathService.putBack(player: Player)
	if player.Parent and status[player] == Status.Left then
		revive(player, 1)
	end
end

-- Called when a fallen player leaves while others of the party still stand (RunSettlement settles them alone).
function DeathService.onLeft(handler: (player: Player) -> ())
	table.insert(leftHandlers, handler)
end

-- Called each time a run begins (the first, and every Play Again): what belongs to the last run is put away. `resumed`
-- is true when it is the same castle going on.
function DeathService.onRunBegin(handler: (resumed: boolean) -> ())
	table.insert(runBeginHandlers, handler)
end

-- Called when a teammate raises a fallen player (the free revive; a player paying to get up alone is not credited).
function DeathService.onRaised(handler: (downed: Player, reviver: Player) -> ())
	table.insert(raisedHandlers, handler)
end

-- A camp was lit: this is where the fallen come back to.
function DeathService.setRespawnPoint(point: CFrame?)
	respawnAt = point
end

function DeathService.endRun()
	runActive = false
	runPlayers = {}
	onWipeCb = nil
end

function DeathService.isAlive(player: Player): boolean
	return status[player] == Status.Alive
end

local function onPlayerAdded(player: Player)
	status[player] = Status.Alive
	if runActive and not table.find(runPlayers, player) then
		table.insert(runPlayers, player)
	end
	local function keepWhole(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.BreakJointsOnDeath = false
		end
	end
	player.CharacterAdded:Connect(keepWhole)
	if player.Character then
		task.spawn(keepWhole, player.Character)
	end
	if not player.Character then
		-- Defer so this spawns AFTER every service has finished Start() — in
		-- particular PlayerCombatService's CharacterAdded handler must be connected
		-- before the character exists, or it would never become a CombatEntity.
		task.defer(function()
			if player.Parent and not player.Character then
				AvatarService.loadCharacter(player)
			end
		end)
	end
end

function DeathService.Init() end

function DeathService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return -- the Kingdom Hub keeps default auto-spawn; no combat death there
	end

	deathEvent = Net.getEvent("DeathEvent")
	Players.CharacterAutoLoads = false -- this service owns spawning in the World

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		status[player] = nil
		downedPosition[player] = nil
		fallenAt[player] = nil
		lifting[player] = nil
		lastRevive[player] = nil
		reviveProgress[player] = nil
		asked[player] = nil
		-- the last one standing went away: the fallen are not left waiting for nobody
		local index = table.find(runPlayers, player)
		if index then
			table.remove(runPlayers, index)
			tellParty()
			askThoseLeftAlone()
			checkRunOver()
		end
	end)

	-- Death detection through the authoritative combat seam (players only).
	CombatService.EntityDied:connect(function(entity: any)
		if entity.faction == CombatEnums.Faction.Players and entity.model then
			local player = Players:GetPlayerFromCharacter(entity.model)
			if player then
				onPlayerDown(player, entity)
			end
		end
	end)

	Net.getEvent("RequestDeathChoice").OnServerEvent:Connect(function(player: Player, choice: any)
		if typeof(choice) == "string" then
			handleChoice(player, choice)
		end
	end)

	RunService.Heartbeat:Connect(updateTeammateRevive)

	log:info("ready")
end

return DeathService
