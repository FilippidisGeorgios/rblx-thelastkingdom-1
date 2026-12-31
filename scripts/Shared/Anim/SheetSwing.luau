--!strict
--[[
	SheetSwing (2026-12-31)
	A sheet on a line, as arithmetic: a pendulum as long as it hangs. Who goes by close to it pushes its foot away; the gust of the Pest
	House throws it out and it comes back in its own time (docs/systems/PestHouse.md).

	One angle for each sheet, about its line: more than 0 is toward the side it looks to (the -Z of its CFrame). Pure: no Instance is
	touched. Drawn by Controllers/LinenController; the numbers are configs/PestHouse.Linen.

	Location: ReplicatedStorage.Shared.Anim.SheetSwing
]]

local SheetSwing = {}

export type Swing = { a: number, v: number, seed: number }

local MOST = math.rad(70) -- further out than this no sheet goes on its line
local STILL_A, STILL_V = math.rad(0.05), math.rad(0.2)

function SheetSwing.new(seed: number): Swing
	return { a = 0, v = 0, seed = seed }
end

--[[
	How far out somebody holds it who goes by: `off`, how far before the cloth he is (less than 0: behind it), `aside`, how far beyond its
	edge (0: beside it), `speed`, how fast he goes. Who stands beside it does not move it.
]]
function SheetSwing.touch(off: number, aside: number, speed: number, rules: any): number
	local far = math.sqrt(off * off + aside * aside)
	if far >= rules.Reach then
		return 0
	end
	return (if off >= 0 then -1 else 1) * math.rad(rules.Degrees) * (1 - far / rules.Reach) * math.min(1, speed / rules.Full)
end

--[[
	What the wind does to it `since` seconds after it came in (less than 0: there is none): thrown far out at first, then less and less, and
	a little of it is left. No two sheets at the same moment.
]]
function SheetSwing.wind(since: number, seed: number, rules: any): number
	if since < 0 then
		return 0
	end
	local rises = math.min(1, since / 0.35)
	local blow = math.exp(-since * 3 / rules.Seconds)
	local gusts = 0.6 + 0.8 * math.noise(since * 1.6, seed * 7.31)
	return rises * (math.rad(rules.Degrees) * blow + math.rad(rules.Left)) * gusts
end

-- One moment on, toward `goal`. False: it hangs still where it is to hang.
function SheetSwing.step(s: Swing, dt: number, goal: number, rules: any): boolean
	local w = 2 * math.pi * rules.Rate
	local left = math.min(dt, 0.2)
	while left > 0 do
		local tick = math.min(left, 1 / 40)
		left -= tick
		s.v += ((goal - s.a) * w * w - 2 * rules.Calm * w * s.v) * tick
		s.a = math.clamp(s.a + s.v * tick, -MOST, MOST)
	end
	if goal == 0 and math.abs(s.a) < STILL_A and math.abs(s.v) < STILL_V then
		s.a, s.v = 0, 0
		return false
	end
	return true
end

return SheetSwing
