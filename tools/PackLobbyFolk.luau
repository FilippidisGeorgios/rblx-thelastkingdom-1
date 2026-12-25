--!strict
--[[
	PackLobbyFolk.luau (2026-12-25)

	WHERE  the gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.PackLobbyFolk.Source)()          builds ServerStorage.LobbyPack and stops
	       loadstring(bundle.__Tools.PackLobbyFolk.Source)()("upload")                 and sends it to the group (permanent)

	WHY. The people, the props and the arms were made here and live in this place's ServerStorage.Assets; the lobby is another
	place. This packs what the lobby borrows into one Model, which tools/LoadLobbyKit.luau takes out again over there.

	THE FOLK are bodies of our own soldiers and villagers with a living face (Domain/LivingBody), made light: a body here is a
	skeleton of blocks with the seen meshes hung on it by chains of welds (up to 390 instances). Every unseen block that is not a
	joint's own part goes, and what is seen is welded straight to the limb it belongs to: a third of the instances.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local AssetService = game:GetService("AssetService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local LivingBody = require((ServerScriptService :: any).Server.Domain.LivingBody)
local assets = (ServerStorage :: any).Assets

local GROUP = 32361153

type Folk = { from: string, face: string, drop: { string }, tool: string? }
local FOLK: { [string]: Folk } = {
	guard = { from = "undead_spearman", face = "man", drop = {}, tool = "Spear_Shaft" },
	watchman = { from = "undead_sentinel", face = "man", drop = {}, tool = "sword_arming" },
	archer = { from = "undead_archer", face = "man", drop = { "Fletching", "ArrowShaft" }, tool = "bow_long" },
	cook = { from = "undead_shambler_scullion", face = "elder", drop = { "Cleaver", "Stain" }, tool = "LadleHandle" },
	merchant = { from = "undead_scribe", face = "elder", drop = { "Quill", "Key" } },
	brother = { from = "undead_brute_heavy", face = "man", drop = { "spade", "Lantern", "RopeCoil", "RightDirt", "LeftDirt" } },
	groom = { from = "undead_shambler", face = "man", drop = { "helm_kettle", "ArrowShaft", "Fletching", "Tear", "Rib", "Spine", "Rag" } },
}
local ALWAYS = { "Blotch", "Vein", "HollowLight", "NeckCord", "Hollow", "Socket" }
local RIG = {
	"HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
}

local function named(name: string, list: { string }): boolean
	for _, word in list do
		if string.sub(name, 1, #word) == word then
			return true
		end
	end
	return false
end

local function lighten(m: Model, drop: { string })
	local rig: { [BasePart]: boolean } = {}
	for _, n in RIG do
		rig[m:FindFirstChild(n) :: BasePart] = true
	end
	-- what is welded to what
	local next: { [BasePart]: { BasePart } } = {}
	local welds: { Instance } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("Weld") then
			local a, b = (d :: any).Part0, (d :: any).Part1
			if a and b then
				next[a] = next[a] or {}
				next[b] = next[b] or {}
				table.insert(next[a], b)
				table.insert(next[b], a)
			end
			table.insert(welds, d)
		end
	end
	local owner: { [BasePart]: BasePart } = {}
	local queue: { BasePart } = {}
	for p in rig do
		owner[p] = p
		table.insert(queue, p)
	end
	local i = 1
	while i <= #queue do
		local p = queue[i]
		i += 1
		for _, q in next[p] or {} do
			if not owner[q] then
				owner[q] = owner[p]
				table.insert(queue, q)
			end
		end
	end
	for _, w in welds do
		w:Destroy()
	end
	for _, d in m:GetDescendants() do
		if d.Parent and (d:IsA("Model") or d:IsA("BasePart")) and not rig[d :: any] and (named(d.Name, drop) or named(d.Name, ALWAYS)) then
			d:Destroy()
		end
	end
	for _, p in m:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.Anchored = p.Name == "HumanoidRootPart"
		if not rig[p] then
			if p.Transparency >= 0.98 or not owner[p] then
				p:Destroy()
			else
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = owner[p], p
				w.Parent = p
			end
		end
	end
	for _, d in m:GetDescendants() do
		if (d:IsA("Model") and #d:GetChildren() == 0) or d:IsA("Script") or (d:IsA("Attachment") and #d:GetChildren() == 0) then
			d:Destroy()
		end
	end
end

local old = ServerStorage:FindFirstChild("LobbyPack")
if old then
	old:Destroy()
end
local pack = Instance.new("Model")
pack.Name = "LobbyPack"
local function shelf(name: string): Model
	local s = Instance.new("Model")
	s.Name = name
	s.Parent = pack
	return s
end

local report = {}
local folk = shelf("Folk")
for name, f in FOLK do
	local m = (assets.Undead:FindFirstChild(f.from) :: Model):Clone()
	m.Name = name
	LivingBody.make(m, f.face)
	local before = #m:GetDescendants()
	lighten(m, f.drop)
	if f.tool then
		m:SetAttribute("Tool", f.tool)
	end
	m:PivotTo(CFrame.new(0, 2.5, 0))
	m.Parent = folk
	table.insert(report, ("%s %d -> %d"):format(name, before, #m:GetDescendants()))
end
local props = shelf("Props")
for _, p in assets.Props:GetChildren() do
	if p.Name ~= "Letter" then
		p:Clone().Parent = props
	end
end
local arms = shelf("Arms")
for _, n in { "Spear", "Shield" } do
	assets.Arms:FindFirstChild(n):Clone().Parent = arms
end
for _, n in { "shield_kite", "helm_kettle", "helm_nasal", "sword_arming", "bow_long", "quiver", "torso_brigandine" } do
	assets.SoldierKit:FindFirstChild(n):Clone().Parent = arms
end
pack.Parent = ServerStorage
print("PackLobbyFolk: " .. table.concat(report, ", ") .. "; in all " .. #pack:GetDescendants())

return function(what: string?): string
	if what ~= "upload" then
		return table.concat(report, "\n")
	end
	local result, id = (AssetService :: any):CreateAssetAsync(pack, Enum.AssetType.Model, {
		Name = "lobby folk and props",
		Description = "People, props and arms the lobby borrows from the castle",
		CreatorId = GROUP,
		CreatorType = Enum.AssetCreatorType.Group,
	})
	pack:Destroy()
	return tostring(result) .. " " .. tostring(id)
end
