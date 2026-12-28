--!strict
--[[
	Opening (domain)
	Who sees the opening film (docs/systems/Opening.md), and the little that is remembered about it.

	A player sees it once: the first time they ever join. `seen` is when they saw it to its end (os.time; 1 = a player from
	before the film was made, who is not new). `tries` counts how often it was begun: a machine that stops in the middle of
	it is not shown it for ever. `version` is the number of the film these two speak of (none = the first one): when a new
	film is made (configs/Opening.Version), everybody sees that one once.

	Location: ServerScriptService.Server.Domain.Opening (pure: no Roblox services, tested in Tests/Opening.spec)
]]

export type Record = { seen: number, tries: number, version: number? }

local Opening = {}

-- What a brand-new player has, and what one has who was here before the film.
function Opening.new(): Record
	return { seen = 0, tries = 0 }
end

function Opening.veteran(): Record
	return { seen = 1, tries = 0 }
end

function Opening.shouldPlay(record: Record?, most: number, version: number?): boolean
	if not record then
		return false
	end
	if (record.version or 1) < (version or 1) then
		return true
	end
	return record.seen == 0 and record.tries < most
end

function Opening.begin(record: Record, version: number?)
	if (record.version or 1) < (version or 1) then
		record.version, record.seen, record.tries = version, 0, 0
	end
	record.tries += 1
end

function Opening.finish(record: Record, now: number)
	record.seen = math.max(1, now)
end

return Opening
