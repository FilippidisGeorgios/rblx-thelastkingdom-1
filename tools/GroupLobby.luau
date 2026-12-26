--!strict
--[[
	GroupLobby.luau (2026-12-26)

	WHERE  the lobby place, Edit mode, after tools/DressLobby (and once on the lobby as it stood on 2026-12-26).
	RUN    from a bundle:  loadstring(bundle.__Tools.GroupLobby.Source)()      (safe to run again: what is in a set stays)

	Makes the lobby easy for the DEVELOPER to change by hand. A stall used to be twenty loose things (the boards, the loaves,
	the candle, an unseen light): delete the stall and the bread hung in the air. Here everything that belongs together goes
	into ONE model with a plain name, so one click takes the whole stall and Delete removes all of it.

	  1. the sets below, in workspace.Lobby.Dressing
	  2. nothing I added is locked against clicking
	  3. a full copy goes to ServerStorage.Assets.LobbyCopy the first time (what was deleted can be dragged back from there,
	     it lands exactly where it stood)
	  4. the lobby is marked as the developer's (attribute `ByHand` on Lobby): from then on DressLobby, BuildLobbyChapel and
	     PlacePeople refuse to run, because they make their folders afresh and would put back what was taken out

	The names of the sets must not hold a word configs/Hub -> Lights looks for (Lantern, Torch, Campfire, Forge, House ...).
	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ServerStorage = game:GetService("ServerStorage")
local lobby = (workspace :: any).Lobby
local dressing = lobby.Dressing
local INF = math.huge

-- { set, area, from x, to x, from z, to z, from y (optional), only these names (optional) }: the first that fits takes the piece
local SETS: { { any } } = {
	{ "Wagon 1 Seats", "Train", 0, 16, -90, -81.5 },
	{ "Wagon 2 Seats", "Train", -20, -4, -90, -81.5 },
	{ "Wagon 3 Seats", "Train", -42, -22, -90, -81.5 },
	{ "Wagon 4 Seats", "Train", -66, -48, -90, -81.5 },
	{ "Number Sign 1", "Train", -3, 1, -81.5, -77 },
	{ "Number Sign 2", "Train", -25, -21, -81.5, -77 },
	{ "Number Sign 3", "Train", -47, -43, -81.5, -77 },
	{ "Number Sign 4", "Train", -69, -65, -81.5, -77 },
	{ "Platform Crates", "Train", 9, 14, -77, -70 },

	{ "Signpost", "Square", 0, 6, 17, 23 },
	{ "Well and Bucket", "Square", 2, 11, 7, 15 },

	{ "Cloth Stall", "Market", 30, 36, 23.5, 32 },
	{ "Bread and Meat Stall", "Market", 30, 36, 7, 17 },
	{ "Candle on the Table", "Market", 23, 27, 29, 33 },

	{ "Practice Man 1", "Smithy", -38, -30, -11, -5 },
	{ "Practice Man 2", "Smithy", -38, -30, -4, 2 },
	{ "Practice Man 3", "Smithy", -38, -30, 3, 8 },
	{ "Spears on their Rack", "Smithy", -41, -37, 35, 41 },
	{ "Smith's Water", "Smithy", -46, -39, 26, 33, -INF, { Trough = true, Bucket = true } },
	{ "Smith's Wood", "Smithy", -62, -54, 34, 38 },
	{ "Smith's Sacks", "Smithy", -68, -63, 34, 38 },

	{ "Supper at the Inn", "Inn", -33, -27, 56, 64 },
	{ "Inn Casks", "Inn", -39, -34, 50, 56 },

	{ "Supper 1 at the Mess", "Mess", -39, -32, 94.5, 100 },
	{ "Supper 2 at the Mess", "Mess", -39, -32, 104, 110 },
	{ "Cooking Fire", "Mess", -28, -20, 92, 100 },
	{ "Tent 1", "Mess", -55, -48.5, 103, 109 },
	{ "Tent 2", "Mess", -70, -62, 98, 103 },
	{ "Tent 3", "Mess", -68, -61, 110, 117 },

	{ "Hay Bales", "Stable", 42, 48, -4, 6, -INF, { Truss = true } },

	{ "Table Upstairs", "Houses", -64, -55, 68, 78, 9 },
	{ "Stores Upstairs", "Houses", -47, -41, 79, 88, 9 },
	{ "Wall Fire Downstairs", "Houses", -68, -59, 69, 82 },
	{ "Supper in the East", "Houses", 57, 63, 72, 78 },
	{ "East Wall Fire 1", "Houses", 59, 65, 56, 63 },
	{ "East Wall Fire 2", "Houses", 67, 74, 85, 93 },

	{ "Far Hills", "Far", -INF, INF, -INF, INF, -INF, { ["Far Ridge 1"] = true, ["Far Ridge 2"] = true } },
}

local function middle(i: Instance): Vector3
	return if i:IsA("BasePart") then i.Position else (i :: Model):GetBoundingBox().Position
end

local report: { string } = {}
for _, area in dressing:GetChildren() do
	if area.Name == "Board" then
		continue -- the five sheets on the board: Server/Hub/BoardService looks for them by name
	end
	local made: { [string]: Model } = {}
	for _, piece in area:GetChildren() do
		if piece:GetAttribute("Set") then
			continue
		end
		local p = middle(piece)
		for _, s in SETS do
			local names = s[8]
			if s[2] == area.Name and p.X >= s[3] and p.X <= s[4] and p.Z >= s[5] and p.Z <= s[6] and p.Y >= (s[7] or -INF) and (names == nil or names[piece.Name]) then
				local set = made[s[1]]
				if not set then
					set = Instance.new("Model")
					set.Name = s[1]
					set:SetAttribute("Set", true)
					set.Parent = area
					made[s[1]] = set
				end
				piece.Parent = set
				break
			end
		end
	end
	local names: { string } = {}
	for name, set in made do
		local at, size = set:GetBoundingBox()
		set.WorldPivot = CFrame.new(at.Position - Vector3.new(0, size.Y / 2, 0)) -- it is turned and moved about its foot
		table.insert(names, name .. " (" .. #set:GetChildren() .. ")")
	end
	table.sort(names)
	local loose: { string } = {}
	for _, piece in area:GetChildren() do
		if not piece:GetAttribute("Set") then
			table.insert(loose, piece.Name)
		end
	end
	table.sort(loose)
	table.insert(report, area.Name .. ": " .. table.concat(names, ", ") .. " | single: " .. table.concat(loose, ", "))
end

for _, name in { "Dressing", "Chapel", "People" } do
	for _, d in lobby[name]:GetDescendants() do
		if d:IsA("BasePart") then
			d.Locked = false
		end
	end
end

local assets = (ServerStorage :: any).Assets
if not assets:FindFirstChild("LobbyCopy") then
	local copy = Instance.new("Folder")
	copy.Name = "LobbyCopy"
	for _, name in { "Dressing", "Chapel", "People" } do
		lobby[name]:Clone().Parent = copy
		task.wait()
	end
	copy.Parent = assets
	table.insert(report, "a full copy is in ServerStorage.Assets.LobbyCopy")
end
lobby:SetAttribute("ByHand", true)
return table.concat(report, "\n")
