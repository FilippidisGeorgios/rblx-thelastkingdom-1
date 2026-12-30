--[[
	In Play, on the Client: past the scenes of the beginning, and the helpers of whoever tries the game from outside.

	    return require(game.ReplicatedStorage.TLK_PlayClient)          -- (PlaySetup puts it there)
	    -- the camera is the game's again a second after that call ends (the Studio tool puts back the kind it found)
	    _G.eyes("freeze", { at = 0.268 })        what PlayEyes can do
	    _G.lookAt = Vector3                     the view turns there and stays (nil: free)
	    _G.walk({ points }, { near, t, keepLook })     _G.walkTo(goal)     _G.hop(at, look)
	    _G.shown()  _G.press(seconds?)          the prompt that is shown, held as long as it wants
	    _G.holdE(name, seconds?)                the prompt on the part of that name, or whose ObjectText it is
	    _G.dir(degrees)                         0 looks to -Z, 90 to +X, as in tools/luau/theatre.js
	    _G.turn(degrees, seconds)  _G.look(Vector3, seconds)      the view goes there, evenly, and is free again
	    _G.fright(kind, at, look, seconds, act?, first?)      hops there, looks that way, does `first`, calls up a fright, does `act`
    _G.walks(kind, at, degrees, seconds, walk?)      the same while they walk that way
    _G.turned(kind, at, look, back, after)      the same after they have looked at a thing and turned away; they turn back after `back`
	    _G.stand(x, z)                          the point a body's middle has when it stands on the ground there
	    _G.meet(within)                         looks away from the Huntsman until he is that near and in sight, then at him
	    _G.steer(goal, seconds)                 pushes toward a point for so long, over water too; answers where it came to
	To see it afterwards: record it (video_capture), then node tools/play/strip.js.
]]
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local p = game:GetService("Players").LocalPlayer

local t = os.clock()
while not ReplicatedFirst:GetAttribute("TLKScreenGone") and os.clock() - t < 60 do
	task.wait(0.3)
end
local Net = require(ReplicatedStorage.Shared.Net) :: any
p:SetAttribute("Through", true)
for _ = 1, 30 do
	Net.getEvent("RequestIntroSkip"):FireServer()
	task.wait(1)
	if p.Character and p.Character:GetAttribute("ScenePose") == nil then
		break
	end
end
local cam = workspace.CurrentCamera
_G.freecam = function()
	cam.CameraSubject = (p.Character :: any):FindFirstChildOfClass("Humanoid")
	cam.CameraType = Enum.CameraType.Custom
end
task.delay(1, _G.freecam)
_G.lookAt, _G.moveDir = nil, nil
pcall(function()
	RunService:UnbindFromRenderStep("TLKLookAt")
	RunService:UnbindFromRenderStep("TLKWalk")
end)
RunService:BindToRenderStep("TLKLookAt", Enum.RenderPriority.Camera.Value - 2, function()
	if _G.lookAt then
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, _G.lookAt)
	end
end)
RunService:BindToRenderStep("TLKWalk", Enum.RenderPriority.Character.Value + 5, function()
	local h = _G.moveDir and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h then
		h:Move(_G.moveDir, false)
	end
end)
_G.root = function()
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end
_G.walk = function(points, opts)
	opts = opts or {}
	for _, q in points do
		local t0 = os.clock()
		while true do
			local r = _G.root()
			if not r then
				_G.moveDir, _G.lookAt = nil, nil -- (or the next body walks on where the last one was going)
				return "no body"
			end
			local d = Vector3.new(q.X - r.Position.X, 0, q.Z - r.Position.Z)
			if d.Magnitude < (opts.near or 1.6) then
				break
			end
			if os.clock() - t0 > (opts.t or 9) then
				_G.moveDir = nil
				return "stuck at " .. tostring(r.Position) .. " toward " .. tostring(q)
			end
			_G.moveDir = d.Unit
			if not opts.keepLook then
				_G.lookAt = r.Position + d.Unit * 12 + Vector3.new(0, 1.2, 0)
			end
			task.wait()
		end
	end
	_G.moveDir = nil
	return "there"
end
_G.walkTo = function(goal, opts)
	local path = PathfindingService:CreatePath({ AgentRadius = 1.6, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 6 })
	path:ComputeAsync(_G.root().Position, goal)
	if path.Status ~= Enum.PathStatus.Success then
		return "no path " .. path.Status.Name
	end
	local points = {}
	for i, w in path:GetWaypoints() do
		if i > 1 then
			table.insert(points, w.Position)
		end
	end
	return _G.walk(points, opts) .. " (" .. #points .. ")"
end
_G.hop = function(at, look)
	ReplicatedStorage.TLKHop:FireServer(at, look)
	task.wait(2)
	return tostring(_G.root().Position)
end
_G.shown = function()
	local out = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Enabled and d.MaxActivationDistance >= 50 then
			table.insert(out, d)
		end
	end
	return out
end
_G.press = function(seconds)
	local s = _G.shown()[1]
	if not s then
		return "nothing shown"
	end
	s:InputHoldBegin()
	task.wait(seconds or s.HoldDuration + 0.25)
	s:InputHoldEnd()
	return (s.Parent and s.Parent.Name or "") .. " | " .. s.ObjectText .. " | " .. s.ActionText
end
_G.dir = function(deg)
	local a = math.rad(deg)
	return Vector3.new(math.sin(a), 0, -math.cos(a))
