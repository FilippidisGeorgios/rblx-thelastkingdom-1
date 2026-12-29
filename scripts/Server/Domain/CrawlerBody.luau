--!strict
--[[
	CrawlerBody
	Turns one of the dead's standing bodies (ServerStorage.Assets.Undead) into a CRAWLER, made at spawn from the body it
	is given (no new model to build: it wears whichever guard or scullion it is made from).

	THE SECOND CRAWLER (2026-11-14, the developer): "more upright: from the waist down on the floor, and from the waist up
	to the head a slope that looks up at the player. Cut off the right arm. Leave the left arm, a little shorter, raised
	and reaching toward the player; it crawls one pull at a time, at a fair pace, never faster than a player. And take the
	pole (the ladle) out of its hand." So:

	  1. THE RIGHT ARM IS GONE below the middle of the upper arm: the forearm, the hand and whatever the hand held (the
	     scullion's ladle) are taken off, the upper arm is cut short, and the stump is BOUND in old linen: a cap of cloth,
	     two turns of the strip round the arm, its loose end hanging. NO WOUND IS SEEN, no bone, no blood (2026-12-30, the
	     developer: "never again realistic blood").
	  2. THE LEFT ARM IS SHORTER (the forearm, by LEFT_ARM) and, at rest, held up and forward, reaching for you.
	  3. THE LEGS STAY and lie along the ground behind it, limp: the hips flat on the floor, the knees a little bent, the
	     feet turned over. (The first crawler, 0.39 to 0.47, had no legs.)
	  4. THE BODY RISES FROM THE WAIST: the hips lie flat (LOW_PITCH), the chest comes up (WAIST) and the head is lifted
	     to look up at a standing player (NECK).
	  5. THE WELDS ARE MADE FIXED: the bodies hold cloth, belts and heads on with WeldConstraints, which take whatever
	     offset their parts have when the body enters the world, after the joints have laid it down ("one crawls and the
	     other stands", 2026-11-03). Each becomes a Weld that carries the standing offset with it.
	  6. NOTHING STICKS UP OFF IT: a helmet, the arrows in a guard's back and a cleaver in a belt are taken off.
	  7. IT LIES ON THE FLOOR: the whole body is lowered on the Root joint until its lowest point touches the ground
	     under the root. The anchored HumanoidRootPart stays where the AI puts it (hits are measured to the root).

	A BODY OF ONE SKIN (2026-12-26, tools/zombie/OneBody): the arm is cut at the ELBOW, where one of its fifteen pieces ends,
	so nothing has to be squeezed; the end is closed by the same linen, small and close to the arm (the developer: "the dead
	must not have many lumps on them"). Its left arm is as short as a man's already. How big
	its limbs really are is what the body says itself (Bulk).

	The pitch is put on the Root joint's C1 (after an animation's own shift), so a clip that shifts the hips still moves
	them along the ground. It crawls with its own clip (Shared/Anim/ZombieAnims `crawl`): one long reach and pull of the
	left arm, the stump shoving, the body lurching forward on each pull.

	Place: used by the Forgotten Lands (EnemyService); lives in Domain, which both places carry, so its spec runs in both.
	Phase: Enemy AI / Presentation.

	Location: ServerScriptService.Server.Domain.CrawlerBody
]]

local CrawlerBody = {}

-- The pose, in degrees and studs.
CrawlerBody.PITCH = 84 -- the hips are laid forward this far (90 would be flat on the belly)
CrawlerBody.WAIST = 68 -- and the chest comes back up this far from them (the standing bodies are already hunched ~18)
CrawlerBody.NECK = 50 -- the head is lifted to look up at a standing player
CrawlerBody.LEFT_ARM = 0.82 -- the left forearm's length, of what it was
CrawlerBody.STUMP = 0.52 -- what is left of the right upper arm, of its length
CrawlerBody.VERSION = 2 -- which clips move it (Client/ZombieAnimController): only a new POSE is a new version

local ROOT_Y = 2.5 -- the root's centre above the ground (EnemyService stands a body half its 5-stud rig height up)
local FLOOR_GAP = 0.03 -- the lowest point of the body rests this far above the floor
-- where the left hand is held at rest, in the root's frame (the body faces -Z): up, ahead and a little to its left
-- (root at ROOT_Y: the hand about 2.8 off the floor, 2.3 ahead, out to its left so the face shows past the arm)
local REACH_AT = Vector3.new(-1.4, 0.3, -2.3)

-- the linen a stump is bound in: years in the ground, grey and brown
local LINEN = Color3.fromRGB(118, 108, 90)
local LINEN_DARK = Color3.fromRGB(88, 79, 65)

local TRUNK: { [string]: boolean } = { HumanoidRootPart = true, LowerTorso = true, UpperTorso = true }
local LEG_ROOTS = { "LeftUpperLeg", "RightUpperLeg" }
local HEADGEAR = { "^helm", "^coif", "^hat", "^hood" }
-- cloth that hangs from the front of the body would lie under it, through the floor: it goes
local UNDER = { "^Apron%d", "^SkF", "^TabF", "^TabardFront", "^Pouch", "^Stain", "^BodySkirt$", "^BodyTail$", "^BodyTabardFront$" }
local STICKING_UP: { [string]: boolean } = {
	ArrowShaft = true,
	Fletching0 = true,
	Fletching1 = true,
	CleaverBlade = true,
	CleaverGrip = true,
	LadleHandle = true,
	LadleBowl = true,
}

-- The Motor6D called `name` (a body also has PARTS with these names: "Neck"), or nil.
local function joint(model: Model, name: string): Motor6D?
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Name == name then
			return d
		end
	end
	return nil
end

-- Every part joined (any joint or weld kind) to another, as a neighbour list.
local function neighbours(model: Model): { [Instance]: { Instance } }
	local n: { [Instance]: { Instance } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			local a, b = (d :: any).Part0, (d :: any).Part1
			if a and b then
				n[a] = n[a] or {}
				n[b] = n[b] or {}
				table.insert(n[a], b)
				table.insert(n[b], a)
			end
		end
	end
	return n
end

-- Every part reached from the `from` parts without passing through a part in `stop`.
local function branch(model: Model, from: { string }, stop: { [string]: boolean }): { Instance }
	local n = neighbours(model)
	local found: { [Instance]: boolean } = {}
	local queue: { Instance } = {}
	for _, name in from do
		local p = model:FindFirstChild(name)
		if p then
			found[p] = true
			table.insert(queue, p)
		end
	end
	while #queue > 0 do
		local current = table.remove(queue) :: Instance
		for _, nxt in n[current] or {} do
			if not found[nxt] and not (nxt:IsA("BasePart") and stop[nxt.Name]) then
				found[nxt] = true
				table.insert(queue, nxt)
			end
		end
	end
	local list: { Instance } = {}
	for part in found do
		table.insert(list, part)
	end
	return list
end

--[[
	Every part joined, directly or through other parts, to a leg without passing through the trunk. A joint is any
	Motor6D, Weld, ManualWeld or WeldConstraint: the bodies use all of them.
]]
function CrawlerBody.legParts(model: Model): { Instance }
	return branch(model, LEG_ROOTS, TRUNK)
end

-- The right forearm and everything that hangs from it (the hand, the fingers, what the hand holds).
function CrawlerBody.forearmParts(model: Model): { Instance }
	return branch(model, { "RightLowerArm" }, { RightUpperArm = true, UpperTorso = true })
end

-- Every WeldConstraint becomes a Weld holding the offset its parts have NOW (the master's standing pose).
local function fixWelds(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") then
			local a, b = d.Part0, d.Part1
			if a and b then
				local w = Instance.new("Weld")
				w.Name = d.Name
				w.Part0 = a
				w.Part1 = b
				w.C0 = a.CFrame:ToObjectSpace(b.CFrame)
				w.Parent = d.Parent
			end
			d:Destroy()
		end
	end
end

type Placed = { at: { [BasePart]: CFrame }, owner: { [BasePart]: BasePart }, via: { [BasePart]: BasePart }, order: { BasePart } }

--[[
	Where every part will be once the root stands at `base`, worked out through the joints (the body is not in the
	world yet, so no part has moved).
]]
local function place(model: Model, root: BasePart, base: CFrame): Placed
	local links: { [BasePart]: { { other: BasePart, j: any, forward: boolean } } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") then
			local a, b = d.Part0, d.Part1
			if a and b then
				links[a] = links[a] or {}
				links[b] = links[b] or {}
				table.insert(links[a], { other = b, j = d, forward = true })
				table.insert(links[b], { other = a, j = d, forward = false })
			end
		end
	end
	local placed: Placed = { at = { [root] = base }, owner = { [root] = root }, via = {}, order = { root } }
	local i = 1
	while i <= #placed.order do
		local p = placed.order[i]
		i += 1
		for _, l in links[p] or {} do
			local q = l.other
			if not placed.at[q] then
				local j = l.j
				placed.at[q] = if l.forward then placed.at[p] * j.C0 * j.C1:Inverse() else placed.at[p] * j.C1 * j.C0:Inverse()
				placed.owner[q] = if j:IsA("Motor6D") then q else placed.owner[p]
				placed.via[q] = p
				table.insert(placed.order, q)
			end
		end
	end
	return placed
end

-- How big a part really is, and where that box sits in it (a body of one skin says so: its parts' boxes overlap).
local function bulkOf(part: BasePart): (CFrame, Vector3)
	local size, frame = part:GetAttribute("Bulk"), part:GetAttribute("BulkFrame")
	if typeof(size) == "Vector3" and typeof(frame) == "CFrame" then
		return frame, size
	end
	return CFrame.new(), part.Size
end

-- The lowest point of the parts one can see, once the root stands at `base`.
local function lowest(model: Model, root: BasePart, base: CFrame): number
	local placed = place(model, root, base)
	local low = math.huge
	for part, cf in placed.at do
		local owner = placed.owner[part]
		local arm = owner and (owner.Name == "LeftUpperArm" or owner.Name == "LeftLowerArm" or owner.Name == "LeftHand")
		if part ~= root and part.Transparency < 0.95 and not arm then
			local frame, s = bulkOf(part)
			cf = cf * frame
			local ext = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
			low = math.min(low, cf.Position.Y - ext)
		end
	end
	return low
end

local function newPart(model: Model, name: string, shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function weldAt(to: BasePart, part: BasePart, offset: CFrame)
	part.CFrame = to.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = to
	w.Part1 = part
	w.C0 = offset
	w.Parent = part
end

--[[
	A limb part (a cylinder along its X, the joint to its parent near the +X end) made `scale` times as long, keeping
	its +X end where it was: the joint to the parent stays put, the joint to its child comes in, and what is welded to it
	is slid in proportion. `childJoint` is the Motor6D whose C0 sits in this part (its child), if any.
]]
local function shorten(model: Model, part: BasePart, scale: number, childJoint: Motor6D?)
	local old = part.Size.X
	local new = old * scale
	local delta = (old - new) / 2 -- the centre moves toward +X by this, in the part's own frame
	part.Size = Vector3.new(new, part.Size.Y, part.Size.Z)
	-- the modelled sleeve or forearm over it (tools/zombie/Body: BodyOf), as much shorter
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("BodyOf") == part.Name then
			d.Size = Vector3.new(d.Size.X * scale, d.Size.Y, d.Size.Z)
		end
	end
	-- the part's own joint to its parent (C1 is in this part)
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 == part then
			d.C1 = CFrame.new(-delta, 0, 0) * d.C1
		end
	end
	if childJoint then
		local c0 = childJoint.C0
		-- from the old +X end to the joint, scaled, measured from the new end
		local fromEnd = old / 2 - c0.Position.X
		local x = new / 2 - fromEnd * scale
		childJoint.C0 = CFrame.new(x, c0.Position.Y, c0.Position.Z) * c0.Rotation
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") and d.Part0 == part then
			local p = d.C0.Position
			d.C0 = CFrame.new(new / 2 - (old / 2 - p.X) * scale, p.Y, p.Z) * d.C0.Rotation
		elseif d:IsA("Weld") and d.Part1 == part then
			local p = d.C1.Position
			d.C1 = CFrame.new(new / 2 - (old / 2 - p.X) * scale, p.Y, p.Z) * d.C1.Rotation
		end
	end
end

--[[
	The end of the stump, bound in old linen: a cap of cloth drawn over it, two turns of the same strip round the arm (not
	quite level: a hand did it, not a wheel), and the strip's loose end. `out`: a frame at the end of the arm (in the arm's
	own space) whose X goes away from the shoulder. `r`: half the arm's thickness there.
]]
local function bind(model: Model, arm: BasePart, out: CFrame, r: number)
	local cap = newPart(model, "StumpCloth", Enum.PartType.Ball, Vector3.one * r * 2.08, LINEN, Enum.Material.Fabric)
	weldAt(arm, cap, out * CFrame.new(-r * 0.62, 0, 0))
	for i = 0, 1 do
		local turn = newPart(model, "StumpCloth", Enum.PartType.Cylinder, Vector3.new(r * 0.52, r * 2.2, r * 2.2), if i == 0 then LINEN_DARK else LINEN, Enum.Material.Fabric)
		weldAt(arm, turn, out * CFrame.new(-r * (0.72 + 0.46 * i), 0, 0) * CFrame.Angles(0, math.rad(9 - 16 * i), math.rad(7 - 15 * i)))
	end
	local tail = newPart(model, "StumpCloth", Enum.PartType.Block, Vector3.new(r * 1.5, r * 0.07, r * 0.46), LINEN_DARK, Enum.Material.Fabric)
	weldAt(arm, tail, out * CFrame.new(r * 0.1, -r * 1.02, r * 0.3) * CFrame.Angles(math.rad(8), math.rad(12), math.rad(-16)))
end

-- An old body: its arm is a cylinder along X, cut at its -X end.
local function bindArm(model: Model, arm: BasePart)
	bind(model, arm, CFrame.new(-arm.Size.X / 2, 0, 0) * CFrame.Angles(0, math.pi, 0), math.min(arm.Size.Y, arm.Size.Z) / 2)
end

-- A body of one skin: its arm ends at the elbow (`at`, in the arm's own space).
local function bindAtElbow(model: Model, arm: BasePart, at: Vector3)
	local frame, bulk = bulkOf(arm)
	local down = -frame.YVector -- along the arm, away from the shoulder
	bind(model, arm, CFrame.fromMatrix(at, down, frame.ZVector:Cross(down).Unit), bulk.X / 2)
end

-- Turns the left shoulder (two ways) until the hand is as near as it can come to REACH_AT (the root's frame).
local function holdUp(model: Model, root: BasePart, base: CFrame)
	local shoulder = joint(model, "LeftShoulder")
	local hand = model:FindFirstChild("LeftHand")
	if not (shoulder and hand and hand:IsA("BasePart")) then
		return
	end
	local elbow = joint(model, "LeftElbow")
	local wrist = joint(model, "LeftWrist")
	local chest = place(model, root, base).at[shoulder.Part0 :: BasePart]
	if not (chest and elbow and wrist) then
		return
	end
	local c0 = shoulder.C0
	local e0 = elbow.C0
	local target = base * REACH_AT
	local local_ = (chest * c0):PointToObjectSpace(target) -- the target, from the shoulder joint
	local best, bestMiss, bestElbow = c0, math.huge, e0
	-- for each bend of the elbow, the shoulder is turned to point the hand straight at the target; the bend that
	-- leaves the hand nearest it (a natural bend preferred when two are as good) is kept
	for bend = -40, 110, 4 do
		local e = e0 * CFrame.Angles(math.rad(bend), 0, 0)
		local below = shoulder.C1:Inverse() * e * elbow.C1:Inverse() * wrist.C0 * wrist.C1:Inverse()
		local v0 = below.Position
		if v0.Magnitude > 1e-3 and local_.Magnitude > 1e-3 then
			local a, b = v0.Unit, local_.Unit
			local axis = a:Cross(b)
			local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
			local q = if axis.Magnitude > 1e-5 then CFrame.fromAxisAngle(axis.Unit, angle) else CFrame.new()
			local turned = c0 * q
			local miss = ((chest * turned * below).Position - target).Magnitude + math.abs(bend - 22) * 0.002
			if miss < bestMiss then
				best, bestMiss, bestElbow = turned, miss, e
			end
		end
	end
	shoulder.C0 = best
	elbow.C0 = bestElbow
	model:SetAttribute("CrawlerReachMiss", math.floor(bestMiss * 100) / 100)
end

-- Turns each hip and each knee (about X) until the knee and the ankle rest on the floor, as thick as the leg is there.
local function layLegs(model: Model, root: BasePart, base: CFrame)
	local FLOOR = base.Position.Y - ROOT_Y + FLOOR_GAP
	for _, side in { "Left", "Right" } do
		for _, step in { { side .. "Hip", side .. "UpperLeg", side .. "Knee" }, { side .. "Knee", side .. "LowerLeg", side .. "Ankle" } } do
			local turning, nextJoint = joint(model, step[1]), joint(model, step[3])
			local limb = model:FindFirstChild(step[2])
			if turning and nextJoint and limb and limb:IsA("BasePart") then
				local _, bulk = bulkOf(limb)
				local want = FLOOR + math.min(bulk.X, bulk.Z) * 0.42
				local before = turning.C0
				local best, bestMiss = before, math.huge
				for turn = -50, 50, 2 do
					turning.C0 = before * CFrame.Angles(math.rad(turn), 0, 0)
					local at = place(model, root, base).at[limb]
					local miss = if at then math.abs((at * nextJoint.C0).Position.Y - want) + math.abs(turn) * 0.001 else math.huge
					if miss < bestMiss then
						best, bestMiss = turning.C0, miss
					end
				end
				turning.C0 = best
			end
		end
	end
end

-- Makes `model` a crawler. Returns how many parts were taken away (0 if it has no Root joint: nothing is changed).
function CrawlerBody.make(model: Model): number
	local root = joint(model, "Root")
	local rootPart = model:FindFirstChild("HumanoidRootPart")
	if not (root and rootPart and rootPart:IsA("BasePart")) then
		return 0
	end
	local removed = 0

	-- 6. what would stick up, and the head's gear
	for _, child in model:GetChildren() do
		if child:IsA("Model") then
			for _, pattern in HEADGEAR do
				if string.match(child.Name, pattern) then
					child:Destroy()
					removed += 1
					break
				end
			end
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local gone = STICKING_UP[d.Name] == true
			for _, pattern in UNDER do
				if string.match(d.Name, pattern) then
					gone = true
					break
				end
			end
			if gone then
				d:Destroy()
				removed += 1
			end
		end
	end

	-- 1. the right forearm and all that hangs from it
	local oneSkin = model:GetAttribute("OneBody") ~= nil
	local rightElbow = joint(model, "RightElbow")
	local elbowAt = if rightElbow then rightElbow.C0.Position else Vector3.zero
	for _, part in CrawlerBody.forearmParts(model) do
		part:Destroy()
		removed += 1
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and (d.Part0 == nil or d.Part1 == nil) then
			d:Destroy()
		end
	end

	-- 5. fixed welds (before anything below moves)
	fixWelds(model)

	-- 1. the stump: what is welded beyond the cut goes, the arm is cut short, its end is bound
	local stump = model:FindFirstChild("RightUpperArm")
	if stump and stump:IsA("BasePart") and oneSkin then
		bindAtElbow(model, stump, elbowAt)
	elseif stump and stump:IsA("BasePart") then
		local cutX = stump.Size.X / 2 - stump.Size.X * CrawlerBody.STUMP
		for _, d in model:GetDescendants() do
			if d:IsA("Weld") and (d.Part0 == stump or d.Part1 == stump) then
				local other = if d.Part0 == stump then d.Part1 else d.Part0
				local rel = if d.Part0 == stump then d.C0 * d.C1:Inverse() else (d.C0 * d.C1:Inverse()):Inverse()
				if other and rel.Position.X < cutX + 0.05 then
					other:Destroy()
					removed += 1
				end
			end
		end
		shorten(model, stump, CrawlerBody.STUMP, nil)
		bindArm(model, stump)
	end

	-- 2. the left forearm, shorter
	local leftFore = model:FindFirstChild("LeftLowerArm")
	if leftFore and leftFore:IsA("BasePart") and not oneSkin then
		shorten(model, leftFore, CrawlerBody.LEFT_ARM, joint(model, "LeftWrist"))
	end

	-- 4. the hips flat, the chest up, the head lifted
	root.C1 = root.C1 * CFrame.Angles(math.rad(CrawlerBody.PITCH), 0, 0)
	local waist = joint(model, "Waist")
	if waist then
		waist.C0 = waist.C0 * CFrame.Angles(math.rad(CrawlerBody.WAIST), 0, 0)
	end
	local neck = joint(model, "Neck")
	if neck then
		neck.C0 = neck.C0 * CFrame.Angles(math.rad(CrawlerBody.NECK), 0, 0)
	end

	-- 3. the legs: lying behind, a little apart, the knees giving, the feet turned over
	for _, side in { "Left", "Right" } do
		local s = if side == "Left" then -1 else 1
		local hip = joint(model, side .. "Hip")
		if hip then
			hip.C0 = hip.C0 * CFrame.Angles(math.rad(-4), 0, math.rad(s * 7))
		end
		local knee = joint(model, side .. "Knee")
		if knee then
			knee.C0 = knee.C0 * CFrame.Angles(math.rad(if side == "Left" then -14 else -6), 0, 0)
		end
		local ankle = joint(model, side .. "Ankle")
		if ankle then
			ankle.C0 = ankle.C0 * CFrame.Angles(math.rad(62), math.rad(s * 18), 0)
		end
	end

	-- nothing may be left hanging from a part that was taken away (an unanchored part with no weld falls in the game)
	local reached: { [Instance]: boolean } = {}
	for _, p in branch(model, { "HumanoidRootPart" }, {}) do
		reached[p] = true
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not reached[d] then
			d:Destroy()
			removed += 1
		end
	end

	-- 7. down onto the floor (the left arm still hangs: it is lifted after, above everything)
	local base = CFrame.new(0, ROOT_Y, 0) * rootPart.CFrame.Rotation
	local low = lowest(model, rootPart, base)
	if low < math.huge then
		root.C0 = CFrame.new(0, -(low - FLOOR_GAP), 0) * root.C0
	end

	-- 3. and the legs of a body of one skin are laid right down on it (its thighs and shins are what the maker drew: how
	-- the old body stood says too little about where they end up)
	if oneSkin then
		layLegs(model, rootPart, base)
	end

	-- 2. the left hand up, reaching
	holdUp(model, rootPart, base)

	model:SetAttribute("Crawler", true)
	model:SetAttribute("CrawlerVersion", CrawlerBody.VERSION)
	return removed
end

return CrawlerBody
