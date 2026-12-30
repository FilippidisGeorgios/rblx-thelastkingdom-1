--!strict
--[[
	FrightsE.spec
	The frights that live by weight: the bones that look (Skulls), the one that is let down the well of the stair (PutDown), the
	wrapped one that rises (FortySecond), the lid of the tomb (StoneLid), the rope that is pulled from above (RopePulls).
	The rules that hold for all of them are asked by FrightStage; here is what each of these is FOR.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Reel = require(ReplicatedStorage.Shared.Fear.Reel)
local FixtureMotion = require(ReplicatedStorage.Shared.Anim.FixtureMotion)
local Frights = ReplicatedStorage.Shared.Fear.Frights
local FortySecond: any = require(Frights.FortySecond)
local PutDown: any = require(Frights.PutDown)
local RopePulls: any = require(Frights.RopePulls)
local Skulls: any = require(Frights.Skulls)
local StoneLid: any = require(Frights.StoneLid)
local Stage = require(script.Parent.FrightStage)

local EACH = 1 / 60

local function level(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z).Unit
end

-- They look at `at` from where they stand.
local function lookAt(s: any, at: Vector3)
	s.look = (at - s.eye().Position).Unit
end

--==========================================================================
-- THE BONES
--==========================================================================
local LEVER = Vector3.new(-39.5, -66.7, -756)
local SHELF, HEAP = Vector3.new(-33.6, -66.6, -753.4), Vector3.new(-28, -68.6, -764)

-- The room of bones as it is built: the lever in the west wall, five skulls on the shelf at the left shoulder, ten and five on the
-- east one, thirty-eight in the heap; and the way out to the east.
local function bones(options: any): (any, { any })
	local o = table.clone(options or {})
	o.hollows = o.hollows or { { Vector3.new(-40, -70, -777), Vector3.new(-16, -60, -752) }, { Vector3.new(-17, -70, -777), Vector3.new(60, -60.4, -769) } }
	o.at = o.at or Vector3.new(-35, -70, -756)
	o.look = o.look or Vector3.new(-1, 0, 0)
	local s = Stage.new(o)
	local all: { any } = {}
	local size = Vector3.new(0.53, 0.75, 0.73)
	local function skull(x: number, y: number, z: number, yaw: number)
		table.insert(all, Stage.put(s, "Bones.Skull", CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0), size))
	end
	for i = 0, 4 do
		skull(-35.15 + i * 0.75, -67.06, -753.35, i)
	end
	for i = 0, 9 do
		skull(-17.1, -69.5, -752.15 - i * 0.85, math.pi / 2)
	end
	for _, ring in { { 2.5, -69.7, 15 }, { 1.8, -69.2, 12 }, { 1.1, -68.7, 8 }, { 0.45, -68.17, 3 } } do
		for i = 1, ring[3] do
			local a = i / ring[3] * 2 * math.pi
			skull(-28 + math.cos(a) * ring[1], ring[2], -764 + math.sin(a) * ring[1], a)
		end
	end
	for i = 0, 9 do
		skull(-65.2, -64.75, -864.15 - i * 0.85, math.pi / 2)
	end
	Stage.put(s, "Marks.lever_ossuary", CFrame.new(LEVER), Vector3.new(2, 6, 2))
	return s, all
end

-- The hand at the lever for 1.4 s, and it falls.
local function pull(s: any, t: number)
	if t < 1.4 then
		s.hand = { name = "Lever_lever_ossuary", since = s.t - t, at = LEVER }
	elseif s.hand then
		s.hand = nil
		s.opened = { name = "Lever_lever_ossuary", since = s.t, at = LEVER }
	end
end

-- Does it look at `point`: 1 straight at it, 0 across, -1 its back
local function atThem(k: any, point: Vector3): number
	return level(k.CFrame.LookVector):Dot(level(point - k.Position))
end

--==========================================================================
-- THE STAIR
--==========================================================================
local AXIS = Vector3.new(141, 0, -786.75)
local RISE, EVERY, WAY = 1.09, 0.262, 9.5 -- a step's height, its angle round the axis, how far from the axis they walk

-- How high the step at this angle is (the angle grows on the way down; at 285 degrees it is y -18.9, as in the place)
local function stepAt(angle: number): number
	return math.max(-70, -18.9 - RISE * math.floor((angle - math.rad(285)) / EVERY + 0.5))
end

-- The stair down as it is built: the round well, its steps, the thin pillar, the wall nobody sees; and at the foot two coffins, one of
-- them with a wrapped man in it.
local function stair(options: any): any
	local o = table.clone(options or {})
	local solids = {}
	for i = -14, 52 do
		local a = math.rad(285) + i * EVERY
		local top = stepAt(a)
		if top > -69.5 then
			for _, far in { 7.2, 9.5, 11.8 } do
				local p = AXIS + Vector3.new(math.sin(a) * far, 0, math.cos(a) * far)
				local half = far * EVERY / 2 + 0.25
				table.insert(solids, { Vector3.new(p.X - half, top - 0.4, p.Z - half), Vector3.new(p.X + half, top, p.Z + half) })
			end
		end
	end
	o.solids = solids
	o.hollows = { { Vector3.new(127, -70, -801), Vector3.new(155, 14, -772.5) }, { Vector3.new(98, -70, -792), Vector3.new(130, -60.4, -782) } }
	local s = Stage.new(o)
	s.angle = math.rad(285)
	local up = CFrame.new(141, -31, -786.75) * CFrame.Angles(0, 0, math.rad(90))
	Stage.put(s, "Stairs.Down.Core", up, Vector3.new(82, 3.4, 3.4))
	Stage.put(s, "Stairs.Down.WellWall", up, Vector3.new(92, 12.8, 12.8))
	local function upright(x: number, y: number, z: number, way: number): CFrame
		return CFrame.fromMatrix(Vector3.new(x, y, z), Vector3.new(-way, 0, 0), Vector3.new(0, -0.2304, 0.9731 * way), Vector3.new(0, 0.9731, 0.2304 * way))
	end
	s.full = Stage.put(s, "Halls.Coffin_Wood", upright(113.4, -66.84, -782.86, -1), Vector3.new(2.6, 1.34, 6.77))
	s.empty = Stage.put(s, "Halls.Coffin_Wood", upright(112.4, -66.27, -790.5, 1), Vector3.new(2.6, 1.34, 6.77))
	s.linen = Stage.put(s, "Halls.Shroud_Linen", CFrame.new(113.4, -67, -782.86) * CFrame.Angles(0, 0, math.rad(-77)), Vector3.new(5.7, 1.16, 1.58))
	Stage.put(s, "Halls.Shroud_Linen", CFrame.new(-32.6, -67.9, -842.5), Vector3.new(5.99, 1.16, 1.58))
	s.feet = AXIS + Vector3.new(math.sin(s.angle) * WAY, stepAt(s.angle), math.cos(s.angle) * WAY)
	return s
end

-- They go down, `speed` studs a second; they look `turned` degrees into the well from the way they go (180: back up the stair).
local function down(s: any, speed: number, turned: number?, pitch: number?)
	s.angle += speed / WAY * EACH
	local a = s.angle
	s.feet = AXIS + Vector3.new(math.sin(a) * WAY, stepAt(a), math.cos(a) * WAY)
	s.walk = speed
	local way = CFrame.Angles(0, math.rad(turned or 20), 0):VectorToWorldSpace(Vector3.new(math.cos(a), 0, -math.sin(a)))
	s.look = (way + Vector3.new(0, pitch or -0.2, 0)).Unit
end

-- The body that the fright has put there: nil as long as it is out of the way.
local function wrapped(s: any): any
	for _, c in s.copies do
		if c.Name == "Shroud_Linen" and c.Parent and c.Position.Y > -200 then
			return c
		end
	end
	return nil
end

-- How far from the middle of the picture it is (degrees)
local function aside(s: any, at: Vector3): number
	return math.deg(math.acos(math.clamp(s.look:Dot((at - s.eye().Position).Unit), -1, 1)))
end

--==========================================================================
-- THE PHYSICIAN'S ROOM
--==========================================================================
-- As it is built: two that lie wrapped on their stands, heads to the south; by the south wall two coffins, one of them with a third in
-- it; and the way in from the north. (Each stand is closed in by a box that nobody sees.)
local function physician(options: any): any
	-- (a room that a failed test left behind would be taken for this one)
	for _, old in workspace:GetChildren() do
		if old.Name == "FrightStage" then
			old:Destroy()
		end
	end
	local o = table.clone(options or {})
	o.hollows = { { Vector3.new(-44, -70, -856), Vector3.new(-12, -57.6, -830) }, { Vector3.new(-30, -70, -831), Vector3.new(-18, -60.4, -790) } }
	local function box(x: number, y: number, z: number, wide: number, high: number, deep: number): { Vector3 }
		local half = Vector3.new(wide, high, deep) / 2
		return { Vector3.new(x, y, z) - half, Vector3.new(x, y, z) + half }
	end
	o.solids = { box(-32.6, -68.8, -842.5, 2.6, 2.4, 7.2), box(-24.4, -68.8, -847, 3, 2.4, 7.2), box(-17.6, -66.9, -854.4, 2.4, 6.6, 1.5), box(-21.2, -66.9, -854, 2.4, 6.6, 1.5) }
	o.at = o.at or Vector3.new(-36.4, -70, -840)
	o.look = o.look or Vector3.new(-32.6, -68, -842.5) - (o.at + Vector3.new(0, 4.6, 0)) -- (at the first one)
	local s = Stage.new(o)
	local function lying(x: number, y: number, z: number, feet: Vector3): any
		return Stage.put(s, "Halls.Shroud_Linen", CFrame.fromMatrix(Vector3.new(x, y, z), feet.Unit, Vector3.yAxis), Vector3.new(5.99, 1.16, 1.58))
	end
	local function coffin(x: number, y: number, z: number): any
		local up = Vector3.new(0, -0.2304, 0.9731).Unit
		return Stage.put(s, "Halls.Coffin_Wood", CFrame.fromMatrix(Vector3.new(x, y, z), Vector3.new(-1, 0, 0), up), Vector3.new(2.6, 1.34, 6.77))
	end
	s.one, s.two = lying(-32.6, -67.9, -842.5, Vector3.new(0.139, 0, 0.99)), lying(-24.4, -67.93, -847, Vector3.new(-0.242, 0, 0.97))
	s.full, s.empty = coffin(-17.6, -66.9, -854.41), coffin(-21.2, -66.94, -854.02)
	Stage.put(s, "Halls.Shroud_Linen", CFrame.fromMatrix(Vector3.new(-17.6, -67.06, -854.4), Vector3.new(0, -0.9836, -0.1804).Unit, Vector3.new(0, -0.1804, 0.9836).Unit), Vector3.new(5.7, 1.16, 1.58))
	s.lay = { one = s.one.CFrame, two = s.two.CFrame }
	return s
end

-- How upright it is (1: it stands on its heels, 0: it lies), and where its breast is.
local function tall(linen: any): number
	return -linen.CFrame.RightVector.Y
end
local function breast(linen: any): Vector3
	return (linen.CFrame * CFrame.new(-1.6, 0, 0)).Position
end
-- How near its length is to their eyes.
local function nearTo(s: any, linen: any): number
	local a, b = (linen.CFrame * CFrame.new(-3, 0, 0)).Position, (linen.CFrame * CFrame.new(3, 0, 0)).Position
	local eye, along = s.eye().Position, b - a
	return (a + along * math.clamp((eye - a):Dot(along) / along:Dot(along), 0, 1) - eye).Magnitude
end
local function asEver(s: any): boolean
	for name, was in s.lay do
		local is = s[name].CFrame
		if (is.Position - was.Position).Magnitude > 0.12 or is.RightVector:Dot(was.RightVector) < 0.9999 then
			return false
		end
	end
	return true
end

--==========================================================================
-- THE TOMB
--==========================================================================
local TOP = CFrame.fromMatrix(Vector3.new(-36, -67.94, -774.42), Vector3.zAxis, Vector3.yAxis) -- X to them, Y up from the stone, Z along it

-- A stone tomb before a wall, as it is built: its lid, and the candle that burns on it. They stand two steps before its free side.
local function tomb(options: any): any
	local o = table.clone(options or {})
	o.hollows = { { Vector3.new(-80, -70, -777.6), Vector3.new(0, -60, -740) } }
	o.at = o.at or Vector3.new(-36.4, -70, -770.4)
	local s = Stage.new(o)
	s.stone = Stage.put(s, "Halls.Tomb.Tomb_Stone", TOP * CFrame.new(0, -1.09, 0), Vector3.new(3.06, 2.18, 6.64))
	s.lid = Stage.put(s, "Halls.Tomb.TombLid_Stone", TOP * CFrame.new(-0.13, 0.28, 0), Vector3.new(3.33, 0.63, 7))
	s.wax = Stage.put(s, "Halls.Candle.Candle_2_Wax", TOP * CFrame.new(-0.4, 0.88, 2.2), Vector3.new(0.7, 0.52, 0.6))
	s.flame = Stage.put(s, "Halls.Candle.Flame", TOP * CFrame.new(-0.38, 1.37, 2.23), Vector3.new(0.16, 0.43, 0.15))
	s.light = Instance.new("PointLight")
	s.light.Brightness = 1.4
	s.light.Parent = s.flame
	Stage.put(s, "Marks.picture_a", CFrame.lookAt(TOP * Vector3.new(0.3, 0.6, 0), TOP * Vector3.new(2, 0.6, 0)), Vector3.new(0.2, 0.2, 0.2))
	lookAt(s, TOP * Vector3.new(0.4, 0.4, 0))
	return s
end

-- Where something is in the tomb's own space.
local function ofTomb(p: Vector3): Vector3
	return TOP:PointToObjectSpace(p)
end

-- How far the lid is from where it lies, and by how many degrees it is lifted.
local function lidIs(s: any): (number, number)
	return (s.lid.Position - TOP * Vector3.new(-0.13, 0.28, 0)).Magnitude, math.deg(math.acos(math.clamp(s.lid.CFrame.UpVector.Y, -1, 1)))
end

-- His hands (nil: none is led).
local function handOf(s: any, side: string): Vector3?
	local b = s.bodies[1]
	local h = b and b.used and b.hands[side]
	return if h then ofTomb(h.at) else nil
end

--==========================================================================
-- THE BELL ROPE
--==========================================================================
local GRIP = Vector3.new(2.7, -66.28, -4) -- the middle of its grip, a step before the wall at the right hand
local HOLE = Vector3.new(4, -66.6, -2.7) -- there the wall breaks

-- A bell rope that hangs before a wall. They stand four studs off and look at its grip.
local function bellRope(options: any): any
	local o = table.clone(options or {})
	o.at = o.at or Vector3.new(-0.3, -70, -1)
	local s = Stage.new(o)
	s.cord = Stage.put(s, "Marks.bell1.Pull.Rope.BellRope_Rope", CFrame.new(2.7, -64.75, -4), Vector3.new(0.25, 6.3, 0.27))
	s.wool = Stage.put(s, "Marks.bell1.Pull.Rope.BellRope_Wool", CFrame.new(GRIP), Vector3.new(0.32, 1.29, 0.32))
	s.pull = s.cord.Parent.Parent
	lookAt(s, GRIP)
	return s
end

-- They have pulled it, `ago` seconds ago.
local function rung(s: any, ago: number): any
	s.pull:SetAttribute("At", workspace:GetServerTimeNow() - ago)
	s.opened = { name = "Rope_bell1", since = s.t - ago, at = GRIP }
	return s
end

-- The fright begins as the game begins it: at the place it has asked for itself.
local function ropeBegins(s: any): any
	return RopePulls.begin(s.w, RopePulls.spot(s.w))
end

-- The end and the grip of the rope that hangs there in place of the true one.
local function ropeIs(s: any): (Vector3, Vector3)
	local last = s.copies[5]
	return last.CFrame * Vector3.new(0, -last.Size.Y / 2, 0), s.copies[6].Position
end

return function(t: any)
	t.test("Skulls: the rules hold, at every visit", function()
		for seen = 0, 3 do
			Stage.rules("Skulls " .. seen, function(calm: boolean)
				local s
				if seen == 3 then
					s = bones({ seen = seen, calm = calm, seed = seen, at = Vector3.new(10, -70, -773), look = Vector3.new(1, 0, 0), walk = 9 })
				else
					s = bones({ seen = seen, calm = calm, seed = seen })
				end
				return s, function()
					return Skulls.begin(s.w, nil)
				end
			end, function(s: any, at: number)
				if seen == 3 then
					s.walk = if at < 1.4 then 9 else 0
					if at > 2 and at < 4 or at > 5 then
						s.look = Vector3.new(-1, -0.7, 0).Unit
					else
						s.look = Vector3.new(1, -0.2, 0).Unit
					end
					return
				end
				pull(s, at)
				if at > 2.9 and at < 6.8 then
					lookAt(s, SHELF)
				elseif at >= 6.8 then
					lookAt(s, HEAP)
				end
			end, 24)
		end
	end)

	t.test("Skulls: nobody looks round, and nothing comes of it", function()
		Stage.rules("Skulls, unseen", function(calm: boolean)
			local s = bones({ calm = calm })
			return s, function()
				return Skulls.begin(s.w, { key = "lever" })
			end
		end, pull, 14)
		local s = bones()
		Stage.run(s, Skulls.begin(s.w, { key = "lever" }), 20, pull)
		assert(s.said.Tick ~= nil, "only a little bone")
		assert(not s.said.Breath and not s.said.Blow and s.jolts == 0 and s.dims == 0, "and no more")
		Stage.close(s)
	end)

	t.test("Skulls: while the lever is pulled, every one that is not seen turns to them, and none that is", function()
		local s, all = bones({ look = Vector3.new(1, -0.35, -1.1) }) -- (the heap is before them, the shelf at their back)
		local was: { any } = {}
		for i, k in all do
			was[i] = k.CFrame
		end
		s.hand = { name = "Lever_lever_ossuary", since = s.t, at = LEVER }
		Stage.run(s, Skulls.begin(s.w, { key = "lever" }), 1.2)
		local eye = s.eye()
		local turned, still = 0, 0
		for i, k in all do
			local dot = eye.LookVector:Dot((k.Position - eye.Position).Unit)
			if (k.Position - eye.Position).Magnitude > 26 or dot > 0.6 then
				assert((k.CFrame.LookVector - was[i].LookVector).Magnitude < 1e-3, "whoever is looked at lies still")
				still += 1
			elseif dot < 0.4 then
				assert(atThem(k, eye.Position) > 0.98, "out of the picture it looks at them")
				turned += 1
			end
			assert((k.Position - was[i].Position).Magnitude < 1e-3, "it lies where it lay")
		end
		assert(turned >= 5 and still >= 38, turned .. " turned, " .. still .. " still")
		Stage.close(s)
	end)

	-- (what the player does after the lever: from the shelf at their shoulder to the heap)
	local function looks(s: any, at: number)
		pull(s, at)
		if at > 2.9 and at < 6.8 then
			lookAt(s, SHELF)
		elseif at >= 6.8 then
			lookAt(s, HEAP)
		end
	end
	local function shelf(all: { any }): { any }
		return { all[1], all[2], all[3], all[4], all[5] }
	end

	t.test("Skulls: the first time they look past them, go with it round their back, and look at them again", function()
		local s, all = bones()
		local eye = s.eye().Position
		local first, past, again
		Stage.run(s, Skulls.begin(s.w, { key = "lever" }), 6.7, function(_, at)
			looks(s, at)
			local least, sum = 1, 0
			for _, k in shelf(all) do
				local a = atThem(k, eye)
				least, sum = math.min(least, a), sum + a / 5
			end
			if at > 3.4 and at < 3.42 then
				first = least
			elseif at > 4.5 and at < 4.52 then
				past = sum
			elseif at > 6.4 and at < 6.42 then
				again = least
			end
		end)
		assert(first > 0.98, "they look at them: " .. first)
		assert(past < 0.7, "then past them: " .. past)
		assert(again > 0.9, "and at them again: " .. again)
		assert(s.said.BareStep and s.said.Breath and s.said.Breath.where == "behind", "somebody has gone round behind them")
		assert(s.dims == 0, "and the light has not failed")
		Stage.close(s)
	end)

	t.test("Skulls: those that they look at do it, and no others", function()
		local s, all = bones()
		local eye = s.eye().Position
		local heap, left = 1, 1
		Stage.run(s, Skulls.begin(s.w, { key = "lever" }), 6, function(_, at)
			pull(s, at)
			if at > 2 then
				s.feet = Vector3.new(-32.5, -70, -758.5)
				lookAt(s, HEAP)
				eye = s.eye().Position
			end
			if at > 2.6 then
				local h, l = 0, 0
				for i = 16, 53 do
					h += atThem(all[i], eye) / 38
				end
				for _, k in shelf(all) do
					l += atThem(k, eye) / 5
				end
				heap, left = math.min(heap, h), math.min(left, l)
			end
		end)
		assert(heap < 0.8, "the heap looks past them: " .. heap)
		assert(left > 0.9, "the shelf at their back still looks at them: " .. left)
		Stage.close(s)
	end)

	t.test("Skulls: whoever turns round at once finds nobody, and hears the breath behind them all the same", function()
		local s = bones()
		Stage.run(s, Skulls.begin(s.w, { key = "lever" }), 12, function(_, at)
			pull(s, at)
			if at > 2.9 then
				lookAt(s, if at < 4.4 then SHELF else HEAP)
			end
		end)
		assert(s.said.Breath and s.said.Breath.t > 100 + 4.4, "the breath came after they had turned")
		Stage.close(s)
	end)

	t.test("Skulls: the second time they have come down, and stand about them, none too near, all of them with their faces up", function()
		local s, all = bones({ seen = 1 })
		local was: { any } = {}
		for i, k in all do
			was[i] = k.CFrame
		end
		local most, heap = 0, 0
		Stage.run(s, Skulls.begin(s.w, { key = "lever" }), 24, function(_, at)
			looks(s, at)
			local down, still = 0, 0
			for i, k in all do
				if (k.Position - was[i].Position).Magnitude > 0.1 then
					down += 1
					local far = ((k.Position - s.feet) * Vector3.new(1, 0, 1)).Magnitude
					assert(far > 2.8 and far < 13, "how near: " .. far)
					assert(math.abs(k.Position.Y + 70 - 0.36) < 0.02, "it stands on the floor")
					if s.w.dark.share() > 0.9 then
						assert(atThem(k, s.eye().Position) > 0.95, "and looks at them")
					end
				elseif i > 15 and i <= 53 then
					still += 1
				end
			end
			if down > most then
				most, heap = down, still
			end
		end)
		assert(most >= 20, most .. " came down")
		assert(heap >= 23, "those that carry the candle stay: " .. heap)
		assert(not s.said.Breath and s.said.BlowSoft)
		Stage.close(s)
	end)

	t.test("Skulls: the third time there are bare crowns, and then they are thrown round", function()
		local s, all = bones({ seen = 2 })
		local eye = s.eye().Position
		local backs, faces
		Stage.run(s, Skulls.begin(s.w, { key = "lever" }), 5.2, function(_, at)
			looks(s, at)
			local least, most = 1, -1
			for _, k in shelf(all) do
				local a = atThem(k, eye)
				least, most = math.min(least, a), math.max(most, a)
			end
			if not s.said.Blow then
				backs = most
			end
			faces = least
		end)
		assert(backs < -0.9, "their backs: " .. backs)
		assert(faces > 0.95, "their faces: " .. faces)
		assert(s.jolts == 1)
		Stage.close(s)
	end)

	t.test("Skulls: the fourth time nothing at the lever; and later, where there is no bone, one is behind them", function()
		local s, all = bones({ seen = 3 })
		s.hand = { name = "Lever_lever_ossuary", since = s.t, at = LEVER }
		assert(Skulls.spot(s.w) == nil, "at the lever nothing")
		Stage.close(s)

		local passage = { seen = 3, at = Vector3.new(10, -70, -773), look = Vector3.new(1, 0, 0), walk = 9 }
		s, all = bones(passage)
		assert(Skulls.spot(s.w) == nil, "the lever has not been pulled")
		Stage.close(s)
		s, all = bones(passage)
		s.w.find("Marks.lever_ossuary"):SetAttribute("Turned", 1)
		local where = Skulls.spot(s.w)
		assert(where and where.key == "passage", "now it is time")
		local was: { any } = {}
		for i, k in all do
			was[i] = k.CFrame
		end
		local reel = Skulls.begin(s.w, where)
		local eyes, seen = 0, false
		Stage.run(s, reel, 20, function(_, at)
			s.walk = if at < 1.4 then 9 else 0
			if at > 2 then
				s.look = Vector3.new(-1, -0.7, 0).Unit
				seen = true
			end
			local one = s.copies[1]
			if one and one.Parent and one.Position.Y > -100 and not seen then
				local to = one.Position - s.eye().Position
				assert(s.eye().LookVector:Dot(to.Unit) < 0.45, "it goes only behind them")
			end
			for i, k in s.copies do
				if k.Parent and k.Position.Y > -100 and s.w.dark.share() > 0.9 and i > 1 then
					eyes = math.max(eyes, k.Position.Y)
				end
			end
			for i, k in all do
				assert((k.Position - was[i].Position).Magnitude < 1e-3, "the bones themselves lie where they lie")
			end
		end)
		assert(s.said.BlowSoft and eyes > -69, "and then there are many of them")
		Stage.close(s)
	end)

	t.test("Skulls: its places, and nowhere else", function()
		local s = bones()
		assert(Skulls.spot(s.w) == nil, "nobody holds anything")
		s.hand = { name = "Lever_lever_offering", since = s.t, at = Vector3.new(50, -66, -800) }
		assert(Skulls.spot(s.w) == nil, "another lever")
		s.hand = { name = "Prompt", since = s.t, at = LEVER + Vector3.new(1, 0.5, 0) }
		assert(Skulls.spot(s.w).key == "lever", "known by where it hangs")
		Stage.close(s)

		-- the shelf in the hall of the gate, looked at for long: only from the second time on
		for seen = 0, 1 do
			local hall = { seen = seen, hollows = { { Vector3.new(-90, -70, -890), Vector3.new(-64.5, -60, -845) } }, at = Vector3.new(-70, -70, -868), look = Vector3.new(1, 0, 0) }
			s = bones(hall)
			local found
			for i = 0, 6 do
				found = found or Skulls.spot(s.w)
				assert(not (found and i < 3), "not at the first glance")
				Stage.run(s, nil, 0.2)
			end
			assert((found ~= nil) == (seen == 1), "seen " .. seen)
			if found then
				assert(found.key == "gate")
				local reel = Skulls.begin(s.w, found)
				assert(Stage.run(s, reel, 14) < 14)
				assert(s.said.Breath, "and it goes on as the first time")
			end
			Stage.close(s)
		end
	end)

	t.test("Skulls: no bones, no fright, and nothing is touched", function()
		local s = Stage.new({})
		for seen = 0, 3 do
			s.w.seen = seen
			assert(Skulls.begin(s.w, { key = "lever" }) == nil)
		end
		assert(#s.all == 0 and #s.copies == 0 and s.dims == 0 and #s.hush == 0)
		Stage.close(s)
	end)

	--======================================================================
	-- PutDown
	--======================================================================
	for seen = 0, 3 do
		local ways: { boolean } = if seen == 1 then { false, true } else { false }
		for _, back in ways do
			t.test(("PutDown: the rules hold, time %d%s"):format(seen + 1, if back then ", and they look round" else ""), function()
				Stage.rules(`PutDown {seen}{if back then " (they look round)" else ""}`, function(calm: boolean)
					local s = stair({ seen = seen, calm = calm, seed = seen })
					down(s, 0)
					return s, function()
						return PutDown.begin(s.w, nil)
					end
				end, function(s: any, at: number)
					if s.feet.Y > -69 then
						down(s, if back and at > 3 and at < 9 then 0 else 11, if back and at > 3.2 and at < 8.6 then 165 else 20)
					else
						-- through the room at the foot, and out of it
						local x = if s.feet.X > 126 and s.feet.X < 130 or s.feet.X < 126 then s.feet.X else 126
						s.feet = Vector3.new(math.max(100, x - 9 * EACH), -70, -787)
						s.look, s.walk = Vector3.new(-1, -0.1, 0).Unit, 9
					end
				end, 60)
			end)
		end
	end

	t.test("PutDown: it falls past where they look, and never touches them", function()
		local s = stair({})
		local beside, nearest, before = math.huge, math.huge, false
		local reel = PutDown.begin(s.w, nil)
		Stage.run(s, reel, 6, function(_, at)
			down(s, 11)
			local b = wrapped(s)
			if b then
				before = before or at < 1.7
				nearest = math.min(nearest, (b.Position - s.eye().Position).Magnitude)
				if math.abs(b.Position.Y - s.eye().Position.Y) < 1.5 then
					beside = math.min(beside, aside(s, b.Position))
				end
			end
		end)
		assert(not before, "it is there before the rope has snapped")
		assert(beside < 52, "at their own height it is in the picture: " .. beside)
		assert(nearest > 3.2, "they could touch it: " .. nearest)
		assert(s.said.Snap.t < s.said.Whoosh.t and s.said.Whoosh.t < s.said.BodyDown.t and s.said.BodyDown.t - s.said.Whoosh.t > 0.8, "the rope, the air of it, and long after it the ground")
		assert(s.kicks == 1, "they start back from the rail")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("PutDown: whoever does not look into the well hears the rope again, and then it falls all the same", function()
		local s = stair({})
		local reel = PutDown.begin(s.w, nil)
		Stage.run(s, reel, 7.5, function()
			down(s, 8, -40)
		end)
		local ropes = 0
		for _, one in s.all do
			ropes += if one.name == "Rope" then 1 else 0
		end
		assert(ropes == 2 and s.said.Creak, "it runs once more, nearer")
		assert(s.said.Snap.t - 100 > 5 and s.said.Whoosh, "and it falls")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("PutDown: the second time it comes down the stair behind them, and past them", function()
		local s = stair({ seen = 1 })
		local reel = PutDown.begin(s.w, nil)
		local seenEarly, least, ahead = false, math.huge, false
		Stage.run(s, reel, 9, function(_, at)
			down(s, 11)
			local b = wrapped(s)
			if b and at < 4 then
				seenEarly = seenEarly or aside(s, b.Position) < 70
			end
			if b then
				local flat = (b.Position - s.feet) * Vector3.new(1, 0, 1)
				least = math.min(least, flat.Magnitude)
				ahead = ahead or (aside(s, b.Position) < 45 and flat.Magnitude < 9)
			end
		end)
		assert(not seenEarly, "at first it is behind them")
		assert(ahead, "then it goes on before them")
		assert(least > 1.9, "it goes by beside them: " .. least)
		assert(s.said.KnockDull, "from step to step")
		assert(s.said.BodyDown and s.said.BodyDown.t - 100 > 6, "and far below it strikes the ground")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("PutDown: to whoever turns round it comes to rest, breathes, and is pulled back up the stair", function()
		local s = stair({ seen = 1 })
		local reel = PutDown.begin(s.w, nil)
		local rests: any, farthest = nil, 0
		Stage.run(s, reel, 11, function(_, at)
			down(s, if at < 3 then 11 else 0, if at < 3.2 then 20 else 165)
			local b = wrapped(s)
			if b and s.said.BreathIn and not rests then
				rests = b.Position
			end
			if b and s.said.BreathIn then
				farthest = math.max(farthest, b.Position.Y - s.feet.Y)
			end
		end)
		assert(rests, "it lies there and draws a breath")
		local far = (rests - s.feet).Magnitude
		assert(far > 4 and far < 8.5, "a step from their feet: " .. far)
		assert(aside(s, rests) < 50, "before their eyes")
		assert(s.said.Rope.t > s.said.BreathIn.t and farthest > 5.5, "then up it goes: " .. farthest)
		assert(wrapped(s) == nil, "and is gone")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("PutDown: the third time it hangs level with their eyes, each time they come round", function()
		local s = stair({ seen = 2 })
		local reel = PutDown.begin(s.w, nil)
		local hidden, passes, inside, off = true, 0, false, 0
		Stage.run(s, reel, 9.2, function(_, at)
			down(s, 11)
			local b = wrapped(s)
			if not b then
				return
			end
			local to = (b.Position - s.eye().Position)
			if at < 1 then
				-- (the thin pillar stands before it)
				local flat = to * Vector3.new(1, 0, 1)
				local from = (AXIS - s.eye().Position) * Vector3.new(1, 0, 1)
				hidden = hidden and (from - flat.Unit * from:Dot(flat.Unit)).Magnitude < 1.7 and flat.Magnitude > 12
			end
			local is = to.Magnitude < 6 and not s.said.Snap
			if is then
				off = math.max(off, math.abs(to.Y))
			end
			if is and not inside then
				passes += 1
			end
			inside = is
		end)
		assert(hidden, "nobody sees how it comes there")
		assert(passes >= 1 and off < 2.6, `it is there at the height of their eyes: {passes} times, {off} studs off`)
		assert(s.said.Snap and s.said.BreathIn and s.said.Snap.t > s.said.BreathIn.t, "the second time round it breathes, and the sling snaps")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("PutDown: the third time, whoever stops before it: it stops, breathes, and falls", function()
		local s = stair({ seen = 2 })
		local reel = PutDown.begin(s.w, nil)
		local low, high = math.huge, -math.huge
		Stage.run(s, reel, 9, function(_, at)
			down(s, if at < 2.7 then 11 else 0, if at < 2.7 then 20 else 50)
			local b = wrapped(s)
			if b and at > 3.4 and not s.said.Snap then
				low, high = math.min(low, b.Position.Y), math.max(high, b.Position.Y)
			end
		end)
		assert(high - low < 0.7, "it hangs where it hangs: " .. high - low)
		assert(s.said.BreathIn and s.said.Snap and s.said.Snap.t - s.said.BreathIn.t > 1, "a breath, then the snap")
		assert(s.said.Whoosh and s.said.BodyDown, "and down")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("PutDown: the fourth time it is pulled up past them, and comes down once more", function()
		local s = stair({ seen = 3 })
		local reel = PutDown.begin(s.w, nil)
		local start, top, fell = nil :: number?, -math.huge, false
		Stage.run(s, reel, 9, function()
			down(s, 11)
			local b = wrapped(s)
			if b then
				local y = b.Position.Y - s.eye().Position.Y
				start = start or y
				if s.said.Snap then
					fell = fell or y < -3
				else
					top = math.max(top, y)
				end
			end
		end)
		assert(start and start < -9, "it comes from below")
		assert(top > 9, "past them, and up out of the light")
		assert(fell, "and then it falls past")
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("PutDown: at the foot the empty coffin is full; they are past it, a knock, and it is empty", function()
		for _, seen in { 0, 3 } do
			local s = stair({ seen = seen })
			local reel = PutDown.begin(s.w, nil)
			local stood, box = false, if seen == 0 then s.empty else s.full
			local over = Stage.run(s, reel, 60, function(_, at)
				if s.feet.Y > -69 then
					down(s, 11)
				elseif at < 14 then
					s.feet, s.walk = Vector3.new(127, -70, -787), 0
					s.look = Vector3.new(-1, -0.1, 0).Unit
				else
					s.feet, s.walk = Vector3.new(math.max(103, 127 - (at - 14) * 9), -70, -787), 9
					local b = wrapped(s)
					stood = stood or (if seen == 0 then b ~= nil and (b.Position - box.Position).Magnitude < 1.5 else s.linen.Transparency == 1)
				end
			end)
			assert(stood, "visit " .. seen .. ": the coffin is not as it was")
			assert(s.said.KnockWood and (s.said.KnockWood.where - box.Position).Magnitude < 0.1, "wood knocks behind them")
			assert(over < 40 and s.linen.Transparency == 0, "and all is as ever")
			Stage.close(s)
		end
	end)

	t.test("PutDown: only on the way down, and only where the well is deep under them", function()
		local s = stair({})
		local function asks(y: number, falls: number, x: number?): any
			s.t += 5
			s.feet = Vector3.new(x or 150, y, -786)
			PutDown.spot(s.w)
			s.t += 0.2
			s.feet += Vector3.new(0, -falls, 0)
			return PutDown.spot(s.w)
		end
		assert(asks(-20, 0.9), "they go down")
		assert(not asks(-20, 0), "they stand")
		assert(not asks(-20, -0.9), "they climb")
		assert(not asks(-5, 0.9) and not asks(-60, 0.9), "too high, too low")
		assert(not asks(-20, 0.9, 100), "beside the stair")
		Stage.close(s)
		local none = Stage.new({})
		assert(PutDown.spot(none.w) == nil and PutDown.begin(none.w, nil) == nil, "no stair: nothing")
		assert(#none.copies == 0 and #none.all == 0, "and nothing touched")
		Stage.close(none)
	end)

	t.test("FortySecond: the rules hold, at every visit", function()
		local ways: { [string]: any } = {
			stands = function(s: any, at: number)
				lookAt(s, breast(s.one))
			end,
			runs = function(s: any, at: number)
				if at < 4.6 then
					lookAt(s, breast(s.one))
				else
					s.look, s.walk = Vector3.new(-0.3, 0, -1).Unit, if at < 5.6 then 11 else 0
				end
			end,
			turns = function(s: any, at: number)
				lookAt(s, if at < 7 then breast(s.one) else breast(s.two))
			end,
			goes = function(s: any, at: number)
				s.look, s.walk = Vector3.new(-0.12, 0, 1).Unit, if at > 3 then 16 else 0
				if at < 3 then
					lookAt(s, breast(s.one))
				end
			end,
		}
		for seen = 0, 3 do
			for how, does in ways do
				Stage.rules("FortySecond " .. seen .. " " .. how, function(calm: boolean)
					local s = physician({ seen = seen, calm = calm, seed = seen + 3, at = if how == "turns" then Vector3.new(-28.4, -70, -844) else nil })
					return s, function()
						return FortySecond.begin(s.w, { key = "linen", bed = nil })
					end
				end, does, 24)
			end
		end
		Stage.rules("FortySecond, the coffin", function(calm: boolean)
			local s = physician({ seen = 2, calm = calm, at = Vector3.new(-20.5, -70, -826), look = Vector3.new(0, 0, -1) })
			return s, function()
				return FortySecond.begin(s.w, nil)
			end
		end, function(s: any, at: number)
			s.walk = if at < 1.9 then 11 else 0
			lookAt(s, Vector3.new(if at < 9 then -21 else -40, if at < 4 then -66 else -69, -853))
		end, 24)
	end)

	t.test("FortySecond: it breathes; then it stands before them, leans over to them, and the light goes before it is there", function()
		for _, at in { Vector3.new(-36.4, -70, -840), Vector3.new(-31, -70, -849.5), Vector3.new(-28, -70, -841.5) } do
			local s = physician({ at = at })
			local reel = FortySecond.begin(s.w, nil)
			local thick, stood, far, most, near, dark = 0, nil :: number?, 0, 0, math.huge, nil :: number?
			local over = Stage.run(s, reel, 24, function(_, now)
				lookAt(s, breast(s.one))
				if now < 1.6 then
					assert(tall(s.one) < 0.02, "at first it only breathes")
					thick = math.max(thick, s.one.Size.Y)
				end
				if not stood and tall(s.one) > 0.995 then
					stood, far = now, ((s.one.Position - s.eye().Position) * Vector3.new(1, 0, 1)).Magnitude
				end
				if Reel and s.w.dark.share() > 0.1 then
					near = math.min(near, nearTo(s, s.one))
				elseif not dark then
					dark = now
				end
				if stood and not dark then
					-- how far it leans, and whither
					local lean = s.one.CFrame.RightVector * Vector3.new(-1, 0, -1)
					most = math.max(most, lean:Dot(level(s.eye().Position - s.one.Position)))
				end
			end)
			assert(thick > 1.16 * 1.1, "the linen lifts")
			assert(stood and stood > 2.4 and stood < 6, "it stands up: " .. tostring(stood))
			assert(far > 2.6 and far < 6.6, "as near as this: " .. far)
			assert(most > 0.5, "it falls toward them: " .. most)
			assert(dark and near > 1.1, "dark before it is there: " .. near)
			assert(over < 24 and asEver(s) and s.said.Breath, "it lies as ever, and breathes out")
			Stage.close(s)
		end
	end)

	t.test("FortySecond: wherever they go it leans after them", function()
		local s = physician({ at = Vector3.new(-36.4, -70, -840) })
		local reel = FortySecond.begin(s.w, nil)
		local best = 1
		local stood, dark = nil :: number?, false
		Stage.run(s, reel, 9, function(_, now)
			lookAt(s, breast(s.one))
			dark = dark or s.w.dark.share() < 0.1
			if tall(s.one) > 0.995 then
				stood = stood or now
			end
			if stood and now < stood + 1.5 then
				-- they step round it
				s.feet += Vector3.new(1.5, 0, 2.2) * EACH
			end
			if stood and now > stood + 1.9 and not dark and tall(s.one) < 0.985 then
				local lean = level(s.one.CFrame.RightVector * -1)
				best = math.min(best, lean:Dot(level(s.eye().Position - s.one.CFrame.Position)))
			end
		end)
		assert(stood and best > 0.8 and best < 1, "it leans to them: " .. best)
		Reel.stop(reel)
		Stage.close(s)
	end)

	t.test("FortySecond: whoever runs from it hears it strike the ground, and it lies at their heels until they look away", function()
		local s = physician({ at = Vector3.new(-31, -70, -849.5) })
		local reel = FortySecond.begin(s.w, nil)
		local lay, there, back = false, 99, nil :: number?
		local over = Stage.run(s, reel, 24, function(_, now)
			if now < 5 then
				lookAt(s, breast(s.one))
			elseif now < 5.8 then
				s.look, s.walk = Vector3.new(-1, 0, 0.35).Unit, 11
			else
				s.walk = 0
				if now > 6.2 and now < 9 then
					lookAt(s, breast(s.one))
					if now > 7 then
						lay = lay or (math.abs(tall(s.one)) < 0.2 and s.one.Position.Y < -69)
						there = math.min(there, nearTo(s, s.one))
					end
				elseif now > 9 then
					s.look = Vector3.new(-1, 0, 0.35).Unit
				end
				if now > 9 and not back and asEver(s) then
					back = now
				end
			end
		end)
		assert(s.said.BodyDown and s.said.BodyDown.t < 100 + 6.2, "it strikes the ground")
		assert(lay and there < 6.5, "and lies there: " .. there)
		assert(s.said.BreathIn, "its back lifts")
		assert(back and back < 10 and (s.said.KnockWood.where - s.lay.one.Position).Magnitude < 0.1, "when they look away it is gone, and wood says where")
		assert(over < 24, "and it is over")
		Stage.close(s)
	end)

	t.test("FortySecond: the second time the other one has got up behind them", function()
		local s = physician({ seen = 1, at = Vector3.new(-28.4, -70, -844) })
		local reel = FortySecond.begin(s.w, nil)
		local most, dark, near = 0, false, math.huge
		Stage.run(s, reel, 20, function(_, now)
			lookAt(s, if now < 8 then breast(s.one) else breast(s.two))
			most = math.max(most, tall(s.one))
			if now > 6 and now < 8 then
				assert(tall(s.two) > 0.9 and nearTo(s, s.two) < 6, "it stands over them")
				assert(not s.said.BlowSoft and s.w.dark.share() > 0.99, "and they do not know it")
			end
			dark = dark or s.w.dark.share() < 0.05
			if s.w.dark.share() > 0.1 then
				near = math.min(near, nearTo(s, s.two))
			end
		end)
		assert(most < 0.2, "the one they look at only lifts its head")
		assert((s.said.Breath) and s.said.BlowSoft and s.said.Whoosh and dark and near > 1.1, "they turn round, and it falls: " .. near)
		assert(asEver(s), "and both lie as ever")
		Stage.close(s)
	end)

	t.test("FortySecond: the third time its stand is bare; it stands in the coffin, and falls out before their feet", function()
		local s = physician({ seen = 2, at = Vector3.new(-20.5, -70, -823), look = Vector3.new(0, 0, -1), walk = 11 })
		local spot = FortySecond.spot(s.w)
		assert(spot and spot.key == "coffin", "on their way in")
		local reel = FortySecond.begin(s.w, spot)
		local stood, fell, short = true, nil :: number?, false
		local over = Stage.run(s, reel, 30, function(_, now)
			s.walk = if s.feet.Z > -846.5 then 11 else 0
			lookAt(s, Vector3.new(if now < 10 then -21 else -40, if fell then -69 else -66, if now < 10 then -853 else -840))
			if now < 2.5 then
				stood = stood and (s.two.Position - s.empty.Position).Magnitude < 1 and tall(s.two) > 0.93
			end
			if not fell and s.two.Position.Y < -68.5 and tall(s.two) < 0.3 then
				fell = now
				short = math.abs((s.two.CFrame * CFrame.new(-3, 0, 0)).Position.Z + 848) < 1.5
			end
		end)
		assert(stood, "it stands where nobody lay")
		assert(s.said.Creak and fell and s.said.BodyDown and short, "it falls out, full length")
		assert(over < 24 and asEver(s), "and lies on its stand again")
		Stage.close(s)
	end)

	t.test("FortySecond: the fourth time it is up before they have blinked, rocks, and falls back; and the light stays", function()
		local s = physician({ seen = 3 })
		local reel = FortySecond.begin(s.w, nil)
		local last, stood, back, light = 0, nil :: number?, nil :: number?, 1
		Stage.run(s, reel, 14, function(_, now)
			lookAt(s, breast(s.one))
			local is = tall(s.one)
			if is < 0.02 and not stood then
				last = now
			elseif is > 0.99 then
				stood = stood or now
			elseif stood and is < 0.02 then
				back = back or now
			end
			light = math.min(light, s.w.dark.share())
		end)
		assert(last > 2, "it holds its breath")
		assert(stood and stood - last < 0.4, "and stands")
		assert(back and back - (stood :: number) > 1 and back - (stood :: number) < 3, "and lies again")
		assert(light > 0.99 and asEver(s), "all of it in the light")
		Stage.close(s)
	end)

	t.test("FortySecond: only for whoever stands before one of them and looks; and without them nothing", function()
		local s = physician({})
		local function asks(seconds: number): any
			local is = nil
			for _ = 1, math.floor(seconds / 0.2) do
				s.t += 0.2
				is = FortySecond.spot(s.w)
			end
			return is
		end
		lookAt(s, s.one.Position)
		assert(not asks(0.4), "not at once")
		local is = asks(1)
		assert(is and is.key == "linen" and is.bed.linen == s.one, "they look at it")
		s.walk = 9
		assert(not asks(1), "they hurry past")
		s.walk = 0
		s.look = Vector3.new(-1, 0, 0)
		assert(not asks(1), "they look away")
		s.feet = Vector3.new(-40, -70, -832)
		lookAt(s, s.one.Position)
		assert(not asks(1), "they are far")
		Stage.close(s)
		local none = Stage.new({})
		none.t += 50
		assert(FortySecond.spot(none.w) == nil and FortySecond.begin(none.w, nil) == nil, "nobody lies there: nothing")
		assert(#none.all == 0, "and nothing touched")
		Stage.close(none)
	end)

	--======================================================================
	-- The lid of the tomb
	--======================================================================
	for seen = 0, 3 do
		t.test("StoneLid: the rules, whoever stands before it and turns away at last, time " .. seen + 1, function()
			Stage.rules("StoneLid " .. seen, function(calm)
				local s = tomb({ seen = seen, calm = calm })
				return s, function()
					return StoneLid.begin(s.w, nil)
				end
			end, function(s, now)
				s.look = if now > 14 then Vector3.new(0.3, 0, 1).Unit else s.look
			end, 24)
		end)
		t.test("StoneLid: the rules, whoever goes away from it, time " .. seen + 1, function()
			Stage.rules("StoneLid left " .. seen, function(calm)
				local s = tomb({ seen = seen, calm = calm })
				return s, function()
					return StoneLid.begin(s.w, nil)
				end
			end, function(s, now)
				if now > 3.4 + seen * 1.1 then
					s.look, s.walk = Vector3.new(0.1, 0, 1).Unit, 11
				end
			end, 24)
		end)
	end

	t.test("StoneLid: the first time a hand taps on the edge, four times, and instead of the fifth it shoots at them", function()
		local s = tomb({})
		local reel = StoneLid.begin(s.w, nil)
		local up, lies, far = -9, false, 0
		local over = Stage.run(s, reel, 30, function(_, now)
			local h = handOf(s, "Right") or handOf(s, "Left")
			if now < 1.9 then
				assert(lidIs(s) < 0.01, "it only knocks")
			elseif now > 4 and now < 8.4 then
				assert(math.abs(lidIs(s) - 1.02) < 0.05, "the lid has gone back to the wall")
			end
			if h and now > 5 and now < 8.3 then
				up = math.max(up, h.Y)
				lies = lies or (h.X > 1.6 and h.Y < 0.2)
			elseif h and now < 9 then
				far = math.max(far, h.X)
			end
			if now > 5 and now < 12 then
				assert(s.light.Brightness < 0.05, "the candle is out as long as they look")
			elseif now > 12 then
				s.look = Vector3.new(0, 0, 1)
			end
		end)
		Stage.run(s, nil, 1.2)
		local taps = 0
		for _, one in s.all do
			taps += if one.name == "Tick" then 1 else 0
		end
		assert(up > 1 and lies, "it comes up, and lies down over the edge: " .. up)
		assert(taps == 4 and s.said.Blow and s.said.Blow.t > s.said.Tick.t and s.kicks + s.jolts > 0, "four taps, and it shoots out")
		assert(far > 2.1, "at them: " .. far)
		assert(s.said.StoneShut and over > 12 and over < 13 and lidIs(s) < 0.01, "and it is shut")
		assert(s.light.Brightness > 1, "the candle burns again when they have looked away")
		Stage.close(s)
	end)

	t.test("StoneLid: it does not shoot at whoever looks away, or stands far off, or has asked for less motion", function()
		local s = tomb({})
		local reel = StoneLid.begin(s.w, nil)
		Stage.run(s, reel, 14, function(_, now)
			if now > 7.5 then
				lookAt(s, if now < 11 then s.eye().Position + Vector3.new(0, 0, 5) else TOP * Vector3.new(1.5, 0.3, 0))
			end
		end)
		assert(s.said.Blow and s.said.Blow.t > 111, "it waits until they look")
		Stage.close(s)
		for _, calm in { true, false } do
			local two = tomb({ calm = calm })
			reel = StoneLid.begin(two.w, nil)
			Stage.run(two, reel, 14, function(_, now)
				if now > 5 and not calm then
					two.feet = Vector3.new(-36.4, -70, -765.6)
				end
			end)
			assert(not two.said.Blow and two.said.StoneShut, "it goes in again")
			Stage.close(two)
		end
	end)

	t.test("StoneLid: the second time he lifts it with both hands, and his arms give way", function()
		local s = tomb({ seen = 1 })
		local reel = StoneLid.begin(s.w, nil)
		local first, most, both, fell = 0, 0, false, nil :: number?
		Stage.run(s, reel, 20, function(_, now)
			local _, lift = lidIs(s)
			if now < 2 then
				first = math.max(first, lift)
			else
				most = math.max(most, lift)
			end
			local a, b = handOf(s, "Right"), handOf(s, "Left")
			both = both or (now > 5 and lift > 10 and a ~= nil and b ~= nil and a.Y > 0.4 and (b :: Vector3).Y > 0.4 and a.X > 1 and (b :: Vector3).X > 1)
			fell = if not fell and most > 12 and lift < 0.1 then now else fell
		end)
		assert(first > 1.5 and first < 3, "by a finger: " .. first)
		assert(most > 15 and both, "and by a head, eight fingers over its edge: " .. most)
		assert(fell and fell > 6.4 and s.said.StoneShut.share > 0.8, "it falls")
		Stage.close(s)
	end)

	t.test("StoneLid: the third time he takes the candle down to him; at the blow it is dark, and no candle stands there", function()
		for _, near in { 2.5, 1.1 } do
			local s = tomb({ seen = 2, at = TOP * Vector3.new(1.53 + near, -2.06, 0) })
			local reel = StoneLid.begin(s.w, nil)
			local high, down, dark = 0, nil :: number?, nil :: number?
			local over = Stage.run(s, reel, 30, function(_, now)
				local wax = ofTomb(s.wax.Position)
				high = math.max(high, wax.Y)
				if not down and wax.Y < -0.2 then
					down = now
					local h = handOf(s, "Right")
					assert(h and (h - wax).Magnitude < 0.8, "it is in his hand")
				end
				if not dark and s.w.dark.share() < 0.05 then
					dark = now
					assert(s.light.Brightness < 0.05 and lidIs(s) < 0.05, ("both lights, and the lid is shut: %.2f, %.2f"):format(s.light.Brightness, (lidIs(s))))
				end
				if dark and now > dark + 1.5 and now < 15 then
					assert(s.w.dark.share() > 0.9 and wax.Y < -1, "theirs comes back: no candle")
				elseif now > 15 then
					s.look = Vector3.new(0, 0, 1)
				end
			end)
			Stage.run(s, nil, 1.2)
			assert(high > 1.3 and down and dark and down < dark, "over the edge, and down: " .. high)
			assert(if near < 1.5 then down < 7 else down > 8, "he snatches it from whoever comes near: " .. down)
			assert(over > 15 and over < 16 and ofTomb(s.wax.Position).Y > 0.8 and s.light.Brightness > 1, "and when they have looked away it stands there again")
			Stage.close(s)
		end
	end)

	t.test("StoneLid: the fourth time he is out: what moves, moves in the dark; and it stands open until they turn round", function()
		local s = tomb({ seen = 3 })
		local reel = StoneLid.begin(s.w, nil)
		local was, top, near, open, shutAt = s.lid.Position, -9, math.huge, 0, nil :: number?
		Stage.run(s, reel, 24, function(_, now)
			if now < 7 then
				assert(s.w.dark.share() < 0.1 or (s.lid.Position - was).Magnitude < 0.02, "the lid does not move in the light: " .. now)
			else
				s.look = Vector3.new(0, 0, 1)
			end
			was = s.lid.Position
			local b = s.bodies[1]
			if now > 2.4 and now < 4 and b.used then
				local head = s.Shades.head(b)
				top, near = math.max(top, ofTomb(head).Y), math.min(near, (head - s.eye().Position).Magnitude)
			end
			if now > 5.2 and now < 7 then
				assert(s.w.dark.share() > 0.3 and s.light.Brightness < 0.05, ("their light is back, the candle is out: %.2f, %.2f, %.2f"):format(now, s.w.dark.share(), s.light.Brightness))
				open = math.max(open, (lidIs(s)))
			end
			shutAt = if not shutAt and now > 7 and s.said.StoneShut then now else shutAt
		end)
		assert(top > 0.7 and near > 1.9 and near < 3.4, ("he comes up between his hands, and over the edge: %.2f, %.2f"):format(top, near))
		assert(open > 0.9, "it stands open")
		local where = {}
		for _, one in s.all do
			if one.name == "BareStep" and one.t > 104 then
				table.insert(where, one.where)
			end
		end
		assert(#where >= 4 and typeof(where[1]) == "Vector3" and where[#where] == "behind", "somebody walks round them")
		assert(shutAt and shutAt < 7.6 and s.said.StoneShut, "at their back it falls shut")
		Stage.close(s)
	end)

	t.test("StoneLid: only for whoever stands before it and looks; sooner for one who comes back, or has taken what lay there", function()
		local s = tomb({})
		s.w.visit = 71
		local front, off = s.feet, Vector3.new(-36, -70, -760)
		local function asks(seconds: number): any
			local is = nil
			for _ = 1, math.floor(seconds / 0.2 + 0.5) do
				s.t += 0.2
				is = is or StoneLid.spot(s.w)
			end
			return is
		end
		assert(not asks(2.6), "not at once")
		local is = asks(1)
		assert(is and is.key == "Marks.picture_a", "they stay")
		s.look = Vector3.new(0, 0, 1)
		assert(not asks(5), "they look away")
		s.feet = TOP * Vector3.new(0, -2.06, 6)
		lookAt(s, TOP * Vector3.new(0.4, 0.4, 0))
		assert(not asks(5), "they stand beside it")
		s.feet = off
		assert(not asks(5), "they are far")
		s.feet = front
		lookAt(s, TOP * Vector3.new(0.4, 0.4, 0))
		assert(not asks(0.4) and asks(1), "they come back")
		-- a photograph lies on it
		s.w.visit = 72
		local model = Instance.new("Model")
		model.Name = "TLK_AlbumPicture1"
		local card = Instance.new("Part")
		card.CFrame = TOP * CFrame.new(0.3, 0.6, 0)
		card.Parent = model
		model.PrimaryPart = card
		model.Parent = workspace
		assert(not asks(6), "nothing stirs before it is taken")
		model:Destroy()
		assert(asks(1), "and then")
		Stage.close(s)
		-- nobody lies there
		local none = Stage.new({})
		assert(StoneLid.spot(none.w) == nil and StoneLid.begin(none.w, nil) == nil and #none.all == 0 and #none.bodies == 0, "no tomb: nothing")
		Stage.close(none)
	end)

	--======================================================================
	-- The rope that is pulled back
	--======================================================================
	for seen = 0, 3 do
		t.test("RopePulls: the rules, whoever has pulled it and looks, time " .. seen + 1, function()
			Stage.rules("RopePulls " .. seen, function(calm)
				local s = rung(bellRope({ seen = seen, calm = calm }), 0.5)
				return s, function()
					return ropeBegins(s)
				end
			end, function(s, now)
				-- (the second time into the hole, the fourth time only at the rope)
				lookAt(s, if seen == 1 and now > 5.6 then HOLE else GRIP)
			end)
		end)
		t.test("RopePulls: the rules, whoever goes up to him, time " .. seen + 1, function()
			Stage.rules("RopePulls near " .. seen, function(calm)
				local s = rung(bellRope({ seen = seen, calm = calm }), 0.5)
				return s, function()
					return ropeBegins(s)
				end
			end, function(s, now)
				lookAt(s, if now > 5.6 then HOLE else GRIP)
				local far = ((GRIP - s.feet) * Vector3.new(1, 0, 1)).Magnitude
				s.walk = if now > 1.8 and far > 1.2 then 5 else 0
			end)
		end)
	end
	for _, how in { "comes", "goes" } do
		t.test("RopePulls: the rules, somebody holds it before them, who " .. how, function()
			Stage.rules("RopePulls " .. how, function(calm)
				local s = bellRope({ seen = 1, calm = calm, at = Vector3.new(0, -70, 11) })
				if calm then
					rung(s, 0.5)
					s.feet = Vector3.new(-0.3, -70, -1)
				end
				return s, function()
					return ropeBegins(s)
				end
			end, function(s, now)
				lookAt(s, GRIP)
				if how == "goes" and now > 0.6 then
					s.look = Vector3.new(0, 0, 1)
				end
				local far = ((GRIP - s.feet) * Vector3.new(1, 0, 1)).Magnitude
				s.walk = if s.w.calm or now < 0.6 or far < 6 then 0 else 8
			end)
		end)
	end

	t.test("RopePulls: the first time he comes out of the wall along it, and is gone in the dark", function()
		local s = rung(bellRope({}), 0.5)
		local reel = ropeBegins(s)
		assert(s.cord.Transparency == 1 and s.wool.Transparency == 1 and #s.copies == 6, ("another hangs in its place: %s, %s, %d"):format(tostring(s.cord.Transparency), tostring(s.wool.Transparency), #s.copies))
		local high, had, out, near, lit = -99, false, 9, 9, 0
		local over = Stage.run(s, reel, 20, function(_, now)
			local low, grip = ropeIs(s)
			local b = s.bodies[1]
			if now < 1.15 then
				high = math.max(high, low.Y)
			elseif now > 1.7 and now < 2.2 then
				assert(low.Y < -67 or (grip - GRIP).Magnitude > 0.4, "it has come down, and swings")
			elseif now > 2.5 and now < 2.75 then
				local h = b.hands[if b.hands.Right then "Right" else "Left"]
				had = had or (h and (h.at - grip).Magnitude < 0.6)
			elseif now > 3.4 and now < 4.4 then
				out, near = math.min(out, s.Shades.head(b).X), math.min(near, (s.Shades.head(b) - s.eye().Position).Magnitude)
			elseif now > 5.3 then
				lit = math.max(lit, s.w.dark.share())
				assert(not b.used, "he is not there any more")
			end
		end)
		assert(high > -64.5, "hauled up out of their reach: " .. high)
		assert(had, "his hand has the grip")
		assert(out < 3.6 and near > 2.2, ("he comes out, and not too near: %.2f, %.2f"):format(out, near))
		assert(s.said.Cry and s.kicks + s.jolts > 0 and lit > 0.9 and over < 9, "a cry, the dark, the light")
		assert(s.cord.Transparency == 0 and s.wool.Transparency == 0, "the true one is back")
		Stage.close(s)
	end)

	t.test("RopePulls: when it is over it hangs as the true one hangs, whatever that one did while it began", function()
		local s = rung(bellRope({ seen = 3 }), 0.5)
		-- (it is on its way still, as FixtureController moves it)
		local hinge, down, sway = CFrame.new(2.7, -61.6, -4), FixtureMotion.rope(0.5)
		s.pull:SetAttribute("Hinge", hinge)
		local moved = hinge * CFrame.new(0, -down, 0) * CFrame.Angles(math.rad(sway * 0.4), 0, math.rad(sway)) * hinge:Inverse()
		s.cord.CFrame, s.wool.CFrame = moved * s.cord.CFrame, moved * s.wool.CFrame
		local begins = s.wool.Position
		local reel = ropeBegins(s)
		local low, grip = ropeIs(s)
		assert((grip - begins).Magnitude < 0.03, ("it begins where that one is: %s, %s"):format(tostring(grip), tostring(begins)))
		Stage.run(s, reel, 20, function()
			low, grip = ropeIs(s)
		end)
		assert((grip - GRIP).Magnitude < 0.03 and (low - Vector3.new(2.7, -67.9, -4)).Magnitude < 0.03, "and ends where it hangs")
		Stage.close(s)
	end)

	t.test("RopePulls: as they come somebody holds it, whom they see only after a dark; and he runs past them", function()
		local s = bellRope({ seen = 1, at = Vector3.new(0, -70, 11) })
		local reel = ropeBegins(s)
		local aslant, stood, held, gone = 0, 0, 0, false
		local over = Stage.run(s, reel, 20, function(_, now)
			lookAt(s, GRIP)
			s.walk = if now > 1 and s.feet.Z > 3 then 8 else 0
			local _, grip = ropeIs(s)
			local b = s.bodies[1]
			if not s.said.BreathIn then
				aslant = if now > 1.3 then math.max(aslant, (grip - GRIP).Magnitude) else 0
				assert(not (b.used and s.w.dark.share() > 0.1 and s.Shades.head(b).X < 3.9), "nobody is there")
			elseif s.t - s.said.BreathIn.t > 0.4 and not s.said.Whoosh then
				local h = b.hands.Right or b.hands.Left
				stood = math.max(stood, s.w.dark.share())
				held = math.max(held, (h.at - grip).Magnitude)
				assert(s.Shades.head(b).X < 3.4 and b.stare == 1, "he stands before the wall, his face to them")
			elseif s.said.Breath then
				gone = not b.used and s.w.dark.share() > 0.9
			end
		end)
		local where = {}
		for _, one in s.all do
			if one.name == "BareStep" then
				table.insert(where, one.where)
			end
		end
		assert(aslant > 1.2, "it stands aslant: " .. aslant)
		assert(stood > 0.9 and held < 0.6, ("in the light, and the rope is in his hand: %.2f, %.2f"):format(stood, held))
		assert(#where == 5 and typeof(where[1]) == "Vector3" and where[5] == "behind" and gone and over < 12, "past them")
		Stage.close(s)
		-- nobody comes
		s = bellRope({ seen = 1, at = Vector3.new(0, -70, 11) })
		reel = ropeBegins(s)
		over = Stage.run(s, reel, 60, function(_, now)
			s.look = if now > 1 then Vector3.new(0, 0, 1) else s.look
			assert(s.w.dark.share() > 0.99, "for nobody nothing happens")
		end)
		assert(over < 45, "it lets go")
		Stage.close(s)
	end)

	t.test("RopePulls: the third time a dead man draws it as they did, and then he knows of them", function()
		local s = rung(bellRope({ seen = 2 }), 0.5)
		local reel = ropeBegins(s)
		local top, low, again, both, turned = -99, 99, -99, 9, 0
		Stage.run(s, reel, 20, function(_, now)
			local _, grip = ropeIs(s)
			local b = s.bodies[1]
			assert(not b.used or s.w.dark.share() < 0.1 or s.Shades.head(b).X > 4.4 or (now > 1.6 and now < 4.4), "he comes and goes in the dark: " .. now)
			if now > 1.75 and now < 4.1 then
				both = math.min(both, if b.hands.Right and b.hands.Left then 2 else 0)
				assert((b.hands.Right.at - grip).Magnitude < 0.8 and (b.hands.Left.at - grip).Magnitude < 0.8, "both hands on it")
				if now < 2.8 then
					top, low = math.max(top, grip.Y), math.min(low, grip.Y)
				else
					again = math.max(again, grip.Y)
				end
				if now < 3.4 then
					assert(b.stare == 0, "he does not see them")
				elseif now > 3.8 then
					turned = b.stare
				end
			end
		end)
		assert(top - low > 1.4 and again - low > 1.4 and both == 2, ("down, and up: %.2f, %.2f, %.2f"):format(top, low, again))
		assert(turned == 1 and s.said.Neck and s.said.Breath, "his face")
		Stage.close(s)
	end)

	t.test("RopePulls: the other times a hand tugs at it; and he is in the hole for whoever looks into it, and only then", function()
		for _, looks in { true, false } do
			local s = rung(bellRope({ seen = 3 }), 0.5)
			local reel = ropeBegins(s)
			local out, tugged, first = 9, 0, nil :: number?
			local over = Stage.run(s, reel, 20, function(_, now)
				lookAt(s, if looks and now > 6.5 then HOLE else GRIP)
				local _, grip = ropeIs(s)
				local b = s.bodies[1]
				if now > 4.7 and now < 5.1 then
					tugged = math.max(tugged, grip.X - GRIP.X)
				end
				if now > 5.8 and b.used and s.Shades.head(b).X < 3.8 then
					first = first or now
					out = math.min(out, s.Shades.head(b).X)
				end
			end)
			assert(tugged > 0.4, "to the wall: " .. tugged)
			if looks then
				assert(first and first > 7.2 and first < 7.6 and out < 3.4 and s.said.Cry, "he is in it: " .. tostring(first))
			else
				assert(not first and not s.said.Cry and over > 11 and over < 12.5, "nobody is in it, and it falls shut")
			end
			Stage.close(s)
		end
	end)

	t.test("RopePulls: with less motion it is only drawn up and let down, and the hand comes slowly", function()
		for seen = 0, 3 do
			local s = rung(bellRope({ seen = seen, calm = true }), 0.5)
			Stage.run(s, ropeBegins(s), 20, function()
				assert(s.w.dark.share() > 0.99, "the light stays")
			end)
			assert(s.kicks + s.jolts + s.dims == 0 and not s.said.Cry and not s.said.Whoosh and s.said.EarthBreaks, "nothing is thrown")
			Stage.close(s)
		end
	end)

	t.test("RopePulls: whoever takes hold of it, or pulls it again, has the true rope", function()
		for seen = 0, 3 do
			for i, moment in { 0.6, 2, 2.7, 3.5, 5 } do
				local s = rung(bellRope({ seen = seen }), 0.5)
				local over = Stage.run(s, ropeBegins(s), 20, function(_, now)
					if now >= moment and i % 2 == 0 then
						s.hand = { name = "Rope_bell1" }
					elseif now >= moment and now < moment + EACH then
						s.pull:SetAttribute("At", workspace:GetServerTimeNow())
					end
				end)
				assert(over < moment + 0.15 and s.cord.Transparency == 0 and s.wool.Transparency == 0, ("at once: %d, %.2f, %.2f"):format(seen, moment, over))
				for _, b in s.bodies do
					assert(not b.used, "and he is away")
				end
				Stage.close(s)
			end
		end
	end)

	t.test("RopePulls: after their own pull, and only then; and once as they come from afar", function()
		local s = bellRope({})
		assert(RopePulls.spot(s.w) == nil, "nobody has pulled it")
		rung(s, 0.5)
		local is = RopePulls.spot(s.w)
		assert(is and is.key == "bell1" and not is.comes, "they have")
		s.hand = { name = "Rope_bell1" }
		assert(not RopePulls.spot(s.w), "they hold it still")
		s.hand = nil
		s.look = Vector3.new(0, 0, 1)
		assert(not RopePulls.spot(s.w), "they look away")
		lookAt(s, GRIP)
		assert(not RopePulls.spot(rung(s, 0.1).w), "it is not on its way up")
		assert(not RopePulls.spot(rung(s, 1.6).w), "it hangs there again")
		rung(s, 0.5)
		s.opened = nil
		assert(not RopePulls.spot(s.w), "somebody else has pulled it")
		s.feet = Vector3.new(0, -70, 11)
		lookAt(s, GRIP)
		assert(not RopePulls.spot(s.w), "they come: not the first time")
		s.w.seen = 1
		is = RopePulls.spot(s.w)
		assert(is and is.comes, "but the second time")
		s.w.calm = true
		assert(not RopePulls.spot(s.w), "and not with less motion")
		s.w.calm = false
		for _, z in { 5, 20 } do
			s.feet = Vector3.new(0, -70, z)
			lookAt(s, GRIP)
			assert(not RopePulls.spot(s.w), "too near, or too far")
		end
		Stage.close(s)
		local none = Stage.new({ seen = 1 })
		assert(RopePulls.spot(none.w) == nil and RopePulls.begin(none.w, nil) == nil and #none.all == 0 and #none.bodies == 0 and #none.copies == 0, "no rope: nothing")
		Stage.close(none)
	end)
end
