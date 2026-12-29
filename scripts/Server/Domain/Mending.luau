--!strict
--[[
	Mending
	Life that comes back by itself, slowly, when nobody is fighting (2026-12-30). The developer: "I do not want one to have to
	go to the fire by the gate for his life to fill; it should fill by itself, slowly: on easy 3% every 2 seconds out of a
	fight, on hard 1%, and in both only after 4 seconds have passed".

	Pure: the numbers are configs/Combat.Mend, the caller gives the time and is told what share of a full life to give back.
	Each share comes in a few small pieces (`Pieces`), so the bar is seen to creep up and does not jump; what comes in all is
	the same.

	Location: ServerScriptService.Server.Domain.Mending
]]

local Mending = {}

export type Rules = {
	After: number, -- seconds without a blow, given or taken, before it begins
	Every: number, -- then a share comes in every so many seconds
	Pieces: number, -- in so many small steps
	Share: { [string]: number }, -- the share of a full life, by the run's mode
}

export type State = {
	fought: number, -- when the last blow fell
	paid: number, -- up to when the shares have been given
}

function Mending.new(now: number): State
	return { fought = now, paid = now }
end

-- A blow, given or taken: whatever was on its way is lost, and the wait begins again.
function Mending.fight(state: State, now: number)
	state.fought = now
end

--[[
	What share of a full life (0..1) comes back now. Ask as often as you like: what was given is remembered. After a long time
	without asking there is never more than one whole share, so nothing is saved up.
]]
function Mending.due(state: State, now: number, rules: Rules, mode: string?): number
	local begins = state.fought + rules.After
	if now < begins then
		return 0
	end
	local whole = rules.Share[mode or "Normal"] or rules.Share.Normal
	local piece = rules.Every / rules.Pieces
	local from = math.max(state.paid, begins)
	local n = math.floor((now - from) / piece + 1e-6)
	if n <= 0 then
		return 0
	end
	state.paid = if n > rules.Pieces then now else from + n * piece
	return whole * math.min(n, rules.Pieces) / rules.Pieces
end

return Mending
