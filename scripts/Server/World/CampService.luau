--!strict
--[[
	CampService
	The breath after a gate (docs/systems/Trials.md §6, Spoils.md §6.1). When a chamber's
	gate has gone up, a camp is lit in the mouth of its passage, on the side toward the
	middle of the castle where the party is not going to walk through it: a fire to
	stand by, a bench and a chest, all of them modelled (Domain/PropModels).

	THE FIRE heals whoever stands within a few strides of it, a little every second: life
	comes back by itself since 2026-12-30 (World/MendService), by the fire it only comes
	quicker. And it lights the place, so the party sees where the camp is from the other
	side of the gate.

	THE BENCH makes four things from what the party carried in (configs/Camp): bandages
	from cloth, arrows, an oil pot, a torch. It opens a small panel on the player's
	screen (CampEvent) and makes things when asked (RequestCraft), after checking that
	they are standing at it, that they have what it needs, and that there is room.

	THE CHEST holds one Sound find per player per camp (`Loot.camp_chest`): a reason to
	come back for the last thing.

	THE PLACE IS SAVED: the fallen come back at the last camp that was lit, not at the
	castle's gate (DeathService.setRespawnPoint).

	Place: Forgotten Lands ONLY (Server/World). Phase: Spoils.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Server = script.Parent.Parent
local GameService = require(Server.Services.GameService)
local AreaService = require(script.Parent.AreaService)
local BackpackService = require(script.Parent.BackpackService)
local CombatService = require(script.Parent.CombatService)
local DeathService = require(script.Parent.DeathService)
local LootService = require(script.Parent.LootService)
local PropModels = require(Server.Domain.PropModels)
local Fixture = require(script.Parent.Trial.Fixture)
local Torch = require(script.Parent.Trial.Torch)
local Net = require(ReplicatedStorage.Shared.Net)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local CampService = {}

CampService.Name = "CampService"

local log = Logger.new("CampService")

type Camp = {
	index: number,
	fire: BasePart,
	bench: Vector3,
	chest: Vector3,
	opened: { [Player]: boolean },
}

local camps: { Camp } = {}
local campEvent: RemoteEvent? = nil
local hintEvent: RemoteEvent? = nil
local lastCraft: { [Player]: number } = {}

local OAK = Color3.fromRGB(78, 58, 40)
local IRON = Color3.fromRGB(52, 46, 42)
local CLOTH = Color3.fromRGB(112, 98, 74)

--==========================================================================
-- Building
--==========================================================================
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, name: string, length: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = part(parent, name, Vector3.new(length, diameter, diameter), cf, color, material, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function prompt(parent: Instance, at: Vector3, name: string, action: string, object: string, hold: number, distance: number): ProximityPrompt
	local anchor = part(parent, name, Vector3.one, CFrame.new(at), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false)
	anchor.Transparency = 1
	anchor.CanQuery = false
	anchor.CanTouch = false
	local p = Instance.new("ProximityPrompt")
	p.Name = "Prompt"
	p.Style = Enum.ProximityPromptStyle.Custom -- drawn by Client/UI/PromptUi
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = anchor
	return p
end

--[[
	The camp stands along the passage's WALL that is toward the middle of the castle (`side` is +1 or -1, the way to it along
	x), so the party's way through is left clear: the chest nearest the gate, then the fire, then the bench. Where the wall
	and the ground are is MEASURED (wallAt, groundAt): until 0.65 they were numbers, and every bench and chest stood inside
	the stone, half under the earth, where nobody could reach them.
]]
-- the first thing on the way that is built (what moves, a player or one of the dead, is not a wall)
local function built(from: Vector3, way: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterType = Enum.RaycastFilterType.Exclude
	local folder = Workspace:FindFirstChild("Camps")
	params.FilterDescendantsInstances = if folder then { folder } else {}
	for _ = 1, 12 do
		local hit = Workspace:Raycast(from, way, params)
		if not hit or hit.Instance.Anchored then
			return hit
		end
		params:AddToFilter(hit.Instance)
	end
	return nil
end

local function groundAt(x: number, z: number, near: number): number
	local hit = built(Vector3.new(x, near + 7, z), Vector3.new(0, -14, 0))
	return if hit then hit.Position.Y else near
end

-- the wall's face beside z0..z1, seen from `from`: the nearest of it, so that a thing set against it stands in no stone
local function wallAt(from: Vector3, side: number, z0: number, z1: number): number
	local best = side * math.huge
	for k = 0, 4 do
		for _, up in { 0.8, 2.6 } do
			local hit = built(Vector3.new(from.X, from.Y + up, z0 + (z1 - z0) * k / 4), Vector3.new(side * 40, 0, 0))
			if hit and hit.Position.X * side < best * side then
				best = hit.Position.X
			end
		end
	end
	return if math.abs(best) == math.huge then from.X + side * 18 else best
end

local function build(index: number, passage: Vector3, side: number): (Camp, Vector3)
	local model = Instance.new("Model")
	model.Name = ("Camp%d"):format(index)
	local folder = Workspace:FindFirstChild("Camps")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Camps"
		folder.Parent = Workspace
	end
	model.Parent = folder

	local mid = Vector3.new(passage.X, groundAt(passage.X, passage.Z - 9, passage.Y + 2), passage.Z - 9)
	-- a thing `deep` studs front to back and `wide` along the wall, its back a hand from the stone, looking into the passage
	local function against(z: number, wide: number, deep: number): CFrame
		local face = wallAt(mid, side, passage.Z + z - wide / 2, passage.Z + z + wide / 2)
		local x = face - side * (deep / 2 + 0.35)
		local at = Vector3.new(x, groundAt(x - side * deep / 2, passage.Z + z, mid.Y), passage.Z + z)
		return CFrame.lookAlong(at, Vector3.new(-side, 0, 0))
	end

	-- THE FIRE: a ring of stones, logs, a flame, a little smoke
	local fireX = wallAt(mid, side, passage.Z - 10.5, passage.Z - 5.5) - side * 6.2
	local at = Vector3.new(fireX, groundAt(fireX, passage.Z - 8, mid.Y), passage.Z - 8)
	local firePos = CFrame.new(at)
	PropModels.piece("WorksKit", "PitStones_Stone", firePos, model, 0.9)
	PropModels.piece("WorksKit", "PitLogs_Wood", firePos * CFrame.Angles(0, index, 0), model, 0.9)
	part(model, "Ash", Vector3.new(3.4, 0.1, 3.4), firePos * CFrame.new(0, 0.12, 0), Color3.fromRGB(34, 30, 28), Enum.Material.Slate, false)
	local flame = part(model, "Fire", Vector3.new(1, 1, 1), firePos * CFrame.new(0, 1.8, 0), Color3.fromRGB(255, 150, 60), Enum.Material.Neon, false)
	flame.Transparency = 1
	flame.CanQuery = false
	local fire = Instance.new("Fire")
	fire.Size = 8
	fire.Heat = 6
	fire.Color = Color3.fromRGB(255, 150, 60)
	fire.SecondaryColor = Color3.fromRGB(200, 60, 20)
	fire.Parent = flame
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 90)
	light.Brightness = 1.2
	light.Range = 44
	light.Shadows = false
	light.Parent = flame
	CollectionService:AddTag(light, "TLK_Lod")
	local smoke = Instance.new("Smoke")
	smoke.Size = 3
	smoke.Opacity = 0.25
	smoke.RiseVelocity = 3
	smoke.Color = Color3.fromRGB(120, 114, 106)
	smoke.Parent = flame
	-- a pot over it on its gallows, steaming (the post stands toward the wall)
	local hung = 0.56
	local gallows = firePos * CFrame.Angles(0, math.rad(90 * side), 0) * CFrame.new(0, 0, 2.6 * hung) -- its arm, -Z, is over the fire
	PropModels.piece("WorksKit", "Gallows_Wood", gallows, model, hung)
	PropModels.piece("WorksKit", "Gallows_Iron", gallows, model, hung)
	PropModels.piece("WorksKit", "Cauldron_Iron", gallows * CFrame.new(0, 5.9 * hung, -2.6 * hung), model, hung)
	local pot = part(model, "Broth", Vector3.new(1.4, 0.2, 1.4), firePos * CFrame.new(0, 3.1, 0), IRON, Enum.Material.Metal, false)
	pot.Transparency = 1
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Color = ColorSequence.new(Color3.fromRGB(220, 220, 220))
	steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1.8) })
	steam.Lifetime = NumberRange.new(1.0, 1.8)
	steam.Speed = NumberRange.new(1, 2)
	steam.Rate = 4
	steam.Parent = pot

	-- THE BENCH: a table, a hammer, a saw, a coil of thread, cloth and iron
	local benchBase = against(-13.9, 6.7, 3.3)
	PropModels.place("Table", model, benchBase, 3.7, "TombKit")
	part(model, "HammerHaft", Vector3.new(0.25, 0.25, 1.9), benchBase * CFrame.new(1.0, 3.85, 0.5) * CFrame.Angles(0, math.rad(30), 0), OAK, Enum.Material.Wood, false)
	part(model, "HammerHead", Vector3.new(0.7, 0.45, 0.45), benchBase * CFrame.new(1.4, 3.95, 1.3) * CFrame.Angles(0, math.rad(30), 0), IRON, Enum.Material.CorrodedMetal, false)
	PropModels.place("Saw", model, benchBase * CFrame.new(-0.6, 3.7, -0.7) * CFrame.Angles(0, math.rad(-12), 0), 0.12)
	cylinder(model, "Thread", 0.5, 0.7, benchBase * CFrame.new(2.2, 3.9, -0.6), Color3.fromRGB(150, 138, 118), Enum.Material.Fabric, false)
	part(model, "ClothPile", Vector3.new(1.7, 0.5, 1.3), benchBase * CFrame.new(2.1, 3.95, 0.7) * CFrame.Angles(0, math.rad(20), 0), CLOTH, Enum.Material.Fabric, false)
	for i = 0, 2 do
		part(model, "IronBar", Vector3.new(1.5, 0.22, 0.22), benchBase * CFrame.new(-1.2, 3.82 + i * 0.22, 0.2) * CFrame.Angles(0, math.rad(8 * i), 0), Color3.fromRGB(70, 62, 58), Enum.Material.CorrodedMetal, false)
	end
	-- a lantern stood at the bench's end
	PropModels.place("Lantern", model, benchBase * CFrame.new(2.7, 3.7, -0.9), 1.7)
	local benchWorld = benchBase.Position

	-- THE CHEST: against the wall behind the fire, iron-banded; its lid opens for the first who asks
	local chestBase = against(-3.7, 4.1, 2.5)
	local chestModel = PropModels.chest(model, chestBase, 2.3)
	local chestWorld = chestBase.Position

	-- sacks between the chest and the bench, behind the fire
	PropModels.place("Sacks", model, against(-8.2, 2.6, 2.4), 2)

	-- it lights itself: the flame and the lamp come up over a couple of seconds
	fire.Size = 2
	light.Brightness = 0.2
	TweenService:Create(light, TweenInfo.new(2.5), { Brightness = 1.2 }):Play()
	task.spawn(function()
		for s = 2, 8, 1 do
			fire.Size = s
			task.wait(0.35)
		end
	end)

	local camp: Camp = { index = index, fire = flame, bench = benchWorld + Vector3.new(0, 3, 0), chest = chestWorld, opened = {} }
	-- where the fallen wake: beside the fire, on the open side of it, looking on through the passage
	local wake = Vector3.new(at.X - side * 6, at.Y + 3.4, at.Z)

	-- the bench
	local benchPrompt = prompt(model, benchWorld + Vector3.new(0, 4.6, 0), "BenchPrompt", "Make", "Camp bench", 0.4, 8)
	benchPrompt.Triggered:Connect(function(player: Player)
		CampService.open(player, camp)
	end)

	-- the chest: once each
	local chestPrompt = prompt(model, chestWorld + Vector3.new(0, 2.9, 0), "ChestPrompt", "Open", "Camp chest", 1.2, 7)
	chestPrompt.Triggered:Connect(function(player: Player)
		if camp.opened[player] then
			return
		end
		camp.opened[player] = true
		Fixture.turn(chestModel)
		LootService.grant(player, "camp_chest", chestWorld + Vector3.new(0, 4, 0))
	end)

	return camp, wake
