--!strict
--[[
	ViewArms
	What you hold, put exactly where it should be IN YOUR OWN PICTURE (2026-12-29). Your body is not drawn on your own screen
	(configs/View.Body), so on that screen, and only there, a shoulder may be anywhere: it is set to wherever the arm needs it
	for the thing in the hand to be at the wanted place and turn, to the last thousandth. Friends see the true pose.

	  place       the hand's own thing (a sword's hilt): the arm bends as an arm does (its elbow down and out)
	  placeLower  a thing on the forearm (the shield)
	  framed      a board that stands in a corner of the picture, kept clear of what is written on the screen
	  cornered    a thin thing low at the left of it (the torch), at the same spot on every screen
	  Sway        the weight of a thing in the hand: it hangs back when you turn, sinks when you jump, goes with your step

	Both return the seat of the shoulder (in the chest's space) and write the arm's three joints into the pose
	(Client/Controllers/BodyAnimController.viewOffset sets the seat).

	Pure arithmetic: nothing in the world is read or written.

	Location: ReplicatedStorage.Shared.Anim.ViewArms
]]

local ClipPlayer = require(script.Parent.ClipPlayer)

local ViewArms = {}

local IDENTITY = CFrame.new()
local MEASURED = math.tan(math.rad(40)) -- places are written down for a picture 80 degrees high

