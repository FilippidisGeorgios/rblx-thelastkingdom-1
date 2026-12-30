--!strict
--[[
	HunterGlow (2026-12-30)
	What lets the one who hunts be SEEN, in a dark where a lantern reaches nine studs. Nobody is afraid of what they never saw, and it is
	not fair to be killed by it.

	  * `Range, Brightness, Color`: a faint light a hand's breadth before his face. He is a dim shape from the face down before your own
	    light has him. (The Doctor; and the Huntsman, a little: against the mist he is black, and near by he has a face.)
	  * `Eyes`: his eyes are two points of light from this many studs on (the tag `TLK_Glint`; Client/Controllers/GlintController draws
	    them for whoever he faces, when nothing stands between).

	The light goes with his head, it is a child of it, so it is there for every player and goes when he goes.

	Location: ServerScriptService.Server.Domain.HunterGlow (a helper; used by Trial/Doctor and Trial/Huntsman when they are born).
]]

local CollectionService = game:GetService("CollectionService")

local HunterGlow = {}

export type Spec = { Range: number?, Brightness: number?, Color: Color3?, Eyes: number? }

local BEFORE = Vector3.new(0, -0.3, -1.3) -- from the middle of his head

function HunterGlow.put(model: Model, spec: Spec)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	if spec.Range then
		local at = Instance.new("Attachment")
		at.Name = "Glow"
		-- (a head of one skin is hung as it was made: "before his face" is where his body faces)
		local root = model.PrimaryPart
		local before = if root then head.CFrame:VectorToObjectSpace(root.CFrame:VectorToWorldSpace(BEFORE)) else BEFORE
		at.Position = before
		at.Parent = head
		local light = Instance.new("PointLight")
		light.Name = "HunterLight"
		light.Range = spec.Range
		light.Brightness = spec.Brightness or 0.4
		light.Color = spec.Color or Color3.new(1, 1, 1)
		light.Shadows = false
		light.Parent = at
	end
	if spec.Eyes then
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Name == "EyeGlow" then
				p:SetAttribute("Glint", "eyes")
				p:SetAttribute("GlintFar", spec.Eyes)
				CollectionService:AddTag(p, "TLK_Glint")
			end
		end
	end
end

return HunterGlow
