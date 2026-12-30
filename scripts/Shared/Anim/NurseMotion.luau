--!strict
--[[
	NurseMotion (2026-12-31)
	How the Nurse of the Pest House moves (docs/systems/PestHouse.md). She has no steps and no breath: the whole of her goes, as something
	that hangs, and what makes one's neck cold is what does NOT move. So there is little here, and all of it is slow:

	  SHE GOES   all of her leans a little into the way she goes, about her neck, so that the hem comes after; the falls of the gown and the
	             veils come after that. When she stands, they hang straight again, once, and are still.
	  HER FACE   is turned to whoever is nearest, slowly; when both have stood for a while, it is laid to one side.
	  HER HANDS  lie one over the other. Only when she comes for somebody without fire does she stretch them out.
	  SHE TAKES  she bends over him from the floor up, and both hands come to the two sides of his face.

	THE CLOTH is stiff pieces welded to the body (tools/BuildNurse: every weld is called `Sewn`). `cloth` says where the weld of a piece must
	be just now. What hangs from her head hangs down whatever the head does; it does not stick out behind her when she looks at the floor.

	THE HANDS are not blended from pose to pose (then they arrive nowhere): it is blended WHERE they are, and the arm is worked out anew
	(ArmIK), at every picture.

	Pure arithmetic on tables: nothing in the world is read or written. The numbers: configs/PestHouse.Nurse.Drawn.

	Location: ReplicatedStorage.Shared.Anim.NurseMotion (used by Client/Controllers/NurseController; scripts/Tests/NurseMotion.spec).
]]

local ArmIK = require(script.Parent.ArmIK)
local ClipPlayer = require(script.Parent.ClipPlayer)
local Springs = require(script.Parent.Springs)

local NurseMotion = {}

type Pose = { [string]: CFrame }

export type Motion = {
	rig: ClipPlayer.Rig,
	rules: any,
	floor: CFrame, -- her own space (y up from the floor, -Z the way she looks) in her root's
	laid: { [string]: CFrame }, -- her hands at rest, in the space of her breast
	rest: { [string]: CFrame }, -- the parts that carry cloth at rest, in her root's space
	bow: number, -- how far her head hangs when nobody turns it (radians)
	last: Vector3?, -- where she was at the last picture
	x: number, -- how fast she goes, in her own space: to her right and ahead (studs a second), eased
	z: number,
	clothX: number, -- the same as the cloth has it, later
	clothZ: number,
	yaw: number, -- her face (radians)
	pitch: number,
	look: number, -- 0..1: she looks at somebody at all
	stood: number, -- seconds she has not moved
	tilt: number, -- radians
	hands: number, -- 0 laid .. 1 stretched out
	take: number, -- 0 .. 1 bent over somebody
	held: Vector3, -- where his face is, or was, in her root's space (she straightens up from there)
}

export type Seen = {
	eyes: Vector3?, -- the eyes nearest to her (the world)
	prey: Vector3?, -- the face of the one she has just now
}

export type Sewn = {
	host: string,
	hangs: string, -- "skirt" | "back" | "face"
	home: CFrame, -- the weld as it was sewn: the piece in its host's space
	at: Vector3, -- what it hangs from (her own space)
}

-- What of her cloth moves by itself, and what it hangs from (her own space, studs over the floor). The rest is sewn tight.
NurseMotion.CLOTH = {
	GownFront = { hangs = "skirt", at = Vector3.new(0, 4.5, 0) },
	GownBack = { hangs = "skirt", at = Vector3.new(0, 4.5, 0) },
	GownRight = { hangs = "skirt", at = Vector3.new(0, 4.5, 0) },
	GownLeft = { hangs = "skirt", at = Vector3.new(0, 4.5, 0) },
	Apron = { hangs = "skirt", at = Vector3.new(0, 4.5, 0) },
	VeilNape = { hangs = "back", at = Vector3.new(0, 6.95, 0.7) },
	FaceVeil = { hangs = "face", at = Vector3.new(0, 8, -0.45) },
} :: { [string]: { hangs: string, at: Vector3 } }

local NECK = Vector3.new(0, 6.3, 0) -- what all of her hangs from as she goes
local EYES = Vector3.new(0, 0.72, 0) -- her face over the joint of her neck
local SLIPS = 1.25 -- studs at a head bowed straight down
local LEAP = 70 -- studs a second: quicker than this she has not gone there, she is there
local SIDES = { Right = 1, Left = -1 }

-- the hands stretched out before her, in her own space: where, whither the fingers point, whither the palm looks, the elbow
local OUT = {
	at = Vector3.new(0.5, 5.45, -2.95),
	fingers = Vector3.new(-0.05, -0.02, -1).Unit,
	palm = Vector3.new(-0.12, -1, 0).Unit,
	elbow = Vector3.new(0.7, -1, 0.2),
}

