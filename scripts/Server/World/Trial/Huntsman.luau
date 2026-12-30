--!strict
--[[
	Trial.Huntsman
	The Huntsman of the King's Wood, in the world (docs/systems/Forest.md): it spawns him, asks every pair of eyes in the wood
	whether they have him in view, walks him between the trees while none has, and gives whoever he touches to `Trial/Catch`.
	What he DECIDES is `Domain/HuntsmanBrain`; this module is only the legs and the hands.

	WHO IS LOOKING. Ten times a second, for every living player in the wood: is he inside `See.Reach` and `See.HalfAngle` of
	where they face (the body faces where the first person camera looks), and does a ray from their eyes reach his head or his
	chest (trunks, rocks, huts and the ground stop it; leaves do not).

	WHILE HE IS LOOKED AT he carries the attribute `Frozen`: the clients (ZombieAnimController) stop his body in the middle of
	whatever step it was in. When the lanterns gutter, the attribute `Gutter` counts up (DreadController puts the lantern out
	for that breath).

	LEGS. The pathfinder, with a body as wide and tall as his, walks him round the trunks; where it finds no way he goes
	straight. He never steps into a lit fire's glow: he stops at its edge. His feet follow the ground, and they are heard.

	NOTHING HURTS HIM (2026-12-27): no blade, no arrow, not the tester's bow either.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Server = script.Parent.Parent.Parent
local HunterGlow = require(Server.Domain.HunterGlow)
local HuntsmanBrain = require(Server.Domain.HuntsmanBrain)
local Pace = require(Server.Domain.Pace)
local EnemyService = require(script.Parent.Parent.EnemyService)
local CombatService = require(script.Parent.Parent.CombatService)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)
local Scaling = require(ReplicatedStorage.Shared.Scaling)

local Huntsman = {}

local TICK = 0.1
local REPATH = 1.6 -- seconds between new paths to the same goal
local REPATH_MOVE = 6 -- or when the goal moves this far

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

--[[
	ctx    the trial's context (note, warn, area)
	cfg    configs/Forest
	glows  a function that returns the burning fires' centres (their light is safe and he will not come into it)
]]
function Huntsman.create(ctx: any, cfg: any, glows: () -> { Vector3 })
	local H = cfg.Huntsman
	local handle: any = {}

	local running = false
	local id: string? = nil
	local model: Model? = nil
	local brain: any = nil
	local pivotAbove = 4
	local seq = 0
	local visual = "Idle"
	local path: { PathWaypoint }? = nil
	local pathGoal: Vector3? = nil
	local pathAt = 0
	local wp = 1
	local lastStep = 0
	local pace = 0 -- how fast he goes right now
	local gutters = 0
	local holding = 0 -- he has somebody: nothing else happens until then
	local caught = 0
	local met = false -- somebody has had him in view once

	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	groundParams.FilterDescendantsInstances = { Workspace.Terrain }

	local function groundY(x: number, z: number, near: number): number
		local hit = Workspace:Raycast(Vector3.new(x, near + 30, z), Vector3.new(0, -80, 0), groundParams)
		return if hit then hit.Position.Y else near
	end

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

	local function freeze(on: boolean)
		local m = model
		if m and (m:GetAttribute("Frozen") == true) ~= on then
			m:SetAttribute("Frozen", if on then true else nil)
		end
	end

	local function inGlow(at: Vector3, extra: number?): boolean
		for _, g in glows() do
			if flat(at - g).Magnitude <= cfg.Fire.Glow + (extra or 0) then
				return true
			end
		end
		return false
	end

	-- the living players in the wood
	local function bodies(): { { player: Player, root: BasePart, head: BasePart } }
		local out = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local head = character and character:FindFirstChild("Head")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and head and head:IsA("BasePart") and humanoid and humanoid.Health > 0 and cfg.contains(root.Position) then
				table.insert(out, { player = player, root = root, head = head })
			end
		end
		return out
	end

	-- a ray that nothing solid stops (no body is in the way of another)
	local function clearLine(from: Vector3, to: Vector3, params: RaycastParams): boolean
		return Workspace:Raycast(from, to - from, params) == nil
	end

	local function isWatched(list: { { player: Player, root: BasePart, head: BasePart } }, m: Model): boolean
		local ignore: { Instance } = { m }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(ignore, p.Character)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		local at = m:GetPivot().Position
		local face = m:FindFirstChild("Head")
		local top = if face and face:IsA("BasePart") then face.Position else at + Vector3.new(0, 2.5, 0)
		for _, b in list do
			if HuntsmanBrain.inView(H.See, b.head.Position, b.root.CFrame.LookVector, at) then
				if clearLine(b.head.Position, top, params) or clearLine(b.head.Position, at, params) then
					return true
				end
			end
		end
		return false
	end

	--======================================================================
	-- Legs
	--======================================================================
	local function stepToward(goal: Vector3, speed: number, now: number)
		local m = model :: Model
		local pos = m:GetPivot().Position
		local feet = pos - Vector3.new(0, pivotAbove, 0)
		-- a fresh path when the goal has moved or the old one is old
		if not pathGoal or flat(goal - pathGoal).Magnitude > REPATH_MOVE or now - pathAt > REPATH or not path then
			pathGoal = goal
			pathAt = now
			local p = PathfindingService:CreatePath({ AgentRadius = 2.2, AgentHeight = 9, AgentCanJump = false, WaypointSpacing = 5 })
			local ok = pcall(function()
				p:ComputeAsync(feet, goal)
			end)
			if ok and p.Status == Enum.PathStatus.Success then
				path = p:GetWaypoints()
				wp = 2
			else
				path = nil
			end
			if not model then
				return
			end
		end
		local target = goal
		if path and path[wp] then
			target = path[wp].Position
			if flat(target - feet).Magnitude < 1.5 then
				wp += 1
				if path[wp] then
					target = path[wp].Position
				end
			end
		end
		local delta = flat(target - feet)
		local dist = delta.Magnitude
		if dist < 0.05 then
			return
		end
		local dir = delta.Unit
		pace = Pace.next(pace, speed, TICK)
		local nextFeet = feet + dir * math.min(pace * TICK, dist)
		-- never into a burning fire's light
		if inGlow(nextFeet, 1) then
			m:PivotTo(CFrame.lookAt(pos, pos + dir))
			setVisual("Idle", 0)
			return
		end
		local y = groundY(nextFeet.X, nextFeet.Z, feet.Y)
		local nextPos = Vector3.new(nextFeet.X, y + pivotAbove, nextFeet.Z)
		local turned = CFrame.new(nextPos) * (m:GetPivot().Rotation:Lerp(CFrame.lookAt(Vector3.zero, dir).Rotation, 0.3))
		m:PivotTo(turned)
		setVisual(if speed >= 12 then "Run" else "Walk", speed)
		if now - lastStep > (if speed >= 12 then 0.45 else 0.62) then
			lastStep = now
			Cue.play(nextPos - Vector3.new(0, pivotAbove, 0), cfg.Sounds.Step)
		end
	end

	--======================================================================
	-- The loop
	--======================================================================
	local function tick()
		local m = model
		if not (m and brain) then
			return
		end
		local now = os.clock()
		if now < holding then
			return
		end
		local feet = m:GetPivot().Position - Vector3.new(0, pivotAbove, 0)
		local list = bodies()
		local targets: { HuntsmanBrain.Target } = {}
		for _, b in list do
			-- (somebody who is just getting up again, or whom he has already, is nobody to go for)
			if Catch.free(b.player) then
				table.insert(targets, { id = tostring(b.player.UserId), at = b.root.Position, safe = inGlow(b.root.Position) })
			end
		end
		local watched = isWatched(list, m)
		if watched and not met then
			met = true
			ctx.note(cfg.Met, 5)
		end
		local action = brain:update(TICK, now, feet, watched, targets)

		if action.gutter then
			gutters += 1
			m:SetAttribute("Gutter", gutters)
		end

		if action.take then
			for _, b in list do
				if tostring(b.player.UserId) == action.take and id then
					freeze(false)
					if Catch.take(m, id, b.player, "huntsman") then
						caught += 1
						holding = now + Catch.SECONDS + 0.5
						-- both hands come up to your face, and stay there (Shared/Anim/ZombieAnims: "seize")
						setVisual("Windup", 0)
						task.delay(H.Windup, function()
							if visual == "Windup" then
								setVisual("Strike", 0)
							end
						end)
						brain:leave(feet, targets)
					end
					return
				end
			end
		end

		if action.goal then
			freeze(false)
			stepToward(action.goal, action.speed, now)
		elseif action.state == "Still" then
			-- caught in the middle of a step
			freeze(true)
			pace = 0
		else
			freeze(false)
			setVisual("Idle", 0)
		end
	end

	--======================================================================
	-- Life
	--======================================================================

	-- Puts him at `at`; `hides` are the far places he goes away to.
	function handle.start(at: Vector3, hides: { Vector3 })
		if running then
			return
		end
		running = true
		local spawned = EnemyService.spawn(H.Id, at, 1, at.Y - 0.5)
		local entity = CombatService.getEntity(spawned)
		if not (entity and entity.model) then
			ctx.warn("huntsman: no body (configs/Enemies." .. H.Id .. ")")
			running = false
			return
		end
		id = spawned
		-- nothing hurts him, the tester's bow neither
		entity:grantInvulnerability(math.huge)
		entity.onSlay = function() end
		model = entity.model :: Model
		local m = model :: Model
		local box, size = m:GetBoundingBox()
		local head = m:FindFirstChild("Head")
		local bottom = box.Position.Y - size.Y / 2
		local floor = groundY(at.X, at.Z, at.Y)
		m:PivotTo(m:GetPivot() + Vector3.new(0, floor - bottom, 0))
		pivotAbove = m:GetPivot().Position.Y - floor
		if not head then
			ctx.warn("huntsman: his body has no head to look at")
		end
		m:SetAttribute("State", "Idle")
		m:SetAttribute("Seq", 0)
		m:SetAttribute("Move", 0)
		m:SetAttribute("Hunter", true)
		HunterGlow.put(m, H.Glow)
		-- (a run with more Danger makes him quicker: configs/Difficulty.Danger.AtFull.Hunter)
		local mind = table.clone(H)
		mind.Speeds = Scaling.paced(H.Speeds)
		brain = HuntsmanBrain.new(mind, hides)

		task.spawn(function()
			while running do
				local ok, err = pcall(tick)
				if not ok then
					ctx.warn("huntsman: " .. tostring(err))
				end
				task.wait(TICK)
			end
		end)
	end

	-- `n` fires burn: he blows his horn, far off, and is quicker.
	function handle.setLit(n: number)
		if brain then
			brain:setLit(n)
		end
		if model then
			Cue.play(model:GetPivot().Position + Vector3.new(0, 4, 0), cfg.Sounds.Horn)
		end
	end

	function handle.stop()
		running = false
		if id and model and model.Parent then
			EnemyService.despawn(id)
		end
		id = nil
		model = nil
	end

	function handle.model(): Model?
		return model
	end

	function handle.brain(): any
		return brain
	end

	function handle.caught(): number
		return caught
	end

	function handle.isRunning(): boolean
		return running
	end

	return handle
end

return Huntsman
