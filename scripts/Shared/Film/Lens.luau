--!strict
--[[
	Lens (2026-12-28)
	The camera of our films (docs/systems/Films.md): where it stands at a moment of a shot, what it looks at, how wide it
	sees, and the hand that holds it.

	A shot's way is a list of keys { share = 0..1, eye, aim, fov, roll }. The camera goes through every key in one curve (no
	corners, no stops on the way), at the pace its `ease` says. Two keys are a straight line.

	Location: ReplicatedStorage.Shared.Film.Lens. Pure: no services, nothing of the world is touched.
]]

local Lens = {}

export type Key = { share: number, eye: Vector3, aim: Vector3, fov: number, roll: number? }

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

--[[
	The pace of a shot. "both" starts and stops softly; "in" starts softly and is still moving at the cut; "out" is already
	moving and comes to rest; "none" is even; "float" never quite stops and never quite hurries (the usual one: a shot that
	stands still at either end looks like a photograph).
]]
Lens.EASE = {
	none = function(x: number): number
		return x
	end,
	both = smooth,
	["in"] = function(x: number): number
		return x * x
	end,
	out = function(x: number): number
		return 1 - (1 - x) * (1 - x)
	end,
	float = function(x: number): number
		return smooth(x) * 0.6 + x * 0.4
	end,
} :: { [string]: (number) -> number }

function Lens.ease(kind: string?, x: number): number
	return (Lens.EASE[kind or "float"] or Lens.EASE.float)(math.clamp(x, 0, 1))
end

-- One value of the keys (a number or a Vector3) at share `k` between key i and the next: a cubic that leaves and arrives in the
-- direction of its neighbours.
local function curve(keys: { any }, name: string, i: number, k: number): any
	local a, b = keys[i], keys[i + 1]
	local p, q = a[name], b[name]
	local span = b.share - a.share
	local function slope(at: number): any
		local before, after = keys[math.max(1, at - 1)], keys[math.min(#keys, at + 1)]
		return (after[name] - before[name]) / math.max(1e-4, after.share - before.share)
	end
	local m, n = slope(i) * span, slope(i + 1) * span
	local k2, k3 = k * k, k * k * k
	return p * (2 * k3 - 3 * k2 + 1) + m * (k3 - 2 * k2 + k) + q * (3 * k2 - 2 * k3) + n * (k3 - k2)
end

-- Where the camera is at share `x` (already eased): eye, aim, fov, roll in degrees.
function Lens.path(keys: { any }, x: number): (Vector3, Vector3, number, number)
	local last = keys[#keys]
	if #keys == 1 or x <= keys[1].share then
		local k = keys[1]
		return k.eye, k.aim, k.fov, k.roll or 0
	elseif x >= last.share then
		return last.eye, last.aim, last.fov, last.roll or 0
	end
	local i = 1
	while i < #keys - 1 and x > keys[i + 1].share do
		i += 1
	end
	local k = (x - keys[i].share) / math.max(1e-4, keys[i + 1].share - keys[i].share)
	local a, b = keys[i].roll or 0, keys[i + 1].roll or 0
	return curve(keys, "eye", i, k), curve(keys, "aim", i, k), keys[i].fov + (keys[i + 1].fov - keys[i].fov) * smooth(k), a + (b - a) * smooth(k)
end

--[[
	The hand that holds it: a slow breath, a small unrest over it, and nothing at all at `amount` 0. Degrees are small on
	purpose (0.5 is a hand, 1.5 a man running): it must be felt and not seen.
]]
function Lens.hand(t: number, amount: number, seed: number?): CFrame
	if amount <= 0 then
		return CFrame.identity
	end
	local s = seed or 0
	local function n(rate: number, at: number): number
		return math.noise(t * rate, at + s) + 0.35 * math.noise(t * rate * 2.7, at + s + 31)
	end
	return CFrame.Angles(math.rad(amount * 0.7 * n(0.55, 1.3)), math.rad(amount * 0.8 * n(0.48, 7.1)), math.rad(amount * 0.45 * n(0.35, 4.7)))
end

--[[
	The engine keeps what is seen up and down, and cuts the sides: on a screen narrower than 16:9 the people at the edges of a
	picture would be gone. `broad` is how much narrower it is (Lens.broad): the lens opens by as much, and the sides are there.
]]
Lens.WIDE = 16 / 9
function Lens.broad(size: Vector2): number
	return math.clamp(Lens.WIDE / math.max(0.1, size.X / math.max(1, size.Y)), 1, 1.6)
end
function Lens.open(fov: number, broad: number): number
	return if broad <= 1 then fov else math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) * broad))
end

return Lens
