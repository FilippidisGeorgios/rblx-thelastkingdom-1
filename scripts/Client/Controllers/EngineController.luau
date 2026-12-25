--!strict
--[[
	EngineController
	Draws the siege engine of area 8 as it moves (Shared/Anim/EngineMotion says how). The server only says which act began
	and when (the model's attributes `Engine`, `EngineAt`, `EngineWind`, `EngineTo`), counts the throw, and leaves the pieces
	where the act ends; every frame between is this player's own, so the beam goes over smoothly and not in steps.

	Its sounds and the shock of it are here too, by where the player stands: the ratchet's teeth, the beam dropping into the
	axle, the box coming down, the stone landing.

	Place: client; there is an engine only in the Forgotten Lands.

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.EngineController
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EngineMotion = require(ReplicatedStorage.Shared.Anim.EngineMotion)
local AudioController = require(script.Parent.AudioController)
local ViewController = require(script.Parent.ViewController)

local EngineController = {}

EngineController.Name = "EngineController"

local TAG = "TLK_Engine"
local LINKS = 9 -- the rope from the windlass is drawn as this many straight pieces
local ROPE = Color3.fromRGB(134, 112, 80)

local function near(at: Vector3, reach: number): number
	local camera = Workspace.CurrentCamera
	return if camera then math.clamp(1 - (camera.CFrame.Position - at).Magnitude / reach, 0, 1) else 0
end

local function watch(model: Model)
	local rope: { Part } = {}
	local folder: Folder? = nil
	local loop: RBXScriptConnection? = nil
	local act, began, wind = "broken", 0, 4
	local target: Vector3? = nil
	local tooth, landed, bottomed, stoneDown = -1, false, false, false

	local function piece(name: string): Model?
		local m = model:FindFirstChild(name)
		return if m and m:IsA("Model") then m else nil
	end
	local function sound(name: string, where: string, share: number?)
		local m = piece(where)
		local at = if m then m:FindFirstChildWhichIsA("BasePart") else model:FindFirstChild(where)
		if at and at:IsA("BasePart") then
			AudioController.at(name, at, share)
		end
	end

	local function draw(t: number)
		local base = model:GetPivot()
		local pose = EngineMotion.pose(act, t, wind)
		for name, frame in { LongArm = pose.long, ShortArm = pose.short, Counter = pose.counter, Sling = pose.sling, Drum = pose.drum } do
			local m = piece(name)
			if m then
				m:PivotTo(base * frame)
			end
		end
		local stone = model:FindFirstChild("Slung")
		if stone and stone:IsA("BasePart") then
			local s = t - (EngineMotion.RELEASE :: number)
			if act == "loose" and s > 0 and target then
				local long = EngineMotion.flightTime(target)
				stone.CFrame = base * CFrame.new(EngineMotion.flight(target, math.min(s, long))) * CFrame.Angles(s * 3.1, s * 0.8, s * 1.7)
				stone.Transparency = if s < long then 0 else 1
			else
				stone.CFrame = base * pose.stone
			end
		end
		-- the rope
		if act == "broken" or (act == "seat" and t < EngineMotion.LAND) then
			for _, p in rope do
				p.Transparency = 1
			end
			return
		end
		if #rope == 0 then
			local f = Instance.new("Folder")
			f.Name = "TLK_EngineRope"
			f.Parent = Workspace
			folder = f
			for i = 1, LINKS do
				local p = Instance.new("Part")
				p.Name = "Rope"
				p.Shape = Enum.PartType.Cylinder
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
				p.Material = Enum.Material.Fabric
				p.Color = ROPE
				p.CastShadow = false
				p.Parent = f
				rope[i] = p
			end
		end
		local last = pose.ropeFrom
		for i, p in rope do
			local k = i / LINKS
			local to = pose.ropeFrom:Lerp(pose.ropeTo, k) - Vector3.new(0, pose.sag * 4 * k * (1 - k), 0)
			to = Vector3.new(to.X, math.max(to.Y, 1.3), to.Z)
			local a, b = base * last, base * to
			local long = (b - a).Magnitude
			p.Size = Vector3.new(long + 0.06, 0.19, 0.19)
			if long > 0.01 then
				p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
			end
			p.Transparency = 0
			last = to
		end
	end

	-- what is heard and felt at its moment
	local function moments(t: number)
		local base = model:GetPivot()
		if act == "seat" and not landed and t >= EngineMotion.LAND then
			landed = true
			sound("EngineThump", "Counter")
			ViewController.jolt(-0.9 * near(base.Position, 45), 0.5 * near(base.Position, 45))
		elseif act == "wind" and t > EngineMotion.HOOK then
			local _, n = EngineMotion.toothed((t - EngineMotion.HOOK) / math.max(wind - EngineMotion.HOOK, 0.1))
			if n ~= tooth then
				tooth = n
				sound("EngineTooth", "Drum")
			end
		elseif act == "loose" then
			if not bottomed and t >= (EngineMotion.RELEASE :: number) * 1.18 then
				bottomed = true
				sound("EngineThump", "Counter")
				local k = near(base.Position, 50)
				ViewController.jolt(-1.5 * k, (if math.random() < 0.5 then -1 else 1) * 0.8 * k)
			end
			local at = target
			if at and not stoneDown and t >= (EngineMotion.RELEASE :: number) + EngineMotion.flightTime(at) then
				stoneDown = true
				local k = near(base * at, 130)
				local stone = model:FindFirstChild("Slung")
				if stone and stone:IsA("BasePart") then
					local spot = Instance.new("Part")
					spot.Anchored = true
					spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
					spot.Transparency = 1
					spot.Size = Vector3.one
					spot.CFrame = base * CFrame.new(at)
					spot.Parent = folder or Workspace
					AudioController.at("EngineStone", spot)
					task.delay(7, function()
						spot:Destroy()
					end)
				end
				ViewController.jolt(-2.6 * k, (if math.random() < 0.5 then -1 else 1) * 1.6 * k)
			end
		end
	end

	local lasts: { [string]: () -> number } = {
		seat = function()
			return EngineMotion.SEAT
		end,
		wind = function()
			return wind
		end,
		loose = function()
			local fly = if target then EngineMotion.flightTime(target) else 0
			return math.max(EngineMotion.STILL, (EngineMotion.RELEASE :: number) + fly) + 0.1
		end,
	}

	local function begin()
		local to = model:GetAttribute("Engine")
		act = if typeof(to) == "string" then to else "broken"
		began = tonumber(model:GetAttribute("EngineAt")) or 0
		wind = tonumber(model:GetAttribute("EngineWind")) or 4
		local where = model:GetAttribute("EngineTo")
		target = if typeof(where) == "Vector3" then where else nil
		tooth, landed, bottomed, stoneDown = -1, false, false, false
		if loop then
			loop:Disconnect()
			loop = nil
		end
		local long = lasts[act]
		if not long then
			draw(0)
			return
		end
		if act == "loose" then
			sound("EngineSwing", "LongArm")
		end
		loop = RunService.RenderStepped:Connect(function()
			local t = math.max(0, Workspace:GetServerTimeNow() - began)
			draw(t)
			moments(t)
			if t > long() then
				if loop then
					loop:Disconnect()
					loop = nil
				end
			end
		end)
	end

	model:GetAttributeChangedSignal("Engine"):Connect(begin)
	-- a stone laid in the pouch arrives a moment after the act it belongs to
	model.ChildAdded:Connect(function(child)
		if child.Name == "Slung" and not loop then
			task.defer(draw, 0)
		end
	end)
	model.Destroying:Connect(function()
		if loop then
			loop:Disconnect()
			loop = nil
		end
		if folder then
			folder:Destroy()
		end
	end)
	begin()
end

function EngineController.Init() end

function EngineController.Start()
	local function add(model: Instance)
		if model:IsA("Model") and model:IsDescendantOf(Workspace) then
			watch(model)
		end
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	for _, model in CollectionService:GetTagged(TAG) do
		add(model)
	end
end

return EngineController
