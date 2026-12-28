--!strict
--[[
	Stage (the opening scene, 2026-12-25)
	Builds the stage of the opening film on ONE player's machine, out of the folder the server handed them, and plays it:
	`update(t, dt)` draws second `t` of the scene (configs/Opening): the camera, the light, and everyone on it.

	  THE LAND     our own castle, only the parts these pictures see, and the ground before it pasted into the terrain far
	               out of sight of the lobby; the mountains; ripe wheat that sways; flags on the towers; crows
	  THE LIGHT    three lights, one for each time of the story (gold, deep, night). Lighting's own values and everything in
	               it are kept aside and put back exactly by `restore`
	  THE PEOPLE   Shared/Opening/Walkers: the company with the player's own body among them, the King, the dead

	Nothing here goes over the network and nothing of it is left behind: `destroy` takes it all away, the ground too.
	Whoever is not in a shot waits under the ground (moving a body is free; bringing it in and out of the world is a hitch).

	Location: ReplicatedStorage.Shared.Opening.Stage (client only; a library, used by Client/Controllers/OpeningController).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Springs = require(ReplicatedStorage.Shared.Anim.Springs)
local Lens = require(ReplicatedStorage.Shared.Film.Lens)
local Walkers = require(script.Parent.Walkers)

local Stage = {}

local V = Vector3.new
local rad = math.rad
local PARK = V(0, -260, 0) -- (the lobby's things are destroyed only below -500)
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

export type Stage = {
	update: (t: number, dt: number) -> (),
	seek: (t: number) -> (),
	restore: () -> (),
	destroy: () -> (),
	assets: () -> { Instance },
	sound: (fn: () -> ()) -> (),
}

--==========================================================================
-- LITTLE THINGS
--==========================================================================
-- keys { { at, value } } at `t`, straight between them
function Stage.keyed(keys: { { number } }, t: number): number
	local last = keys[1]
	if t <= last[1] then
		return last[2]
	end
	for i = 2, #keys do
		local k = keys[i]
		if t <= k[1] then
			return last[2] + (k[2] - last[2]) * (t - last[1]) / math.max(1e-3, k[1] - last[1])
		end
		last = k
	end
	return last[2]
end

local function still(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function point(parent: Instance, at: Vector3, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = "Point"
	p.Size = size or V(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.CastShadow = false
	still(p)
	p.Position = at
	p.Parent = parent
	return p
end

--==========================================================================
--[[
	`set`: the folder ServerStorage.Assets.Opening as the server cloned it for this player (it is emptied into the world).
	`few`: a weak machine (fewer stalks of wheat). Yields while it builds; call it behind the loading screen.
]]
function Stage.new(set: Instance, cfg: any, few: boolean): Stage
	local O: Vector3 = cfg.Origin
	local DEEP: Vector3 = O + cfg.Deep
	local terrain = Workspace.Terrain

	local world = Instance.new("Folder")
	world.Name = "TLK_Opening"
	world.Parent = Workspace

	local function part(name: string): Instance
		return (set:FindFirstChild(name) :: Instance)
	end

	--======================================================================
	-- THE CASTLE AND THE LAND
	--======================================================================
	local windows: { { p: BasePart, out: number } } = {}
	local random = Random.new(11)
	local castle = part("Castle")
	for _, group in castle:GetChildren() do
		local n = 0
		for _, d in group:GetDescendants() do
			if d:IsA("BasePart") then
				d.CFrame += O
				if d.Name == "Opening" then
					table.insert(windows, { p = d, out = 0 })
				elseif d.Name == "Banner" and d.Position.Y > 140 then
					d.Transparency = 1 -- the stiff boards on the roofs: cloth flies there now
				end
			end
			n += 1
			if n % 900 == 0 then
				task.wait()
			end
		end
		group.Parent = world
		task.wait()
	end
	table.sort(windows, function(a, b)
		return a.p.Position.Y > b.p.Position.Y
	end)
	for i, w in windows do
		local first, last = cfg.Wave.Windows[1], cfg.Wave.Windows[2]
		w.out = first + (i - 1) / math.max(1, #windows - 1) * (last - first) + random:NextNumber(-0.12, 0.12)
	end

	-- the ground: three letters for each column of voxels (tools/PackOpening tells how)
	local land = part("Land")
	local corner, cells = land:GetAttribute("Corner") :: Vector3, land:GetAttribute("Size") :: Vector3
	local nx, ny, nz = cells.X, cells.Y, cells.Z
	local landSize = cells * 4
	local landFrom = O + corner * 4
	do
		local earth: { Enum.Material } = {}
		for _, name in string.split(land:GetAttribute("Materials") :: string, ",") do
			table.insert(earth, (Enum.Material :: any)[name])
		end
		local water = land:GetAttribute("Water") :: number
		local value: { number } = {}
		for i, letter in { string.byte(LETTERS, 1, 64) } do
			value[letter] = i - 1
		end
		local AIR, WATER = Enum.Material.Air, Enum.Material.Water
		local THICK = 6 -- rows of voxels written at once
		for first = 1, nz, THICK do
			local deepest = math.min(THICK, nz - first + 1)
			local materials, occupancy = table.create(nx), table.create(nx)
			for x = 1, nx do
				local mx, ox = table.create(ny), table.create(ny)
				for y = 1, ny do
					mx[y], ox[y] = table.create(deepest, AIR), table.create(deepest, 0)
				end
				materials[x], occupancy[x] = mx, ox
			end
			for z = 1, deepest do
				local row = (land:FindFirstChild(tostring(first + z - 1)) :: StringValue).Value
				for x = 1, nx do
					local p, q, r = string.byte(row, x * 3 - 2, x * 3)
					local code = value[p] * 4096 + value[q] * 64 + value[r]
					local height = math.floor(code / 512) / 16
					local m = earth[math.floor(code / 32) % 16 + 1] or Enum.Material.Ground
					local whole = math.floor(height)
					local mx, ox = materials[x], occupancy[x]
					for y = 1, math.min(whole, ny) do
						mx[y][z], ox[y][z] = m, 1
					end
					if whole < ny and height - whole > 0.02 then
						mx[whole + 1][z], ox[whole + 1][z] = m, height - whole
					end
					if code % 2 == 1 then
						for y = whole + 1, water do
							if mx[y][z] == AIR then
								mx[y][z], ox[y][z] = WATER, 1
							end
						end
					end
				end
			end
			local from = landFrom + V(0, 0, first - 1) * 4
			terrain:WriteVoxels(Region3.new(from, from + V(nx, ny, deepest) * 4), 4, materials, occupancy)
			task.wait()
		end
	end

	-- the sides of the road, where the camera stands: bare earth (the grass's blades are as tall as a man from down there)
	local side = cfg.Roadside
	for _, s in { 1, -1 } do
		local x0, x1 = math.min(side.From.X * s, side.To.X * s), math.max(side.From.X * s, side.To.X * s)
		local region = Region3.new(O + V(x0 - 4, -8, side.From.Z), O + V(x1, 24, side.To.Z)):ExpandToGrid(4)
		for _, blades in { Enum.Material.Grass, Enum.Material.LeafyGrass } do
			terrain:ReplaceMaterial(region, 4, blades, Enum.Material.Ground)
		end
	end

	-- the plain beyond it, under the haze, and the mountains
	for _, middle in { V(0, -7, -1184), V(-1580, -7, 100), V(1580, -7, 100), V(0, -7, 1740) } do
		local p = point(world, O + middle, V(2040, 6, 2048))
		p.Name = "Plain"
		p.Transparency = 0
		p.Material = Enum.Material.Ground
		p.Color = Color3.fromRGB(120, 100, 66)
	end
	local kit = part("Kit")
	local ridge = kit:FindFirstChild("Ridge") :: MeshPart
	local ridgeAt = ridge.CFrame
	for _, r in { { at = V(-420, -14, -1080), turn = 0, size = 1 }, { at = V(1050, -14, -700), turn = -34, size = 0.9 }, { at = V(-1500, -14, -420), turn = 52, size = 0.8 } } do
		local p = ridge:Clone()
		still(p)
		p.CastShadow = false
		p.Size = ridge.Size * r.size
		p.CFrame = CFrame.new(O + r.at) * CFrame.Angles(0, rad(r.turn), 0) * (ridgeAt.Rotation + ridgeAt.Position * r.size)
		p.Parent = world
	end
	task.wait()

	-- how high the ground is (only the terrain and the bridge): asked once for each thing that stands
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	params.IgnoreWater = true
	local function groundAt(p: Vector3): number
		local hit = Workspace:Raycast(O + V(p.X, 60, p.Z), V(0, -110, 0), params)
		return if hit then hit.Position.Y - O.Y else cfg.Ground
	end

	--======================================================================
	-- THE WHEAT
	--======================================================================
	type Clump = {
		p: MeshPart, base: CFrame, off: CFrame, lean: Vector3, phase: number, near: boolean,
		alive: Color3, dead: Color3, far: number, away: Vector3, withered: boolean, -- far, away: from where the wave starts
	}
	local clumps: { Clump } = {}
	local field = Instance.new("Folder")
	field.Name = "Wheat"
	local path = cfg.Shots[1].cam
	local a, b = path[1].eye :: Vector3, path[2].eye :: Vector3
	local many = if few then cfg.Wheat.Few else cfg.Wheat.Many
	local tries = 0
	local waveFrom: Vector3 = cfg.Wave.From
	local function plant(x: number, z: number, near: boolean, shadow: boolean)
		local source = kit:FindFirstChild(if #clumps % 2 == 0 then "Wheat_1" else "Wheat_2") :: MeshPart
		local p = source:Clone()
		still(p)
		local s = random:NextNumber(0.92, 1.25)
		p.Size *= V(s * 1.12, s, s * 1.12)
		p.CastShadow = shadow
		p.Color = source.Color:Lerp(Color3.fromRGB(184, 136, 66), random:NextNumber(0, 0.6))
		local off = source.CFrame.Rotation + source.CFrame.Position * s
		local base = CFrame.new(O + V(x, groundAt(V(x, 0, z)) - 0.25, z)) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
		p.CFrame = base * off
		p.Parent = field
		local out = V(x - waveFrom.X, 0, z - waveFrom.Z)
		table.insert(clumps, {
			p = p, base = base, off = off, lean = base:VectorToObjectSpace(V(0.8, 0, 0.35)), phase = (x + z * 0.6) / 17, near = near,
			alive = p.Color, dead = cfg.Wave.Dead:Lerp(Color3.fromRGB(64, 62, 66), random:NextNumber(0, 0.7)),
			far = out.Magnitude, away = base:VectorToObjectSpace(out.Unit), withered = false,
		})
		if #clumps % 80 == 0 then
			task.wait()
		end
	end
	while #clumps < many and tries < many * 6 do
		tries += 1
		-- thick by the camera, thinner toward the castle
		local x, z
		if #clumps < many * 0.55 then
			local along = random:NextNumber()
			local far = random:NextNumber() ^ 1.5 * 46
			local turn = rad(random:NextNumber(-62, 62))
			local dir = (V(-8, 0, 40) - V(a.X, 0, a.Z)).Unit
			local d = CFrame.fromAxisAngle(Vector3.yAxis, turn):VectorToWorldSpace(dir)
			local from = a:Lerp(b, along)
			x, z = from.X + d.X * (3.2 + far), from.Z + d.Z * (3.2 + far)
		else
			x = random:NextNumber(cfg.Wheat.From.X, cfg.Wheat.To.X)
			z = random:NextNumber(cfg.Wheat.From.Z, cfg.Wheat.To.Z)
		end
		-- never in the camera's face
		local k = math.clamp(((x - a.X) * (b.X - a.X) + (z - a.Z) * (b.Z - a.Z)) / ((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2), 0, 1)
		local gone = V(a.X + (b.X - a.X) * k - x, 0, a.Z + (b.Z - a.Z) * k - z).Magnitude
		if x < -14 and gone > 2.4 + 2 * (1 - k) then
			plant(x, z, gone < 60, gone < 26)
		end
	end
	for i = 1, side.Many do
		local s = if i % 2 == 0 then 1 else -1
		local x, z = s * random:NextNumber(side.From.X + 1, side.To.X), random:NextNumber(side.From.Z, side.To.Z)
		local first = cfg.Risers[1].at
		if x < -5 and z > first.Z - 3.5 then
			z = first.Z + (if random:NextNumber() < 0.55 then random:NextNumber(22, 34) else -random:NextNumber(6, 20)) -- (nothing before the hand that comes out of the earth)
		end
		local no = side.Clear
		if x > no[1].X and x < no[2].X and z > no[1].Z and z < no[2].Z then
			z = no[2].Z + random:NextNumber(0, 12) -- (the camera walks there)
		end
		plant(x, z, false, true)
	end
	field.Parent = world
	local swayed: { BasePart } = {}
	for _, c in clumps do
		if c.near then
			table.insert(swayed, c.p)
		end
	end
	local swayTo: { CFrame } = table.create(#swayed)

	-- how far the wave has run at `t`
	local function ring(t: number): number
		return math.max(0, t - cfg.Wave.At) * cfg.Wave.Speed
	end
	-- what it has passed is dead (0: nothing yet)
	local function wither(reach: number)
		for _, c in clumps do
			local now = c.far < reach
			if now ~= c.withered then
				c.withered = now
				c.p.Color = if now then c.dead else c.alive
			end
		end
	end
	local function wheat(t: number, reach: number)
		local i = 0
		for _, c in clumps do
			if c.near then
				i += 1
				-- gusts that run over the field, and each clump's own trembling
				local gust = math.noise(t * 0.55 - c.phase * 0.35, c.phase * 0.11, 3) + 0.35
				local lean = 0.05 + 0.17 * gust + 0.018 * math.sin(t * 3.1 + c.phase * 7)
				local bent = c.base * CFrame.fromAxisAngle(V(c.lean.Z, 0, -c.lean.X).Unit, lean)
				if reach > 0 then
					-- laid flat as it goes over, and never quite up again
					local over = (reach - c.far) / 26
					local down = if over < 0 then math.exp(-over * over * 6) else 0.34 + 0.66 * math.exp(-over * 0.9)
					bent *= CFrame.fromAxisAngle(V(c.away.Z, 0, -c.away.X).Unit, 0.95 * down)
				end
				swayTo[i] = bent * c.off
			end
		end
		Workspace:BulkMoveTo(swayed, swayTo, Enum.BulkMoveMode.FireCFrameChanged)
	end

	--======================================================================
	-- THE WAVE OF LIGHT, AND THE PILLAR IT CAME FROM
	--======================================================================
	local W = cfg.Wave
	local WAYS = 20 -- the ring is this many pieces of cloth of light, standing on the ground
	type Cloth = { m: Beam, tall: number, power: number }
	local waveAt = point(world, O + W.From)
	local joints: { { Attachment } } = {}
	local cloths: { Cloth } = {}
	for layer, l in { { tall = W.Tall, power = 1 }, { tall = W.Tall * 3.4, power = 0.42 } } do
		local ends: { Attachment } = {}
		for i = 1, WAYS do
			local a = Instance.new("Attachment")
			a.Parent = waveAt
			ends[i] = a
		end
		joints[layer] = ends
		for i = 1, WAYS do
			local m = Instance.new("Beam")
			m.Attachment0, m.Attachment1 = ends[i], ends[i % WAYS + 1]
			m.Texture = cfg.ClothImage
			m.TextureMode = Enum.TextureMode.Stretch
			m.TextureLength = 1
			m.TextureSpeed = 0
			m.LightEmission, m.LightInfluence = 1, 0
			m.Segments = 6
			m.FaceCamera = false
			m.Width0, m.Width1 = l.tall, l.tall
			m.Color = ColorSequence.new(Color3.fromRGB(190, 226, 255))
			m.Brightness = 2.4 * l.power
			m.Enabled = false
			m.Parent = waveAt
			table.insert(cloths, { m = m, tall = l.tall, power = l.power })
		end
	end
	local columns: { { m: Beam, wide: number, power: number } } = {}
	do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = V(0, W.Up, 0) -- (the picture of a shaft is bright at its foot)
		a0.Parent, a1.Parent = waveAt, waveAt
		for _, l in W.Pillar do
			local m = Instance.new("Beam")
			m.Attachment0, m.Attachment1 = a0, a1
			m.Texture = cfg.ShaftImage
			m.TextureMode = Enum.TextureMode.Stretch
			m.TextureLength = 1
			m.TextureSpeed = 0
			m.LightEmission, m.LightInfluence = 1, 0
			m.Segments = 1
			m.FaceCamera = true
			m.Color = ColorSequence.new(Color3.fromRGB(196, 226, 255))
			m.Brightness = 2
			m.Enabled = false
			m.Parent = waveAt
			table.insert(columns, { m = m, wide = l.wide, power = l.power })
		end
	end
	local function lamp(at: Vector3, range: number): PointLight
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(176, 214, 255)
		l.Range = range
		l.Shadows = false
		l.Enabled = false
		l.Parent = point(world, O + at)
		return l
	end
	local runners: { { l: PointLight, turn: number } } = {} -- lights that run with the ring, on the side the camera is
	for i = -1, 1 do
		table.insert(runners, { l = lamp(W.From, 60), turn = rad(i * 7) })
	end
	local keeps = { lamp(V(0, 70, 0), 60), lamp(V(-30, 128, 0), 60), lamp(V(30, 128, 0), 60) }

	local function blaze(t: number, eye: Vector3)
		local since = t - W.At
		-- the pillar trembles, and falls in on itself
		local left = W.Till - t
		local on = math.clamp(left / 0.4, 0, 1)
		local strong = on * (1 + 0.16 * math.noise(t * 11, 4)) * (0.72 + 0.28 * math.exp(-math.max(0, since) * 1.4))
		for _, c in columns do
			c.m.Enabled = on > 0
			local w = c.wide * (0.25 + 0.75 * on) * (1 + 0.08 * math.noise(t * 6, c.wide))
			c.m.Width0, c.m.Width1 = w * 1.7, w
			c.m.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.65, 1 - math.clamp(0.8 * c.power * strong, 0, 1)),
				NumberSequenceKeypoint.new(1, 1 - math.clamp(c.power * strong, 0, 1)),
			})
		end
		for i, l in keeps do
			l.Enabled = on > 0
			l.Brightness = 5 * strong * (1 + 0.3 * math.noise(t * 9, i * 3.1))
		end
		-- the ring
		local reach = ring(t)
		local shown = math.clamp(since / 0.15, 0, 1) * math.clamp((430 - reach) / 90, 0, 1)
		for layer, ends in joints do
			local tall = cloths[(layer - 1) * WAYS + 1].tall
			for i, a in ends do
				local e = (i / WAYS) * 2 * math.pi
				local out = V(math.cos(e), 0, math.sin(e))
				local way = V(-out.Z, 0, out.X)
				a.CFrame = CFrame.fromMatrix(out * math.max(2, reach) + V(0, tall * 0.46 - 6, 0), way, -Vector3.yAxis)
			end
		end
		local bulge = 4 / 3 * math.tan(math.pi / 2 / WAYS) * reach
		for i, c in cloths do
			c.m.Enabled = shown > 0.01
			c.m.CurveSize0, c.m.CurveSize1 = bulge, bulge
			c.m.Transparency = NumberSequence.new(1 - math.clamp(shown * c.power * (0.8 + 0.35 * math.noise(t * 5, i * 1.7)), 0, 1))
		end
		local way = V(eye.X - O.X - W.From.X, 0, eye.Z - O.Z - W.From.Z).Unit
		-- (only near the eye: a light that has passed far away is left standing there for some seconds)
		local gone = reach - V(eye.X - O.X - W.From.X, 0, eye.Z - O.Z - W.From.Z).Magnitude
		local close = math.clamp((gone + 60) / 30, 0, 1) * math.clamp((40 - gone) / 40, 0, 1)
		for _, r in runners do
			local at = CFrame.fromAxisAngle(Vector3.yAxis, r.turn):VectorToWorldSpace(way) * reach
			r.l.Enabled = close > 0.01
			r.l.Brightness = 7 * close;
			(r.l.Parent :: BasePart).Position = O + V(W.From.X + at.X, 10, W.From.Z + at.Z)
		end
	end
	local function unblaze()
		for _, c in cloths do
			c.m.Enabled = false
		end
		for _, c in columns do
			c.m.Enabled = false
		end
		for _, r in runners do
			r.l.Enabled = false
		end
		for _, l in keeps do
			l.Enabled = false
		end
	end

	--======================================================================
	-- THE FLAGS
	--======================================================================
	type Flag = { a: Attachment, b: Attachment, beam: Beam, phase: number }
	local flags: { Flag } = {}
	local wide: Vector2 = cfg.FlagSize
	for i, top in cfg.Flags :: { Vector3 } do
		local pole = Instance.new("Part")
		pole.Name = "Pole"
		pole.Size = V(0.5, wide.Y + 3, 0.5)
		pole.Material = Enum.Material.Wood
		pole.Color = Color3.fromRGB(58, 44, 34)
		still(pole)
		pole.Position = O + top + V(0, wide.Y / 2, 0)
		pole.Parent = world
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = pole, pole
		local beam = Instance.new("Beam")
		beam.Name = "Flag"
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Texture = cfg.FlagImage
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam.Transparency = NumberSequence.new(0)
		beam.Color = ColorSequence.new(Color3.fromRGB(168, 160, 160)) -- (a cloth that has seen weather)
		beam.LightEmission = 0
		beam.LightInfluence = 1
		beam.FaceCamera = false
		beam.Segments = 24
		beam.Width0, beam.Width1 = wide.Y, wide.Y
		beam.Parent = pole
		table.insert(flags, { a = a0, b = a1, beam = beam, phase = i * 1.9 })
	end
	local function flutter(t: number)
		for _, f in flags do
			-- the cloth's two bends run from the pole to the free end, one after the other
			local w = t * 2.6 + f.phase
			local wind = CFrame.Angles(0, rad(-24 + 7 * math.sin(t * 0.7 + f.phase)), 0)
			local tip = wind * CFrame.new(wide.X, -0.9 + 0.7 * math.sin(w * 0.8), 0)
			f.a.CFrame = CFrame.new(0, 1, 0) * wind * CFrame.Angles(0, 0.75 * math.sin(w), 0)
			f.b.CFrame = CFrame.new(0, 1, 0) * CFrame.new(tip.Position) * wind * CFrame.Angles(0, 0.95 * math.sin(w - 1.9), 0.07 * math.sin(w))
			f.beam.CurveSize0 = wide.X * 0.42
			f.beam.CurveSize1 = wide.X * 0.42
		end
	end
	local function furl(on: boolean)
		for _, f in flags do
			f.beam.Enabled = on
		end
	end

	--======================================================================
	-- THE CROWS
	--======================================================================
	type Crow = { r: number, h: number, w: number, phase: number, mid: Vector3, beat: number }
	local crows: { Crow } = {}
	local birds: { BasePart } = {}
	local birdTo: { CFrame } = {}
	local bodyOf, wingOf = kit:FindFirstChild("Bird_Body") :: MeshPart, kit:FindFirstChild("Bird_Wing") :: MeshPart
	local BIRD = 1.7 -- (a raven, and it has to be seen against a tower)
	local bodyOff = bodyOf.CFrame.Rotation + bodyOf.CFrame.Position * BIRD
	local wingOff = wingOf.CFrame.Rotation + wingOf.CFrame.Position * BIRD
	for i = 1, cfg.Crows do
		table.insert(crows, {
			r = random:NextNumber(18, 58),
			h = random:NextNumber(-14, 16),
			w = random:NextNumber(0.2, 0.34) * (if i % 4 == 0 then -1 else 1),
			phase = random:NextNumber(0, 6.28),
			mid = O + (if i % 3 == 0 then V(-52, 150, 60) else V(-172, 172, 48)),
			beat = random:NextNumber(8, 10.5),
		})
		for k = 1, 3 do
			local source = if k == 1 then bodyOf else wingOf
			local p = source:Clone()
			still(p)
			p.CastShadow = false
			p.Size *= BIRD
			p.Parent = world
			table.insert(birds, p)
		end
	end
	local function fly(t: number, driven: number) -- driven: 0..1, how far the wave has thrown them out
		for i, c in crows do
			local e = c.phase + t * c.w
			local d = math.sign(c.w)
			local r = c.r + cfg.Wave.Crows[1] * driven
			local p = c.mid + V(math.cos(e) * r, c.h + cfg.Wave.Crows[2] * driven + 3 * math.sin(t * 0.5 + c.phase), math.sin(e) * r)
			local ahead = V(-math.sin(e) * d, 0.08 * math.cos(t * 0.5 + c.phase), math.cos(e) * d)
			local body = CFrame.lookAlong(p, ahead) * CFrame.Angles(0, 0, 0.35 * d)
			-- some strokes, then a glide
			local work = math.clamp(math.sin(t * 0.9 + c.phase * 3) * 3 + 1.2, 0, 1)
			local up = 0.12 + 0.62 * work * math.sin(t * c.beat + c.phase)
			birdTo[i * 3 - 2] = body * bodyOff
			birdTo[i * 3 - 1] = body * CFrame.new(0.1 * BIRD, 0.05, 0) * CFrame.Angles(0, 0, up) * wingOff
			birdTo[i * 3] = body * CFrame.new(-0.1 * BIRD, 0.05, 0) * CFrame.Angles(0, 0, math.pi - up) * wingOff
		end
		Workspace:BulkMoveTo(birds, birdTo, Enum.BulkMoveMode.FireCFrameChanged)
	end

	--======================================================================
	-- THE COMPANY AND THE DEAD
	--======================================================================
	local bridge = cfg.Bridge
	local function road(z: number): number -- the height of what is walked on
		return if z < bridge.To then bridge.Top else cfg.Ground
	end
	local function ground(p: Vector3): number?
		return O.Y + road(p.Z - O.Z)
	end
	local function rootHeight(z: number): number
		local k = Springs.smooth((z - bridge.To + 1.5) / 3)
		return bridge.Top + (cfg.Ground - bridge.Top) * k
	end

	type Marcher = { w: Walkers.Walker, x: number, z: number, speed: number, seed: number, on: boolean }
	local company: { Marcher } = {}
	local dead: { Marcher } = {}
	local hero: Marcher? = nil
	local folk, graves = part("Folk"), part("Dead")
	local people = Instance.new("Folder")
	people.Name = "People"
	people.Parent = world

	local function enlist(source: Model, kind: string, carry: string, seed: number): Walkers.Walker?
		local m = source:Clone()
		m:PivotTo(CFrame.new(O + PARK + V(seed * 3, 0, 0)))
		m.Parent = people
		local w = Walkers.new(m, kind, carry, seed)
		if not w then
			m:Destroy()
		end
		task.wait()
		return w
	end

	-- the player's own body, as it stands in the lobby
	local function likeness(): Model?
		local player = Players.LocalPlayer
		local character = player.Character
		if not character then
			return nil
		end
		local was = character.Archivable
		character.Archivable = true
		local m = character:Clone()
		character.Archivable = was
		if not m then
			return nil
		end
		for _, d in m:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ForceField") or d:IsA("Tool") or d:IsA("Highlight") or d:IsA("Light") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			end
		end
		local humanoid = m:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				animator:Destroy()
			end
		end
		m.Name = "You"
		return m
	end

	local C = cfg.Company
	local n = 0
	for row = 1, C.Rows do
		for file, x in C.Files :: { number } do
			n += 1
			local carry = C.Carry[(n - 1) % #C.Carry + 1]
			local mine = row == C.Hero[1] and file == C.Hero[2]
			local w: Walkers.Walker? = nil
			if mine then
				local you = likeness()
				if you then
					-- a sword from the company's own store, in their hand
					local sword = (folk:FindFirstChild("sword") :: Model)
					local blade, hand, mineHand = sword:FindFirstChild("sword_arming"), sword:FindFirstChild("RightHand") :: BasePart?, you:FindFirstChild("RightHand") :: BasePart?
					w = enlist(you, "cured_villager", "none", n)
					local model = w and w.model
					mineHand = model and model:FindFirstChild("RightHand") :: BasePart?
					if w and blade and hand and mineHand then
						local copy = blade:Clone()
						local pieces: { Instance } = copy:GetDescendants()
						table.insert(pieces, copy)
						for _, d in pieces do
							if d:IsA("BasePart") then
								d.CFrame = mineHand.CFrame * hand.CFrame:ToObjectSpace(d.CFrame)
								d.Anchored = false
								d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
								local weld = Instance.new("WeldConstraint")
								weld.Part0, weld.Part1 = mineHand, d
								weld.Parent = d
							elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
								d:Destroy()
							end
						end
						copy.Parent = w.model
						w.carry = "upright"
						w.axis = sword:GetAttribute("Axis") :: Vector3 or w.axis
						w.fist = sword:GetAttribute("Fist") :: Vector3 or w.fist
					end
				end
			end
			if not w then
				w = enlist(folk:FindFirstChild(carry) :: Model, "cured_villager", carry, n)
			end
			if w then
				local m: Marcher = {
					w = w,
					x = x + (if mine then 0 else random:NextNumber(-0.3, 0.3)),
					z = C.Lead - (row - 1) * C.Between + (if mine then 0 else random:NextNumber(-0.35, 0.35)),
					speed = C.Speed,
					seed = n,
					on = false,
				}
				table.insert(company, m)
				if mine then
					hero = m
				end
			end
		end
	end
	for i, d in cfg.TheDead :: { any } do
		local source = graves:FindFirstChild(d.body)
		if source and source:IsA("Model") then
			local w = enlist(source, d.kind, "none", i) -- nothing in their hands: the arms hang
			if w then
				table.insert(dead, { w = w, x = d.x, z = d.z, speed = cfg.DeadSpeed * random:NextNumber(0.88, 1.1), seed = i, on = false })
			end
		end
	end

	local BACK = CFrame.Angles(0, math.pi, 0) -- they come toward +Z
	local function march(list: { Marcher }, since: number, dt: number, wander: number, fresh: boolean)
		for _, m in list do
			local z = m.z + m.speed * since
			local x = m.x + wander * math.noise(since * 0.4, m.seed * 3.7)
			local yaw = wander * 0.5 * math.noise(since * 0.3, m.seed * 1.9)
			local cf = CFrame.new(O + V(x, rootHeight(z) + m.w.sole, z)) * BACK * CFrame.Angles(0, yaw, 0)
			if fresh then
				m.w.motion.last = nil -- the feet are put down again under it
			end
			Walkers.step(m.w, dt, cf, ground)
			m.on = true
		end
	end
	local function dismiss(list: { Marcher })
		for _, m in list do
			if m.on then
				m.on = false
				Walkers.park(m.w, CFrame.new(O + PARK + V(m.seed * 3, 0, 0)))
			end
		end
	end

	--======================================================================
	-- A HAND OUT OF THE EARTH
	--======================================================================
	type Clod = { p: Part, from: Vector3, v: Vector3, spin: Vector3, rest: number }
	type Riser = { w: Walkers.Walker, at: Vector3, side: string, when: number, turn: number, crown: number, clods: { Clod }, dust: ParticleEmitter, broke: boolean, on: boolean }
	local risers: { Riser } = {}
	for i, r in cfg.Risers :: { any } do
		local source = graves:FindFirstChild(r.body)
		local w = if source and source:IsA("Model") then enlist(source, "undead_shambler", "none", 40 + i) else nil
		if w then
			local head = w.model:FindFirstChild("Head") :: BasePart
			local at = V(r.at.X, groundAt(r.at), r.at.Z)
			-- how high its hair is as it stands: bent, not as it was built
			w.bow = -12
			local there = w.root.CFrame
			for _ = 1, 3 do
				Walkers.step(w, 1 / 30, there, nil)
				task.wait()
			end
			local clods: { Clod } = {}
			for _ = 1, if i == 1 then 44 else 20 do
				local p = Instance.new("Part")
				p.Name = "Clod"
				local s = random:NextNumber(0.4, 1) ^ 2 * 0.2
				p.Size = V(s * random:NextNumber(0.8, 1.5), s * 0.8, s * random:NextNumber(0.7, 1.3))
				p.Material = Enum.Material.Ground
				p.Color = Color3.fromRGB(58, 46, 36):Lerp(Color3.fromRGB(92, 74, 54), random:NextNumber())
				still(p)
				p.Position = O + PARK
				p.Parent = world
				local e = random:NextNumber(0, 6.28)
				local out = random:NextNumber(0.6, 3.4)
				table.insert(clods, {
					p = p, from = at + V(math.cos(e) * 0.25, -0.1, math.sin(e) * 0.25),
					v = V(math.cos(e) * out, random:NextNumber(3, 9.5), math.sin(e) * out),
					spin = V(random:NextNumber(-9, 9), random:NextNumber(-9, 9), random:NextNumber(-9, 9)), rest = at.Y + s * 0.25,
				})
			end
			table.insert(risers, {
				w = w, at = at, side = r.side, when = r.when, turn = rad(r.turn),
				crown = head.Position.Y + head.Size.Y / 2 - w.root.Position.Y,
				clods = clods, broke = false, on = false,
				dust = emitter(point(world, O + at + V(0, 0.2, 0), V(0.8, 0.2, 0.8)), {
					Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(88, 78, 70)), LightInfluence = 1, Rate = 0, Enabled = false,
					Lifetime = NumberRange.new(0.7, 1.5), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(38, 38), Drag = 3,
					Acceleration = V(0, -3, 0), EmissionDirection = Enum.NormalId.Top, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 3) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
				}),
			})
		end
	end
	-- (a little moon of their own: what is told here is told by one hand)
	local grave = lamp(cfg.Risers[1].at + V(2.6, 6.4, 3.6), 15)
	grave.Shadows = true
	grave.Brightness = 3.2
	local function rise(t: number, dt: number, fresh: boolean)
		grave.Enabled = true
		for i, r in risers do
			local since = t - r.when
			if since < 0 then
				r.broke = false
			elseif not r.broke then
				r.broke = true
				r.dust:Emit(if i == 1 then 16 else 9)
			end
			for _, c in r.clods do
				local s = math.max(0, since)
				local p = c.from + c.v * s + V(0, -16 * s * s, 0)
				if p.Y < c.rest and s > 0.05 then
					local land = (c.v.Y + math.sqrt(c.v.Y ^ 2 + 64 * math.max(0, c.from.Y - c.rest + 0.2))) / 32
					local flat = c.from + c.v * land
					p = V(flat.X, c.rest, flat.Z)
					s = land
				end
				c.p.CFrame = CFrame.new(O + (if since < 0 then PARK else p)) * CFrame.Angles(c.spin.X * s, c.spin.Y * s, c.spin.Z * s)
			end
			-- the body stands in the earth up to its hair; the hand goes first, and pulls the rest after it
			local up = 1.5 * Springs.smooth((since - 0.28) / 1.1)
			local y = r.at.Y - r.crown - 0.12 + up
			local root = CFrame.new(O + V(r.at.X, y, r.at.Z)) * CFrame.Angles(0, r.turn, 0)
			local s = if r.side == "Right" then 1 else -1
			local shot = 1 - math.exp(-math.max(0, since) * 16)
			local down = Springs.smooth((since - 0.62) / 0.4)
			local shiver = 0.06 * math.exp(-math.max(0, since - 0.1) * 2)
			local h = (-1.5 + 2.35 * shot) * (1 - down) + 0.24 * down
			local reach = V(s * (0.25 + 0.35 * down) + shiver * math.noise(t * 17, i), 0, -(0.1 + 1.15 * down))
			local flat = root:VectorToWorldSpace(reach)
			r.w.hands[r.side] = {
				at = O + V(r.at.X + flat.X, r.at.Y + h + shiver * math.noise(t * 19, i + 5), r.at.Z + flat.Z),
				fingers = root:VectorToWorldSpace(V(0.12 * s, 1 - 1.1 * down, -0.12 - 0.9 * down)),
				palm = root:VectorToWorldSpace(V(0, -0.1 - 0.9 * down, -1 + 0.9 * down)),
				weight = 1,
			}
			r.w.open = { [r.side] = -1 + 1.5 * Springs.smooth((since - 0.16) / 0.3) - 0.9 * down }
			r.w.look = Workspace.CurrentCamera.CFrame.Position
			if fresh then
				r.w.motion.last = nil
			end
			Walkers.step(r.w, dt, root, function()
				return root.Position.Y - r.w.sole
			end)
			r.on = true
		end
	end
	local function bury()
		grave.Enabled = false
		for i, r in risers do
			if r.on then
				r.on = false
				Walkers.park(r.w, CFrame.new(O + PARK + V((40 + i) * 3, 0, 0)))
				for _, c in r.clods do
					c.p.Position = O + PARK
				end
				r.dust:Clear()
			end
		end
	end

	--======================================================================
	-- THE DEEP ROOM AND THE KING
	--======================================================================
	local deep = part("Deep") :: Model
	deep:PivotTo(CFrame.new(DEEP))
	deep.Parent = world
	local rune = deep:FindFirstChild("Deep_Rune") :: BasePart
	local well = point(world, DEEP + V(0, 2.2, 0))
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(176, 214, 236)
	glow.Range = 46
	glow.Shadows = true
	glow.Brightness = 0.05 -- (never quite out: what it lights is worked out before the picture comes)
	glow.Parent = well
	local fill = Instance.new("PointLight") -- what the walls give back
	fill.Color = Color3.fromRGB(120, 150, 180)
	fill.Range = 60
	fill.Brightness = 0
	fill.Shadows = false
	fill.Parent = point(world, DEEP + V(0, 15, 0))
	local rim = Instance.new("PointLight") -- a torch left at the stair, behind him
	rim.Color = Color3.fromRGB(255, 190, 134)
	rim.Range = 26
	rim.Brightness = 0
	rim.Shadows = true
	rim.Parent = point(world, DEEP + V(7.5, 8.5, 24))
	local shafts: { Beam } = {}
	for i, w in { 9.4, 5.6, 14 } do
		local base = point(world, DEEP)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = V(0, 33 - i, 0), V(0, 0.4, 0)
		a0.Parent, a1.Parent = base, base
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Texture = cfg.ShaftImage
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0, beam.Width1 = w, w
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(Color3.fromRGB(190, 224, 244))
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = base
		table.insert(shafts, beam)
	end
	-- (over the half of the well before him: on the other side stands the camera, and what passes close to it is a white blot)
	local motes = emitter(point(world, DEEP + V(0.5, 3, 4.1), V(5, 0.4, 2)), {
		Texture = SMOKE, -- (so small that only its soft middle is seen: dust in the light)
		Color = ColorSequence.new(Color3.fromRGB(206, 232, 248)),
		LightEmission = 1, LightInfluence = 0, Rate = 26, Lifetime = NumberRange.new(2.5, 5), Speed = NumberRange.new(1.2, 2.8),
		SpreadAngle = Vector2.new(9, 9), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.036), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.35), EmissionDirection = Enum.NormalId.Top, Enabled = false,
	})
	local vapour = emitter(point(world, DEEP + V(0, 3, 0), V(8, 0.4, 8)), {
		Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(150, 178, 200)), LightEmission = 0.4, LightInfluence = 0.4,
		Rate = 7, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(0.8, 1.8), SpreadAngle = Vector2.new(24, 24),
		RotSpeed = NumberRange.new(-14, 14), Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top, Enabled = false,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.88), NumberSequenceKeypoint.new(1, 1) }),
	})

	local K = cfg.King
	-- one skin from the crown to the boots (tools/zombie/Cast: living_king). Until 0.60.0 he was forty pieces, with a cloak
	-- moved by hand behind them, and he looked it.
	local king = enlist(graves:FindFirstChild("living_king") :: Model, "living_king", "none", 3)
	-- what he draws out of the well: threads of light from the water to the ends of his fingers
	type Thread = { beam: Beam, seed: number, late: number }
	local threads: { Thread } = {}
	if king then
		local band = king.model:FindFirstChild("Crown")
		if band and band:IsA("BasePart") then
			band.Color = K.Gold -- (the gold it wears by day goes green in this blue light)
		end
		for i, tip in K.Threads do
			local hand = king.model:FindFirstChild(tip.side .. "Hand")
			local bone = hand and hand:FindFirstChild(tip.side .. "Hand" .. tip.finger, true)
			if bone and bone:IsA("Bone") then
				local from = Instance.new("Attachment")
				from.CFrame = CFrame.Angles(0, 0, rad(90)) -- (a beam leaves along its attachment's X: straight up)
				from.Parent = point(world, DEEP + tip.from)
				local beam = Instance.new("Beam")
				beam.Attachment0, beam.Attachment1 = from, bone
				beam.Texture = cfg.ShaftImage
				beam.TextureMode = Enum.TextureMode.Stretch
				beam.TextureSpeed = 0
				beam.FaceCamera = true
				beam.Segments = 16
				beam.Width0, beam.Width1 = 0.2, 0.05
				beam.CurveSize0, beam.CurveSize1 = 1.4, 0
				beam.LightEmission = 1
				beam.LightInfluence = 0
				beam.Color = ColorSequence.new(Color3.fromRGB(196, 228, 246))
				beam.Transparency = NumberSequence.new(1)
				beam.Parent = world
				table.insert(threads, { beam = beam, seed = i * 3.7, late = tip.late })
			end
		end
	end
	local kingOn = false
	local function steps(r: number): number -- the two steps round the well
		return 0.55 * Springs.smooth((10.7 - r) / 0.8) + 0.55 * Springs.smooth((8.95 - r) / 0.8)
	end
	local function kingGround(p: Vector3): number?
		local r = V(p.X - DEEP.X, 0, p.Z - DEEP.Z).Magnitude
		return DEEP.Y + (if r < 8.7 then 1.1 elseif r < 10.4 then 0.55 else 0)
	end
	-- a value led through moments: { when, value } ...
	local function through(keys: { { any } }, t: number): any
		if t <= keys[1][1] then
			return keys[1][2]
		end
		for i = 2, #keys do
			local k, before = keys[i], keys[i - 1]
			if t < k[1] then
				local e = Springs.smooth((t - before[1]) / (k[1] - before[1]))
				local x, y = before[2], k[2]
				return if typeof(x) == "Vector3" then x:Lerp(y, e) else x + (y - x) * e
			end
		end
		return keys[#keys][2]
	end
	local function crown(t: number, dt: number, fresh: boolean)
		if not king then
			return
		end
		local z = math.max(K.To, K.From - K.Speed * (t - K.Seconds[1]))
		local stop = K.Seconds[1] + (K.From - K.To) / K.Speed
		-- he comes to rest over the last step instead of stopping dead
		local soft = K.To + 0.5
		if z < soft then
			local over = t - (stop - 0.5 / K.Speed)
			z = K.To + 0.5 * math.exp(-over * K.Speed / 0.5)
		end
		if fresh then
			king.motion.last = nil
		end
		-- his hands (configs/Opening.King): one goes out, stops short of it, goes on; then the other. What he took hold of
		-- pulls at them: they shake, more and more
		local shake = through(K.Shake, t)
		king.open = {}
		for side, h in K.Hands do
			local n = if side == "Right" then 0 else 9.3
			local by = V(math.noise(t * 5.1, n), math.noise(t * 6.3, n + 4), math.noise(t * 4.7, n + 8)) * shake
			king.hands[side] = {
				at = DEEP + through(h.at, t) + by,
				fingers = through(h.fingers, t),
				palm = through(h.palm, t),
				weight = through(h.weight, t),
			};
			(king.open :: any)[side] = through(h.open, t) + 1.6 * shake * math.noise(t * 7, n + 2)
		end
		king.bow = through(K.Bow, t)
		king.look = DEEP + through(K.Look, t)
		Walkers.step(king, dt, CFrame.new(DEEP + V(0.15 * math.sin(t * 0.8), steps(z) + king.sole, z)), kingGround)
		kingOn = true
		local lit = through(K.Lit, t)
		for _, th in threads do
			local on = math.clamp(lit * 1.5 - th.late, 0, 1) * (0.78 + 0.3 * math.noise(t * 3.1, th.seed))
			th.beam.Enabled = on > 0.01
			th.beam.CurveSize0 = 1.5 + 1.1 * math.noise(t * 0.9, th.seed)
			th.beam.Width0 = 0.16 + 0.1 * on
			th.beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, 1 - 0.75 * on),
				NumberSequenceKeypoint.new(0.85, 1 - 0.9 * on),
				NumberSequenceKeypoint.new(1, 1 - 0.3 * on),
			})
		end
	end
	local function uncrown()
		if king and kingOn then
			kingOn = false
			Walkers.park(king, CFrame.new(O + PARK))
			for _, th in threads do
				th.beam.Enabled = false
			end
		end
	end
	local function swell(t: number)
		-- it wakes as he comes near, and leaps when his fingers open over it
		-- (the engine works out a light's shadows only after the camera has jumped here, up to two seconds late, and until then
		-- the light goes through every pillar: so it is almost out at first, and only the pale shaft over the well is seen)
		local lit = 0.12 + 0.88 * Springs.smooth((t - 16.6) / 1.6)
		local near = Springs.smooth((t - 15.2) / 5)
		local wake = Springs.smooth((t - 21.3) / 2.2)
		local beat = 1 + 0.06 * math.sin(t * 7.3) + 0.05 * math.sin(t * 11.9)
		glow.Brightness = (0.6 + 1.8 * near + 3.4 * wake) * beat * lit
		glow.Range = 34 + 20 * near + 6 * wake
		fill.Brightness = (0.12 + 0.45 * near + 0.45 * wake) * beat * lit
		rim.Brightness = 1.15 * (1 + 0.09 * math.sin(t * 9.1) + 0.06 * math.sin(t * 15.7))
		rune.Color = Color3.fromRGB(20, 25, 34):Lerp(Color3.fromRGB(150, 186, 236), math.clamp(0.12 + 0.75 * near + wake, 0, 1) * math.min(1, beat))
		for i, beam in shafts do
			beam.Transparency = NumberSequence.new(1 - math.clamp((0.16 + 0.26 * near + 0.5 * wake) * beat / (0.7 + 0.5 * i), 0, 1))
		end
	end

	--======================================================================
	-- DUST AND MIST
	--======================================================================
	local dust = emitter(point(world, O + V(0, 2.2, 146), V(15, 0.4, 34)), {
		Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(206, 176, 138)), LightInfluence = 1, Rate = 16, Lifetime = NumberRange.new(1.8, 3),
		Speed = NumberRange.new(0.5, 1.6), SpreadAngle = Vector2.new(50, 50), RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360), Enabled = false,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.87), NumberSequenceKeypoint.new(1, 1) }),
	})
	local mist = emitter(point(world, O + V(0, 2.5, 128), V(46, 0.5, 70)), {
		Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(126, 140, 162)), LightInfluence = 0.75, LightEmission = 0.1, Rate = 13, Lifetime = NumberRange.new(7, 10),
		Speed = NumberRange.new(0.3, 1), SpreadAngle = Vector2.new(80, 80), RotSpeed = NumberRange.new(-7, 7), Rotation = NumberRange.new(0, 360), Enabled = false,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12), NumberSequenceKeypoint.new(1, 24) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.82), NumberSequenceKeypoint.new(0.8, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		ZOffset = -4,
	})

	-- a cold light that goes before the dead: their faces are seen, and the mist round them
	local cold = Instance.new("PointLight")
	cold.Color = Color3.fromRGB(150, 176, 220)
	cold.Range = 40
	cold.Brightness = 0.6
	cold.Shadows = true
	cold.Enabled = false
	local coldAt = point(world, O + V(9, 11, 157))
	cold.Parent = coldAt
	-- and one behind them, under the gate: they come out of it as shapes, with their shadows before them
	local behind = Instance.new("SpotLight")
	behind.Color = Color3.fromRGB(178, 208, 246)
	behind.Range = 60
	behind.Angle = 100
	behind.Brightness = 9
	behind.Face = Enum.NormalId.Back
	behind.Shadows = true
	behind.Enabled = false
	behind.Parent = point(world, O + V(1, 13, 101))

	--======================================================================
	-- THE LIGHT
	--======================================================================
	local kept: { [string]: any } = {}
	local aside: { { thing: Instance, on: boolean? } } = {}
	local groundWas: { [Enum.Material]: Color3 } = {}
	local waterWas = terrain.WaterColor
	local shelf = Instance.new("Folder") -- (never in the world: what was in Lighting waits in it)
	local own: { Instance } = {}
	local air: Atmosphere, tone: ColorCorrectionEffect, bloom: BloomEffect, rays: SunRaysEffect, lens: DepthOfFieldEffect, sky: Sky
	local lit: string? = nil
	local clouds = terrain:FindFirstChildOfClass("Clouds")
	local cloudsWere: { [string]: any }? = nil
	local look: any = nil

	local function make(class: string, name: string): any
		local e = Instance.new(class :: any)
		e.Name = name
		e.Parent = Lighting
		table.insert(own, e)
		return e
	end
	local function takeLight()
		for _, l in cfg.Light do
			for k in l.Lighting do
				if kept[k] == nil then
					kept[k] = (Lighting :: any)[k]
				end
			end
		end
		for name, color in cfg.Soil do
			local material = (Enum.Material :: any)[name]
			groundWas[material] = terrain:GetMaterialColor(material)
			terrain:SetMaterialColor(material, color)
		end
		terrain.WaterColor = cfg.Water
		for _, thing in Lighting:GetChildren() do
			if thing:IsA("PostEffect") then
				table.insert(aside, { thing = thing, on = thing.Enabled })
				thing.Enabled = false
			elseif thing:IsA("Atmosphere") or thing:IsA("Sky") then
				table.insert(aside, { thing = thing })
				thing.Parent = shelf
			end
		end
		if clouds then
			cloudsWere = { Enabled = clouds.Enabled, Cover = clouds.Cover, Density = clouds.Density, Color = clouds.Color }
		end
		sky = make("Sky", "OpeningSky")
		sky.StarCount = 0 -- (they are painted)
		sky.MoonAngularSize = 0
		air = make("Atmosphere", "OpeningAir")
		tone = make("ColorCorrectionEffect", "OpeningTone")
		bloom = make("BloomEffect", "OpeningBloom")
		rays = make("SunRaysEffect", "OpeningRays")
		lens = make("DepthOfFieldEffect", "OpeningLens")
		lens.Enabled = false
	end
	local function set_(target: any, values: { [string]: any })
		for k, v in values do
			target[k] = v
		end
	end
	local LIT = Color3.fromRGB(226, 112, 42)
	local function light(name: string)
		if lit == name then
			return
		end
		lit = name
		look = cfg.Light[name]
		local painted = cfg.Skies[look.Sky]
		if painted and sky.SkyboxUp ~= painted.up then
			for _, face in { "SkyboxBk", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxDn" } do
				(sky :: any)[face] = painted.side
			end
			sky.SkyboxUp = painted.up
		end
		sky.SunAngularSize = look.Sun
		sky.CelestialBodiesShown = look.Sun > 0
		set_(Lighting, look.Lighting)
		set_(air, look.Air)
		set_(tone, look.Tone)
		set_(bloom, look.Bloom)
		set_(rays, look.Rays)
		rays.Enabled = look.Rays.Intensity > 0
		if clouds then
			clouds.Enabled = look.Clouds ~= nil
			set_(clouds, look.Clouds or {})
		end
		for _, w in windows do
			w.p.Material = if look.Windows == "lit" then Enum.Material.Neon else Enum.Material.Slate
			w.p.Color = if look.Windows == "lit" then LIT else Color3.fromRGB(30, 26, 26)
		end
	end
	local function flash(t: number, wave: boolean)
		local f = 0
		for _, at_ in cfg.Flashes :: { number } do
			local d = t - at_
			if d >= 0 and d < 0.7 then
				f = math.max(f, math.exp(-d * 9))
			end
		end
		-- (and the wave, as it goes over whoever is watching)
		local over = if wave then math.exp(-((t - cfg.Jolts[2][1]) / 0.22) ^ 2) else 0
		Lighting.ExposureCompensation = look.Lighting.ExposureCompensation + 1.5 * f + 0.9 * over
		Lighting.OutdoorAmbient = look.Lighting.OutdoorAmbient:Lerp(Color3.fromRGB(196, 210, 236), f * 0.85)
		tone.Brightness = look.Tone.Brightness + 0.10 * f
	end
	local function gutter(t: number) -- the windows go out, from the top of the towers down
		for _, w in windows do
			local left = w.out - t
			if left <= 0 then
				if w.p.Material == Enum.Material.Neon then
					w.p.Material = Enum.Material.Slate
					w.p.Color = Color3.fromRGB(16, 16, 20)
				end
			elseif left < 0.35 then
				w.p.Color = Color3.fromRGB(16, 16, 20):Lerp(LIT, if math.noise(t * 23, w.out * 9) > -0.1 then left / 0.35 else 0.15)
			end
		end
	end

	--======================================================================
	-- THE CAMERA AND THE CLOCK
	--======================================================================
	local camera = Workspace.CurrentCamera
	local shotNow: any = nil
	local boot: (() -> ())? = nil

	local function shotAt(t: number): any
		local shots = cfg.Shots
		for i = #shots, 1, -1 do
			if t >= shots[i].at then
				return shots[i]
			end
		end
		return shots[1]
	end

	local broad = 1
	local function film(shot: any, t: number)
		broad = Lens.broad(camera.ViewportSize)
		local x = Lens.ease(shot.ease, (t - shot.at) / (shot.to - shot.at))
		local home = if shot.deep then DEEP elseif shot.follow and hero then hero.w.root.Position else O
		local eye, aim, fov = Lens.path(shot.cam, x)
		eye, aim = home + eye, home + aim
		local unrest = shot.shake
		for _, j in cfg.Jolts :: { { number } } do
			if t >= j[1] then
				unrest += j[2] * 2.4 * math.exp(-(t - j[1]) / j[3])
			end
		end
		camera.CameraType = Enum.CameraType.Scriptable
		-- (a knock is quicker than a hand)
		camera.CFrame = CFrame.lookAt(eye, aim) * Lens.hand(t, shot.shake) * Lens.hand(t * 9, unrest - shot.shake, 50)
		camera.FieldOfView = Lens.open(fov, broad)
		if shot.focus then
			lens.Enabled = true
			lens.FocusDistance = (aim - eye).Magnitude
			lens.InFocusRadius = shot.focus[1]
			lens.FarIntensity = shot.focus[2]
			lens.NearIntensity = shot.focus[3]
		else
			lens.Enabled = false
		end
	end

	local self = {} :: any

	function self.update(t: number, dt: number)
		local shot = shotAt(t)
		local fresh = shot ~= shotNow
		local before = shotNow
		shotNow = shot
		local who = {}
		for _, name in shot.who do
			who[name] = true
		end
		light(shot.light)
		if shot.dark then
			flash(t, who.wave == true)
			if look.Windows == "lit" then
				gutter(t)
			end
		end
		if fresh then
			furl(who.flags == true)
			dust.Enabled, mist.Enabled = who.dust == true, who.mist == true
			motes.Enabled, vapour.Enabled = who.king == true, who.king == true
			cold.Enabled, behind.Enabled = who.dead == true, who.dead == true
			wither(if shot.dark and not who.wave then math.huge else 0)
			if not who.wave then
				unblaze()
			end
			for _, e in { { dust, who.dust }, { mist, who.mist }, { motes, who.king }, { vapour, who.king } } :: { any } do
				if not e[2] then
					e[1]:Clear() -- (what was let out in another picture is not carried into this one)
				end
			end
			if who.mist and not (before and table.find(before.who, "mist")) then
				mist:Emit(60)
			end
			if who.king then
				motes:Emit(50)
				vapour:Emit(8)
			end
		end
		local reach = if who.wave then ring(t) else 0
		if who.wave then
			wither(reach)
			blaze(t, camera.CFrame.Position)
		end
		if who.wheat then
			wheat(t, reach)
		end
		if who.flags then
			flutter(t)
		end
		if who.crows then
			fly(t, if who.wave then 1 - math.exp(-math.max(0, t - cfg.Wave.At) * 0.8) else 0)
		end
		if who.company then
			march(company, t - 8.6, dt, 0.16, fresh and not (before and table.find(before.who, "company")))
			if boot then
				for _, m in company do
					for _ = 1, Walkers.steps(m.w) do
						boot()
					end
				end
			end
		else
			dismiss(company)
		end
		if who.dead then
			march(dead, t - 27, dt, 0.7, fresh)
			coldAt.Position = O + V(9, 11, 157 + cfg.DeadSpeed * (t - 27))
		else
			dismiss(dead)
		end
		if who.hand then
			rise(t, dt, fresh)
		else
			bury()
		end
		if who.king then
			crown(t, dt, fresh and not (before and table.find(before.who, "king")))
			swell(t)
		else
			uncrown()
		end
		film(shot, t)
	end

	-- To look at one moment (the tools and the warming-up before the first picture): what moves is run up to it.
	function self.seek(t: number)
		local shot = shotAt(t)
		shotNow = nil
		for i = 24, 0, -1 do
			self.update(math.max(shot.at, t - i / 30), 1 / 30)
		end
	end

	function self.assets(): { Instance }
		return { world }
	end

	function self.sound(fn: () -> ())
		boot = fn
	end

	-- The light and the camera as they were (the last picture is the lobby's own).
	function self.restore()
		if not next(kept) then
			return
		end
		for _, e in own do
			e:Destroy()
		end
		table.clear(own)
		for k, v in kept do
			(Lighting :: any)[k] = v
		end
		table.clear(kept)
		for _, a_ in aside do
			if a_.on ~= nil then
				(a_.thing :: PostEffect).Enabled = a_.on
			else
				a_.thing.Parent = Lighting
			end
		end
		table.clear(aside)
		if clouds and cloudsWere then
			set_(clouds, cloudsWere)
		end
		for material, color in groundWas do
			terrain:SetMaterialColor(material, color)
		end
		terrain.WaterColor = waterWas
		lit = nil
	end

	function self.destroy()
		self.restore()
		world:Destroy()
		shelf:Destroy()
		terrain:FillBlock(CFrame.new(landFrom + landSize / 2), landSize + V(8, 8, 8), Enum.Material.Air)
	end

	takeLight()
	return self
end

return Stage
