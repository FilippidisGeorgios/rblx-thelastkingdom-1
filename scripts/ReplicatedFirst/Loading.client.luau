--!strict
--[[
	Loading
	Puts the loading screen up on the first frame (ReplicatedFirst.TitleScreen: black, then the candle, the road home, the
	castle) and loads the world behind it. When everything the player will stand in is here, the sword is bright to its
	point and the screen goes. No button.

	Roblox drops a player into the place the moment the server accepts them, before meshes, textures and terrain
	arrive, so without this they would watch the lobby assemble around them: grey trees popping in, ground
	appearing late, decorations arriving after the buildings they were meant to hide.

	WHAT THE BAR MEANS. It is the real work, in four parts, each with a share of the bar:
	  0 - 10 %   the game itself has loaded (the place, its lighting, its scripts)
	  10 - 80 %  every picture, mesh, sound and animation the world uses (found by looking through it, listed once
	             each, and fetched in batches several at a time, so progress is the true count of what is done)
	  80 - 95 %  the player's body exists, the ground round it has streamed in, and what came with them is fetched too
	  95 - 100 % the picture has drawn a couple of frames with the lighting on it
	WHO WAITS, AND FOR HOW LONG (2026-12-26, the developer: "until the player and all the assets have loaded well"). The
	screen stays as long as things keep arriving: only when NOTHING has come for 20 seconds is the rest not waited for,
	and never longer than three minutes in all (a slow connection must never be a locked one). At the gate of the
	Forgotten Lands the gate's own limits rule, because a whole party waits there. In the lobby the screen also stays a few
	seconds whatever happens, so that it can be read: longer for somebody who is here for the first time (MIN_SECONDS).

	WHICH PICTURE (2026-12-29): `leave` for whoever has just come to the lobby, `home` for whoever comes back to it from the
	castle, `road` in the castle. On a trip between the two places Roblox shows Client/UI/TeleportScreen, the same picture;
	that one is kept up here until this screen has drawn its own, so that nothing is seen to change.

	When it is done it sets the attribute `TLKLoaded` on ReplicatedFirst, which `Client/Controllers/LoadingController`
	turns into a message to the server ("this player is ready"): the arrival scene waits for it.

	THE GATE (2026-11-14, the developer). In the Forgotten Lands the server holds the whole party at a gate
	(Server/World/IntroService, attributes TLK_Gate* on ReplicatedStorage): at most 30 seconds for everyone to load, and
	once everyone is in, at most 7 more for the assets. This screen shows it (how many have loaded of the party, a count
	down), says "ready" as soon as THIS player has loaded, and stays up until the gate opens, so the whole party walks
	into the same first second of the scene. Assets still being fetched when it opens go on loading behind the scene.
	In the lobby there is no gate: the screen goes when this player is ready.

	THE OPENING (2026-12-26, docs/systems/Opening.md). In the lobby the server says whether this player is new (player
	attribute TLK_Opening). If so, the film is made ready behind this screen too (Client/Controllers/OpeningController,
	attribute TLKOpening here); then the screen gives way to the film's black (TLKOpeningGo), and `TLKScreenGone`, after
	which the eyes open and the lobby is heard, is set only when the film is over.

	Location: ReplicatedFirst.Loading (a LocalScript, runs before anything else)
]]

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TitleScreen = require(script.Parent.TitleScreen)

--==========================================================================
-- Tuning
--==========================================================================
local MIN_SECONDS = 5 -- the lobby: long enough to be read, even when everything is already on the machine
local NEW_SECONDS = 11 -- the same for a player who has never been here: the three lines, and what they must do
local CASTLE_PLACE = 128067046328959 -- the Forgotten Lands (Shared/Constants, which is not here yet on the first frame)
local STALL_SECONDS = 20 -- nothing has arrived for this long: what is left is not waited for
local BODY_SECONDS = 12 -- the longest to wait for the player's body to appear
local STREAM_SECONDS = 8 -- the longest to wait for the ground round it
local TOTAL_SECONDS = 180 -- the longest the whole screen may stay
local GATE_TOTAL_SECONDS = 75 -- the same where a party waits at a gate (it holds them 30 + 7 at most)
local GATE_LOOK_SECONDS = 4 -- how long to look for a gate before deciding there is none
local ASK_SECONDS = 25 -- how long to wait for the server to say whether the opening plays (it reads the profile first)
local FILM_SECONDS = 120 -- how long the opening may take to be made ready, and
local FILM_SILENT_SECONDS = 30 -- how long to wait for the first sign of it
local FILM_LENGTH_SECONDS = 90 -- longer than the film can last
local BATCH = 24 -- assets per request
local WORKERS = 6 -- requests in flight at once
local BODY_WIDE, BODY_HIGH, BODY_AWAY = 3.6, 8, 9 -- the dead held behind this screen: the room each one takes, and the nearest they stand (studs)
local BODY_LOOK_SECONDS = 20 -- how long to look for them (the lobby has none)
local MAX_ASSETS = 3000 -- a world with more than this is loaded for this long and no longer

