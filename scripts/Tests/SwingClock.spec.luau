--!strict
--[[
	SwingClock.spec
	Validates who may strike when (Domain/Combat/SwingClock): an honest swing that the net brought a little early counts, a
	second click right after the first does not, and nobody strikes more often than the weapon allows by sending early asks.

	Location: TestService.Tests.SwingClock.spec
]]

local ServerScriptService = game:GetService("ServerScriptService")
local SwingClock = require(ServerScriptService.Server.Domain.Combat.SwingClock)

return function(t: any)
	-- strikes at each of `times`; how many of them counted
	local function count(times: { number }, pause: number): number
		local ready: number? = nil
		local n = 0
		for _, now in times do
			local ok
			ok, ready = SwingClock.try(ready, now, pause)
			if ok then
				n += 1
			end
		end
		return n
	end

	t.test("the first swing always counts", function()
		local ok, ready = SwingClock.try(nil, 100, 0.6)
		assert(ok and ready == 100.6, "and the next is ready a pause later")
	end)

	t.test("a second click at once does not count, and costs nothing", function()
		local _, ready = SwingClock.try(nil, 0, 0.6)
		local ok, still = SwingClock.try(ready, 0.2, 0.6)
		assert(not ok and still == ready, "too soon, and the wait is no longer for it")
	end)

	t.test("honest swings that the net shook all count", function()
		-- sent every 0.6 s; each arrives 40 to 110 ms later, never twice the same
		local times = {}
		local late = { 0.09, 0.04, 0.11, 0.05, 0.1, 0.04, 0.07, 0.11, 0.04, 0.09 }
		for i, by in late do
			times[i] = (i - 1) * 0.6 + by
		end
		assert(count(times, 0.6) == #late, "none is thrown away")
	end)

	t.test("nobody strikes faster than the weapon by asking early", function()
		for _, pause in { 0.3, 0.6, 1.35 } do
			local times = {}
			for i = 0, 6000 do
				times[i + 1] = i * 0.01 -- a hundred asks a second for a minute
			end
			local n = count(times, pause)
			assert(n <= math.floor(60 / pause) + 2, ("%d swings in a minute with a pause of %.2f s"):format(n, pause))
		end
	end)

	t.test("a rest is not saved up", function()
		local _, ready = SwingClock.try(nil, 0, 0.6)
		local ok
		ok, ready = SwingClock.try(ready, 50, 0.6)
		assert(ok and ready == 50.6, "after a long rest the next swing waits its whole pause")
	end)
end
