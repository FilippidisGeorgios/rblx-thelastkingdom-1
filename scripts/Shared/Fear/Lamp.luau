--!strict
--[[
	Fear.Lamp (2026-12-30)
	A lantern that is not theirs and no friend's. Nobody carries it whom one could see, or somebody carries it who should not be
	there (Frights/Stranger, Frights/Edwin). It is the very lantern each of them has in the hand (`w.thing("Lantern")`), so nobody
	has to be told what it is.

	WHAT IT IS MADE OF
	  * the thing itself, a copy, which hangs from its ring like a weight on a string: whoever moves the ring sets it swinging, and
	    it goes on swinging when the ring stands still (that is what makes one believe in the hand);
	  * its light on the walls and on the ground (`Shades.glow`);
	  * the point of light that is seen of it from far, beyond where sight ends: an unseen part with the attribute `Glint` and
	    the tag of configs/LightZones (Client/Controllers/GlintController draws it, and hides it when a wall stands between).

	    local lamp = Lamp.new(w)                     -- nil: there is no lantern to copy. Unlit, and nowhere yet
	    Lamp.hold(lamp, ring)                        -- there, hanging still
	    Lamp.light(lamp)
	    Lamp.hold(lamp, ring, dt)                    -- at every picture: the ring is moved, the lantern swings
	    Lamp.hold(lamp, Lamp.hand(floor, way, steps, pace), dt)   -- as in the hand of somebody who walks and is not seen
	    Lamp.out(lamp, 0.12)
	    Lamp.hide(lamp)                              -- and there is no lantern there either (in the dark, or where nobody looks)
	    Lamp.away(lamp)                              -- in `reel:always`

	The thing itself is only put before the eyes where they could see it: far off in the black it is nothing but the point.

	Location: ReplicatedStorage.Shared.Fear.Lamp
]]

local CollectionService = game:GetService("CollectionService")

local Fear = script.Parent
local Fright = require(Fear.Fright)

local Lamp = {}

Lamp.FOOT = 1.63 -- studs from its feet up to its ring
local LONG = 1.13 -- and from its flame
local TAG = "TLK_Glint" -- (configs/LightZones.Glints)
local FAR = 92 -- studs from which its point is seen: whole up to three quarters of it
local THING = { tombs = 23, wood = 46 } -- studs within which the thing itself is there to be seen: a little beyond the fog
local AWAY = CFrame.new(0, -330, 0)
local REACH, POWER = 10, 1.15 -- its light
local WARM = Color3.fromRGB(255, 214, 152)

-- how it hangs: a lantern on a ring goes to and fro nine times in ten seconds, and is still after four or five of them
local QUICK = 5.6
local DULL = 0.13
local MOST = 0.62 -- studs: farther it does not swing out

-- how a hand carries it
local HIGH = 3.55 -- studs over the ground

export type Lamp = {
	w: Fright.World,
	thing: PVInstance?,
	hangs: CFrame, -- the thing's pivot, as its ring sees it
	balls: { BasePart }, -- the small burning balls in it
	seen: { number }, -- and how far one sees through each
	point: Part, -- what is seen of it from far
	spark: PointLight, -- (in the point: it is drawn only while this burns)
	glow: any,
	color: Color3,
	lit: boolean,
	covered: boolean, -- somebody stands before it: no point of light
	ring: Vector3,
	at: CFrame, -- its ring, and how it hangs just now
	turn: Vector3, -- which way it is turned
	v: Vector3, -- how fast the ring is moved
	out: Vector3, -- how far it has swung out from under the ring (studs, on the level)
	drift: Vector3, -- and how fast
	near: number,
	parked: boolean,
}

