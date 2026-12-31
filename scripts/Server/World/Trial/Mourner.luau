--!strict
--[[
	Trial.Mourner (2026-12-31)
	The seven women of the Weeping Rows in the world. What each of them notices and does is thought by `Domain/MournerBrain`; here she has a
	body, is where the brain has her, and takes whom she has reached into her arms (Trial/Catch, `configs/Caught.mourner`).

	The screens draw her out of what her body says (Controllers/MournerController): `Doing`, `Pose`, `LookAt`, `LookWho`, `Hunts`.
	Her weeping (`Weep`, in her head) and her feet (`Feet`) go all the time; how loud they are is the screens' to say.

	Where it belongs: scripts/Server/World/Trial, a helper of `Trial/Rows` (like Trial/Nurse): not booted. Place: Forgotten Lands ONLY.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local CombatService = require(World.CombatService)
local EnemyService = require(World.EnemyService)
local MournerBrain = require(World.Parent.Domain.MournerBrain)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)

local Mourner = {}

local FELT = 46 -- from so far a heart is heard to beat while one of them is up (Controllers/DreadController)
local UP: { [string]: boolean } = { rise = true, run = true, look = true, knock = true, hold = true }
local BEATS = 0.95 -- seconds between her fists on a door

type Body = { entity: string, model: Model, sole: number, at: Vector3?, face: Vector3?, knocks: number }

local function put(m: Instance, name: string, value: any)
	if m:GetAttribute(name) ~= value then
		m:SetAttribute(name, value)
	end
end

local function sound(parent: Instance, name: string, spec: any, speed: number, volume: number, near: number, far: number)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = spec.Id
	s.PlaybackSpeed = speed
	s.Volume = volume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = near
	s.RollOffMaxDistance = far
	s.Looped = true
	s.Parent = parent
	s:Play()
	return s
end

function Mourner.create(ctx: any, H: any)
	local S = H.Sounds
	local brain = MournerBrain.new(H)
	local bodies: { [string]: Body } = {}
	local caught = 0
	local handle = { brain = brain }

	local function headOf(b: Body): Vector3
		local head = b.model:FindFirstChild("Head")
		return if head and head:IsA("BasePart") then head.Position else b.model:GetPivot().Position
	end

	-- the body where the brain has her, doing what the brain says
	local function draw(w: MournerBrain.Woman, b: Body, now: number)
		local m = b.model
		local doing = MournerBrain.drawn(w)
		put(m, "Doing", doing)
		put(m, "Pose", w.seat.pose)
		put(m, "LookAt", w.notice)
		local by = w.by
		put(m, "LookWho", if UP[doing] and typeof(by) == "Instance" and by:IsA("Player") then by.UserId else nil)
		put(m, "Hunts", if UP[doing] then FELT else 0)
		if doing == "knock" and now >= b.knocks then
			b.knocks = now + BEATS
			Cue.play(headOf(b), S.Knock)
		end
		if b.at ~= w.at or b.face ~= w.face then
			b.at, b.face = w.at, w.face
			local feet = w.at + Vector3.new(0, b.sole, 0)
			m:PivotTo(CFrame.lookAt(feet, feet + w.face))
		end
	end

	-- What is true now goes in; what happened comes out (MournerBrain.step), and whoever one of them has reached is in her arms.
	function handle.step(now: number, dt: number, sight: MournerBrain.Sight): { MournerBrain.Event }
		brain.pace = Scaling.hunterPace()
		local events = brain:step(now, dt, sight)
		for _, e in events do
			local b = bodies[e.who]
			if b and e.kind == "take" then
				if Catch.take(b.model, b.entity, e.id :: Player, H.Run.Id) then
					caught += 1
					local p = b.model:GetPivot()
					brain:took(now, e.who, p.Position, p.LookVector)
				end
			elseif b and e.kind == "wake" then
				Cue.play(headOf(b), S.Gasp)
			end
		end
		for _, w in brain.women do
			local b = bodies[w.id]
			if b and b.model.Parent then
				draw(w, b, now)
			end
		end
		return events
	end

	function handle.start(): boolean
		for i, w in brain.women do
			local ok, id = pcall(EnemyService.spawn, H.Run.Id, w.at, 1, w.at.Y)
			local entity = if ok then CombatService.getEntity(id) else nil
			local m = (entity and entity.model) :: Model?
			if not (entity and m) then
				ctx.warn("rows: no body for " .. w.id .. " (configs/Enemies." .. H.Run.Id .. ", tools/BuildMourner)")
				return false
			end
			-- nothing hurts them, the tester's bow neither
			entity:grantInvulnerability(math.huge)
			entity.onSlay = function() end
			local sole = m:GetAttribute("Sole")
			bodies[w.id] = { entity = id, model = m, sole = if typeof(sole) == "number" then sole else 3, at = nil, face = nil, knocks = 0 }
			m:SetAttribute("Seed", i)
			m:SetAttribute("Who", w.id)
			local head, root = m:FindFirstChild("Head"), m.PrimaryPart
			local voice = S.Weep[w.def.voice]
			if head and voice then
				sound(head, "Weep", voice, voice.Speed * w.def.high, voice.Volume, voice.Near, voice.Far).TimePosition = i * 1.7
			end
			if root then
				sound(root, "Feet", S.Feet, S.Feet.Speed, 0, 8, S.Feet.Reach):SetAttribute("Full", S.Feet.Volume)
			end
			draw(w, bodies[w.id], os.clock())
		end
		return true
	end

	function handle.stop()
		for _, b in bodies do
			if b.model.Parent then
				EnemyService.despawn(b.entity)
			end
		end
		table.clear(bodies)
	end

	function handle.model(id: string): Model?
		return bodies[id] and bodies[id].model
	end
	function handle.caught(): number
		return caught
	end

	return handle
end

return Mourner
