--!strict
--[[
	Trial.Huntsman
	The Huntsman of the King's Wood, in the world (docs/systems/Forest.md): it spawns him, asks every pair of eyes in the wood
	whether they have him in view, walks him between the trees while none has, and gives whoever he touches to `Trial/Catch`.
	What he DECIDES is `Domain/HuntsmanBrain`; this module is only the legs and the hands.

	WHO IS LOOKING. Ten times a second, for every living player in the wood: is he inside `See.Reach` and `See.HalfAngle` of
	where they face (the body faces where the first person camera looks), and does a ray from their eyes reach his head, his
	chest or a shoulder (Shared/World/Sight; trunks, rocks, huts and the ground stop it; leaves do not).

	WHILE HE IS LOOKED AT he carries the attribute `Frozen`: every screen stops his body. When the lanterns gutter, the attribute
	`Gutter` counts up (DreadController puts the lantern out for that breath).

	NEARER, AND OTHERWISE (2026-12-30). Nobody ever sees him walk, so every look may find him in another still. This module
	chooses it while nobody looks (Domain/HuntsmanWays.still) and writes its name (`Pose`), whom he goes for (`Prey`, their UserId)
	and the trunk he stands behind (`TrunkAt`: its place, its thickness in the middle number). Every screen draws the same still in
	the same place (Client/Controllers/HuntsmanController). Now and then he stands half behind a trunk; now and then he is gone.

	THE FIRST MEETING (`reads`): he stands behind whoever reads the gamekeepers' board; or behind them on the way they came.

	WHILE YOU LIGHT A FIRE (`whileLighting`): at the first one he comes up behind you; at the second there is only a silence; at the
	third his steps come up behind you, and nobody is there.

	THE LAST ROAD (`lastRoad`): when three fires burn, he comes after them all the way to the gate, and never falls behind.

	LEGS. The pathfinder, with a body as wide and tall as his, walks him round the trunks; where it finds no way he goes
	straight. He never steps into a lit fire's glow: he goes round it, or out of it, or waits at its edge. His feet follow the
	ground, and they are heard.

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
local HuntsmanWays = require(Server.Domain.HuntsmanWays)
local Pace = require(Server.Domain.Pace)
local EnemyService = require(script.Parent.Parent.EnemyService)
local CombatService = require(script.Parent.Parent.CombatService)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)
local Util = require(script.Parent.Util)
local Net = require(ReplicatedStorage.Shared.Net)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Sight = require(ReplicatedStorage.Shared.World.Sight)

local Huntsman = {}

local TICK = 0.1
local REPATH = 1.6 -- seconds between new paths to the same goal
local REPATH_MOVE = 6 -- or when the goal moves this far
local TREES = "Decorations.Area6.Forest.MeshTrees"
local HUSH = 40 -- studs from a fire: whoever stands so near hears the wood go silent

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
	local rng = Random.new()
	local straightTill = 0 -- until then he goes straight on: the lane is free
	-- how he stands
	local still: any = nil -- the row of H.Stills he would be found in now
	local stillFar = 0 -- how far they were when it was chosen
	local behindTrunk: HuntsmanWays.Trunk? = nil -- the trunk he stands half behind
	local lastSeen: string? = nil -- the one he was last seen in
	local had: { [string]: boolean } = {}
	local wasWatched = false
	local peekedAt, vanished = -math.huge, 0
	local trunks: { HuntsmanWays.Trunk }? = nil
	-- the fires: what has been done at each (`whileLighting`)
	local cameUp = false
	local cameUpFire: Vector3? = nil
	local silent: { [Vector3]: boolean } = {}
	local tookAt = -math.huge -- when he last had somebody
	-- the first meeting: until when he waits to be looked at, and then until when he is gentle
	type Meeting = { waits: number, till: number? }
	local meeting: Meeting? = nil
	local meets = false -- there has been one, or there is none any more
	-- the last road
	type Road = { began: number?, over: boolean, stood: { [Player]: number }, broke: { [number]: boolean } }
	local road: Road? = nil

	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	groundParams.FilterDescendantsInstances = { Workspace.Terrain }

	local function groundAt(x: number, z: number, near: number): number?
		local hit = Workspace:Raycast(Vector3.new(x, near + 30, z), Vector3.new(0, -80, 0), groundParams)
		return if hit then hit.Position.Y else nil
	end
	local function groundY(x: number, z: number, near: number): number
		return groundAt(x, z, near) or near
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
	type Body = { player: Player, root: BasePart, head: BasePart }
	local function bodies(): { Body }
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
	local function throughBodies(): RaycastParams
		local ignore: { Instance } = {}
		if model then
			table.insert(ignore, model)
		end
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(ignore, p.Character)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		-- (leaves and ferns stop nobody's look: he stands behind them and is seen. Every screen asks the same: HuntsmanController)
		params.RespectCanCollide = true
		return params
	end

	-- Would somebody have him before their eyes if he stood at `at`?
	local function watchedAt(list: { Body }, at: CFrame, params: RaycastParams): boolean
		local m = model :: Model
		local face = m:FindFirstChild("Head")
		local top = if face and face:IsA("BasePart") then at * m:GetPivot():PointToObjectSpace(face.Position) else at.Position + Vector3.new(0, 2.5, 0)
		for _, b in list do
			local eye = b.head.Position
			if HuntsmanBrain.inView(H.See, eye, b.root.CFrame.LookVector, at.Position) then
				for _, mark in Sight.marks(at, top) do
					if clearLine(eye, mark, params) then
						return true
					end
				end
			end
		end
		return false
	end
	local function standing(feet: Vector3): CFrame
		return CFrame.new(feet + Vector3.new(0, pivotAbove, 0))
	end

	-- the trunks of the wood that can hide him (they do not walk: once is enough)
	local function allTrunks(): { HuntsmanWays.Trunk }
		if trunks then
			return trunks
		end
		local list: { HuntsmanWays.Trunk } = {}
		local trees = Util.find(TREES)
		local all: { Instance } = if trees then trees:GetChildren() else {}
		for _, tree in all do
			local trunk = tree:FindFirstChild("Trunk")
			if trunk and trunk:IsA("BasePart") then
				local radius = math.min(trunk.Size.X, trunk.Size.Y, trunk.Size.Z) / 2
				if radius >= H.Peek.Radius then
					table.insert(list, { at = trunk.Position, radius = radius })
				end
			end
		end
		trunks = list
		return list
	end

	--======================================================================
	-- How he stands
	--======================================================================
	-- The still in which the next look finds him: chosen anew when he has been seen in the last one, or has come much nearer.
	local function chooseStill(far: number, trunk: HuntsmanWays.Trunk?)
		local m = model
		if not m then
			return
		end
		local now = still
		if now and not trunk and now.name ~= lastSeen and not now.trunk and far >= now.from and far <= now.to and math.abs(far - stillFar) < 6 then
			return
		end
		local row = HuntsmanWays.still(H.Stills, far, lastSeen, had, rng:NextNumber(), trunk ~= nil)
		if row then
			still, stillFar = row, far
			behindTrunk = trunk
			m:SetAttribute("Pose", row.name)
			m:SetAttribute("TrunkAt", if trunk then Vector3.new(trunk.at.X, trunk.radius, trunk.at.Z) else nil)
		end
	end

	-- Stands him somewhere else in one moment, looking at `toward`. (Only while nobody has him or that place in view.)
	local function moveTo(feet: Vector3, toward: Vector3)
		local m = model :: Model
		local at = Vector3.new(feet.X, groundY(feet.X, feet.Z, feet.Y) + pivotAbove, feet.Z)
		local to = flat(toward - at)
		m:PivotTo(if to.Magnitude > 0.1 then CFrame.lookAt(at, at + to) else CFrame.new(at))
		path, pathGoal, pace = nil, nil, 0
		behindTrunk = nil
		setVisual("Idle", 0)
	end

	-- In this still, whatever the dice say.
	local function standAs(name: string, far: number)
		for _, row in H.Stills do
			if row.name == name and model then
				still, stillFar, behindTrunk = row, far, nil
				model:SetAttribute("Pose", name)
				model:SetAttribute("TrunkAt", nil)
			end
		end
	end

	--======================================================================
	-- Legs
	--======================================================================
	local function stepToward(goal: Vector3, speed: number, now: number)
		local m = model :: Model
		local pos = m:GetPivot().Position
		local feet = pos - Vector3.new(0, pivotAbove, 0)
		-- a fresh path when the goal has moved or the old one is old
		if now < straightTill then
			path, pathGoal = nil, nil
		elseif not pathGoal or flat(goal - pathGoal).Magnitude > REPATH_MOVE or now - pathAt > REPATH or not path then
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
		-- never into a burning fire's light: round it, out of it, or he waits at its edge
		local free = HuntsmanWays.step(feet, dir, math.min(pace * TICK, dist), goal, glows(), cfg.Fire.Glow + 1)
		if not free then
			m:PivotTo(CFrame.lookAt(pos, pos + dir))
			setVisual("Idle", 0)
			return
		end
		local nextFeet = free :: Vector3
		local went = flat(nextFeet - feet)
		if went.Magnitude > 0.01 then
			dir = went.Unit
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
	-- The first meeting, and the last road
	--======================================================================
	local function world(list: { Body }, params: RaycastParams): HuntsmanWays.World
		return {
			ground = groundAt,
			free = function(from: Vector3, to: Vector3): boolean
				return clearLine(from, to, params)
			end,
			seen = function(at: Vector3): boolean
				return watchedAt(list, standing(at), params)
			end,
		}
	end
	local function feetOf(b: Body): Vector3
		local p = b.root.Position
		return Vector3.new(p.X, groundY(p.X, p.Z, p.Y - 3), p.Z)
	end
	local function speedOf(b: Body): Vector3
		return flat(b.root.AssemblyLinearVelocity)
	end

	-- Puts him behind `b`, who has their face to `before`, up the first free lane of these lengths. False: there is none.
	local function putBehind(b: Body, before: Vector3, lengths: { number }, list: { Body }, params: RaycastParams): number?
		local stand = feetOf(b)
		for _, far in lengths do
			local at = HuntsmanWays.behind(world(list, params), stand, before, far, H.Behind)
			if at then
				freeze(false)
				brain:back()
				moveTo(at, stand)
				return far
			end
		end
		return nil
	end

	-- True: this turn of the loop belongs to it.
	local function meet(list: { Body }, targets: { HuntsmanBrain.Target }, feet: Vector3, watched: boolean, params: RaycastParams, now: number)
		local M = H.Meeting
		local one = meeting
		if one then
			if not one.till then
				if watched then
					one.till = now + M.Gentle
					brain:gentle(M.Near, M.Gentle, now)
				elseif now > one.waits then
					meeting = nil
				end
			elseif now > (one.till :: number) then
				meeting = nil
				if brain.state ~= "Away" then
					brain:vanish(feet, targets, M.Gone)
				end
			end
			return
		end
		if meets then
			return
		elseif met then
			meets = true
			return
		end
		-- nobody has read the board: the first of them is well into the wood
		local first: Body? = nil
		local deep = M.Past.From
		for _, b in list do
			local far = flat(b.root.Position - cfg.WayIn).Magnitude
			if far > deep then
				first, deep = b, far
			end
		end
		if first and speedOf(first).Magnitude > 5 then
			local stand = feetOf(first)
			local far = putBehind(first, stand + speedOf(first).Unit * 10, M.Past.Behind, list, params)
			if far then
				meets = true
				meeting = { waits = now + M.Past.Wait }
				standAs(M.Still, far)
				brain:gentle(M.Near, M.Past.Wait + 1, now)
				brain:waitSeen(M.Past.Wait, now)
				Cue.play((model :: Model):GetPivot().Position - Vector3.new(0, pivotAbove, 0), cfg.Sounds.Branch)
			end
		end
	end

	-- Everybody who is alive, wherever they are (somebody at the gate looks back).
	local function everybody(): { Body }
		local out = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root, head = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChild("Head")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and head and head:IsA("BasePart") and humanoid and humanoid.Health > 0 then
				table.insert(out, { player = player, root = root, head = head })
			end
		end
		return out
	end

	-- The last road. True: nothing else is to be done in this turn of the loop.
	local function follow(list: { Body }, feet: Vector3, watched: boolean, params: RaycastParams, now: number): boolean
		local r, R = road, H.Road
		if not r or r.over then
			return false
		end
		local way: Vector3 = cfg.WayOut
		if not r.began then
			-- the last of them is on it
			local last: Body? = nil
			local far = 0
			for _, b in list do
				local d = flat(b.root.Position - way).Magnitude
				if d > R.From or b.root.Position.X < cfg.Inner.X0 then
					return false
				elseif d > far then
					last, far = b, d
				end
			end
			if not last or now < holding or speedOf(last).Magnitude < 5 or flat(way - last.root.Position):Dot(speedOf(last)) <= 0 then
				return false
			end
			local lane = putBehind(last, feetOf(last) + speedOf(last).Unit * 10, { R.Behind, R.Behind - 6, R.Behind - 12 }, list, params)
			if not lane then
				return false
			end
			r.began = now
			meeting, meets = nil, true
			standAs("post", lane)
			brain:gentle(R.Near, R.Wait, now)
			brain:waitSeen(R.Wait, now)
			Cue.play((model :: Model):GetPivot().Position - Vector3.new(0, pivotAbove, 0), cfg.Sounds.Branch)
			for _, b in list do
				Net.getEvent("FrightEvent"):FireClient(b.player, { name = "fright", kind = "road" })
			end
			return true
		end
		if #list == 0 then
			-- they are out: he stands at the edge of his wood and looks after them
			r.over = true
			local all = everybody()
			local edge = Vector3.new(R.Edge.X, groundY(R.Edge.X, R.Edge.Z, R.Edge.Y), R.Edge.Z)
			if flat(feet - edge).Magnitude > 6 and not watchedAt(all, (model :: Model):GetPivot(), params) and not watchedAt(all, standing(edge), params) then
				moveTo(edge, edge + Vector3.new(0, 0, -20))
				standAs("post", 30)
			end
			return true
		end
		if brain.state == "Away" then
			return false -- (he has had somebody)
		end
		-- who moves is not taken
		local nearest: Body? = nil
		local least = math.huge
		for _, b in list do
			if speedOf(b).Magnitude > 4 then
				r.stood[b.player] = now
			end
			local d = flat(b.root.Position - feet).Magnitude
			if d < least then
				nearest, least = b, d
			end
		end
		local n = nearest :: Body
		if now - (r.stood[n.player] or r.began :: number) < R.Stood then
			brain:gentle(R.Near, 0.35, now)
		end
		for _, near in R.Breaks do
			if least < near and not r.broke[near] then
				r.broke[near] = true
				Cue.play(feet, cfg.Sounds.Branch)
			end
		end
		-- he never falls behind (nor out of the sight of whoever turns round at the first branch)
		local lost = if now - (r.began :: number) > R.Wait then R.Lost else R.Behind + 5
		if least > lost and not watched and now - brain.lastSeenAt > H.Wake then
			local before = if speedOf(n).Magnitude > 2 then feetOf(n) + speedOf(n).Unit * 10 else way
			local pacing = pace
			if putBehind(n, before, { R.Again, R.Again + 4 }, list, params) then
				pace = pacing -- (he comes as fast as he came)
				brain.waitTill = -math.huge
			end
		end
		return false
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
		local params = throughBodies()
		local targets: { HuntsmanBrain.Target } = {}
		for _, b in list do
			-- (somebody who is just getting up again, or whom he has already, is nobody to go for)
			if Catch.free(b.player) then
				table.insert(targets, { id = tostring(b.player.UserId), at = b.root.Position, safe = inGlow(b.root.Position) })
			end
		end
		local watched = watchedAt(list, m:GetPivot(), params)
		if watched and not met then
			met = true
			ctx.note(cfg.Met, 5)
		end
		if watched and still and brain.state ~= "Gutter" then
			lastSeen = still.name
			had[still.name] = true
		end
		meet(list, targets, feet, watched, params, now)
		if follow(list, feet, watched, params, now) then
			wasWatched = watched
			return
		end
		feet = m:GetPivot().Position - Vector3.new(0, pivotAbove, 0)
		if meeting and not (meeting :: Meeting).till and not watched then
			-- (he waits as he was put there)
			m:SetAttribute("Prey", if targets[1] then tonumber(targets[1].id) else nil)
		end
		-- the one he goes for, and how far they are
		local prey: HuntsmanBrain.Target? = nil
		local far = math.huge
		for _, t in targets do
			local d = flat(t.at - feet).Magnitude
			if t.id == brain.target or (d < far and (prey == nil or (prey :: any).id ~= brain.target)) then
				prey, far = t, d
			end
		end

		-- they have looked away: now and then he is not there any more when they look again
		if wasWatched and not watched and not road and brain.state ~= "Away" and now > brain.gentleTill and far <= H.Vanish.Within and vanished < H.Vanish.Most and rng:NextNumber() < H.Vanish.Chance then
			vanished += 1
			brain:vanish(feet, targets, H.Vanish.Seconds)
		end
		wasWatched = watched

		local action = brain:update(TICK, now, feet, watched, targets)
		local state: string = action.state

		if action.gutter then
			gutters += 1
			m:SetAttribute("Gutter", gutters)
		end
		-- (while the glance away is still forgiven he stands as he was seen)
		local unseen: boolean = if watched then state == "Gutter" else state ~= "Still"
		if prey and unseen then
			local at: Vector3 = (prey :: any).at
			m:SetAttribute("Prey", tonumber((prey :: any).id))
			-- half behind a trunk, for somebody who knows that he is there and will look again
			local spot: HuntsmanWays.Peek? = nil
			local again = state == "Wait" and behindTrunk ~= nil
			if again then
				-- (they walk on: he keeps to the edge that they will look at)
				spot = HuntsmanWays.peek({ behindTrunk :: HuntsmanWays.Trunk }, at, feet, H.Peek)
			elseif state == "Stalk" and not road and action.goal and now - brain.lastSeenAt < H.Peek.Lately and now - peekedAt > H.Peek.Every then
				spot = HuntsmanWays.peek(allTrunks(), at, feet, H.Peek)
			end
			if spot and not watchedAt(list, standing(spot.at), params) then
				if flat(spot.at - feet).Magnitude > 0.3 then
					moveTo(spot.at, at)
				end
				if not again then
					peekedAt = now
					chooseStill(far, spot.trunk)
					brain:waitSeen(H.Peek.Wait, now)
				end
				return
			elseif not again and not (meeting and not (meeting :: Meeting).till) then
				chooseStill(far)
			end
		end

		if action.gone and action.goal then
			-- nobody looks: he is not here any more
			freeze(false)
			local hides = { action.goal :: Vector3 }
			for _, h in brain.hides do
				table.insert(hides, h)
			end
			for _, h in hides do
				if not watchedAt(list, standing(h), params) then
					brain.hide = h
					moveTo(h, if prey then (prey :: any).at else h)
					return
				end
			end
		end

		if action.take then
			for _, b in list do
				if tostring(b.player.UserId) == action.take and id then
					freeze(false)
					if Catch.take(m, id, b.player, "huntsman") then
						caught += 1
						tookAt = now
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
		elseif watched then
			-- he stands as he was found, and faces the one he goes for (or shows them his back)
			if m:GetAttribute("Frozen") ~= true and prey then
				local at = m:GetPivot().Position
				local to = flat((prey :: any).at - at) * (if still and still.away then -1 else 1)
				if to.Magnitude > 0.1 then
					m:PivotTo(CFrame.lookAt(at, at + to))
				end
			end
			freeze(true)
			pace = 0
		else
			-- (a glance away is forgiven: he still stands)
			freeze(state == "Still")
			setVisual("Idle", 0)
			if action.face then
				local at = m:GetPivot().Position
				local to = flat(action.face - at)
				if to.Magnitude > 0.1 then
					m:PivotTo(CFrame.lookAt(at, at + to))
				end
			end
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
		chooseStill(H.See.Reach)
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

	--======================================================================
	-- What the wood asks of him
	--======================================================================
	--[[
		Somebody has opened the gamekeepers' board (`board`: where it stands). If nobody has met him yet, he stands behind them now, and
		stirs when he has been looked at. Their screen is told: his shadow lies on the board when they put the page down.
	]]
	function handle.reads(player: Player, board: Vector3)
		local m = model
		if not (m and brain) or meets or met or os.clock() < holding then
			return
		end
		local M = H.Meeting
		local list = bodies()
		for _, b in list do
			if b.player == player then
				local now = os.clock()
				local far = putBehind(b, board, M.Far, list, throughBodies())
				if far then
					meets = true
					meeting = { waits = now + M.Wait }
					standAs(M.Still, far)
					m:SetAttribute("Prey", player.UserId)
					brain:gentle(M.Near, M.Wait + 1, now, tostring(player.UserId))
					brain:waitSeen(M.Wait, now)
					Net.getEvent("FrightEvent"):FireClient(player, { name = "fright", kind = "board" })
				end
				return
			end
		end
	end

	-- Three fires burn and the gate is up: from now on he waits for them on the last road.
	function handle.lastRoad()
		if not road then
			road = { began = nil, over = false, stood = {}, broke = {} }
		end
	end

	-- Has anybody at all him before their eyes? (Nobody sees him taken away.)
	function handle.looked(): boolean
		local m = model
		return m ~= nil and watchedAt(everybody(), m:GetPivot(), throughBodies())
	end

	-- Steps that come up behind them, quicker and quicker, and stop at their back. Nobody is there.
	local function stepsOnly(from: Vector3, stand: Vector3)
		local way = flat(stand - from).Unit
		local at, wait = from, 0.52
		task.spawn(function()
			for _ = 1, 8 do
				if not running or flat(stand - at).Magnitude < 3.5 then
					return
				end
				Cue.play(at, cfg.Sounds.Step)
				at += way * 3
				task.wait(wait)
				wait = math.max(0.2, wait * 0.82)
			end
		end)
	end

	--[[
		Somebody (`player`) has taken hold of a cold fire's wood (`fire`); `n` burn already. Trial/Forest tells it. Once for each fire,
		not for each time they take hold: who lets go and turns round finds him where he has got to.
	]]
	function handle.whileLighting(player: Player, fire: Vector3, n: number)
		local m = model
		if not (m and brain) then
			return
		end
		local B = H.Behind
		if cameUpFire == fire then
			-- (he stands behind them already, and their hands are full once more)
			brain:gentle(B.Stop, cfg.Fire.Hold + 1.2, os.clock(), tostring(player.UserId))
		end
		if silent[fire] then
			return
		end
		silent[fire] = true
		local list = bodies()
		for _, b in list do
			if flat(b.root.Position - fire).Magnitude < HUSH then
				Net.getEvent("FrightEvent"):FireClient(b.player, { name = "hush", seconds = cfg.Fire.Hold + 0.3 })
			end
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		-- (gone, because he has had somebody: then they have peace)
		local gone = brain.state == "Away" and (cameUp or os.clock() - tookAt < H.AwaySeconds + 10)
		if not (root and root:IsA("BasePart")) or os.clock() < holding or gone then
			return
		end
		local params = throughBodies()
		local stand = Vector3.new(root.Position.X, groundY(root.Position.X, root.Position.Z, root.Position.Y - 3), root.Position.Z)
		if not cameUp then
			-- (nobody may see him leave where he is)
			local from = HuntsmanWays.behind(world(list, params), stand, fire, B.Stop + B.Lead * brain:stalkSpeed(), B)
			if from and not watchedAt(list, m:GetPivot(), params) then
				cameUp, cameUpFire = true, fire
				meeting, meets = nil, true
				brain:back()
				freeze(false)
				moveTo(from, stand)
				pace = brain:stalkSpeed()
				straightTill = os.clock() + cfg.Fire.Hold
				brain:gentle(B.Stop, cfg.Fire.Hold + 1.2, os.clock(), tostring(player.UserId))
			end
		elseif n >= 2 and flat(m:GetPivot().Position - fire).Magnitude > 45 then
			local from = HuntsmanWays.behind(world(list, params), stand, fire, 24, B)
			if from then
				stepsOnly(from, stand)
			end
		end
	end

	--[[
		That fire has caught, and burns in `CatchSeconds`: they let go and turn round. Behind whoever lit the first one he stands
		and may come nearer, but takes nobody before there is light to stand in; at every other there is a moment to turn round.
	]]
	function handle.catches(fire: Vector3)
		if brain then
			brain:gentle(H.Behind.Least, if cameUpFire == fire then cfg.Fire.CatchSeconds + 1 else 1.2, os.clock())
		end
	end

	-- That fire burns now. If he stood behind whoever lit it, he is gone as soon as nobody looks.
	function handle.burns(fire: Vector3)
		local m = model
		if m and brain and cameUpFire == fire then
			cameUpFire = nil
			brain:gentle(H.Behind.Stop - 1, 2, os.clock())
			brain:vanish(m:GetPivot().Position - Vector3.new(0, pivotAbove, 0), {}, H.Behind.Gone)
		end
	end

	-- `n` fires burn: he blows his horn, from wherever he is, and is quicker.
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