ReplicatedFirst:RemoveDefaultLoadingScreen()

local startedAt = os.clock()
-- what Roblox has shown on the way here (nothing for somebody who has only just come)
local carried: Instance? = nil
pcall(function()
	carried = TeleportService:GetArrivingTeleportGui()
end)
local screen = TitleScreen.show(if game.PlaceId == CASTLE_PLACE then "road" elseif carried then "home" else "leave")
if carried and carried:IsA("ScreenGui") then
	local on = carried :: ScreenGui
	task.spawn(function()
		on.DisplayOrder = 1002
		on.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		local till = os.clock() + 8
		while not screen.drawn() and os.clock() < till do
			task.wait()
		end
		on:Destroy()
	end)
end
-- nothing here can be pressed: no arrow over the picture (Client/Controllers/ViewController decides about it afterwards)
UserInputService.MouseIconEnabled = false

--==========================================================================
-- Looking for what the world uses
--==========================================================================

-- Which property of which class names a file. Matching on the exact class name is the cheap way to look at tens
-- of thousands of instances.
local WHERE: { [string]: { string } } = {
	MeshPart = { "MeshId", "TextureID" },
	SpecialMesh = { "MeshId", "TextureId" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	ParticleEmitter = { "Texture" },
	Beam = { "Texture" },
	Trail = { "Texture" },
	ImageLabel = { "Image" },
	ImageButton = { "Image" },
	Animation = { "AnimationId" },
	Sound = { "SoundId" },
	Sky = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId" },
	Shirt = { "ShirtTemplate" },
	Pants = { "PantsTemplate" },
}

-- What is fetched is always the THING that uses a file, never the file's id: an id handed over as a string is fetched as
-- a picture, and a sound (found in the log 2026-11-03) or a mesh (2026-12-26: every mesh of the world, until then) is
-- refused, "Asset type does not match requested type".
type Want = Instance

local seen: { [string]: boolean } = {} -- (each file once, over all the times it is looked)

local function collect(roots: { Instance }): { Want }
	local list: { Want } = {}
	local looked = 0

	local function scan(root: Instance)
		for _, instance in root:GetDescendants() do
			local properties = WHERE[instance.ClassName]
			if properties then
				local new = false
				for _, property in properties do
					local ok, value = pcall(function()
						return (instance :: any)[property]
					end)
					-- local files ("rbxasset://...") are already on the machine; empty is nothing
					if ok and type(value) == "string" and value ~= "" and string.sub(value, 1, 11) ~= "rbxasset://" and not seen[value] then
						seen[value] = true
						new = true
					end
				end
				if new then
					table.insert(list, instance)
				end
			elseif instance.ClassName == "SurfaceAppearance" then
				-- (a game script may not read which pictures these are: once for each mesh and name)
				local on = instance.Parent
				local key = if on and on:IsA("MeshPart") then on.MeshId .. "|" .. on.Name .. "|" .. instance.Name else instance.Name
				if not seen[key] then
					seen[key] = true
					table.insert(list, instance)
				end
			end
			looked += 1
			if looked % 4000 == 0 then
				task.wait() -- never hold a frame for the whole world
			end
			if #list >= MAX_ASSETS then
				return
			end
		end
	end

	for _, root in roots do
		scan(root)
		if #list >= MAX_ASSETS then
			break
		end
	end
	return list
end

--==========================================================================
-- The work
--==========================================================================
local function gateState(): any
	return ReplicatedStorage:GetAttribute("TLK_GateState")
end

-- Fetches what `roots` use, moving the bar from `from` to `to`.
local function fetch(roots: { Instance }, from: number, to: number)
	local assets = collect(roots)
	local batches: { { Want } } = {}
	for first = 1, #assets, BATCH do
		table.insert(batches, table.move(assets, first, math.min(first + BATCH - 1, #assets), 1, {}))
	end
	-- the workers go on until everything is fetched, even after the screen has gone; the screen waits for them as long
	-- as something keeps arriving (a gate: until it opens)
	local nextBatch, done, running = 1, 0, 0
	local cameAt = os.clock()
	local function worker()
		running += 1
		while nextBatch <= #batches do
			local mine = nextBatch
			nextBatch += 1
			pcall(function()
				ContentProvider:PreloadAsync(batches[mine])
			end)
			done += 1
			cameAt = os.clock()
			screen.setProgress(from + (to - from) * done / #batches)
		end
		running -= 1
	end
	for _ = 1, math.min(WORKERS, #batches) do
		task.spawn(worker)
	end
	while running > 0 do
		local state = gateState()
		if state == "starting" or state == "open" then
			break -- the gate has opened: the rest loads behind the scene
		end
		if state == nil and os.clock() - cameAt > STALL_SECONDS then
			break
		end
		task.wait(0.1)
	end
	screen.setProgress(to)
end

--[[
	The dead, stood behind the curtain. PreloadAsync does not fetch the pictures of a SurfaceAppearance (tried 2026-12-26:
	given one, it says nothing was asked for), they come only when the thing is DRAWN; so the first of the dead a player
	met stood there white for some seconds. One of each body (ReplicatedStorage.TLK_Bodies, laid out by the server's
	EnemyService) is therefore held in front of the camera while this screen covers everything, and is gone before the
	screen is. They stand in as many rows as the screen needs, and only as far off as it takes for ALL of them to be in the
	picture: in one long row the ones at its ends were outside it, and stayed white (sixteen bodies, 2026-12-26).
	Answers with what takes them away again.
]]
local function standBodies(): () -> ()
	local held: { Model } = {}
	local alive = true
	local moving = RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local shape = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
		local open = 2 * math.tan(math.rad(camera.FieldOfView) / 2) * 0.94 -- the height of the picture, one stud from the eye
		local away, columns, rows = BODY_AWAY, 1, 1
		while away < 60 do
			columns, rows = math.floor(away * open * shape / BODY_WIDE), math.floor(away * open / BODY_HIGH)
			if columns * rows >= #held then
				break
			end
			away += 1
		end
		columns = math.clamp(columns, 1, math.max(1, #held))
		rows = math.ceil(#held / columns)
		for i, body in held do
			body.Parent = camera
			local across = ((i - 1) % columns - (columns - 1) / 2) * BODY_WIDE
			local up = ((rows - 1) / 2 - math.floor((i - 1) / columns)) * BODY_HIGH
			body:PivotTo(camera.CFrame * CFrame.new(across, up, -away) * CFrame.Angles(0, math.pi, 0))
		end
	end)
	task.spawn(function()
		local shelf = ReplicatedStorage:WaitForChild("TLK_Bodies", BODY_LOOK_SECONDS)
		for _, master in if shelf and alive then shelf:GetChildren() else {} do
			if master:IsA("Model") then
				local body = master:Clone()
				for _, part in body:GetDescendants() do
					if part:IsA("BasePart") then
						part.Anchored = true
						part.CanCollide = false
						part.CanQuery = false
						part.CanTouch = false
					end
				end
				table.insert(held, body)
			end
		end
	end)
	return function()
		alive = false
		moving:Disconnect()
		for _, body in held do
			body:Destroy()
		end
		table.clear(held)
	end
end

local function loadWorld()
	screen.setStatus("Opening the gates...")
	screen.setProgress(0.03)
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	screen.setProgress(0.1)

	-- the assets
	screen.setStatus("Raising the walls...")
	-- (the bodies of the dead before all else: a gate may open before the whole world has come, and a wall that gets its
	-- picture late is not noticed, but one of the dead standing there white is)
	local roots: { Instance } = { Workspace, Lighting, SoundService, ReplicatedStorage }
	local bodies = ReplicatedStorage:FindFirstChild("TLK_Bodies")
	if bodies then
		table.insert(roots, 1, bodies)
	end
	fetch(roots, 0.1, 0.8)

	-- the player's body and the ground it stands on
	screen.setStatus("Lighting the torches...")
	local player = Players.LocalPlayer
	local bodyDeadline = os.clock() + BODY_SECONDS
	local root: BasePart? = nil
	while os.clock() < bodyDeadline do
		local character = player.Character
		local part = character and character:FindFirstChild("HumanoidRootPart")
		if part and part:IsA("BasePart") then
			root = part
			break
		end
		task.wait(0.1)
	end
	if root then
		pcall(function()
			player:RequestStreamAroundAsync(root.Position, STREAM_SECONDS)
		end)
	end
	screen.setProgress(0.85)
	-- what came with the body and the ground, and what the play screen has drawn since
	local gui = player:FindFirstChildOfClass("PlayerGui")
	fetch(if gui then { Workspace :: Instance, gui } else { Workspace }, 0.85, 0.95)
	-- a couple of frames drawn with the light on them
	RunService.RenderStepped:Wait()
	RunService.RenderStepped:Wait()
end

-- The lobby: is this player new, and is the film ready for them? (Returns when it is, or when there is none.)
local function filmReady(): boolean
	local player = Players.LocalPlayer
	local till = os.clock() + ASK_SECONDS
	while player:GetAttribute("TLK_Opening") == nil and os.clock() < till do
		task.wait(0.1)
	end
	if player:GetAttribute("TLK_Opening") ~= "play" then
		return false
	end
	screen.setStatus("Remembering the old days...")
	local began = os.clock()
	while true do
		local state = ReplicatedFirst:GetAttribute("TLKOpening")
		if state == "ready" then
			return true
		end
		local waited = os.clock() - began
		if state == "over" or waited > FILM_SECONDS or (state == nil and waited > FILM_SILENT_SECONDS) then
			ReplicatedFirst:SetAttribute("TLKOpeningGo", false) -- (too late: it is not to begin any more)
			return false
		end
		task.wait(0.1)
	end
end

--==========================================================================
task.spawn(function()
	local takeAway = standBodies()
	local finished = false
	task.spawn(function()
		local ok, err = pcall(loadWorld)
		if not ok then
			warn("[Loading] " .. tostring(err))
		end
		finished = true
	end)
	-- never longer than the whole-screen limit, whatever is still loading
	while not finished and os.clock() - startedAt < (if gateState() ~= nil then GATE_TOTAL_SECONDS else TOTAL_SECONDS) do
		task.wait(0.1)
	end
	local lobby = ReplicatedStorage:GetAttribute("TLK_HasOpening") == true
	local film = lobby and filmReady()
	screen.setProgress(1)
	screen.setStatus("Ready")

	-- this player is ready: the server counts it at the gate
	ReplicatedFirst:SetAttribute("TLKLoaded", true)

	-- the gate: stay up until it opens (the lobby has none: a few seconds of looking, then go)
	local lookUntil = os.clock() + GATE_LOOK_SECONDS
	while not lobby and os.clock() - startedAt < GATE_TOTAL_SECONDS do
		local state = gateState()
		if state == nil and os.clock() > lookUntil then
			break
		end
		if state == "starting" or state == "open" then
			break
		end
		task.wait(0.15)
	end

	-- on screen long enough to read (not at a gate: there the whole party goes in at once)
	local remaining = (if not lobby then 0 elseif film then NEW_SECONDS else MIN_SECONDS) - (os.clock() - startedAt)
	if remaining > 0 then
		task.wait(remaining)
	end
	takeAway()
	if film then
		-- into the film's black; the lobby begins when it is over
		screen.dismiss()
		ReplicatedFirst:SetAttribute("TLKOpeningGo", true)
		local till = os.clock() + FILM_LENGTH_SECONDS
		while ReplicatedFirst:GetAttribute("TLKOpening") ~= "over" and os.clock() < till do
			task.wait(0.1)
		end
	end
	ReplicatedFirst:SetAttribute("TLKScreenGone", true) -- (the eyes open and the night is heard after this)
	screen.dismiss()
end)

-- the gate's numbers, onto the screen, until it goes
task.spawn(function()
	while true do
		local state = ReplicatedStorage:GetAttribute("TLK_GateState")
		if typeof(state) == "string" then
			screen.setGate({
				state = state,
				ready = ReplicatedStorage:GetAttribute("TLK_GateReady") :: number?,
				expected = ReplicatedStorage:GetAttribute("TLK_GateExpected") :: number?,
				endsAt = ReplicatedStorage:GetAttribute("TLK_GateEndsAt") :: number?,
			})
			if state == "open" then
				break
			end
		end
		task.wait(0.2)
	end
end)
