--!strict
--[[
	Struck
	What a blade meets when it meets nobody (2026-12-30): a wall, a post, a table, the earth. Asked by the one who strikes, at
	the moment the edge gets there, for their own eyes (Client/Controllers/HitFeelController), and by the server for everybody
	else and for whoever hunts by ear (Server/World/MeleeCombatService). Both ask the same question here, so a friend sees and
	hears the ring of your sword where you do.

	WHAT IT IS MADE OF is told by the material of the part. Modelled things often carry a picture instead (their material is
	plain plastic): then the words in their names and in the names of what they belong to say it.

	Nobody is a wall: whatever belongs to a body (a player, one of the dead, a captive) is passed over, and so is what stands
	there without being seen (the invisible walls that keep players in).

	Location: ReplicatedStorage.Shared.Combat.Struck (shared: the client and the server must agree)
]]

local Workspace = game:GetService("Workspace")

local Struck = {}

-- `kind`: "stone" | "iron" | "wood" | "earth" | "cloth", the rows of configs/HitFeel.Stone.
-- `flat`: it stands still and has a face a scratch can lie on (not the ground, not a door that will swing)
export type Hit = { at: Vector3, normal: Vector3, kind: string, flat: boolean }

local OF: { [string]: string } = {
	Slate = "stone", Concrete = "stone", Brick = "stone", Cobblestone = "stone", Granite = "stone", Marble = "stone",
	Basalt = "stone", Limestone = "stone", Pavement = "stone", Rock = "stone", Sandstone = "stone", CrackedLava = "stone",
	Asphalt = "stone", Pebble = "stone", Plaster = "stone", CeramicTiles = "stone", ClayRoofTiles = "stone",
	RoofShingles = "stone", Salt = "stone", Ice = "stone", Glacier = "stone", Glass = "stone",
	Metal = "iron", CorrodedMetal = "iron", DiamondPlate = "iron", Foil = "iron",
	Wood = "wood", WoodPlanks = "wood", Cardboard = "wood",
	Ground = "earth", Mud = "earth", Sand = "earth", Grass = "earth", LeafyGrass = "earth", Snow = "earth",
	Fabric = "cloth", Leather = "cloth", Carpet = "cloth", Rubber = "cloth",
}

-- what is not there to be struck
local NOTHING: { [string]: boolean } = { Air = true, Water = true, Neon = true, ForceField = true }

-- the words of a name, in the order they are asked: a "StoneTable" is of stone, an "IronDoor" of iron
local WORDS: { { kind: string, words: { string } } } = {
	{ kind = "iron", words = { "iron", "metal", "steel", "chain", "anvil", "bars", "cauldron", "lantern" } },
	{ kind = "stone", words = { "stone", "rock", "wall", "pillar", "column", "arch", "grave", "tomb", "brick", "slab", "coffin", "statue", "well", "skull", "bone" } },
	{ kind = "cloth", words = { "cloth", "sack", "banner", "straw", "hay", "rope", "curtain", "sheet", "leather", "web" } },
	{ kind = "earth", words = { "earth", "dirt", "soil", "mud", "sand", "bank", "mound" } },
	{ kind = "wood", words = { "wood", "plank", "beam", "log", "table", "barrel", "crate", "door", "post", "bench", "chest", "cart", "shelf", "stool", "bed", "trunk", "tree", "fence", "ladder" } },
}

--[[
	What a thing is made of: `material` is the name of its Enum.Material, `names` its own name and those of what it belongs
	to, the nearest first (asked only when the material says nothing). Nil: there is nothing there to be struck. A thing
	nobody can tell is taken for wood: a dull knock is the least wrong of the five.
]]
function Struck.kindOf(material: string, names: { string }): string?
	if NOTHING[material] then
		return nil
	end
	local kind = OF[material]
	if kind then
		return kind
	end
	for _, name in names do
		local low = name:lower()
		for _, row in WORDS do
			for _, word in row.words do
				if low:find(word, 1, true) then
					return row.kind
				end
			end
		end
	end
	return "wood"
