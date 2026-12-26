--!strict
--[[
	Pace (2026-12-26)
	How a body gets up to its speed. Nothing that walks stands still in one moment and goes at its full speed in the next:
	it leans, takes a short step and is on its way. With the whole speed at once the feet of the dead were left two studs
	behind them (Shared/Anim/ZombieMotion draws the steps from how the body really moves).

	    pace = Pace.next(pace, full, dt)    while it walks, before each step
	    pace = 0                            whenever something stops it

	Used by EnemyAIService (everyone with a brain of configs/Enemies), Trial/Huntsman and Trial/Doctor. The same two numbers
	are in tools/UndeadFilm (`start`), which draws a body setting off.

	Location: ServerScriptService.Server.Domain.Pace
]]

local Pace = {}

Pace.SECONDS = 0.5 -- from standing to its full speed
Pace.FROM = 0.2 -- the share of it that is there at once

-- The speed for the next `dt` seconds of a body that goes at `now` and wants to go at `full`. Slowing down is at once.
function Pace.next(now: number, full: number, dt: number): number
	return math.min(full, math.max(now, full * Pace.FROM) + full * dt / Pace.SECONDS)
end

return Pace
