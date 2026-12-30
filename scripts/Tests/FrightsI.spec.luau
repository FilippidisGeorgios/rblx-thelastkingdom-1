--!strict
--[[
	FrightsI.spec
	The two frights that the server tells, for something real goes with them (World/Trial/Huntsman): the shadow on the gamekeepers' board,
	and the last road. What holds for all is asked by `Stage.rules`; the rest here is what each is for: that the shadow lies on the board
	and only when the page is down, that it is theirs and then his; that the eyes stand on both sides of the road, before them and never
	behind, and never where he is.

	Location: TestService.Tests.FrightsI.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fear = ReplicatedStorage.Shared.Fear
local LastRoad = require(Fear.Frights.LastRoad) :: any
local ShadowOnBoard = require(Fear.Frights.ShadowOnBoard) :: any
local Reel = require(Fear.Reel)
local Stage = require(script.Parent.FrightStage)
local Forest: any = require(ReplicatedStorage.Config.Forest)

local FLOOR = 2

local function flat(v: Vector3): Vector3
	return v * Vector3.new(1, 0, 1)
end

--==========================================================================
-- the board
--==========================================================================
-- Somebody before the board (`turned`: they stand at its other face), and he behind them.
local function reader(options: any?, turned: boolean?): any
	local o: any = options or {}
	o.area = "wood"
	o.at = Vector3.new(0, FLOOR, 0)
	o.hollows = { { Vector3.new(-90, FLOOR, -90), Vector3.new(90, 60, 90) } }
	local s = Stage.new(o)
	local board = Stage.put(s, "Places.GamekeepersBoard.Board", CFrame.new(0, 7, -5.5) * CFrame.Angles(0, if turned then 0 else math.pi, math.rad(-2)), Vector3.new(6, 3.4, 0.35))
	local him = Instance.new("Model")
	him.Name = "Huntsman"
	local gear = Instance.new("Folder")
	gear.Name = "HeadGear"
	gear.Parent = him
	for name, size in { Antlers = Vector3.new(2.45, 1.51, 1.52), StagSkull = Vector3.new(0.87, 1.5, 1.38) } do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Anchored, p.CFrame = name, size, true, CFrame.new(0, 9, 16)
		p.Parent = gear
	end
	him.Parent = s.root
	s.hunter, s.hunterAt, s.hunterFar = him, Vector3.new(0, 6, 16), 16
	s.reading = "Keep the King's Wood"
	return s, board
end
local function shadow(s: any): { BasePart }
	local list = {}
	for _, d in s.root:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Shadow" and d.Transparency < 0.95 then
			table.insert(list, d)
		end
	end
	return list
end
-- The lowest, the highest, the widest point of these parts on the face of the board.
local function spread(board: BasePart, list: { BasePart }): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in list do
		for _, x in { -0.5, 0.5 } do
			for _, y in { -0.5, 0.5 } do
				for _, z in { -0.5, 0.5 } do
					local at = board.CFrame:PointToObjectSpace(p.CFrame:PointToWorldSpace(p.Size * Vector3.new(x, y, z)))
					lo, hi = lo:Min(at), hi:Max(at)
				end
			end
		end
	end
	return lo, hi
end

--==========================================================================
-- the road
--==========================================================================
local ROAD = Forest.Huntsman.Road.Way
-- Somebody on the road (or beside it), who goes along these points; and he `behind` studs behind them.
local function onRoad(from: Vector3, options: any?): any
	local o: any = options or {}
	o.area = "wood"
	o.at = from
	o.hollows = { { Vector3.new(-260, FLOOR, -1290), Vector3.new(60, 60, -1520) } }
	local s = Stage.new(o)
	s.leg = 1
	s.hunterFar = 22
	return s
end
local function along(way: { Vector3 }, speed: number): (any, number) -> ()
	return function(s: any)
		local to = way[s.leg]
		if to and flat(to - s.feet).Magnitude < 1 then
			s.leg += 1
			to = way[s.leg]
		end
		s.walk = if to then speed else 0
		if to then
			s.look = flat(to - s.feet).Unit
		end
		s.hunterAt = s.feet - s.look * 22 + Vector3.new(0, 4, 0)
	end
end
local function eyes(s: any): { BasePart }
	local list = {}
	for _, d in s.root:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Eye" and d.Transparency < 0.5 then
			table.insert(list, d)
		end
	end
	return list
end
local WAY = { ROAD[3], ROAD[4] }
local START = Vector3.new(-46, FLOOR, -1404)

return function(t: any)
	t.test("the board: the rules that hold for all", function()
		for _, seen in { 0, 1 } do
			Stage.rules("ShadowOnBoard, time " .. seen + 1, function(calm)
				local s = reader({ calm = calm, seen = seen })
				return s, function()
					return ShadowOnBoard.begin(s.w)
				end
			end, function(s, t)
				s.reading = if t < 1 then "Keep the King's Wood" else nil
			end, 8)
		end
	end)

	t.test("while they read there is nothing; then their own shadow, and antlers on it, on the face they stand before", function()
		for _, turned in { false, true } do
			local s, board = reader({}, turned)
			local reel = ShadowOnBoard.begin(s.w)
			Stage.run(s, reel, 3)
			assert(#shadow(s) == 0 and #s.glows == 0, "a page is before their eyes")
			s.reading = nil
			Stage.run(s, reel, 0.9)
			local list = shadow(s)
			assert(#s.glows == 1 and s.glows[1].point.WorldPosition.Z > 5, "the moon stands behind them")
			local antlers = 0
			for _, p in list do
				antlers += if p.Size.X > 2.4 and p.Size.Z < 0.1 then 1 else 0
				assert(p.Size.X < 0.1 or p.Size.Z < 0.1, "it is flat")
				assert(p.Position.Z > -5.5 + 0.17 and p.Position.Z < -5.5 + 0.4, "it lies on the board, on their side")
			end
			assert(antlers == 1 and #list >= 6, "their own head and shoulders, and antlers")
			local lo, hi = spread(board, list)
			assert(lo.Y > -1.75 and hi.Y < 2.1 and lo.X > -3 and hi.X < 3, "it does not leave the board")
			Stage.run(s, reel, 8)
			Stage.close(s)
		end
	end)

	t.test("his head leans out from behind theirs, the wood is silent, a branch breaks behind them", function()
		local s = reader()
		local reel = ShadowOnBoard.begin(s.w)
		s.reading = nil
		local leans, own = 0, 0
		Stage.run(s, reel, 8, function(st)
			for _, p in shadow(st) do
				local _, _, z = p.CFrame:ToOrientation()
				if p.Size.X > 2.4 then
					leans = math.max(leans, math.abs(math.deg(z)))
				elseif p.Size.Y > 1 and p.Size.X < 1 and p.Size.X > 0.85 and p.Size.Y < 1.2 then
					own = math.max(own, math.abs(math.deg(z)))
				end
			end
		end)
		assert(leans > 14 and own < 3, ("his leans %.0f degrees, theirs %.0f"):format(leans, own))
		assert(s.hush[1] == true and s.hush[#s.hush] == false, "it is silent, and then not")
		assert(s.said.Branch and s.said.Branch.where == s.hunterAt, "where he is")
		assert(#shadow(s) == 0)
		Stage.close(s)
	end)

	t.test("who turns round needs no shadow", function()
		local s = reader()
		local reel = ShadowOnBoard.begin(s.w)
		s.reading, s.look = nil, Vector3.zAxis
		assert(Stage.run(s, reel, 3) < 0.2 and #s.glows == 0, "before it began")
		Stage.close(s)
		s = reader()
		reel = ShadowOnBoard.begin(s.w)
		s.reading = nil
		local long = Stage.run(s, reel, 6, function(st, t)
			st.look = if t < 1 then -Vector3.zAxis else Vector3.zAxis
		end)
		assert(long < 1.7, "and in the middle of it: it goes at once")
		Stage.close(s)
	end)

	t.test("the second time they are alone at first, and then he is larger", function()
		local s = reader({ seen = 1 })
		local reel = ShadowOnBoard.begin(s.w)
		s.reading = nil
		local first, later = 0, 0
		Stage.run(s, reel, 9, function(st, t)
			for _, p in shadow(st) do
				if p.Size.X > 2 and p.Size.Z < 0.1 then
					if t < 1.9 then
						first = p.Size.X
					else
						later = math.max(later, p.Size.X)
					end
				end
			end
		end)
		assert(first == 0 and later > 2.8, ("%.1f, then %.1f studs of antlers"):format(first, later))
		Stage.close(s)
	end)

	t.test("no board, no shadow", function()
		local s = Stage.new({ area = "wood", at = Vector3.new(0, FLOOR, 0), hollows = { { Vector3.new(-90, FLOOR, -90), Vector3.new(90, 60, 90) } } })
		assert(ShadowOnBoard.begin(s.w) == nil)
		Stage.close(s)
	end)

	t.test("the road: the rules that hold for all", function()
		for _, seen in { 0, 1 } do
			Stage.rules("LastRoad, time " .. seen + 1, function(calm)
				local s = onRoad(START, { calm = calm, seen = seen })
				return s, function()
					return LastRoad.begin(s.w)
				end
			end, along(WAY, 16), 46)
		end
	end)

	t.test("eyes on both sides of it, before them and never behind, and never where he is; and one word", function()
		for name, case in { ["on the road"] = { from = START, way = WAY }, ["from the breach"] = { from = Vector3.new(-168, FLOOR, -1330), way = { ROAD[4] } }, ["from the camp"] = { from = Vector3.new(-32, FLOOR, -1394), way = { ROAD[3], ROAD[4] } } } do
			local s = onRoad(case.from)
			local reel = LastRoad.begin(s.w)
			local left, right, most, least = {}, {}, 0, math.huge
			local walk = along(case.way, 16)
			Stage.run(s, reel, 12, function(st, t)
				walk(st, t)
				local list = eyes(st)
				most = math.max(most, #list)
				for _, e in list do
					local to = flat(e.Position - st.feet)
					local before = to:Dot(st.look)
					local beside = to:Dot(Vector3.new(-st.look.Z, 0, st.look.X))
					-- (round a bend the side is not to be told)
					if before > 0 and before < 14 then
						(if beside < 0 then left else right)[math.round(e.Position.X * 2) * 1000 + math.round(e.Position.Z * 2)] = true
						least = math.min(least, math.abs(beside))
					end
					assert(before > -9.5, ("%s: eyes %.0f studs behind them"):format(name, -before))
					assert(before < 48, name .. ": so far off nobody sees them")
					assert(flat(e.Position - st.hunterAt).Magnitude > 14, name .. ": eyes beside him")
				end
			end)
			local l, m = 0, 0
			for _ in left do
				l += 1
			end
			for _ in right do
				m += 1
			end
			assert(l >= 4 and m >= 4, ("%s: %d eyes on the left, %d on the right"):format(name, l, m))
			assert(least > 5, ("%s: they stand in the way (%.1f studs from it)"):format(name, least))
			assert(most <= 16, name .. ": too many at once")
			assert(#s.words == 1 and s.words[1] == "Run.")
			Reel.stop(reel)
			assert(#eyes(s) == 0)
			Stage.close(s)
		end
	end)

	t.test("the second time some run along beside them", function()
		local s = onRoad(START, { seen = 1 })
		local reel = LastRoad.begin(s.w)
		local walk = along(WAY, 20)
		local moved, was = 0, {} :: { [BasePart]: Vector3 }
		Stage.run(s, reel, 4, function(st, t)
			walk(st, t)
			if t > 1 then
				for _, e in eyes(st) do
					local before = was[e]
					if before and flat(e.Position - before).Magnitude > 0.1 then
						moved += 1
						assert(math.abs(flat(e.Position - st.feet).Magnitude) > 6, "they keep to their side")
					end
					was[e] = e.Position
				end
			end
		end)
		assert(moved > 100, "nothing runs along")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("at the end of the road there is no room for it", function()
		local s = onRoad(Vector3.new(-150, FLOOR, -1455))
		assert(LastRoad.begin(s.w) == nil)
		Stage.close(s)
	end)
end
