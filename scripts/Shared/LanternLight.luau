--!strict
--[[
	LanternLight
	How much light the lanterns of a party give on ONE player's own screen (2026-12-30, the developer: the lamp should reach
	2/5 of what it did, and "when there are many players the whole place is lit very easily").

	You see by your own lantern. The others' are small warm lights in the dark, so that you know where they are: each gives a
	share of its light and of its reach, and all that stand about you share one amount between them. Eight together are then
	hardly brighter than two, and the dark stays as large as it was.

	Only what each player's own eyes see: nothing here is known to the server, and it is the same at every picture quality.

	Location: ReplicatedStorage.Shared.LanternLight (pure; the numbers are configs/Catacombs.Lantern.Others)
]]

local LanternLight = {}

export type Others = {
	Share: number, -- how much of its brightness another's lantern keeps
	Reach: number, -- and how much of its reach
	Near: number, -- studs: those this near to you share one amount
	Sum: number, -- that amount, in lanterns
}

-- The share of its brightness that each of the others' lanterns gives, for eyes at `eye` and flames at `at` (in that order).
function LanternLight.shares(eye: Vector3, at: { Vector3 }, rule: Others): { number }
	local near = 0
	for _, flame in at do
		if (flame - eye).Magnitude <= rule.Near then
			near += 1
		end
	end
	local each = if near > 0 then math.min(rule.Share, rule.Sum / near) else rule.Share
	local out: { number } = {}
	for i, flame in at do
		out[i] = if (flame - eye).Magnitude <= rule.Near then each else rule.Share
	end
	return out
end

return LanternLight
