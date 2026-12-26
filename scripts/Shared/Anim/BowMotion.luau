--!strict
--[[
	BowMotion (2026-12-26)
	The arms of an archer of one skin (tools/zombie/Cast gives it its bow, its string and its arrow), worked out every frame:

	  walking, waiting   the bow low and slanted before the body, an arrow on the string, the string hardly pulled
	  the windup         the bow comes up, the shoulders turn side-on, the string is drawn to the corner of the jaw, and held
	  the shot           the fingers open, the string snaps straight and trembles, the hand flies back along the neck
	  after it           the hand goes over the shoulder to the quiver, takes an arrow, brings it down onto the string

	Before this the hand stood still at the chest with the string half drawn, the string stayed in the hand after the shot,
	and the next arrow came from nowhere. The one who was cured of being an archer never drew at all.

	The hands are put where they belong in the ROOT's space (ArmIK does the arms) and ride on critically damped springs, so
	nothing starts or stops at once. All of it comes from the body itself: how long its arms are, where its jaw is, where its
	quiver ends.

	In Shared/Anim because two things use it: Client/Controllers/ZombieAnimController in the game and tools/UndeadFilm.

	Location: ReplicatedStorage.Shared.Anim.BowMotion
]]

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Springs = require(script.Parent.Springs)

local BowMotion = {}

type Pose = { [string]: CFrame }

export type Bow = {
	fist: { [string]: CFrame }, -- in each hand's part: the middle of the closed fist (X up the bow, Y away from the wrist)
	shelf: Vector3, -- where the arrow lies, in the left fist's frame
	straight: Vector3, -- the middle of the string when nobody pulls it, in the left hand's part
	rest: Vector3, -- the arrow's rest, in the left hand's part
	quiver: Vector3, -- the ends of the arrows on its back, in the chest
	point: Attachment, -- the string's middle (in the left hand)
	arrow: { BasePart },
	joint: Motor6D,
	turn: number, -- how much more the shoulders turn to stand side-on
	jaw: Vector3, -- from the middle of the head to the string hand at full draw: right, down, forward
	hands: { [string]: Springs.Hand },
	aim: Vector3,
	windup: number,
	t: number?, -- seconds since the windup began; nil: at rest
	shown: boolean,
	loosed: boolean,
}

-- seconds after the shot
local FOLLOW = 0.26 -- the hand stays back where the string left it
local AT_QUIVER = 0.68
local HAS_ARROW = 0.8
local OVER = 1.08 -- past the ear, on its way down
local ON_STRING = 1.46
BowMotion.DONE = 1.7
BowMotion.SHOWN = 0.93 -- the next arrow is seen from here on

local BRACE = 0.62 -- how far behind the bow the string hand rests

local V = Vector3.new

-- A fist at `p` whose line runs along `along`, the wrist on the side of `from` (as tools/zombie/Hold builds them).
local function frame(p: Vector3, along: Vector3, from: Vector3): CFrame
	local x = along.Unit
	local v = p - from
	local y = v - x * v:Dot(x)
	if y.Magnitude < 1e-4 then
		y = V(0, -1, 0) + x * x.Y
	end
	y = y.Unit
	return CFrame.fromMatrix(p, x, y, x:Cross(y))
end

local function find(parent: Instance?, name: string): any
	return parent and parent:FindFirstChild(name)
end

