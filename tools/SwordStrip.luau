--!nocheck
--[[
	SwordStrip (edit mode only; docs/systems/Animation.md, "Looking at a move")
	Draws a move of the sword as a strip of moments, one beside the other, with flat bars on the screen: from the player's own
	eyes (`eye = true`) or a body seen from outside. It runs the game's own code (Shared/Anim/SwordMoves, WeaponPose, ViewArms),
	moves nothing in the place, and is seen in a capture even while Studio's window is minimised (the 3D view is not).

	local S = require(tools.SwordStrip)(animFolder)
	S.draw({ move = "sword_fell", eye = true, from = 0.05, to = 0.62, count = 18 })
	S.clear()
]]
return function(Anim)
	local ClipPlayer = require(Anim.ClipPlayer)
	local WeaponPose = require(Anim.WeaponPose)
	local SwordMoves = require(Anim.SwordMoves)
	local ViewArms = require(Anim.ViewArms)
	local S = {}
	local NAME = "TLK_Strip"

	function S.clear()
		for _, at in { game:GetService("CoreGui"), game:GetService("StarterGui") } do
			local old = at:FindFirstChild(NAME)
			if old then
				old:Destroy()
			end
		end
	end

	local model, rig, inHand
	local function body()
		if rig then
			return
		end
		model = game:GetService("Players"):CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		rig = ClipPlayer.rig(model)
		inHand = model.RightHand.RightGripAttachment.CFrame * CFrame.new(0, -0.55, 0) * CFrame.Angles(math.rad(-50), math.rad(90), 0)
	end
	S.body = function()
		body()
		return model, rig, inHand
	end

	-- the parts of a body in root space
	local PARENT = {
		UpperTorso = "LowerTorso", Head = "UpperTorso",
		RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm",
		LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
		RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
		LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg",
	}
	local function where(pose, part, seats)
		local cf = ClipPlayer.link(rig, pose, part)
		if seats and seats[part] then
			cf = seats[part] * (pose[part] or CFrame.new()) * rig.a1[part]:Inverse()
		end
		local up = PARENT[part]
		return if up then where(pose, up, seats) * cf else cf
	end

	local rgb = Color3.fromRGB
	local STEEL, DARK, SKIN = rgb(214, 222, 230), rgb(92, 78, 60), rgb(196, 150, 118)
	local CLOTH, LEGS, SHIELD = rgb(92, 104, 128), rgb(70, 74, 86), rgb(146, 96, 58)

	-- a sword at `hilt`: { a, b, width, colour }
	local function sword(hilt, tip, out)
		local function at(x, y)
			return (hilt * CFrame.new(x, y, 0)).Position
		end
		table.insert(out, { at(0, -0.4), at(0, 0.45), 0.2, DARK })
		table.insert(out, { at(-0.55, 0.46), at(0.55, 0.46), 0.16, DARK })
		local n = 7
		for i = 0, n - 1 do
			local a, b = 0.5 + (tip - 0.5) * i / n, 0.5 + (tip - 0.5) * (i + 1) / n
			table.insert(out, { at(0, a), at(0, b), 0.32 * (1 - 0.6 * (i / n)), STEEL:Lerp(rgb(120, 170, 220), i / n * 0.6) })
		end
		-- the leading edge, so that one sees which way it looks
		table.insert(out, { at(0.16, 1), at(0.12, 3.6), 0.05, rgb(255, 90, 60) })
	end

	local function limb(cf, size, colour, out)
		local half = size.Y / 2 - 0.12
		table.insert(out, { cf * Vector3.new(0, half, 0), cf * Vector3.new(0, -half, 0), math.min(size.X, size.Z) * 0.86, colour })
	end

	local function shieldAt(cf, out)
		for i = -3, 3 do
			local x = i * 0.29
			local h = 1.27 * math.sqrt(math.max(0.05, 1 - (i / 4.2) ^ 2))
			table.insert(out, { cf * Vector3.new(x, h, -0.2), cf * Vector3.new(x, -h, -0.2), 0.3, if i == 0 then rgb(200, 160, 90) else SHIELD })
		end
	end
	S.sword, S.limb, S.shieldAt = sword, limb, shieldAt

	--[[
		cells: { { title, lines = { {a, b, width, colour}, ... } } } with the points in the camera's space (-Z ahead).
	]]
	function S.cells(cells, columns, fov, wide)
		S.clear()
		local gui = Instance.new("ScreenGui")
		gui.Name = NAME
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 1000
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
		gui.Parent = game:GetService("CoreGui")
		local view = workspace.CurrentCamera.ViewportSize
		local rows = math.ceil(#cells / columns)
		local cw = view.X / columns
		local ch = cw / wide
		if ch * rows > view.Y then
			ch = view.Y / rows
			cw = ch * wide
		end
		local f = 0.5 * ch / math.tan(math.rad(fov) / 2)
		for index, cell in cells do
			local box = Instance.new("Frame")
			box.ClipsDescendants = true
			box.BackgroundColor3 = rgb(38, 42, 50)
			box.BorderSizePixel = 1
			box.BorderColor3 = rgb(120, 120, 120)
			box.Size = UDim2.fromOffset(cw, ch)
			box.Position = UDim2.fromOffset(((index - 1) % columns) * cw, math.floor((index - 1) / columns) * ch)
			box.Parent = gui
			for _, line in cell.lines do
				local a, b, width, colour = line[1], line[2], line[3], line[4]
				-- nothing nearer than the glass
				local near = -0.12
				if a.Z > near and b.Z > near then
					continue
				end
				if a.Z > near then
					a = b + (a - b) * ((near - b.Z) / (a.Z - b.Z))
				elseif b.Z > near then
					b = a + (b - a) * ((near - a.Z) / (b.Z - a.Z))
				end
				local ax, ay = cw / 2 + a.X / -a.Z * f, ch / 2 - a.Y / -a.Z * f
				local bx, by = cw / 2 + b.X / -b.Z * f, ch / 2 - b.Y / -b.Z * f
				local away = -(a.Z + b.Z) / 2
				local w = math.clamp(width / away * f, 1, ch)
				local long = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
				if long > 4000 then
					continue
				end
				local bar = Instance.new("Frame")
				bar.AnchorPoint = Vector2.new(0.5, 0.5)
				bar.Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2)
				bar.Size = UDim2.fromOffset(math.max(long + w * (line[5] or 0), 1), w)
				bar.Rotation = math.deg(math.atan2(by - ay, bx - ax))
				bar.BackgroundColor3 = colour
				bar.BorderSizePixel = 0
				bar.ZIndex = math.clamp(math.floor(1000 - away * 60), 2, 990)
				bar.Parent = box
			end
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromOffset(cw, 14)
			t.TextSize = 12
			t.TextColor3 = rgb(255, 230, 160)
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.Text = " " .. cell.title
			t.ZIndex = 1000
			t.Parent = box
			if cell.dot then
				local d = Instance.new("Frame")
				d.AnchorPoint = Vector2.new(0.5, 0.5)
				d.Position = UDim2.fromScale(0.5, 0.5)
				d.Size = UDim2.fromOffset(3, 3)
				d.BackgroundColor3 = rgb(255, 255, 255)
				d.BorderSizePixel = 0
				d.ZIndex = 1000
				d.Parent = box
			end
		end
	end

	local EYES = CFrame.new(0, 1.874, -0.34) -- in the root's space
	S.EYES = EYES

	local function armLines(want, out, colour)
		-- want: the hilt in the eyes' space
		body()
		local pose = {}
		local chest = ClipPlayer.chest(rig, pose)
		local toChest = chest:Inverse() * EYES
		local seat = ViewArms.place(rig, pose, "Right", inHand, toChest * want, toChest * Vector3.new(0.85, -1.05, 0.25), Vector3.new(0.6, -0.8, 0.2))
		local seats = { RightUpperArm = seat }
		local function eye(part)
			return EYES:Inverse() * where(pose, part, seats)
		end
		limb(eye("RightLowerArm"), Vector3.new(0.75, 1.05, 0.75), colour or CLOTH, out)
		limb(eye("RightHand"), Vector3.new(0.6, 0.5, 0.6), SKIN, out)
		local got = eye("RightHand") * inHand
		return (got.Position - want.Position).Magnitude
	end
	S.armLines = armLines

	--[[
		move, eye, from, to, count, columns; `after` = a move this one is begun out of (at `at` seconds of it), `mood`;
		body: `side` = the camera stands this many degrees round the body (0 = behind it, 90 = its right), `arm` draws the arm
	]]
	local function cellsOf(o)
		body()
		local set = if o.eye then SwordMoves.EYE else SwordMoves.BODY
		local move = set[o.move]
		local guard = SwordMoves.hand()
		SwordMoves.guard(o.eye == true, 0, o.mood or {}, guard)
		local from = SwordMoves.hand()
		if o.after then
			local before = SwordMoves.begin(set[o.after], guard)
			local a = SwordMoves.hand()
			SwordMoves.sample(before, o.at - 0.016, guard, a)
			SwordMoves.sample(before, o.at, guard, from)
			SwordMoves.pace(from, a.p, a.d, 0.016)
		elseif o.move == "sword_draw" then
			from.p = if o.eye then SwordMoves.HIP_EYE else SwordMoves.HIP_BODY
			from.d = SwordMoves.HIP_LOOK
			from.x = Vector3.new(0, 0.86, 0.5)
			from.body = table.clone(guard.body)
		else
			SwordMoves.guard(o.eye == true, 0, o.mood or {}, from)
		end
		local run = SwordMoves.begin(move, from)
		local cells = {}
		local worst = 0
		local count = o.count or 18
		for i = 0, count - 1 do
			local t = (o.from or 0) + ((o.to or move.length) - (o.from or 0)) * i / (count - 1)
			local hand = SwordMoves.hand()
			SwordMoves.sample(run, t, guard, hand)
			local hilt = SwordMoves.frame(hand.p, hand.d, hand.x)
			local lines = {}
			if o.eye then
				sword(hilt, o.tip or 5.41, lines)
				if o.arm ~= false then
					worst = math.max(worst, armLines(hilt, lines))
				end
			else
				local pose = {}
				local still = o.still or 1
				WeaponPose.stance(rig, pose, hand.body, 1, still)
				if o.shield then
					o.shield(pose, WeaponPose, rig)
				end
				WeaponPose.blade(rig, pose, hilt, { kind = "sword", side = "Right", hiltInHand = inHand, otherGrip = CFrame.new(), stringBack = 0, stringDraw = 0, rest = 0 }, 0, 0.5, Vector3.zero, 1)
				local round = math.rad(o.side or 35)
				local eye = CFrame.new(0, 0.3, 0) * CFrame.Angles(0, round, 0) * CFrame.new(0, 0.9, 11) * CFrame.Angles(math.rad(-5), 0, 0)
				local toEye = eye:Inverse()
				local got = where(pose, "RightHand") * inHand
				worst = math.max(worst, (got.Position - hilt.Position).Magnitude)
				local here = {}
				sword(got, o.tip or 5.41, here)
				for _, part in { "Head", "UpperTorso", "LowerTorso", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" } do
					local colour = if part == "Head" or string.find(part, "Hand") then SKIN elseif string.find(part, "Leg") or string.find(part, "Foot") then LEGS else CLOTH
					if string.find(part, "Right") then
						colour = colour:Lerp(rgb(255, 255, 255), 0.18)
					end
					limb(where(pose, part), model[part].Size, colour, here)
				end
				if o.extra then
					o.extra(pose, here, where)
				end
				table.insert(here, { Vector3.new(-3, -3.19, 0), Vector3.new(3, -3.19, 0), 0.04, rgb(110, 120, 110) })
				table.insert(here, { Vector3.new(0, -3.19, 3), Vector3.new(0, -3.19, -3), 0.04, rgb(110, 120, 110) })
				for _, l in here do
					table.insert(lines, { toEye * l[1], toEye * l[2], l[3], l[4] })
				end
			end
			table.insert(cells, { title = ("%s %.3f%s"):format(o.move, t, if math.abs(t - move.hit) < 0.017 then "  HIT" else ""), lines = lines, dot = o.eye })
		end
		return cells, ("%s: length %.2f, hit %.3f, the hilt at most %.3f off"):format(o.move, move.length, move.hit, worst)
	end

	function S.draw(o)
		local cells, said = cellsOf(o)
		S.cells(cells, o.columns or 6, if o.eye then 80 else 34, if o.eye then 16 / 9 else 1)
		return said
	end

	-- several strips, one under the other (all from the eyes, or all from outside)
	function S.many(list, columns)
		local all, said = {}, {}
		for _, o in list do
			o.count = columns
			local cells, line = cellsOf(o)
			table.insert(said, line)
			for _, cell in cells do
				table.insert(all, cell)
			end
		end
		S.cells(all, columns, if list[1].eye then 80 else 34, if list[1].eye then 16 / 9 else 1)
		return table.concat(said, "\n")
	end
	return S
end
