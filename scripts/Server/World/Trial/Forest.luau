--!strict
--[[
	Trial task: `forest`
	Area 6, the King's Wood (docs/systems/Forest.md): the whole errand of the wood as one task. The stone, the trees and the
	marks are made by `tools/BuildForest.luau` and `tools/ForestDress.luau` (Decorations.Area6.Forest.Marks.*); the numbers are
	`configs/Forest`.

	THE FIRES. Three watch-fires open the gate. A gamekeeper's candle burns at the foot of each, so that it is found between
	the trees. One hold lights it, with your back to the wood. It CATCHES for `CatchSeconds`, growing; then it BURNS for the
	rest of the run, and in its light the Huntsman does not come. Each one that burns wakes a few dead in the leaves near it,
	and makes him quicker. When the last burns, far off the gate groans up: the task is done.

	THE HUNTSMAN (`Trial/Huntsman`) moves only when nobody is looking at him. He is not stopped when the task is done: he keeps
	the wood until nobody is in it any more, and the way to the gate is still dark.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local EnemyService = require(script.Parent.Parent.EnemyService)
local EnemyAIService = require(script.Parent.Parent.EnemyAIService)
local Config = require(ReplicatedStorage.Shared.Config)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Util = require(script.Parent.Util)
local Read = require(script.Parent.Read)
local Cue = require(script.Parent.Cue)
local Huntsman = require(script.Parent.Huntsman)

local Forest = {}

local MARKS = "Decorations.Area6.Forest.Marks."
-- the dead that wake in the leaves (a shambler wears a guard's or a cook's body, picked at spawn)
local RISERS = { "undead_shambler", "undead_shambler", "undead_shambler", "undead_runner" }

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- three stubs of candle on the foot of a watch-fire, one of them burning
local function candle(parent: Instance, at: Vector3, spec: any): Model
	local m = Instance.new("Model")
	m.Name = "Candle"
	m.Parent = parent
	local wax = Color3.fromRGB(206, 190, 150)
	for i, s in { { 0, 0, 0.7 }, { 0.34, 0.1, 0.42 }, { -0.12, 0.32, 0.3 } } do
		part(m, "Wax" .. i, Vector3.new(s[3], 0.24, 0.24), CFrame.new(at + Vector3.new(s[1], s[3] / 2, s[2])) * CFrame.Angles(0, 0, math.rad(90)), wax, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
	local flame = part(m, "Flame", Vector3.new(0.13, 0.2, 0.13), CFrame.new(at + Vector3.new(0, 0.84, 0)), Color3.fromRGB(255, 206, 130), Enum.Material.Neon, Enum.PartType.Ball)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 176, 96)
	light.Range = spec.Range
	light.Brightness = spec.Brightness
	light.Shadows = false
	light.Parent = flame
	return m
end

function Forest.create(ctx: any, def: any)
	local cfg = Config.get("Forest")
	local F = cfg.Fire
	local rng = Random.new()
	local connections: { RBXScriptConnection } = {}
	local running = false
	local finished = false
	local litCount = 0
	local glowing: { Vector3 } = {} -- the fires that burn (and are safe)
	local fires: { [string]: any } = {}
	local risers: { string } = {}

	local hunter = Huntsman.create(ctx, cfg, function()
		return glowing
	end)

	local function mark(name: string): Instance?
		return Util.find(MARKS .. name)
	end

	local function scaling(): any
		return Scaling.combine(Scaling.forPlayers(#Players:GetPlayers()), Scaling.forArea(ctx.area))
	end

	-- dead in the leaves near `at`: at the Rise marks nearest it
	local function rise(at: Vector3)
		local marksFolder = Util.find("Decorations.Area6.Forest.Marks")
		if not marksFolder then
			return
		end
		local spots: { Vector3 } = {}
		for _, m in marksFolder:GetChildren() do
			if string.match(m.Name, "^Rise%d+$") and m:IsA("BasePart") then
				table.insert(spots, m.Position)
			end
		end
		table.sort(spots, function(a, b)
			return (a - at).Magnitude < (b - at).Magnitude
		end)
		local s = scaling()
		local group = cfg.Rise[math.min(litCount, #cfg.Rise)]
		for i = 1, Scaling.many(group, #Players:GetPlayers()) do
			local spot = spots[((i - 1) % math.min(3, #spots)) + 1]
			if spot then
				local p = spot + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
				-- the floor is the mark's (a ray from above could land on a trunk)
				local ok, idOrErr = pcall(EnemyService.spawn, RISERS[rng:NextInteger(1, #RISERS)], p, s.enemyHealthMult, spot.Y - 0.5)
				if ok then
					table.insert(risers, idOrErr)
					-- the dark makes the dead nearsighted too
					pcall(EnemyAIService.tune, idOrErr, { detection = 34, leash = 120, spawnPosition = p })
				else
					ctx.warn("forest: a riser would not spawn: " .. tostring(idOrErr))
				end
			end
		end
	end

	--======================================================================
	-- The fires
	--======================================================================
	local function setUpFire(fireDef: any)
		local m = mark("Fire_" .. fireDef.id)
		if not m then
			ctx.warn("forest: no mark Fire_" .. fireDef.id)
			return
		end
		local at = Util.position(m)
		local state = "cold"
		-- (what every screen may know of it, for what happens round a fire: Shared/Fear/Frights/WatchTrees)
		m:SetAttribute("Catches", nil)
		m:SetAttribute("Burns", nil)
		local anchor = part(ctx.folder, "Fire_" .. fireDef.id, Vector3.new(1, 1, 1), CFrame.new(at - Vector3.new(0, 0.8, 0)), Color3.new(), Enum.Material.SmoothPlastic)
		anchor.Transparency = 1
		local prompt = Util.prompt(ctx.folder, at + Vector3.new(0, -1.2, 0), "FirePrompt_" .. fireDef.id, "Light it", "Watch-fire", F.Hold, 9)
		local stub = candle(ctx.folder, at + Vector3.new(1.75, -4.2, -1.1), F.Candle)

		-- their back is to the wood now
		table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function(who: Player)
			if state == "cold" then
				hunter.whileLighting(who, at, litCount)
			end
		end))

		local function burn()
			state = "lit"
			m:SetAttribute("Burns", true)
			m:SetAttribute("Catches", nil)
			table.insert(glowing, at)
			litCount += 1
			hunter.burns(at)
			ctx.progress(litCount, #cfg.Fires)
			rise(at)
			if litCount >= #cfg.Fires and not finished then
				finished = true
				Cue.play(cfg.WayOut, cfg.Sounds.Gate)
				ctx.note("Three fires burn. Far off, a gate groans up.", 5)
				hunter.lastRoad()
				ctx.done()
			else
				ctx.note("It burns. He does not come into this light.", 3.5)
			end
		end

		local function catchFire()
			state = "catching"
			m:SetAttribute("Catches", true)
			prompt.Enabled = false
			stub:Destroy()
			Cue.play(at, cfg.Sounds.Catch)
			hunter.catches(at)
			hunter.setLit(litCount + 1)
			ctx.note("It is catching. Watch the trees.", F.CatchSeconds - 1)
			local f, l = Util.flame(anchor, 1.5, 6)
			l.Color = F.Color
			l.Shadows = false
			-- it grows
			local grow = TweenInfo.new(F.CatchSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(f, grow, { Size = 8, Heat = 12 }):Play()
			TweenService:Create(l, grow, { Range = F.Range, Brightness = F.Brightness }):Play()
			task.delay(F.CatchSeconds, function()
				if running then
					burn()
				end
			end)
		end

		table.insert(connections, prompt.Triggered:Connect(function()
			if state == "cold" then
				catchFire()
			end
		end))
		fires[fireDef.id] = {
			at = at,
			state = function(): string
				return state
			end,
			-- development: light it at once
			force = function()
				if state == "cold" then
					catchFire()
				end
			end,
		}
	end

	return {
		start = function()
			if running then
				return
			end
			if not mark("Board") then
				ctx.warn("forest: not built (run tools/BuildForest.luau); the gate opens without it")
				ctx.done()
				return
			end
			running = true
			-- the gamekeepers' rule, on their board
			Read.place(ctx, MARKS .. "Board", cfg.Rule.title, cfg.Rule.sign, function()
				return cfg.Rule.lines
			end, function(player: Player)
				hunter.reads(player, Util.position(mark("Board") :: Instance))
			end, { cut = true })
			for _, f in cfg.Fires do
				setUpFire(f)
			end
			ctx.progress(0, #cfg.Fires)
			hunter.start(cfg.Huntsman.Spawn, cfg.Huntsman.Hides)
		end,

		-- The errand is done or the run is over. The prompts go; the fires that burn keep burning; the Huntsman keeps the
		-- wood until nobody is in it.
		stop = function()
			running = false
			for _, c in connections do
				c:Disconnect()
			end
			connections = {}
			task.spawn(function()
				local empty = 0
				while hunter.isRunning() do
					task.wait(2)
					local anyone = false
					for _, p in Players:GetPlayers() do
						local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
						if root and root:IsA("BasePart") and cfg.contains(root.Position) then
							anyone = true
						end
					end
					empty = if anyone then 0 else empty + 2
					-- (nobody sees him go: somebody may stand at the gate and look back)
					if empty >= 10 and (empty >= 90 or not hunter.looked()) then
						hunter.stop()
					end
				end
			end)
		end,

		progress = function(): (number, number)
			return litCount, #cfg.Fires
		end,

		dev = {
			state = function(): string
				local brain = hunter.brain()
				local m = hunter.model()
				return ("lit=%d huntsman=%s caught=%d at %s"):format(litCount, if brain then brain.state else "none", hunter.caught(), if m then tostring(m:GetPivot().Position) else "-")
			end,
			hunter = function(): any
				return hunter
			end,
			fires = function(): any
				return fires
			end,
			light = function(id: string)
				if fires[id] then
					fires[id].force()
				end
			end,
			-- he comes at once
			wake = function()
				local brain = hunter.brain()
				if brain then
					brain.away = 0
				end
			end,
		},
	}
end

return Forest
