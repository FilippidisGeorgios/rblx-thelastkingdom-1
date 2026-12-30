--!strict
--[[
	Sight (2026-12-30)
	Who has somebody before their eyes. One question with one answer for the server, which moves the Huntsman only while nobody has
	him in view (Server/Domain/HuntsmanBrain), and for each player's own screen, which must stop him in the very picture in which he
	comes into view (Client/Controllers/HuntsmanController): if the two did not agree, he would be seen walking, or stand where he is not.

	`HalfAngle` is as wide as the widest picture (the view is 80 degrees high: half of it is 56 degrees wide on a monitor, 62 on a
	phone), and counts to the nearest edge of him (`Half`), not to his middle: at six studs an arm of his is in the picture long before
	the rest. Only on the level: whoever looks at their own feet still faces the same way. Whether something stands between is the
	asker's to say.

	Location: ReplicatedStorage.Shared.World.Sight (pure).
]]

local Sight = {}

export type See = {
	Reach: number, -- studs
	HalfAngle: number, -- degrees either side of where they face
	Half: number?, -- half of his width, in studs
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Does somebody with their eyes at `eye`, looking along `look`, have him (standing at `him`) before them?
function Sight.has(see: See, eye: Vector3, look: Vector3, him: Vector3): boolean
	local to = flat(him - eye)
	local far = to.Magnitude
	if far > see.Reach then
		return false
	end
	if far < 0.5 then
		return true
	end
	local l = flat(look)
	if l.Magnitude < 1e-3 then
		return false
	end
	local off = math.deg(math.acos(math.clamp(l.Unit:Dot(to / far), -1, 1)))
	return off - math.deg(math.atan2(see.Half or 0, far)) <= see.HalfAngle
end

--[[
	What of him an eye can meet, when he stands at `at` with his head at `head`: the head, the chest, a shoulder on either side. He
	is seen when nothing solid lies between the eye and one of them.
]]
local SHOULDER = Vector3.new(1.15, 1.1, 0)
function Sight.marks(at: CFrame, head: Vector3): { Vector3 }
	return { head, at.Position, at * SHOULDER, at * (SHOULDER * Vector3.new(-1, 1, 1)) }
end

return Sight
