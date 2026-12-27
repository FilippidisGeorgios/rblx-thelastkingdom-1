--[[
	PoseBody.luau (2026-12-27)

	WHERE  either place, Edit mode.
	RUN    local pose = loadstring(bundle.__Tools.PoseBody.Source)()
	       pose(model, CFrame at the ground under it (-Z the way it looks), { RightShoulder = { x, y, z }, ... })

	Stands an R15 body (Motor6D or AnimationConstraint joints) still in one pose, the way a tailor's dummy is set: joint after
	joint from the root out, each turned by its three angles in degrees (its own axes: x forward and back, y about its length,
	z out to the side) and, if wanted, moved (`{ x, y, z, move = Vector3 }`). Every part is anchored where it comes to lie, so nothing needs to run for
	it afterwards. Its feet are put on the ground, whatever the legs do, unless `Root` has a `move`.

	Made for the woman at the window (area 7) and for the people in the photographs of the album (configs/AlbumFilm).
	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ORDER = {
	"Root", "Waist", "Neck",
	"RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle",
}

return function(model: Model, at: CFrame, pose: { [string]: any }): Model
	local joints: { [string]: any } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			joints[d.Name] = { p0 = d.Part0, p1 = d.Part1, c0 = d.C0, c1 = d.C1 }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			joints[d.Name] = { p0 = d.Attachment0.Parent, p1 = d.Attachment1.Parent, c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame }
		end
	end
	local where: { [BasePart]: CFrame } = {}
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	where[root] = CFrame.new()
	local moved = false
	for _, name in ORDER do
		local j = joints[name]
		if j and where[j.p0] then
			local a = pose[name] or { 0, 0, 0 }
			local turn = CFrame.Angles(0, math.rad(a[2] or 0), 0) * CFrame.Angles(math.rad(a[1] or 0), 0, 0) * CFrame.Angles(0, 0, math.rad(a[3] or 0))
			if a.move then
				turn = CFrame.new(a.move) * turn
				moved = moved or name == "Root"
			end
			where[j.p1] = where[j.p0] * j.c0 * turn * j.c1:Inverse()
		end
	end
	-- whatever else hangs on it (a bow, a crown) goes with the part it was fixed to
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 and where[d.Part0] and not where[d.Part1] then
			where[d.Part1] = where[d.Part0] * d.C0 * d.C1:Inverse()
		elseif (d:IsA("WeldConstraint") or d:IsA("Weld")) and d.Part0 and d.Part1 then
			local a, b = d.Part0, d.Part1
			if where[a] and not where[b] then
				where[b] = where[a] * a.CFrame:ToObjectSpace(b.CFrame)
			elseif where[b] and not where[a] then
				where[a] = where[b] * b.CFrame:ToObjectSpace(a.CFrame)
			end
		end
	end
	local low = math.huge
	for p, cf in where do
		if p ~= root then
			local h = p.Size / 2
			local y = cf.Y - (math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z)
			low = math.min(low, y)
		end
	end
	local base = at * CFrame.new(0, if moved then 0 else -low, 0)
	for p, cf in where do
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CFrame = base * cf
	end
	model.WorldPivot = at
	return model
end
