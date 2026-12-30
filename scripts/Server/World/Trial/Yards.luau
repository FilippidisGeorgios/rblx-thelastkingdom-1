--!strict
--[[
	Trial task: `yards` (areas 2 and 3 as one place, docs/systems/DrownedYards.md)

	THE DROWNED YARDS. The yards of the castle lie under a black lake. The way out is a gate at its bottom. Two sluices let the
	lake out, one step each; the party crosses it over roofs, walls, wagons and whatever floats, to the wheels of the two. What
	lives in it feels the water: whoever is in it is hunted. When the last of the lake is gone it stands up out of its last pool
	and runs after them on its hands, over the ground they have not trodden until now, to the gate in the east.

	This module is what the yards ARE and what is done in them: the height of the lake (Trial/LakeWater), what floats and how
	long it bears, the wheels, the planks, the barrels and the arrows that draw it off, the dead on their roofs, the child's
	boat, and who swims, who is dry, who stands on what. It tells all of that to the Drowned One (Trial/Drowned), twenty times a
	second.

	WHAT IT SAYS TO THE SCREENS (Client/Controllers/YardsController draws it)
	  Workspace   LakeFrom, LakeTo, LakeAt, LakeFor (Shared/World/Lake)
	  Floats      On, Worn, WornAt, Under, Struck (Shared/World/Floats); their folder: Bears
	  SluiceN     Turned (0..1 at) TurnedAt, TurnRate (a share each second)
	  ReadyPlankN Laid (server time)
	  Boat        Goal
	  LakeEvent   wash, wave, splash, strike, run

	IT GOES ON AFTER ITS ERRAND IS DONE (`stop` is called when the gate rises): the run to the gate is still to come. It ends when
	nobody is left in the yards: then the gate falls behind them, and it is at the bars.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Floats = require(ReplicatedStorage.Shared.World.Floats)
local Lake = require(ReplicatedStorage.Shared.World.Lake)
local Net = require(ReplicatedStorage.Shared.Net)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local PropModels = require(script.Parent.Parent.Parent.Domain.PropModels)
local AreaService = require(script.Parent.Parent.AreaService)
local CombatService = require(script.Parent.Parent.CombatService)
local DeathService = require(script.Parent.Parent.DeathService)
local EnemyAIService = require(script.Parent.Parent.EnemyAIService)
local EnemyService = require(script.Parent.Parent.EnemyService)
local LootService = require(script.Parent.Parent.LootService)
local ProjectileService = require(script.Parent.Parent.ProjectileService)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)
local Drowned = require(script.Parent.Drowned)
local Fixture = require(script.Parent.Fixture)
local LakeWater = require(script.Parent.LakeWater)
local Read = require(script.Parent.Read)
local Util = require(script.Parent.Util)

local Yards = {}

local PLACE = "Decorations.Area2.Yards."
local TICK = 0.05
local HARD = 60 -- from this Danger on a float bears less long
local FEET = 3 -- from the middle of a body down to its soles
-- Where to feel for the floor under somebody: there are cracks between boards, and a ray falls through them.
local ASIDE = { Vector3.zero, Vector3.new(0.7, 0, 0.4), Vector3.new(-0.7, 0, -0.4) }

-- What a run moves or takes away, as it was built: a second run in the same server finds it so again.
local home: { [string]: { thing: Model, at: CFrame, parent: Instance } } = {}
-- Ends the yards of the run before, should they still go on (they do until nobody is left in them).
local endLast: (() -> ())? = nil

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

type Float = {
	name: string,
	model: Model,
	home: CFrame,
	size: Vector3,
	rest: number,
	state: Floats.State,
	last: number, -- when somebody was last seen on it
}
type Wheel = { done: number, holders: { [Player]: boolean }, prompt: ProximityPrompt?, model: Instance?, rate: number, open: boolean, hands: number }
type Fallen = { id: string, model: Model, at: Vector3, since: number, taken: boolean } -- one of the dead, in the water
type Wet = { since: number, seen: number }

function Yards.create(ctx: any, _def: any)
	local cfg = Config.get("Yards")
	local L, F = cfg.Lake, cfg.Float
	local event = Net.getEvent("LakeEvent")
	local connections: { RBXScriptConnection } = {}
	local offArrows: (() -> ())? = nil

	local running = false
	local over = false -- the errand is done: only the run is left
	local phase = "cross" -- cross, run, out
	local opened = 0
	local bears = F.Bears
	local water = LakeWater.new(cfg)
	local hunter: any = nil
	local floats: { Float } = {}
	local wheels: { Wheel } = {}
	local dead: { string } = {}
	local fallen: { [string]: Fallen } = {}
	local thrown: { [string]: boolean } = {}
	local wet: { [Player]: Wet } = {}
	local dry: { [Player]: Vector3 } = {}
	local dryLooked = 0
	local passed = false -- somebody has gone out by the gate
	local emptyFor = 0
	-- the first showing
	local showing: { id: string, model: Model, seen: number?, began: number? }? = nil
	-- the boat
	local boatAt, boatTold = 0, -math.huge
	local idle: { ProximityPrompt } = {} -- the barrels' and the planks': of use only while there is a lake

	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.IgnoreWater = true
	ground.RespectCanCollide = true

	local function find(name: string): Instance?
		return Util.find(PLACE .. name)
	end
	local function mark(name: string): BasePart?
		local m = find("Marks." .. name)
		return if m and m:IsA("BasePart") then m else nil
	end

	local function level(): number
		return Lake.level() or L.Levels[1]
	end

	local function scaling(): any
		return Scaling.combine(Scaling.forPlayers(#Players:GetPlayers()), Scaling.forArea(ctx.area))
	end

	-- a thing of the place that this run may move or take away: where it was built, kept once
	local function keep(name: string): Model?
		local kept = home[name]
		if kept then
			kept.thing.Parent = kept.parent
			kept.thing:PivotTo(kept.at)
			return kept.thing
		end
		local thing = find("Things." .. name)
		if thing and thing:IsA("Model") and thing.Parent then
			home[name] = { thing = thing, at = thing:GetPivot(), parent = thing.Parent }
			return thing
		end
		return nil
	end

	local function splash(at: Vector3, size: number)
		event:FireAllClients({ kind = "splash", at = Vector3.new(at.X, level(), at.Z), size = size })
		Cue.play(at, if size < 0.7 then cfg.Sounds.Plop elseif size < 1.8 then cfg.Sounds.Splash else cfg.Sounds.Burst)
	end

	--======================================================================
	-- What floats
	--======================================================================
	local function tell(f: Float)
		local m, s = f.model, f.state
		m:SetAttribute("WornAt", s.wornAt)
		m:SetAttribute("Worn", s.worn)
		m:SetAttribute("On", s.on)
		m:SetAttribute("Struck", s.struck)
		m:SetAttribute("Under", s.under)
		m:SetAttribute("Lost", s.lost)
	end

	local function gatherFloats()
		local folder = find("Floats")
		if not folder then
			return
		end
		folder:SetAttribute("Bears", bears)
		for i, spec in cfg.Floats do
			local m = folder:FindFirstChild("Float" .. i)
			local size = cfg.FloatKinds[spec.kind]
			if m and m:IsA("Model") and size then
				local at = m:GetAttribute("Home")
				local rest = m:GetAttribute("Rest")
				local f: Float = {
					name = m.Name,
					model = m,
					home = if typeof(at) == "CFrame" then at else CFrame.new(spec.x, 0, spec.z) * CFrame.Angles(0, math.rad(spec.yaw or 0), 0),
					size = size,
					rest = if typeof(rest) == "number" then rest else 3,
					state = { on = false, worn = 0, wornAt = 0, under = nil, struck = nil },
					last = -math.huge,
				}
				tell(f)
				table.insert(floats, f)
			end
		end
	end

	local function topOf(f: Float, t: number): number
		return Floats.top(F, level(), f.rest, f.state, t, bears)
	end

	-- It goes down for good, with whatever hangs on it.
	local function lose(name: string)
		local t = Workspace:GetServerTimeNow()
		for _, f in floats do
			if f.name == name and not f.state.lost then
				f.state.lost, f.state.on = t, false
				tell(f)
				event:FireAllClients({ kind = "strike", float = name })
				Cue.play(Vector3.new(f.home.Position.X, level(), f.home.Position.Z), cfg.Sounds.Crack)
			end
		end
	end

	-- The server's own copy of a float: where the dead stand on it, where an arrow meets it. The screens move theirs themselves.
	local function layFloats()
		local h = level()
		for _, f in floats do
			local deck = f.model.PrimaryPart
			if deck then
				local top = if f.state.lost then f.rest else math.max(f.rest, h + F.Over)
				deck.CFrame = f.home + Vector3.new(0, top - deck.Size.Y / 2, 0)
			end
		end
	end

	-- `on`: the floats somebody stands on now. They are worn by it, and bear no longer when they are worn out.
	local function wearFloats(on: { [Float]: boolean }, t: number)
		for _, f in floats do
			local s = f.state
			if s.lost then
				continue
			end
			if on[f] then
				f.last = t
			end
			local stood = on[f] == true or t - f.last < 0.35
			local worn = Floats.worn(F, s, t, bears)
			local under = s.under
			local isUnder = under ~= nil and t - under < F.Gone
			if stood ~= s.on then
				s.worn, s.wornAt, s.on = worn, t, stood
				tell(f)
			elseif stood and worn >= bears and not isUnder then
				-- it bears no longer
				s.worn, s.wornAt, s.on, s.under = bears, t, false, t
				f.last = -math.huge
				tell(f)
			end
		end
	end

	local function knock(name: string)
		local t = Workspace:GetServerTimeNow()
		for _, f in floats do
			if f.name == name and not f.state.lost then
				local s = f.state
				s.struck, s.under = t, t + F.UpFor * 0.75
				s.worn, s.wornAt, s.on = bears, t, false
				f.last = -math.huge
				tell(f)
				event:FireAllClients({ kind = "strike", float = name })
				local at = Vector3.new(f.home.Position.X, level(), f.home.Position.Z)
				Cue.play(at, cfg.Sounds.Crack)
				Cue.play(at, cfg.Sounds.Burst)
			end
		end
	end

	--======================================================================
	-- The dead
	--======================================================================
	-- Is there something to stand on at `at`, no more than a step lower than `feet`?
	local function floorAt(at: Vector3, feet: number): boolean
		return Workspace:Raycast(Vector3.new(at.X, feet + 1.2, at.Z), Vector3.new(0, -3.6, 0), ground) ~= nil
	end

	-- One of the dead goes into the water: over the edge, a short arc, and then he beats it. `dir`: which way he goes.
	local function throwIn(id: string, m: Model, dir: Vector3, far: number): boolean
		if thrown[id] or not Lake.stands(level()) or dir.Magnitude < 0.05 then
			return false
		end
		local from = m:GetPivot()
		local feet = from.Position.Y - FEET
		local way = flat(dir).Unit
		local land = from.Position + way * far
		if not cfg.wet(land.X, land.Z) or feet < level() - 0.5 then
			return false
		end
		-- (a roof below him is no water, and a wall between is a wall)
		local drop = Workspace:Raycast(Vector3.new(land.X, from.Position.Y, land.Z), Vector3.new(0, level() - from.Position.Y - 1.5, 0), ground)
		if drop or Workspace:Raycast(from.Position, way * far, ground) then
			return false
		end
		thrown[id] = true
		EnemyAIService.hold(id, true)
		m:SetAttribute("Thrash", true)
		local side = Vector3.yAxis:Cross(way)
		task.spawn(function()
			local seconds = cfg.Edge.Flight
			local t = 0
			while t < seconds and m.Parent do
				t = math.min(seconds, t + task.wait())
				local share = t / seconds
				local p = from.Position + way * far * share
				local y = from.Position.Y + (level() - 0.6 - from.Position.Y) * share * share + 1.2 * 4 * share * (1 - share)
				m:PivotTo(CFrame.new(p.X, y, p.Z) * CFrame.fromAxisAngle(side, share * math.rad(82)) * from.Rotation)
			end
			if not m.Parent then
				return
			end
			splash(land, 1)
			if hunter then
				hunter.splash(os.clock(), land)
			end
			fallen[id] = { id = id, model = m, at = Vector3.new(land.X, level(), land.Z), since = os.clock(), taken = false }
		end)
		return true
	end

	-- He goes under, and is gone.
	local function goUnder(one: Fallen, seconds: number, deep: number)
		one.taken = true
		task.spawn(function()
			local m = one.model
			local from = m:GetPivot()
			local t = 0
			while t < seconds and m.Parent do
				t = math.min(seconds, t + task.wait())
				local share = t / seconds
				m:PivotTo(from * CFrame.Angles(0, share * 1.6, 0) - Vector3.new(0, deep * share * share, 0))
			end
			fallen[one.id] = nil
			pcall(EnemyService.despawn, one.id)
		end)
	end

	-- A blow has pushed him: if an edge is near that way, over it he goes.
	local function struck(id: string, m: Model)
		local push = m:GetAttribute("HitDir")
		if typeof(push) ~= "Vector3" or thrown[id] or phase ~= "cross" then
			return
		end
		local entity = CombatService.getEntity(id)
		local way = flat(push)
		if not (entity and entity:isAlive()) or way.Magnitude < 0.05 then
			return
		end
		way = way.Unit
		local at = m:GetPivot().Position
		for step = 0.8, cfg.Edge.Within, 0.6 do
			if not floorAt(at + way * step, at.Y - FEET) then
				throwIn(id, m, way, step + cfg.Edge.Out)
				return
			end
		end
	end

	local function spawnDead(step: number)
		local group = cfg.Dead[step]
		if not group then
			return
		end
		local s = scaling()
		local spots: { BasePart } = {}
		for n = group.Marks[1], group.Marks[2] do
			local m = mark("Dead" .. n)
			if m then
				table.insert(spots, m)
			end
		end
		for i = 1, math.min(#spots, Scaling.many(group, #Players:GetPlayers())) do
			local at = spots[i].Position
			local ok, id = pcall(EnemyService.spawn, group.id, at, s.enemyHealthMult, at.Y)
			if not ok then
				ctx.warn("yards: one of the dead would not spawn: " .. tostring(id))
				continue
			end
			table.insert(dead, id)
			local tune = table.clone(cfg.DeadTune)
			tune.spawnPosition = at
			pcall(EnemyAIService.tune, id, tune)
			local entity = CombatService.getEntity(id)
			local m = entity and entity.model
			if m and m:IsA("Model") then
				table.insert(connections, m:GetAttributeChangedSignal("HitCount"):Connect(function()
					struck(id, m)
				end))
			end
		end
	end

	--======================================================================
	-- Who swims, who is dry, who stands on what
	--======================================================================
	local function look(now: number, t: number): (Drowned.Facts, { Player })
		local h = level()
		local living: { Drowned.Living } = {}
		local swimmers: { any } = {}
		local dryOnes: { Vector3 } = {}
		local riders: { any } = {}
		local on: { [Float]: boolean } = {}
		local bodies: { Player } = {} -- everybody whose body is in the yards, standing or not
		local lookDown = now - dryLooked > 0.2
		if lookDown then
			dryLooked = now
		end
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not (character and root and root:IsA("BasePart")) then
				wet[player] = nil
				continue
			end
			local at = root.Position
			if passed ~= true and at.Z < cfg.End.Past and phase == "run" and DeathService.isAlive(player) then
				passed = true
			end
			if not cfg.contains(at) then
				wet[player] = nil
				continue
			end
			table.insert(bodies, player)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if not (humanoid and humanoid.Health > 0 and DeathService.isAlive(player)) then
				wet[player] = nil
				continue
			end
			table.insert(living, { player = player, at = at, feet = at.Y - FEET })
			if Lake.has(at, h) then
				local w = wet[player]
				if not w then
					w = { since = now, seen = now }
					wet[player] = w
				end
				local mine = w :: Wet
				mine.seen = now
				if now - mine.since >= cfg.Swim.For then
					table.insert(swimmers, { id = tostring(player.UserId), at = at, since = now - mine.since, free = Catch.free(player) })
					continue
				end
			else
				local w = wet[player]
				if w and now - w.seen > 0.2 then
					wet[player] = nil
				end
			end
			table.insert(dryOnes, at)
			-- (where they stood last on something firm: there they lie when it has had them)
			if lookDown then
				for _, aside in ASIDE do
					local hit = Workspace:Raycast(at + aside, Vector3.new(0, -FEET - 1.8, 0), ground)
					if hit and hit.Normal.Y > 0.7 and hit.Position.Y > h - 0.4 then
						dry[player] = hit.Position
						break
					end
				end
			end
			for _, f in floats do
				if not f.state.lost and Floats.on(f.home, f.size, at, 0.7) and Floats.afloat(F, h, f.rest) then
					local over_ = at.Y - FEET - topOf(f, t)
					if over_ > -1.8 and over_ < 1.6 then
						on[f] = true
						break
					end
				end
			end
		end
		wearFloats(on, t)
		for f in on do
			table.insert(riders, { float = f.name, at = f.home.Position, since = Floats.worn(F, f.state, t, bears) })
		end
		for _, one in fallen do
			if not one.taken then
				table.insert(swimmers, { id = "dead:" .. one.id, at = one.at, since = now - one.since, free = true })
			end
		end
		local wheel: any = nil
		for i, w in wheels do
			if w.hands > 0 then
				wheel = { at = Vector3.new(cfg.Quays[i].X1, 0, cfg.Quays[i].Wheel.Z), hands = w.hands }
			end
		end
		return { swimmers = swimmers, dry = dryOnes, riders = riders, wheel = wheel, living = living, level = h } :: any, bodies
	end

	--======================================================================
	-- The sluices
	--======================================================================
	local open: (number) -> ()

	local function setUpWheel(i: number)
		local at = mark("Wheel" .. i)
		local w: Wheel = { done = 0, holders = {}, prompt = nil, model = find("Things.Sluice" .. i), rate = 0, open = false, hands = 0 }
		wheels[i] = w
		if w.model then
			w.model:SetAttribute("TurnRate", 0)
			w.model:SetAttribute("Turned", 0)
			w.model:SetAttribute("TurnedAt", Workspace:GetServerTimeNow())
		end
		if not at then
			ctx.warn("yards: no mark Wheel" .. i)
			return
		end
		local prompt = Util.prompt(ctx.folder, at.Position, "Sluice" .. i, cfg.Prompts.Turn, cfg.Prompts.Wheel, cfg.Sluice.Seconds + 8, cfg.Sluice.Near)
		prompt:SetAttribute("Filled", 0)
		prompt.Enabled = i == 1
		w.prompt = prompt
		table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function(player: Player)
			w.holders[player] = true
		end))
		table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function(player: Player)
			w.holders[player] = nil
		end))
	end

	local function turnWheels(dt: number)
		for i, w in wheels do
			if w.open or not w.prompt then
				continue
			end
			local hands = 0
			local spot = cfg.Quays[i].Wheel
			for player in w.holders do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not (player.Parent and root and root:IsA("BasePart") and DeathService.isAlive(player)) then
					w.holders[player] = nil
				elseif flat(root.Position - spot).Magnitude < cfg.Sluice.Near + 3 and player:GetAttribute("Crouching") ~= true and not wet[player] then
					hands += 1
				end
			end
			w.hands = hands
			local rate = if hands > 0 then 1 + cfg.Sluice.More * (hands - 1) else 0
			w.done += rate * dt
			local share = math.clamp(w.done / cfg.Sluice.Seconds, 0, 1)
			if rate ~= w.rate then
				w.rate = rate
				if w.model then
					w.model:SetAttribute("Turned", share)
					w.model:SetAttribute("TurnedAt", Workspace:GetServerTimeNow())
					w.model:SetAttribute("TurnRate", rate / cfg.Sluice.Seconds)
				end
				if hands == 0 then
					w.prompt.HoldDuration = cfg.Sluice.Seconds - w.done + 8
				end
			end
			if rate > 0 then
				w.prompt:SetAttribute("Filled", math.floor(share * 100) / 100)
			end
			if share >= 1 then
				open(i)
			end
		end
	end

	-- A wave has gone over the ledge: whoever stands upright by the wheel goes into the lake with it.
	local function wave(ledge: Vector3)
		event:FireAllClients({ kind = "wave", at = ledge, toward = Vector3.new(-1, 0, 0) })
		Cue.play(Vector3.new(ledge.X, level(), ledge.Z), cfg.Sounds.Burst)
		local W = cfg.Drowned.Wheel
		task.delay(W.Wave * 0.6, function()
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not (root and root:IsA("BasePart") and DeathService.isAlive(player)) or player:GetAttribute("Crouching") == true then
					continue
				end
				for i, w in wheels do
					local q = cfg.Quays[i]
					if not w.open and flat(root.Position - q.Wheel).Magnitude <= W.Reach + 3 and math.abs(q.X1 - ledge.X) < 1 and math.abs(root.Position.Y - FEET - q.Top) < 4 then
						event:FireClient(player, { kind = "wash", push = Vector3.new(W.Push, 6, 0), seconds = W.PushSeconds })
					end
				end
			end
		end)
	end

	-- The planks behind the grille of the way out: they go up with it, and are left up there.
	local function hangPlanks()
		local planks = keep("StopPlanks")
		local model = AreaService.gateModel(cfg.Out)
		local grille = model and model:FindFirstChild("Grille")
		if planks and grille then
			planks.Parent = grille
		end
	end

	local function waking(name: string)
		local m = mark(name)
		if m then
			DeathService.setRespawnPoint(m.CFrame)
		end
	end

	open = function(i: number)
		local w = wheels[i]
		if w.open then
			return
		end
		w.open = true
		w.hands = 0
		if w.model then
			w.model:SetAttribute("Turned", 1)
			w.model:SetAttribute("TurnRate", 0)
		end
		if w.prompt then
			w.prompt.Enabled = false
		end
		opened += 1
		ctx.progress(math.min(opened, #cfg.Quays), #cfg.Quays)
		Cue.play(cfg.Quays[i].Wheel, cfg.Sounds.Drain)
		waking("Respawn" .. i)
		if i == 1 then
			water.lower(L.Levels[2], L.Seconds, layFloats)
			ctx.note(cfg.Half, 7)
			-- (they stand on the garden wall, under it: the water leaves them)
			spawnDead(2)
			local next = wheels[2]
			if next and next.prompt then
				next.prompt.Enabled = true
			end
			return
		end
		phase = "run"
		-- (nothing of the lake is of use any more: no "Push" in the way of whoever runs)
		for _, prompt in idle do
			prompt.Enabled = false
		end
		local things = find("Things")
		if things then
			things:SetAttribute("LitAt", Workspace:GetServerTimeNow() + cfg.Fleet.First) -- the little fleet: each screen lights them
		end
		water.lower(L.Levels[#L.Levels], L.Seconds, layFloats)
		if hunter then
			hunter.drain()
		end
		event:FireAllClients({ kind = "run" })
		ctx.note(cfg.RunLine, 8)
		task.delay(L.Seconds * cfg.End.Opens, function()
			if running and not over then
				ctx.done()
				-- (the camp in the passage says a word of its own then, and would have them wake behind the gate)
				task.delay(4.4, function()
					if running and phase == "run" then
						ctx.note(cfg.RunLine, 5)
						waking("Respawn2")
					end
				end)
			end
		end)
	end

	--======================================================================
	-- Planks, barrels, arrows, chests
	--======================================================================
	local function setUpPlanks()
		for i = 1, 2 do
			local name = "ReadyPlank" .. i
			local plank = keep(name)
			if not plank then
				continue
			end
			plank:SetAttribute("Laid", nil)
			plank:SetAttribute("Stand", plank:GetPivot())
			local lie = plank:GetAttribute("Lie")
			local at = plank:GetPivot().Position
			local prompt = Util.prompt(ctx.folder, at + Vector3.new(0, 1.2, 0), name, cfg.Prompts.Lay, cfg.Prompts.Plank, cfg.Plank.Hold, 8)
			table.insert(idle, prompt)
			table.insert(connections, prompt.Triggered:Connect(function()
				if plank:GetAttribute("Laid") or typeof(lie) ~= "CFrame" then
					return
				end
				prompt.Enabled = false
				plank:SetAttribute("Laid", Workspace:GetServerTimeNow())
				task.delay(cfg.Plank.Seconds, function()
					plank:PivotTo(lie)
					Cue.play(lie.Position, cfg.Sounds.Creak)
				end)
			end))
		end
	end

	local function setUpBarrels()
		for i = 1, 6 do
			local name = "Barrel" .. i
			local barrel = keep(name)
			if not barrel then
				continue
			end
			local way = barrel:GetAttribute("Out")
			local from = barrel:GetPivot()
			local prompt = Util.prompt(ctx.folder, from.Position + Vector3.new(0, 1, 0), name, cfg.Prompts.Push, cfg.Prompts.Barrel, cfg.Barrel.Hold, 7)
			table.insert(idle, prompt)
			table.insert(connections, prompt.Triggered:Connect(function()
				if not prompt.Enabled or typeof(way) ~= "Vector3" then
					return
				end
				prompt.Enabled = false
				local land = from.Position + way * cfg.Barrel.Out
				local side = Vector3.yAxis:Cross(way)
				local wetThere = Lake.stands(level()) and cfg.wet(land.X, land.Z) and level() < from.Position.Y
				task.spawn(function()
					local t, seconds = 0, cfg.Barrel.Flight
					local to = if wetThere then level() - 0.3 else land.Y - 3
					while t < seconds and barrel.Parent do
						t = math.min(seconds, t + task.wait())
						local share = t / seconds
						local p = from.Position + way * cfg.Barrel.Out * share
						barrel:PivotTo(CFrame.new(p.X, from.Position.Y + (to - from.Position.Y) * share * share + 1.5 * 4 * share * (1 - share), p.Z) * CFrame.fromAxisAngle(side, share * 5.6) * from.Rotation)
					end
					if not wetThere then
						return
					end
					splash(land, 1.3)
					if hunter and not hunter.lure(os.clock(), land) then
						hunter.splash(os.clock(), land)
					end
					-- it rolls there a while, and fills, and goes down; or something finds it first, and has it under at a blow
					local rest = barrel:GetPivot()
					local gone: number?, taken = nil, false
					t = 0
					while barrel.Parent do
						t += task.wait(0.05)
						if not gone then
							if hunter and hunter.state() ~= "Away" and flat(hunter.at() - land).Magnitude < cfg.Barrel.Taken then
								gone, taken = t, true
								splash(land, 2)
							elseif t > cfg.Barrel.Lies then
								gone = t
							end
						end
						local since = if gone then t - gone else 0
						local sinks = if taken then since * 16 else since * since * 0.9
						if sinks > 11 then
							break
						end
						barrel:PivotTo((rest + Vector3.new(0, level() - 0.3 - rest.Position.Y + math.sin(t * 2.2) * 0.12 - sinks, 0)) * CFrame.Angles(math.sin(t * 1.3) * 0.12 + (if taken then since * 3 else 0), t * 0.15, 0))
					end
					barrel.Parent = nil
				end)
			end))
		end
	end

	local function setUpChests()
		for i = 1, 2 do
			local at = mark("Chest" .. i)
			local chest = at and PropModels.chest(ctx.folder, at.CFrame, 2.1)
			if not (at and chest) then
				continue
			end
			local prompt = Util.prompt(ctx.folder, at.Position + Vector3.new(0, 1.6, 0), "YardChest" .. i, "Open", "Old chest", 1, 8)
			table.insert(connections, prompt.Triggered:Connect(function(player: Player)
				if chest:GetAttribute("Turned") then
					return
				end
				prompt.Enabled = false
				Fixture.turn(chest)
				LootService.grant(player, "yards_chest", at.Position + Vector3.new(0, 2, 0))
			end))
		end
	end

	--======================================================================
	-- The child's boat
	--======================================================================
	local legs: { { from: Vector3, to: Vector3, start: number, long: number } } = {}
	local firstWay = 0 -- how long the way to the first wheel is
	local whole = 0
	for k, way in cfg.Boat.Ways do
		for n = 2, #way do
			local long = (way[n] - way[n - 1]).Magnitude
			table.insert(legs, { from = way[n - 1], to = way[n], start = whole, long = long })
			whole += long
		end
		if k == 1 then
			firstWay = whole
		end
	end

	-- how far along its way somebody at `p` is
	local function along(p: Vector3): number
		local best, at = math.huge, 0
		for _, leg in legs do
			local dir = (leg.to - leg.from) / leg.long
			local s = math.clamp((flat(p) - leg.from):Dot(dir), 0, leg.long)
			local far = (flat(p) - (leg.from + dir * s)).Magnitude
			if far < best then
				best, at = far, leg.start + s
			end
		end
		return at
	end

	local function sail(dt: number, now: number, living: { Drowned.Living })
		local boat = find("Things.Boat")
		if not boat then
			return
		end
		local farthest = 0
		for _, one in living do
			farthest = math.max(farthest, along(one.at))
		end
		local goal = math.min(if opened == 0 then firstWay else whole, farthest + cfg.Boat.Ahead)
		if goal > boatAt then
			boatAt = math.min(goal, boatAt + cfg.Boat.Speed * dt)
		end
		if now - boatTold >= 0.5 then
			boatTold = now
			for _, leg in legs do
				if boatAt <= leg.start + leg.long then
					boat:SetAttribute("Goal", leg.from:Lerp(leg.to, math.clamp((boatAt - leg.start) / leg.long, 0, 1)))
					break
				end
			end
		end
	end

	--======================================================================
	-- The first showing
	--======================================================================
	local function setUpShowing()
		local S = cfg.Showing
		local float: Float? = nil
		for _, f in floats do
			if f.name == "Float" .. S.Float then
				float = f
			end
		end
		if not float then
			return
		end
		local at = (float :: Float).home.Position
		local top = L.Levels[1] + F.Over
		local ok, id = pcall(EnemyService.spawn, S.Unit, Vector3.new(at.X, top, at.Z), 1, top)
		local entity = if ok then CombatService.getEntity(id) else nil
		if entity and entity.model then
			EnemyAIService.hold(id, true)
			table.insert(dead, id)
			showing = { id = id, model = entity.model :: Model, seen = nil, began = nil }
		end
	end

	local function show(now: number, living: { Drowned.Living })
		local s = showing
		if not s then
			return
		end
		local S = cfg.Showing
		local entity = CombatService.getEntity(s.id)
		if not s.model.Parent or not entity or not entity:isAlive() or phase ~= "cross" then
			showing = nil -- (somebody shot him, or went another way: the lake keeps its secret a little longer)
			return
		end
		local at = s.model:GetPivot().Position
		-- who is over the lake for the first time, and sees him?
		local first: Drowned.Living? = nil
		local looks = false
		for _, one in living do
			if one.feet > L.Levels[1] - 0.5 and flat(one.at - at).Magnitude < S.Near then
				first = first or one
				local root = one.player.Character and one.player.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and flat(at - one.at).Unit:Dot(flat(root.CFrame.LookVector).Unit) > S.Look then
					first, looks = one, true
				end
			end
		end
		if not first then
			return
		end
		local to = flat((first :: Drowned.Living).at - at)
		if not s.seen then
			s.seen = now
		end
		if not (looks and now - (s.seen :: number) >= S.After) and now - (s.seen :: number) < S.Latest then
			-- he has seen them too
			s.model:PivotTo(CFrame.lookAt(at, at + to))
			return
		end
		showing = nil
		-- he comes, and there is nothing under his foot
		s.model:PivotTo(CFrame.lookAt(at, at + to))
		s.model:SetAttribute("State", "Walk")
		s.model:SetAttribute("Move", 4)
		task.spawn(function()
			local t = 0
			while t < 0.75 and s.model.Parent do
				t += task.wait()
				s.model:PivotTo(CFrame.lookAt(at, at + to) * CFrame.new(0, 0, -3.1 * math.min(1, t / 0.75)))
			end
			if not (s.model.Parent and hunter) then
				return
			end
			if not throwIn(s.id, s.model, to, 3.4) then
				return
			end
			task.wait(cfg.Edge.Flight + S.Kicks)
			local one = fallen[s.id]
			if not one or one.taken then
				return
			end
			if hunter.state() ~= "Away" then
				return -- (it is about already: then it finds him by itself)
			end
			hunter.show(S.From, one.at, function()
				splash(one.at, 2.4)
				goUnder(one, 0.9, 8)
				ctx.note(cfg.Met, 5)
				task.delay(S.Loses, function()
					if running then
						lose("Float" .. S.Float)
						layFloats()
					end
				end)
			end)
		end)
	end

	--======================================================================
	-- The end
	--======================================================================
	local finish: () -> ()
	local function shutBehind()
		phase = "out"
		local index = cfg.Out
		local E = cfg.End
		-- (what came up with the grille stays up there: it falls as bare bars, and one sees through them)
		local planks = home.StopPlanks
		if planks then
			planks.thing.Parent = nil
		end
		task.spawn(function()
			local t = 0
			while t < E.Falls do
				t = math.min(E.Falls, t + task.wait())
				AreaService.setOpenFraction(index, 1 - (t / E.Falls) ^ 2)
			end
			local at = AreaService.passageOf(index)
			Cue.play(at, cfg.Sounds.Bars)
			if hunter then
				hunter.bars(Vector3.new(at.X, 0, L.Z0 + 6.5))
			end
			ctx.note(cfg.Shut, 6)
			-- from now on one wakes on this side of it
			DeathService.setRespawnPoint(CFrame.lookAlong(at + Vector3.new(0, 3, -7), Vector3.new(0, 0, -1)))
			task.wait(E.Holds)
			if not running then
				return -- (a new run has begun)
			end
			finish()
			t = 0
			while t < 3 do
				t = math.min(3, t + task.wait())
				AreaService.setOpenFraction(index, t / 3)
			end
		end)
	end

	finish = function()
		running = false
		if hunter then
			hunter.stop()
		end
		for _, id in dead do
			pcall(EnemyService.despawn, id)
		end
		table.clear(dead)
		table.clear(fallen)
	end

	--======================================================================
	-- Its life
	--======================================================================
	local function tick(dt: number)
		local now = os.clock()
		local t = Workspace:GetServerTimeNow()
		local facts, bodies = look(now, t)
		turnWheels(dt)
		hunter.step(dt, now, facts)
		if phase == "cross" then
			show(now, facts.living)
		end
		sail(dt, now, facts.living)
		for _, one in fallen do
			-- (it did not come for him: he goes down by himself)
			if not one.taken and now - one.since > cfg.Edge.Sinks and hunter.state() ~= "Hunt" and hunter.mode() ~= "show" then
				goUnder(one, 1.6, 6)
			end
		end
		emptyFor = if #bodies > 0 then 0 else emptyFor + dt
		if phase == "run" and over and passed and #bodies == 0 then
			shutBehind()
		elseif phase ~= "out" and emptyFor > 12 and over then
			finish()
		end
	end

	return {
		start = function()
			if running then
				return
			end
			if not (find("Floats") and find("Marks") and mark("Wheel1") and mark("Wheel2") and mark("Pool") and mark("StairFoot")) then
				ctx.warn("yards: not built (run tools/BuildYards.luau); the gates open without it")
				ctx.done()
				return
			end
			if endLast then
				endLast()
			end
			endLast = finish
			running = true
			local firm = Drowned.scenery()
			table.insert(firm, Workspace.Terrain)
			ground.FilterDescendantsInstances = firm
			if Scaling.getRunDanger() >= HARD then
				bears = F.HardBears
			end
			water.set(L.Levels[1])
			gatherFloats()
			layFloats()
			local things = find("Things")
			if things then
				things:SetAttribute("LitAt", nil) -- (the little fleet has no light until the end)
			end
			hangPlanks()
			setUpPlanks()
			setUpBarrels()
			setUpChests()
			for i in cfg.Quays do
				setUpWheel(i)
			end
			ctx.progress(0, #cfg.Quays)
			local page = mark("Page")
			if page then
				Read.place(ctx, PLACE .. "Marks.Page", cfg.Page.title, cfg.Page.sign, function()
					return cfg.Page.lines
				end, function() end, { top = page.Position, yaw = 180 })
			end
			hunter = Drowned.create(ctx, cfg, {
				knock = knock,
				wave = wave,
				took = function(player: Player)
					local character = player.Character
					local last = mark("Respawn" .. opened)
					local spot = dry[player] or (if last then last.Position - Vector3.new(0, 3, 0) else nil)
					if character and spot and wet[player] then
						character:SetAttribute("LieAt", spot)
					end
					if character and wet[player] then
						splash(character:GetPivot().Position, 2.4)
					end
				end,
				takeDead = function(id: string)
					local one = fallen[id]
					if one and not one.taken then
						splash(one.at, 2)
						goUnder(one, 0.9, 8)
					end
				end,
				stair = flat((mark("StairFoot") :: BasePart).Position),
				pool = flat((mark("Pool") :: BasePart).Position),
			}, Drowned.survey(cfg))
			hunter.start(cfg.Showing.From)
			offArrows = ProjectileService.onLanded(function(at: Vector3, _sourceId: string, _struck: any?, into: Enum.Material)
				if into == Enum.Material.Water and cfg.contains(at) then
					splash(at, 0.4)
					if hunter then
						hunter.lure(os.clock(), at)
					end
				end
			end)
			spawnDead(1)
			setUpShowing()

			task.spawn(function()
				while running do
					local dt = task.wait(TICK)
					local ok, err = pcall(function()
						tick(dt)
					end)
					if not ok then
						ctx.warn("yards: " .. tostring(err))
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

		-- The errand is done (the gate rises), or the run is over. What is in the yards goes on until nobody is.
		stop = function()
			over = true
		end,

		progress = function(): (number, number)
			return opened, #cfg.Quays
		end,

		dev = {
			state = function(): string
				local at = if hunter then hunter.at() else Vector3.zero
				return ("phase=%s level=%.1f opened=%d it=%s at (%.0f, %.1f, %.0f) caught=%d dead=%d"):format(phase, level(), opened, if hunter then hunter.state() else "-", at.X, at.Y, at.Z, if hunter then hunter.caught() else 0, #dead)
			end,
			hunter = function(): any
				return hunter
			end,
			-- a sluice opens at once
			open = function(i: number)
				if wheels[i] and not wheels[i].open then
					open(i)
				end
			end,
			-- it is there at once
			wake = function()
				local brain = hunter and hunter.brain()
				if brain then
					brain:back()
				end
			end,
			-- somebody is thrown in: the first of the dead that stands
			feed = function(): string
				for _, id in dead do
					local entity = CombatService.getEntity(id)
					local m = entity and entity.model
					if m and m:IsA("Model") and not thrown[id] then
						for a = 0, 7 do
							local dir = Vector3.new(math.cos(a * math.pi / 4), 0, math.sin(a * math.pi / 4))
							for far = 5, 14, 3 do
								if throwIn(id, m, dir, far) then
									return id
								end
							end
						end
					end
				end
				return "nobody"
			end,
		},
	}
end

return Yards
