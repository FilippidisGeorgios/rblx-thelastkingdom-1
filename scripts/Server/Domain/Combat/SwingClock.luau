--!strict
--[[
	SwingClock
	May this swing be counted? (2026-12-30) Pure: the caller gives the time.

	THE ARM MOVED AND NOTHING HAPPENED. A player's own game keeps the pace of the weapon and asks the server at the end of each
	pause. But the way through the net is never twice the same length: of two asks sent 0.60 s apart the second can arrive
	0.57 s after the first. A clock that wants the whole pause between two ARRIVALS throws that swing away, and the player
	sees their blade go through somebody who does not feel it.

	So a swing may arrive a little early. What it was early is not a gift: it is added to the wait for the next one, so over
	any stretch of time nobody strikes more often than the weapon allows, whatever their game sends.

	Location: ServerScriptService.Server.Domain.Combat.SwingClock
]]

local SwingClock = {}

SwingClock.SLACK = 0.12 -- seconds a swing may be early
SwingClock.SLACK_SHARE = 0.3 -- and never more than this share of the pause itself

--[[
	`ready` is when the weapon is ready again (nil: it has not been swung yet), `pause` the seconds between two swings.
	Returns whether the swing counts, and the new `ready` (the old one if it does not).
]]
function SwingClock.try(ready: number?, now: number, pause: number): (boolean, number?)
	if ready == nil then
		return true, now + pause
	end
	if now < ready - math.min(SwingClock.SLACK, pause * SwingClock.SLACK_SHARE) then
		return false, ready
	end
	return true, math.max(now, ready) + pause
end

return SwingClock
