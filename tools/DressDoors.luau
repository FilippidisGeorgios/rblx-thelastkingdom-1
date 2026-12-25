--!strict
--[[
	DressDoors.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressDoors.Source)()      (safe to run again)
	       after BuildCellar, BuildCatacombs, BuildKeepInterior and ApplyMaterials.

	THE THREE DOORS THAT WANT A KEY   the cellar's (area 3), the iron one under the graveyard (area 4), the marshal's (area 9).
	Their iron was boxes: a block with a black block on it for a lock, a disc for a ring. Now a smith's work
	(tools/blender/make_doors.py, asset doors_v1): hinge straps that end in three leaves, rows of nails, a ring to pull, a lock.

	What the game looks for (Server/World/Trial/Cellar, Catacombs, Exit; Trial/Fixture.unlock):
	  Lock      the lock's cover, a child of the leaf it is on: the prompt stands at it, and it goes with its leaf
	  KeyTurn   beside it: the key, unseen until somebody unlocks (tag TLK_Fixture, `Fixture` = "key"). It is built where it
	            ENDS, turned home; `Hinge` is its axis, -Z out of the door (Client FixtureController, FixtureMotion.key)

	The slabs and planks keep their places and are what a body bumps into. What was iron before is deleted.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")

local DOORS = 115013426675886
local KEYHOLE = -0.015 -- the key's axis above the middle of the lock (make_doors.py: KY + 0.045)

local decorations = (workspace :: any).Gameplay.Battleground.Decorations
local recording = ChangeHistoryService:TryBeginRecording("DressDoors")

local kit: { [string]: { p: MeshPart, own: CFrame } } = {}
do
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(DOORS)
	end)
	local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(DOORS)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild("Doors" .. name, true) :: BasePart).Position
	end
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for _, name in { "Lock_Iron", "Lock_Dark", "Pull_Iron", "Strap_A", "Strap_B", "Studs_Iron", "Key_Iron" } do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		assert(d, "DressDoors: the asset has no " .. name)
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant = Enum.Material.Metal, "TLK_OldIron"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		kit[name] = { p = p, own = frame:ToObjectSpace(d.CFrame) }
	end
	raw:Destroy()
end
kit.Lock_Dark.p.Material, kit.Lock_Dark.p.MaterialVariant, kit.Lock_Dark.p.Color = Enum.Material.SmoothPlastic, "", Color3.fromRGB(6, 5, 5)

-- `along` stretches it along its own X
local function put(name: string, at: CFrame, parent: Instance, color: Color3?, along: number?): MeshPart
	local k = kit[name]
	local p = k.p:Clone()
	local s = along or 1
	-- the mesh lies along its frame's axes, so a stretch along X is a stretch of the part's own side that looks that way
	local side = k.own:VectorToObjectSpace(Vector3.xAxis)
	local grow = Vector3.one + Vector3.new(math.abs(side.X), math.abs(side.Y), math.abs(side.Z)) * (s - 1)
	p.Size = p.Size * grow
	p.CFrame = at * CFrame.new(k.own.X * s, k.own.Y, k.own.Z) * k.own.Rotation
	if color then
		p.Color = color
	end
	p.Parent = parent
	return p
end

-- A frame on the face of a door: X the way asked for, -Z out of the door.
local function on(at: Vector3, x: Vector3, out: Vector3): CFrame
	return CFrame.fromMatrix(at, x, (-out):Cross(x), -out)
end

local function lockOn(leaf: Instance, at: Vector3, out: Vector3, iron: Color3)
	local frame = on(at, Vector3.yAxis:Cross(-out), out)
	local lock = put("Lock_Iron", frame, leaf, iron)
	lock.Name = "Lock"
	put("Lock_Dark", frame, leaf)
	local axis = frame * CFrame.new(0, KEYHOLE, 0)
	local key = Instance.new("Model")
	key.Name = "KeyTurn"
	local home = axis * CFrame.Angles(0, 0, math.pi) * CFrame.new(0, -KEYHOLE, 0)
	-- old brass, so that it can be told from the lock in a dark hall
	local blade = put("Key_Iron", home, key, Color3.fromRGB(152, 126, 82))
	blade.MaterialVariant = ""
	blade.Transparency = 1
	key:SetAttribute("Fixture", "key")
	key:SetAttribute("Hinge", axis)
	key:SetAttribute("Full", 180)
	CollectionService:AddTag(key, "TLK_Fixture")
	key.Parent = leaf
	-- each comes to a player whole: a key whose tag came before its mesh was never drawn (seen at the iron door, 2026-12-25)
	key.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	if leaf:IsA("Model") then
		leaf.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
end

local function clear(from: Instance, names: { [string]: boolean }): number
	local n = 0
	for _, d in from:GetDescendants() do
		if names[d.Name] and d.Parent then
			d:Destroy()
			n += 1
		end
	end
	return n
end
local OURS = { Lock = true, KeyTurn = true, Lock_Dark = true, Pull_Iron = true, Strap_A = true, Strap_B = true, Studs_Iron = true }

