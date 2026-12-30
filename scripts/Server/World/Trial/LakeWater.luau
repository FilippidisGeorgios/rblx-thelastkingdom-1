--!strict
--[[
	Trial.LakeWater
	The water of the Drowned Yards itself (docs/systems/DrownedYards.md): it lies in the terrain, and this lets it down when a
	sluice opens. How high it stands at any moment is said on the Workspace (Shared/World/Lake), and everybody works from that.

	Tried in Studio (2026-12-30): the terrain takes any height, not only whole cells (within 0.02 of a stud), when the share of
	water in the cell at its surface is written; one write of both yards costs about 7 ms; and twenty writes of a quarter of a stud
	each, half a second apart, are seen as one smooth sinking.

	Hollows in the ground keep their water (configs/Yards.Lake.Pools).

	Place: Forgotten Lands ONLY (Server/World/Trial; a helper, not booted).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Lake = require(ReplicatedStorage.Shared.World.Lake)

local LakeWater = {}

-- (outside Studio the terrain knows no water: the check of tools/luau turns this off, and only the height is told)
LakeWater.Real = true

local CELL = 4

-- The share of water in a cell whose floor is at `bottom`, when the water stands at `height`. Pure.
function LakeWater.share(height: number, bottom: number): number
	return math.clamp((height - bottom) / CELL, 0, 1)
end

type Slab = {
	region: Region3,
	low: Vector3,
	size: Vector3,
	solid: { { { number } } },
	material: any,
	own: { { number } }, -- by column: 0 no lake there, 1 the lake, 2 a hollow
}

export type Water = {
	set: (level: number) -> (), -- at once
	lower: (to: number, seconds: number, over: (() -> ())?) -> (), -- from where it stands, slowly
	stop: () -> (),
}

function LakeWater.new(cfg: any): Water
	local L = cfg.Lake
	local terrain = Workspace.Terrain
	local token = 0

	-- Everything of the terrain between two heights that does not change while the water does.
	local function read(from: number, to: number): Slab
		local y0, y1 = math.floor(math.min(from, to, L.PoolLevel) / CELL) * CELL, math.ceil(math.max(from, to) / CELL) * CELL
		local region = Region3.new(Vector3.new(L.X0, y0, L.Z0), Vector3.new(L.X1, math.max(y1, y0 + CELL), L.Z1)):ExpandToGrid(CELL)
		local ch = terrain:ReadVoxelChannels(region, CELL, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
		local size: Vector3 = ch.Size
		local low = region.CFrame.Position - region.Size / 2
		local own: { { number } } = table.create(size.X)
		for x = 1, size.X do
			local row = table.create(size.Z, 0)
			for z = 1, size.Z do
				local px, pz = low.X + (x - 0.5) * CELL, low.Z + (z - 0.5) * CELL
				if cfg.wet(px, pz) then
					row[z] = 1
					for _, p in L.Pools do
						if (px - p.x) ^ 2 + (pz - p.z) ^ 2 < (p.r + 3) ^ 2 then
							row[z] = 2
						end
					end
				end
			end
			own[x] = row
		end
		return { region = region, low = low, size = size, solid = ch.SolidOccupancy, material = ch.SolidMaterial, own = own }
	end

	local function write(slab: Slab, level: number)
		local size, solid = slab.size, slab.solid
		local liquid = table.create(size.X)
		for x = 1, size.X do
			local plane = table.create(size.Y)
			for y = 1, size.Y do
				local bottom = slab.low.Y + (y - 1) * CELL
				local lake, pool = LakeWater.share(level, bottom), LakeWater.share(math.max(level, L.PoolLevel), bottom)
				local row, stone, own = table.create(size.Z, 0), solid[x][y], slab.own[x]
				for z = 1, size.Z do
					if own[z] > 0 and stone[z] < 1 then
						row[z] = if own[z] == 2 then pool else lake
					end
				end
				plane[y] = row
			end
			liquid[x] = plane
		end
		terrain:WriteVoxelChannels(slab.region, CELL, { SolidMaterial = slab.material, SolidOccupancy = solid, LiquidOccupancy = liquid })
	end

	return {
		set = function(level: number)
			token += 1
			local was = Lake.level() or L.Levels[1]
			Lake.set(level, level, 0)
			if LakeWater.Real and math.abs(was - level) > 0.01 then
				write(read(was, level), level)
			end
		end,

		lower = function(to: number, seconds: number, over: (() -> ())?)
			token += 1
			local mine = token
			local from = Lake.level() or L.Levels[1]
			Lake.set(from, to, seconds)
			task.spawn(function()
				local slab = if LakeWater.Real then read(from, to) else nil
				for i = 1, L.Writes do
					task.wait(seconds / L.Writes)
					if token ~= mine then
						return
					end
					if slab then
						write(slab, if i == L.Writes then to else Lake.level() or to)
					end
				end
				if over then
					over()
				end
			end)
		end,

		stop = function()
			token += 1
		end,
	}
end

return LakeWater
