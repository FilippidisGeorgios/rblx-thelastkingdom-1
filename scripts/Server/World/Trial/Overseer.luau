--!strict
--[[
	Trial.Overseer
	The Overseer of the Great Pit on the server (docs/systems/GreatPit.md): his body, his brain, and what his light falls on.

	He is not one of the dead. He has no entity, no blow and no arrow reaches him, and nobody moves him here. The brain
	(Domain/OverseerBrain) says what he begins to do; it is written on his model (Shared/World/Lamp.write), and every screen poses
	him from it (Client/Controllers/OverseerController). The server works out from the same words where his lamp hangs at this moment,
	and is asked for each body how much of it the light reaches (`lit`).

	`create` returns nil when his body is not on the shelf (tools/BuildPit "body").

	Place: Forgotten Lands ONLY (Server/World/Trial), a helper of Trial/Pit: not booted.
]]

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Lamp = require(game:GetService("ReplicatedStorage").Shared.World.Lamp)
local Scaling = require(game:GetService("ReplicatedStorage").Shared.Scaling)
local OverseerBrain = require(script.Parent.Parent.Parent.Domain.OverseerBrain)

local Overseer = {}

export type Hooks = {
	took: (id: string) -> (), -- the hook has somebody
	say: (word: string) -> (), -- "Heard", "Looks" (configs/Pit.Words)
}

local function bodyOf(P: any): Model?
	local assets = ServerStorage:FindFirstChild("Assets")
	local store = assets and assets:FindFirstChild("Undead")
	local master = store and store:FindFirstChild(P.Overseer.Id)
	return if master and master:IsA("Model") then master else nil
end

function Overseer.create(P: any, road: any, shape: any, hooks: Hooks): any
	local master = bodyOf(P)
	if not master then
		return nil
	end
	local rng = Random.new()
	local brain = OverseerBrain.new(P, road, shape, function()
		return rng:NextNumber()
	end, Scaling.hunterPace())

	local model = master:Clone()
	model.Name = "Overseer"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- (every screen moves him: it must have all of him)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.RequiresNeck = false
		humanoid.EvaluateStateMachine = false
	end
	model:SetAttribute("Hunts", P.Overseer.HeartFrom) -- (whose heart beats faster near him: Client/Controllers/DreadController)
	-- (where he stands for whoever asks the server; the screens put him where he is)
	local home = Lamp.home(P)
	model:PivotTo(CFrame.lookAlong(home + Vector3.new(0, 10, 0), Lamp.way(brain.state.yaw)))
	brain.state.t = Workspace:GetServerTimeNow()
	Lamp.write(model, brain.state)
	model.Parent = Workspace

	local pose = Lamp.pose(P, road, brain.state, brain.state.t, P.Ground)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true

	local function write(state: Lamp.State)
		Lamp.write(model, state)
	end

	local handle = { model = model, brain = brain }

	-- What the light goes through: whoever lives or walks, and what is somewhere else on the screens than here (the cart: a box).
	function handle.leaveOut(list: { Instance })
		local all = table.clone(list)
		table.insert(all, model)
		params.FilterDescendantsInstances = all
	end

	-- One step. `told`: Domain/OverseerBrain.Told.
	function handle.step(t: number, told: any)
		local act = brain:update(t, told)
		if act.state then
			write(act.state)
		end
		pose = Lamp.pose(P, road, brain.state, t, road:at(told.cart).Position.Y)
		if act.say then
			hooks.say(act.say)
		end
		if act.take then
			hooks.took(act.take)
		end
	end

	function handle.pose(): Lamp.Pose
		return pose
	end
	function handle.mode(): string
		return brain.state.mode
	end

	-- How many of the four marks of a body his light reaches. `root`: its middle. `boxes`: what stands in the way besides the world.
	function handle.lit(root: Vector3, crouched: boolean, boxes: { Lamp.Box }): number
		local from = pose.lamp
		-- (a cheap look first: nearly always it is somewhere else)
		local far = (root - from).Magnitude
		if far > P.Lamp.Reach + 4 or (pose.near and far > P.Lamp.Close + 4) then
			return 0
		end
		local n = 0
		for _, m in Lamp.marks(root, from, crouched) do
			if Lamp.lights(P, pose, m) and Lamp.clear(boxes, from, m) and not Workspace:Raycast(from, m - from, params) then
				n += 1
			end
		end
		return n
	end

	function handle.show(t: number, at: Vector3, seconds: number, cart: number)
		write(brain:show(t, at, seconds, cart))
	end
	function handle.begin(t: number, cart: number)
		write(brain:begin(t, cart))
	end
	function handle.noise(at: Vector3, t: number)
		brain:noise(at, t)
	end
	function handle.stirs(t: number)
		brain:stirs(t)
	end
	function handle.looks()
		brain:looks()
	end
	function handle.red(t: number, cart: number)
		write(brain:turnsRed(t, cart))
	end
	function handle.kneel()
		brain:kneel()
	end
	function handle.ride(t: number, cart: number)
		write(brain:ride(t, cart))
	end
	function handle.gone(t: number, cart: number)
		write(brain:gone(t, cart))
	end
	function handle.stop()
		model:Destroy()
	end
	return handle
end

return Overseer