--==========================================================================
-- THE MARSHAL'S (area 9): one leaf of six planks, hinged at its north end, seen from the hall (+X)
--==========================================================================
do
	local door = decorations.Area9.Keep.Interior.RoofDoor
	local leaf = door.Leaf :: Model
	leaf.PrimaryPart = nil
	clear(leaf, OURS)
	clear(leaf, { Strap = true, HingeEye = true, Keyhole = true, Ring = true })
	local iron = Color3.fromRGB(98, 93, 88)
	local out = Vector3.xAxis
	local rng = Random.new(9)
	local face, first, last, low, high = -math.huge, math.huge, -math.huge, math.huge, -math.huge
	local planks = leaf:GetChildren()
	table.sort(planks, function(a, b)
		return a.Name == "Plank" and b.Name == "Plank" and (a :: any).Position.Z < (b :: any).Position.Z or a.Name < b.Name
	end)
	local n = 0
	for _, p in planks do
		if p.Name == "Plank" and p:IsA("BasePart") then
			face = math.max(face, p.Position.X + p.Size.X / 2)
			first, last = math.min(first, p.Position.Z - p.Size.Z / 2), math.max(last, p.Position.Z + p.Size.Z / 2)
			low, high = p.Position.Y - p.Size.Y / 2, p.Position.Y + p.Size.Y / 2
			p.Material, p.MaterialVariant = Enum.Material.Wood, "TLK_OakBeam"
			-- each board another way up or round, so that their knots do not stand in rows; hardly any daylight between them
			n += 1
			p.CFrame = CFrame.new(p.Position) * CFrame.Angles(if n % 2 == 0 then math.pi else 0, if n % 3 == 0 then math.pi else 0, 0)
			p.Size = Vector3.new(p.Size.X, p.Size.Y, 0.652)
			local k = rng:NextNumber(0.88, 1.06)
			p.Color = Color3.fromRGB(math.round(106 * k), math.round(82 * k), math.round(58 * k))
		end
	end
	local mid = (low + high) / 2
	for _, y in { mid + 2.35, mid - 2.35 } do
		put("Strap_A", on(Vector3.new(face, y, first + 0.12), Vector3.zAxis, out), leaf, iron)
	end
	local plank = (last - first) / 6
	for _, y in { mid + 1.3, mid - 1.15 } do
		put("Studs_Iron", on(Vector3.new(face, y, first + plank * 2.5), Vector3.zAxis, out), leaf, iron, plank / 0.7)
	end
	put("Pull_Iron", on(Vector3.new(face, mid + 0.25, last - 2.0), Vector3.zAxis, out), leaf, iron)
	lockOn(leaf, Vector3.new(face, mid - 0.15, last - 0.78), out, iron)
	leaf.PrimaryPart = leaf:FindFirstChild("Lock") :: BasePart
end

--==========================================================================
-- THE CELLAR'S (area 3): two leaves at the foot of the stair, seen from +Z
--==========================================================================
do
	local door = decorations.Area3.Cellar.Door
	clear(door, OURS)
	clear(door, { Strap = true, Ring = true })
	local iron = Color3.fromRGB(92, 87, 82)
	local out = Vector3.zAxis
	for _, name in { "LeafW", "LeafE" } do
		local leaf = door[name]
		local planks = leaf.Planks :: BasePart
		local side = if name == "LeafW" then 1 else -1 -- the way from its hinge to the middle of the door
		local c, face = planks.Position, planks.Position.Z + planks.Size.Z / 2
		for _, y in { 2.45, -2.45 } do
			put("Strap_B", on(Vector3.new(c.X - side * (planks.Size.X / 2 - 0.12), c.Y + y, face), Vector3.xAxis * side, out), leaf, iron)
		end
		for _, y in { 1.25, -1.3 } do
			put("Studs_Iron", on(Vector3.new(c.X, c.Y + y, face), -Vector3.xAxis, out), leaf, iron, 0.72)
		end
		if name == "LeafW" then
			put("Pull_Iron", on(Vector3.new(c.X + 0.7, c.Y + 0.2, face), -Vector3.xAxis, out), leaf, iron)
		else
			lockOn(leaf, Vector3.new(c.X - planks.Size.X / 2 + 0.67, c.Y - 0.2, face), out, iron)
		end
	end
end

--==========================================================================
-- THE IRON ONE (area 4): two slabs, seen from +X
--==========================================================================
do
	local door = decorations.Area4.Catacombs.Marks.IronDoor
	clear(door, OURS)
	clear(door, { Band = true, Rivet = true, Plate = true, Hole = true })
	local iron = Color3.fromRGB(122, 115, 108)
	local out = Vector3.xAxis
	for _, name in { "LeafW", "LeafE" } do
		local leaf = door[name]
		local slab = leaf.Slab :: BasePart
		local hinge = (leaf :: Model).WorldPivot.Position
		local c, face, half = slab.Position, slab.Position.X + slab.Size.X / 2, slab.Size.Z / 2
		local side = if hinge.Z > c.Z then -1 else 1 -- the way from its hinge to the middle of the door
		local from = c.Z - side * (half - 0.12)
		for _, y in { 2.7, -2.7 } do
			put("Strap_A", on(Vector3.new(face, c.Y + y, from), Vector3.zAxis * side, out), leaf, iron, 0.94)
		end
		for _, y in { 1.35, -1.45 } do
			put("Studs_Iron", on(Vector3.new(face, c.Y + y, c.Z), Vector3.zAxis, out), leaf, iron, 1)
		end
		if name == "LeafW" then
			put("Strap_B", on(Vector3.new(face, c.Y, from), Vector3.zAxis * side, out), leaf, iron)
			put("Pull_Iron", on(Vector3.new(face, c.Y + 0.3, c.Z + side * (half - 0.62)), Vector3.zAxis, out), leaf, iron)
		else
			lockOn(leaf, Vector3.new(face, c.Y - 0.1, c.Z + side * (half - 0.70)), out, iron)
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return "DressDoors: three doors"
