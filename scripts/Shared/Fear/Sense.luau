--!strict
--[[
	Fear.Sense (2026-12-30)
	What lies round somebody's eyes, so that a fright has room to happen: how far the way goes on ahead and behind, how near the
	walls are, where another way opens to the side, and where there is a piece of wall fit to carry a face.

	Pure: it is handed a `cast` (a ray against the earth and whatever is solid) and does the asking. The same code reads a tunnel
	dug in the earth, a wood, a cellar: nothing here knows a plan or a place.

	Location: ReplicatedStorage.Shared.Fear.Sense (the client's; Client/Controllers/FrightController gives it its rays)
]]

local Sense = {}

export type Hit = { at: Vector3, normal: Vector3, far: number, material: Enum.Material?, thing: Instance? }
-- A ray from `from` along `way` (its length is how far it goes). Nil: nothing solid there.
export type Cast = (from: Vector3, way: Vector3) -> Hit?

export type Opening = {
	at: Vector3, -- the point of your own way from which the other one opens (at the height of the eyes)
	far: number, -- how far ahead that is
	way: Vector3, -- into the other way
	deep: number, -- how far one sees into it from there
	through: boolean, -- it goes on, on the other side too
}

export type Around = {
	way: Vector3, -- where the eyes look, level
	right: Vector3,
	ahead: number, -- free studs
	behind: number,
	left: number,
	side: number, -- to the right
	walls: number, -- to the nearer one of the two
	opening: Opening?,
}

local FAR = 60 -- a ray goes no farther
local EACH = 2 -- a look to the side every so many studs
local WIDE = 9.5 -- studs: where the side is free for so long there is a way, and not only a hollow in the wall
local ACROSS = 20

function Sense.level(v: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
end

local function free(cast: Cast, from: Vector3, way: Vector3): number
	local hit = cast(from, way)
	return if hit then hit.far else way.Magnitude
end

-- `from`, `to`: between how many studs ahead a side way is looked for (it must open where it can be seen, and not at your feet).
function Sense.around(cast: Cast, eye: Vector3, look: Vector3, from: number, to: number): Around
	local way = Sense.level(look)
	local right = way:Cross(Vector3.yAxis)
	local ahead = free(cast, eye, way * FAR)
	local out: Around = {
		way = way,
		right = right,
		ahead = ahead,
		behind = free(cast, eye, way * -FAR),
		left = free(cast, eye, right * -ACROSS),
		side = free(cast, eye, right * ACROSS),
		walls = 0,
		opening = nil,
	}
	out.walls = math.min(out.left, out.side)
	for far = from, math.min(to, ahead - 1.5), EACH do
		local at = eye + way * far
		local r, l = free(cast, at, right * ACROSS), free(cast, at, right * -ACROSS)
		if r >= WIDE or l >= WIDE then
			out.opening = {
				at = at,
				far = far,
				way = if r >= l then right else -right,
				deep = math.max(r, l),
				through = r >= WIDE and l >= WIDE,
			}
			break
		end
	end
	return out
end

--[[
	Where the pieces of a face come to lie on a wall. `spots`: right and up of its middle, in studs. A ray goes from before each
	straight into the wall, so the face lies IN the earth, bent as the earth is bent. Nil when the wall is not fit to carry it:
	a hole, a corner, a beam in the way, or more than `rough` studs between its nearest and its farthest piece.
]]
function Sense.onWall(cast: Cast, middle: Vector3, into: Vector3, spots: { Vector2 }, reach: number, rough: number): { Hit }?
	local way = Sense.level(into)
	local right = way:Cross(Vector3.yAxis)
	local list: { Hit } = {}
	local least, most = math.huge, 0
	for i, s in spots do
		local hit = cast(middle + right * s.X + Vector3.new(0, s.Y, 0), way * reach)
		if not hit or hit.normal:Dot(-way) < 0.35 then
			return nil
		end
		least, most = math.min(least, hit.far), math.max(most, hit.far)
		if most - least > rough then
			return nil
		end
		list[i] = hit
	end
	return list
end

-- The ground under a point. Nil: none within `reach`.
function Sense.ground(cast: Cast, at: Vector3, reach: number?): Vector3?
	local hit = cast(at, Vector3.new(0, -(reach or 16), 0))
	return if hit and hit.normal.Y > 0.5 then hit.at else nil
end

-- Is `at` before eyes at `eye` that look along `look`: within `half` degrees to either side?
function Sense.before(eye: Vector3, look: Vector3, at: Vector3, half: number): boolean
	local to = Sense.level(at - eye)
	return math.deg(math.acos(math.clamp(Sense.level(look):Dot(to), -1, 1))) <= half
end

return Sense
