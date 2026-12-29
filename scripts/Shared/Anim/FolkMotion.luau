--!strict
--[[
	FolkMotion (2026-12-25)
	The people of the lobby at what they do. Client/Controllers/FolkController hands every body tagged TLK_Folk over to this
	module each frame; the attribute `Work` says which of these it is:

	  guard    a spear stood on the ground beside him, the other thumb in his belt     watch   a sword on his shoulder
	  archer   a bow held low, his eyes on the land; now and then a hand over them     cook    a ladle round and round the pot
	  merchant hands on the counter, over the goods, at the beard                      pray    hands together, the head down
	  groom    a cloth round and round a saddle                                        smith   a hammer on the anvil
	  tell     an old man standing, who speaks with his hands (`Talking`)
	  fallen   an old man down on the earth: he sits as he sank there, one leg out before him, an arm over the other knee, the
	           other hand on the ground, and looks at the ground (2026-12-28, the Veteran). He lifts his eyes to whoever
	           comes, slowly, and lets them fall again; when he speaks his head comes up halfway and one hand says a little

	WHAT THEY ALL HAVE. The weight goes from one leg to the other every ten seconds or so, and the hips and the back go with
	it; they breathe; they look about. When a player comes near, the head comes up and finds them, there is a nod, most have
	something for them (a hand on the chest, a hand held out), and then they go back to their work, with a glance now and then.

	HOW. Nothing is a clip. Hips, back and head are said outright, a hand is put where it should be (ArmIK) and a spring carries
	it there, so anything can be broken off at any moment. A hand with a tool is said by the TOOL: where the fist is, which way
	the business end points, where the forearm comes from; `Axis` (which way the tool runs, in the hand's own space) and `Fist`
	(where in the hand it is held) turn that into a hand.

	SPACES. "Root space": the body's HumanoidRootPart, X his right, Y up, -Z the way he faces; the floor is at -Sole. What he
	works on is at `Spot` (root space). tools/PlacePeople writes these attributes, and stands each of them in the lobby already
	in his pose, so they can be seen and moved by hand in Studio.

	Location: ReplicatedStorage.Shared.Anim.FolkMotion. Pure: it writes into the `pose` table it is given.
]]

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Springs = require(script.Parent.Springs)

local FolkMotion = {}

local ease, carry, smooth, palmed = Springs.ease, Springs.carry, Springs.smooth, Springs.hand

type Pose = { [string]: CFrame }
type Num = Springs.Num

export type Folk = {
	model: Model,
	work: string,
	sole: number,
	spot: Vector3,
	axis: Vector3, -- the tool's business end, in the right (or the bow: the left) hand's space
	fist: Vector3,
	long: number, -- from the fist to the business end
	butt: number, -- from the fist to the other end
	k: number, -- his arm, as a share of a common one: gestures grow with it
	stand: number, -- where the hips are on straight legs (root space)
	thigh: number,
	shin: number,
	shoulder: { [string]: Vector3 },
	half: { [string]: Vector3 },
	hands: { [string]: Springs.Hand },
	t: number,
	seed: number,
	-- the weight
	sway: Num,
	swayTo: number,
	swayIn: number,
	-- the back and the head
	lean: Num,
	twist: Num,
	side: Num,
	yaw: Num,
	pitch: Num,
	roll: Num,
	gaze: Vector2, -- where he is looking when nobody is there (radians: yaw, pitch)
	gazeIn: number,
	-- company
	near: number, -- seconds somebody has been near (0: nobody)
	attend: number, -- seconds left of looking at them
	hail: number, -- seconds since they came; -1 when that is over
	-- the work itself
	act: number,
	kind: number,
	blows: number,
	struck: boolean, -- the hammer landed in this frame
}

local function rad(n: number): number
	return n / 180 * math.pi
end

local function span(t: number, a: number, b: number): number
	return smooth((t - a) / (b - a))
end

-- up from 0 to 1 over a..b, and down again over c..d
local function hump(t: number, a: number, b: number, c: number, d: number): number
	return span(t, a, b) * (1 - span(t, c, d))
end

local function number(model: Model, name: string, or_: number): number
	local v = model:GetAttribute(name)
	return if typeof(v) == "number" then v else or_
end

local function vector(model: Model, name: string, or_: Vector3): Vector3
	local v = model:GetAttribute(name)
	return if typeof(v) == "Vector3" then v else or_
end

-- a joint's Transform that puts the part it moves at `frame` of the part it hangs from
local function put(rig: ClipPlayer.Rig, pose: Pose, part: string, frame: CFrame)
	pose[part] = rig.a0[part]:Inverse() * frame * rig.a1[part]
end

-- the same, but only turned: it stays on its joint
local function turn(rig: ClipPlayer.Rig, pose: Pose, part: string, to: CFrame)
	pose[part] = rig.a0[part].Rotation:Inverse() * to.Rotation * rig.a1[part].Rotation
end

function FolkMotion.new(model: Model, rig: ClipPlayer.Rig, seed: number): Folk?
	if not rig.complete then
		return nil
	end
	local half: { [string]: Vector3 } = {}
	for _, side in { "Right", "Left" } do
		local foot = model:FindFirstChild(side .. "Foot")
		if not (foot and foot:IsA("BasePart")) then
			return nil
		end
		half[side] = foot.Size / 2
	end
	local a0, a1 = rig.a0, rig.a1
	local sole = number(model, "Sole", 2.5)
	local leg = (a0.RightLowerLeg.Position - a1.RightUpperLeg.Position).Magnitude + (a0.RightFoot.Position - a1.RightLowerLeg.Position).Magnitude
	local ankle = -sole + half.Right.Y + a1.RightFoot.Position.Y
	local stand = ankle + leg * 0.985 - a0.RightUpperLeg.Position.Y
	local thigh = (a0.RightLowerLeg.Position - a1.RightUpperLeg.Position).Magnitude
	local shin = (a0.RightFoot.Position - a1.RightLowerLeg.Position).Magnitude
	local arm = (a0.RightLowerArm.Position - a1.RightUpperArm.Position).Magnitude + (a0.RightHand.Position - a1.RightLowerArm.Position).Magnitude
	-- the shoulders of an upright body
	local pose: Pose = {}
	put(rig, pose, "LowerTorso", CFrame.new(0, stand, 0))
	turn(rig, pose, "UpperTorso", CFrame.identity)
	local chest = ClipPlayer.chest(rig, pose)
	local shoulder = { Right = chest * a0.RightUpperArm.Position, Left = chest * a0.LeftUpperArm.Position }
	local k = arm / 2.15
	local hands: { [string]: Springs.Hand } = {}
	for side, s in { Right = 1, Left = -1 } :: { [string]: number } do
		hands[side] = { cf = palmed(shoulder[side] + Vector3.new(0.12 * s, -1.9, -0.2) * k, Vector3.new(0, -1, -0.1), Vector3.new(-s, 0, 0)), vel = Vector3.zero, stiff = 8 }
	end
	local work = model:GetAttribute("Work")
	return {
		model = model,
		work = if typeof(work) == "string" then work else "tell",
		sole = sole,
		spot = vector(model, "Spot", Vector3.new(0, 0, -2)),
		axis = vector(model, "Axis", Vector3.new(-1, 0, 0)),
		fist = vector(model, "Fist", Vector3.new(0, -0.25, 0.15)),
		long = number(model, "Long", 1.9),
		butt = number(model, "Butt", 3),
		k = k,
		stand = stand,
		thigh = thigh,
		shin = shin,
		shoulder = shoulder,
		half = half,
		hands = hands,
		t = seed * 5.3,
		seed = seed,
		sway = Springs.num(if seed % 2 < 1 then 1 else -1),
		swayTo = if seed % 2 < 1 then 1 else -1,
		swayIn = 3 + seed % 5,
		lean = Springs.num(),
		twist = Springs.num(),
		side = Springs.num(),
		yaw = Springs.num(),
		pitch = Springs.num(),
		roll = Springs.num(),
		gaze = Vector2.zero,
		gazeIn = 1,
		near = 0,
		attend = 0,
		hail = -1,
		act = seed % 4,
		kind = 1,
		blows = 3,
		struck = false,
	}
end

-- a hand that holds a tool: the fist at `at`, the tool's business end toward `along`, the forearm coming from `forearm`
local function grip(m: Folk, at: Vector3, along: Vector3, forearm: Vector3): CFrame
	local function frame(x: Vector3, y: Vector3): CFrame
		x = x.Unit
		y = (y - x * y:Dot(x)).Unit
		return CFrame.fromMatrix(Vector3.zero, x, y)
	end
	return CFrame.new(at) * frame(along, forearm) * frame(m.axis, Vector3.yAxis):Inverse() * CFrame.new(-m.fist)
end

-- a point by a shoulder: `x` outward, y up, z back, in arms of a common length
local function by(m: Folk, side: string, x: number, y: number, z: number): Vector3
	local s = if side == "Right" then 1 else -1
	return m.shoulder[side] + Vector3.new(x * s, y, z) * m.k
end

local function belt(m: Folk, side: string): CFrame
	local s = if side == "Right" then 1 else -1
	return palmed(by(m, side, -0.22, -1.62, -0.62), Vector3.new(-0.80 * s, -0.45, -0.25), Vector3.new(0, 0.1, 1))
end

local function hanging(m: Folk, side: string): CFrame
	local s = if side == "Right" then 1 else -1
	return palmed(by(m, side, 0.20, -1.86, -0.22), Vector3.new(0.05 * s, -1, -0.16), Vector3.new(-s, 0, 0.1))
end

local function onChest(m: Folk, side: string): CFrame
	local s = if side == "Right" then 1 else -1
	return palmed(by(m, side, -0.95, -0.62, -0.78), Vector3.new(-0.92 * s, 0.32, -0.12), Vector3.new(0, 0, 1))
end

-- a body that sits: where the hips are, and where each foot is (its sole; root space, turned as said), and where the knees point
type Sit = {
	hips: CFrame,
	right: CFrame,
	left: CFrame,
	kneeRight: Vector3,
	kneeLeft: Vector3,
}

type Say = {
	right: CFrame,
	left: CFrame,
	stiff: number?,
	elbowRight: Vector3?, -- where the elbows point (root space); out, down and back when nothing is said
	elbowLeft: Vector3?,
	lean: number?, -- degrees forward
	twist: number?, -- degrees to his left
	look: Vector2?, -- the middle of where he looks (degrees: yaw to his left, pitch up)
	about: Vector2?, -- how far to each side of it
	wide: number?, -- half the stance
	front: number?, -- how far one foot is before the other
	still: number?, -- 0..1: how little he shifts about
	sit: Sit?, -- down on the ground (nothing of the standing body is used)
	slow: number?, -- how slowly the head goes where it looks (1: as the others)
	nod: boolean?, -- false: no nod for whoever comes
}

local WORK: { [string]: (m: Folk, dt: number) -> Say } = {}

function WORK.guard(m: Folk, _dt: number): Say
	local at = by(m, "Right", 0.42, 0, -0.62)
	local fist = Vector3.new(at.X, -m.sole + m.butt + 0.02, at.Z)
	-- now and then the spear is lifted a hand and set down again
	local lift = 0.22 * hump(m.act, 9, 9.35, 9.45, 9.65)
	if m.act > 17 + m.seed % 5 then
		m.act = 0
	end
	local salute = hump(m.hail, 0.35, 0.8, 2.1, 2.7)
	return {
		right = grip(m, fist + Vector3.new(0, lift, 0), Vector3.new(0.02, 1, 0.03), Vector3.new(0.25, -0.75, 0.6)),
		left = if salute > 0.5 then onChest(m, "Left") else belt(m, "Left"),
		stiff = 9,
		elbowRight = Vector3.new(0.7, -0.7, 0.4),
		look = Vector2.new(0, -2),
		about = Vector2.new(42, 5),
		wide = 0.50,
		front = 0.16,
	}
end

function WORK.watch(m: Folk, _dt: number): Say
	return {
		right = grip(m, by(m, "Right", 0.20, -0.42, -0.98), Vector3.new(0.10, 0.62, 0.78), Vector3.new(0.10, -0.80, 0.55)),
		left = palmed(by(m, "Left", -0.10, -1.02, -1.18), Vector3.new(0.62, 0.08, -0.78), Vector3.new(0.7, -0.35, 0.5)),
		stiff = 8,
		look = Vector2.new(0, 0),
		about = Vector2.new(55, 6),
		wide = 0.56,
		front = 0.24,
	}
end

function WORK.archer(m: Folk, _dt: number): Say
	if m.act > 16 + m.seed % 6 then
		m.act = 0
		m.gaze = Vector2.new(m.gaze.X, rad(-6))
		m.gazeIn = 5
	end
	local shade = m.act < 4.6 -- a hand over the eyes, and he leans out
	return {
		right = if shade then palmed(by(m, "Right", -0.55, 0.98, -0.95), Vector3.new(-0.94, 0.12, -0.30), Vector3.new(0, -1, 0.15)) else belt(m, "Right"),
		left = grip(m, by(m, "Left", 0.22, -1.22, -0.92), Vector3.new(0, 0.97, -0.22), Vector3.new(0.1, 0.35, 0.9)),
		stiff = 7,
		lean = if shade then 9 else 3,
		look = Vector2.new(0, -7),
		about = Vector2.new(62, 4),
		wide = 0.52,
		front = 0.34,
	}
end

function WORK.cook(m: Folk, _dt: number): Say
	-- round and round; every so often it is lifted, looked at, tasted
	local cycle = 21 + m.seed % 5
	if m.act > cycle then
		m.act = 0
	end
	local taste = hump(m.act, 15, 16.2, 18.6, 19.6)
	local a = m.t * 1.9
	local slow = 0.75 + 0.25 * math.sin(m.t * 0.5)
	local bowl = m.spot + Vector3.new(0.42 * slow * math.cos(a), -0.72 + 0.03 * math.sin(a * 2), 0.42 * slow * math.sin(a))
	local fist = m.spot + Vector3.new(0.30 + 0.20 * slow * math.cos(a), 0, 1.02 + 0.20 * slow * math.sin(a))
	local flat = Vector3.new(bowl.X - fist.X, 0, bowl.Z - fist.Z).Magnitude
	fist = Vector3.new(fist.X, bowl.Y + math.sqrt(math.max(0.2, m.long * m.long - flat * flat)), fist.Z)
	local along = bowl - fist
	local forearm = Vector3.new(0.45, -0.30, 0.85)
	if taste > 0 then
		fist = fist:Lerp(by(m, "Right", -0.10, -0.12, -1.28), taste)
		along = along:Lerp(Vector3.new(-0.62, 0.10, 0.42), taste)
	end
	return {
		right = grip(m, fist, along, forearm),
		left = palmed(by(m, "Left", 0.12, -1.42, 0.02), Vector3.new(0.55, -0.55, -0.62), Vector3.new(0.72, -0.2, 0.6)),
		stiff = 16,
		elbowRight = Vector3.new(1, -0.35, 0.35),
		elbowLeft = Vector3.new(-1, -0.1, 0.7),
		lean = 11 - 8 * taste + 1.6 * math.sin(a),
		twist = 4 * math.cos(a) - 8 * taste,
		look = Vector2.new(0, -34 + 26 * taste),
		about = Vector2.new(5, 3),
		wide = 0.52,
		front = 0.26,
	}
end

function WORK.merchant(m: Folk, _dt: number): Say
	if m.act > 5.5 + (m.seed + m.kind * 1.7) % 4 then
		m.act = 0
		m.kind = m.kind % 4 + 1
	end
	local c = m.spot
	local right = palmed(c + Vector3.new(0.75, 0.18, 0.12), Vector3.new(-0.12, -0.06, -1), Vector3.new(0, -1, 0))
	local left = palmed(c + Vector3.new(-0.80, 0.18, 0.12), Vector3.new(0.12, -0.06, -1), Vector3.new(0, -1, 0))
	local look, lean = Vector2.new(0, -12), 13
	if m.near > 0 and m.hail >= 0 and m.hail < 3.2 then
		-- "what will you have?"
		right = palmed(by(m, "Right", 0.02, -0.78, -1.62), Vector3.new(0.18, 0.10, -1), Vector3.new(-0.30, 0.95, 0))
	elseif m.kind == 2 then
		-- over the goods, from one to the next, a touch on each
		local u = smooth((m.act - 0.6) / 3.6)
		local touch = 0.12 * math.abs(math.sin(m.act * 3.1))
		right = palmed(c + Vector3.new(1.0 - 1.5 * u, 0.30 + touch, -0.45), Vector3.new(-0.25, -0.55, -0.8), Vector3.new(-0.1, -0.85, 0.5))
		look = Vector2.new(-24 + 40 * u, -36)
		lean = 17
	elseif m.kind == 4 then
		-- a hand at the beard
		right = palmed(by(m, "Right", -0.92, 0.18 + 0.05 * math.sin(m.act * 4), -0.98), Vector3.new(-0.50, 0.80, 0.10), Vector3.new(-0.25, 0.1, 1))
		look = Vector2.new(12, 2)
		lean = 6
	end
	return {
		right = right,
		left = left,
		stiff = 8,
		lean = lean,
		look = look,
		about = Vector2.new(26, 5),
		wide = 0.50,
		front = 0.12,
	}
end

function WORK.pray(m: Folk, _dt: number): Say
	local bless = m.hail
	local slow = math.sin(m.t * 0.7)
	local x, y = 0.06 * m.k, m.shoulder.Right.Y - (0.62 - 0.03 * slow) * m.k
	local z = m.shoulder.Right.Z - 1.02 * m.k
	local right = palmed(Vector3.new(x, y, z), Vector3.new(-0.10, 0.86, -0.42), Vector3.new(-1, 0, 0))
	local left = palmed(Vector3.new(-x, y, z), Vector3.new(0.10, 0.86, -0.42), Vector3.new(1, 0, 0))
	local up = hump(bless, 0.7, 1.4, 4.2, 5.0)
	if up > 0 then
		-- the sign of the star over whoever has come: up, down, and across
		local at = by(m, "Right", -0.45, 0.10, -1.45)
		local down = hump(bless, 1.6, 2.2, 2.5, 3.0)
		local across = hump(bless, 2.9, 3.3, 3.5, 4.0)
		at += Vector3.new(-0.42 * across, 0.28 - 0.62 * down, 0)
		right = palmed(right.Position:Lerp(at, up), Vector3.new(-0.05, 0.95, -0.25), Vector3.new(-1 + up, 0, -up))
	end
	return {
		right = right,
		left = left,
		stiff = 9,
		elbowRight = Vector3.new(0.8, -0.8, 0.1),
		elbowLeft = Vector3.new(-0.8, -0.8, 0.1),
		lean = 9 + 2 * slow - 5 * up,
		look = Vector2.new(0, -30),
		about = Vector2.new(4, 4),
		wide = 0.42,
		still = 0.6,
	}
end

function WORK.groom(m: Folk, _dt: number): Say
	if m.act > 13 then
		m.act = 0
	end
	local rest = hump(m.act, 9.6, 10.2, 12, 12.6) -- the cloth is turned over, he looks at the leather
	local a = m.t * 5.2
	local work = 1 - rest
	return {
		right = palmed(
			m.spot + Vector3.new(0.15 + (0.40 * math.cos(a) + 0.18 * math.sin(m.t * 0.6)) * work, 0.14 + 0.22 * rest, 0.10 + 0.20 * math.sin(a) * work),
			Vector3.new(-0.30, -0.14, -1),
			Vector3.new(0, -1, 0.1)
		),
		left = palmed(m.spot + Vector3.new(-0.72, 0.10, 0.30), Vector3.new(0.35, -0.20, -1), Vector3.new(0, -1, 0.1)),
		stiff = 18,
		elbowRight = Vector3.new(1, -0.4, 0.5),
		lean = 16 - 5 * rest + 2.2 * math.sin(a) * work,
		twist = 3 * math.cos(a) * work,
		look = Vector2.new(0, -36),
		about = Vector2.new(9, 3),
		wide = 0.55,
		front = 0.30,
		still = 0.5,
	}
end

-- One blow: up, a breath at the top, down on the iron, a small rebound.
local RAISE, HANG, STRIKE, REST = 0.52, 0.07, 0.13, 0.34
local LATE = 0.05
local BLOW = RAISE + HANG + STRIKE + REST

function WORK.smith(m: Folk, dt: number): Say
	m.struck = false
	local u = 0 -- 1 up, 0 on the iron
	local pause = m.kind == 2
	if pause then
		-- he turns the work over and looks along it
		if m.act > 2.6 + m.seed % 2 and (m.attend <= 0 or m.act > 6) then
			m.act, m.kind, m.blows = 0, 1, 3 + math.floor((m.t * 7.3) % 4)
		end
	else
		local s = m.act
		local before = s - dt
		local land = RAISE + HANG + STRIKE
		if s < RAISE then
			u = smooth(s / RAISE)
		elseif s < RAISE + HANG then
			u = 1
		elseif s < land then
			local f = (s - RAISE - HANG) / STRIKE
			u = 1 - f * f
		else
			local f = (s - land) / REST
			u = 0.13 * math.sin(math.pi * math.min(1, f * 1.5)) * (1 - f)
		end
		-- (the arm runs a little behind what is asked of it: the blow is heard when the hammer is there)
		if before < land + LATE and s >= land + LATE then
			m.struck = true
		end
		if s >= BLOW then
			m.act = 0
			m.blows -= 1
			if m.blows <= 0 then
				m.kind = 2
			end
		end
	end
	local low = m.spot + Vector3.new(0.06, 0.24, m.long)
	local high = by(m, "Right", 0.16, 0.42, -0.62)
	local fist = low:Lerp(high, u) + Vector3.new(0.18, 0.10, -0.22) * math.sin(math.pi * u)
	local angle = rad(-4 + 128 * u) -- the head of the hammer, from out before him to back over the shoulder
	local along = Vector3.new(-0.06 - 0.10 * u, math.sin(angle), -math.cos(angle))
	local forearm = Vector3.new(0.10, math.cos(angle), math.sin(angle))
	local left = palmed(m.spot + Vector3.new(-0.95, 0.24, 0.42), Vector3.new(0.35, -0.30, -1), Vector3.new(0.35, -0.9, 0))
	if pause then
		local see = hump(m.act, 0.3, 0.9, 1.9, 2.5)
		fist = low + Vector3.new(0.30, 0.20, 0.10)
		left = palmed(m.spot + Vector3.new(-0.85, 0.24 + 0.42 * see, 0.45 + 0.1 * see), Vector3.new(0.45, -0.15 + 0.25 * see, -1), Vector3.new(0.9 * see + 0.2, -0.9 + 0.6 * see, 0))
	end
	return {
		right = grip(m, fist, along, forearm),
		left = left,
		stiff = if pause then 9 else 60,
		elbowRight = Vector3.new(0.9, -0.5, 0.5),
		elbowLeft = Vector3.new(-0.9, -0.5, 0.5),
		lean = if pause then 14 else 19 - 13 * u,
		twist = if pause then 4 else 9 - 22 * u,
		look = Vector2.new(6, -34),
		about = Vector2.new(3, 2),
		wide = 0.52,
		front = 0.30,
		still = 0.7,
	}
end

function WORK.tell(m: Folk, _dt: number): Say
	local talking = m.model:GetAttribute("Talking") == true
	local right, left = hanging(m, "Right"), belt(m, "Left")
	local look, lean = Vector2.new(0, -4), 5
	if talking then
		-- one thing after another, each held for a few words
		if m.act > 3.1 then
			m.act = 0
			m.kind = m.kind % 5 + 1
		end
		local beat = 0.05 * math.sin(m.act * 5.2) * (1 - span(m.act, 1.2, 2.2))
		if m.kind == 1 then
			right = palmed(by(m, "Right", 0.10, -0.92 + beat, -1.35), Vector3.new(0.25, 0.10, -1), Vector3.new(-0.55, 0.8, 0)) -- a hand held out
		elseif m.kind == 2 then
			right = onChest(m, "Right")
		elseif m.kind == 3 then
			right = palmed(by(m, "Right", 0.62, -0.42 + beat, -1.30), Vector3.new(0.55, 0.16, -0.85), Vector3.new(-0.75, -0.3, 0.3)) -- out there, down the line
		elseif m.kind == 4 then
			right = palmed(by(m, "Right", 0.22, -0.88 + beat, -1.10), Vector3.new(0.45, 0.05, -0.9), Vector3.new(-0.2, 0.98, 0))
			left = palmed(by(m, "Left", 0.22, -0.88 + beat, -1.10), Vector3.new(-0.45, 0.05, -0.9), Vector3.new(0.2, 0.98, 0))
		end
		lean = 7
	elseif m.act > 14 then
		m.act = 0
	elseif m.act > 9 and m.act < 12 then
		right = palmed(by(m, "Right", -0.92, 0.15 + 0.05 * math.sin(m.act * 4), -0.95), Vector3.new(-0.50, 0.80, 0.10), Vector3.new(-0.25, 0.1, 1)) -- the chin
	end
	return {
		right = right,
		left = left,
		stiff = 7,
		lean = lean,
		look = look,
		about = Vector2.new(38, 6),
		wide = 0.46,
		front = 0.14,
	}
end

function WORK.fallen(m: Folk, _dt: number): Say
	local talking = m.model:GetAttribute("Talking") == true
	local k, floor = m.k, -m.sole
	local long = m.thigh + m.shin
	-- he breathes with his whole back, and now and then a long breath goes out of him
	if m.act > 19 + m.seed % 5 and not talking then
		m.act = 0
		m.kind = 1
	end
	local sigh = hump(m.act, 11, 12.6, 13, 15.2)
	local seat = floor + 0.60 * k
	local hips = CFrame.new(-0.05 * k, seat, 0.30 * k) * CFrame.Angles(rad(9), rad(-5), 0)
	-- the raised knee, the left one: its foot flat on the earth close by; the other leg lies out before him, the foot fallen outward
	local flat = CFrame.new(-0.52 * k, floor, 0.30 * k - long * 0.50) * CFrame.Angles(0, rad(10), 0)
	local out = CFrame.new(0.66 * k, floor + 0.10 * k, 0.30 * k - long * 0.945) * CFrame.Angles(0, rad(-34), 0) * CFrame.Angles(rad(62), 0, 0)
	-- the knee stands about here; the forearm lies across it and the hand hangs from it
	local knee = Vector3.new(-0.60 * k, floor + 0.36 * k + m.shin * 0.93, 0.30 * k - long * 0.33)
	local hangs = 0.03 * math.sin(m.t * 0.9)
	local left = palmed(knee + Vector3.new(0.40 * k, -0.02 * k + hangs, -0.42 * k), Vector3.new(0.42, -0.80, -0.42), Vector3.new(0.25, -0.35, 0.9))
	local right = palmed(Vector3.new(1.16 * k, floor + 0.17 * k, 0.42 * k), Vector3.new(0.45, -0.10, -0.88), Vector3.new(0, -1, 0.1))
	local lean, look, twist = 33 - 7 * sigh, Vector2.new(-7, -52), -5
	local stiff = 5
	if talking then
		if m.act > 3.4 then
			m.act = 0
			m.kind = m.kind % 4 + 1
		end
		local beat = 0.05 * math.sin(m.act * 4.4) * (1 - span(m.act, 1.2, 2.4))
		lean, look = 22, Vector2.new(0, -14)
		if m.kind == 2 then
			-- the hand turns over on the knee: there is nothing in it
			left = palmed(knee + Vector3.new(0.34 * k, 0.24 * k + beat, -0.50 * k), Vector3.new(0.30, 0.05, -1), Vector3.new(-0.1, 0.98, 0.05))
		elseif m.kind == 3 then
			-- out there, down the line
			left = palmed(knee + Vector3.new(-0.10 * k, 0.48 * k + beat, -0.62 * k), Vector3.new(-0.35, 0.22, -0.95), Vector3.new(0.75, -0.3, 0.3))
			look = Vector2.new(26, -6)
		elseif m.kind == 4 then
			look = Vector2.new(-4, -40) -- his eyes go back to the ground by themselves
			lean = 28
		end
		stiff = 6
	end
	return {
		right = right,
		left = left,
		stiff = stiff,
		elbowRight = Vector3.new(0.75, 0.15, 0.75),
		elbowLeft = Vector3.new(-0.85, -0.35, 0.25),
		lean = lean,
		twist = twist,
		look = look,
		about = Vector2.new(5, 4),
		still = 1,
		slow = 0.42,
		nod = false,
		sit = {
			hips = hips,
			right = out,
			left = flat,
			kneeRight = Vector3.new(0.30, 1, -0.10),
			kneeLeft = Vector3.new(-0.12, 1, -0.35),
		},
	}
end

--[[
	One frame. `listener`: the head of the player who is nearest and close, if anyone is (world space). The whole body is put
	into `pose`.
]]
function FolkMotion.compose(m: Folk, rig: ClipPlayer.Rig, pose: Pose, dt: number, root: CFrame, listener: Vector3?)
	dt = math.min(dt, 0.1)
	m.t += dt
	m.act += dt
	local t = m.t
	local talking = m.model:GetAttribute("Talking") == true

	--======================================================================
	-- WHO IS THERE
	--======================================================================
	local seen: Vector2? = nil
	if listener then
		local to = root:PointToObjectSpace(listener) - Vector3.new(0, m.shoulder.Right.Y + 0.75 * m.k, 0)
		local yaw = math.atan2(-to.X, -to.Z)
		if math.abs(yaw) < rad(100) then
			seen = Vector2.new(yaw, math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)))
		end
	end
	if seen then
		if m.near == 0 then
			m.hail, m.attend = 0, 4.2
		end
		m.near += dt
	elseif m.near > 0 then
		m.near = math.max(0, math.min(m.near, 6) - dt) -- (gone for some seconds before it is a new meeting)
	end
	if m.hail >= 0 then
		m.hail += dt
		if m.hail > 6 then
			m.hail = -1
		end
	end
	m.attend -= dt
	if seen and m.attend < -(6 + 3 * math.noise(t * 0.2, m.seed)) then
		m.attend = 1.6 + 0.8 * math.noise(t * 0.3, m.seed + 5)
	end
	if talking then
		m.attend = 1
	end

	local say = (WORK[m.work] or WORK.tell)(m, dt)

	--======================================================================
	-- THE WEIGHT, THE HIPS
	--======================================================================
	local still = say.still or 0
	m.swayIn -= dt
	if m.swayIn <= 0 then
		m.swayTo = -math.sign(m.swayTo) * (0.65 + 0.35 * math.abs(math.noise(t, m.seed)) * 2)
		m.swayIn = 6 + 7 * (0.5 + math.noise(t * 0.37, m.seed + 3))
	end
	local sway = ease(m.sway, m.swayTo * (1 - still * 0.75), 1.9, dt)
	local breath = math.sin(t * 1.45 + m.seed)
	local lean = ease(m.lean, say.lean or 3, if m.work == "smith" then 26 else 6, dt)
	local twist = ease(m.twist, say.twist or 0, if m.work == "smith" then 26 else 5, dt)
	local bend = math.max(0, lean - 6) / 40
	-- standing on one leg the hips go over it and drop a little on the other side
	local sit = say.sit
	local hips = if sit
		then sit.hips
		else CFrame.new(0.13 * sway * m.k, m.stand - 0.035 * math.abs(sway) - 0.012 - 0.10 * bend, 0.02 + 0.42 * bend)
			* CFrame.Angles(rad(-lean * 0.28), rad(twist * 0.35 + 3 * sway), rad(3.2 * sway))
	put(rig, pose, "LowerTorso", hips)

	--======================================================================
	-- THE FEET, where they stand
	--======================================================================
	local wide, front = (say.wide or 0.48) * m.k, (say.front or 0.15)
	for _, side in { "Right", "Left" } do
		local s = if side == "Right" then 1 else -1
		local half = m.half[side]
		local ankle = rig.a1[side .. "Foot"].Position
		if sit then
			local foot = (if side == "Right" then sit.right else sit.left) * CFrame.new(0, half.Y, 0)
			ArmIK.leg(rig, pose, side, hips:ToObjectSpace(foot), hips:VectorToObjectSpace(if side == "Right" then sit.kneeRight else sit.kneeLeft))
			continue
		end
		local ahead = if side == "Left" then -front else front * 0.6
		local out = CFrame.Angles(0, rad(-s * (if side == "Left" then 9 else 17)), 0)
		local foot = CFrame.new(s * wide, -m.sole + half.Y, ahead) * out * CFrame.new(-ankle.X, 0, -ankle.Z)
		ArmIK.leg(rig, pose, side, hips:ToObjectSpace(foot), hips:VectorToObjectSpace(Vector3.new(0.24 * s, 0.05, -1)))
	end

	--======================================================================
	-- THE BACK AND THE HEAD
	--======================================================================
	turn(rig, pose, "UpperTorso", CFrame.Angles(rad(-lean * 0.72 - 0.7 * breath), rad(twist * 0.65 - 2 * sway), 0) * CFrame.Angles(0, 0, rad(-4.6 * sway)))
	local chest = ClipPlayer.chest(rig, pose)

	m.gazeIn -= dt
	local about = say.about or Vector2.new(30, 5)
	if m.gazeIn <= 0 then
		m.gaze = Vector2.new(rad(about.X) * math.clamp(math.noise(t * 1.7, m.seed) * 2.4, -1, 1), rad(about.Y) * math.clamp(math.noise(t * 1.3, m.seed + 8) * 2.4, -1, 1))
		m.gazeIn = 2.2 + 3.4 * (0.5 + math.noise(t * 0.9, m.seed + 11))
	end
	local middle = say.look or Vector2.zero
	local yaw, pitch = rad(middle.X) + m.gaze.X, rad(middle.Y) + m.gaze.Y
	local quick = 4.5
	if seen and m.attend > 0 then
		yaw, pitch = math.clamp(seen.X, rad(-78), rad(78)), math.clamp(seen.Y, rad(-32), rad(34))
		quick = 7
	end
	quick *= say.slow or 1
	if m.hail >= 0 and say.nod ~= false then
		pitch -= rad(13) * hump(m.hail, 0.55, 0.85, 0.9, 1.25) -- the nod
	end
	if talking then
		pitch += rad(3) * math.sin(t * 2.3) + rad(2) * math.sin(t * 3.9)
	end
	ease(m.yaw, yaw, quick, dt)
	ease(m.pitch, pitch, quick, dt)
	ease(m.roll, rad(3) * math.noise(t * 0.21, m.seed + 2) + rad(2) * sway, 3, dt)
	local head = CFrame.Angles(0, m.yaw.x, 0) * CFrame.Angles(m.pitch.x, 0, 0) * CFrame.Angles(0, 0, m.roll.x)
	turn(rig, pose, "Head", chest.Rotation:Inverse() * head)

	--======================================================================
	-- THE HANDS
	--======================================================================
	local inverse = chest:Inverse()
	for _, side in { "Right", "Left" } do
		local s = if side == "Right" then 1 else -1
		local h = m.hands[side]
		h.stiff = say.stiff or 9
		carry(h, if side == "Right" then say.right else say.left, dt)
		-- the tool must be where the work is, however quick: a fast hand is also turned fast
		if h.stiff > 16 then
			h.cf = CFrame.new(h.cf.Position) * h.cf.Rotation:Lerp((if side == "Right" then say.right else say.left).Rotation, 1 - math.exp(-h.stiff * dt))
		end
		local elbow = (if side == "Right" then say.elbowRight else say.elbowLeft) or Vector3.new(0.65 * s, -0.55, 0.6)
		ArmIK.solve(rig, pose, side, inverse * h.cf, (inverse:VectorToWorldSpace(elbow)))
	end
end

-- Everything where it wants to be, at once (a body that has just come into sight; the tool that stands them in the lobby).
function FolkMotion.settle(m: Folk, rig: ClipPlayer.Rig, pose: Pose, root: CFrame)
	for _ = 1, 60 do
		FolkMotion.compose(m, rig, pose, 0.1, root, nil)
	end
end

return FolkMotion
