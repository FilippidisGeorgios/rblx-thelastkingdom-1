--!strict
--[[
	Air (2026-12-28)
	What hangs, falls, glows and burns in the air of our films (docs/systems/Films.md): dust in the light of a candle, sparks that
	go up out of a fire, snow in three depths, breath in the cold, a shaft of light through a window, the northern light, a
	flame. The one who plays the film makes them, moves them (`move`, `step`) and lets them be seen (`show`).

	A piece is told by a table: { kind = "motes", at = Vector3, size = Vector3, rate = 12, color = Color3, ... }.

	Location: ReplicatedStorage.Shared.Film.Air
]]

local Workspace = game:GetService("Workspace")

local Air = {}

export type Piece = {
	def: any,
	root: Instance,
	step: (t: number) -> (),
	show: (on: boolean) -> (),
	move: (at: CFrame) -> (),
}

-- our own pictures (tools/fx/film.js, tools/fx/flipbook.js)
Air.Pictures = {
	soft = "rbxassetid://87270635081853",
	aurora = "rbxassetid://79611949917327",
	shaft = "rbxassetid://139207286004991",
	flake = "rbxassetid://114024852373010",
	candle = "rbxassetid://95524140207224",
	leaf = "rbxassetid://133985543378203",
	camp = "rbxassetid://88836544270345", -- 64 frames of a camp's fire
	torch = "rbxassetid://73040378268502", -- and of a torch
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}
local P = Air.Pictures

local V = Vector3.new
local C = Color3.fromRGB

local function seq(...: number): NumberSequence
	local list = { ... }
	local keys = {}
	for i = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function box(at: CFrame, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = "Air"
	p.Size = size or V(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = at
	return p
end
local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Enabled = false
	e.Parent = parent
	return e
end

type Made = { root: BasePart, emitters: { ParticleEmitter }?, step: ((t: number) -> ())?, show: ((on: boolean) -> ())? }
local KINDS: { [string]: (at: CFrame, def: any) -> Made } = {}

-- dust that is only seen where the light falls on it: tiny, and in no hurry
function KINDS.motes(at, def)
	local root = box(at, def.size or V(5, 3, 5))
	local s = def.scale or 1
	return { root = root, emitters = { emitter(root, {
		Texture = P.soft, Color = ColorSequence.new(def.color or C(255, 214, 160)), LightEmission = 0.8, LightInfluence = 0, Brightness = def.power or 0.8,
		Rate = def.rate or 8, Lifetime = NumberRange.new(4, 8), Speed = NumberRange.new(0.04, 0.22), SpreadAngle = Vector2.new(180, 180),
		Acceleration = V(0.015, 0.02, 0.01), Size = seq(0, 0, 0.2, 0.014 * s, 0.8, 0.012 * s, 1, 0),
		Transparency = seq(0, 1, 0.25, 0.5, 0.6, 0.72, 0.8, 0.45, 1, 1), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}) } }
end

-- sparks out of a fire
function KINDS.embers(at, def)
	local root = box(at, def.size or V(0.7, 0.1, 0.7))
	local s = def.scale or 1
	return { root = root, emitters = { emitter(root, {
		Texture = P.soft, Color = ColorSequence.new(C(255, 196, 110), C(255, 92, 26)), LightEmission = 1, LightInfluence = 0, Brightness = def.power or 3,
		Rate = def.rate or 10, Lifetime = def.life or NumberRange.new(1.6, 3.6), Speed = def.speed or NumberRange.new(1.4, 3.4), SpreadAngle = Vector2.new(def.spread or 20, def.spread or 20),
		EmissionDirection = Enum.NormalId.Top, Acceleration = def.pull or V(0.25, 0.5, 0.1), Drag = 0.25,
		Size = seq(0, 0.05 * s, 0.6, 0.036 * s, 1, 0), Transparency = seq(0, 0, 0.7, 0.1, 1, 1),
	}) } }
end

--[[
	Snow. The middle of it falls through the whole picture; far flakes are only a stir in the distance; and now and then a big
	soft one goes by close to the lens, out of focus: that one says how deep the picture is.
]]
function KINDS.snow(at, def)
	-- (a phone lets an emitter make a hundred a second: so there are two)
	local root = box(at, def.size or V(56, 20, 56))
	local wind = def.wind or V(0.35, 0, 0.2)
	local fall = def.fall or 1
	local list: { ParticleEmitter } = {}
	for i = 1, 2 do
		table.insert(list, emitter(root, {
			Texture = P.flake, Rate = (def.rate or 260) * 0.7 / 2, Lifetime = NumberRange.new(4.5, 6.5), Speed = NumberRange.new(2.2 * fall, 3.4 * fall), EmissionDirection = Enum.NormalId.Bottom,
			SpreadAngle = Vector2.new(12, 12), Acceleration = wind, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1, 0.05), NumberSequenceKeypoint.new(1, 0.1, 0.05) }),
			Transparency = seq(0, 1, 0.1, 0.1, 0.9, 0.1, 1, 1), LightInfluence = 0.7, Color = ColorSequence.new(C(244, 248, 255)),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}))
	end
	local near = box(at)
	near.Name = "Near"
	near.Size = V(5, 3.4, 0.2)
	near.Parent = root
	table.insert(list, emitter(near, {
		Texture = P.flake, Rate = def.near or 5, Lifetime = NumberRange.new(1.6, 2.4), Speed = NumberRange.new(1.2 * fall, 2.2 * fall), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(24, 24), Acceleration = wind * 1.6, Size = seq(0, 0.1, 1, 0.14),
		Transparency = seq(0, 1, 0.25, 0.6, 0.75, 0.62, 1, 1), LightInfluence = 0.8, Color = ColorSequence.new(C(240, 245, 255)),
	}))
	return { root = root, emitters = list, step = function()
		local cam = Workspace.CurrentCamera.CFrame
		near.CFrame = cam * CFrame.new(-wind.X * 2, 1.5, -2.6)
	end }