-- One more lantern, unlit and nowhere. Nil when there is none to copy.
function Lamp.new(w: Fright.World, far: number?): Lamp?
	local master = w.thing("Lantern")
	if not master then
		return nil
	end
	local thing = w.shades.copy(master)
	if not thing then
		return nil
	end
	local ring = thing:FindFirstChild("Hang", true)
	local hangs = if ring and ring:IsA("BasePart") then ring.CFrame:ToObjectSpace(thing:GetPivot()) else CFrame.new(0, -LONG, 0)
	local balls: { BasePart }, seen: { number } = {}, {}
	local color = WARM
	for _, name in { "Flame", "FlameTip" } do
		local p = thing:FindFirstChild(name, true)
		if p and p:IsA("BasePart") then
			table.insert(balls, p)
			table.insert(seen, p.Transparency)
			p.Transparency = 1
			local own = p:FindFirstChildOfClass("PointLight")
			if own then
				color = own.Color
				own.Enabled = false -- (its light is the glow's: that one can sink and go out)
			end
		end
	end
	local point = Instance.new("Part")
	point.Name = "LampPoint"
	point.Size = Vector3.new(0.1, 0.1, 0.1)
	point.Transparency = 1
	point.Anchored = true
	point.CanCollide, point.CanQuery, point.CanTouch, point.CastShadow = false, false, false, false
	point.CFrame = AWAY
	local spark = Instance.new("PointLight")
	spark.Color = color
	spark.Range = 1
	spark.Brightness = 0
	spark.Shadows = false
	spark.Parent = point
	-- (what it is must be written on it before the tag is: GlintController reads it when the tag comes)
	point:SetAttribute("Glint", "lantern")
	point:SetAttribute("GlintFar", far or FAR)
	point:SetAttribute("GlintShut", true)
	point.Parent = w.shades.folder()
	CollectionService:AddTag(point, TAG)
	thing:PivotTo(AWAY)
	return {
		w = w,
		thing = thing,
		hangs = hangs,
		balls = balls,
		seen = seen,
		point = point,
		spark = spark,
		glow = nil,
		color = color,
		lit = false,
		covered = false,
		ring = AWAY.Position,
		at = AWAY,
		turn = Vector3.new(0, 0, -1),
		v = Vector3.zero,
		out = Vector3.zero,
		drift = Vector3.zero,
		near = THING[w.area] or 30,
		parked = true,
	}
end

-- Where its flame is.
function Lamp.flame(l: Lamp): Vector3
	return l.at * Vector3.new(0, -LONG, 0)
end

--[[
	Its ring is at `ring`. With `dt` it was moved there since the last picture, and the lantern swings; without it has been hanging
	there, still. `turn`: which way it is turned (on the level).
]]
function Lamp.hold(l: Lamp, ring: Vector3, dt: number?, turn: Vector3?)
	if turn and turn.Magnitude > 0.05 then
		l.turn = Vector3.new(turn.X, 0, turn.Z).Unit
	end
	if dt and dt > 0 then
		local v = (ring - l.ring) / dt
		local push = (v - l.v) / dt
		l.v = v
		-- (in small steps: a slow computer must not throw it about)
		local steps = math.clamp(math.ceil(dt / 0.02), 1, 6)
		local h = dt / steps
		for _ = 1, steps do
			local pull = -l.out * QUICK * QUICK - l.drift * (2 * DULL * QUICK) - Vector3.new(push.X, 0, push.Z)
			l.drift += pull * h
			l.out += l.drift * h
		end
		if l.out.Magnitude > MOST then
			l.out = l.out.Unit * MOST
			l.drift *= 0.5
		end
	else
		l.v, l.out, l.drift = Vector3.zero, Vector3.zero, Vector3.zero
	end
	l.ring = ring
	local up = -Vector3.new(l.out.X, -math.sqrt(math.max(LONG * LONG - l.out:Dot(l.out), 0.1)), l.out.Z).Unit
	local right = l.turn:Cross(up).Unit
	l.at = CFrame.fromMatrix(ring, right, up)
	local flame = Lamp.flame(l)
	l.point.CFrame = CFrame.new(flame)
	if l.glow then
		l.glow.point.WorldPosition = flame
	end
	local thing = l.thing
	if thing then
		if (ring - l.w.eye().Position).Magnitude < l.near then
			thing:PivotTo(l.at * l.hangs)
			l.parked = false
		elseif not l.parked then
			thing:PivotTo(AWAY)
			l.parked = true
		end
	end
end

-- On the ground: its feet at `floor`.
function Lamp.stand(l: Lamp, floor: Vector3, turn: Vector3?)
	Lamp.hold(l, floor + Vector3.new(0, Lamp.FOOT, 0), nil, turn)
end

local function point(l: Lamp)
	local on = l.lit and not l.covered
	l.spark.Brightness = if on then 0.06 else 0
	l.point:SetAttribute("GlintShut", not on)
end

-- It burns. `share`: of its light on what stands round it.
function Lamp.light(l: Lamp, share: number?, reach: number?)
	if l.lit then
		return
	end
	l.lit = true
	for i, p in l.balls do
		p.Transparency = l.seen[i]
	end
	l.glow = l.w.shades.glow(Lamp.flame(l), l.color, reach or REACH, POWER * (share or 1), true)
	point(l)
end

-- It is out, within `seconds`.
function Lamp.out(l: Lamp, seconds: number?)
	if not l.lit then
		return
	end
	l.lit = false
	for _, p in l.balls do
		p.Transparency = 1
	end
	if l.glow then
		l.glow.off(seconds or 0.1)
		l.glow = nil
	end
	point(l)
end

-- Somebody stands before it: from far no point of light is seen, its light on the things round it is.
function Lamp.cover(l: Lamp, on: boolean)
	if l.covered ~= on then
		l.covered = on
		point(l)
	end
end

-- It is out, and somebody goes on carrying it: nobody sees anything of it (called after `hold`, at every picture).
function Lamp.dark(l: Lamp)
	if l.thing and not l.lit and not l.parked then
		l.thing:PivotTo(AWAY)
		l.parked = true
	end
end

-- There is no lantern there any more (it is only put away: `hold` brings it back).
function Lamp.hide(l: Lamp)
	Lamp.out(l, 0.04)
	if l.thing and not l.parked then
		l.thing:PivotTo(AWAY)
		l.parked = true
	end
	l.v, l.out, l.drift = Vector3.zero, Vector3.zero, Vector3.zero
	l.ring, l.at = AWAY.Position, AWAY
	l.point.CFrame = AWAY
end

-- It is gone, and everything that belonged to it.
function Lamp.away(l: Lamp)
	Lamp.out(l, 0.04)
	l.w.shades.drop(l.thing)
	l.thing = nil
	l.point:Destroy()
end

--[[
	THE HAND THAT IS NOT THERE. Somebody walks along `way` (level, of length 1) with it at his right side; he has made `steps` steps
	(2.5: he is between the second and the third) and goes at `pace` studs a second. Where is the ring? It goes up a little with every
	step and to and fro with the arm, and the lantern swings after it.
]]
function Lamp.hand(floor: Vector3, way: Vector3, steps: number, pace: number): Vector3
	local right = way:Cross(Vector3.yAxis)
	local k = math.clamp(pace / 7, 0, 1.2)
	local q = steps * math.pi
	return floor + right * (0.7 + 0.2 * k * math.sin(q)) + way * (0.45 * k * math.cos(q)) + Vector3.new(0, HIGH + 0.13 * k * math.cos(2 * q), 0)
end

--[[
	IN THE HAND OF A BODY (Fear/Shades), its right one or its left. `lift` 0: as he walks, the arm hanging; 1: lifted up before his face,
	and a little to the side of it, so that it is lit and can be seen. The hand is led to the lantern, not the lantern to the hand.
	`walked`: how far he has gone and how fast, when it is not `Shades.go` that makes him go.
]]
function Lamp.carried(l: Lamp, s: any, lift: number, dt: number?, side: string?, walked: { gone: number, speed: number }?)
	local hand = side or "Right"
	local out = if hand == "Left" then -1 else 1
	local at: CFrame = s.at
	local k = lift * lift * (3 - 2 * lift)
	local trip = s.trip or walked
	local q = if trip then trip.gone / Lamp.stride(trip.speed) * math.pi else 0
	local sway = if trip then 0.22 * math.cos(q) * (1 - k) * math.min(1, trip.speed / 2) else 0
	local ring = at * (Vector3.new(1.3 * out, -0.55, -0.3 + sway)):Lerp(Vector3.new(1.1 * out, 2.3, -1.2), k)
	Lamp.hold(l, ring, dt, at.LookVector)
	local down = at:VectorToWorldSpace((Vector3.new(0, -1, -0.15)):Lerp(Vector3.new(0, -0.25, -1), k)).Unit
	local palm = at:VectorToWorldSpace((Vector3.new(-out, 0, 0)):Lerp(Vector3.new(-0.35 * out, -1, 0), k)).Unit
	s.hands[hand] = { at = ring + Vector3.new(0, 0.16, 0) - down * 0.3, fingers = down, palm = palm, weight = 1 }
	s.open = s.open or {}
	s.open[hand] = 0.8
end

-- Studs from one of his footfalls to the next: who hurries takes longer ones.
function Lamp.stride(pace: number): number
	return 2.1 + 0.15 * math.abs(pace)
end

return Lamp
