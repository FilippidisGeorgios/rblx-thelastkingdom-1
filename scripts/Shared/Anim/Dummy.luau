--!strict
--[[
	Dummy
	Stands an R15 body in any pose without the engine's animation: joint after joint from the root out, each turned by three
	angles. The people of the album's scenes act with it (Shared/Album/Scene).

	A pose is { [joint] = { x, y, z } } in degrees: x forward (+) and back, y about the limb's length, z out to the side; a
	joint may also be moved: { x, y, z, move = Vector3 }. It works on both kinds of body we have: a Motor6D body, and a
	generated one, whose AnimationConstraints are made into Motor6Ds here (they would need the physics to run).

	The joints stay: a body of one skin bends at its shoulders only while its pieces are joined, and tears open there when
	they are laid down one by one. Only the root is anchored.

	Location: ReplicatedStorage.Shared.Anim.Dummy
]]

local Dummy = {}

export type Pose = { [string]: any }
type Joint = { name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame, motor: Motor6D }
export type Body = {
	model: Model,
	root: BasePart,
	joints: { Joint }, -- from the root out
	where: { [BasePart]: CFrame }, -- each limb, seen from the root
	scale: number,
}

Dummy.ORDER = {
	"Root", "Waist", "Neck",
	"RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle",
}

-- Reads a body and takes it over from the engine.
function Dummy.read(model: Model): Body
	local byName: { [string]: Joint } = {}
	local gone: { Instance } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			if table.find(Dummy.ORDER, d.Name) and not byName[d.Name] then
				byName[d.Name] = { name = d.Name, p0 = d.Part0 :: BasePart, p1 = d.Part1 :: BasePart, c0 = d.C0, c1 = d.C1, motor = d }
			end
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			-- (an attachment may sit on a bone of the skin, a collar or a chest, and not on the part itself)
			local a, b = d.Attachment0 :: Attachment, d.Attachment1 :: Attachment
			local p0, p1 = a:FindFirstAncestorWhichIsA("BasePart"), b:FindFirstAncestorWhichIsA("BasePart")
			if p0 and p1 then
				local motor = Instance.new("Motor6D")
				motor.Name = d.Name
				motor.C0, motor.C1 = p0.CFrame:ToObjectSpace(a.WorldCFrame), p1.CFrame:ToObjectSpace(b.WorldCFrame)
				byName[d.Name] = { name = d.Name, p0 = p0, p1 = p1, c0 = motor.C0, c1 = motor.C1, motor = motor }
			end
			table.insert(gone, d)
		elseif d:IsA("BallSocketConstraint") or d:IsA("NoCollisionConstraint") or d:IsA("Humanoid") or d:IsA("RigidConstraint") then
			table.insert(gone, d)
		end
	end
	for _, g in gone do
		g:Destroy()
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			d.Massless = d ~= root
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		end
	end
	local joints: { Joint } = {}
	for _, name in Dummy.ORDER do
		local j = byName[name]
		if j then
			if not j.motor.Parent then
				j.motor.Part0, j.motor.Part1 = j.p0, j.p1
				j.motor.Parent = j.p1
			end
			table.insert(joints, j)
		end
	end
	return { model = model, root = root, joints = joints, where = {}, scale = model:GetScale() }
end

local function angle(v: any, i: number): number
	return if v then v[i] or 0 else 0
end

-- Pose `a` on its way to `b`.
function Dummy.mix(a: Pose, b: Pose, k: number): Pose
	if k <= 0 or a == b then
		return a
	elseif k >= 1 then
		return b
	end
	local out: Pose = {}
	for _, name in Dummy.ORDER do
		local p, q = a[name], b[name]
		if p or q then
			local m0, m1 = if p then p.move else nil, if q then q.move else nil
			out[name] = {
				angle(p, 1) + (angle(q, 1) - angle(p, 1)) * k,
				angle(p, 2) + (angle(q, 2) - angle(p, 2)) * k,
				angle(p, 3) + (angle(q, 3) - angle(p, 3)) * k,
				move = if m0 or m1 then (m0 or Vector3.zero):Lerp(m1 or Vector3.zero, k) else nil,
			}
		end
	end
	return out
end

-- Pose `a` with `b` laid over it (angles added).
function Dummy.add(a: Pose, b: Pose): Pose
	local out: Pose = table.clone(a)
	for name, q in b do
		local p = a[name]
		out[name] = { angle(p, 1) + angle(q, 1), angle(p, 2) + angle(q, 2), angle(p, 3) + angle(q, 3), move = if p then p.move else q.move }
	end
	return out
end

-- keys { { at, pose } } at `t`, each step soft at both ends
function Dummy.keyed(keys: { { any } }, t: number): Pose
	local last = keys[1]
	for i = 2, #keys do
		local k = keys[i]
		if t < k[1] then
			local x = math.clamp((t - last[1]) / math.max(1e-3, k[1] - last[1]), 0, 1)
			return Dummy.mix(last[2], k[2], x * x * (3 - 2 * x))
		end
		last = k
	end
	return last[2]