end

-- breath in the cold: out, and a rest, and out again
function KINDS.breath(at, def)
	local root = box(at)
	local e = emitter(root, {
		Texture = P.smoke, Color = ColorSequence.new(def.color or C(226, 232, 244)), LightInfluence = 0.9, LightEmission = 0.05, Rate = 26, Lifetime = NumberRange.new(0.8, 1.3),
		Speed = NumberRange.new(0.8, 1.3), Drag = 1.8, SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Front, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
		Acceleration = V(0, 0.35, 0), Size = seq(0, 0.08, 1, 0.55 * (def.scale or 1)), Transparency = seq(0, 0.93, 0.25, 0.9, 1, 1),
	})
	local on = false
	local long, late = def.every or 3.3, def.late or 0
	return { root = root, show = function(yes)
		on = yes
		if not yes then
			e.Enabled = false
			e:Clear()
		end
	end, step = function(t)
		e.Enabled = on and (t + late) % long < 0.85
	end }
end

-- dry leaves in the wind: they turn over as they come down
function KINDS.leaves(at, def)
	local root = box(at, def.size or V(26, 12, 18))
	return { root = root, emitters = { emitter(root, {
		Texture = P.leaf, Color = ColorSequence.new(def.color or C(214, 124, 44), def.color2 or C(150, 74, 30)), LightInfluence = 0.9, LightEmission = 0, Rate = def.rate or 30, Lifetime = NumberRange.new(3, 5),
		Speed = NumberRange.new(1.4, 3), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(50, 50), Acceleration = def.wind or V(3.4, -0.4, 0.6), Drag = 0.4,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-190, 190), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2, 0.07), NumberSequenceKeypoint.new(1, 0.2, 0.07) }),
		Squash = seq(0, 0, 0.25, 1.4, 0.5, -0.4, 0.75, 1.5, 1, 0), Transparency = seq(0, 1, 0.08, 0, 0.9, 0, 1, 1), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}) } }
end

function KINDS.mist(at, def)
	local root = box(at, def.size or V(30, 0.5, 30))
	local s = def.scale or 1
	return { root = root, emitters = { emitter(root, {
		Texture = P.smoke, Color = ColorSequence.new(def.color or C(170, 184, 208)), LightInfluence = 0.8, LightEmission = 0.1, Rate = def.rate or 6, Lifetime = NumberRange.new(6, 9),
		Speed = NumberRange.new(0.2, 0.7), SpreadAngle = Vector2.new(80, 80), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6), Acceleration = def.wind or Vector3.zero,
		Size = seq(0, 5 * s, 1, 10 * s), Transparency = seq(0, 1, 0.3, 1 - 0.1 * (def.power or 1), 0.75, 1 - 0.08 * (def.power or 1), 1, 1), ZOffset = -2,
	}) } }
end

