--[[
	OneBody (2026-12-26): makes one of our dead out of a character that Roblox Studio's own avatar maker drew.

	WHY. The bodies of 0.38 to 0.56 are built from forty to a hundred separate stiff pieces: ball shoulders, tube arms,
	fingers of another material. `generate_avatar` (npc, r15Plus) gives ONE person: fifteen pieces of one skin that bends at
	the joints, a painted face, and hands with real fingers (thirty bones in the two hands). The developer saw both side by
	side on 2026-12-26 and chose the new way.

	WHAT THIS DOES. The maker's character has its own joints (AnimationConstraints), its own size and a rest pose with the
	arms held away from the body. Everything that moves our dead (ZombieMotion, ZombieAnims, ArmIK, the falls) is written
	against OUR joints: a Motor6D per limb whose C0 is a frame that looks forward, whose C1 carries the way that body
	stands (the stoop, the arms held out). So a body of the old library lends its CARRIAGE, joint by joint, and the new
	one is hung on it:

	    OneBody.make(avatar, { name = "undead_shambler", carriage = <old master>, scale = 0.93, ... }) -> Model

	For each joint: where it sits comes from the new body (its attachments, seen from the PART they belong to: the neck and
	the shoulders hang under bones); how it is turned comes from the old one. Between the two is only how a limb runs
	inside its own part: the old arms ran along X, the new ones slant away from the body in the pose they were drawn in.
	`drawn` straightens that, and turns a hand so that its palm faces where the old palm did; half of that turn is given
	to the forearm, as in a living arm.

	WHAT A NEW BODY SAYS ABOUT ITSELF (attributes on its parts, read by Shared/Anim/ZombieMotion):
	    Bulk        how big the limb really is (its part's box also covers the skin it shares with the next one)
	    BulkFrame   and where, in the part's own space, turned along the limb

	A tool, not game code: runs in Edit mode, on the characters in ServerStorage.Assets.ZombieCandidates.
]]

local AssetService = game:GetService("AssetService")
local Grip = require(script.Parent.Grip)

local OneBody = {}

local QUARTER = CFrame.Angles(0, 0, math.rad(90)) -- how a limb of the old library sits in its part (tools/BuildUndead)
local ORDER = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
}
local PARENT = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	RightUpperArm = "UpperTorso",
	RightLowerArm = "RightUpperArm",
	RightHand = "RightLowerArm",
	LeftUpperArm = "UpperTorso",
	LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm",
	RightUpperLeg = "LowerTorso",
	RightLowerLeg = "RightUpperLeg",
	RightFoot = "RightLowerLeg",
	LeftUpperLeg = "LowerTorso",
	LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg",
}
local JOINT = {
	LowerTorso = "Root",
	UpperTorso = "Waist",
	Head = "Neck",
	RightUpperArm = "RightShoulder",
	RightLowerArm = "RightElbow",
	RightHand = "RightWrist",
	LeftUpperArm = "LeftShoulder",
	LeftLowerArm = "LeftElbow",
	LeftHand = "LeftWrist",
	RightUpperLeg = "RightHip",
	RightLowerLeg = "RightKnee",
	RightFoot = "RightAnkle",
	LeftUpperLeg = "LeftHip",
	LeftLowerLeg = "LeftKnee",
	LeftFoot = "LeftAnkle",
}
local LIMB_END = {
	RightUpperArm = "RightLowerArm",
	RightLowerArm = "RightHand",
	LeftUpperArm = "LeftLowerArm",
	LeftLowerArm = "LeftHand",
	RightUpperLeg = "RightLowerLeg",
	RightLowerLeg = "RightFoot",
	LeftUpperLeg = "LeftLowerLeg",
	LeftLowerLeg = "LeftFoot",
}
OneBody.ORDER, OneBody.PARENT, OneBody.JOINT = ORDER, PARENT, JOINT

local DOWN = Vector3.new(0, -1, 0)

