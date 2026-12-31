--[[
	BuildNurse — run in the Studio of the FORGOTTEN LANDS place, in EDIT MODE.
	Makes the body of the Nurse of the Pest House (docs/systems/PestHouse.md): the last woman who went in to the sick. One more master
	in `ServerStorage.Assets.Undead`, named `dead_nurse` (what `configs/Enemies.the_nurse.Body` names). May be run again.

	NOTHING NEW IS UPLOADED. She is put together from what is on the shelf:
	  * `Undead.dead_starved`, the thinnest of the dead, gives her bones, her two long hands and the shape of a face. It is made half as
	    tall again, set upright, and its shoulders are drawn in: a head and a half taller than a man and narrower than one.
	  * HER FACE is that head WITHOUT its painted skin, in the colour of linen: a face under a cloth that is drawn tight. No eyes, no
	    mouth, only where they would be. Before it hangs a second, thin veil that lets it be guessed.
	  * THE CLOTH is the zombies' own (`BodyKit`): the coat is her bodice, the cloak in long folds is her gown and her veil, the hood is
	    the cloth about her face and neck, the ragged jerkin is her apron.

	SHE STANDS STILL. Her joints are seated so that a body nobody poses is already she: upright, the head a little bowed, the hands laid
	one over the other. The gown goes a hand's breadth INTO the floor all round, so there are no feet to be seen and the hem never stirs
	(she does not walk: Server/World/Trial/Nurse moves the whole of her, Client/Controllers/NurseController turns her face).

	`Sole` (an attribute): how high her root is over the floor she stands on; her box says nothing of it, the gown is longer than she is.

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ArmIK = require(ReplicatedStorage.Shared.Anim.ArmIK)
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local Springs = require(ReplicatedStorage.Shared.Anim.Springs)

local V3 = Vector3.new
local rad = math.rad

local NAME, FROM, FACE = "dead_nurse", "dead_starved", "living_woman"
local TALL = 8.4 -- from the floor to the top of the veil (configs/PestHouse.Nurse.Height)
local SCALE = 1.4
local HEAD = 1.22 -- her head against a common one: small, for one so tall
local NARROW = 0.74 -- her shoulders against those of the body she is made of
local SOLE = 3.6 -- her root over the floor
local HIPS = 4.47 -- the joint of the hips' part over the floor
local BOW = 7 -- degrees her head is bent

-- Everything below is in HER space: x to her right, y up from the floor, -z the way she looks.
local TONE = {
	veil = Color3.fromRGB(196, 188, 170),
	face = Color3.fromRGB(158, 149, 132),
	wimple = Color3.fromRGB(172, 163, 145),
	apron = Color3.fromRGB(168, 160, 142),
	gown = Color3.fromRGB(66, 66, 72),
}

type Piece = { name: string, kit: string, host: string, size: Vector3, at: Vector3, turn: Vector3?, tone: string, see: number? }
local PIECES: { Piece } = {
	-- the gown: the coat, its closed side before her, and under it four falls of cloth from the waist into the floor
	{ name = "Gown", kit = "coat", host = "UpperTorso", size = V3(1.95, 8.5, 1.4), at = V3(0, 2.32, 0.02), tone = "gown" },
	{ name = "GownFront", kit = "cloak", host = "LowerTorso", size = V3(1.5, 8.4, 0.8), at = V3(0, 0.35, -0.34), turn = V3(3, 0, 0), tone = "gown" },
	{ name = "GownBack", kit = "cloak", host = "LowerTorso", size = V3(1.6, 8.4, 0.8), at = V3(0, 0.35, 0.36), turn = V3(3, 180, 0), tone = "gown" },
	{ name = "GownRight", kit = "cloak", host = "LowerTorso", size = V3(1.2, 8.4, 0.7), at = V3(0.48, 0.35, 0.02), turn = V3(3, -90, 0), tone = "gown" },
	{ name = "GownLeft", kit = "cloak", host = "LowerTorso", size = V3(1.2, 8.4, 0.7), at = V3(-0.48, 0.35, 0.02), turn = V3(3, 90, 0), tone = "gown" },
	-- the apron, from the breast nearly to the floor
	{ name = "Apron", kit = "tabard", host = "LowerTorso", size = V3(0.98, 5.7, 0.14), at = V3(0, 3.55, -0.7), turn = V3(3.4, 0, 0), tone = "apron" },
	-- the cloth about her neck and face
	{ name = "Wimple", kit = "hood", host = "Head", size = V3(1.7, 1.9, 1.5), at = V3(0, 7.25, 0.1), turn = V3(0, 180, 0), tone = "wimple" },
	-- the long veil: over her head, down her back and over both shoulders; and the thin one before the face
	{ name = "VeilTop", kit = "hood", host = "Head", size = V3(2.0, 2.15, 1.6), at = V3(0, 7.32, 0.17), turn = V3(0, 180, 0), tone = "veil" },
	{ name = "VeilNape", kit = "cloak", host = "Head", size = V3(0.92, 6.4, 0.7), at = V3(0, 4.42, 0.78), turn = V3(1.2, 180, 0), tone = "veil" }, -- (over the tail of the hood)
	{ name = "Veil", kit = "cloak", host = "UpperTorso", size = V3(1.72, 5.7, 1.25), at = V3(0, 3.95, 0.52), turn = V3(3, 180, 0), tone = "veil" },
	{ name = "FaceVeil", kit = "cloak", host = "Head", size = V3(1.06, 3.36, 0.62), at = V3(0, 6.5, -0.42), tone = "veil", see = 0.4 },
}
-- the sleeves go along her arms, from joint to joint: how wide at the shoulder and at the hand
local SLEEVES = { UpperArm = { wide = 0.62, before = -0.14, after = 0.2 }, LowerArm = { wide = 0.66, before = 0.2, after = 0.12 } }

local HANDS = {
	-- the wrist, the way the fingers point, the way the palm looks, the way the elbow points
	Right = { at = V3(0.3, 4.62, -1.12), fingers = V3(-0.8, -0.55, -0.12), palm = V3(0, 0.05, 1), elbow = V3(0.55, -1, 0.6) },
	Left = { at = V3(-0.26, 4.72, -0.98), fingers = V3(0.82, -0.52, -0.1), palm = V3(0, 0.05, 1), elbow = V3(-0.55, -1, 0.6) },
}

local undead = ServerStorage.Assets:FindFirstChild("Undead")
assert(undead, "ServerStorage.Assets.Undead is not there")
local source = undead:FindFirstChild(FROM)
assert(source and source:IsA("Model"), FROM .. " is not there")
local kit = ServerStorage.Assets:FindFirstChild("BodyKit")
assert(kit, "ServerStorage.Assets.BodyKit is not there (tools/zombie)")

local LINEN = if MaterialService:FindFirstChild("TLK_OldLinen", true) then "TLK_OldLinen" else ""
local WOOL = if MaterialService:FindFirstChild("TLK_OldWool", true) then "TLK_OldWool" else LINEN

local recording = ChangeHistoryService:TryBeginRecording("BuildNurse")

local old = undead:FindFirstChild(NAME)
if old then
	old:Destroy()
end
local model = source:Clone()
model.Name = NAME
model:SetAttribute("Type", "the_nurse")
model:SetAttribute("BodyOf", FROM)
model:SetAttribute("OneTone", nil)
model:SetAttribute("Sole", SOLE)
model:ScaleTo(SCALE)

local function limb(name: string): BasePart
	local p = model:FindFirstChild(name)
	assert(p and p:IsA("BasePart"), "no " .. name)
	return p
end
local function jointOf(name: string): Motor6D
	local j = limb(name):FindFirstChild(ClipPlayer.JOINTS[name])
	assert(j and j:IsA("Motor6D"), "no joint in " .. name)
	return j
end

--==========================================================================
-- 1. Upright: every joint is seated anew, so that "at rest" is how she stands
--==========================================================================
-- (a part of this body stands straight when it is not turned: tools/zombie/OneBody; its stoop is all in the seats)
for name in ClipPlayer.JOINTS do
	local j = jointOf(name)
	if not string.find(name, "Arm") and not string.find(name, "Hand") then
		j.C0 = CFrame.new(j.C0.Position)
		j.C1 = CFrame.new(j.C1.Position)
	end
end
local root = limb("HumanoidRootPart")
root.Size = V3(1.6, SOLE * 2, 1.2)
jointOf("LowerTorso").C0 = CFrame.new(0, HIPS - SOLE, 0)
do -- another's head on them
	local woman = undead:FindFirstChild(FACE)
	local theirs = woman and woman:FindFirstChild("Head")
	assert(theirs and theirs:IsA("MeshPart"), FACE .. " has no head")
	local was, seat = limb("Head"), jointOf("Head").C0
	local lone = Instance.new("Model")
	local now = theirs:Clone()
	now.Parent = lone
	lone:ScaleTo(HEAD) -- (its bone goes with it)
	now:SetAttribute("BodyOf", FACE)
	now.TextureID = ""
	was:Destroy()
	now.Parent = model
	lone:Destroy()
	local neck = jointOf("Head")
	neck.Part0, neck.Part1 = limb("UpperTorso"), now
	neck.C0 = seat
	neck.C1 = CFrame.new(neck.C1.Position) * CFrame.Angles(rad(BOW), 0, 0) -- (the seat is turned back: the head goes forward)
end
local middle = jointOf("UpperTorso").C1.Position.X
for _, side in { "Right", "Left" } do
	local j = jointOf(side .. "UpperArm")
	local p = j.C0.Position
	j.C0 = CFrame.new(middle + (p.X - middle) * NARROW, p.Y, p.Z) * j.C0.Rotation
end

-- the hands, one laid over the other: worked out as the game does it, then written into the seats
local rig = ClipPlayer.rig(model) :: ClipPlayer.Rig
assert(rig, "her body has no whole set of joints")
local pose: { [string]: CFrame } = {}
local floor = CFrame.new(0, -SOLE, 0) -- her space, in her root's
local chest = ClipPlayer.chest(rig, pose)
local reach: { string } = {}
for side, h in HANDS do
	local want = Springs.hand(floor * h.at, h.fingers.Unit, h.palm.Unit) * ClipPlayer.palm(rig, side)
	local off = ArmIK.solve(rig, pose, side, chest:Inverse() * want, chest:VectorToObjectSpace(h.elbow), 0.5)
	table.insert(reach, ("%s %.2f"):format(side, off))
end
for name, turned in pose do
	local j = jointOf(name)
	j.C1 = j.C1 * turned:Inverse()
end

-- the parts themselves go where their joints now say (nothing moves them in the store)
local function settle(from: BasePart)
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 == from and d.Part1 then
			d.Part1.CFrame = from.CFrame * d.C0 * d.C1:Inverse()
			settle(d.Part1)
		end
	end
end
model.Parent = workspace
root.CFrame = CFrame.new(0, 200 + SOLE, 0)
settle(root)
local here = CFrame.new(0, 200, 0) -- her space, in the world while she is made

--==========================================================================
-- 2. What of the body is seen: two hands, and a face of cloth
--==========================================================================
for _, d in model:GetDescendants() do
	if d:IsA("BasePart") and d.Parent == model then
		local hand = d.Name == "RightHand" or d.Name == "LeftHand"
		if d.Name ~= "Head" and not hand then
			d.Transparency = 1
			d.CastShadow = false
		end
		if not hand then
			for _, look in d:GetChildren() do
				if look:IsA("SurfaceAppearance") then
					look:Destroy()
				end
			end
		end
	end
end
local head = limb("Head")
head.Color = TONE.face
head.Material = Enum.Material.Fabric
head.MaterialVariant = LINEN

--==========================================================================
-- 3. The cloth
--==========================================================================
local function weld(host: BasePart, p: BasePart)
	p.Anchored = false
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Massless = true
	local w = Instance.new("Weld")
	w.Name = "Sewn"
	w.Part0, w.Part1 = host, p
	w.C0 = host.CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
end
local count = 0
for _, q in PIECES do
	local shape = kit:FindFirstChild(q.kit)
	assert(shape and shape:IsA("MeshPart"), "BodyKit." .. q.kit .. " is not there")
	local p = shape:Clone()
	local turn = q.turn or Vector3.zero
	p.Name = q.name
	p:SetAttribute("Cut", "Body_" .. q.kit) -- (for the offline camera: which of our meshes this is, tools/luau/shapes.js)
	p.Size = q.size
	p.CFrame = here * CFrame.new(q.at) * CFrame.Angles(0, rad(turn.Y), 0) * CFrame.Angles(rad(turn.X), 0, rad(turn.Z))
	p.Color = TONE[q.tone]
	p.Material = Enum.Material.Fabric
	p.MaterialVariant = if q.tone == "gown" then WOOL else LINEN
	p.Transparency = q.see or 0
	p.CastShadow = q.see == nil
	p:SetAttribute("Sheer", if q.see then true else nil)
	p.Parent = model
	weld(limb(q.host), p)
	count += 1
end

-- the sleeves
for _, side in { "Right", "Left" } do
	local arm, fore, hand = limb(side .. "UpperArm"), limb(side .. "LowerArm"), limb(side .. "Hand")
	local shoulder = (limb("UpperTorso").CFrame * jointOf(side .. "UpperArm").C0).Position
	local elbow = (arm.CFrame * jointOf(side .. "LowerArm").C0).Position
	local wrist = (fore.CFrame * jointOf(side .. "Hand").C0).Position
	for name, ends in { UpperArm = { shoulder, elbow }, LowerArm = { elbow, wrist } } do
		local s = SLEEVES[name]
		local way = (ends[2] - ends[1]).Unit
		local a, b = ends[1] - way * s.before, ends[2] + way * s.after
		local p = (kit:FindFirstChild(if name == "UpperArm" then "sleeve" else "sleeve_low") :: MeshPart):Clone()
		p.Name = side .. name .. "Sleeve"
		p:SetAttribute("Cut", if name == "UpperArm" then "Body_sleeve" else "Body_sleeve_low")
		p.Size = V3((b - a).Magnitude, s.wide, s.wide)
		p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, rad(if side == "Right" then 90 else -90), 0)
		p.Color = TONE.gown
		p.Material = Enum.Material.Fabric
		p.MaterialVariant = WOOL
		p.Parent = model
		weld(if name == "UpperArm" then arm else fore, p)
		count += 1
	end
	hand:SetAttribute("Bare", true)
end

--==========================================================================
-- 4. Into the store
--==========================================================================
model:PivotTo(CFrame.new(0, SOLE, 0))
model.Parent = undead
local box, size = model:GetBoundingBox()
local top = box.Position.Y + size.Y / 2
local report = ("dead_nurse in Assets.Undead: %.2f high over the floor (asked: %.1f), %d pieces of cloth, hands off by %s"):format(top, TALL, count, table.concat(reach, ", "))
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return report
