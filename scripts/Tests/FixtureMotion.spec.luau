--!strict
--[[
	FixtureMotion.spec
	What a hand moves in a room: every motion starts where the thing stood, ends where it is left, and makes no jump between.

	Location: TestService.Tests.FixtureMotion.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motion = require(ReplicatedStorage.Shared.Anim.FixtureMotion)

-- the largest step between two frames at 60 a second
local function leap(long: number, value: (number) -> number): number
	local most, before = 0, value(0)
	for i = 1, math.ceil(long * 60) + 4 do
		local now = value(i / 60)
		most = math.max(most, math.abs(now - before))
		before = now
	end
	return most
end

return function(t: any)
	t.test("a lid starts shut, stands open at its full, and never jumps", function()
		for _, full in { 78, 85, 100 } do
			local function lid(s: number): number
				return Motion.lid(s, full)
			end
			assert(lid(0) == 0, "shut")
			assert(math.abs(lid(1e6) - full) < 0.01, "left open at " .. full)
			assert(math.abs(lid(Motion.LID) - full) < 0.5, "still by the end")
			assert(leap(Motion.LID, lid) < 6, "no jump")
		end
	end)

	t.test("a lid put down again starts where it stood open, ends shut, and never jumps", function()
		for _, full in { 78, 100 } do
			local function lid(s: number): number
				return Motion.lidShut(s, full)
			end
			assert(lid(0) == full, "open")
			assert(math.abs(lid(1e6)) < 0.01, "shut")
			assert(math.abs(lid(Motion.LID_SHUT)) < 0.5, "still by the end")
			assert(leap(Motion.LID_SHUT, lid) < 8, "no jump")
		end
	end)

	t.test("a door pulled to does the same, either way", function()
		for _, full in { 92, -92 } do
			local function door(s: number): number
				return Motion.doorShut(s, full)
			end
			assert(door(0) == full and math.abs(door(1e6)) < 0.01, "from open to shut")
			assert(leap(Motion.DOOR_SHUT, door) < 6, "no jump")
		end
	end)

	t.test("a lever goes from one side to the other and stays", function()
		local function lever(s: number): number
			return Motion.lever(s, 35, -35)
		end
		assert(lever(0) == 35, "as built")
		assert(math.abs(lever(1e6) + 35) < 0.01, "thrown")
		assert(leap(Motion.LEVER, lever) < 9, "no jump")
	end)

	t.test("a door opens either way, a gate goes up its whole height", function()
		for _, full in { 100, -100, 86 } do
			local function door(s: number): number
				return Motion.door(s, full)
			end
			assert(door(0) == 0 and math.abs(door(1e6) - full) < 0.01, "from shut to open")
			assert(math.abs(door(Motion.DOOR) - full) < 0.5, "still by the end")
			assert(leap(Motion.DOOR, door) < 3, "no jump")
		end
		assert(Motion.gate(0) == 0 and Motion.gate(1e6) == 1, "down, then up")
		assert(leap(Motion.GATE, Motion.gate) < 0.02, "heave by heave, no jump")
	end)

	t.test("a key goes in, waits, meets the wards and turns home", function()
		local out, turned = Motion.key(0, 180)
		assert(out > 0.4 and turned == 0, "outside the lock, not turned")
		out, turned = Motion.key(0.5, 180)
		assert(out == 0 and turned == 0, "in before it turns")
		out, turned = Motion.key(Motion.KEY_BITES, 180)
		assert(out == 0 and turned > 20 and turned < 80, "stopped by the wards")
		out, turned = Motion.key(Motion.KEY, 180)
		assert(out == 0 and math.abs(turned - 180) < 0.1, "home by the end")
		assert(leap(Motion.KEY, function(s: number): number
			return (select(2, Motion.key(s, 180)))
		end) < 20, "no jump in the turn")
		assert(leap(Motion.KEY, function(s: number): number
			return (Motion.key(s, 180)) * 100
		end) < 6, "no jump on the way in")
	end)

	t.test("a bell, a rope and the bellows come back to rest", function()
		local own, loose = Motion.bell(Motion.BELL + 0.1)
		assert(math.abs(own) < 0.1 and math.abs(loose) < 0.1, "the bell hangs still")
		local down, sway = Motion.rope(Motion.ROPE + 0.1)
		assert(down == 0 and sway == 0, "the rope hangs still")
		assert(Motion.bellows(0) == 0 and Motion.bellows(Motion.BELLOWS) == 0, "the bellows are full again")
		assert(Motion.bellows(0.3) == 1, "and were pressed right down")
		assert(leap(Motion.BELL, function(s: number): number
			return (Motion.bell(s))
		end) < 3, "no jump in the bell")
	end)

	t.test("what falls lands exactly where it was sent, and not through it on the way", function()
		local from = CFrame.new(0, 8, 0) * CFrame.Angles(0.4, 1.2, 0)
		local to = CFrame.new(3, 0.5, 1) * CFrame.Angles(0, 0.1, 0)
		local long = Motion.fallEnds(from, to)
		assert(Motion.fall(from, to, 0) == from, "begins where it was wedged")
		assert(Motion.fall(from, to, long + 0.01) == to, "lies where it was sent")
		for i = 1, 90 do
			local at = Motion.fall(from, to, long * i / 90)
			assert(at.Y >= to.Y - 0.001 and at.Y <= from.Y + 0.001, "between the two")
		end
	end)
end
