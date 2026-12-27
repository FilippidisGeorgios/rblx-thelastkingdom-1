--!strict
--[[
	Trial task: `supper` (area 3, the kitchens; configs/Works.Supper)
	The supper bell stands in the middle of the yard, and round it four cauldrons of burning fat hang over their fires.

	  1  RING the bell. Whatever is dead in the yard remembers what it means, and comes to eat.
	  2  HOLD the yard through three courses of them. Pull a cauldron's chain and it goes over on whoever stands before it:
	     the fat burns on the ground for seven seconds. Then the cauldron is empty until it has filled and boiled again.
	  3  When the last of the last course is down, the gate opens.

	Nothing to carry, nothing to find: a bell, four chains and your own blade. One player can do all of it; two do it faster.
	The dead are Trial/Horde's; the movement and the fire are drawn by each player's own game from the attributes set here
	(`RungAt` on the bell, `PulledAt` and `HotAt` on a cauldron: Client/Controllers/WorksController).

	Params (configs/Trials): root, the model tools/BuildWorks.luau put in the yard (Bell, Cauldron1 .. Cauldron4).

	Location: ServerScriptService.Server.World.Trial.Supper. Place: Forgotten Lands ONLY.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.Parent.CombatService)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Horde = require(script.Parent.Horde)
local Util = require(script.Parent.Util)

local Supper = {}

function Supper.create(ctx: any, def: any)
	local cfg = Config.get("Works").Supper
	local connections: { any } = {}
	local running = false
	local rung = false
	local course = 0
	local coming = 0 -- how many the courses that have begun brought
	local bell: Model? = nil
	local bellPrompt: ProximityPrompt? = nil
	local horde: Horde.Horde? = nil

	local function tell()
		if course == 0 then
			ctx.hint("Ring the supper bell")
		elseif horde then
			ctx.hint(("Hold the yard  |  %d of %d, %d left"):format(course, #cfg.Courses, horde.alive()))
		end
	end

	--======================================================================
	-- THE CAULDRONS
	--======================================================================
	local function inFire(from: Vector3, face: Vector3, at: Vector3): boolean
		local off = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
		local out = off:Dot(face)
		local side = math.abs(off:Dot(face:Cross(Vector3.yAxis)))
		return out > -1 and out < cfg.Fire.Long + 1.5 and side < cfg.Fire.Wide / 2 + 1.2
	end

	local function burn(pot: Model, spec: any, player: Player)
		task.wait(cfg.Pour)
		local from = spec.at + spec.face * 6.2 -- the lip of the cauldron
		local source = Constants.CombatId.PlayerPrefix .. player.UserId
		local over = os.clock() + cfg.Fire.Seconds
		while running and os.clock() < over do
			for _, e in CombatService.getAllEntities() do
				if e.faction == "Enemies" and e.model and e:isAlive() and inFire(from, spec.face, (e.model :: Model):GetPivot().Position) then
					CombatService.applyDamage({ targetId = e.id, sourceId = source, amount = cfg.Fire.Damage, damageType = "Physical" })
				end
			end
			task.wait(cfg.Fire.Every)
		end
	end

	local function readyCauldron(root: Instance, i: number, spec: any): ProximityPrompt?
		local pot = root:FindFirstChild("Cauldron" .. i)
		if not (pot and pot:IsA("Model")) then
			ctx.warn("supper: no Cauldron" .. i)
			return nil
		end
		pot:SetAttribute("HotAt", 0)
		-- the ring at the end of its chain, behind the post
		local prompt = Util.prompt(ctx.folder, spec.at - spec.face * 1.8 + Vector3.new(0, 4.3, 0), "PullChain" .. i, "Pull the chain", "Boiling fat", cfg.PullHold, 10)
		prompt.Enabled = false
		prompt:SetAttribute("Works", true)
		table.insert(
			connections,
			prompt.Triggered:Connect(function(player: Player)
				if not (running and prompt.Enabled) then
					return
				end
				prompt.Enabled = false
				local now = Workspace:GetServerTimeNow()
				pot:SetAttribute("PulledAt", now)
				pot:SetAttribute("HotAt", now + cfg.Ready)
				task.spawn(burn, pot, spec, player)
				task.delay(cfg.Ready, function()
					prompt.Enabled = running
				end)
			end)
		)
		return prompt
	end

	--======================================================================
	-- THE COURSES
	--======================================================================
	local function strike()
		if bell then
			bell:SetAttribute("RungAt", Workspace:GetServerTimeNow())
		end
	end

	local function serve(chains: { ProximityPrompt })
		for _, p in chains do
			p.Enabled = true
		end
		for i, c in cfg.Courses do
			if not running then
				return
			end
			if i > 1 then
				ctx.note(c.say, 4)
				strike()
				task.wait(cfg.Breath)
			end
			course = i
			local h = horde :: Horde.Horde
			coming += h.send(c.groups, cfg.Bell)
			tell()
			if i == 1 then
				ctx.note(c.say, 6)
			end
			-- until it is down; after a while the next comes though one or two still wander about
			local began = os.clock()
			local last = i == #cfg.Courses
			while running do
				task.wait(0.4)
				local left = h.alive()
				if left == 0 or (not last and os.clock() - began > cfg.Patience and left <= 2) then
					break
				end
			end
		end
		if running then
			ctx.hint(nil)
			ctx.note("Quiet. Supper is over.", 4)
			ctx.done()
		end
	end

	return {
		start = function()
			local root = Util.find(def.root)
			if not root then
				ctx.warn("supper: nothing at " .. tostring(def.root))
				ctx.done()
				return
			end
			running = true
			local found = root:FindFirstChild("Bell")
			bell = if found and found:IsA("Model") then found else nil
			horde = Horde.new(ctx.area, ctx.warn, function()
				tell()
			end)
			local chains: { ProximityPrompt } = {}
			for i, spec in cfg.Cauldrons do
				local p = readyCauldron(root, i, spec)
				if p then
					table.insert(chains, p)
				end
			end
			bellPrompt = Util.prompt(ctx.folder, cfg.Bell + Vector3.new(0, 3.6, 0), "RingBell", "Ring the bell", "Supper bell", cfg.RingHold, 11)
			table.insert(
				connections,
				(bellPrompt :: ProximityPrompt).Triggered:Connect(function()
					if rung then
						return
					end
					rung = true
					local p = bellPrompt :: ProximityPrompt
					p.Enabled = false
					strike()
					task.delay(1.6, serve, chains)
				end)
			)
			tell()
		end,

		stop = function()
			running = false
			for _, c in connections do
				c:Disconnect()
			end
			if horde then
				horde.stop()
			end
			for _, d in ctx.folder:GetDescendants() do
				if d:IsA("ProximityPrompt") and (d:GetAttribute("Works") or d == bellPrompt) then
					d.Enabled = false
				end
			end
		end,

		progress = function(): (number, number)
			return course, #cfg.Courses
		end,

		dev = {
			ring = function()
				rung = true
				strike()
			end,
		},
	}
end

return Supper
