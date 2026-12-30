--!strict
--[[
	Walkers (the opening scene, 2026-12-25)
	The people and the dead of the opening scene: who walks, how they carry what is in their hands, how the King comes down
	to the well. Everything is worked out live from where the scene says a body is: the legs, the back and the head by
	Shared/Anim/ZombieMotion (planted feet, "living" for people), the hands by ArmIK on top of it.

	A walker is a Model whose HumanoidRootPart is anchored and stands `sole` studs over the ground. `Walkers.step(w, dt, at,
	ground)` puts it at `at` (the root's frame in the world) and writes its joints.

	Location: ReplicatedStorage.Shared.Opening.Walkers (client only; used by Shared/Opening/Stage). It is in Shared because
	it is a library of poses like Shared/Anim, not a controller: nothing boots it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anim = ReplicatedStorage.Shared.Anim
local ArmIK = require(Anim.ArmIK)
local ClipPlayer = require(Anim.ClipPlayer)
local Springs = require(Anim.Springs)
local ZombieMotion = require(Anim.ZombieMotion)

local Walkers = {}

type Pose = { [string]: CFrame }
type Ground = (Vector3) -> number?

-- Where a hand is led, all of it in the world: the wrist, the way the fingers point, the way the palm looks. `weight` 0..1.
export type Reach = { at: Vector3, fingers: Vector3, palm: Vector3, elbow: Vector3?, weight: number }

export type Walker = {
	model: Model,
	root: BasePart,
	rig: ClipPlayer.Rig,
	motion: ZombieMotion.Motion,
	pose: Pose,
	carry: string, -- what is in the hands: "spear", "sword", "bow", "none", "arms" (as the body was built: the armed dead)
	sole: number, -- the root's height over the ground
	axis: Vector3,
	fist: Vector3,
	k: number, -- the length of an arm against a common one
	seed: number,
	hands: { [string]: Reach }, -- "Right", "Left": a hand that is led somewhere (the King's, over the light)
	open: { [string]: number }?, -- the fingers of a body that has them: -1 spread, 0 as they hang, 1 a fist
	bow: number, -- degrees the back is bent forward, on top of the walk
	look: Vector3?, -- what the head turns to (world)
	landed: number,
}

local function vector(model: Model, name: string, or_: Vector3): Vector3
	local v = model:GetAttribute(name)
	return if typeof(v) == "Vector3" then v else or_
end

-- Makes a walker of a body already in the world. Nil when it has no whole set of joints.
function Walkers.new(model: Model, kind: string, carry: string, seed: number): Walker?
	local root = model:FindFirstChild("HumanoidRootPart")
	local rig = ClipPlayer.rig(model)
	if not (root and root:IsA("BasePart") and rig and rig.complete) then
		return nil
	end
	root.Anchored = true
	local a0, a1 = rig.a0, rig.a1
	-- how high the root stands: the length of the legs, the joint of the hips and the foot under the ankle
	local foot = model:FindFirstChild("RightFoot") :: BasePart
	local hips = ClipPlayer.link(rig, {}, "LowerTorso") * a0.RightUpperLeg.Position
	local leg = (a0.RightLowerLeg.Position - a1.RightUpperLeg.Position).Magnitude + (a0.RightFoot.Position - a1.RightLowerLeg.Position).Magnitude
	local sole = leg + a1.RightFoot.Position.Y + foot.Size.Y / 2 - hips.Y
	local motion = ZombieMotion.new(rig, root, kind, 1 + math.floor(seed) % 6, seed)
	if model:GetAttribute("OneBody") then
		sole = motion.ground -- a body of one skin says itself where its soles are
	end
	motion.ground = sole
	return {
		model = model,
		root = root,
		rig = rig,
		motion = motion,
		pose = {},
		carry = carry,
		sole = sole,
		axis = vector(model, "Axis", Vector3.new(-1, 0, 0)),
		fist = vector(model, "Fist", Vector3.new(0, -0.25, 0.15)),
		k = Walkers.reach(rig),
		seed = seed,
		hands = {},
		open = nil,
		bow = 0,
		look = nil,
		landed = 0,
	}
end

-- a hand that holds a tool: the fist at `at`, the tool's business end toward `along`, the forearm coming from `forearm`
local function grip(w: Walker, at: Vector3, along: Vector3, forearm: Vector3): CFrame
	local function frame(x: Vector3, y: Vector3): CFrame
		x = x.Unit
		y = (y - x * y:Dot(x)).Unit
		return CFrame.fromMatrix(Vector3.zero, x, y)
	end
	return CFrame.new(at) * frame(along, forearm) * frame(w.axis, Vector3.yAxis):Inverse() * CFrame.new(-w.fist)
end

-- puts a hand where it should be; everything in the ROOT's space
local function hand(w: Walker, chest: CFrame, side: string, cf: CFrame, elbow: Vector3)
	local inverse = chest:Inverse()
	ArmIK.solve(w.rig, w.pose, side, inverse * cf, (inverse:VectorToWorldSpace(elbow)))
end

--[[
	Leads the hands of `rig` where `hands` says (all in the world), on top of the pose it has. `root`: where the body's root is;
	`k`: the length of its arms against a common one. (Also for the bodies that frighten: Shared/Fear/Shades.)
]]
function Walkers.lead(rig: ClipPlayer.Rig, pose: Pose, root: CFrame, k: number, hands: { [string]: Reach })
	local chest: CFrame? = nil
	for side, r in hands do
		if r.weight > 0.001 then
			local c = chest or ClipPlayer.chest(rig, pose)
			chest = c
			local shoulder = c * rig.a0[side .. "UpperArm"].Position
			local way = root:PointToObjectSpace(r.at) - shoulder
			local at = shoulder + way.Unit * math.min(way.Magnitude, 2.02 * k) -- (never a quite straight arm)
			local now = c * ClipPlayer.hand(rig, pose, side)
			local want = Springs.hand(at, root:VectorToObjectSpace(r.fingers), root:VectorToObjectSpace(r.palm)) * ClipPlayer.palm(rig, side)
			local out = if side == "Right" then 1 else -1
			local inverse = c:Inverse()
			ArmIK.solve(rig, pose, side, inverse * now:Lerp(want, r.weight), (inverse:VectorToWorldSpace(r.elbow or Vector3.new(0.8 * out, -0.7, 0.2))))
		end
	end
end

-- The length of its arms, against a common one.
function Walkers.reach(rig: ClipPlayer.Rig): number
	local a0, a1 = rig.a0, rig.a1
	return ((a0.RightLowerArm.Position - a1.RightUpperArm.Position).Magnitude + (a0.RightHand.Position - a1.RightLowerArm.Position).Magnitude) / 2.15
end

local function arms(w: Walker)
	if w.carry == "arms" then
		return
	end
	local rig, pose, k = w.rig, w.pose, w.k
	ZombieMotion.hang(w.motion, rig, pose)
	local chest = ClipPlayer.chest(rig, pose)
	-- the hands go with the chest, but the tool stays as upright as a man keeps it: half the chest's turn
	local lean = CFrame.new(chest.Position) * CFrame.identity:Lerp(chest.Rotation, 0.5)
	local function by(side: string, x: number, y: number, z: number): Vector3
		local s = if side == "Right" then 1 else -1
		return chest * rig.a0[side .. "UpperArm"].Position + lean:VectorToWorldSpace(Vector3.new(x * s, y, z) * k)
	end
	if w.carry == "spear" then
		-- over the shoulder, its butt before the thigh
		hand(w, chest, "Right", grip(w, by("Right", 0.12, -0.66, -0.88), Vector3.new(0.05, 0.93, 0.36), Vector3.new(0.2, -0.75, 0.6)), Vector3.new(0.7, -0.7, 0.4))
	elseif w.carry == "sword" then
		hand(w, chest, "Right", grip(w, by("Right", 0.10, -0.94, -0.84), Vector3.new(0.12, 0.80, 0.58), Vector3.new(0.15, -0.75, 0.6)), Vector3.new(0.7, -0.6, 0.5))
		hand(w, chest, "Left", Springs.hand(by("Left", 0.02, -1.12, -1.02), Vector3.new(0.62, 0.08, -0.78), Vector3.new(0.7, -0.35, 0.5)) * ClipPlayer.palm(rig, "Left"), Vector3.new(-0.7, -0.5, 0.5))
	elseif w.carry == "upright" then
		-- the player's own way: the blade straight up before the right shoulder, beside the face; the left arm swings
		hand(w, chest, "Right", grip(w, by("Right", 0.22, -0.62, -0.92), Vector3.new(0.10, 0.98, 0.16), Vector3.new(0.12, -0.8, 0.55)), Vector3.new(0.75, -0.7, 0.35))
	elseif w.carry == "bow" then
		hand(w, chest, "Left", grip(w, by("Left", 0.16, -1.62, -0.34), Vector3.new(0.02, 0.36, -0.93), Vector3.new(-0.05, 0.95, 0.3)), Vector3.new(-0.6, -0.4, 0.7))
	end
	Walkers.lead(rig, pose, w.root.CFrame, k, w.hands)
end

function Walkers.step(w: Walker, dt: number, at: CFrame, ground: Ground?)
	w.root.CFrame = at
	table.clear(w.pose)
	local m, rig, pose = w.motion, w.rig, w.pose
	ZombieMotion.body(m, pose, dt, at, w.carry == "arms", ground)
	if w.bow ~= 0 then
		pose.UpperTorso = (pose.UpperTorso or CFrame.identity) * CFrame.Angles(math.rad(-w.bow), 0, 0)
	end
	ZombieMotion.look(m, rig, pose, dt, at, w.look, if w.look then 1 else 0)
	ZombieMotion.legs(m, rig, pose, dt, at)
	arms(w)
	ClipPlayer.write(rig, pose)
	if w.open then
		ZombieMotion.fingers(m, rig, dt, w.open)
	end
end

-- The feet that came down since the last time this was asked (for the sound of boots).
function Walkers.steps(w: Walker): number
	local n = w.motion.landed - w.landed
	w.landed = w.motion.landed
	return n
end

-- Out of the picture (still in the world: putting a whole body in and out of it costs a hitch at the cut).
function Walkers.park(w: Walker, at: CFrame)
	w.root.CFrame = at
end

return Walkers
