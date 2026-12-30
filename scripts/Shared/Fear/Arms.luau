--!strict
--[[
	Fear.Arms (2026-12-30)
	AN ARM OUT OF THE EARTH, and the one it belongs to. A body of Fear/Shades stands where nobody can see it, one shoulder at the skin of
	a wall or of the ground, and this module leads its hand: it breaks out, feels about, shuts on nothing, is dragged in again. And if a
	fright wants it (`come`), the rest follows: the shoulders, the face, half a body that strains out of the wall from the hips up.

	WHAT KEEPS IT FROM BEING FUNNY, and why it is a module and not ten lines in each fright:

	  * THE SHOULDER LEADS. The body stands aslant behind the skin (`TURN`), so its shoulder is the farthest of it: no nose and no chest
	    come through beside the arm. What must not be seen of it is made unseen (`bare`) and seen again when it is put away.
	  * THE HAND BELONGS TO ITS FOREARM. The fingers go on where the forearm points and bend toward what they want no farther than a wrist
	    bends; the palm is turned to it no farther than a forearm turns. (The skin of these bodies is one piece: a wrist that is turned too
	    far is wrung like a cloth.)
	  * IT MOVES AS ONE THAT SEARCHES (`feel`): a quick dart, the fingers wide; it stops, and they shut; a wait; another way. Never to and
	    fro.

	  * THE EARTH OPENS (`breach`): cracks run over the wall, a black hole breaks open in it, no greater than what comes through; and
	    when that is gone the hole falls shut.

	Whose arm it is (`side`) follows from where the living one is: the palm of a hand that is stretched out looks to the body's own middle,
	so he is to have the palm, and not the back of the hand, before his eyes.

	    local a = Arms.new(w, "dead_buried", mouth, out, eye)      -- behind the skin; nothing is seen yet
	    a.deep = 0.1                                               -- (every picture) its shoulder so far behind the skin
	    Arms.place(a)
	    Arms.feel(a, a.side, dt, flame)
	    Arms.away(w, a)                                            -- (r:always)

	    local b = Arms.breach(w, hit.at, hit.normal)               -- shut: nothing is seen of it
	    Arms.widen(b, 1, 1)                                        -- as wide as an arm, the cracks as long as they get
	    Arms.shut(b)                                               -- (r:always)

	Location: ReplicatedStorage.Shared.Fear.Arms (used by Frights/Hand, BothWalls, Shoulder, Cell)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)

local Arms = {}

type Grope = {
	at: Vector3, -- its wrist from its shoulder, just now
	v: Vector3,
	goal: Vector3, -- off the straight line to what it wants
	left: number, -- seconds until the next dart
	shuts: number, -- and until its fingers shut
	grip: number,
}

export type Arm = {
	s: any, -- the body behind it (Fear/Shades)
	side: string, -- "Right", "Left": the arm that comes first
	mouth: Vector3, -- where it comes out: a point on the skin of the earth
	out: Vector3, -- straight out of it
	spine: Vector3, -- which way its back goes up (for one behind a wall: up)
	turn: number, -- degrees from where its chest looks to where the arm goes
	deep: number, -- studs its shoulder is behind the skin (below 0: it has come out so far)
	come: number, -- 0: an arm; 1: its shoulders stand before the wall, both of them, and its face with them
	bow: number, -- how far it bends out of the wall then
	faces: Vector3?, -- and whither its chest looks then (a level direction; nil: `OUT` degrees to the side where he is)
	hands: { [string]: Grope },
	k: number, -- the length of its arms as it came
	unseen: { [BasePart]: number },
	random: Random,
}

local TURN = 56 -- the line from the middle of a body to its shoulder joint lies so many degrees to the side of straight ahead
local OUT = 34 -- the same for one that has come out: turned to him, not quite
local BOW = 58 -- (bent so far its hips are still in the earth when its shoulders are three quarters of a stud before the wall)
local BEND = 44 -- degrees a wrist bends
local TWIST = 60 -- and a forearm turns its palm
local WIDE = 74 -- an arm does not go farther aside from its hole than so
local LONG = 0.975 -- of the whole length of an arm: never quite straight

local function other(side: string): string
	return if side == "Right" then "Left" else "Right"
end

local function sign(side: string): number
	return if side == "Right" then 1 else -1
end

-- The shoulder of `side` in the space of the body's root, as it stands just now.
local function shoulderOf(s: any, side: string): Vector3
	if s.rig then
		return (ClipPlayer.chest(s.rig, s.pose) * s.rig.a0[side .. "UpperArm"]).Position
	end
	return Vector3.new(0.6 * sign(side), 4.6 - s.sole, -0.4) -- (a body that is only told where it is: the tests)
end

-- Its upper arm and its forearm, in studs.
local function bones(s: any, side: string): (number, number)
	if s.rig then
		local a0, a1 = s.rig.a0, s.rig.a1
		return (a0[side .. "LowerArm"].Position - a1[side .. "UpperArm"].Position).Magnitude, (a0[side .. "Hand"].Position - a1[side .. "LowerArm"].Position).Magnitude
	end
	return 0.8, 0.85
end

-- `v` as the shortest turn from `a` to `b` carries it.
local function carried(a: Vector3, b: Vector3, v: Vector3): Vector3
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		return v
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(a:Dot(b), -1, 1))):VectorToWorldSpace(v)
end

