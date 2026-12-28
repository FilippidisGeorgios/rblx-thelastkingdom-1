--!strict
--[[
	Scene
	The stage of the album's pictures (configs/AlbumFilm): the house, the winter road, the chapel, the deep room, and the
	people who act in them. The film in the lobby plays on it (Client/UI/AlbumFilm), and the pictures themselves were
	photographed on it (a capture of the stage, made a print by `node tools/ui/album.js print`), at the first moment of each scene: so a picture and its scene begin as the same
	image, and the one can come alive out of the other.

	A picture is a small film of several SHOTS (docs/systems/Films.md): the first is the photograph itself, seen by `cam`; the
	others have eyes of their own. What a shot does not say goes on as it was; what it says is told in its own seconds.

	`kit` is ServerStorage.Assets.Album (tools/LoadAlbum): `Sets` with a model for each place, `Things` with the small pieces,
	`Folk` with the people. The scene clones what it needs, moves only its own clones, and gives the light and the camera back.

	Location: ReplicatedStorage.Shared.Album.Scene
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Dummy = require(script.Parent.Parent.Anim.Dummy)
local Air = require(script.Parent.Parent.Film.Air)
local Face = require(script.Parent.Parent.Film.Face)
local Hands = require(script.Parent.Parent.Film.Hands)
local Lens = require(script.Parent.Parent.Film.Lens)

local Scene = {}

local FACES = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
-- where somebody waits who is not in this shot
local AWAY = CFrame.new(0, 400, -9000)

type Actor = {
	id: string,
	model: Model,
	covered: { string }?, -- what of them is not to be seen just now
	body: Dummy.Body,
	def: any,
	rest: any,
	seed: number,
	face: FaceControls?,
	front: CFrame, -- in the head: between the eyes, -Z the way the face looks
	eyes: CFrame, -- the same in the world, as it was last reckoned
	place: CFrame, -- the ground they stand on
	hidden: boolean,
}
type Thing = { id: string, model: PVInstance, def: any, hidden: boolean, moved: boolean }
type Lamp = { light: Light, part: BasePart, def: any, base: number, seed: number }
type Shown = { root: Model, actors: { Actor }, things: { [string]: Thing }, lamps: { Lamp }, air: { { piece: Air.Piece, def: any } }, shot: number }
export type Scene = {
	build: (id: string) -> (),
	show: (id: string) -> (),
	update: (id: string, t: number) -> (),
	color: (sepia: number) -> (),
	broad: (k: number) -> (), -- the screen is narrower than 16:9 by this much (Film/Lens.broad)
	roots: () -> { Instance },
	restore: () -> (),
	destroy: () -> (),
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Which shot of a picture runs at `t`: its number, when it began, when it ends.
function Scene.shotAt(pic: any, t: number): (number, number, number)
	local shots = pic.shots
	if not shots then
		return 1, 0, pic.seconds
	end
	local from = 0
	for i, shot in shots do
		if t < shot.to or i == #shots then
			return i, from, shot.to
		end
		from = shot.to
	end
	return 1, 0, pic.seconds
end

-- keys { { at, value } } at `t`, soft at both ends (a number or a CFrame)
local function keyed(keys: { { any } }, t: number): any
	local last = keys[1]
	for i = 2, #keys do
		local k = keys[i]
		if t < k[1] then
			local x = smooth((t - last[1]) / math.max(1e-3, k[1] - last[1]))
			if typeof(k[2]) == "CFrame" then
				return (last[2] :: CFrame):Lerp(k[2], x)
			end
			return last[2] + (k[2] - last[2]) * x
		end
		last = k
	end
	return last[2]
end

local function isIn(def: any, shot: number): boolean
	return def.shots == nil or table.find(def.shots, shot) ~= nil
end

local function mixed(a: any, b: any, k: number): any
	if type(a) == "number" and type(b) == "number" then
		return a + (b - a) * k
	elseif typeof(a) == "Color3" or typeof(a) == "Vector3" then
		return a:Lerp(b, k)
	end
	return if k < 0.5 then a else b
end

function Scene.new(kit: Instance, film: any): Scene
	local world = Instance.new("Folder")
	world.Name = "TLK_AlbumScene"
	world.Parent = Workspace
	local sets: { [string]: Model } = {}
	local shown: { [string]: Shown } = {}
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

	-- everybody of a picture, those too who come only into one of its shots
	local function everyone(pic: any): { any }
		local list, names = {}, {}
		local function add(def: any, id: string, only: { number }?)
			if not names[id] then
				names[id] = true
				def = table.clone(def)
				def.id = id
				def.shots = def.shots or only
				table.insert(list, def)
			end
		end
		for i, def in pic.folk or {} do
			local id = def.id or def.who
			add(def, if names[id] then id .. i else id)
		end
		for n, shot in pic.shots or {} do
			for id, def in shot.folk or {} do
				if def and not names[id] then
					add({ who = def.who or id, at = def.at, keys = def.keys }, id, { n })
				end
			end
		end
		return list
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
		local things: { [string]: Thing } = {}
		for i, def in pic.things or {} do
			local m = clone("Things", def.name)
			if def.scale then
				m:ScaleTo(def.scale)
			end
			local at = origin * def.at
			m:PivotTo(if def.drop then grounded(set, at) else at)
			m.Parent = root -- (what lies on something else, or in a hand, is put there by `update`)
			local name = def.id or (def.name .. i)
			things[name] = { id = name, model = m, def = def, hidden = false, moved = def.keys ~= nil }
		end
		local actors: { Actor } = {}
		for i, def in everyone(pic) do
			local m = clone("Folk", def.who)
			m.Parent = root
			local rest = film.Rest[m:GetAttribute("Rest") or "plain"]
			local head, trunk = m:FindFirstChild("Head"), m:FindFirstChild("HumanoidRootPart")
			local front = CFrame.new(0, 0, -0.5)
			if head and head:IsA("BasePart") and trunk and trunk:IsA("BasePart") then
				front = head.CFrame:ToObjectSpace(CFrame.new(head.Position) * trunk.CFrame.Rotation * CFrame.new(0, 0.02 * head.Size.Y, -0.46 * head.Size.Z))
			end
			table.insert(actors, {
				id = def.id, model = m, body = Dummy.read(m), def = def, rest = rest, seed = i * 7.3, face = Face.of(m), front = front,
				eyes = origin * CFrame.new(0, 5, 0), place = origin, hidden = false,
			})
			for _, h in def.holds or {} do
				if things[h.id] then
					things[h.id].moved = true
				end
			end
		end
		for _, shot in pic.shots or {} do
			for _, def in shot.folk or {} do
				for _, h in if def then def.holds or {} else {} do
					if things[h.id] then
						things[h.id].moved = true
					end
				end
			end
		end
		local lamps: { Lamp } = {}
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
			light.Parent = p
			p.Parent = root
			table.insert(lamps, { light = light :: Light, part = p :: BasePart, def = l, base = l.power, seed = #lamps * 3.1 })
		end
		-- the lights a thing brought with it
		for _, thing in things do
			for _, d in thing.model:GetDescendants() do
				if d:IsA("Light") and d.Parent and d.Parent:IsA("BasePart") then
					table.insert(lamps, { light = d, part = d.Parent, def = { flicker = d:GetAttribute("Flicker") or 0, of = thing.id }, base = d.Brightness, seed = #lamps * 3.1 })
				end
			end
		end
		local air = {}
		for _, def in pic.air or {} do
			table.insert(air, { piece = Air.new(def, origin, root), def = def })
		end
		if pic.snow then
			-- it falls through the whole picture, from over the eye to well behind what is looked at; the camera takes it along
			local def = { kind = "snow", rate = pic.snow, at = Vector3.zero, snow = true }
			table.insert(air, { piece = Air.new(def, origin, root), def = def })
		end
		root.Parent = world
		shown[id] = { root = root, actors = actors, things = things, lamps = lamps, air = air, shot = 0 }
	end

	--======================================================================
	-- light and lens: kept, and given back
	--======================================================================
	local kept: { [string]: any } = {}
	local aside: { { thing: Instance, on: boolean? } } = {}
	local shelf = Instance.new("Folder")
	local own: { Instance } = {}
	local air: Atmosphere, tone: ColorCorrectionEffect, bloom: BloomEffect, sky: Sky, old: ColorCorrectionEffect
	local focus: DepthOfFieldEffect, dark: ColorCorrectionEffect
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	local cloudsOn = clouds and clouds.Enabled
	local lit: any = nil -- the light that is on now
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
		focus, dark = make("DepthOfFieldEffect"), make("ColorCorrectionEffect")
		focus.FarIntensity, focus.NearIntensity = 0, 0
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
	-- the light is written again and again: something else in the lobby may be writing it too
	local above: string? = nil -- the first sky that is named in the picture
	local function light(preset: any)
		if preset == lit then
			return
		end
		lit = preset
		apply(Lighting, preset.Lighting)
		apply(air, preset.Air)
		apply(tone, preset.Tone)
		apply(bloom, preset.Bloom)
		-- a sky of ours without a sun, or the engine's own ("clear"). A new sky takes the engine up to a second: a light that
		-- names none (a room) is under the one its picture will need, so that nothing changes over anybody's head at a cut.
		local over = film.Skies[preset.Sky or above or "clear"]
		sky.CelestialBodiesShown = over == nil
		for _, face in FACES do
			(sky :: any)[face] = if over then (if face == "SkyboxUp" or face == "SkyboxDn" then over.up else over.side) else clear[face]
		end
	end
	-- one light on its way into another: { { second, name }, ... }
	local function between(sweep: { { any } }, s: number)
		local a, b, k = sweep[1], sweep[1], 0
		for i = 2, #sweep do
			b = sweep[i]
			if s < b[1] then
				k = smooth((s - a[1]) / math.max(1e-3, b[1] - a[1]))
				break
			end
			a = b
		end
		local from, to = film.Light[a[2]], film.Light[b[2]]
		light(if k < 0.5 then from else to)
		if k <= 0 or from == to then
			return
		end
		for name, target in { Lighting = Lighting, Air = air, Tone = tone, Bloom = bloom } :: { [string]: any } do
			for key, v in from[name] do
				target[key] = mixed(v, to[name][key], k)
			end
		end
	end

	-- The land itself: snow, or grass, or fallen leaves (film.Seasons). What it was is written down, and comes back.
	local ground: { [BasePart]: { any } } = {}
	local season: string? = nil
	local function dress(set: Model, name: string?)
		if name == season then
			return
		end
		season = name
		for p, was in ground do
			p.Material, p.Color = was[1], was[2]
		end
		table.clear(ground)
		local look = name and film.Seasons and film.Seasons[name]
		if not look then
			return
		end
		for _, d in set:GetDescendants() do
			local as = d:IsA("BasePart") and look[d.Name]
			if as then
				local p = d :: BasePart
				ground[p] = { p.Material, p.Color }
				p.Material, p.Color = as.material or p.Material, as.color or p.Color
			end
		end
	end

	--======================================================================
	-- who and what
	--======================================================================
	local origin = CFrame.identity
	local at: Shown
	local setDef: any

	local function actor(id: string): Actor?
		for _, a in at.actors do
			if a.id == id then
				return a
			end
		end
		return nil
	end
	-- where something is, by its name: somebody's eyes, a thing's middle; or a place on the set
	local function point(what: any): Vector3
		if typeof(what) == "Vector3" then
			return origin.Position + what
		end
		local a = actor(what)
		if a then
			return a.eyes.Position
		end
		local thing = at.things[what]
		return if thing then thing.model:GetPivot().Position else origin.Position
	end
	-- the frame something is told in: a thing, somebody's limb ("Face": between the eyes, -Z the way they look), the set
	local function frame(on: any): CFrame
		if type(on) == "string" then
			local thing = at.things[on]
			return if thing then thing.model:GetPivot() else origin
		elseif type(on) == "table" then
			local a = actor(on.who)
			if a then
				if on.limb == "Palm" then
					return Hands.palm(a.body, on.side or "Right") or a.eyes
				elseif on.limb and on.limb ~= "Face" then
					return Dummy.limb(a.body, on.limb) or a.eyes
				end
				return a.eyes
			end
		end
		return origin
	end

	-- what a thing is on: another thing, or { who, limb }; `false` puts it down
	local function carrier(def: any, base: any): any
		if def and def.on ~= nil then
			return def.on
		end
		return base.on
	end

	local function placeThing(thing: Thing, def: any, time: number)
		local cf = origin * (if def.keys then keyed(def.keys, time) else (def.at or thing.def.at)) :: CFrame
		local m = def.motion
		if m and m.by then
			cf = CFrame.new(m.by * math.clamp(time / m.seconds, 0, 1)) * cf
		end
		if thing.def.drop and def.drop ~= false then
			cf = grounded(setDef, cf)
		end
		if m then
			if m.swing then
				cf *= CFrame.Angles(math.rad(m.swing) * math.sin(time * (m.beat or 2)), 0, 0)
			end
			if m.shake then
				cf *= CFrame.new(0, math.abs(math.noise(time * 3.1, 2.2)) * m.shake, 0) * CFrame.Angles(math.noise(time * 2.3, 5) * m.shake * 0.12, 0, math.noise(time * 2, 9) * m.shake * 0.12)
			end
		end
		thing.model:PivotTo(cf)
	end

	-- some of somebody is not to be seen (a crown that is in his hands just now)
	local function cover(a: Actor, names: any)
		if a.covered == (names or nil) then
			return
		end
		for _, name in a.covered or {} do
			local p = a.model:FindFirstChild(name, true)
			if p and p:IsA("BasePart") then
				p.Transparency = 0
			end
		end
		a.covered = names or nil
		for _, name in a.covered or {} do
			local p = a.model:FindFirstChild(name, true)
			if p and p:IsA("BasePart") then
				p.Transparency = 1
			end
		end
	end

	local function act(a: Actor, def: any, t: number)
		local body = a.body
		cover(a, def.hide)
		local pose = Dummy.keyed(def.keys, t)
		local cf: CFrame = def.at
		if def.turns then
			cf *= CFrame.Angles(0, math.rad(keyed(def.turns, t)), 0)
		end
		if def.walk then
			local w = def.walk
			local x = math.clamp((t - w.from) / (w.to - w.from), 0, 1)
			-- (an even pace: a foot must not slide)
			cf = CFrame.new((w.by :: Vector3) * x) * cf
			if t >= w.from and x < 1 then
				pose = Dummy.add(pose, Dummy.walk((t - w.from) * w.beat + a.seed, w.long or 1))
			end
		end
		-- they breathe, and nobody's head is a stone
		local calm = def.still or 1
		pose = Dummy.add(pose, {
			Waist = { math.sin(t * 1.7 + a.seed) * 0.9, 0, math.noise(t * 0.25, a.seed) * 1.4 * calm },
			Neck = { (math.noise(t * 0.4, a.seed, 3) * 3 - math.sin(t * 1.7 + a.seed) * 0.5) * calm, math.noise(t * 0.3, a.seed, 8) * 5 * calm, 0 },
			RightShoulder = { math.noise(t * 0.35, a.seed, 1) * 2 * calm, 0, 0 },
			LeftShoulder = { math.noise(t * 0.35, a.seed, 5) * 2 * calm, 0, 0 },
		})
		-- (a boot goes a little way into the snow)
		local place = if def.on then at.things[def.on].model:GetPivot() * cf else grounded(setDef, origin * cf) * CFrame.new(0, if setDef.uneven then -0.17 else 0, 0)
		a.place = place
		Dummy.set(body, place, pose, a.rest)

		-- what they look at: the head goes most of the way, the eyes the rest
		local goal: Vector3? = nil
		local look = def.look
		if look then
			local i = 1
			while i < #look and t >= look[i + 1][1] do
				i += 1
			end
			local k = look[i]
			local to, weight = point(k[2]), k[3] or 0.8
			if i > 1 then
				local before = look[i - 1]
				local x = smooth((t - k[1]) / (k[4] or 0.8))
				to = point(before[2]):Lerp(to, x)
				weight = (before[3] or 0.8) + (weight - (before[3] or 0.8)) * x
			end
			goal = to
			local neck = Dummy.socket(body, "Neck")
			if neck and weight > 0 then
				local v = neck:PointToObjectSpace(to)
				local yaw = math.clamp(math.deg(math.atan2(-v.X, -v.Z)), -76, 76)
				local pitch = math.clamp(math.deg(math.atan2(v.Y, math.sqrt(v.X * v.X + v.Z * v.Z))), -52, 44)
				local n = pose.Neck or { 0, 0, 0 }
				Dummy.turn(body, "Neck", n[1] * (1 - weight * 0.8) + pitch * weight * 0.9, n[2] * (1 - weight * 0.8) + yaw * weight * 0.9, n[3])
			end
		end
		local head = Dummy.limb(body, "Head")
		if head then
			a.eyes = head * a.front
		end

		-- hands: how far they are closed, and what they are laid on
		local grip = def.grip
		for _, side in { "Right", "Left" } do
			local g = if grip then grip[side] else nil
			Hands.curl(body, side, if type(g) == "table" then keyed(g, t) else (g or 0.24), t)
		end
		for _, r in def.reach or {} do
			local from, to, over = r.from or 0, r.to or math.huge, r.over or 0.7
			local weight = math.min(if r.from then smooth((t - from) / over) else 1, if r.to then 1 - smooth((t - to) / over) else 1) * (r.weight or 1)
			if weight > 0 then
				local on = frame(r.on)
				local where = if r.keys then keyed(r.keys, t) else CFrame.new(r.at or Vector3.zero)
				Hands.reach(body, r.side, Hands.frame((on * where).Position, on:VectorToWorldSpace(where:VectorToWorldSpace(r.fingers)), on:VectorToWorldSpace(where:VectorToWorldSpace(r.palm))), weight, r.pole)
			end
		end
		for _, h in def.holds or {} do
			local thing = at.things[h.id]
			local limb = Dummy.limb(body, h.limb or "RightHand")
			if not (thing and limb) or thing.hidden or (h.from and t < h.from) or (h.to and t > h.to) then
				continue
			end
			local cf2: CFrame? = nil
			if h.how == "both" then
				-- carried on both hands: its X from the left one to the right one
				local l, r = Dummy.limb(body, "LeftHand"), Dummy.limb(body, "RightHand")
				if l and r then
					local x = (r.Position - l.Position).Unit
					local z = x:Cross(Vector3.yAxis).Unit
					cf2 = CFrame.fromMatrix((l.Position + r.Position) / 2, x, z:Cross(x), z) * h.at
				end
			elseif h.how == "upright" then
				cf2 = CFrame.new(limb.Position) * place.Rotation * h.at
			elseif h.how == "palm" then
				local palm = Hands.palm(body, h.side or "Right")
				cf2 = if palm then palm * h.at else nil
			else
				cf2 = limb * h.at
			end
			if cf2 then
				-- out of one hand into another: not at once
				local k = if h.from and h.over then smooth((t - h.from) / h.over) else 1
				thing.model:PivotTo(if k < 1 then thing.model:GetPivot():Lerp(cf2, k) else cf2)
			end
		end

		local face = a.face
		if face then
			local eyes: Vector2? = nil
			if goal then
				local v = a.eyes:PointToObjectSpace(goal)
				eyes = Vector2.new(math.clamp(math.deg(math.atan2(-v.X, -v.Z)) / 34, -0.9, 0.9), math.clamp(math.deg(math.atan2(v.Y, math.sqrt(v.X * v.X + v.Z * v.Z))) / 26, -0.9, 0.9))
			end
			Face.write(face, if def.face then Face.at(def.face, t) else {}, t, a.seed, eyes, if def.speak then keyed(def.speak, t) else nil)
		end
	end

	-- whatever a shot does not say of somebody is as it was (`false`: not here)
	local filled: { [any]: any } = {}
	local function whole(def: any, base: any): any
		if not filled[def] then
			local all = table.clone(base)
			for k, v in def do
				all[k] = v
			end
			filled[def] = all
		end
		return filled[def]
	end

	local self = {} :: any

	function self.show(id: string)
		if not next(kept) then
			takeLight()
		end
		build(id)
		for other, s in shown do
			s.root.Parent = if other == id then world else nil
		end
		shown[id].shot = 0
		now = id
		above, lit = nil, nil
		local pic = film.Pictures[id]
		for _, shot in pic.shots or {} do
			above = above or film.Light[shot.light or pic.light].Sky
		end
	end

	-- 1: an old brown print. 0: life.
	function self.color(sepia: number)
		if old then
			old.Saturation = -sepia
			old.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 214, 160), sepia)
			old.Contrast = 0.08 * sepia
		end
	end

	local broad = 1
	function self.broad(k: number)
		broad = k
	end

	-- where the lens is in a shot, from the middle of the set
	local follow = Vector3.zero
	local function lens(pic: any, shot: any, x: number): (Vector3, Vector3, number, number)
		if shot.keys then
			return Lens.path(shot.keys, Lens.ease(shot.ease, x))
		end
		local cam = pic.cam
		local k = smooth(x) * 0.75 + math.clamp(x, 0, 1) * 0.25
		return cam.eye:Lerp(cam.eye2 or cam.eye, k), cam.aim:Lerp(cam.aim2 or cam.aim, k), cam.fov + ((cam.fov2 or cam.fov) - cam.fov) * k, 0
	end

	function self.update(id: string, t: number)
		if now ~= id then
			self.show(id)
		end
		local pic = film.Pictures[id]
		local s = shown[id]
		at = s
		local set = film.Sets[pic.set]
		origin = CFrame.new(set.at)
		setDef = { name = pic.set, uneven = set.uneven }
		local i, from, to = Scene.shotAt(pic, t)
		local shot = if pic.shots then pic.shots[i] else {}
		local own2 = math.max(0, t - from) -- the shot's own seconds
		local x = math.clamp(own2 / math.max(1e-3, to - from), 0, 1)
		local cut = s.shot ~= i
		s.shot = i

		if shot.sweep then
			between(shot.sweep, own2)
		else
			light(film.Light[shot.light or pic.light])
			apply(Lighting, lit.Lighting)
		end
		if shot.clock then
			Lighting.ClockTime = (shot.clock[1] + (shot.clock[2] - shot.clock[1]) * x) % 24
		end
		dress(sets[pic.set], shot.season)

		-- things first: somebody may be riding on one, or hold one
		for _, thing in s.things do
			local def = if shot.things then shot.things[thing.id] else nil
			local there = def ~= false and (def ~= nil or (isIn(thing.def, i) and (thing.def.from == nil or t >= thing.def.from) and (thing.def.to == nil or t < thing.def.to)))
			if not there then
				if not thing.hidden then
					thing.model:PivotTo(AWAY)
				end
			elseif def or thing.def.motion or thing.moved or thing.hidden or cut then
				if not carrier(def, thing.def) then
					placeThing(thing, def or thing.def, if def then own2 else t)
				end
			end
			thing.hidden = not there
		end
		for _, thing in s.things do
			local def = if shot.things then shot.things[thing.id] else nil
			local on = carrier(def, thing.def)
			if type(on) == "string" and not thing.hidden then
				thing.model:PivotTo(s.things[on].model:GetPivot() * (def and def.at or thing.def.at))
			end
		end

		-- (at a cut everybody is reckoned again until all of them know where the others are)
		for _ = 1, if cut then 3 else 1 do
			for _, a in s.actors do
				local def = if shot.folk then shot.folk[a.id] else nil
				if def == false or (def == nil and not isIn(a.def, i)) then
					if not a.hidden then
						a.body.root.CFrame = AWAY
						a.hidden = true
					end
					continue
				end
				a.hidden = false
				act(a, if def then whole(def, a.def) else a.def, if def then own2 else t)
			end
		end
		-- what somebody wears, or presses to his chest
		for _, thing in s.things do
			local def = if shot.things then shot.things[thing.id] else nil
			local on = carrier(def, thing.def)
			if type(on) == "table" and not thing.hidden then
				thing.model:PivotTo(frame(on) * (def and def.at or thing.def.at))
			end
		end

		for _, l in s.lamps do
			local def = l.def
			local on = if def.of then not s.things[def.of].hidden else isIn(def, i)
			l.light.Enabled = on
			if on then
				local k = if def.keys then keyed(def.keys, t) else 1
				local f = tonumber(def.flicker) or 0
				if f > 0 then
					k *= 1 + f * (math.noise(t * 6.5, l.seed) + 0.6 * math.noise(t * 15, l.seed + 9))
				end
				l.light.Brightness = l.base * k
				if def.on then
					l.part.CFrame = CFrame.new((frame(def.on) * CFrame.new(def.at)).Position)
				end
			end
		end

		-- the lens
		if cut then
			follow = if shot.follow then point(shot.follow) else Vector3.zero
		end
		local eye, aim, fov, roll = lens(pic, shot, x)
		local along = if shot.follow then point(shot.follow) - follow else Vector3.zero
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		local held = if t <= 0 then CFrame.identity elseif shot.keys then Lens.hand(t, shot.hand or 0.35, i * 13) else Lens.hand(t, 0.22, 0)
		camera.CFrame = CFrame.lookAt(set.at + eye + along, set.at + aim + along) * CFrame.Angles(0, 0, math.rad(roll)) * held
		camera.FieldOfView = Lens.open(fov, broad)

		-- what is sharp: { share, what (studs, a place, somebody, a thing), radius, far, near }
		local sharp = shot.focus
		if sharp then
			local function far(what: any): number
				return if type(what) == "number" then what else (point(what) - camera.CFrame.Position).Magnitude
			end
			local a, b, k = sharp[1], sharp[1], 0
			for n = 2, #sharp do
				b = sharp[n]
				if x < b[1] then
					k = smooth((x - a[1]) / math.max(1e-3, b[1] - a[1]))
					break
				end
				a = b
			end
			-- (the first shot begins as the photograph, sharp all over)
			local begin = if i == 1 then smooth((t - 0.2) / 1.6) else 1
			focus.FocusDistance = far(a[2]) + (far(b[2]) - far(a[2])) * k
			focus.InFocusRadius = (a[3] or 2) + ((b[3] or 2) - (a[3] or 2)) * k
			focus.FarIntensity = ((a[4] or 0.3) + ((b[4] or 0.3) - (a[4] or 0.3)) * k) * begin
			focus.NearIntensity = ((a[5] or 0.3) + ((b[5] or 0.3) - (a[5] or 0.3)) * k) * begin
		else
			focus.FarIntensity, focus.NearIntensity = 0, 0
		end

		-- through black: `dip` = { seconds in, seconds out }
		local shadow = 0
		if shot.dip then
			shadow = math.max(if shot.dip[1] > 0 then 1 - smooth(own2 / shot.dip[1]) else 0, if shot.dip[2] > 0 then smooth((own2 - (to - from) + shot.dip[2]) / shot.dip[2]) else 0)
		end
		dark.Brightness = -shadow
		if shot.tone then
			dark.Saturation, dark.TintColor, dark.Contrast = shot.tone.Saturation or 0, shot.tone.TintColor or Color3.new(1, 1, 1), shot.tone.Contrast or 0
		else
			dark.Saturation, dark.TintColor, dark.Contrast = 0, Color3.new(1, 1, 1), 0
		end

		for _, a in s.air do
			local on = isIn(a.def, i) and (a.def.from == nil or t >= a.def.from) and (a.def.to == nil or t < a.def.to)
			if a.def.snow then
				on = shot.snow ~= false
				if on and cut then
					local middle = (eye + along):Lerp(aim + along, math.min(0.6, 26 / math.max(1, (aim - eye).Magnitude)))
					a.piece.move(origin * CFrame.new(middle.X, middle.Y + 3, middle.Z))
				end
			elseif a.def.on and on then
				a.piece.move(frame(a.def.on) * CFrame.new(a.def.at or Vector3.zero))
			end
			a.piece.show(on)
			if on and cut then
				Air.fill(a.piece)
			end
			a.piece.step(t)
		end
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
