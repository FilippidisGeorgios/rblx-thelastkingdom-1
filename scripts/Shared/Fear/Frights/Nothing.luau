--!strict
--[[
	Frights.Nothing (2026-12-30)
	The small nothings: one scrape in a wall, one bare step, a breath, a flame that leans. Nothing comes of them. They fill nine tenths
	of a visit, they need no body and no picture, and they are what makes every quiet second suspect.

	WHAT each of them is stands in configs/Frights (`With`), a list of
	    { at = seconds, say = a sound, from = where, far = { from, to }, chance = 0..1 }
	    { at = seconds, dim = { share, seconds, back, fall } }        the lantern's flame leans
	    { at = seconds, crumbs = how many }                           earth out of the roof

	WHERE FROM:  wall     in the nearer wall, a little behind the shoulder
	             behind   along the way they came
	             side     through the earth, to one side
	             opening  out of a way that opens to the side; if there is none, from ahead
	             roof     over the way, `far` studs ahead
	             ear      a hand's breadth from one ear

	Seven in ten come from behind or from a side, and mostly from the other side than the last. None ever comes from where the hunter
	is, while he is anywhere near: nothing here is a false word about him.

	Location: ReplicatedStorage.Shared.Fear.Frights.Nothing
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Nothing = {}

local NEAR = 110 -- studs: as long as the hunter is within this, nothing comes from his side

-- Is this direction clear of the hunter's? (45 degrees to either side of him are his.)
local function clear(w: Fright.World, way: Vector3): boolean
	local at, far = w.hunter()
	if not at or far > NEAR then
		return true
	end
	local to = (at - w.feet()) * Vector3.new(1, 0, 1)
	return to.Magnitude < 1 or way:Dot(to.Unit) < 0.7
end

local function placeOf(w: Fright.World, row: any): (Vector3 | string)?
	local a = w.around
	local eye = w.eye().Position
	local side = Fright.side(w)
	local range = row.far or { 8, 12 }
	local far = w.random:NextNumber(range[1], range[2])
	if row.from == "ear" then
		return if side < 0 then "left" else "right"
	elseif row.from == "wall" then
		local right = a.side <= a.left
		local out = a.right * (if right then 1 else -1)
		local from = eye - a.way * math.min(w.random:NextNumber(1, 3), math.max(0, a.behind - 0.5))
		local hit = w.cast(from, out * 12)
		local at = if hit then hit.at + out * 0.6 else from + out * math.min(a.walls + 0.6, 6)
		return at + Vector3.new(0, w.random:NextNumber(-1.6, 0.4), 0)
	elseif row.from == "behind" then
		local way = Fright.turned(-a.way, w.random:NextNumber(-20, 20))
		return if clear(w, way) then eye - Vector3.new(0, 3.5, 0) + way * far else nil
	elseif row.from == "opening" then
		local o = a.opening
		if o and clear(w, o.way) then
			return o.at + o.way * math.min(o.deep, 6)
		end
		return if clear(w, a.way) then eye + a.way * math.min(a.ahead, 9) else nil
	elseif row.from == "roof" then
		local over = eye + a.way * math.min(far, math.max(0, a.ahead - 0.8))
		local hit = w.cast(over, Vector3.new(0, 14, 0))
		return if hit then hit.at else over + Vector3.new(0, 4, 0)
	end
	-- to a side, through whatever is there
	for _, s in { side, -side } do
		local way = Fright.turned(a.right * s, s * w.random:NextNumber(-25, 40))
		if clear(w, way) then
			return eye + way * far - Vector3.new(0, 2, 0)
		end
	end
	return nil
end

function Nothing.begin(w: Fright.World): Reel.Reel?
	local rows = w.rows
	if not (rows and w.around) then
		return nil
	end
	local r = Reel.new()
	local any = false
	local last: (Vector3 | string)? = nil
	for _, row in rows do
		if row.chance and w.random:NextNumber() >= row.chance then
			continue
		end
		if row.say then
			-- (what belongs together comes from the same place)
			local at = last
			if not at or row.from ~= rows[1].from then
				at = placeOf(w, row)
				last = at
			end
			if at then
				any = true
				r:at(row.at, function()
					w.say(row.say, at :: any)
				end)
			end
		elseif row.dim then
			any = true
			r:at(row.at, function()
				w.dark.dim(row.dim[1], row.dim[2], row.dim[3], row.dim[4])
			end)
		elseif row.crumbs and typeof(last) == "Vector3" then
			local at = last :: Vector3
			r:at(row.at, function()
				w.shades.crumbs(at, row.crumbs, nil, 1.2)
			end)
		end
	end
	if not any then
		return nil
	end
	r:ends(3)
	return r
end

return Nothing :: Fright.Module