-- From direction `a` toward direction `b`, no farther than `most` degrees.
local function toward(a: Vector3, b: Vector3, most: number): Vector3
	local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
	local axis = a:Cross(b)
	if angle < 1e-3 or axis.Magnitude < 1e-5 then
		return a
	end
	return CFrame.fromAxisAngle(axis.Unit, math.min(angle, math.rad(most))):VectorToWorldSpace(a)
end

-- Slow, quick, slow.
function Arms.smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Which of its arms shows its palm to somebody at `eye`, if it comes straight out of the skin at `mouth`.
function Arms.side(mouth: Vector3, out: Vector3, spine: Vector3, eye: Vector3): string
	return if out:Cross(spine):Dot(eye - mouth) < 0 then "Right" else "Left"
end

--==========================================================================
-- THE ONE IT BELONGS TO
--==========================================================================
-- Puts the body where `deep` and `come` say.
function Arms.place(a: Arm)
	local s = a.s
	local come = Arms.smooth(a.come)
	local turn = math.rad(a.turn + (OUT - a.turn) * come)
	local face = a.out * math.cos(turn) - a.out:Cross(a.spine) * sign(a.side) * math.sin(turn)
	if a.faces then
		face = face:Lerp(a.faces, come)
		face = (face - a.spine * face:Dot(a.spine)).Unit
	end
	local stands = CFrame.fromMatrix(Vector3.zero, face:Cross(a.spine), a.spine)
	local lead = shoulderOf(s, a.side)
	local from = lead:Lerp((lead + shoulderOf(s, other(a.side))) / 2, come)
	s.bow = a.bow * come
	s.stare = math.clamp(come * 4, 0, 1)
	s.real = stands + (a.mouth - a.out * a.deep - stands:VectorToWorldSpace(from))
end

