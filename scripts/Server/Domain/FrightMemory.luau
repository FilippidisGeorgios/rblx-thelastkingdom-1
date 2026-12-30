--!strict
--[[
	FrightMemory (domain, 2026-12-30)
	How often each fright has come to a player, over all their runs, so that a second visit to the Catacombs is not like the first:
	what was certain is only likely then, and each one has another ending the second and the third time
	(docs/systems/Fear.md, Client/Controllers/FrightController).

	In the profile:  frights = { ["dark"] = 2, ["visit_tombs"] = 1 }

	A client tells what has come, and it may tell nonsense: only names that are asked for here are counted, each no higher than MOST.
	It decides nothing but what this same player is frightened by.

	Location: ServerScriptService.Server.Domain.FrightMemory (pure)
]]

local FrightMemory = {}

FrightMemory.MOST = 99

-- Every name that may be counted: the kinds of both places, and the visits.
function FrightMemory.names(cfg: any): { [string]: boolean }
	local names: { [string]: boolean } = {}
	for place, area in cfg.Areas do
		names["visit_" .. place] = true
		for name in area.Kinds do
			names[name] = true
		end
	end
	return names
end

-- One more of `name`. False: there is no such thing, or it is full.
function FrightMemory.add(frights: { [string]: number }, names: { [string]: boolean }, name: any): boolean
	if type(name) ~= "string" or not names[name] then
		return false
	end
	local n = tonumber(frights[name]) or 0
	if n >= FrightMemory.MOST then
		return false
	end
	frights[name] = n + 1
	return true
end

-- As the client reads it: "dark=2,visit_tombs=1" (names that are no more are left out).
function FrightMemory.text(frights: { [string]: number }, names: { [string]: boolean }): string
	local parts: { string } = {}
	for name, n in frights do
		if names[name] and type(n) == "number" and n > 0 then
			table.insert(parts, ("%s=%d"):format(name, math.min(n, FrightMemory.MOST)))
		end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

return FrightMemory
