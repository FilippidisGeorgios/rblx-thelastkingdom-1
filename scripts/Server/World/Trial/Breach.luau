--!strict
--[[
	Trial task: `breach` (area 8, the inner ward; configs/Works.Breach)
	The arch fell over the way out and buried it. The siege engine stands before the heap with its arm on the ground: put it
	right, and three of its stones throw the heap into the yard.

	  LIFT the arm, once. Then, three times: WIND, LOAD, PULL THE PIN. The line on the screen always says the next of them.

	Every stone that falls is heard from one end of the ward to the other, and somebody comes: after the first and the second.
	The engine itself is Trial/Mangonel, told where to throw. The heap is put there by tools/BuildWorks; how it flies apart is
	drawn by each player's own game from two attributes, `Blows` and `BlowAt` (Client/Controllers/WorksController).

	Params (configs/Trials): model (the engine), heap (the model of the stones over the way out), prize (for the first throw).

	Location: ServerScriptService.Server.World.Trial.Breach. Place: Forgotten Lands ONLY.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AreaService = require(script.Parent.Parent.AreaService)
local Config = require(ReplicatedStorage.Shared.Config)
local Horde = require(script.Parent.Horde)
local LootService = require(script.Parent.Parent.LootService)
local Mangonel = require(script.Parent.Mangonel)
local Util = require(script.Parent.Util)

local Breach = {}

-- what the hands do next, by the engine's own word for how it stands
local NEXT = {
	broken = "The way out is buried. Lift the arm of the siege engine",
	rest = "Wind the siege engine",
	cocked = "Load a stone",
	loaded = "Pull the pin",
}

function Breach.create(ctx: any, def: any)
	local cfg = Config.get("Works").Breach
	local heap = Util.find(def.heap)
	local horde: Horde.Horde? = nil
	local running = false
	local blows = 0

	local engine = Mangonel.create(ctx, {
		model = def.model,
		stones = cfg.Shots,
		splash = 16,
		damage = 260, -- whoever stands before the heap when it goes
		windSeconds = cfg.Wind,
		target = function(n: number): Vector3
			return cfg.At[math.min(n, #cfg.At)]
		end,
		tell = function(state: string, thrown: number)
			local line = NEXT[state]
			if running and line and thrown < cfg.Shots then
				ctx.hint(if state == "broken" then line else ("%s  |  %d of %d"):format(line, thrown + 1, cfg.Shots))
			end
		end,
		landed = function(n: number, at: Vector3, _player: Player)
			if not running then
				return
			end
			blows = n
			if heap then
				heap:SetAttribute("BlowAt", Workspace:GetServerTimeNow())
				heap:SetAttribute("Blows", n)
				-- what stops anybody goes down with the stones
				for _, p in heap:GetDescendants() do
					if p:IsA("BasePart") and p:GetAttribute("Body") == n then
						p.CanCollide = false
					end
				end
			end
			ctx.progress(n, cfg.Shots)
			if n == 1 and def.prize then
				LootService.grantAll(def.prize, at + Vector3.new(0, 0, 40))
			end
			for _, s in cfg.Surges do
				if s.blow == n and horde then
					ctx.note(s.say, 5)
					horde.send(s.groups, cfg.Engine)
				end
			end
			if n >= cfg.Shots then
				ctx.hint(nil)
				ctx.note("The way out is open.", 4)
				task.wait(1.6)
				ctx.done()
			end
		end,
	})

	return {
		start = function()
			if not heap then
				ctx.warn("breach: no heap at " .. tostring(def.heap))
			end
			running = true
			horde = Horde.new(ctx.area, ctx.warn)
			-- the iron gate went up long ago: the stones are all that holds
			AreaService.setOpenFraction(ctx.area, 1)
			engine.start()
		end,

		stop = function()
			running = false
			if horde then
				horde.stop()
			end
			engine.stop()
		end,

		progress = function(): (number, number)
			return blows, cfg.Shots
		end,
	}
end

return Breach
