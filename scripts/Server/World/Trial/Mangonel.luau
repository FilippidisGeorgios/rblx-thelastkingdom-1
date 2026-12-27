--!strict
--[[
	Trial deed: `mangonel`
	The camp's siege engine stands broken in the Inner Ward: the long arm has
	come off its axle and lies on the ground beside it, and the machine is a
	counterweight engine of the old pattern (a great beam on an axle, a long
	arm with a sling, a short arm with a hanging box of stones). Put it right
	and it throws a stone at the thickest knot of the dead, which is the whole
	reason a crew would want it, and the reason a party holding the line might.

	IT TAKES A CREW'S WORTH OF STEPS, IN ORDER, ALL OF THEM WITH THE HANDS
	  1. SEAT the arm       the beam is walked up off the ground and dropped
	                        into the axle; the weight hangs, the arm stands up.
	  2. WIND               the windlass at the back draws the long arm down
	                        against the weight, tooth by tooth (the ratchet);
	                        the box rises as the arm falls.
	  3. LOAD               a stone from the heap (one in the hands at a time)
	                        into the pouch of the sling, down in the trough.
	  4. LOOSE              pull the pin. The box drops, the arm goes over, the
	                        sling lets go at the top of the throw and the stone
	                        comes down on the densest cluster of the dead in
	                        front of the engine, anywhere from forty to a
	                        hundred and fifty studs away.

	THE FIRST THROW IS THE DEED: it pays its prize. There are only a few stones.

	THE STONE FALLS WHERE THE DEAD ARE, BY THE WORLD'S OWN SIGHTING: the crew's
	chalk marks are on the rails, and the ones who stand at the pin only choose
	WHEN. It is not a cannon you aim; it is a thing you choose the moment of, with
	the line breaking in front of you, and then it is a very good moment.

	WHO MOVES IT (2026-12-25). This says which act began and when, on the model
	(attributes `Engine`, `EngineAt`, `EngineWind`, `EngineTo`), waits it out, and
	leaves the pieces where it ends; every player's own screen draws the frames
	between (Client/EngineController). Both read Shared/Anim/EngineMotion.

	Params (configs/Trials):
	  model        dotted path of the engine's model (tools/DressWards.luau: models LongArm, ShortArm,
	               Counter, Sling, Drum; the stone Shot; its pivot on the ground under its middle)
	  stones       how many stones there are in all (the engine's own Shot is one)
	  splash       radius of the blow, studs
	  damage       at the centre (half that at the rim)
	  minRange, maxRange
	  windSeconds  how long the windlass takes
	  prize        a configs/Loot table, paid for the first throw

	AS THE TASK OF AREA 8 (2026-12-27, Trial/Breach): four more params, and then it throws at ONE place, its stones go from the
	heap straight into the sling (nobody carries anything), and what happens where they fall is the caller's:
	  target       (n) -> Vector3, where stone n is to fall
	  landed       (n, at, player) -> (), it has fallen
	  tell         (state, thrown) -> (), a step begins: say what the hands do next

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BackpackService = require(script.Parent.Parent.BackpackService)
local CombatService = require(script.Parent.Parent.CombatService)
local LootService = require(script.Parent.Parent.LootService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local EngineMotion = require(ReplicatedStorage.Shared.Anim.EngineMotion)
local Util = require(script.Parent.Util)

local Mangonel = {}

local rng = Random.new()

local STONE = "mangonel_stone"
local GREY = Color3.fromRGB(96, 92, 86)

local function puff(parent: Instance, at: Vector3, count: number, spread: number, color: Color3?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(spread, 1, spread)
	anchor.Position = at
	anchor.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color or Color3.fromRGB(120, 108, 92))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.6, 0.75), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 9) })
	e.Lifetime = NumberRange.new(1.2, 2.4)
	e.Speed = NumberRange.new(4, 16)
	e.SpreadAngle = Vector2.new(75, 75)
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.Drag = 1.8
	e.Rate = count / 0.12
	e.Parent = anchor
	task.delay(0.12, function()
		e.Enabled = false
	end)
	task.delay(3.4, function()
		anchor:Destroy()
	end)
