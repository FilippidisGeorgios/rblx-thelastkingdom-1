--!strict
--[[
	Trial.OldWoman (2026-12-31)
	The woman in the street of the Weeping Rows (docs/Story.md §8): Maud, whom the whole road is about, and nobody knows her yet. She comes
	quickly with a covered light, humming; she lays a loaf on a step beside a small thing in a cloth, puts a hand on the shoulder of one who
	weeps, opens a small door in the wall with a key, and is gone. She is no enemy: whoever stands in her way is looked at, by the light of
	her lantern, and she goes on. Her way and her times: `configs/Rows.Woman`. Her body: `tools/BuildMourner` ("the_mother").

	Where it belongs: scripts/Server/World/Trial, a helper of `Trial/Rows`: not booted. Place: Forgotten Lands ONLY.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local CombatService = require(World.CombatService)
local EnemyService = require(World.EnemyService)
local MournerBrain = require(World.Parent.Domain.MournerBrain)
local Config = require(ReplicatedStorage.Shared.Config)
local Fixture = require(script.Parent.Fixture)

local OldWoman = {}

local UNIT = "old_mother"
local BLUE = Color3.fromRGB(52, 70, 104)

type Person = { id: any, at: Vector3, light: boolean }

local function apart(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function OldWoman.create(ctx: any, H: any)
	local W = H.Woman
	local entity: string? = nil
	local model: Model? = nil
	local sole = 3
	local at, face = Vector3.zero, Vector3.new(-1, 0, 0)
	local leg, actUntil, act = 1, 0, ""
	local lookUntil, seen: { [any]: boolean } = 0, {}
	local phase = "waits" -- waits, goes, gone
	local door: Instance? = nil
	local handle = {}

	local function put(name: string, value: any)
		local m = model
		if m and m:GetAttribute(name) ~= value then
			m:SetAttribute(name, value)
		end
	end

	local function loaf()
		local p = Instance.new("Part")
		p.Name = "HerLoaf"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(0.95, 0.95, 0.95)
		p.Material = Enum.Material.Fabric
		p.Color = BLUE
		p.Anchored, p.CanCollide, p.CanTouch = true, false, false
		p.CFrame = CFrame.new(H.Loaf)
		p.Parent = ctx.folder
	end

	local function begin(now: number)
		local w = W.Way[1]
		at = Vector3.new(w.x, H.Ground, w.z)
		local ok, id = pcall(EnemyService.spawn, UNIT, at, 1, at.Y)
		local e = if ok then CombatService.getEntity(id) else nil
		local m = (e and e.model) :: Model?
		if not (e and m) then
			ctx.warn("rows: no body for the old woman (tools/BuildMourner)")
			phase = "gone"
			return
		end
		e:grantInvulnerability(math.huge)
		e.onSlay = function() end
		entity, model, phase, leg, actUntil = id, m, "goes", 2, now
		local s = m:GetAttribute("Sole")
		sole = if typeof(s) == "number" then s else 3
		m:SetAttribute("Pose", "carry")
		m:SetAttribute("Hunts", 0)
		local head = m:FindFirstChild("Head")
		if head then
			local hum = Instance.new("Sound")
			hum.Name = "Hum"
			hum.SoundId = Config.get("PestHouse").Nurse.Hum.Id
			hum.PlaybackSpeed = 1.12
			hum.Volume = 0.42
			hum.RollOffMode = Enum.RollOffMode.InverseTapered
			hum.RollOffMinDistance, hum.RollOffMaxDistance = 6, 70
			hum.Looped = true
			hum.Parent = head
			hum:Play()
		end
		local works = ctx.find and ctx.find("Works.SmallDoor.Leaf")
		local hinge, turns = works and works:GetAttribute("HingeAt"), works and works:GetAttribute("Opens")
		if works and typeof(hinge) == "Vector3" and typeof(turns) == "number" then
			Fixture.ready(works, "door", CFrame.new(hinge), turns, "DoorWood")
			door = works
		end
	end

	local function goes(dt: number, speed: number, to: Vector3): boolean
		local way = Vector3.new(to.X - at.X, 0, to.Z - at.Z)
		if way.Magnitude < 0.05 then
			return true
		end
		local step = math.min(way.Magnitude, speed * dt)
		at += way.Unit * step
		face = face:Lerp(way.Unit, math.min(1, dt * 6))
		face = if face.Magnitude > 0.05 then face.Unit else way.Unit
		return way.Magnitude - step < 0.05
	end

	--[[ One step. Answers the id of the woman whose shoulder she has just touched, once. ]]
	function handle.step(now: number, dt: number, people: { Person }): string?
		if phase == "waits" then
			for _, p in people do
				if apart(p.at, W.Trigger.At) < W.Trigger.Near then
					begin(now)
					break
				end
			end
			return nil
		elseif phase ~= "goes" then
			return nil
		end
		local w = W.Way[leg]
		local touched: string? = nil
		if act ~= "" then
			if now >= actUntil then
				act = ""
				leg += 1
			end
		elseif now < lookUntil then
			put("Doing", "gaze")
		else
			put("LookWho", nil)
			local speed = W.Speed
			for _, p in people do
				local far = apart(p.at, at)
				if p.light and far < W.Glare then
					speed = W.Quick
				end
				-- (somebody in her way: the lantern goes up to his face, once)
				if far < W.Close and not seen[p.id] and w.act ~= "gone" then
					seen[p.id] = true
					lookUntil = now + W.Look
					put("LookWho", if typeof(p.id) == "Instance" then (p.id :: Player).UserId else nil)
				end
			end
			put("Doing", "wander")
			if now >= lookUntil and goes(dt, speed, Vector3.new(w.x, H.Ground, w.z)) then
				if w.act == "gone" then
					Fixture.close(door, 1.3)
					phase = "gone"
					if entity then
						EnemyService.despawn(entity)
					end
					model = nil
					return nil
				elseif w.act then
					act, actUntil = w.act, now + w.seconds
					face = MournerBrain.facing(w.face)
					put("Doing", w.act)
					if w.act == "lay" then
						loaf()
					elseif w.act == "key" then
						Fixture.open(door, 1)
					end
					touched = w.soothes
				else
					leg += 1
				end
			end
		end
		local m = model
		if m and m.Parent then
			local feet = at + Vector3.new(0, sole, 0)
			m:PivotTo(CFrame.lookAt(feet, feet + face))
		end
		return touched
	end

	function handle.stop()
		if entity and model and model.Parent then
			EnemyService.despawn(entity)
		end
		model, phase = nil, "gone"
	end
	function handle.phase(): string
		return phase
	end
	function handle.at(): Vector3
		return at
	end
	return handle
end

return OldWoman
