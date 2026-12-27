--!strict
--[[
	Trial task: `ram` (area 5, the smithy; configs/Works.Ram)
	The way out is a barred timber gate, and the smiths' ram stands in the yard on its wheels, all but finished.

	  1  STAY BY IT and it rolls along the road to the gate. More hands roll it faster.
	  2  THE DEAD STOP IT: while one of them is at it, it does not move. They come from the walls as it goes.
	  3  AT THE GATE swing the beam. Three blows, and the gate is planks.

	The ram never moves here: only how far it has gone, how fast it goes and since when is written on its model (`Gone`, `Pace`,
	`GoneAt`, `SwungAt`); each player's own game draws it there, wheels, creaks and all, and it is solid where they see it
	(Client/Controllers/WorksController; the way is Shared/Anim/WorksMotion, the same for everybody).

	Params (configs/Trials): model (the ram), gate (the timber gate: boards named Board1 .. Board8), both put by tools/BuildWorks.

	Location: ServerScriptService.Server.World.Trial.Ram. Place: Forgotten Lands ONLY.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AreaService = require(script.Parent.Parent.AreaService)
local Config = require(ReplicatedStorage.Shared.Config)
local DeathService = require(script.Parent.Parent.DeathService)
local Horde = require(script.Parent.Horde)
local Util = require(script.Parent.Util)
local WorksMotion = require(ReplicatedStorage.Shared.Anim.WorksMotion)

local Ram = {}

local STEP = 0.2

function Ram.create(ctx: any, def: any)
	local cfg = Config.get("Works").Ram
	local connections: { any } = {}
	local running = false
	local model: Model? = nil
	local gate: Model? = nil
	local way: WorksMotion.Way
	local gone, pace, wrote = 0, 0, -1
	local blows, nextSwing = 0, 0
	local arrived = false
	local sent: { [number]: boolean } = {}
	local horde: Horde.Horde? = nil
	local prompt: ProximityPrompt? = nil
	local told = ""

	local function say(text: string)
		if text ~= told then
			told = text
			ctx.hint(text)
		end
	end

	local function write()
		local m = model :: Model
		m:SetAttribute("GoneAt", Workspace:GetServerTimeNow())
		m:SetAttribute("Pace", pace)
		m:SetAttribute("Gone", gone)
	end

	local function surge(test: (any) -> boolean)
		local at = WorksMotion.along(way, gone).Position
		for i, s in cfg.Surges do
			if not sent[i] and test(s) then
				sent[i] = true
				ctx.note(s.say, 5)
				;(horde :: Horde.Horde).send(s.groups, at)
			end
		end
	end

	local function hands(at: Vector3): number
		local n = 0
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and DeathService.isAlive(player) then
				local off = root.Position - at
				if off.X * off.X + off.Z * off.Z <= cfg.Reach * cfg.Reach then
					n += 1
				end
			end
		end
		return n
	end

	local function openSwing()
		local at = WorksMotion.along(way, way.length)
		-- at the bar behind it, where the crew's hands go
		prompt = Util.prompt(ctx.folder, at * Vector3.new(0, 3.6, 10.6), "SwingRam", "Swing the ram", "The ram", cfg.SwingHold, 11)
		table.insert(
			connections,
			(prompt :: ProximityPrompt).Triggered:Connect(function()
				if not running or os.clock() < nextSwing or blows >= cfg.Swings then
					return
				end
				local p = prompt :: ProximityPrompt
				p.Enabled = false
				nextSwing = os.clock() + cfg.Between + WorksMotion.HIT
				local now = Workspace:GetServerTimeNow()
				;(model :: Model):SetAttribute("SwungAt", now)
				task.wait(WorksMotion.HIT)
				if not running then
					return
				end
				blows += 1
				if gate then
					gate:SetAttribute("BlowAt", Workspace:GetServerTimeNow())
					gate:SetAttribute("Blows", blows)
				end
				ctx.progress(blows, cfg.Swings)
				if blows >= cfg.Swings then
					say("")
					ctx.hint(nil)
					ctx.note("The gate is down.", 4)
					if gate then
						-- planks on the ground stop nobody (each player's own game throws them down)
						for _, d in gate:GetDescendants() do
							if d:IsA("BasePart") then
								d.CanCollide = false
							end
						end
					end
					task.wait(1.4)
					ctx.done()
					return
				end
				surge(function(s)
					return s.blow == blows
				end)
				say(("Swing the ram at the gate (%d of %d)"):format(blows, cfg.Swings))
				task.wait(cfg.Between)
				p.Enabled = running
			end)
		)
	end

	local function roll()
		local last = os.clock()
		while running and not arrived do
			task.wait(STEP)
			local now = os.clock()
			local dt = now - last
			last = now
			gone = math.min(way.length, gone + pace * dt)
			local at = WorksMotion.along(way, gone)
			local n = hands(at.Position)
			local held = n > 0 and (horde :: Horde.Horde).near(at.Position, cfg.Held)
			local want = if n == 0 or held then 0 else math.min(cfg.Most, cfg.Speed + cfg.Each * (n - 1))
			if gone >= way.length - 0.01 then
				want = 0
				arrived = true
			end
			if want ~= pace or (pace > 0 and now - wrote > 2) then
				pace = want
				wrote = now
				write()
			end
			surge(function(s)
				return s.at ~= nil and gone / way.length >= s.at
			end)
			if arrived then
				ctx.note("It is at the gate. Swing it.", 4)
				say(("Swing the ram at the gate (%d of %d)"):format(blows, cfg.Swings))
				openSwing()
			elseif held then
				say("The dead hold the ram. Get them off it")
			elseif gone < 1 and n == 0 then
				say("Go to the ram by the smithy, and stay by it")
			else
				-- (no share of the way in it: the line is written letter by letter, and a line that changes never gets written)
				say(if gone / way.length > 0.72 then "Stay by the ram: the gate is near" else "Stay by the ram: it rolls to the gate")
			end
		end
	end

	return {
		start = function()
			local m, g = Util.find(def.model), Util.find(def.gate)
			if not (m and m:IsA("Model")) then
				ctx.warn("ram: no ram at " .. tostring(def.model))
				ctx.done()
				return
			end
			model = m
			gate = if g and g:IsA("Model") then g else nil
			-- the last stretch: straight at the middle of the gate
			local passage = AreaService.passageOf(ctx.area)
			local gateZ = if gate then (gate :: Model):GetPivot().Position.Z else passage.Z + 6
			local points = table.clone(cfg.Way)
			table.insert(points, Vector3.new(passage.X, 2, gateZ + cfg.Stop))
			way = WorksMotion.way(points)
			m:SetAttribute("WayEnd", points[#points])
			running = true
			horde = Horde.new(ctx.area, ctx.warn)
			-- the iron gate behind the timber stands open already: the boards are all that holds
			AreaService.setOpenFraction(ctx.area, 1)
			write()
			task.spawn(roll)
		end,

		stop = function()
			running = false
			for _, c in connections do
				c:Disconnect()
			end
			if prompt then
				prompt.Enabled = false
			end
			if model then
				pace = 0
				write()
			end
			if horde then
				horde.stop()
			end
		end,

		progress = function(): (number, number)
			return blows, cfg.Swings
		end,

		dev = {
			-- far(share): the ram stands this share of the way along
			far = function(share: number)
				gone = way.length * share
				write()
			end,
			state = function()
				return ("gone %.1f of %.1f pace %.1f blows %d"):format(gone, way.length, pace, blows)
			end,
		},
	}
end

return Ram
