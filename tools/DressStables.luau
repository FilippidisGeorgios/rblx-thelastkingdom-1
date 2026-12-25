--!strict
--[[
	DressStables.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode. Run after DressVault (the bed of straw is its model).
	RUN    from a bundle:  loadstring(bundle.__Tools.DressStables.Source)()      (safe to run again)

	THE STABLES (area 2)   the straw a horse stood on and the hay in its manger were sixteen boxes with sharp corners. Each
	    becomes the bed of straw of tools/blender/make_vault.py (`Litter_Hay`), stretched and turned so that no two stalls look
	    the same; two of the eight mangers were eaten nearly empty. The names stay.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local decorations = (workspace :: any).Gameplay.Battleground.Decorations
local stalls = decorations.Area2.Stables.Stalls :: Instance
local source = decorations.Area4.Catacombs.SafeRoom:FindFirstChild("Litter_Hay", true) :: MeshPart?
assert(source, "DressStables: no Litter_Hay in the safe room; run DressVault first")

local recording = ChangeHistoryService:TryBeginRecording("DressStables")
local rng = Random.new(412)
local mesh = source.MeshSize

-- a copy of the straw that fills `size` (X, Y, Z of the world), its middle at `at`
local function heap(name: string, at: Vector3, size: Vector3, along: boolean, color: Color3)
	local h = source:Clone()
	h.Name = name
	-- the mesh is long on X; `along` turns its length onto Z
	h.Size = if along then Vector3.new(size.Z, size.Y, size.X) else size
	local turn = (if along then math.pi / 2 else 0) + (if rng:NextNumber() < 0.5 then math.pi else 0)
	h.CFrame = CFrame.new(at) * CFrame.Angles(0, turn, 0)
	h.Color = color
	h.Anchored, h.CanCollide, h.CanQuery, h.CanTouch = true, false, false, false
	h.Parent = stalls
end

local beds, mangers = 0, 0
for _, p in stalls:GetChildren() do
	if not (p:IsA("Part") and (p.Name == "Bedding" or p.Name == "MangerHay")) then
		continue
	end
	local floor = p.Position.Y - p.Size.Y / 2
	if p.Name == "Bedding" then
		beds += 1
		-- trodden thinner at the mouth of some stalls: a little shorter, a little to one side
		local deep = p.Size.Z * rng:NextNumber(0.86, 1.04)
		local high = rng:NextNumber(0.42, 0.62)
		local back = p.Position.Z - (p.Size.Z - deep) / 2
		heap("Bedding", Vector3.new(p.Position.X + rng:NextNumber(-0.06, 0.06), floor + high / 2 - 0.05, back), Vector3.new(p.Size.X * 1.16, high, deep * 1.2), true, p.Color) -- loose stalks stand out past the heap itself
	else
		mangers += 1
		local eaten = mangers % 4 == 3
		local high = if eaten then 0.45 else rng:NextNumber(0.85, 1.15)
		local wide = if eaten then p.Size.X * 0.55 else p.Size.X * 1.02
		heap("MangerHay", Vector3.new(p.Position.X + (if eaten then 0.6 else 0), floor + high / 2 + 0.02, p.Position.Z), Vector3.new(wide, high, p.Size.Z * 1.12), false, p.Color)
	end
	p:Destroy()
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return ("[DressStables] %d beds of straw, %d mangers; the mesh is %s"):format(beds, mangers, tostring(mesh))
