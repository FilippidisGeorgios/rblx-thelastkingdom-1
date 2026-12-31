--!strict
--[[
	Trial task: `pesthouse`
	Area 1, the Pest House (docs/systems/PestHouse.md): the whole errand of the house as one task. The house is made by
	`tools/BuildPestHouse.luau` (Decorations.Area1.PestHouse) from the same numbers that are read here: `configs/PestHouse`.

	THE TORCH is taken from the ring by the door; that opens the door, and it falls shut behind them. It burns down in the hand
	(World/TorchService). Every flame of the house can give fire to a stick that needs it, and a burning torch lights every dead one.

	THE CORRIDOR. When a burning torch is well inside, the candles go out from the far end towards it, and between the last one that burns and
	the dark she stands. A step of theirs forward is a step of hers back: from then on the torch burns down, and she may take somebody.

	THE FEVER FIRES. Four iron baskets; each lights one of the four lamps over the last door. The third brings the wind through its window:
	every flame near is out, that one with them, the shut door beside it flies open, and through it one candle burns far off. The last one
	ends her.

	THE SLEEPERS lie where they lie and get up beside somebody who stands in the dark. In a ring of light they stop.

	WHAT THE SCREENS READ: every candle and fire says `Lit`; the house says `Wind` (when the wind came in), the blankets `Drawn`. Who is
	offered which flame is written on its prompt (`Needs`: Shared/World/TorchFlame.offers) and asked again here.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local World = script.Parent.Parent
local DeathService = require(World.DeathService)
local EnemyAIService = require(World.EnemyAIService)
local EnemyService = require(World.EnemyService)
local TorchService = require(World.TorchService)
local CombatService = require(World.CombatService)
local NurseBrain = require(World.Parent.Domain.NurseBrain)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)
local Fixture = require(script.Parent.Fixture)
local Nurse = require(script.Parent.Nurse)
local Read = require(script.Parent.Read)
local Util = require(script.Parent.Util)

local PestHouse = {}

local PLACE = "Decorations.Area1.PestHouse"
local TICK = 0.1
local SELDOM = 0.5 -- what need not be looked at ten times a second
local OPENS = 96 -- degrees a leaf of the two doors turns, away from whoever comes
local SHUTS = 1.7 -- times quicker than a castle's door: it falls shut
local DOOR_NEAR = 11 -- somebody with a torch so near the front door from outside: it opens for him
local DRAWN = 1.3 -- seconds in which a blanket is drawn over a head (Controllers/LinenController draws it)

type Candle = { id: string, at: Vector3, room: string?, pair: number?, lit: boolean, model: Instance, flame: BasePart?, prompt: ProximityPrompt }
type Basket = { id: string, at: Vector3, ring: Ring, number: number, burning: boolean, counted: boolean, model: Instance, prompt: ProximityPrompt }
type Sleeper = { id: string, at: Vector3, up: Vector3, dark: number, entity: string?, held: boolean, over: boolean }
type Ring = { at: Vector3, r: number }

local function apart(a: Vector3, b: Vector3): number
	local x, z = a.X - b.X, a.Z - b.Z
	return math.sqrt(x * x + z * z)
end

-- A light or a spark of the house, on or off. (`LodWant`: Controllers/DetailLodController puts far ones out by itself and asks this)
local function want(thing: Instance, on: boolean)
	if thing:IsA("PointLight") or thing:IsA("ParticleEmitter") then
		thing:SetAttribute("LodWant", on)
		thing.Enabled = on
	end
end

function PestHouse.create(ctx: any, _def: any)
	local house: any = Config.get("PestHouse")
	local F, L, S, P = house.Fire, house.Lines, house.Sounds, house.Prompts
	local rng = Random.new()

	local running = false -- the errand goes on
	local awake = false -- the loop goes on (longer than the errand: torches are still in people's hands)
	local over = false -- the last fire burns
	local taken = false -- the first torch was taken
	local dark = false -- the wind has had every flame, and nobody has lit his torch again
	local count = 0
	local links: { RBXScriptConnection } = {}
	local place: Instance? = nil

	local candles: { Candle } = {}
	local byId: { [string]: Candle } = {}
	local baskets: { Basket } = {}
	local sleepers: { Sleeper } = {}
	local shared: { PointLight } = {}
	local nurse: any = nil
	local dusk = NurseBrain.dusk(house)
	local insideFor = 0 -- how long a burning torch has been well inside the corridor

	--======================================================================
	-- Words
	--======================================================================
	-- The line at the top: what is to be done.
	local function line()
		if not running or over then
			return
		end
		ctx.progress(count, #house.Fires)
		ctx.hint(if dark then L.Dark elseif taken then L.Fires:format(count, #house.Fires) else L.Torch)
	end

	-- A short word to one player alone.
	local told: { [Player]: number } = {}
	local function tell(player: Player, text: string)
		local mine = (told[player] or 0) + 1
		told[player] = mine
		local hint = Net.getEvent("ObjectiveHint")
		hint:FireClient(player, { source = "torch", text = text })
		task.delay(3, function()
			if told[player] == mine then
				told[player] = nil
				if player.Parent then
					hint:FireClient(player, { source = "torch", text = nil })
				end
			end
		end)
	end

	-- A prompt that says for whom it is.
	local function offer(at: Vector3, name: string, words: { string }, hold: number, reach: number, needs: string?): ProximityPrompt
		local prompt = Util.prompt(ctx.folder, at, name, words[1], words[2], hold, reach)
		prompt:SetAttribute("Needs", needs)
		return prompt
	end

	-- `prompt` gives fire to a stick that needs it.
	local function givesFire(prompt: ProximityPrompt, ready: (() -> boolean)?)
		table.insert(links, prompt.Triggered:Connect(function(player: Player)
			if (not ready or ready()) and TorchService.offers(player, "fire") then
				TorchService.light(player)
			end
		end))
	end

	--======================================================================
	-- The candles
	--======================================================================
	-- The five soft lights of the corridor: as many of their candles burn, so bright they are.
	local function sharedLight(pair: number)
		local per = house.Shared.Pairs
		local n = math.ceil(pair / per)
		local light = shared[n]
		if not light then
			return
		end
		local burning = 0
		for _, c in candles do
			if c.pair and math.ceil(c.pair / per) == n and c.lit then
				burning += 1
			end
		end
		light.Brightness = house.Shared.Brightness * burning / (per * 2)
		want(light, burning > 0)
	end

	local function setCandle(c: Candle, lit: boolean)
		if c.lit == lit then
			return
		end
		c.lit = lit
		c.model:SetAttribute("Lit", lit)
		local flame = c.flame
		if flame then
			flame.Transparency = if lit then 0 else 1
			flame:SetAttribute("Lit", lit)
			flame:SetAttribute("GlintShut", if lit then nil else true)
		end
		local words = if lit then P.Candle else P.Relight
		c.prompt.ActionText, c.prompt.ObjectText = words[1], words[2]
		c.prompt:SetAttribute("Needs", if lit then "fire" else "flame")
		if c.pair then
			sharedLight(c.pair)
		end
	end

	local function setUpCandle(def: any, model: Instance)
		local flame = model:FindFirstChild("Flame")
		local c: Candle = {
			id = def.id,
			at = def.at,
			room = house.roomAt(def.at),
			pair = def.pair,
			lit = true,
			model = model,
			flame = if flame and flame:IsA("BasePart") then flame else nil,
			prompt = offer(def.at + Vector3.new(0, 0.4, 0), "Candle_" .. def.id, P.Candle, house.Candle.Hold, house.Candle.Reach, "fire"),
		}
		-- (the corridor's are nobody's before the gesture: it is no time to look for an E)
		c.prompt.Enabled = def.pair == nil
		table.insert(candles, c)
		byId[c.id] = c
		table.insert(links, c.prompt.Triggered:Connect(function(player: Player)
			if c.lit then
				if TorchService.offers(player, "fire") then
					TorchService.light(player)
				end
			elseif TorchService.offers(player, "flame") then
				setCandle(c, true)
				Cue.play(c.at, S.Take)
			end
		end))
	end

	-- She comes by, and they go out. (The star does not: it is the way out of the dark.)
	local function darken(at: Vector3)
		local room = house.roomAt(at)
		for _, c in candles do
			if c.lit and c.id ~= house.Gust.Star and c.room == room and apart(c.at, at) < house.Candle.Out then
				setCandle(c, false)
				Cue.play(c.at, S.Breath)
			end
		end
	end

	--======================================================================
	-- The fever fires
	--======================================================================
	local function flamesOf(b: Basket, on: boolean)
		b.model:SetAttribute("Lit", on)
		for _, d in b.model:GetChildren() do
			if d.Name == "Flame" and d:IsA("BasePart") then
				d.Transparency = if on then 0 else 1
				d:SetAttribute("Lit", on)
			end
		end
		local core = b.model:FindFirstChild("Core")
		if not core then
			return
		end
		for _, d in core:GetChildren() do
			if d:IsA("PointLight") then
				if on then
					d.Range, d.Brightness = F.Range * 0.4, F.Brightness * 0.3
					want(d, true)
					TweenService:Create(d, TweenInfo.new(F.Catch, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Range = F.Range, Brightness = F.Brightness }):Play()
				else
					want(d, false)
				end
			elseif d:IsA("ParticleEmitter") then
				want(d, on)
			elseif d:IsA("Sound") then
				d:Destroy()
			end
		end
		if on then
			local burn = Instance.new("Sound")
			burn.Name = "Burn"
			burn.SoundId = S.Burn.Id
			burn.PlaybackSpeed = S.Burn.Speed
			burn.Volume = S.Burn.Volume
			burn.RollOffMode = Enum.RollOffMode.InverseTapered
			burn.RollOffMinDistance = S.Burn.Near
			burn.RollOffMaxDistance = S.Burn.Far
			burn.Looped = true
			burn.Parent = core
			burn:Play()
		end
	end

	-- a small lamp over the last door, one for each fire
	local function lamp(number: number)
		local model = place and place:FindFirstChild("Lamps")
		local one = model and model:FindFirstChild("Lamp" .. number)
		local flame = one and one:FindFirstChild("Flame")
		if one and not one:GetAttribute("Lit") then
			one:SetAttribute("Lit", true)
			if flame and flame:IsA("BasePart") then
				flame.Transparency = 0
				flame:SetAttribute("Lit", true)
				Cue.play(flame.Position, S.Lamp)
			end
		end
	end

	-- In the light of the first fire they draw their blankets over their heads.
	local function hideHeads()
		local hiding = place and place:FindFirstChild("Hiding")
		for i, h in (if hiding then hiding:GetChildren() else {}) :: { Instance } do
			local cloth = h:FindFirstChild("Over")
			local to = cloth and cloth:GetAttribute("To")
			if cloth and cloth:IsA("BasePart") and typeof(to) == "CFrame" then
				task.delay(0.5 + 0.55 * (i - 1), function()
					h:SetAttribute("Drawn", Workspace:GetServerTimeNow())
					Cue.play(cloth.Position, S.Blanket)
					task.wait(DRAWN)
					cloth.CFrame = to
				end)
			end
		end
	end

	-- where one who was alone wakes: by the last fire he has lit that still burns, with its ring round him; before the first, in the yard
	local order: { Basket } = {}
	local function wakeBy()
		for i = #order, 1, -1 do
			local b = order[i]
			if b.burning then
				local at = house.Fires[b.number].wake
				DeathService.setRespawnPoint(CFrame.lookAt(at, Vector3.new(b.at.X, at.Y, b.at.Z)))
				return
			end
		end
		DeathService.setRespawnPoint(CFrame.lookAt(house.Wake.At, house.Wake.Look))
	end

	local gust: () -> ()
	local finish: (Basket) -> ()
	local blown: Basket? = nil -- the fire the wind has taken, until it burns again

	local function catchFire(b: Basket, player: Player?)
		if b.burning then
			return
		end
		b.burning = true
		if blown == b then
			blown = nil
		end
		b.prompt.ActionText, b.prompt.ObjectText = P.TakeFire[1], P.TakeFire[2]
		b.prompt.HoldDuration = house.Torch.Hold
		b.prompt:SetAttribute("Needs", "fire")
		flamesOf(b, true)
		Cue.play(b.at + Vector3.new(0, F.High, 0), S.Catch)
		if player then
			TorchService.light(player) -- (it gives a whole new flame to whoever has lit it)
		end
		local first = not b.counted
		if first then
			b.counted = true
			count += 1
			lamp(b.number)
		end
		table.insert(order, b)
		wakeBy()
		if count >= #house.Fires and not over then
			finish(b)
			return
		end
		nurse.fired(os.clock(), b.at)
		line()
		if first and b.number == 1 then
			hideHeads()
		elseif first and b.number == house.Gust.Fire then
			task.delay(house.Gust.After, function()
				if running and not over then
					gust()
				end
			end)
		end
	end

	local function setUpFire(def: any, number: number, model: Instance)
		local b: Basket = {
			id = def.id,
			at = def.at,
			ring = { at = def.at, r = F.Ring },
			number = number,
			burning = false,
			counted = false,
			model = model,
			prompt = offer(def.at + Vector3.new(0, F.High - 0.4, 0), "Fire_" .. def.id, P.Fire, F.Hold, F.Reach, nil),
		}
		table.insert(baskets, b)
		table.insert(links, b.prompt.Triggered:Connect(function(player: Player)
			if b.burning then
				if TorchService.offers(player, "fire") then
					TorchService.light(player)
				end
			elseif TorchService.isLit(player) then
				catchFire(b, player)
			else
				tell(player, house.Notes.Cold)
			end
		end))
	end

	--======================================================================
	-- The gust: the window comes in, and the wind has every flame but one
	--======================================================================
	local function open(id: string, rate: number?)
		local doors = place and place:FindFirstChild("Doors")
		local d = doors and doors:FindFirstChild(id)
		if d then
			Fixture.open(d:FindFirstChild("LeafW"), rate)
			Fixture.open(d:FindFirstChild("LeafE"), rate)
		end
	end

	local function windowComesIn()
		local window = place and place:FindFirstChild("Window")
		if not window then
			return
		end
		local W = house.Window
		for _, d in window:GetChildren() do
			if d:IsA("BasePart") then
				if d.Name == "Board" then
					-- into the room, each a little farther than the one under it
					local to = CFrame.new(W.x + rng:NextNumber(-2.4, 2.4), house.Floor + 0.14, W.z - 2.6 - (d.Position.Y - house.Floor - W.Sill) * 0.9)
						* CFrame.Angles(0, math.rad(rng:NextNumber(-40, 40)), 0)
						* CFrame.Angles(math.rad(90), 0, 0)
					Fixture.fall(d, to)
				elseif d.Name == "Nailed" then
					d.Transparency = 1
					d.CanCollide = false
				elseif d.Name == "Night" then
					d.Transparency = 0
				end
			end
		end
		Cue.play(Vector3.new(W.x, house.Floor + W.Sill + 1, W.z), S.Boards)
	end

	-- where the one light is that the wind leaves: the last fire if it burns already, else the star
	local function lastLight(): Vector3
		for _, b in baskets do
			if b.burning and b.number == #house.Fires then
				return b.at
			end
		end
		local star = byId[house.Gust.Star]
		return if star then star.at else house.Fires[#house.Fires].at
	end

	local sight: { people: { any }, rings: { Ring }, fires: { Ring }, next: Vector3?, front: number? } =
		{ people = {}, rings = {}, fires = {}, next = nil, front = nil }
	local look: (number) -> ()

	gust = function()
		local G = house.Gust
		local W = house.Window
		local at = Vector3.new(W.x, house.Floor + W.Sill, W.z)
		windowComesIn()
		open(G.Door, G.Rate)
		if place then
			place:SetAttribute("Wind", Workspace:GetServerTimeNow())
		end
		Cue.play(at, S.Wind)
		local rooms: { [string]: boolean } = {}
		for _, r in G.Rooms do
			rooms[r] = true
		end
		for _, c in candles do
			if c.room and rooms[c.room] and c.id ~= G.Star then
				setCandle(c, false)
			end
		end
		for _, b in baskets do
			if b.number == G.Fire and b.burning then
				b.burning = false
				blown = b
				b.prompt.ActionText, b.prompt.ObjectText = P.Fire[1], P.Fire[2]
				b.prompt.HoldDuration = F.Hold
				b.prompt:SetAttribute("Needs", nil)
				flamesOf(b, false)
				Cue.play(b.at + Vector3.new(0, F.High, 0), S.Out)
			end
		end
		wakeBy()
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character.PrimaryPart
			if root and apart(root.Position, at) < G.Reach then
				TorchService.snuff(player)
			end
		end
		local star = byId[G.Star]
		if star then
			setCandle(star, true)
		end
		dark = true
		line()
		ctx.note(house.Notes.Wind, 3.5)
		local now = os.clock()
		look(now)
		nurse.brain():gust(now, lastLight(), sight)
	end

	--======================================================================
	-- The last fire
	--======================================================================
	-- The lamb in the cot, when it is quiet. It stays there to be touched for as long as anybody likes.
	local function childsCorner()
		local lamb = house.Lamb
		local prompt = Util.prompt(ctx.folder, lamb.At, "Lamb", P.Lamb[1], P.Lamb[2], lamb.Hold, lamb.Reach)
		prompt.Triggered:Connect(function(player: Player)
			Cue.play(lamb.At, S.Lamb)
			tell(player, house.Notes.Lamb)
		end)
	end

	finish = function(b: Basket)
		over = true
		local now = os.clock()
		Cue.play(b.at + Vector3.new(0, F.High, 0), S.Shout)
		nurse.finish(now, b.at)
		-- the candles take fire again: one after another in these rooms, the nearest first, and then all through the house (nobody walks
		-- through it in the dark any more, not one who comes late or goes back for something either)
		local again: { Candle } = {}
		for _, c in candles do
			if not c.lit then
				table.insert(again, c)
			end
		end
		table.sort(again, function(x, y)
			return apart(x.at, b.at) < apart(y.at, b.at)
		end)
		local after = 0.35
		for _, c in again do
			after += if c.room == house.roomAt(b.at) or c.room == house.Gust.Door then 0.22 else 0.04
			task.delay(after, setCandle, c, true)
		end
		ctx.progress(count, #house.Fires)
		ctx.hint(nil)
		childsCorner()
		task.delay(house.Last.Door, function()
			if not running then
				return
			end
			open("last")
			-- the dark lets go of this room: through the open door they see the gate, and what lies behind it
			local zones = place and place:FindFirstChild("Zones")
			local zone = zones and zones:FindFirstChild(house.roomAt(b.at) or "")
			if zone then
				zone:SetAttribute("Profile", house.CorridorProfile)
			end
			ctx.note(L.Done, 6)
			ctx.done()
		end)
	end

	--======================================================================
	-- The sleepers
	--======================================================================
	local function inRing(at: Vector3): boolean
		for _, r in sight.rings do
			if apart(r.at, at) < r.r then
				return true
			end
		end
		return false
	end

	local function getUp(s: Sleeper)
		s.over = true
		local lying = place and place:FindFirstChild("Lying")
		local body = lying and lying:FindFirstChild(s.id)
		local scaling = Scaling.combine(Scaling.forPlayers(#Players:GetPlayers()), Scaling.forArea(ctx.area))
		local ok, id = pcall(EnemyService.spawn, house.Sleepers.Id, s.up, scaling.enemyHealthMult, s.up.Y)
		if not ok then
			ctx.warn("pesthouse: a sleeper would not get up: " .. tostring(id))
			return
		end
		s.entity = id
		pcall(EnemyAIService.tune, id, { detection = house.Sleepers.Sees, leash = house.Sleepers.Leash, spawnPosition = s.up })
		Cue.play(s.at + Vector3.new(0, 2, 0), S.Blanket)
		if body then
			-- (nobody lies there any more; the bed stays as it is)
			for _, d in body:GetDescendants() do
				if d:IsA("BasePart") then
					d.Transparency = 1
				end
			end
		end
	end

	local function stepSleepers(dt: number)
		-- (so many of them for so many players: asked now, and not when the house was made ready. Nobody but the first had come in then)
		local many = Scaling.many(house.Sleepers.Many, #Players:GetPlayers())
		for i, s in sleepers do
			if not s.over and i > many then
				continue
			elseif not s.over then
				local near = false
				for _, p in sight.people do
					if apart(p.at, s.at) < house.Sleepers.Near and math.abs(p.at.Y - s.at.Y) < 9 and house.roomAt(p.at) == house.roomAt(s.at) then
						near = true
						break
					end
				end
				s.dark = if near and not over and not inRing(s.at) then s.dark + dt else 0
				if s.dark >= house.Sleepers.Dark then
					getUp(s)
				end
			elseif s.entity then
				-- up, and in a light: he stops, his arms before his face
				local entity = CombatService.getEntity(s.entity)
				local model = entity and entity.model
				if not model or not model.Parent then
					s.entity = nil
					continue
				end
				local lit = inRing(model:GetPivot().Position)
				if lit ~= s.held then
					s.held = lit
					EnemyAIService.hold(s.entity, lit)
					-- (Client/Controllers/ZombieAnimController: the arms before the face)
					model:SetAttribute("Guard", if lit then "face" else nil)
					if lit then
						model:SetAttribute("Move", 0)
						model:SetAttribute("State", "Idle")
						model:SetAttribute("Seq", ((model:GetAttribute("Seq") :: number?) or 0) + 1)
					end
				end
			end
		end
	end

	--======================================================================
	-- The front door
	--======================================================================
	local doorOpen, doorAt = false, 0
	local someoneIn = false

	local function frontDoor(on: boolean)
		if doorOpen == on then
			return
		end
		doorOpen, doorAt = on, os.clock()
		if on then
			open("front")
		else
			local doors = place and place:FindFirstChild("Doors")
			local d = doors and doors:FindFirstChild("front")
			if d then
				Fixture.close(d:FindFirstChild("LeafW"), SHUTS)
				Fixture.close(d:FindFirstChild("LeafE"), SHUTS)
			end
		end
	end

	-- It opens for whoever stands before it with a torch, and falls shut when nobody is left outside. Never on anybody.
	local function stepDoor(now: number)
		if not taken or over then
			return
		end
		local d = house.Doors[1]
		local wanted, blocked, inside = false, false, false
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character.PrimaryPart
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 then
				local x, z = root.Position.X - d.x, root.Position.Z - d.z
				if z < -5 and house.contains(root.Position) then
					inside = true
				end
				if z > -1 and math.sqrt(x * x + z * z) < DOOR_NEAR and TorchService.has(player) then
					wanted = true
				end
				if math.abs(x) < 4.6 and z > -5 and z < 3 then
					blocked = true
				end
			end
		end
		someoneIn = someoneIn or inside
		if doorOpen then
			if someoneIn and not wanted and not blocked and now - doorAt > 3.2 then
				frontDoor(false)
			end
		elseif wanted and now - doorAt > 1.4 then
			frontDoor(true)
		end
	end

	--======================================================================
	-- Who carries what
	--======================================================================
	-- the body somebody had when he last had a torch: a new one wakes with one like it
	local bearers: { [Player]: Model } = {}
	local offers: { [Player]: ProximityPrompt } = {}

	local function takeTorch(player: Player)
		if not TorchService.offers(player, "any") or not TorchService.give(player) then
			return
		end
		bearers[player] = player.Character :: Model
		if not taken then
			taken = true
			frontDoor(true)
			line()
		end
	end

	local function inFire(at: Vector3): boolean
		for _, b in baskets do
			if b.burning and apart(b.at, at) < F.Ring then
				return true
			end
		end
		return false
	end

	local function stepBearers()
		local B = house.Box
		local many = #Players:GetPlayers() > 1
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character.PrimaryPart
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not character or not root or not humanoid or humanoid.Health <= 0 then
				continue
			end
			local at = root.Position
			local had = bearers[player]
			local far = math.max(B.X0 - at.X, at.X - B.X1, B.Z0 - at.Z, at.Z - B.Z1) > house.Torch.Leave
			if TorchService.has(player) then
				bearers[player] = if far then nil else character
				if far then
					TorchService.clear(player)
				end
			elseif had and had ~= character and not far then
				-- he has woken: in the yard or by a fire with a new torch; where a friend lifted him in the dark, with a burnt-out one. (Far
				-- away nothing is given: at the next camp nobody needs one. But it is not forgotten either: a new body stands on the arrival
				-- pad for a moment before it is set down where it wakes)
				if TorchService.give(player, house.contains(at) and not inFire(at)) then
					bearers[player] = character
				end
			end
			-- a friend may take fire from it (the prompt hangs on the torch, and is lost with it)
			local core = if many then TorchService.core(player) else nil
			local prompt = offers[player]
			if core and (not prompt or prompt.Parent ~= core) then
				if prompt then
					prompt:Destroy()
				end
				local new = Instance.new("ProximityPrompt")
				new.Name = "Fire"
				new.Style = Enum.ProximityPromptStyle.Custom
				new.ActionText, new.ObjectText = P.Friend, player.DisplayName
				new.HoldDuration = house.Torch.Hold
				new.MaxActivationDistance = house.Torch.Reach
				new.RequiresLineOfSight = false
				new.KeyboardKeyCode = Enum.KeyCode.E
				new:SetAttribute("Needs", "friend")
				new:SetAttribute("Owner", player.UserId)
				new.Triggered:Connect(function(who: Player)
					TorchService.share(who, player)
				end)
				new.Parent = core
				offers[player] = new
			elseif not core and prompt then
				prompt:Destroy()
				offers[player] = nil
			end
		end
	end

	--======================================================================
	-- The loop
	--======================================================================
	-- What is true now: the living, every ring of light, the next fire.
	local standing = 0 -- how many are on their feet
	look = function(_now: number)
		local people, rings = sight.people, sight.rings
		standing = 0
		table.clear(people)
		table.clear(rings)
		table.clear(sight.fires)
		local scene = nurse.brain().state == "Scene"
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
				continue
			end
			standing += 1
			local lit = TorchService.isLit(player)
			if lit then
				table.insert(rings, { at = root.Position, r = house.Torch.Ring })
			end
			-- (whom she may not take is not there for her; but in the corridor she plays for everybody)
			if scene or Catch.free(player) then
				table.insert(people, { id = player, at = root.Position, look = root.CFrame.LookVector, lit = lit })
			end
		end
		sight.next = nil
		for _, b in baskets do
			if b.burning then
				table.insert(rings, b.ring)
				table.insert(sight.fires, b.ring)
			elseif not b.counted and not sight.next then
				sight.next = b.at
			end
		end
	end

	-- The corridor: it begins when a burning torch is well inside, and its candles go out by the rule of `NurseBrain.dusk`.
	local mouth = 0 -- x of its east end
	for _, r in house.Rooms do
		if r.id == "corridor" then
			mouth = r.X1
		end
	end
	local hushed = -math.huge
	local function stepCorridor(now: number, dt: number)
		local brain = nurse.brain()
		local C = house.Corridor
		local lead: number? = nil
		for _, p in sight.people do
			local room = if p.lit then house.roomAt(p.at) else nil
			if (room == "corridor" or room == "wash") and (not lead or p.at.X < lead) then
				lead = p.at.X
			end
		end
		if brain.state == "Wait" then
			local deep = 0
			for _, r in sight.rings do
				if house.roomAt(r.at) == "corridor" then
					deep = math.max(deep, mouth - r.at.X)
				end
			end
			insideFor = if deep >= C.In then insideFor + dt else 0
			if insideFor < C.After then
				return
			end
			brain:enter()
		end
		if brain.state ~= "Scene" then
			return
		end
		-- the place holds its breath: nothing is heard but the candles, her song and their own feet
		if now - hushed > 5 then
			hushed = now
			Net.getEvent("FrightEvent"):FireAllClients({ name = "hush", seconds = 7 })
		end
		local pair = dusk:step(now, lead)
		sight.front = dusk.front
		if pair then
			local first = true
			for _, c in candles do
				if c.pair == pair and c.lit then
					setCandle(c, false)
					if first then
						Cue.play(c.at, S.Breath)
						first = false
					end
				end
			end
		end
	end

	-- Nobody is left on his feet after the wind: the ember in the basket takes fire again, and they wake beside it (`wakeBy`).
	local fallen = 0
	local function stepEmber(dt: number)
		local b = blown
		if not b or over or standing > 0 then
			fallen = 0
			return
		end
		fallen += dt
		if fallen >= house.Gust.Ember then
			catchFire(b, nil)
		end
	end

	local seldom = 0
	local function step(now: number, dt: number)
		look(now)
		if running and not over then
			stepCorridor(now, dt)
		end
		stepEmber(dt)
		if dark then
			for _, p in sight.people do
				if p.lit and dark then
					dark = false
					line()
				end
			end
		end
		local events = nurse.step(now, dt, sight)
		for _, e in events do
			if e.kind == "gesture" then
				ctx.note(house.Notes.Fears, 4)
				for _, c in candles do
					c.prompt.Enabled = true
				end
			end
		end
		local her = nurse.where()
		if her and nurse.brain().state ~= "Scene" and not over then
			darken(her)
		end
		stepSleepers(dt)
		stepDoor(now)
		seldom += dt
		if seldom >= SELDOM then
			seldom = 0
			stepBearers()
		end
	end

	local function loop()
		local last = os.clock()
		local failed = false
		while awake do
			task.wait(TICK)
			local now = os.clock()
			local ok, err = pcall(step, now, math.min(now - last, 0.5))
			last = now
			if not ok and not failed then
				failed = true -- (said once; the house goes on)
				ctx.warn("pesthouse: " .. tostring(err))
			end
			if not running then
				-- the errand is over: the house lives until the last torch was laid down
				local held = false
				for _, player in Players:GetPlayers() do
					held = held or TorchService.has(player)
				end
				awake = held
			end
		end
		nurse.stop()
		TorchService.setClock(nil)
	end

	--======================================================================
	local function setUp(at: Instance)
		place = at
		local C = at:FindFirstChild("Candles")
		for _, def in house.Candles do
			local model = C and C:FindFirstChild(def.id)
			if model then
				setUpCandle(def, model)
			else
				ctx.warn("pesthouse: no candle " .. def.id)
			end
		end
		local B = at:FindFirstChild("Fires")
		for i, def in house.Fires do
			local model = B and B:FindFirstChild(def.id)
			if model then
				setUpFire(def, i, model)
			else
				ctx.warn("pesthouse: no fire " .. def.id)
			end
		end
		local lights = at:FindFirstChild("Shared")
		for i = 1, #house.Pairs / house.Shared.Pairs do
			local p = lights and lights:FindFirstChild("Light" .. i)
			local light = p and p:FindFirstChildOfClass("PointLight")
			if light then
				shared[i] = light
			end
		end
		-- the leaves of the three doors: they go away from whoever comes
		local doors = at:FindFirstChild("Doors")
		for _, id in { "front", house.Gust.Door, "last" } do
			local d = doors and doors:FindFirstChild(id)
			for _, side in { "LeafW", "LeafE" } do
				local leaf = d and d:FindFirstChild(side)
				local hinge = leaf and leaf:GetAttribute("HingeAt")
				if leaf and leaf:IsA("Model") and typeof(hinge) == "Vector3" then
					Fixture.ready(leaf, "door", CFrame.new(hinge), if side == "LeafW" then OPENS else -OPENS, "DoorWood")
				else
					ctx.warn(("pesthouse: no leaf %s of the %s door"):format(side, id))
				end
			end
		end
		for _, def in house.Sleepers.List do
			table.insert(sleepers, { id = def.id, at = def.at, up = def.up, dark = 0, entity = nil, held = false, over = false })
		end

		-- where a stick and its first fire come from
		local wall = house.Torch.Wall
		local ring = offer(wall.At - Vector3.new(0, 1.2, 0), "TakeTorch", P.Torch, wall.Hold, house.Torch.Reach + 1, "any")
		table.insert(links, ring.Triggered:Connect(takeTorch))
		local hearth = offer(house.Hearth.At + Vector3.new(-2, 0.6, 0), "Hearth", P.Hearth, house.Torch.Hold, house.Hearth.Reach, "fire")
		givesFire(hearth)
		local bundle = offer(house.Hearth.Bundle + Vector3.new(0, 1.4, 0), "Bundle", P.Torch, wall.Hold, house.Torch.Reach, "torch")
		table.insert(links, bundle.Triggered:Connect(takeTorch))
		Read.place(ctx, PLACE .. ".Rooms.wash.Page", house.Page.title, house.Page.sign, function()
			return house.Page.lines
		end, function() end, { cut = true })
	end

	return {
		start = function()
			if running then
				return
			end
			local at = Util.find(PLACE)
			if not at then
				ctx.warn("pesthouse: not built (run tools/BuildPestHouse.luau); the gate opens without it")
				ctx.done()
				return
			end
			running, awake = true, true
			setUp(at)
			nurse = Nurse.create(ctx, house, Scaling.hunterPace)
			nurse.start()
			wakeBy()
			-- (the run itself begins a little later than the errand of the first place, and forgets where anybody wakes: said again then)
			DeathService.onRunBegin(function()
				if running then
					wakeBy()
				end
			end)
			-- the torch burns down where she may come, and only since she has stepped back
			TorchService.setClock(function(_player: Player, where: Vector3): boolean
				return nurse.brain().gesture and not over and house.isDark(where)
			end)
			line()
			task.spawn(loop)
		end,

		-- The errand is done, or somebody has ended it. The prompts go, the fires burn on, and both doors stand open.
		stop = function()
			if not running then
				return
			end
			running = false
			over = true
			for _, c in links do
				c:Disconnect()
			end
			links = {}
			for _, c in candles do
				c.prompt.Enabled = false
			end
			for _, b in baskets do
				b.prompt.Enabled = false
			end
			for _, name in { "TakeTorch", "Hearth", "Bundle" } do
				local anchor = ctx.folder:FindFirstChild(name)
				if anchor then
					anchor:Destroy()
				end
			end
			open("front")
			open(house.Gust.Door)
			open("last")
			if not nurse.brain().over then
				nurse.finish(os.clock(), house.Fires[#house.Fires].at)
			end
		end,

		progress = function(): (number, number)
			return count, #house.Fires
		end,

		--[[
			DEVELOPMENT (a ProximityPrompt cannot be pressed from a script): `TrialService.devHandle(1, "house").dev`.
		]]
		dev = {
			state = function(): string
				local brain = nurse and nurse.brain()
				local her = nurse and nurse.where()
				local lit = 0
				for _, c in candles do
					lit += if c.lit then 1 else 0
				end
				return ("fires %d of %d, candles %d, she: %s at %s, caught %d"):format(
					count,
					#house.Fires,
					lit,
					if brain then brain.state else "none",
					if her then ("%.0f, %.0f"):format(her.X, her.Z) else "-",
					if nurse then nurse.caught() else 0
				)
			end,
			nurse = function(): any
				return nurse
			end,
			take = takeTorch,
			light = function(id: string, player: Player?)
				for _, b in baskets do
					if b.id == id then
						catchFire(b, player)
					end
				end
			end,
			candle = function(id: string, lit: boolean)
				if byId[id] then
					setCandle(byId[id], lit)
				end
			end,
			fires = function(): any
				return baskets
			end,
			candles = function(): any
				return candles
			end,
			sight = function(): any
				return sight
			end,
			-- how many of the sleepers have got up
			risen = function(): number
				local n = 0
				for _, s in sleepers do
					n += if s.over then 1 else 0
				end
				return n
			end,
		},
	}
end

return PestHouse
