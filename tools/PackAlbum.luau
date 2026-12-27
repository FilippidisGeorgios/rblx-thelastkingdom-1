--!strict
--[[
	PackAlbum.luau (2026-12-27)

	WHERE  the gameplay place (Forgotten Lands), Edit mode.
	RUN    loadstring(bundle.__Tools.PackAlbum.Source)()            builds ServerStorage.AlbumPack and says what is in it
	       loadstring(bundle.__Tools.PackAlbum.Source)()("upload")  and sends it to the group (permanent)

	What the scenes of the album (configs/AlbumFilm) borrow from the castle: the house the player was born in, whole, as it
	stands in the seventh area; the child's bed and the wooden horse; firs and bare trees; the soldier's sword.
	tools/LoadAlbum.luau takes it out again in the lobby place. Every piece's zero is the ground under its middle, its front
	toward -Z.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local assets = (ServerStorage :: any).Assets
local old = ServerStorage:FindFirstChild("AlbumPack")
if old then
	old:Destroy()
end
local pack = Instance.new("Model")
pack.Name = "AlbumPack"

local function add(source: Instance, name: string, origin: CFrame)
	local m: Model
	if source:IsA("Model") then
		m = source:Clone()
	else
		m = Instance.new("Model")
		source:Clone().Parent = m
	end
	m.Name = name
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.CFrame = origin:ToObjectSpace(d.CFrame)
		end
	end
	m.PrimaryPart = nil
	m.WorldPivot = CFrame.new()
	m.Parent = pack
end

local seven = (workspace :: any).Gameplay.Battleground.Decorations.Area7
local house = seven.WidowsHouse
-- the middle of its floor; its door looks to +Z in the area, to -Z here
local at = CFrame.new(52, 4.05, -1675) * CFrame.Angles(0, math.pi, 0)
add(house, "House", at)
local bed = seven.Home.ChildBed
add(bed, "ChildBed", CFrame.new(58.6, 4.05, -1677.2) * CFrame.Angles(0, math.pi, 0))
local horse = assets.WorksKit.ToyHorse_Wood
add(horse, "ToyHorse", horse.CFrame)
for _, name in { "Fir1", "Fir2", "Fir3", "Fir5", "Fir7", "Bare1", "Bare2", "Dead1" } do
	local tree = assets.ForestKit[name]
	add(tree, name, tree:GetPivot())
end
add(assets.Arms.KnightSword, "Sword", assets.Arms.KnightSword:GetPivot())
add(assets.Props.BreadBasket, "BreadBasket", assets.Props.BreadBasket:GetPivot())
add(assets.Props.Firewood, "Firewood", assets.Props.Firewood:GetPivot())
pack.Parent = ServerStorage

local report = {}
local variants: { [string]: boolean } = {}
for _, m in pack:GetChildren() do
	local _, size = (m :: Model):GetBoundingBox()
	table.insert(report, ("%s %d (%.1f %.1f %.1f)"):format(m.Name, #m:GetDescendants(), size.X, size.Y, size.Z))
end
for _, d in pack:GetDescendants() do
	if d:IsA("BasePart") and d.MaterialVariant ~= "" then
		variants[d.MaterialVariant] = true
	end
end
local names = {}
for v in variants do
	table.insert(names, v)
end
table.insert(report, "surfaces: " .. table.concat(names, " "))

return function(what: string?): string
	if what ~= "upload" then
		return table.concat(report, "\n")
	end
	local result, id = (AssetService :: any):CreateAssetAsync(pack, Enum.AssetType.Model, {
		Name = "album pieces",
		Description = "The house, the trees and the small things of the album's scenes",
		CreatorId = 32361153,
		CreatorType = Enum.AssetCreatorType.Group,
	})
	pack:Destroy()
	return tostring(result) .. " " .. tostring(id)
end
