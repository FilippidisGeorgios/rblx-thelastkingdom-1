--!strict
--[[
	LampFx (2026-12-31)
	The light of the Overseer's lamp, as a screen draws it (docs/systems/GreatPit.md): a standing fan as wide as the rule says
	(configs/Pit.Lamp.Half, Up, Down: what it lights turns to stone, so what is seen must be what is so), planes of it in the mist, and
	the light round the lamp when it hangs over somebody. After the blast all of it goes red.

	    local light = LampFx.new(P, planes)
	    light.set(pose, dt, shadows)     at every picture (Lamp.Pose)
	    light.gone()

	Four round cones one over the other make the fan: a cone of 46 degrees every 26 is between 18 and 23 degrees wide on each side,
	where the rule says 19. The light does not sway with the lamp on its chain: the rule does not either.

	Location: ReplicatedStorage.Shared.World.LampFx (called by the clients only).
]]

local Workspace = game:GetService("Workspace")

local LampFx = {}

local CONES = { 20, -6, -32, -58 } -- degrees up
local WIDE = 46
local BRIGHT = 60 -- (tried in Studio, 31 Dec: at 118 studs a wall is still plainly lit)
local FAR = 120 -- the farthest a light of Roblox goes
local NEAR_BRIGHT, NEAR_RANGE = 7, 40
local EASE = 7 -- how fast the fan goes out and the near light comes, and back
local BLUSH = 2.4 -- how fast it turns red

-- the planes in the air
local PLANE = { From = 1.6, To = 112, Sinks = 9, Thin = 3.2, Wide = 74, Spread = 16.5 }
local HAZE = Color3.fromRGB(150, 176, 170)
local RED = Color3.fromRGB(226, 58, 34)
local RED_HAZE = Color3.fromRGB(176, 46, 30)

export type Light = {
	set: (pose: any, dt: number, shadows: boolean) -> (),
	gone: () -> (),
	part: Part,
}

function LampFx.new(P: any, planes: number): Light
	local pale: Color3 = P.Lamp.Colour
	local part = Instance.new("Part")
	part.Name = "TLK_LampLight"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Parent = Workspace

	local cones: { SpotLight } = {}
	for i, up in CONES do
		local a = Instance.new("Attachment")
		a.Name = "Cone" .. i
		a.CFrame = CFrame.Angles(math.rad(up), 0, 0)
		a.Parent = part
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Angle = WIDE
		s.Range = FAR
		s.Brightness = 0
		s.Color = pale
		s.Shadows = false
		s.Enabled = false
		s.Parent = a
		cones[i] = s
	end

	-- upright planes from the lamp outward, side by side over the width of the fan
	local beams: { Beam } = {}
	local upright = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.new(0, 1, 0))
	for i = 1, planes do
		local yaw = if planes > 1 then -PLANE.Spread + 2 * PLANE.Spread * (i - 1) / (planes - 1) else 0
		local dir = CFrame.Angles(0, math.rad(yaw), 0)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "PlaneFrom" .. i, "PlaneTo" .. i
		a0.CFrame = dir * CFrame.new(0, 0, -PLANE.From) * upright
		a1.CFrame = dir * CFrame.new(0, -PLANE.Sinks, -PLANE.To) * upright
		a0.Parent, a1.Parent = part, part
		local b = Instance.new("Beam")
		b.Name = "Plane" .. i
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = false
		b.Segments = 1
		b.CurveSize0, b.CurveSize1 = 0, 0
		b.Width0, b.Width1 = PLANE.Thin, PLANE.Wide
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = ColorSequence.new(HAZE)
		b.Enabled = false
		b.Parent = part
		beams[i] = b
	end
	-- (many planes are each thinner: together they are as thick as five were in the trial)
	local thin = math.clamp(5 / math.max(planes, 1), 0.4, 1.6)

	local round = Instance.new("PointLight")
	round.Name = "Round"
	round.Range = NEAR_RANGE
	round.Brightness = 0
	round.Color = pale
	round.Shadows = false
	round.Enabled = false
	round.Parent = part

	local fan, near, red = 0, 0, 0
	local drawn = -1

	local light = { part = part } :: Light
	function light.set(pose: any, dt: number, shadows: boolean)
		local e = 1 - math.exp(-EASE * dt)
		fan += ((if pose.fan then 1 else 0) - fan) * e
		near += ((if pose.near then 1 else 0) - near) * e
		red += ((if pose.red then 1 else 0) - red) * (1 - math.exp(-BLUSH * dt))
		part.CFrame = CFrame.lookAlong(pose.lamp, Vector3.new(math.cos(pose.beam), 0, math.sin(pose.beam)))
		-- a flame of its own kind: it is never quite still
		local n = os.clock()
		local alive = 1 + 0.05 * math.noise(n * 3.1, 7) + 0.04 * math.noise(n * 11, 3)
		local colour = pale:Lerp(RED, red)
		local on = fan > 0.02
		for i, s in cones do
			s.Enabled = on
			if on then
				s.Brightness = BRIGHT * fan * alive
				s.Color = colour
				s.Shadows = shadows and i ~= 1 -- (upward there is only the rim)
			end
		end
		if math.abs(fan - drawn) > 0.01 or (red > 0.01 and red < 0.99) then
			drawn = fan
			local haze = HAZE:Lerp(RED_HAZE, red)
			local function t(x: number): number
				return 1 - (1 - x) * thin * fan
			end
			local see = NumberSequence.new({
				NumberSequenceKeypoint.new(0, t(0.84)),
				NumberSequenceKeypoint.new(0.3, t(0.93)),
				NumberSequenceKeypoint.new(1, 1),
			})
			for _, b in beams do
				b.Enabled = on
				b.Transparency = see
				b.Color = ColorSequence.new(haze)
			end
		end
		round.Enabled = near > 0.02
		round.Brightness = NEAR_BRIGHT * near * alive
		round.Color = colour
		round.Shadows = shadows
	end
	function light.gone()
		part:Destroy()
	end
	return light
end

return LampFx
