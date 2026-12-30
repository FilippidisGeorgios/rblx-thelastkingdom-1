--!strict
--[[
	Ledge.spec (TestService.Tests): where a swimmer gets out of the lake (Shared/World/Ledge), in a world of a few boxes.
	The whole lake is asked by tools/luau/checks/yards_climb.js.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Ledge = require(ReplicatedStorage.Shared.World.Ledge)

local S = Config.get("Yards").Swim
local LEVEL = 12
local HERE = Vector3.new(0, LEVEL - 0.24, 0)
local AHEAD = Vector3.zAxis

type Box = { low: Vector3, high: Vector3, facing: Vector3? }

local function box(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, facing: Vector3?): Box
	return { low = Vector3.new(x0, y0, z0), high = Vector3.new(x1, y1, z1), facing = facing }
end

-- the first box on a line, and the side of it that was met
local function world(boxes: { Box }): ((Vector3, Vector3) -> (Vector3?, Vector3?), (Vector3) -> boolean)
	local function cast(from: Vector3, way: Vector3): (Vector3?, Vector3?)
		local best, facing = 1, nil :: Vector3?
		for _, b in boxes do
			local enter, leave, side = -math.huge, math.huge, Vector3.yAxis
			for _, axis in { "X", "Y", "Z" } do
				local o, d, low, high = (from :: any)[axis], (way :: any)[axis], (b.low :: any)[axis], (b.high :: any)[axis]
				if math.abs(d) < 1e-9 then
					if o < low or o > high then
						leave = -math.huge
					end
				else
					local a, c = (low - o) / d, (high - o) / d
					if math.min(a, c) > enter then
						enter = math.min(a, c)
						side = (if axis == "X" then Vector3.xAxis elseif axis == "Y" then Vector3.yAxis else Vector3.zAxis) * -math.sign(d)
					end
					leave = math.min(leave, math.max(a, c))
				end
			end
			if enter >= 0 and enter <= leave and enter < best then
				best, facing = enter, if side.Y > 0.5 and b.facing then b.facing else side
			end
		end
		if facing then
			return from + way * best, facing
		end
		return nil, nil
	end
	local function fits(top: Vector3): boolean
		local low, high = top + Vector3.new(-0.75, 1, -0.75), top + Vector3.new(0.75, S.Room, 0.75)
		for _, b in boxes do
			if b.low.X < high.X and b.high.X > low.X and b.low.Y < high.Y and b.high.Y > low.Y and b.low.Z < high.Z and b.high.Z > low.Z then
				return false
			end
		end
		return true
	end
	return cast, fits
end

local function find(boxes: { Box }, at: Vector3?, dir: Vector3?): Vector3?
	local cast, fits = world(boxes)
	return Ledge.find(cast, fits, at or HERE, dir or AHEAD, LEVEL, S)
end

return function(t: any)
	t.test("a raft before you: up onto it, and only when it is before you", function()
		local raft = box(-3, 3, LEVEL - 2.5, LEVEL + 0.9, 1.2, 7)
		local top = find({ raft })
		assert(top and math.abs(top.Y - (LEVEL + 0.9)) < 1e-6 and top.Z > 1.2, "onto it")
		assert(find({ raft }, nil, -Vector3.zAxis) == nil, "not behind you")
		assert(find({ raft }, Vector3.new(0, HERE.Y, -4)) == nil, "not from afar")
	end)

	t.test("as high as hands reach, and no higher", function()
		assert(find({ box(-3, 3, 0, LEVEL + S.High - 0.05, 1.2, 7) }), "a wall as high as that")
		assert(find({ box(-3, 3, 0, LEVEL + S.High + 0.05, 1.2, 7) }) == nil, "higher than that")
		assert(find({ box(-3, 3, 0, LEVEL - S.Under - 0.1, 1.2, 7) }) == nil, "a thing that lies under the water is no way out")
	end)

	t.test("under an eave it is what lies below that one climbs", function()
		local raft, eave = box(-3, 3, LEVEL - 2.5, LEVEL + 0.9, 1.2, 7), box(-3, 3, LEVEL + 6.5, LEVEL + 7, 1.2, 7)
		local top = find({ raft, eave })
		assert(top and top.Y < LEVEL + 1, "the raft, not the eave")
		assert(find({ raft, box(-3, 3, LEVEL + 4, LEVEL + 7, 1.2, 7) }) == nil, "no room to stand between them")
	end)

	t.test("a wall between, or a deck over the head, forbids it", function()
		local ledge = box(-3, 3, 0, LEVEL + 2, 1.8, 7)
		assert(find({ ledge }), "free")
		assert(find({ ledge, box(-3, 3, 0, LEVEL + 20, 1.1, 1.3) }) == nil, "a wall before it")
		assert(find({ ledge, box(-3, 3, LEVEL + 2.4, LEVEL + 2.8, -2, 0.5) }) == nil, "boards over the head")
	end)

	t.test("nobody stands on what is too steep", function()
		assert(find({ box(-3, 3, 0, LEVEL + 2, 1.2, 7, Vector3.new(0, 0.45, -0.89)) }) == nil, "a steep roof")
		assert(find({ box(-3, 3, 0, LEVEL + 2, 1.2, 7, Vector3.new(0, 0.75, -0.66)) }), "a flatter one")
	end)

	t.test("the way up goes along the edge first and then over it, and ends where one stands", function()
		local from, to = HERE, Vector3.new(0, LEVEL + 3 + 3.1, 2.3)
		assert((Ledge.way(from, to, 0) - from).Magnitude < 1e-6, "from where you are")
		assert((Ledge.way(from, to, 1) - to).Magnitude < 1e-6, "to where you stand")
		local last = from
		for i = 1, 60 do
			local p = Ledge.way(from, to, i / 60)
			assert((p - last).Magnitude < 0.35, "no jump")
			assert(p.Z >= last.Z - 1e-6, "never back")
			if p.Z > 1.2 then
				assert(p.Y - 3 > LEVEL + 3 - 0.75, ("the soles go through the edge: %.2f under it"):format(LEVEL + 3 - (p.Y - 3)))
			end
			last = p
		end
	end)
end
