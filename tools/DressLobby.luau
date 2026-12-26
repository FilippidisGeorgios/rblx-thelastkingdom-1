--!strict
--[[
	DressLobby.luau (2026-12-25)

	WHERE  the lobby place, Edit mode, after tools/LoadLobbyKit, tools/TidyLobby and tools/BuildLobbyChapel.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressLobby.Source)()      (safe to run again: it makes its folder afresh)

	Everything new that stands in the camp, in one folder: workspace.Lobby.Dressing. The developer's own things, the ground and
	its paint are not touched. Each neighbourhood has its own folder, so a part of it can be moved or taken out by hand:

	  Train     the wagons' numbers, seats and straw in them, fires at the stairs, benches and goods on the platform
	  Square    the well, the guide post, the trough
	  Market    two stalls and what lies on them, crates, a barrow
	  Smithy    the hanging anvil, the quenching trough, coal and wood; the straw men of the practice yard
	  Inn       the hanging mug, what stands on the tables
	  Mess      the soldiers' cooking fire with its pot, log seats, tents
	  Stable    a saddle on its rack, a hitching rail, hay, a trough
	  Houses    inside the two houses: light to see the chests and the weapon rack by, a table with benches, a shelf
	  Far       the dead castle and its hills on the skyline, where the rails lead

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")

local lobby = (workspace :: any).Lobby
local assets = (ServerStorage :: any).Assets
local kit, props = assets.LobbyKit, assets.LobbyProps

local V = Vector3.new
local AT = CFrame.new
local rad = math.rad
local rng = Random.new(1912)
local function yaw(d: number): CFrame
	return CFrame.Angles(0, rad(d), 0)
end

-- (2026-12-26) the lobby is changed by hand now: this makes its folder afresh and would put back what the developer took out
if lobby:GetAttribute("ByHand") then
	error("DressLobby: the lobby is the developer's own (attribute ByHand on workspace.Lobby). What was taken out is in ServerStorage.Assets.LobbyCopy; ask before clearing the attribute")
end
local recording = ChangeHistoryService:TryBeginRecording("DressLobby")
local old = lobby:FindFirstChild("Dressing")
if old then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "Dressing"
root.Parent = lobby
local function area(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end

local earth = RaycastParams.new()
earth.FilterType = Enum.RaycastFilterType.Include
earth.FilterDescendantsInstances = { workspace.Terrain }
local function floorAt(x: number, z: number): number
	local hit = workspace:Raycast(V(x, 60, z), V(0, -120, 0), earth)
	return if hit then hit.Position.Y else 2
end

type Opt = { ghost: boolean?, scale: number?, tint: Color3?, name: string? }
-- a thing of the kit (or a borrowed one) with its foot at `at`
local function put(name: string, at: CFrame, parent: Instance, opt: Opt?): Model
	local o: Opt = opt or {}
	local own = kit:FindFirstChild(name)
	local src = own or props:FindFirstChild((name:gsub("^prop ", "")))
	assert(src, "DressLobby: no " .. name .. " in the kit")
	local m = (src :: Model):Clone()
	m.Name = o.name or (name:gsub("^prop ", ""))
	if o.scale then
		m:ScaleTo(o.scale)
	end
	if not own then
		local cf, size = m:GetBoundingBox()
		m:PivotTo(at * AT(0, size.Y / 2, 0) * cf:ToObjectSpace(m:GetPivot()))
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanTouch = false
				d.CanCollide, d.CanQuery = false, false
			end
		end
		if not o.ghost and size.Y > 1.2 then
			local p = Instance.new("Part")
			p.Name = "Solid"
			p.Size, p.CFrame = size * V(0.86, 0.96, 0.86), at * AT(0, size.Y * 0.48, 0)
			p.Transparency, p.Anchored, p.CastShadow, p.CanTouch = 1, true, false, false
			p.Parent = m
		end
	else
		m:PivotTo(at)
	end
	for _, d in m:GetDescendants() do
		if o.ghost and d.Name == "Solid" then
			d:Destroy()
		elseif o.tint and d:IsA("MeshPart") then
			d.Color = o.tint
		end
	end
	m.Parent = parent
	return m
end
-- the same on the ground
local function stand(name: string, x: number, z: number, turn: number, parent: Instance, opt: Opt?): Model
	return put(name, AT(x, floorAt(x, z), z) * yaw(turn), parent, opt)
end
local function glow(at: Vector3, parent: Instance, range: number, brightness: number, color: Color3?): Part
	local p = Instance.new("Part")
	p.Name = "Glow"
	p.Size = V(0.2, 0.2, 0.2)
	p.CFrame = AT(at)
	p.Anchored, p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, 1, false, false, false, false
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows = range, brightness, color or Color3.fromRGB(255, 188, 116), false
	l.Parent = p
	p.Parent = parent
	return p
end
local WICK = { ["Candle 1"] = 1.02, ["Candle 2"] = 0.55, Candlestick = 1.6, ["Table Candle"] = 1.2 }
local function candle(name: string, at: CFrame, parent: Instance)
	put(name, at, parent)
	put("Flame", at * AT(0, WICK[name], 0), parent)
end
-- painted words on a board, seen from the side `at` looks to
local function words(text: string, at: CFrame, size: Vector2, parent: Instance)
	local p = Instance.new("Part")
	p.Name = "Words"
	p.Size, p.CFrame = V(size.X, size.Y, 0.05), at
	p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = 1, true, false, false, false, false
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60, 1
	g.MaxDistance = 90
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	t.Text, t.Font, t.TextScaled = text, Enum.Font.Fondamento, true
	t.TextColor3 = Color3.fromRGB(214, 198, 158)
	t.Parent = g
	g.Parent = p
	p.Parent = parent
end
-- a trade sign on whatever is found going from `from` along `dir`: its arm comes straight back
local seeing = RaycastParams.new()
seeing.FilterType = Enum.RaycastFilterType.Exclude
seeing.FilterDescendantsInstances = { lobby.Interactables, lobby.Decorations, root }
local function hang(name: string, from: Vector3, dir: Vector3, parent: Instance): boolean
	local hit = workspace:Raycast(from, dir * 40, seeing)
	if not hit then
		warn("DressLobby: nothing to hang " .. name .. " on")
		return false
	end
	put(name, CFrame.lookAt(hit.Position + dir * 0.05, hit.Position - dir), parent)
	return true
end

--==========================================================================
-- the train
--==========================================================================
do
	local a = area("Train")
	-- fires at the foot of the stairs
	for i, p in { V(-50, 0, -58), V(-1.6, 0, -59.6) } do
		stand("Torch Basket", p.X, p.Z, i * 40, a, { scale = 1.15 })
	end
	local DECK = 6.6
	for _, f in lobby.TrainStation:GetChildren() do
		if f.Name == "Wagon" then
			local cf = f:GetBoundingBox()
			local x = cf.X
			-- its number on a post by the way in
			local which = if x > -2 then 1 elseif x > -25 then 2 elseif x > -47 then 3 else 4
			local post = put("Stake", AT(x - 9.6, DECK - 0.3, -80.05), a, { ghost = true })
			local _, size = post:GetBoundingBox()
			for _, d in post:GetDescendants() do
				if d:IsA("MeshPart") then
					local s = d.Size
					local up = if math.abs(d.CFrame.RightVector.Y) > 0.7 then V(1, 0, 0) elseif math.abs(d.CFrame.UpVector.Y) > 0.7 then V(0, 1, 0) else V(0, 0, 1)
					local long = 5.4 / size.Y
					d.Size = s * (V(0.34 / math.min(size.X, size.Z), 0.34 / math.min(size.X, size.Z), 0.34 / math.min(size.X, size.Z)) * (Vector3.one - up) + up * long)
					d.CFrame = AT(x - 9.6, DECK - 0.3 + 2.7, -80.05) * d.CFrame.Rotation
				end
			end
			put("Plate " .. which, AT(x - 9.6, DECK + 4.2, -79.82) * yaw(180), a, { ghost = true, scale = 1.25 })
			-- seats along the far side, straw on the boards, a lantern at the end
			for _, s in { -1, 1 } do
				put("Bench", AT(x + s * 4.1, 6.3, -87.7), a, { ghost = true })
			end
			put("Straw " .. (which % 3 + 1), AT(x - 1 + rng:NextNumber(-2, 2), 6.47, -84.6) * yaw(rng:NextNumber(0, 360)), a)
			put("Straw " .. ((which + 1) % 3 + 1), AT(x + 5 * rng:NextNumber(-1, 1), 6.47, -84) * yaw(rng:NextNumber(0, 360)), a)
			if which % 2 == 1 then
				put("Truss", AT(x + 7.4, 6.4, -84.6) * yaw(84), a, { ghost = true, scale = 0.85 })
			else
				put("Sack", AT(x + 7.8, 6.4, -86.6) * yaw(30), a, { ghost = true })
				put("Sack", AT(x + 7.7, 6.4, -84.4) * yaw(200), a, { ghost = true, scale = 0.9 })
			end
			put("Blanket", AT(x - 4.3, 8.1, -87.7) * yaw(4), a, { ghost = true, scale = 0.7 })
			put("prop Lantern", AT(x + 1.1, 8.12, -87.7) * yaw(20), a, { ghost = true, scale = 0.8 })
			glow(V(x + 1.1, 9.2, -87.2), a:FindFirstChild("Lantern") :: Instance, 14, 0.9)
		end
	end
	-- the platform: where people wait, and what waits to be loaded
	put("Bench", AT(-61, DECK, -65), a)
	put("Bench", AT(4.4, DECK, -65), a)
	put("Chest", AT(12.2, DECK, -75.6) * yaw(98), a)
	put("Box", AT(12, DECK, -72) * yaw(80), a)
	put("Box", AT(11.8, DECK + 2.05, -72.1) * yaw(96), a)
	put("Cask", AT(9.4, DECK, -65.6), a)
	put("Barrow", AT(-62.6, DECK, -72.6) * yaw(12), a)
	put("Sack", AT(-59, DECK, -75.4) * yaw(60), a)
	put("Rope Coil", AT(-55.4, DECK, -65.2) * yaw(15), a)
	stand("Rope Coil", 4.6, -57.4, 40, a)
	stand("Cask", 9.6, -56.6, 0, a)
end

--==========================================================================
-- the square: well, guide post
--==========================================================================
do
	local a = area("Square")
	stand("Well", 8.5, 12.5, 24, a)
	stand("Bucket", 4.4, 9.4, 0, a)
	stand("prop Trough", 14.4, 12, 95, a, { scale = 1.25 })
	stand("Log Seat 1", 14.6, 18.4, 32, a, { scale = 0.9 })
	-- where the ways part, in sight of whoever arrives
	local at = AT(3.4, floorAt(3.4, 21.4), 21.4)
	put("Guide Post", at, a, { tint = Color3.fromRGB(158, 140, 120) })
	-- each arm is nailed to one side of the post, 0.3 off its middle and 0.18 thick
	for _, side in { { 1.95, 7.2, -0.3, "MARKET" }, { -1.95, 6.2, 0.3, "SMITHY" } } :: { { any } } do
		words(side[4], at * AT(side[1], side[2], side[3] + 0.12) * yaw(180), Vector2.new(2.5, 0.62), a)
		words(side[4], at * AT(side[1], side[2], side[3] - 0.12), Vector2.new(2.5, 0.62), a)
	end
	words("TRAIN", at * AT(-0.18, 5.2, -1.95) * yaw(-90), Vector2.new(2.5, 0.62), a)
	words("TRAIN", at * AT(-0.42, 5.2, -1.95) * yaw(90), Vector2.new(2.5, 0.62), a)
end

--==========================================================================
-- the market: two stalls looking to the square
--==========================================================================
do
	local a = area("Market")
	local TOP = 3.34
	local function stall(x: number, z: number, turn: number, cloth: Color3?): CFrame
		local at = AT(x, floorAt(x, z), z) * yaw(turn)
		local m = put("Stall", at, a)
		if cloth then
			local awning = m:FindFirstChild("Stall_Canvas") :: MeshPart
			awning.Color = cloth
		end
		return at
	end
	-- food
	local f = stall(34, 12.5, 92, nil)
	for i, x in { -3.7, -2.6, -3.1 } do
		put("Loaf", f * AT(x, TOP + (if i == 3 then 0.44 else 0), -1.5 + i * 0.1) * yaw(i * 50), a)
	end
	put("prop BreadBasket", f * AT(-1.0, TOP, -1.3) * yaw(20), a, { ghost = true, scale = 0.85 })
	put("Jar 1", f * AT(0.5, TOP, -1.7), a)
	put("Jar 1", f * AT(1.2, TOP, -1.2) * yaw(70), a, { scale = 0.85 })
	put("Jar 2", f * AT(1.0, TOP, -2.0) * yaw(40), a)
	put("Jug", f * AT(2.2, TOP, -1.3) * yaw(-60), a)
	put("Goblet", f * AT(2.9, TOP, -1.8), a)
	put("Goblet", f * AT(3.2, TOP, -1.3), a)
	for _, x in { -2.2, 0.1, 2.3 } do
		put("Ham", f * AT(x, 6.0, 1.7) * yaw(x * 40), a, { scale = 0.85 })
	end
	put("prop Sacks", f * AT(6.4, 0, -0.4) * yaw(10), a, { scale = 0.85 })
	put("Cask", f * AT(-6.4, 0, 0.2), a)
	put("prop Lantern", f * AT(3.9, TOP, -0.6), a, { ghost = true, scale = 0.7 })
	glow((f * AT(1.5, TOP + 1.8, -1)).Position, a, 13, 0.8)
	-- cloth, books, things for the road
	local g = stall(34, 28, 88, Color3.fromRGB(128, 108, 96))
	put("Blanket", g * AT(-3.1, TOP, -1.2) * yaw(4), a, { scale = 0.8 })
	put("Blanket", g * AT(-3.0, TOP + 0.24, -1.2) * yaw(-5), a, { scale = 0.78, tint = Color3.fromRGB(92, 84, 96) })
	put("Blanket", g * AT(-3.1, TOP + 0.47, -1.15) * yaw(2), a, { scale = 0.76, tint = Color3.fromRGB(104, 74, 58) })
	put("Rope Coil", g * AT(-0.6, TOP, -1.2) * yaw(80), a, { scale = 0.8 })
	put("Volume", g * AT(1.1, TOP, -1.4) * yaw(14), a)
	put("Volume", g * AT(1.15, TOP + 0.27, -1.4) * yaw(-12), a, { tint = Color3.fromRGB(74, 64, 62) })
	put("Volume", g * AT(2.3, TOP, -1.7) * yaw(70), a)
	candle("Candle 1", g * AT(3.4, TOP, -1.2), a)
	candle("Candle 2", g * AT(2.9, TOP, -0.7), a)
	put("Bucket", g * AT(5.9, 0, -1.2), a)
	put("Chest", g * AT(-6.8, 0, 0.4) * yaw(100), a)
	put("Wheel", g * AT(5.35, 0.98, 1.6) * CFrame.Angles(0, 0, rad(-12)), a)
	glow((g * AT(1.5, TOP + 1.8, -1)).Position, a, 13, 0.8)
	-- the trader's table, one of the developer's, has a scroll on it
	local t = lobby.Decorations
	local _ = t
	put("Table Candle", AT(25.4, 5.68, 31.4) * yaw(30), a)
	put("Flame", AT(25.4, 5.68 + 1.2, 31.4), a)
	hang("Sign Loaf", V(30, 9.6, -20.4), V(1, 0, 0), a)
end

--==========================================================================
-- the smithy and the practice yard
--==========================================================================
do
	local a = area("Smithy")
	hang("Sign Anvil", V(-26, 9.2, 33.6), V(-1, 0, 0), a)
	stand("prop Trough", -41.6, 31.4, 8, a, { scale = 1.1 })
	stand("prop Firewood", -56, 36.8, 184, a, { scale = 1.35 })
	stand("prop Firewood", -60.4, 36.9, 178, a, { scale = 1.25 })
	stand("Bucket", -44.2, 28.4, 30, a)
	stand("Sack", -64.8, 37, 20, a, { tint = Color3.fromRGB(72, 66, 60) })
	stand("Sack", -66.9, 36.4, 130, a, { tint = Color3.fromRGB(64, 58, 54), scale = 0.92 })
	local rack = stand("Spear Rack", -39.4, 38.6, -100, a)
	for _, px in { -1.62, -0.97, 0.33, 0.98, 1.63 } do
		put("Spear", rack:GetPivot() * AT(px, 0.34, -0.66) * CFrame.Angles(rad(rng:NextNumber(5.6, 6.8)), 0, rad(rng:NextNumber(-1.2, 1.2))), a)
	end
	for i, p in { V(-35.6, 0, -8.6), V(-33.4, 0, -1.6), V(-36, 0, 5.2) } do
		local m = stand("Straw Man", p.X, p.Z, -90 + (i - 2) * 9, a, { name = "Straw Man " .. i })
		game:GetService("CollectionService"):AddTag(m, "TLK_StrawMan") -- what the practice weapons strike (configs/Practice)
		stand("Straw " .. i, p.X + 0.7, p.Z + 0.4, i * 77, a, { scale = 1.1 })
	end
end

--==========================================================================
-- the board: a pane over each of the developer's five sheets, for the ink (Server/Hub/BoardService writes on it)
--==========================================================================
do
	local a = area("Board")
	for id, s in {
		Road = { 6.94, -14.69, 0.09 }, Wanted = { 8.54, -19.69, -0.17 }, Dead = { 6.93, -24.29, 0.09 }, Ride = { 9.53, -27.69, -0.26 }, Home = { 6.93, -31.09, 0.26 },
	} :: { [string]: { number } } do
		local up = V(0, math.sqrt(1 - s[3] * s[3]), s[3])
		local p = Instance.new("Part")
		p.Name = id
		p.Size = V(1.95, 2.05, 0.05)
		p.Transparency = 1
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		local at = V(-48.98, s[1], s[2]) - up * 0.2
		p.CFrame = CFrame.lookAt(at, at + Vector3.xAxis, up)
		p.Parent = a
	end
end

--==========================================================================
-- the inn: the house with the lit windows
--==========================================================================
local function lay(table_: string, at: CFrame, parent: Instance, what: { { any } })
	local _ = table_
	for _, w in what do
		if w[1] == "light" then
			candle("Table Candle", at * AT(w[2], 0, w[3]), parent)
			glow((at * AT(w[2], 2.2, w[3])).Position, parent, 10, 0.7)
		else
			put(w[1], at * AT(w[2], w[4] or 0, w[3]) * yaw(w[5] or rng:NextNumber(0, 360)), parent, { ghost = true })
		end
	end
end
do
	local a = area("Inn")
	hang("Sign Mug", V(-20, 10.6, 70), V(-1, 0, 0), a)
	-- on the table before the door (its long side runs along z)
	lay("inn", AT(-31, 5.7, 61) * yaw(90), a, {
		{ "Jug", 0.4, 0.2 }, { "Goblet", 1.9, -1.0 }, { "Goblet", -2.0, 1.1 }, { "Goblet", -1.6, -1.1 }, { "Plate", 2.3, 1.0 },
		{ "Loaf", 2.3, 1.0, 0.08 }, { "light", -0.7, -0.2 },
	})
	stand("Cask", -38.2, 54.6, 0, a)
	stand("Cask", -36.2, 52.8, 60, a, { scale = 0.92 })
end

--==========================================================================
-- the soldiers' mess: the cooking fire behind the chapel's west wall
--==========================================================================
do
	local a = area("Mess")
	local hearth: Model? = nil
	for _, c in lobby.Decorations:GetChildren() do
		if c.Name == "Campfire" and c:IsA("Model") then
			local _, size = c:GetBoundingBox()
			if size.X > 3 then
				hearth = c
			end
		end
	end
	local x, z = -23.6, 98
	if hearth then -- the developer's own fire, a second one like it
		local fire = hearth:Clone()
		local cf, size = fire:GetBoundingBox()
		local stand_ = CFrame.fromMatrix(cf.Position, V(1, 0, 0), V(0, 1, 0))
		fire:PivotTo(AT(x, floorAt(x, z) + size.Y / 2 - 0.05, z) * stand_:ToObjectSpace(fire:GetPivot()))
		fire.Parent = a
	end
	stand("Tripod", x, z, 20, a, { scale = 1.2 })
	stand("Log Seat 1", -18.2, 97.4, 84, a)
	stand("Log Seat 2", -23, 104.2, 8, a)
	stand("prop Firewood", -17.6, 103.6, 40, a)
	stand("Bucket", -27.6, 94.4, 10, a)
	stand("Box", -34.4, 88.6, 12, a)
	lay("mess", AT(-35.9, 5.7, 97.9), a, {
		{ "Plate", -2.6, -1.1 }, { "Loaf", -2.6, -1.1, 0.08 }, { "Goblet", -1.4, -1.2 }, { "Plate", 1.6, -1.0 }, { "Goblet", 2.7, -0.8 },
		{ "Plate", -0.4, 1.1 }, { "Jug", 0.9, 0.5 }, { "light", 0, -0.1 },
	})
	lay("mess", AT(-36, 5.7, 107), a, { { "Goblet", 2.2, -0.9 }, { "Plate", 1.2, 0.9 }, { "Jug", -0.6, 1.0 }, { "light", 1.0, -0.3 } })
	-- tents, a bed in one
	for i, t in { { -52, 106, 24 }, { -66, 101, -12 }, { -64, 114, 70 } } do
		local m = stand("Tent", t[1], t[2], t[3], a, { ghost = true, scale = 1.15 })
		local cloth = m:FindFirstChild("Tent_Canvas") :: MeshPart
		cloth.Color = ({ Color3.fromRGB(196, 182, 156), Color3.fromRGB(178, 164, 140), Color3.fromRGB(188, 172, 146) })[i]
		local at = m:GetPivot()
		put("Blanket", at * AT(1.4, 0.02, 0.4) * yaw(90 + rng:NextNumber(-8, 8)), a, { ghost = true, scale = 1.2 })
		put("Straw " .. i, at * AT(-1.6, 0, 0.2) * yaw(i * 60), a, { scale = 1.2 })
		-- what a tent keeps people from walking through
		for _, s in { -1, 1 } do
			local p = Instance.new("Part")
			p.Name = "Solid"
			p.Size, p.CFrame = V(11, 4.6, 0.6), at * AT(0, 2.1, s * 3.1) * CFrame.Angles(rad(s * -38), 0, 0)
			p.Transparency, p.Anchored, p.CastShadow, p.CanTouch = 1, true, false, false
			p.Parent = m
		end
	end
	stand("Torch Basket", -58.4, 104.6, 20, a)
	stand("prop Cart", -48, 95.4, 34, a, { scale = 1.5 })
	stand("Chest", -57.6, 98.4, 60, a)
	stand("Spade", -58.6, 109.6, 30, a)
end

--==========================================================================
-- the stable
--==========================================================================
do
	local a = area("Stable")
	stand("Hitching Rail", 43.4, 11, 90, a)
	stand("prop Trough", 44, 17, 92, a, { scale = 1.35 })
	stand("Saddle Rack", 44.6, 36.6, 62, a)
	stand("Truss", 44.8, 4.6, 12, a)
	stand("Truss", 46.8, -1.6, 74, a)
	put("Truss", AT(45.4, floorAt(45, 4) + 2.3, 4.4) * yaw(28), a, { ghost = true })
	stand("Barrow", 41.6, 1.6, 200, a)
	stand("Straw 2", 42.6, 6.2, 30, a, { scale = 1.4 })
	stand("Straw 1", 45, 21, 100, a, { scale = 1.4 })
	stand("Straw 3", 43.6, 26.6, 200, a, { scale = 1.3 })
	hang("Sign Shield", V(26, 9.4, 64.5), V(1, 0, 0), a)
	stand("prop Sacks", 84.6, 64.2, 20, a, { scale = 1.1 })
end

--==========================================================================
-- where the rails lead
--==========================================================================
do
	local a = area("Far")
	for _, f in {
		{ "Far Castle", 24, -6, -452, 180 }, { "Far Ridge 1", -330, -4, -520, 8 }, { "Far Ridge 2", 390, -4, -540, -10 },
		{ "Far Ridge 1", 640, -6, -120, 82 }, { "Far Ridge 2", -650, -6, -60, -84 }, { "Far Ridge 1", 60, -8, 660, 176 },
	} :: { { any } } do
		local m = put(f[1], AT(f[2], f[3], f[4]) * yaw(f[5]), a, { ghost = true })
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
			end
		end
		if f[1] == "Far Castle" then
			-- one window is lit
			local w = Instance.new("Part")
			w.Name = "Lit Window"
			w.Size = V(1.6, 3.2, 1.2)
			w.CFrame = m:GetPivot() * AT(-5.5, 132.7, -10.1)
			w.Material, w.Color = Enum.Material.Neon, Color3.fromRGB(255, 150, 62)
			w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
			w.Parent = m
		end
	end
end

--==========================================================================
-- inside the two houses (last, so that the chance in everything above falls as it did)
--==========================================================================
do
	local a = area("Houses")
	-- House 1, the room upstairs: a table on the rug, benches along it, a chair at its head
	local UP = 10.96
	local t = AT(-59.6, UP, 71.4) * yaw(90)
	put("Trestle Table", t, a)
	put("Bench", t * AT(0.2, 0, 2.5), a)
	put("Bench", t * AT(-0.3, 0, -2.6) * yaw(3), a)
	put("Chair", AT(-59.7, UP, 76.2) * yaw(4), a)
	lay("house", t * AT(0, 3.32, 0), a, {
		{ "Jug", 0.9, 0.3 }, { "Plate", 1.9, -0.7 }, { "Loaf", 1.9, -0.7, 0.08 }, { "Goblet", 1.2, 0.95 }, { "Goblet", -1.9, 0.8 },
		{ "Plate", -1.5, -0.8 }, { "Goblet", -2.4, -0.7 }, { "light", -0.4, 0 },
	})
	-- where the range was: a shelf, a cask, a sack
	put("prop Shelf", AT(-45.4, UP, 86.45), a)
	put("Cask", AT(-43.9, UP, 84) * yaw(25), a, { scale = 0.85 })
	put("Sack", AT(-44.1, UP, 81.6) * yaw(70), a, { scale = 0.85 })
	-- downstairs: a fire on the wall between the two chests
	put("Torch Wall", CFrame.lookAt(V(-66.38, 6.3, 80.4), V(-60, 6.3, 80.4)), a)
	-- (in the game LightService gives these their strength: configs/Hub -> Lights -> "Indoors")
	glow(V(-64.2, 7.4, 80.4), a, 18, 1.05)
	glow(V(-61, 6.4, 71), a, 18, 1.05)
	-- House 2: a fire beside the weapon rack, and somebody's supper on the table
	put("Torch Wall", CFrame.lookAt(V(72, 9.3, 91.97), V(72, 9.3, 80)), a)
	glow(V(69.6, 10.4, 87.4), a, 18, 1.05)
	glow(V(58, 11.2, 76), a, 18, 1.05)
	put("Torch Wall", CFrame.lookAt(V(62, 9.3, 57.03), V(62, 9.3, 70)), a) -- the far end, where the casks and the hay lie
	glow(V(62, 10.4, 61), a, 18, 1.05)
	lay("house", AT(61, 8.32, 75) * yaw(90), a, {
		{ "Goblet", 1.4, 0.7 }, { "Plate", 2, 0.1 }, { "Loaf", 2, 0.1, 0.08 }, { "Jug", -1.3, 0.5 }, { "light", 0.1, 0 },
	})
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local n = 0
for _ in root:GetDescendants() do
	n += 1
end
print("DressLobby: " .. n .. " instances")
return n
