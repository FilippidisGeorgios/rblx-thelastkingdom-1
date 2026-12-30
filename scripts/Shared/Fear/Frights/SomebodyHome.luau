--!strict
--[[
	Frights.SomebodyHome (2026-12-30)
	THE SHED IN THE ORCHARD. Its doorway is on the far side, away from the way. A light burns in it.

	THE FIRST TIME: IT KNOCKS.
	    comes near   thin lines of warm light between the boards, and somebody walks up and down in there: the lines go dark, one after
	                 the other. They are nearer: he stands still.
	    0.0 0.6 1.2  three knocks on the boards, from inside, on their side. With the third the light is out.
	    round it     they look for the doorway. Behind the boards bare feet go with them, step by step, and stand still when they do.
	                 (One step too late.)
	    inside       nobody. A candle, and its wick still glows.
	    2.5          three knocks, from OUTSIDE, on the boards beside them. The candle falls over.
	    4.6          nails, along the side wall toward the doorway: three seconds, nearer and nearer. Beside it they stop.
	    8.9          four fingers come round the doorpost, hold on to it, and are drawn away.
	    then         nothing. There is only this one way out. They step over the sill: nobody.
	    +0.9         behind them, in the shed where they have just been, the light burns again. Three knocks.
	    LOOK         somebody stands in there with his back to them, his fist on the boards.
	    +0.4         his head turns round. All the way.
	    +0.95        the candle is out, and their lantern too, for half a second. Nobody.

	  They never go in: when they are eleven studs away again, one knock behind them (whoever comes back for that finds it waiting).
	  They never look back: the light goes out by itself.

	THE SECOND TIME: IT STANDS IN THE DOORWAY. They know the knocks, so there are none: the light goes out when they are near, and
	inside there is the wick, and nobody. They have looked at the wick, and turn to go: somebody holds on to both doorposts. A neck
	cracks: the head falls to one side; it leans in; dark; nobody. Then three knocks on the empty doorpost, very politely.

	THE THIRD TIME: IT IS ON THE ROOF. No light, no knock, nothing. When they are inside, something goes over the roof on hands and
	feet, from the back to the doorway, and dust falls where it is. Over the doorway it stops. Two hands come down from the timber,
	and then between them a face, the wrong way up, at the height of theirs.

	After that again the first.

	THE HUT OF THE CHARCOAL BURNERS (a row of its own in configs/Frights, With = { Hut = true }): after the shed they go to it with
	care, and there is nothing at all. When they are ten studs away: one knock.

	For somebody who has asked for less motion: the same, only that nothing throws the picture, the head turns slowly, and the
	light sinks and comes back softly instead of going out.

	Location: ReplicatedStorage.Shared.Fear.Frights.SomebodyHome
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local SomebodyHome = {}

-- the house
local SHED = "Places.Orchard.OrchardShed"
local HUT = "Places.CharcoalCamp.BurnersHut"
local DOOR = 2.1 -- studs from the middle of its doorway to the post
local LINTEL = 4.8 -- and from the floor up to the timber over it
local WALL = 0.25 -- half as thick are its walls
local EAVES = 5.3 -- so high under the roof the dust breaks loose

-- when
local COMES = 30 -- studs from its walls
local WAITS = 40 -- nearer than this the clock brings nothing loud
local LEAVES = 34 -- farther than this they have gone on
local LOOKS = 1.9 -- seconds they have had the light before their eyes: then he hears them
local HEARS = 9 -- or so near they are
local BURNS = 6.5 -- or so long it has burned
local PATIENCE = 26 -- seconds it waits for somebody who walks round it

-- the first time
local KNOCKS = { 0, 0.6, 1.2 }
local GOES = 2.5 -- seconds inside, before it knocks from outside (while they read, no time goes by)
local NAILS = 2.9 -- seconds along the wall
local NOTHING = 1.4 -- seconds after the nails
local OUTSIDE = 0.9 -- seconds after they have stepped out
local STEPS = 9 -- so many steps go with them, at most
local BESIDE = 5.5 -- studs from the boards

-- the second
local TURNED = 72 -- degrees they must look away from the doorway
local ROOM = 3.2 -- studs between them and whoever stands there

-- bodies: these two may come near
local BODY = "dead_buried"
local OTHER = "dead_guard"
local PACE = 2.1 -- up and down

local GRAINS = 40 -- grains of dust, one pinch after the other

local WARM = Color3.fromRGB(255, 172, 92)
local BETWEEN = Color3.fromRGB(158, 100, 52) -- the lines between the boards: as bright as the light itself, Neon is a yellow-green lamp with a halo
local EMBER = Color3.fromRGB(255, 96, 36)
local TALLOW = Color3.fromRGB(206, 194, 164)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type House = {
	frame: CFrame, -- the middle of its floor, looking out of the doorway: whatever is measured "in the house" is measured from here
	x: number, -- half its width
	z: number, -- half its depth: the doorway is at -z, the back wall at z
}
type Slit = { part: Part, at: Vector3, shown: number } -- a gap between two boards that lets light out
type Fist = { side: string, at: Vector3, into: Vector3, back: number, weight: number } -- it knocks at `at`, the wall is `into` it
type Grain = { part: Part, size: Vector3, from: Vector3, v: Vector3, s: number, rest: number } -- of the dust that runs out of the boards
type State = {
	w: Fright.World,
	r: Reel.Reel,
	h: House,
	s: any, -- the body
	here: boolean, -- and it is there
	t: number,
	-- the candle
	candle: Vector3,
	stub: Part,
	flame: Part,
	wick: Part,
	lit: boolean,
	burn: number, -- 0 .. 1
	ember: number, -- 0 .. 1
	hop: number, -- seconds since the wall behind it was struck
	fell: number?, -- seconds since it fell over
	glow: any,
	slits: { Slit },
	grains: { Grain },
	next: number,
	fist: Fist?,
	listens: (() -> ())?,
	side: number, -- of the wall it goes along: -1 or 1
	been: number, -- the nearest they were to its walls
	called: boolean, -- it has knocked behind them
	hangs: Vector3?, -- how its head hangs from where it stands
}

--==========================================================================
-- THE HOUSE
--==========================================================================
local floors: { [string]: BasePart } = {} -- found once

-- Where it stands; nil as long as it has not been sent to this computer.
local function house(w: Fright.World, path: string): House?
	local floor = floors[path]
	if not (floor and floor.Parent) then
		local model = w.find(path)
		local found = model and model:FindFirstChild("Floor")
		if not (found and found:IsA("BasePart")) then
			return nil
		end
		floor = found
		floors[path] = found
	end
	local f = floor :: BasePart
	return { frame = f.CFrame * CFrame.new(0, f.Size.Y / 2, 0), x = f.Size.X / 2, z = f.Size.Z / 2 }
end

-- Studs from its walls (0: in it), on the level. `p` is measured in the house.
local function off(h: House, p: Vector3): number
	return Vector3.new(math.max(math.abs(p.X) - h.x, 0), 0, math.max(math.abs(p.Z) - h.z, 0)).Magnitude
end

local function within(h: House, p: Vector3): boolean
	return math.abs(p.X) < h.x - 0.2 and p.Z > -h.z + 0.25 and p.Z < h.z and math.abs(p.Y) < 5
end

-- Can one see from `a` to `b`, which is inside: from inside, or through the doorway?
local function through(h: House, a: Vector3, b: Vector3): boolean
	if a.Z >= -h.z then
		return math.abs(a.X) < h.x and a.Z < h.z
	end
	local k = (-h.z - a.Z) / (b.Z - a.Z)
	return math.abs(a.X + (b.X - a.X) * k) < DOOR - 0.25 and a.Y + (b.Y - a.Y) * k < LINTEL
end

-- Another player is in there: then somebody is home indeed.
local function taken(w: Fright.World, h: House): boolean
	for _, at in w.others() do
		if off(h, h.frame:PointToObjectSpace(at)) < 1 then
			return true
		end
	end
	return false
end

local function mine(st: State): Vector3
	return st.h.frame:PointToObjectSpace(st.w.feet())
end

local function world(st: State, x: number, y: number, z: number): Vector3
	return st.h.frame:PointToWorldSpace(Vector3.new(x, y, z))
end

-- Another player stands at (x, z): then nobody else can.
local function full(st: State, x: number, z: number): boolean
	local at = world(st, x, 0, z)
	for _, other in st.w.others() do
		if ((other - at) * FLAT).Magnitude < 2.6 then
			return true
		end
	end
	return false
end

local function way(st: State, v: Vector3): Vector3
	return st.h.frame:VectorToWorldSpace(v)
end

--==========================================================================
-- THE CANDLE, AND ITS LIGHT BETWEEN THE BOARDS
--==========================================================================
local function thing(st: State, name: string, size: Vector3, color: Color3, neon: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size
	p.Transparency = if neon then 1 else 0
	return p
end

local function candle(st: State)
	local folder = st.w.shades.folder()
	local stub = thing(st, "Candle", Vector3.new(0.5, 0.27, 0.27), TALLOW, false)
	stub.Shape = Enum.PartType.Cylinder
	stub.Parent = folder
	st.stub = stub
	st.wick = thing(st, "Wick", Vector3.new(0.045, 0.09, 0.045), EMBER, true)
	st.wick.Parent = folder
	local flame = thing(st, "Flame", Vector3.new(0.13, 0.34, 0.13), Color3.fromRGB(255, 214, 140), true)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = flame
	flame.Parent = folder
	st.flame = flame
end

-- The gaps in three of its walls (in the fourth is the doorway), each a hair before the boards.
local function gaps(st: State)
	local h, random, folder = st.h, st.w.random, st.w.shades.folder()
	local function wall(from: Vector3, along: Vector3, long: number, out: Vector3)
		local a = -long + random:NextNumber(0.45, 0.7)
		while a < long - 0.4 do
			-- (most of them from the floor to over a man's head: whoever passes behind them is a dark place as tall as he is)
			local high = if random:NextNumber() < 0.75 then random:NextNumber(4.2, 5.1) else random:NextNumber(1.8, 3)
			local low = random:NextNumber(0.12, 5.35 - high)
			local p = thing(st, "Gap", Vector3.new(random:NextNumber(0.045, 0.095), high, 0.03), BETWEEN, true)
			local at = from + along * a + UP * (low + high / 2)
			p.CFrame = h.frame * CFrame.lookAt(at, at + out)
			p.Parent = folder
			table.insert(st.slits, { part = p, at = at * FLAT, shown = 0 })
			a += random:NextNumber(0.5, 0.86)
		end
	end
	local over = WALL + 0.008
	wall(Vector3.new(-h.x - over, 0, 0), Vector3.zAxis, h.z, -Vector3.xAxis)
	wall(Vector3.new(h.x + over, 0, 0), Vector3.zAxis, h.z, Vector3.xAxis)
	wall(Vector3.new(0, 0, h.z + over), Vector3.xAxis, h.x, Vector3.zAxis)
end

-- Dust runs out of the boards at (x, y, z), `many` grains of it, `out` of the wall; and a puff of it hangs in the air.
local function dust(st: State, x: number, y: number, z: number, out: Vector3, many: number, seconds: number?)
	local random, grains = st.w.random, st.grains
	local at = st.h.frame:PointToWorldSpace(Vector3.new(x, y, z))
	local away = if out.Magnitude > 0 then st.h.frame:VectorToWorldSpace(out) else Vector3.zero
	local floor = st.h.frame.Position.Y
	-- (what falls close before the eyes is finer, or it would look like a brick)
	local fine = math.clamp((at - st.w.eye().Position).Magnitude / 5, 0.3, 1)
	for i = 1, many do
		local g = grains[st.next]
		if not g then
			local round = random:NextNumber() < 0.65
			local size = random:NextNumber(0.02, 0.05)
			local long = if round then Vector3.one * size else Vector3.new(size * 0.6, size * 0.4, size * random:NextNumber(1.4, 2.6))
			local part = thing(st, "Dust", long, Color3.fromRGB(150, 118, 82):Lerp(Color3.fromRGB(96, 74, 52), random:NextNumber()), false)
			part.Shape = if round then Enum.PartType.Ball else Enum.PartType.Block
			part.Material = Enum.Material.Wood
			part.Parent = st.w.shades.folder()
			g = { part = part, size = long, from = at, v = away, s = 0, rest = floor }
			grains[st.next] = g
		end
		g.part.Size = g.size * fine
		st.next = st.next % GRAINS + 1
		local e = random:NextNumber(0, 6.28)
		g.from = at + Vector3.new(math.cos(e) * 0.12, random:NextNumber(-0.3, 0.3), math.sin(e) * 0.12) + away * 0.06
		g.v = away * random:NextNumber(0.2, 1.5) + Vector3.new(math.cos(e) * 0.35, random:NextNumber(-0.4, 0.5), math.sin(e) * 0.35)
		g.s = -(seconds or 0.1) * (i - 1) / many
		g.rest = floor + 0.02
	end
	st.w.shades.crumbs(at + away * 0.1, 0, if out.Magnitude > 0 then away else nil) -- (no clods of it: only the puff)
end

local function drawDust(st: State, dt: number)
	for _, g in st.grains do
		if g.s < 5 then
			g.s += dt
			if g.s >= 5 then
				g.part.CFrame = CFrame.new(0, -340, 0)
			elseif g.s > 0 then
				-- (so small a thing is soon as quick as it gets)
				local s = g.s
				local p = g.from + g.v * (1 - math.exp(-s * 2.4)) / 2.4 - UP * 6.5 * (s - (1 - math.exp(-s * 2.4)) / 2.4)
				if p.Y < g.rest then
					p = Vector3.new(p.X, g.rest, p.Z)
				end
				g.part.CFrame = CFrame.new(p) * CFrame.Angles(math.min(s, 1) * 5 * g.v.X, g.v.Z * 9, 0)
			end
		end
	end
end

-- They look through the gap `at` into the lit shed: how much of that does somebody at `body` hide? (All on the floor of the house.)
local function hides(eye: Vector3, at: Vector3, body: Vector3): number
	local d = at - eye
	if d.Magnitude < 0.05 then
		return 0
	end
	local far = (body - at):Dot(d.Unit)
	if far < -0.6 then
		return 0 -- (he is on this side of it)
	end
	local past = (body - (at + d.Unit * far)).Magnitude
	return 1 - Fright.ease(math.clamp((past - 0.5) / 0.4, 0, 1))
end

local function light(st: State, on: boolean)
	st.lit = on
	if on then
		st.ember = 1
		if not st.glow then
			local glow = st.w.shades.glow(world(st, st.candle.X, 0.95, st.candle.Z - 0.1), WARM, 13, 1.7, true);
			(glow.light :: any).Shadows = true -- (it falls out of the doorway, and his shadow with it)
			st.glow = glow
		end
	elseif st.glow then
		st.glow.off(0.07)
		st.glow = nil
	end
end

local function drawCandle(st: State, dt: number)
	st.t += dt
	drawDust(st, dt)
	local flicker = 0.88 + 0.16 * math.noise(st.t * 6.3, 2) + 0.1 * math.noise(st.t * 17, 5)
	st.burn += ((if st.lit then 1 else 0) - st.burn) * (1 - math.exp(-dt * (if st.lit then 11 else 50)))
	if st.burn < 0.02 and not st.lit then
		st.burn = 0
	end
	-- it stands on the floor: the wall behind it is struck, and it hops; the third time it falls, and rolls away from the wall
	st.hop += dt
	local hop = if st.hop < 0.2 then 0.07 * math.sin(st.hop / 0.2 * math.pi) else 0
	local lies = 0
	local rolled = 0
	local fell = st.fell
	if fell then
		fell += dt
		st.fell = fell
		lies = math.min(1, (fell / 0.3) ^ 2)
		rolled = 0.75 * (1 - math.exp(-math.max(0, fell - 0.26) * 3.2))
	end
	local foot = st.h.frame * CFrame.new(st.candle + Vector3.new(0, hop, -rolled - 0.135 * lies))
	local stands = foot * CFrame.Angles(math.rad(-90) * lies, 0, 0) * CFrame.new(0, 0.25 + 0 * lies, 0.135 * lies)
	st.stub.CFrame = stands * CFrame.Angles(0, 0, math.rad(90))
	local top = stands * CFrame.new(0, 0.29, 0)
	st.wick.CFrame = top
	st.wick.Transparency = 1 - math.clamp(st.ember, 0, 1) * (0.8 + 0.2 * flicker)
	st.flame.CFrame = CFrame.new(top.Position + UP * (0.15 * flicker)) * CFrame.Angles(0.1 * math.noise(st.t * 3, 1), 0, 0.12 * math.noise(st.t * 3, 7))
	st.flame.Transparency = if st.burn > 0.02 then 1 - 0.95 * st.burn else 1
	-- the lines of light
	local s = st.s
	local body = if st.here and st.lit then st.h.frame:PointToObjectSpace(s.at.Position) * FLAT else nil
	local eye = st.h.frame:PointToObjectSpace(st.w.eye().Position) * FLAT
	for _, slit in st.slits do
		local shown = st.burn * flicker * (if body then 1 - 0.95 * hides(eye, slit.at, body) else 1)
		if math.abs(shown - slit.shown) > 0.015 or (shown == 0 and slit.shown ~= 0) then
			slit.shown = shown
			slit.part.Transparency = 1 - math.clamp(shown, 0, 1)
		end
	end
	-- his fist
	local fist = st.fist
	if fist and st.here then
		local into = way(st, fist.into)
		s.hands[fist.side] = {
			at = st.h.frame:PointToWorldSpace(fist.at - fist.into * (0.2 + fist.back)),
			fingers = (UP + into * 0.55).Unit,
			palm = (-into * 0.4 - UP * 0.3 + into:Cross(UP) * (if fist.side == "Right" then -1 else 1)).Unit,
			weight = fist.weight,
		}
		s.open = { [fist.side] = 1 }
	end
end

--==========================================================================
-- A CHAPTER
--==========================================================================
-- What was still to come does not come; the candle, the lines of light and his fist go on.
local function chapter(st: State): Reel.Reel
	local r = st.r
	r:cut()
	r:during(0, 600, function(_, _, dt)
		st.been = math.min(st.been, off(st.h, mine(st)))
		drawCandle(st, dt)
	end)
	return r
end

local function gone(st: State)
	if st.here then
		st.here = false
		st.fist = nil
		st.w.shades.away(st.s)
	end
end

local function deaf(st: State)
	local stop = st.listens
	if stop then
		st.listens = nil
		stop()
	end
end

local function clear(st: State)
	deaf(st)
	gone(st)
	if st.glow then
		st.glow.off(0.05)
		st.glow = nil
	end
	for _, slit in st.slits do
		slit.part:Destroy()
	end
	table.clear(st.slits)
	for _, g in st.grains do
		g.part:Destroy()
	end
	table.clear(st.grains)
	st.stub:Destroy()
	st.wick:Destroy()
	st.flame:Destroy()
end

local function put(st: State, at: Vector3, toward: Vector3, variant: number?)
	local floor = st.h.frame:PointToWorldSpace(at)
	st.w.shades.put(st.s, Vector3.new(floor.X, st.w.ground(floor) or floor.Y, floor.Z), st.h.frame:PointToWorldSpace(toward), "undead_shambler", variant or 2)
	st.here = true
	st.fist = nil
	st.hangs = nil
end

-- With bent knees: its hips so many studs lower than it stands.
local function knees(st: State, low: number)
	local motion = st.s.motion
	if motion and motion.style then
		motion.style = table.clone(motion.style)
		motion.style.crouch = low / (motion.scale or 1)
	end
end

--[[
	At second `at` the light of their lantern fails for `hold` seconds; in it goes whatever must not be seen to go. (For somebody who
	has asked for less motion it sinks slowly and not quite, and comes back slowly.) Answers the second at which all is as before.
]]
local function black(st: State, at: number, hold: number, what: () -> ()): number
	local r, w = st.r, st.w
	if w.calm then
		r:at(at, function()
			w.dark.dim(0.25, hold, 1, 0.65)
		end)
		r:at(at + 0.68, what)
		return at + hold + 1.65
	end
	r:at(at, function()
		w.dark.dim(0, hold, 0.45, 0.06)
	end)
	r:at(at + 0.08, what)
	return at + hold + 0.51
end

-- A knock at second `at`: the fist is drawn back and comes down. `what` else happens with it.
local function knock(st: State, at: number, where: Vector3, share: number, what: (() -> ())?)
	local r = st.r
	r:during(math.max(0, at - 0.24), at, function(k)
		if st.fist then
			(st.fist :: Fist).back = 0.42 * math.sin(math.pi * k ^ 0.62)
		end
	end)
	r:at(at, function()
		if st.fist then
			(st.fist :: Fist).back = 0
		end
		st.w.say("KnockWood", where, share)
		if what then
			what()
		end
	end)
end


--==========================================================================
-- THEY GO ON WITHOUT LOOKING IN: one knock behind them
--==========================================================================
-- They were beside it, and go away from it: it knocks once. (Whoever comes back for that finds it still waiting.)
local function calls(st: State)
	if st.called or st.been > 9 then
		return
	end
	local p, w = mine(st), st.w
	if off(st.h, p) > 11 and Fright.unseen(w, world(st, 0, 3, 0), 60) then
		st.called = true
		w.say("KnockWood", world(st, st.h.x * math.clamp(p.X / 6, -1, 1), 3.6, st.h.z * math.clamp(p.Z / 6, -1, 1)), 1.15)
	end
end

local function leaves(st: State)
	local r = chapter(st)
	deaf(st)
	if st.called or st.been > 9 then
		r:ends(0.8)
		return
	end
	r:during(0, 14, function()
		calls(st)
		if st.called then
			chapter(st):ends(1.4)
		end
	end)
	r:ends(14)
end

--==========================================================================
-- THE LAST PICTURE OF THE FIRST TIME: behind them, in the empty shed, somebody is at home
--==========================================================================
-- before which wall he stands (x, z in the house), and whither he looks
local STANDS = {
	{ x = -0.7, z = 1, into = Vector3.new(0, 0, 1) },
	{ x = -1, z = 0.35, into = Vector3.new(-1, 0, 0) },
	{ x = 1, z = 0.35, into = Vector3.new(1, 0, 0) },
}
local REACH = 1.3 -- studs from the wall

-- The wall on the side of somebody at `p`.
local function beside(h: House, p: Vector3): number
	return if p.Z > h.z and math.abs(p.X) < p.Z - h.z + h.x then 1 elseif p.X < 0 then 2 else 3
end

-- (measured in the house: where he stands, and where his fist is on the boards)
local function before(h: House, one: any): (Vector3, Vector3)
	if one.into.Z ~= 0 then
		return Vector3.new(one.x, 0, h.z - WALL - REACH), Vector3.new(one.x + 0.5, 4.35, h.z - WALL)
	end
	local x = one.x * (h.x - WALL)
	return Vector3.new(x - one.x * REACH, 0, one.z), Vector3.new(x, 4.35, one.z - 0.5 * one.x)
end

local function turnsRound(st: State)
	local r, w, s = chapter(st), st.w, st.s
	local calm = w.calm
	local from, long = 0.5, if calm then 0.6 else 0.19
	local at0 = s.at
	-- (his shoulders come round a little, to the side that is nearer to them; his head does the rest)
	local eye = at0:PointToObjectSpace(w.eye().Position)
	local side = if eye.X > 0 then -1 else 1
	r:during(from, from + long, function(k)
		local e = Fright.ease(k)
		s.at = at0 * CFrame.Angles(0, math.rad(26) * side * e, 0)
		s.stare = e
		s.bow = 9 - 6 * e
	end)
	r:at(from + long * 0.35, function()
		w.say("Neck", w.shades.head(s), 1.9)
	end)
	r:at(from + long, function()
		Fright.strike(w, 1.5, -0.8 * side, 0.8)
		w.say("BlowSoft", w.shades.head(s), 1)
	end)
	local out = from + long + (if calm then 0.7 else 0.52)
	r:at(out, function()
		light(st, false)
	end)
	-- in the dark bare feet run out to them, and past
	local function dark(at: number): number
		local again = black(st, at, 0.6, function()
			gone(st)
			st.stub.Transparency = 1
			st.ember = 0
		end)
		local stood = at0.Position - UP * 2
		local after = at + (if calm then 0.72 else 0.1)
		for i = 0, 4 do
			st.r:at(after + i * 0.105, function()
				local to = w.eye().Position - UP * 4.4
				w.say("BareStep", stood:Lerp(to, math.min(1, 0.2 + i * 0.22)), 0.8 + i * 0.05, 1.08)
			end)
		end
		st.r:at(after + 0.4, function()
			w.say("ColdAir", if Fright.side(w) < 0 then "left" else "right", 1)
		end)
		return again
	end
	local again = dark(out)
	-- (whoever runs in to him finds the dark at once)
	r:during(0, out - 0.05, function()
		if (w.shades.head(s) - w.eye().Position).Magnitude < 3.1 then
			local r2 = chapter(st)
			light(st, false)
			r2:ends(dark(0) + 0.4)
		end
	end)
	r:ends(again + 0.5)
end

local function homeAgain(st: State)
	local r, w, h = chapter(st), st.w, st.h
	deaf(st)
	st.ember = 0
	local waited = 0
	r:during(0, 12, function(_, _, dt)
		local eye = h.frame:PointToObjectSpace(w.eye().Position)
		local p = mine(st)
		if within(h, p) then
			waited = 0
			return
		end
		waited += dt
		local looksIn = through(h, eye, Vector3.new(0, 2, 1.5)) and Fright.sees(w, world(st, 0, 3, -h.z), 58)
		if waited < OUTSIDE or (looksIn and waited < 4) or off(h, p) < 0.4 then
			return
		end
		if taken(w, h) then
			chapter(st):ends(0.1) -- (a friend has gone in)
			return
		end
		-- where they can see him from where they are now
		local best, least = STANDS[beside(h, p)], math.huge
		if not looksIn then
			for _, one in STANDS do
				local at = before(h, one)
				local head = Vector3.new(at.X, 4.6, at.Z)
				if eye.Z < -h.z and through(h, eye, head) then
					local k = (-h.z - eye.Z) / (head.Z - eye.Z)
					local aside = math.abs(eye.X + (head.X - eye.X) * k)
					if aside < least then
						best, least = one, aside
					end
				end
			end
		end
		local again = chapter(st)
		st.fell, st.hop = nil, 9
		local at, fist = before(h, best)
		if looksIn then
			-- they stand and look into it: then the boards are struck before their eyes, and nobody is there
			for i, t in KNOCKS do
				knock(st, t, world(st, 0.4, 3.9, h.z), 1.1, function()
					st.hop = 0
					dust(st, 0.4, 4.6, h.z - 0.3, -Vector3.zAxis, 8 + i * 2, 0.3)
				end)
			end
			again:ends(3.2)
			return
		end
		light(st, true)
		put(st, at, at + best.into, 2)
		st.s.looks = false
		st.s.bow = 9
		st.fist = { side = "Right", at = fist, into = best.into, back = 0, weight = 1 }
		for round = 0, 1 do
			for i, t in KNOCKS do
				knock(st, 0.02 + t + round * 3.4, h.frame:PointToWorldSpace(fist), 1.15 - round * 0.15, nil)
			end
		end
		again:when(0.12, 6.6, function()
			return Fright.sees(w, w.shades.head(st.s), 40)
		end, function()
			turnsRound(st)
		end, function()
			light(st, false)
		end)
		again:at(6.9, function()
			gone(st)
			st.stub.Transparency = 1
			st.ember = 0
		end)
		again:ends(7.4)
	end)
	r:ends(12)
end

--==========================================================================
-- THE FIRST TIME, INSIDE
--==========================================================================
-- Whoever is in there is told apart from whoever has gone out again.
local function outAgain(st: State, r: Reel.Reel, fn: () -> ())
	r:during(0, 600, function()
		local p = mine(st)
		if p.Z < -st.h.z - 0.35 or off(st.h, p) > 0.6 then
			fn()
		end
	end)
end

-- They do not dare to go out: it goes away.
local function goesAway(st: State)
	local r, w, side = chapter(st), st.w, st.side
	outAgain(st, r, function()
		homeAgain(st)
	end)
	for i = 0, 5 do
		r:at(i * 0.42, function()
			w.say("BareStep", world(st, side * (DOOR + 1 + i * 1.6), -0.2, -st.h.z - 1 + i * 0.7), 1 - i * 0.13)
		end)
	end
	r:during(3, 14, function() end)
	r:ends(14)
end

-- Its head at (x, z) in the house, its breast toward `toward`: the body goes with it. (A body sways and nods: how its head hangs is
-- taken slowly, or it would tremble. In its very first picture it still hangs where it was kept.)
local function headTo(st: State, x: number, z: number, toward: Vector3)
	local s = st.s
	local hangs = s.at:PointToObjectSpace(st.w.shades.head(s))
	if hangs.Magnitude < 6 then
		st.hangs = if st.hangs then st.hangs:Lerp(hangs, 0.12) else hangs
	end
	local turned = CFrame.lookAt(Vector3.zero, way(st, toward))
	local at = world(st, x, 0, z) - turned:VectorToWorldSpace(st.hangs or Vector3.new(0, 2, -0.3))
	s.at = turned + Vector3.new(at.X, s.at.Position.Y, at.Z)
end

-- Four fingers round the doorpost; and then, beside them, half a face.
local function looksRound(st: State)
	local w, h, side, s = st.w, st.h, st.side, st.s
	local r = chapter(st)
	local post = Vector3.new(side * DOOR, 4.05, -h.z)
	local depth = WALL + 0.8 -- studs of its head before the middle of the wall
	local hand = if side < 0 then "Right" else "Left"
	-- where the outer edge of the post ends what they can see from where they stand, at the depth of its head
	local function edge(): number
		local eye = h.frame:PointToObjectSpace(w.eye().Position)
		local x = side * DOOR + (side * DOOR - eye.X) * (depth - WALL) / math.max(0.8, eye.Z + h.z + WALL)
		return math.clamp(x * side, 0.6, DOOR + 1.6)
	end
	local out = 0.62 -- studs its head is beyond that line: 0 is half a face
	local turn = -40 -- degrees its breast is turned into the shed (at first away from it: that shoulder reaches in, and its head is hidden)
	local come, shut = 0, 0
	local function leans()
		headTo(st, side * (edge() + out), -h.z - depth, Vector3.new(-side * math.cos(math.rad(turn)), 0, math.sin(math.rad(turn))))
	end
	-- the hand comes round the outer edge; the palm on the edge, the fingers on the post
	local function holds()
		s.hands[hand] = {
			at = h.frame:PointToWorldSpace(post + Vector3.new(side * (0.75 - 0.9 * come), -0.3 * (1 - come), -WALL - 0.75 + 0.6 * come)),
			fingers = way(st, Vector3.new(side * (0.34 * shut - 0.3), 0.3, 1).Unit),
			palm = way(st, Vector3.new(side, 0, 0.3).Unit),
			elbow = Vector3.new(0, -1, 0.15), -- (down: at its side is the wall)
			weight = 1,
		}
		s.open = { [hand] = -1 + 1.55 * shut }
	end
	put(st, Vector3.new(side * (edge() + 1), 0, -h.z - depth), Vector3.new(0, 0, -h.z - depth), 2)
	s.bow, s.stare = 4, 1
	leans()
	holds()
	r:during(0, 600, function()
		leans()
		holds()
	end)
	local function off_()
		-- it is quick when it has been seen
		local d = chapter(st)
		local was, held, beyond = come, shut, out
		outAgain(st, d, function()
			gone(st)
			homeAgain(st)
		end)
		d:during(0, 0.27, function(k)
			out = beyond + (1.3 - beyond) * math.min(1, k * 1.12)
			leans()
		end)
		d:during(0.06, 0.26, function(k)
			come, shut = was * (1 - k), held * (1 - k)
			holds()
		end)
		d:at(0.28, function()
			gone(st)
			w.dark.lift(1.6)
		end)
		for i = 0, 3 do
			d:at(0.2 + i * 0.15, function()
				w.say("BareStep", world(st, side * (DOOR + 1.6 + i * 1.3), -0.2, -h.z - 0.9 + i * 1.1), 0.85 - i * 0.17, 1.05)
			end)
		end
		d:at(12, function()
			goesAway(st)
		end)
	end
	outAgain(st, r, function()
		gone(st)
		w.dark.lift(0.6)
		homeAgain(st)
	end)
	r:during(0.05, 0.31, function(k)
		come = Fright.ease(k)
	end)
	r:during(0.31, 0.56, function(k)
		shut = k
	end)
	for i = 0, 3 do
		r:at(0.33 + i * 0.065, function()
			w.say("Tick", h.frame:PointToWorldSpace(post), 1.4, 1.3 + i * 0.08)
		end)
	end
	-- (it holds on: the boards creak under it)
	r:at(0.95, function()
		w.say("Creak", h.frame:PointToWorldSpace(post), 0.7)
	end)
	-- half a face, slowly
	r:during(1.15, 1.95, function(k)
		local e = Fright.ease(k)
		out = 0.62 - 0.6 * e
		turn = -40 + 50 * e
		s.bow = 4 + 18 * e
		s.tilt = 24 * side * e
	end)
	r:at(1.9, function()
		w.say("Breath", w.shades.head(s), 1.8)
	end)
	r:during(2.35, 2.47, function(k)
		-- a jerk of its head: it has found them
		out = 0.02 - 0.55 * k
		depth = WALL + 0.8 - 0.35 * k
		turn = 10 + 20 * k
		s.bow = 22 + 9 * k
		s.tilt = (24 + 16 * k) * side
	end)
	r:at(2.36, function()
		w.say("Neck", w.shades.head(s), 1.8)
	end)
	r:at(3, off_)
	r:during(0.1, 3, function()
		if ((mine(st) - post) * FLAT).Magnitude < 2.4 then
			off_()
		end
	end)
end

local function fingers(st: State)
	local r, w, h, side = chapter(st), st.w, st.h, st.side
	outAgain(st, r, function()
		w.dark.lift(0.6)
		homeAgain(st)
	end)
	-- the light sinks while they listen
	r:at(0.1, function()
		w.dark.dim(0.74, 5, 1.6, 1.3)
	end)
	local post = Vector3.new(side * DOOR, 4.6, -h.z)
	r:during(NOTHING, 600, function(_, t)
		local far = ((mine(st) - post) * FLAT).Magnitude
		if full(st, side * (DOOR + 0.9), -h.z - 1.1) then
			goesAway(st)
		elseif far > 2.6 and (t > NOTHING + 2.4 or Fright.sees(w, h.frame:PointToWorldSpace(post + Vector3.new(0, 0, 0.6)), 44)) then
			looksRound(st)
		elseif t > 9 then
			goesAway(st)
		end
	end)
end

-- Along the side wall toward the doorway, nearer and nearer; where the nails are, dust runs down inside.
local function nails(st: State, from: number)
	local r, w, h, side = st.r, st.w, st.h, st.side
	local strokes = 15
	for i = 0, strokes - 1 do
		local k = i / (strokes - 1)
		-- (four fingers: four strokes, and a breath)
		local at = from + NAILS * (k ^ 0.92) + 0.05 * (i % 4)
		local z = h.z - 0.5 - (2 * h.z - 0.5) * k
		r:at(at, function()
			local share = 0.85 + 0.6 * k
			if k < 0.93 then
				w.say("Nails", world(st, side * (h.x + 0.3), 4 + 0.3 * math.sin(i * 1.7), z), share)
				dust(st, side * (h.x - 0.3), 4.2, z, Vector3.new(-side, 0, 0), 4, 0.2)
			else
				w.say("Nails", world(st, side * (DOOR + 0.5), 4, -h.z - 0.3), share)
			end
		end)
	end
end

local function inside(st: State)
	local r, w, h = chapter(st), st.w, st.h
	deaf(st)
	local quiet = 0
	r:during(0, 600, function(_, t, dt)
		-- the wick dies while they look at it
		if t > 0.7 then
			st.ember = math.max(0, st.ember - dt / 1.1)
		end
		if w.page() == nil and w.hold() == nil then
			quiet += dt
		end
		if quiet < GOES then
			return
		end
		local c = chapter(st)
		outAgain(st, c, function()
			homeAgain(st)
		end)
		local p = mine(st)
		st.side = if p.X > 0.5 then -1 elseif p.X < -0.5 then 1 else Fright.side(w)
		-- on the boards that are beside them
		local x = math.clamp(p.X, -h.x + 0.9, h.x - 0.9)
		for i, at in KNOCKS do
			knock(st, at, world(st, x, 4.1, h.z + 0.3), 1.2, function()
				dust(st, x, 4.7, h.z - 0.3, -Vector3.zAxis, 7 + i * 3, 0.3)
				st.hop = 0
				w.rumble(0.3)
				if i == 3 then
					st.fell = 0
				end
			end)
		end
		c:at(KNOCKS[3] + 0.3, function()
			w.say("Tick", world(st, st.candle.X, 0.2, st.candle.Z), 1.2, 1.1)
		end)
		nails(st, 2.1)
		c:at(2.1 + NAILS + 0.25, function()
			fingers(st)
		end)
	end)
	outAgain(st, r, function()
		homeAgain(st)
	end)
end

--==========================================================================
-- THE SECOND TIME, INSIDE: it stands in the doorway
--==========================================================================
local function polite(st: State)
	local r, w, h = chapter(st), st.w, st.h
	for i = 0, 2 do
		r:at(0.75 + i * 0.44, function()
			w.say("KnockWood", world(st, st.side * DOOR, 4, -h.z), 0.62)
		end)
	end
	r:when(2.4, 8, function()
		return Fright.unseen(w, st.stub.Position)
	end, function()
		local c = chapter(st)
		c:ends(0.1)
	end, function() end)
	r:ends(8)
end

local function holdsTheDoor(st: State)
	local w, h, s = st.w, st.h, st.s
	-- (it is taller than the doorway: it stoops, and looks up at them from under the timber)
	put(st, Vector3.new(0, 0, -h.z - WALL - 1.02), Vector3.new(0, 0, 0), 2)
	knees(st, 0.42)
	s.stare = 1
	s.bow = 22
	local stood = s.at
	local function posts(weight: number)
		for name, side in { Right = -1, Left = 1 } :: { [string]: number } do
			s.hands[name] = {
				at = world(st, side * (DOOR - 0.08), 3.95 + 0.2 * side * st.side, -h.z - 0.12),
				fingers = way(st, Vector3.new(side * 0.35, 0.5, 0.8).Unit),
				palm = way(st, Vector3.new(side, 0, 0.35).Unit),
				weight = weight,
			}
		end
		s.open = { Right = 0.45, Left = 0.45 }
	end
	posts(1)

	local function shock()
		local r = chapter(st)
		r:at(0.02, function()
			w.say("BlowSoft", w.shades.head(s), 1.2)
			Fright.strike(w, 1.9, 0.6 * st.side, 1)
		end)
		local tilts = if w.calm then 0.5 else 0.14
		r:at(0.5, function()
			w.say("Neck", w.shades.head(s), 1.9)
		end)
		r:during(0.48, 0.48 + tilts, function(k)
			s.tilt = 34 * st.side * Fright.ease(k)
		end)
		r:during(0.9, 1.25, function(k)
			-- it leans in to them
			s.bow = 22 + 16 * Fright.ease(k)
			s.at = stood * CFrame.new(0, 0, -0.55 * Fright.ease(k))
		end)
		local function ends(at: number)
			black(st, at, 0.5, function()
				gone(st)
			end)
			st.r:at(at + (if w.calm then 2 else 0.9), function()
				polite(st)
			end)
		end
		ends(1.16)
		r:during(0.1, 1.1, function()
			if (w.shades.head(s) - w.eye().Position).Magnitude < 2.7 then
				chapter(st)
				ends(0)
			end
		end)
	end

	local r = chapter(st)
	local head = 40
	r:when(0, 6, function()
		return Fright.sees(w, w.shades.head(s), head)
	end, shock, function()
		gone(st)
		polite(st)
	end)
	-- they do not turn round: it asks them to
	r:at(2.6, function()
		w.say("KnockWood", world(st, st.side * DOOR, 4, -h.z), 0.9)
	end)
	r:during(0, 6, function()
		if (w.shades.head(s) - w.eye().Position).Magnitude < 2.2 then
			gone(st)
			polite(st)
		end
	end)
end

local function insideSecond(st: State)
	local r, w, h = chapter(st), st.w, st.h
	deaf(st)
	st.side = Fright.side(w)
	local quiet = 0
	outAgain(st, r, function()
		leaves(st)
	end)
	r:during(0, 600, function(_, t, dt)
		if t > 0.7 then
			st.ember = math.max(0, st.ember - dt / 1.1)
		end
		if w.page() == nil and w.hold() == nil then
			quiet += dt
		end
		if quiet < 1.3 or (w.eye().Position - world(st, 0, 4.6, -h.z - 1.2)).Magnitude < ROOM or full(st, 0, -h.z - 1.2) then
			return
		end
		if Fright.unseen(w, world(st, 0, 4.6, -h.z - 1.2), TURNED) then
			holdsTheDoor(st)
		elseif quiet > 5.5 then
			-- they do not let the doorway out of their eyes: then the light does
			local c = chapter(st)
			black(st, 0, 0.6, function() end)
			c:at(if w.calm then 0.7 else 0.3, function()
				holdsTheDoor(st)
			end)
		end
	end)
end

--==========================================================================
-- THE THIRD TIME: on the roof
--==========================================================================
local TAPS = { 0, 0.15, 0.68, 0.82, 1.55, 1.7, 2.45, 2.58, 3.3 }

local function offTheRoof(st: State, from: number)
	local r, w, h = st.r, st.w, st.h
	for i = 0, 6 do
		r:at(from + i * 0.095, function()
			local z = -h.z + 2 * h.z * i / 6
			w.say("BareStep", world(st, 0.4 * (-1) ^ i, EAVES + 2, z), 0.9)
			dust(st, 0.4 * (-1) ^ i, EAVES, z, Vector3.zero, 3)
		end)
	end
	r:at(from + 1.05, function()
		w.say("BodyDown", world(st, 0, 0, h.z + 2.5), 0.42)
	end)
end

local function comesDown(st: State)
	local r, w, h, s = chapter(st), st.w, st.h, st.s
	-- (drawn upside down: it lies on the roof and looks in under the timber)
	put(st, Vector3.new(0, 0, -h.z - WALL - 0.75), Vector3.new(0, 0, 0), 2)
	s.stare = 1
	local stands = s.at.Rotation
	local long = 2.7 -- studs from its middle to its head
	local drawn = false
	local function draw(head: number, weight: number, sway: number)
		if drawn and s.real then
			local is = ((s.real :: CFrame).Position - w.shades.head(s)):Dot(UP)
			if is > 1.5 and is < 3.5 then
				long += (is - long) * 0.2
			end
		end
		drawn = true
		local at = world(st, 0.06 * sway, head + long, -h.z - WALL - 0.75)
		s.real = CFrame.new(at) * stands * CFrame.Angles(0, 0, math.pi)
		for name, side in { Right = 1, Left = -1 } :: { [string]: number } do
			local x = side * 0.98
			s.hands[name] = {
				at = world(st, x, LINTEL - 0.1 + 0.9 * (1 - weight), -h.z - 0.3 - 0.5 * (1 - weight)),
				fingers = way(st, Vector3.new(0, -0.55, 0.85).Unit),
				palm = way(st, Vector3.new(0, 0.85, 0.5).Unit),
				weight = 1,
			}
		end
		s.open = { Right = -0.6 + 0.9 * weight, Left = -0.6 + 0.9 * weight }
	end
	local HIDDEN, LOW = LINTEL + 0.75, 3.5
	draw(HIDDEN, 0, 0)
	local comes = if w.calm then 0.9 else 0.2
	local from = 0.95
	r:during(0, 0.4, function(k)
		draw(HIDDEN, Fright.ease(k), 0)
	end)
	for i = 0, 3 do
		r:at(0.26 + i * 0.05, function()
			w.say("Tick", world(st, if i % 2 == 0 then 1 else -1, LINTEL, -h.z), 1.4, 1.2)
		end)
	end
	r:during(0.4, from, function()
		draw(HIDDEN, 1, 0)
	end)
	r:during(from, from + comes, function(k)
		draw(HIDDEN + (LOW - HIDDEN) * Fright.ease(k), 1, 0)
	end)
	r:at(from + comes * 0.8, function()
		w.say("BlowSoft", w.shades.head(s), 1.2)
		w.say("CrySoft", w.shades.head(s), 0.8)
		Fright.strike(w, -1.8, 0.5, 1)
	end)
	r:during(from + comes, 600, function(_, t)
		draw(LOW, 1, math.sin(t * 5))
	end)
	-- it lays its head to one side
	r:at(from + comes + 0.36, function()
		w.say("Neck", w.shades.head(s), 1.8)
	end)
	r:during(from + comes + 0.34, from + comes + (if w.calm then 0.8 else 0.46), function(k)
		s.tilt = 28 * Fright.ease(k)
	end)
	local function ends(at: number)
		local again = black(st, at, 0.5, function()
			gone(st)
		end)
		offTheRoof(st, again + 0.15)
		st.r:ends(again + 2.6)
	end
	ends(from + comes + 0.86)
	r:during(from, from + comes + 0.74, function()
		if (w.shades.head(s) - w.eye().Position).Magnitude < 2.2 then
			chapter(st)
			ends(0)
		end
	end)
end

local function onTheRoof(st: State)
	local r, w, h = chapter(st), st.w, st.h
	local quiet = 0
	r:during(0, PATIENCE, function(_, _, dt)
		if not within(h, mine(st)) then
			if off(h, mine(st)) > LEAVES then
				chapter(st):ends(0.05)
			end
			return
		end
		if w.page() == nil and w.hold() == nil then
			quiet += dt
		end
		if quiet < 1.5 then
			return
		end
		local c = chapter(st)
		-- they go out while it is up there: it is off over the roof, and down behind the shed
		local function flees()
			local d = chapter(st)
			offTheRoof(st, 0.12)
			d:ends(2.4)
		end
		outAgain(st, c, flees)
		for i, at in TAPS do
			local z = h.z - 0.4 - (2 * h.z - 0.3) * (at / TAPS[#TAPS])
			local x = 0.55 * (-1) ^ i
			c:at(at, function()
				w.say("BareStep", world(st, x, EAVES + 1.6, z), 0.75 + 0.2 * at / 3.3, 0.86)
				dust(st, x, EAVES, z, Vector3.zero, 7, 0.45)
				if i == 3 or i == 7 then
					w.say("Creak", world(st, x, EAVES + 1, z), 0.55)
				end
			end)
		end
		c:at(TAPS[#TAPS] + 0.5, function()
			-- in the doorway itself
			w.say("Grains", world(st, 0, LINTEL, -h.z), 2.2)
			dust(st, 0, LINTEL - 0.2, -h.z - 0.1, Vector3.zero, 14, 1.1)
		end)
		local waits = 0
		c:during(TAPS[#TAPS] + 1.5, 600, function(_, _, dt2)
			waits += dt2
			local far = (w.eye().Position - world(st, 0, 4, -h.z - 1)).Magnitude
			if far > 2.7 and not full(st, 0, -h.z - 1) and (waits > 3 or Fright.sees(w, world(st, 0, 4, -h.z - 0.5), 46)) then
				comesDown(st)
			elseif waits > 9 then
				flees()
			end
		end)
	end)
	r:ends(PATIENCE)
end

--==========================================================================
-- THEY COME NEAR
--==========================================================================
-- Up and down, up and down.
local function walksAbout(st: State)
	local h = st.h
	local round = { { -0.6, 0.4 }, { -0.6, -0.57 }, { 0.6, -0.57 }, { 0.6, 0.3 }, { -0.6, 0.4 } }
	local points = {}
	for i, p in round do
		points[i] = world(st, p[1] * h.x, 0, p[2] * h.z)
	end
	local function again()
		st.w.shades.go(st.s, points, PACE, true, again)
	end
	put(st, Vector3.new(-0.6 * h.x, 0, 0.4 * h.z), Vector3.new(-0.6 * h.x, 0, -h.z), 2)
	st.s.looks = false
	again()
end

local function round(st: State)
	local r, w, h = chapter(st), st.w, st.h
	local steps, last, late = 0, nil :: number?, false
	st.listens = w.onStep(function()
		local p = mine(st)
		local far = off(h, p)
		if far < 0.8 or far > BESIDE or steps >= STEPS or p.Z < -h.z - 0.4 then
			return
		end
		steps += 1
		last = w.now()
		r:at(r.t + 0.1, function()
			w.say("BareStep", world(st, math.clamp(p.X, -h.x + 0.8, h.x - 0.8), 0, math.clamp(p.Z, -h.z + 0.8, h.z - 0.8)), 0.5, 0.94)
		end)
	end)
	r:during(0, PATIENCE, function()
		local p = mine(st)
		if within(h, p) then
			inside(st)
			return
		end
		if off(h, p) > LEAVES then
			leaves(st)
			return
		end
		calls(st)
		-- they stand still, and so does it: one step later
		if last and not late and steps >= 3 and w.now() - (last :: number) > 0.62 then
			late = true
			w.say("BareStep", world(st, math.clamp(p.X, -h.x + 0.8, h.x - 0.8), 0, math.clamp(p.Z, -h.z + 0.8, h.z - 0.8)), 0.6, 0.94)
		end
	end)
	r:at(PATIENCE, function()
		leaves(st)
	end)
end

local function waitsInside(st: State)
	local r, h = chapter(st), st.h
	r:during(0, PATIENCE, function()
		local p = mine(st)
		if within(h, p) then
			insideSecond(st)
		elseif off(h, p) > LEAVES then
			leaves(st)
		else
			calls(st)
		end
	end)
	r:at(PATIENCE, function()
		leaves(st)
	end)
end

-- The light is out, and he with it.
local function darkInside(st: State, after: () -> ())
	local w, h = st.w, st.h
	light(st, false)
	st.fist = nil
	local eye = h.frame:PointToObjectSpace(w.eye().Position)
	local near = st.here and off(h, mine(st)) < 15 and through(h, eye, h.frame:PointToObjectSpace(w.shades.head(st.s)))
	local r = chapter(st)
	if near then
		-- (they look in at the doorway: then their own flame ducks with it)
		black(st, 0, 0.25, function()
			gone(st)
		end)
		r:at(if w.calm then 0.75 else 0.2, after)
	else
		r:at(0.1, function()
			gone(st)
			after()
		end)
	end
end

-- He has heard them: he goes to the wall on their side.
local function hears(st: State, knocks: boolean)
	local r, w, h, s = chapter(st), st.w, st.h, st.s
	local p = mine(st)
	local after = if knocks then function()
		round(st)
	end else function()
		waitsInside(st)
	end
	-- they are at the doorway already, or in it: out at once
	r:during(0, 600, function()
		local q = mine(st)
		if within(h, q) or (q.Z < -h.z and off(h, q) < 5 and through(h, h.frame:PointToObjectSpace(w.eye().Position), Vector3.new(0, 4, 0))) then
			darkInside(st, after)
		elseif off(h, q) > LEAVES then
			darkInside(st, function()
				leaves(st)
			end)
		end
	end)
	local which = beside(h, p)
	if p.Z < -h.z and math.abs(p.X) < h.x + 2 then
		which = 1 -- (they see into the doorway: he turns his back to them)
	end
	local one = STANDS[which]
	local at, fist = before(h, one)
	local from = h.frame:PointToObjectSpace(s.at.Position) * FLAT
	w.shades.go(s, { h.frame:PointToWorldSpace(from), h.frame:PointToWorldSpace(from:Lerp(at - one.into * 1.1, 0.92)), h.frame:PointToWorldSpace(at) }, 2.9, true, function()
		local c = chapter(st)
		c:during(0, 600, function()
			local q = mine(st)
			if within(h, q) then
				darkInside(st, after)
			end
		end)
		if not knocks then
			-- (it stands and listens)
			c:at(0.8, function()
				darkInside(st, after)
			end)
			return
		end
		st.fist = { side = "Right", at = fist, into = one.into, back = 0, weight = 0 }
		c:during(0, 0.4, function(k)
			if st.fist then
				(st.fist :: Fist).weight = Fright.ease(k)
			end
		end)
		c:during(0.4, 1.8, function()
			s.bow = 9
		end)
		for i, t in KNOCKS do
			knock(st, 0.7 + t, h.frame:PointToWorldSpace(fist + one.into * 0.3), 1.2, function()
				dust(st, fist.X + one.into.X * 0.6, fist.Y + 0.6, fist.Z + one.into.Z * 0.6, one.into, 2)
				if i == 3 then
					darkInside(st, after)
				end
			end)
		end
	end)
end

local function approach(st: State, knocks: boolean)
	local r, w, h = chapter(st), st.w, st.h
	local seen, last, turn = 0, -9, 0
	light(st, true)
	walksAbout(st)
	r:during(0, 60, function(_, t, dt)
		local p = mine(st)
		local far = off(h, p)
		-- (the wall on their side: its middle and its two ends, one after the other, for a trunk may stand before one of them)
		turn = (turn + 1) % 3
		local x, z = math.clamp(p.X, -h.x - 0.4, h.x + 0.4), math.clamp(p.Z, -h.z - 0.4, h.z + 0.4)
		if turn > 0 then
			local aside = if turn == 1 then 0.9 else -0.9
			if math.abs(z) > h.z then
				x = aside * h.x
			else
				z = aside * h.z
			end
		end
		if Fright.sees(w, world(st, x, 3, z), 46) then
			last = t
		end
		if t - last < 0.2 then
			seen += dt
		end
		if far > LEAVES then
			darkInside(st, function()
				leaves(st)
			end)
		elseif within(h, p) then
			darkInside(st, if knocks then function()
				inside(st)
			end else function()
				insideSecond(st)
			end)
		elseif t > 0.6 and (seen > LOOKS or far < HEARS or t > BURNS) then
			hears(st, knocks)
		end
	end)
end

--==========================================================================
-- THE HUT, LATER
--==========================================================================
local lately = { visit = -1, hut = false } -- the visit in which the shed was played; and they have been at the hut since

local function atTheHut(w: Fright.World): any?
	if lately.visit ~= w.visit then
		return nil
	end
	local h = house(w, HUT)
	if not h then
		return nil
	end
	local p = h.frame:PointToObjectSpace(w.feet())
	local far = off(h, p)
	if far < 5 then
		lately.hut = true
	elseif far > 24 then
		lately.hut = false
	end
	if lately.hut and far > 9.5 and Fright.unseen(w, h.frame:PointToWorldSpace(Vector3.new(0, 3, -h.z - 0.5)), 50) then
		return { key = "hut" }
	end
	return nil
end

local function oneKnock(w: Fright.World): Reel.Reel?
	local h = house(w, HUT)
	if not h or taken(w, h) then
		return nil
	end
	lately.hut = false
	lately.visit = -1
	local r = Reel.new()
	r:at(0.1, function()
		local p = h.frame:PointToObjectSpace(w.feet())
		w.say("KnockWood", h.frame:PointToWorldSpace(Vector3.new(math.clamp(p.X, -h.x, h.x), 3.6, math.clamp(p.Z, -h.z, h.z))), 1.15)
	end)
	r:ends(1.6)
	return r
end

--==========================================================================
local function which(w: Fright.World): number
	return w.seen % 3
end

function SomebodyHome.begin(w: Fright.World): Reel.Reel?
	if w.rows and w.rows.Hut then
		return oneKnock(w)
	end
	local h = house(w, SHED)
	if not h or taken(w, h) then
		return nil
	end
	local p = h.frame:PointToObjectSpace(w.feet())
	if off(h, p) > LEAVES or math.abs(p.Y) > 14 then
		return nil
	end
	local s = w.shades.body(BODY) or w.shades.body(OTHER)
	if not s then
		return nil -- (they are being made ready)
	end
	local r = Reel.new()
	local st: State = {
		w = w, r = r, h = h, s = s, here = false, t = 0,
		candle = Vector3.new(0.9, 0, h.z - 0.62),
		stub = nil :: any, flame = nil :: any, wick = nil :: any,
		lit = false, burn = 0, ember = 0, hop = 9, fell = nil, glow = nil,
		slits = {}, grains = {}, next = 1, fist = nil, listens = nil, side = 1, been = math.huge, called = false,
	}
	r:always(function()
		clear(st)
	end)
	candle(st)
	lately.visit, lately.hut = w.visit, false
	local turn = which(w)
	if turn == 2 then
		st.stub.Transparency = 1
		onTheRoof(st)
	elseif within(h, p) then
		if turn == 0 then
			inside(st)
		else
			insideSecond(st)
		end
	else
		gaps(st)
		approach(st, turn == 0)
	end
	return r
end

function SomebodyHome.spot(w: Fright.World): any?
	if w.rows and w.rows.Hut then
		return atTheHut(w)
	end
	local h = house(w, SHED)
	if not h then
		return nil
	end
	local p = h.frame:PointToObjectSpace(w.feet())
	if math.abs(p.Y) > 14 then
		return nil
	end
	if which(w) == 2 then
		return if within(h, p) then { key = "home" } else nil
	end
	return if off(h, p) < COMES then { key = "home" } else nil
end

-- They are on the way to it: until then nothing else is loud.
function SomebodyHome.waits(w: Fright.World): boolean
	local h = house(w, SHED)
	return h ~= nil and off(h, h.frame:PointToObjectSpace(w.feet())) < WAITS
end

return SomebodyHome :: Fright.Module