end

--==========================================================================
-- The bench
--==========================================================================
local function recipePayload(player: Player): { any }
	local items = Config.get("Items")
	local bp = BackpackService.get(player)
	local out: { any } = {}
	for _, r in Config.get("Camp").Recipes do
		local needs: { any } = {}
		local can = true
		for itemId, need in r.needs do
			local have = bp:count(itemId)
			if have < need then
				can = false
			end
			local def = items[itemId]
			table.insert(needs, { id = itemId, name = if def then def.DisplayName else itemId, need = need, have = have })
		end
		table.sort(needs, function(a, b)
			return a.name < b.name
		end)
		if r.makes.item and bp:room(r.makes.item) < r.makes.count then
			can = false
		end
		local makes = if r.makes.item then (items[r.makes.item] and items[r.makes.item].DisplayName or r.makes.item) else "a lit torch"
		table.insert(out, { id = r.id, label = r.label, needs = needs, makes = makes, can = can })
	end
	return out
end

function CampService.open(player: Player, camp: Camp)
	if campEvent then
		campEvent:FireClient(player, { kind = "open", at = camp.bench, reach = Config.get("Camp").Reach + 4, recipes = recipePayload(player) })
	end
end

local function nearestBench(player: Player): Camp?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	local reach = Config.get("Camp").Reach
	for _, camp in camps do
		if (root.Position - camp.bench).Magnitude <= reach then
			return camp
		end
	end
	return nil
