--!strict
--[[
	Track.spec (TestService.Tests): the road of the Great Pit, what rolls on it, and the ride out (Shared/World/Track, configs/Pit).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Track = require(ReplicatedStorage.Shared.World.Track)

local P = Config.get("Pit")
local road = Track.spiral(P)
local shape = Track.shape(P)
local ride = Track.ride(P, road)

local function near(a: number, b: number, within: number?)
	assert(math.abs(a - b) <= (within or 0.001), ("%.3f, not %.3f"):format(a, b))
end

return function(t: any)
	t.test("the road is as long as it was drawn, goes down all the way, and nowhere steeper than one in ten", function()
		assert(road.length > 780 and road.length < 830, ("%.0f studs"):format(road.length))
		local last = road:at(0).Position
		for s = 2, road.length, 2 do
			local p = road:at(s).Position
			assert(p.Y <= last.Y + 0.01, ("it goes up at %d"):format(s))
			local level = ((p - last) * Vector3.new(1, 0, 1)).Magnitude
			assert((last.Y - p.Y) / level < 0.105, ("too steep at %d: %.3f"):format(s, (last.Y - p.Y) / level))
			last = p
		end
		near(road:at(0).Position.Y, P.Ground)
		near(road:at(road.length).Position.Y, P.Floor)
	end)

	t.test("whoever goes down has the pit at their right", function()
		for _, d in { 180, 270, 360, 450, 540, 700 } do
			local cf = road:at(road:sAt(d))
			local toMiddle = (P.Centre - cf.Position) * Vector3.new(1, 0, 1)
			assert(cf.RightVector:Dot(toMiddle.Unit) > 0.8, ("at %d the pit is not at the right"):format(d))
		end
	end)

	t.test("degrees and studs are the same place, there and back", function()
		for d = 145, 715, 7 do
			near(road:degAt(road:sAt(d)), d, 0.05)
			local p = road:at(road:sAt(d)).Position
			local w, at = shape.polar(p.X, p.Z)
			near(w, shape.w(d), 0.12)
			near((at - d + 180) % 360, 180, 0.4)
		end
	end)

	t.test("near() finds the round one stands on, not the one above it", function()
		for d = 150, 712, 9 do
			local s = road:sAt(d)
			for _, side in { -6, 0, 4 } do
				local p = (road:at(s) * CFrame.new(side, 3, 0)).Position
				local found, off, up = road:near(p)
				near(found, s, 1.2)
				near(off, side, 0.6)
				near(up, 3, 0.8)
			end
		end
	end)

	t.test("between two rounds there is a wall of rock nobody walks up", function()
		for d = 190, 355, 5 do
			local gap = (shape.w(d + 360) - P.Road.Outer) - (shape.w(d) + P.Road.Inner)
			local drop = shape.y(d) - shape.y(d + 360)
			assert(gap > 7, ("at %d the rounds are only %.1f apart"):format(d, gap))
			assert(math.deg(math.atan2(drop, gap)) > P.Slope + 15, "it can be walked up")
		end
	end)

	t.test("a cart starts slowly, stops soon, and never goes past its chock", function()
		local s0 = Track.roll(P.Cart, { s = 10, u = 0, v = 9.5, t = 100, to = 500 }, 100)
		near(s0, 10)
		local s1, v1 = Track.roll(P.Cart, { s = 10, u = 0, v = 9.5, t = 100, to = 500 }, 100.3)
		assert(s1 > 10.3 and s1 < 11 and v1 < 4.5, ("%.2f %.2f"):format(s1, v1))
		local s2, v2 = Track.roll(P.Cart, { s = 10, u = 0, v = 9.5, t = 100, to = 500 }, 110)
		near(v2, 9.5)
		assert(s2 > 98 and s2 < 105, ("%.1f"):format(s2))
		local s3, v3 = Track.roll(P.Cart, { s = 50, u = 9.5, v = 0, t = 100, to = 500 }, 104)
		near(v3, 0)
		assert(s3 > 51 and s3 < 53, ("it rolls on %.1f studs"):format(s3 - 50))
		local s4, v4 = Track.roll(P.Cart, { s = 10, u = 0, v = 9.5, t = 100, to = 40 }, 200)
		near(s4, 40)
		near(v4, 0)
	end)

	t.test("the ride begins in the tunnel and ends on the rim, in its time, and is never slower than a run in between", function()
		near((ride:at(0).Position - road:at(road:sAt(720) + P.Ride.From).Position).Magnitude, 0, 0.6)
		local last = ride:at(ride.length).Position
		near((last - P.Ride.Rim[#P.Ride.Rim]).Magnitude, 0, 0.1)
		local s = Track.gone(P.Ride, ride.length, P.Ride.Seconds)
		near(s, ride.length, 0.01)
		near(Track.gone(P.Ride, ride.length, 0), 0)
		local before = 0
		for i = 1, 200 do
			local at = P.Ride.Seconds * i / 200
			local now, speed = Track.gone(P.Ride, ride.length, at)
			assert(now >= before, "it goes back")
			if at > 2 and at < 18.5 then
				assert(speed > 20 and speed < 40, ("%.1f studs a second after %.1f s (%.0f studs)"):format(speed, at, ride.length))
			end
			before = now
		end
	end)

	t.test("the trestle passes high enough over the road for the cart of powder", function()
		local crossed = false
		for s = Track.rideAt(P, road, P.Ride.Leaves), ride.length, 0.5 do
			local p = ride:at(s).Position
			local w, degrees = shape.polar(p.X, p.Z)
			local d = if degrees < 141 then degrees + 360 else degrees
			-- (nearer to where it leaves, its rails are laid only when the ride begins)
			if d < P.Ride.Switch and d > 300 then
				local side = w - shape.w(d)
				if math.abs(side) < 5 then
					crossed = true
					assert(p.Y - shape.y(d) > P.Cart.Size.Y + 0.4, ("only %.1f over the rails at %.0f degrees, %.1f to the side"):format(p.Y - shape.y(d), d, side))
				end
			end
		end
		assert(crossed, "it never crosses the road")
	end)

	t.test("every blow of the ride falls where it was meant, one after another", function()
		local before = 0.6
		for _, beat in P.Ride.Beats do
			local at = Track.when(P.Ride, ride.length, Track.rideAt(P, road, beat.deg))
			assert(at > before + 1.4, ("%s comes %.1f s after the start, too soon after the one before"):format(beat.kind, at))
			local s = Track.gone(P.Ride, ride.length, at)
			near((ride:at(s).Position - road:at(road:sAt(beat.deg)).Position).Magnitude, 0, 0.8)
			before = at
		end
	end)

	t.test("the ride is smooth: no corner, no jump", function()
		local last = ride:at(0)
		for s = 1.5, ride.length, 1.5 do
			local cf = ride:at(s)
			local turn = math.deg(math.acos(math.clamp(cf.LookVector:Dot(last.LookVector), -1, 1)))
			assert(turn < 7, ("a corner of %.1f degrees at %.0f of %.0f"):format(turn, s, ride.length))
			last = cf
		end
	end)
end
