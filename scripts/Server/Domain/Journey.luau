--!strict
--[[
	Journey (2026-12-30)
	How far a player has come in the castle, once and for all, and where a party may begin because of it. Pure.

	A whole run is about an hour. Whoever dies in the fifth place must not play the first four again: the train remembers the
	farthest camp each player has reached, and a party begins at any camp up to the farthest of whoever calls it.

	`far` is the number of the area behind whose gate the camp stands (configs/Places.after): 0 is the road.

	Location: ServerScriptService.Server.Domain.Journey
]]

export type Record = { far: number }
export type Place = { id: string, area: number, after: number, name: string, rule: string? }

local Journey = {}

function Journey.new(): Record
	return { far = 0 }
end

-- A saved record made whole (a profile from before there was one, or a spoilt one).
function Journey.mend(record: any): Record
	local far = if type(record) == "table" then record.far else nil
	if type(far) ~= "number" or far ~= far or far < 0 then
		far = 0
	end
	return { far = math.floor(far :: number) }
end

-- The camp in the gate of area `camp` was reached. True when it is farther than ever before.
function Journey.reach(record: Record, camp: number): boolean
	if camp > record.far then
		record.far = camp
		return true
	end
	return false
end

-- The places at which one who has come so far may begin: the road first.
function Journey.choices(places: { Place }, far: number): { Place }
	local out: { Place } = {}
	for _, place in places do
		if place.after == 0 or place.after <= far then
			table.insert(out, place)
		end
	end
	return out
end

--[[
	The camp a party begins at, when `asked` was asked for (it came through a teleport, or from a player's screen: nothing of it
	is believed) and the best of them has come as far as `far`: a camp that is one, and never farther than that.
]]
function Journey.begin(places: { Place }, asked: any, far: number): number
	if type(asked) ~= "number" or asked ~= asked then
		return 0
	end
	local best = 0
	for _, place in Journey.choices(places, math.min(far, asked)) do
		best = math.max(best, place.after)
	end
	return best
end

-- The place one stands before at this camp.
function Journey.placeAt(places: { Place }, camp: number): Place?
	for _, place in places do
		if place.after == camp then
			return place
		end
	end
	return nil
end

return Journey