end

local function craft(player: Player, recipeId: any)
	if typeof(recipeId) ~= "string" then
		return
	end
	local now = os.clock()
	if now - (lastCraft[player] or 0) < 0.2 then
		return
	end
	lastCraft[player] = now
	local camp = nearestBench(player)
	if not camp then
		return
	end
	local recipe
	for _, r in Config.get("Camp").Recipes do
		if r.id == recipeId then
			recipe = r
		end
	end
	if not recipe then
		return
	end
	local bp = BackpackService.get(player)
	for itemId, need in recipe.needs do
		if bp:count(itemId) < need then
			CampService.open(player, camp)
			return
		end
	end
	if recipe.makes.item and bp:room(recipe.makes.item) < recipe.makes.count then
		CampService.open(player, camp)
		return
	end
	for itemId, need in recipe.needs do
		BackpackService.remove(player, itemId, need)
	end
	if recipe.makes.item then
		BackpackService.add(player, recipe.makes.item, recipe.makes.count)
	else
		Torch.give(player, recipe.makes.torch)
	end
	if campEvent then
		campEvent:FireClient(player, { kind = "update", at = camp.bench, reach = Config.get("Camp").Reach + 4, recipes = recipePayload(player), made = recipe.label })
	end
end

--==========================================================================
-- Lighting a camp
--==========================================================================
local begunAt: CFrame? = nil -- a run that has not begun yet begins at a camp (CampService.begin)

