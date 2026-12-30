--[[
	PlayEyes (tools/play): the hands of whoever tries the game from outside, on the client's side. Never part of the game.

	PlaySetup puts it into the player's PlayerGui; there it has the same modules as the running game (the Studio tool's own
	code has another set). Orders come as an attribute of the player (PlayClient gives `_G.eyes`):

	    _G.eyes("show", { move = "sword_back", at = 0.25, seconds = 6 })   makes that cut of the chain and stands still at that
	                                                 moment of its stroke: photograph it (nobody is struck: only the picture)
	    _G.eyes("freeze", { at = 0.268, seconds = 6 })   the next cut that YOU make stands still there
	    _G.eyes("call", { path = "Controllers.BodyAnimController", fn = "localCut", args = {} })
	    _G.eyes("cut")                                   which cut runs, how far it is
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local BodyAnim = require(client.Controllers.BodyAnimController) :: any

local cmds: { [string]: (a: any) -> any } = {}

local freeze: { at: number, seconds: number, move: string? }? = nil
RunService:BindToRenderStep("TLK_PlayFreeze", Enum.RenderPriority.Camera.Value - 40, function(dt)
	local f = freeze
	if not f then
		return
	end
	local move, at = BodyAnim.localCut()
	if move and (f.move == nil or f.move == move) and at >= f.at - dt / 2 then
		freeze = nil
		BodyAnim.stop(f.seconds)
		player:SetAttribute("TLKFroze", ("%s %.3f"):format(move, at))
	end
end)

function cmds.freeze(a)
	player:SetAttribute("TLKFroze", nil)
	freeze = { at = a.at, seconds = a.seconds or 6, move = a.move }
	return "waits"
end
function cmds.show(a)
	local t0 = os.clock()
	while BodyAnim.localCut() ~= nil and os.clock() - t0 < 12 do
		task.wait()
	end
	for _ = 1, 6 do
		BodyAnim.playLocalSwing()
		local move = BodyAnim.localCut()
		if move == nil then
			return "no blade is in the hand"
		elseif move == a.move then
			player:SetAttribute("TLKFroze", nil)
			freeze = { at = a.at, seconds = a.seconds or 6, move = move }
			while freeze and os.clock() - t0 < 15 do
				task.wait()
			end
			return tostring(player:GetAttribute("TLKFroze"))
		end
		while true do
			local now, at = BodyAnim.localCut()
			if now == nil or at >= 0.5 then
				break
			end
			task.wait()
		end
	end
	return "it did not come"
end
function cmds.cut()
	local move, at, began = BodyAnim.localCut()
	return ("%s %s %s"):format(tostring(move), tostring(at), tostring(began))
end
function cmds.call(a)
	local m: any = client
	for _, name in string.split(a.path, ".") do
		m = m[name]
	end
	return (require(m) :: any)[a.fn](table.unpack(a.args or {}))
end

local function said(v: any): string
	if typeof(v) == "table" then
		local ok, text = pcall(HttpService.JSONEncode, HttpService, v)
		if ok then
			return text
		end
		local parts = {}
		for k, x in v do
			table.insert(parts, tostring(k) .. "=" .. tostring(x))
		end
		return table.concat(parts, " ")
	end
	return tostring(v)
end

player:GetAttributeChangedSignal("TLKEyesCmd"):Connect(function()
	local text = player:GetAttribute("TLKEyesCmd")
	if type(text) ~= "string" or text == "" then
		return
	end
	local order = HttpService:JSONDecode(text)
	local fn = cmds[order.cmd]
	local ok, answer = pcall(function()
		return if fn then said(fn(order.a or {})) else "no such command: " .. tostring(order.cmd)
	end)
	player:SetAttribute("TLKEyesAns", ("%d:%s%s"):format(order.n, if ok then "" else "ERROR ", tostring(answer)))
end)
player:SetAttribute("TLKEyesAns", "ready")