local function between(a: Vector3, b: Vector3): CFrame
	local ua, ub = a.Unit, b.Unit
	local axis = ua:Cross(ub)
	if axis.Magnitude < 1e-6 then
		return CFrame.new()
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(ua:Dot(ub), -1, 1)))
end

-- The old body: where each part stands at rest (the root's space) and the frame each joint turns in.
local function carriageOf(master: Model): ({ [string]: CFrame }, { [string]: CFrame })
	local at: { [string]: CFrame } = { HumanoidRootPart = CFrame.new() }
	local frame: { [string]: CFrame } = {}
	for _, name in ORDER do
		local j = (master :: any)[name][JOINT[name]] :: Motor6D
		assert(j and j:IsA("Motor6D"), name .. " has no joint")
		local f = at[PARENT[name]] * j.C0
		frame[name] = f
		at[name] = f * j.C1:Inverse()
	end
	return at, frame
end

-- The new body: where each joint sits, in the space of the part before it and of its own part.
local function seatsOf(avatar: Model): ({ [string]: Vector3 }, { [string]: Vector3 })
	local a0: { [string]: Vector3 } = {}
	local a1: { [string]: Vector3 } = {}
	for _, name in ORDER do
		local part = avatar:FindFirstChild(name) :: BasePart
		assert(part, "no " .. name)
		local joint = part:FindFirstChild(JOINT[name], true)
		if not joint then
			joint = avatar:FindFirstChild(JOINT[name], true)
		end
		assert(joint and joint:IsA("AnimationConstraint"), name .. " has no " .. JOINT[name])
		local first, second = (joint :: any).Attachment0 :: Attachment, (joint :: any).Attachment1 :: Attachment
		local before = avatar:FindFirstChild(PARENT[name]) :: BasePart
		-- which of the two belongs to this part
		if first:IsDescendantOf(part) then
			first, second = second, first
		end
		a0[name] = before.CFrame:PointToObjectSpace(first.WorldPosition)
		a1[name] = part.CFrame:PointToObjectSpace(second.WorldPosition)
	end
	return a0, a1
end

local function boneAt(part: BasePart, name: string): Vector3?
	local b = part:FindFirstChild(name, true)
	return if b and b:IsA("Bone") then part.CFrame:PointToObjectSpace(b.TransformedWorldCFrame.Position) else nil
end

--[[
	How a limb was drawn: the turn that takes the part, as the maker posed it, to the way our clips think of it (a limb
	hanging straight down, a hand with its fingers down and its palm to the back).
]]
local function drawnOf(avatar: Model, a0: any, a1: any): { [string]: CFrame }
	local turn: { [string]: CFrame } = {}
	for _, name in ORDER do
		turn[name] = CFrame.new()
		local tip = LIMB_END[name]
		if tip then
			turn[name] = between(a0[tip] - a1[name], DOWN)
		end
	end
	for _, side in { "Right", "Left" } do
		local hand = avatar:FindFirstChild(side .. "Hand") :: BasePart
		local s = if side == "Right" then 1 else -1
		local mid = boneAt(hand, side .. "HandMiddle1")
		local tip = boneAt(hand, side .. "HandMiddle3")
		-- (some hands are drawn with bones for the first two fingers and the thumb only)
		local index = boneAt(hand, side .. "HandIndex1")
		local little = boneAt(hand, side .. "HandPinky1") or boneAt(hand, side .. "HandRing1") or mid
		local thumb = boneAt(hand, side .. "HandThumb1")
		local along: Vector3, across: Vector3
		if mid and tip and index and little then
			along = (mid - a1[side .. "Hand"]).Unit
			across = (index - little).Unit
		elseif thumb then
			-- a hand whose fingers are one piece: the forearm goes on into it, the thumb says which side is which
			along = (a1[side .. "Hand"] - a0[side .. "Hand"]) * 0 + (a0[side .. "Hand"] - a1[side .. "LowerArm"]).Unit
			across = thumb - a1[side .. "Hand"]
		else
			along, across = DOWN, Vector3.new(0, 0, -1)
		end
		local y = -along
		-- the thumb is on -X of a right hand and +X of a left one
		local x = across * -s
		x = (x - y * x:Dot(y)).Unit
		local drawn = CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
		local want = drawn:Inverse()
		turn[side .. "Hand"] = want
		-- half of the turn about the arm's own line belongs to the forearm
		local fore = turn[side .. "LowerArm"]
		local rel = want * fore:Inverse() -- what the hand turns further than the forearm (in the hanging frame)
		local _, twist = rel:ToEulerAnglesYXZ()
		turn[side .. "LowerArm"] = CFrame.Angles(0, twist * 0.5, 0) * fore
	end
	return turn
end

--[[
	The real thickness of each limb and the box it fills, from the points of its mesh: a part's own box also covers the
	skin that hangs over onto the next one, and a body laid down by that box would float.
]]
local function bulkOf(part: BasePart, from: Vector3, to: Vector3?, turn: CFrame): (CFrame, Vector3)
	local mesh = AssetService:CreateEditableMeshAsync((part :: any).MeshContent)
	local points = {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, id in mesh:GetVertices() do
		local p = mesh:GetPosition(id)
		low, high = low:Min(p), high:Max(p)
		table.insert(points, p)
	end
	mesh:Destroy()
	local centre, k = (low + high) / 2, part.Size / (high - low)
	for i, p in points do
		points[i] = (p - centre) * k
	end
	if to then
		-- a limb: as long as from joint to joint, as thick as most of its points between them are far from the line
		local d = to - from
		local len, dir = d.Magnitude, d.Unit
		local far = {}
		for _, p in points do
			local along = (p - from):Dot(dir)
			if along > len * 0.15 and along < len * 0.85 then
				table.insert(far, ((p - from) - dir * along).Magnitude)
			end
		end
		table.sort(far)
		local r = far[math.max(1, math.floor(#far * 0.7))] or 0.2
		return CFrame.new((from + to) / 2) * turn:Inverse(), Vector3.new(r * 2, len, r * 2)
	end
	-- the rest: the box of all but the outermost points, along the turned axes
	local xs, ys, zs = {}, {}, {}
	for i, p in points do
		local q = turn:VectorToWorldSpace(p)
		xs[i], ys[i], zs[i] = q.X, q.Y, q.Z
	end
	table.sort(xs)
	table.sort(ys)
	table.sort(zs)
	local function span(t: { number }, cut: number): (number, number)
		local n = #t
		return t[math.max(1, math.floor(n * cut))], t[math.min(n, math.ceil(n * (1 - cut)))]
	end
	local x0, x1 = span(xs, 0.06)
	local y0, y1 = span(ys, 0.02)
	local z0, z1 = span(zs, 0.06)
	local mid = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	return CFrame.new(turn:Inverse():VectorToWorldSpace(mid)) * turn:Inverse(), Vector3.new(x1 - x0, y1 - y0, z1 - z0)
end

--[[
	Closes the fingers toward the palm: each bone turns about the line that lies across the finger, square to the palm
	(the bones carry no turn of their own, so the line is worked out from where they are). `curl` in degrees, bone by bone;
	the little finger closes a little more than the first, the thumb comes over a third of it.
]]
function OneBody.close(hand: BasePart, turn: CFrame, side: string, curl: { number })
	local palm = hand.CFrame:VectorToWorldSpace(turn:Inverse().ZVector)
	for _, finger in { "Index", "Middle", "Ring", "Pinky", "Thumb" } do
		local bones, world = {}, {}
		for i = 1, 3 do
			local b = hand:FindFirstChild(side .. "Hand" .. finger .. i, true)
			if not (b and b:IsA("Bone")) then
				break
			end
			bones[i], world[i] = b, b.TransformedWorldCFrame
		end
		if #bones == 3 then
			local along = (world[3].Position - world[1].Position).Unit
			local line = along:Cross(palm).Unit
			local k = if finger == "Thumb" then 0.45 elseif finger == "Index" then 0.82 elseif finger == "Pinky" then 1.18 else 1
			for i, b in bones do
				local axis = world[i]:VectorToObjectSpace(line)
				b.CFrame = b.CFrame * CFrame.fromAxisAngle(axis, math.rad(curl[i] * k))
				-- the line it closes about, and how much of the closing is its own: ZombieMotion.fingers opens and shuts the hand
				b:SetAttribute("Curl", axis.Unit * k)
			end
		end
	end
end

-- Where a bone is, worked out from the CFrames as they are now (a bone's own world frame is a step late in Edit mode).
local function boneWorld(b: Instance): CFrame
	if b:IsA("BasePart") then
		return b.CFrame
	end
	return boneWorld(b.Parent :: Instance) * (b :: Bone).CFrame
end

--[[
	Closes a hand round a haft of radius `radius`: every finger TOUCHES it (tools/zombie/Grip, for a hand of one skin).

	The haft lies across the roots of the fingers, against the palm. In the plane square to it each finger is a chain of
	three bones that starts at its knuckle and lies, bone by bone, along the lines that touch the circle (haft + half a
	finger); the thumb goes round the other way and meets them. Then the hand gets what a hand of the old library has: an
	Attachment "Fist" (X along the haft toward the thumb's side, Y away from the wrist), so Grip.hold, Hold.fistAt and the
	game's own second hand (ZombieAnimController) work on it unchanged.

	The hand must be as it was drawn (not closed yet). Run by OneBody.make for `spec.grip`.
]]
function OneBody.grip(hand: BasePart, turn: CFrame, side: string, radius: number): Attachment
	local frame = hand.CFrame * turn.Rotation:Inverse() -- the hand as our clips think of it: fingers -Y, palm +Z
	local function seen(p: Vector3): Vector3
		return frame:PointToObjectSpace(p)
	end
	local chains = {}
	for _, finger in { "Index", "Middle", "Ring", "Pinky", "Thumb" } do
		local c = { bones = {}, at = {}, rest = {} }
		for i = 1, 3 do
			local b = hand:FindFirstChild(side .. "Hand" .. finger .. i, true)
			assert(b and b:IsA("Bone"), "no " .. finger .. i)
			c.bones[i] = b
			c.rest[i] = boneWorld(b)
			c.at[i] = seen(c.rest[i].Position)
		end
		-- the last bone is a little shorter than the one before it, and goes on in its line
		c.len = { (c.at[2] - c.at[1]).Magnitude, (c.at[3] - c.at[2]).Magnitude }
		c.len[3] = c.len[2] * 0.8
		c.dir = { c.rest[2].Position - c.rest[1].Position, c.rest[3].Position - c.rest[2].Position }
		c.dir[3] = c.dir[2]
		chains[finger] = c
	end
	-- how thick a finger is: they lie side by side at the knuckles
	local rf = math.abs(chains.Index.at[1].X - chains.Pinky.at[1].X) / 3 * 0.44
	local knuckle = (chains.Index.at[1] + chains.Middle.at[1] + chains.Ring.at[1] + chains.Pinky.at[1]) / 4
	-- the middle of the haft: a palm's thickness in front of the knuckles, a little below them
	local c = Vector2.new(knuckle.Z + rf * 1.15 + radius, knuckle.Y - rf * 0.6)
	for name, chain in chains do
		local thumb = name == "Thumb"
		local r = radius + rf * (if thumb then 1.15 else 1)
		local start = chain.at[1]
		local pts = Grip.hug(Vector2.new(start.Z, start.Y), c, r, chain.len, if thumb then -1 else 1)
		-- along the haft: a finger keeps its place, the thumb comes to lie beside the first finger
		local slide = if thumb then (chains.Index.at[1].X + (if side == "Right" then -1 else 1) * rf * 0.6 - start.X) else 0
		for i, b in chain.bones do
			local d = pts[i + 1] - pts[i]
			local want = frame:VectorToWorldSpace(Vector3.new(slide * (if i == 1 then 0.6 else 0.2), d.Y, d.X))
			local now = boneWorld(b)
			local is = now.Rotation * chain.rest[i].Rotation:Inverse() * chain.dir[i]
			local by = between(is, want)
			if thumb and i > 1 then
				-- a thumb is drawn bent back at its last joint: it has to be pressed down onto the haft
				by = CFrame.fromAxisAngle(frame.XVector, math.rad(if i == 2 then 14 else 42)) * by
			end
			b.CFrame = (boneWorld(b.Parent :: Instance)):Inverse() * (CFrame.new(now.Position) * by * now.Rotation)
		end
	end
	local old = hand:FindFirstChild("Fist")
	if old then
		old:Destroy()
	end
	local fist = Instance.new("Attachment")
	fist.Name = "Fist"
	local flip = if side == "Right" then CFrame.Angles(0, 0, math.pi) else CFrame.Angles(math.pi, 0, 0)
	fist.CFrame = hand.CFrame:ToObjectSpace(frame * CFrame.new(knuckle.X, c.Y, c.X)) * flip
	fist.Parent = hand
	hand:SetAttribute("GripRadius", radius)
	return fist
end

--[[
	spec:
	  name       the new model's name                                             (required)
	  type       its Type attribute                                               (the name)
	  carriage   the old body whose stance it takes                               (required)
	  scale      of the maker's character (which is 6 studs tall)                 (1)
	  curl       how far the fingers are closed: { first, second, third } degrees (24, 30, 22); a table per side is allowed
	  hang       true: nothing in its hands, the arms hang from the shoulders at rest instead of as the carriage held them
	  upright    true: it stands straight, as a living person does (the carriage lends only where the hips are)
	  grip       { Right = <radius of the haft>, Left = ... }: that hand closes round a haft instead (OneBody.grip)
	  tint       { [part name or "skin"/"cloth"] = Color3 }: SurfaceAppearance.Color
	  dressing   its Dressing attribute
]]
function OneBody.make(avatar: Model, spec: any): Model
	local master = spec.carriage :: Model
	local src = avatar:Clone()
	src:ScaleTo(src:GetScale() * (spec.scale or 1))
	local a0, a1 = seatsOf(src)
	local turn = drawnOf(src, a0, a1)
	local oldAt, frame = carriageOf(master)

	-- how each new part is turned at rest: as the old one stood, through the way both are drawn in their parts
	local rot: { [string]: CFrame } = { HumanoidRootPart = CFrame.new() }
	for _, name in ORDER do
		local stood = oldAt[name].Rotation
		if LIMB_END[name] then
			stood = stood * QUARTER:Inverse()
		end
		rot[name] = stood * turn[name]
	end
	if spec.upright then
		for _, name in ORDER do
			frame[name] = CFrame.new()
			rot[name] = turn[name]
		end
		for _, side in { "Right", "Left" } do
			-- the feet a hand apart, the toes a little out
			local s = if side == "Right" then 1 else -1
			local apart = CFrame.Angles(0, math.rad(-6 * s), 0) * CFrame.Angles(0, 0, math.rad(2.5 * s))
			rot[side .. "UpperLeg"] = apart * turn[side .. "UpperLeg"]
			rot[side .. "LowerLeg"] = apart * turn[side .. "LowerLeg"]
			rot[side .. "Foot"] = CFrame.Angles(0, math.rad(-6 * s), 0) * turn[side .. "Foot"]
		end
	end
	-- EMPTY HANDS HANG. The old bodies stood with their arms held out in front of them, all alike, like sleepwalkers. With
	-- `hang` the arms go straight down from the shoulders, whatever the back does, a little off the body, the palms to the
	-- thighs; how each one then carries them is ZombieMotion's (STYLES: hr, hl).
	if spec.hang then
		for _, side in { "Right", "Left" } do
			local s = if side == "Right" then 1 else -1
			local off = CFrame.Angles(0, 0, math.rad(6 * s))
			for part, palm in { UpperArm = 0, LowerArm = 0.5, Hand = 1 } do
				local name = side .. part
				frame[name] = CFrame.new()
				rot[name] = off * CFrame.Angles(0, math.rad(-78 * s * palm), 0) * turn[name]
			end
		end
	end

	local model = Instance.new("Model")
	model.Name = spec.name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 5, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = true
	root.TopSurface, root.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	local parts: { [string]: BasePart } = { HumanoidRootPart = root }
	for _, name in ORDER do
		local p = (src:FindFirstChild(name) :: BasePart):Clone()
		for _, d in p:GetChildren() do
			if not (d:IsA("SurfaceAppearance") or d:IsA("Bone")) then
				d:Destroy()
			end
		end
		for _, d in p:GetDescendants() do
			if not (d:IsA("SurfaceAppearance") or d:IsA("Bone")) then
				d:Destroy()
			end
		end
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
		p.Parent = model
		parts[name] = p
	end

	-- the joints
	local at: { [string]: CFrame } = { HumanoidRootPart = CFrame.new() }
	local motors: { [string]: Motor6D } = {}
	for _, name in ORDER do
		local before = PARENT[name]
		local f = frame[name].Rotation
		local seat = if name == "LowerTorso" then (master :: any).LowerTorso.Root.C0.Position else a0[name]
		local m = Instance.new("Motor6D")
		m.Name = JOINT[name]
		m.C0 = CFrame.new(seat) * (rot[before]:Inverse() * f)
		m.C1 = CFrame.new(a1[name]) * (rot[name]:Inverse() * f)
		m.Part0, m.Part1 = parts[before], parts[name]
		m.Parent = parts[name]
		motors[name] = m
		at[name] = at[before] * m.C0 * m.C1:Inverse()
	end
	-- down onto its soles: the lower of its two feet on the ground under the root
	local low = math.huge
	for _, side in { "Right", "Left" } do
		local cf, h = at[side .. "Foot"], parts[side .. "Foot"].Size / 2
		low = math.min(low, cf.Y - math.abs(cf.XVector.Y) * h.X - math.abs(cf.YVector.Y) * h.Y - math.abs(cf.ZVector.Y) * h.Z)
	end
	local drop = -root.Size.Y / 2 - low
	motors.LowerTorso.C0 = motors.LowerTorso.C0 + Vector3.new(0, drop, 0)
	for _, name in ORDER do
		parts[name].CFrame = at[name] + Vector3.new(0, drop, 0)
	end

	-- what it really fills
	for _, name in ORDER do
		local tip = LIMB_END[name]
		local cf, size = bulkOf(parts[name], a1[name], if tip then a0[tip] else nil, if tip then turn[name] else turn[name])
		parts[name]:SetAttribute("Bulk", size)
		parts[name]:SetAttribute("BulkFrame", cf)
	end

	-- the fingers
	for _, side in { "Right", "Left" } do
		local haft = spec.grip and spec.grip[side]
		if haft then
			OneBody.grip(parts[side .. "Hand"], turn[side .. "Hand"], side, haft)
			continue
		end
		OneBody.close(parts[side .. "Hand"], turn[side .. "Hand"], side, (spec.curl and (spec.curl[side] or spec.curl)) or { 20, 30, 24 })
	end

	-- the look
	if spec.tint then
		for _, name in ORDER do
			local s = parts[name]:FindFirstChildOfClass("SurfaceAppearance")
			local bare = name == "Head" or string.find(name, "Hand$") ~= nil
			local c = spec.tint[name] or spec.tint[if bare then "skin" else "cloth"]
			if s and c then
				s.Color = c
			end
		end
	end

	local humanoid = master:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid:Clone().Parent = model
	model:SetAttribute("Type", spec.type or spec.name)
	model:SetAttribute("Dressing", spec.dressing or "one body")
	model:SetAttribute("Variant", 1)
	model:SetAttribute("OneBody", 1)
	if spec.hang then
		model:SetAttribute("Hangs", true) -- ZombieMotion carries its arms from here
	end
	src:Destroy()
	return model
end

return OneBody
