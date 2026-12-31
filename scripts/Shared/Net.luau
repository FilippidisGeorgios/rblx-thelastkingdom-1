--!strict
--[[
	Net
	Central registry and factory for networking objects (RemoteEvents /
	RemoteFunctions). This is the single contract shared by client and server so
	remotes are never created ad-hoc or looked up by hard-coded path.

	How it works:
		- Remotes are DECLARED by name in the lists below.
		- On the server, the declared remotes are created under a single
		  ReplicatedStorage.Remotes folder at require time.
		- Client and server both fetch a remote via `Net.getEvent(name)` /
		  `Net.getFunction(name)`, which resolves it from that folder.

	A remote name is declared only when a feature needs one (and only here). The
	server validates every incoming call — clients send intent, the server decides.
	The first remotes belong to the combat vertical slice.

	Location: ReplicatedStorage.Shared.Net
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IS_SERVER = RunService:IsServer()
local FOLDER_NAME = "Remotes"

-- Declare remote names here as the architecture grows.
local EVENT_NAMES: { string } = {
	"RequestMeleeAttack", -- client -> server: melee swing intent (server-validated)
	"CombatEvent", -- server -> client: combat outcome notifications (hit feedback)
	"MissionEvent", -- server -> client: mission/objective feed (start / objective / progress / complete / narrative)
	"DeathEvent", -- server -> client: death state (downed / choices / revived / left / wiped)
	"RequestDeathChoice", -- client -> server: a downed player's choice (Lobby / Revive / Wait)
	"RequestPlayAgain", -- client -> server: retry the chapter after a run-over (Play Again)
	"TrainEvent", -- server -> client: hub departure feed (prompt / status / aboard / departing)
	"RequestTrainBoard", -- client -> server: call a party of N, or take a seat in the one forming
	"RequestTrainLeave", -- client -> server: step off the train before it departs
	"RequestTrainDepart", -- client -> server: the party leader leaves early, skipping the countdown
	"InteractionEvent", -- server -> client: entered / left a lobby interaction point (NPC, chest, …)
	"ForgeEvent", -- server -> client: the blacksmith's stock, gold and upgrade results
	"RequestForgeState", -- client -> server: open the forge / refresh it
	"RequestForgeUpgrade", -- client -> server: buy the next level of one weapon
	"AreaEvent", -- server -> client: which chamber you are in, and whether its gate is shut
	"ObjectiveHint", -- server -> client: the one line at the top saying what to do now
	"RequestToggleWeapon", -- client -> server: draw the weapon, or put it away
	"WeaponState", -- (not sent any more: who holds what is the character's `Weapon` / `WeaponDrawn` attributes)
	"IntroEvent", -- server -> client: the arrival scene (start / votes / end / arrived)
	"RequestIntroSkip", -- client -> server: this player votes to skip the arrival scene
	"DocumentEvent", -- server -> client: open a parchment (a recipe, a letter, a burial roll) for one player
	"BackpackEvent", -- server -> client: the run backpack (set) and what was just picked up (gain)
	"EndingEvent", -- server -> client: the end of the run: the screen closes on a title and a few lines
	"CampEvent", -- server -> client: the camp bench opens (recipes and what can be made) / updates
	"RequestCraft", -- client -> server: make recipe `id` at the camp bench
	"ChapelEvent", -- server -> client: the Hub chapel's state (the Tithe, the Reliquary, the Altar, the Journal)
	"RequestChapel", -- client -> server: { action = "state"|"tithe"|"charm"|"forge"|"offer", id = string? }
	"CharmEvent", -- server -> client: a worn charm just did something { kind = "cue", charm, title, line }
	"RequestProfile", -- client -> server: "my muster roll" (no arguments: you can only ask for your own)
	"ProfileEvent", -- server -> client: { kind = "card", card = PlayerCard } or { kind = "unavailable" }
	"RequestSettings", -- client -> server: { graphics = "Low"|"Medium"|"High"|"Ultra"?, shadows = boolean?, fov = number?, headBob = boolean?, crouchHold = boolean?, volume = number?, showFps = boolean? } (checked by Shared/PlayerSettings)
	"RequestInventory", -- client -> server: "my inventory" (the Hub fills the left-hand panel with the stash and the road's prizes)
	"RequestWearSkin", -- client -> server: the id of the skin to put on its weapon (Services/WardrobeService: only one you own)
	"RequestClaimPass", -- client -> server: the step of the battle pass to take (Domain/Pass decides)
	"RequestWearTitle", -- client -> server: the title to show under your name ("" for none)
	"RequestShield", -- client -> server: { action = "take" } (arm or back) or { action = "guard", on = boolean }
	"ShieldEvent", -- server -> client: { kind = "blocked", amount, by } / { kind = "broken" } (your own shield)
	"RequestClaimPrize", -- client -> server: the level of the road's prize to take (Domain/Prizes decides if it may be taken)
	"ClientReady", -- client -> server: this player's loading screen has gone (the world is drawn); the arrival scene waits for it
	"RequestCrouch", -- client -> server: a boolean, duck down (true) or stand up (false); the server checks there is room to stand
	"RequestRun", -- client -> server: a boolean, Shift held (true) or let go (false); the server runs the stamina (Services/MovementService)
	"RequestRoll", -- client -> server: a Vector3, the way to roll (flat); the server spends the stamina and tells everyone to draw it
	"RequestSelectWeapon", -- client -> server: a number, the place on the weapon bar to take in hand (0 = put it away)
	"WeaponBar", -- server -> client: { weapons = { { id, name, kind } }, selected = number, drawn = boolean } (your own bar)
	"RequestBow", -- client -> server: { kind = "draw" | "loose" | "cancel", aim = Vector3? } (World/RangedCombatService decides)
	"RequestPractice", -- client -> server: the Hub's practice yard: ("use", look) with what you took off the rack, or ("back")
	"PracticeEvent", -- server -> client: { kind = "hit", by, man, at, way, weight } or { kind = "bolt", by, from, to, way, stuck, man? }
	"OpeningOver", -- client -> server: the opening film is over (true: seen to its end), the stage can be taken away (Hub/OpeningService)
	"AlbumEvent", -- server -> client: { kind = "places", image, places } the pictures of this run (yours only) / { kind = "found", place, picture } / { kind = "open", view } the album in the lobby
	"RequestAlbum", -- client -> server: { action = "take", place = number } (castle) / { action = "ready" } or { action = "watch", id } / { action = "over", id } / { action = "close" } (lobby)
	"CaughtEvent", -- server -> client: { kind = "doctor"|"huntsman", by = Model, seconds } one of the two that cannot be killed has you
	"RequestLanternCover", -- client -> server: a boolean, pull the cover over the lantern (true) or off it (false)
	"RequestLanternBelt", -- client -> server: a boolean, hang the lantern on the belt (true) or take it in the hand (false)
	"LakeEvent", -- server -> client: the Drowned Yards: { kind = "wash", push = Vector3, seconds } a wave takes you off your feet / { kind = "wave", at, toward } it goes over a ledge / { kind = "splash", at, size } / { kind = "strike", float } a float is struck from below / { kind = "plank", … }
	"PitEvent", -- server -> client: the Great Pit: { kind = "shatter", at, size } a stone goes to pieces / { kind = "blast", at } the powder / { kind = "blow", beat } something struck you on the ride
	"RequestPit", -- client -> server: { kind = "push", on = boolean } I walk against the cart (said again while I do) / { kind = "press" } E, once more, while I am stone
	"FrightEvent", -- client -> server: the name of a fright that has just come (World/FrightService counts them, so that a second visit is another) / server -> client: { name, at, friend, role } one that two friends have together
}

-- Things sent many times a second where only the newest matters (a lost one is not sent again).
local UNRELIABLE_NAMES: { string } = {
	"LookSync", -- client -> server: (pitch degrees); server -> the other clients: (userId, pitch degrees). Where a head looks.
}
local FUNCTION_NAMES: { string } = {}

local Net = {}

local function getFolder(): Instance?
	if IS_SERVER then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
		return folder
	end
	return ReplicatedStorage:FindFirstChild(FOLDER_NAME)
end

-- Build declared remotes on the server. Skipped entirely when nothing is
-- declared, so Phase 1 creates no instances at all.
if IS_SERVER and (#EVENT_NAMES > 0 or #FUNCTION_NAMES > 0 or #UNRELIABLE_NAMES > 0) then
	local folder = getFolder()
	if folder then
		for _, name in EVENT_NAMES do
			if not folder:FindFirstChild(name) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = name
				remote.Parent = folder
			end
		end
		for _, name in FUNCTION_NAMES do
			if not folder:FindFirstChild(name) then
				local remote = Instance.new("RemoteFunction")
				remote.Name = name
				remote.Parent = folder
			end
		end
		for _, name in UNRELIABLE_NAMES do
			if not folder:FindFirstChild(name) then
				local remote = Instance.new("UnreliableRemoteEvent")
				remote.Name = name
				remote.Parent = folder
			end
		end
	end
end

-- Resolves the Remotes folder. On the server it exists (created above); on the
-- client it may not have replicated yet, so we wait for it.
local function resolveFolder(): Instance
	if IS_SERVER then
		local folder = getFolder()
		assert(folder, "Remotes folder is not available")
		return folder
	end
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 10)
	assert(folder, "Remotes folder did not replicate")
	return folder
end

function Net.getEvent(name: string): RemoteEvent
	local remote = resolveFolder():WaitForChild(name, 10)
	assert(remote and remote:IsA("RemoteEvent"), "Missing RemoteEvent: " .. name)
	return remote
end

-- An event for things sent many times a second (a look, a position): a lost one is never sent again.
function Net.getUnreliable(name: string): UnreliableRemoteEvent
	local remote = resolveFolder():WaitForChild(name, 10)
	assert(remote and remote:IsA("UnreliableRemoteEvent"), "Missing UnreliableRemoteEvent: " .. name)
	return remote
end

function Net.getFunction(name: string): RemoteFunction
	local remote = resolveFolder():WaitForChild(name, 10)
	assert(remote and remote:IsA("RemoteFunction"), "Missing RemoteFunction: " .. name)
	return remote
end

return Net