-- Nil when this body has no bow of the new make (or not all of it is here yet).
function BowMotion.new(character: Model, rig: ClipPlayer.Rig): Bow?
	local left, right, chest = find(character, "LeftHand"), find(character, "RightHand"), find(character, "UpperTorso")
	local fistL, fistR, shelf, joint = find(left, "Fist"), find(right, "Fist"), find(left, "ArrowRest"), find(right, "ArrowNock")
	local arrow, wood = find(character, "Nocked"), find(character, "bow_long")
	local tip1, tip2 = wood and wood:FindFirstChild("Tip1", true) :: any, wood and wood:FindFirstChild("Tip2", true) :: any
	if not (fistL and fistR and shelf and joint and arrow and tip1 and tip2 and chest and rig.a0.LeftHand and rig.a0.RightHand and rig.a0.Head) then
		return nil
	end
	local point = find(left, "StringPoint") :: Attachment?
	if not point then
		local made = Instance.new("Attachment")
		made.Name = "StringPoint"
		made.Parent = left
		point = made
	end
	for _, d in wood:GetDescendants() do
		if d:IsA("Beam") then
			d.Attachment1 = point
		end
	end
	local parts: { BasePart } = {}
	for _, d in arrow:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "ArrowCore" then
			table.insert(parts, d)
		end
	end
	-- the ends of the arrows on its back
	local ends, n = Vector3.zero, 0
	local set = find(character, "QuiverSet")
	for _, a in if set then set:GetChildren() else {} do
		if a:IsA("Model") and a.Name == "arrow" then
			ends += (chest.CFrame :: CFrame):PointToObjectSpace(a:GetPivot().Position)
			n += 1
		end
	end
	local spine = ClipPlayer.chest(rig, {})
	local across = (spine * rig.a0.RightUpperArm).Position - (spine * rig.a0.LeftUpperArm).Position
	local head = find(character, "Head")
	local bulk = head:GetAttribute("Bulk") or head.Size
	local function hand(): Springs.Hand
		return { cf = CFrame.new(), vel = Vector3.zero, stiff = 0 }
	end
	return {
		fist = { Left = fistL.CFrame, Right = fistR.CFrame },
		shelf = fistL.CFrame:PointToObjectSpace(shelf.Position),
		straight = (left.CFrame :: CFrame):PointToObjectSpace((tip1.WorldPosition + tip2.WorldPosition) / 2),
		rest = shelf.Position,
		quiver = if n > 0 then ends / n else V(0.45, 0.95, 0.5),
		point = point :: Attachment,
		arrow = parts,
		joint = joint,
		turn = math.clamp(math.rad(40) - math.atan2(across.Z, across.X), 0, math.rad(32)),
		jaw = V(bulk.X * 0.5 + 0.12, bulk.Y * 0.3, bulk.Z * 0.3),
		hands = { Left = hand(), Right = hand() },
		aim = V(0, 0, -1),
		windup = 0.9,
		t = nil,
		shown = true,
		loosed = false,
	}
end

-- The windup has begun: `windup` seconds from now the arrow goes.
function BowMotion.draw(b: Bow, windup: number)
	b.t, b.windup, b.loosed = 0, math.max(0.3, windup), false
end

-- The server says the arrow has gone: not a moment later than that.
function BowMotion.loose(b: Bow)
	local t = b.t
	if t and t < b.windup then
		b.t = b.windup
	end
end

local function step(x: number, from: number, to: number): number
	return Springs.smooth((x - from) / (to - from))
end

