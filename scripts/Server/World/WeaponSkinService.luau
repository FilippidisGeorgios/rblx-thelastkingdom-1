--!strict
--[[
	WeaponSkinService
	Puts the skin a player chose on the weapon they carry, and gives the skins that are FOUND in the castle
	(configs/Skins, docs/systems/ProfilePass.md).

	THE LOOK. World/WeaponVisualService (the developer's own file) makes every weapon and holds it by one joint; this file stands
	beside it and never changes it. When a weapon model comes onto a body, a skin that has a body of its own is laid over it:
	the parts one saw are hidden, the skin's are welded to the same hilt, in the same place. A bow keeps its string, its tips and
	its arrow (they belong to the hilt). A skin without a body of its own (the old blade, the yew bow) leaves it as it was made.
	A choice made in the middle of a run has the weapons made once more (`WeaponVisualService.refresh`).

	FOUND. An area cleared gives its skin to every player who is there (`Source.Kind = "area"`), a run won gives its own
	(World/RunSettlement). `WardrobeService.give` writes it down and tells them.

	Place: Forgotten Lands ONLY (Server/World). The shield is World/ShieldService's.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local GearModels = require(Server.Domain.GearModels)
local SkinRules = require(Server.Domain.Skins)
local GameService = require(Server.Services.GameService)
local WardrobeService = require(Server.Services.WardrobeService)
local AreaService = require(script.Parent.AreaService)
local WeaponVisualService = require(script.Parent.WeaponVisualService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local SkinLook = require(ReplicatedStorage.Shared.SkinLook)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local WeaponSkinService = {}

WeaponSkinService.Name = "WeaponSkinService"

local log = Logger.new("WeaponSkinService")

local PREFIX = "Weapon_"
-- the hilt's own frame has the weapon along +Y; a skin's body runs along +X
local ALONG = CFrame.Angles(0, 0, math.rad(90))

local function hiltOf(character: Model, weaponId: string): BasePart?
	local joint = character:FindFirstChild("WeaponGrip_" .. weaponId, true)
	return if joint and joint:IsA("Motor6D") then joint.Part1 else nil
end

-- What is seen of the weapon goes, what works stays: the hilt, its string and the arrow.
local function hide(model: Model, hilt: BasePart, keepsString: boolean)
	hilt.Transparency = 1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= hilt then
			if d:FindFirstAncestor("Arrow") == nil then
				d:Destroy()
			end
		elseif d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") or d:IsA("Sparkles") or d:IsA("Decal") then
			d:Destroy()
		elseif d:IsA("Beam") and not keepsString then
			d:Destroy()
		end
	end
end

local function dress(player: Player, character: Model, model: Model, weaponId: string)
	local def = Config.get("Gear").Weapons[weaponId]
	local worn = WardrobeService.worn(player, weaponId)
	if not (def and worn) or model:GetAttribute("Skin") ~= nil then
		return
	end
	local look = SkinLook.of(worn, true)
	model:SetAttribute("Skin", worn)
	if not look then
		return
	end
	local hilt = hiltOf(character, weaponId)
	if not hilt then
		look:Destroy()
		return
	end
	hide(model, hilt, def.String ~= nil)
	if def.Kit and def.Scale and def.Scale ~= 1 then
		look:ScaleTo(def.Scale)
	end
	-- where the hand closes on this hilt, and the skin's body along it
	local grip = (if def.Kit then CFrame.new() else GearModels.gripSeat(hilt)) * ALONG
	look:PivotTo(CFrame.new())
	for _, d in look:GetDescendants() do
		if d:IsA("BasePart") then
			local w = Instance.new("Weld") -- (its frame written in it: see Domain/GearModels)
			w.C0 = grip * d.CFrame
			w.Part0, w.Part1 = hilt, d
			w.Parent = d
			d.Anchored = false
			d.Massless = true
			d.Parent = model
		end
	end
	look:Destroy()
end

local function watchBody(player: Player, character: Model)
	local function seen(child: Instance)
		if child:IsA("Model") and string.sub(child.Name, 1, #PREFIX) == PREFIX then
			dress(player, character, child, string.sub(child.Name, #PREFIX + 1))
		end
	end
	character.ChildAdded:Connect(seen)
	for _, child in character:GetChildren() do
		seen(child)
	end
end

--==========================================================================
function WeaponSkinService.Init() end

function WeaponSkinService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end

	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			watchBody(player, character)
		end)
		if player.Character then
			watchBody(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	-- another choice: the weapons are made again, and dressed as they come
	WardrobeService.onWorn(function(player: Player, weaponId: string, skinId: string)
		local character = player.Character
		local model = character and character:FindFirstChild(PREFIX .. weaponId)
		if model and model:GetAttribute("Skin") ~= skinId then
			WeaponVisualService.refresh(player)
		end
	end)

	-- found: the area was cleared with them in it
	AreaService.onCleared(function(index: number)
		for _, skinId in SkinRules.foundInArea(Config.get("Skins"), index) do
			for _, player in Players:GetPlayers() do
				WardrobeService.give(player, skinId)
			end
		end
	end)
	log:info("ready")
end

return WeaponSkinService
