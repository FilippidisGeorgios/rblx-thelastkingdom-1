--[[
	In Play, on the Client: past the scenes of the beginning, and the helpers of whoever tries the game from outside.

	    return require(game.ReplicatedStorage.TLK_PlayClient)          -- (PlaySetup puts it there)
	    -- the camera is the game's again a second after that call ends (the Studio tool puts back the kind it found)
	    _G.eyes("freeze", { at = 0.268 })        what PlayEyes can do
	    _G.lookAt = Vector3                     the view turns there and stays (nil: free)
	    _G.walk({ points }, { near, t, keepLook })     _G.walkTo(goal)     _G.hop(at, look)
	    _G.shown()  _G.press(seconds?)          the prompt that is shown, held as long as it wants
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
