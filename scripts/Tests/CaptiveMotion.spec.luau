--!strict
--[[
	CaptiveMotion.spec
	The ropes on the prisoner (area 7): they come off one after another while the hands work, and every one that comes off has
	somewhere to fall.

	Location: TestService.Tests.CaptiveMotion.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motion = require(ReplicatedStorage.Shared.Anim.CaptiveMotion)

return function(t: any)
	t.test("the ropes come off in order, and the last one when the work is done", function()
		local before = 0
		for _, r in Motion.ROPES do
			assert(r.share > before and r.share <= 1, r.name .. " after the one before it")
			before = r.share
		end
		assert(before == 1, "the last rope is the end of the work, not earlier")
	end)

	t.test("every rope has a name of its own and falls to the floor, clear of the chair's middle", function()
		local seen: { [string]: boolean } = {}
		for _, r in Motion.ROPES do
			assert(not seen[r.name], r.name .. " once")
			seen[r.name] = true
			assert(#r.falls >= 1, r.name .. " falls somewhere")
			for _, f in r.falls do
				assert(f.to.Y == 0 and f.size > 0, r.name .. " lies on the floor")
				assert(Vector3.new(f.to.X, 0, f.to.Z).Magnitude > 0.9, r.name .. " not under him")
			end
		end
	end)

	t.test("he is on his feet, a step out of the chair, before he walks", function()
		assert(Motion.RISE > 2 and Motion.RISE < 5, "time to stand up")
		assert(Motion.STEP > 1.5 and Motion.STEP < 3, "one step")
	end)
end
