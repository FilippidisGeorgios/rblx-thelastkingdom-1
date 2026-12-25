--!strict
--[[
	TidyLobby.luau (2026-12-25)

	WHERE  the lobby place, Edit mode, after tools/LoadLobbyKit.
	RUN    from a bundle:  loadstring(bundle.__Tools.TidyLobby.Source)()      (safe to run again)

	The developer keeps a store of spare things beyond the fence and in the empty field (stacked lantern posts, a heap of chairs,
	tables half in the ground, weapon racks in the dark ..). This tool puts them to use, one line for each in MOVES, and takes
	out what is there twice at the very same spot. Nothing is thrown away: what is taken out goes to
	ServerStorage.Assets.LobbySpare, and every moved thing remembers where it stood (attribute TLK_From), so a second run finds
	it again and `undo()` puts everything back.

	It also lightens what cannot be seen: a wagon had 10,080 wood pictures on bolts a finger wide (40,000 in the whole train), a
	house 10,700. Pictures on parts smaller than half a stud go, and parts that small throw no shadow. No part is removed.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")

local lobby = workspace:FindFirstChild("Lobby")
assert(lobby, "TidyLobby: no workspace.Lobby")
local store = (lobby :: any).Decorations :: Instance
local spare = (ServerStorage :: any).Assets.LobbySpare :: Instance

local V = Vector3.new
local E, W, N, S = V(1, 0, 0), V(-1, 0, 0), V(0, 0, -1), V(0, 0, 1)

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { workspace.Terrain }
local function floorAt(x: number, z: number): number
	local hit = workspace:Raycast(V(x, 60, z), V(0, -120, 0), ground)
	return if hit then hit.Position.Y else 2
end

local function box(i: Instance): (CFrame, Vector3)
	if i:IsA("Model") then
		return i:GetBoundingBox()
	end
	return (i :: BasePart).CFrame, (i :: BasePart).Size
end
-- half the height a turned box takes up
local function tall(cf: CFrame, s: Vector3): number
	return (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
end

-- the thing called `name` that stands, or first stood, at `from`
local function find(name: string, from: Vector3, taken: { [Instance]: boolean }): PVInstance?
	-- first what an earlier run has moved, then what still stands there
	for _, known in { true, false } do
		for _, where in { store, spare } do
			for _, c in where:GetChildren() do
				if c.Name == name and not taken[c] and c:IsA("PVInstance") then
					local was = c:GetAttribute("TLK_From")
					local at = if known then was :: Vector3? elseif was then nil else (box(c)).Position
					if at and (at - from).Magnitude < 0.75 then
						return c
					end
				end
			end
		end
	end
	return nil
end

--[[
	name, where it stood, then either nothing (into the spare store) or where to: x, z, the way its front looks, and how far
	above the ground (a thing on top of another). `front` is the thing's own front in its own axes.
]]
local FRONT = {
	["Weapon Racks"] = V(0, 0, -1),
	Chairs = V(1, 0, 0),
	Tables = V(0, 0, -1),
	Shield = V(0, 0, -1),
	Banner = V(0, 0, 1),
	["Wooden Crates"] = V(0, 0, -1),
	["Hay Bales"] = V(0, 0, -1),
	Scroll = V(0, 0, -1),
	Skeleton = V(0, 0, -1),
}
type Move = { any }
local MOVES: { Move } = {
	-- the stacked lantern posts: along the way from the stairs to the well, before the chapel, on the mill road (base, arm)
	{ "Lantern Posts", V(-38.3, 9.2, 143.8), -14.5, -46, W },
	{ "Lantern Posts", V(-38.3, 18.2, 143.8), -16.5, -30, W },
	{ "Lantern Posts", V(-40.1, 9.2, 152.8), -35.5, -30, E },
	{ "Lantern Posts", V(-40.1, 18.2, 152.8), -6.5, -17, W },
	{ "Lantern Posts", V(-40.1, 9.2, 161.8), -22.5, -5, E },
	{ "Lantern Posts", V(-40.1, 18.2, 161.8), -10, 76, E },
	{ "Lantern Posts", V(-40.1, 9.2, 170.8), 16, 76, W },
	{ "Lantern Posts", V(-40.1, 18.2, 170.8), 80, 53, N },
	-- the heap of chairs and the tables half in the ground: before the inn, and the soldiers' mess by the cooking fire
	{ "Tables", V(-94.8, 1.8, 168.3), -31, 61, E },
	{ "Chairs", V(-82.5, 4.4, 94), -27.8, 59.2, W },
	{ "Chairs", V(-84.5, 4.7, 91.8), -27.6, 63, V(-1, 0, -0.15) },
	{ "Chairs", V(-86.5, 6.2, 89.6), -34.2, 59, V(1, 0, 0.1) },
	{ "Chairs", V(-86.8, 4.7, 93.8), -34.4, 63.1, V(1, 0, -0.35) },
	{ "Tables", V(-105.8, 1.8, 162.8), -36, 107, N },
	{ "Chairs", V(-87, 4.4, 98.1), -37.8, 94.6, S },
	{ "Chairs", V(-88.5, 6.4, 87.3), -34, 94.8, V(0.12, 0, 1) },
	{ "Chairs", V(-88.8, 6.1, 91.6), -36.2, 101.3, V(-0.1, 0, -1) },
	{ "Chairs", V(-89.2, 4.4, 100.1), -34.2, 103.8, S },
	{ "Chairs", V(-91, 6.1, 93.6), -38, 103.6, V(0.15, 0, 1) },
	{ "Chairs", V(-91.2, 4.7, 97.8), -36.6, 110.3, V(-0.12, 0, -1) },
	{ "Tables", V(-100.3, 1.8, 168.3), 25.5, 33.5, W },
	{ "Tables", V(-105.8, 1.8, 168.3) },
	{ "Chairs", V(-93, 6.4, 91.4) },
	{ "Chairs", V(-93.2, 6.1, 95.6) },
	{ "Chairs", V(-95.2, 6.4, 93.4) },
	-- the weapon racks and the shields that hung in the air: the practice yard between the board and the smithy
	{ "Weapon Racks", V(-3.6, 5.1, 107.4), -45.5, -8.2, E },
	{ "Weapon Racks", V(-9.6, 5.1, 107.4), -45.5, 1.4, E },
	{ "Hay Bales", V(23.2, 2.9, 102.3), -36.5, -14.6, S },
	{ "Hay Bales", V(23.2, 2.9, 102.3), -33.9, -14.4, V(0.06, 0, 1) },
	{ "Hay Bales", V(23.2, 2.9, 102.3), -35.2, -14.6, V(-0.05, 0, 1), 1.75 },
	{ "Shield", V(18, 5.7, 87.3), -35.3, -12.3, S, 0.35, -14 },
	{ "Shield", V(24, 5.7, 87.3), -39.2, -12.6, V(0.3, 0, 1), 0, -16 },
	{ "Shield", V(21, 4.2, 90.3), -44.2, 6.6, V(1, 0, 0.2), 0, -14 },
	{ "Shield", V(21, 5.7, 87.3), -44.3, -13.4, V(1, 0, -0.1), 0, -14 },
	{ "Shield", V(21, 5.9, 84.3) },
	{ "Shield", V(24, 5.9, 84.3) },
	-- goods for the train, beside the platform
	{ "Hay Bales", V(23.2, 2.9, 102.3), 1.2, -55.6, E },
	{ "Hay Bales", V(23.2, 2.9, 102.3), 1.3, -53, V(1, 0, 0.06) },
	-- crates and barrels: behind the market stalls and by the cooking fire
	{ "Wooden Crates", V(-86.6, 3.7, 114), 36.6, 20.6, E },
	{ "Wooden Crates", V(-90.6, 3.7, 114), 36.9, 20.4, V(1, 0, 0.12), 3.45 },
	{ "Wooden Crates", V(-94.5, 3.7, 114), 6.2, -54.2, V(1, 0, 0.1) },
	{ "Wooden Barrels", V(3.4, 3.8, 100.4), 31.6, 20.8 },
	{ "Wooden Barrels", V(4.9, 3.6, 103.1), -31.4, 88.8 },
	{ "Wooden Barrels", V(6.1, 3.8, 98.9), -27.8, 88.4 },
	{ "Wooden Barrels", V(8.7, 3.8, 97.3), 36.5, 34.4 },
	{ "Banner", V(-1.2, 5.1, 90.6), -7.4, 80.2, N },
	{ "Scroll", V(-125.9, 2.2, 161.8), 24.6, 34, V(-1, 0, 0.3), 3.7 },
	{ "Scroll", V(-125.9, 2.2, 164.8), -37.4, 106.8, V(0.2, 0, -1), 3.7 },
	{ "Scroll", V(-128.9, 2.2, 161.8) },
	{ "Scroll", V(-128.9, 2.2, 164.8) },
	-- one of the dead has got as far as the rails; the rest wait in the store
	{ "Skeleton", V(-78.5, 3.4, 161.5), -20, -103, S, -2 },
	{ "Skeleton", V(-75.5, 3.4, 161.5) },
	{ "Skeleton", V(-78.5, 3.4, 164.5) },
	{ "Corpse", V(-143.7, 4.5, 162.1) },
	{ "Corpse", V(-152.8, 2.9, 159.2) },
	-- five stains lay on one spot
	{ "Blood Pool", V(-41, 2, -36) },
	{ "Blood Pool", V(-41, 2, -36) },
	{ "Blood Pool", V(-41, 2, -36) },
	{ "Blood Pool", V(-41, 2, -36) },
}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z).Unit
end
-- the turn about the upright that takes `a` to `b`
local function turn(a: Vector3, b: Vector3): CFrame
	a, b = flat(a), flat(b)
	return CFrame.Angles(0, math.atan2(a.Z * b.X - a.X * b.Z, a.X * b.X + a.Z * b.Z), 0)
end

local function remember(thing: PVInstance)
	if not thing:GetAttribute("TLK_From") then
		thing:SetAttribute("TLK_From", (box(thing)).Position)
		thing:SetAttribute("TLK_Pivot", thing:GetPivot())
	end
end

local recording = ChangeHistoryService:TryBeginRecording("TidyLobby")
local taken: { [Instance]: boolean } = {}
local moved, stored, missing = 0, 0, {}
for _, m in MOVES do
	local name, from = m[1] :: string, m[2] :: Vector3
	local thing = find(name, from, taken)
	if not thing then
		table.insert(missing, ("%s %.0f,%.0f"):format(name, from.X, from.Z))
		continue
	end
	taken[thing] = true
	remember(thing)
	if not m[3] then
		thing.Parent = spare
		stored += 1
		continue
	end
	local x, z, look, up, lean = m[3] :: number, m[4] :: number, m[5] :: Vector3?, (m[6] or 0) :: number, m[7] :: number?
	thing:PivotTo(thing:GetAttribute("TLK_Pivot") :: CFrame) -- every run starts from how it first stood
	thing.Parent = store
	if name == "Lantern Posts" then
		-- by its foot, the lamp's arm the way asked
		local foot: BasePart? = nil
		for _, b in thing:GetDescendants() do
			if b:IsA("BasePart") and (not foot or b.Position.Y < foot.Position.Y) then
				foot = b
			end
		end
		local lamp = thing:FindFirstChild("Lantern", true) :: Model
		local base = (foot :: BasePart).Position
		local spin = turn(lamp:GetPivot().Position - base, look :: Vector3)
		local cf, s = box(thing)
		local low = cf.Position.Y - tall(cf, s)
		local pin = V(base.X, low, base.Z)
		thing:PivotTo(CFrame.new(x, floorAt(x, z), z) * spin * CFrame.new(-pin) * thing:GetPivot())
	else
		local cf, s = box(thing)
		local own = cf:ToObjectSpace(thing:GetPivot())
		local new: CFrame
		if name == "Wooden Barrels" then
			-- its long side is its own X: stood up
			new = CFrame.fromMatrix(Vector3.zero, V(0, 1, 0), V(1, 0, 0)) * CFrame.Angles(x, 0, 0)
		else
			new = turn(cf:VectorToWorldSpace(FRONT[name] or V(0, 0, -1)), look :: Vector3) * cf.Rotation
		end
		if lean then
			-- leaned back against something: turned about its own right
			new = CFrame.fromAxisAngle(new.RightVector, math.rad(-lean)) * new
		end
		new = CFrame.new(x, floorAt(x, z) + up + tall(new, s), z) * new
		thing:PivotTo(new * own)
	end
	moved += 1
end

-- pictures and shadows on what is too small to be seen
local stripped, dimmed, seen = 0, 0, 0
for _, folder in { (lobby :: any).Buildings, (lobby :: any).TrainStation, store, (lobby :: any).Leaderboards, (lobby :: any).NPCs } do
	for _, d in folder:GetDescendants() do
		seen += 1
		if seen % 4000 == 0 then
			task.wait()
		end
		if d:IsA("Decal") then -- a Texture is one too
			local p = d.Parent
			if p and p:IsA("BasePart") and math.max(p.Size.X, p.Size.Y, p.Size.Z) < 0.5 then
				d:Destroy()
				stripped += 1
			end
		elseif d:IsA("BasePart") and d.CastShadow and math.max(d.Size.X, d.Size.Y, d.Size.Z) < 0.8 then
			d.CastShadow = false
			dimmed += 1
		end
	end
end

-- Upstairs in House 1 stood two leather sofas and a cast iron kitchen range: five hundred years too young. They go to the spare
-- store too; tools/DressLobby sets a table with benches and a shelf where they were.
for _, c in ((lobby :: any).Buildings["House 1"] :: Instance):GetChildren() do
	local range = false
	if c:IsA("Model") then
		range = ((c:GetBoundingBox()).Position - V(-45.1, 13.4, 85.7)).Magnitude < 0.75
	end
	if (c.Name == "Couch" or range) and c:IsA("PVInstance") then
		remember(c)
		c:SetAttribute("TLK_House", true)
		c.Parent = spare
		stored += 1
	end
end

-- The developer's bales have the colour of straw, but the material under it (Grass) is green: they get our own hay.
for _, bale in store:GetChildren() do
	if bale.Name == "Hay Bales" then
		for _, p in bale:GetDescendants() do
			if p:IsA("BasePart") and p.Material == Enum.Material.Grass then
				p.MaterialVariant = "TLK_Hay"
			end
		end
	end
end

-- The engine's own smoke left its stack as a row of round pale balls (it turned no puff and never spread): now it leans with
-- the wind, spreads and thins out. TrainService lights it, and thickens it when a party leaves.
local engine = (lobby :: any).TrainStation:FindFirstChild("Main Train")
local smoke = engine and engine:FindFirstChild("Smoke", true)
if smoke and smoke:IsA("ParticleEmitter") then
	local K, C = NumberSequenceKeypoint.new, Color3.fromRGB
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-24, 24)
	smoke.Speed = NumberRange.new(6, 9)
	smoke.SpreadAngle = Vector2.new(9, 9)
	smoke.Lifetime = NumberRange.new(3.5, 5.5)
	smoke.Drag = 0.6
	smoke.Acceleration = V(1.6, 1.5, 0.5)
	smoke.LightInfluence = 0.25
	smoke.Size = NumberSequence.new({ K(0, 1.5, 0.3), K(0.35, 3.6, 0.8), K(1, 8, 1.5) })
	smoke.Transparency = NumberSequence.new({ K(0, 0.25), K(0.35, 0.55), K(1, 1) })
	smoke.Color = ColorSequence.new(C(62, 60, 60), C(118, 118, 120))
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local said = ("TidyLobby: %d moved, %d in the spare store, %d pictures off tiny parts, %d shadows. Not found: %s"):format(
	moved, stored, stripped, dimmed, if #missing == 0 then "none" else table.concat(missing, "; "))
print(said)

-- puts everything back where it first stood
return {
	said = said,
	undo = function()
		for _, where in { store, spare } do
			for _, c in where:GetChildren() do
				local was = c:GetAttribute("TLK_Pivot")
				if was and c:IsA("PVInstance") then
					c:PivotTo(was :: CFrame)
					c.Parent = if c:GetAttribute("TLK_House") then (lobby :: any).Buildings["House 1"] else store
				end
			end
		end
	end,
}
