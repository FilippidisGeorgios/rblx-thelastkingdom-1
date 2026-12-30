--!strict
--[[
	Finite (2026-12-30)
	A NUMBER THAT IS NO NUMBER (0/0, the direction of nothing) goes through every spring it touches and never leaves again: the body it is
	in is not drawn any more, without a word in the log. Seen in Studio on 30 Dec: he who looks in at the small room was heard and never seen.

	`Finite.broken(value)` looks through numbers, vectors, frames and tables of them, and answers with the way to the first one that is no
	number ("motion.arms.Right.vel"), or nil when all is well.
	`Finite.pose(p)` is the quick question for every picture: is each frame of this pose a frame?

	Location: ReplicatedStorage.Shared.Anim.Finite. Pure.
]]

local Finite = {}

local function bad(x: number): boolean
	return x ~= x or x == math.huge or x == -math.huge
end

local function badVector(v: Vector3): boolean
	return bad(v.X + v.Y + v.Z)
end

local function badFrame(cf: CFrame): boolean
	return badVector(cf.Position) or badVector(cf.LookVector) or badVector(cf.UpVector)
end

function Finite.broken(value: any, deep: number?): string?
	local left = deep or 4
	local kind = typeof(value)
	if kind == "number" then
		return if value ~= value then "" else nil
	elseif kind == "Vector3" then
		return if badVector(value) then "" else nil
	elseif kind == "CFrame" then
		return if badFrame(value) then "" else nil
	elseif kind == "table" and left > 0 then
		for key, one in value do
			local way = Finite.broken(one, left - 1)
			if way then
				return tostring(key) .. (if way == "" then "" else "." .. way)
			end
		end
	end
	return nil
end

function Finite.pose(p: { [string]: CFrame }): boolean
	for _, cf in p do
		if badFrame(cf) then
			return false
		end
	end
	return true
end

return Finite
