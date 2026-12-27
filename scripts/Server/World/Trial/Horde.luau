--!strict
--[[
	Trial.Horde
	The dead that a work of the area calls (Trial/Supper, Trial/Ram, Trial/Breach, Trial/Home): it sends groups of them, knows
	which are its own, how many still stand and how many have gone down.

	A group: { id, count, from, spread?, flat? }. `from` is a spawn mark of the area ("North", "East", "West") or a place
	(Vector3). `count` is multiplied by the party and the depth as the waves are (Shared/Scaling); a `flat` one by the party alone.

	Sent `around` a place, they climb out of the ground on that side of it, 44 to 62 studs off, where the ground is bare: near
	enough to be there soon and far enough to be only a shape in the dark. However far they are, they know where the party is.

	Location: ServerScriptService.Server.World.Trial.Horde (beside the works that use it). Place: Forgotten Lands ONLY.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatService = require(script.Parent.Parent.CombatService)
local EnemyAIService = require(script.Parent.Parent.EnemyAIService)
local EnemyService = require(script.Parent.Parent.EnemyService)
local Markers = require(ReplicatedStorage.Shared.World.Markers)
local Scaling = require(ReplicatedStorage.Shared.Scaling)

local Horde = {}

local rng = Random.new()

local NEAR, FAR = 44, 62
local RISE, DEEP = 1.3, 5.2 -- seconds to climb out, and from how deep
local DIRT = Color3.fromRGB(84, 66, 48)

-- Bare ground here? (nothing over it or beside it, inside the walls)
local function bare(area: number, x: number, z: number, y: number): boolean
	local far = 20 - 250 * (area - 1)
	if math.abs(x) > 158 or z > far - 12 or z < far - 238 then
		return false
	end
	for _, o in { { 0, 0 }, { 2.6, 0 }, { -2.6, 0 }, { 0, 2.6 }, { 0, -2.6 } } do
		local hit = workspace:Raycast(Vector3.new(x + o[1], y + 60, z + o[2]), Vector3.new(0, -80, 0))
		if not hit or math.abs(hit.Position.Y - y) > 1.2 then
			return false
		end
	end
	return true
end

-- A place on the side of `around` that `from` lies.
local function placeBy(area: number, around: Vector3, from: Vector3): Vector3?
	local side = math.atan2(from.Z - around.Z, from.X - around.X)
	for try = 1, 40 do
		local a = side + rng:NextNumber(-0.5, 0.5) * (1 + try * 0.06)
		local r = rng:NextNumber(NEAR, FAR)
		local x, z = around.X + math.cos(a) * r, around.Z + math.sin(a) * r
		if bare(area, x, z, 2) then
			return Vector3.new(x, 5, z)
		end
	end
	return nil
end

local function earth(at: Vector3)
	local p = Instance.new("Part")
	p.Name = "Earth"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(2.4, 0.2, 2.4)
	p.Position = Vector3.new(at.X, 2.1, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Rate = 26
	e.Lifetime = NumberRange.new(0.6, 1.3)
	e.Speed = NumberRange.new(3, 9)
	e.SpreadAngle = Vector2.new(40, 40)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -22, 0)
	e.Color = ColorSequence.new(DIRT)
	e.LightInfluence = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = p
	p.Parent = workspace
	task.delay(RISE * 0.8, function()
		e.Enabled = false
	end)
	Debris:AddItem(p, RISE + 1.5)
end

-- Out of the ground, slowly, facing where it is going.
local function climb(id: string, toward: Vector3)
	local entity = CombatService.getEntity(id)
	local model = entity and entity.model
	if not (model and model:IsA("Model")) then
		return
	end
	EnemyAIService.hold(id, true)
	local at = model:GetPivot().Position
	local stands = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z))
	earth(at)
	local began = os.clock()
	while model.Parent and entity:isAlive() do
		local k = math.min(1, (os.clock() - began) / RISE)
		model:PivotTo(stands * CFrame.new(0, -DEEP * (1 - k * k * (3 - 2 * k)), 0) * CFrame.Angles(math.rad(-16) * (1 - k), 0, 0))
		if k >= 1 then
			break
		end
		task.wait()
	end
	EnemyAIService.hold(id, false)
end

export type Group = { id: string, count: number, from: any, spread: number?, flat: boolean? }
export type Horde = {
	send: (groups: { Group }, around: Vector3?) -> number,
	alive: () -> number,
	fallen: () -> number,
	near: (at: Vector3, reach: number) -> boolean,
	stop: () -> (),
	leave: () -> (),
}

-- `changed(alive, fallen)` is called each time one goes down.
function Horde.new(area: number, warn: (string) -> (), changed: ((number, number) -> ())?): Horde
	local mine: { [string]: any } = {}
	local alive, fallen = 0, 0
	local cancelled = false

	local listening = CombatService.EntityDied:connect(function(entity: any)
		if mine[entity.id] then
			mine[entity.id] = nil
			alive -= 1
			fallen += 1
			if changed and not cancelled then
				changed(alive, fallen)
			end
		end
	end)

	return {
		-- Sends them, a few at a time; says at once how many are coming.
		send = function(groups: { Group }, around: Vector3?): number
			local party = Scaling.forPlayers(#Players:GetPlayers())
			local full = Scaling.combine(party, Scaling.forArea(area))
			local coming: { { id: string, at: Vector3 } } = {}
			for _, group in groups do
				local at = if typeof(group.from) == "Vector3" then group.from else Markers.resolve(("Battleground.Chamber%d.Spawns.%s"):format(area, group.from))
				if not at then
					warn("horde: no mark " .. tostring(group.from))
				else
					local n = math.max(1, math.round(group.count * (if group.flat then party.enemyCountMult else full.enemyCountMult)))
					for _ = 1, n do
						local by = if around then placeBy(area, around, at) else nil
						if by then
							table.insert(coming, { id = group.id, at = by })
							continue
						end
						local a = rng:NextNumber(0, math.pi * 2)
						local r = (group.spread or 10) * math.sqrt(rng:NextNumber())
						table.insert(coming, { id = group.id, at = at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r) })
					end
				end
			end
			alive += #coming -- they count from now: nobody finds the yard "empty" between two of them
			task.spawn(function()
				for i, one in coming do
					if cancelled then
						return
					end
					local id = EnemyService.spawn(one.id, one.at, full.enemyHealthMult)
					mine[id] = CombatService.getEntity(id)
					EnemyAIService.tune(id, { detection = 600, leash = 900 }) -- they were called: they come
					if around then
						task.spawn(climb, id, around)
					end
					task.wait(if i % 2 == 0 then 0.5 else 0.15)
				end
			end)
			return #coming
		end,

		alive = function(): number
			return alive
		end,

		fallen = function(): number
			return fallen
		end,

		-- Is any of the dead (its own or not) this near?
		near = function(at: Vector3, reach: number): boolean
			for _, e in CombatService.getAllEntities() do
				if e.faction == "Enemies" and e.model and e:isAlive() then
					local off = (e.model :: Model):GetPivot().Position - at
					if off.X * off.X + off.Z * off.Z <= reach * reach then
						return true
					end
				end
			end
			return false
		end,

		-- No more of them; those that stand stay.
		stop = function()
			cancelled = true
			listening()
		end,

		-- No more of them, and those that stand go.
		leave = function()
			cancelled = true
			listening()
			for id in mine do
				EnemyService.despawn(id)
			end
			table.clear(mine)
		end,
	}
end

return Horde
