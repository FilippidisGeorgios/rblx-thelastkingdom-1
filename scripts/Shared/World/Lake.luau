--!strict
--[[
	Lake
	How high the water of the Drowned Yards stands, for both sides (docs/systems/DrownedYards.md).

	Nobody asks the terrain: a ray for the surface costs, and gives nothing where the ground has not streamed in yet. The server
	writes the water into the terrain (Server/World/Trial/LakeWater) and says on the Workspace what it does: from which height
	(`LakeFrom`) to which (`LakeTo`), when it began (`LakeAt`, server time) and for how long (`LakeFor`). Everybody works the
	height of this moment out of these four by the same line, so a float, a swimmer and the Drowned One lie on one surface.

	Location: ReplicatedStorage.Shared.World.Lake
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local Lake = {}

-- The height of the water between `from` and `to`, `now` being so long after `at`. Pure.
function Lake.between(from: number, to: number, at: number, seconds: number, now: number): number
	if seconds <= 0 then
		return to
	end
	return from + (to - from) * math.clamp((now - at) / seconds, 0, 1)
end

-- Server: from now on it goes from `from` to `to` in `seconds`.
function Lake.set(from: number, to: number, seconds: number)
	Workspace:SetAttribute("LakeFor", seconds)
	Workspace:SetAttribute("LakeAt", Workspace:GetServerTimeNow())
	Workspace:SetAttribute("LakeTo", to)
	Workspace:SetAttribute("LakeFrom", from)
end

-- Server: there is no lake (any more).
function Lake.clear()
	Workspace:SetAttribute("LakeFrom", nil)
end

-- The height of the water now (server time), or nil where there is no lake.
function Lake.level(now: number?): number?
	local from = Workspace:GetAttribute("LakeFrom")
	local to = Workspace:GetAttribute("LakeTo")
	local at = Workspace:GetAttribute("LakeAt")
	local seconds = Workspace:GetAttribute("LakeFor")
	if typeof(from) ~= "number" or typeof(to) ~= "number" or typeof(at) ~= "number" or typeof(seconds) ~= "number" then
		return nil
	end
	return Lake.between(from, to, at, seconds, now or Workspace:GetServerTimeNow())
end

-- Is the water higher than the ground at all?
function Lake.stands(level: number?): boolean
	return level ~= nil and level > 2.3
end

-- Is a body whose middle is at `root` in the water?
function Lake.has(root: Vector3, level: number?): boolean
	if not Lake.stands(level) then
		return false
	end
	local cfg = Config.get("Yards")
	return root.Y < (level :: number) + cfg.Swim.Over and cfg.wet(root.X, root.Z)
end

return Lake
