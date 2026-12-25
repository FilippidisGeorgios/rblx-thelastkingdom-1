--!strict
--[[
	LivingBody (2026-12-25)
	Makes a living person of a body from ServerStorage.Assets.Undead: the cured, the prisoners, the scribe. They wear the
	same clothes as the dead (they were found in what they fell in), but under them is a person:

	  * THE FACE. A dead head (a `head_*` piece of tools/zombie/Kit) is changed for a living one, on the same pivot, at the
	    same scale: `man`, or whatever the unit's config calls for (`Face = "elder"`). Eyes that look at you, a closed
	    mouth, hair. Under a hood the hair stays out, as it did.
	  * THE SKIN. Hands and forearms lose the rotten skin's variant and take the tone of the face. The tone is darker than
	    a skin colour looks in a colour picker: our halls are lit by fires and shown bright, and anything lighter is white.
	  * THE MARKS of the curse (the glow in the eyes, the cords of the neck, the blotches) are hidden.
	  * No two alike: three tones of skin, five colours of hair.

	Location: ServerScriptService.Server.Domain (no state, no loop). Used by World/EnemyService when `Cured` is set.
]]

local ServerStorage = game:GetService("ServerStorage")

local LivingBody = {}

type Tone = { skin: Color3, face: Color3 }
local TONES: { Tone } = {
	{ skin = Color3.fromRGB(118, 84, 66), face = Color3.fromRGB(205, 190, 180) },
	{ skin = Color3.fromRGB(100, 70, 53), face = Color3.fromRGB(182, 160, 145) },
	{ skin = Color3.fromRGB(128, 94, 76), face = Color3.fromRGB(220, 206, 198) },
}
local HAIR = {
	Color3.fromRGB(74, 54, 40),
	Color3.fromRGB(50, 41, 36),
	Color3.fromRGB(112, 86, 58),
	Color3.fromRGB(92, 58, 40),
	Color3.fromRGB(122, 114, 104),
}
local CURSE_MARKS = { HollowLight = true, NeckCord = true, Vein = true, Blotch = true, Tear = true, Hollow = true, Socket = true }

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- The dead face out, a living one in its place. Nothing happens when the place has no such head (an older library).
local function changeFace(model: Model, kind: string): Model?
	local assets = ServerStorage:FindFirstChild("Assets")
	local kit = assets and assets:FindFirstChild("SoldierKit")
	local master = kit and kit:FindFirstChild("head_" .. kind)
	local piece: Model? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("Model") and string.sub(d.Name, 1, 5) == "head_" then
			piece = d
			break
		end
	end
	if not piece or piece.Name == "head_" .. kind or piece.Name == "head_elder" then
		return piece -- it has a living face already (the scribe's is put on in the library, with his cap and spectacles)
	end
	local on = model:FindFirstChild((piece:GetAttribute("KitOn") :: string?) or "Head")
	if not (master and master:IsA("Model") and on and on:IsA("BasePart")) then
		return piece
	end
	local made = master:Clone()
	local scale = piece:GetAttribute("KitScale")
	if typeof(scale) == "number" and math.abs(scale - 1) > 1e-3 then
		made:ScaleTo(scale)
	end
	made:PivotTo(piece:GetPivot())
	if not piece:FindFirstChild("Hair") then
		local hair = made:FindFirstChild("Hair")
		if hair then
			hair:Destroy()
		end
	end
	local parent = piece.Parent
	piece:Destroy()
	for _, p in made:GetChildren() do
		if p:IsA("BasePart") then
			weld(on, p)
		end
	end
	made.Parent = parent
	return made
end

function LivingBody.make(model: Model, face: string?)
	local tone = TONES[math.random(#TONES)]
	local head = changeFace(model, face or "man")
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if CURSE_MARKS[d.Name] then
				d.Transparency = 1
			elseif d.Material == Enum.Material.Concrete then
				if d:IsA("UnionOperation") then
					d.UsePartColor = true -- its cubes carry their own colours
				end
				d.Color = tone.skin
				d.Material = Enum.Material.SmoothPlastic
				d.MaterialVariant = ""
			end
		end
	end
	if head then
		local skin, hair = head:FindFirstChild("Skin"), head:FindFirstChild("Hair")
		local picture = skin and skin:FindFirstChildOfClass("SurfaceAppearance")
		if picture then
			picture.Color = tone.face
		end
		if hair and hair:IsA("BasePart") and head.Name == "head_man" then
			hair.Color = HAIR[math.random(#HAIR)]
		end
	end
end

return LivingBody
