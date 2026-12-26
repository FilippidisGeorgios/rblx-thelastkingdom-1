--!strict
--[[
	PackOpening.luau (2026-12-25)

	WHERE  the gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.PackOpening.Source)()            builds ServerStorage.OpeningPack and stops
	       loadstring(bundle.__Tools.PackOpening.Source)()("upload")                   and sends it to the group (permanent)

	WHY. The first time somebody ever joins, the lobby plays the opening scene (docs/systems/Opening.md). Its stage is our own
	castle, which stands in this other place. This takes from it ONLY what the opening's camera can see:

	  Castle   every part a ray from one of the camera's places (EYES) hits, and the big ones behind them that throw a shadow;
	           no stakes, no wreckage: this is the castle forty years ago. Nothing collides, nothing is touched.
	  Land     the ground under it, written out column by column (the client builds it far away from the lobby)
	  Dead     seven of the dead, made light the way tools/PackLobbyFolk makes the people light, and the King twice: as he is
           met in the castle, and as he was before it (king_living: the same garb and crown, a living face)

	tools/LoadOpening.luau takes it out again in the lobby place.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local AssetService = game:GetService("AssetService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local LivingBody = require((ServerScriptService :: any).Server.Domain.LivingBody)

local V = Vector3.new
local GROUP = 32361153

-- where the opening's camera stands, and what it looks at (configs/Opening keeps the same places)
local EYES: { { Vector3 } } = {
	{ V(-96, 5, 330), V(10, 44, 40) },
	{ V(-90, 14, 310), V(8, 52, 20) },
	{ V(-78, 32, 280), V(5, 62, 0) },
	{ V(-60, 40, 262), V(4, 60, 0) },
	{ V(-262, 112, 128), V(-40, 100, 6) },
	{ V(-225, 120, 122), V(-10, 100, 6) },
	{ V(-170, 126, 112), V(20, 100, 6) },
	{ V(-120, 128, 104), V(40, 96, 6) },
	{ V(10, 3.5, 190), V(-2, 16, 90) },
	{ V(9, 4, 178), V(-2, 16, 80) },
	{ V(-12, 5, 176), V(4, 20, 60) },
	{ V(16, 7, 150), V(-30, 24, 40) },
	{ V(-16, 6, 150), V(40, 30, 40) },
}
local LEAVE = { Stake = true, Reed = true, CartBed = true, CartSide = true, Shield = true, Grip = true, Cloth = true, Pole = true, Tuft = true }

local gameplay = (workspace :: any).Gameplay
local ground = gameplay.Battleground
local round = gameplay.Surroundings

--==========================================================================
-- the castle
--==========================================================================
local function seenParts(): { [BasePart]: number }
	local shut: { BasePart } = {}
	local clear: { BasePart } = {}
	for _, p in gameplay:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Transparency >= 0.6 then
				table.insert(clear, p)
			elseif not p.CanQuery and p.Position.Z > -420 then
				table.insert(shut, p)
				p.CanQuery = true
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = clear
	local seen: { [BasePart]: number } = {}
	local t = os.clock()
	for _, eye in EYES do
		local cf = CFrame.lookAt(eye[1], eye[2])
		for a = -50, 50, 0.4 do
			for b = -32, 32, 0.4 do
				local dir = cf:VectorToWorldSpace(V(math.tan(math.rad(a)), math.tan(math.rad(b)), -1)).Unit * 1100
				local hit = workspace:Raycast(eye[1], dir, params)
				if hit and hit.Instance ~= workspace.Terrain then
					local p = hit.Instance :: BasePart
					seen[p] = (seen[p] or 0) + 1
				end
			end
			if os.clock() - t > 0.5 then
				task.wait()
				t = os.clock()
			end
		end
	end
	for _, p in shut do
		p.CanQuery = false
	end
	return seen
end

local pack = Instance.new("Model")
pack.Name = "OpeningPack"
local function shelf(name: string, parent: Instance): Model
	local s = Instance.new("Model")
	s.Name = name
	s.Parent = parent
	return s
end

local castle = shelf("Castle", pack)
local shelves = {
	Shell = shelf("Shell", castle),
	Bridge = shelf("Bridge", castle),
	Moat = shelf("Moat", castle),
	Yard = shelf("Yard", castle),
	Trees = shelf("Trees", castle),
}
local function take(p: BasePart, to: Model)
	local c = p:Clone()
	for _, d in c:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("ProximityPrompt") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	for name in c:GetAttributes() do
		c:SetAttribute(name, nil)
	end
	c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch = true, false, false, false
	c.Parent = to
end

local count = 0
local seen = seenParts()
for _, p in ground.Shell:GetDescendants() do
	-- what is behind but throws a shadow
	if p:IsA("BasePart") and not seen[p] and p.Position.Z > -120 and p.Transparency < 0.5 and math.max(p.Size.X, p.Size.Y, p.Size.Z) > 12 then
		seen[p] = 99
	end
end
for p, hits in seen do
	-- (a "Shaft" is an arrow's on the ground, and a tower's: only the arrows stay behind)
	if LEAVE[p.Name] or (p.Name == "Shaft" and p.Size.Magnitude < 20) then
		continue
	end
	local to: Model? = nil
	if p:IsDescendantOf(ground.Shell) then
		to = if hits >= 2 then shelves.Shell else nil
	elseif p:IsDescendantOf(round.Bridge) then
		to = shelves.Bridge
	elseif p:IsDescendantOf(round.Moat) then
		to = shelves.Moat
	elseif p:IsDescendantOf(round.Forest) then
		to = shelves.Trees
	elseif p:IsDescendantOf(ground) and p.Name ~= "SpawnPad" then
		to = if hits >= 5 then shelves.Yard else nil
	end
	if to then
		take(p, to)
		count += 1
	end
end

--==========================================================================
-- the land
--==========================================================================
--[[
	A TerrainRegion does not reach a client (its insides are not sent), so the ground goes as words: for each column of
	voxels the height of its top in sixteenths of a voxel (9 bits), what it is made of (4 bits) and whether water stands
	over it (1 bit): three letters of six bits. Shared/Opening/Stage reads it back.
]]
local LAND = { -140, -6, -40, 140, 14, 104 } -- in cells of four studs
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
do
	local nx, ny, nz = LAND[4] - LAND[1], LAND[5] - LAND[2], LAND[6] - LAND[3]
	local land = Instance.new("Folder")
	land.Name = "Land"
	local names: { string } = {}
	local index: { [Enum.Material]: number } = {}
	local wettest = -1
	for z = 1, nz do
		local from = V(LAND[1], LAND[2], LAND[3] + z - 1) * 4
		local materials, occupancy = workspace.Terrain:ReadVoxels(Region3.new(from, from + V(nx, ny, 1) * 4), 4)
		local row = table.create(nx)
		for x = 1, nx do
			local height, top, wet = 0, Enum.Material.Ground, 0
			for y = 1, ny do
				local m, o = materials[x][y][1], occupancy[x][y][1]
				if m == Enum.Material.Water then
					wet = 1
					wettest = math.max(wettest, y)
				elseif m ~= Enum.Material.Air and o > 0.02 then
					height, top = (y - 1) + o, m
				end
			end
			if not index[top] then
				table.insert(names, top.Name)
				index[top] = #names - 1
			end
			local code = math.clamp(math.round(height * 16), 0, 511) * 512 + math.min(index[top], 15) * 32 + wet
			local p, q, r = bit32.rshift(code, 12), bit32.band(bit32.rshift(code, 6), 63), bit32.band(code, 63)
			row[x] = string.sub(LETTERS, p + 1, p + 1) .. string.sub(LETTERS, q + 1, q + 1) .. string.sub(LETTERS, r + 1, r + 1)
		end
		local value = Instance.new("StringValue")
		value.Name = tostring(z)
		value.Value = table.concat(row)
		value.Parent = land
		if z % 24 == 0 then
			task.wait()
		end
	end
	land:SetAttribute("Corner", V(LAND[1], LAND[2], LAND[3]))
	land:SetAttribute("Size", V(nx, ny, nz))
	land:SetAttribute("Materials", table.concat(names, ","))
	land:SetAttribute("Water", wettest) -- the topmost voxel with water in it
	land.Parent = pack
end

--==========================================================================
-- the dead, made light
--==========================================================================
local RIG = {
	"HumanoidRootPart", "LowerTorso", "UpperTorso", "Head",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
}
local function lighten(m: Model)
	local rig: { [BasePart]: boolean } = {}
	for _, n in RIG do
		rig[m:FindFirstChild(n) :: BasePart] = true
	end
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
	for _, p in m:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.Anchored = p.Name == "HumanoidRootPart"
		if not rig[p] then
			if (p.Transparency >= 0.98 and not p:FindFirstChildWhichIsA("Light")) or not owner[p] then
				p:Destroy()
			else
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = owner[p], p
				w.Parent = p
			end
		end
	end
	for _, d in m:GetDescendants() do
		if (d:IsA("Model") and #d:GetChildren() == 0) or d:IsA("LuaSourceContainer") or d:IsA("Sound") or (d:IsA("Attachment") and #d:GetChildren() == 0) then
			d:Destroy()
		end
	end
end

local report = {}
local dead = shelf("Dead", pack)
for _, name in { "the_king", "undead_knight", "undead_sentinel", "undead_spearman", "undead_shambler", "undead_burned", "undead_runner", "undead_brute_heavy" } do
	local m = ((ServerStorage :: any).Assets.Undead:FindFirstChild(name) :: Model):Clone()
	local before = #m:GetDescendants()
	lighten(m)
	m:PivotTo(CFrame.new(0, 2.5, 0))
	m.Parent = dead
	table.insert(report, ("%s %d -> %d"):format(name, before, #m:GetDescendants()))
end

do
	local m = ((ServerStorage :: any).Assets.Undead.the_king :: Model):Clone()
	m.Name = "king_living"
	LivingBody.make(m, "elder")
	for _, name in { "ShieldArm", "SwordSet" } do -- he comes down there with empty hands
		local held = m:FindFirstChild(name)
		if held then
			held:Destroy()
		end
	end
	for _, d in m:GetDescendants() do
		for _, word in { "Blotch", "Vein", "Hollow", "NeckCord", "Socket" } do
			if d.Parent and d:IsA("BasePart") and string.sub(d.Name, 1, #word) == word then
				d:Destroy()
			end
		end
	end
	lighten(m)
	m:PivotTo(CFrame.new(0, 2.5, 0))
	m.Parent = dead
	table.insert(report, "king_living " .. #m:GetDescendants())
end

local old = ServerStorage:FindFirstChild("OpeningPack")
if old then
	old:Destroy()
end
pack.Parent = ServerStorage
for name, s in shelves do
	table.insert(report, ("%s %d"):format(name, #s:GetChildren()))
end
print("PackOpening: " .. table.concat(report, ", ") .. "; parts " .. count .. "; in all " .. #pack:GetDescendants())

return function(what: string?): string
	if what ~= "upload" then
		return table.concat(report, "\n") .. "\nin all " .. #pack:GetDescendants()
	end
	local result, id = (AssetService :: any):CreateAssetAsync(pack, Enum.AssetType.Model, {
		Name = "opening scene stage",
		Description = "The castle, its ground and the dead, for the opening scene in the lobby",
		CreatorId = GROUP,
		CreatorType = Enum.AssetCreatorType.Group,
	})
	pack:Destroy()
	return tostring(result) .. " " .. tostring(id)
end
