--!strict
--[[
	Hands (2026-12-28)
	Puts a hand of a film body (Shared/Anim/Dummy) exactly where it has to be, and closes its fingers: a hand laid on a cheek,
	a loaf that is really held. After Dummy.set, before the frame is drawn.

	A hand is told by three things, in the world: where the middle of its palm is, which way the fingers point, which way the palm
	looks. The bodies are generated ones, whose hands were each built along other axes, so what is a palm and what is a
	finger is worked out from the finger bones, once.

	Location: ReplicatedStorage.Shared.Film.Hands
]]

local Dummy = require(script.Parent.Parent.Anim.Dummy)

local Hands = {}

type Finger = { bone: Bone, axis: Vector3, joint: number, share: number }
type Hand = { palm: CFrame, fingers: { Finger }, now: number }

local FINGERS = { "Index", "Middle", "Ring", "Pinky", "Thumb" }
local SHARE = { Index = 0.88, Middle = 1, Ring = 1.05, Pinky = 1.12, Thumb = 0.5 }
local OPEN, SHUT = { -14, -8, -6 }, { 62, 70, 48 } -- degrees, bone by bone: a flat open hand, a fist

local known: { [Instance]: Hand } = setmetatable({}, { __mode = "k" }) :: any

-- where a bone sits in its hand, as it was built
local function inHand(hand: Instance, b: Instance): CFrame
	if b == hand then
		return CFrame.identity
	end
	return inHand(hand, b.Parent :: Instance) * (b :: Bone).CFrame
end

local function read(body: Dummy.Body, side: string): Hand?
	local part = body.model:FindFirstChild(side .. "Hand")
	if not (part and part:IsA("BasePart")) then
		return nil
	end
	local has = known[part]
	if has then
		return has
	end
	local function bone(name: string): (Bone?, CFrame?)
		local b = part:FindFirstChild(side .. "Hand" .. name, true)
		return if b and b:IsA("Bone") then b else nil, if b and b:IsA("Bone") then inHand(part, b) else nil
	end
	local _, root = bone("Middle1")
	local _, tip = bone("Middle3")
	local _, first = bone("Index1")
	local _, small = bone("Pinky1")
	if not (root and tip and first and small) then
		return nil
	end
	local along = (tip.Position - root.Position).Unit
	local across = (first.Position - small.Position).Unit
	local palm = if side == "Right" then across:Cross(along) else along:Cross(across)
	palm = (palm - along * palm:Dot(along)).Unit
	-- the middle of the palm: a little under the roots of the fingers
	local middle = (first.Position + small.Position) / 2 - along * (tip.Position - root.Position).Magnitude * 0.45
	local y = -along
	local hand: Hand = { palm = CFrame.fromMatrix(middle, y:Cross(palm), y, palm), fingers = {}, now = 0 }
	for _, name in FINGERS do
		local a, at = bone(name .. 1)
		local _, to = bone(name .. 3)
		if a and at and to then
			local way = (to.Position - at.Position).Unit
			local line = way:Cross(palm).Unit
			for i = 1, 3 do
				local b, where = bone(name .. i)
				if b and where then
					table.insert(hand.fingers, { bone = b, axis = where:VectorToObjectSpace(line), joint = i, share = (SHARE :: any)[name] })
				end
			end
		end
	end
	known[part] = hand
	return hand
end

-- Closes a hand: 0 as it was made, 1 a fist, -1 flat and open. `t` gives each finger a small life of its own.
function Hands.curl(body: Dummy.Body, side: string, k: number, t: number?)
	local hand = read(body, side)
	if not hand then
		return
	end
	for i, f in hand.fingers do
		local v = math.clamp(k + (if t then 0.05 * math.noise(t * 0.7, i * 1.7) else 0), -1, 1)
		local range = if v < 0 then OPEN[f.joint] * -v else SHUT[f.joint] * v
		f.bone.Transform = CFrame.fromAxisAngle(f.axis, math.rad(range * f.share))
	end
end

-- The frame of a hand told by where its palm is, where its fingers point, where the palm looks.
function Hands.frame(at: Vector3, fingers: Vector3, palm: Vector3): CFrame
	local y = -fingers.Unit
	local z = (palm - y * palm:Dot(y)).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

