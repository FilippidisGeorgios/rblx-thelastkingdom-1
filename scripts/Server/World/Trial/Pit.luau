--!strict
--[[
	Trial task: `pit` (area 5, docs/systems/GreatPit.md)

	THE GREAT PIT. A road winds down into a hole as wide as the castle; the way out is a fallen tunnel at its bottom. The party pushes a
	cart of black powder down to it, past a bridge that is up, points that lie wrong and a rock on the rails, while a giant stands in
	the middle and turns, with a lamp that makes a stone of whatever it falls on. Then the powder, his light gone red, a miners'
	cart, and up the whole road and out in twenty seconds.

	This module is what the pit IS and what is done in it. Beside it: Trial/Overseer (him, and what his light falls on), Trial/Stone
	(who is stone), Shared/World/Track, Lamp and PitMoves (where everything is at a given moment), configs/Pit (every number and word).

	NOTHING THAT MOVES IS MOVED HERE. It says when it began, as attributes on `Decorations.Area5.Pit` (server time); every screen works
	out the rest (Client/Controllers/PitController). What has come to rest is then put there on the server too.
	  CartS CartU CartV CartTo CartT   the cart of powder (Shared/World/PitMoves.writeCart)
	  Winch WinchAt WinchRate          how far the winch is turned, since when, how fast
	  BridgeAt LeverAt RopeAt LitAt BlastAt RideAt   when each of these began
	  Stretch                          1 to the bridge, 2 to the crane, 3 after it
	On a character: `Rides` (the seat in the miners' cart). PitEvent: shatter, blast, blow.

	IT GOES ON AFTER ITS ERRAND IS DONE, until nobody is left in the pit: far down in the dust a red light goes round.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Lamp = require(ReplicatedStorage.Shared.World.Lamp)
local Net = require(ReplicatedStorage.Shared.Net)
local PitMoves = require(ReplicatedStorage.Shared.World.PitMoves)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Track = require(ReplicatedStorage.Shared.World.Track)
local PropModels = require(script.Parent.Parent.Parent.Domain.PropModels)
local CombatService = require(script.Parent.Parent.CombatService)
local DeathService = require(script.Parent.Parent.DeathService)
local EnemyAIService = require(script.Parent.Parent.EnemyAIService)
local EnemyService = require(script.Parent.Parent.EnemyService)
local LootService = require(script.Parent.Parent.LootService)
local ProjectileService = require(script.Parent.Parent.ProjectileService)
local WeaponVisualService = require(script.Parent.Parent.WeaponVisualService)
local Cue = require(script.Parent.Cue)
local Fixture = require(script.Parent.Fixture)
local Overseer = require(script.Parent.Overseer)
local Read = require(script.Parent.Read)
local Stone = require(script.Parent.Stone)
local Util = require(script.Parent.Util)

local Pit = {}

local PLACE = "Decorations.Area5.Pit"
local TICK = 0.05
local FEET = 3 -- from the middle of a body down to its soles
local DEAD_MIDDLE = 2.5 -- the same for one of the dead
local ARROWS = 12 -- he turns to an arrow that lands, and then to none for so long

-- What a run moves or takes away, as it was built: a second run in the same server finds it so again.
type Kept = { part: BasePart, at: CFrame, clear: number, collide: boolean, query: boolean }
local home: { [string]: { Kept } } = {}
-- Ends the pit of the run before, should it still go on.
local endLast: (() -> ())? = nil

type One = { player: Player, character: Model, root: BasePart, at: Vector3, s: number, side: number, up: number, crouched: boolean }
type Dead = { id: string, model: Model, stone: boolean }
type Group = { spec: any, spots: { Vector3 }, s: number, woken: boolean }

local function clock(): number
	return Workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function inPit(at: Vector3): boolean
	return at.Z < -988 and at.Z > -1221.5 and math.abs(at.X) < 188 and at.Y > -70
end

function Pit.create(ctx: any, _def: any)
	local cfg = Config.get("Pit")
	local W, S = cfg.Words, cfg.Sounds
	local shape, road = Track.shape(cfg), Track.spiral(cfg)
	local ride = Track.ride(cfg, road)
	local event = Net.getEvent("PitEvent")
	local ask = Net.getEvent("RequestPit")

	local MOUTH = road:at(road:sAt(road:lastDegrees())).Position
	local AT = {
		bridge = road:sAt(cfg.Bridge.From) - cfg.Bridge.Stop,
		crane = road:sAt(cfg.Crane.Points) - cfg.Crane.Stop,
		rock = road:sAt(cfg.Rock.At) - cfg.Rock.Stop,
		bottom = road:sAt(road:lastDegrees()) - cfg.Fuse.Stop,
	}
	local ORDER = { "bridge", "crane", "rock", "bottom" }
	local OVER = road:sAt(cfg.Bridge.To) + 4 -- the cart has crossed

	local connections: { RBXScriptConnection } = {}
	local offArrows: (() -> ())? = nil
	local running, over = false, false
	local folder: Instance = Workspace -- (Decorations.Area5.Pit: what the screens read)
	local boss: any = nil
	local stone: any = nil

	-- the cart
	local roll: Track.Roll = { s = cfg.Cart.Start, u = 0, v = 0, t = 0, to = AT.bridge }
	local cart: Model? = nil
	local lift = 0
	local placedAt = -1 -- where the server's own cart stands
	local chocked = -1
	local pushing: { [Player]: number } = {} -- when each last said that they push
	local told: { [Player]: boolean } = {} -- who has been told how to push
	local stretch = 1
	local done: { [string]: boolean } = {}
	-- the winch
	local winch = { done = 0, rate = 0, hands = 0, holders = {} :: { [Player]: boolean }, prompt = nil :: ProximityPrompt?, noise = 0 }
	-- what has begun
	local bridgeAt: number?, leverAt: number?, ropeAt: number?, litAt: number?, blastAt: number?, rideAt: number? = nil, nil, nil, nil, nil, nil
	-- the dead
	local dead: { [string]: Dead } = {}
	local groups: { Group } = {}
	local showing: { one: Dead, began: number?, atCart: number?, turned: number? }? = nil
	local shownAt: number? = nil -- since when his light is in earnest
	-- the way out
	local seats: { [Player]: number } = {}
	local firstIn: number? = nil
	local goPrompt: ProximityPrompt? = nil
	local boardPrompt: ProximityPrompt? = nil
	local knelt = false
	local beats: { { at: number, kind: string, judged: boolean, ducked: { [Player]: boolean } } } = {}
	local movedAt = 0
	local arrived = false
	-- the rest
	local lineNow = ""
	local lastArrow = -math.huge
	local tops: { [Player]: number } = {}
	local leftOutAt = 0
	local emptyFor = 0

	local function find(name: string): Instance?
		return Util.find(PLACE .. "." .. name)
	end
	local function mark(name: string): BasePart?
		local m = find("Marks." .. name)
		return if m and m:IsA("BasePart") then m else nil
	end
	local function placeOf(name: string): Vector3
		local m = mark(name)
		return if m then m.Position else MOUTH
	end

	-- A thing of the place that this run may move or take away: as it was built, and noted the first time.
	local function keep(name: string): Model?
		local m = find(name)
		if not (m and m:IsA("Model")) then
			ctx.warn("pit: nothing is called " .. name)
			return nil
		end
		local kept = home[name]
		if not kept then
			local list: { Kept } = {}
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(list, { part = p, at = p.CFrame, clear = p.Transparency, collide = p.CanCollide, query = p.CanQuery })
				end
			end
			home[name] = list
			return m
		end
		for _, k in kept do
			local p = k.part
			p.Transparency, p.CanCollide, p.CanQuery = k.clear, k.collide, k.query
			if p.Anchored then
				p.CFrame = k.at -- (what hangs on it comes with it)
			end
		end
		for _, d in m:GetDescendants() do
			if d:IsA("Light") or d:IsA("Fire") or d:IsA("ParticleEmitter") then
				(d :: any).Enabled = true
			end
		end
		return m
	end
	local function put(m: Model?, at: CFrame)
		local body = m and m.PrimaryPart
		if body then
			body.CFrame = at
		end
	end
	local function vanish(m: Model?)
		if not m then
			return
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency, d.CanCollide, d.CanQuery = 1, false, false
			elseif d:IsA("Light") or d:IsA("Fire") or d:IsA("ParticleEmitter") then
				(d :: any).Enabled = false
			end
		end
	end
	-- (the first bay of the trestle is built unseen: it lies over the rails of the road)
	local function appear(m: Model?)
		if not m then
			return
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = 0
			end
		end
		m:SetAttribute("Laid", true)
	end

	local function waking(name: string)
		local m = mark(name)
		if m then
			DeathService.setRespawnPoint(m.CFrame)
		end
	end
	local function say(name: string, value: any)
		folder:SetAttribute(name, value)
	end

	--======================================================================
	-- The cart
	--======================================================================
	local function cartNow(t: number): (number, number)
		return Track.roll(cfg.Cart, roll, t)
	end
	local function setRoll(t: number, v: number, to: number?)
		local s, u = cartNow(t)
		roll = { s = s, u = u, v = v, t = t, to = to or roll.to }
		PitMoves.writeCart(folder, roll)
	end
	local function nextStop(): number
		for _, name in ORDER do
			if not done[name] then
				return (AT :: any)[name]
			end
		end
		return AT.bottom
	end
	local function ready(name: string)
		if done[name] then
			return
		end
		done[name] = true
		setRoll(clock(), roll.v, nextStop())
		local n = 0
		for _, one in ORDER do
			n += if done[one] then 1 else 0
		end
		ctx.progress(n, #ORDER)
	end

	-- It goes to pieces.
	local function shatter(one: Dead)
		dead[one.id] = nil
		stone.forgetDead(one.id)
		local at = one.model:GetPivot().Position
		event:FireAllClients({ kind = "shatter", at = at, size = 1 })
		Cue.play(at, S.Shatter)
		pcall(EnemyService.despawn, one.id)
	end

	local function stepCart(t: number, living: { One })
		if blastAt then
			return
		end
		local s, speed = cartNow(t)
		local back = s - cfg.Cart.Size.Z / 2
		local now = os.clock()
		local hands = 0
		for _, one in living do
			local since = pushing[one.player]
			local behind = one.s <= back + 1.6 and one.s >= back - cfg.Cart.Reach - cfg.Cart.Slack
			local beside = math.abs(one.side) <= cfg.Cart.Beside + 0.6 and math.abs(one.up - FEET) < 3.4
			if since and now - since <= cfg.Cart.Lost and behind and beside and not stone.isStone(one.player) then
				hands += 1
			elseif behind and beside and not told[one.player] and s < AT.bridge - 20 then
				-- (once, to whoever stands there and does not know)
				told[one.player] = true
				Net.getEvent("ObjectiveHint"):FireClient(one.player, { source = "pit", text = W.HowToPush })
				task.delay(6, function()
					if one.player.Parent then
						Net.getEvent("ObjectiveHint"):FireClient(one.player, { source = "pit", text = nil })
					end
				end)
			end
		end
		local free = s < roll.to - 0.02
		local v = if hands > 0 and free then cfg.Cart.Speeds[math.min(hands, #cfg.Cart.Speeds)] else 0
		if v ~= roll.v then
			setRoll(t, v)
		end
		if v > 0 and boss then
			boss.stirs(t)
		end
		if speed < 0.01 and math.abs(placedAt - s) > 0.01 then
			-- it stands: the server's own copy is put there (whoever comes late, an arrow, the dead)
			placedAt = s
			put(cart, PitMoves.cartFrame(road, s, lift))
			if not free and chocked ~= roll.to then
				chocked = roll.to
				Cue.play(road:at(s).Position, S.Chock)
			end
		end
		-- whoever of the dead stands on the rails before it
		if speed > 2 then
			local front = s + cfg.Cart.Size.Z / 2
			for id, one in dead do
				local at = one.model:GetPivot().Position
				if (at - road:at(front).Position).Magnitude < 6 then
					local ds, side = road:near(at)
					if ds > front - 2.5 and ds < front + 1.8 and math.abs(side) < 3.4 then
						if one.stone then
							shatter(one)
						else
							CombatService.applyDamage({
								sourceId = nil,
								targetId = id,
								amount = 1e6,
								damageType = "Physical",
								flags = { slay = true, ignoreInvulnerability = true },
							} :: any)
						end
					end
				end
			end
		end
		local on = if s < OVER then 1 elseif s < AT.crane + cfg.Crane.Stop + 6 then 2 else 3
		if on ~= stretch then
			stretch = on
			say("Stretch", on)
		end
	end

	--======================================================================
	-- The bridge
	--======================================================================
	local function letFall(t: number)
		if bridgeAt then
			return
		end
		bridgeAt = t
		say("Winch", 1)
		say("WinchRate", 0)
		say("BridgeAt", t)
		if winch.prompt then
			winch.prompt.Enabled = false
		end
		local bridge = find("Stations.Bridge")
		local mid = road:at((road:sAt(cfg.Bridge.From) + road:sAt(cfg.Bridge.To)) / 2).Position
		Cue.play(mid, S.Creak)
		task.delay(cfg.Bridge.Falls, function()
			if not running then
				return
			end
			local lies = bridge and bridge:GetAttribute("Lies")
			if bridge and bridge:IsA("Model") and typeof(lies) == "CFrame" then
				put(bridge, lies)
			end
			Cue.play(mid, S.Timber)
			Cue.play(mid, S.Boom)
			if boss then
				boss.noise(mid, clock())
			end
			ready("bridge")
			waking("RespawnA")
		end)
	end

	local function setUpWinch()
		local at = mark("Winch")
		if not at then
			ctx.warn("pit: no mark Winch")
			letFall(clock())
			return
		end
		local words = cfg.Prompts.Winch
		local prompt = Util.prompt(ctx.folder, at.Position, "PitWinch", words[1], words[2], cfg.Bridge.Seconds + 8, 8)
		prompt:SetAttribute("Filled", 0)
		winch.prompt = prompt
		table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function(player: Player)
			winch.holders[player] = true
		end))
		table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function(player: Player)
			winch.holders[player] = nil
		end))
	end

	local function stepWinch(dt: number, t: number, living: { One })
		local prompt = winch.prompt
		if bridgeAt or not prompt then
			return
		end
		local hands = 0
		local spot = placeOf("Winch")
		for _, one in living do
			if winch.holders[one.player] and (one.at - spot).Magnitude < 11 and not stone.isStone(one.player) then
				hands += 1
			end
		end
		local rate = if hands > 0 then 1 + cfg.Bridge.More * (hands - 1) else 0
		winch.done += rate * dt
		winch.hands = hands
		local share = math.clamp(winch.done / cfg.Bridge.Seconds, 0, 1)
		if rate ~= winch.rate then
			winch.rate = rate
			say("Winch", share)
			say("WinchAt", t)
			say("WinchRate", rate / cfg.Bridge.Seconds)
			if hands == 0 then
				prompt.HoldDuration = cfg.Bridge.Seconds - winch.done + 8
			end
		end
		if rate > 0 then
			prompt:SetAttribute("Filled", math.floor(share * 100) / 100)
			winch.noise -= dt
			if winch.noise <= 0 and boss then
				-- (iron on iron: for as long as it is turned the light stands before the mouth of the tunnel)
				winch.noise = 0.9
				boss.noise(placeOf("WinchLook"), t)
			end
		end
		if share >= 1 then
			letFall(t)
		end
	end

	--======================================================================
	-- The points
	--======================================================================
	local function throwPoints(t: number)
		if leverAt then
			return
		end
		leverAt = t
		say("LeverAt", t)
		Cue.play(placeOf("Lever"), S.Iron)
		task.delay(cfg.Crane.Turns + 0.25, function()
			if not running then
				return
			end
			for i = 1, 2 do
				local tongue = find("Stations.Tongue" .. i)
				local main = tongue and tongue:GetAttribute("Main")
				if tongue and tongue:IsA("Model") and typeof(main) == "CFrame" then
					put(tongue, main)
				end
			end
			Cue.play(placeOf("Points"), S.Iron)
			if boss then
				boss.noise(placeOf("Points"), clock())
			end
			ready("crane")
			waking("RespawnB")
		end)
	end

	--======================================================================
	-- The rock
	--======================================================================
	local function cutRope(t: number)
		if ropeAt then
			return
		end
		ropeAt = t
		say("RopeAt", t)
		vanish(find("Stations.HoldRope") :: Model?)
		local R = cfg.Rock
		local rock = find("Stations.Boulder")
		local place = if rock and rock:IsA("Model") and rock.PrimaryPart then rock.PrimaryPart.CFrame else road:at(road:sAt(R.At))
		Cue.play(placeOf("Rope"), S.Rope)
		task.delay(R.Swings * 0.45, function()
			Cue.play(place.Position, S.Swing)
		end)
		task.delay(R.Swings, function()
			Cue.play(place.Position, S.Struck)
			Cue.play(place.Position, S.Timber)
		end)
		task.delay(R.Falls, function()
			if not running then
				return
			end
			local facts = { rope = t } :: any
			local rests = PitMoves.boulder(cfg, place, facts, t + 30)
			Cue.play(rests.Position, S.Boom)
			Cue.play(rests.Position, S.Stones)
			if boss then
				-- he looks where it fell; and then he comes to see who did it
				boss.noise(rests.Position, clock())
				boss.looks()
			end
			task.delay(3, function()
				if running and rock and rock:IsA("Model") then
					put(rock, rests)
				end
			end)
		end)
		task.delay(R.Swings + 0.8, function()
			if running then
				ready("rock")
				waking("RespawnC")
			end
		end)
	end

	--======================================================================
	-- The powder
	--======================================================================
	local function blast(t: number)
		if blastAt then
			return
		end
		blastAt = t
		say("BlastAt", t)
		local at = road:at((cartNow(t))).Position + Vector3.new(0, 4, 0)
		event:FireAllClients({ kind = "blast", at = at })
		Cue.play(at, S.Blast)
		Cue.play(at, S.Timber)
		Cue.play(at, S.Stones)
		vanish(cart)
		vanish(find("Stations.Fallen") :: Model?)
		for _, one in table.clone(dead) :: { [string]: Dead } do
			shatter(one)
		end
		stone.freeAll()
		waking("RespawnC")
		if boss then
			boss.red(t, (cartNow(t)))
		end
		if boardPrompt then
			boardPrompt.Enabled = true
		end
	end

	local function lightFuse(t: number)
		if litAt then
			return
		end
		litAt = t
		say("LitAt", t)
		task.delay(cfg.Fuse.Seconds, function()
			if running then
				blast(clock())
			end
		end)
	end

	-- The cart is at the bottom: there is something to light.
	local fusePrompt: ProximityPrompt? = nil
	local function setUpFuse()
		local words = cfg.Prompts.Fuse
		local at = (road:at(AT.bottom) * CFrame.new(0.9, 3.9, -4.9)).Position
		local prompt = Util.prompt(ctx.folder, at, "PitFuse", words[1], words[2], cfg.Fuse.Hold, 9)
		fusePrompt = prompt
		table.insert(connections, prompt.Triggered:Connect(function()
			prompt.Enabled = false
			lightFuse(clock())
		end))
	end

	--======================================================================
	-- The way out
	--======================================================================
	local function inTunnel(at: Vector3): boolean
		return at.Z > MOUTH.Z + 5 and at.Z < MOUTH.Z + 42 and math.abs(at.X - MOUTH.X) < 10 and at.Y < -24
	end

	-- where the middle of whoever has this seat is, when the cart stands at `line`
	local function seated(index: number, line: CFrame): CFrame
		return line * PitMoves.seat(cfg, index, cfg.Ride.Sits)
	end

	local function board(player: Player)
		if seats[player] or arrived then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (character and root and root:IsA("BasePart") and DeathService.isAlive(player)) or character:GetAttribute("Caught") then
			return
		end
		local taken: { [number]: boolean } = {}
		for _, i in seats do
			taken[i] = true
		end
		local index = 1
		while taken[index] do
			index += 1
		end
		if index > cfg.Ride.Seats then
			return
		end
		seats[player] = index
		firstIn = firstIn or clock()
		pcall(WeaponVisualService.setDrawn, player, false)
		root.Anchored = true
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = seated(index, ride:at(cfg.Ride.Start))
		character:SetAttribute("ScenePose", "ride")
		character:SetAttribute("Rides", index)
	end

	local function go(t: number, living: { One })
		if rideAt then
			return
		end
		-- whoever lives rides
		for _, one in living do
			board(one.player)
		end
		rideAt = t
		say("RideAt", t)
		if goPrompt then
			goPrompt.Enabled = false
		end
		if boardPrompt then
			boardPrompt.Enabled = false
		end
		vanish(find("Ride.GoRope") :: Model?)
		appear(find("Ride.Bay") :: Model?)
		Cue.play(placeOf("Go"), S.Rope)
		Cue.play(placeOf("Wagon"), S.Struck)
		if boss then
			boss.ride(t, AT.bottom)
		end
		for _, beat in cfg.Ride.Beats do
			table.insert(beats, { at = t + PitMoves.passes(cfg, road, ride, beat.deg), kind = beat.kind, judged = false, ducked = {} })
		end
	end

	local function arrive(t: number)
		arrived = true
		local last = ride:at(ride.length)
		local wagon = find("Ride.Wagon")
		local up = wagon and wagon:GetAttribute("Lift")
		if wagon and wagon:IsA("Model") then
			put(wagon, last * CFrame.new(0, if typeof(up) == "number" then up else 0, 0))
		end
		local fallen = find("Ride.FallenBeam")
		local down = fallen and fallen:GetAttribute("Down")
		if fallen and fallen:IsA("Model") and typeof(down) == "CFrame" then
			put(fallen, down)
		end
		waking("Rest")
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Workspace.Terrain }
		for player, index in seats do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if character and root and root:IsA("BasePart") then
				-- over the side one sat at
				local seat = PitMoves.seat(cfg, index, 0)
				local off = last * CFrame.new(if seat.X < 0 then -4.6 else 4.6, 0, seat.Z)
				local hit = Workspace:Raycast(off.Position + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), params)
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				local tall = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
				local y = (if hit then hit.Position.Y else cfg.Ground) + tall + 0.05
				character:SetAttribute("Rides", nil)
				character:SetAttribute("ScenePose", nil)
				local look = flat(last.LookVector)
				root.CFrame = CFrame.lookAlong(Vector3.new(off.X, y, off.Z), look)
				root.Anchored = false
			end
		end
		table.clear(seats)
		if boss then
			boss.gone(t, AT.bottom)
		end
		Cue.play(last.Position, S.Straw)
		ctx.note(W.Free, 6)
		task.delay(1.6, function()
			if running and not over then
				ctx.done()
			end
		end)
	end

	local function stepRide(t: number, living: { One })
		if not blastAt or arrived then
			return
		end
		if not knelt then
			for _, one in living do
				if inTunnel(one.at) then
					knelt = true
					if boss then
						boss.kneel()
					end
					break
				end
			end
		end
		local began = rideAt
		if not began then
			local first = firstIn
			if first then
				local all = true
				for _, one in living do
					all = all and seats[one.player] ~= nil
				end
				if t - first > cfg.Ride.Most then
					go(t, living)
				elseif goPrompt then
					-- (nothing is offered that does nothing)
					local may = all or t - first > cfg.Ride.Wait
					goPrompt:SetAttribute("Ready", may)
					goPrompt.Enabled = may
				end
			end
			return
		end
		-- what comes over the rails: whoever sits upright just then is struck
		for _, beat in beats do
			if beat.judged or t < beat.at - cfg.Ride.Forgives then
				continue
			end
			for player in seats do
				if player:GetAttribute("Crouching") == true then
					beat.ducked[player] = true
				end
			end
			if t > beat.at + cfg.Ride.Forgives then
				beat.judged = true
				for player in seats do
					if not beat.ducked[player] then
						event:FireClient(player, { kind = "blow", beat = beat.kind })
						local entity = player.Character and CombatService.getEntityByInstance(player.Character)
						if entity and entity:isAlive() then
							CombatService.applyDamage({
								sourceId = nil,
								targetId = entity.id,
								amount = math.min(cfg.Ride.Blow, math.max(0, entity.health.current - 1)),
								damageType = "Physical",
								flags = { ignoreInvulnerability = true },
							} :: any)
						end
					end
				end
			end
		end
		-- (the screens carry the riders; the server's own copy follows ten times a second, for whoever asks where they are)
		local line = PitMoves.wagon(cfg, ride, began, t)
		if t - movedAt > 0.1 then
			movedAt = t
			for player, index in seats do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					root.CFrame = seated(index, line)
				end
			end
		end
		if t - began > cfg.Ride.Seconds + 0.5 then
			arrive(t)
		end
	end

	local function setUpWayOut()
		vanish(find("Ride.Bay") :: Model?)
		local words = cfg.Prompts.Board
		local b = Util.prompt(ctx.folder, placeOf("Wagon"), "PitBoard", words[1], words[2], 0.2, 10)
		b.Enabled = false
		boardPrompt = b
		table.insert(connections, b.Triggered:Connect(function(player: Player)
			board(player)
		end))
		local cut = cfg.Prompts.Go
		local g = Util.prompt(ctx.folder, placeOf("Go"), "PitGo", cut[1], cut[2], cfg.Ride.Hold, 9)
		g.Enabled = false
		g:SetAttribute("Reach", 8) -- (it is cut from the seats of the first plank)
		goPrompt = g
		table.insert(connections, g.Triggered:Connect(function(player: Player)
			if rideAt or not seats[player] or g:GetAttribute("Ready") ~= true then
				return
			end
			g:SetAttribute("Cut", true)
		end))
	end

	--======================================================================
	-- The dead
	--======================================================================
	local function groundAt(at: Vector3): number
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Workspace.Terrain }
		local hit = Workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), params)
		return if hit then hit.Position.Y else at.Y
	end

	local function raise(unit: string, at: Vector3, mult: number): Dead?
		local ok, id = pcall(EnemyService.spawn, unit, at, mult, groundAt(at))
		if not ok then
			ctx.warn("pit: one of the dead would not come: " .. tostring(id))
			return nil
		end
		local entity = CombatService.getEntity(id)
		local m = entity and entity.model
		if not (m and m:IsA("Model")) then
			return nil
		end
		local one: Dead = { id = id, model = m, stone = false }
		dead[id] = one
		return one
	end

	local function setUpDead()
		for _, spec in cfg.Dead.Groups do
			local spots: { Vector3 } = {}
			local first = math.huge
			for _, name in spec.Marks do
				local m = mark(name)
				if m then
					table.insert(spots, m.Position)
					first = math.min(first, (road:near(m.Position)))
				end
			end
			if #spots > 0 then
				table.insert(groups, { spec = spec, spots = spots, s = first, woken = false })
			end
		end
	end

	local function wakeDead(living: { One })
		if blastAt then
			return
		end
		for _, group in groups do
			if group.woken then
				continue
			end
			for _, one in living do
				if one.s > group.s - cfg.Dead.Wakes and one.s < group.s + 40 and one.up < 14 then
					group.woken = true
					local n = #Players:GetPlayers()
					local mult = Scaling.combine(Scaling.forPlayers(n), Scaling.forArea(ctx.area)).enemyHealthMult
					for i = 1, math.min(#group.spots, Scaling.many(group.spec, n)) do
						local raised = raise(group.spec.id, group.spots[i], mult)
						if raised then
							local tune = table.clone(cfg.Dead.Tune)
							tune.spawnPosition = group.spots[i]
							pcall(EnemyAIService.tune, raised.id, tune)
						end
					end
					break
				end
			end
		end
	end

	--======================================================================
	-- The first showing
	--======================================================================
	local function setUpShowing()
		local spot = (road:at(cfg.Showing.At) * CFrame.new(cfg.Showing.Side, 0, 0)).Position
		local one = raise(cfg.Showing.Unit, spot, 1)
		if one then
			EnemyAIService.hold(one.id, true)
			local up = road:at(cfg.Showing.At - 6).Position
			local at = one.model:GetPivot().Position
			one.model:PivotTo(CFrame.lookAt(at, Vector3.new(up.X, at.Y, up.Z)))
			showing = { one = one, began = nil, atCart = nil, turned = nil }
		end
	end

	-- From now on his light is in earnest.
	local function inEarnest(t: number)
		showing = nil
		shownAt = t
		say("ShownAt", t) -- (from here on the picture of whoever stands in it goes grey: Client/Controllers/StoneController)
		if boss then
			boss.begin(t, (cartNow(t)))
		end
		ctx.note(W.Rule, 9)
	end

	local function show(t: number, living: { One })
		if shownAt then
			return
		end
		local s = showing
		local P = cfg.Showing
		local entity = s and CombatService.getEntity(s.one.id)
		if not s or not s.one.model.Parent or not (entity and entity:isAlive()) then
			-- (somebody has shot him, or there was nobody: then the light begins its round when they come to the cart)
			for _, one in living do
				if one.s > 24 or (one.at - road:at(cfg.Cart.Start).Position).Magnitude < 12 then
					inEarnest(t)
					return
				end
			end
			return
		end
		local m = s.one.model
		local at = m:GetPivot().Position
		if not s.began then
			local looks = false
			for _, one in living do
				local to = flat(at - one.at)
				if to.Magnitude < P.Near and to.Magnitude > 0.1 and to.Unit:Dot(flat(one.root.CFrame.LookVector).Unit) > P.Look then
					looks = true
				end
				if (one.at - road:at(cfg.Cart.Start).Position).Magnitude < 16 then
					s.atCart = s.atCart or t
				end
			end
			if not looks and not (s.atCart and t - (s.atCart :: number) > P.Latest) then
				return
			end
			s.began = t
			m:SetAttribute("State", "Walk")
			m:SetAttribute("Move", P.Pace)
			if boss then
				local meets = road:at(P.At - P.Pace * P.Before)
				boss.show(t, (meets * CFrame.new(P.Side, 3, 0)).Position, P.Before, (cartNow(t)))
			end
			return
		end
		local dt = t - (s.began :: number)
		if not s.turned then
			local on = math.max(P.Walks, P.At - P.Pace * dt)
			local c = road:at(on) * CFrame.new(P.Side, 0, 0)
			local y = groundAt(c.Position) + DEAD_MIDDLE
			local look = flat(-c.LookVector)
			m:PivotTo(CFrame.lookAlong(Vector3.new(c.X, y, c.Z), look))
			local lit = if boss then boss.lit(Vector3.new(c.X, y, c.Z), false, {}) else 0
			if stone.feelDead(s.one.id, m, if lit > 0 or dt > P.Before + 0.2 then 4 else 0, TICK, t) then
				s.turned, s.one.stone = t, true
				Cue.play(m:GetPivot().Position, S.Turned)
			end
		elseif t - s.turned > P.Then then
			inEarnest(t)
		end
	end

	--======================================================================
	-- His light on everybody
	--======================================================================
	local function boxes(t: number, living: { One }): { Lamp.Box }
		local list: { Lamp.Box } = {}
		if not blastAt then
			table.insert(list, { cf = PitMoves.cartFrame(road, (cartNow(t)), lift), size = cfg.Cart.Size })
		end
		for _, one in dead do
			if one.stone then
				table.insert(list, { cf = one.model:GetPivot(), size = cfg.Dead.Box })
			end
		end
		return list
	end

	local function stepLight(dt: number, t: number, living: { One })
		local list = boxes(t, living)
		local red = boss.pose().red
		local after = if red then cfg.Stone.RedAfter else cfg.Stone.After
		local since = shownAt
		-- (the first time it goes over them it only shows them what it does)
		local most = if since and t - since < cfg.Lamp.Rounds[1] then cfg.Showing.First else nil
		for _, one in living do
			if seats[one.player] or not since or rideAt then
				continue
			end
			stone.feel(one.player, boss.lit(one.at, one.crouched, list), dt, t, after, most)
		end
		for id, one in dead do
			if one.stone or not since then
				continue
			end
			local entity = CombatService.getEntity(id)
			if not (entity and entity:isAlive()) or not one.model.Parent then
				dead[id] = nil
				stone.forgetDead(id)
				continue
			end
			local at = one.model:GetPivot().Position
			if stone.feelDead(id, one.model, boss.lit(at, false, list), dt, t) then
				one.stone = true
				Cue.play(at, S.Turned)
			end
		end
	end

	-- What the light goes through: whoever has a body, and what stands elsewhere on the screens than here.
	local function leaveOut()
		local list: { Instance } = {}
		for _, player in Players:GetPlayers() do
			if player.Character then
				table.insert(list, player.Character)
			end
		end
		for _, m in Workspace:GetChildren() do
			if m.Name == "SpawnedUnit" or m.Name == "Projectiles" or m.Name == "Cues" or m.Name == "Loot" then
				table.insert(list, m)
			end
		end
		for _, name in { "Stations.Cart", "Stations.Bucket", "Stations.HoldRope", "Ride.Wagon", "Ride.Bay" } do
			local m = find(name)
			if m then
				table.insert(list, m)
			end
		end
		table.insert(list, ctx.folder)
		boss.leaveOut(list)
	end

	-- the hook has somebody
	local function took(id: string)
		for _, player in Players:GetPlayers() do
			if tostring(player.UserId) == id then
				stone.take(player, boss.model, "overseer", cfg.Lamp.Take)
			end
		end
	end

	--======================================================================
	-- What they are told
	--======================================================================
	local function line(t: number, living: { One }): string
		if arrived then
			return W.Free
		elseif rideAt then
			return W.Hold
		elseif blastAt then
			local inside, aboard = false, false
			for _, one in living do
				aboard = aboard or seats[one.player] ~= nil
				inside = inside or inTunnel(one.at)
			end
			local open = goPrompt ~= nil and goPrompt:GetAttribute("Ready") == true
			return if aboard and open then W.Cut elseif inside or aboard then W.Board else W.Tunnel
		elseif litAt then
			return W.Away
		end
		local s = cartNow(t)
		if not done.bridge and (s > AT.bridge - 6 or bridgeAt) then
			return W.Bridge
		elseif done.bridge and not done.crane and s > AT.crane - 6 then
			return W.Crane
		elseif done.crane and not done.rock and s > AT.rock - 6 then
			return W.Rock
		elseif s > AT.bottom - 1 then
			return W.Light
		end
		return W.Push
	end

	-- Who slides down a wall of rock is not hurt, but he hears it.
	local function falls(t: number, living: { One })
		for _, one in living do
			local v = one.root.AssemblyLinearVelocity.Y
			local top = tops[one.player]
			if v < -24 then
				tops[one.player] = math.max(top or -math.huge, one.at.Y)
			elseif top and v > -4 then
				tops[one.player] = nil
				if top - one.at.Y > 9 and boss and shownAt then
					boss.noise(one.at, t)
					Cue.play(one.at, S.Stones)
				end
			end
		end
	end

	--======================================================================
	-- The chests, the page
	--======================================================================
	local function setUpChests()
		for i, holds in cfg.Chests do
			local at = mark("Chest" .. i)
			local chest = at and PropModels.chest(ctx.folder, at.CFrame, 2.1)
			if at and chest then
				local prompt = Util.prompt(ctx.folder, at.Position + Vector3.new(0, 1.6, 0), "PitChest" .. i, "Open", "Old chest", 1, 8)
				table.insert(connections, prompt.Triggered:Connect(function(player: Player)
					if chest:GetAttribute("Turned") then
						return
					end
					prompt.Enabled = false
					Fixture.turn(chest)
					LootService.grant(player, holds, at.Position + Vector3.new(0, 2, 0))
				end))
			end
		end
	end

	--======================================================================
	-- Its life
	--======================================================================
	local function gather(): ({ One }, number)
		local living: { One } = {}
		local bodies = 0
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not (character and humanoid and root and root:IsA("BasePart")) or not inPit(root.Position) then
				continue
			end
			bodies += 1
			if humanoid.Health <= 0 or not DeathService.isAlive(player) or character:GetAttribute("Caught") ~= nil then
				continue
			end
			local s, side, up = road:near(root.Position)
			table.insert(living, {
				player = player,
				character = character,
				root = root,
				at = root.Position,
				s = s,
				side = side,
				up = up,
				crouched = player:GetAttribute("Crouching") == true,
			})
		end
		return living, bodies
	end

	local finish: () -> ()
	local function tick(dt: number)
		local t = clock()
		local living, bodies = gather()
		stepCart(t, living)
		stepWinch(dt, t, living)
		show(t, living)
		wakeDead(living)
		falls(t, living)
		if boss then
			if t - leftOutAt > 0.5 then
				leftOutAt = t
				leaveOut()
			end
			local souls = {}
			for _, one in living do
				if not seats[one.player] then
					table.insert(souls, { id = tostring(one.player.UserId), at = one.at, s = one.s, stone = stone.isStone(one.player) })
				end
			end
			boss.step(t, { cart = (cartNow(t)), stretch = stretch, souls = souls })
			stepLight(dt, t, living)
		end
		if goPrompt and goPrompt:GetAttribute("Cut") and not rideAt then
			go(t, living)
		end
		stepRide(t, living)
		if not fusePrompt and not litAt and cartNow(t) > AT.bottom - 0.05 then
			setUpFuse()
		end
		local text = line(t, living)
		if text ~= lineNow and not over then
			lineNow = text
			ctx.hint(text)
		end
		emptyFor = if bodies > 0 then 0 else emptyFor + dt
		if over and emptyFor > 4 then
			finish()
		end
	end

	finish = function()
		running = false
		if endLast == finish then
			endLast = nil
		end
		for player in seats do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if character and root and root:IsA("BasePart") then
				character:SetAttribute("Rides", nil)
				character:SetAttribute("ScenePose", nil)
				root.Anchored = false
			end
		end
		table.clear(seats)
		if stone then
			stone.stop()
		end
		if boss then
			boss.stop()
		end
		for id in dead do
			pcall(EnemyService.despawn, id)
		end
		table.clear(dead)
	end

	local handle = {
		start = function()
			if running then
				return
			end
			local place = Util.find(PLACE)
			if not (place and find("Marks") and find("Stations.Cart") and find("Ride.Wagon")) then
				ctx.warn("pit: not built (run tools/BuildPit.luau); the gate opens without it")
				ctx.done()
				return
			end
			if endLast then
				endLast()
			end
			endLast = finish
			running = true
			folder = place
			for _, name in { "Bridge", "Winch", "Lever", "Tongue1", "Tongue2", "Boulder", "Bucket", "HoldRope", "Fallen" } do
				keep("Stations." .. name)
			end
			cart = keep("Stations.Cart")
			local up = cart and cart:GetAttribute("Lift")
			lift = if typeof(up) == "number" then up else 3.8
			for _, name in { "Wagon", "Weight", "GoRope", "Bay", "FallenBeam" } do
				keep("Ride." .. name)
			end
			local t = clock()
			for _, name in { "ShownAt", "BridgeAt", "LeverAt", "RopeAt", "LitAt", "BlastAt", "RideAt" } do
				say(name, nil)
			end
			say("Stretch", 1)
			say("Winch", 0)
			say("WinchAt", t)
			say("WinchRate", 0)
			roll = { s = cfg.Cart.Start, u = 0, v = 0, t = t, to = AT.bridge }
			PitMoves.writeCart(folder, roll)
			ctx.progress(0, #ORDER)

			stone = Stone.create(ctx, cfg, {
				turned = function(player: Player)
					Cue.play((player.Character :: Model):GetPivot().Position, S.Turned)
					if #Players:GetPlayers() > 1 then
						ctx.note(W.Friend:format(player.DisplayName), 5)
					end
				end,
				free = function(player: Player)
					local character = player.Character
					if character then
						Cue.play(character:GetPivot().Position, S.Shatter)
					end
				end,
			})
			boss = Overseer.create(cfg, road, shape, {
				took = took,
				say = function(word: string)
					local text = W[word]
					if text and not litAt then
						ctx.note(text, 3.5)
					end
				end,
			})
			if not boss then
				ctx.warn("pit: he has no body on the shelf (tools/BuildPit \"body\"): nobody is turned to stone here")
			end

			setUpWinch()
			local function hold(name: string, words: { string }, seconds: number, reach: number, fn: (number) -> ())
				local at = mark(name)
				if not at then
					ctx.warn("pit: no mark " .. name)
					fn(clock())
					return
				end
				local prompt = Util.prompt(ctx.folder, at.Position, "Pit" .. name, words[1], words[2], seconds, reach)
				table.insert(connections, prompt.Triggered:Connect(function()
					prompt.Enabled = false
					fn(clock())
				end))
			end
			hold("Lever", cfg.Prompts.Lever, cfg.Crane.Hold, 8, throwPoints)
			hold("Rope", cfg.Prompts.Rope, cfg.Rock.Hold, 8, cutRope)
			setUpWayOut()
			setUpChests()
			setUpDead()
			setUpShowing()
			local page = mark("Page")
			if page then
				local look = page.CFrame.LookVector
				Read.place(ctx, PLACE .. ".Marks.Page", cfg.Page.Title, cfg.Page.Sign, function()
					return cfg.Page.Lines
				end, function() end, { top = page.Position, yaw = math.deg(math.atan2(look.X, look.Z)) + 180 })
			end

			table.insert(connections, ask.OnServerEvent:Connect(function(player: Player, payload: any)
				if typeof(payload) ~= "table" then
					return
				end
				if payload.kind == "push" then
					if payload.on == true then
						pushing[player] = os.clock()
					else
						pushing[player] = nil
					end
				elseif payload.kind == "press" then
					stone.press(player)
				end
			end))
			table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
				pushing[player], seats[player], tops[player], winch.holders[player] = nil, nil, nil, nil
				stone.left(player)
			end))
			offArrows = ProjectileService.onLanded(function(at: Vector3, sourceId: string)
				local t2 = clock()
				if boss and shownAt and inPit(at) and t2 - lastArrow > ARROWS and sourceId:sub(1, #Constants.CombatId.PlayerPrefix) == Constants.CombatId.PlayerPrefix then
					lastArrow = t2
					boss.noise(at, t2)
				end
			end)

			task.spawn(function()
				while running do
					local dt = task.wait(TICK)
					local ok, err = pcall(tick, dt)
					if not ok then
						ctx.warn("pit: " .. tostring(err))
						task.wait(0.5)
					end
				end
				if offArrows then
					offArrows()
					offArrows = nil
				end
				for _, c in connections do
					c:Disconnect()
				end
				connections = {}
			end)
		end,

		-- The errand is done (the gate rises), or the run is over. What is in the pit goes on until nobody is.
		stop = function()
			over = true
		end,

		progress = function(): (number, number)
			local n = 0
			for _, name in ORDER do
				n += if done[name] then 1 else 0
			end
			return n, #ORDER
		end,

		dev = {
			state = function(): string
				local t = clock()
				local n, m = 0, 0
				for _, one in dead do
					n += 1
					m += if one.stone then 1 else 0
				end
				return ("cart=%.1f of %.1f v=%.1f stretch=%d he=%s dead=%d stone=%d line=%q%s%s%s%s"):format(
					(cartNow(t)), roll.to, roll.v, stretch, if boss then boss.mode() else "-", n, m, lineNow,
					if bridgeAt then " bridge" else "", if leverAt then " points" else "", if ropeAt then " rock" else "", if blastAt then " blast" else ""
				)
			end,
			boss = function(): any
				return boss
			end,
			stone = function(): any
				return stone
			end,
			-- the work of one station is done at once
			open = function(name: string)
				local t = clock()
				if name == "bridge" then
					letFall(t)
				elseif name == "crane" then
					throwPoints(t)
				elseif name == "rock" then
					cutRope(t)
				elseif name == "fuse" then
					lightFuse(t)
				elseif name == "blast" then
					blast(t)
				end
			end,
			-- the cart stands there at once
			cart = function(s: number)
				local t = clock()
				roll = { s = math.min(s, roll.to), u = 0, v = 0, t = t, to = roll.to }
				PitMoves.writeCart(folder, roll)
			end,
			-- his light is in earnest at once
			wake = function()
				if not shownAt then
					inEarnest(clock())
				end
			end,
			board = board,
			go = function()
				go(clock(), (gather()))
			end,
			who = function(): any
				return seats
			end,
		},
	}
	return handle
end

return Pit
