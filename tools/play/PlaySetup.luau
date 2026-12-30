--[[
	In Play, on the Server: puts PlayServer into the running game and gives _G.cmd, _G.dev, _G.call, _G.go, _G.area (see PlayServer),
	and _G.prompts(name?): which "E" of the running game can nobody ever see, or hardly.

	    return require(game.ServerStorage.TLK_Tools.play.PlaySetup:Clone())       (loadstring is not there in a running game)

	It also puts the client's two: ReplicatedStorage.TLK_PlayClient (a module: `require` it on the Client) and PlayEyes in the
	player's PlayerGui.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

if not SSS:FindFirstChild("PlayServer") then
	local s = game:GetService("ServerStorage").TLK_Tools.play.PlayServer:Clone()
	s.Parent = SSS
end
local n = 0
_G.cmd = function(name: string, a: any?): string
	n += 1
	local mine = n
	SSS:SetAttribute("TLKCmd", HttpService:JSONEncode({ n = mine, cmd = name, a = a or {} }))
	local t = os.clock()
	repeat
		task.wait(0.05)
		local s = SSS:GetAttribute("TLKAns")
		if type(s) == "string" and string.match(s, "^" .. mine .. ":") then
			return (string.gsub(s, "^" .. mine .. ":", "", 1))
		end
	until os.clock() - t > 25
	return "no answer"
end
_G.dev = function(area: number, id: string, fn: string?, ...: any): string
	return _G.cmd("dev", { area = area, id = id, fn = fn, args = { ... } })
end
_G.call = function(path: string, fn: string, ...: any): string
	return _G.cmd("call", { path = path, fn = fn, args = { ... } })
end
_G.go = function(at: Vector3, look: Vector3?): string
	local p = Players:GetPlayers()[1]
	local r = (p.Character :: any).HumanoidRootPart
	pcall(function()
		p:RequestStreamAroundAsync(at)
	end)
	r.Anchored = true;
	(p.Character :: Model):PivotTo(if look then CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z)) else CFrame.new(at))
	task.wait(1.2)
	r.Anchored = false
	return tostring(r.Position)
end
_G.area = function(k: number): string
	for i = 1, k - 1 do
		_G.cmd("clear", { area = i })
		_G.cmd("force", { area = i })
		task.wait(0.3)
	end
	return _G.cmd("areas")
end
--[[
	For every prompt that is there now (or those whose place has `name` in it): the places round it where a body can stand, and from
	how many of them its "E" shows, by the same rule as on the screen (Shared/PromptRule, Shared/PromptSight). The worst come first.
	A thing nobody can use is found by no spec: the offline Studio does not know the inside of a mesh.
]]
_G.prompts = function(name: string?): string
	local shared = ReplicatedStorage:FindFirstChild("Shared") :: any
	local rule = require(ReplicatedStorage:FindFirstChild("Config"):FindFirstChild("Prompts")) :: any
	local PromptRule = require(shared.PromptRule) :: any
	local PromptSight = require(shared.PromptSight) :: any
	local down = RaycastParams.new()
	down.RespectCanCollide = true
	down.IgnoreWater = true
	local bodies: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(bodies, p.Character)
		end
	end
	down.FilterDescendantsInstances = bodies
	local room = OverlapParams.new()
	room.RespectCanCollide = true
	room.FilterDescendantsInstances = bodies
	local body = Instance.new("Part")
	body.Anchored, body.CanCollide, body.CanQuery, body.Transparency = true, false, false, 1
	body.Size = Vector3.new(1.6, 4, 1.6)
	body.Parent = workspace
	local rows: { { share: number, text: string } } = {}
	local n = 0
	for _, prompt in workspace:GetDescendants() do
		local on = prompt.Parent
		if not (prompt:IsA("ProximityPrompt") and on) or (name and not string.find(prompt:GetFullName(), name, 1, true)) then
			continue
		end
		local mark = if on:IsA("BasePart") then on.Position elseif on:IsA("Attachment") then on.WorldPosition elseif on:IsA("Model") then on:GetPivot().Position else nil
		if not mark then
			continue
		end
		n += 1
		local override = prompt:GetAttribute("Reach") or on:GetAttribute("Reach")
		local reach = PromptRule.reach(rule, prompt.MaxActivationDistance, override)
		local thing = prompt:FindFirstChild("Thing")
		local own = if thing and thing:IsA("ObjectValue") then thing.Value else nil
		local stands, seen = 0, 0
		for _, far in { 1.6, 2.6, 3.6, 4.6, 5.6 } do
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				local at = mark + Vector3.new(math.cos(a) * far, 3, math.sin(a) * far)
				local hit = workspace:Raycast(at, Vector3.new(0, -20, 0), down) -- (a rope hangs higher than a head)
				if not hit or hit.Normal.Y < 0.6 then
					continue
				end
				local middle = hit.Position + Vector3.new(0, 3, 0)
				body.Position = hit.Position + Vector3.new(0, 2.7, 0)
				if #workspace:GetPartsInPart(body, room) > 0 then
					continue
				end
				local eye = middle + Vector3.new(0, 1.6, 0)
				local look = if (mark - eye).Magnitude > 0.1 then (mark - eye).Unit else -Vector3.yAxis
				if PromptRule.weigh(rule, middle, eye, look, mark, reach) then
					stands += 1
					if PromptSight.reaches(rule, mark, eye, middle, nil, own) then
						seen += 1
					end
				end
			end
		end
		table.insert(rows, {
			share = if stands > 0 then seen / stands else -1,
			text = ("%s  %s %s  at %.0f,%.1f,%.0f: %s"):format(
				if stands == 0 then "NOWHERE TO STAND" elseif seen == 0 then "NOBODY SEES IT" elseif seen < stands * 0.4 then "hardly" else "ok",
				prompt.ActionText, prompt.ObjectText .. " (" .. on.Name .. ")", mark.X, mark.Y, mark.Z,
				("%d of %d places"):format(seen, stands)),
		})
		if n % 12 == 0 then
			task.wait()
		end
	end
	body:Destroy()
	table.sort(rows, function(x, y)
		return x.share < y.share
	end)
	local out = { n .. " prompts" }
	for _, row in rows do
		table.insert(out, row.text)
	end
	return table.concat(out, "\n")
end
if not ReplicatedStorage:FindFirstChild("TLKHop") then
	local hop = Instance.new("RemoteEvent")
	hop.Name = "TLKHop"
	hop.Parent = ReplicatedStorage
	hop.OnServerEvent:Connect(function(_, at, look)
		_G.go(at, look)
	end)
end
local play = game:GetService("ServerStorage").TLK_Tools.play
if not ReplicatedStorage:FindFirstChild("TLK_PlayClient") then
	local c = play.PlayClient:Clone()
	c.Name = "TLK_PlayClient"
	c.Parent = ReplicatedStorage
end
local first = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local gui = first:WaitForChild("PlayerGui")
if not gui:FindFirstChild("PlayEyes") then
	local holder = Instance.new("ScreenGui") -- (what lies in a ScreenGui that does not reset stays over a new body)
	holder.Name = "PlayEyes"
	holder.ResetOnSpawn = false
	holder.Enabled = false
	play.PlayEyes:Clone().Parent = holder
	holder.Parent = gui
end
local t = os.clock()
while os.clock() - t < 40 and not string.match(tostring(SSS:GetAttribute("TLKAns")), "^ready") do
	task.wait(0.2)
end
return "server: " .. tostring(SSS:GetAttribute("TLKAns"))
