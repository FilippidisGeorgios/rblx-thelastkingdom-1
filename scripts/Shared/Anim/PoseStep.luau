--!strict
--[[
	PoseStep (2026-12-25)
	When a pose is written, and how much time has gone by since the last one.

	A joint of an upgraded body takes its Transform inside the physics step, so everything that poses a body by hand does it
	at `RunService.PreSimulation` (see ClipPlayer). But the time that event hands over is the PHYSICS' time, not the
	picture's: it comes in whole steps of 1/240 s, up to a third off the real one, and it is cut short when the computer is
	slow (measured: 25 pictures in 1.99 s were told 1.67 s). A walk worked out from it saw speeds that were never there, and
	a clip ran slower than the blow it belongs to.

	So: `connect(step)` calls `step(dt)` at most ONCE for each picture, still before the physics step, and `dt` is the real
	time that passed between the pictures.

	Location: ReplicatedStorage.Shared.Anim.PoseStep (client only). Used by ZombieAnimController, BodyAnimController and
	WorkPoseController.
]]

local RunService = game:GetService("RunService")

local PoseStep = {}

-- after a hitch nothing leaps further than this
local LONGEST = 0.25

local waited = 0 -- real time since the last pose
local fresh = false -- a picture has been drawn since then
local steps: { (dt: number) -> () } = {}
local running = false

local function start()
	running = true
	RunService.PreRender:Connect(function(dt: number)
		waited += dt
		fresh = true
	end)
	RunService.PreSimulation:Connect(function()
		if not fresh then
			return
		end
		fresh = false
		local dt = math.clamp(waited, 1e-3, LONGEST)
		waited = 0
		for _, step in steps do
			task.spawn(step, dt) -- a fault in one must not stop the others
		end
	end)
end

function PoseStep.connect(step: (dt: number) -> ())
	table.insert(steps, step)
	if not running then
		start()
	end
end

return PoseStep
