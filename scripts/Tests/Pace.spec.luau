--!strict
--[[
	Pace.spec (2026-12-26)
	A body gets up to its speed in half a second, never goes faster than it may, and slows down at once.

	Location: TestService.Tests.Pace.spec
]]

local ServerScriptService = game:GetService("ServerScriptService")

local Pace = require(ServerScriptService.Server.Domain.Pace)

return function(t)
	t.test("from standing: some of it at once, all of it within half a second, on fast and on slow servers", function()
		for _, dt in { 1 / 60, 0.1 } do
			local pace, last, time = 0, 0, 0
			while time < 0.5 do
				pace = Pace.next(pace, 9, dt)
				assert(pace > last or pace == 9, "it stopped getting faster on the way")
				assert(pace <= 9, "faster than it may go")
				if last == 0 then
					assert(pace >= 9 * Pace.FROM and pace < 9 * 0.5, "the first step is at " .. pace)
				end
				last = pace
				time += dt
			end
			assert(pace == 9, "after half a second it goes at " .. pace)
		end
	end)

	t.test("from a run to a walk at once, and on to a run again", function()
		assert(Pace.next(14, 7, 1 / 60) == 7)
		local up = Pace.next(7, 14, 1 / 60)
		assert(up > 7 and up < 8, "from a walk to a run in one step: " .. up)
	end)
end
