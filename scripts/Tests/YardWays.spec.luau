--!strict
--[[
	The ways round what stands on open ground (Server/Domain/YardWays).
	Run: see Tests/TestRunner, or `node tools/luau/specs.js world YardWays`.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local YardWays = require(ServerScriptService.Server.Domain.YardWays)

local BOX = { X0 = 0, X1 = 120, Z0 = 0, Z1 = 80 }

local function v(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

-- a wall across at x 56 to 64 with one door at z 60 to 72
local function walled(x: number, z: number): boolean
	return x > 56 and x < 64 and not (z > 60 and z < 72)
end

local function long(from: Vector3, way: { Vector3 }): number
	local sum, here = 0, from
	for _, p in way do
		sum += (p - here).Magnitude
		here = p
	end
	return sum
end

return function(t: any)
	t.test("open ground: straight there", function()
		local ways = YardWays.new(BOX, 4, function()
			return false
		end)
		local way = ways:way(v(5, 5), v(110, 70))
		assert(way and #way == 1 and way[1] == v(110, 70))
	end)

	t.test("a wall: through its one door, and hardly longer than it must be", function()
		local ways = YardWays.new(BOX, 4, walled)
		local from, to = v(10, 10), v(110, 10)
		local way = ways:way(from, to) :: { Vector3 }
		assert(way and way[#way] == to)
		local here = from
		for _, p in way do
			for k = 0, 40 do
				local q = here:Lerp(p, k / 40)
				assert(not walled(q.X, q.Z), ("through the wall at %.0f, %.0f"):format(q.X, q.Z))
			end
			here = p
		end
		-- (the least: up to the door's lower corner, through, and down)
		local least = (v(56, 60) - from).Magnitude + 8 + (to - v(64, 60)).Magnitude
		assert(long(from, way) < least * 1.12, ("%.0f instead of %.0f"):format(long(from, way), least))
	end)

	t.test("no door: no way, and it says so", function()
		local ways = YardWays.new(BOX, 4, function(x)
			return x > 56 and x < 64
		end)
		assert(ways:way(v(10, 10), v(110, 10)) == nil)
	end)

	t.test("somebody stands where no cell is free: it comes as near as it can", function()
		local ways = YardWays.new(BOX, 4, function(x, z)
			return x > 90 and x < 104 and z > 30 and z < 44
		end)
		local way = ways:way(v(10, 10), v(97, 37)) :: { Vector3 }
		local last = way[#way]
		assert((last - v(97, 37)).Magnitude < 13, ("%.0f from them"):format((last - v(97, 37)).Magnitude))
		assert(ways:isFree(last.X, last.Z))
	end)

	t.test("a slanting step never cuts a corner", function()
		-- two blocks that touch at a corner
		local ways = YardWays.new(BOX, 4, function(x, z)
			return (x > 40 and x < 60 and z < 40) or (x > 60 and x < 80 and z > 40)
		end)
		local way = ways:way(v(30, 20), v(90, 60))
		assert(way == nil, "between the two there is no room")
	end)

	t.test("quick enough to be asked four times a second", function()
		local box = { X0 = -172, X1 = 172, Z0 = -728, Z1 = -480 }
		local ways = YardWays.new(box, 4, function(x, z)
			return math.noise(x * 0.05, z * 0.05) > 0.28
		end)
		local began = os.clock()
		for _ = 1, 10 do
			ways:way(v(-150, -700), v(150, -500))
		end
		local each = (os.clock() - began) / 10
		assert(each < 0.25, ("%.0f ms each"):format(each * 1000)) -- (offline it runs in an interpreter written in JavaScript)
	end)
end