end

-- One moment of an even walk. `phase` in steps (1 = one step), `long` 0..1 how long the steps are.
function Dummy.walk(phase: number, long: number): Pose
	local s, c = math.sin(phase * math.pi), math.cos(phase * math.pi)
	local bendR, bendL = math.max(0, c), math.max(0, -c)
	return {
		RightHip = { 24 * s * long + 6 * bendR, 0, 0 },
		LeftHip = { -24 * s * long + 6 * bendL, 0, 0 },
		RightKnee = { -(6 + 44 * bendR) * long, 0, 0 },
		LeftKnee = { -(6 + 44 * bendL) * long, 0, 0 },
		RightAnkle = { (4 + 10 * bendR) * long, 0, 0 },
		LeftAnkle = { (4 + 10 * bendL) * long, 0, 0 },
		RightShoulder = { -16 * s * long, 0, 0 },
		LeftShoulder = { 16 * s * long, 0, 0 },
		Waist = { -3 * long, 5 * s * long, 0 },
	}
end

--[[
	Puts the body in `pose` with its feet (or whatever is lowest) on the ground at `at` (-Z the way it looks). `rest` is laid
	under every pose: what this body needs to stand with its arms down. A pose whose Root is moved is not put on the ground:
	`at` is then where the feet of the standing body would be.
]]
function Dummy.set(body: Body, at: CFrame, pose: Pose, rest: Pose?)
	local where = body.where
	table.clear(where)
	where[body.root] = CFrame.identity
	local free = false
	for _, j in body.joints do
		local from = where[j.p0]
		if from then
			local a, r = pose[j.name], if rest then rest[j.name] else nil
			local turn = CFrame.Angles(0, math.rad(angle(a, 2)), 0) * CFrame.Angles(math.rad(angle(a, 1)), 0, 0) * CFrame.Angles(0, 0, math.rad(angle(a, 3)))
			if r then
				turn *= CFrame.Angles(math.rad(angle(r, 1)), math.rad(angle(r, 2)), math.rad(angle(r, 3)))
			end
			if a and a.move then
				turn = CFrame.new(a.move * body.scale) * turn
				free = free or j.name == "Root"
			end
			j.motor.C0 = j.c0 * turn
			where[j.p1] = from * j.c0 * turn * j.c1:Inverse()
		end
	end
	local drop = 0
	if free then
		-- the height it stands at: hip to sole, straight
		drop = -(tonumber(body.model:GetAttribute("Stand")) or 3)
	else
		local low = math.huge
		for _, j in body.joints do
			local p, cf = j.p1, where[j.p1]
			if not cf then
				continue
			end
			local h = p.Size / 2
			if string.find(j.name, "Ankle") or string.find(j.name, "Wrist") then
				-- a foot is as low as its sole
				low = math.min(low, cf.Y - Vector3.new(cf.RightVector.Y * h.X, cf.UpVector.Y * h.Y, cf.LookVector.Y * h.Z).Magnitude)
			elseif string.find(j.name, "Knee") or string.find(j.name, "Hip") then
				-- a knee and a seat as low as the flesh round the joint (the box of a limb reaches far past its joint)
				low = math.min(low, (cf * j.c1).Y - math.min(h.X, h.Z) * (if string.find(j.name, "Hip") then 1.15 else 0.9))
			end
		end
		drop = low
	end
	body.root.CFrame = at * CFrame.new(0, -drop, 0)
end

-- The joint of a limb as it is now, before it turns (-Z the way the body looks), in the world.
function Dummy.socket(body: Body, name: string): CFrame?
	for _, j in body.joints do
		if j.name == name then
			local from = body.where[j.p0]
			return if from then body.root.CFrame * from * j.c0 else nil
		end
	end
	return nil
end

-- Turns one joint again after `set`, in degrees as in a pose. For a joint nothing else hangs on: the neck, once it is known
-- where the head is and what it should look at.
function Dummy.turn(body: Body, name: string, x: number, y: number, z: number)
	for _, j in body.joints do
		local from = body.where[j.p0]
		if j.name == name and from then
			local turn = CFrame.Angles(0, math.rad(y), 0) * CFrame.Angles(math.rad(x), 0, 0) * CFrame.Angles(0, 0, math.rad(z))
			j.motor.C0 = j.c0 * turn
			body.where[j.p1] = from * j.c0 * turn * j.c1:Inverse()
			return
		end
	end
end

-- Where a limb is now (reckoned, not read: the engine moves it a moment later).
function Dummy.limb(body: Body, name: string): CFrame?
	local p = body.model:FindFirstChild(name)
	local at = if p and p:IsA("BasePart") then body.where[p] else nil
	return if at then body.root.CFrame * at else nil
end

return Dummy
