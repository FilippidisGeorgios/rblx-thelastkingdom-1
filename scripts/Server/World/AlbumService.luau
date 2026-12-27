--!strict
--[[
	AlbumService
	The old pictures of the player's own story, in the castle (docs/systems/Album.md, configs/Album).

	  At the start of a run each player is dealt two places (Domain/Album.deal): one in the first areas, one in the later ones.
	  They are told of them alone (`AlbumEvent`), and their own game draws the pictures there (Client/Controllers/
	  AlbumController): nobody else sees them, so two friends each find their own.
	  When they take one ("RequestAlbum"), the server looks at where they stand and puts the NEXT picture of the story in
	  their album, in the profile, at once: a run that is lost afterwards does not take it back.

	Place: Forgotten Lands ONLY. Location: ServerScriptService.Server.World.AlbumService
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Server = script.Parent.Parent
local Album = require(Server.Domain.Album)
local DataService = require(Server.Services.DataService)
local DeathService = require(script.Parent.DeathService)
local Util = require(script.Parent.Trial.Util)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local AlbumService = {}

AlbumService.Name = "AlbumService"

local log = Logger.new("AlbumService")

type Place = { at: CFrame, area: number, taken: boolean, told: boolean }

local cfg: any = nil
local event: RemoteEvent
local hint: RemoteEvent
local dealt: { [Player]: { Place } } = {}
local rng = Random.new()

-- Where a place of the config is, in the world.
local function resolve(def: any): CFrame?
	if def.mark then
		local mark = Util.find(def.mark)
		return if mark and mark:IsA("BasePart") then mark.CFrame elseif mark and mark:IsA("Attachment") then mark.WorldCFrame else nil
	end
	return CFrame.new(def.at) * CFrame.Angles(0, math.rad(def.turn or 0) + math.pi, 0)
end

-- What the next picture of the story looks like: that is the one that lies there.
local function send(player: Player)
	local profile = DataService.get(player)
	local places = dealt[player]
	if not (profile and places) then
		return
	end
	local nextId = Album.next(profile, cfg)
	local out = {}
	for i, p in places do
		if not p.taken then
			table.insert(out, { place = i, at = p.at })
		end
	end
	event:FireClient(player, { kind = "places", image = if nextId then cfg.Pictures[nextId].image else "", places = out })
end

local function deal(player: Player)
	local waited = 0
	while player.Parent and not DataService.get(player) and waited < 60 do
		waited += task.wait(0.5)
	end
	local profile = DataService.get(player)
	if not (profile and player.Parent) then
		return
	end
	local places: { Place } = {}
	for _, def in Album.deal(profile, cfg, function(n)
		return rng:NextInteger(1, n)
	end) do
		local at = resolve(def)
		if at then
			table.insert(places, { at = at, area = def.area, taken = false, told = false })
		else
			log:warn("no such place: " .. tostring(def.mark))
		end
	end
	dealt[player] = places
	send(player)
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function take(player: Player, place: number)
	local p = dealt[player] and dealt[player][place]
	local root = rootOf(player)
	local profile = DataService.get(player)
	if not (p and root and profile) or p.taken or not DeathService.isAlive(player) then
		return
	end
	if (root.Position - p.at.Position).Magnitude > cfg.Reach then
		return
	end
	p.taken = true
	local got = Album.take(profile, cfg, os.time())
	if got then
		log:info(("%s found '%s' (%d of %d)"):format(player.Name, got.id, got.number, got.total))
		event:FireClient(player, { kind = "found", place = place, picture = got })
		send(player)
	end
end

-- A quiet word, once for each, when one is near.
local function tellNear(player: Player)
	local root = rootOf(player)
	if not root then
		return
	end
	local mine: { Place } = dealt[player] or {}
	for _, p in mine do
		if not p.taken and not p.told and (root.Position - p.at.Position).Magnitude < cfg.Near then
			p.told = true
			hint:FireClient(player, { source = "album", text = "An old picture is near. Listen for the lute" })
			task.delay(5, function()
				if player.Parent then
					hint:FireClient(player, { source = "album", text = nil })
				end
			end)
			return
		end
	end
end

-- How many pictures the player found in this run (World/RunSettlement writes it on the last card).
function AlbumService.found(player: Player): number
	local n = 0
	for _, p in dealt[player] or {} do
		if p.taken then
			n += 1
		end
	end
	return n
end

-- (tests) the places of a player
function AlbumService.places(player: Player): { any }
	return dealt[player] or {}
end

function AlbumService.Init()
	cfg = Config.get("Album")
	-- the picture and its candle, for the clients to draw (hand-made things live in ServerStorage.Assets)
	local assets = ServerStorage:FindFirstChild("Assets")
	local kit = assets and assets:FindFirstChild("AlbumKit")
	if kit then
		kit:Clone().Parent = ReplicatedStorage
	else
		log:warn("ServerStorage.Assets.AlbumKit is missing (tools/BuildWorks \"album\")")
	end
end

function AlbumService.Start()
	event = Net.getEvent("AlbumEvent")
	hint = Net.getEvent("ObjectiveHint")
	Net.getEvent("RequestAlbum").OnServerEvent:Connect(function(player: Player, ask: unknown)
		if typeof(ask) ~= "table" then
			return
		end
		local a = ask :: any
		if a.action == "take" and typeof(a.place) == "number" then
			take(player, math.floor(a.place))
		elseif a.action == "ready" then
			send(player) -- (the client began after the places were dealt)
		end
	end)
	Players.PlayerAdded:Connect(deal)
	for _, player in Players:GetPlayers() do
		task.spawn(deal, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		dealt[player] = nil
	end)
	-- another run: other places
	DeathService.onRunBegin(function(resumed)
		if not resumed then
			for _, player in Players:GetPlayers() do
				if dealt[player] then
					task.spawn(deal, player)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for player in dealt do
				tellNear(player)
			end
		end
	end)
end

return AlbumService
