--!strict
--[[
	Lamp.spec (TestService.Tests): where the Overseer stands, where his lamp hangs and what it lights (Shared/World/Lamp).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Lamp = require(ReplicatedStorage.Shared.World.Lamp)
local Track = require(ReplicatedStorage.Shared.World.Track)

local P = Config.get("Pit")
local road, shape = Track.spiral(P), Track.shape(P)

local function near(a: number, b: number, within: number?)
	assert(math.abs(a - b) <= (within or 0.001), ("%.3f, not %.3f"):format(a, b))
end
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function round(yaw: number, spin: number, cartY: number): Lamp.State
	local home = Lamp.home(P)
	local high = math.clamp(cartY + P.Lamp.Over, P.Lamp.Low, P.Lamp.High)
	return { mode = "Round", t = 100, yaw = yaw, spin = spin, from = home, lamp = Vector3.new(home.X, high, home.Z) + Lamp.way(yaw) * P.Lamp.Before }
end

return function(t: any)
	t.test("he turns once in eight seconds, and the lamp goes round with him", function()
		local spin = -math.pi * 2 / 8
		local s = round(0, spin, 0)
		local a = Lamp.pose(P, road, s, 104, 0)
		local b = Lamp.pose(P, road, s, 112, 0)
		near(Lamp.wrap(a.yaw - b.yaw), 0, 0.001)
		near(math.abs(b.yaw - a.yaw), math.pi * 2, 0.001)
		near(flat(a.lamp - a.feet).Magnitude, P.Lamp.Before, 0.01)
		assert(a.fan and not a.near, "the fan burns")
	end)

	t.test("the lamp sinks with the cart, and never under the floor", function()
		for _, y in { 2, -10, -25, -40 } do
			local p = Lamp.pose(P, road, round(1, 0.7, y), 130, y)
			near(p.lamp.Y, math.clamp(y + P.Lamp.Over, P.Lamp.Low, P.Lamp.High), 0.01)
			assert(p.lamp.Y > P.Floor + 8, "it drags on the floor")
		end
	end)

	t.test("whoever stands on the road before it is in its light, and nobody beside it", function()
		for d = 190, 716, 6 do
			local s = road:sAt(d)
			local at = road:at(s).Position + Vector3.new(0, 3, 0)
			local y = road:at(s).Position.Y
			local a = Lamp.azimuth(P, at)
			local function lit(off: number): boolean
				local st = round(a + math.rad(off), 0, y)
				return Lamp.lights(P, Lamp.pose(P, road, st, 103, y), at)
			end
			assert(lit(0), ("not lit at %d degrees"):format(d))
			assert(not lit(26) and not lit(-26), ("lit from the side at %d degrees"):format(d))
		end
	end)

	t.test("one pass is long enough to make somebody stone, at every speed; after the blast it only just is", function()
		for i, seconds in P.Lamp.Rounds do
			local s = road:sAt(200 + 150 * i)
			local at = road:at(s).Position + Vector3.new(0, 3, 0)
			local st = round(Lamp.azimuth(P, at) + 1.2, -math.pi * 2 / seconds, at.Y - 3)
			local lit = 0
			for k = 0, 400 do
				if Lamp.lights(P, Lamp.pose(P, road, st, 100 + k * 0.01, at.Y - 3), at) then
					lit += 0.01
				end
			end
			assert(lit > P.Stone.After + 0.03 and lit < P.Stone.After + 0.45, ("at the %d. speed it lights somebody for %.2f s"):format(i, lit))
		end
	end)

	t.test("the camp behind the gate, and the way before the gate out, are farther than it reaches", function()
		for _, p in { Vector3.new(-153, 5, -990), Vector3.new(150, 5, -1212), Vector3.new(133, 5, -1197) } do
			local a = Lamp.azimuth(P, p)
			assert(not Lamp.lights(P, Lamp.pose(P, road, round(a, 0, 0), 103, 0), p), "it reaches there")
		end
	end)

	t.test("he can come to everybody on the road, and stands on the floor to do it", function()
		assert(not Lamp.reaches(P, road, shape, road:sAt(150)), "the top yard is out of his reach")
		for d = P.Showing.Safe, 718, 4 do
			local s = road:sAt(d)
			local place = road:at(s).Position
			assert(Lamp.reaches(P, road, shape, s), ("he cannot reach %d degrees"):format(d))
			local stand = Lamp.stand(P, shape, place)
			local w = shape.polar(stand.X, stand.Z)
			local _, deg = shape.polar(place.X, place.Z)
			if flat(stand - P.Centre).Magnitude > 1 then
				assert(w >= shape.floor(deg) + 5, ("at %d he stands in the rock (w %.1f, floor %.1f)"):format(d, w, shape.floor(deg)))
			end
			-- the mast must reach: from his hands to over the lamp
			local tip = Lamp.ledge(P, road, s) + Vector3.new(0, P.Overseer.Chain, 0)
			local far = (tip - (stand + Vector3.new(0, P.Overseer.Breast, 0))).Magnitude
			assert(far < P.Overseer.Mast - 1, ("at %d the mast is %.1f too short"):format(d, far - P.Overseer.Mast))
		end
	end)

	t.test("he comes: not at once, not too late; the lamp ends over the place and lights it all round", function()
		for d = 200, 700, 25 do
			local s = road:sAt(d)
			local place = road:at(s).Position
			local home = Lamp.home(P)
			local st: Lamp.State = { mode = "Fetch", t = 50, yaw = 2, from = home, lamp = home + Vector3.new(0, 30, 14), s = s, stand = Lamp.stand(P, shape, place) }
			local whole = Lamp.comes(P, st)
			assert(whole >= P.Lamp.Quickest and whole < 7.6, ("%.1f s at %d degrees"):format(whole, d))
			local p = Lamp.pose(P, road, st, 50 + whole, place.Y)
			near((p.lamp - Lamp.ledge(P, road, s)).Magnitude, 0, 0.05)
			assert(p.near and Lamp.lights(P, p, place + Vector3.new(0, 3, 0)), "it does not light them")
			near(flat(p.feet - (st.stand :: Vector3)).Magnitude, 0, 0.3)
			-- and never in jumps
			local last = Lamp.pose(P, road, st, 50, place.Y)
			for k = 1, 140 do
				local now = Lamp.pose(P, road, st, 50 + whole * k / 140, place.Y)
				assert((now.lamp - last.lamp).Magnitude < 3.2, ("the lamp jumps %.1f"):format((now.lamp - last.lamp).Magnitude))
				last = now
			end
		end
	end)

	t.test("one state follows another without a jump", function()
		local st = round(0.4, -0.9, -6)
		local s = road:sAt(300)
		local now = 104.3
		local function follow(mode: string, more: { [string]: any })
			local p = Lamp.pose(P, road, st, now, -6)
			local new: any = { mode = mode, t = now, yaw = p.yaw, from = p.feet, lamp = p.lamp }
			for k, v in more do
				new[k] = v
			end
			local q = Lamp.pose(P, road, new, now, -6)
			near((q.lamp - p.lamp).Magnitude, 0, 0.6)
			near((q.feet - p.feet).Magnitude, 0, 0.05)
			near(Lamp.wrap(q.yaw - p.yaw), 0, 0.01)
			st = new
		end
		follow("Halt", { spin = -0.9 })
		now += 0.8
		follow("Round", { spin = 0.9 })
		now += 2
		follow("Point", { to = 2.6 })
		now += 3
		follow("Fetch", { s = s, stand = Lamp.stand(P, shape, road:at(s).Position) })
		now += Lamp.comes(P, st)
		follow("Take", { s = s })
		now += P.Lamp.Take
		follow("Back", {})
		now += Lamp.returns(P, st)
		follow("Round", { spin = 0.9 })
		now += 3
		follow("Fetch", { s = s, stand = Lamp.stand(P, shape, road:at(s).Position) })
		now += Lamp.comes(P, st)
		follow("Search", { s = s })
		now += P.Lamp.Search.Seconds
		follow("Back", {})
		now += Lamp.returns(P, st)
		follow("Round", { spin = -1.7, red = true })
		now += 4
		follow("Kneel", {})
		now += 9
		local k = Lamp.pose(P, road, st, now, -40)
		near(k.kneel, 1)
		near((k.lamp - P.End.LampAt).Magnitude, 0, 0.01)
		near(flat(k.feet - P.End.Kneel).Magnitude, 0, 0.1)
	end)

	t.test("behind the cart nobody is seen: not from the middle, and not when the lamp hangs over the road", function()
		for d = 200, 700, 10 do
			local s = road:sAt(d)
			local cf = road:at(s)
			local box = { { cf = cf * CFrame.new(0, P.Cart.Size.Y / 2, 0), size = P.Cart.Size } }
			local behind = (cf * CFrame.new(-4.1, 2, 0)).Position
			local st = round(Lamp.azimuth(P, behind), 0, cf.Position.Y)
			for _, light in { Lamp.pose(P, road, st, 103, cf.Position.Y).lamp, Lamp.ledge(P, road, s) } do
				local free = 0
				for _, mark in Lamp.marks(behind, light, true) do
					if Lamp.clear(box, light, mark) then
						free += 1
					end
				end
				assert(free < P.Stone.Marks, ("%d marks to be seen at %d degrees"):format(free, d))
			end
		end
	end)

	t.test("a box is in the way only when it is between", function()
		local box = { { cf = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0.7, 0), size = Vector3.new(4, 4, 4) } }
		assert(not Lamp.clear(box, Vector3.new(-10, 0, 0), Vector3.new(10, 0, 0)), "through it")
		assert(Lamp.clear(box, Vector3.new(-10, 5, 0), Vector3.new(10, 5, 0)), "over it")
		assert(Lamp.clear(box, Vector3.new(-10, 0, 0), Vector3.new(-5, 0, 0)), "it ends before it")
		assert(Lamp.clear(box, Vector3.new(5, 0, 0), Vector3.new(15, 0, 0)), "it begins behind it")
	end)

	t.test("the state goes onto the model and comes back whole", function()
		local m = Instance.new("Folder")
		assert(Lamp.read(m) == nil, "nothing there yet")
		local s: Lamp.State = { mode = "Fetch", t = 12.5, yaw = 1.25, from = Vector3.new(1, 2, 3), lamp = Vector3.new(4, 5, 6), s = 300, stand = Vector3.new(7, 8, 9), red = true }
		Lamp.write(m, s)
		local r = Lamp.read(m) :: Lamp.State
		assert(r.mode == "Fetch" and r.t == 12.5 and r.yaw == 1.25 and r.s == 300 and r.red == true and r.seq == 1, "lost something")
		assert(r.from == s.from and r.lamp == s.lamp and r.stand == s.stand and r.spin == nil and r.to == nil, "lost something else")
	end)

	t.test("at the end he follows the cart with his lamp, and strikes over the rails at the third beat", function()
		local ride = Track.ride(P, road)
		local home = Lamp.home(P)
		local st: Lamp.State = { mode = "Ride", t = 10, yaw = 0, from = home, lamp = home }
		local mast: any = nil
		for _, beat in P.Ride.Beats do
			if beat.kind == "mast" then
				mast = beat
			end
		end
		local at = Track.when(P.Ride, ride.length, Track.rideAt(P, road, mast.deg))
		local place = road:at(road:sAt(mast.deg)).Position
		local nearest = math.huge
		for k = -30, 30 do
			local p = Lamp.pose(P, road, st, 10 + at + k * 0.01, 0)
			nearest = math.min(nearest, flat(p.lamp - place).Magnitude)
		end
		assert(nearest < 8, ("the lamp goes by %.1f studs off"):format(nearest))
		local last = Lamp.pose(P, road, st, 10, 0)
		for k = 1, 400 do
			local p = Lamp.pose(P, road, st, 10 + k * 0.05, 0)
			assert((p.lamp - last.lamp).Magnitude < 5.5 and (p.feet - last.feet).Magnitude < 1.4, ("a jump at %.2f s"):format(k * 0.05))
			-- the mast reaches the lamp all the while
			local far = (p.lamp + Vector3.new(0, P.Overseer.Chain, 0) - (p.feet + Vector3.new(0, P.Overseer.Breast * (1 - 0.45 * p.kneel), 0))).Magnitude
			assert(far < P.Overseer.Mast + 2, ("after %.1f s the mast is %.1f too short"):format(k * 0.05, far - P.Overseer.Mast))
			last = p
		end
	end)
end
