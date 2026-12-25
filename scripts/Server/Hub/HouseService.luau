--!strict
--[[
	HouseService
	What a hand can move in the lobby's houses: the door of the inn's upper room and the two chests under its stair. They
	came from the toolbox with a prompt and click detectors and no script; now each opens, and shuts again.

	The models are the developer's and stay as they are. At the start of a server this names the leaf and the lids, says
	where they turn, and gives them a prompt where a hand would go; the movement itself is the Trials' own
	(Client/Controllers/FixtureController, Shared/Anim/FixtureMotion): the server says only "touched, now".

	And the chapel's bell: it rings for every party that leaves (TrainService counts them in the Lobby folder's attribute
	`Departures`; neither service calls the other).

	Place: Kingdom Hub only. Phase: Hub Systems. (Server/Hub: these are the lobby's own things.)

	Location: ServerScriptService.Server.Hub.HouseService
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FixtureMotion = require(ReplicatedStorage.Shared.Anim.FixtureMotion)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local HouseService = {}

HouseService.Name = "HouseService"

local log = Logger.new("HouseService")

local HOUSE = "House 1"
local CHEST = "(Functioning) Medieval Treasure Chest"
local DOOR_THINGS = "DoorObjetcs " -- (its own name, space and all)
local DOOR_RATE = 1.55 -- a house door is lighter than a castle's

-- Makes `thing` something a hand can open and shut. `long` = seconds until it may be touched again.
local function ready(thing: Model, kind: string, hinge: CFrame, full: number, prompt: ProximityPrompt, opts: { sound: string?, rate: number?, open: number, shut: number })
	thing.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- (the clients turn it part by part: all of it, or none)
	thing:SetAttribute("Fixture", kind)
	thing:SetAttribute("Hinge", hinge)
	thing:SetAttribute("Full", full)
	thing:SetAttribute("Sound", opts.sound)
	thing:SetAttribute("Rate", opts.rate)
	CollectionService:AddTag(thing, "TLK_Fixture")

	local isOpen = false
	prompt.ActionText = "Open"
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function()
		isOpen = not isOpen
		prompt.Enabled = false
		thing:SetAttribute("Shut", if isOpen then nil else true)
		thing:SetAttribute("At", Workspace:GetServerTimeNow())
		task.wait((if isOpen then opts.open else opts.shut) / (opts.rate or 1))
		prompt.ActionText = if isOpen then "Close" else "Open"
		prompt.Enabled = true
	end)
end

local function chest(model: Model): boolean
	local lid, back, handle = model:FindFirstChild("Lid"), model:FindFirstChild("Joint"), model:FindFirstChild("TheLid")
	if not (lid and back and back:IsA("BasePart") and handle and handle:IsA("BasePart")) then
		return false
	end
	-- its click detectors did nothing, and would answer to the mouse beside our "press E"
	for _, d in model:GetDescendants() do
		if d:IsA("ClickDetector") then
			d.MaxActivationDistance = 0
		end
	end
	-- the hinge runs along the back edge of the box, just under the lid; the front comes up and over
	local box, size = (lid :: Model):GetBoundingBox()
	local toward = handle.Position - back.Position
	local out, most = Vector3.xAxis, -math.huge
	for _, axis in { box.RightVector, -box.RightVector, box.UpVector, -box.UpVector, box.LookVector, -box.LookVector } do
		if math.abs(axis.Y) < 0.5 and axis:Dot(toward) > most then
			out, most = axis, axis:Dot(toward) -- (the box's own front, not merely "somewhere that way")
		end
	end
	out = Vector3.new(out.X, 0, out.Z).Unit
	local deep = math.abs(size:Dot(box:VectorToObjectSpace(out):Abs())) / 2
	local at = Vector3.new(box.Position.X, back.Position.Y, box.Position.Z) - out * (deep - 0.1)
	local along = out:Cross(Vector3.yAxis)
	local hinge = CFrame.fromMatrix(at, along, Vector3.yAxis, along:Cross(Vector3.yAxis))

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Chest"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 6
	prompt.Parent = handle
	ready(model, "lid", hinge, 98, prompt, { open = FixtureMotion.LID, shut = FixtureMotion.LID_SHUT })
	return true
end

local function door(house: Instance): boolean
	local things: Instance? = nil
	for _, d in house:GetDescendants() do
		if d.Name == DOOR_THINGS then
			things = d
			break
		end
	end
	local leaf = things and things.Parent
	local prompt = things and things:FindFirstChildWhichIsA("ProximityPrompt")
	if not (leaf and leaf:IsA("Model") and prompt) then
		return false
	end
	-- the ring it is opened by, and the unseen block at its other edge, which is the hinge
	local ring: BasePart?, post: BasePart? = nil, nil
	for _, c in leaf:GetChildren() do
		if c:IsA("Model") then
			ring = c:FindFirstChildWhichIsA("BasePart", true)
		elseif c:IsA("BasePart") and c.Transparency >= 1 then
			post = c
		end
	end
	if not (ring and post) then
		return false
	end
	local to = ring.Position - post.Position
	local wide = Vector3.new(to.X, 0, to.Z).Unit -- from the hinge to the ring
	local hinge = CFrame.new(post.Position)
	-- it opens away from the stair, into the room: the stair comes up on the side of smaller Z
	local full = if wide:Cross(Vector3.zAxis).Y > 0 then 92 else -92
	prompt.Parent = ring -- (it lay in a folder, where a prompt has no place in the world and is never shown)
	prompt.ObjectText = "Door"
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 7
	ready(leaf, "door", hinge, full, prompt, { sound = "DoorWood", rate = DOOR_RATE, open = FixtureMotion.DOOR, shut = FixtureMotion.DOOR_SHUT })
	return true
end

-- The bell in the chapel's turret, hung from the timber above it (which runs along the world's X).
local function bell(lobby: Instance): boolean
	local model = lobby:FindFirstChild("Chapel Bell", true)
	local thing = model and model:FindFirstChild("Bell")
	if not (thing and thing:IsA("Model")) then
		return false
	end
	local bronze, clapper = thing:FindFirstChild("Bell_Bronze"), thing:FindFirstChild("BellClapper_Iron")
	if not (bronze and bronze:IsA("BasePart") and clapper) then
		return false
	end
	for name, part in { Swing = bronze, Clapper = clapper } :: { [string]: Instance } do
		local holder = Instance.new("Folder")
		holder.Name = name
		holder.Parent = thing
		part.Parent = holder
	end
	thing.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	thing:SetAttribute("Fixture", "bell")
	thing:SetAttribute("Hinge", CFrame.new(bronze.Position + Vector3.new(0, bronze.Size.Y / 2, 0)) * CFrame.Angles(0, math.rad(90), 0))
	CollectionService:AddTag(thing, "TLK_Fixture")
	lobby:GetAttributeChangedSignal("Departures"):Connect(function()
		thing:SetAttribute("At", Workspace:GetServerTimeNow())
	end)
	return true
end

function HouseService.Init() end

function HouseService.Start()
	local lobby = Workspace:WaitForChild("Lobby", 10)
	local buildings = lobby and lobby:FindFirstChild("Buildings")
	local house = buildings and buildings:FindFirstChild(HOUSE)
	if not house then
		log:warn("no " .. HOUSE)
		return
	end
	local chests = 0
	for _, c in house:GetChildren() do
		if c.Name == CHEST and c:IsA("Model") and chest(c) then
			chests += 1
		end
	end
	log:info(("ready: door %s, %d chests, bell %s"):format(
		if door(house) then "opens" else "NOT FOUND",
		chests,
		if bell(lobby :: Instance) then "hangs" else "NOT FOUND"
	))
end

return HouseService
