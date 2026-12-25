--!strict
--[[
	BoardService
	Writes on the five sheets of the lobby's board (configs/Board): the three lists of names, of everybody who ever played,
	and two notices.

	THE LISTS. Each is an OrderedDataStore of one whole number per player, which is what Roblox keeps lists of. A player's
	own numbers are written when they come into the lobby, that is, straight after a run; the lists are read every couple
	of minutes and kept, so the board costs three reads whatever the crowd. Everybody who stands in this server is on the
	list by their number of this moment, so nobody waits to see their own name, and where the stores cannot be reached (a
	place on the developer's own disk) the board still shows the people here.
	In Studio nothing is written: a test must not put a name on the real board.

	Place: Kingdom Hub only. Phase: Hub Systems. (Server/Hub: it is the lobby's own.)

	Location: ServerScriptService.Server.Hub.BoardService
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local DataService = require(script.Parent.Parent.Services.DataService)

local BoardService = {}

BoardService.Name = "BoardService"

local log = Logger.new("BoardService")

local LEVEL = 1000000 -- a level is worth more than any experience inside it

type Row = { userId: number, score: number }

local cfg: any = nil
local kept: { [string]: { Row } } = {} -- by Stat, as last read
local names: { [number]: string } = {}
local lists: { [string]: { { who: TextLabel, much: TextLabel } } } = {}

--==========================================================================
-- Numbers
--==========================================================================
local function scoreOf(player: Player, stat: string): number?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	if stat == "level" then
		return math.max(1, profile.level or 1) * LEVEL + math.clamp(math.floor(profile.xp or 0), 0, LEVEL - 1)
	end
	local n = profile.stats and profile.stats[stat]
	return if type(n) == "number" then math.max(0, math.floor(n)) else 0
end

local function shown(stat: string, score: number): string
	local n = if stat == "level" then math.floor(score / LEVEL) else score
	-- 12 345: read from six steps away
	local s = tostring(n)
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^%s+", ""))
end

local function store(stat: string): OrderedDataStore?
	local ok, made = pcall(function()
		return DataStoreService:GetOrderedDataStore(cfg.StoreName .. stat)
	end)
	return if ok then made else nil
end

local function nameOf(userId: number): string
	local here = Players:GetPlayerByUserId(userId)
	if here then
		return here.Name
	end
	local known = names[userId]
	if known then
		return known
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(name) == "string" then
		names[userId] = name
		return name
	end
	return "one of the Company"
end

--==========================================================================
-- Ink on the sheets
--==========================================================================
local INK = Color3.fromRGB(38, 26, 17)
local FADED = Color3.fromRGB(84, 60, 40)
local DISPLAY = Font.new("rbxasset://fonts/families/Fondamento.json")
local HAND = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local function text(parent: Instance, set: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = INK
	l.FontFace = HAND
	l.TextWrapped = true
	for k, v in set do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function sheet(part: BasePart, def: any)
	local old = part:FindFirstChildWhichIsA("SurfaceGui")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Ink"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 130
	gui.LightInfluence = 1 -- ink is as dark as the night it hangs in
	gui.MaxDistance = 60
	gui.Parent = part
	text(gui, {
		Name = "Title",
		Text = def.Title,
		FontFace = DISPLAY,
		TextSize = 40,
		LineHeight = 0.86,
		Position = UDim2.fromScale(0.06, 0.02),
		Size = UDim2.fromScale(0.88, 0.3),
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	if def.Stat then
		local rows = {}
		for i = 1, cfg.Rows do
			local y = 0.33 + (i - 1) * 0.125
			rows[i] = {
				who = text(gui, { Name = "Who" .. i, Text = "", TextSize = 24, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.08, y), Size = UDim2.fromScale(0.6, 0.12) }),
				much = text(gui, { Name = "Much" .. i, Text = "", TextSize = 24, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.68, y), Size = UDim2.fromScale(0.24, 0.12) }),
			}
		end
		lists[def.Stat] = rows
	else
		text(gui, {
			Name = "Words",
			Text = table.concat(def.Lines, "\n"),
			TextSize = 24,
			LineHeight = 1.12,
			Position = UDim2.fromScale(0.07, 0.32),
			Size = UDim2.fromScale(0.86, if def.Foot then 0.48 else 0.6),
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		if def.Foot then
			text(gui, { Name = "Foot", Text = def.Foot, FontFace = DISPLAY, TextSize = 24, TextColor3 = FADED, Position = UDim2.fromScale(0.06, 0.82), Size = UDim2.fromScale(0.88, 0.14) })
		end
	end
end

local function write(stat: string)
	local list = lists[stat]
	if not list then
		return
	end
	-- those the store knows, and everyone who stands here, by what they have now
	local best: { [number]: number } = {}
	for _, row in (kept[stat] or {}) :: { Row } do
		best[row.userId] = row.score
	end
	for _, p in Players:GetPlayers() do
		local score = scoreOf(p, stat)
		if score then
			best[p.UserId] = math.max(score, best[p.UserId] or 0)
		end
	end
	local rows: { Row } = {}
	for userId, score in best do
		if score > 0 then
			table.insert(rows, { userId = userId, score = score })
		end
	end
	table.sort(rows, function(a, b)
		return if a.score == b.score then a.userId < b.userId else a.score > b.score
	end)
	for i, line in list do
		local row = rows[i]
		line.who.Text = if row then ("%d. %s"):format(i, nameOf(row.userId)) else ("%d."):format(i)
		line.much.Text = if row then shown(stat, row.score) else ""
		line.who.TextColor3 = if row then INK else FADED
	end
end

--==========================================================================
-- The stores
--==========================================================================
local function keep(player: Player)
	if RunService:IsStudio() then
		return
	end
	for stat in lists do
		local score, s = scoreOf(player, stat), store(stat)
		if score and score > 0 and s and player.UserId > 0 then
			local ok, err = pcall(function()
				s:SetAsync(tostring(player.UserId), score)
			end)
			if not ok then
				log:warn(("could not keep %s: %s"):format(stat, tostring(err)))
			end
		end
	end
end

local function read(stat: string)
	local s = store(stat)
	if not s then
		return
	end
	local ok, page = pcall(function()
		return s:GetSortedAsync(false, cfg.Rows):GetCurrentPage()
	end)
	if not ok then
		return -- (the last ones stay up)
	end
	local rows: { Row } = {}
	for _, entry in page do
		local userId = tonumber(entry.key)
		if userId and type(entry.value) == "number" then
			table.insert(rows, { userId = userId, score = entry.value })
		end
	end
	kept[stat] = rows
end

local function here(player: Player)
	-- their profile takes a moment
	for _ = 1, 40 do
		if not player.Parent or DataService.get(player) then
			break
		end
		task.wait(0.5)
	end
	if player.Parent and DataService.get(player) then
		for stat in lists do
			write(stat)
		end
		keep(player)
	end
end

function BoardService.Init()
	cfg = Config.get("Board")
end

function BoardService.Start()
	local lobby = Workspace:WaitForChild("Lobby", 10)
	local dressing = lobby and lobby:FindFirstChild("Dressing")
	local folder = dressing and dressing:FindFirstChild("Board")
	if not folder then
		log:warn("no sheets (tools/DressLobby makes them)")
		return
	end
	for _, def in cfg.Sheets do
		local part = folder:FindFirstChild(def.Id)
		if part and part:IsA("BasePart") then
			sheet(part, def)
		end
	end
	for stat in lists do
		write(stat)
	end
	Players.PlayerAdded:Connect(here)
	for _, p in Players:GetPlayers() do
		task.spawn(here, p)
	end
	task.spawn(function()
		while true do
			for stat in lists do
				read(stat)
				write(stat)
			end
			task.wait(cfg.RefreshSeconds)
		end
	end)
	log:info("ready")
end

return BoardService
