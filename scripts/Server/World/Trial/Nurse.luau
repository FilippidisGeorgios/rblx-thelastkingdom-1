--!strict
--[[
	Trial.Nurse
	The Nurse of the Pest House, in the world (docs/systems/PestHouse.md): it spawns her body, puts it where `Domain/NurseBrain` says,
	and gives whoever she touches to `Trial/Catch`. What she DECIDES is the brain's; who is in the house, who holds a burning torch and
	where every ring of light lies is told to it by `Trial/PestHouse`, whose loop calls `step` ten times a second.

	SHE GLIDES. The server moves the whole of her and nothing of her: no walk is written anywhere. Every screen draws her going smoothly
	from one place to the next, with her hands folded and her face turned to whoever looks (Client/Controllers/NurseController).

	SHE GOES OUT like a flame. When she is not there any more (burnt back, a fire has caught, she has had somebody, the corner is turned)
	she sinks straight down into the floor in half a second; and then her body waits under the house, so far down that neither her song nor
	the heart that beats for her is heard. (Not destroyed: a new body would have to be sent to every phone in the middle of a chase.)

	WHAT THE SCREENS READ on her model: `Hunts` (studs at which the heart is heard; 0: she is not there), `Takes` (UserId of the one she
	has, while she stands over them).

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Server = script.Parent.Parent.Parent
local HunterGlow = require(Server.Domain.HunterGlow)
local NurseBrain = require(Server.Domain.NurseBrain)
local EnemyService = require(script.Parent.Parent.EnemyService)
local CombatService = require(script.Parent.Parent.CombatService)
local Catch = require(script.Parent.Catch)
local Cue = require(script.Parent.Cue)

local Nurse = {}

local UNDER = 80 -- so far under the floor her body waits (her song ends at 64)
local SINK = 0.5 -- seconds in which she goes down
local DEEP = 10 -- and so deep, before she is taken away

--[[
	ctx    the trial's context (note, warn, area)
	house  configs/PestHouse
	pace   how much quicker she is in this run (Shared/Scaling.hunterPace), asked at every step: this place is there before the run
	       has said how hard it is
]]
function Nurse.create(ctx: any, house: any, pace: () -> number)
	local N = house.Nurse
	local handle: any = {}
	local rng = Random.new()

	local id: string? = nil
	local model: Model? = nil
	local sole = 3.6 -- her root over the floor she stands on
	local brain: any = NurseBrain.new(house, function()
		return rng:NextNumber()
	end)
	local holding = 0 -- she stands over somebody until then
	local shown = false -- her body is in the house
	local sinks: { from: CFrame, began: number }? = nil
	local caught = 0

	local function hunts(on: boolean)
		local m = model
		if m then
			m:SetAttribute("Hunts", if on then N.Hunts else 0)
		end
	end

	-- the body where the brain has her: here, going down, or waiting under the house
	local function place(now: number)
		local m = model
		if not m or now < holding then
			return
		end
		if m:GetAttribute("Takes") ~= nil then
			m:SetAttribute("Takes", nil)
		end
		if brain.here then
			sinks = nil
			local feet = brain.at + Vector3.new(0, sole, 0)
			m:PivotTo(CFrame.lookAt(feet, feet + brain.face))
			if not shown then
				shown = true
				hunts(true)
			end
			return
		end
		if not shown then
			return
		end
		local s = sinks
		if not s then
			s = { from = m:GetPivot(), began = now }
			sinks = s
			hunts(false)
		end
		local k = (now - (s :: any).began) / SINK
		if k < 1 then
			m:PivotTo((s :: any).from - Vector3.new(0, DEEP * k * k, 0))
		else
			m:PivotTo((s :: any).from - Vector3.new(0, UNDER, 0))
			shown = false
			sinks = nil
		end
	end

	--======================================================================
	-- One step
	--======================================================================
	-- What is true now goes in; what happened comes out (NurseBrain.step). Whoever she has touched is given to `Trial/Catch` here.
	function handle.step(now: number, dt: number, sight: any): { any }
		if now < holding then
			-- (she has somebody: the others have that long)
			return {}
		end
		brain.pace = pace()
		local events = brain:step(now, dt, sight)
		for _, e in events do
			if e.kind == "take" then
				local m, who = model, e.id :: Player
				if m and id and Catch.take(m, id, who, "nurse") then
					caught += 1
					holding = now + N.Hold
					sinks = nil
					m:SetAttribute("Takes", who.UserId)
					brain:caught(now, who)
					return events
				end
			elseif e.kind == "burnt" then
				handle.shriek(e.at)
			end
		end
		place(now)
		return events
	end

	function handle.shriek(at: Vector3)
		Cue.play(at + Vector3.new(0, 6, 0), house.Sounds.Shriek)
		Cue.play(at + Vector3.new(0, 6, 0), house.Sounds.ShriekIron)
	end

	--======================================================================
	-- Life
	--======================================================================
	-- Her body, under the house. False: there is none.
	function handle.start(): boolean
		if model then
			return true
		end
		local at = house.Corridor.Corner
		local spawned = EnemyService.spawn(N.Id, at, 1, at.Y)
		local entity = CombatService.getEntity(spawned)
		local m = entity and entity.model
		if not (entity and m) then
			ctx.warn("nurse: no body (configs/Enemies." .. N.Id .. ")")
			return false
		end
		-- nothing hurts her, the tester's bow neither
		entity:grantInvulnerability(math.huge)
		entity.onSlay = function() end
		id, model = spawned, m
		if m:FindFirstChild("Head") == nil then
			ctx.warn("nurse: her body has no head to look at")
		end
		local over = m:GetAttribute("Sole")
		if typeof(over) == "number" then
			sole = over
		else
			ctx.warn("nurse: her body is not made (run tools/BuildNurse.luau)")
		end
		m:SetAttribute("State", "Idle")
		m:SetAttribute("Seq", 0)
		m:SetAttribute("Move", 0)
		hunts(false)
		HunterGlow.put(m, N.Glow)
		-- her song: low, always, and louder the nearer she is
		local head = m:FindFirstChild("Head")
		if head then
			local hum = Instance.new("Sound")
			hum.Name = "Hum"
			hum.SoundId = N.Hum.Id
			hum.PlaybackSpeed = N.Hum.Speed
			hum.Volume = N.Hum.Volume
			hum.RollOffMode = Enum.RollOffMode.InverseTapered
			hum.RollOffMinDistance = N.Hum.Near
			hum.RollOffMaxDistance = N.Hum.Far
			hum.Looped = true
			hum.Parent = head
			hum:Play()
		end
		m:PivotTo(CFrame.new(at - Vector3.new(0, UNDER, 0)))
		shown = false
		return true
	end

	function handle.stop()
		if id and model and model.Parent then
			EnemyService.despawn(id)
		end
		id, model = nil, nil
	end

	--======================================================================
	-- What the house asks of her
	--======================================================================
	-- A fever fire has caught at `at`. She cries out if it caught her too.
	function handle.fired(now: number, at: Vector3)
		local where = brain.at
		if brain:fired(now, at) then
			handle.shriek(where)
		end
	end

	-- The last fire burns: her cry, wherever she is, and she never comes again.
	function handle.finish(now: number, at: Vector3)
		handle.shriek(if brain.here then brain.at else at)
		brain:finish(now)
	end

	-- Where she stands; nil while she is not there.
	function handle.where(): Vector3?
		return if brain.here then brain.at else nil
	end

	function handle.model(): Model?
		return model
	end
	function handle.brain(): any
		return brain
	end
	function handle.caught(): number
		return caught
	end

	return handle
end

return Nurse
