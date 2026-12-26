--!strict
--[[
	Guard
	What a raised shield does to a blow, without the world (configs/Shield.Guard). Pure, so it can be tested.

	Location: ServerScriptService.Server.Domain.Guard
]]

local Guard = {}

export type Rules = { Arc: number, Absorb: number, CostPerDamage: number, CostLeast: number }

--[[
	Does the blow come from where the shield is? `facing` is the way the body looks, `toward` the way from the body to whoever
	strikes; both are taken along the ground. Somebody standing on the very same spot is in front.
]]
function Guard.covers(rules: Rules, facing: Vector3, toward: Vector3): boolean
	local f = Vector3.new(facing.X, 0, facing.Z)
	local t = Vector3.new(toward.X, 0, toward.Z)
	if f.Magnitude < 1e-3 or t.Magnitude < 1e-3 then
		return true
	end
	return f.Unit:Dot(t.Unit) >= math.cos(math.rad(rules.Arc / 2))
end

--[[
	A blow of `amount` on a shield held by somebody with `breath` seconds in the bar. Returns what comes through, what it
	costs, and whether the guard broke. A guard that breaks still takes its share for as much breath as there was.
]]
function Guard.take(rules: Rules, amount: number, breath: number): (number, number, boolean)
	if amount <= 0 then
		return 0, 0, false
	end
	local cost = math.max(rules.CostLeast, amount * rules.CostPerDamage)
	if cost <= breath + 1e-6 then
		return amount * (1 - rules.Absorb), cost, false
	end
	local share = math.clamp(breath / cost, 0, 1)
	return amount * (1 - rules.Absorb * share), math.max(0, breath), true
end

return Guard
