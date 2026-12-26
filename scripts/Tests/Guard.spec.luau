--!strict
-- The raised shield (Server/Domain/Guard, configs/Shield): which way it covers, what comes through, what it costs.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Guard = require(ServerScriptService.Server.Domain.Guard)
local Config = require(ReplicatedStorage.Shared.Config)
local Stamina = require(ReplicatedStorage.Shared.Stamina)

local RULES = { Arc = 150, Absorb = 0.8, CostPerDamage = 0.05, CostLeast = 0.4 }
local V = Vector3.new

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function(t: any)
	t.test("the shield covers the front, not the back, and height does not matter", function()
		local ahead = V(0, 0, -1)
		assert(Guard.covers(RULES, ahead, V(0, 0, -5)), "straight ahead")
		assert(Guard.covers(RULES, ahead, V(4, 9, -4)), "ahead to the right, from above")
		assert(not Guard.covers(RULES, ahead, V(0, 0, 5)), "behind")
		assert(not Guard.covers(RULES, ahead, V(5, 0, 0.5)), "from the side")
		-- 75 degrees to each side of 150
		assert(Guard.covers(RULES, ahead, V(math.sin(math.rad(74)), 0, -math.cos(math.rad(74)))), "just inside")
		assert(not Guard.covers(RULES, ahead, V(math.sin(math.rad(76)), 0, -math.cos(math.rad(76)))), "just outside")
		assert(Guard.covers(RULES, ahead, V(0, 3, 0)), "right on top of it")
	end)

	t.test("a blow that the breath can pay: its share comes through", function()
		local through, cost, broken = Guard.take(RULES, 20, 6)
		assert(near(through, 4), ("through %.3f"):format(through))
		assert(near(cost, 1), ("cost %.3f"):format(cost))
		assert(not broken, "it holds")
		local _, least = Guard.take(RULES, 1, 6)
		assert(near(least, 0.4), "no blow is free")
	end)

	t.test("a blow it cannot pay breaks the guard and more comes through", function()
		local through, cost, broken = Guard.take(RULES, 40, 1)
		assert(broken, "broken")
		assert(near(cost, 1), "all there was")
		assert(near(through, 40 * (1 - 0.8 * 0.5)), ("through %.3f"):format(through))
		local all = Guard.take(RULES, 40, 0)
		assert(near(all, 40), "nothing left: the whole blow")
	end)

	t.test("breath is spent even when there is too little of it", function()
		local s = Stamina.new({ Max = 6, RefillSeconds = 15, RefillDelay = 1 })
		assert(Stamina.spend(s, 4, 0) and near(s.value, 2), "paid")
		assert(not Stamina.spend(s, 4, 1) and near(s.value, 0), "not paid, and empty")
		assert(s.lastUse == 1, "and it waits before it fills")
	end)

	t.test("the numbers in configs/Shield are a shield's", function()
		local g = Config.get("Shield").Guard
		assert(g.Absorb > 0.5 and g.Absorb < 1, "it takes most of a blow, never all of it")
		assert(g.Arc >= 90 and g.Arc < 200, "it covers the front")
		assert(g.SpeedMult < 1, "nobody runs behind it")
		-- a full bar holds several ordinary blows, and not a whole fight
		local max = Config.get("Movement").Stamina.Max
		local blows = max / math.max(g.CostLeast, 12 * g.CostPerDamage)
		assert(blows >= 4 and blows <= 14, ("%.1f blows of 12 on a full bar"):format(blows))
	end)
end
