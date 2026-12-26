--[[
	ScribeFilm (2026-12-26): run in EDIT MODE of the Forgotten Lands. The scribe at his desk (Shared/Anim/ScribeMotion), run in
	simulated time and left standing at the moments asked for, side by side, each at a copy of his desk, on a set of its own at
	(0, 3400, 0).

	    local film = loadstring(b.__Tools.ScribeFilm.Source)()
	    return film({ times = { { warm = 2 }, { warm = 9 }, { warm = 3, say = "open" } } })

	    times    one table a body: warm (seconds run first), say (then this gesture, for a second and a half)
	    body     whose body (living_scribe)          at   where he stands, desk space ({ 0, 1.85 })
	    clear    true: take it away
	It returns how far the quill's tip was from where the letters are, and how far the wrist was from where it had to be.
	NOTE: a tool, not game code. Not synced by Rojo.
]]
return function(args)
	local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
	local old = workspace:FindFirstChild("TLK_UndeadFilm")
	if old then
		old:Destroy()
	end
	if args.clear then
		return "gone"
	end
	local shared = RS.Shared.Anim:Clone()
	local ClipPlayer, Scribe = require(shared.ClipPlayer), require(shared.ScribeMotion)
	local folder = Instance.new("Folder")
	folder.Name = "TLK_UndeadFilm"
	folder.Parent = workspace
	local desk = workspace.Gameplay.Battleground.Decorations.Area9.Keep.Interior.Desk
	local gap, n = args.gap or 10, #args.times
	local function slab(size, cf, color, t)
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, cf, color, Enum.Material.SmoothPlastic
		p.Transparency = t or 0
		p.Parent = folder
		return p
	end
	local AT = Vector3.new(0, 3400, 0)
	local mid = AT + Vector3.new(gap * (n - 1) / 2, 0, 0)
	slab(Vector3.new(gap * n + 10, 0.4, 16), CFrame.new(mid - Vector3.new(0, 0.2, 0)), Color3.fromRGB(92, 88, 82))
	slab(Vector3.new(gap * n + 10, 10, 1), CFrame.new(mid + Vector3.new(0, 4.5, 8)), Color3.fromRGB(70, 72, 78))
	for i = 0, n do
		local l = slab(Vector3.one, CFrame.new(AT + Vector3.new(i * gap - gap / 2, 7, -7)), Color3.new(1, 1, 1), 1)
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Parent = 24, 0.8, l
	end
	local out = {}
	for k, spec in args.times do
		local space = CFrame.new(AT + Vector3.new(gap * (k - 1), 0, 0)) -- desk space: he is on +Z of it and looks to -Z
		local copy = desk:Clone()
		local from = desk.DeskFrame.CFrame
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.CFrame = space * from:ToObjectSpace(d.CFrame)
			elseif d:IsA("Light") then
				d.Enabled = true
			end
		end
		copy.Parent = folder
		local body = SS.Assets.Undead[args.body or "living_scribe"]:Clone()
		local link = Instance.new("ObjectValue")
		link.Name, link.Value, link.Parent = "Desk", copy, body
		local root = body.PrimaryPart
		root.Anchored = true
		body.Parent = folder
		local at = args.at or { 0, 1.85 }
		root.CFrame = space * CFrame.new(at[1], 2.5, at[2])
		local rig = ClipPlayer.rig(body)
		local m = Scribe.new(body)
		assert(m, "he has no desk or no quill")
		local pose, t, worst, sum, frames = {}, 0, 0, 0, 0
		local listener = (space * CFrame.new(0.8, 4.9, -6)).Position
		local stop = (spec.warm or 2) + (if spec.say then 1.5 else 0)
		while t < stop do
			if spec.say and t >= (spec.warm or 2) then
				body:SetAttribute("Gesture", spec.say)
			end
			table.clear(pose)
			Scribe.compose(m, rig, pose, 1 / 60, root.CFrame, listener)
			t += 1 / 60
			if t > 1.5 and not spec.say then
				local hand = root.CFrame * ClipPlayer.chest(rig, pose) * ClipPlayer.hand(rig, pose, "Right")
				local miss = ((hand * body.RightHand.QuillTip.CFrame).Position - m.tip).Magnitude
				worst, sum, frames = math.max(worst, miss), sum + miss, frames + 1
			end
		end
		for bone, joint in rig.joints do
			joint.C0 = joint.C0 * (pose[bone] or CFrame.new())
		end
		table.insert(out, ("%d: the tip is off by %.3f on the average, %.2f at the most; he bends %.0f forward, %.0f to his right"):format(k, sum / math.max(frames, 1), worst, math.deg(m.reachF.x), math.deg(m.reachS.x)))
	end
	shared:Destroy()
	return table.concat(out, "\n") .. "\nmid " .. tostring(mid)
end
