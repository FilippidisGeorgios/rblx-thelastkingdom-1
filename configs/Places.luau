--!strict
--[[
	Config: Places (2026-12-30)
	The places of the castle in the order a party comes through them (docs/plans/NewMap.md), for everything that has to name one:
	the window in the wagon where a party chooses at which camp to begin, the train that remembers how far you have come
	(Domain/Journey), a tester's /go.

	`area`  the number the code knows it by (configs/Castle, configs/Trials). Two numbers may be one place: the yards are 2 and 3.
	`after` the camp one begins at: the one lit in the gate of that area. 0 is the road, where every first run begins.
	`rule`  the one line that keeps you alive there. (A place without a hunter has none yet.)

	Read via: Config.get("Places")
]]

export type Place = { id: string, area: number, after: number, name: string, rule: string? }

local Places = {
	Road = "The road",
	List = {
		{ id = "ward", area = 1, after = 0, name = "The Pest House", rule = "She fears fire." },
		{ id = "yards", area = 2, after = 1, name = "The Drowned Yards", rule = "It feels the water." },
		{ id = "catacombs", area = 4, after = 3, name = "The Catacombs", rule = "He is blind. He hears." },
		{ id = "pit", area = 5, after = 4, name = "The Great Pit", rule = "His light turns you to stone." },
		{ id = "wood", area = 6, after = 5, name = "The King's Wood", rule = "He moves only when nobody looks." },
		{ id = "rows", area = 7, after = 6, name = "The Weeping Rows", rule = "Do not wake them." },
		{ id = "mirrors", area = 8, after = 7, name = "The Inner Ward" },
		{ id = "throne", area = 9, after = 8, name = "The Keep" },
	} :: { Place },
}

return table.freeze(Places)
