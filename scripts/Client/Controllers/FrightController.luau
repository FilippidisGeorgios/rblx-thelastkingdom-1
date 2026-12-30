--!strict
--[[
	FrightController (2026-12-30)
	What frightens a player in the Catacombs and in the King's Wood beside the one who hunts there (docs/systems/Fear.md). The
	developer: "ten times more frightening", "jump scares from where you do not expect it", "put those faces on the walls again".

	IT IS ALL ON THIS PLAYER'S OWN SCREEN. The server knows nothing of it but how often each has come (so that a second visit is
	not like the first: World/FrightService). Nothing here hurts, blocks, takes a key or turns the view.

	WHAT IT DOES
	  * five times a second it looks at what is so (`facts`: how they walk, how long the passage is, who is near) and at what is
	    in the way (`reasons`: the hunter near, a fight, a hand at a lever, a page, a panel, a fall...);
	  * it asks the clock of dread (Shared/Fear/Director) whether something is to come, and whichever of the places has come
	    before them (`spot` of a fright that belongs to a place) whether this is a moment for it;
	  * it runs ONE fright at a time (its Reel), and beside it the threads that last for minutes; whatever really happens (the
	    hunter comes, a blow) ends all of it at once and puts everything back;
	  * at every picture it steps the light that fails (Shared/Fear/Dark) and the sounds (Shared/Fear/Voice).

	THE REAL ONE ALWAYS WINS: near the hunter, in the hunt after the last lever, in a fight, nothing false happens at all. So it can be
	learnt: a heart that is heard means him, and only him.

	TO TRY ONE in Studio: the attribute `PlayFright` on the player = its name (configs/Frights) plays it now, wherever that is;
	`FrightLog` = true prints what comes and what was refused, and why.

	Place: client (boots in both places; there is nothing to do for it in the lobby). Folder: Client/Controllers, booted by the
	Loader; the numbers are configs/Frights, the frights themselves Shared/Fear/Frights.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UI = script.Parent.Parent.UI
local BigWord = require(UI.BigWord)
local Rumble = require(UI.Rumble)
local ScreenEdges = require(UI.ScreenEdges)
local AudioController = require(script.Parent.AudioController)
local BodyAnimController = require(script.Parent.BodyAnimController)
local DocumentController = require(script.Parent.DocumentController)
local GlintController = require(script.Parent.GlintController)
local PromptController = require(script.Parent.PromptController)
local ViewController = require(script.Parent.ViewController)
local ZombieAnimController = require(script.Parent.ZombieAnimController)

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local CatacombMaze = require(ReplicatedStorage.Shared.World.CatacombMaze)
local Fear = ReplicatedStorage.Shared.Fear
local Dark = require(Fear.Dark)
local Director = require(Fear.Director)
local FarFace = require(Fear.FarFace)
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)
local Sense = require(Fear.Sense)
local Shades = require(Fear.Shades)
local Voice = require(Fear.Voice)
local WallFace = require(Fear.WallFace)

local FrightController = {}

FrightController.Name = "FrightController"

local LOOK_EVERY = 0.2 -- seconds between two looks at what is so
local FAR_EVERY = 0.5 -- and between two reckonings of the hunter's way
local STEP = "TLK_Frights"
local EYE_DOWN = 1.5 -- studs under the eyes that are still "at the height of the eyes" for a ray to the floor

local log = Logger.new("Frights")

type Reasons = { [string]: boolean }
type Running = { name: string, reel: Reel.Reel, kind: any, since: number }
type Visit = {
	name: string,
	area: any,
	began: number,
	left: number?, -- since when they are out of it
	fresh: boolean,
	number: number,
	director: Director.Director,
	cards: { [string]: boolean },
	asked: { [string]: { [any]: boolean } },
	retry: { [string]: number }, -- a place that had no room: not before then
	threads: { Running },
	begun: { [string]: boolean }, -- the threads that were begun, or were not to be
	root: Instance?,
}

local player = Players.LocalPlayer
local cfg: any = nil
local catacombs: any = nil
local forest: any = nil
local maze: CatacombMaze.Maze? = nil
local random = Random.new()