local function beam(parent: Instance, from: Vector3, to: Vector3): (Beam, Attachment, Attachment)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = parent, parent
	a.WorldPosition, b.WorldPosition = from, to
	local m = Instance.new("Beam")
	m.Attachment0, m.Attachment1 = a, b
	m.TextureMode = Enum.TextureMode.Stretch
	m.TextureLength = 1
	m.TextureSpeed = 0
	m.LightEmission = 1
	m.LightInfluence = 0
	m.Segments = 1
	m.FaceCamera = true
	m.Parent = parent
	return m, a, b
end

-- a shaft of light: `to` is where it falls, wide[1] at the window, wide[2] on the floor
function KINDS.shaft(at, def)
	local root = box(at)
	local m = beam(root, at.Position, (at.Rotation * (def.toward - def.at)) + at.Position)
	m.Texture = P.shaft
	m.Color = ColorSequence.new(def.color or C(214, 226, 255))
	m.Width0, m.Width1 = def.wide[1], def.wide[2]
	local power = def.power or 0.2
	return { root = root, step = function(t)
		local k = power * (1 + 0.12 * math.noise(t * 0.5, at.Position.X))
		m.Transparency = seq(0, 1, 0.12, 1 - k, 0.6, 1 - k * 0.8, 1, 1)
	end }
end

--[[
	The northern light: a curtain hung between points of the sky, in folds that go slowly by. Each piece of cloth is a beam that does not turn
	to the camera; the picture on it has the rays.
]]
function KINDS.aurora(at, def)
	local root = box(at)
	local list: { { m: Beam, a: Attachment, b: Attachment, i: number } } = {}
	local many, long, tall = def.many or 9, def.long or 300, def.tall or 90
	local joints: { Attachment } = {}
	for i = 0, many do
		local a = Instance.new("Attachment")
		a.Parent = root
		joints[i + 1] = a
	end
	for i = 1, many do
		local m = Instance.new("Beam")
		m.Attachment0, m.Attachment1 = joints[i], joints[i + 1]
		m.Texture = P.aurora
		m.TextureMode = Enum.TextureMode.Stretch
		m.TextureLength = 1
		m.TextureSpeed = 0
		m.LightEmission, m.LightInfluence = 1, 0
		m.Segments = 8
		m.FaceCamera = false
		m.Width0, m.Width1 = tall, tall
		m.Color = ColorSequence.new(def.color or Color3.new(1, 1, 1))
		m.Brightness = def.power or 1.2
		m.Parent = root
		table.insert(list, { m = m, a = joints[i], b = joints[i + 1], i = i })
	end
	local seed = def.seed or 0
	local function fold(i: number, t: number): Vector3
		local x = (i / many - 0.5) * long
		return V(x, tall * 0.12 * math.noise(i * 0.5, t * 0.05, seed + 9), long * 0.13 * math.noise(i * 0.42, t * 0.07, seed) + long * 0.03 * math.sin(i * 1.3 + t * 0.35))
	end
	return { root = root, step = function(t)
		for i = 0, many do
			local here = fold(i, t)
			local way = (fold(i + 1, t) - fold(i - 1, t)).Unit
			-- X along the cloth, and the cloth itself upright
			local side = way:Cross(Vector3.yAxis).Unit
			joints[i + 1].CFrame = CFrame.fromMatrix(here, way, -side, side:Cross(way))
		end
		for _, s in list do
			s.m.CurveSize0, s.m.CurveSize1 = long / many * 0.33, long / many * 0.33
			local glow = 0.42 + 0.75 * math.noise(s.i * 0.6, t * 0.16, seed + 3) + 0.2 * math.noise(s.i * 1.9, t * 0.5, seed)
			local next = 0.42 + 0.75 * math.noise((s.i + 1) * 0.6, t * 0.16, seed + 3) + 0.2 * math.noise((s.i + 1) * 1.9, t * 0.5, seed)
			local k = def.share or 1
			local edge0, edge1 = math.min(1, (s.i - 1) / 1.5), math.min(1, (many - s.i) / 1.5)
			s.m.Transparency = seq(0, 1 - math.clamp(glow * edge0, 0, 0.92) * k, 1, 1 - math.clamp(next * edge1, 0, 0.92) * k)
		end
	end }
end

