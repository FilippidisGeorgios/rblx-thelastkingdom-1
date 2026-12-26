--!strict
--[[
	SkinLook
	A weapon as a skin shows it (configs/Skins): a copy of the skin's `Base` from ReplicatedStorage.WeaponModels with its parts
	painted. The server lays it on the weapon a player carries (World/WeaponSkinService, World/ShieldService) and the Equipment
	page turns it round in its window (Client/UI/ProfilePages/EquipmentPage): one place, so both show the same thing.

	A model's pivot is where the hand closes; a sword or a bow runs along its +X, a shield looks along its -Z
	(tools/BuildWeaponModels, which makes the folder, says it in full). Nothing in it collides, is hit by a ray, or weighs.

	Location: ReplicatedStorage.Shared.SkinLook (shared: the server and the player's screen both build with it)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)

local SkinLook = {}

-- A copy of the model called `base`, its parts painted by name. Nil where the place has no such model.
function SkinLook.model(base: string, paint: { [string]: any }?): Model?
	local folder = ReplicatedStorage:FindFirstChild("WeaponModels")
	local source = folder and folder:FindFirstChild(base)
	if not (source and source:IsA("Model")) then
		return nil
	end
	local made = source:Clone()
	for _, d in made:GetDescendants() do
		if d:IsA("BasePart") then
			local coat = paint and paint[d.Name]
			if coat then
				if coat.Colour then
					d.Color = coat.Colour
				end
				if coat.Material then
					d.Material = coat.Material
				end
				d.MaterialVariant = coat.Variant or ""
			end
		end
	end
	return made
end

--[[
	What a skin looks like. `worn` = true: only a skin with a body of its own (`Base`); one without leaves the weapon as it is,
	and nil comes back. Otherwise its picture (`Preview`) stands in, so every skin can be shown.
]]
function SkinLook.of(skinId: string, worn: boolean?): Model?
	local skin = Config.get("Skins").List[skinId]
	if not skin then
		return nil
	end
	local base = skin.Base or (if worn then nil else skin.Preview)
	return if base then SkinLook.model(base, skin.Paint) else nil
end

return SkinLook
