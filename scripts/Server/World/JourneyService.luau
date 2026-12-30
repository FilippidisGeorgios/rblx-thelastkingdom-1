--!strict
--[[
	JourneyService (2026-12-30)
	Where in the castle a run begins, and how far each player has ever come (docs/plans/NewMap.md, "The train remembers").

	  IT REMEMBERS   when a camp is lit everybody in the run has reached it: written into their profile (`journey.far`,
	                 Domain/Journey) and saved.
	  IT BEGINS      a party that called for a later camp in the wagon (the teleport data's `startAt`; checked here against what
	                 the best of them has really reached) does not stand on the hill: the gates behind that camp are up, its
	                 fire burns, and they wake at it. World/IntroService asks `beginning` when the last of them has loaded, and
	                 calls `wake`.
	  A LOST RUN     that is ridden again begins at the last camp of the lost one (`last`, World/RunSettlement).
	  A TESTER       (World/TestModeService) writes /go 4 in the chat and stands at the camp before the fourth place.

	Areas that were passed over are not "cleared": nobody is paid for them, nothing in them ever begins.

	Place: Forgotten Lands ONLY (Server/World), booted by the Loader.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local Journey = require(Server.Domain.Journey)
local DataService = require(Server.Services.DataService)
local GameService = require(Server.Services.GameService)
local SaveService = require(Server.Services.SaveService)
local TeleportService = require(Server.Services.TeleportService)
local AreaService = require(script.Parent.AreaService)
local CampService = require(script.Parent.CampService)
local LanternService = require(script.Parent.LanternService)
local TestModeService = require(script.Parent.TestModeService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local JourneyService = {}

JourneyService.Name = "JourneyService"

local log = Logger.new("JourneyService")

local begun = 0 -- the camp this run began at (0: the road)
local reached = 0 -- the last camp of this run
local wakes: CFrame? = nil -- where those who began at a camp stand

-- The lantern is given on a table of the Catacombs (area 4): whoever begins behind them has it.
local LANTERN_FROM = 4

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function remember(player: Player, camp: number)
	local profile: any = DataService.get(player)
	if profile and Journey.reach(profile.journey, camp) then
		SaveService.save(player)
	end
end

-- Where this party is to begin: 0 is the road (the scene on the hill, the first gate).
function JourneyService.beginning(): number
	local asked: any, far = nil, 0
	for _, player in Players:GetPlayers() do
		local ok, data = pcall(TeleportService.getArrivingData, player)
		if ok and typeof(data) == "table" and type(data.startAt) == "number" then
			asked = math.max(asked or 0, data.startAt)
		end
		local profile: any = DataService.get(player)
		if profile and profile.journey then
			far = math.max(far, profile.journey.far)
		end
	end
	return Journey.begin(Config.get("Places").List, asked, far)
end

local function stand(player: Player, index: number, at: CFrame)
	local root = rootOf(player)
	if not (root and player.Character) then
		return
	end
	local angle = (index - 1) * (math.pi * 2 / 7)
	local offset = if index == 1 then Vector3.zero else Vector3.new(math.cos(angle) * 4, 0, math.sin(angle) * 4)
	pcall(function()
		player:RequestStreamAroundAsync(at.Position, 6)
	end)
	player.Character:SetAttribute("ScenePose", nil)
	player.Character:PivotTo(at + offset)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = false
end

--[[
	Everybody wakes at the camp in the gate of area `camp`: what lies behind it is open, and nothing in it begins any more.
	`giveBack`: what else has to be done to a body that was held (IntroService: the weapon it had to put away).
]]
function JourneyService.wake(camp: number, players: { Player }, giveBack: ((Player) -> ())?)
	begun, reached = camp, math.max(reached, camp)
	AreaService.passOver(camp)
	local at = CampService.begin(camp)
	wakes = at
	local left = 0
	for i, player in players do
		left += 1
		task.spawn(function()
			stand(player, i, at)
			if giveBack then
				giveBack(player)
			end
			if camp >= LANTERN_FROM then
				LanternService.give(player)
			end
			left -= 1
		end)
	end
	local waited = 0
	while left > 0 and waited < 8 do
		waited += task.wait(0.1)
	end
	log:info(("the run begins at camp %d, for %d player(s)"):format(camp, #players))
end

-- The camp a lost run is ridden again from.
function JourneyService.last(): number
	return reached
end

function JourneyService.begunAt(): number
	return begun
end

--==========================================================================
function JourneyService.Init() end

function JourneyService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end
	AreaService.onCleared(function(index: number)
		if not AreaService.gateModel(index) then
			return -- (the yards have a gate for both their numbers; the last place has none)
		end
		reached = math.max(reached, index)
		for _, player in Players:GetPlayers() do
			task.spawn(remember, player, index)
		end
	end)

	-- one who comes in late, when the others began at a camp: to them, not to the road
	Players.PlayerAdded:Connect(function(player: Player)
		local at = wakes
		if not at then
			return
		end
		local waited = 0
		while player.Parent and not rootOf(player) and waited < 20 do
			waited += task.wait(0.2)
		end
		stand(player, 2, at)
		if begun >= LANTERN_FROM then
			LanternService.give(player)
		end
	end)

	TestModeService.onGo(function(player: Player, place: number)
		local list = Config.get("Places").List
		local to = list[math.clamp(math.floor(place), 1, #list)]
		if to.after > 0 then
			JourneyService.wake(to.after, { player })
		end
	end)
	log:info("ready")
end

return JourneyService
