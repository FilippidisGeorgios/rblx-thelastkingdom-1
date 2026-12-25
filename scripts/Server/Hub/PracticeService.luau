--!strict
--[[
	PracticeService
	The practice yard. The weapons on the lobby's racks have said "Take" since they were placed and did nothing; now a
	player takes one down, swings it, and hangs it up again. Each hangs in ONE place, so while it is in a hand its place on
	the rack is empty, and it goes home by itself when its player dies or leaves.

	The server decides who has what, how often a blow may fall and which straw man it reached; how the body moves
	(BodyAnimController, from the character's `Weapon` and `WeaponDrawn`), how the straw man rocks and what is heard is
	drawn by each client (Client/Controllers/PracticeController). A blow here touches straw men only: there is no health,
	no gold and no experience in this file, and no way from a client's message to any of them.

	The weapon in the hand is a copy of the very part on the rack: the developer's own models, theirs to change.

	Place: Kingdom Hub only. Phase: Hub Systems. (Server/Hub: it belongs to the lobby and to nothing else.)

	Location: ServerScriptService.Server.Hub.PracticeService
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local Net = require(ReplicatedStorage.Shared.Net)
local GearModels = require(script.Parent.Parent.Domain.GearModels)

local PracticeService = {}

PracticeService.Name = "PracticeService"

local log = Logger.new("PracticeService")

type Place = { model: Model, part: BasePart, prompt: ProximityPrompt, def: any, holder: Player? }
type Held = { place: Place, model: Model, joint: Motor6D, character: Model, last: number }

local cfg: any = nil
local places: { Place } = {}
local held: { [Player]: Held } = {}
local practiceEvent: RemoteEvent
local combatEvent: RemoteEvent
local hintEvent: RemoteEvent

--==========================================================================
-- The weapon in the hand
--==========================================================================
local AXES = { X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis }

-- Where the fist closes on `part`: the weapon's length along +Y, its broad side along X (GearModels.gripSeat's way).
local function seatOn(part: BasePart, def: any): CFrame
	local along: Vector3 = AXES[def.Along]
	local long = (part.Size * along).Magnitude
	local turn = if def.Along == "Z" then CFrame.Angles(math.rad(90), 0, 0) elseif def.Along == "Y" then CFrame.Angles(0, math.rad(90), 0) else CFrame.Angles(0, 0, math.rad(-90))
	return CFrame.new(along * long * def.At) * turn * CFrame.Angles(0, math.rad(def.Turn or 0), 0)
end

local function streak(part: BasePart, def: any)
	local along: Vector3 = AXES[def.Along]
	local long = (part.Size * along).Magnitude
	local function at(name: string, share: number): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = along * long * share
		a.Parent = part
		return a
	end
	local trail = Instance.new("Trail")
	trail.Name = "Swing" -- (BodyAnimController switches it on for a cut)
	trail.Attachment0 = at("TrailStart", -0.05)
	trail.Attachment1 = at("TrailEnd", 0.47)
	trail.Lifetime = 0.16
	trail.MinLength = 0.1
	trail.LightEmission = 0.35
	trail.LightInfluence = 0
	trail.FaceCamera = false
	trail.Enabled = false
	trail.Color = ColorSequence.new(Color3.fromRGB(226, 232, 240), Color3.fromRGB(150, 160, 175))
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	trail.Parent = part
end

local function copy(place: Place): (Model, BasePart)
	local def = place.def
	local part = place.part:Clone()
	for _, child in part:GetChildren() do
		if not (child:IsA("DataModelMesh") or child:IsA("SurfaceAppearance") or child:IsA("Decal")) then
			child:Destroy()
		end
	end
	local long = (part.Size * AXES[def.Along]).Magnitude
	local share = math.min(1, def.Most / long)
	if share < 1 then
		part.Size *= share
		local mesh = part:FindFirstChildWhichIsA("SpecialMesh")
		if mesh then
			mesh.Scale *= share
			mesh.Offset *= share
		end
	end
	part.Name = "Blade"
	part.Transparency = 0
	part.Anchored = false
	part.Massless = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	if not def.Shoots then
		streak(part, def)
	end
	local model = Instance.new("Model")
	model.Name = "Weapon_" .. def.Pose
	part.Parent = model
	model.PrimaryPart = part
	return model, part
end

--==========================================================================
-- Taking it, and putting it back
--==========================================================================
local function hint(player: Player, text: string?)
	hintEvent:FireClient(player, { source = "practice", text = text })
end

local function putBack(player: Player)
	local h = held[player]
	if not h then
		return
	end
	held[player] = nil
	h.joint:Destroy()
	h.model:Destroy()
	h.place.part.Transparency = 0
	h.place.holder = nil
	h.place.model:SetAttribute("Holder", nil)
	player:SetAttribute("Practice", nil)
	if h.character.Parent then
		h.character:SetAttribute("Weapon", nil)
		h.character:SetAttribute("WeaponDrawn", nil)
	end
	hint(player, nil)
end

local function alive(player: Player): (Model?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if character and humanoid and humanoid.Health > 0 and root then
		return character, root
	end
	return nil, nil
end

local function take(player: Player, place: Place)
	local character, root = alive(player)
	if not character or not root or place.holder then
		return
	end
	if (root.Position - place.part.Position).Magnitude > place.prompt.MaxActivationDistance + 6 then
		return
	end
	local def = place.def
	local gear = Config.get("Gear").Weapons[def.Pose]
	local hand = character:FindFirstChild(gear.Hand .. "Hand")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	putBack(player) -- one at a time: the last one goes home first

	local model, part = copy(place)
	local grip = hand:FindFirstChild(gear.Hand .. "GripAttachment")
	local joint = Instance.new("Motor6D")
	joint.Name = "WeaponGrip_" .. def.Pose
	joint.Part0 = hand
	joint.Part1 = part
	joint.C0 = (if grip and grip:IsA("Attachment") then grip.CFrame else CFrame.new(0, -0.16, 0)) * GearModels.frame(gear.Grip)
	joint.C1 = seatOn(part, def)
	part.CFrame = hand.CFrame * joint.C0 * joint.C1:Inverse()
	model.Parent = character
	joint.Parent = hand

	place.holder = player
	place.part.Transparency = 1
	place.model:SetAttribute("Holder", player.UserId)
	held[player] = { place = place, model = model, joint = joint, character = character, last = 0 }
	player:SetAttribute("Practice", place.model.Name)
	character:SetAttribute("Weapon", def.Pose)
	character:SetAttribute("WeaponDrawn", true)

	hint(player, if def.Shoots then cfg.Hint.Shoots else cfg.Hint.Blade)
	task.delay(cfg.Hint.Seconds, function()
		local now = held[player]
		if player.Parent and (not now or now.place == place) then
			hint(player, nil)
		end
	end)
end

--==========================================================================
-- A blow, a bolt
--==========================================================================
local function strawMen(): { Model }
	local list: { Model } = {}
	for _, m in CollectionService:GetTagged(cfg.StrawTag) do
		if m:IsA("Model") and m:IsDescendantOf(Workspace) then
			table.insert(list, m)
		end
	end
	return list
end

-- The one straw man the blow meets: within reach, and nearest to where the player looks.
local function met(from: Vector3, look: Vector3): (Model?, Vector3?)
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		return nil, nil
	end
	flat = flat.Unit
	local best: Model?, bestDot, bestTo = nil, math.cos(math.rad(cfg.Arc)), nil
	for _, man in strawMen() do
		local to = man:GetPivot().Position - from
		to = Vector3.new(to.X, 0, to.Z)
		if to.Magnitude <= cfg.Reach and math.abs(man:GetPivot().Position.Y + 3 - from.Y) < 5 then
			local dot = if to.Magnitude < 0.6 then 1 else to.Unit:Dot(flat)
			if dot > bestDot then
				best, bestDot, bestTo = man, dot, to
			end
		end
	end
	return best, bestTo
end

local function swing(player: Player, h: Held, look: Vector3)
	local _, root = alive(player)
	if not root then
		return
	end
	-- everybody else sees the arm move (BodyAnimController reads it, as in the Forgotten Lands)
	combatEvent:FireAllClients({ kind = "MeleeSwing", attackerId = "player_" .. player.UserId, weaponId = h.place.def.Pose, hits = {} })
	local man, to = met(root.Position, look)
	if man and to then
		local base = man:GetPivot().Position
		local eyes = root.Position.Y + 1.6
		local flat = math.max(0.1, Vector3.new(look.X, 0, look.Z).Magnitude)
		local high = math.clamp(eyes + look.Y / flat * to.Magnitude, base.Y + 2.6, base.Y + 6.4)
		local way = if to.Magnitude > 0.3 then to.Unit else Vector3.new(look.X, 0, look.Z).Unit
		practiceEvent:FireAllClients({
			kind = "hit",
			by = player.UserId,
			man = man,
			at = Vector3.new(base.X, high, base.Z) - way * 0.75,
			way = way,
			weight = h.place.def.Weight,
		})
	end
end

local function shoot(player: Player, h: Held, look: Vector3)
	local character = alive(player)
	local head = character and character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local out: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(out, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = out
	local from = head.Position
	local hit = Workspace:Raycast(from, look * cfg.Bolt.Far, params)
	local man: Model? = nil
	if hit then
		local m = hit.Instance:FindFirstAncestorWhichIsA("Model")
		if m and CollectionService:HasTag(m, cfg.StrawTag) then
			man = m
		end
	end
	practiceEvent:FireAllClients({
		kind = "bolt",
		by = player.UserId,
		from = from,
		to = if hit then hit.Position else from + look * cfg.Bolt.Far,
		stuck = hit ~= nil,
		man = man,
		way = look,
		weight = h.place.def.Weight,
	})
end

local function onRequest(player: Player, what: any, look: any)
	local h = held[player]
	if not h then
		return
	end
	if what == "back" then
		putBack(player)
		return
	end
	if what ~= "use" or typeof(look) ~= "Vector3" or look ~= look or look.Magnitude < 0.5 or look.Magnitude > 2 then
		return
	end
	local now = os.clock()
	if now - h.last < h.place.def.Gap - 0.08 then -- (a little less than the client keeps to: messages bunch up)
		return
	end
	h.last = now
	if h.place.def.Shoots then
		shoot(player, h, look.Unit)
	else
		swing(player, h, look.Unit)
	end
end

--==========================================================================
local function findPlaces()
	local lobby = Workspace:WaitForChild("Lobby", 10)
	local folder = lobby and lobby:FindFirstChild(cfg.Racks.Folder)
	if not folder then
		return
	end
	for _, rack in folder:GetChildren() do
		if rack.Name == cfg.Racks.Name then
			for _, model in rack:GetChildren() do
				local def = cfg.Weapons[model.Name]
				local part = model:FindFirstChild(cfg.Racks.Part)
				local prompt = part and part:FindFirstChildWhichIsA("ProximityPrompt")
				if def and model:IsA("Model") and part and part:IsA("BasePart") and prompt then
					local place: Place = { model = model, part = part, prompt = prompt, def = def, holder = nil }
					prompt.ObjectText = def.Title
					prompt.RequiresLineOfSight = false
					table.insert(places, place)
					prompt.Triggered:Connect(function(player: Player)
						if place.holder == player then
							putBack(player)
						else
							take(player, place)
						end
					end)
				end
			end
		end
	end
end

local function watch(player: Player)
	player.CharacterRemoving:Connect(function()
		putBack(player)
	end)
	local function body(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				putBack(player)
			end)
		end
	end
	if player.Character then
		task.spawn(body, player.Character)
	end
	player.CharacterAdded:Connect(body)
end

function PracticeService.Init()
	cfg = Config.get("Practice")
end

function PracticeService.Start()
	practiceEvent = Net.getEvent("PracticeEvent")
	combatEvent = Net.getEvent("CombatEvent")
	hintEvent = Net.getEvent("ObjectiveHint")
	findPlaces()
	Net.getEvent("RequestPractice").OnServerEvent:Connect(onRequest)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(putBack)
	log:info(("ready: %d weapons on the racks, %d straw men"):format(#places, #strawMen()))
end

return PracticeService
