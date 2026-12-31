--!strict
--[[
	Trial task: `rowslit` (a deed of area 7)
	Every one of the seven women of the Weeping Rows sits at her own table, by the light somebody has lit in her window. Nobody is told that
	it can be done. `Trial/Rows` counts them (`ctx.shared.rowsHome`); this one waits, and pays (`prize`: a configs/Loot table).

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local LootService = require(script.Parent.Parent.LootService)

local RowsLit = {}

function RowsLit.create(ctx: any, def: any)
	local running = false
	return {
		start = function()
			running = true
			task.spawn(function()
				while running do
					task.wait(0.5)
					if running and (ctx.shared.rowsHome or 0) >= 7 then
						running = false
						if def.prize and ctx.shared.rowsLast then
							LootService.grantAll(def.prize, ctx.shared.rowsLast + Vector3.new(0, 4, 0))
						end
						ctx.done()
					end
				end
			end)
		end,
		stop = function()
			running = false
		end,
	}
end

return RowsLit
