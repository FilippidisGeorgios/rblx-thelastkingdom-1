--!strict
--[[
	BuildAlbumStand.luau (2026-12-27)

	WHERE  the lobby place (Kingdom Hub), Edit mode.
	RUN    loadstring(bundle.__Tools.BuildAlbumStand.Source)()      (safe to run again)

	One lectern beside the Storyteller with the player's album open on it: the lectern of the chapel, its written page taken
	off and two old prints laid on the paper, and a candle on a stick by it. One thing and no more: the square is the
	developer's (docs/systems/Lobby.md). The Model is tagged TLK_AlbumStand; Hub/AlbumStandService gives it "press E".

	NOTE: a tool, not game code. Not synced by Rojo. The result lives in the place.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local V = Vector3.new
local rad = math.rad
local cfg = require((ReplicatedStorage :: any).Config.Album:Clone()) :: any
local kit = (ServerStorage :: any).Assets.LobbyKit
local lobby = (workspace :: any).Lobby
-- (the reader stands on its front, -Z, with their back to the square; outside the Storyteller's ring, or they would talk to
-- him while they read)
local PLACE = CFrame.lookAlong(V(36, 2, -43), V(-0.41, 0, 0.912))

local dressing = lobby.Dressing
local old = dressing:FindFirstChild("Album")
if old then
	old:Destroy()
end
local group = Instance.new("Model")
group.Name = "Album"
group.WorldPivot = PLACE

local stand = kit.Lectern:Clone() :: Model
stand:PivotTo(PLACE)
for _, d in stand:GetDescendants() do
	if d.Name == "Tome_Ink" then
		d:Destroy()
	end
end
stand.Parent = group

-- an old print on each page: x across, y up, z toward the reader is -Z
local function print(id: string, x: number, spin: number)
	local card = Instance.new("Part")
	card.Name = "Print_" .. id
	card.Size = V(0.7, 0.012, 0.525)
	card.Anchored = true
	card.CanCollide, card.CanQuery, card.CanTouch, card.CastShadow = false, false, false, false
	card.Material, card.Color = Enum.Material.Fabric, Color3.fromRGB(214, 196, 158)
	card.CFrame = PLACE * CFrame.new(x, 4.235, -0.09) * CFrame.Angles(rad(-31), 0, 0) * CFrame.Angles(0, 0, rad(if x < 0 then 7 else -7)) * CFrame.Angles(0, rad(spin), 0)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = cfg.Pictures[id].image
	decal.Parent = card
	card.Parent = group
end
print("supper", 0.44, 3)
print("light", -0.44, -4)

-- the light it is read by: a cask, and a candle on it
local function put(name: string, at: CFrame): Model
	local m = kit[name]:Clone() :: Model
	m:PivotTo(at)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	m.Parent = group
	return m
end
local side = PLACE * CFrame.new(2.35, 0, 0.5) * CFrame.Angles(0, rad(40), 0)
local cask = put("Cask", side)
local box, size = cask:GetBoundingBox()
local top = box.Y + size.Y / 2
local stick = put("Candlestick", CFrame.new(box.X, top - 0.04, box.Z))
local tip = stick:GetBoundingBox().Y + 0.86
local flame = put("Flame", CFrame.new(box.X, tip - 0.06, box.Z))
local wick = flame:FindFirstChildWhichIsA("BasePart", true) :: BasePart
local light = Instance.new("PointLight")
light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 176, 98), 16, 3, false
light.Parent = wick

group.Parent = dressing
CollectionService:AddTag(group, "TLK_AlbumStand")
return "the album stands at " .. tostring(PLACE.Position)