--[[
	A body named `name` behind the skin at `mouth`, `out` the way out of it; nil: there is none free. `eye`: whom it is for. `spine`:
	which way its back goes (nil: up; for one under the ground: level). `side`: which arm (nil: the one that shows him its palm).
]]
function Arms.new(w: any, name: string, mouth: Vector3, out: Vector3, eye: Vector3, spine: Vector3?, side: string?): Arm?
	local s = w.shades.body(name)
	if not s then
		return nil
	end
	local back = spine or Vector3.yAxis
	local straight = out - back * out:Dot(back)
	straight = if straight.Magnitude > 0.05 then straight.Unit else back:Cross(Vector3.xAxis).Unit
	w.shades.put(s, mouth - straight * 2 - Vector3.new(0, 4.6, 0), mouth, "undead_shambler", 2)
	s.looks = false
	local a: Arm = {
		s = s,
		side = side or Arms.side(mouth, straight, back, eye),
		mouth = mouth,
		out = straight,
		spine = back,
		turn = TURN,
		deep = 1.9,
		come = 0,
		bow = BOW,
		faces = nil,
		hands = {},
		k = s.k,
		unseen = {},
		random = w.random,
	}
	-- (Walkers.lead lets no arm go farther than 94 of a hundred: these reach for something)
	s.k = a.k * 1.04
	Arms.place(a)
	Arms.lead(a, a.side, mouth - straight * 1.1, eye, 0.4)
	return a
end

