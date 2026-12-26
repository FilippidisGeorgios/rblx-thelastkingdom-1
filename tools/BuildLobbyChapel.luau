--!strict
--[[
	BuildLobbyChapel.luau (2026-12-25)

	WHERE  the lobby place, Edit mode, after tools/LoadLobbyKit and tools/TidyLobby.
	RUN    from a bundle:  loadstring(bundle.__Tools.BuildLobbyChapel.Source)()      (safe to run again)

	A real stone chapel at the south end of the camp, its door toward the place where players arrive, in the field where the
	loose things lay. The five tables of docs/systems/Spoils.md 6.2, which stood in the open in front of the stable, are inside:

	            altar (Altar)
	  shrine (Reliquary)   lectern (Journal)
	  chest  (Stash)       scales  (Tithe)
	              door

	Their names are the ones configs/Interactions.luau points at, so nothing in the game changes: the circle on the ground is
	drawn under each of them when the game starts. The middle way from the door to the altar passes between the circles.

	A small graveyard lies on the east side; flagstones lead from the well to the door.
	Replaces tools/BuildChapel (the same five tables, out of plain blocks).

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")

local lobby = (workspace :: any).Lobby
local kit = (ServerStorage :: any).Assets.LobbyKit
local props = (ServerStorage :: any).Assets.LobbyProps

local V = Vector3.new
local AT = CFrame.new
local rad = math.rad
local function yaw(d: number): CFrame
	return CFrame.Angles(0, rad(d), 0)
end
local rng = Random.new(1225)

-- the middle of the floor plan on the ground; the door is on the -Z side
local O = CFrame.new(3, 2, 98)
local FLOOR = 0.6 -- the floor above the ground
local DAIS1, DAIS2 = 1.0, 1.4 -- the two steps to the altar, from z 5.4 and 6.8 to the back

-- (2026-12-26) the lobby is changed by hand now: this makes its folder afresh and would put back what the developer took out
if lobby:GetAttribute("ByHand") then
	error("BuildLobbyChapel: the lobby is the developer's own (attribute ByHand on workspace.Lobby). What was taken out is in ServerStorage.Assets.LobbyCopy; ask before clearing the attribute")
end
local recording = ChangeHistoryService:TryBeginRecording("BuildLobbyChapel")
local old = lobby:FindFirstChild("Chapel")
if old then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "Chapel"

local function group(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or root
	return m
end
-- one thing of the kit, at a place in the chapel's own measure
local function put(name: string, at: CFrame, parent: Instance, solid: boolean?): Model
	local src = kit:FindFirstChild(name) or props:FindFirstChild(name)
	assert(src, "BuildLobbyChapel: no " .. name .. " in the kit")
	local m = (src :: Model):Clone()
	if solid == false then
		for _, d in m:GetChildren() do
			if d.Name == "Solid" then
				d:Destroy()
			end
		end
	end
	if props:FindFirstChild(name) then
		-- the borrowed props are held by their middle: stood on their feet
		local cf, size = m:GetBoundingBox()
		m:PivotTo(O * at * AT(0, size.Y / 2, 0) * cf:ToObjectSpace(m:GetPivot()))
	else
		m:PivotTo(O * at)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true -- a borrowed shelf came loose: nothing here may fall or be pushed
		end
	end
	m.Parent = parent
	return m
end
local function solid(name: string, size: Vector3, at: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size, p.CFrame = size, O * at
	p.Anchored, p.Transparency, p.CastShadow = true, 1, false
	p.CanTouch = false
	p.Material = Enum.Material.Slate -- what a step on it sounds like
	p.Parent = parent
	return p
end
local function light(at: Vector3, parent: Instance, range: number, brightness: number, color: Color3?)
	local p = Instance.new("Part")
	p.Name = "Glow"
	p.Size = V(0.2, 0.2, 0.2)
	p.CFrame = O * AT(at)
	p.Anchored, p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, 1, false, false, false, false
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows = range, brightness, color or Color3.fromRGB(255, 188, 116), false
	l.Parent = p
	p.Parent = parent
	return p
end
-- a candle with its flame; `h` is where the wick ends above its foot
local WICK = { ["Candle 1"] = 1.02, ["Candle 2"] = 0.55, ["Candle 3"] = 1.6, Candlestick = 1.6 }
local function candle(name: string, at: CFrame, parent: Instance)
	put(name, at, parent)
	put("Flame", at * AT(0, WICK[name], 0), parent)
end

--==========================================================================
-- the house
--==========================================================================
local house = group("House")
local shell = put("Chapel Shell", AT(), house)
for _, d in shell:GetChildren() do
	if d:IsA("MeshPart") then
		d.CastShadow = d.Name ~= "Chapel_Glass" and d.Name ~= "Chapel_Lead" and d.Name ~= "Chapel_DoorIron" and d.Name ~= "Chapel_Floor"
		d.CollisionFidelity = Enum.CollisionFidelity.Box
	end
end
do -- what a player walks on and bumps into: plain unseen boxes, so that no foot catches on a stone's edge
	local w, l, t = 15, 14, 1.4
	local c = group("Walls", house)
	solid("Floor", V(2 * w, FLOOR, 2 * l), AT(0, FLOOR / 2, 0), c)
	solid("Step", V(11, 0.3, 2.2), AT(0, 0.15, -l - 1.1), c)
	solid("Dais", V(2 * (w - t), DAIS1, l - t - 5.4), AT(0, DAIS1 / 2, (l - t + 5.4) / 2), c)
	solid("Dais", V(2 * (w - t), DAIS2, l - t - 6.8), AT(0, DAIS2 / 2, (l - t + 6.8) / 2), c)
	for _, s in { -1, 1 } do
		solid("Wall", V(t, 12, 2 * l), AT(s * (w - t / 2), 6, 0), c)
		solid("Front", V(w - 4.6, 12, t), AT(s * (w + 4.6) / 2, 6, -l + t / 2), c)
	end
	solid("Back", V(2 * w, 12, t), AT(0, 6, l - t / 2), c)
end
-- the ring of candles over the middle way, hung from the second beam
do
	local corona = group("Chapel Corona", house)
	local hook = V(0, 10.1, -2.9)
	put("Corona", AT(hook), corona)
	for k, h in { -3.41, -3.37, -3.36, -3.31, -3.37, -3.31, -3.6, -3.46, -3.31, -3.4 } do
		local a = (k - 0.5) / 10 * 2 * math.pi
		put("Flame", AT(hook + V(math.cos(a) * 2.3, h - 0.03, math.sin(a) * 2.3)) * yaw(rng:NextNumber(0, 180)), corona)
	end
	light(hook + V(0, -3.4, 0), corona, 22, 1)
end
-- torches at the door, outside, and two within
for _, s in { -1, 1 } do
	put("Torch Wall", AT(s * 7.6, 5.4, -14.05) , house)
	put("Torch Wall", AT(s * 13.55, 6.4, 2.9) * yaw(s * 90), house)
end
-- kneelers on both sides of the middle way
for _, z in { -1.4, 1.6 } do
	for _, s in { -1, 1 } do
		put("Kneeler", AT(s * 5.4, FLOOR, z) * yaw(rng:NextNumber(-3, 3)), house)
	end
end
-- warm windows, seen from the camp
for _, s in { -1, 1 } do
	light(V(s * 16.2, 6, 0), house, 12, 0.7, Color3.fromRGB(255, 170, 92))
end
-- the bell in the turret
do
	local bell = group("Chapel Bell", house)
	put("Bell", AT(0, 24.85 + 3.0, -9.2), bell)
end

--==========================================================================
-- the five tables
--==========================================================================
do
	local m = group("Altar")
	put("Altar", AT(0, DAIS2, 10.2), m)
	local top = DAIS2 + 3.56
	for _, s in { -1, 1 } do
		candle("Candlestick", AT(s * 2.5, top, 10.3), m)
		candle("Candle 1", AT(s * 1.7, top, 10.7), m)
	end
	put("Volume", AT(0, top, 9.5) * yaw(6), m)
	light(V(0, top + 2.4, 8.6), m, 16, 0.9)
	-- the star of the kingdom, standing on the altar before the middle window
	local star = put("Star", AT(), m)
	star:ScaleTo(0.68)
	star:PivotTo(O * AT(0, top + 2.9 * 0.68, 11.15))
end
do
	local m = group("Stash")
	put("Chest", AT(-11.6, FLOOR, -6.2) * yaw(-90), m)
	put("Box", AT(-12.1, FLOOR, -9.8) * yaw(-84), m)
	put("Box", AT(-12.0, FLOOR + 2.06, -9.7) * yaw(-97), m)
	put("Sack", AT(-12.2, FLOOR, -2.6) * yaw(20), m)
	put("Sack", AT(-9.7, FLOOR, -10.6) * yaw(150), m)
	put("Jar 1", AT(-12.0, FLOOR + 4.12, -9.4), m)
	put("Blanket", AT(-9.3, FLOOR, -1.9) * yaw(80), m)
	candle("Candle 2", AT(-12.1, FLOOR + 4.12, -10.3), m)
	light(V(-10.6, 6.2, -8.4), m, 11, 0.7)
end
do
	local m = group("Tithe")
	put("Trestle Table", AT(11.6, FLOOR, -6.2) * yaw(90), m)
	local top = FLOOR + 3.3
	put("Scales", AT(11.4, top, -6.2) * yaw(90), m)
	put("Bowl", AT(11.2, top, -4.5), m)
	put("Plate", AT(11.4, top, -7.9), m)
	candle("Candle 1", AT(12.0, top, -8.3), m)
	candle("Candle 2", AT(11.9, top, -5.2), m)
	put("Alms Box", AT(12.4, FLOOR, -10.2) * yaw(90), m)
	light(V(10.2, 5.6, -7), m, 11, 0.7)
end
do
	local m = group("Reliquary")
	put("Shrine", AT(-11.6, FLOOR, 4.0) * yaw(-90), m)
	candle("Candlestick", AT(-12.2, FLOOR, 1.6), m)
	candle("Candle 1", AT(-11.4, FLOOR, 1.2), m)
	-- what is kept in it still glows
	local ember = put("Flame", AT(-11.6, FLOOR + 3.05, 4.0), m)
	for _, d in ember:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = Color3.fromRGB(255, 134, 58)
		end
	end
	light(V(-10.4, 5.4, 4.0), m, 11, 0.8, Color3.fromRGB(255, 160, 84))
end
do
	local m = group("Journal")
	put("Lectern", AT(11.6, FLOOR, 3.6) * yaw(90), m)
	local shelf = put("Shelf", AT(12.7, FLOOR, 0.2) * yaw(90), m)
	for i = 0, 3 do
		put("Volume", AT(12.4 + rng:NextNumber(-0.1, 0.1), FLOOR + 4.15 + i * 0.27 * (if i < 3 then 1 else 0), 0.2 + (if i == 3 then 1.2 else 0)) * yaw(rng:NextNumber(-20, 20)), m)
	end
	candle("Candle 1", AT(12.5, FLOOR + 4.15, -0.9), m)
	light(V(10.6, 6.4, 2.2), m, 11, 0.8)
	local _ = shelf
end

--==========================================================================
-- outside: the graves, the flagstones
--==========================================================================
do
	local yard = group("Graveyard")
	local where = { -- x, z, turn, headstone or cross, a fresh mound
		{ 21.4, -8.6, 4, "Headstone 1" }, { 26.0, -8.2, -6, "Grave Cross 1", true }, { 30.6, -9.0, 3, "Headstone 2" },
		{ 21.0, -0.4, -4, "Headstone 3" }, { 25.8, -1.0, 8, "Headstone 4" }, { 30.2, 0.0, -9, "Grave Cross 2", true },
		{ 21.6, 7.6, 2, "Grave Cross 3" }, { 26.4, 7.2, -3, "Headstone 5", true },
	}
	for i, g in where do
		local x, z, t = g[1] :: number, g[2] :: number, g[3] :: number
		put(g[4] :: string, AT(x, 0, z) * yaw(t) * CFrame.Angles(rad(rng:NextNumber(-5, 5)), 0, rad(rng:NextNumber(-5, 5))), yard)
		local mound = put("Grave " .. (i % 3 + 1), AT(x, if g[5] then -0.55 else -1.05, z - 3.9) * yaw(t), yard)
		if not g[5] then
			for _, d in mound:GetDescendants() do
				if d:IsA("BasePart") then
					d.Color = Color3.fromRGB(70, 61, 50)
				end
			end
		end
	end
	put("Spade", AT(28.6, -0.4, 5.0) * CFrame.Angles(rad(7), rad(40), rad(-9)), yard)
	candle("Candle 1", AT(25.6, 0, -9.3), yard)
	light(V(25.6, 2.2, -9.6), yard, 9, 0.6)
end
do
	-- flat stones from the well's side to the door, no two alike, trodden into the earth
	local way = group("Flagstones")
	local points = { V(-2.5, 0, -39), V(-2.2, 0, -33), V(-1.4, 0, -27), V(-0.4, 0, -21), V(0, 0, -16.4) }
	local function on(t: number): Vector3
		local k = math.clamp(t, 0, 0.9999) * (#points - 1)
		local i = math.floor(k) + 1
		return points[i]:Lerp(points[i + 1], k % 1)
	end
	for i = 0, 13 do
		local mid = on(i / 13)
		for _, s in if i % 3 == 1 then { 0 } else { -1, 1 } do
			local p = Instance.new("Part")
			p.Name = "Flagstone"
			p.Size = V(rng:NextNumber(1.9, 2.9), 0.4, rng:NextNumber(1.4, 1.9))
			p.CFrame = O * AT(mid + V(s * rng:NextNumber(1.2, 1.6), -0.13 + rng:NextNumber(-0.03, 0.03), rng:NextNumber(-0.25, 0.25))) * yaw(rng:NextNumber(-14, 14))
			p.Material, p.Color = Enum.Material.Slate, Color3.fromRGB(70, 66, 61):Lerp(Color3.fromRGB(88, 83, 76), rng:NextNumber())
			p.Anchored, p.CastShadow, p.CanTouch = true, false, false
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			p.Parent = way
		end
	end
end

root.Parent = lobby
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local n = 0
for _ in root:GetDescendants() do
	n += 1
end
print("BuildLobbyChapel: " .. n .. " instances")
return n
