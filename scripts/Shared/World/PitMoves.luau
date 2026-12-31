--!strict
--[[
	PitMoves
	How everything in the Great Pit moves that is not the giant (docs/systems/GreatPit.md): the winch and the bridge, the lever and
	the points, the ore bucket and the rock it knocks down, the weight that tears the miners' cart out, the beam that comes down in
	the gallery, the cart of powder and the miners' cart themselves.

	The server moves none of it while it moves: it says WHEN something began (attributes on `Decorations.Area5.Pit`, server time;
	`PitMoves.read`), and every screen and the server work out from that where it is. Afterwards the server puts its own copy where
	it came to rest, so that whoever comes late, and whoever stands on it, finds it there.

	    local f = PitMoves.read(folder)
	    PitMoves.cart(P, road, f, now)            → s, speed
	    PitMoves.cartFrame(road, s, lift)         → CFrame of its body
	    PitMoves.winch(P, f, now)                 → how far it is turned (0..1)
	    PitMoves.bridge(P, hinge, lies, f, now)   → CFrame of its body
	    PitMoves.lever, .tongue, .bucket, .boulder, .weight, .beam, .wagon

	Pure (but for `read`).

	Location: ReplicatedStorage.Shared.World.PitMoves
]]

local Track = require(script.Parent.Track)

local PitMoves = {}

local rad = math.rad

export type Facts = {
	-- the cart of powder (Track.Roll)
	cart: Track.Roll?,
	-- the winch: so far it was turned at `winchAt`, and so much more each second
	winch: number,
	winchAt: number,
	winchRate: number,
	-- when each of these began (server time; nil: not yet)
	bridge: number?,
	lever: number?,
	rope: number?,
	lit: number?,
	blast: number?,
	ride: number?,
	stretch: number,
}

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function number(folder: Instance, name: string): number?
	local v = folder:GetAttribute(name)
	return if typeof(v) == "number" then v else nil
end

function PitMoves.read(folder: Instance): Facts
	local s = number(folder, "CartS")
	return {
		cart = if s
			then { s = s, u = number(folder, "CartU") or 0, v = number(folder, "CartV") or 0, t = number(folder, "CartT") or 0, to = number(folder, "CartTo") or s }
			else nil,
		winch = number(folder, "Winch") or 0,
		winchAt = number(folder, "WinchAt") or 0,
		winchRate = number(folder, "WinchRate") or 0,
		bridge = number(folder, "BridgeAt"),
		lever = number(folder, "LeverAt"),
		rope = number(folder, "RopeAt"),
		lit = number(folder, "LitAt"),
		blast = number(folder, "BlastAt"),
		ride = number(folder, "RideAt"),
		stretch = number(folder, "Stretch") or 1,
	}
end

-- (the other way round, for the server: `CartT` is written last, whoever listens to it finds the rest there)
function PitMoves.writeCart(folder: Instance, roll: Track.Roll)
	folder:SetAttribute("CartS", roll.s)
	folder:SetAttribute("CartU", roll.u)
	folder:SetAttribute("CartV", roll.v)
	folder:SetAttribute("CartTo", roll.to)
	folder:SetAttribute("CartT", roll.t)
end

--==========================================================================
-- THE CART OF POWDER
--==========================================================================
function PitMoves.cart(P: any, f: Facts, now: number): (number, number)
	local roll = f.cart
	if not roll then
		return P.Cart.Start, 0
	end
	return Track.roll(P.Cart, roll, now)
end

function PitMoves.cartFrame(road: any, s: number, lift: number): CFrame
	return road:at(s) * CFrame.new(0, lift, 0)
end

--==========================================================================
-- THE BRIDGE
--==========================================================================
function PitMoves.winch(P: any, f: Facts, now: number): number
	if f.bridge then
		return 1
	end
	return math.clamp(f.winch + f.winchRate * math.max(0, now - f.winchAt), 0, 1)
end

-- so far the winch lets it down by itself (degrees): then its own weight has it
local SLACK = 14

-- `hinge`: the line it turns about; `lies`: its body's place when it lies over the gap.
function PitMoves.bridge(P: any, hinge: CFrame, lies: CFrame, f: Facts, now: number): CFrame
	local up = P.Bridge.Up - SLACK * PitMoves.winch(P, f, now)
	if f.bridge then
		local t = (now - f.bridge) / P.Bridge.Falls
		if t >= 1 then
			-- it springs up once more, a little
			local after = (t - 1) * P.Bridge.Falls
			up = 2.4 * math.abs(math.cos(after * 9)) * math.exp(-after * 5.5) - 0.02
			up = if after < 0.17 then 0 else math.max(0, up * math.min(1, (after - 0.17) * 9))
		else
			up *= 1 - math.max(0, t) ^ 2.3
		end
	elseif f.winchRate > 0 then
		-- the rope runs in jerks
		up += 0.35 * math.sin(now * 11) * math.exp(-((now * 1.7) % 1) * 3)
	end
	return hinge * CFrame.Angles(rad(-up), 0, 0) * hinge:ToObjectSpace(lies)
end

--==========================================================================
-- THE POINTS
--==========================================================================
-- The lever's own frame: it stands back, and lies forward when it has been pulled.
function PitMoves.lever(P: any, hinge: CFrame, f: Facts, now: number): CFrame
	local lean = P.Crane.Lean
	if f.lever then
		local t = math.max(0, now - f.lever)
		local over = 6 * math.exp(-t * 6) * math.sin(math.min(t, 1.2) * 14)
		lean += -2 * lean * smooth(t / 0.42) + (if t > 0.36 then over else 0)
	end
	return hinge * CFrame.Angles(rad(lean), 0, 0)
end

