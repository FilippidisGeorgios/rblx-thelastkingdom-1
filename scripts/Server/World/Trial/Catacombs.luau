--!strict
--[[
	Trial task: `catacombs`
	Area 4 (docs/systems/Catacombs.md): an old burial hill fills the yard, a table by the cave in it gives each of the party a
	lantern, and a deep stair goes down to tunnels in the dark. This module is what happens there.

	THE SURFACE. The table by the cave: a lantern for each who asks (`LanternService`), and a note left on it.

	THE FOOT OF THE STAIR. When the first of the party reaches it the Catacombs wake: a few crawlers go to their places
	(`Crawlers.Count`, scaled by the party) and the Doctor begins his round (`Trial/Doctor`).

	THE HALL. Straight on from the stair. On the pier in its middle hangs a MAP: whoever looks at it sees it large on their own
	screen: which rooms there are and what is in them, not the way (2026-12-27).

	THE ERRAND, in any order: THREE LEVERS, in the bones, in his room, in the cells. Each is loud. The third lifts the iron
	gate, and he HUNTS (`Doctor.hunt`): faster, with sharper ears, for `HuntSeconds`. Behind the gate a short road and the
	stair up. The first of the party at the top ends the trial and lifts the yard's gate.

	Ropes hang in three dead ends: each rings a bell in another dead end, far off, for the Doctor to walk to. Five small round
	holes in the walls have a tiny room behind them, with a chest: he does not fit.

	NOISE. Everything that is loud calls `doctor.hear`: levers, bells, chests, every blow a player lands, every dead one
	going down, and a blade that is swung at nobody and rings on the wall (World/MeleeCombatService.Rang). (Steps and arrows
	he hears by himself.)

	WHAT MOVES. The lids, the levers, the bells and their ropes and the gate are only TOLD to move here (`Trial/Fixture`);
	each player's own game draws them and sounds them (Client/Controllers/FixtureController). The things themselves stand where
	`tools/BuildTombs` put them.

	Params (configs/Trials): none; all numbers are `configs/Catacombs`, the plan is `configs/CatacombsMaze`.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent.Parent
local CatacombMaze = require(Server.Domain.CatacombMaze)
local EnemyService = require(script.Parent.Parent.EnemyService)
local EnemyAIService = require(script.Parent.Parent.EnemyAIService)
local CombatService = require(script.Parent.Parent.CombatService)
local LootService = require(script.Parent.Parent.LootService)
local LanternService = require(script.Parent.Parent.LanternService)
local MeleeCombatService = require(script.Parent.Parent.MeleeCombatService)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Doctor = require(script.Parent.Doctor)
local Fixture = require(script.Parent.Fixture)
local Read = require(script.Parent.Read)
local Util = require(script.Parent.Util)

local Catacombs = {}

local rng = Random.new()

local MARKS = "Decorations.Area4.Catacombs.Marks."

-- the sheet on the pier, whole (tools/ui/paper.js): the same picture as the small one in the world
local MAP_IMAGE = "rbxassetid://112624999536291"
local MAP_ASPECT = 1280 / 960

function Catacombs.create(ctx: any, _def: any)
	local cfg = Config.get("Catacombs")
	local plan = Config.get("CatacombsMaze")
	local err = cfg.Errand
	local floorY: number = cfg.Layout.FloorY

	local maze = CatacombMaze.new(plan, cfg.Layout)
	local doctor: any = Doctor.create(ctx, maze, cfg, plan)

	local connections: { RBXScriptConnection } = {}
	local disconnects: { () -> () } = {}
	local prompts: { ProximityPrompt } = {}
	local running = false
	local awake = false -- the foot of the stair has been reached
	local finished = false

	local leversPulled: { [string]: boolean } = {}
	local leverCount = 0
	local gateOpen = false
	local crawlers: { string } = {}
	local ropeReady: { [string]: number } = {}

	local function mark(name: string): Instance?
		return Util.find(MARKS .. name)
	end

	local function guard(p: ProximityPrompt, handler: (Player) -> ())
		table.insert(prompts, p)
		table.insert(connections, p.Triggered:Connect(handler))
	end

	-- What has been used up no longer asks for a hand.
	local function spent(name: string)
		for _, p in prompts do
			if p.Parent and p.Parent.Name == name then
				p.Enabled = false
			end
		end
	end

	local function noise(at: Vector3, loudness: number, kind: string, source: string?)
		doctor.hear(at, loudness, kind, source)
	end

	-- The line at the top of the screen, from what has been done.
	local function describe()
		if not awake then
			ctx.hint(nil)
		elseif gateOpen then
			ctx.hint("The gate is open. He is coming. Get out!")
		else
			ctx.hint(("Pull the 3 levers (%d of %d)  |  A map hangs in the hall"):format(leverCount, err.Levers))
		end
	end

	--======================================================================
	-- The surface
	--======================================================================
	local function setUpTable()
		local spot = mark("LanternSpot")
		local note: { top: Vector3?, yaw: number? }? = nil
		if spot then
			-- the lantern you are given, standing on the table (its feet on the top: the spot sits 0.4 above it)
			LanternService.display(ctx.folder, CFrame.new(Util.position(spot) - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, math.rad(30), 0))
			-- and the note at the far end of the top from it, its sheet toward the middle (two prompts on E a hand apart
			-- flicker between each other: found in play, 2026-11-03)
			local tbl = mark("EntranceTable")
			local board = tbl and tbl:FindFirstChild("Top")
			if board and board:IsA("BasePart") then
				local cf, size = board.CFrame, board.Size
				local away = cf.Position - Util.position(spot)
				away = Vector3.new(away.X, 0, away.Z)
				if away.Magnitude > 0.01 then
					local reach = math.max(size.X, size.Z) / 2 - 1.3
					note = {
						top = Vector3.new(cf.Position.X, cf.Position.Y + size.Y / 2, cf.Position.Z) + away.Unit * reach,
						yaw = math.deg(math.atan2(-away.Z, away.X)) + 180 + 22,
					}
				end
			end
			local p = Util.prompt(ctx.folder, Util.position(spot) + Vector3.new(0, 1.2, 0), "LanternPrompt", "Take", "Lantern", err.LanternHold, 10)
			guard(p, function(player: Player)
				if LanternService.give(player) then
					ctx.note(("%s takes a lantern."):format(player.Name), 3)
				else
					ctx.note("You already carry a lantern.", 2.5)
				end
			end)
		else
			ctx.warn("catacombs: no LanternSpot (run tools/BuildTombs.luau)")
		end
		Read.place(ctx, MARKS .. "EntranceTable", cfg.Entrance.title, cfg.Entrance.sign, function()
			return cfg.Entrance.lines
		end, function() end, note)
	end

	--======================================================================
	-- The levers and the gate
	--======================================================================
	local function openGate()
		if gateOpen then
			return
		end
		gateOpen = true
		maze:setShut("gate", false)
		Fixture.open(mark("Gate"))
		ctx.note("Iron groans upward. He has heard it too.", 4)
		doctor.hunt(err.HuntSeconds)
		describe()
	end

	local function pull(player: Player, id: string)
		if leversPulled[id] or not awake then
			return
		end
		leversPulled[id] = true
		leverCount += 1
		local lever = mark(id)
		local at = if lever then Util.position(lever) else Vector3.zero
		Fixture.turn(lever)
		spent("Lever_" .. id)
		noise(at, cfg.Noise.Lever, "lever", tostring(player.UserId))
		if leverCount < err.Levers then
			ctx.note(("Lever %d of %d."):format(leverCount, err.Levers), 3)
		end
		if leverCount >= err.Levers then
			openGate()
		end
		describe()
	end

	--======================================================================
	-- The map in the hall
	--======================================================================
	local function hangMap()
		local sheet = mark("map")
		if not sheet then
			ctx.warn("catacombs: no map (run tools/BuildTombs.luau)")
			return
		end
		local at = sheet:IsA("BasePart") and sheet.CFrame or CFrame.new(Util.position(sheet))
		local p = Util.prompt(ctx.folder, at.Position + at.LookVector * 0.7, "MapPrompt", "Look", "Map", 0, 11)
		guard(p, function(player: Player)
			Net.getEvent("DocumentEvent"):FireClient(player, { kind = "picture", image = MAP_IMAGE, aspect = MAP_ASPECT })
		end)
	end

	--======================================================================
	-- Ropes, chests
	--======================================================================
	local function makeRope(id: string, targetId: string)
		local rope = mark(id)
		if not rope then
			return
		end
		local target = mark(targetId)
		local p = Util.prompt(ctx.folder, Util.position(rope) + Vector3.new(0, 1.4, 0), "Rope_" .. id, "Pull", "Rope", err.BellHold, 8)
		p.Enabled = false
		guard(p, function(player: Player)
			local now = os.clock()
			if (ropeReady[id] or 0) > now then
				ctx.note("The rope is still swinging.", 2)
				return
			end
			ropeReady[id] = now + err.BellCooldown
			local at = if target then Util.position(target) else Util.position(rope)
			noise(at, cfg.Noise.Bell, "bell", nil)
			-- the hand at the rope is a noise of its own, a quiet one
			noise(Util.position(rope), cfg.Noise.Chest, "rope", tostring(player.UserId))
			ctx.note("Far off, a bell. He goes to it.", 4)
			Fixture.strike(rope:FindFirstChild("Pull"))
			Fixture.strike(target and target:FindFirstChild("Toll"))
		end)
	end

	local function makePocket(index: number)
		local chest = mark("pocket" .. index)
		if not chest then
			return
		end
		local done = false
		local p = Util.prompt(ctx.folder, Util.position(chest) + Vector3.new(0, 1.4, 0), "Pocket" .. index, "Open", "Old chest", 1.0, 8)
		guard(p, function(player: Player)
			if done then
				return
			end
			done = true
			p.Enabled = false
			Fixture.turn(chest)
			noise(Util.position(chest), cfg.Noise.Chest, "chest", tostring(player.UserId))
			LootService.grant(player, "catacomb_pocket", Util.position(chest) + Vector3.new(0, 2, 0))
			ctx.note("A little left, for whoever hid here.", 2.5)
		end)
	end

	--======================================================================
	-- The foot of the stair: everything wakes
	--======================================================================
	local function spawnCrawlers()
		local s = Scaling.combine(Scaling.forPlayers(#Players:GetPlayers()), Scaling.forArea(ctx.area))
		local want = math.max(1, math.round(cfg.Crawlers.Count * s.enemyCountMult))
		local nests: { Instance } = {}
		for _, f in plan.Features do
			if f.kind == "nest" then
				local m = mark(f.id)
				if m then
					table.insert(nests, m)
				end
			end
		end
		for i = #nests, 2, -1 do
			local j = rng:NextInteger(1, i)
			nests[i], nests[j] = nests[j], nests[i]
		end
		for i = 1, math.min(want, #nests) do
			local at = Util.position(nests[i])
			local id = EnemyService.spawn("undead_crawler", Vector3.new(at.X, floorY, at.Z), s.enemyHealthMult, floorY)
			table.insert(crawlers, id)
			EnemyAIService.tune(id, { detection = cfg.Crawlers.Detection, leash = 70, spawnPosition = Vector3.new(at.X, floorY, at.Z) })
		end
	end

	local function wake()
		if awake then
			return
		end
		awake = true
		ctx.note("He is blind. He hears.", 4)
		spawnCrawlers()
		local start = mark("DoctorStart")
		local cell: CatacombMaze.Cell? = nil
		if start then
			local p = Util.position(start)
			cell = maze:cellAt(p.X, p.Z)
		end
		if not cell then
			local hall = maze:hall(cfg.Doctor.SpawnHall)
			cell = if hall then { c = hall.c0, r = hall.r1 } else { c = 5, r = 6 }
		end
		doctor.start(cell)
		for _, p in prompts do
			if p.Parent and string.find(p.Parent.Name, "^Rope_") then
				p.Enabled = true
			end
		end
		describe()
	end

	--======================================================================
	-- Run
	--======================================================================
	-- Everything as it was built: a second run in the same server.
	local function setRoom()
		local all = Util.find("Decorations.Area4.Catacombs.Marks")
		if not all then
			return
		end
		for _, m in all:GetChildren() do
			local kind = m:GetAttribute("Fixture")
			if kind == "lid" or kind == "lever" then
				Fixture.rest(m)
			end
		end
		local gate = mark("Gate")
		if gate and gate:IsA("Model") then
			Fixture.ready(gate, "gate", gate:GetPivot(), 8.6)
			Fixture.shut(gate)
		end
	end

	local function watchBody()
		local safe = mark("SafeRoom")
		local top = mark("ExitTop")
		local safeAt = if safe then Util.position(safe) else nil
		local topAt = if top then Util.position(top) else nil
		task.spawn(function()
			while running and not finished do
				task.wait(0.5)
				for _, player in Players:GetPlayers() do
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						if not awake and safeAt and (root.Position - safeAt).Magnitude < 14 then
							wake()
						end
						if gateOpen and topAt and (root.Position - topAt).Magnitude < 7 then
							finished = true
							ctx.note(("%s is out."):format(player.Name), 4)
							ctx.done()
							return
						end
					end
				end
			end
		end)
	end

	local function listenToBlows()
		-- every blow a player lands, and every dead one going down, is a noise (and the second a sound)
		local d1 = CombatService.DamageDealt:connect(function(result: any)
			if not awake or not result or result.amount <= 0 then
				return
			end
			local source = if result.sourceId then CombatService.getEntity(result.sourceId) else nil
			local target = CombatService.getEntity(result.targetId)
			if source and source.faction == "Players" and target and target.model then
				local at = (target.model :: Model):GetPivot().Position
				if math.abs(at.Y - floorY) < 14 then
					noise(at, cfg.Noise.Hit, "hit", nil)
				end
			end
		end)
		table.insert(disconnects, d1)
		local d2 = CombatService.EntityDied:connect(function(entity: any)
			if not awake or not entity.model then
				return
			end
			local at = (entity.model :: Model):GetPivot().Position
			if math.abs(at.Y - floorY) < 14 and entity.faction == "Enemies" then
				noise(at, cfg.Noise.Kill, "kill", nil)
			end
		end)
		table.insert(disconnects, d2)
		-- steel on stone carries further than any of them: whoever strikes about in the dark calls him
		local d3 = MeleeCombatService.Rang:connect(function(_: Player, hit: any)
			local loud = if hit.kind == "stone" or hit.kind == "iron" then cfg.Noise.Blade elseif hit.kind == "wood" then cfg.Noise.Knock else nil
			if awake and loud and math.abs(hit.at.Y - floorY) < 14 then
				noise(hit.at, loud, "blade", nil)
			end
		end)
		table.insert(disconnects, d3)
	end

	return {
		start = function()
			local root = Util.find("Decorations.Area4.Catacombs")
			if not root then
				-- not built yet: never leave the party shut in the yard
				ctx.warn("catacombs: not built (run tools/BuildTombs.luau); the gate opens without it")
				ctx.done()
				return
			end
			running = true

			setRoom()
			setUpTable()

			hangMap()

			-- levers
			local n = 0
			for _, f in plan.Features do
				if f.kind == "lever" then
					n += 1
					local lever = mark(f.id)
					if lever then
						local p = Util.prompt(ctx.folder, Util.position(lever) + Vector3.new(0, 1.6, 0), "Lever_" .. f.id, "Pull", "Lever", err.LeverHold, 8)
						local id = f.id
						guard(p, function(player: Player)
							pull(player, id)
						end)
					else
						ctx.warn("catacombs: no lever mark " .. f.id)
					end
				end
			end

			-- the bells: rope i rings the bell at the next-but-one
			local bells = {}
			for _, f in plan.Features do
				if f.kind == "bell" then
					table.insert(bells, f.id)
				end
			end
			for i = 1, #bells do
				makeRope(bells[i], bells[(i + 1) % #bells + 1])
			end

			for i = 1, 5 do
				makePocket(i)
			end

			listenToBlows()
			watchBody()
		end,

		stop = function()
			running = false
			for _, c in connections do
				c:Disconnect()
			end
			connections = {}
			for _, d in disconnects do
				d()
			end
			disconnects = {}
			for _, p in prompts do
				p.Enabled = false
			end
			doctor.stop()
			for _, id in crawlers do
				pcall(EnemyService.despawn, id)
			end
			crawlers = {}
		end,

		progress = function(): (number, number)
			return if finished then 1 else 0, 1
		end,

		--[[
			DEVELOPMENT (a ProximityPrompt cannot be pressed from a script): `TrialService.devHandle(4, "catacombs").dev`.
			  wake()              as if the first body reached the foot of the stair
			  state()             what has been done, one line
			  pull(player, id)    a lever
			  doctor(), maze()    the Doctor's handle, the plan
		]]
		dev = {
			wake = wake,
			pull = pull,
			doctor = function(): any
				return doctor
			end,
			maze = function(): any
				return maze
			end,
			state = function(): string
				return ("awake=%s levers=%d gate=%s crawlers=%d caught=%d"):format(tostring(awake), leverCount, tostring(gateOpen), #crawlers, doctor.caught())
			end,
		},
	}
end

return Catacombs
