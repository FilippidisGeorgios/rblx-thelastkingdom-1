--!strict
--[[
	Trial task: `home` (area 7, the Rows; configs/Works.Home)
	The street is empty. Somebody is humming.

	  1  THE VOICE leads to a small house with a candle in its window. A woman stands inside with her back to the door.
	     Come near, and she is gone like smoke.
	  2  THE WOODEN HORSE lies on the child's bed. Take it: the house is the one the player was born in.
	  3  THE BELLS. The houses wake, the gate begins to go up, slowly, and the dead are between it and the party. Get to it, or
	     stand and hold: when it is up, the way is open.

	Nobody follows anybody here (the developer, 2026-12-27: no more bodyguards). The woman is no enemy and nobody can touch her:
	she stands there from the start (tools/BuildWorks), and each player's own game draws her breathing, humming and going
	(Client/Controllers/WorksController, from the attribute `GoneAt`).

	Params (configs/Trials): mother (her model), horse (the toy on the bed).

	Location: ServerScriptService.Server.World.Trial.Home. Place: Forgotten Lands ONLY.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AreaService = require(script.Parent.Parent.AreaService)
local Config = require(ReplicatedStorage.Shared.Config)
local DeathService = require(script.Parent.Parent.DeathService)
local Horde = require(script.Parent.Horde)
local Util = require(script.Parent.Util)
local Cue = require(script.Parent.Cue)

local Home = {}

function Home.create(ctx: any, def: any)
	local cfg = Config.get("Works").Home
	local running = false
	local mother = Util.find(def.mother)
	local horse = Util.find(def.horse)
	local horde: Horde.Horde? = nil
	local connection: RBXScriptConnection? = nil
	local steps = 0

	-- how near the nearest living player is to her
	local function nearest(at: Vector3): number
		local best = math.huge
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and DeathService.isAlive(player) then
				best = math.min(best, (root.Position - at).Magnitude)
			end
		end
		return best
	end

	local function wake()
		steps = 3
		ctx.progress(3, 3)
		local passage = AreaService.passageOf(ctx.area)
		task.wait(cfg.Quiet)
		if not running then
			return
		end
		-- the bells, from the keep: three strokes
		task.spawn(function()
			for _ = 1, 3 do
				Cue.play(Vector3.new(0, 60, passage.Z - 150), cfg.Bell)
				task.wait(2.2)
			end
		end)
		ctx.note("The bells. The houses are waking.", 4)
		ctx.hint("The gate is going up. Get to it")
		local began = os.clock()
		local sent = 0
		local clanked = 0
		while running do
			local t = os.clock() - began
			AreaService.setOpenFraction(ctx.area, math.clamp(t / cfg.Rise, 0, 1))
			if t > clanked then
				clanked = t + 4
				Cue.play(Vector3.new(passage.X, 14, passage.Z), cfg.Gate)
			end
			for i, s in cfg.Surges do
				if i > sent and t >= s.at then
					sent = i;
					(horde :: Horde.Horde).send(s.groups, cfg.Between)
				end
			end
			if t >= cfg.Rise then
				break
			end
			task.wait(0.15)
		end
		if running then
			ctx.hint(nil)
			ctx.done()
		end
	end

	local function gone()
		steps = 1
		ctx.progress(1, 3)
		if mother then
			mother:SetAttribute("GoneAt", Workspace:GetServerTimeNow())
		end
		ctx.hint(nil)
		ctx.note("\"You came home.\"", 3.5)
		task.wait(3.6)
		if not running then
			return
		end
		ctx.hint("There is something on the bed")
		local at = if horse then Util.position(horse) else (Util.position(mother :: Instance) + Vector3.new(8, 0, 0))
		local prompt = Util.prompt(ctx.folder, at + Vector3.new(0, 0.6, 0), "WoodenHorse", "Take the wooden horse", "A child's toy", cfg.TakeHold, 9)
		connection = prompt.Triggered:Connect(function()
			if steps ~= 1 or not running then
				return
			end
			steps = 2
			ctx.progress(2, 3)
			prompt.Enabled = false
			if horse then
				for _, d in horse:GetDescendants() do
					if d:IsA("BasePart") then
						d.Transparency = 1
					end
				end
			end
			ctx.hint(nil)
			ctx.note("Your father carved it. This was your bed.", 4.5)
			wake()
		end)
	end

	return {
		start = function()
			if not (mother and mother:IsA("Model")) then
				ctx.warn("home: nobody at " .. tostring(def.mother))
				ctx.done()
				return
			end
			running = true
			horde = Horde.new(ctx.area, ctx.warn)
			mother:SetAttribute("Sings", true)
			ctx.hint("Somebody is humming. Follow the voice")
			task.spawn(function()
				local at = mother:GetPivot().Position
				while running and nearest(at) > cfg.Near do
					task.wait(0.15)
				end
				if running then
					gone()
				end
			end)
		end,

		stop = function()
			running = false
			if connection then
				connection:Disconnect()
			end
			if horde then
				horde.stop()
			end
			if mother then
				mother:SetAttribute("Sings", false)
			end
		end,

		progress = function(): (number, number)
			return steps, 3
		end,
	}
end

return Home