end

-- The body that `thing` belongs to, or nil: anybody with a Humanoid is somebody.
local function bodyOf(thing: Instance): Model?
	local model = thing:FindFirstAncestorOfClass("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController") then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

-- The first solid thing from `from` along `way` (a ball of `thick` studs, or a thin ray when that is 0) that is nobody's body
-- and can be seen, and what it is made of. `past` is what the ray does not see at all.
local function first(from: Vector3, way: Vector3, thick: number, past: { Instance }): (RaycastResult?, string?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = past
	params.RespectCanCollide = true
	params.IgnoreWater = true
	-- (a crowd can stand between you and the wall: each of them is passed over whole)
	for _ = 1, 12 do
		local hit = if thick > 0 then Workspace:Spherecast(from, thick, way, params) else Workspace:Raycast(from, way, params)
		if not hit then
			return nil, nil
		end
		local thing = hit.Instance
		if thing:IsA("Terrain") then
			return hit, Struck.kindOf(hit.Material.Name, { "earth" })
		end
		local body = bodyOf(thing)
		if body then
			params:AddToFilter(body)
			continue
		end
		if thing:IsA("BasePart") and thing.Transparency < 0.95 then
			local names = { thing.Name }
			local above = thing.Parent
			while above and above ~= Workspace and #names < 3 do
				table.insert(names, above.Name)
				above = above.Parent
			end
			local kind = Struck.kindOf(hit.Material.Name, names)
			if kind then
				return hit, kind
			end
		end
		params:AddToFilter(thing)
	end
	return nil, nil
end

-- Will a scratch stay where it is put? Not on the ground (it has no face), and not on what is moved by a hand or by its own
-- weight: a door, a lid, a ram (Trial/Fixture gives each of them the attribute `Fixture`).
local function still(thing: Instance): boolean
	if not thing:IsA("BasePart") or thing:IsA("Terrain") or not thing.Anchored then
		return false
	end
	local at: Instance? = thing
	while at and at ~= Workspace do
		if at:GetAttribute("Fixture") ~= nil then
			return false
		end
		at = at.Parent
	end
	return true
end

--[[
	What stands in the way of a blade `thick` studs thick that goes from `from` along `look` (a unit vector) for `reach` studs.
	`own` is the body of the one who strikes. (The ball sets out a little behind `from`: a cast does not see what it begins
	inside of, and somebody with their nose at a wall is as near to it as the ball is wide.)
]]
function Struck.cast(from: Vector3, look: Vector3, reach: number, thick: number, own: Instance?): Hit?
	if look ~= look or look.Magnitude < 0.5 then
		return nil
	end
	local way = look.Unit
	local hit, kind = first(from - way * thick, way * (reach + thick), thick, if own then { own } else {})
	return if hit and kind then { at = hit.Position, normal = hit.Normal, kind = kind, flat = still(hit.Instance) } else nil
end

--[[
	Can whoever stands with their chest at `from` strike `target`? A blade does not go through a wall, nor does the hand of a
	dead one: with its head, its middle or its legs in the open a body can be struck, with all three behind stone it cannot.
	`own` is the body of the one who strikes.
]]
function Struck.clear(from: Vector3, target: Model, own: Instance?): boolean
	local at = target:GetPivot().Position
	local head = target:FindFirstChild("Head")
	local top = if head and head:IsA("BasePart") then head.Position else at + Vector3.new(0, 1.5, 0)
	local past: { Instance } = if own then { own, target } else { target }
	for _, point in { at, top, at - Vector3.new(0, 1.2, 0) } do
		local way = point - from
		if way.Magnitude < 0.1 or first(from, way, 0, table.clone(past)) == nil then
			return true
		end
	end
	return false
end

return Struck
