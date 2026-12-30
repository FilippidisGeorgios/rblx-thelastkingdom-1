--!strict
--[[
	Nearer (2026-12-30)
	WHAT IS TO BE SEEN FARTHER THAN SIGHT GOES. In the dark places the fog is whole at some twenty studs (configs/LightZones), and
	whatever stands beyond is black: a far candle, a friend's lantern, the eyes and the grin at the end of a passage. A gui that lies
	"always on top" is not in the fog, but it lies on top of the sword and the shield too, and of a friend who stands before it, and
	the pictures Studio takes of the game do not show it at all (30 Dec: so nobody noticed that there was none).

	So such a thing is hung NEAR the eyes, on the line to where it really is: before the fog begins, behind whatever they hold. What
	is measured in dots of the screen stays as it is; what is measured in studs is made smaller by the number `put` answers.

	    local k = Nearer.put(part, eye, goal)      -- at every picture, after the camera has been moved

	Whether something stands between is for the caller to ask, by a ray.

	Location: ReplicatedStorage.Shared.Nearer (used by Client/Controllers/GlintController and Shared/Fear/FarFace).
]]

local Nearer = {}

-- Studs before the eyes: beyond the blade and the shield (3), and before the nearest of the fogs begins (7, the Catacombs).
Nearer.AT = 6.4

-- Hangs `part` on the line from `eye` to `goal`; answers how much smaller a thing must be there than where it is.
function Nearer.put(part: BasePart, eye: Vector3, goal: Vector3): number
	local way = goal - eye
	local far = way.Magnitude
	if far <= Nearer.AT then
		part.CFrame = CFrame.new(goal)
		return 1
	end
	local k = Nearer.AT / far
	part.CFrame = CFrame.new(eye + way * k)
	return k
end

return Nearer
