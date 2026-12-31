--!strict
--[[
	Trial task: `rows` (2026-12-31)
	Area 7, the Weeping Rows (docs/plans/designs/weeping-rows.md): the whole errand of the street as one task. The street is made by
	`tools/BuildRows.luau` (Decorations.Area7.Rows) from the same lists that are read here: `configs/Rows`.

	THE RULE: "Do not wake them. No light. Crouch." Seven women sit in the street and weep (Trial/Mourner, Domain/MournerBrain). A light, quick
	feet, a blow, a door that slams: she is still, and then she runs to whoever it was, for he must be her husband come home.

	A CANDLE IN HER OWN WINDOW brings her home, at any time: she goes in, shuts the door, and sits down by it.

	THE GATE hangs on a rope over the roofs, and three bells hang on it too, each over one of the women. Whoever pulls the rope at the winch
	rings what is not tied; and the gate itself screams, and wakes all who still sit outside.

	WHAT THE SCREENS READ: a window says `Lit`, the winch `Pulled` (when), the Rows themselves `KeepOut` (the far window has gone out).

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local World = script.Parent.Parent
local AreaService = require(World.AreaService)
local CombatService = require(World.CombatService)
local DeathService = require(World.DeathService)
local EnemyAIService = require(World.EnemyAIService)
local EnemyService = require(World.EnemyService)
local LanternService = require(World.LanternService)
local MeleeCombatService = require(World.MeleeCombatService)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)
local Fixture = require(script.Parent.Fixture)
local Mourner = require(script.Parent.Mourner)
local OldWoman = require(script.Parent.OldWoman)
local Read = require(script.Parent.Read)
local Util = require(script.Parent.Util)

local Rows = {}

local PLACE = "Decorations.Area7.Rows"
local TICK = 0.1
local TRAVEL = 26 -- studs a gate can rise (AreaService)
local GOES = 60 -- quicker than this nobody goes: he was put somewhere else
local BACK = 2.6 -- a door of hers that somebody has opened from within falls shut again

type Door = { id: string, def: any, at: Vector3, model: Instance?, open: boolean, locked: boolean, wants: boolean, again: number?, prompt: ProximityPrompt? }
type Bell = { id: string, at: Vector3, model: Instance?, tied: boolean, prompt: ProximityPrompt? }
type Goes = { at: Vector3, speed: number, stood: number }

local function apart(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function shows(folder: Instance?, on: boolean)
	for _, p in (if folder then folder:GetDescendants() else {}) :: { Instance } do
		if p:IsA("BasePart") then
			p.Transparency = if on then 0 else 1
		end
	end
end

function Rows.create(ctx: any, _def: any)
	local H: any = Config.get("Rows")
	local L, S, P, N = H.Lines, H.Sounds, H.Prompts, H.Notes

	local running = false -- the errand goes on
	local awake = false -- the loop goes on: they still stand at the open gate
	local over = false
	local pulled: number? = nil
	local screamed = false
	local knows = false -- somebody has read what hangs on the rope
	local tied = 0
	local lineNow = ""
	local place: Instance? = nil
	local links: { any } = {}
	local prompts: { ProximityPrompt } = {}
	local doors: { [string]: Door } = {}
	local bells: { Bell } = {}
	local windows: { [string]: { model: Instance, prompt: ProximityPrompt, lit: boolean } } = {}
	local dead: { string } = {}
	local goes: { [Player]: Goes } = {}
	local told: { [Player]: { [string]: boolean } } = {}
	local empty = 0
	local inSquare = false
	local women = Mourner.create(ctx, H)
	local brain = women.brain
	local maud: any = nil

	local function find(path: string): Instance?
		return Util.find(PLACE .. "." .. path)
	end

	--======================================================================
	-- Words
	--======================================================================
	local function line()
		if not running then
			return
		end
		local text
		if pulled then
			text = if brain:awake() > 0 then L.Run else L.Done
		elseif tied >= #H.Bells then
			text = L.Rope
		elseif knows then
			text = L.Bells:format(tied)
		else
			text = L.Rule
		end
		if text ~= lineNow then
			lineNow = text
			ctx.hint(text)
		end
	end

	-- A short word to one player alone, once.
	local function tell(player: Player, text: string, seconds: number?)
		local mine = told[player] or {}
		told[player] = mine
		if mine[text] then
			return
		end
		mine[text] = true
		local hint = Net.getEvent("ObjectiveHint")
		hint:FireClient(player, { source = "rows", text = text })
		task.delay(seconds or 4, function()
			if player.Parent then
				hint:FireClient(player, { source = "rows", text = nil })
			end
		end)
	end

	local function offer(at: Vector3, name: string, words: { string }, hold: number, reach: number, own: Instance?): ProximityPrompt
		local prompt = Util.prompt(ctx.folder, at, name, words[1], words[2], hold, reach)
		if own then
			local thing = Instance.new("ObjectValue")
			thing.Name = "Thing"
			thing.Value = own
			thing.Parent = prompt
		end
		table.insert(prompts, prompt)
		return prompt
	end

	local function on(prompt: ProximityPrompt, act: (Player) -> ())
		table.insert(links, prompt.Triggered:Connect(function(player: Player)
			if running or awake then
				act(player)
			end
		end))
	end

	--======================================================================
	-- Doors
	--======================================================================
	local function within(at: Vector3, house: string, more: number): boolean
		local r = H.room(house)
		return r ~= nil and at.X > r.X0 - more and at.X < r.X1 + more and at.Z > r.Z0 - more and at.Z < r.Z1 + more
	end

	local function bodyAt(player: Player): Vector3?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root.Position else nil
	end

	local function setDoor(d: Door, open: boolean)
		d.wants = open
		if d.open == open then
			return
		end
		d.open = open
		if open then
			Fixture.open(d.model, 1.6)
		else
			Fixture.close(d.model, 1.8)
		end
		local prompt = d.prompt
		if prompt then
			prompt.ActionText = (if open then P.Shut else P.Open)[1]
		end
	end

	-- (nobody is shut into a wall: it falls to when the doorway is free)
	local function free(d: Door): boolean
		for _, player in Players:GetPlayers() do
			local at = bodyAt(player)
			if at and apart(at, d.at) < 2.4 then
				return false
			end
		end
		return true
	end

	local function useDoor(player: Player, d: Door)
		local at = bodyAt(player)
		if not at then
			return
		end
		if d.locked then
			-- she has shut it behind her: whoever is still in there can go out
			if within(at, d.def.house, 0.4) and not d.open then
				setDoor(d, true)
				d.again = os.clock() + BACK
			end
			return
		end
		setDoor(d, not d.open)
		local g = goes[player]
		brain:noise(os.clock(), d.at, if g and g.speed > H.Wake.Run.Over then "Slam" else "Shut", player)
	end

	local function tendDoors(now: number)
		for _, d in doors do
			if d.again and now >= d.again then
				d.again = nil
				d.wants = false
			end
			if d.open and not d.wants and free(d) then
				setDoor(d, false)
			end
		end
	end

	--======================================================================
	-- Windows
	--======================================================================
	local function shine(house: string, lit: boolean)
		local w = windows[house]
		if not w or w.lit == lit then
			return
		end
		w.lit = lit
		w.model:SetAttribute("Lit", lit)
		for _, d in w.model:GetDescendants() do
			if d:IsA("Light") then
				d:SetAttribute("LodWant", lit)
				d.Enabled = lit
			elseif d.Name == "Flame" and d:IsA("BasePart") then
				d.Transparency = if lit then 0 else 1
				d:SetAttribute("Lit", lit)
			end
		end
	end

	local function flameOf(house: string): Vector3
		local w = windows[house]
		local flame = w and w.model:FindFirstChild("Flame", true)
		return if flame and flame:IsA("BasePart") then flame.Position else Vector3.zero
	end

	-- Somebody lights the candle in the window of `house`.
	local function light(house: string, player: Player?)
		local w = windows[house]
		if not w or w.lit then
			return
		end
		if player then
			local at = bodyAt(player)
			if not at or not within(at, house, 0.6) then
				return
			end
			if not LanternService.has(player) then
				tell(player, N.NoLight)
				return
			end
		end
		w.prompt.Enabled = false
		shine(house, true)
		Cue.play(flameOf(house), S.Light)
		if not brain:light(house) then
			-- the window of the boy's family: nobody comes home to it, and all of them look
			brain:stare(os.clock(), flameOf(house))
		end
	end

	--======================================================================
	-- The bells, the winch, the gate
	--======================================================================
	local function tie(b: Bell)
		if b.tied or pulled then
			return
		end
		b.tied = true
		tied += 1
		knows = true
		if b.model then
			b.model:SetAttribute("Tied", true)
			shows(b.model:FindFirstChild("Rag"), true)
		end
		if b.prompt then
			b.prompt.Enabled = false
		end
		Cue.play(b.at, S.Rag)
		ctx.progress(tied, #H.Bells)
		line()
	end

	local function pull(now: number)
		if pulled then
			return
		end
		pulled = now
		for _, b in bells do
			if b.prompt then
				b.prompt.Enabled = false
			end
		end
		local winch = find("Works.Winch")
		if winch then
			winch:SetAttribute("Pulled", Workspace:GetServerTimeNow())
		end
		local rang = false
		for _, b in bells do
			if not b.tied then
				rang = true
				Fixture.strike(b.model and b.model:FindFirstChild("Toll"))
				Cue.play(b.at, S.Bell)
			end
		end
		if rang then
			brain:wakeAll(now)
		end
		line()
	end

	local function lift(now: number)
		local t = now - (pulled :: number)
		if not screamed and t >= H.Gate.Scream then
			screamed = true
			Cue.play(Vector3.new(142, 20, H.Gate.Z), S.Scream)
			brain:wakeAll(now)
		end
		local studs, list = 0, H.Gate.Lift
		for i = 2, #list do
			local a, b = list[i - 1], list[i]
			if t >= a[1] then
				studs = a[2] + (b[2] - a[2]) * math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
			end
		end
		AreaService.setOpenFraction(ctx.area, studs / TRAVEL)
		if t >= list[#list][1] then
			over = true
			ctx.done()
		end
	end

	--======================================================================
	-- Who is here
	--======================================================================
	local function people(now: number, dt: number): { any }
		local list = {}
		for _, player in Players:GetPlayers() do
			local at = bodyAt(player)
			if not at then
				goes[player] = nil
				continue
			end
			local g: Goes = goes[player] or { at = at, speed = 0, stood = 0 }
			goes[player] = g
			local speed = apart(at, g.at) / math.max(dt, 0.02)
			g.speed = if speed > GOES then 0 else g.speed + (speed - g.speed) * 0.6
			g.stood = if speed < 1 then g.stood + dt else 0
			g.at = at
			if H.contains(at) and DeathService.isAlive(player) then
				local open = LanternService.isOpen(player)
				if open and not over then
					tell(player, N.Cover:format(Config.get("Catacombs").Lantern.Cover.Key), 6)
				end
				table.insert(list, { id = player, at = at, speed = g.speed, light = open, free = Catch.free(player), stood = g.stood })
			end
		end
		return list
	end

	-- the first of them in the street: the one light of the whole road goes out, high in the keep
	local function watch(now: number, list: { any })
		for _, p in list do
			if place and place:GetAttribute("KeepOut") == nil and p.at.Z < H.Keep.Out then
				place:SetAttribute("KeepOut", Workspace:GetServerTimeNow())
			end
			if not brain.shown then
				local anne = brain.byId[H.First.house]
				local r = H.room(H.Show.Room)
				if anne and apart(p.at, anne.at) < H.Show.Near and p.at.X > r.X0 and p.at.X < r.X1 and p.at.Z > r.Z0 and p.at.Z < r.Z1 then
					brain:show(now)
				end
			end
			local q = H.room("square")
			if not inSquare and p.at.X > q.X0 and p.at.X < q.X1 and p.at.Z > q.Z0 and p.at.Z < q.Z1 then
				inSquare = true
				DeathService.setRespawnPoint(CFrame.lookAt(Vector3.new(-43, 5, -1608), Vector3.new(0, 5, -1608)))
			end
		end
	end

	-- how many of them sit by their own light
	local function atTable(): number
		local n = 0
		for _, w in brain.women do
			n += if w.doing == "inside" then 1 else 0
		end
		return n
	end

	local function happened(e: any)
		local house = e.who and brain.byId[e.who] and brain.byId[e.who].def.house
		if e.kind == "open" or e.kind == "shut" then
			local d = e.door and doors[e.door]
			if d then
				if e.kind == "open" then
					setDoor(d, true)
				else
					d.wants = false
				end
			end
		elseif e.kind == "in" then
			for _, d in doors do
				if d.def.house == house then
					d.locked, d.wants = true, false
				end
			end
			local home = atTable()
			ctx.shared.rowsHome, ctx.shared.rowsLast = home, H.chair(house)
			if running then
				ctx.note(if home >= #H.Women then N.All else N.Lit, 3)
			end
		elseif e.kind == "shutter" then
			local shutter = windows[house] and windows[house].model:FindFirstChild("Shutter")
			Fixture.open(shutter, 2.4)
			Cue.play(flameOf(house), S.Shutter)
			shine(house, true)
		elseif e.kind == "blown" then
			shine(house, false)
			Cue.play(flameOf(house), S.Blown)
		end
	end

	--======================================================================
	-- The loop
	--======================================================================
	local function step(now: number, dt: number)
		local list = people(now, dt)
		if running then
			watch(now, list)
		end
		local shut = {}
		for id, d in doors do
			shut[id] = not d.open
		end
		for _, e in women.step(now, dt, { people = list, shut = shut }) do
			happened(e)
		end
		if maud then
			local touched = maud.step(now, dt, list)
			local her = touched and brain.byId[touched]
			if her then
				her.dull, her.attention = now + 60, 0
			end
		end
		tendDoors(now)
		if pulled and not over then
			lift(now)
		end
		line()
		empty = if #list > 0 or not over then 0 else empty + dt
		if empty > 8 then
			awake = false
		end
	end

	local function close()
		awake = false
		for _, link in links do
			if type(link) == "function" then
				link()
			else
				link:Disconnect()
			end
		end
		table.clear(links)
		women.stop()
		if maud then
			maud.stop()
		end
		for _, id in dead do
			pcall(EnemyService.despawn, id)
		end
		table.clear(dead)
	end

	local function loop()
		local last = os.clock()
		while awake do
			task.wait(TICK)
			local now = os.clock()
			local ok, err = pcall(step, now, math.min(now - last, 0.3))
			last = now
			if not ok then
				ctx.warn("rows: " .. tostring(err))
			end
		end
		close()
	end

	--======================================================================
	-- Everything as it was built (a second run finds it so)
	--======================================================================
	local function setUp(at: Instance)
		place = at
		at:SetAttribute("KeepOut", nil)
		AreaService.setOpenFraction(ctx.area, 0)
		for _, def in H.Doors do
			local m = find("Doors." .. def.id)
			local hinge, turns = m and m:GetAttribute("HingeAt"), m and m:GetAttribute("Opens")
			local d: Door = { id = def.id, def = def, at = Vector3.new(def.x, H.Floor + 3, def.z), model = nil, open = false, locked = false, wants = false, again = nil, prompt = nil }
			if m and m:IsA("Model") and typeof(hinge) == "Vector3" and typeof(turns) == "number" then
				Fixture.shut(m)
				Fixture.ready(m, "door", CFrame.new(hinge), turns, "DoorWood")
				d.model = m
			else
				ctx.warn("rows: no leaf for the door " .. def.id)
			end
			local prompt = offer(d.at, "Door_" .. def.id, P.Open, H.DoorHold, 7, m)
			d.prompt = prompt
			doors[def.id] = d
			on(prompt, function(player: Player)
				useDoor(player, d)
			end)
			-- the front doors stand open: they went out and did not come back
			if string.sub(def.id, -6) == "_front" then
				setDoor(d, true)
			end
		end
		for _, def in H.Windows do
			local m = find("Windows." .. def.house)
			local flame = m and m:FindFirstChild("Flame", true)
			if m and flame and flame:IsA("BasePart") then
				local house = def.house
				local prompt = offer(flame.Position - H.out(def.out) * 0.5, "Candle_" .. house, P.Candle, H.Candle.Hold, H.Candle.Reach, m)
				windows[house] = { model = m, prompt = prompt, lit = true }
				shine(house, false)
				on(prompt, function(player: Player)
					light(house, player)
				end)
				local shutter = m:FindFirstChild("Shutter")
				local hinge, turns = shutter and shutter:GetAttribute("HingeAt"), shutter and shutter:GetAttribute("Opens")
				if shutter and shutter:IsA("Model") and typeof(hinge) == "Vector3" and typeof(turns) == "number" then
					Fixture.shut(shutter)
					Fixture.ready(shutter, "door", CFrame.new(hinge), turns)
				end
			else
				ctx.warn("rows: no window in the house " .. def.house)
			end
		end
		for _, def in H.Bells do
			local m = find("Works.Bells." .. def.id)
			local mouth = m and m:GetAttribute("Mouth")
			local b: Bell = { id = def.id, at = if typeof(mouth) == "Vector3" then mouth else Vector3.new(def.x, H.Ground + H.Bell.High, def.z), model = m, tied = false, prompt = nil }
			if m then
				m:SetAttribute("Tied", false)
				shows(m:FindFirstChild("Rag"), false)
			else
				ctx.warn("rows: no bell " .. def.id)
			end
			local prompt = offer(b.at, "Bell_" .. def.id, P.Bell, H.Bell.Hold, H.Bell.Reach, m)
			b.prompt = prompt
			table.insert(bells, b)
			on(prompt, function()
				tie(b)
			end)
		end
		local winch = find("Works.Winch")
		if winch then
			winch:SetAttribute("Pulled", nil)
		end
		local rope = offer(H.Winch.At, "Winch", P.Rope, H.Winch.Hold, H.Winch.Reach, winch)
		on(rope, function()
			rope.Enabled = false
			pull(os.clock())
		end)
		for _, page in H.Letters do
			local nailed = page.id == "gate"
			local sheet = find("Marks." .. page.path)
			if nailed and sheet and sheet:IsA("BasePart") then
				-- (this one hangs on the pole: it is not laid down, it is seen)
				sheet.Transparency, sheet.Color = 0, Color3.fromRGB(214, 200, 168)
			end
			Read.place(ctx, PLACE .. ".Marks." .. page.path, page.title, page.sign, function()
				return page.lines
			end, function()
				if nailed then
					knows = true
					line()
				end
			end, if nailed then { cut = true } else nil)
		end
		local toy = offer(H.Toy.At, "Rattle", P.Toy, H.Toy.Hold, H.Toy.Reach)
		on(toy, function(player: Player)
			tell(player, N.Papa, 4)
			Cue.play(H.Toy.At, S.Toy)
			brain:hush(os.clock(), 4)
		end)
	end

	local function wakeBy()
		DeathService.setRespawnPoint(CFrame.lookAt(H.Start.At, H.Start.Look))
	end

	local function raiseDead()
		local n = #Players:GetPlayers()
		local mult = Scaling.combine(Scaling.forPlayers(n), Scaling.forArea(ctx.area)).enemyHealthMult
		for i = 1, math.min(#H.Dead.List, Scaling.many({ count = H.Dead.Few, full = H.Dead.Many }, n)) do
			local spot = H.Dead.List[i]
			local at = Vector3.new(spot.X, H.Ground, spot.Z)
			local ok, id = pcall(EnemyService.spawn, H.Dead.Id, at, mult, at.Y)
			if ok then
				table.insert(dead, id)
				pcall(EnemyAIService.tune, id, { detection = H.Dead.Sees, leash = H.Dead.Leash, spawnPosition = at })
			end
		end
	end

	-- what a street hears: a blow that lands, one of the dead going down, steel on stone
	local function listen()
		local function heard(at: Vector3?, player: Player?)
			if at and H.contains(at) then
				brain:noise(os.clock(), at, "Blow", player)
			end
		end
		table.insert(links, CombatService.DamageDealt:connect(function(result: any)
			local from = result and result.amount > 0 and result.sourceId and CombatService.getEntity(result.sourceId)
			if from and from.faction == "Players" and from.model then
				heard(from.model:GetPivot().Position, Players:GetPlayerFromCharacter(from.model))
			end
		end))
		table.insert(links, CombatService.EntityDied:connect(function(entity: any)
			if entity.model and entity.faction == "Enemies" then
				heard(entity.model:GetPivot().Position, nil)
			end
		end))
		table.insert(links, MeleeCombatService.Rang:connect(function(player: Player, hit: any)
			heard(hit.at, player)
		end))
	end

	return {
		start = function()
			if running then
				return
			end
			local at = Util.find(PLACE)
			if not at then
				ctx.warn("rows: not built (run tools/BuildRows.luau); the gate opens without it")
				ctx.done()
				return
			end
			running, awake = true, true
			setUp(at)
			if not women.start() then
				ctx.done()
				return
			end
			maud = OldWoman.create({ folder = ctx.folder, warn = ctx.warn, find = find }, H)
			raiseDead()
			listen()
			for _, player in Players:GetPlayers() do
				-- (without a lantern nobody can light a candle: whoever has none is given one)
				LanternService.give(player)
			end
			wakeBy()
			DeathService.onRunBegin(function()
				if running then
					wakeBy()
				else
					awake = false
				end
			end)
			ctx.progress(0, #H.Bells)
			line()
			task.spawn(loop)
		end,

		-- The gate is up, or somebody has ended it. They stand in it and hold out their arms as long as anybody is there to see.
		stop = function()
			if not running then
				return
			end
			running, over = false, true
			for _, prompt in prompts do
				if not string.find((prompt.Parent :: Instance).Name, "^Door_") then
					prompt.Enabled = false
				end
			end
		end,

		progress = function(): (number, number)
			return tied, #H.Bells
		end,

		--[[ DEVELOPMENT (a ProximityPrompt cannot be pressed from a script): `TrialService.devHandle(7, "rows").dev`. ]]
		dev = {
			state = function(): string
				local t = {}
				for _, w in brain.women do
					table.insert(t, ("%s %s"):format(w.id, w.doing))
				end
				return ("tied %d, pulled %s, home %d, caught %d, she: %s | %s"):format(tied, tostring(pulled ~= nil), atTable(), women.caught(), maud and maud.phase() or "-", table.concat(t, ", "))
			end,
			light = light,
			tie = function(id: string)
				for _, b in bells do
					if b.id == id or id == "all" then
						tie(b)
					end
				end
			end,
			pull = function()
				pull(os.clock())
			end,
			show = function()
				brain:show(os.clock())
			end,
			wake = function(): number
				return brain:wakeAll(os.clock())
			end,
			women = function(): any
				return women
			end,
			maud = function(): any
				return maud
			end,
			door = function(id: string): any
				return doors[id]
			end,
		},
	}
end

return Rows
