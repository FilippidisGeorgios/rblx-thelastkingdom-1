--!strict
--[[
	Springs (2026-12-25)
	The few small things every body that is worked out live needs: a number that eases to where it should be, a hand that is
	carried there, a smooth 0..1, and a hand's frame said by where its fingers point and where its palm looks.
	Used by ScribeMotion and CaptiveMotion.

	Location: ReplicatedStorage.Shared.Anim.Springs. Pure: numbers in, numbers out.
]]

local Springs = {}

export type Hand = { cf: CFrame, vel: Vector3, stiff: number }
export type Num = { x: number, v: number }

function Springs.num(x: number?): Num
	return { x = x or 0, v = 0 }
end

-- The house's critically damped spring, solved exactly, so a slow frame cannot blow it up.
function Springs.ease(s: Num, target: number, w: number, dt: number): number
	local e = math.exp(-w * dt)
	local d = s.x - target
	local k = (s.v + w * d) * dt
	s.v = (s.v - w * k) * e
	s.x = target + (d + k) * e
	return s.x
end

function Springs.carry(h: Hand, target: CFrame, dt: number)
	local w = h.stiff
	local e = math.exp(-w * dt)
	local d = h.cf.Position - target.Position
	local k = (h.vel + d * w) * dt
	h.vel = (h.vel - k * w) * e
	h.cf = CFrame.new(target.Position + (d + k) * e) * h.cf.Rotation:Lerp(target.Rotation, 1 - math.exp(-math.min(w, 16) * 0.62 * dt))
end

-- 0..1 with no start and no stop to be seen
function Springs.smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (6 * x - 15) + 10)
end

-- a hand by its fingers and its palm (directions in whatever space `at` is in)
function Springs.hand(at: Vector3, fingers: Vector3, palm: Vector3): CFrame
	local y = -fingers.Unit
	local z = (palm - y * palm:Dot(y)).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

return Springs
