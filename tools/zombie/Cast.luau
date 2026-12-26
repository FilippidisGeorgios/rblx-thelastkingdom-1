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
	bake       options of Skin.bake                  wear     options of Skin.wear
	bare       pieces that are bare skin besides the head and the hands (Domain/DeadLook reads the attribute)
	tone       true: skin shows on the pieces of its clothes too (a neck, bare legs), so DeadLook turns the whole body by
	           one colour, never the skin and the clothes apart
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
	-- the man at arms: a kettle hat, torn mail over a gambeson, both hands on a spear
	dead_spearman = {
		from = "dead_guard_v1",
		type = "undead_spearman",
		carriage = "undead_spearman",
		grip = { Right = 0.086, Left = 0.082 },
		bake = {
			glow = 0.0155,
			metal = true,
			eyes = { Vector3.new(0.112, 0.165, -0.212), Vector3.new(-0.104, 0.168, -0.212) },
			socket = 0.075,
			mouth = { -0.2, 0.01 },
		},
		wear = { tint = DEAD, strength = 3.4 },
		arm = function(m: Model)
			local a, b = Cast.twoHands(m, "Spear", Vector3.new(0.78, 0.86, -0.12), Vector3.new(-0.3, 0.13, -1), 0.98)
			return ("fists off by %.3f and %.3f"):format(a, b)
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
		wear = { tint = { skin = c(150, 149, 140), RightHand = c(140, 139, 130), LeftHand = c(140, 139, 130), cloth = c(150, 146, 136) }, strength = 3.4 },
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
