--!strict
--[[
	LakeFx (2026-12-30)
	What the water of the Drowned Yards does where something moves it (docs/systems/DrownedYards.md): rings that go outward on it,
	drops and spray where something falls in, a wall of water that goes over a ledge, and the wake of what swims. Roblox's water
	itself takes no notice of anything, so all of it is drawn here, by each screen for itself: nothing of it is sent, and nothing
	of it decides anything.

	    LakeFx.ring(at, size)                  one ring (a stroke of somebody's arm, a drop)
	    LakeFx.splash(at, size, own?)          something falls in: 0.4 an arrow, 1 a body, 2.4 it takes somebody (`own`: the eyes
	                                           that see it are in it, or beside it: no spray before them, only drops and rings)
	    LakeFx.wave(at, toward, wide)          a wall of water goes over a ledge, `toward` there
	    local w = LakeFx.wake()                the wake of one swimmer, and the hill of water over its back:
	    w.at(point, dir, strength)             at every picture; strength 0..1 (0: nothing)
	    w.gone()

	Everything lies flat on the water at the height that is given. A small pool of emitters is used again and again.

	Location: ReplicatedStorage.Shared.World.LakeFx (called by the clients only).
]]

local Workspace = game:GetService("Workspace")

local LakeFx = {}

local POOL = 14
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local SOFT = "rbxasset://textures/particles/smoke_main.dds"

-- the water is black, and what is thrown up from it is grey: moonlight in drops
-- (darker than one would think: beside a fire they take its light many times over, and a splash there was a white wall)
local FOAM = Color3.fromRGB(142, 156, 166)
local SPRAY = Color3.fromRGB(112, 126, 136)
-- the hill of water over whoever swims just under it (`OVER`: so far it stands out of the lake)
local HILL = Color3.fromRGB(6, 9, 13)
local HILL_STEEP = 9 -- degrees: looked at from steeper than this it begins to go, at twice as steep it is gone
local HILL_CLEAR = 0.45 -- (solid it is a black hole in the lake wherever a fire lights the water)
local HILL_SIZE = Vector3.new(4.6, 1.7, 9)
local HILL_OVER = 0.5

type Spot = { at: Attachment, ring: ParticleEmitter, drops: ParticleEmitter, mist: ParticleEmitter, foam: ParticleEmitter }

local folder: Folder? = nil
local spots: { Spot } = {}
local nextSpot = 0

local function keys(...: { number }): NumberSequence
	local list = {}
	for i, k in { ... } do
		list[i] = NumberSequenceKeypoint.new(k[1], k[2], k[3] or 0)
	end
	return NumberSequence.new(list)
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

local function home(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = "TLK_LakeFx"
	made.Parent = Workspace
	folder = made
	table.clear(spots)
	return made
end

-- An unseen part that carries attachments.
local function carrier(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.Parent = home()
	return p
end

-- a ring that lies on the water and goes outward
local function ringEmitter(parent: Instance): ParticleEmitter
	return emitter(parent, "Ring", {
		Texture = RING,
		Color = ColorSequence.new(FOAM),
		Size = keys({ 0, 0.12 }, { 0.3, 0.55 }, { 1, 1 }),
		Transparency = keys({ 0, 0.5 }, { 0.25, 0.62 }, { 1, 1 }),
		Lifetime = NumberRange.new(1.1, 1.5),
		Speed = NumberRange.new(0.01),
		SpreadAngle = Vector2.zero,
		EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Rotation = NumberRange.new(0, 360),
		LightInfluence = 0.85,
		LightEmission = 0.12,
		ZOffset = 0.05,
	})
end

local function make(i: number): Spot
	local p = carrier("Spot" .. i)
	local at = Instance.new("Attachment")
	at.Name = "At"
	at.Parent = p
	return {
		at = at,
		ring = ringEmitter(at),
		drops = emitter(at, "Drops", {
			Texture = SOFT,
			Color = ColorSequence.new(FOAM),
			Size = keys({ 0, 0.34, 0.14 }, { 1, 0.1, 0.05 }),
			Squash = NumberSequence.new(1.5),
			Transparency = keys({ 0, 0.25 }, { 0.7, 0.45 }, { 1, 1 }),
			Lifetime = NumberRange.new(0.4, 0.95),
			SpreadAngle = Vector2.new(26, 26),
			EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Acceleration = Vector3.new(0, -46, 0),
			LightInfluence = 0.85,
			LightEmission = 0.1,
		}),
		mist = emitter(at, "Mist", {
			Texture = SOFT,
			Color = ColorSequence.new(SPRAY),
			Transparency = keys({ 0, 0.72 }, { 0.4, 0.84 }, { 1, 1 }),
			Lifetime = NumberRange.new(0.6, 1.25),
			SpreadAngle = Vector2.new(48, 48),
			EmissionDirection = Enum.NormalId.Top,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30),
			Drag = 3.4,
			Acceleration = Vector3.new(0, -5, 0),
			LightInfluence = 1,
		}),
		-- what stays on the water where it was: a few flat grey flecks
		foam = emitter(at, "Foam", {
			Texture = SOFT,
			Color = ColorSequence.new(FOAM),
			Transparency = keys({ 0, 0.74 }, { 0.5, 0.86 }, { 1, 1 }),
			Lifetime = NumberRange.new(1.4, 2.6),
			Speed = NumberRange.new(0.01, 0.4),
			SpreadAngle = Vector2.new(4, 4),
			EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			Rotation = NumberRange.new(0, 360),
			LightInfluence = 0.9,
			LightEmission = 0.05,
			ZOffset = 0.03,
		}),
	}
end

local function take(at: Vector3): Spot
	home()
	nextSpot = nextSpot % POOL + 1
	local old = spots[nextSpot]
	local s: Spot = if old and old.at.Parent then old else make(nextSpot)
	spots[nextSpot] = s
	;(s.at.Parent :: BasePart).CFrame = CFrame.new(at)
	return s
end

function LakeFx.ring(at: Vector3, size: number)
	local s = take(at + Vector3.new(0, 0.06, 0))
	s.ring.Size = keys({ 0, 0.5 * size }, { 0.3, 3 * size }, { 1, 5.5 * size })
	s.ring:Emit(1)
end

function LakeFx.splash(at: Vector3, size: number, own: boolean?)
	local s = take(at + Vector3.new(0, 0.06, 0))
	local k = math.sqrt(size)
	s.ring.Size = keys({ 0, 0.8 * size }, { 0.3, 5 * size }, { 1, 9 * size })
	s.ring:Emit(if size > 0.8 then 2 else 1)
	s.drops.Speed = NumberRange.new(5 * k, 21 * k)
	s.drops.Size = if own then keys({ 0, 0.12, 0.05 }, { 1, 0.06, 0.03 }) else keys({ 0, 0.32 * k, 0.14 }, { 1, 0.1, 0.05 })
	s.drops:Emit(math.floor(math.clamp(26 * size, 7, 90) * (if own then 0.5 else 1)))
	s.mist.Size = keys({ 0, 0.8 * k }, { 1, 4 * k })
	s.mist.Speed = NumberRange.new(2 * k, 9 * k)
	if not own then
		s.mist:Emit(math.floor(math.clamp(7 * size, 2, 20)))
	end
	local spread = if own then math.min(size, 1) else size
	s.foam.Size = keys({ 0, 1.2 * spread }, { 1, 3.4 * spread })
	s.foam:Emit(math.floor(math.clamp(4 * spread, 1, 8)))
	if size > 1.5 then
		-- (and again, as the hole closes)
		task.delay(0.32, function()
			s.ring.Size = keys({ 0, 0.6 * size }, { 0.3, 3.6 * size }, { 1, 6.5 * size })
			s.ring:Emit(1)
			s.drops.Speed = NumberRange.new(8 * k, 26 * k)
			s.drops:Emit(math.floor(14 * size))
		end)
	end
end

-- A wall of water over a ledge: it stands up along it, `wide` studs, and falls `toward`.
function LakeFx.wave(at: Vector3, toward: Vector3, wide: number)
	local way = Vector3.new(toward.X, 0, toward.Z).Unit
	local along = Vector3.yAxis:Cross(way)
	local many = math.clamp(math.floor(wide / 2.4), 3, 7)
	for i = 0, many - 1 do
		local s = take(at + along * ((i / (many - 1) - 0.5) * wide) + Vector3.new(0, 0.3, 0))
		-- (thrown up and over)
		;(s.at.Parent :: BasePart).CFrame = CFrame.lookAt(Vector3.zero, along, (Vector3.yAxis * 1.5 + way).Unit) + (s.at.Parent :: BasePart).Position
		s.drops.Speed = NumberRange.new(14, 30)
		s.drops.Size = keys({ 0, 0.62, 0.3 }, { 1, 0.2, 0.1 })
		s.drops:Emit(26)
		s.mist.Size = keys({ 0, 1.6 }, { 1, 5.5 })
		s.mist.Speed = NumberRange.new(9, 20)
		s.mist:Emit(7)
	end
end

--[[
	The wake of something that swims just under the water: two pale lines that part behind it, rings from its breast, and the
	broken water between.
]]
export type Wake = { at: (point: Vector3, dir: Vector3, strength: number) -> (), gone: () -> () }

function LakeFx.wake(): Wake
	local p = carrier("Wake")
	local function attach(name: string, x: number, z: number): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = Vector3.new(x, 0, z)
		a.Parent = p
		return a
	end
	local function trail(name: string, a: Attachment, b: Attachment, set: { [string]: any }): Trail
		local t = Instance.new("Trail")
		t.Name = name
		t.Attachment0, t.Attachment1 = a, b
		t.FaceCamera = false
		t.Enabled = false
		t.MinLength = 0.25
		t.LightInfluence = 0.85
		t.LightEmission = 0.1
		t.Color = ColorSequence.new(FOAM)
		for key, value in set do
			(t :: any)[key] = value
		end
		t.Parent = p
		return t
	end
	-- (a trail grows wider with its age: so the broken water opens behind it)
	local middle = trail("Middle", attach("ML", -2.6, 0.6), attach("MR", 2.6, 0.6), {
		Texture = SOFT,
		TextureMode = Enum.TextureMode.Stretch,
		Lifetime = 2.1,
		WidthScale = keys({ 0, 0.22 }, { 0.35, 0.6 }, { 1, 1 }),
		Transparency = keys({ 0, 0.62 }, { 0.3, 0.76 }, { 1, 1 }),
	})
	local head = attach("Head", 0, 0)
	local rings = ringEmitter(head)
	rings.Lifetime = NumberRange.new(1.3, 1.7)
	rings.LockedToPart = false
	local bow = emitter(head, "Bow", {
		Texture = SOFT,
		Color = ColorSequence.new(FOAM),
		Size = keys({ 0, 0.26, 0.1 }, { 1, 0.12, 0.06 }),
		Squash = NumberSequence.new(1.2),
		Transparency = keys({ 0, 0.35 }, { 0.7, 0.55 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.25, 0.55),
		Speed = NumberRange.new(4, 11),
		SpreadAngle = Vector2.new(62, 20),
		EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Acceleration = Vector3.new(0, -38, 0),
		LightInfluence = 0.85,
		LightEmission = 0.1,
	})
	-- the water itself lifts over its back: a low black hill that comes, with the moon on it
	local hill = carrier("Hill")
	hill.Material = Enum.Material.SmoothPlastic
	hill.Color = HILL
	hill.Reflectance = 0.04 -- (more of it, and from far off it is a blue plate)
	hill.Size = Vector3.new(HILL_SIZE.X, HILL_SIZE.Y, HILL_SIZE.Z)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = hill
	local high = 0 -- how much of it stands out of the water, 0..1
	local lastAt = os.clock()
	local lastRing = 0
	return {
		at = function(point: Vector3, dir: Vector3, strength: number)
			if not p.Parent then
				return
			end
			local way = Vector3.new(dir.X, 0, dir.Z)
			local on = strength > 0.04 and way.Magnitude > 0.05
			local clock = os.clock()
			high += ((if on then math.clamp(strength * 1.6, 0, 1) else 0) - high) * (1 - math.exp(-5 * math.min(clock - lastAt, 0.2)))
			lastAt = clock
			-- (a hill is seen from low down and from far; from a quay above it, it would be a black plate on the water: there one sees
			-- the body itself go by beneath)
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else point
			local steep = math.deg(math.atan2(math.max(0, eye.Y - point.Y), Vector3.new(eye.X - point.X, 0, eye.Z - point.Z).Magnitude))
			local seen = math.min(1, high * 2) * (1 - math.clamp((steep - HILL_STEEP) / HILL_STEEP, 0, 1))
			hill.Transparency = if seen > 0.03 then 1 - (1 - HILL_CLEAR) * seen else 1
			if high > 0.03 and way.Magnitude > 0.05 then
				hill.CFrame = CFrame.lookAt(point, point + way) * CFrame.new(0, -HILL_SIZE.Y / 2 + HILL_OVER * high, 1.6)
			end
			middle.Enabled = on
			bow.Enabled = on and strength > 0.45
			if not on then
				p.CFrame = CFrame.new(point)
				return
			end
			p.CFrame = CFrame.lookAt(point, point + way) + Vector3.new(0, 0.08, 0)
			bow.Rate = 90 * (strength - 0.4)
			middle.Transparency = keys({ 0, 1 - 0.42 * strength }, { 0.3, 1 - 0.26 * strength }, { 1, 1 })
			local now = os.clock()
			if now - lastRing > 0.16 - 0.07 * strength then
				lastRing = now
				local wide = 5 + 9 * strength
				rings.Size = keys({ 0, 0.8 }, { 0.3, wide * 0.5 }, { 1, wide })
				rings.Transparency = keys({ 0, 1 - 0.5 * strength }, { 0.3, 1 - 0.32 * strength }, { 1, 1 })
				rings:Emit(1)
			end
		end,
		gone = function()
			p:Destroy()
			hill:Destroy()
		end,
	}
end

return LakeFx
