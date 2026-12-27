--!strict
--[[
	Scene
	The stage of the album's pictures (configs/AlbumFilm): the house, the winter road, the chapel, the deep room, and the
	people who act in them. The film in the lobby plays on it (Client/UI/AlbumFilm), and the pictures themselves were
	photographed on it (a capture of the stage, made a print by `node tools/ui/album.js print`), at the first moment of each scene: so a picture and its scene begin as the same
	image, and the one can come alive out of the other.

	`kit` is ServerStorage.Assets.Album (tools/LoadAlbum): `Sets` with a model for each place, `Things` with the small pieces,
	`Folk` with the people. The scene clones what it needs, moves only its own clones, and gives the light and the camera back.

	Location: ReplicatedStorage.Shared.Album.Scene
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Dummy = require(script.Parent.Parent.Anim.Dummy)

local Scene = {}

local FACES = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }

type Actor = { body: Dummy.Body, def: any, rest: any, seed: number }
export type Scene = {
	build: (id: string) -> (),
	show: (id: string) -> (),
	update: (id: string, t: number) -> (),
	color: (sepia: number) -> (),
	roots: () -> { Instance },
	restore: () -> (),
	destroy: () -> (),
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- keys { { at, degrees } } at `t`, soft at both ends
local function yaw(keys: { { number } }, t: number): number
	local last = keys[1]
	for i = 2, #keys do
		local k = keys[i]
		if t < k[1] then
			return last[2] + (k[2] - last[2]) * smooth((t - last[1]) / math.max(1e-3, k[1] - last[1]))
		end
		last = k
	end
	return last[2]
end

function Scene.new(kit: Instance, film: any): Scene
	local world = Instance.new("Folder")
	world.Name = "TLK_AlbumScene"
	world.Parent = Workspace
	local sets: { [string]: Model } = {}
	local shown: { [string]: { root: Model, actors: { Actor }, things: { [string]: { model: PVInstance, def: any } }, lights: { { light: Light, base: number, seed: number } } } } = {}
	local now: string? = nil

	local function clone(shelf: string, name: string): Model
		local box = kit:FindFirstChild(shelf)
		local source = box and box:FindFirstChild(name)
		assert(source, "the album's kit has no " .. shelf .. "." .. name)
		return source:Clone() :: Model
	end

	-- The ground of a set under a place. The floors are flat; the winter land says its heights itself (tools/LoadAlbum), and
	-- a place on it is as many studs over the snow as its Y says.
	local lands: { [string]: { rows: { { number } }, x: number, z: number, step: number } } = {}
	local function grounded(set: any, at: CFrame): CFrame
		if not set.uneven then
			return at
		end
		local land = lands[set.name]
		if not land then
			local value = sets[set.name]:FindFirstChild("Heights") :: StringValue
			local rows = {}
			for _, line in string.split(value.Value, "\n") do
				local row = {}
				for _, n in string.split(line, " ") do
					table.insert(row, tonumber(n) or 0)
				end
				table.insert(rows, row)
			end
			land = { rows = rows, x = value:GetAttribute("X") :: any, z = value:GetAttribute("Z") :: any, step = value:GetAttribute("Step") :: any }
			lands[set.name] = land
		end
		local where = at.Position - (film.Sets[set.name].at :: Vector3)
		local i, j = (where.X - land.x) / land.step + 1, (where.Z - land.z) / land.step + 1
		i, j = math.clamp(i, 1, #land.rows[1] - 0.001), math.clamp(j, 1, #land.rows - 0.001)
		local i0, j0 = math.floor(i), math.floor(j)
		local u, v = i - i0, j - j0
		local a, b = land.rows[j0], land.rows[j0 + 1]
		local h = (a[i0] * (1 - u) + a[i0 + 1] * u) * (1 - v) + (b[i0] * (1 - u) + b[i0 + 1] * u) * v
		return CFrame.new(0, h, 0) * at
	end

	local function setOf(name: string): any
		local def = film.Sets[name]
		def = table.clone(def)
		def.name = name
		if not sets[name] then
			local m = clone("Sets", def.model or name)
			m:PivotTo(CFrame.new(def.at))
			m.Parent = world
			sets[name] = m
		end
		return def
	end

	local function build(id: string)
		if shown[id] then
			return
		end
		local pic = film.Pictures[id]
		local set = setOf(pic.set)
		local origin = CFrame.new(set.at)
		local root = Instance.new("Model")
		root.Name = "Picture_" .. id
		local things = {}
		for i, def in pic.things or {} do
			local m = clone("Things", def.name)
			if def.scale then
				m:ScaleTo(def.scale)
			end
			local at = origin * def.at
			m:PivotTo(if def.drop then grounded(set, at) else at)
			m.Parent = root -- (what lies on something else, or in a hand, is put there by `update`)
			things[def.id or (def.name .. i)] = { model = m, def = def }
		end
		local actors: { Actor } = {}
		for i, def in pic.folk or {} do
			local m = clone("Folk", def.who)
			m.Parent = root
			local rest = film.Rest[m:GetAttribute("Rest") or "plain"]
			table.insert(actors, { body = Dummy.read(m), def = def, rest = rest, seed = i * 7.3 })
		end
		for _, l in pic.lights or {} do
			local p = Instance.new("Part")
			p.Name = "Lamp"
			p.Size = Vector3.new(0.2, 0.2, 0.2)
			p.Transparency = 1
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			p.CFrame = origin * CFrame.new(l.at)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = l.color, l.range, l.power
			light.Shadows = l.shadows ~= false
			light:SetAttribute("Flicker", l.flicker or 0)
			light.Parent = p
			p.Parent = root
		end
		if pic.snow then
			-- it falls through the whole picture, from over the eye to well behind what is looked at
			local p = Instance.new("Part")
			p.Name = "Snow"
			p.Size = Vector3.new(60, 1, 60)
			p.Transparency = 1
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			p.CFrame = CFrame.new(set.at + pic.cam.eye:Lerp(pic.cam.aim, 0.6) + Vector3.new(0, 15, 0))
			local e = Instance.new("ParticleEmitter")
			e.Texture = film.Flake
			e.Rate = pic.snow
			e.Lifetime = NumberRange.new(7, 9)
			e.Speed = NumberRange.new(2.2, 3.4)
			e.EmissionDirection = Enum.NormalId.Bottom
			e.SpreadAngle = Vector2.new(12, 12)
			e.Acceleration = Vector3.new(0.35, 0, 0.2)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1, 0.05), NumberSequenceKeypoint.new(1, 0.1, 0.05) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.9, 0.1), NumberSequenceKeypoint.new(1, 1) })
			e.LightInfluence = 0.7
			e.Color = ColorSequence.new(Color3.fromRGB(244, 248, 255))
			e.Parent = p
			p.Parent = root
		end
		root.Parent = world
		local lights = {}
		for _, d in root:GetDescendants() do
			if d:IsA("Light") then
				table.insert(lights, { light = d, base = d.Brightness, seed = #lights * 3.1 })
			end
		end
		shown[id] = { root = root, actors = actors, things = things, lights = lights }
	end

	--======================================================================
	-- light and lens: kept, and given back
	--======================================================================
	local kept: { [string]: any } = {}
	local aside: { { thing: Instance, on: boolean? } } = {}
	local shelf = Instance.new("Folder")
	local own: { Instance } = {}
	local air: Atmosphere, tone: ColorCorrectionEffect, bloom: BloomEffect, sky: Sky, old: ColorCorrectionEffect
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	local cloudsOn = clouds and clouds.Enabled
	local lit: string? = nil
	local clear: { [string]: string } = {}

	local function make(class: string): any
		local e = Instance.new(class :: any)
		e.Name = "Album" .. class
		e.Parent = Lighting
		table.insert(own, e)
		return e
	end
	local function takeLight()
		for _, preset in film.Light do
			for k in preset.Lighting do
				if kept[k] == nil then
					kept[k] = (Lighting :: any)[k]
				end
			end
		end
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
			clouds.Enabled = false
		end
		sky, air, tone, bloom, old = make("Sky"), make("Atmosphere"), make("ColorCorrectionEffect"), make("BloomEffect"), make("ColorCorrectionEffect")
		sky.StarCount = 3000
		for _, face in FACES do
			clear[face] = (sky :: any)[face]
		end
	end
	local function apply(target: any, values: { [string]: any })
		for k, v in values do
			target[k] = v
		end
	end

	local self = {} :: any

	function self.show(id: string)
		if not next(kept) then
			takeLight()
		end
		local pic = film.Pictures[id]
		build(id)
		for other, s in shown do
			s.root.Parent = if other == id then world else nil
		end
		-- the light is written again and again: something else in the lobby may be writing it too
		local preset = film.Light[pic.light]
		lit = pic.light
		apply(Lighting, preset.Lighting)
		apply(air, preset.Air)
		apply(tone, preset.Tone)
		apply(bloom, preset.Bloom)
		-- a grey sky without a sun, or the engine's own
		local over = preset.Sky and film.Skies[preset.Sky]
		sky.CelestialBodiesShown = over == nil
		for _, face in FACES do
			(sky :: any)[face] = if over then (if face == "SkyboxUp" or face == "SkyboxDn" then over.up else over.side) else clear[face]
		end
		now = id
	end

	-- 1: an old brown print. 0: life.
	function self.color(sepia: number)
		if old then
			old.Saturation = -sepia
			old.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 214, 160), sepia)
			old.Contrast = 0.08 * sepia
		end
	end

	function self.update(id: string, t: number)
		if now ~= id then
			self.show(id)
		end
		local pic = film.Pictures[id]
		local s = shown[id]
		local set = film.Sets[pic.set]
		local origin = CFrame.new(set.at)
		local setDef = { name = pic.set, uneven = set.uneven }
		if lit then
			apply(Lighting, film.Light[lit].Lighting)
		end

		-- things that move by themselves first: somebody may be riding on one
		for _, thing in s.things do
			local m = thing.def.motion
			if m then
				local at = origin * thing.def.at
				if m.by then
					at = CFrame.new(m.by * math.clamp(t / m.seconds, 0, 1)) * at
				end
				if thing.def.drop then
					at = grounded(setDef, at)
				end
				if m.swing then
					at *= CFrame.Angles(math.rad(m.swing) * math.sin(t * (m.beat or 2)), 0, 0)
				end
				if m.shake then
					at *= CFrame.new(0, math.abs(math.noise(t * 3.1, 2.2)) * m.shake, 0) * CFrame.Angles(math.noise(t * 2.3, 5) * m.shake * 0.12, 0, math.noise(t * 2, 9) * m.shake * 0.12)
				end
				thing.model:PivotTo(at)
			end
		end
		for _, thing in s.things do
			if thing.def.on then
				thing.model:PivotTo(s.things[thing.def.on].model:GetPivot() * thing.def.at)
			end
		end

		for _, a in s.actors do
			local def = a.def
			local pose = Dummy.keyed(def.keys, t)
			local at: CFrame = def.at
			if def.turns then
				at *= CFrame.Angles(0, math.rad(yaw(def.turns, t)), 0)
			end
			if def.walk then
				local w = def.walk
				local x = math.clamp((t - w.from) / (w.to - w.from), 0, 1)
				-- (an even pace: a foot must not slide)
				at = CFrame.new((w.by :: Vector3) * x) * at
				if t >= w.from and x < 1 then
					pose = Dummy.add(pose, Dummy.walk((t - w.from) * w.beat + a.seed, w.long or 1))
				end
			end
			-- they breathe, and nobody's head is a stone
			pose = Dummy.add(pose, {
				Waist = { math.sin(t * 1.7 + a.seed) * 0.9, 0, math.noise(t * 0.25, a.seed) * 1.4 },
				Neck = { math.noise(t * 0.4, a.seed, 3) * 3 - math.sin(t * 1.7 + a.seed) * 0.5, math.noise(t * 0.3, a.seed, 8) * 5, 0 },
				RightShoulder = { math.noise(t * 0.35, a.seed, 1) * 2, 0, 0 },
				LeftShoulder = { math.noise(t * 0.35, a.seed, 5) * 2, 0, 0 },
			})
			-- (a boot goes a little way into the snow)
			local place = if def.on then s.things[def.on].model:GetPivot() * at else grounded(setDef, origin * at) * CFrame.new(0, if setDef.uneven then -0.17 else 0, 0)
			Dummy.set(a.body, place, pose, a.rest)
			for _, h in def.holds or {} do
				local thing = s.things[h.id]
				local limb = Dummy.limb(a.body, h.limb or "RightHand")
				if not (thing and limb) then
					continue
				end
				if h.how == "both" then
					-- carried on both hands: its X from the left one to the right one
					local l, r = Dummy.limb(a.body, "LeftHand"), Dummy.limb(a.body, "RightHand")
					if l and r then
						local x = (r.Position - l.Position).Unit
						local z = x:Cross(Vector3.yAxis).Unit
						thing.model:PivotTo(CFrame.fromMatrix((l.Position + r.Position) / 2, x, z:Cross(x), z) * h.at)
					end
				elseif h.how == "upright" then
					thing.model:PivotTo(CFrame.new(limb.Position) * place.Rotation * h.at)
				else
					thing.model:PivotTo(limb * h.at)
				end
			end
		end
		for _, l in s.lights do
			local f = tonumber(l.light:GetAttribute("Flicker")) or 0
			if f > 0 then
				l.light.Brightness = l.base * (1 + f * (math.noise(t * 6.5, l.seed) + 0.6 * math.noise(t * 15, l.seed + 9)))
			end
		end

		local cam = pic.cam
		local k = smooth(t / pic.seconds) * 0.75 + math.clamp(t / pic.seconds, 0, 1) * 0.25
		local eye: Vector3 = cam.eye:Lerp(cam.eye2 or cam.eye, k)
		local aim: Vector3 = cam.aim:Lerp(cam.aim2 or cam.aim, k)
		local hand = CFrame.Angles(math.rad(0.12 * math.noise(t * 0.7, 1.3)), math.rad(0.14 * math.noise(t * 0.6, 7.1)), math.rad(0.1 * math.noise(t * 0.4, 4.7)))
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(set.at + eye, set.at + aim) * (if t <= 0 then CFrame.identity else hand)
		camera.FieldOfView = cam.fov + ((cam.fov2 or cam.fov) - cam.fov) * k
	end

	function self.roots(): { Instance }
		return { world }
	end

	-- Builds a picture without showing it: what has to come over the network can be fetched behind the black.
	function self.build(id: string)
		build(id)
	end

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
		for _, a in aside do
			if a.on ~= nil then
				(a.thing :: PostEffect).Enabled = a.on
			else
				a.thing.Parent = Lighting
			end
		end
		table.clear(aside)
		if clouds then
			clouds.Enabled = cloudsOn == true
		end
		lit, now = nil, nil
	end

	function self.destroy()
		self.restore()
		world:Destroy()
		for _, s in shown do
			s.root:Destroy()
		end
		table.clear(shown)
		shelf:Destroy()
	end

	return self
end

return Scene
