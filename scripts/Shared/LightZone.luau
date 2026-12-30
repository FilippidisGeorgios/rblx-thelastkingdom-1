--!strict
--[[
	LightZone
	Which dark room a point is standing in. Pure geometry, so it can be tested.

	A zone is a box (a CFrame and a size). `contains` asks whether a point is inside it, in the box's own space, so a
	box turned at any angle works. `pick` chooses between zones that overlap (a passage inside a larger cave): the
	one with the higher priority, and between equals the smaller one (the more specific place wins).

	Location: ReplicatedStorage.Shared.LightZone
]]

local LightZone = {}

export type Zone = {
	id: string,
	cframe: CFrame,
	size: Vector3,
	priority: number,
}

function LightZone.contains(zone: Zone, point: Vector3): boolean
	local local_ = zone.cframe:PointToObjectSpace(point)
	local half = zone.size / 2
	return math.abs(local_.X) <= half.X and math.abs(local_.Y) <= half.Y and math.abs(local_.Z) <= half.Z
end

local function volume(zone: Zone): number
	return zone.size.X * zone.size.Y * zone.size.Z
end

-- The zone that rules at `point`, or nil when it is in none.
function LightZone.pick(zones: { Zone }, point: Vector3): Zone?
	local best: Zone? = nil
	for _, zone in zones do
		if LightZone.contains(zone, point) then
			if best == nil or zone.priority > best.priority or (zone.priority == best.priority and volume(zone) < volume(best)) then
				best = zone
			end
		end
	end
	return best
end

-- How much of a flame's POINT is seen from `far` studs away (configs/LightZones.Glints): near by there is the flame itself, from `full`
-- on it is lost in the dark and the point is all there is, and near the end of its `reach` the point goes out too.
function LightZone.glint(far: number, reach: number, from: number, full: number): number
	local come = math.clamp((far - from) / math.max(full - from, 0.01), 0, 1)
	local go = math.clamp((reach - far) / math.max(reach * 0.25, 0.01), 0, 1)
	return come * come * (3 - 2 * come) * go
end

return LightZone
