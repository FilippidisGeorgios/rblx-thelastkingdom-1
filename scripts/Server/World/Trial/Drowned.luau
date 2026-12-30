--!strict
--[[
	Trial.Drowned
	The Drowned One of the Drowned Yards, in the world (docs/systems/DrownedYards.md): it spawns it, knows where a body of its
	size can swim and where it can run, carries it there, and gives whoever it reaches to `Trial/Catch`. What it DECIDES while
	there is water is `Domain/DrownedBrain`; who swims, who is dry and what is stood on is told to it by `Trial/Yards`, twenty
	times a second (`step`).

	ITS LIFE
	  water   the brain leads it: it wanders deep, comes, circles, strikes, takes
	  show    the first showing: it comes for one of the dead who has stepped into the water
	  drain   the lake goes out: it swims to the last pool
	  lie     it lies in it
	  rise    it stands up out of it
	  land    it runs on its hands, round what stands there, after whoever is nearest on the ground
	  home    it has had one and there is nobody else: back into its pool, and the run begins anew for whoever wakes
	  bars    the gate is down: it strikes the bars

	ITS BODY is carried level (it only turns about the upright): how it lies in the water, how it runs on its hands and how it
	rears is drawn by every screen (Client/Controllers/DrownedController) from two attributes: `Do` (Swim, Hunt, Rear, Wave,
	Knock, Take, Lie, Rise, Crawl, Bars) and `DoAt` (server time). `Hunts` is how far off a heart feels it.

	WHERE IT CAN GO is looked at once, when the yards begin: a square of four studs is closed to it where stone or timber stands
	in the water it needs (one map for each height of the lake, one for the bare ground). The work is spread over some seconds.

	NOTHING HURTS IT.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Server = script.Parent.Parent.Parent
local DrownedBrain = require(Server.Domain.DrownedBrain)
local HunterGlow = require(Server.Domain.HunterGlow)
local YardWays = require(Server.Domain.YardWays)
local CombatService = require(script.Parent.Parent.CombatService)
local EnemyService = require(script.Parent.Parent.EnemyService)
local Catch = require(script.Parent.Catch)
local Lake = require(ReplicatedStorage.Shared.World.Lake)
local Scaling = require(ReplicatedStorage.Shared.Scaling)

local Drowned = {}

export type Living = { player: Player, at: Vector3, feet: number } -- the middle of a body; how high its feet are
export type Facts = DrownedBrain.Facts & { living: { Living }, level: number }
export type World = {
	knock: (float: string) -> (), -- it strikes this float from below
	wave: (ledge: Vector3) -> (), -- a wave goes over this ledge
	took: (player: Player) -> (), -- it is about to take them (where they will lie has to be said now)
	takeDead: (id: string) -> (), -- it has one of the dead
	stair: Vector3, -- the foot of the stair from the last wheel
	pool: Vector3, -- the middle of the last pool
}

local CELL = 4
local WIDE = 5.4 -- a square is looked at a little wider than it is: the width of its breast
local REPATH = 0.4 -- seconds between new ways to a goal that moves
local BUDGET = 0.0025 -- seconds of each frame for looking at the ground
local HARD = 60 -- from this Danger on it is a hard run
local GROUND = 2
-- how deep its middle swims in each state (less than 0: over the water); Deep and Shallow are the config's
local DEPTH: { [string]: number } = { Hunt = 1.1, Rear = -1.4, Wave = -1.4, Knock = 3.4, Turn = 4.6, Hold = 0.8 }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function yawOf(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

--======================================================================
-- The ground, looked at once
--======================================================================
export type Survey = { water: { YardWays.Ways }, land: YardWays.Ways?, height: (x: number, z: number) -> number, done: boolean }

-- What stands in the yards, of stone and timber: everything but what floats and the marks. (Trial/Yards asks it too.)
function Drowned.scenery(): { Instance }
	local out: { Instance } = {}
	local ground = Workspace:FindFirstChild("Gameplay")
	ground = ground and ground:FindFirstChild("Battleground")
	if not ground then
		return out
	end
	local function put(from: Instance?, but: { string })
		for _, thing in (if from then from:GetChildren() else {}) :: { Instance } do
			if not table.find(but, thing.Name) then
				table.insert(out, thing)
			end
		end
	end
	put(ground:FindFirstChild("Shell"), {})
	put(ground:FindFirstChild("Chamber2"), {})
	put(ground:FindFirstChild("Chamber3"), {})
	local decorations = ground:FindFirstChild("Decorations")
	local area = decorations and decorations:FindFirstChild("Area2")
	put(area, { "Yards" })
	put(area and area:FindFirstChild("Yards"), { "Floats", "Marks" })
	put(decorations and decorations:FindFirstChild("Area3"), {})
	return out
end

--[[
	Looks at the yards, a little each frame: `survey.water[k]` is there as soon as the map for the k-th height of the lake is
	made, `survey.land` last of all.
]]
function Drowned.survey(cfg: any): Survey
	local L = cfg.Lake
	local cols, rows = math.floor((L.X1 - L.X0) / CELL), math.floor((L.Z1 - L.Z0) / CELL)
	local heights: { number } = table.create(cols * rows, GROUND)
	local survey: Survey
	survey = {
		water = {},
		land = nil,
		done = false,
		height = function(x: number, z: number): number
			local c, r = math.floor((x - L.X0) / CELL), math.floor((z - L.Z0) / CELL)
			return heights[math.clamp(r, 0, rows - 1) * cols + math.clamp(c, 0, cols - 1) + 1]
		end,
	}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = Drowned.scenery()
	overlap.RespectCanCollide = true
	overlap.MaxParts = 1
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { Workspace.Terrain }
	down.IgnoreWater = true

	task.spawn(function()
		local began = os.clock()
		local function breathe()
			if os.clock() - began > BUDGET then
				task.wait()
				began = os.clock()
			end
		end
		local function map(low: number, high: number, closed: (x: number, z: number, i: number) -> boolean): YardWays.Ways
			local shut: { boolean } = table.create(cols * rows, false)
			for r = 0, rows - 1 do
				for c = 0, cols - 1 do
					local i = r * cols + c + 1
					local x, z = L.X0 + (c + 0.5) * CELL, L.Z0 + (r + 0.5) * CELL
					shut[i] = closed(x, z, i)
						or #Workspace:GetPartBoundsInBox(CFrame.new(x, (low + high) / 2, z), Vector3.new(WIDE, high - low, WIDE), overlap) > 0
					breathe()
				end
			end
			return YardWays.new({ X0 = L.X0, X1 = L.X1, Z0 = L.Z0, Z1 = L.Z1 }, CELL, function(x: number, z: number): boolean
				local c, r = math.floor((x - L.X0) / CELL), math.floor((z - L.Z0) / CELL)
				return shut[r * cols + c + 1]
			end)
		end
		for r = 0, rows - 1 do
			for c = 0, cols - 1 do
				local hit = Workspace:Raycast(Vector3.new(L.X0 + (c + 0.5) * CELL, 30, L.Z0 + (r + 0.5) * CELL), Vector3.new(0, -60, 0), down)
				if hit then
					heights[r * cols + c + 1] = hit.Position.Y
				end
				breathe()
			end
		end
		for k, level in L.Levels do
			if Lake.stands(level) then
				survey.water[k] = map(math.max(level - 5.4, GROUND + 0.6), level - 0.9, function(x: number, z: number, i: number): boolean
					return not cfg.wet(x, z) or heights[i] > level - 3.4
				end)
			end
		end
		survey.land = map(GROUND + 0.8, GROUND + 5.4, function(_: number, _: number, i: number): boolean
			return heights[i] > GROUND + 2.4
		end)
		survey.done = true
	end)
	return survey
end

--======================================================================
-- The Drowned One
--======================================================================
function Drowned.create(ctx: any, cfg: any, world: World, survey: Survey)
	local D, L = cfg.Drowned, cfg.Lake
	local handle: any = {}
	local rng = Random.new()

	local id: string? = nil
	local model: Model? = nil
	local brain: any = nil
	local speeds: any = D.Speeds
	local pivotAbove = 4 -- its middle over its soles, when it stands
	local mode = "none"
	local caught = 0

	-- its body
	local at = Vector3.zero
	local heading = 0
	local pace = 0
	local depth = D.Deep
	local doing = ""
	local holding = 0 -- it has somebody: nothing else happens until then
	-- the way it goes
	local way: { Vector3 }? = nil
	local wayGoal = Vector3.zero
	local wayGrid: YardWays.Ways? = nil
	local wayAt, wp = -math.huge, 1
	local awayTo: Vector3? = nil
	-- the first showing
	local showTo: Vector3? = nil
	local shown: (() -> ())? = nil
	-- without its water
	local dryAt: number? = nil
	local riseAt = 0
	local lostAt: number? = nil
	local risen = false
	local after: Player? = nil
	local fed: Player? = nil -- whom it has just had, on land
	local stuckAt: number? = nil -- since when it has stood before somebody it cannot come to
	-- the gate
	local barsAt: Vector3? = nil
	local barsTill = 0

	local solid = RaycastParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.FilterDescendantsInstances = Drowned.scenery()
	solid.RespectCanCollide = true
	solid.IgnoreWater = true
	local groundOnly = RaycastParams.new()
	groundOnly.FilterType = Enum.RaycastFilterType.Include
	groundOnly.FilterDescendantsInstances = { Workspace.Terrain }
	groundOnly.IgnoreWater = true

	local function groundY(x: number, z: number): number
		local hit = Workspace:Raycast(Vector3.new(x, 30, z), Vector3.new(0, -60, 0), groundOnly)
		return if hit then hit.Position.Y else survey.height(x, z)
	end

	local function setDo(name: string, again: boolean?)
		if doing == name and not again then
			return
		end
		doing = name
		local m = model
		if m then
			m:SetAttribute("DoAt", Workspace:GetServerTimeNow())
			m:SetAttribute("Do", name)
		end
	end

	-- the map of the water for this height (while it sinks: the one it sinks to, for what stands up out of it by and by)
	local function gridFor(level: number): YardWays.Ways?
		return if level >= L.Levels[1] - 0.05 then survey.water[1] else survey.water[2] or survey.water[1]
	end

	-- the next point on its way to `goal`; nil when there is no way
	local function nextPoint(goal: Vector3, grid: YardWays.Ways?, now: number): Vector3?
		if not grid then
			return goal
		end
		if wayGrid ~= grid or now - wayAt > REPATH and flat(goal - wayGoal).Magnitude > 1.5 or now - wayAt > REPATH * 4 or flat(goal - wayGoal).Magnitude > 9 then
			way = grid:way(at, goal)
			wayGoal, wayGrid, wayAt, wp = goal, grid, now, 1
		end
		local points = way
		if not points then
			return nil
		end
		while wp < #points and flat(points[wp] - at).Magnitude < math.max(2.2, pace * 0.12) do
			wp += 1
		end
		return points[wp]
	end

	local function clearTo(goal: Vector3, y: number): boolean
		local from = Vector3.new(at.X, y, at.Z)
		local to = Vector3.new(goal.X, y, goal.Z) - from
		return to.Magnitude < 0.1 or Workspace:Raycast(from, to, solid) == nil
	end

	--[[
		Carries it toward `goal` for `dt` seconds: it gathers speed, turns by no more than `turning` (radians a second) and slows in a
		turn; round what stands there by the map. `y`: how high to look for a free straight way when the goal is near.
		Returns how far it still has.
	]]
	local function carry(dt: number, now: number, goal: Vector3?, speed: number, turning: number, grid: YardWays.Ways?, y: number): number
		local far = if goal then flat(goal - at).Magnitude else 0
		local point: Vector3? = nil
		local close = false
		if goal and far > 0.05 then
			-- (near, and nothing between: straight, wherever the goal is. A swimmer clings to a wall, where the map is closed.)
			close = far < 11 and clearTo(goal, y)
			point = if close then goal else nextPoint(goal, grid, now)
		end
		if not point or flat(point - at).Magnitude < 0.05 then
			pace = math.max(0, pace - D.Gather * 1.6 * dt)
			return far
		end
		local dir = flat(point - at)
		local off = wrap(yawOf(dir) - heading)
		heading = wrap(heading + math.clamp(off, -turning * dt, turning * dt))
		local want = speed * math.clamp(math.cos(off) * 1.15, 0.16, 1)
		pace += math.clamp(want - pace, -D.Gather * 2.4 * dt, D.Gather * dt)
		local step = math.min(pace * dt, dir.Magnitude)
		local ahead = Vector3.new(-math.sin(heading), 0, -math.cos(heading)) * step
		local to = at + ahead
		if grid and not close and not grid:isFree(to.X, to.Z) then
			-- the turn would carry it into a wall: straight on to the next point
			to = at + dir.Unit * step
			if not grid:isFree(to.X, to.Z) and grid:isFree(at.X, at.Z) then
				pace *= 0.6
				return far
			end
		end
		at = Vector3.new(to.X, at.Y, to.Z)
		return far
	end

	local function turnTo(dt: number, point: Vector3, turning: number)
		local dir = flat(point - at)
		if dir.Magnitude > 0.1 then
			heading = wrap(heading + math.clamp(wrap(yawOf(dir) - heading), -turning * dt, turning * dt))
		end
	end

	-- In the water: so deep under it, and never in the ground.
	local function settleWet(dt: number, level: number, wanted: number, quick: number)
		depth += (wanted - depth) * (1 - math.exp(-quick * dt))
		at = Vector3.new(at.X, math.max(level - depth, survey.height(at.X, at.Z) + 1.5), at.Z)
	end

	local function place()
		local m = model
		if m then
			m:PivotTo(CFrame.new(at) * CFrame.Angles(0, heading, 0))
		end
	end

	-- somewhere far from everybody, where it cannot be seen
	local function hide(facts: Facts, grid: YardWays.Ways?): Vector3
		local best, bestScore = flat(at), -math.huge
		for _ = 1, 24 do
			local p = Vector3.new(rng:NextNumber(L.X0 + 8, L.X1 - 8), 0, rng:NextNumber(L.Z0 + 8, L.Z1 - 8))
			if grid and grid:isFree(p.X, p.Z) then
				local near = math.huge
				for _, one in facts.living do
					near = math.min(near, flat(one.at - p).Magnitude)
				end
				local score = math.min(near, 130) - 0.3 * flat(p - at).Magnitude
				if score > bestScore then
					best, bestScore = p, score
				end
			end
		end
		return best
	end

	-- It has `player`. Returns whether there was anybody to take.
	local function take(player: Player, now: number): boolean
		local m, mine = model, id
		if not (m and mine) then
			return false
		end
		world.took(player)
		if not Catch.take(m, mine, player, "drowned") then
			return false
		end
		caught += 1
		local pivot = m:GetPivot()
		at, heading, pace = pivot.Position, yawOf(pivot.LookVector), 0
		setDo("Take", true)
		return true
	end

	--======================================================================
	-- In the water
	--======================================================================
	local function stepWater(dt: number, now: number, facts: Facts)
		local grid = gridFor(facts.level)
		if now < holding then
			-- it goes down with whom it has
			settleWet(dt, facts.level, 3.2, 1.6)
			return
		end
		local action: DrownedBrain.Action = brain:update(now, at, facts)
		local state = action.state
		local m = model :: Model
		m:SetAttribute("Hunts", if state == "Away" then nil else D.HeartFrom)

		if action.take then
			local whom = action.take :: string
			if string.sub(whom, 1, 5) == "dead:" then
				setDo("Take", true)
				holding = now + cfg.Edge.Taken
				world.takeDead(string.sub(whom, 6))
				return
			end
			for _, one in facts.living do
				if tostring(one.player.UserId) == whom then
					if take(one.player, now) then
						holding = now + Catch.SECONDS + 0.5
					else
						brain:back()
					end
					return
				end
			end
			brain:back()
			return
		end
		if action.knock then
			setDo("Knock", true)
			world.knock(action.knock :: string)
		elseif action.wave then
			setDo("Wave", true)
			world.wave(action.wave :: Vector3)
		end

		if state == "Away" then
			awayTo = awayTo or hide(facts, grid)
			local far = carry(dt, now, awayTo, speeds.Come, 2.6, grid, facts.level - 3)
			settleWet(dt, facts.level, D.Deep + 2, 1.4)
			if far < 6 then
				pace = 0
			end
			setDo("Swim")
			return
		end
		awayTo = nil

		local wanted = DEPTH[state] or (if state == "Roam" or state == "Off" then D.Deep else D.Shallow)
		local quick = if state == "Hunt" or state == "Rear" then 3.6 else 1.8
		if state == "Rear" or state == "Wave" then
			-- upright before the ledge, and it looks at it
			if brain.wheelAt then
				turnTo(dt, brain.wheelAt, 4)
			end
			carry(dt, now, nil, 0, 0, grid, 0)
			setDo(state)
		elseif state == "Knock" then
			carry(dt, now, nil, 0, 0, grid, 0)
		else
			if state == "Come" and action.goal then
				-- under whatever floats there, not through it
				for _, r in facts.riders do
					if flat(r.at - action.goal).Magnitude < 1 and flat(r.at - at).Magnitude < 14 then
						wanted = 5.6
					end
				end
			end
			carry(dt, now, action.goal, action.speed, if state == "Hunt" then 5 else 2.6, grid, facts.level - 1.6)
			if not (state == "Turn" and (doing == "Knock" or doing == "Wave") and pace < 6) then
				setDo(if state == "Hunt" then "Hunt" else "Swim")
			end
		end
		settleWet(dt, facts.level, wanted, quick)
	end

	--======================================================================
	-- The first showing
	--======================================================================
	local function stepShow(dt: number, now: number, facts: Facts)
		local to = showTo
		if not to then
			if now >= holding then
				mode = "water"
			end
			settleWet(dt, facts.level, 4, 1.4)
			return
		end
		local far = carry(dt, now, to, cfg.Showing.Speed, 4, gridFor(facts.level), facts.level - 1.6)
		settleWet(dt, facts.level, 1.1, 4)
		setDo("Hunt")
		if far <= D.KillReach then
			showTo = nil
			setDo("Take", true)
			holding = now + cfg.Edge.Taken
			brain:leave(now, D.First)
			local done = shown
			shown = nil
			if done then
				done()
			end
		end
	end

	--======================================================================
	-- Without its water
	--======================================================================
	-- whoever can be come to: on the ground, not on a roof or a wall
	local function onGround(facts: Facts): { Living }
		local out: { Living } = {}
		for _, one in facts.living do
			if one.feet - survey.height(one.at.X, one.at.Z) <= D.Land.Climbs then
				table.insert(out, one)
			end
		end
		return out
	end

	local function nearest(list: { Living }, point: Vector3): (Living?, number)
		local best: Living?, far = nil, math.huge
		for _, one in list do
			local d = flat(one.at - point).Magnitude
			if d < far then
				best, far = one, d
			end
		end
		return best, far
	end

	-- `at.Y` while it is on the ground: its middle over it, as if it stood (how low it runs is drawn)
	local function settleDry(dt: number, over: number)
		local y = groundY(at.X, at.Z) + over
		at = Vector3.new(at.X, at.Y + (y - at.Y) * (1 - math.exp(-9 * dt)), at.Z)
	end

	local function stepDrain(dt: number, now: number, facts: Facts)
		local grid = gridFor(math.max(facts.level, 5))
		local far = carry(dt, now, world.pool, speeds.Come, 3, grid, math.max(facts.level - 1, GROUND + 1.6))
		settleWet(dt, math.max(facts.level, L.PoolLevel), if far < 8 then 1.9 else D.Shallow, 2)
		setDo("Swim")
		if far < 2.5 then
			mode = "lie"
			lostAt = nil
			setDo("Lie")
		end
	end

	local function stepLie(dt: number, now: number, facts: Facts)
		pace = 0
		settleWet(dt, math.max(facts.level, L.PoolLevel), 1.5, 1.6)
		if Lake.stands(facts.level) then
			return
		end
		dryAt = dryAt or now
		local list = onGround(facts)
		local _, byStair = nearest(list, world.stair)
		local _, byPool = nearest(list, world.pool)
		local W = D.Land
		-- the first time: when the first of them is at the foot of the stair, or it has lain long enough; after that, whoever is there
		if #list > 0 and (byStair <= W.From or byPool <= W.Lead or now - (dryAt :: number) > W.Wait) then
			mode = "rise"
			riseAt = now
			setDo("Rise", true)
			;(model :: Model):SetAttribute("Hunts", D.HeartFrom + 30)
		end
	end

	local function stepRise(dt: number, now: number, facts: Facts)
		local share = math.clamp((now - riseAt) / D.Land.Rise, 0, 1)
		local low = math.max(L.PoolLevel - 1.5, survey.height(at.X, at.Z) + 1.5)
		local high = math.max(groundY(at.X, at.Z) + pivotAbove, L.PoolLevel + pivotAbove * 0.4)
		at = Vector3.new(at.X, low + (high - low) * share * share * (3 - 2 * share), at.Z)
		local one, far = nearest(onGround(facts), at)
		if one then
			turnTo(dt, one.at, 2.4)
		end
		if share >= 1 and (far >= D.Land.Lead or now - riseAt > D.Land.Rise + (if risen then 1 else 3)) then
			risen = true
			mode = "land"
			after, lostAt, stuckAt = nil, nil, nil
			way = nil
			setDo("Crawl")
		end
	end

	local function goHome()
		mode = "home"
		way = nil
		after, lostAt = nil, nil
		;(model :: Model):SetAttribute("Hunts", D.HeartFrom)
	end

	local function stepLand(dt: number, now: number, facts: Facts)
		local W = D.Land
		if now < holding then
			settleDry(dt, pivotAbove)
			return
		end
		local grid = survey.land
		local list = onGround(facts)
		if fed then
			-- (whoever it has had gets up again somewhere: nobody is waited for where they fell)
			local others = false
			for _, one in list do
				others = others or one.player ~= fed
			end
			fed = nil
			if not others then
				goHome()
				return
			end
		end
		-- whom it is after: the one it was after already, unless another is much nearer
		local prey: Living?, best = nil, math.huge
		for _, one in list do
			local far = flat(one.at - at).Magnitude * (if one.player == after then 0.7 else 1)
			if far < best then
				prey, best = one, far
			end
		end
		if not prey then
			-- nobody it can come to: after a while it goes back into its pool
			lostAt = lostAt or now
			if now - (lostAt :: number) > W.Lost then
				local far = carry(dt, now, world.pool, speeds.Roam, 2.4, grid, GROUND + 2)
				if far < 2.5 then
					mode = "lie"
					dryAt = now
					setDo("Lie")
					return
				end
			else
				carry(dt, now, nil, 0, 0, grid, 0)
			end
			settleDry(dt, pivotAbove)
			setDo("Crawl")
			return
		end
		local one = prey :: Living
		after, lostAt = one.player, nil
		local far = flat(one.at - at).Magnitude
		if far <= W.KillReach and math.abs(one.feet - (at.Y - pivotAbove)) < 6 and clearTo(one.at, GROUND + 3) then
			if take(one.player, now) then
				holding = now + W.After
				after, fed = nil, one.player
			end
			return
		end
		carry(dt, now, one.at, speeds.Land * (if far > W.Most then W.Hurry else 1), 5, grid, GROUND + 2.6)
		settleDry(dt, pivotAbove)
		setDo("Crawl")
		-- somebody it cannot come to (in a house, behind a wagon): it stands before them, and then it goes away
		stuckAt = if pace < 2 then stuckAt or now else nil
		if stuckAt and now - (stuckAt :: number) > W.Stuck then
			stuckAt = nil
			goHome()
		end
	end

	local function stepHome(dt: number, now: number, facts: Facts)
		local W = D.Land
		-- (with nobody near enough to see it, it is there already)
		local _, seen = nearest(facts.living, at)
		if seen > W.Unseen then
			at = Vector3.new(world.pool.X, groundY(world.pool.X, world.pool.Z) + pivotAbove, world.pool.Z)
		end
		local far = carry(dt, now, world.pool, speeds.Come, 4, survey.land, GROUND + 2)
		settleDry(dt, pivotAbove)
		setDo("Crawl")
		if far < 2.5 then
			mode = "lie"
			dryAt = now
			setDo("Lie")
		end
	end

	--======================================================================
	-- The gate is down
	--======================================================================
	local function stepBars(dt: number, now: number)
		local goal = barsAt :: Vector3
		if barsTill == 0 then
			local far = carry(dt, now, goal, D.Bars.Speed, 5, survey.land, GROUND + 2.6)
			settleDry(dt, pivotAbove)
			setDo("Crawl")
			if far < 1.6 then
				barsTill = now + D.Bars.Seconds
				setDo("Bars", true)
			end
			return
		end
		pace = 0
		turnTo(dt, goal + Vector3.new(0, 0, -10), 9)
		settleDry(dt, pivotAbove)
	end

	--======================================================================
	-- What the yards ask of it
	--======================================================================
	-- Puts it into the water at `spot`, deep. It is away until `D.First` seconds have gone, or it is shown.
	function handle.start(spot: Vector3): boolean
		if model then
			return true
		end
		local spawned = EnemyService.spawn(D.Id, Vector3.new(spot.X, GROUND, spot.Z), 1, GROUND)
		local entity = CombatService.getEntity(spawned)
		if not (entity and entity.model) then
			ctx.warn("drowned: no body (configs/Enemies." .. D.Id .. ", tools/BuildYards \"body\")")
			return false
		end
		id = spawned
		-- nothing hurts it, the tester's bow neither
		entity:grantInvulnerability(math.huge)
		entity.onSlay = function() end
		local m = entity.model :: Model
		model = m
		local box, size = m:GetBoundingBox()
		pivotAbove = m:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
		m:SetAttribute("State", "Idle")
		m:SetAttribute("Seq", 0)
		m:SetAttribute("Move", 0)
		HunterGlow.put(m, D.Glow)
		-- (a run with more Danger makes it quicker: configs/Difficulty.Danger.AtFull.Hunter)
		speeds = Scaling.paced(D.Speeds)
		local mind = table.clone(D)
		mind.Speeds = speeds
		local wetNow = function(x: number, z: number): boolean
			local grid = gridFor(Lake.level() or L.Levels[1])
			return if grid then grid:isFree(x, z) else cfg.wet(x, z)
		end
		brain = DrownedBrain.new(mind, { wet = wetNow, X0 = L.X0, X1 = L.X1, Z0 = L.Z0, Z1 = L.Z1 }, Scaling.getRunDanger() >= HARD)
		brain:leave(os.clock(), D.First)
		at = Vector3.new(spot.X, (Lake.level() or L.Levels[1]) - D.Deep, spot.Z)
		mode = "water"
		setDo("Swim")
		place()
		return true
	end

	function handle.step(dt: number, now: number, facts: Facts)
		if not (model and brain) or mode == "none" then
			return
		end
		if not (model :: Model).Parent then
			model, mode = nil, "none"
			return
		end
		if mode == "water" then
			stepWater(dt, now, facts)
		elseif mode == "show" then
			stepShow(dt, now, facts)
		elseif mode == "drain" then
			stepDrain(dt, now, facts)
		elseif mode == "lie" then
			stepLie(dt, now, facts)
		elseif mode == "rise" then
			stepRise(dt, now, facts)
		elseif mode == "land" then
			stepLand(dt, now, facts)
		elseif mode == "home" then
			stepHome(dt, now, facts)
		elseif mode == "bars" then
			stepBars(dt, now)
		end
		place()
	end

	-- The first showing: from `from` it comes to `to` through the open water, and `done` is told when it is there.
	function handle.show(from: Vector3, to: Vector3, done: () -> ())
		if not model then
			done()
			return
		end
		mode = "show"
		at = Vector3.new(from.X, at.Y, from.Z)
		heading, pace, depth = yawOf(flat(to - from)), cfg.Showing.Speed * 0.6, 3
		showTo, shown = flat(to), done
		way = nil
		;(model :: Model):SetAttribute("Hunts", D.HeartFrom)
	end

	-- The last of the water goes out: into the pool.
	function handle.drain()
		if not model or mode == "none" then
			return
		end
		holding = 0
		mode = "drain"
		way = nil
		-- (far off, under water, where nobody sees it: it is there already)
		if flat(world.pool - at).Magnitude > 140 then
			at = Vector3.new(world.pool.X, at.Y, world.pool.Z)
		end
	end

	function handle.splash(now: number, where: Vector3)
		if brain and mode == "water" then
			brain:splash(now, where)
		end
	end

	function handle.lure(now: number, where: Vector3): boolean
		return brain ~= nil and mode == "water" and brain:lure(now, at, where)
	end

	-- The gate is down and they are behind it: it strikes the bars at `where`.
	function handle.bars(where: Vector3)
		if not model or mode == "none" or mode == "bars" then
			return
		end
		mode = "bars"
		barsAt, barsTill, way = where, 0, nil
		holding = 0
		-- (it was right behind them: never does it come from the other end of the yards)
		if flat(where - at).Magnitude > 46 then
			at = Vector3.new(where.X, groundY(where.X, where.Z + 40) + pivotAbove, where.Z + 40)
			heading = 0
		end
	end

	function handle.stop()
		mode = "none"
		if id then
			EnemyService.despawn(id)
		end
		id, model, brain = nil, nil, nil
	end

	function handle.mode(): string
		return mode
	end
	function handle.state(): string
		return if mode == "water" and brain then brain.state else mode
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
	function handle.at(): Vector3
		return at
	end
	function handle.survey(): Survey
		return survey
	end
	-- development: put it there
	function handle.put(where: Vector3)
		at = Vector3.new(where.X, at.Y, where.Z)
		way = nil
		place()
	end
	return handle
end

return Drowned
