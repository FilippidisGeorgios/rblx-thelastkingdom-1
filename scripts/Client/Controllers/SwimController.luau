--!strict
--[[
	SwimController (2026-12-30)
	Your own body in the lake of the Drowned Yards (docs/systems/DrownedYards.md). Roblox swims by itself; what it does not do is done
	here:

	  AT THE SURFACE   whoever looks down and pushes ahead would dive. In this lake nobody dives: the push is laid flat, and whoever
	                   fell in deep is lifted to where a swimmer lies (Roblox would leave him down there while he swims on).
	  OUT OF IT        push against an edge, or press jump before one, and you are up on it: at once, half a second, as somebody
	                   hauls himself out who knows what is in the water. Every raft, wall, roof and stair that can be stood on can be
	                   climbed (Shared/World/Ledge says where), up to `Swim.High` studs over the water. The same for keys, a gamepad
	                   and a thumb.
	  THE EYES         a hand's breadth over the black water, up and down with it and with every stroke; what you hold is put away.
	                   Roblox lays a swimmer down, and "over his head" with him: so they are said in the world's own directions.

	The client owns its body's physics, so no message is needed for any of it: the server sees who is in the water by itself.

	Place: client, both places (the lobby has no lake). Folder: Client/Controllers, booted by the Loader.
	Numbers: configs/Yards.Swim.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ViewController = require(script.Parent.ViewController)

local Config = require(ReplicatedStorage.Shared.Config)
local Lake = require(ReplicatedStorage.Shared.World.Lake)
local Ledge = require(ReplicatedStorage.Shared.World.Ledge)

local SwimController = {}

SwimController.Name = "SwimController"

local STEP = "TLK_Swim"
local FEET = 3 -- from the middle of a body to its soles
local TOUCH = 1.9 -- so near before the body something solid is an edge it pushes against
local ASKED = 0.28 -- a press of the jump key counts for so long

type Climb = { from: Vector3, to: Vector3, facing: CFrame, began: number, seconds: number, dir: Vector3, root: BasePart, humanoid: Humanoid }

local player = Players.LocalPlayer
local cfg: any = nil

local climbing: Climb? = nil
local pushing: Vector3? = nil -- which way, flat, while in the water
local pushed = 0 -- for how long against an edge
local asked = -math.huge
local rested = -math.huge -- no new climb before that
local strokes = 0
local was = false -- in the water at the last picture

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Your body, while it is yours to move.
local function own(): (Humanoid?, BasePart?, Model?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and humanoid and root and root:IsA("BasePart")) then
		return nil, nil, nil
	end
	if humanoid.Health <= 0 or root.Anchored or character:GetAttribute("Caught") ~= nil or character:GetAttribute("ScenePose") ~= nil then
		return nil, nil, nil
	end
	return humanoid, root, character
end

--==========================================================================
-- What can be climbed
--==========================================================================
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = true
solid.IgnoreWater = true

local function cast(from: Vector3, way: Vector3): (Vector3?, Vector3?)
	local hit = Workspace:Raycast(from, way, solid)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

--[[
	Has a body room to stand on `top`? Felt with rays, not with a box: GetPartBoundsInBox knows a round tower only as the square
	round it. (Not down to its soles: a roof slopes.) `top` was found by a ray from above, so the middle is not inside of anything.
]]
local WIDE, CORNER = 0.85, 0.6
local AROUND = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
local function fits(top: Vector3): boolean
	local high = cfg.Swim.Room
	for _, y in { 1.2, 2.7, high - 0.8 } do
		for _, d in AROUND do
			if cast(top + Vector3.new(0, y, 0), d * WIDE) then
				return false
			end
		end
	end
	for x = -1, 1 do
		for z = -1, 1 do
			if (x == 0) == (z == 0) and cast(top + Vector3.new(x * CORNER, 1.1, z * CORNER), Vector3.new(0, high - 1.1, 0)) then
				return false
			end
		end
	end
	return true
end

-- Everybody's body is left out: nobody climbs a friend.
local function leaveOut()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, m in Workspace:GetChildren() do
		if m.Name == "SpawnedUnit" then -- (every one of the dead is a model of that name)
			table.insert(list, m)
		end
	end
	solid.FilterDescendantsInstances = list
end

-- The edge straight ahead, near enough to push against: which way it is to be climbed.
local function edgeAhead(at: Vector3, dir: Vector3, level: number): Vector3?
	for _, y in { level - 0.25, level - 1.3 } do
		local hit = Workspace:Raycast(Vector3.new(at.X, y, at.Z), dir * TOUCH, solid)
		if hit then
			local into = -flat(hit.Normal)
			if into.Magnitude > 0.3 and into.Unit:Dot(dir) > 0.3 then
				return into.Unit
			end
			return dir
		end
	end
	return nil
end

-- For a body whose middle is at `at` and that wants to go `dir`: what it could stand on there, which way it goes up, and whether it
-- has the edge before it already.
local function ledge(at: Vector3, dir: Vector3, level: number): (Vector3?, Vector3, boolean)
	leaveOut()
	local into = edgeAhead(at, dir, level)
	local way = into or dir
	local top = Ledge.find(cast, fits, at, way, level, cfg.Swim)
	if not top and into then
		-- (a corner, a pile: not straight into its side, but the way one pushes)
		way = dir
		top = Ledge.find(cast, fits, at, way, level, cfg.Swim)
	end
	return top, way, into ~= nil
end
SwimController.ledge = ledge -- (tools/luau/checks/yards_climb.js asks it all over the lake)

local function begin(humanoid: Humanoid, root: BasePart, top: Vector3, dir: Vector3, level: number)
	local over = math.max(0, top.Y - level)
	climbing = {
		from = root.Position,
		to = top + Vector3.new(0, FEET + 0.1, 0),
		facing = CFrame.lookAlong(Vector3.zero, dir), -- (upright: a swimmer lies on his belly)
		began = os.clock(),
		seconds = cfg.Swim.Seconds * (0.78 + 0.11 * over),
		dir = dir,
		root = root,
		humanoid = humanoid,
	}
	pushed = 0
	asked = -math.huge
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	ViewController.jolt(-1.5, 1.1 * (if math.random() < 0.5 then 1 else -1))
end

local function finish(c: Climb, arrived: boolean)
	climbing = nil
	rested = os.clock() + 0.2
	if c.humanoid.Parent and c.humanoid.Health > 0 and not c.root.Anchored then
		c.root.AssemblyLinearVelocity = if arrived then c.dir * 3 else Vector3.zero
		c.humanoid:ChangeState(if arrived then Enum.HumanoidStateType.Running else Enum.HumanoidStateType.Freefall)
		if arrived then
			ViewController.jolt(-1, 0)
		end
	end
end

--==========================================================================
-- Before the physics
--==========================================================================
local function stepBody(dt: number)
	local c = climbing
	if c then
		if not c.root.Parent or c.root.Anchored or c.humanoid.Health <= 0 or player.Character ~= c.root.Parent then
			finish(c, false)
			return
		end
		local share = (os.clock() - c.began) / c.seconds
		c.root.CFrame = CFrame.new(Ledge.way(c.from, c.to, share)) * c.facing
		c.root.AssemblyLinearVelocity = Vector3.zero
		c.root.AssemblyAngularVelocity = Vector3.zero
		if share >= 1 then
			finish(c, true)
		end
		return
	end
	local now = os.clock()
	local humanoid, root = own()
	local level = Lake.level()
	if not (humanoid and root and level) or now < rested or not Lake.has(root.Position, level) then
		pushed = 0
		return
	end
	local dir = pushing
	local wants = now - asked < ASKED
	if not dir and wants then
		-- (jump with no key held: whatever is before the eyes)
		local camera = Workspace.CurrentCamera
		local look = if camera then flat(camera.CFrame.LookVector) else flat(root.CFrame.LookVector)
		dir = if look.Magnitude > 0.05 then look.Unit else nil
	end
	if not dir then
		pushed = 0
		return
	end
	-- (looked for ten times a second, and at once when jump is pressed)
	pushed += dt
	if not wants and pushed < cfg.Swim.Push then
		return
	end
	local top, way, touching = ledge(root.Position, dir, level)
	if top and (wants or touching) then
		begin(humanoid, root, top, way, level)
	else
		pushed = 0
	end
end

--==========================================================================
-- At every picture, after the keys have been read
--==========================================================================
local function stepPush(dt: number)
	local humanoid, root = own()
	if climbing then
		if humanoid then
			humanoid:Move(Vector3.zero, false)
		end
		ViewController.afloat(nil, 0)
		return
	end
	local level = if root then Lake.level() else nil
	if not (humanoid and root and level and Lake.has(root.Position, level)) then
		pushing = nil
		was = false
		return
	end
	if not was then
		was = true
		strokes = 0
	end
	-- the keys go where the eyes look: laid flat, as strong as they were pushed
	local S = cfg.Swim
	local v = humanoid.MoveDirection
	local way = flat(v)
	local deep = level - S.Lies - root.Position.Y
	local lift = Vector3.new(0, math.clamp(deep * S.Lifts, -0.6, 1), 0)
	if v.Magnitude > 0.05 and way.Magnitude > 0.01 then
		pushing = way.Unit
		local go = way.Unit * math.min(1, v.Magnitude) + lift
		humanoid:Move(if go.Magnitude > 1 then go.Unit else go, false)
	else
		pushing = nil
		if deep > 0.4 then
			humanoid:Move(lift, false)
		end
	end
	-- the eyes: low over the water, up and down with it; each stroke lifts them and leans them
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	strokes += dt * (if speed > 3 then 0.86 else 0.3)
	local much = if speed > 3 then 1 else 0.45
	local swell = 0.07 * math.sin(os.clock() * 1.35)
	local s = strokes * 2 * math.pi
	local high = math.min(level + S.Eyes + swell + 0.1 * much * math.sin(2 * s) - root.Position.Y, S.Neck)
	local camera = Workspace.CurrentCamera
	local look = if camera then flat(camera.CFrame.LookVector) else Vector3.zero
	local ahead = if look.Magnitude > 0.05 then look.Unit else Vector3.zero
	local side = Vector3.new(-ahead.Z, 0, ahead.X)
	ViewController.afloat(Vector3.new(0, high, 0) + ahead * 0.34 + side * (0.05 * much * math.sin(s)), 1.6 * much * math.sin(s))
end

-- What is so just now, for a check (nothing in the game asks).
function SwimController.state(): any
	return { climbing = climbing ~= nil, pushing = pushing, pushed = pushed, wet = was }
end

function SwimController.Init() end

function SwimController.Start()
	cfg = Config.get("Yards")
	RunService.PreSimulation:Connect(stepBody)
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Character.Value + 6, stepPush)
	UserInputService.JumpRequest:Connect(function()
		asked = os.clock()
	end)
end

return SwimController