local function light(index: number): CFrame
	local passage = AreaService.passageOf(index)
	-- the wall toward the middle of the castle: the way through the passage's middle stays clear
	local side = if passage.X > 0 then -1 else 1
	local camp, wake = build(index, passage, side)
	table.insert(camps, camp)
	local at = CFrame.lookAlong(wake, Vector3.new(0, 0, -1))
	DeathService.setRespawnPoint(at)
	if hintEvent then
		hintEvent:FireAllClients({ source = "trialnote", text = "A camp is lit in the passage: a fire, a bench, a chest. If you fall, you wake here." })
		task.delay(7, function()
			hintEvent:FireAllClients({ source = "trialnote", text = nil })
		end)
	end
	log:info(("camp %d lit at %.0f, %.0f"):format(index, wake.X, wake.Z))
	return at
end

-- A run that begins at the camp of area `index` (World/JourneyService): it burns already. Returns where one wakes at it.
function CampService.begin(index: number): CFrame
	local at = light(index)
	begunAt = at
	return at
end

function CampService.Init() end

function CampService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end
	campEvent = Net.getEvent("CampEvent")
	hintEvent = Net.getEvent("ObjectiveHint")
	Net.getEvent("RequestCraft").OnServerEvent:Connect(craft)
	Players.PlayerRemoving:Connect(function(player)
		lastCraft[player] = nil
		for _, camp in camps do
			camp.opened[player] = nil
		end
	end)

	-- a new run: the last run's camps are struck (a run that goes on in the same castle keeps them)
	DeathService.onRunBegin(function(resumed: boolean)
		if resumed then
			return
		end
		local at = begunAt
		if at then
			-- (the first run of this castle begins at a camp that was lit for it)
			begunAt = nil
			DeathService.setRespawnPoint(at)
			return
		end
		table.clear(camps)
		local folder = Workspace:FindFirstChild("Camps")
		if folder then
			folder:ClearAllChildren()
		end
	end)

	AreaService.onCleared(function(index: number)
		-- the ninth chamber has no passage (it ends at the tower), so no camp
		if not AreaService.gateModel(index) then
			return
		end
		-- the gate has gone up by now; the camp comes after the party's first breath
		task.wait(3.6)
		light(index)
	end)

	-- the fire's warmth: a little every second to whoever stands by it
	local warmth = Config.get("Camp").Warmth
	task.spawn(function()
		while true do
			task.wait(1)
			for _, camp in camps do
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") and (root.Position - camp.fire.Position).Magnitude <= warmth.Radius then
						local entity = CombatService.getEntity(Constants.CombatId.PlayerPrefix .. player.UserId)
						if entity and entity:isAlive() and entity.health.current < entity.health.max then
							entity.health:heal(warmth.Heal)
						end
					end
				end
			end
		end
	end)
	log:info("ready")
end

-- Development: light the camp of chamber `index` now.
function CampService.lightNow(index: number)
	light(index)
end

-- Development: open the panel of the last camp lit, as if the prompt had been held.
function CampService.devOpen(player: Player)
	local camp = camps[#camps]
	if camp then
		CampService.open(player, camp)
	end
end

return CampService
