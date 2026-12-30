--[[
	MendWood.luau (2026-12-30)

	WHERE  Forgotten Lands, Edit mode.
	RUN    from a bundle, after a sync:  loadstring(bundle.__Tools.MendWood.Source)()()     (safe to run again: it only sets right
	       what is not right yet)

	Small corrections of the King's Wood (area 6) that need no building anew. Whatever is mended here is mended in the tools that
	built it too (BuildForest, DressGarth), so a new build comes out the same.

	  the words    the gamekeepers' board said "four fires": there are three (configs/Forest.Fires)
	  the board    it was read from behind. It stood with its words to the north, its mark on the south side and a beech five studs
	               behind the reader. Now it looks toward the way in: whoever comes through the gate sees the words, reads them
	               with the road and the fire at the gate behind their back; and there he stands when they turn round
	               (World/Trial/Huntsman.reads)

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local FACES = Vector3.new(0.95, 0, 0.3).Unit -- whither the words look: between the gate and the bend of the road
local BEFORE = 1 -- studs from the words to the mark one presses E at

local function groundY(x: number, z: number, else_: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -90, 0), params)
	return if hit then hit.Position.Y else else_
end

return function(): string
	local out = {}
	local forest = (workspace :: any).Gameplay.Battleground.Decorations.Area6.Forest
	local model = forest.Places.GamekeepersBoard
	local board: BasePart = model.Board

	-- the words
	local words = 0
	for _, d in board:GetDescendants() do
		if d:IsA("TextLabel") and string.find(d.Text, "four fires", 1, true) then
			d.Text = string.gsub(d.Text, "four fires", "three fires")
			words += 1
		end
	end
	table.insert(out, "words " .. words)

	-- the board, and all that belongs to it, turned about its own upright middle
	local middle = board.Position
	local now = board.CFrame.LookVector
	local turn = math.atan2(FACES.X, FACES.Z) - math.atan2(now.X, now.Z)
	turn = math.atan2(math.sin(turn), math.cos(turn))
	if math.abs(turn) > math.rad(0.5) then
		local about = CFrame.new(middle) * CFrame.Angles(0, turn, 0) * CFrame.new(-middle)
		local list: { BasePart } = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(list, d)
			end
		end
		local page = forest.Marks:FindFirstChild("Page5")
		if page then
			table.insert(list, page)
		end
		for _, p in list do
			local old = p.Position
			p.CFrame = about * p.CFrame
			-- what lies on the ground goes on lying on it, and the posts still go into it
			if p.Name ~= "Board" and p.Name ~= "Roof" then
				local by = groundY(p.Position.X, p.Position.Z, old.Y) - groundY(old.X, old.Z, old.Y)
				if p.Name == "Post" then
					by = math.min(by, 0)
				end
				p.Position += Vector3.new(0, by, 0)
			end
		end
		table.insert(out, ("board turned %.0f degrees, %d parts"):format(math.deg(turn), #list))
	end

	local mark = forest.Marks:FindFirstChild("Board")
	if mark then
		local at = board.Position + FACES * (board.Size.Z / 2 + BEFORE)
		mark.CFrame = CFrame.new(at.X, mark.Position.Y, at.Z)
	end
	return "MendWood: " .. table.concat(out, ", ")
end
