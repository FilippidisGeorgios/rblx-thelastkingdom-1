--!strict
--[[
	Floats.spec (TestService.Tests): how long a float bears somebody, how deep it goes, when it is back (Shared/World/Floats).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Floats = require(ReplicatedStorage.Shared.World.Floats)

local F = Config.get("Yards").Float

local function near(a: number, b: number, within: number?)
	assert(math.abs(a - b) <= (within or 0.001), ("%.3f, not %.3f"):format(a, b))
end

return function(t: any)
	t.test("nobody has stood on it: it lies over the water, as high as it was built to", function()
		local s: Floats.State = { on = false, worn = 0, wornAt = 0 }
		near(Floats.top(F, 12, 3, s, 100, F.Bears), 12 + F.Over)
		assert(Floats.afloat(F, 12, 3), "it floats")
	end)

	t.test("when the lake has gone it lies on the ground, whatever stands on it", function()
		local s: Floats.State = { on = true, worn = 0, wornAt = 0 }
		assert(not Floats.afloat(F, 0, 3), "it does not float")
		near(Floats.top(F, 0, 3, s, 4, F.Bears), 3)
	end)

	t.test("it goes down a little at a time under a foot, and never up again while one stands on it", function()
		local s: Floats.State = { on = true, worn = 0, wornAt = 10 }
		local last = math.huge
		for i = 0, 40 do
			local top = Floats.top(F, 12, 3, s, 10 + F.Bears * i / 40, F.Bears)
			assert(top <= last + 1e-6, ("it rose at %d"):format(i))
			last = top
		end
		assert(last < 12 + F.Over - 0.3, "worn out it lies deep")
		assert(last > 12 - 0.4, ("but it is only the soles that are wet until then: %.2f"):format(last - 12))
	end)

	t.test("left alone it comes to itself again", function()
		local s: Floats.State = { on = false, worn = F.Bears * 0.5, wornAt = 10 }
		assert(Floats.worn(F, s, 11, F.Bears) < F.Bears * 0.5, "it rests")
		near(Floats.worn(F, s, 200, F.Bears), 0)
	end)

	t.test("gone under, it is under for as long as it says, and then lies there as before", function()
		local s: Floats.State = { on = false, worn = F.Bears, wornAt = 10, under = 10 }
		assert(Floats.top(F, 12, 3, s, 10 + F.Gone * 0.5, F.Bears) < 12 - 2, "it is under")
		near(Floats.top(F, 12, 3, { on = false, worn = 0, wornAt = 10, under = 10 }, 10 + F.Gone + 60, F.Bears), 12 + F.Over)
	end)

	t.test("struck from below it jumps before it goes down", function()
		local s: Floats.State = { on = false, worn = F.Bears, wornAt = 10, struck = 10, under = 10 + F.UpFor * 0.75 }
		local highest = -math.huge
		for i = 0, 20 do
			highest = math.max(highest, Floats.top(F, 12, 3, s, 10 + F.UpFor * i / 20, F.Bears))
		end
		assert(highest > 12 + F.Over + 0.8, ("only %.2f"):format(highest - 12))
	end)

	t.test("lost, it goes down for good, evenly, and lies on the bed of the lake", function()
		local s: Floats.State = { on = false, worn = 0, wornAt = 0, under = nil, struck = nil, lost = 100 }
		assert(not Floats.lost(s, 99.9) and Floats.lost(s, 100), "it is lost from that moment on")
		assert(Floats.top(F, 12, 3, s, 99, 6) == 12 + F.Over, "before that it lies where it lay")
		local last = Floats.top(F, 12, 3, s, 100, 6)
		for i = 1, 200 do
			local top = Floats.top(F, 12, 3, s, 100 + i / 20, 6)
			assert(top <= last + 1e-6 and last - top < F.Down / 20 + 0.01, ("it jumps from %.2f to %.2f"):format(last, top))
			last = top
		end
		assert(last == 3, "it lies at " .. last)
	end)

	t.test("who stands on it: in its own frame, turned as it lies", function()
		local home = CFrame.new(10, 0, 20) * CFrame.Angles(0, math.rad(90), 0)
		local size = Vector3.new(8, 1, 2) -- (long along what is now the Z axis)
		assert(Floats.on(home, size, Vector3.new(10, 15, 23.5), 0), "on its end")
		assert(not Floats.on(home, size, Vector3.new(13.5, 15, 20), 0), "beside it")
		assert(Floats.on(home, size, Vector3.new(11.6, 15, 20), 0.7), "with half a foot over the edge")
	end)
end
