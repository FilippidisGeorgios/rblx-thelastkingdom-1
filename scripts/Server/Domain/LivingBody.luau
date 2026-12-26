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

	A PERSON OF ONE SKIN (2026-12-26, tools/zombie/Cast: living_man and the others) is a living person already, drawn as one:
	the face, the hair, the hands. Only the tone of the skin and of the wool changes from one to the next.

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

-- how the pictures of a person of one skin are turned: the skin, the clothes
local ONE_SKIN = {
	{ Color3.fromRGB(205, 190, 180), Color3.fromRGB(206, 200, 192) },
	{ Color3.fromRGB(184, 162, 146), Color3.fromRGB(168, 172, 178) },
	{ Color3.fromRGB(214, 202, 194), Color3.fromRGB(186, 178, 160) },
	{ Color3.fromRGB(196, 176, 162), Color3.fromRGB(150, 150, 146) },
}

local function onePerson(model: Model)
	local tone = ONE_SKIN[math.random(#ONE_SKIN)]
	for _, p in model:GetChildren() do
		local picture = p:FindFirstChildOfClass("SurfaceAppearance")
		if picture then
			local bare = p.Name == "Head" or string.find(p.Name, "Hand$") ~= nil or p:GetAttribute("Bare") == true
			picture.Color = tone[if bare then 1 else 2]
		end
	end
end

function LivingBody.make(model: Model, face: string?)
	if model:GetAttribute("OneBody") then
		onePerson(model)
		return
	end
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
