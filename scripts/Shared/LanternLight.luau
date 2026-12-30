--!strict
--[[
	LanternLight
	How much light the lanterns of a party give on ONE player's own screen (2026-12-30, the developer: the lamp should reach
	2/5 of what it did, and "when there are many players the whole place is lit very easily").

	You see by your own lantern. The others' are small warm lights in the dark, so that you know where they are: each gives a
	share of its light and of its reach, and those that stand TOGETHER share one amount between them. Eight in one room are then
	hardly brighter than two, and the dark stays as large as it was; and one friend beside you is no darker because six others
	stand behind the earth somewhere.

	Whoever has fallen and looks over a friend's shoulder sees by that friend's lantern: it is whole.

	Only what each player's own eyes see: nothing here is known to the server, and it is the same at every picture quality.

	Location: ReplicatedStorage.Shared.LanternLight (pure; the numbers are configs/Catacombs.Lantern.Others)
]]

local LanternLight = {}

export type Others = {
	Share: number, -- how much of its brightness another's lantern keeps
	Reach: number, -- and how much of its reach
	Together: number, -- studs: lanterns nearer than this to one another share one amount, the more the nearer they are
	Sum: number, -- that amount, in lanterns
}

--[[
	The share of its brightness that each of the others' lanterns gives, for flames at `at` (in that order). `whole`: which of
	them is the one you see by (nil: you carry your own).
]]
function LanternLight.shares(at: { Vector3 }, rule: Others, whole: number?): { number }
	local out: { number } = {}
	for i, flame in at do
		if i == whole then
			out[i] = 1
			continue
		end
		local crowd = 0 -- itself, and as much of each of the others as it is near
		for j, other in at do
			if j ~= whole then
				crowd += math.max(0, 1 - (flame - other).Magnitude / rule.Together)
			end
		end
		out[i] = math.min(rule.Share, rule.Sum / math.max(crowd, 1))
	end
	return out
end

return LanternLight
