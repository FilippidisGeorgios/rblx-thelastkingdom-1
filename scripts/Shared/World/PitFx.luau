--!strict
--[[
	PitFx (2026-12-31)
	What flies about in the Great Pit (docs/systems/GreatPit.md): the dust that timber and stone throw up, the pieces a stone goes to,
	the sparks of a fuse and of wheels, and the blast that opens the tunnel. Each screen draws it for itself; nothing of it is sent, and
	nothing of it decides anything.

	    PitFx.dust(at, size)               a puff that rolls outward over the ground (1: a man falls; 6: the bridge; 12: the blast)
	    PitFx.chips(at, count, size, out)  pieces of grey stone, thrown `out` studs a second
	    PitFx.burst(at)                    the powder
	    local s = PitFx.sparks(part, at?)  sparks for as long as `s.rate(n)` is more than 0; s.put(at), s.gone()

	Everything comes from a small pool. Location: ReplicatedStorage.Shared.World.PitFx (called by the clients only).
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local PitFx = {}

local SOFT = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local POOL = 10
local MOST_CHIPS = 90 -- in the air at once
local FALLS = 96 -- studs a second, each second

-- the earth of this place, and its rock
local EARTH = Color3.fromRGB(116, 100, 82)
local ROCK = { Color3.fromRGB(126, 124, 119), Color3.fromRGB(104, 103, 100), Color3.fromRGB(88, 87, 85) }
local FIRE = Color3.fromRGB(255, 176, 92)

local function keys(...: { number }): NumberSequence
	local list = {}
	for i, k in { ... } do
		list[i] = NumberSequenceKeypoint.new(k[1], k[2], k[3] or 0)
	end
	return NumberSequence.new(list)
end

local folder: Folder? = nil
local spots: { Part } = {}
local turn = 0

local function home(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = "TLK_PitFx"
	made.Parent = Workspace
	folder = made
	table.clear(spots)
	return made
end

local function unseen(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.Parent = home()
	return p
end

local function emitter(parent: Instance, name: string, set: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Rate = 0
	for key, value in set do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

-- one of the places dust comes from
local function spot(at: Vector3): Part
	home()
	turn = turn % POOL + 1
	local have: Part? = spots[turn]
	local p: Part
	if have and have.Parent then
		p = have
	else
		p = unseen("Dust" .. turn)
		spots[turn] = p
		-- low, outward over the ground
		emitter(p, "Low", {
			Texture = SOFT,
			Color = ColorSequence.new(EARTH),
			SpreadAngle = Vector2.new(82, 82),
			EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-24, 24),
			LightInfluence = 1,
		})
		-- and a slower cloud that rises
		emitter(p, "High", {
			Texture = SOFT,
			Color = ColorSequence.new(EARTH:Lerp(Color3.new(0.5, 0.5, 0.5), 0.35)),
			SpreadAngle = Vector2.new(34, 34),
			EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-14, 14),
			LightInfluence = 1,
		})
	end
	p.CFrame = CFrame.new(at)
	return p
end

function PitFx.dust(at: Vector3, size: number)
	local p = spot(at)
	local k = math.sqrt(size)
	local low, high = p:FindFirstChild("Low") :: ParticleEmitter, p:FindFirstChild("High") :: ParticleEmitter
	low.Size = keys({ 0, 0.9 * k }, { 0.3, 2.6 * k, 0.6 * k }, { 1, 4.6 * k, k })
	low.Transparency = keys({ 0, 0.55 }, { 0.25, 0.68 }, { 1, 1 })
	low.Lifetime = NumberRange.new(0.8 + 0.25 * k, 1.4 + 0.55 * k)
	low.Speed = NumberRange.new(4 * k, 11 * k)
	low.Drag = 3
	low.Acceleration = Vector3.new(0, -1.5, 0)
	low:Emit(math.floor(math.clamp(9 * k, 7, 34)))
	high.Size = keys({ 0, 1.2 * k }, { 1, 7 * k, 1.5 * k })
	high.Transparency = keys({ 0, 0.7 }, { 0.3, 0.8 }, { 1, 1 })
	high.Lifetime = NumberRange.new(1.4 + 0.5 * k, 2.4 + k)
	high.Speed = NumberRange.new(1.5 * k, 5 * k)
	high.Drag = 1.6
	high.Acceleration = Vector3.new(0, 0.6, 0)
	high:Emit(math.floor(math.clamp(4 * k, 3, 16)))
end

--==========================================================================
-- Pieces of stone
--==========================================================================
type Chip = { part: BasePart, v: Vector3, spin: Vector3, floor: number, ends: number, size: number }
local chips: { Chip } = {}
local loop: RBXScriptConnection? = nil

local function stepChips(dt: number)
	local now = os.clock()
	for i = #chips, 1, -1 do
		local c = chips[i]
		local left = c.ends - now
		if left <= 0 or not c.part.Parent then
			c.part:Destroy()
			table.remove(chips, i)
			continue
		end
		c.v += Vector3.new(0, -FALLS * dt, 0)
		local p = c.part.Position + c.v * dt
		if p.Y < c.floor and c.v.Y < 0 then
			p = Vector3.new(p.X, c.floor, p.Z)
			c.v = if c.v.Y < -9 then Vector3.new(c.v.X * 0.45, -c.v.Y * 0.24, c.v.Z * 0.45) else Vector3.zero
			c.spin *= if c.v.Magnitude > 0 then 0.5 else 0
		end
		c.part.CFrame = CFrame.new(p) * c.part.CFrame.Rotation * CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt)
		if left < 0.5 then
			c.part.Size = Vector3.one * math.max(0.03, c.size * left / 0.5)
		end
	end
	if #chips == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end

function PitFx.chips(at: Vector3, count: number, size: number, out: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(at, Vector3.new(0, -60, 0), params)
	local floor = if hit then hit.Position.Y else at.Y - 60
	for i = 1, math.min(count, MOST_CHIPS - #chips) do
		local s = size * (0.35 + 0.65 * math.random())
		local p: BasePart = if i % 3 == 0 then Instance.new("WedgePart") else Instance.new("Part")
		p.Name = "Chip"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Material = Enum.Material.Slate
		p.Color = ROCK[i % #ROCK + 1]
		p.Size = Vector3.new(s, s * (0.5 + 0.5 * math.random()), s * (0.6 + 0.6 * math.random()))
		local a = math.random() * 2 * math.pi
		local way = Vector3.new(math.cos(a), 0.25 + 0.9 * math.random(), math.sin(a)).Unit
		p.CFrame = CFrame.new(at + way * size * 0.8 * math.random() + Vector3.new(0, (math.random() - 0.4) * 3, 0)) * CFrame.Angles(a, a * 2, a * 3)
		p.Parent = home()
		table.insert(chips, {
			part = p,
			v = way * out * (0.35 + 0.85 * math.random()),
			spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 22,
			floor = floor + s * 0.3,
			ends = os.clock() + 1.7 + 1.5 * math.random(),
			size = s,
		})
	end
	if #chips > 0 and not loop then
		loop = RunService.Heartbeat:Connect(stepChips)
	end
end

--==========================================================================
-- Sparks
--==========================================================================
export type Sparks = { rate: (n: number, back: Vector3?) -> (), put: (at: Vector3) -> (), gone: () -> () }

function PitFx.sparks(part: BasePart, at: Vector3?): Sparks
	local spot = at or Vector3.zero
	local a = Instance.new("Attachment")
	a.Name = "TLK_Sparks"
	a.Position = spot
	a.Parent = part
	local e = emitter(a, "Sparks", {
		Texture = SPARK,
		Color = ColorSequence.new(FIRE, Color3.fromRGB(255, 96, 32)),
		Size = keys({ 0, 0.22, 0.1 }, { 1, 0.02 }),
		Transparency = keys({ 0, 0 }, { 0.7, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.18, 0.5),
		Speed = NumberRange.new(6, 17),
		SpreadAngle = Vector2.new(42, 42),
		Acceleration = Vector3.new(0, -46, 0),
		Drag = 1,
		LightEmission = 1,
		LightInfluence = 0,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(2.2),
	})
	local on = false
	return {
		rate = function(n: number, back: Vector3?)
			local want = n > 0.5
			if want then
				e.Rate = n
				if back and back.Magnitude > 0.1 then
					a.CFrame = CFrame.lookAlong(spot, part.CFrame:VectorToObjectSpace(back.Unit)) * CFrame.Angles(-math.pi / 2, 0, 0) -- (up is where they fly)
				end
			end
			if want ~= on then
				on = want
				e.Enabled = want
			end
		end,
		put = function(where: Vector3)
			spot = where
			a.Position = where
		end,
		gone = function()
			a:Destroy()
		end,
	}
end

--==========================================================================
-- The powder
--==========================================================================
function PitFx.burst(at: Vector3)
	local p = unseen("Burst")
	p.CFrame = CFrame.new(at)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 120)
	light.Range = 60
	light.Brightness = 26
	light.Shadows = true
	light.Parent = p
	TweenService:Create(light, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0, Color = Color3.fromRGB(255, 110, 40) }):Play()
	local ball = emitter(p, "Ball", {
		Texture = SOFT,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 176)),
			ColorSequenceKeypoint.new(0.18, Color3.fromRGB(255, 150, 62)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(92, 60, 42)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(44, 40, 38)),
		}),
		Size = keys({ 0, 3, 1 }, { 0.3, 11, 3 }, { 1, 17, 4 }),
		Transparency = keys({ 0, 0.1 }, { 0.35, 0.45 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.8, 2),
		Speed = NumberRange.new(14, 46),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-50, 50),
		Drag = 4,
		LightEmission = 0.5,
		LightInfluence = 0.4,
	})
	ball:Emit(36)
	local sparks = emitter(p, "Sparks", {
		Texture = SPARK,
		Color = ColorSequence.new(FIRE, Color3.fromRGB(255, 80, 24)),
		Size = keys({ 0, 0.5, 0.25 }, { 1, 0.05 }),
		Lifetime = NumberRange.new(0.6, 1.7),
		Speed = NumberRange.new(30, 95),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -52, 0),
		Drag = 1.4,
		LightEmission = 1,
		LightInfluence = 0,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(2.6),
	})
	sparks:Emit(80)
	PitFx.dust(at + Vector3.new(0, -2, 0), 14)
	PitFx.chips(at, 46, 2.1, 62)
	task.delay(4, function()
		p:Destroy()
	end)
end

return PitFx
