--[[
	Cast (2026-12-26): the new dead, one by one: out of which drawn character each is made (ServerStorage.Assets.
	ZombieCandidates, drawn by Studio's avatar maker), whose stance it takes, what it holds, how it is coloured.

	    Cast.build("dead_soldier")            -- makes it anew and puts it in ServerStorage.Assets.Undead (the old one goes)
	    Cast.build("dead_soldier", true)      -- the same, and paints and UPLOADS its pictures; returns their ids
	    Cast.preview("dead_soldier")          -- the same, pictures for this session only

	The pictures of a body that was painted once are kept in tools/zombie/Pictures, so building it again uploads nothing.

	Location: tools/ (a build step in Studio's Edit mode; the game only ever sees the finished bodies in Assets.Undead).
]]

local ServerStorage = game:GetService("ServerStorage")

local OneBody = require(script.Parent.OneBody)
local Skin = require(script.Parent.Skin)
local Grip = require(script.Parent.Grip)
local Hold = require(script.Parent.Hold)
local Arms = require(script.Parent.Arms)

local Cast = {}

local c = Color3.fromRGB
-- bare skin of the dead: the hands a little darker than the face (earth under the nails, frost)
local DEAD = { skin = c(150, 152, 146), RightHand = c(130, 130, 122), LeftHand = c(130, 130, 122), cloth = c(196, 192, 186) }
-- the living are drawn as a light room shows them; our halls are lit by fires, and anything lighter than this is white in them
local LIVING = { skin = c(205, 190, 180), cloth = c(206, 200, 192) }

-- where the shoulder is, in the world
local function shoulder(m: Model, side: string): Vector3
	local j = (m :: any)[side .. "UpperArm"][side .. "Shoulder"] :: Motor6D
	return ((m :: any).UpperTorso.CFrame * j.C0).Position
end

--[[
	Both hands on a long haft. `right`: where the right fist is (the root's space); `along`: which way the haft points;
	`second`: how far along it the left fist closes. The arms of the new bodies are a living person's (0.75 + 0.79 studs
	from shoulder to wrist; the old ones had 1.19 + 1.13), so both fists must be nearer the body than they were.
	Returns how far each fist is from where it should be.
]]
function Cast.twoHands(m: Model, item: string, right: Vector3, along: Vector3, second: number, poles: any?): (number, number)
	local root = (m :: any).HumanoidRootPart.CFrame
	local dir = root:VectorToWorldSpace(along.Unit)
	local missR = Hold.fistAt(m, "Right", Hold.frame(root * right, dir, shoulder(m, "Right")), poles and poles.Right)
	local weapon = Arms.make(item)
	weapon.Name = item
	Grip.hold(m, "Right", weapon, "Grip")
	local g2 = weapon:FindFirstChild("Grip2", true) :: Attachment
	g2.Position = Vector3.new(second, 0, 0)
	local at = (g2.Parent :: BasePart).CFrame * g2.CFrame
	local missL = Hold.fistAt(m, "Left", Hold.frame(at.Position, dir, shoulder(m, "Left")), poles and poles.Left)
	return missR, missL
end

-- welds every part of `model` to `to` where it is now, and lets it go
local function hang(model: Instance, to: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = to, d, d
			d.Anchored = false
		end
	end
end

-- where a bone is now, by the CFrames (its own world frame is a step late in Edit mode)
local function boneAt(b: Instance): CFrame
	if b:IsA("BasePart") then
		return b.CFrame
	end
	return boneAt(b.Parent :: Instance) * (b :: Bone).CFrame
end

--[[
	A crown made to a head: one ring of old gold that lies over the band painted on the brow. `at` and `size` are shares of
	the head (the ring's middle, and how wide, high and long it is).
]]
function Cast.crown(m: Model, at: Vector3, size: Vector3): string
	local head = m:FindFirstChild("Head") :: BasePart
	local ring = ((ServerStorage :: any).Assets.Arms.Crown.Crown_Band :: BasePart):Clone()
	ring:ClearAllChildren()
	ring.Name = "Crown"
	ring.Size = head.Size * size
	ring.CFrame = head.CFrame * CFrame.new(head.Size * at)
	ring.Color = Color3.fromRGB(150, 116, 62)
	ring.Material = Enum.Material.Metal
	ring.Reflectance = 0.06
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.Massless = false, false, false, false, true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = head, ring
	weld.Parent = ring
	ring.Parent = m
	return "crown " .. tostring(ring.Size)
end

--[[
	WHAT THE TWO THAT CANNOT BE KILLED WEAR ON THEIR HEADS (2026-12-27, the developer: "more like they were before, in the
	style the dead have now"). The pieces are those of their first bodies (made by tools/BuildDoctor and tools/BuildHuntsman),
	laid on the new ones: the Doctor's leather beak with its glasses and his wide hat; the Huntsman's stag skull, set into the
	hood he already wears, with antlers of two thirds. Two dim lights lie behind the glass and in the sockets: from the dark
	they are seen a moment before he is.
	Every place is in studs, in the space of the head.
]]
local function gear(m: Model, src: BasePart, name: string, size: Vector3, at: CFrame, look: { map: string?, tint: Color3 }): BasePart
	local head = m:FindFirstChild("Head") :: BasePart
	local p = src:Clone()
	p:ClearAllChildren()
	p.Name = name
	p.Size = size
	p.CFrame = head.CFrame * at
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
	if look.map then
		(p :: any).TextureID = ""
		local s = Instance.new("SurfaceAppearance")
		s.Name = "Worn"; -- (not "Skin": DeadLook turns the colours of the body, never of these)
		(s :: any).ColorMap = look.map
		s.Color = look.tint
		s.Parent = p
	else
		p.Color = look.tint
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = head, p
	weld.Parent = p
	return p
end

local function lights(m: Model, set: Instance, at: { CFrame }, size: number, color: Color3, shine: number?)
	for _, cf in at do
		local e = Instance.new("Part")
		e.Shape = Enum.PartType.Ball
		e.Material = Enum.Material.Neon
		e.TopSurface, e.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		gear(m, e, "EyeGlow", Vector3.one * size, cf, { tint = color }).Parent = set
		if shine then
			-- a point of light that the haze does not swallow: two pale eyes between the trees, long before the rest of him
			local b = Instance.new("BillboardGui")
			b.Name = "Shine"
			b.Size = UDim2.fromOffset(shine, shine)
			b.LightInfluence = 0
			b.MaxDistance = 95
			b.Adornee = e
			b.Parent = e
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.fromRGB(214, 214, 176)
			f.Parent = b
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
		end
	end
end

function Cast.beak(m: Model): string
	local first
	for _, c in (ServerStorage :: any).Assets.Undead:GetChildren() do
		if c.Name == "plague_doctor" and c:FindFirstChild("PlagueMask") and c:FindFirstChild("BodyHat") then
			first = c
		end
	end
	assert(first, "the Doctor's first body is not in Assets.Undead")
	local set = Instance.new("Model")
	set.Name = "HeadGear"
	local mask, hat = first.PlagueMask.body.body_geom, first.BodyHat
	gear(m, mask, "Beak", mask.Size * 0.74, CFrame.new(0, -0.34, -0.56), {
		map = if mask.TextureID ~= "" then mask.TextureID else "rbxassetid://95383084330014",
		tint = Color3.fromRGB(82, 86, 86),
	}).Parent = set
	gear(m, hat, "Hat", hat.Size * 0.55, CFrame.new(0, 0.4, 0.03) * CFrame.Angles(math.rad(-4), 0, 0) * CFrame.Angles(0, 0, -math.pi / 2), {
		tint = Color3.fromRGB(40, 33, 29),
	}).Parent = set
	lights(m, set, { CFrame.new(-0.285, -0.05, -0.69), CFrame.new(0.285, -0.05, -0.69) }, 0.075, Color3.fromRGB(120, 117, 98))
	set.Parent = m
	return "beak and hat"
end

function Cast.stag(m: Model): string
	local first = (ServerStorage :: any).Assets.Undead.the_huntsman.StagSkullNew
	local set = Instance.new("Model")
	set.Name = "HeadGear"
	local k = 0.74
	local at = CFrame.new(0, -0.07, -0.57) * CFrame.Angles(math.rad(14), 0, 0)
	local round = CFrame.Angles(0, math.pi, 0)
	local skull = gear(m, first.StagSkull, "StagSkull", first.StagSkull.Size * k, at * round, {
		map = if first.StagSkull.TextureID ~= "" then first.StagSkull.TextureID else "rbxassetid://122687134068698",
		tint = Color3.fromRGB(132, 130, 120),
	})
	skull.Parent = set
	gear(m, first.Antlers, "Antlers", first.Antlers.Size * k * 0.8, at * CFrame.new(0, 1.31, 0.57) * round, {
		tint = Color3.fromRGB(58, 44, 33),
	}).Parent = set
	lights(m, set, { at * CFrame.new(-0.35, 0.3, 0), at * CFrame.new(0.35, 0.3, 0) }, 0.085, Color3.fromRGB(168, 150, 104), 4)
	set.Parent = m
	return "stag skull"
end

--[[
	The quill between the thumb's end and the ends of two fingers, leaning back over the root of the thumb, and the key across
	the open left palm (unseen until it is held out): both lent by the older scribe (tools/BuildScribe made them). The hand has
	real fingers, so where they meet is asked of the fingers. Leaves the attachment QuillTip (Shared/Anim/ScribeMotion).
]]
function Cast.quill(m: Model, from: Model): string
	local function wear(name: string, on: BasePart, at: CFrame)
		local p = ((from :: any)[name] :: MeshPart):Clone()
		for _, d in p:GetChildren() do
			if d:IsA("Weld") or d:IsA("WeldConstraint") then
				d:Destroy()
			end
		end
		p.Anchored, p.Massless, p.CanCollide = false, true, false
		p.CFrame = on.CFrame * at
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = on, p, at
		w.Parent = p
		p.Parent = m
	end
	local function said(hand: BasePart): CFrame -- the hand as it is spoken of: fingers -Y, palm +Z
		return hand.CFrame * (hand:GetAttribute("BulkFrame") :: CFrame).Rotation
	end
	local right, left = (m :: any).RightHand :: BasePart, (m :: any).LeftHand :: BasePart
	local frame = said(right)
	local function tipOf(finger: string): Vector3
		local a = boneAt(right:FindFirstChild("RightHand" .. finger .. "2", true) :: Instance).Position
		local b = boneAt(right:FindFirstChild("RightHand" .. finger .. "3", true) :: Instance).Position
		return frame:PointToObjectSpace(b + (b - a) * 0.6)
	end
	local thumb, index, middle = tipOf("Thumb"), tipOf("Index"), tipOf("Middle")
	local pinch = thumb:Lerp((index + middle) / 2, 0.5)
	-- it runs from the pinch back over the root of the thumb
	local web = frame:PointToObjectSpace(boneAt(right:FindFirstChild("RightHandIndex1", true) :: Instance).Position) + Vector3.new(-0.06, 0.06, -0.02)
	local feather = (web - pinch).Unit
	local x = Vector3.xAxis
	x = (x - feather * x:Dot(feather)).Unit
	local at = right.CFrame:ToObjectSpace(frame * CFrame.fromMatrix(pinch - feather * 0.36, x, feather))
	local oldHand = (from :: any).RightHand :: BasePart
	wear("Quill", right, at * (oldHand :: any).QuillTip.CFrame:Inverse() * oldHand.CFrame:ToObjectSpace((from :: any).Quill.CFrame))
	local tip = Instance.new("Attachment")
	tip.Name = "QuillTip"
	tip.CFrame = at
	tip.Parent = right
	-- the key: on the palm, across it
	local palm = said(left)
	local knuckle = palm:PointToObjectSpace(boneAt(left:FindFirstChild("LeftHandMiddle1", true) :: Instance).Position)
	local oldLeft = (from :: any).LeftHand :: BasePart
	local keyWas = oldLeft.CFrame:ToObjectSpace((from :: any).Key.CFrame)
	wear("Key", left, left.CFrame:ToObjectSpace(palm * CFrame.new(knuckle + Vector3.new(0, 0.08, 0.1)) * keyWas.Rotation))
	return ("pinch: thumb %s, fingers %s"):format(tostring(thumb), tostring((index + middle) / 2))
end

--[[
	A bow in the left hand, an arrow on the string in the fingers of the right, a quiver on the back: all lent by the older
	archer (`from`). The string is two Beams from the tips of the bow to the right hand, so it bends when the hand comes back
	and follows it wherever a clip takes it. `s` (the root's space): left, right (the two fists), up (how the bow leans),
	quiver (its frame in the chest's space, and how big).
]]
function Cast.bow(m: Model, from: Model, s: any): (number, number)
	local root = (m :: any).HumanoidRootPart.CFrame
	local up = root:VectorToWorldSpace(s.up.Unit)
	local left, right = root * s.left, root * s.right
	local missL = Hold.fistAt(m, "Left", Hold.frame(left, up, shoulder(m, "Left")), s.poles and s.poles.Left)
	local missR = Hold.fistAt(m, "Right", Hold.frame(right, up, right + (right - left).Unit), s.poles and s.poles.Right)

	local bow, arrows, quiver
	arrows = {}
	for _, c in from:GetChildren() do
		if c.Name == "bow_long" then
			bow = c:Clone()
		elseif c.Name == "quiver" then
			quiver = c:Clone()
		elseif c.Name == "arrow" then
			local weld = c:FindFirstChildWhichIsA("WeldConstraint", true) :: WeldConstraint
			local part = weld.Part0 :: BasePart
			table.insert(arrows, { model = c:Clone(), hand = part.Name == "RightHand" })
		end
	end
	local chestWas = (from :: any).UpperTorso.CFrame
	-- forty years of rain: the wood is dark, the arrows are grey
	local function age(set: Instance)
		for _, d in set:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "wood" or d.Name == "bone" or d.Name == "leather") then
				local h, sat, v = d.Color:ToHSV()
				d.Color = Color3.fromHSV(h, sat * 0.62, v * (if d.Name == "leather" then 0.85 else 0.55))
			end
		end
	end
	age(bow)
	age(quiver)
	for _, a in arrows do
		age(a.model)
	end

	-- the bow: its own frame runs along the limbs (X), its string lies on +Z
	local frame = bow:GetPivot()
	local handle = bow:FindFirstChild("leather") :: BasePart
	local grip = Instance.new("Attachment")
	grip.Name = "Grip"
	grip.Parent = handle
	grip.WorldCFrame = CFrame.fromMatrix(frame.Position, frame.XVector, -frame.ZVector, frame.YVector)
	local string = bow:FindFirstChild("bone") :: BasePart
	local half = string.Size.X / 2
	local tips = {}
	for i, x in { half, -half } do
		local a = Instance.new("Attachment")
		a.Name = "Tip" .. i
		a.Parent = handle
		a.WorldPosition = frame * Vector3.new(x, 0, 0.2616)
		tips[i] = a
	end
	string:Destroy()
	Grip.hold(m, "Left", bow, "Grip")

	-- the arrow: from the string over the hand that holds the bow
	local hand = (m :: any).RightHand :: BasePart
	local nock = Instance.new("Attachment")
	nock.Name = "Nock"
	nock.Parent = hand
	nock.WorldPosition = (hand.CFrame * (hand :: any).Fist.CFrame).Position
	local over = (m :: any).LeftHand.CFrame * (m :: any).LeftHand.Fist.CFrame
	local rest = over.Position + up * s.rest + root:VectorToWorldSpace(Vector3.new(-0.11, 0, 0))
	local shelf = Instance.new("Attachment")
	shelf.Name = "ArrowRest"
	shelf.Parent = (m :: any).LeftHand
	shelf.WorldPosition = rest
	for i, a in tips do
		local line = Instance.new("Beam")
		line.Name = "String" .. i
		line.Attachment0, line.Attachment1 = a, nock
		line.Width0, line.Width1 = 0.02, 0.02
		line.Segments, line.FaceCamera, line.LightInfluence = 1, true, 1
		line.Color = ColorSequence.new(Color3.fromRGB(74, 68, 58))
		line.Transparency = NumberSequence.new(0)
		line.Parent = handle
	end
	for _, a in arrows do
		if a.hand then
			-- it hangs from a joint of its own: the client turns it, so that it lies over the bow hand wherever the string hand
			-- goes, and hides it between the shot and the next arrow (ZombieAnimController)
			local aim = CFrame.lookAt(nock.WorldPosition, rest, up)
			local at = CFrame.fromMatrix(nock.WorldPosition, aim.LookVector, aim.UpVector)
			a.model:PivotTo(at)
			local core = Instance.new("Part")
			core.Name = "ArrowCore"
			core.Size = Vector3.one * 0.1
			core.Transparency = 1
			core.CastShadow = false
			core.Massless, core.CanCollide, core.CanTouch, core.CanQuery = true, false, false, false
			core.CFrame = at
			hang(a.model, core)
			local joint = Instance.new("Motor6D")
			joint.Name = "ArrowNock"
			joint.Part0, joint.Part1 = hand, core
			joint.C0 = hand.CFrame:ToObjectSpace(at)
			joint.Parent = hand
			core.Parent = a.model
			a.model.Name = "Nocked"
			a.model.Parent = m
		end
	end

	-- the quiver and what is in it: one thing, laid on the new back
	local chest = (m :: any).UpperTorso :: BasePart
	local pack = Instance.new("Model")
	pack.Name = "QuiverSet"
	quiver.Parent = pack
	for _, a in arrows do
		if not a.hand then
			a.model.Parent = pack
		end
	end
	pack.WorldPivot = chestWas
	pack:ScaleTo(s.quiverScale)
	pack:PivotTo(chest.CFrame * s.quiver)
	hang(pack, chest)
	pack.Parent = m
	return missL, missR
end

--[[
	from       the drawn character                   type     the unit it was made for (its Type attribute)
	carriage   the old body whose stance it takes    grip     hands closed round a haft (OneBody.grip)
	double     the pieces whose inside is seen (a hood)
	bake       options of Skin.bake                  wear     options of Skin.wear
	bare       pieces that are bare skin besides the head and the hands (Domain/DeadLook reads the attribute)
	tone       true: skin shows on the pieces of its clothes too (a neck, bare legs), so DeadLook turns the whole body by
	           one colour, never the skin and the clothes apart
	living     true: a living person: stands straight, keeps the eyes and the colours they were painted with
	arm        (model) -> string: gives it its weapon
]]
Cast.RECIPE = {
	-- the simple soldier: a burgundy tunic over linen, a dried face
	dead_soldier = {
		from = "dead_soldier_v1",
		type = "undead_shambler",
		carriage = "undead_shambler",
		bake = { glow = 0.0155 },
		wear = { tint = DEAD, strength = 3.4 },
	},
	-- one of the buried: a long linen shirt tied with a cord, bare feet, white hair
	dead_buried = {
		from = "dead_buried_v2",
		type = "undead_shambler",
		carriage = "undead_shambler",
		bake = {
			glow = 0.0155,
			keep = 0.42,
			keepAll = true,
			eyes = { Vector3.new(0.118, 0.079, -0.21), Vector3.new(-0.115, 0.084, -0.212) },
			socket = 0.05,
			mouth = { -0.2, -0.1 },
		},
		wear = { tint = { skin = c(178, 174, 162), cloth = c(178, 173, 162) }, strength = 3.4 },
		tone = true,
	},
	-- the one with the wisps: a shirt with rolled sleeves, a skull under thin grey hair, three teeth
	dead_villager = {
		from = "dead_runner_v3",
		type = "undead_shambler",
		carriage = "undead_shambler",
		bake = {
			glow = 0.0155,
			keep = 0.24,
			keepAll = true,
			eyes = { Vector3.new(0.09, 0.125, -0.244), Vector3.new(-0.106, 0.125, -0.242) },
			socket = 0.055,
			mouth = { -0.2, -0.1 },
		},
		wear = { tint = { skin = c(172, 169, 157), cloth = c(160, 157, 146) }, strength = 3.4 },
		tone = true,
	},
	-- from the castle's kitchen: a coif tied under the chin, a blue gown, a torn apron to the shins
	dead_scullion = {
		from = "dead_scullion_v1",
		type = "undead_shambler",
		carriage = "undead_shambler",
		bake = {
			glow = 0.0155,
			keep = 0.46,
			eyes = { Vector3.new(0.118, 0.122, -0.248), Vector3.new(-0.12, 0.124, -0.246) },
			socket = 0.07,
			mouth = { -0.16, -0.05 },
		},
		wear = { tint = { skin = c(160, 158, 150), RightHand = c(140, 139, 130), LeftHand = c(140, 139, 130), cloth = c(158, 156, 150) }, strength = 3.4 },
	},
	-- the runner: starved, an open shift hanging off the shoulders, every rib to be counted, bare feet
	dead_starved = {
		from = "dead_runner_v2",
		type = "undead_runner",
		carriage = "undead_runner",
		curl = { 26, 36, 28 },
		bake = {
			glow = 0.0155,
			keep = 0.34,
			keepAll = true,
			eyes = { Vector3.new(0.103, 0.177, -0.199), Vector3.new(-0.1, 0.177, -0.2) },
			socket = 0.05,
			mouth = { -0.08, -0.03 },
		},
		wear = { tint = { skin = c(140, 138, 128), cloth = c(140, 138, 128) }, strength = 3.4 },
		tone = true,
	},
	-- the first runner (a torn open shirt, bare shins): OUT of the game since the same day, its hair and collar are of our time
	dead_runner = {
		from = "dead_runner_v1",
		type = "undead_runner",
		carriage = "undead_runner",
		curl = { 26, 36, 28 },
		bake = {
			glow = 0.0155,
			keep = 0.34,
			keepAll = true,
			eyes = { Vector3.new(0.103, 0.163, -0.207), Vector3.new(-0.109, 0.166, -0.196) },
			socket = 0.05,
			mouth = { -0.16, 0.02 },
		},
		wear = { tint = { skin = c(120, 119, 110), cloth = c(134, 131, 121) }, strength = 3.4 },
		tone = true,
	},
	-- the man at arms: a kettle hat, torn mail over a gambeson. He had a spear for a day; the developer wants nothing long in
	-- the hands of the dead (2026-12-26)
	dead_spearman = {
		from = "dead_guard_v1",
		type = "undead_spearman",
		carriage = "undead_spearman",
		bake = {
			glow = 0.0155,
			metal = true,
			eyes = { Vector3.new(0.112, 0.165, -0.212), Vector3.new(-0.104, 0.168, -0.212) },
			socket = 0.075,
			mouth = { -0.2, 0.01 },
		},
		wear = { tint = DEAD, strength = 3.4 },
	},
	-- the one from the fire: soot in every crease, a scorched tunic, bare arms
	dead_burned = {
		from = "dead_burned_v1",
		type = "undead_shambler",
		carriage = "undead_shambler",
		bake = { glow = 0.0155 },
		wear = { tint = DEAD, strength = 3.4 },
		bare = { "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm" },
	},
	-- one of the household guard: a bare skull over a rolled neckcloth, a grey surcoat, a padded coat gone to rags
	dead_guard = {
		from = "dead_sentinel_v1",
		type = "undead_shambler",
		carriage = "undead_shambler",
		bake = { glow = 0.0155, keep = 0.5 },
		wear = { tint = { skin = c(158, 154, 142), RightHand = c(150, 147, 136), LeftHand = c(150, 147, 136), cloth = c(170, 167, 160) }, strength = 3.4 },
	},
	-- the gravedigger: a very big man, sleeves rolled, a leather apron to the shins, a rope for a belt. No spade: his fists
	dead_gravedigger = {
		from = "dead_gravedigger_v2",
		type = "undead_brute_heavy",
		carriage = "undead_brute_heavy",
		scale = 1.2,
		curl = { 30, 42, 32 },
		bake = { glow = 0.0155, keep = 0.42 },
		wear = { tint = { skin = c(150, 148, 138), RightHand = c(138, 136, 126), LeftHand = c(138, 136, 126), cloth = c(158, 153, 144) }, strength = 3.4 },
		bare = { "RightLowerArm", "LeftLowerArm" },
	},
	-- the hollow knight: plain old plate from the throat to the toes, an open sallet with a skull in it. No sword: his fists
	-- are iron
	dead_knight = {
		from = "dead_knight_v1",
		type = "undead_knight",
		carriage = "undead_knight",
		scale = 1.08,
		curl = { 30, 42, 32 },
		bake = { glow = 0.0155, metal = "all", keep = 0.6 },
		wear = { tint = { skin = c(150, 150, 146), cloth = c(150, 150, 148) }, strength = 3.4 },
	},
	--======================================================================
	-- THE LEADERS (2026-12-26). Nothing in their hands, nothing sticking out of them. The King is a CANDIDATE: the developer has
	-- not chosen him yet (configs/Enemies still names the old body, which his fight takes apart piece by piece)
	--======================================================================
	-- the Doctor: a big man in a grey smock and a butcher's apron, the leather beak and the wide hat of his first body
	-- (2026-12-27)
	dead_doctor = {
		from = "dead_doctor_v2",
		type = "plague_doctor",
		carriage = "undead_shambler",
		scale = 1.15,
		bake = { blind = true, eyes = { Vector3.new(0.151, 0.116, -0.24), Vector3.new(-0.152, 0.13, -0.24) }, socket = 0.13, keep = 0.55 },
		wear = { tint = { skin = c(150, 146, 138), cloth = c(134, 134, 132) } },
		arm = function(m: Model)
			return Cast.beak(m)
		end,
	},
	dead_king = {
		from = "dead_king_v3",
		type = "the_king",
		carriage = "undead_shambler",
		scale = 1.15,
		bake = { glow = 0.0155, eyes = { Vector3.new(0.137, 0.112, -0.3), Vector3.new(-0.17, 0.126, -0.307) }, socket = 0.1, keep = 0.55, metal = "all" },
		wear = { tint = { skin = c(150, 148, 144), cloth = c(132, 126, 126), RightUpperLeg = c(172, 132, 128), LeftUpperLeg = c(172, 132, 128), LowerTorso = c(160, 132, 128) }, strength = 3.4 },
	},
	-- the Huntsman: tall and thin, a torn leather hood and cape over a wool coat, long bare hands; in the hood the skull of a
	-- stag with its antlers (back since 2026-12-27; the spear and the horn of the older body stay gone)
	dead_huntsman = {
		from = "dead_huntsman_v3",
		type = "the_huntsman",
		carriage = "undead_shambler",
		scale = 1.32, -- nearly eight studs: he is seen over the bushes
		double = { "Head", "UpperTorso" }, -- the inside of his hood
		bake = { glow = 0.019, eyes = { Vector3.new(0.122, 0.04, -0.37), Vector3.new(-0.16, 0.044, -0.337) }, socket = 0.1, keep = 0.5, keepAll = true },
		wear = { tint = { skin = c(138, 134, 124), cloth = c(134, 132, 126) }, strength = 3.4 },
		arm = function(m: Model)
			return Cast.stag(m)
		end,
	},
	--======================================================================
	-- THE LIVING: people of the castle who were cured, or never died. (Domain/LivingBody gives each a tone of skin.)
	--======================================================================
	-- a man of about thirty-five, tired: a brown beard, a brown tunic over a linen shirt
	living_man = {
		from = "living_villager_v1",
		type = "undead_shambler",
		carriage = "undead_shambler",
		living = true,
		bake = { living = true, keep = 0.86 },
		wear = { tint = LIVING },
	},
	-- a woman of about thirty-five: a linen coif, a grey-brown wool tunic over leggings, ankle boots
	living_woman = {
		from = "living_woman_v1",
		type = "undead_shambler",
		carriage = "undead_shambler",
		living = true,
		bake = { living = true, keep = 0.86 },
		wear = { tint = LIVING },
	},
	-- one of the wall's archers who came back: young, a quilted coat, a bow and a quiver
	living_archer = {
		from = "living_archer_v1",
		type = "undead_archer",
		carriage = "undead_archer",
		living = true,
		grip = { Left = 0.085, Right = 0.035 },
		bake = {
			living = true,
			keep = 0.86,
			-- a spot of gold was painted on the back of his coat: the coat's own colour over it
			cloth = function(r: number, g: number, b: number): (number, number, number)
				local w = math.clamp((g - b - 38) / 20, 0, 1)
				return r + (60 - r) * w, g + (56 - g) * w, b + (58 - b) * w
			end,
		},
		wear = { tint = LIVING },
		arm = function(m: Model)
			local a, b = Cast.bow(m, (ServerStorage :: any).Assets.Undead.undead_archer, {
				left = Vector3.new(0.35, 1.62, -1.72),
				right = Vector3.new(0.6, 1.72, -0.68),
				up = Vector3.new(0.2, 1, 0),
				rest = 0.2,
				poles = { Left = Vector3.new(-0.9, -0.7, 0.2), Right = Vector3.new(1, -0.15, 0.6) },
				quiver = CFrame.new(0, 0, -0.12),
				quiverScale = 0.82,
			})
			return ("fists off by %.3f and %.3f"):format(a, b)
		end,
	},
	-- the King as he was, for the opening scene: a gaunt old man, a grey beard, long hair, a dark burgundy coat to the
	-- knees, bare hands. (No cloak, no fur, no sceptre: the older body was forty pieces and looked it.)
	living_king = {
		from = "living_king_v2",
		type = "the_king",
		carriage = "undead_shambler",
		living = true,
		scale = 1.12,
		bake = {
			living = true,
			keep = 0.9,
			-- his hair came out of the painter pink: steel grey, down the back of the head and over the shoulders
			paint = function(part: string, at: Vector3, r: number, g: number, b: number): (number, number, number)
				local w = 0
				if part == "Head" then
					w = math.clamp((at.Z + 0.02) / 0.08, 0, 1) * math.clamp((r - b - 4) / 12, 0, 1)
				elseif part == "UpperTorso" and at.Y > -0.2 and math.abs(at.X) < 0.36 then
					-- (the ends of it lie on the back of the coat, and are part of the coat's piece: what stands out of the back)
					w = math.clamp((at.Z - (0.365 - 0.25 * at.X * at.X - math.max(0, at.Y - 0.05) * 0.7)) / 0.012, 0, 1)
					if at.Y > 0.03 and at.Z > 0.05 then
						w = math.max(w, math.clamp((r - 92) / 20, 0, 1)) -- (and beside the neck, by its colour)
					end
				end
				if w == 0 then
					return r, g, b
				end
				local l = 0.3 * r + 0.55 * g + 0.15 * b
				l = if part == "Head" then l * 0.82 else 38 + l * 0.52
				return r + (l * 1.0 - r) * w, g + (l * 0.985 - g) * w, b + (l * 0.96 - b) * w
			end,
		},
		wear = { tint = { skin = c(216, 202, 192), cloth = c(214, 206, 200) } },
		arm = function(m: Model)
			return Cast.crown(m, Vector3.new(0, 0.335, 0.004), Vector3.new(1.06, 0.3, 0.98))
		end,
	},
	-- the scribe: an old man, a white beard, a black wool cap, a long dark gown
	living_scribe = {
		from = "living_scribe_v1",
		type = "undead_scribe",
		carriage = "undead_scribe",
		living = true,
		curl = { Right = { 40, 44, 26 }, Left = { 16, 22, 16 } }, -- the right one holds a quill
		bake = { living = true, keep = 0.86 },
		wear = { tint = LIVING },
		arm = function(m: Model)
			return Cast.quill(m, (ServerStorage :: any).Assets.Undead.undead_scribe)
		end,
	},
	-- the wall's archer: a skull with its jaw open, a sleeveless quilted coat, bracers, one bare foot
	dead_archer = {
		from = "dead_archer_v1",
		type = "undead_archer",
		carriage = "undead_archer",
		grip = { Left = 0.085, Right = 0.035 },
		bake = {
			glow = 0.0155,
			keep = 0.42,
			eyes = { Vector3.new(0.1, 0.145, -0.21), Vector3.new(-0.111, 0.145, -0.209) },
			socket = 0.07,
			mouth = { -0.2, 0.06 },
		},
		-- (the quilted coat came out the colour of straw: as dirty as the clothes of the others now)
		wear = { tint = { skin = c(132, 130, 122), RightHand = c(140, 139, 130), LeftHand = c(140, 139, 130), cloth = c(150, 146, 136), UpperTorso = c(84, 81, 78), LowerTorso = c(84, 81, 78), RightUpperLeg = c(98, 95, 90), LeftUpperLeg = c(98, 95, 90) }, strength = 3.4 },
		bare = { "RightUpperArm", "LeftUpperArm" },
		arm = function(m: Model)
			local a, b = Cast.bow(m, (ServerStorage :: any).Assets.Undead.undead_archer, {
				left = Vector3.new(0.35, 1.62, -2.2),
				right = Vector3.new(0.62, 1.72, -0.75),
				up = Vector3.new(0.2, 1, 0),
				rest = 0.2,
				poles = { Left = Vector3.new(-0.9, -0.7, 0.2), Right = Vector3.new(1, -0.15, 0.6) },
				quiver = CFrame.new(0, 0, -0.12),
				quiverScale = 0.82,
			})
			return ("fists off by %.3f and %.3f"):format(a, b)
		end,
	},
} :: { [string]: any }

-- the ids of every picture, once painted and uploaded: part -> { color, rough, metal, glow }
Cast.PICTURES = require(script.Parent.Pictures) :: { [string]: { [string]: { [string]: string } } }

local function make(name: string): (Model, string)
	local r = Cast.RECIPE[name]
	assert(r, "no such body: " .. name)
	local assets = (ServerStorage :: any).Assets
	local m = OneBody.make(assets.ZombieCandidates[r.from], {
		name = name,
		type = r.type,
		carriage = assets.Undead[r.carriage],
		scale = r.scale or 1,
		curl = r.curl,
		grip = r.grip,
		hang = r.grip == nil, -- nothing in its hands: they hang
		upright = r.living,
	})
	local old = assets.Undead:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	if r.tone then
		m:SetAttribute("OneTone", true)
	end
	for _, part in r.bare or {} do
		(m :: any)[part]:SetAttribute("Bare", true)
	end
	for _, part in r.double or {} do
		(m :: any)[part].DoubleSided = true
	end
	m.Parent = assets.Undead
	return m, if r.arm then r.arm(m) else ""
end

function Cast.build(name: string, upload: boolean?): (string, any)
	local r = Cast.RECIPE[name]
	local m, said = make(name)
	if upload then
		table.clear(Skin.last)
		local report = Skin.bake(m, r.bake)
		return said .. "\n" .. report, Skin.wear(m, name, r.wear)
	end
	local ids = Cast.PICTURES[name]
	assert(ids, name .. " has not been painted yet: Cast.build(name, true)")
	Skin.dress(m, ids, r.wear)
	return said, ids
end

function Cast.preview(name: string): (Model, string)
	local r = Cast.RECIPE[name]
	local m, said = make(name)
	table.clear(Skin.last)
	local report = Skin.bake(m, r.bake)
	Skin.wear(m, nil, r.wear)
	return m, said .. "\n" .. report
end

-- The body alone, in the pictures its maker painted (to look at a stance or a grip: quick).
Cast.make = make

return Cast