--[[
	Both arms, after the legs (the hips are where they will be). `goal`: what it shoots at (world). Changes `pose`; returns
	what the fingers want (ZombieMotion.fingers).
]]
function BowMotion.compose(b: Bow, m: any, rig: ClipPlayer.Rig, pose: Pose, dt: number, root: CFrame, goal: Vector3?): { [string]: number }
	local W = b.windup
	local t = b.t
	if t then
		t += dt
		b.t = if t > W + BowMotion.DONE then nil else t
	end
	local since = if t then t - W else -math.huge -- seconds since the shot
	local up = if t then step(t, 0, W * 0.4) * (1 - step(since, FOLLOW, FOLLOW + 0.6)) else 0
	local tall: number = m.tall

	-- side-on to what it shoots at; the head keeps looking there
	if up > 0 and b.turn > 0 then
		local turn = b.turn * up
		pose.UpperTorso = (pose.UpperTorso or CFrame.identity) * CFrame.Angles(0, -turn, 0)
		pose.Head = CFrame.Angles(0, turn, 0) * (pose.Head or CFrame.identity)
	end
	local chest = ClipPlayer.chest(rig, pose)
	local bulk = m.bulk.Head
	local head = (chest * ClipPlayer.link(rig, pose, "Head") * (if bulk then bulk.frame.Position else Vector3.zero)) :: Vector3
	local shoulderL, shoulderR = (chest * rig.a0.LeftUpperArm).Position, (chest * rig.a0.RightUpperArm).Position

	-- which way: at you, as far up or down and to the side as a standing archer can turn
	local want = V(0, 0, -1)
	if goal then
		local to = root:PointToObjectSpace(goal) - head
		if to.Z < -1 then
			local far = math.sqrt(to.X * to.X + to.Z * to.Z)
			local yaw = math.clamp(math.atan2(to.X, -to.Z), -0.4, 0.4)
			local pitch = math.clamp(math.atan2(to.Y, far), -0.6, 0.6)
			want = V(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
		end
	end
	b.aim = (b.aim:Lerp(want, 1 - math.exp(-9 * dt))).Unit
	local d = b.aim
	local side = d:Cross(Vector3.yAxis).Unit
	local over = side:Cross(d).Unit

	-- AIMED: the string hand at the corner of the jaw, the bow as far out as the left arm goes, the arrow between them on the line
	local anchor = head + side * b.jaw.X - over * b.jaw.Y + d * b.jaw.Z
	local fistOut = (b.fist.Left.Position - rig.a1.LeftHand.Position).Magnitude
	local long = (rig.a0.LeftLowerArm.Position - rig.a1.LeftUpperArm.Position).Magnitude + (rig.a0.LeftHand.Position - rig.a1.LeftLowerArm.Position).Magnitude
	local reach = long * 0.975 + fistOut * 0.9
	local limbs = (over + side * 0.14).Unit
	local out, full = anchor + d * 2.2, 2.2
	for _ = 1, 3 do
		local off = frame(out, limbs, shoulderL):VectorToWorldSpace(b.shelf)
		local v = anchor - off - shoulderL
		local along = v:Dot(d)
		local disc = along * along - (v:Dot(v) - reach * reach)
		full = math.clamp(if disc > 0 then math.sqrt(disc) - along else 1.6, 1.2, 2.72)
		out = anchor + d * full - off
	end

	-- AT REST: low, slanted across the body, the arrow pointing at the ground some way off
	local slant = V(0.6, 0.8, -0.08).Unit
	local down = V(-0.52, -0.3, -0.78)
	down = (down - slant * down:Dot(slant)).Unit
	local low = shoulderL + V(0.5, -1.12, -0.92) * (long / 1.75)

	local place = low:Lerp(out, up)
	local line = slant:Lerp(limbs, up).Unit
	local way = down:Lerp(d, up)
	way = (way - line * way:Dot(line)).Unit
	local pull = BRACE
	if t and since < 0 then
		local k = step(t, W * 0.3, W * 0.82)
		-- held: the arm creeps on, and begins to shake
		local held = math.clamp((t - W * 0.8) / (W * 0.2 + 0.01), 0, 1)
		pull = BRACE + (full - BRACE) * k + 0.035 * held + 0.008 * held * math.sin(t * 47)
	elseif t and since < FOLLOW then
		pull = full
	end
	if t and since >= 0 and since < 0.35 then
		-- the bow, let go, jumps forward in the hand and its upper end dips
		local kick = math.sin(math.clamp(since / 0.35, 0, 1) * math.pi) * (1 - since / 0.35)
		place += d * 0.09 * kick
		line = (line + d * 0.3 * kick).Unit
	end
	local bowFist = frame(place, line, shoulderL)
	local shelf = bowFist * b.shelf
	local string = shelf - way * pull

	-- THE STRING HAND
	local at, free, pole = string, 0, V(0.9, -0.6, 0.5):Lerp(V(1, 0.12, 0.85), up)
	if t and since >= 0 then
		local back = anchor - d * 0.34 + side * 0.1 - over * 0.03
		local q = chest * b.quiver
		local taking = V(math.max(q.X, 0.3 * tall), q.Y + 0.1, math.max(q.Z, 0.28 * tall))
		local past = shoulderR + V(0.34, 0.62, -0.42) * tall
		local high, wide = V(0.7, 0.9, -0.45), V(1, 0.1, 0.1)
		if since < FOLLOW then
			at, free, pole = back, 0.35, V(1, 0.12, 0.85)
		elseif since < HAS_ARROW then
			local k = step(since, FOLLOW, AT_QUIVER)
			-- round the outside of the shoulder, not through the neck
			at = back:Lerp(taking, k) + V(0.3, 0.22, 0) * tall * math.sin(k * math.pi)
			free, pole = 0.35 + 0.65 * k, V(1, 0.12, 0.85):Lerp(high, k)
		elseif since < OVER then
			local k = step(since, HAS_ARROW, OVER)
			at = taking:Lerp(past, k) + V(0.12, 0.3, 0) * tall * math.sin(k * math.pi)
			free, pole = 1 - 0.2 * k, high:Lerp(wide, k)
		elseif since < ON_STRING then
			local k = step(since, OVER, ON_STRING)
			at = past:Lerp(string, k)
			free, pole = 0.8 * (1 - k), wide:Lerp(pole, k)
		end
	end

	local stiffL = if not t then 13 elseif since < 0 then 22 elseif since < FOLLOW then 34 else 13
	local stiffR = if not t then 15 elseif since < 0 then 24 elseif since < 0.12 then 70 elseif since < FOLLOW then 26 else 20
	for name, h in b.hands do
		local isLeft = name == "Left"
		local target = if isLeft then bowFist else frame(at, line, at - way)
		if h.stiff == 0 or dt > 0.4 then
			h.cf, h.vel = target, Vector3.zero -- the first time it is seen
		end
		h.stiff = if isLeft then stiffL else stiffR
		Springs.carry(h, target, dt)
		local bend = if isLeft then V(-0.85, -0.75, 0.25):Lerp(V(-0.9, -0.7, 0.1), up) else pole
		local handName = name .. "Hand"
		ArmIK.solve(rig, pose, name, chest:Inverse() * h.cf * b.fist[name]:Inverse(), (chest:VectorToObjectSpace(bend)), 0.5)
		if not isLeft and free > 0 then
			-- away from the string the wrist is the forearm's
			pose[handName] = (pose[handName] or CFrame.identity):Lerp(CFrame.identity, free)
		end
	end

	if t and since >= 0 and not b.loosed then
		b.loosed = true
		m.springs.kx.v += 14 -- the shot goes through the chest
	end
	if t and since >= 0 and since < HAS_ARROW then
		return { Right = if since < FOLLOW + 0.1 then -0.7 elseif since < AT_QUIVER then -0.3 else 0.25 }
	end
	return {}
end

--[[
	The string and the arrow, for wherever the two hands are in `pose` by now. Call it after the last change to the pose.
]]
function BowMotion.thread(b: Bow, rig: ClipPlayer.Rig, pose: Pose)
	local t = b.t
	local since = if t then t - b.windup else -math.huge
	local left, right = ClipPlayer.hand(rig, pose, "Left"), ClipPlayer.hand(rig, pose, "Right")
	local fingers = right * b.fist.Right.Position
	local held = if since < 0 then 1 else step(since, ON_STRING - 0.04, ON_STRING + 0.1)
	local free = b.straight
	if since >= 0 and since < 0.6 then
		-- it trembles on both sides of where it comes to rest
		free += Vector3.new(0, 1, 0) * 0.07 * math.exp(-since * 9) * math.sin(since * 95)
	end
	b.point.Position = free:Lerp(left:PointToObjectSpace(fingers), held)

	local there = since < 0 or since > BowMotion.SHOWN
	if there ~= b.shown then
		b.shown = there
		for _, p in b.arrow do
			p.LocalTransparencyModifier = if there then 0 else 1
		end
	end
	local rest = left * b.rest
	if there and (rest - fingers).Magnitude > 0.1 then
		local aim = CFrame.lookAt(fingers, rest)
		b.joint.Transform = (right * b.joint.C0):Inverse() * CFrame.fromMatrix(fingers, aim.LookVector, aim.UpVector)
	end
end

-- It falls: the arrow is gone from the string, and the string is straight.
function BowMotion.drop(b: Bow)
	b.t = nil
	b.point.Position = b.straight
	if b.shown then
		b.shown = false
		for _, p in b.arrow do
			p.LocalTransparencyModifier = 1
		end
	end
end

return BowMotion
