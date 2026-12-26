--[[
	CaptiveFilm (2026-12-25): run in EDIT MODE of the Forgotten Lands. The one tied to the chair (Shared/Anim/CaptiveMotion), run in
	simulated time and left standing at the moments asked for, side by side, on a set of its own at (0, 3400, 0).

	    local film = loadstring(b.__Tools.CaptiveFilm.Source)()
	    return film({ face = 200, times = { { warm = 4 }, { strain = 0.6 }, { near = Vector3.new(1, 3, -6) }, { rise = 1.7 } } })

	    face     degrees the chair is turned (the camera looks from +Z... turn it to see the front)
	    times    one table a body: warm (seconds run first), strain (seconds into a try at the ropes), rise (seconds after the last
	             rope), near (where somebody stands, before the chair is -Z), set (attributes), seed
	    kit      a folder of modelled parts to stand in for the plain chair;  measure = true: how wide the body is at each height
	    body     whose body (living_man)
	    clear    true: take it away
	NOTE: a tool, not game code. Not synced by Rojo.
]]
return function(args)
	local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
	local old = workspace:FindFirstChild("TLK_UndeadFilm") if old then old:Destroy() end
	if args.clear then return "gone" end
	local shared = RS.Shared.Anim:Clone()
	local ClipPlayer, Captive = require(shared.ClipPlayer), require(shared.CaptiveMotion)
	local Living = require(game.ServerScriptService.Server.Domain.LivingBody:Clone())
	local folder = Instance.new("Folder") folder.Name = "TLK_UndeadFilm" folder.Parent = workspace
	local AT = Vector3.new(0, 3400, 0)
	local gap, n = args.gap or 6, #args.times
	local function slab(size, cf, color, t) local p = Instance.new("Part") p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, cf, color, Enum.Material.SmoothPlastic p.Transparency = t or 0 p.Parent = folder return p end
	local mid = AT + Vector3.new(gap * (n - 1) / 2, 0, 0)
	slab(Vector3.new(gap * n + 10, 0.4, 16), CFrame.new(mid - Vector3.new(0, 0.2, 0)), Color3.fromRGB(92, 88, 82))
	slab(Vector3.new(gap * n + 10, 9, 1), CFrame.new(mid + Vector3.new(0, 4, 8)), Color3.fromRGB(70, 72, 78))
	for i = 0, n do local l = slab(Vector3.one, CFrame.new(AT + Vector3.new(i * gap - gap / 2, 6.5, -7)), Color3.new(1, 1, 1), 1) local pl = Instance.new("PointLight") pl.Range, pl.Brightness = 20, 0.8 pl.Parent = l end
	local SEAT = args.seat or 1.34
	local clock = 0
	Captive.now = function() return clock end
	local master = SS.Assets.Undead[args.body or "living_man"]
	local out = {}
	for k, spec in args.times do
		local spot = CFrame.new(AT + Vector3.new(gap * (k - 1), 0, 0)) * CFrame.Angles(0, math.rad(args.face or 0), 0)
		local seat = slab(Vector3.new(0.2, 0.2, 0.2), spot * CFrame.new(0, SEAT, 0), Color3.new(1, 0, 0), 1)
		local chairs = SS.Assets.Props:FindFirstChild("PrisonerChair")
		if args.kit then
			for _, p in args.kit:GetChildren() do local c = p:Clone() c.CFrame = spot * CFrame.new(p.Position) * p.CFrame.Rotation c.Anchored = true c.Parent = folder end
		else
			slab(Vector3.new(2.0, 0.14, 1.75), spot * CFrame.new(0, SEAT - 0.07, 0), Color3.fromRGB(120, 90, 60))
			for s = -1, 1, 2 do
				slab(Vector3.new(0.26, 0.15, 1.95), spot * CFrame.new(s * 1.08, SEAT + 0.72, 0.02), Color3.fromRGB(120, 90, 60))
				slab(Vector3.new(0.24, SEAT + 0.65, 0.24), spot * CFrame.new(s * 1.08, (SEAT + 0.65) / 2, -0.80), Color3.fromRGB(110, 80, 52))
				slab(Vector3.new(0.24, 3.6, 0.24), spot * CFrame.new(s * 1.08, 1.8, 0.95), Color3.fromRGB(110, 80, 52))
			end
			slab(Vector3.new(2, 0.6, 0.12), spot * CFrame.new(0, 2.2, 0.95), Color3.fromRGB(120, 90, 60))
			slab(Vector3.new(2, 0.6, 0.12), spot * CFrame.new(0, 3.1, 0.95), Color3.fromRGB(120, 90, 60))
		end
		local copy = master:Clone()
		Living.make(copy, "man")
		for _, d in copy:GetDescendants() do if d:IsA("BasePart") then d.CanCollide = false if d.Name:find("Ladle") or d.Name:find("Cleaver") then d:Destroy() end end end
		local link = Instance.new("ObjectValue") link.Name = "Chair" link.Value = seat link.Parent = copy
		local root = copy.PrimaryPart root.Anchored = true
		copy.Parent = folder
		root.CFrame = spot * CFrame.new(0, 2.5, -Captive.STEP)
		local rig = ClipPlayer.rig(copy)
		local m = Captive.new(copy, rig, spec.seed or 1)
		for a, v in spec.set or {} do copy:SetAttribute(a, v) end
		if spec.strain then m.strain = 0 end
		clock = 0
		if spec.rise then copy:SetAttribute("Loose", 3) end
		local pose = {}
		local warm, t = spec.warm or 2, 0
		local listener = spec.near and (spot * CFrame.new(spec.near)).Position or nil
		while t < warm do table.clear(pose) Captive.compose(m, rig, pose, 1 / 60, root.CFrame, listener) t += 1 / 60 end
		if spec.strain then m.strain = 0 t = 0 while t < spec.strain do table.clear(pose) Captive.compose(m, rig, pose, 1 / 60, root.CFrame, listener) t += 1 / 60 end end
		if spec.rise then copy:SetAttribute("Rise", 0) clock = 0 while clock < spec.rise do table.clear(pose) Captive.compose(m, rig, pose, 1 / 60, root.CFrame, listener) clock += 1 / 60 end end
		for bone, joint in rig.joints do joint.C0 = joint.C0 * (pose[bone] or CFrame.new()) end
		if args.measure then
			task.wait(0.2)
			for _, y in { 1.9, 2.2, 2.5, 2.8, 3.1, 3.4 } do
				local lo, hi = Vector3.one * 9, -Vector3.one * 9
				for _, d in copy:GetDescendants() do if d:IsA("BasePart") and d ~= root and not d.Name:find("Hand") and not d.Name:find("Finger") and not d.Name:find("LowerArm") and not d.Name:find("Forearm") then
					local c = spot:ToObjectSpace(d.CFrame) local s = d.Size / 2
					for x = -1, 1, 0.5 do for yy = -1, 1, 0.25 do for z = -1, 1, 2 do local p = c * Vector3.new(x * s.X, yy * s.Y, z * s.Z) if math.abs(p.Y - y) < 0.12 then lo = Vector3.new(math.min(lo.X, p.X), 0, math.min(lo.Z, p.Z)) hi = Vector3.new(math.max(hi.X, p.X), 0, math.max(hi.Z, p.Z)) end end end end
				end end
				table.insert(out, ("y %.1f x %.2f..%.2f z %.2f..%.2f"):format(y, lo.X, hi.X, lo.Z, hi.Z))
			end
			for _, nm in { "RightHand", "LeftHand", "RightFoot", "LeftFoot", "Head", "RightLowerLeg", "RightUpperArm" } do local p = spot:PointToObjectSpace(copy[nm].Position) table.insert(out, nm .. (" %.2f %.2f %.2f"):format(p.X, p.Y, p.Z)) end
		end
	end
	shared:Destroy()
	return table.concat(out, "\n") .. "\nmid " .. tostring(mid)
end
