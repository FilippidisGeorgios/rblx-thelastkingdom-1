--!strict
--[[
	CatacombMaze
	The floor plan of the Catacombs as a graph: see Shared/World/CatacombMaze, where it lives since 2026-12-30. (The plan was always
	known to every client, configs/CatacombsMaze; now the client reads it by the same rules, to know how far along the passages the
	one who hunts is: Client/Controllers/FrightController.) The server's own modules go on asking for it here.

	Place: both places (pure; Server/Domain).
]]

local CatacombMaze = require(game:GetService("ReplicatedStorage").Shared.World.CatacombMaze)

export type Cell = CatacombMaze.Cell
export type Step = CatacombMaze.Step
export type Maze = CatacombMaze.Maze

return CatacombMaze