end

function Mangonel.create(ctx: any, def: any)
	local model = Util.find(def.model) :: Model?
	local connections: { any } = {}
	local state = "broken" -- broken | seat | rest | wind | cocked | loaded | loose
	local thrown = 0
	local shot: BasePart? = nil
	local slung: BasePart? = nil
	local base = CFrame.new()
	local pivot = Vector3.zero -- the axle
	local wind = def.windSeconds or 4
	local prompts: { [string]: ProximityPrompt } = {}
	local heaped: { BasePart } = {} -- the stones still lying beside it, when they go straight into the sling

	--======================================================================
	-- The machine
	--======================================================================
	-- a stone like the one it was left with, smaller or as large
	local function stone(name: string, cf: CFrame, share: number?): BasePart
		local p: BasePart
		if shot then
			p = shot:Clone()
			p.Transparency = 0
		else
			local ball = Instance.new("Part")
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.one * 2.1
			ball.Material = Enum.Material.Slate
			ball.Color = GREY
			p = ball
		end
		p.Name = name
		p.Size *= share or 1
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CFrame = cf
		p.Parent = ctx.folder
		return p
	end

	-- leaves every piece where an act has it at `t`
	local function set(act: string, t: number)
		local m = model :: Model
		local pose = EngineMotion.pose(act, t, wind)
		for name, frame in { LongArm = pose.long, ShortArm = pose.short, Counter = pose.counter, Sling = pose.sling, Drum = pose.drum } do
			local piece = m:FindFirstChild(name)
			if piece and piece:IsA("Model") then
				piece:PivotTo(base * frame)
			end
		end
	end

	local refreshPrompts: () -> ()

	-- an act begins: every screen draws it from this moment
	local function begin(act: string)
		local m = model :: Model
		state = act
		m:SetAttribute("EngineAt", Workspace:GetServerTimeNow())
		m:SetAttribute("Engine", act)
		refreshPrompts()
		if def.tell then
			def.tell(act, thrown)
		end
	end

	refreshPrompts = function()
		for name, when in { seat = "broken", wind = "rest", load = "cocked", fire = "loaded" } do
			local p = prompts[name]
			if p then
				p.Enabled = state == when and not (def.target and thrown >= def.stones)
			end
		end
	end

	-- the heap: the engine's own stone and the ones beside it
	local function heap(): { Vector3 }
		local at = if shot then shot.Position else (base * CFrame.new(5.4, 1, -4.6)).Position
		return { at, at + Vector3.new(2.15, 0, 0.5), at + Vector3.new(0.9, 0, 2.05), at + Vector3.new(3.0, 0, 2.5) }
	end

	--======================================================================
	-- The throw
	--======================================================================
	local function targetFor(origin: Vector3): (Vector3, number)
		if def.target then
			return def.target(thrown + 1), 0
		end
		local minRange, maxRange = def.minRange, def.maxRange
		local best: Vector3? = nil
		local bestCount = 0
		local entities = CombatService.getAllEntities()
		local points: { Vector3 } = {}
		for _, e in entities do
			if e.faction == "Enemies" and e.model then
				local pos = (e.model :: Model):GetPivot().Position
				local flat = Vector3.new(pos.X - origin.X, 0, pos.Z - origin.Z)
				if flat.Magnitude >= minRange and flat.Magnitude <= maxRange and flat.Z > 0 then
					table.insert(points, pos)
				end
			end
		end
		for _, a in points do
			local sum, count = Vector3.zero, 0
			for _, b in points do
				if (a - b).Magnitude <= def.splash then
					sum += b
					count += 1
				end
			end
			if count > bestCount then
				bestCount = count
				best = sum / count
			end
		end
		if best then
			return best, bestCount
		end
		return origin + Vector3.new(rng:NextNumber(-6, 6), -7, 62), 0
	end

	local function impact(at: Vector3, player: Player)
		puff(ctx.folder, at + Vector3.new(0, 1, 0), 60, 8)
		puff(ctx.folder, at + Vector3.new(0, 0.5, 0), 30, 14, Color3.fromRGB(86, 74, 60))
		-- the stone breaks: a ring of pieces thrown out and let lie
		for _ = 1, 9 do
			local piece = stone("Shard", CFrame.new(at + Vector3.new(0, 1, 0)), rng:NextNumber(0.3, 0.75))
			local angle = rng:NextNumber(0, math.pi * 2)
			local reach = rng:NextNumber(4, 12)
			local land = at + Vector3.new(math.cos(angle) * reach, 0.4, math.sin(angle) * reach)
			TweenService:Create(piece, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(land) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)) }):Play()
			task.delay(14, function()
				piece:Destroy()
			end)
		end
		local source = Constants.CombatId.PlayerPrefix .. player.UserId
		for _, e in CombatService.getAllEntities() do
			if e.faction == "Enemies" and e.model then
				local d = ((e.model :: Model):GetPivot().Position - at).Magnitude
				if d <= def.splash then
					local falloff = 1 - 0.5 * (d / def.splash)
					CombatService.applyDamage({
						targetId = e.id,
						sourceId = source,
						amount = def.damage * falloff,
						damageType = "Physical",
					})
				end
			end
		end
	end

	local function loose(player: Player)
		if state ~= "loaded" then
			return
		end
		local target, cluster = targetFor(pivot)
		local to = base:PointToObjectSpace(Vector3.new(target.X, math.max(target.Y - 2, base.Y + 0.8), target.Z));
		(model :: Model):SetAttribute("EngineTo", to)
		begin("loose")
		task.delay((EngineMotion.RELEASE :: number) * 1.18, function()
			puff(ctx.folder, base * Vector3.new(0, 1, 0.6), 16, 5)
		end)
		task.spawn(function()
			task.wait((EngineMotion.RELEASE :: number) + EngineMotion.flightTime(to))
			impact(base * to, player)
			if def.landed then
				thrown += 1
				if slung then
					slung:Destroy()
					slung = nil
				end
				def.landed(thrown, base * to, player)
				return
			end
			if cluster > 0 then
				ctx.note(("The stone falls among %d of them."):format(cluster), 4)
			else
				ctx.note("The stone falls on empty ground. Wait until they are in front of it.", 4)
			end
			task.wait(0.3)
			if slung then
				slung:Destroy()
				slung = nil
			end
			thrown += 1
			if thrown == 1 then
				LootService.grantAll(def.prize, pivot + Vector3.new(-5, 3, -9))
				task.wait(3.4) -- first the word of where it fell
				ctx.note("The engine is sound. Something was left in its ammunition box.", 5)
				ctx.done()
			end
		end)
		-- it rocks about its weight and stands still before anybody can wind it again
		task.wait(EngineMotion.STILL + 0.25)
		set("rest", 0)
		begin("rest")
	end

	--======================================================================
	-- The hands' steps
	--======================================================================
	local function seat()
		if state ~= "broken" then
			return
		end
		begin("seat")
		ctx.note("Up with it. Mind its foot.", EngineMotion.SEAT + 0.4)
		task.wait(EngineMotion.LAND)
		puff(ctx.folder, base * Vector3.new(0, 1.2, 0.6), 16, 5)
		task.wait(EngineMotion.SEAT - EngineMotion.LAND + 0.25)
		set("rest", 0)
		begin("rest")
		if not def.target then
			ctx.note("The arm is in its axle. Wind it, bring a stone, pull the pin.", 4)
		end
	end

	local function draw()
		if state ~= "rest" then
			return
		end
		begin("wind")
		task.wait(wind + 0.2)
		set("cocked", 0)
		begin("cocked")
		if not def.target then
			ctx.note("Cocked. A stone for the sling.", 3)
		end
	end

	local function load(player: Player)
		if state ~= "cocked" then
			return
		end
		if def.target then
			local next = table.remove(heaped)
			if next then
				next.Transparency = 1
				next.CanCollide = false
			end
		else
			if BackpackService.count(player, STONE) <= 0 then
				ctx.note("The sling is empty. There are stones heaped beside the frame.", 3)
				return
			end
			BackpackService.remove(player, STONE, 1)
		end
		local s = stone("Slung", base * EngineMotion.pose("cocked", 0, wind).stone)
		s.Parent = model
		slung = s
		begin("loaded")
		if not def.target then
			ctx.note("Loaded. The pin is by the windlass.", 3)
		end
	end

	--======================================================================
	return {
		start = function()
			if not model then
				ctx.warn("mangonel: no model at " .. tostring(def.model))
				return
			end
			for _, name in { "LongArm", "ShortArm", "Counter", "Sling", "Drum" } do
				if not model:FindFirstChild(name) then
					ctx.warn("mangonel: the model has no " .. name .. " (tools/DressWards.luau)")
					return
				end
			end
			base = model:GetPivot()
			pivot = base * EngineMotion.PIVOT
			local own = model:FindFirstChild("Shot", true)
			shot = if own and own:IsA("BasePart") then own else nil
			model:SetAttribute("EngineWind", wind)
			set("broken", 0)

			-- each of the four is where the hands go
			local lying = base * EngineMotion.pose("broken", 0, wind).long.Position
			prompts.seat = Util.prompt(ctx.folder, lying + Vector3.new(0, 2.4, 0), "SeatPrompt", "Lift the arm", "Fallen throwing arm", 1.8, 9)
			prompts.wind = Util.prompt(ctx.folder, base * (EngineMotion.DRUM + Vector3.new(0, 1, -1.6)), "WindPrompt", "Wind", "Windlass", 0.5, 7)
			prompts.load = Util.prompt(ctx.folder, base * EngineMotion.pose("cocked", 0, wind).stone.Position + Vector3.new(0, 1.2, 0), "LoadPrompt", "Load the sling", "Siege engine", 0.9, 9)
			prompts.fire = Util.prompt(ctx.folder, base * Vector3.new(-2.8, 2.8, -10.4), "PinPrompt", "Pull the pin", "Siege engine", 0.6, 7)
			table.insert(connections, prompts.seat.Triggered:Connect(seat))
			table.insert(connections, prompts.wind.Triggered:Connect(draw))
			table.insert(connections, prompts.load.Triggered:Connect(load))
			table.insert(connections, prompts.fire.Triggered:Connect(loose))

			-- the stones, in a heap beside the frame
			local spots = heap()
			for i = 1, math.min(def.stones, #spots) do
				local lies = if i == 1 and shot
					then shot
					else stone("Stone", CFrame.new(spots[i]) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0))
				if def.target then
					table.insert(heaped, lies)
					continue
				end
				local prompt = Util.prompt(ctx.folder, lies.Position + Vector3.new(0, 1.6, 0), "TakeStone", "Take", "Stone for the engine", 1.0, 5)
				table.insert(
					connections,
					prompt.Triggered:Connect(function(player: Player)
						if BackpackService.add(player, STONE, 1, true) > 0 then
							prompt.Enabled = false
							lies.Transparency = 1
							lies.CanCollide = false
							;(prompt.Parent :: Instance):Destroy()
							ctx.note("A stone. Heavy. The sling is at the back.", 3)
						else
							ctx.note("You are carrying one already.", 2)
						end
					end)
				)
			end
			begin("broken")
		end,

		stop = function() end,

		progress = function(): (number, number)
			return math.min(thrown, 1), 1
		end,
	}
end

return Mangonel