-- What of the body is not to be seen: all but the parts whose names begin with one of `keep` (nil: everything is seen again).
function Arms.bare(a: Arm, keep: { string }?)
	for part, was in a.unseen do
		part.Transparency = was
	end
	table.clear(a.unseen)
	if not (keep and a.s.model) then
		return
	end
	for _, part in a.s.model:GetChildren() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local stays = false
			for _, name in keep do
				stays = stays or string.sub(part.Name, 1, #name) == name
			end
			if not stays then
				a.unseen[part] = part.Transparency
				part.Transparency = 1
			end
		end
	end
end

-- It goes back to where such bodies wait, whole again.
function Arms.away(w: any, a: Arm)
	Arms.bare(a, nil)
	a.s.k = a.k
	if a.s.used then
		w.shades.away(a.s)
	end
end

--==========================================================================
-- ITS HANDS
--==========================================================================
--[[
	Leads one of its hands: the wrist to `wrist`, the fingers and the palm to `want` as far as an arm lets them; `grip`: -1 the fingers
	spread .. 1 a fist. `pole`: where the elbow hangs (nil: down, and a little out).
]]
function Arms.lead(a: Arm, side: string, wrist: Vector3, want: Vector3, grip: number, pole: Vector3?)
	local s = a.s
	local root: CFrame = s.real or s.at
	local shoulder = root:PointToWorldSpace(shoulderOf(s, side))
	local long, fore = bones(s, side)
	local way = wrist - shoulder
	local far = math.clamp(way.Magnitude, math.abs(long - fore) + 0.05, (long + fore) * LONG)
	way = if way.Magnitude > 1e-3 then way.Unit else a.out
	-- the elbow: on the circle where both bones meet, on the side it hangs to
	local hang = pole or (Vector3.new(0, -1, 0) + root.RightVector * sign(side) * 0.45)
	hang -= way * hang:Dot(way)
	hang = if hang.Magnitude > 1e-3 then hang.Unit else -root.UpVector
	local along = (long * long - fore * fore + far * far) / (2 * far)
	local elbow = shoulder + way * along + hang * math.sqrt(math.max(0, long * long - along * along))
	local hand = shoulder + way * far
	local arm = (hand - elbow).Unit
	-- the fingers go on where the forearm points, and bend toward what they want
	local to = want - hand
	to = if to.Magnitude > 0.05 then to.Unit else arm
	local fingers = toward(arm, to, BEND)
	-- the palm of a hanging arm looks to the body's own middle; carried up with the arm it looks where it looks without being turned
	local down, upper = -root.UpVector, (elbow - shoulder).Unit
	local palm = carried(arm, fingers, carried(upper, arm, carried(down, upper, root.RightVector * -sign(side))))
	palm = (palm - fingers * palm:Dot(fingers)).Unit
	local wants = to - fingers * to:Dot(fingers)
	if wants.Magnitude > 0.12 then
		palm = toward(palm, wants.Unit, TWIST * math.min(1, wants.Magnitude * 2))
	end
	s.hands[side] = {
		at = hand,
		fingers = fingers,
		palm = palm,
		elbow = root:VectorToObjectSpace(hang), -- (that one is read in the space of the body's root)
		weight = 1,
	}
	s.open = s.open or {}
	s.open[side] = grip
end

-- Lets a hand go: it hangs again as the body carries it.
function Arms.drop(a: Arm, side: string)
	a.hands[side] = nil
	a.s.hands[side] = nil
	if a.s.open then
		a.s.open[side] = nil
	end
end

-- Where its shoulder is.
function Arms.shoulder(a: Arm, side: string): Vector3
	return ((a.s.real or a.s.at) :: CFrame):PointToWorldSpace(shoulderOf(a.s, side))
end

-- Its search begins where this hand is just now (and not behind the skin): for one that was led before.
function Arms.here(a: Arm, side: string)
	local hand = a.s.hands[side]
	if hand then
		a.hands[side] = { at = hand.at - Arms.shoulder(a, side), v = Vector3.zero, goal = Vector3.zero, left = 0, shuts = 0, grip = -0.7 }
	end
end

--[[
	One picture of a hand that searches: it wants to be at `want` and does not come so far. `keep`: no nearer than so many studs to the
	line that stands upright through `from` (him); `eager` 0..1: how hard it tries. Answers true at the moment its fingers shut.
]]
function Arms.feel(a: Arm, side: string, dt: number, want: Vector3, from: Vector3?, keep: number?, eager: number?): boolean
	local random, hard = a.random, eager or 0.5
	local shoulder = Arms.shoulder(a, side)
	local long, fore = bones(a.s, side)
	local whole = long + fore
	local g = a.hands[side]
	if not g then
		g = { at = a.out * -0.6, v = Vector3.zero, goal = Vector3.zero, left = 0, shuts = 0, grip = -0.7 }
		a.hands[side] = g
	end
	local shut = false
	g.left -= dt
	g.shuts -= dt
	if g.left <= 0 then
		-- another way
		local d = 0.62 - 0.2 * hard
		g.goal = Vector3.new(random:NextNumber(-d, d), random:NextNumber(-d, d) * 0.8, random:NextNumber(-d, d))
		g.shuts = random:NextNumber(0.13, 0.2)
		g.left = g.shuts + random:NextNumber(0.14, 0.62 - 0.36 * hard)
		g.grip = -0.95
	elseif g.shuts <= 0 and g.grip < 0 then
		g.grip = random:NextNumber(0.35, 0.8)
		shut = true
	end
	-- (both hands go past his flame, one on either side of it: between them its face is seen)
	want += (a.s.real or a.s.at).RightVector * sign(side) * 0.9 * a.come - Vector3.new(0, 0.5 * a.come, 0)
	local way = want - shoulder
	-- (one that is dragged in goes in by the hole, and not through the wall beside it)
	way = toward(a.out, if way.Magnitude > 0.05 then way.Unit else a.out, WIDE - 12 * a.come - 44 * math.clamp(a.deep / 0.9, 0, 1))
	local target = way * whole * (0.86 + 0.1 * hard) + g.goal
	if target.Magnitude > whole * LONG then
		target = target.Unit * whole * LONG
	end
	if from and keep then
		-- it gives way: never into him
		local off = (shoulder + target - from) * Vector3.new(1, 0, 1)
		if off.Magnitude < keep and off.Magnitude > 1e-3 then
			target += off.Unit * (keep - off.Magnitude)
		end
	end
	-- (a spring without a swing: quick off, soft in)
	local q = 15 + 9 * hard
	local e = math.exp(-q * dt)
	local d = g.at - target
	local k = (g.v + d * q) * dt
	g.v = (g.v - k * q) * e
	g.at = target + (d + k) * e
	Arms.lead(a, side, shoulder + g.at, want, g.grip)
	return shut
end

--==========================================================================
-- THE HOLE IT COMES THROUGH
--==========================================================================
export type Breach = {
	at: CFrame, -- on the skin, its -Z into the wall
	plates: { Part },
	cracks: { Part },
	lie: { CFrame }, -- how each plate lies on the wall
	size: { Vector3 },
	run: { { angle: number, from: number, long: number, wide: number, bend: number } }, -- and each crack (two slivers, the second askew)
}

local DARK = Color3.fromRGB(13, 10, 8)

local function sliver(folder: Instance): Part
	local p = Instance.new("Part")
	p.Name = "Breach"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Ground
	p.Color = DARK
	p.Transparency = 1
	p.Size = Vector3.new(0.05, 0.05, 0.05)
	p.Parent = folder
	return p
end

-- A place in the wall that can open: `at` on its skin, `normal` out of it. It is shut.
function Arms.breach(w: any, at: Vector3, normal: Vector3): Breach
	local random: Random = w.random
	local folder = w.shades.folder()
	local up = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local b: Breach = { at = CFrame.lookAt(at, at - normal, up), plates = {}, cracks = {}, lie = {}, size = {}, run = {} }
	-- three plates that lie across one another make an uneven hole
	for i = 1, 3 do
		b.plates[i] = sliver(folder)
		b.lie[i] = CFrame.new(random:NextNumber(-0.1, 0.1), random:NextNumber(-0.1, 0.1), 0.02 + 0.01 * i) * CFrame.Angles(0, 0, math.rad(i * 58 + random:NextNumber(-14, 14)))
		b.size[i] = Vector3.new(random:NextNumber(1.02, 1.3), random:NextNumber(0.6, 0.8), 0)
	end
	for i = 1, 5 do
		b.cracks[i * 2 - 1], b.cracks[i * 2] = sliver(folder), sliver(folder)
		b.run[i] = {
			angle = i * 72 + random:NextNumber(-26, 26),
			from = random:NextNumber(0.24, 0.36),
			long = random:NextNumber(0.14, 0.4),
			wide = random:NextNumber(0.016, 0.03),
			bend = random:NextNumber(18, 46) * (if random:NextNumber() < 0.5 then -1 else 1),
		}
	end
	return b
end

-- `hole`: 0 shut, 1 as wide as an arm needs it, 2 as half a body does. `cracks` 0..1: how far they have run.
function Arms.widen(b: Breach, hole: number, cracks: number)
	if #b.plates == 0 then
		return -- (it has been shut for good)
	end
	local open = hole > 0.02
	for i, p in b.plates do
		p.Transparency = if open then 0 else 1
		if open then
			p.Size = Vector3.new(b.size[i].X * hole, b.size[i].Y * hole, 0.05)
			p.CFrame = b.at * b.lie[i]
		end
	end
	local far = 1 + 0.3 * math.max(0, hole - 1)
	for i, c in b.run do
		-- (the second piece starts when the first has run)
		local first, second = c.long * far * math.min(1, cracks * 2), c.long * far * 0.8 * math.max(0, cracks * 2 - 1)
		local from = b.at * CFrame.Angles(0, 0, math.rad(c.angle)) * CFrame.new(c.from * hole, 0, 0.02)
		local p, q = b.cracks[i * 2 - 1], b.cracks[i * 2]
		p.Transparency = if first > 0.05 then 0 else 1
		q.Transparency = if second > 0.05 then 0 else 1
		if first > 0.05 then
			p.Size = Vector3.new(first, c.wide, 0.05)
			p.CFrame = from * CFrame.new(first / 2, 0, 0)
		end
		if second > 0.05 then
			q.Size = Vector3.new(second, c.wide * 0.6, 0.05)
			q.CFrame = from * CFrame.new(first - 0.01, 0, 0) * CFrame.Angles(0, 0, math.rad(c.bend)) * CFrame.new(second / 2, 0, 0)
		end
	end
end

function Arms.shut(b: Breach)
	for _, p in b.plates do
		p:Destroy()
	end
	for _, p in b.cracks do
		p:Destroy()
	end
	table.clear(b.plates)
	table.clear(b.cracks)
end

return Arms