local visit: Visit? = nil
local running: Running? = nil
local modules: { [string]: any } = {}
local times: { [string]: number } = {} -- how often each has ever come (the profile's; World/FrightService)

-- what is so (told to the Director and to the frights)
local facts: { [string]: any } = {}
local around: Sense.Around? = nil
local reasons: Reasons = {}
local feet, eyeAt = Vector3.zero, CFrame.identity
local speed = 0

local lastPage: string? = nil
local blowAt, focusAt, handAt, pageAt, movedAt = -math.huge, -math.huge, -math.huge, -math.huge, 0
local hand: Fright.Hand? = nil
local opened: Fright.Hand? = nil
local walkedSince: number?, stillSince: number?, slowSince: number? = nil, nil, nil
local hunterModel: Model? = nil
local hunterFar = 999
local hunterLeast = 999 -- the nearest he was, since he came near
local huntFrom: number? = nil
local lastBig: Vector3? = nil
local lastLook = Vector3.zAxis
local slowness = 1 / 60 -- seconds a picture takes, on the whole
local told = false -- print what happens
local toldReasons = ""

local hushWanted, hushTill, hushed = false, -math.huge, false -- the silence of the place: who asked for it, and whether it is so
local stepped: { (run: number, duck: number) -> () } = {} -- who wants to be told of each of the player's own footfalls
local wall: WallFace.Face? = nil
local far: FarFace.Far? = nil
local screen: Folder? = nil

local function say(text: string)
	if told then
		log:info(text)
	end
end

--==========================================================================
-- THE HUSH. One switch (AudioController), and two who ask for it: what goes on here (the clock, a fright), and whatever is real: a fire
-- is being lit, the Huntsman stands there (`silence`, for so many seconds). Neither takes it from the other.
--==========================================================================
local function letHush()
	local on = hushWanted or os.clock() < hushTill
	if on ~= hushed then
		hushed = on
		AudioController.hush(on)
	end
end
local function setHush(on: boolean)
	hushWanted = on
	letHush()
end

function FrightController.silence(seconds: number)
	hushTill = math.max(hushTill, os.clock() + math.clamp(seconds, 0, 8))
	letHush()
end
function FrightController.silent(): boolean
	return os.clock() < hushTill
end

--==========================================================================
-- THE PLACE
--==========================================================================
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

local function castAt(from: Vector3, way: Vector3): Sense.Hit?
	local hit = Workspace:Raycast(from, way, params)
	return if hit then { at = hit.Position, normal = hit.Normal, far = hit.Distance, material = hit.Material, thing = hit.Instance } else nil
end

-- Bodies are looked through: what is asked for is the place.
local function lookThrough()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, m in CollectionService:GetTagged("TLK_Undead") do
		table.insert(list, m)
	end
	if hunterModel then
		table.insert(list, hunterModel)
	end
	params.FilterDescendantsInstances = list
end

local function groundAt(at: Vector3): number?
	local hit = Workspace:Raycast(at + Vector3.new(0, EYE_DOWN, 0), Vector3.new(0, -22, 0), params)
	return if hit then hit.Position.Y else nil
end

local function battleground(): Instance?
	local g = Workspace:FindFirstChild("Gameplay")
	return g and g:FindFirstChild("Battleground")
end

local function findIn(from: Instance?, path: string): Instance?
	local node = from
	for segment in string.gmatch(path, "[^%.]+") do
		if not node then
			return nil
		end
		node = node:FindFirstChild(segment)
	end
	return node
end

local function find(path: string): Instance?
	local v = visit
	if not v then
		return nil
	end
	if not (v.root and v.root.Parent) then
		v.root = findIn(battleground(), v.area.Root)
	end
	return findIn(v.root, path)
end

local function posOf(thing: Instance?): Vector3?
	if not thing then
		return nil
	elseif thing:IsA("BasePart") then
		return thing.Position
	elseif thing:IsA("Model") then
		return thing:GetPivot().Position
	end
	return nil
end

-- Which of the dark places is this point in?
local function placeAt(p: Vector3): string?
	if catacombs and catacombs.isDark(p) then
		return "tombs"
	elseif forest and forest.contains(p) then
		return "wood"
	end
	return nil
end

local function onStair(p: Vector3): boolean
	for _, s in catacombs.Stairs do
		if math.sqrt((p.X - s.X) ^ 2 + (p.Z - s.Z) ^ 2) < s.Radius - 3 and p.Y > s.Bottom + 5 then
			return true
		end
	end
	return false
end

-- Behind one of the narrow holes, where a chest stands.
local function inHole(p: Vector3): boolean
	local marks = find("Marks")
	if not marks then
		return false
	end
	for i = 1, 5 do
		local hole, chest = posOf(marks:FindFirstChild("pocket" .. i .. "_hole")), posOf(marks:FindFirstChild("pocket" .. i))
		if hole and chest then
			local way = (chest - hole) * Vector3.new(1, 0, 1)
			local mine = (p - hole) * Vector3.new(1, 0, 1)
			local deep = way.Magnitude
			if deep > 1 and mine.Magnitude < deep + 4 then
				local along = mine:Dot(way.Unit)
				if along > -1.4 and (mine - way.Unit * along).Magnitude < 6.5 then
					return true
				end
			end
		end
	end
	return false
end

local function inHall(p: Vector3): boolean
	local plan, l = Config.get("CatacombsMaze"), catacombs.Layout
	for _, h in plan.Halls do
		if p.X > l.X0 + l.Pitch * h.c0 and p.X < l.X0 + l.Pitch * (h.c1 + 1) and p.Z < l.ZTop - l.Pitch * h.r0 and p.Z > l.ZTop - l.Pitch * (h.r1 + 1) then
			return true
		end
	end
	return false
end

local function countMarks(prefix: string, attribute: string): number
	local marks = find("Marks")
	local n = 0
	if not marks then
		return 0
	end
	for _, m in marks:GetChildren() do
		if string.sub(m.Name, 1, #prefix) == prefix and m:GetAttribute(attribute) then
			n += 1
		end
	end
	return n
end

--==========================================================================
-- THE ONE WHO HUNTS
--==========================================================================
local function lookForHunter(place: string)
	hunterModel = nil
	local want = if place == "tombs" then "Doctor" else "Hunter"
	for _, m in Workspace:GetChildren() do
		if m:IsA("Model") and m:GetAttribute(want) then
			hunterModel = m
			break
		end
	end
	local m = hunterModel
	if not m then
		hunterFar = 999
		return
	end
	local at = m:GetPivot().Position
	local straight = (at - feet).Magnitude
	hunterFar = straight
	if place == "tombs" then
		-- (through the earth he is nothing: what counts is how far he has to walk)
		local plan = maze
		if plan then
			local gate = find("Marks.Gate")
			plan:setShut("gate", not (gate and gate:GetAttribute("Turned")))
			local a, b = plan:cellAt(feet.X, feet.Z), plan:cellAt(at.X, at.Z)
			local way = if a and b then plan:reach(a, b, false) else nil
			hunterFar = if way then math.max(way - 8, straight) else 999
		end
		if straight < cfg.Busy.Straight then
			hunterFar = math.min(hunterFar, straight)
		end
	end
end

--==========================================================================
-- WHAT IS SO
--==========================================================================
local function others(): { { at: Vector3, who: Player } }
	local list: { { at: Vector3, who: Player } } = {}
	for _, p in Players:GetPlayers() do
		local root = if p ~= player and p.Character then p.Character.PrimaryPart else nil
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if root and h and h.Health > 0 then
			table.insert(list, { at = root.Position, who = p })
		end
	end
	return list
end

-- Two friends side by side never have a big one together: they take turns, by the server's clock.
local function myTurn(): boolean
	local b = cfg.Busy
	local near: { number } = { player.UserId }
	for _, o in others() do
		if (o.at - feet).Magnitude < b.Friends then
			table.insert(near, o.who.UserId)
		end
	end
	if #near == 1 then
		return true
	end
	table.sort(near)
	local ok, now = pcall(function()
		return Workspace:GetServerTimeNow()
	end)
	local which = math.floor((if ok then now else os.clock()) / b.Turn) % #near + 1
	return near[which] == player.UserId
end

local function gatherFacts(v: Visit, now: number, humanoid: Humanoid)
	local crouched = humanoid:GetAttribute("Crouching") == true
	if speed > 6 then
		walkedSince = walkedSince or now
	else
		walkedSince = nil
	end
	if speed < 1.5 then
		stillSince = stillSince or now
	else
		stillSince = nil
	end
	if speed < 3 or crouched then
		slowSince = slowSince or now
	else
		slowSince = nil
	end
	local look = eyeAt.LookVector
	if speed > 0.5 or look:Dot(lastLook) < 0.995 then
		movedAt = now
		lastLook = look
	end

	local a = Sense.around(castAt, eyeAt.Position, look, 4, 28)
	around = a
	local alone, friend, couldBe = true, false, false
	for _, o in others() do
		local d = (o.at - feet).Magnitude
		alone = alone and d > 24
		friend = friend or d <= 14
		couldBe = couldBe or (d > 14 and placeAt(o.at) == v.name)
	end
	local before = castAt(eyeAt.Position + a.way * math.min(3.5, a.ahead - 0.5), Vector3.new(0, -9, 0))
	local volume = player:GetAttribute("SoundVolume")

	facts.walks = if walkedSince then now - walkedSince else 0
	facts.still = if stillSince then now - stillSince else 0
	facts.slow = slowSince ~= nil and now - slowSince > 0.6
	facts.crouched = crouched
	facts.ahead, facts.behind = a.ahead, a.behind
	facts.walls, facts.wide = a.walls, math.max(a.left, a.side)
	facts.earth = before ~= nil and before.thing ~= nil and before.thing:IsA("Terrain") and before.normal.Y > 0.8
	facts.hall = v.name == "tombs" and inHall(feet)
	facts.levers = if v.name == "tombs" then countMarks("lever_", "Turned") else 0
	facts.fires = if v.name == "wood" then countMarks("Fire_", "Burns") else 0
	facts.far = hunterFar
	facts.alone, facts.friend, facts.couldBe = alone, friend, couldBe
	facts.hears = volume ~= 0
	facts.moved = if lastBig then (feet - lastBig).Magnitude else 999
	facts.turn = myTurn()
	facts.seenWall = Director.times(v.director, "watcher") > 0
	facts.time = now - v.began
end

local function fightNear(): boolean
	for _, m in CollectionService:GetTagged("TLK_Undead") do
		if m:IsA("Model") and m.PrimaryPart then
			local state = m:GetAttribute("State")
			if state ~= nil and state ~= "Idle" and state ~= "Death" and state ~= "Buried" and (m.PrimaryPart.Position - feet).Magnitude < cfg.Busy.Fight then
				return true
			end
		end
	end
	return false
end

local function gatherReasons(v: Visit, now: number, character: Model, humanoid: Humanoid)
	local b = cfg.Busy
	local r: Reasons = {}
	local inTombs = v.name == "tombs"
	r.hunter = hunterFar < (if inTombs then b.Way else b.Wood)
	if inTombs then
		-- the hunt after the last lever
		if facts.levers >= catacombs.Errand.Levers then
			huntFrom = huntFrom or now
			r.hunt = now - (huntFrom :: number) < catacombs.Errand.HuntSeconds + 20
		else
			huntFrom = nil
		end
		r.stair = onStair(feet)
		r.hole = inHole(feet)
	end
	r.fight = now - blowAt < b.Blow or fightNear()
	r.hand = hand ~= nil or now - handAt < b.Hand
	r.page = DocumentController.reading() ~= nil
	if r.page then
		pageAt = now
	end
	-- (a page that has just been shut is no panel: the mouse stays free for some tenths of a second after it)
	r.panel = not r.page and now - pageAt > 0.5 and (ViewController.isFree() or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil)
	r.caught = player:GetAttribute("Caught") == true
	r.fallen = humanoid.Health <= 0 or ViewController.watching() ~= nil
	local camera = Workspace.CurrentCamera
	r.scene = character:GetAttribute("ScenePose") ~= nil or (camera ~= nil and camera.CameraType ~= Enum.CameraType.Custom)
	r.window = now - focusAt < b.Window
	r.idle = now - movedAt > b.Idle
	r.slow = slowness > 1 / b.Slow
	reasons = r
	if told then
		local list: { string } = {}
		for reason, is in r do
			if is then
				table.insert(list, reason)
			end
		end
		table.sort(list)
		local text = table.concat(list, ", ")
		if text ~= toldReasons then
			toldReasons = text
			say(if text == "" then "nothing is in the way" else "in the way: " .. text)
		end
	end
end

-- (some of them leave room for the small ones, which are only heard)
local ONLY_LOUD: { [string]: boolean } = { idle = true, slow = true }

-- What stands in the way of this kind just now, if anything.
local function inTheWay(kind: any): string?
	for reason, is in reasons do
		if is and not (kind.Through and table.find(kind.Through, reason)) and not (ONLY_LOUD[reason] and kind.size == "small") then
			return reason
		end
	end
	return nil
end

-- What stands in the way of everything that comes by the clock.
local function clockBusy(): boolean
	for reason, is in reasons do
		if is and not ONLY_LOUD[reason] then
			return true
		end
	end
	return false
end

--==========================================================================
-- RUNNING THEM
--==========================================================================
local function moduleOf(name: string): any
	local have = modules[name]
	if have == nil then
		local script_ = Fear.Frights:FindFirstChild(name)
		local ok, got = false, nil :: any
		if script_ and script_:IsA("ModuleScript") then
			ok, got = pcall(require, script_)
		end
		if not ok then
			-- (one that is planned and not written yet is simply not there)
			if script_ then
				log:warn(("%s would not load: %s"):format(name, tostring(got)))
			end
			got = false
		end
		modules[name] = got
		have = got
	end
	return have
end

local function remember(name: string)
	times[name] = (times[name] or 0) + 1
	pcall(function()
		Net.getEvent("FrightEvent"):FireServer(name)
	end)
end

local function put(reel: Reel.Reel)
	local ok, why = pcall(Reel.stop, reel)
	if not ok then
		log:warn("while putting it away: " .. tostring(why))
	end
end

-- Ends the one that runs, whatever it is doing.
local function breakOff(why: string)
	local r = running
	if r then
		running = nil
		say(("%s is broken off after %.1f s: %s"):format(r.name, r.reel.all, why))
		put(r.reel)
		Dark.lift(0.3)
		Voice.clear(0.2)
		setHush(false)
	end
end

local world: any = nil

local function worldFor(name: string, kind: any): Fright.World
	return setmetatable({ rows = kind.With, seen = times[name] or 0 }, { __index = world }) :: any
end

local function start(name: string, reel: Reel.Reel, kind: any, now: number)
	running = { name = name, reel = reel, kind = kind, since = now }
	if kind.size == "big" then
		lastBig = feet
	end
	remember(name)
	say(("%s begins"):format(name))
end

-- Is there room for it, here and now? Then it begins.
local function play(v: Visit, name: string, spot: any?, now: number): boolean
	local kind = v.area.Kinds[name]
	local module = moduleOf(kind.Module)
	if not module then
		Director.after(v.director, name, now, false)
		return false
	end
	local ok, reel = pcall(module.begin, worldFor(name, kind), spot)
	if not ok then
		log:warn(("%s: %s"):format(name, tostring(reel)))
		reel = nil
	end
	Director.after(v.director, name, now, reel ~= nil)
	if reel then
		v.cards[name] = nil
		start(name, reel, kind, now)
	else
		say(name .. ": no room for it here")
	end
	return reel ~= nil
end

-- Something real has frightened them: the false ones keep quiet for a while.
local function spent(v: Visit, what: string, now: number)
	local range = cfg.Busy.Spent[what]
	Director.spent(v.director, now, random:NextNumber(range[1], range[2]))
	setHush(false)
	say("peace after " .. what)
end

local function dealCards(v: Visit)
	local decks: { [string]: { string } } = {}
	for name, kind in v.area.Kinds do
		if kind.Card then
			local deck = kind.Deal or name
			decks[deck] = decks[deck] or {}
			table.insert(decks[deck], name)
		end
	end
	for _, names in decks do
		table.sort(names)
		random:Shuffle(names)
		for _, name in names do
			local kind = v.area.Kinds[name]
			if random:NextNumber() < (if v.fresh then kind.Card[1] else kind.Card[2]) then
				v.cards[name] = true
				break -- (of those that share a place only one)
			end
		end
	end
end

--[[
	The places: has one of them come before the eyes? A card that was dealt is certain and is asked until it comes; of any other place
	the dice are thrown once in a visit.
]]
local function askPlaces(v: Visit, now: number)
	local waits = false
	for name, kind in v.area.Kinds do
		if kind.weight > 0 or not kind.Module or kind.Thread then
			continue
		end
		local card = v.cards[name] == true
		if kind.Card and not card then
			continue
		end
		if now < (v.retry[name] or 0) or not Director.open(v.director, name, now, card) then
			continue
		end
		local module = moduleOf(kind.Module)
		if not (module and module.spot) then
			continue
		end
		if inTheWay(kind) or not Director.meets(kind.needs, facts) or (kind.size == "big" and not facts.turn) then
			continue
		end
		local w = worldFor(name, kind)
		if card and module.waits and not waits then
			local ok, is = pcall(module.waits, w)
			waits = ok and is == true
		end
		local ok, spot = pcall(module.spot, w)
		if not ok then
			log:warn(("%s: %s"):format(name, tostring(spot)))
			v.retry[name] = now + 60
			continue
		end
		if spot then
			local key = spot.key or name
			v.asked[name] = v.asked[name] or {}
			if card then
				if play(v, name, spot, now) then
					return
				end
				v.retry[name] = now + 2
			elseif not v.asked[name][key] then
				v.asked[name][key] = true
				local chance = if v.fresh then kind.Chance[1] else kind.Chance[2]
				if Director.offer(v.director, name, now, false, chance) then
					if play(v, name, spot, now) then
						return
					end
				end
			end
		end
	end
	Director.hold(v.director, waits or reasons.idle == true or reasons.slow == true or not facts.turn)
end

local function beginThreads(v: Visit, now: number)
	for name, kind in v.area.Kinds do
		if kind.Thread and not v.begun[name] and now - v.began >= (kind.from or 0) and not clockBusy() then
			v.begun[name] = true
			local chance = kind.Chance or kind.Card
			local wanted = if kind.Card then v.cards[name] == true else random:NextNumber() < (if v.fresh then chance[1] else chance[2])
			local module = if wanted then moduleOf(kind.Module) else nil
			if module then
				local ok, reel = pcall(module.begin, worldFor(name, kind), nil)
				if ok and reel then
					table.insert(v.threads, { name = name, reel = reel, kind = kind, since = now })
					remember(name)
					say(name .. " begins, beside the others")
				elseif not ok then
					log:warn(("%s: %s"):format(name, tostring(reel)))
				end
			end
		end
	end
end

local function stopThreads(v: Visit)
	for _, t in v.threads do
		put(t.reel)
	end
	table.clear(v.threads)
end

--==========================================================================
-- COMING AND GOING
--==========================================================================
local function clearAll()
	breakOff("it is over")
	local v = visit
	if v then
		stopThreads(v)
	end
	Shades.clear()
	Dark.clear()
	Voice.clear(0.2)
	if wall then
		WallFace.hide(wall)
	end
	if far then
		FarFace.hide(far)
	end
	setHush(false)
	ViewController.lids(0)
	BigWord.clear()
end

local function enter(name: string, now: number)
	local area = cfg.Areas[name]
	local count = (times["visit_" .. name] or 0) + 1
	remember("visit_" .. name)
	local v: Visit = {
		name = name,
		area = area,
		began = now,
		left = nil,
		fresh = count == 1,
		number = count,
		director = Director.new(cfg.Rules, area.Kinds, now, function()
			return random:NextNumber()
		end),
		cards = {},
		asked = {},
		retry = {},
		threads = {},
		begun = {},
		root = nil,
	}
	visit = v
	lastBig, huntFrom, opened = nil, nil, nil
	dealCards(v)
	local dealt: { string } = {}
	for card in v.cards do
		table.insert(dealt, card)
	end
	table.sort(dealt)
	say(("visit %d to %s; in the hand: %s"):format(count, name, table.concat(dealt, ", ")))
	task.spawn(function()
		-- in the first quiet seconds everything is made ready, one thing after another
		if not wall then
			wall = WallFace.new(Shades.folder())
		end
		if not far and screen then
			far = FarFace.new(Shades.folder(), screen)
		end
		Shades.ready(area.Bodies)
		if area.Hand then
			Shades.readyHand(area.Hand)
		end
	end)
end

-- Five times a second.
local function look(dt: number, now: number, character: Model, humanoid: Humanoid)
	local place = placeAt(feet + Vector3.new(0, 2, 0))
	local v = visit
	if v and v.name ~= place then
		v.left = v.left or now
		if place or now - (v.left :: number) > cfg.Again then
			clearAll()
			visit = nil
			v = nil
		elseif running or #v.threads > 0 then
			clearAll()
			table.clear(v.begun)
		end
	end
	if not place then
		return
	end
	if not v then
		enter(place, now)
		v = visit :: Visit
	end
	local at = v :: Visit
	at.left = nil

	lookThrough()
	local was = reasons
	gatherFacts(at, now, humanoid)
	gatherReasons(at, now, character, humanoid)
	if reasons.hunter then
		hunterLeast = math.min(hunterLeast, hunterFar)
	end
	if was.hunter and not reasons.hunter and not reasons.caught then
		-- (one who only went by at the end of a passage has frightened nobody)
		if hunterLeast < cfg.Busy.Near then
			spent(at, "hunter", now)
		end
		hunterLeast = 999
	elseif was.fight and not reasons.fight then
		spent(at, "fight", now)
	elseif was.fallen and not reasons.fallen then
		spent(at, "risen", now)
	end

	-- a page that is opened brings it nearer
	local page = DocumentController.reading()
	if page and not lastPage then
		Director.stir(at.director, cfg.Stir)
	end
	lastPage = page

	if reasons.caught or reasons.fallen or reasons.scene then
		if running or #at.threads > 0 then
			clearAll()
			table.clear(at.begun)
		end
		return
	end
	local r = running
	if r then
		local why = inTheWay(r.kind)
		if why and why ~= "idle" and why ~= "slow" then
			breakOff(why)
		end
		return
	end

	beginThreads(at, now)
	askPlaces(at, now)
	if running then
		return
	end
	-- (after the second lever it comes a quarter quicker)
	local quicker = if facts.levers >= 2 or facts.fires >= 2 then 1.25 else 1
	local answer = Director.update(at.director, dt * quicker, now, facts, clockBusy())
	if answer.hush then
		say(("a hush of %.1f s"):format(answer.hush))
		setHush(true)
	end
	if answer.calm then
		setHush(false)
	end
	if answer.fright then
		play(at, answer.fright, nil, now)
	end
end

-- At every picture.
local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	eyeAt = camera.CFrame
	slowness += (dt - slowness) * math.min(1, dt * 0.7)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local v = root.AssemblyLinearVelocity
		speed = math.sqrt(v.X * v.X + v.Z * v.Z)
		local ground = groundAt(root.Position)
		feet = Vector3.new(root.Position.X, ground or root.Position.Y - 3, root.Position.Z)
	end
	if visit then
		local r = running
		if r then
			local ok, over = pcall(Reel.step, r.reel, dt)
			if not ok then
				log:warn(("%s failed after %.1f s: %s"):format(r.name, r.reel.all, tostring(over)))
				running = nil
				put(r.reel)
			elseif over and running == r then
				running = nil
				say(("%s is over (%.1f s)"):format(r.name, r.reel.all))
			end
		end
		local threads = (visit :: Visit).threads
		for i = #threads, 1, -1 do
			local t = threads[i]
			local ok, over = pcall(Reel.step, t.reel, dt)
			if not ok then
				log:warn(("%s failed: %s"):format(t.name, tostring(over)))
				put(t.reel)
			end
			if (not ok or over) and threads[i] == t then
				table.remove(threads, i)
			end
		end
	end
	Dark.step(eyeAt.Position, character and character:FindFirstChild("HeldLantern"))
	Voice.step(eyeAt)
	if far then
		FarFace.draw(far, camera.CFrame.Position) -- (a fright may just have turned the camera)
	end
end

--==========================================================================
function FrightController.Init() end

-- Where the other players stand who are near and alive.
local function others(): { Vector3 }
	local list: { Vector3 } = {}
	for _, p in Players:GetPlayers() do
		local body = if p ~= player then p.Character else nil
		local human = body and body:FindFirstChildOfClass("Humanoid")
		if body and human and human.Health > 0 then
			local at = body:GetPivot().Position - Vector3.new(0, 3, 0)
			if (at - feet).Magnitude < 60 then
				table.insert(list, at)
			end
		end
	end
	return list
end

local function makeWorld()
	world = {
		random = random,
		now = os.clock,
		eye = function()
			return eyeAt
		end,
		feet = function()
			return feet
		end,
		speed = function()
			return speed
		end,
		facts = facts,
		page = DocumentController.reading,
		hold = function()
			return hand
		end,
		opened = function()
			return opened
		end,
		onStep = function(fn: (run: number, duck: number) -> ())
			table.insert(stepped, fn)
			return function()
				local i = table.find(stepped, fn)
				if i then
					table.remove(stepped, i)
				end
			end
		end,
		card = function(name: string): boolean
			local v = visit
			return v ~= nil and v.cards[name] == true
		end,
		times = function(name: string): number
			local v = visit
			return if v then Director.times(v.director, name) else 0
		end,
		quiet = function(): boolean
			return running ~= nil or clockBusy()
		end,
		loud = function(name: string, reel: Reel.Reel): boolean
			local v = visit
			local kind = v and v.area.Kinds[name]
			local now = os.clock()
			if not (v and kind) or running or inTheWay(kind) or (kind.size == "big" and not facts.turn) or not Director.open(v.director, name, now, true) then
				return false
			end
			Director.after(v.director, name, now, true)
			start(name, reel, kind, now)
			return true
		end,
		cast = castAt,
		ground = groundAt,
		colorOf = function(stuff: Enum.Material): Color3?
			local ok, color = pcall(function()
				return Workspace.Terrain:GetMaterialColor(stuff)
			end)
			return if ok then color else nil
		end,
		find = find,
		hunter = function(): (Vector3?, number)
			local m = hunterModel
			return if m and m.Parent then m:GetPivot().Position else nil, hunterFar
		end,
		hunting = function(): Instance?
			return hunterModel
		end,
		thing = function(name: string): Instance?
			local shelf = ReplicatedStorage:FindFirstChild("TLK_Frights")
			return shelf and shelf:FindFirstChild(name)
		end,
		others = others,
		shades = Shades,
		dark = Dark,
		face = WallFace,
		far = FarFace,
		wallFace = function(): WallFace.Face
			local f = wall or WallFace.new(Shades.folder())
			wall = f
			return f
		end,
		farFace = function(): FarFace.Far
			local f = far or FarFace.new(Shades.folder(), screen or Shades.folder())
			far = f
			return f
		end,
		say = Voice.say,
		jolt = ViewController.jolt,
		kick = ViewController.kick,
		rumble = function(share: number)
			Rumble.play("fright", share)
		end,
		word = BigWord.show,
		hush = setHush,
		lids = ViewController.lids,
		sheet = DocumentController.sheet,
		glint = function(from: number, to: number, half: number): Fright.Glint?
			local g = GlintController.seen(eyeAt, from, to, math.cos(math.rad(half)))
			return if g then { any = g, at = g.part.Position, far = (g.part.Position - eyeAt.Position).Magnitude } else nil
		end,
		cross = function(g: Fright.Glint, seconds: number)
			GlintController.cross(g.any, seconds)
		end,
	}
	-- (what changes from look to look is asked for by name)
	setmetatable(world, {
		__index = function(_, key: string): any
			local v = visit
			if key == "around" then
				return around
			elseif key == "calm" then
				return Dark.calm
			elseif key == "area" then
				return v and v.name
			elseif key == "fresh" then
				return v ~= nil and v.fresh
			elseif key == "visit" then
				return if v then v.number else 1
			end
			return nil
		end,
	})
end

-- How often each has come before, as the profile tells it: "dark=2,steps=5".
local function readTimes()
	local text = player:GetAttribute("Frights")
	if type(text) == "string" then
		for name, n in string.gmatch(text, "([%w_]+)=(%d+)") do
			times[name] = math.max(times[name] or 0, tonumber(n) or 0)
		end
	end
end

-- (Studio) plays one by its name, wherever they stand.
local function playByName(name: string)
	local v = visit
	local kind = v and v.area.Kinds[name]
	local module = kind and kind.Module and moduleOf(kind.Module)
	if not (v and kind and module) then
		log:warn(name .. ": there is no such fright here (enter the place first)")
		return
	end
	breakOff("another was asked for")
	local w = worldFor(name, kind)
	local spot = if module.spot then module.spot(w) else nil
	local ok, reel = pcall(module.begin, w, spot)
	if ok and reel then
		if kind.Thread then
			table.insert(v.threads, { name = name, reel = reel, kind = kind, since = os.clock() })
		else
			running = { name = name, reel = reel, kind = { size = kind.size, Through = { "hunter", "hunt", "fight", "hand", "page", "panel", "window", "idle", "slow", "stair", "hole" } }, since = os.clock() }
		end
		log:info(name .. " begins")
	else
		log:info(("%s: %s"):format(name, if ok then "no room for it here" else tostring(reel)))
	end
end

-- The server says when: something real goes with it. It takes the place of whatever runs.
local function fromServer(message: any)
	local v = visit
	local kind = v and v.area.Kinds[message.kind]
	if not (v and kind and kind.Told) then
		return
	end
	local why = inTheWay(kind)
	if why then
		say(("%s was told, but in its way is: %s"):format(message.kind, why))
		return
	end
	breakOff(message.kind .. " was told")
	play(v, message.kind, message, os.clock())
end

-- What is so just now, for a check or a test (nothing in the game asks).
function FrightController.state(): any
	local v = visit
	return {
		facts = facts,
		reasons = reasons,
		visit = v and v.name,
		dread = if v then Director.level(v.director) else 0,
		running = running and running.name,
		threads = if v then #v.threads else 0,
		far = hunterFar,
		hand = hand and hand.name,
		hushed = hushed,
		times = times, -- (a check may say how often one has come)
	}
end

function FrightController.Start()
	local ok, got = pcall(Config.get, "Frights")
	if not ok or not battleground() then
		return -- (the lobby)
	end
	cfg = got
	catacombs = Config.get("Catacombs")
	forest = Config.get("Forest")
	maze = CatacombMaze.new(Config.get("CatacombsMaze"), catacombs.Layout)

	local folder = Instance.new("Folder") -- (in the world: a Folder in the PlayerGui is thrown away at every spawn)
	folder.Name = "TLK_Frights"
	folder.Parent = Workspace
	screen = folder
	makeWorld()

	Dark.start(cfg.Dark)
	Dark.calm = ScreenEdges.still()
	Voice.start(cfg.Sounds, Voice.group())
	Shades.start(ZombieAnimController.ground, ZombieAnimController.clips)

	readTimes()
	player:GetAttributeChangedSignal("Frights"):Connect(readTimes)

	-- hands
	-- (the server's prompts are all called "Prompt"; the mark they hang on bears the telling name: Server/World/Trial/Util)
	local function nameOf(prompt: ProximityPrompt): string
		local mark = prompt.Parent
		return if prompt.Name == "Prompt" and mark then mark.Name else prompt.Name
	end
	local function promptAt(prompt: ProximityPrompt): Fright.Hand
		return { name = nameOf(prompt), since = os.clock(), at = PromptController.home(prompt) or feet }
	end
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == player then
			hand = promptAt(prompt)
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(_: ProximityPrompt, who: Player)
		if who == player then
			hand, handAt = nil, os.clock()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who == player then
			opened = promptAt(prompt)
			handAt = os.clock()
			local v = visit
			local called = nameOf(prompt)
			if v and (string.find(called, "^Lever_") or string.find(called, "^Pocket") or string.find(called, "^FirePrompt")) then
				Director.stir(v.director, cfg.Stir)
			end
		end
	end)

	-- the server: a cold fire's wood is taken hold of near them, somebody reads the board, the last road (World/Trial/Huntsman)
	Net.getEvent("FrightEvent").OnClientEvent:Connect(function(message: any)
		if type(message) ~= "table" then
			return
		elseif message.name == "hush" and type(message.seconds) == "number" then
			FrightController.silence(message.seconds)
		elseif message.name == "fright" and type(message.kind) == "string" then
			fromServer(message)
		end
	end)

	BodyAnimController.onStep(function(character: Model, run: number, duck: number)
		if #stepped > 0 and character == player.Character then
			for _, fn in table.clone(stepped) do
				fn(run, duck)
			end
		end
	end)

	-- blows, given and taken
	BodyAnimController.onSwing(function(character: Model)
		if character == player.Character then
			blowAt = os.clock()
		end
	end)
	local function onCharacter(character: Model)
		clearAll()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			local had = humanoid.Health
			humanoid.HealthChanged:Connect(function(health: number)
				if health < had - 1 then
					blowAt = os.clock()
				end
				had = health
			end)
		end
	end
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)

	UserInputService.WindowFocused:Connect(function()
		focusAt = os.clock()
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		focusAt = math.huge
	end)

	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("PlayFright"):Connect(function()
			local name = player:GetAttribute("PlayFright")
			if type(name) == "string" and name ~= "" then
				player:SetAttribute("PlayFright", nil)
				playByName(name)
			end
		end)
		local function logToo()
			told = player:GetAttribute("FrightLog") == true
		end
		logToo()
		player:GetAttributeChangedSignal("FrightLog"):Connect(logToo)
	end

	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 40, step)
	task.spawn(function()
		local sinceFar = FAR_EVERY
		local last = os.clock()
		while true do
			task.wait(LOOK_EVERY)
			local now = os.clock()
			local dt = math.min(now - last, 1)
			last = now
			letHush()
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if character and humanoid and character.PrimaryPart then
				sinceFar += dt
				local v = visit
				if v and sinceFar >= FAR_EVERY then
					sinceFar = 0
					Dark.calm = ScreenEdges.still()
					lookForHunter(v.name)
				end
				local fine, why = pcall(look, dt, now, character, humanoid)
				if not fine then
					log:warn("look: " .. tostring(why))
					task.wait(2)
				end
			end
		end
	end)
end

return FrightController
