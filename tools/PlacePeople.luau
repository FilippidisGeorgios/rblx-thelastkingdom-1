--!strict
--[[
	PlacePeople.luau (2026-12-25)

	WHERE  the lobby place (The Last Kingdom / Kingdom Hub), Edit mode. Needs tools/LoadLobbyKit first.
	RUN    from a bundle:  loadstring(bundle.__Tools.PlacePeople.Source)()       (safe to run again: workspace.Lobby.People afresh)

	Stands the people of configs/LobbyPeople in the lobby, each at their work, already in the pose of it (Shared/Anim/FolkMotion
	is run once and written into the joints), so they are seen in Studio as in the game and can be moved about by hand. What a
	player's game needs to go on moving them is written on each as attributes, with the tag TLK_Folk.

	The smith (workspace.Lobby.NPCs.Blacksmith) is the developer's own and is not touched but for two things: a hammer in his
	right hand, and his limbs let hang from his root (which stays anchored) so that he can use it.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local lobby = workspace:FindFirstChild("Lobby")
assert(lobby, "PlacePeople: no workspace.Lobby - is this the lobby place?")
local assets = (ServerStorage :: any).Assets
local recording = ChangeHistoryService:TryBeginRecording("PlacePeople")

-- (2026-12-26) the lobby is changed by hand now: this makes its folder afresh and would put back what the developer took out
if lobby:GetAttribute("ByHand") then
	error("PlacePeople: the lobby is the developer's own (attribute ByHand on workspace.Lobby). What was taken out is in ServerStorage.Assets.LobbyCopy; ask before clearing the attribute")
end
-- (Edit mode remembers a module once it is required: read copies)
local shelf = Instance.new("Folder")
local fresh = (ReplicatedStorage :: any).Shared.Anim:Clone()
fresh.Parent = shelf
local config = (ReplicatedStorage :: any).Config.LobbyPeople:Clone()
config.Parent = shelf
shelf.Name = "PlacePeopleTemp"
shelf.Parent = ServerStorage
local cfg = require(config) :: any
local ClipPlayer = require(fresh.ClipPlayer) :: any
local FolkMotion = require(fresh.FolkMotion) :: any

local old = lobby:FindFirstChild("People")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "People"
folder.Parent = lobby

local FIST = { Right = Vector3.new(0, -0.25, 0.15), Left = Vector3.new(0, -0.24, 0.17) }

local function heldBy(model: Model, hand: BasePart, name: string): ({ WeldConstraint }, { BasePart })
	-- what a tool is made of: every piece on this hand that sits in the same model as the named one, or the piece itself
	local welds, parts = {}, {}
	local owner: Instance? = nil
	for _, d in model:GetDescendants() do
		if (d.Name == name) and (d:IsA("Model") or (d:IsA("BasePart") and d.Parent and d.Parent ~= model)) then
			owner = if d:IsA("Model") then d else d.Parent
			break
		end
	end
	for _, w in model:GetDescendants() do
		if w:IsA("WeldConstraint") and w.Part0 == hand and w.Part1 then
			local p = w.Part1
			if (owner and p:IsDescendantOf(owner)) or (not owner and string.sub(p.Name, 1, 5) == string.sub(name, 1, 5)) then
				table.insert(welds, w)
				table.insert(parts, p)
			end
		end
	end
	return welds, parts
end

local report = {}
for i, person in cfg.People do
	local master = assets.LobbyFolk:FindFirstChild(person.Body)
	assert(master, "PlacePeople: no body " .. person.Body)
	local m = master:Clone()
	m.Name = person.Name
	for _, name in person.Drop or {} do
		for _, d in m:GetDescendants() do
			if d.Name == name then
				d:Destroy()
			end
		end
	end
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
	local sole = 2.5
	m:PivotTo(CFrame.new(person.At + Vector3.new(0, sole, 0)) * CFrame.Angles(0, math.rad(person.Yaw), 0))
	m.Parent = folder
	local humanoid = m:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.EvaluateStateMachine = false
	end

	-- the tool: which way it runs through the fist, and how far it stands out at either end
	local tool = m:GetAttribute("Tool")
	local axis = Vector3.new(-1, 0, 0)
	if typeof(tool) == "string" then
		local side = if person.Work == "archer" then "Left" else "Right"
		local hand = m:FindFirstChild(side .. "Hand") :: BasePart
		local welds, parts = heldBy(m, hand, tool)
		local fist = FIST[side]
		local move = CFrame.new()
		if person.Slide then
			move = CFrame.new(-axis * person.Slide) -- the fist further up, toward the business end
		end
		if person.Flip then
			move = CFrame.new(fist) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-fist) * move
			axis = -axis
		end
		for _, w in welds do
			w.Enabled = false
		end
		local tip, butt = 0, 0
		for _, p in parts do
			local rel = move * hand.CFrame:ToObjectSpace(p.CFrame)
			p.CFrame = hand.CFrame * rel
			-- how far this piece reaches along the axis
			local half = math.abs(rel.RightVector:Dot(axis)) * p.Size.X / 2 + math.abs(rel.UpVector:Dot(axis)) * p.Size.Y / 2 + math.abs(rel.LookVector:Dot(axis)) * p.Size.Z / 2
			local at = (rel.Position - fist):Dot(axis)
			tip, butt = math.max(tip, at + half), math.max(butt, half - at)
		end
		for _, w in welds do
			w.Enabled = true
		end
		m:SetAttribute("Axis", axis)
		m:SetAttribute("Fist", fist)
		m:SetAttribute("Long", if person.Work == "cook" then tip - 0.24 else tip)
		m:SetAttribute("Butt", butt)
		table.insert(report, ("%s: %d pieces in the hand, %.2f before the fist, %.2f behind"):format(person.Name, #parts, tip, butt))
	end
	if person.Coat then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and (string.find(d.Name, "Sleeve") or string.find(d.Name, "Tabard") or string.find(d.Name, "Tail") or string.find(d.Name, "Skirt") or string.find(d.Name, "Coat") or string.find(d.Name, "Shaft") and string.sub(d.Name, 1, 4) == "Body") then
				d.Color = person.Coat
			end
		end
	end

	m:SetAttribute("Work", person.Work)
	m:SetAttribute("Sole", sole)
	if person.Spot then
		m:SetAttribute("Spot", root.CFrame:PointToObjectSpace(person.Spot))
	end
	m:SetAttribute("Tool", nil)
	m:SetAttribute("Number", i)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "TLK_Folk")
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			-- a player does not walk through somebody: the chest and the hips are solid, nothing else is
			d.CanCollide = d == root
			d.CanTouch, d.CanQuery = false, false
		end
	end
	root.Size = Vector3.new(1.7, 5, 1.2)

	-- in their pose
	local rig = ClipPlayer.rig(m)
	assert(rig and rig.complete, "PlacePeople: " .. person.Body .. " has joints missing")
	local folk = FolkMotion.new(m, rig, i * 1.37)
	assert(folk, "PlacePeople: " .. person.Body)
	local pose = {}
	FolkMotion.settle(folk, rig, pose, root.CFrame)
	for part, joint in rig.joints do
		joint.C0 = joint.C0 * (pose[part] or CFrame.identity)
	end
	task.wait()
end

-- the smith
local npc = lobby:FindFirstChild("NPCs") and (lobby :: any).NPCs:FindFirstChild("Blacksmith")
local smith = npc and npc:FindFirstChild("Master Blacksmith")
if smith then
	local s = cfg.Smith
	local root = smith:FindFirstChild("HumanoidRootPart") :: BasePart
	local hand = smith:FindFirstChild("RightHand") :: BasePart
	local before = smith:FindFirstChild("Hammer")
	if before then
		before:Destroy()
	end
	local hammer = assets.LobbyKit.Hammer:Clone()
	hammer:ScaleTo(s.Hammer)
	local fist = Vector3.new(0, -0.05, 0)
	-- its shaft out of the front of the fist, its faces up and down
	hammer:PivotTo(hand.CFrame * CFrame.fromMatrix(fist + Vector3.new(0, 0, s.Grip), Vector3.xAxis, -Vector3.zAxis))
	for _, p in hammer:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = hand, p
			w.Parent = p
		end
	end
	hammer.Parent = smith
	for _, d in smith:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
		end
	end
	local humanoid = smith:FindFirstChildOfClass("Humanoid")
	smith:SetAttribute("Work", "smith")
	smith:SetAttribute("Sole", if humanoid then humanoid.HipHeight + root.Size.Y / 2 else 3.15)
	smith:SetAttribute("Axis", Vector3.new(0, 0, -1))
	smith:SetAttribute("Fist", fist)
	smith:SetAttribute("Long", 2.27 * s.Hammer - s.Grip)
	smith:SetAttribute("Spot", root.CFrame:PointToObjectSpace(s.Spot))
	smith:SetAttribute("Number", 40)
	CollectionService:AddTag(smith, "TLK_Folk")
	table.insert(report, "the smith has his hammer")
end

shelf:Destroy()
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print("PlacePeople: " .. #folder:GetChildren() .. " people\n" .. table.concat(report, "\n"))
return table.concat(report, "\n")
