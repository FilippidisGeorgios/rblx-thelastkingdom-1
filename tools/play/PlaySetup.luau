--[[
	In Play, on the Server: puts PlayServer into the running game and gives _G.cmd, _G.dev, _G.call, _G.go, _G.area (see PlayServer).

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
