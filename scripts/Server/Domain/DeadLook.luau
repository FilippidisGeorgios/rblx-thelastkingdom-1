--!strict
--[[
	DeadLook (2026-12-26)
	No two of the dead alike. The bodies of one skin (tools/zombie/OneBody: the attribute `OneBody` on the model) are the
	same person every time they are cloned; what tells one from the next is how long it has lain and what its clothes went
	through. So at spawn the colour of its pictures is turned a little: the skin greyer or browner, the cloth paler, muddier
	or darker. Only the colour the pictures are shown with changes (SurfaceAppearance.Color): no new picture, no part.

	Bodies built of separate pieces (the older library) are left as they are.

	Location: ServerScriptService.Server.Domain (no state, no loop). Used by World/EnemyService for every body it makes.
]]

local DeadLook = {}

-- each is laid over the body's own colour: 1, 1, 1 changes nothing
DeadLook.SKIN = {
	Color3.new(1, 1, 1),
	Color3.new(0.84, 0.86, 0.88), -- ashen
	Color3.new(0.92, 0.82, 0.7), -- tanned by the earth
	Color3.new(0.74, 0.72, 0.7), -- long dead
	Color3.new(1.1, 1.08, 1.04), -- drained
}
DeadLook.CLOTH = {
	Color3.new(1, 1, 1),
	Color3.new(0.78, 0.76, 0.74), -- soot
	Color3.new(0.9, 0.8, 0.66), -- mud
	Color3.new(0.72, 0.76, 0.84), -- faded and cold
	Color3.new(1.12, 1.1, 1.06), -- bleached
	Color3.new(0.62, 0.58, 0.55), -- dark with old damp
}

-- for a body whose neck or legs are bare on the same pieces as its clothes (the attribute `OneTone`): all of it by one
DeadLook.TONE = {
	Color3.new(1, 1, 1),
	Color3.new(0.8, 0.8, 0.82),
	Color3.new(0.9, 0.82, 0.72),
	Color3.new(0.68, 0.66, 0.65),
	Color3.new(1.1, 1.09, 1.06),
}

local function over(a: Color3, b: Color3): Color3
	return Color3.new(math.min(1, a.R * b.R), math.min(1, a.G * b.G), math.min(1, a.B * b.B))
end

-- Is this part of the body bare skin? (Its own word for it if it has one: a body in a short shirt has bare arms.)
function DeadLook.bare(part: Instance): boolean
	local said = part:GetAttribute("Bare")
	if typeof(said) == "boolean" then
		return said
	end
	return part.Name == "Head" or part.Name == "RightHand" or part.Name == "LeftHand"
end

-- Gives `model` one skin and one cloth of the lists, by `roll` (two numbers from 0 to 1; left out, by chance).
function DeadLook.vary(model: Model, rollSkin: number?, rollCloth: number?): boolean
	if not model:GetAttribute("OneBody") then
		return false
	end
	local function pick(list: { Color3 }, roll: number?): Color3
		local r = roll or math.random()
		return list[math.clamp(math.floor(r * #list) + 1, 1, #list)]
	end
	local skin, cloth = pick(DeadLook.SKIN, rollSkin), pick(DeadLook.CLOTH, rollCloth)
	if model:GetAttribute("OneTone") then
		skin = pick(DeadLook.TONE, rollSkin)
		cloth = skin
	end
	for _, part in model:GetChildren() do
		local look = part:FindFirstChildOfClass("SurfaceAppearance")
		if look and part:IsA("BasePart") then
			look.Color = over(look.Color, if DeadLook.bare(part) then skin else cloth)
		end
	end
	return true
end

return DeadLook
