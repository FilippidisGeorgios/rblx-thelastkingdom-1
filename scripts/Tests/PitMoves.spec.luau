--!strict
-- PitMoves: what moves in the Great Pit goes where it has to, without a jump (docs/systems/GreatPit.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local P = require(ReplicatedStorage.Config.Pit) :: any
local PitMoves = require(ReplicatedStorage.Shared.World.PitMoves)
local Track = require(ReplicatedStorage.Shared.World.Track)

local function facts(more: { [string]: any }?): PitMoves.Facts
	local f: any = { cart = nil, winch = 0, winchAt = 0, winchRate = 0, stretch = 1 }
	if more then
		for k, v in more do
			f[k] = v
		end
	end
	return f
end

local function far(a: CFrame, b: CFrame): number
	return (a.Position - b.Position).Magnitude
end

return function(t: any)
	local road = Track.spiral(P)
	local ride = Track.ride(P, road)

	t.test("the cart stands where it was put, rolls when it is told to and never past its stop", function()
		local s, speed = PitMoves.cart(P, facts(), 50)
		assert(s == P.Cart.Start and speed == 0)
		local f = facts({ cart = { s = 20, u = 0, v = 9.5, t = 10, to = 60 } })
		assert(PitMoves.cart(P, f, 10) == 20)
		local later = PitMoves.cart(P, f, 12)
		assert(later > 34 and later < 40, tostring(later))
		local at, still = PitMoves.cart(P, f, 30)
		assert(at == 60 and still == 0)
	end)

	t.test("what is written on the folder is read again", function()
		local folder = Instance.new("Folder")
		PitMoves.writeCart(folder, { s = 7, u = 1, v = 2, t = 3, to = 90 })
		folder:SetAttribute("BridgeAt", 12)
		local f = PitMoves.read(folder)
		local cart = f.cart :: Track.Roll
		assert(cart.s == 7 and cart.u == 1 and cart.v == 2 and cart.t == 3 and cart.to == 90)
		assert(f.bridge == 12 and f.lever == nil and f.stretch == 1)
		folder:Destroy()
	end)

	t.test("the bridge stands, sinks with the winch, falls, and lies still where it has to", function()
		local hinge = CFrame.new(0, 0, -5)
		local lies = CFrame.new(0, 0, 0)
		local up = PitMoves.bridge(P, hinge, lies, facts(), 0)
		assert(up.Position.Y > 4.8, "upright: " .. tostring(up.Position))
		local half = PitMoves.bridge(P, hinge, lies, facts({ winch = 0.5 }), 0)
		assert(half.Position.Y < up.Position.Y and half.Position.Y > 4)
		local last = PitMoves.bridge(P, hinge, lies, facts({ winch = 1, bridge = 100 }), 100)
		for now = 100, 104, 0.02 do
			local c = PitMoves.bridge(P, hinge, lies, facts({ winch = 1, bridge = 100 }), now)
			assert(far(c, last) < 0.4, ("a jump of %.2f at %.2f"):format(far(c, last), now - 100))
			assert(c.Position.Y > -0.05, "through the road")
			last = c
		end
		assert(far(last, lies) < 0.01, tostring(far(last, lies)))
	end)

	t.test("the lever goes over, the tongues follow", function()
		local hinge = CFrame.new()
		local before = PitMoves.lever(P, hinge, facts(), 0)
		local after = PitMoves.lever(P, hinge, facts({ lever = 10 }), 14)
		assert(before.UpVector.Z * after.UpVector.Z < 0, "it leans the other way")
		local main, side = CFrame.new(), CFrame.Angles(0, 0.3, 0)
		assert(far(PitMoves.tongue(P, main, side, facts(), 0), side) < 1e-6)
		local done = PitMoves.tongue(P, main, side, facts({ lever = 10 }), 10 + P.Crane.Turns + 0.3)
		assert(done.LookVector:Dot(main.LookVector) > 0.99999)
	end)

	t.test("the bucket meets the rock when it is said to, and only then does the rock move", function()
		local R = P.Rock
		local f = facts({ rope = 5 })
		assert(PitMoves.bucketAngle(P, facts(), 0) == -R.Back)
		assert(math.abs(PitMoves.bucketAngle(P, f, 5 + R.Swings)) < 0.5)
		local place = CFrame.new(0, P.Floor + 7 + R.Radius * 0.86, 0)
		assert(far((PitMoves.boulder(P, place, f, 5 + R.Swings - 0.01)), place) == 0)
		local last, was = place, 5 + R.Swings
		for now = was, was + 5, 0.02 do
			local c = PitMoves.boulder(P, place, f, now)
			assert(far(c, last) < 1.1, ("a jump of %.2f at %.2f"):format(far(c, last), now - was))
			assert(c.Position.Y > P.Floor + R.Radius * 0.86 - 0.05, "into the floor")
			last = c
		end
		local _, rests = PitMoves.boulder(P, place, f, was + 6)
		assert(rests and last.Position.X > 15)
	end)

	t.test("in the ride the bucket is over the rails when the cart comes", function()
		local beat = PitMoves.passes(P, road, ride, 621)
		assert(math.abs(PitMoves.bucketAngle(P, facts({ ride = 0 }), beat, beat)) < 0.01)
		assert(math.abs(PitMoves.bucketAngle(P, facts({ ride = 0 }), beat - 1, beat)) > 20)
	end)

	t.test("the miners' cart begins where it stands and ends on the rim, without a jerk", function()
		local rests = PitMoves.wagon(P, ride, nil, 100)
		local last, lean = rests, 0
		for now = 100, 121, 0.02 do
			local c = PitMoves.wagon(P, ride, 100, now)
			assert(far(c, last) < 1.2, ("%.2f studs in a fiftieth of a second at %.2f"):format(far(c, last), now - 100))
			-- (it never stands on its head, nor leans more than it may)
			local over = math.deg(math.asin(math.clamp(c.RightVector.Y, -1, 1)))
			assert(math.abs(over - lean) < 4, "it jerks over at " .. (now - 100))
			lean = over
			assert(math.abs(over) < P.Ride.Bank + 6)
			last = c
		end
		assert((last.Position - P.Ride.Rim[#P.Ride.Rim]).Magnitude < 1)
	end)

	t.test("eight sit in it, nobody in anybody's lap", function()
		local seats: { Vector3 } = {}
		for i = 1, P.Ride.Seats do
			local c = PitMoves.seat(P, i, 1)
			assert(math.abs(c.X) < P.Ride.Size.X / 2 - 0.9 and math.abs(c.Z) < P.Ride.Size.Z / 2 - 0.9)
			for _, other in seats do
				assert((other - c.Position).Magnitude > 2, "too close")
			end
			table.insert(seats, c.Position)
		end
	end)

	t.test("the weight falls, the beam comes down before they pass", function()
		local up = CFrame.new(0, 10, 0)
		assert(PitMoves.weight(up, 3.6, facts(), 0).Y == 10)
		assert(math.abs(PitMoves.weight(up, 3.6, facts({ ride = 0 }), 5).Y - 6.4) < 0.01)
		local lies, down = CFrame.new(0, 9, 0), CFrame.new(0, 5, 0)
		assert(PitMoves.beam(lies, down, 0, nil, 1).Y == 9)
		assert(PitMoves.beam(lies, down, 8, 10, 1).Y == 9)
		assert(math.abs(PitMoves.beam(lies, down, 9.6, 10, 1).Y - 5) < 0.2)
	end)
end
