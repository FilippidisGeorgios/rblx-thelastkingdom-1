--!strict
--[[
	TrainService
	The Kingdom Hub's departure train — the only way out of the lobby and into the
	Forgotten Lands.

	EACH WAGON IS ITS OWN DEPARTURE. Four wagons means four independent parties
	forming side by side, each with its own size, countdown and private world
	server. Nothing about one wagon touches another.

	The flow per wagon:
		1. A glowing footprint marks the wagon. Step into it and the panel opens.
		2. The first player picks a party size (1-8) and CALLS the party. They are
		   placed in the wagon, invisible walls close behind them, and a countdown
		   starts. WHILE THEY CHOOSE THE WAGON IS THEIRS (2026-12-28, the developer:
		   "nobody else should be able to open that window"): whoever else steps in is
		   told who is choosing and for how long still, and gets no window of their own.
		   When the one who chooses is done, or their time is up, the others are asked.
		3. Anyone else who steps up can take a seat until it fills. The moment it
		   fills, the countdown RESTARTS at five seconds.
		4. On zero the whole party is teleported into its own private world server, and
		   they are gone from the wagon at once, in a breath of steam: a slow connection is
		   a matter between that player and their own dark screen, nobody sees them stand
		   there (2026-12-28: they were seen for 3 to 4 seconds after the train had "left").

	Once aboard, the only way out is the Leave button: the walls are on a collision
	group that only boarded players collide with, so a party cannot be jumped,
	climbed or glitched out of — while everyone else walks straight through to
	join. Players leaving never disturbs a running countdown.

	The train does not move. With a single rake, watching it roll away cost frames
	and emptied the platform. It lives where it stands instead (since 2026-12-25): a
	thin smoke from the stack, and at a departure its whistle and a breath of smoke.

	Server-authoritative: standing in a zone only OFFERS the panel. Boarding is an
	explicit, validated request, so a client can neither seat itself nor board a
	wagon it is not standing in.

	Place: Kingdom Hub only. Phase: Hub Systems.

	Location: ServerScriptService.Server.Hub.TrainService
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local TweenService = game:GetService("TweenService")
local EngineTeleport = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local BoardingRoster = require(Server.Domain.BoardingRoster)
local Journey = require(Server.Domain.Journey)
local TeamPower = require(Server.Domain.TeamPower)
local DataService = require(Server.Services.DataService)
local ProfileService = require(Server.Services.ProfileService)
local PartyService = require(Server.Services.PartyService)
local MatchService = require(Server.Services.MatchService)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Danger = require(ReplicatedStorage.Shared.Danger)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local TrainService = {}

TrainService.Name = "TrainService"

local log = Logger.new("TrainService")

local State = {
	Idle = "Idle", -- empty wagon; open to anyone
	Forming = "Forming", -- a party is filling and the countdown is running
	Departing = "Departing", -- teleport in flight; the wagon is closed
}

local BOARDED_GROUP = "TLKBoarded"
local BARRIER_GROUP = "TLKTrainBarrier"
local DEFAULT_GROUP = "Default"

type Berth = {
	index: number,
	wagon: Model,
	zone: BasePart,
	roster: BoardingRoster.BoardingRoster,
	state: string,
	departAt: number?,
	locked: boolean, -- countdown restarted by a full wagon; nothing may disturb it
	chooser: Player?, -- who has the window of an empty wagon; nobody else gets one meanwhile
	chooserUntil: number, -- when their time is up (os.clock)
	barrier: Folder?,
	lastSeconds: number,
	attempts: number, -- teleports tried for this party, successful or not
	startAt: number, -- the camp the run begins at (Domain/Journey); 0: the road
	wantsHard: boolean, -- the caller chose Hard (or called a party too big for Normal); the party departs on it
}

local cfg: any = nil
local barrierCfg: any = nil
local markerCfg: any = nil
local spawnCfg: any = nil
local run: any = nil
local tiers: { BoardingRoster.Tier } = {}

local berths: { Berth } = {}
local spawnPoint: BasePart? = nil
local boardedAt: { [Player]: Berth } = {}
local nearby: { [Player]: Berth } = {}
-- When each standing player's boarding offer runs out. Held on the SERVER so the
-- timeout is real, not a client's promise.
local promptExpires: { [Player]: number } = {}
-- Players whose train has left: where their bodies wait, unseen, until the teleport takes them.
local gone: { [Player]: boolean } = {}
local stoodSince: { [Player]: number } = {} -- since when a player stands in the wagon they stand in

local trainEvent: RemoteEvent
local boardRequest: RemoteEvent
local leaveRequest: RemoteEvent
local departRequest: RemoteEvent

--============================================================================
-- Collision groups
--============================================================================

-- The barrier only exists for players already aboard. Everyone else must be able
-- to walk through it to reach the wagon and join.
local function setupCollisionGroups()
	for _, group in { BOARDED_GROUP, BARRIER_GROUP } do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(group)
		end)
	end
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(BARRIER_GROUP, BOARDED_GROUP, true)
		PhysicsService:CollisionGroupSetCollidable(BARRIER_GROUP, DEFAULT_GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(BARRIER_GROUP, BARRIER_GROUP, false)
	end)
end

local function setCharacterGroup(player: Player, group: string)
	local character = player.Character
	if not character then
		return
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			pcall(function()
				part.CollisionGroup = group
			end)
		end
	end
end

--============================================================================
-- Station
--============================================================================

-- The footprint is drawn on the ZONE'S OWN FLOOR — i.e. the wagon deck the player
-- actually stands on. Drawing it on the ground below (the obvious first instinct)
-- puts it underneath the train, where the wagon body hides it completely.
local function buildMarker(container: Instance, zone: BasePart)
	if not markerCfg.Enabled then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "Marker"
	folder.Parent = container

	local size = zone.Size
	local halfX, halfZ = size.X / 2, size.Z / 2
	local floorY = -size.Y / 2 + markerCfg.Height
	local thickness = markerCfg.Thickness

	local edges = {
		{ offset = Vector3.new(0, floorY, halfZ), length = Vector3.new(size.X, markerCfg.Height, thickness) },
		{ offset = Vector3.new(0, floorY, -halfZ), length = Vector3.new(size.X, markerCfg.Height, thickness) },
		{ offset = Vector3.new(halfX, floorY, 0), length = Vector3.new(thickness, markerCfg.Height, size.Z) },
		{ offset = Vector3.new(-halfX, floorY, 0), length = Vector3.new(thickness, markerCfg.Height, size.Z) },
	}

	local parts: { Part } = {}
	for index, edge in edges do
		local rail = Instance.new("Part")
		rail.Name = "MarkerEdge" .. index
		rail.Anchored = true
		rail.CanCollide = false
		rail.CanQuery = false
		rail.CanTouch = false
		rail.Material = Enum.Material.Neon
		rail.Color = markerCfg.Color
		rail.Size = edge.length
		-- Relative to the zone, so a hand-moved or rotated zone keeps its outline.
		rail.CFrame = zone.CFrame * CFrame.new(edge.offset)
		rail.Parent = folder
		table.insert(parts, rail)
	end

	local light = Instance.new("PointLight")
	light.Color = markerCfg.Color
	light.Brightness = markerCfg.LightBrightness
	light.Range = markerCfg.LightRange
	light.Shadows = false
	light.Parent = parts[1]

	local info = TweenInfo.new(markerCfg.PulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	for _, rail in parts do
		rail.CastShadow = false
		rail.Transparency = markerCfg.Faint
		TweenService:Create(rail, info, { Transparency = markerCfg.Bright }):Play()
	end
	TweenService:Create(light, info, { Brightness = markerCfg.LightBrightness * 2 }):Play()
end

-- A wagon's own bounds, used only when no zone has been placed by hand.
local function autoZone(wagon: Model, parent: Instance, index: number): BasePart
	local boxCFrame, boxSize = wagon:GetBoundingBox()
	local part = Instance.new("Part")
	part.Name = cfg.ZonePrefix .. index .. "Auto"
	part.Size = boxSize + cfg.AutoZonePadding
	part.CFrame = boxCFrame
	part.Parent = parent
	return part
end

local function resolveStation(): boolean
	local lobby = workspace:FindFirstChild(cfg.LobbyFolder)
	local station = if lobby then lobby:FindFirstChild(cfg.StationFolder) else nil
	if not lobby or not station then
		log:warn(("station not found: workspace.%s.%s — train disabled"):format(cfg.LobbyFolder, cfg.StationFolder))
		return false
	end

	-- Where players are put back down when they step off or time out.
	local spawnFolder = lobby:FindFirstChild(spawnCfg.Folder)
	local point = if spawnFolder then spawnFolder:FindFirstChild(spawnCfg.PartName) else nil
	if point and point:IsA("BasePart") then
		spawnPoint = point
	else
		log:warn(("spawn point not found: %s.%s — players will be left where they stand"):format(
			spawnCfg.Folder,
			spawnCfg.PartName
		))
	end

	local wagons: { Model } = {}
	for _, child in station:GetChildren() do
		if child:IsA("Model") and child.Name == cfg.WagonName then
			table.insert(wagons, child)
		end
	end
	if #wagons == 0 then
		log:warn(("no '%s' models under the station — train disabled"):format(cfg.WagonName))
		return false
	end

	-- Front of the rake first, so "Wagon 1" is the one behind the engine.
	table.sort(wagons, function(a, b)
		return a:GetPivot().Position.X > b:GetPivot().Position.X
	end)

	local runtime = Instance.new("Folder")
	runtime.Name = "TrainRuntime"
	runtime.Parent = lobby:FindFirstChild("Invisible") or workspace

	local zoneFolder = lobby:FindFirstChild(cfg.ZoneFolder)
	local placed = 0

	for index, wagon in wagons do
		local zone: BasePart? = nil
		if zoneFolder then
			local candidate = zoneFolder:FindFirstChild(cfg.ZonePrefix .. index)
			if candidate and candidate:IsA("BasePart") then
				zone = candidate
				placed += 1
			end
		end
		if not zone then
			zone = autoZone(wagon, runtime, index)
		end

		local part = zone :: BasePart
		-- However the zone got here, it is a trigger and never a wall.
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Transparency = 1

		local container = Instance.new("Folder")
		container.Name = "Berth" .. index
		container.Parent = runtime
		buildMarker(container, part)

		-- Logged because a zone that does not contain the player is invisible in
		-- every other way: no error, no glow, just a panel that never opens.
		log:info(("  berth %d: zone size %s centre %s"):format(index, tostring(part.Size), tostring(part.Position)))

		table.insert(berths, {
			index = index,
			wagon = wagon,
			zone = part,
			roster = BoardingRoster.new(Constants.MAX_PARTY_SIZE),
			state = State.Idle,
			departAt = nil,
			locked = false,
			chooser = nil,
			chooserUntil = 0,
			barrier = nil,
			lastSeconds = -1,
			attempts = 0,
			wantsHard = false,
			startAt = 0,
		})
	end

	log:info(("station ready: %d wagons (%d hand-placed zones, %d generated)"):format(
		#berths,
		placed,
		#berths - placed
	))
	return true
end

--============================================================================
-- Barrier
--============================================================================

local function buildBarrier(berth: Berth)
	if not barrierCfg.Enabled or berth.barrier then
		return
	end

	local zone = berth.zone
	local size = zone.Size
	local height = barrierCfg.Height
	local thickness = barrierCfg.Thickness
	local baseY = -size.Y / 2

	local folder = Instance.new("Folder")
	folder.Name = "Barrier"
	folder.Parent = zone.Parent

	local walls = {
		{ off = Vector3.new(size.X / 2 + thickness / 2, baseY + height / 2, 0), s = Vector3.new(thickness, height, size.Z + thickness * 2) },
		{ off = Vector3.new(-size.X / 2 - thickness / 2, baseY + height / 2, 0), s = Vector3.new(thickness, height, size.Z + thickness * 2) },
		{ off = Vector3.new(0, baseY + height / 2, size.Z / 2 + thickness / 2), s = Vector3.new(size.X + thickness * 2, height, thickness) },
		{ off = Vector3.new(0, baseY + height / 2, -size.Z / 2 - thickness / 2), s = Vector3.new(size.X + thickness * 2, height, thickness) },
	}
	if barrierCfg.Roof then
		table.insert(walls, {
			off = Vector3.new(0, baseY + height, 0),
			s = Vector3.new(size.X + thickness * 2, thickness, size.Z + thickness * 2),
		})
	end

	for index, wall in walls do
		local part = Instance.new("Part")
		part.Name = "Wall" .. index
		part.Anchored = true
		part.CanCollide = true
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = wall.s
		part.CFrame = zone.CFrame * CFrame.new(wall.off)
		pcall(function()
			part.CollisionGroup = BARRIER_GROUP
		end)
		part.Parent = folder
	end

	berth.barrier = folder
end

local function clearBarrier(berth: Berth)
	if berth.barrier then
		berth.barrier:Destroy()
		berth.barrier = nil
	end
end

--============================================================================
-- State helpers
--============================================================================

local function inZone(zone: BasePart, player: Player): boolean
	local character = player.Character
	if not character then
		return false
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local offset = zone.CFrame:PointToObjectSpace(root.Position)
	local half = zone.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

local function berthAt(player: Player): Berth?
	for _, berth in berths do
		if inZone(berth.zone, player) then
			return berth
		end
	end
	return nil
end

local function remainingSeconds(berth: Berth): number
	local deadline = berth.departAt
	if not deadline then
		return 0
	end
	return math.max(math.ceil(deadline - os.clock()), 0)
end

local function statusPayload(berth: Berth): { [string]: any }
	-- Names, not user ids: the panel shows people you are about to fight beside,
	-- and boarding order doubles as the party order (first aboard leads).
	local members: { string } = {}
	-- and beside each name what the Muster Roll says of them: level, rank, Might, Renown
	local crew: { any } = {}
	local mights: { number } = {}
	local levels: { number } = {}
	for _, member in berth.roster:members() do
		local player = member :: Player
		table.insert(members, player.Name)
		local brief = ProfileService.brief(player)
		if brief then
			table.insert(crew, brief)
			table.insert(mights, brief.might)
			table.insert(levels, brief.level)
		else
			table.insert(crew, { name = player.DisplayName })
			table.insert(levels, 1)
		end
	end

	-- the mode this party will play, and how much harder than the bare numbers it is (Shared/Danger)
	local tier, normalClosed = Danger.modeFor(math.max(berth.roster:count(), 1), berth.wantsHard, tiers)
	local danger = Danger.compute(levels, tier, Config.get("Difficulty").Danger)

	return {
		kind = "status",
		wagon = berth.index,
		state = berth.state,
		count = berth.roster:count(),
		capacity = berth.roster.capacity,
		tier = tier,
		normalClosed = normalClosed or berth.roster.capacity > tiers[1].maxPlayers,
		danger = {
			total = danger.total,
			mode = danger.mode,
			veteran = danger.veteran,
			avgLevel = danger.avgLevel,
			keep = danger.keep,
			shielded = danger.shielded,
		},
		seconds = remainingSeconds(berth),
		members = members,
		crew = crew,
		-- the party is the average of its people (Domain/TeamPower): shown, not yet used to set the difficulty
		partyMight = if #mights > 0 then TeamPower.partyRating(mights) else nil,
		leader = members[1],
		startAt = berth.startAt,
	}
end

-- Only the people this wagon concerns: those aboard it and those standing in it.
local function notify(berth: Berth)
	local payload = statusPayload(berth)
	for _, player in Players:GetPlayers() do
		if boardedAt[player] == berth or nearby[player] == berth then
			trainEvent:FireClient(player, payload)
		end
	end
end

-- Walks a player back to the camp spawn. Used whenever they stop being part of a
-- departure, so nobody is ever left standing on the rails.
local function returnToSpawn(player: Player)
	local point = spawnPoint
	local character = player.Character
	if not point or not character then
		return
	end
	character:PivotTo(point.CFrame + Vector3.new(0, spawnCfg.DropHeight, 0))
end

-- The farthest camp this player has ever reached (Domain/Journey).
local function farOf(player: Player): number
	local profile: any = DataService.get(player)
	return if profile and profile.journey then profile.journey.far else 0
end

local function sendPrompt(player: Player, berth: Berth)
	trainEvent:FireClient(player, statusPayload(berth))

	local mode
	if berth.state == State.Idle then
		local chooser = berth.chooser
		if chooser and chooser ~= player and chooser.Parent then
			-- somebody is choosing in here: no second window (and no clock: they may stand and wait)
			promptExpires[player] = nil
			trainEvent:FireClient(player, {
				kind = "prompt",
				mode = "wait",
				wagon = berth.index,
				who = chooser.DisplayName,
				windowSeconds = math.max(0, berth.chooserUntil - os.clock()),
			})
			return
		end
		berth.chooser = player
		berth.chooserUntil = os.clock() + cfg.PromptWindowSeconds
		mode = "create"
	elseif berth.state == State.Forming and not berth.roster:isFull() then
		mode = "join"
	else
		mode = "full"
	end

	-- The offer stands for a fixed window; a full wagon has nothing to offer, so
	-- it starts no clock.
	if mode == "full" then
		promptExpires[player] = nil
	else
		promptExpires[player] = os.clock() + cfg.PromptWindowSeconds
	end

	-- the create panel previews the Danger from the caller's own level until others board
	local brief = ProfileService.brief(player)
	trainEvent:FireClient(player, {
		kind = "prompt",
		mode = mode,
		wagon = berth.index,
		windowSeconds = cfg.PromptWindowSeconds,
		yourLevel = if brief then brief.level else 1,
		far = farOf(player), -- the farthest camp they have ever reached: they may begin at any up to it
	})
end

-- Asks everybody who stands in this wagon and is not aboard, the one who has stood there longest first.
local function askStanding(berth: Berth)
	local standing: { Player } = {}
	for player, at in nearby do
		if at == berth and not boardedAt[player] and player.Parent then
			table.insert(standing, player)
		end
	end
	table.sort(standing, function(a, b)
		return (stoodSince[a] or 0) < (stoodSince[b] or 0)
	end)
	for _, player in standing do
		sendPrompt(player, berth)
	end
end

-- The one who was choosing is not choosing any more (they left, their time ran out, they called the party).
local function freeChooser(player: Player, ask: boolean)
	for _, berth in berths do
		if berth.chooser == player then
			berth.chooser = nil
			berth.chooserUntil = 0
			if ask then
				askStanding(berth)
			end
		end
	end
end

local function seat(player: Player, berth: Berth)
	local character = player.Character
	if not character then
		return
	end
	-- On the wagon's own floor when it has one: the top of its box is above the linen of a covered wagon.
	local floor = berth.wagon:FindFirstChild(cfg.FloorName, true)
	if floor and floor:IsA("BasePart") then
		character:PivotTo(CFrame.new(floor.Position + Vector3.new(0, floor.Size.Y / 2 + cfg.SeatDropHeight, 0)))
		return
	end
	local boxCFrame, boxSize = berth.wagon:GetBoundingBox()
	character:PivotTo(CFrame.new(boxCFrame.Position + Vector3.new(0, boxSize.Y / 2 + cfg.SeatDropHeight, 0)))
end

local function release(player: Player)
	boardedAt[player] = nil
	promptExpires[player] = nil
	setCharacterGroup(player, DEFAULT_GROUP)
end

local function resetBerth(berth: Berth)
	berth.state = State.Idle
	berth.roster:clear()
	berth.roster:setCapacity(Constants.MAX_PARTY_SIZE)
	berth.departAt = nil
	berth.locked = false
	berth.lastSeconds = -1
	berth.attempts = 0
	berth.wantsHard = false
	berth.startAt = 0
	berth.chooser = nil
	berth.chooserUntil = 0
	clearBarrier(berth)
	askStanding(berth)
end

--============================================================================
-- Departure
--============================================================================

-- The engine's stack and whistle, when the station has them (they are part of its model).
local engineHorn: Sound? = nil
local engineSmoke: ParticleEmitter? = nil
local puffs = 0

local function lightEngine()
	local lobby = workspace:FindFirstChild(cfg.LobbyFolder)
	local station = lobby and lobby:FindFirstChild(cfg.StationFolder)
	local model = station and station:FindFirstChild(cfg.Engine.Name)
	if not model then
		return
	end
	local horn = model:FindFirstChild(cfg.Engine.Horn, true)
	local smoke = model:FindFirstChild(cfg.Engine.Smoke, true)
	engineHorn = if horn and horn:IsA("Sound") then horn else nil
	if smoke and smoke:IsA("ParticleEmitter") then
		engineSmoke = smoke
		smoke.Rate = cfg.Engine.RestRate
		smoke.Enabled = true
	end
end

-- Said once for every party that leaves: the whistle, the smoke, and a count others may listen to (the chapel's bell).
local function whistle()
	local lobby = workspace:FindFirstChild(cfg.LobbyFolder)
	if lobby then
		lobby:SetAttribute("Departures", (tonumber(lobby:GetAttribute("Departures")) or 0) + 1)
	end
	if engineHorn then
		engineHorn:Play()
	end
	local smoke = engineSmoke
	if smoke then
		puffs += 1
		local mine = puffs
		smoke.Rate = cfg.Engine.PuffRate
		task.delay(cfg.Engine.PuffSeconds, function()
			if puffs == mine then
				smoke.Rate = cfg.Engine.RestRate
			end
		end)
	end
end

-- Steam from under the wagon, on every screen, and what stood in it is not there any more. The bodies wait in the dark
-- under the camp, held fast, until the teleport takes them; if it fails they are put back where they were.
local function steam(berth: Berth)
	local floor = berth.wagon:FindFirstChild(cfg.FloorName, true)
	local cf, size = berth.wagon:GetBoundingBox()
	local at = if floor and floor:IsA("BasePart") then floor.Position else cf.Position
	trainEvent:FireAllClients({ kind = "steam", at = at, wide = size.X, wagon = berth.index })
end

local function takeOutOfSight(player: Player, index: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	gone[player] = true
	root.Anchored = true
	character:PivotTo(CFrame.new(cfg.WaitAt + Vector3.new(index * 6, 0, 0)))
end

local function bringBack(player: Player)
	gone[player] = nil
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end
end

-- Roblox could not take this one player along (or took too long): give them their body and their screen back.
local function leftBehind(player: Player)
	if not gone[player] or not player.Parent then
		return
	end
	log:warn(("%s was left behind"):format(player.Name))
	bringBack(player)
	returnToSpawn(player)
	trainEvent:FireClient(player, { kind = "failed", retrying = false })
end

local function depart(berth: Berth)
	if berth.state == State.Departing then
		return
	end
	berth.state = State.Departing
	berth.departAt = nil

	local travellers: { Player } = {}
	for _, member in berth.roster:members() do
		local player = member :: Player
		if player.Parent then
			table.insert(travellers, player)
		end
	end
	for _, player in travellers do
		release(player)
	end

	if #travellers == 0 then
		resetBerth(berth)
		return
	end

	-- the mode the leader chose, and Hard whenever the party is too big for Normal (Shared/Danger)
	local tier = Danger.modeFor(#travellers, berth.wantsHard, tiers)
	local leader = travellers[1]

	for _, player in travellers do
		PartyService.leaveParty(player)
	end
	local party = PartyService.createParty(leader)
	if not party then
		log:warn("depart: could not create a party for " .. leader.Name)
		resetBerth(berth)
		return
	end
	for index, player in travellers do
		if index > 1 and not PartyService.joinParty(player, party.id) then
			log:warn("depart: " .. player.Name .. " could not join the party")
		end
	end

	log:info(("wagon %d departing with %d player(s) on %s"):format(berth.index, #travellers, tier))
	for _, player in travellers do
		trainEvent:FireClient(player, { kind = "departing", wagon = berth.index })
	end

	whistle()
	steam(berth)
	berth.attempts += 1
	task.wait(cfg.SteamSeconds) -- the steam has closed round them, and their own screens are dark
	for index, player in travellers do
		if player.Parent then
			takeOutOfSight(player, index)
		end
	end
	local _, sent = MatchService.startMatch(leader, run.MissionId, {
		chapterId = run.ChapterId,
		difficulty = tier,
		startAt = berth.startAt,
	})

	if not sent then
		-- Nobody went anywhere. Say so, put the party back on board, and try once
		-- more; a teleport can fail for reasons no player caused.
		local retrying = berth.attempts < cfg.DepartureAttempts
		log:warn(("wagon %d departure failed (attempt %d)%s"):format(
			berth.index,
			berth.attempts,
			if retrying then " — retrying" else " — giving up"
		))

		if retrying then
			berth.state = State.Forming
			berth.locked = true -- the retry clock is not up for negotiation
			berth.departAt = os.clock() + cfg.RetrySeconds
			berth.lastSeconds = -1
			for _, player in travellers do
				if player.Parent then
					bringBack(player)
					boardedAt[player] = berth
					setCharacterGroup(player, BOARDED_GROUP)
					seat(player, berth)
					-- They were told the train was leaving, which closed their
					-- panel. Put them back on board first, so the explanation
					-- that follows lands on a screen that is showing again.
					trainEvent:FireClient(player, { kind = "aboard", wagon = berth.index })
				end
			end
			notify(berth)
		else
			for _, player in travellers do
				bringBack(player)
				returnToSpawn(player)
			end
			resetBerth(berth)
		end

		for _, player in travellers do
			trainEvent:FireClient(player, {
				kind = "failed",
				wagon = berth.index,
				retrying = retrying,
			})
		end
		return
	end

	-- The party is on its way. The wagon reopens shortly for the next group —
	-- deferred so the poll loop this was called from is never blocked.
	task.delay(2, function()
		resetBerth(berth)
	end)
	-- Whoever is still here long after that was left behind by their connection: they are walked back to the camp and told.
	task.delay(cfg.LostSeconds, function()
		for _, player in travellers do
			leftBehind(player)
		end
	end)
end

--============================================================================
-- Requests
--============================================================================

local function onBoardRequest(player: Player, requestedSize: any, requestedHard: any, requestedStart: any)
	if boardedAt[player] then
		return
	end
	local berth = berthAt(player)
	if not berth or berth.state == State.Departing then
		return
	end

	if berth.state == State.Idle then
		-- the wagon is the chooser's until they are done
		local chooser = berth.chooser
		if chooser and chooser ~= player and chooser.Parent then
			return
		end
		local size = tonumber(requestedSize)
		if not size then
			return
		end
		size = math.clamp(math.floor(size), 1, Constants.MAX_PARTY_SIZE)

		berth.state = State.Forming
		berth.roster:setCapacity(size)
		-- Hard when the caller chose it, or when the party is too big to play Normal; a small party may choose
		-- Hard, and no party may be made easier than its size allows
		local _, tooBig = Danger.modeFor(size, requestedHard == true, tiers)
		berth.wantsHard = requestedHard == true or tooBig
		-- where the run begins: a camp the one who calls the party has reached themself
		berth.startAt = Journey.begin(Config.get("Places").List, requestedStart, farOf(player))
		berth.roster:add(player)
		berth.departAt = os.clock() + cfg.DepartureSeconds
		berth.locked = false
		buildBarrier(berth)
		log:info(("%s called a party of %d in wagon %d"):format(player.Name, size, berth.index))
	elseif berth.roster:isFull() or not berth.roster:add(player) then
		trainEvent:FireClient(player, { kind = "denied", reason = "full" })
		return
	end

	boardedAt[player] = berth
	nearby[player] = berth
	promptExpires[player] = nil -- the offer was taken; no timeout to serve
	setCharacterGroup(player, BOARDED_GROUP)
	seat(player, berth)
	trainEvent:FireClient(player, { kind = "aboard", wagon = berth.index })
	freeChooser(player, true) -- the party is called: whoever stood waiting may join it now

	-- A full wagon restarts the countdown at five seconds and LOCKS it: from here
	-- nothing — not even everyone changing their mind — moves the clock.
	if berth.roster:isFull() and not berth.locked then
		berth.locked = true
		berth.departAt = os.clock() + cfg.FullDepartureSeconds
	end

	berth.lastSeconds = -1
	notify(berth)
end

-- The leader may skip the wait. Two friends who are ready should not have to
-- stand in a wagon for half a minute.
local function onDepartRequest(player: Player)
	local berth = boardedAt[player]
	if not berth or berth.state ~= State.Forming then
		return
	end
	if berth.roster:leader() ~= player then
		return
	end
	log:info(("%s departed wagon %d early"):format(player.Name, berth.index))
	depart(berth)
end

local function onLeaveRequest(player: Player)
	local berth = boardedAt[player]
	if not berth or berth.state == State.Departing then
		return
	end

	berth.roster:remove(player)
	release(player)
	nearby[player] = nil
	stoodSince[player] = nil
	trainEvent:FireClient(player, { kind = "left", wagon = berth.index })

	-- Straight back to camp: stepping off must never drop the player onto the
	-- rails beside the train.
	returnToSpawn(player)

	-- Leaving never disturbs the countdown; an empty wagon simply reopens.
	if berth.roster:isEmpty() then
		resetBerth(berth)
		return
	end

	notify(berth)
end

--============================================================================
-- Poll
--============================================================================

local function poll()
	for _, player in Players:GetPlayers() do
		local aboard = boardedAt[player]
		if gone[player] then
			continue -- on their way
		end
		if aboard then
			-- Safety net behind the walls: physics can be argued with, this cannot.
			if not inZone(aboard.zone, player) and player.Character then
				seat(player, aboard)
			end
		else
			local berth = berthAt(player)
			if berth ~= nearby[player] then
				if berth then
					nearby[player] = berth
					stoodSince[player] = os.clock()
				else
					nearby[player] = nil
					stoodSince[player] = nil
				end
				freeChooser(player, true) -- (they walked out of the wagon they were choosing in)
				if berth then
					sendPrompt(player, berth)
				else
					promptExpires[player] = nil
					trainEvent:FireClient(player, { kind = "dismiss" })
				end
			end

			-- Offer expired: close the panel and send them back to camp rather
			-- than leaving them loitering on a wagon they never boarded.
			local expiry = promptExpires[player]
			if expiry and os.clock() >= expiry then
				promptExpires[player] = nil
				nearby[player] = nil
				stoodSince[player] = nil
				trainEvent:FireClient(player, { kind = "dismiss" })
				returnToSpawn(player)
				freeChooser(player, true)
			end
		end
	end

	for _, berth in berths do
		if berth.state == State.Forming then
			local remaining = remainingSeconds(berth)
			if remaining ~= berth.lastSeconds then
				berth.lastSeconds = remaining
				notify(berth)
			end
			if remaining <= 0 then
				task.spawn(depart, berth) -- (it waits for its steam; the other wagons do not wait for it)
			end
		end
	end
end

--============================================================================
-- Lifecycle
--============================================================================

function TrainService.Init()
	local hub = Config.get("Hub")
	cfg = hub.Train
	barrierCfg = hub.Barrier
	markerCfg = hub.Marker
	spawnCfg = hub.Spawn
	run = hub.Run
	tiers = Config.get("Difficulty").Tiers
end

function TrainService.Start()
	trainEvent = Net.getEvent("TrainEvent")
	boardRequest = Net.getEvent("RequestTrainBoard")
	leaveRequest = Net.getEvent("RequestTrainLeave")
	departRequest = Net.getEvent("RequestTrainDepart")

	setupCollisionGroups()

	if not resolveStation() then
		return
	end
	lightEngine()

	boardRequest.OnServerEvent:Connect(onBoardRequest)
	leaveRequest.OnServerEvent:Connect(onLeaveRequest)
	departRequest.OnServerEvent:Connect(onDepartRequest)

	local function forget(player: Player)
		local berth = boardedAt[player]
		nearby[player] = nil
		stoodSince[player] = nil
		gone[player] = nil
		promptExpires[player] = nil
		freeChooser(player, true)
		if berth then
			berth.roster:remove(player)
			boardedAt[player] = nil
			if berth.roster:isEmpty() and berth.state == State.Forming then
				resetBerth(berth)
			else
				notify(berth)
			end
		end
	end

	Players.PlayerRemoving:Connect(forget)
	EngineTeleport.TeleportInitFailed:Connect(function(player: Player)
		leftBehind(player)
	end)

	-- A respawn puts the player back at the lobby spawn, which is not a wagon.
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			if boardedAt[player] then
				forget(player)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			if boardedAt[player] then
				forget(player)
			end
		end)
	end

	task.spawn(function()
		while true do
			task.wait(cfg.PollSeconds)
			local ok, err = pcall(poll)
			if not ok then
				log:warn("poll failed: " .. tostring(err))
			end
		end
	end)

	log:info("ready")
end

return TrainService
