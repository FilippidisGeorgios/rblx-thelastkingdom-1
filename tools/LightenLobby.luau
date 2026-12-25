--!nocheck
--[[
	LightenLobby (studio tool, run in Edit on the Kingdom Hub; not part of the game)

	The bought models of the lobby (the four wagons, House 1, the towers) carry four Texture instances on every face of
	every part: 35,000 of them, two thirds of everything the place holds, each one sent to each player at joining and each
	one drawn. Most of them nobody can see:

	  BLACK ON BLACK   a black stain laid on a black iron part (wheels, frame, brakes)
	  SLIVERS          a stain on a face narrower than a finger (the edge of a plank, the end of a rod)

	Those two are taken off, except on the wagons' planks, whose thin edges are seen from the seat. The stains also made the
	wagons' iron darker than its own colour, so the iron that loses them is given that darkness itself (plain Metal, or the
	same colour turned down): photographed from the same places before and after, the train looks the same. No part is moved
	or removed.

	SHADOWS nobody can tell apart: House 1's window flowers and its roof straw (a fifth of every triangle drawn into the
	lobby's shadows; the box and the roof under them still throw theirs) and the small pieces people wear on top of a body
	that throws the same shadow already (a star, a buckle, hair under a hood). The same flowers and straw are drawn simpler
	when they are far away.

	Safe to run again: it finds nothing the second time. Run it after PlacePeople. Returns what it did.
]]

local lobby = workspace:WaitForChild("Lobby")
local ALONG = {
	[Enum.NormalId.Top] = { "X", "Z" },
	[Enum.NormalId.Bottom] = { "X", "Z" },
	[Enum.NormalId.Left] = { "Z", "Y" },
	[Enum.NormalId.Right] = { "Z", "Y" },
	[Enum.NormalId.Front] = { "X", "Y" },
	[Enum.NormalId.Back] = { "X", "Y" },
}
-- how narrow a face has to be: the wagons are seen from their floor and platform, the houses from as near as a hand
local TRAIN, HOUSE = 0.35, 0.22

-- House 1's small growing things, by mesh: the leaves and flowers of its window boxes, the straw of its roof
local GREENERY = { ["2702173630"] = true, ["561750198"] = true, ["760766662"] = true }
-- what lies flat on a body, or under its hood
local WORN = {
	Hair = true,
	BodyStar = true,
	BodyBuckle = true,
	BodyTabardFront = true,
	BodyTabardBack = true,
	BodyTail = true,
	BodyTailBack = true,
	Worn_Specs = true,
	brass = true,
	paint = true,
}

local IRON = { [Enum.Material.CorrodedMetal] = true, [Enum.Material.Metal] = true }

local function dark(c)
	return c.R < 0.1 and c.G < 0.1 and c.B < 0.1
end

return function()
	local station = lobby:FindFirstChild("TrainStation")
	local all = lobby:GetDescendants()
	local black, sliver, kept = 0, 0, 0
	local lost = {} -- the train's iron that gave up stains -> true where it was black already
	for i, d in all do
		if i % 4000 == 0 then
			task.wait()
		end
		if d:IsA("Texture") and d.Parent and d.Parent:IsA("BasePart") then
			local part = d.Parent
			local along = ALONG[d.Face]
			local narrow = math.min(part.Size[along[1]], part.Size[along[2]])
			local train = station ~= nil and d:IsDescendantOf(station)
			local limit = if train then TRAIN else HOUSE
			if dark(d.Color3) and dark(part.Color) then
				black += 1
				if train then
					lost[part] = true
				end
				d:Destroy()
			elseif narrow < limit and not (train and part.Material == Enum.Material.Wood) then
				sliver += 1
				if train and lost[part] == nil then
					lost[part] = false
				end
				d:Destroy()
			else
				kept += 1
			end
		end
	end
	for part, wasBlack in lost do
		if IRON[part.Material] then
			if wasBlack then
				part.Material = Enum.Material.Metal
			else
				local c = part.Color
				part.Color = Color3.new(c.R * 0.33, c.G * 0.33, c.B * 0.33)
			end
		end
	end
	local shadows = 0
	local house = lobby.Buildings:FindFirstChild("House 1")
	for _, d in if house then house:GetDescendants() else {} do
		if d:IsA("MeshPart") and GREENERY[string.match(d.MeshId, "%d+") or ""] and d.CastShadow then
			d.CastShadow = false
			d.RenderFidelity = Enum.RenderFidelity.Automatic
			shadows += 1
		end
	end
	local people = lobby:FindFirstChild("People")
	for _, d in if people then people:GetDescendants() else {} do
		if d:IsA("MeshPart") and WORN[d.Name] and d.CastShadow then
			d.CastShadow = false
			shadows += 1
		end
	end
	return ("LightenLobby: %d black on black, %d slivers taken off, %d pictures kept, %d shadows let go"):format(
		black,
		sliver,
		kept,
		shadows
	)
end
