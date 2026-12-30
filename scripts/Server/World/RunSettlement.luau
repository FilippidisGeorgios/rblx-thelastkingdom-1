--!strict
--[[
	RunSettlement
	The end of a run, settled (docs/systems/Spoils.md §7): what each player carried
	out of the castle is banked into their profile, the pack is emptied, the profile
	is saved, a card closes the screen with what they brought home, and a few seconds
	later the party is sent back to the Hub.

	  WON    (Trial/Exit, when the whole party stands in the light at the top of the
	         keep) every banked thing in the pack goes to the profile: gold becomes
	         currency, the rest the stash. (The prisoner who paid 5% on top is retired
	         since 2026-12-27, configs/RetiredTrials; the rule stays for whoever is
	         one day brought home alive.)
	  WIPED  (DeathService.onRunOver, nobody left standing) the castle keeps three
	         quarters of the gold; the star shards and the pages come home all the
	         same; no bonus.

	  LEFT   (DeathService.onLeft, one of several who went down and would not wait) the
	         same as wiped, for that player alone; the others go on.

	WHO RIDES AGAIN (2026-12-24). A castle that has been walked through cannot be put back,
	so another try is another castle: after the card of a lost run each player is asked
	(`RequestPlayAgain`), and those who say so are sent TOGETHER to a fresh Forgotten Lands
	with the same difficulty, where they wake at the last camp of the lost one (World/JourneyService); the others go to the
	lobby. When Roblox cannot move them (a
	test in Studio) the card lifts and `onStranded` is told (ChapterService goes on from
	the last camp).

	It happens ONCE per run: a run is a server's life (the party arrives in a fresh
	Forgotten Lands and leaves it). Only a run that goes on in the same server re-arms it
	(and cancels the way home still pending from the last one).

	The rules are the pure `Domain/Settlement` (spec-tested); this owns the players,
	the saving, the card (`EndingEvent`, one payload per player: it is their own
	ledger) and the way home.

	Place: Forgotten Lands ONLY (Server/World). Phase: Spoils.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local Settlement = require(Server.Domain.Settlement)
local RunXp = require(Server.Domain.RunXp)
local Mvp = require(Server.Domain.Mvp)
local PlayerStats = require(Server.Domain.PlayerStats)
local PlayerCard = require(Server.Domain.PlayerCard)
local SkinRules = require(Server.Domain.Skins)
local DataService = require(Server.Services.DataService)
local GameService = require(Server.Services.GameService)
local SaveService = require(Server.Services.SaveService)
local TeleportService = require(Server.Services.TeleportService)
local WardrobeService = require(Server.Services.WardrobeService)
local RewardService = require(Server.Services.RewardService)
local BackpackService = require(script.Parent.BackpackService)
local RunStatsService = require(script.Parent.RunStatsService)
local RunDifficultyService = require(script.Parent.RunDifficultyService)
local AlbumService = require(script.Parent.AlbumService)
local DeathService = require(script.Parent.DeathService)
local RunModService = require(script.Parent.RunModService)
local JourneyService = require(script.Parent.JourneyService)
local Net = require(ReplicatedStorage.Shared.Net)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local RunSettlement = {}

RunSettlement.Name = "RunSettlement"

local log = Logger.new("RunSettlement")

-- Seconds the party is left to read the end of the card, before the way home.
local READ_AFTER = 6

-- Seconds a lost party has to say whether it rides again, once the card has been read.
local CHOICE_SECONDS = 20

local settled = false
local runNumber = 0
local settledAlone: { [Player]: boolean } = {} -- who left early and has been paid already
local again: { [Player]: boolean } = {} -- who rides again (true) or goes home (false); nil: has not said
local strandedHandlers: { (outcome: string, players: { Player }) -> () } = {}

local function ledgerLines(ledger: Settlement.Ledger, prisonerAlive: boolean): { string }
	local items = Config.get("Items")
	local lines: { string } = {}
	if ledger.outcome == "won" then
		local text = ("Gold carried out: %d"):format(ledger.gold)
		if ledger.bonusGold > 0 then
			text ..= (" (+%d: the prisoner lived)"):format(ledger.bonusGold)
		end
		table.insert(lines, text)
	else
		table.insert(lines, ("Gold kept: %d of %d"):format(ledger.gold, ledger.gold + ledger.lostGold))
	end
	if ledger.xp and ledger.xp > 0 then
		local text = ("Experience: +%d"):format(ledger.xp)
		if (ledger.levelsGained or 0) > 0 and ledger.level then
			local titles = Config.get("Profile").Titles
			text ..= ("  (level %d, %s)"):format(ledger.level, PlayerCard.titleFor(ledger.level, titles))
		end
		table.insert(lines, text)
	end
	local pictures = ledger.pictures or 0
	if pictures > 0 then
		table.insert(lines, if pictures == 1 then "One old picture, for your album in the lobby" else ("%d old pictures, for your album in the lobby"):format(pictures))
	end
	-- how hard the run was, when it was harder than the bare numbers (the train showed the same figure)
	local run = RunDifficultyService.get()
	if run and run.total >= 1 then
		table.insert(lines, ("Danger of the run: +%d  (%s)"):format(math.floor(run.total + 0.5), run.tier))
	end
	local names: { string } = {}
	for itemId in ledger.items do
		table.insert(names, itemId)
	end
	table.sort(names)
	for _, itemId in names do
		local def = items[itemId]
		table.insert(lines, ("%s x%d"):format(if def then def.DisplayName else itemId, ledger.items[itemId]))
	end
	return lines
end

--[[
	The roll of honour for a won run: everyone who went up the keep, best first (Domain/Mvp). What the card needs
	of each: who, their place, the quiet line under the name, the bar's length, and whether they carry the laurel.
]]
local function honourRoll(group: { Player }): { any }
	local entries: { Mvp.Entry } = {}
	for _, player in group do
		if player.Parent then
			local snap = RunStatsService.snapshot(player)
			table.insert(entries, {
				userId = player.UserId,
				name = player.DisplayName,
				kills = snap.kills,
				damage = snap.damage,
				assists = snap.assists,
				revives = snap.revives,
			})
		end
	end
	local rows: { any } = {}
	for _, row in Mvp.rank(entries, Config.get("Experience").Mvp) do
		table.insert(rows, { userId = row.userId, name = row.name, rank = row.rank, line = row.line, share = row.share, mvp = row.mvp })
	end
	return rows
end

-- The card for one player.
local function cardFor(outcome: string, ledger: Settlement.Ledger, prisonerAlive: boolean, honour: { any }?): any
	if outcome == "won" then
		return {
			mvp = honour,
			title = "The Last Kingdom",
			subtitle = "Book One: the Return",
			lines = {
				"The King kneels, and the bells are quiet.",
				"You came back, after forty years.",
			},
			ledgerTitle = "You carry home",
			ledger = ledgerLines(ledger, prisonerAlive),
			footer = "To be continued",
		}
	end
	if outcome == "left" then
		return {
			title = "You Turned Back",
			subtitle = "The others go on",
			lines = {
				"The castle keeps three quarters of your gold. Stars, pages and pictures come home with you.",
			},
			ledgerTitle = "You carry home",
			ledger = ledgerLines(ledger, prisonerAlive),
			footer = "The train is waiting",
		}
	end
	return {
		choose = CHOICE_SECONDS, -- ride again, or home (UI/EndingUi asks when the card is done)
		title = "The Run Is Over",
		subtitle = "The castle keeps what it keeps",
		lines = {
			"The party is down, and nobody is left to lift it.",
			"The castle keeps three quarters of your gold. Stars, pages and pictures come home with you.",
		},
		ledgerTitle = "You carry home",
		ledger = ledgerLines(ledger, prisonerAlive),
		footer = "The train is waiting",
	}
end

--[[
	How long the card plays on the client (UI/EndingUi's timeline: the title, each line held for
	its length, the ledger, the footer). The party is sent home only after it has finished.
]]
local function cardSeconds(card: any): number
	local t = 3 + (if card.subtitle then 1.2 else 0) + 4 + 2
	for _, text in card.lines do
		t += math.max(3.6, #text / 14) + 1.6
	end
	if #card.ledger > 0 then
		t += math.clamp(#card.ledger * 0.9, 5, 14) + 1.4
	end
	-- the roll of honour (UI/EndingUi holds it for this long, then lets it go)
	if card.mvp and #card.mvp > 0 then
		t += math.clamp(#card.mvp * 0.9 + 4, 6, 13) + 2.8
	end
	return t + 2.6
end

-- What `player` carried out is banked, what they did is counted, and it is saved. Returns their ledger.
local function bank(player: Player, outcome: Settlement.Outcome): Settlement.Ledger
	local loot = Config.get("Loot").Rules
	local rules: Settlement.Rules = { keepFraction = loot.WipeKeepsGold, bonus = loot.PrisonerGoldBonus }
	local prisonerAlive = RunModService.getFlag("prisonerAlive") == true
	local ledger = Settlement.compute(BackpackService.get(player), outcome, rules, prisonerAlive)
	local profile = DataService.get(player)
	if profile then
		Settlement.apply(profile :: any, ledger)
		-- what the run was worth in experience, and what they did in it (World/RunStatsService)
		local snap = RunStatsService.snapshot(player)
		local xp = RunXp.compute({
			kills = snap.kills,
			cleared = snap.cleared,
			deeds = snap.deeds,
			damage = snap.damage,
			assists = snap.assists,
			revives = snap.revives,
			activeSeconds = snap.activeSeconds,
		}, outcome, Config.get("Experience").Sources)
		local paid = RewardService.applyTo(player, { xp = xp.total })
		ledger.xp = xp.total
		ledger.level = (profile :: any).level
		ledger.levelsGained = if paid then paid.levelsGained else 0
		PlayerStats.addRun((profile :: any).stats, snap, outcome, ledger.gold + ledger.bonusGold, xp.total)
		-- the skin that is found when the King kneels (configs/Skins)
		if outcome == "won" then
			for _, skinId in SkinRules.foundInVictory(Config.get("Skins")) do
				WardrobeService.give(player, skinId)
			end
		end
		SaveService.save(player)
	else
		log:warn(player.Name .. " has no profile: nothing was banked")
	end
	ledger.pictures = AlbumService.found(player)
	BackpackService.reset(player)
	local kinds = 0
	for _ in ledger.items do
		kinds += 1
	end
	log:info(("%s: %s, %d gold + %d bonus, %d kinds of thing"):format(player.Name, outcome, ledger.gold, ledger.bonusGold, kinds))
	return ledger
end

local function here(players: { Player }): { Player }
	local out: { Player } = {}
	for _, player in players do
		if player.Parent then
			table.insert(out, player)
		end
	end
	return out
end

-- The road is shut for these players: the card lifts, and whoever listens gets the game going again.
local function strand(players: { Player }, outcome: string)
	if #players == 0 then
		return
	end
	log:warn("the party could not be moved out of this server")
	local event = Net.getEvent("EndingEvent")
	for _, handler in strandedHandlers do
		task.spawn(handler, outcome, players)
	end
	for _, player in players do
		event:FireClient(player, { release = true })
		if outcome == "left" then
			settledAlone[player] = nil
			DeathService.putBack(player)
		end
	end
end

-- Roblox may take the order and still not move them (the move fails on the player's own machine): whoever is here
-- after this long was not moved.
local MOVED_BY = 45

local function moved(players: { Player }, outcome: string, ok: boolean)
	if not ok then
		strand(here(players), outcome)
		return
	end
	local thisRun = runNumber
	task.delay(MOVED_BY, function()
		if thisRun == runNumber then
			strand(here(players), outcome)
		end
	end)
end

local function goHome(players: { Player }, outcome: string)
	if #players > 0 then
		local ok, sent = pcall(TeleportService.returnToHub, players, { outcome = outcome })
		moved(players, outcome, ok and sent)
	end
end

-- Those who ride again, together, into a fresh castle with the difficulty they had.
local function rideAgain(players: { Player }, outcome: string)
	if #players == 0 then
		return
	end
	local ids: { number } = {}
	local was: any = nil
	for _, player in players do
		table.insert(ids, player.UserId)
		local ok, data = pcall(TeleportService.getArrivingData, player)
		if not was and ok and typeof(data) == "table" then
			was = data
		end
	end
	local settings = Config.get("Settings")
	local missionId = if was and typeof(was.missionId) == "string" then was.missionId else "chapter_one_return"
	local data = TeleportService.buildOutboundData(("again_%d"):format(os.time()), missionId, ids, {
		chapterId = if was and typeof(was.chapterId) == "string" then was.chapterId else settings.Campaign.StartChapter,
		difficulty = if was and typeof(was.difficulty) == "string" then was.difficulty else nil,
		startAt = JourneyService.last(),
	})
	local ok, sent = pcall(TeleportService.teleportPartyToWorld, players, data)
	moved(players, outcome, ok and sent)
end

--[[
	Settles the run. `players` defaults to everyone in the server. Returns the ledger of
	each player (for a test), or nil when it was already settled.
]]
function RunSettlement.finish(outcome: Settlement.Outcome, players: { Player }?): { [Player]: Settlement.Ledger }?
	if settled then
		return nil
	end
	settled = true

	table.clear(again)

	local group = players or Players:GetPlayers()
	local prisonerAlive = RunModService.getFlag("prisonerAlive") == true
	local event = Net.getEvent("EndingEvent")
	local out: { [Player]: Settlement.Ledger } = {}
	local cardTime = 0
	-- the roll of honour belongs to a victory ("everyone who went up the keep"), and is the same card for everyone
	local honour = if outcome == "won" then honourRoll(group) else nil

	for _, player in group do
		if player.Parent and not settledAlone[player] then
			local ledger = bank(player, outcome)
			out[player] = ledger
			local card = cardFor(outcome, ledger, prisonerAlive, honour)
			cardTime = math.max(cardTime, cardSeconds(card))
			event:FireClient(player, card)
		end
	end

	RunModService.setFlag("runOutcome", outcome)
	local thisRun = runNumber
	task.spawn(function()
		task.wait(cardTime)
		if outcome == "won" then
			task.wait(READ_AFTER)
		else
			-- wait for everybody's word, or the end of the time they have
			local waited = 0
			while waited < CHOICE_SECONDS do
				local open = false
				for player in out do
					if player.Parent and again[player] == nil then
						open = true
					end
				end
				if not open then
					break
				end
				waited += task.wait(0.25)
			end
		end
		if thisRun ~= runNumber then
			return -- a run has begun again in between: nobody is sent away from it
		end
		local ride: { Player }, home: { Player } = {}, {}
		for player in out do
			if player.Parent then
				table.insert(if again[player] then ride else home, player)
			end
		end
		task.spawn(goHome, home, outcome)
		rideAgain(ride, outcome)
	end)
	return out
end

-- One who went down and will not wait, while others of the party still stand: paid alone and sent home alone.
function RunSettlement.leave(player: Player)
	if settled or settledAlone[player] or not player.Parent then
		return
	end
	settledAlone[player] = true
	local card = cardFor("left", bank(player, "wiped"), false, nil)
	Net.getEvent("EndingEvent"):FireClient(player, card)
	task.wait(cardSeconds(card) + READ_AFTER)
	if player.Parent then
		goHome({ player }, "left")
	end
	-- (goHome tells `strand` when it could not)
end

-- Called (outcome, players) when Roblox could not move a party whose run is over.
function RunSettlement.onStranded(handler: (outcome: string, players: { Player }) -> ())
	table.insert(strandedHandlers, handler)
end

function RunSettlement.isSettled(): boolean
	return settled
end

function RunSettlement.Init() end

function RunSettlement.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end
	DeathService.onRunOver(function(players: { Player })
		RunSettlement.finish("wiped", players)
	end)
	-- a run begins (the first, or a Play Again): the last one's settlement is behind us
	DeathService.onRunBegin(function()
		settled = false
		table.clear(settledAlone)
		runNumber += 1
	end)
	DeathService.onLeft(RunSettlement.leave)
	Net.getEvent("RequestPlayAgain").OnServerEvent:Connect(function(player: Player, ride: any)
		if settled and again[player] == nil then
			again[player] = ride == true
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		settledAlone[player] = nil
		again[player] = nil
	end)
	log:info("ready")
end

return RunSettlement