local function mirrored(v: Vector3, side: number): Vector3
	return Vector3.new(v.X * side, v.Y, v.Z)
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

-- The turn that lays "up" over toward (x, z), so many degrees.
local function over(x: number, z: number, degrees: number): CFrame
	local long = math.sqrt(x * x + z * z)
	if long < 1e-4 or degrees == 0 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(Vector3.new(z / long, 0, -x / long), math.rad(degrees))
end

function NurseMotion.new(rig: ClipPlayer.Rig, rules: any, sole: number): Motion
	local none: Pose = {}
	local hips = ClipPlayer.link(rig, none, "LowerTorso")
	local chest = ClipPlayer.chest(rig, none)
	local neck = rig.a1.Head
	return {
		rig = rig,
		rules = rules,
		floor = CFrame.new(0, -sole, 0),
		laid = { Right = ClipPlayer.hand(rig, none, "Right"), Left = ClipPlayer.hand(rig, none, "Left") },
		rest = { LowerTorso = hips, UpperTorso = chest, Head = chest * ClipPlayer.link(rig, none, "Head") },
		bow = if neck then math.asin(math.clamp(neck.LookVector.Y, -1, 1)) else 0,
		last = nil,
		x = 0,
		z = 0,
		clothX = 0,
		clothZ = 0,
		yaw = 0,
		pitch = 0,
		look = 0,
		stood = 0,
		tilt = 0,
		hands = 0,
		take = 0,
		held = Vector3.zero,
	}
end

--==========================================================================
-- One picture
--==========================================================================
-- how fast she goes: worked out from where she is drawn, so that it is right on every screen
local function pace(m: Motion, at: CFrame, dt: number)
	local last = m.last
	m.last = at.Position
	local v = if last then (at.Position - last) / dt else Vector3.zero
	v = Vector3.new(v.X, 0, v.Z)
	if v.Magnitude > LEAP then
		-- (she stands somewhere else now: nothing of her swings, she has been there all the time)
		m.x, m.z, m.clothX, m.clothZ, m.hands, m.stood = 0, 0, 0, 0, 0, 0
		return
	end
	local own = at:VectorToObjectSpace(v)
	local k = 1 - math.exp(-6 * dt)
	m.x += (own.X - m.x) * k
	m.z += (own.Z - m.z) * k
	local late = 1 - math.exp(-2.6 * dt)
	m.clothX += (m.x - m.clothX) * late
	m.clothZ += (m.z - m.clothZ) * late
	m.stood = if v.Magnitude < 0.3 then m.stood + dt else 0
end

local function face(m: Motion, dt: number, at: CFrame, chest: CFrame, eyes: Vector3?, pose: Pose)
	local L = m.rules.Look
	local wantYaw, wantPitch, wantLook = 0, 0, 0
	local seat = m.rig.a0.Head
	if eyes and seat then
		local from = chest * seat.Position + EYES
		local to = chest:VectorToObjectSpace(at:PointToObjectSpace(eyes) - from)
		local yaw = math.atan2(-to.X, -to.Z)
		-- (somebody behind her: she does not wring her neck, she turns round: the server's to do)
		if to.Magnitude < L.From and math.abs(yaw) < math.rad(120) then
			wantLook = 1
			wantYaw = math.clamp(yaw, -math.rad(L.Side), math.rad(L.Side))
			wantPitch = math.clamp(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), -math.rad(L.Down), math.rad(L.Up))
		end
	end
	local k = 1 - math.exp(-L.Quick * (1 + 3 * m.take) * dt)
	local most = math.rad(L.Most) * (1 + 3 * m.take) * dt
	m.yaw += math.clamp((wantYaw - m.yaw) * k, -most, most)
	m.pitch += math.clamp((wantPitch - m.pitch) * k, -most, most)
	m.look += (wantLook - m.look) * k
	local T = m.rules.Tilt
	local laid = if wantLook > 0 and m.take <= 0 then math.rad(T.Degrees) * smooth(math.clamp((m.stood - T.After) / T.Over, 0, 1)) else 0
	m.tilt += (laid - m.tilt) * (1 - math.exp(-(if laid < m.tilt then 3 else 6) * dt))
	-- (its seat holds it bowed: that is given back as far as she looks at somebody)
	pose.Head = CFrame.Angles(0, m.yaw, 0) * CFrame.Angles(m.pitch + m.bow * m.look, 0, 0) * CFrame.Angles(0, 0, -m.tilt)
end

