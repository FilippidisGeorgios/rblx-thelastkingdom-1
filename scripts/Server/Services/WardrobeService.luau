--!strict
--[[
	WardrobeService
	Everything a player may CHANGE from their profile: the skin a weapon wears, the title under their name, and taking a step
	of the battle pass (docs/systems/ProfilePass.md). The page itself is built and sent by Services/ProfileService.

	THE SERVER OWNS THE SKINS. A request names a skin; Domain/Skins says whether it is theirs. What is worn is told to
	everybody as attributes of the player (`Skin_<weaponId>`, `WornTitle`), and to the server's own files through `onWorn`
	(World/WeaponSkinService puts it on the weapon in the hand, World/ShieldService on the shield).

	FINDING A SKIN: `give` is the one door (an area cleared, a run won, the pass, a prize of the levels): it writes it down,
	saves, and tells the player in the corner of the screen, in the colour of its rarity.

	Place: shared (both places: skins are chosen in the lobby and in the castle). Phase: Profiles.

	Location: ServerScriptService.Server.Services.WardrobeService
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local Pass = require(Server.Domain.Pass)
local PlayerCard = require(Server.Domain.PlayerCard)
local Skins = require(Server.Domain.Skins)
local DataService = require(Server.Services.DataService)
local ProfileService = require(Server.Services.ProfileService)
local SaveService = require(Server.Services.SaveService)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local WardrobeService = {}

WardrobeService.Name = "WardrobeService"

local log = Logger.new("WardrobeService")

local ASK_GAP = 0.15 -- seconds between two asks from one player

local backpackEvent: RemoteEvent
local lastAsk: { [Player]: number } = {}
local wornHandlers: { (Player, string, string) -> () } = {}

-- What `player`'s weapon wears now. Nil without a profile (or for a weapon that is not in the game).
function WardrobeService.worn(player: Player, weaponId: string): string?
	local profile = DataService.get(player)
	return if profile then Skins.worn(profile, Config.get("Skins"), weaponId) else nil
end

-- Calls `handler(player, weaponId, skinId)` each time a weapon changes its look (and once for each when the profile loads).
function WardrobeService.onWorn(handler: (Player, string, string) -> ())
	table.insert(wornHandlers, handler)
end

local function publishTitle(player: Player)
	local profile = DataService.get(player)
	player:SetAttribute("WornTitle", if profile then PlayerCard.wornTitle(profile) else nil)
end

local function publishSkin(player: Player, weaponId: string)
	local worn = WardrobeService.worn(player, weaponId)
	player:SetAttribute("Skin_" .. weaponId, worn)
	if worn then
		for _, handler in wornHandlers do
			task.spawn(handler, player, weaponId, worn)
		end
	end
end

local function publishAll(player: Player)
	for _, weapon in Config.get("Skins").Weapons do
		if not weapon.Locked then
			publishSkin(player, weapon.Id)
		end
	end
	publishTitle(player)
end

local function rarityColour(cfg: any, rarity: string): Color3?
	for _, r in cfg.Rarities do
		if r.Id == rarity then
			return r.Colour:Lerp(r.Sheen, 0.5) -- light enough to be read over the dark of the world
		end
	end
	return nil
end

-- The line in the corner of the screen: a skin is yours. (`BackpackEvent` is the message every find is told with.)
function WardrobeService.tellFound(player: Player, skinId: string)
	local cfg = Config.get("Skins")
	local skin = cfg.List[skinId]
	if not skin then
		return
	end
	backpackEvent:FireClient(player, {
		kind = "gain",
		item = "skin_" .. skinId,
		name = "New skin: " .. skin.Name,
		count = 1,
		colour = rarityColour(cfg, skin.Rarity),
		flavour = skin.Line,
	})
end

--[[
	Gives `player` a skin. Returns true when it was new to them (then it is saved and told); false when they had it, when
	it does not exist, or when they have no profile.
]]
function WardrobeService.give(player: Player, skinId: string): boolean
	local profile = DataService.get(player)
	if not profile or not Skins.give(profile, Config.get("Skins"), skinId, os.time()) then
		return false
	end
	SaveService.save(player)
	WardrobeService.tellFound(player, skinId)
	log:info(("%s found the skin %s"):format(player.Name, skinId))
	return true
end

-- One ask at a time from each player.
local function mayAsk(player: Player): boolean
	local now = os.clock()
	if now - (lastAsk[player] or 0) < ASK_GAP then
		return false
	end
	lastAsk[player] = now
	return true
end

local function onWear(player: Player, skinId: any)
	if type(skinId) ~= "string" or #skinId > 60 or not mayAsk(player) then
		return
	end
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local weaponId, why = Skins.wear(profile, Config.get("Skins"), skinId)
	if weaponId then
		SaveService.save(player)
		publishSkin(player, weaponId)
	else
		log:info(("%s may not wear %s: %s"):format(player.Name, skinId, tostring(why)))
	end
	ProfileService.send(player)
end

local function onWearTitle(player: Player, title: any)
	if type(title) ~= "string" or #title > 60 or not mayAsk(player) then
		return
	end
	local profile = DataService.get(player)
	if not profile then
		return
	end
	if title == "" then
		profile.prizes.worn = nil
	elseif profile.prizes.titles[title] then
		profile.prizes.worn = title
	end
	SaveService.save(player)
	publishTitle(player)
	ProfileService.send(player)
end

local function onClaimPass(player: Player, step: any)
	if type(step) ~= "number" or step ~= step or step < 1 or step > 1000 or not mayAsk(player) then
		return
	end
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local claim, why = Pass.claim(profile, Config.get("Pass"), Config.get("Skins"), math.floor(step), os.time())
	if claim then
		SaveService.save(player)
		log:info(("%s took step %d of the pass"):format(player.Name, claim.step))
		if claim.gold > 0 then
			backpackEvent:FireClient(player, { kind = "gain", gold = true, count = claim.gold })
		end
		for _, skinId in claim.skins do
			WardrobeService.tellFound(player, skinId)
		end
	else
		log:info(("%s asked for step %s of the pass: %s"):format(player.Name, tostring(step), tostring(why)))
	end
	ProfileService.send(player)
end

function WardrobeService.Init() end

function WardrobeService.Start()
	backpackEvent = Net.getEvent("BackpackEvent")
	Net.getEvent("RequestWearSkin").OnServerEvent:Connect(onWear)
	Net.getEvent("RequestWearTitle").OnServerEvent:Connect(onWearTitle)
	Net.getEvent("RequestClaimPass").OnServerEvent:Connect(onClaimPass)

	-- what is worn is told as soon as the profile has loaded
	local function ready(player: Player)
		task.spawn(function()
			local waited = 0
			while not DataService.get(player) and waited < 20 and player.Parent do
				task.wait(0.25)
				waited += 0.25
			end
			if player.Parent and DataService.get(player) then
				publishAll(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(ready)
	for _, player in Players:GetPlayers() do
		ready(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
	end)
	log:info("ready")
end

return WardrobeService