--[[
	`want` is where the frame `inHand` (given in the hand's own space) is to be, `shoulder` where the shoulder would like to be
	(it is pulled along when the hand goes further than the arm is long), `pole` the way the elbow points: all in the
	chest's space.
]]
function ViewArms.place(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, side: string, inHand: CFrame, want: CFrame, shoulder: Vector3, pole: Vector3): CFrame?
	local upper, lower, hand = side .. "UpperArm", side .. "LowerArm", side .. "Hand"
	local s0, s1 = rig.a0[upper], rig.a1[upper]
	local e0, e1 = rig.a0[lower], rig.a1[lower]
	local w0, w1 = rig.a0[hand], rig.a1[hand]
	if not (s0 and s1 and e0 and e1 and w0 and w1) then
		return nil
	end
	local handAt = want * inHand:Inverse()
	local wrist = (handAt * w1).Position
	-- as far as this arm reaches, a little bent
	local most = ((e0.Position - s1.Position).Magnitude + (w0.Position - e1.Position).Magnitude) * 0.97
	local to = wrist - shoulder
	local far = to.Magnitude
	if far > most then
		shoulder = wrist - to / far * most
	elseif far < most * 0.45 then
		shoulder = wrist - (if far > 1e-3 then to / far else Vector3.new(0, 0, -1)) * most * 0.45
	end
	local seat = CFrame.new(shoulder) * s0.Rotation
	rig.a0[upper] = seat
	ClipPlayer.reach(rig, pose, side, wrist, pole, 1, true)
	local forearm = (ClipPlayer.link(rig, pose, upper) * ClipPlayer.link(rig, pose, lower)).Rotation
	pose[hand] = w0.Rotation:Inverse() * (forearm:Inverse() * handAt.Rotation) * w1.Rotation
	-- whatever is still missing, the shoulder gives
	local got = (ClipPlayer.link(rig, pose, upper) * ClipPlayer.link(rig, pose, lower) * ClipPlayer.link(rig, pose, hand)).Position
	rig.a0[upper] = s0
	return CFrame.new(handAt.Position - got) * seat
end

-- `inLower` is the thing's frame in the forearm's space, `want` where it is to be (the chest's space).
function ViewArms.placeLower(rig: ClipPlayer.Rig, pose: { [string]: CFrame }, side: string, inLower: CFrame, want: CFrame): CFrame?
	local upper, lower, hand = side .. "UpperArm", side .. "LowerArm", side .. "Hand"
	local s0, s1 = rig.a0[upper], rig.a1[upper]
	local e0, e1 = rig.a0[lower], rig.a1[lower]
	if not (s0 and s1 and e0 and e1) then
		return nil
	end
	local lowerAt = want * inLower:Inverse()
	-- the arm straight: the upper arm is turned as the forearm is, and ends where the forearm begins
	pose[lower] = e0.Rotation:Inverse() * e1.Rotation
	pose[upper] = s0.Rotation:Inverse() * lowerAt.Rotation * s1.Rotation
	pose[hand] = IDENTITY
	local seat = s0.Rotation
	rig.a0[upper] = seat
	local got = (ClipPlayer.link(rig, pose, upper) * ClipPlayer.link(rig, pose, lower)).Position
	rig.a0[upper] = s0
	return CFrame.new(lowerAt.Position - got) * seat
end

--==========================================================================
-- The weight of a thing in the hand
--==========================================================================
export type Sway = {
	yaw: number, yawV: number, -- degrees: hanging back in a turn
	pitch: number, pitchV: number,
	roll: number, rollV: number,
	drop: number, dropV: number, -- studs down
	push: number, pushV: number, -- studs toward the eyes
	lastYaw: number?, lastPitch: number?,
	turn: number, nod: number, -- how fast the eyes turn, eased (radians a second)
}

function ViewArms.sway(): Sway
	return {
		yaw = 0, yawV = 0, pitch = 0, pitchV = 0, roll = 0, rollV = 0, drop = 0, dropV = 0, push = 0, pushV = 0,
		lastYaw = nil, lastPitch = nil, turn = 0, nod = 0,
	}
end

export type Going = {
	yaw: number, pitch: number, -- where the eyes look, radians
	aside: number, -- -1 left .. 1 right, by how much of the walk it is
	rise: number, -- studs a second up
	stiff: number, -- how stiffly it is held: 1 a sword, less for something heavy
}

-- a thing knocked (a landing, a blow taken on it): studs or degrees a second, added to what it is doing
function ViewArms.knock(s: Sway, yaw: number, pitch: number, roll: number, drop: number, push: number)
	s.yawV += yaw
	s.pitchV += pitch
	s.rollV += roll
	s.dropV += drop
	s.pushV += push
end

function ViewArms.step(s: Sway, going: Going, dt: number)
	if dt <= 0 then
		return
	end
	dt = math.min(dt, 0.1)
	local wasYaw, wasPitch = s.lastYaw or going.yaw, s.lastPitch or going.pitch
	local turned = (going.yaw - wasYaw + math.pi) % (2 * math.pi) - math.pi
	s.lastYaw, s.lastPitch = going.yaw, going.pitch
	local ease = 1 - math.exp(-dt * 26)
	s.turn += (math.clamp(turned / dt, -9, 9) - s.turn) * ease
	s.nod += (math.clamp((going.pitch - wasPitch) / dt, -7, 7) - s.nod) * ease
	local wantYaw = math.clamp(-s.turn * 2.1, -8, 8)
	local wantPitch = math.clamp(-s.nod * 1.8, -6, 6)
	local wantRoll = math.clamp(-going.aside * 2.4 + s.turn * 0.9, -5, 5)
	local wantDrop = math.clamp(going.rise * 0.0075, -0.13, 0.2)
	local k = 150 * going.stiff
	local c = 2 * math.sqrt(k) * 0.62 -- (it goes a little past, once)
	local left = dt
	while left > 0 do
		local h = math.min(left, 1 / 120)
		s.yawV += ((wantYaw - s.yaw) * k - s.yawV * c) * h
		s.yaw += s.yawV * h
		s.pitchV += ((wantPitch - s.pitch) * k - s.pitchV * c) * h
		s.pitch += s.pitchV * h
		s.rollV += ((wantRoll - s.roll) * k - s.rollV * c) * h
		s.roll += s.rollV * h
		s.dropV += ((wantDrop - s.drop) * k - s.dropV * c) * h
		s.drop += s.dropV * h
		s.pushV += (-s.push * k - s.pushV * c) * h
		s.push += s.pushV * h
		left -= h
	end
end

--[[
	`frame` (in the space of the eyes) as it is carried: turned about the eyes by what it hangs back, its far end a little
	more (`whip`), moved with the step (`phase` 0..1 of a stride, two footfalls; `walk` studs, how far it goes).
]]
function ViewArms.carried(s: Sway, frame: CFrame, phase: number, walk: number, whip: number): CFrame
	local rad = math.rad
	local swing = math.sin(2 * math.pi * phase)
	local bounce = math.cos(4 * math.pi * (phase - 0.07))
	local shift = Vector3.new(walk * swing, -walk * 0.62 * (0.5 + 0.5 * bounce) - s.drop, s.push)
	local about = CFrame.Angles(rad(s.pitch), rad(s.yaw), 0)
	local at = about * (frame.Position + shift)
	local own = CFrame.Angles(rad(s.pitch * whip), rad(s.yaw * whip), rad(s.roll + walk * 14 * swing))
	return CFrame.new(at) * (about * own * frame.Rotation).Rotation
end

--[[
	A board in the lower left corner of the picture (the shield), its middle at `place` in the space of the eyes. Its upper right
	corner is what counts: that of a board of another size (`own`, half its width and height) goes where that of the one it was
	measured with is (`of`), and a picture `fov` degrees high shows it at the same spot as one of 80. It never comes nearer to
	the middle of the picture than `clear` (a share of half the picture's height): there the bag is.
]]
function ViewArms.framed(place: CFrame, of: Vector3, own: Vector3, fov: number, clear: number): CFrame
	local seated = place * CFrame.new(of - own)
	local at = seated * own
	local half = math.tan(math.rad(fov) / 2)
	local wide = half / MEASURED
	local x = math.min(at.X * wide, clear * half * at.Z) -- (ahead is -Z)
	return CFrame.new(x - at.X, at.Y * (wide - 1), 0) * seated
end

--[[
	Something thin that is held low at the side of the picture (the torch of the Pest House). `place` is written down for a picture 80
	degrees high and half as wide again as a square and more (16 to 9); in another it stands at the same share of the height and of the
	width. On a very broad screen it goes no farther out than a fifth more: there the eye would lose it.
]]
local BROAD = 16 / 9
function ViewArms.cornered(place: Vector3, fov: number, aspect: number): Vector3
	local high = math.tan(math.rad(fov) / 2) / MEASURED
	return Vector3.new(place.X * high * math.clamp(aspect / BROAD, 0.72, 1.2), place.Y * high, place.Z)
end

return ViewArms
