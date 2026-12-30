--!strict
--[[
	Trial.Doctor
	The big blind one of the Catacombs, in the world: it spawns him, listens for him, walks him, and lets him take whom he
	touches. What he DECIDES is `Domain/DoctorBrain`; what can be heard is `Domain/Hearing` over the floor plan
	(`Domain/CatacombMaze`); this module is only the ears, the legs and the hands.

	EARS. Every 0.1 s each player on the plan makes a footstep noise (nothing if still; `StepWalk` walking, `StepRun`
	running), and anything else that is loud calls `handle.hear`. A noise reaches him only along open passages: earth and the
	shut gate stop it. A CROUCHED step is measured straight from him to the body: he hears it within five studs and not one
	further. While he hunts his ears are half as good again. An arrow is a noise where it strikes; one that strikes HIM tells
	him where the archer stands.

	LEGS. He walks the middle line of the passages from cell to cell, never through a wall, at the speed the brain asks for.
	While he hears steps close by he goes to the very place of the last one.

	HANDS. A touch (`KillReach`, about an arm: he has a small body, not a wide circle of harm) and it is over: `Trial/Catch`.

	HE NEVER DIES (2026-12-27). Nothing wounds him, not even the tester's bow.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent.Parent
local CatacombMaze = require(Server.Domain.CatacombMaze)
local Hearing = require(Server.Domain.Hearing)
local DoctorBrain = require(Server.Domain.DoctorBrain)
local HunterGlow = require(Server.Domain.HunterGlow)
local Pace = require(Server.Domain.Pace)
local EnemyService = require(script.Parent.Parent.EnemyService)
local CombatService = require(script.Parent.Parent.CombatService)
local ProjectileService = require(script.Parent.Parent.ProjectileService)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Scaling = require(ReplicatedStorage.Shared.Scaling)

local Doctor = {}

local TICK = 0.1
local LANE = 2.6 -- how far off the middle line of a passage he may go
local OFF = 2.2 -- further off it than this, he first goes back to it
local AHEAD = 4 -- he walks toward a point this far along the line: his turns are round

-- The body turned part of the way to look along `toward`, standing at `at`.
local function turned(current: CFrame, toward: Vector3, at: Vector3, alpha: number): CFrame
	local want = CFrame.lookAt(Vector3.zero, toward)
	return CFrame.new(at) * (current - current.Position):Lerp(want, alpha)
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- The nearest point to `p` on the line from `a` to `b` (all on the floor), and how far along it is (0..1).
local function onLine(p: Vector3, a: Vector3, b: Vector3): (Vector3, number)
	local ab = b - a
	local len = ab:Dot(ab)
	local t = if len > 0.01 then math.clamp((p - a):Dot(ab) / len, 0, 1) else 0
	return a + ab * t, t
end

--[[
	ctx   the trial's context (note, warn, area)
	maze  Domain/CatacombMaze for this run
	cfg   configs/Catacombs
	plan  configs/CatacombsMaze
]]
function Doctor.create(ctx: any, maze: any, cfg: any, plan: any)
	-- (a run with more Danger makes him quicker: configs/Difficulty.Danger.AtFull.Hunter)
	local dcfg: any = table.clone(cfg.Doctor)
	dcfg.Speeds = Scaling.paced(cfg.Doctor.Speeds)
	local ncfg = cfg.Noise
	local floorY: number = cfg.Layout.FloorY

	local running = false
	local id: string? = nil
	local model: Model? = nil
	local brain: any = nil
	local offArrows: (() -> ())? = nil
	local seq = 0
	local visual = "Idle"
	local lastStomp = 0
	local lastRoar = -100
	local stepClock: { [Player]: number } = {}
	local lastState = "Prowl"
	local pace = 0 -- how fast he goes right now
	local caught = 0
	local asked = 0 -- when it was last asked who is near him

	local handle: any = {}

	local function setVisual(state: string, move: number)
		local m = model
		if not m then
			return
		end
		if state ~= visual then
			visual = state
			seq += 1
			m:SetAttribute("State", state)
			m:SetAttribute("Seq", seq)
		end
		m:SetAttribute("Move", move)
		if move <= 0 then
			pace = 0
		end
	end

	local function position(): Vector3?
		local m = model
		return if m then m:GetPivot().Position else nil
	end

	local function cellOfBody(): CatacombMaze.Cell?
		local p = position()
		return if p then maze:cellAt(p.X, p.Z) else nil
	end

	local function centre(cell: CatacombMaze.Cell): Vector3
		local x, z = maze:centre(cell.c, cell.r)
		return Vector3.new(x, 0, z)
	end

	-- The living players who are down on the plan, with their cells.
	local function bodies(): { { player: Player, root: BasePart, humanoid: Humanoid, cell: CatacombMaze.Cell } }
		local out = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
				if math.abs(root.Position.Y - floorY) < 14 then
					local cell = maze:cellAt(root.Position.X, root.Position.Z)
					if cell then
						table.insert(out, { player = player, root = root, humanoid = humanoid, cell = cell })
					end
				end
			end
		end
		return out
	end

	--======================================================================
	-- Ears
	--======================================================================
	-- Someone made a sound at `at` (world), `loudness` studs of passage loud.
	function handle.hear(at: Vector3, loudness: number, kind: string, source: string?)
		if not running or not brain then
			return
		end
		local cell = maze:cellAt(at.X, at.Z)
		local mine = cellOfBody()
		if not cell or not mine then
			return
		end
		if brain:hunting(os.clock()) then
			loudness *= 1.5
		end
		local noise: Hearing.Noise = { c = cell.c, r = cell.r, loudness = loudness, kind = kind, source = source, x = at.X, z = at.Z }
		local far = Hearing.distance(maze, noise, mine)
		if far and far <= loudness then
			noise.heard = loudness - far
			brain:hear(noise, os.clock())
		end
	end

	local function listenToFeet(now: number, list: { any }, pos: Vector3, mine: CatacombMaze.Cell)
		for _, b in list do
			local velocity = b.root.AssemblyLinearVelocity
			local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
			local crouching = b.player:GetAttribute("Crouching") == true
			local airborne = b.humanoid.FloorMaterial == Enum.Material.Air
			local loud = Hearing.footstep(ncfg, speed, crouching, airborne)
			if loud > 0 and now - (stepClock[b.player] or 0) >= ncfg.StepEvery then
				stepClock[b.player] = now
				if crouching then
					-- straight, and only where the way to it is open
					local reach = maze:reach(mine, b.cell, true)
					if Hearing.besideHim(ncfg, flat(b.root.Position, pos)) and reach and reach <= maze.pitch then
						brain:hear({
							c = b.cell.c,
							r = b.cell.r,
							loudness = loud,
							kind = "step",
							source = tostring(b.player.UserId),
							x = b.root.Position.X,
							z = b.root.Position.Z,
							heard = 60, -- right beside him: louder to him than anything but a bell
						}, now)
					end
				else
					handle.hear(b.root.Position, loud, "step", tostring(b.player.UserId))
				end
			end
		end
	end

	-- An arrow has come down somewhere on the plan.
	local function onArrow(at: Vector3, sourceId: string, struck: any)
		if not running or math.abs(at.Y - floorY) > 16 then
			return
		end
		if struck and struck.id == id then
			-- it is in him: he turns to the hand that sent it
			local archer = CombatService.getEntity(sourceId)
			local from = archer and archer.model and (archer.model :: Model):GetPivot().Position
			if from then
				handle.hear(from, ncfg.Arrow, "step", sourceId:gsub(Constants.CombatId.PlayerPrefix, ""))
			end
		else
			handle.hear(at, ncfg.Arrow, "arrow", nil)
		end
	end

	--======================================================================
	-- Legs
	--======================================================================
	-- The place `spot` in `cell`, brought in from the walls: he never goes into the earth after somebody.
	local function inside(cell: CatacombMaze.Cell, spot: Vector3): Vector3
		local mid = centre(cell)
		if maze:hallAt(cell.c, cell.r) then
			local d = spot - mid
			return if d.Magnitude > 6 then mid + d.Unit * 6 else spot
		end
		local best, least = mid, (spot - mid).Magnitude
		for _, s in maze:steps(cell.c, cell.r, false) do
			local p = onLine(spot, mid, centre(s))
			if (spot - p).Magnitude < least then
				best, least = p, (spot - p).Magnitude
			end
		end
		return if least > LANE then best + (spot - best).Unit * LANE else spot
	end

	-- One step toward `goal` (and `spot` in it). False when no way leads there. The second answer: he is there.
	local function walkToward(here: CatacombMaze.Cell, goal: CatacombMaze.Cell, spot: { x: number, z: number }?, speed: number): (boolean, boolean)
		local m = model
		if not m then
			return false, false
		end
		local path = maze:path(here, goal, false)
		if path == nil then
			return false, false
		end
		local at = m:GetPivot().Position
		local pos = Vector3.new(at.X, 0, at.Z)
		local target
		if #path < 2 then
			target = if spot then inside(here, Vector3.new(spot.x, 0, spot.z)) else centre(here)
		else
			local a, b = centre(path[1]), centre(path[2])
			local p, t = onLine(pos, a, b)
			if (pos - p).Magnitude > OFF then
				target = p
			else
				local len = (b - a).Magnitude
				target = a + (b - a).Unit * math.min(t * len + AHEAD, len)
			end
		end
		local delta = target - pos
		local dist = delta.Magnitude
		if dist < 0.4 and #path < 2 then
			return true, true
		end
		pace = Pace.next(pace, speed, TICK)
		local step = math.min(pace * TICK, dist)
		if dist > 0.01 then
			local dir = delta.Unit
			m:PivotTo(turned(m:GetPivot(), dir, at + dir * step, 0.3))
		end
		return true, false
	end

	--======================================================================
	-- The loop
	--======================================================================
	local arrived = true

	local function tick(dt: number)
		local m = model
		if not (m and running and brain and id) then
			return
		end
		local now = os.clock()
		local here = cellOfBody()
		if not here then
			return
		end
		local pos = m:GetPivot().Position
		local list = bodies()
		listenToFeet(now, list, pos, here)

		-- the bodies he could touch: near, with no earth between
		local near: { DoctorBrain.Body } = {}
		for _, b in list do
			local d = flat(b.root.Position, pos)
			if d <= dcfg.KillReach * 1.5 and Catch.free(b.player) then
				local reach = maze:reach(here, b.cell, false)
				if reach ~= nil and reach <= maze.pitch then
					table.insert(near, { id = tostring(b.player.UserId), distance = d })
				end
			end
		end

		-- who is about him, twice a second: his round follows from it (Domain/DoctorBrain, "he comes and he goes")
		if now - asked >= 0.5 then
			local least: number? = nil
			local from = if #list > 0 then maze:spread(here, false) else {}
			for _, b in list do
				local steps = from[b.cell.c .. "," .. b.cell.r]
				if steps then
					least = math.min(least or math.huge, steps * maze.pitch)
				end
			end
			brain:company(least, math.min(now - asked, 1))
			asked = now
		end

		local action = brain:update(dt, now, here, near, arrived)

		if action.state == "Chase" and lastState ~= "Chase" and now - lastRoar > 12 then
			lastRoar = now
			Cue.play(pos + Vector3.new(0, 3, 0), cfg.Sounds.Roar)
		end
		lastState = action.state

		if action.catch then
			for _, b in list do
				if tostring(b.player.UserId) == action.catch then
					if Catch.take(m, id, b.player, "doctor") then
						caught += 1
						-- both hands come up to your face, and stay there (Shared/Anim/ZombieAnims: "seize")
						setVisual("Windup", 0)
						task.delay(dcfg.Windup, function()
							if visual == "Windup" then
								setVisual("Strike", 0)
							end
						end)
						task.delay(dcfg.Windup + dcfg.Strike, function()
							if visual == "Strike" then
								setVisual("Recover", 0)
							end
						end)
					end
				end
			end
		end

		if action.state == "Hold" then
			arrived = true -- (his hands are full: see above)
		elseif action.walk then
			local can, there = walkToward(here, action.walk, action.at, action.speed)
			arrived = there
			if can then
				setVisual(if action.speed >= dcfg.RunFrom then "Run" else "Walk", if there then 0 else action.speed)
				-- his step, as his feet go: slower when he strolls
				if not there and now - lastStomp > math.clamp(8.4 / math.max(action.speed, 1), 0.62, 1.2) then
					lastStomp = now
					Cue.play(pos, cfg.Sounds.Stomp)
				end
			else
				brain:giveUp()
				setVisual("Idle", 0)
			end
		else
			setVisual("Idle", 0)
		end
	end

	--======================================================================
	-- Life
	--======================================================================

	-- Puts the Doctor on the plan at `cell` and lets him go. The stops of his round are the halls and the places between them.
	function handle.start(cell: CatacombMaze.Cell)
		if running then
			return
		end
		running = true
		local x, z = maze:centre(cell.c, cell.r)
		local spawned = EnemyService.spawn(dcfg.Id, Vector3.new(x, floorY, z), 1, floorY)
		local entity = CombatService.getEntity(spawned)
		if not (entity and entity.model) then
			ctx.warn("doctor: no body (configs/Enemies." .. dcfg.Id .. ")")
			running = false
			return
		end
		id = spawned
		model = entity.model :: Model
		-- nothing hurts him; the tester's bow, which ends anything, only tells him where to go
		entity:grantInvulnerability(math.huge)
		entity.onSlay = function() end
		local m = model :: Model
		m:SetAttribute("State", "Idle")
		m:SetAttribute("Seq", 0)
		m:SetAttribute("Move", 0)
		m:SetAttribute("Doctor", true)
		HunterGlow.put(m, dcfg.Glow)

		local stops: { CatacombMaze.Cell } = {}
		local dist = maze:spread(cell, false)
		for _, hall in plan.Halls do
			-- a corner of the hall, not its middle: things stand in the middle of a hall
			local c, r = hall.c0, hall.r1
			if dist[c .. "," .. r] ~= nil then
				table.insert(stops, { c = c, r = r })
			end
		end
		for k, steps in dist do
			if steps > 0 and steps % 7 == 0 and #stops < 9 then
				local c, r = string.match(k, "(-?%d+),(-?%d+)")
				table.insert(stops, { c = tonumber(c) :: number, r = tonumber(r) :: number })
			end
		end
		local hall = maze:hall(dcfg.HomeHall)
		local home = if hall then { c = hall.c0, r = hall.r1 } else cell

		brain = DoctorBrain.new(dcfg, ncfg, stops, home)
		-- a stop two or three cells from somebody: near enough to be heard coming, not at their feet
		brain.lure = function(): CatacombMaze.Cell?
			local list = bodies()
			if #list == 0 then
				return nil
			end
			local someone = list[math.random(1, #list)]
			local around = maze:spread(someone.cell, false)
			local found: { CatacombMaze.Cell } = {}
			for k, steps in around do
				if steps == 2 or steps == 3 then
					local c, r = string.match(k, "(-?%d+),(-?%d+)")
					table.insert(found, { c = tonumber(c) :: number, r = tonumber(r) :: number })
				end
			end
			return if #found > 0 then found[math.random(1, #found)] else nil
		end
		-- the stop that is farthest from whoever is nearest to it: when he has been about them long enough
		brain.away = function(): CatacombMaze.Cell?
			local far: { [string]: number } = {}
			for _, someone in bodies() do
				for k, steps in maze:spread(someone.cell, false) do
					far[k] = math.min(far[k] or math.huge, steps)
				end
			end
			local best: CatacombMaze.Cell?, most = nil, 0
			for _, stop in stops do
				local steps = far[stop.c .. "," .. stop.r]
				if steps and steps > most then
					best, most = stop, steps
				end
			end
			return best
		end
		offArrows = ProjectileService.onLanded(onArrow)

		task.spawn(function()
			while running do
				local ok, err = pcall(tick, TICK)
				if not ok then
					ctx.warn("doctor: " .. tostring(err))
				end
				task.wait(TICK)
			end
		end)
	end

	-- The last lever: he comes running, and his ears are sharper, for `HuntSeconds`.
	function handle.hunt(seconds: number)
		if brain then
			brain:hunt(seconds, os.clock())
			local p = position()
			if p then
				lastRoar = os.clock()
				Cue.play(p + Vector3.new(0, 3, 0), cfg.Sounds.Roar)
			end
		end
	end

	function handle.stop()
		running = false
		if offArrows then
			offArrows()
			offArrows = nil
		end
		if id and model and model.Parent then
			EnemyService.despawn(id)
		end
		id = nil
		model = nil
	end

	function handle.isAlive(): boolean
		return running
	end

	function handle.model(): Model?
		return model
	end

	function handle.brain(): any
		return brain
	end

	-- how many he has caught (the tests ask)
	function handle.caught(): number
		return caught
	end

	return handle
end

return Doctor