-- Where the palm of a hand is now (world), as Hands.frame would say it.
function Hands.palm(body: Dummy.Body, side: string): CFrame?
	local hand = read(body, side)
	local limb = Dummy.limb(body, side .. "Hand")
	return if hand and limb then limb * hand.palm else nil
end

local function between(a: Vector3, b: Vector3): CFrame
	local ua, ub = a.Unit, b.Unit
	local axis = ua:Cross(ub)
	if axis.Magnitude < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(ua:Dot(ub), -1, 1)))
end
local function about(q: CFrame, p: Vector3, f: CFrame): CFrame
	return CFrame.new(p) * q * CFrame.new(-p) * f
end

--[[
	Leads the palm to `want` (a frame of Hands.frame, in the world), as far as `weight` says (0: the arm stays as its pose has
	it). The elbow keeps to the side it was on, or goes toward `pole` (a world direction). An arm that is too short points
	there and stays short.
]]
function Hands.reach(body: Dummy.Body, side: string, want: CFrame, weight: number, pole: Vector3?)
	if weight <= 0.001 then
		return
	end
	local hand = read(body, side)
	local s: any, e: any, w: any = nil, nil, nil
	for _, j in body.joints do
		if j.name == side .. "Shoulder" then
			s = j
		elseif j.name == side .. "Elbow" then
			e = j
		elseif j.name == side .. "Wrist" then
			w = j
		end
	end
	local where = body.where
	if not (hand and s and e and w and where[w.p1]) then
		return
	end
	local root = body.root.CFrame
	local chest, fu, ff, fh = where[s.p0], where[s.p1], where[e.p1], where[w.p1]
	local goal = fh:Lerp(root:ToObjectSpace(want) * hand.palm:Inverse(), math.clamp(weight, 0, 1))
	local S, E, W = (fu * s.c1).Position, (ff * e.c1).Position, (fh * w.c1).Position
	local T = (goal * w.c1).Position
	local L1, L2 = (E - S).Magnitude, (W - E).Magnitude
	local toT = T - S
	local d = math.clamp(toT.Magnitude, math.abs(L1 - L2) + 1e-3, (L1 + L2) * 0.998)
	local dir = toT.Unit
	local along = (L1 * L1 - L2 * L2 + d * d) / (2 * d)
	local h = math.sqrt(math.max(0, L1 * L1 - along * along))
	local toward = if pole then root:VectorToObjectSpace(pole) else E - (S + W) / 2
	local p = toward - dir * toward:Dot(dir)
	if p.Magnitude < 1e-3 then
		p = Vector3.new(0, -1, 0) - dir * -dir.Y
	end
	local E2 = S + dir * along + p.Unit * h
	local q1 = between(E - S, E2 - S)
	local fu2, ff1 = about(q1, S, fu), about(q1, S, ff)
	local W1 = (ff1 * CFrame.new((ff:Inverse() * fh * w.c1).Position)).Position
	local ff2 = about(between(W1 - E2, S + dir * d - E2), E2, ff1)
	-- a living forearm takes half of the hand's turn: a wrist that did it alone would wring the sleeve
	local line = (S + dir * d - E2).Unit
	local rest = ff2 * ff:Inverse() * fh
	local turned = (goal * rest:Inverse()).Rotation
	local axis, angle = turned:ToAxisAngle()
	local twist = 2 * math.atan2((axis * math.sin(angle / 2)):Dot(line), math.cos(angle / 2))
	twist = (twist + math.pi) % (2 * math.pi) - math.pi
	ff2 = about(CFrame.fromAxisAngle(line, twist * 0.5), E2, ff2)
	-- (the hand stays on the end of its arm, whatever was out of reach)
	local wrist = (ff2 * CFrame.new((ff:Inverse() * fh * w.c1).Position)).Position
	local fh2 = goal.Rotation + (wrist - goal.Rotation * w.c1.Position)
	s.motor.C0 = chest:Inverse() * fu2 * s.c1
	e.motor.C0 = fu2:Inverse() * ff2 * e.c1
	w.motor.C0 = ff2:Inverse() * fh2 * w.c1
	where[s.p1], where[e.p1], where[w.p1] = fu2, ff2, fh2
end

return Hands
