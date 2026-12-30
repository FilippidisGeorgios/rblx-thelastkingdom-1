--!strict
--[[
	FlameBend
	How a flame of the Pest House leans (docs/systems/PestHouse.md): away from her, the more the nearer she is, and when she is very near it
	trembles. The one compass there is, and nobody is ever told so in words. Plain reckoning; Controllers/FlameController draws by it.

	A FLAME IS A FEW PIECES one on the other, from the foot to the tip. A flame in a draught does not tip over like a stick: its foot stands
	almost upright and the tip lies almost flat. So each piece leans a little more than the one below, and the line from foot to tip leans
	as far as `degrees` says.

	The numbers are configs/PestHouse.Lean.

	Location: ReplicatedStorage.Shared.Anim.FlameBend (pure; scripts/Tests/Torch.spec).
]]

export type Rules = { From: number, To: number, Most: number, Shiver: number, Shake: number, Quick: number }

local FlameBend = {}

local FOOT, TIP = 0.5, 1.5 -- how far the lowest and the highest piece lean, in parts of the whole

-- How far a flame leans, in degrees, when she is `far` studs from it.
function FlameBend.degrees(far: number, rules: Rules): number
	return rules.Most * math.clamp((rules.From - far) / (rules.From - rules.To), 0, 1)
end

-- How much it trembles: 0 to 1.
function FlameBend.shiver(far: number, rules: Rules): number
	return math.clamp(1 - far / rules.Shiver, 0, 1)
end

--[[
	The trembling itself, in degrees: along the lean, and across it. Three waves that never meet, so that it is no swing; `seed` keeps two
	flames apart.
]]
function FlameBend.shake(now: number, seed: number, share: number, rules: Rules): (number, number)
	if share <= 0 then
		return 0, 0
	end
	local t = now + seed * 7.31
	local along = math.sin(t * 23.1) * 0.5 + math.sin(t * 37.7 + 1.3) * 0.32 + math.sin(t * 11.9 + 0.4) * 0.18
	local across = math.sin(t * 19.3 + 2.1) * 0.5 + math.sin(t * 31.1 + 0.7) * 0.3 + math.sin(t * 9.7) * 0.2
	return along * rules.Shake * share, across * rules.Shake * share * 0.8
end

-- A quiet flame is never quite still: a slow breath of a degree or two each way.
function FlameBend.breath(now: number, seed: number): (number, number)
	local t = now + seed * 3.7
	return math.sin(t * 2.3) * 1.6 + math.sin(t * 5.9 + 1) * 0.9, math.sin(t * 1.9 + 2) * 1.6 + math.sin(t * 4.7) * 0.8
end

--[[
	The pieces of a flame `high` studs high that leans `degrees`: for each one how far out its middle is (along the lean), how high, and how
	far it is tipped (degrees). `shares`: how much of the height each piece has, from the foot up.
]]
function FlameBend.pieces(shares: { number }, high: number, degrees: number, out: { { number } }?): { { number } }
	local made = out or {}
	local n = #shares
	local x, y = 0, 0
	for i, share in shares do
		local tip = degrees * (if n > 1 then FOOT + (TIP - FOOT) * (i - 1) / (n - 1) else 1)
		local a = math.rad(tip)
		local long = high * share
		local dx, dy = math.sin(a) * long, math.cos(a) * long
		local row = made[i]
		if not row then
			row = { 0, 0, 0 }
			made[i] = row
		end
		row[1], row[2], row[3] = x + dx / 2, y + dy / 2, tip
		x += dx
		y += dy
	end
	return made
end

return FlameBend
