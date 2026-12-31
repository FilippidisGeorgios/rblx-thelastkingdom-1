--!strict
--[[
	OverseerController (2026-12-31)
	The Overseer of the Great Pit on THIS player's screen (docs/systems/GreatPit.md).

	The server says what he begins to do, as words on his model (Shared/World/Lamp.write), and moves nothing. Everything seen of him is
	worked out here: where he stands and where his lamp hangs (Lamp.pose, the same arithmetic the server catches people with), the body
	that goes with it (Shared/Anim/OverseerMotion), the light and the planes of it in the mist (Shared/World/LampFx). And what is heard:

	  his foot when it comes down, and the ground under your own feet with it; iron groaning when he has heard something and when he
	  comes; the chain when he stops the lamp; and THE LAMP ITSELF, a low hum that grows as the light comes round to you: with your back
	  to him, behind a board, you hear when to go.

	WHOMEVER HE TAKES hangs on his hook for as long as he looks at them, and stands at his feet afterwards, for good: a statue, on each
	screen for itself (StoneController makes it and gives it here with `hang`).

	Place: client, both places (there is no such model in the lobby). Folder: Client/Controllers, booted by the Loader; it only draws.
	Numbers and sounds: configs/Pit.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioController = require(script.Parent.AudioController)
local CaughtController = require(script.Parent.CaughtController)
local GraphicsController = require(script.Parent.GraphicsController)
local ViewController = require(script.Parent.ViewController)

local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local Lamp = require(ReplicatedStorage.Shared.World.Lamp)
local LampFx = require(ReplicatedStorage.Shared.World.LampFx)
local OverseerMotion = require(ReplicatedStorage.Shared.Anim.OverseerMotion)
local PitMoves = require(ReplicatedStorage.Shared.World.PitMoves)
local PitSight = require(ReplicatedStorage.Shared.World.PitSight)

local OverseerController = {}

OverseerController.Name = "OverseerController"

-- how many planes of light stand in the air, by the quality of the picture
local PLANES: { [string]: number } = { Low = 3, Medium = 5, High = 9, Ultra = 9 }
local HEARS = 44 -- degrees: from so far to the side on the hum grows as the light comes
local SHAKES = 130 -- studs: his step is felt no farther than this
local HANGS = 2.35 -- the middle of a body hangs so far under the hook
local SETS = 0.9 -- seconds: from the hook to his feet

type Him = {
	model: Model,
	root: BasePart,
	mast: BasePart,
	lamp: BasePart,
	rig: ClipPlayer.Rig,
	motion: OverseerMotion.Overseer,
	fingers: { OverseerMotion.Finger },
	light: LampFx.Light,
	planes: number,
	hum: Sound,
	feet: Vector3?,
	steps: number,
	seq: any,
	pose: Lamp.Pose?,
	spread: number,
}
type Statue = { model: Model, setAt: number?, from: CFrame, to: CFrame }

local him: Him? = nil
local hung: Statue? = nil
local stood: { Statue } = {}

--==========================================================================
-- Taking him on
--==========================================================================
local function loop(at: BasePart, spec: any): Sound
	local s = Instance.new("Sound")
	s.Name = "Hum"
	s.SoundId = spec.Id
	s.PlaybackSpeed = spec.Speed
	s.Looped = true
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 24
	s.RollOffMaxDistance = spec.Reach
	local group = SoundService:FindFirstChild("TLK_Effects")
	if group and group:IsA("SoundGroup") then
		s.SoundGroup = group
	end
	s.Parent = at
	return s
end

local function body(m: Model, name: string): BasePart?
	local part = m:FindFirstChild(name)
	local b = part and part:FindFirstChild("Body")
	return if b and b:IsA("BasePart") then b else nil
end

local function planesNow(): number
	return PLANES[(GraphicsController.current())] or 5
end

local function take(m: Model): Him?
	local root = m:FindFirstChild("HumanoidRootPart")
	local mast, lamp = body(m, "Mast"), body(m, "Lamp")
	if not (root and root:IsA("BasePart") and mast and lamp) then
		return nil
	end
	local rig = ClipPlayer.rig(m)
	if not rig or not rig.complete then
		return nil
	end
	local n = PitSight.numbers()
	local planes = planesNow()
	return {
		model = m,
		root = root,
		mast = mast,
		lamp = lamp,
		rig = rig,
		motion = OverseerMotion.new(rig, n.P),
		fingers = OverseerMotion.bones(m),
		light = LampFx.new(n.P, planes),
		planes = planes,
		hum = loop(lamp, n.P.Sounds.Hum),
		feet = nil,
		steps = 0,
		seq = nil,
		pose = nil,
		spread = -1,
	}
end

local function letGo()
	local h = him
	him = nil
	if h then
		h.light.gone()
		h.hum:Destroy()
	end
	if hung then
		hung.model:Destroy()
		hung = nil
	end
	for _, s in stood do
		s.model:Destroy()
	end
	table.clear(stood)
end

--==========================================================================
-- Those on his hook, and at his feet
--==========================================================================
local function hookAt(pose: Lamp.Pose): Vector3
	return pose.lamp - Vector3.new(0, PitSight.numbers().P.Overseer.Hook, 0)
end

-- `statue`: a body of stone with nothing on it (Shared/World/StoneSkin.copy). It is his now.
function OverseerController.hang(statue: Model)
	if hung then
		hung.model:Destroy()
	end
	local at = statue:GetPivot()
	statue.Parent = Workspace
	hung = { model = statue, setAt = nil, from = at, to = at }
end

local function setDown(s: Statue, now: number)
	local P = PitSight.numbers().P
	if #stood >= P.Statues.Most then
		local first = table.remove(stood, 1) :: Statue
		first.model:Destroy()
	end
	table.insert(stood, s)
	-- the next free place round his heap (a golden turn from the last: they never stand in a row)
	local a = (#stood * 137.5 + 40) % 360
	local out = Lamp.way(math.rad(a))
	local x, z = P.Centre.X + out.X * P.Statues.Round, P.Centre.Z + out.Z * P.Statues.Round
	s.from = s.model:GetPivot()
	s.to = CFrame.lookAlong(Vector3.new(x, Lamp.ground(P, x, z) + 2.9, z), out)
	s.setAt = now
end

local function stepStatues(pose: Lamp.Pose, mode: string, now: number)
	local s = hung
	if s then
		if mode == "Take" or mode == "Back" then
			local hook = hookAt(pose)
			-- it faces him, and swings
			local to = pose.feet + Vector3.new(0, hook.Y - pose.feet.Y, 0) - hook
			local flat = Vector3.new(to.X, 0, to.Z)
			local face = if flat.Magnitude > 0.5 then flat.Unit else Vector3.zAxis
			local swing = CFrame.Angles(math.rad(7 * math.sin(now * 2.1)), math.rad(16 * math.sin(now * 0.9)), math.rad(5 * math.cos(now * 1.7)))
			s.model:PivotTo(CFrame.lookAlong(hook, face) * swing * CFrame.new(0, -HANGS, 0))
		else
			hung = nil
			setDown(s, now)
		end
	end
	for _, one in stood do
		local at = one.setAt
		if at then
			local t = math.clamp((now - at) / SETS, 0, 1)
			local e = t * t * (3 - 2 * t)
			one.model:PivotTo(one.from:Lerp(one.to, e))
			if t >= 1 then
				one.setAt = nil
				AudioController.cue(PitSight.numbers().P.Sounds.Chock, one.to.Position)
			end
		end
	end
end

--==========================================================================
-- What is heard of him
--==========================================================================
local function began(h: Him, mode: string, pose: Lamp.Pose)
	local S = PitSight.numbers().P.Sounds
	if mode == "Halt" or mode == "Search" then
		AudioController.cue(S.Chain, h.lamp)
	elseif mode == "Fetch" or mode == "Kneel" then
		AudioController.cue(S.Groan, pose.feet + Vector3.new(0, 24, 0))
	elseif mode == "Point" then
		AudioController.cue(S.Groan, pose.feet + Vector3.new(0, 24, 0), 0.5, 1.25)
		AudioController.cue(S.Chain, h.lamp, 0.7)
	elseif mode == "Take" then
		AudioController.cue(S.Chain, h.lamp, 1, 0.8)
	elseif mode == "Ride" then
		AudioController.cue(S.Groan, pose.feet + Vector3.new(0, 14, 0), 1.2, 0.85)
	end
end

local function footfall(h: Him, at: Vector3, eye: Vector3)
	local S = PitSight.numbers().P.Sounds
	AudioController.cue(S.Step, at, nil, 0.94 + 0.12 * math.random())
	local near = math.clamp(1 - (eye - at).Magnitude / SHAKES, 0, 1)
	if near > 0.02 then
		local k = 1.1 * near * near
		ViewController.jolt(-k, k * (if h.steps % 2 == 0 then 0.5 else -0.5))
	end
end

--==========================================================================
-- At every step of the physics (a joint takes its place only inside it, and the mast must be where his hands are)
--==========================================================================
local function lookOf(pose: Lamp.Pose, mode: string, now: number): Vector3
	local n = PitSight.numbers()
	if mode == "Ride" then
		local f = PitSight.facts()
		return (PitMoves.wagon(n.P, n.ride, f and f.ride, now)).Position
	elseif mode == "Kneel" and pose.kneel > 0.2 then
		return n.P.End.Mouth
	elseif pose.holds then
		return hookAt(pose) - Vector3.new(0, 1.2, 0)
	elseif pose.near then
		return pose.lamp - Vector3.new(0, 9, 0)
	end
	return pose.lamp + Lamp.way(pose.beam) * 40 - Vector3.new(0, 14, 0)
end

local function step(dt: number)
	local m = PitSight.him()
	local h = him
	if h and h.model ~= m then
		letGo()
		h = nil
	end
	if not m then
		return
	end
	if not h then
		h = take(m)
		him = h
		if not h then
			return
		end
	end
	local it = h :: Him
	local now = PitSight.now()
	local state = PitSight.state()
	local pose = PitSight.pose(now)
	if not (state and pose) then
		return
	end
	it.pose = pose

	local before = it.feet
	local moved = if before then pose.feet - before else Vector3.zero
	it.feet = pose.feet
	local root, posed, mast, lamp = OverseerMotion.step(it.motion, math.clamp(dt, 0, 0.1), {
		pose = pose,
		way = if moved.Magnitude > 0.002 then moved else nil,
		look = lookOf(pose, state.mode, now),
		now = now,
	})
	it.root.CFrame = root
	ClipPlayer.write(it.rig, posed)
	it.mast.CFrame, it.lamp.CFrame = mast, lamp
	-- his left hand is spread over the mouth of the tunnel; otherwise both are shut round the mast
	local spread = math.clamp(pose.kneel * 1.6 - 0.4, 0, 1)
	if math.abs(spread - it.spread) > 0.02 then
		it.spread = spread
		OverseerMotion.fingers(it.fingers, { Right = 0.84, Left = 0.84 - 0.62 * spread })
	end

	local quality, shadows = GraphicsController.current()
	if (PLANES[quality] or 5) ~= it.planes then
		it.light.gone()
		it.planes = PLANES[quality] or 5
		it.light = LampFx.new(PitSight.numbers().P, it.planes)
	end
	it.light.set(pose, dt, shadows)
	stepStatues(pose, state.mode, now)

	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else pose.feet
	if it.seq ~= state.seq then
		it.seq = state.seq
		if now - state.t < 1 then
			began(it, state.mode, pose)
		end
	end
	if it.motion.steps ~= it.steps then
		it.steps = it.motion.steps
		local at = it.motion.stepAt
		if at then
			footfall(it, at, eye)
		end
	end
	-- the hum: louder and higher the nearer the light is to you
	local spec = PitSight.numbers().P.Sounds.Hum
	local to = eye - pose.lamp
	local off = math.abs(math.deg(Lamp.wrap(math.atan2(to.Z, to.X) - pose.beam)))
	local comes = if pose.near then math.clamp(1.4 - to.Magnitude / 40, 0, 1) elseif pose.fan then math.clamp(1 - (off - 12) / HEARS, 0, 1) else 0
	it.hum.Volume = spec.Volume * (0.22 + 0.78 * comes * comes) * (if pose.red then 1.3 else 1)
	it.hum.PlaybackSpeed = spec.Speed * (0.94 + 0.12 * comes)
	if not it.hum.IsPlaying then
		it.hum:Play()
	end
end

-- Where he and his lamp are just now on this screen, or nil.
function OverseerController.pose(): Lamp.Pose?
	local h = him
	return h and h.pose
end

-- What is so just now, for a check (nothing in the game asks).
function OverseerController.state(): any
	local h = him
	return { model = h and h.model, pose = h and h.pose, steps = if h then h.steps else 0, planes = if h then h.planes else 0, hung = hung ~= nil, stood = #stood }
end

function OverseerController.Init() end

function OverseerController.Start()
	-- whoever hangs on the hook sees his face from there
	CaughtController.carry("overseer", function(): Vector3?
		local h = him
		local pose = h and h.pose
		return if pose then hookAt(pose) - Vector3.new(0, 1, 0) else nil
	end)
	RunService.PreSimulation:Connect(step)
end

return OverseerController
