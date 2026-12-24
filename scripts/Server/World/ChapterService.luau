--!strict
--[[
	ChapterService
	Plays a CHAPTER (an ordered list of mission ids, from `configs/Chapters.luau`) by
	feeding its missions to the MissionRuntimeService one after another. This is the
	thin driver that replaced the old hardcoded Chapter 1 slice — Chapter 1 is now
	pure data.

	In the Forgotten Lands it auto-starts the configured chapter once a player is
	present (dev flow, no Hub teleport yet). Later the Hub/teleport path will pass the
	chapter/mission via teleport data instead of a config default.

	Place: Forgotten Lands ONLY (Server/World). Phase: Missions.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local GameService = require(Server.Services.GameService)
local MissionRuntimeService = require(script.Parent.MissionRuntimeService)
local IntroService = require(script.Parent.IntroService)
local RunSettlement = require(script.Parent.RunSettlement)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local ChapterService = {}

ChapterService.Name = "ChapterService"

local log = Logger.new("ChapterService")

-- Seconds to let a joining player's client load before the first mission starts.
local START_DELAY = 2

local activeChapterId: string? = nil
local lastChapterId: string? = nil -- the chapter to retry after a run-over (Play Again)
local missionQueue: { string } = {}
local resuming = false -- the next mission goes on in the same castle (DeathService.beginRun)

local function startNextMission()
	local missionId = table.remove(missionQueue, 1)
	if not missionId then
		log:info("chapter complete: " .. tostring(activeChapterId))
		activeChapterId = nil
		return
	end
	local resumed = resuming
	resuming = false
	MissionRuntimeService.startMission(missionId, Players:GetPlayers(), function(completed)
		if completed then
			task.wait(START_DELAY)
			startNextMission()
		else
			-- Run-over: HALT. RunSettlement closes the screen, asks who rides again and sends everybody on; the
			-- chapter is remembered in case that road is shut (below).
			log:info("mission failed; chapter halted: " .. tostring(activeChapterId))
			lastChapterId = activeChapterId
			activeChapterId = nil
		end
	end, resumed)
end

-- Starts a chapter by id (its missions play in order).
function ChapterService.startChapter(chapterId: string)
	if activeChapterId then
		log:warn("a chapter is already active: " .. tostring(activeChapterId))
		return
	end
	local chapters = Config.get("Chapters")
	local chapter = chapters[chapterId]
	if not chapter then
		log:warn("unknown chapter: " .. tostring(chapterId))
		return
	end
	activeChapterId = chapterId
	missionQueue = table.clone(chapter.missions)
	log:info("starting chapter: " .. chapterId)
	startNextMission()
end

function ChapterService.Init() end

function ChapterService.Start()
	local settings = Config.get("Settings")
	if settings.FeatureFlags.EnableCampaign ~= true then
		log:info("disabled (FeatureFlags.EnableCampaign = false)")
		return
	end
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		log:info("not the Forgotten Lands place; campaign inactive")
		return
	end

	local startChapter: string = (settings.Campaign and settings.Campaign.StartChapter) or "chapter_one"

	local function tryStart()
		if activeChapterId or MissionRuntimeService.isBusy() then
			return
		end
		if #Players:GetPlayers() > 0 then
			ChapterService.startChapter(startChapter)
		end
	end

	-- Nothing starts while the party is still on the hill watching the castle:
	-- the arrival scene (IntroService) goes first, then the run.
	IntroService.whenFinished(function()
		Players.PlayerAdded:Connect(function()
			task.wait(START_DELAY)
			tryStart()
		end)
		if #Players:GetPlayers() > 0 then
			task.delay(START_DELAY, tryStart)
		end
	end)

	-- The road was shut (a test in Studio, or Roblox could not move the party): nobody is left lying in the dark. The
	-- run goes on in the same castle, from the last camp.
	RunSettlement.onStranded(function(outcome: string)
		if outcome == "wiped" and not activeChapterId and lastChapterId then
			local chapter = lastChapterId
			lastChapterId = nil
			resuming = true
			log:info("no way out of this server: the run goes on from the last camp")
			ChapterService.startChapter(chapter)
		end
	end)

	log:info("ready")
end

return ChapterService