function PitMoves.tongue(P: any, main: CFrame, side: CFrame, f: Facts, now: number): CFrame
	if not f.lever then
		return side
	end
	return side:Lerp(main, smooth((now - f.lever - 0.2) / P.Crane.Turns))
end

--==========================================================================
-- THE ROCK
--==========================================================================
-- The bucket turns about the pulley up there: (+) to the side of the pit. `beat`: when the ride passes under it (server time).
function PitMoves.bucketAngle(P: any, f: Facts, now: number, beat: number?): number
	local R = P.Rock
	local rate = math.pi / 2 / R.Swings
	if beat then
		-- the blast has set it going: it goes to and fro over the rails, and is over them when they come
		return 34 * math.sin(rate * (beat - now))
	end
	if not f.rope then
		return -R.Back
	end
	local t = math.max(0, now - f.rope)
	if t < R.Swings then
		return -R.Back * math.cos(rate * t)
	end
	-- it has given all it had to the rock
	local after = t - R.Swings
	return 13 * math.exp(-after * 0.34) * math.sin(rate * after)
end

function PitMoves.bucket(P: any, pivot: CFrame, f: Facts, now: number, beat: number?): CFrame
	return pivot * CFrame.Angles(0, 0, rad(PitMoves.bucketAngle(P, f, now, beat)))
end

--[[
	The rock: struck, it rolls to the edge, goes over, and comes to rest on the floor below. `place`: its middle on the rails, +X
	the pit. Returns its frame, and whether it has come to rest.
]]
function PitMoves.boulder(P: any, place: CFrame, f: Facts, now: number): (CFrame, boolean)
	local R = P.Rock
	if not f.rope then
		return place, true
	end
	local t = now - f.rope - R.Swings
	if t <= 0 then
		return place, true
	end
	local fall = R.Falls - R.Swings
	local drop = place.Position.Y - R.Radius * 0.86 - P.Floor -- so far down it goes
	-- to the side: slowly at first, over the edge at a little more than half of the time, and then out on the floor
	local edge, land, rest = 5.4, 11.5, 17
	local share = t / fall
	local aside, down
	if share < 0.56 then
		local e = share / 0.56
		aside, down = edge * e * e, 0
	elseif share < 1 then
		local e = (share - 0.56) / 0.44
		aside, down = edge + (land - edge) * e, drop * e * e
	else
		local after = t - fall
		local e = 1 - math.exp(-after * 2.2)
		aside = land + (rest - land) * e
		down = drop - 0.9 * math.abs(math.sin(math.min(after * 5.2, math.pi))) * math.exp(-after * 2)
	end
	local turned = aside / R.Radius
	return place * CFrame.new(aside, -down, 0) * CFrame.Angles(0, 0, -turned), t > fall + 2.5
end

--==========================================================================
-- THE WAY OUT
--==========================================================================
-- The weight on its rope: it falls, and hangs there shaking.
function PitMoves.weight(up: CFrame, falls: number, f: Facts, now: number): CFrame
	if not f.ride then
		return up
	end
	local t = math.max(0, now - f.ride)
	local down = if t < 0.42 then falls * (t / 0.42) ^ 2 else falls + 0.35 * math.exp(-(t - 0.42) * 4) * math.sin((t - 0.42) * 26)
	return up - Vector3.new(0, down, 0)
end

-- What comes down over the rails: from `lies` to `down`, on the rails `before` seconds before they pass (`beat`: server time).
function PitMoves.beam(lies: CFrame, down: CFrame, now: number, beat: number?, before: number): CFrame
	if not beat then
		return lies
	end
	local t = (now - (beat - before - 0.5)) / 0.5
	if t <= 0 then
		return lies
	end
	local e = math.min(1, t) ^ 2
	local after = math.max(0, t - 1) * 0.5
	return lies:Lerp(down, e) * CFrame.Angles(rad(3 * math.exp(-after * 7) * math.sin(after * 40)), 0, 0)
end

-- How much the miners' cart leans into its turn, degrees (+: its pit side down).
local function bank(P: any, ride: any, s: number, speed: number): number
	local a, b = ride:at(math.max(0, s - 5)).LookVector, ride:at(math.min(ride.length, s + 5)).LookVector
	local turn = math.asin(math.clamp(a.X * b.Z - a.Z * b.X, -1, 1)) / 10 -- (a turn to the right is +)
	return math.clamp(turn * speed * speed * 0.32, -P.Ride.Bank, P.Ride.Bank)
end

--[[
	The miners' cart `now` (its frame lies on the line of its rails; the body is `Lift` over it), how fast it goes, how far it is.
	`began`: when the rope was cut (server time; nil: it stands).
]]
function PitMoves.wagon(P: any, ride: any, began: number?, now: number): (CFrame, number, number)
	if not began then
		return ride:at(P.Ride.Start), 0, P.Ride.Start
	end
	local s, speed = Track.gone(P.Ride, ride.length, now - began)
	local c = ride:at(s)
	return c * CFrame.Angles(0, 0, rad(-bank(P, ride, s, speed))), speed, s
end

-- Where somebody sits in it: the frame of their middle, `row` 1..4, side -1 or 1. (`sits`: how high their middle is over the plank)
function PitMoves.seat(P: any, index: number, sits: number): CFrame
	local rows = P.Ride.Rows
	local k = (index - 1) % (#rows * 2)
	local row = rows[k // 2 + 1]
	return CFrame.new(P.Ride.Beside * (if k % 2 == 0 then -1 else 1), P.Ride.SeatAt + sits, row)
end

-- When (seconds after the rope was cut) the middle of the cart passes a place of the road.
function PitMoves.passes(P: any, road: any, ride: any, degrees: number): number
	return Track.when(P.Ride, ride.length, Track.rideAt(P, road, degrees))
end

return PitMoves