local function arms(m: Motion, chest: CFrame, pose: Pose)
	local out, take = smooth(m.hands), smooth(m.take)
	if out <= 0.001 and take <= 0.001 then
		return -- (they lie as they were laid)
	end
	for name, side in SIDES do
		local palm = ClipPlayer.palm(m.rig, name)
		local want = chest * m.laid[name]
		if out > 0.001 then
			local stretched = (chest * m.rest.UpperTorso:Inverse() * m.floor) * Springs.hand(mirrored(OUT.at, side), mirrored(OUT.fingers, side), mirrored(OUT.palm, side)) * palm
			want = want:Lerp(stretched, out)
		end
		if take > 0.001 then
			local beside = Springs.hand(
				m.held + Vector3.new(m.rules.Take.Beside * side, -0.35, 0.1),
				Vector3.new(-0.18 * side, 0.55, -0.7).Unit,
				Vector3.new(-1, 0, 0.1 * side).Unit * side
			) * palm
			want = want:Lerp(beside, take)
		end
		ArmIK.solve(m.rig, pose, name, chest:Inverse() * want, chest:VectorToObjectSpace(mirrored(OUT.elbow, side)), 0.5)
	end
end

--[[
	Her pose at this picture, for a root that is drawn at `at`. (What ZombieAnimController.stand asks for: `make`.)
]]
function NurseMotion.step(m: Motion, dt: number, at: CFrame, seen: Seen): Pose
	dt = math.clamp(dt, 1e-3, 0.1)
	local rules = m.rules
	pace(m, at, dt)
	local speed = math.sqrt(m.x * m.x + m.z * m.z)
	-- (ahead is -Z)
	local comes = seen.prey == nil and -m.z > rules.Hands.From
	m.hands = math.clamp(m.hands + (if comes then rules.Hands.Quick else -1.3) * dt, 0, 1)
	m.take = math.clamp(m.take + (if seen.prey then 1 / rules.Take.Seconds else -2) * dt, 0, 1)
	local bent = smooth(m.take)
	if seen.prey then
		m.held = at:PointToObjectSpace(seen.prey)
	end

	-- all of her, as one thing
	local whole = CFrame.new(NECK) * over(m.x, m.z, rules.Lean * math.clamp(speed / rules.Full, 0, 1.25)) * CFrame.new(-NECK)
	whole = CFrame.Angles(-math.rad(rules.Take.Tip) * bent, 0, 0) * whole
	local pose: Pose = {}
	local seat = m.rig.a0.LowerTorso
	if seat then
		pose.LowerTorso = seat:Inverse() * (m.floor * whole * m.floor:Inverse()) * seat
	end
	if bent > 0 then
		pose.UpperTorso = CFrame.Angles(-math.rad(rules.Take.Chest) * bent, 0, 0)
	end
	local chest = ClipPlayer.chest(m.rig, pose)
	face(m, dt, at, chest, seen.prey or seen.eyes, pose)
	arms(m, chest, pose)
	return pose
end

--==========================================================================
-- The cloth
--==========================================================================
-- Where the parts that carry it are under `pose` (her root's space), for `cloth`.
function NurseMotion.hosts(m: Motion, pose: Pose, out: { [string]: CFrame }?): { [string]: CFrame }
	local hosts: { [string]: CFrame } = out or {}
	hosts.LowerTorso = ClipPlayer.link(m.rig, pose, "LowerTorso")
	local chest = ClipPlayer.chest(m.rig, pose)
	hosts.UpperTorso = chest
	hosts.Head = chest * ClipPlayer.link(m.rig, pose, "Head")
	return hosts
end

-- The weld (C0) of one piece just now.
function NurseMotion.cloth(m: Motion, hosts: { [string]: CFrame }, piece: Sewn): CFrame
	local host, rest = hosts[piece.host], m.rest[piece.host]
	if not (host and rest) then
		return piece.home
	end
	local rules = m.rules
	local x, z = m.clothX, m.clothZ
	local most = rules.Skirt
	local turn: CFrame
	local moved = host * rest:Inverse()
	if piece.hangs == "skirt" then
		turn = moved.Rotation
	else
		most = rules.Veil
		-- the one behind her head cannot go through her back, nor the one before her face through her face
		z = if piece.hangs == "back" then math.min(z, 0) else math.max(z, 0)
		turn = CFrame.Angles(0, m.yaw, 0)
	end
	local speed = math.sqrt(x * x + z * z)
	local after = over(x, z, most * math.clamp(speed / rules.Full, 0, 1.25))
	local from = m.floor * piece.at
	-- (when she bows her head, the long veil slips down after her nape: its upper edge must not stand up behind her)
	local slips = if piece.hangs == "back" then SLIPS * math.max(0, -math.sin(m.pitch + m.bow * m.look)) else 0
	return host:Inverse() * (CFrame.new(moved * from - Vector3.new(0, slips, 0)) * (after * turn) * CFrame.new(-from) * rest * piece.home)
end

return NurseMotion