end
_G.turn = function(deg, seconds)
	local from = cam.CFrame.LookVector
	local yaw, pitch = math.atan2(from.X, -from.Z), math.asin(from.Y)
	local t0 = os.clock()
	repeat
		local k = math.min(1, (os.clock() - t0) / seconds)
		local y = yaw + math.rad(deg) * k * k * (3 - 2 * k)
		_G.lookAt = cam.CFrame.Position + Vector3.new(math.sin(y) * math.cos(pitch), math.sin(pitch), -math.cos(y) * math.cos(pitch)) * 30
		task.wait()
	until k >= 1
	task.wait()
	_G.lookAt = nil
end
_G.look = function(goal, seconds)
	local from = cam.CFrame.LookVector
	local t0 = os.clock()
	repeat
		local k = math.min(1, (os.clock() - t0) / math.max(seconds, 0.01))
		local at = cam.CFrame.Position
		_G.lookAt = at + from:Lerp((goal - at).Unit, k * k * (3 - 2 * k)).Unit * 30
		task.wait()
	until k >= 1
	task.wait()
	_G.lookAt = nil
end
_G.holdE = function(name, seconds)
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and (d.ObjectText == name or (d.Parent and d.Parent.Name == name)) then
			d:InputHoldBegin()
			task.wait(seconds or d.HoldDuration + 0.2)
			d:InputHoldEnd()
			return "held: " .. d.ActionText .. " " .. d.ObjectText
		end
	end
	return "no prompt " .. name
end
_G.fright = function(kind, at, look, seconds, act, first)
	_G.freecam()
	_G.lookAt = nil
	local goal = if typeof(look) == "Vector3" then look else at + Vector3.new(0, 1.5, 0) + _G.dir(look) * 40
	ReplicatedStorage.TLKHop:FireServer(at, goal)
	task.wait(1.5)
	_G.lookAt = goal
	task.wait(0.35)
	_G.lookAt = nil
	if first then
		first()
	end
	p:SetAttribute("PlayFright", kind)
	local t0 = os.clock()
	if act then
		act()
	end
	task.wait(math.max(0, seconds - (os.clock() - t0)))
	_G.moveDir, _G.lookAt = nil, nil
end
-- What needs them on their way: they walk that way first, and then it is called up.
_G.walks = function(kind, at, degrees, seconds, walk)
	_G.fright(kind, at, degrees, seconds, function()
		task.wait(walk or 2)
		_G.moveDir = nil
	end, function()
		_G.moveDir = _G.dir(degrees)
		task.wait(0.45)
	end)
end
-- What needs them to have seen a thing and to have turned away: they look, turn, it is called up, and they turn back.
_G.turned = function(kind, at, look, back, after)
	_G.fright(kind, at, look, back, nil, function()
		task.wait(1)
		_G.turn(175, 0.45)
		task.wait(0.35)
	end)
	_G.turn(-175, 0.6)
	task.wait(after)
end
_G.stand = function(x, z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 20, z), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position + Vector3.new(0, 3.1, 0) else Vector3.new(x, 5, z)
end
_G.meet = function(within)
	local function his()
		for _, m in workspace:GetChildren() do -- (every one of them is a model called SpawnedUnit)
			if m:GetAttribute("EnemyId") == "the_huntsman" then
				return m:FindFirstChild("HumanoidRootPart")
			end
		end
		return nil
	end
	local function seen(from, him)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { p.Character, him.Parent }
		for _, off in { Vector3.zero, Vector3.new(0, 2, 0), Vector3.new(0, -1.5, 0), Vector3.new(0.8, 0.5, 0), Vector3.new(-0.8, 0.5, 0) } do
			if workspace:Raycast(from, him.Position + off - from, params) then
				return false
			end
		end
		return true
	end
	local t0 = os.clock()
	local far = 0
	while os.clock() - t0 < 24 do
		local him, r = his(), _G.root()
		if him and r then
			local to = (him.Position - r.Position) * Vector3.new(1, 0, 1)
			far = to.Magnitude
			if far < 7 or (far < within and seen(cam.CFrame.Position, him)) then
				break
			end
			_G.lookAt = r.Position - to.Unit * 30 + Vector3.new(0, 1.5, 0)
		end
		task.wait()
	end
	_G.lookAt = nil
	local him = his()
	if him then
		_G.look(him.Position + Vector3.new(0, 1, 0), 0.5)
		him = his()
		_G.lookAt = him and him.Position + Vector3.new(0, 1, 0)
	end
	return ("%.0f after %.1f s"):format(far, os.clock() - t0)
end
_G.steer = function(goal, seconds)
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		local r = _G.root()
		if not r then
			break
		end
		local d = (goal - r.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude < 1.2 then
			break
		end
		_G.moveDir = d.Unit
		task.wait()
	end
	_G.moveDir = nil
	local r = _G.root()
	return if r then ("%.1f, %.1f, %.1f after %.1f s"):format(r.Position.X, r.Position.Y, r.Position.Z, os.clock() - t0) else "no body"
end
local HttpService = game:GetService("HttpService")
local n = 0
_G.eyes = function(name, a)
	n += 1
	local mine = n
	p:SetAttribute("TLKEyesCmd", HttpService:JSONEncode({ n = mine, cmd = name, a = a or {} }))
	local t0 = os.clock()
	repeat
		task.wait(0.03)
		local s = p:GetAttribute("TLKEyesAns")
		if type(s) == "string" and string.match(s, "^" .. mine .. ":") then
			return (string.gsub(s, "^" .. mine .. ":", "", 1))
		end
	until os.clock() - t0 > 20
	return "no answer"
end
return "client " .. tostring((p.Character :: any):GetPivot().Position) .. " quality " .. tostring(p:GetAttribute("GfxQuality"))
