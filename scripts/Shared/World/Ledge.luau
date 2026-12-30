--!strict
--[[
	Ledge (2026-12-30)
	Where a swimmer can get out of the lake (docs/systems/DrownedYards.md). Roblox lets nobody out of the water by themselves onto
	anything that stands higher than the surface, so Client/Controllers/SwimController carries them; this says where to.

	    Ledge.find(cast, fits, at, dir, level, S) -> Vector3?    what they will stand on: a point of its top

	  cast(from, way)  -> (Vector3?, Vector3?)   the first solid thing on that line: where, and which way it faces
	  fits(top)        -> boolean                has a body room to stand there
	  at               the middle of the swimmer
	  dir              which way they push (flat, of length 1)
	  level            how high the water stands
	  S                configs/Yards.Swim: `Ahead` (how far ahead it looks), `Under` and `High` (how far under and over the water the
	                   top may lie)

	It takes the nearest one ahead. What hangs over it (an eave, a beam) is looked under; what stands between it and the swimmer, or
	over the swimmer's head, forbids it.

	Pure. Location: ReplicatedStorage.Shared.World.Ledge
]]

local Ledge = {}

local LAYERS = 3 -- so many things over each other are looked through

function Ledge.find(
	cast: (Vector3, Vector3) -> (Vector3?, Vector3?),
	fits: (Vector3) -> boolean,
	at: Vector3,
	dir: Vector3,
	level: number,
	S: any
): Vector3?
	local low = level - S.Under
	for _, ahead in S.Ahead do
		local x, z = at.X + dir.X * ahead, at.Z + dir.Z * ahead
		local y = level + S.High + 1
		for _ = 1, LAYERS do
			local top, facing = cast(Vector3.new(x, y, z), Vector3.new(0, low - 0.05 - y, 0))
			if not (top and facing) then
				break
			end
			if top.Y - level <= S.High and top.Y >= low and facing.Y > 0.5 and fits(top) then
				-- up beside it, and over its edge
				local head = math.max(at.Y + 0.6, level + 0.6)
				local up = top.Y + 3.2
				local free = cast(Vector3.new(at.X, head, at.Z), Vector3.new(0, up - head, 0)) == nil
				if free and cast(Vector3.new(at.X, top.Y + 1.6, at.Z), dir * ahead) == nil then
					return top
				end
			end
			y = top.Y - 0.3
			if y <= low then
				break
			end
		end
	end
	return nil
end

--[[
	Where the body is on its way up: `share` 0..1 of the way from `from` (its middle in the water) to `to` (its middle when it
	stands). First up along the edge, then over it.
]]
function Ledge.way(from: Vector3, to: Vector3, share: number): Vector3
	local s = math.clamp(share, 0, 1)
	local up = math.clamp(s / 0.68, 0, 1)
	up = 1 - (1 - up) * (1 - up)
	local over = math.clamp((s - 0.34) / 0.66, 0, 1)
	over = over * over * (3 - 2 * over)
	-- (a little higher than it will stand, while it goes over the edge)
	local lift = 0.35 * math.sin(math.pi * math.clamp((s - 0.3) / 0.7, 0, 1))
	return Vector3.new(from.X + (to.X - from.X) * over, from.Y + (to.Y - from.Y) * up + lift, from.Z + (to.Z - from.Z) * over)
end

return Ledge