-- a fire that was really burnt (tools/blender/make_fire.py): `scale` is how tall it stands, in studs
local function burning(at: CFrame, def: any, sheet: string): Made
	local root = box(at)
	local s = def.scale or 3
	local up = Instance.new("Attachment")
	up.Position = V(0, s * 0.36, 0)
	up.Parent = root
	return { root = root, emitters = { emitter(up, {
		Texture = sheet, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8, FlipbookMode = Enum.ParticleFlipbookMode.Loop, FlipbookFramerate = NumberRange.new(26, 31), FlipbookStartRandom = true,
		Color = ColorSequence.new(def.color or Color3.new(1, 1, 1)), LightEmission = 0.9, LightInfluence = 0, Brightness = def.power or 1.25,
		Rate = 2.1, Lifetime = NumberRange.new(1.5, 2.1), Speed = NumberRange.new(0.01, 0.01), Size = seq(0, s * 0.94, 1, s * 1.04),
		Transparency = seq(0, 1, 0.09, 0.14, 0.78, 0.14, 1, 1), ZOffset = def.over or 0.2, LockedToPart = true,
	}) } }
end
function KINDS.fire(at, def)
	return burning(at, def, P.camp)
end
function KINDS.torch(at, def)
	return burning(at, def, P.torch)
end

-- the flame of a candle: one picture that leans and breathes, and the soft light round it
function KINDS.candle(at, def)
	local root = box(at)
	local s = def.scale or 1
	local function sheet(name: string, image: string, size: Vector2, over: number, color: Color3, power: number): (BillboardGui, ImageLabel)
		local b = Instance.new("BillboardGui")
		b.Name = name
		b.LightInfluence = 0
		b.Brightness = power
		b.Size = UDim2.fromScale(size.X, size.Y)
		b.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		b.StudsOffset = V(0, over, 0)
		b.Adornee = root
		local l = Instance.new("ImageLabel")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 1)
		l.Position = UDim2.fromScale(0.5, 1)
		l.Size = UDim2.fromScale(1, 1)
		l.Image = image
		l.ImageColor3 = color
		l.Parent = b
		b.Parent = root
		return b, l
	end
	local halo, soft = sheet("Halo", P.soft, Vector2.new(1.5, 1.5) * s, 0.12 * s, C(255, 150, 60), 1)
	soft.AnchorPoint, soft.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	soft.ImageTransparency = 0.93
	local flame, tongue = sheet("Flame", P.candle, Vector2.new(0.2, 0.4) * s, 0.19 * s, Color3.new(1, 1, 1), def.power or 3)
	local seed = at.Position.X * 3.7 + at.Position.Z
	return { root = root, show = function(on)
		halo.Enabled, flame.Enabled = on, on
	end, step = function(t)
		local lean = math.noise(t * 1.6, seed) + 0.5 * math.noise(t * 4.3, seed + 5)
		tongue.Rotation = lean * 7
		tongue.Size = UDim2.fromScale(1 + 0.12 * math.noise(t * 3.1, seed + 2), 0.92 + 0.16 * math.noise(t * 2.3, seed + 8))
		soft.ImageTransparency = 0.93 - 0.025 * math.noise(t * 5, seed + 4)
	end }
end

--[[
	Makes a piece and puts it at `origin` * def.at, under `parent`. It is not seen until `show(true)`. A flame of ours whose
	picture is not there yet makes nothing.
]]
function Air.new(def: any, origin: CFrame, parent: Instance): Piece
	local kind = KINDS[def.kind]
	assert(kind, "no such air: " .. tostring(def.kind))
	local place = origin * CFrame.new(def.at or Vector3.zero)
	local made = kind(place, def)
	made.root.Parent = parent
	local on: boolean? = nil
	local piece: Piece = {
		def = def,
		root = made.root,
		step = function(t: number)
			if on and made.step then
				made.step(t)
			end
		end,
		show = function(yes: boolean)
			if on == yes then
				return
			end
			on = yes
			if made.show then
				made.show(yes)
			end
			for _, e in made.emitters or {} do
				e.Enabled = yes
				if not yes then
					e:Clear()
				end
			end
			for _, d in made.root:GetChildren() do
				if d:IsA("Beam") then
					d.Enabled = yes
				end
			end
		end,
		move = function(at: CFrame)
			made.root.CFrame = at
		end,
	}
	piece.show(false)
	return piece
end

--[[
	A scene that is looked at for the first time has empty air. This fills it: as much as would have been there after `seconds`.
	(The engine has no such thing for particles that were never drawn, so a burst is let out at once, spread over the box.)
]]
function Air.fill(piece: Piece)
	if piece.def.kind == "breath" then
		return
	end
	for _, d in piece.root:GetDescendants() do
		if d:IsA("ParticleEmitter") and d.Rate > 0 then
			d:Emit(math.clamp(math.floor(d.Rate * d.Lifetime.Max * 0.7), 1, 400))
		end
	end
end

return Air
