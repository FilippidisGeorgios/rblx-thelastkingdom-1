--!strict
--[[
	PromptController
	Shows the game's own "press E" (UI/PromptUi) for the ONE thing the player can use from where they stand, in place of
	Roblox's grey box and Roblox's own idea of "near".

	Roblox shows a prompt while its point is on the screen and within its reach. In first person that fails twice: right at a
	table its point is under the player's eyes, off the screen, so the E goes out just when one comes near; and it shines
	through walls. So every prompt is kept shut on this client (its reach is 0 here) and this module opens one: the best by
	Shared/PromptRule (near enough, before the player, nothing solid between: configs/Prompts). The open one is given a reach
	that cannot fail, and its unseen mark is carried before the player's eyes while it is open, so Roblox keeps it on the
	screen. All of it is on this client only: the server keeps the prompt as it was made and still judges the press itself.

	A prompt whose point is on something that can be seen is opened in its place (its thing must not move).

	WHO CAN USE IT. A prompt may say what it asks for (attribute `Needs`): a candle has fire only for somebody whose torch is out.
	Whoever knows the answer gives it once (`PromptController.needs`); a prompt that is not for this player is not opened, so that no E
	stands there that does nothing. The server asks the same question again when the key was held.

	With `Style = Custom` Roblox keeps the key and the hold and leaves the drawing to us; one that was made without it (the
	racks and doors of the Hub, anything from the toolbox) is told so here.

	Place: shared client (both places).

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.PromptController
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local PromptUi = require(Client.UI.PromptUi)
local Config = require(ReplicatedStorage.Shared.Config)
local PromptRule = require(ReplicatedStorage.Shared.PromptRule)

local PromptController = {}

PromptController.Name = "PromptController"

local OPEN = 60 -- the reach of the one that is open: it is before the eyes, this cannot fail
local AHEAD = 4 -- studs before the eyes its mark is carried

type Known = {
	prompt: ProximityPrompt,
	own: number, -- the reach it was made with
	home: Vector3?, -- where its mark belongs, while it is carried
	links: { RBXScriptConnection },
}

local known: { [ProximityPrompt]: Known } = {}
local open: Known? = nil
local answers: { [string]: (prompt: ProximityPrompt) -> boolean } = {} -- by the word in `Needs`

local function ours(prompt: ProximityPrompt): boolean
	return prompt.Style == Enum.ProximityPromptStyle.Custom
end

local function setReach(prompt: ProximityPrompt, studs: number)
	prompt.MaxActivationDistance = studs
end

-- the unseen part a prompt hangs on, when it has nothing else on it: only that may be carried about
local function mark(prompt: ProximityPrompt): BasePart?
	local parent = prompt.Parent
	if parent and parent:IsA("BasePart") and parent.Anchored and parent.Transparency >= 1 and not parent.CanCollide and #parent:GetChildren() == 1 then
		return parent
	end
	return nil
end

local function homeOf(k: Known): Vector3?
	if k.home then
		return k.home
	end
	local parent = k.prompt.Parent
	if not parent then
		return nil
	elseif parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent:IsA("Model") then
		return parent:GetPivot().Position
	end
	return nil
end

-- Where a prompt belongs. (Its mark may be carried before the player's eyes just now: its own Position is not the answer.)
function PromptController.home(prompt: ProximityPrompt): Vector3?
	local k = known[prompt]
	return homeOf(k or { prompt = prompt, own = 0, home = nil, links = {} })
end

-- `answer` says of a prompt with `Needs = name` whether it is for this player just now.
function PromptController.needs(name: string, answer: (prompt: ProximityPrompt) -> boolean)
	answers[name] = answer
end

local function forMe(prompt: ProximityPrompt): boolean
	local needs = prompt:GetAttribute("Needs")
	local answer = if type(needs) == "string" then answers[needs] else nil
	return answer == nil or answer(prompt)
end

local function shut(k: Known)
	if k.home then
		local m = mark(k.prompt)
		if m then
			m.Position = k.home
		end
		k.home = nil
	end
	if k.prompt.Parent then
		setReach(k.prompt, 0)
	end
end

local function forget(prompt: ProximityPrompt)
	local k = known[prompt]
	if not k then
		return
	end
	for _, link in k.links do
		link:Disconnect()
	end
	known[prompt] = nil
	if open == k then
		open = nil
	end
end

local function adopt(thing: Instance)
	if not thing:IsA("ProximityPrompt") or known[thing] then
		return
	end
	local prompt = thing
	if prompt.Style == Enum.ProximityPromptStyle.Default then
		prompt.Style = Enum.ProximityPromptStyle.Custom
	end
	prompt.RequiresLineOfSight = false -- what stands in the way is our own question
	local k: Known = { prompt = prompt, own = prompt.MaxActivationDistance, home = nil, links = {} }
	known[prompt] = k
	table.insert(k.links, prompt:GetPropertyChangedSignal("MaxActivationDistance"):Connect(function()
		-- 0 and OPEN are what we write ourselves; anything else is the server's word. (Told by the value, not by a flag: in the
		-- lobby this comes a moment after the change, when a flag would long be down: every prompt there was dead.)
		local now = prompt.MaxActivationDistance
		if now ~= 0 and now ~= OPEN then
			k.own = now
			setReach(prompt, if open == k then OPEN else 0)
		end
	end))
	setReach(prompt, 0)
end

function PromptController.Init() end

function PromptController.Start()
	local player = Players.LocalPlayer
	local rule = Config.get("Prompts")
	local gui = Instance.new("ScreenGui")
	gui.Name = "Prompts"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- measured from the true middle of the screen, where the dot is
	gui.DisplayOrder = 5 -- under every panel
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local ui = PromptUi.create(gui)

	Workspace.DescendantAdded:Connect(adopt)
	Workspace.DescendantRemoving:Connect(function(thing: Instance)
		if thing:IsA("ProximityPrompt") then
			forget(thing)
		end
	end)
	for _, thing in Workspace:QueryDescendants("ProximityPrompt") do
		adopt(thing)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true

	--[[
		Is the way from the mark to this point of the body free? Asked FROM the mark: a ray does not see the solid it starts
		inside, so the chest round its own mark is never "in the way", while a wall between is. Bodies do not count, and
		neither does the thing the prompt says it belongs to (an ObjectValue `Thing` in it: a tree's trunk has hollows).
	]]
	local function free(from: Vector3, to: Vector3, character: Model, own: Instance?): boolean
		local ignore: { Instance } = { character }
		for _ = 1, 5 do
			params.FilterDescendantsInstances = ignore
			local hit = Workspace:Raycast(from, to - from, params)
			if not hit then
				return true
			end
			local thing = hit.Instance
			local body = thing:FindFirstAncestorOfClass("Model")
			local passes = false
			if thing:IsA("Terrain") then
				passes = false
			elseif own and thing:IsDescendantOf(own) then
				table.insert(ignore, own)
				passes = true
			elseif body and body:FindFirstChildOfClass("Humanoid") then
				table.insert(ignore, body)
				passes = true
			elseif PromptRule.isThing(rule, hit.Distance, (thing :: BasePart).Size) then
				table.insert(ignore, thing)
				passes = true
			end
			if not passes then
				return false
			end
		end
		return false
	end

	local function choose(): Known?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local camera = Workspace.CurrentCamera
		if not character or not root or not camera then
			return nil
		end
		local head = character:FindFirstChild("Head") :: BasePart?
		local body = root.Position
		local eye = if head then head.Position else body + Vector3.yAxis * 1.6
		local look = camera.CFrame.LookVector
		local best: Known?, least = nil, math.huge
		for prompt, k in known do
			if prompt.Enabled then
				local home = homeOf(k)
				-- (a cheap look first: nearly all of them are far away)
				if home and (home - body).Magnitude < math.max(k.own, 10) + 8 and forMe(prompt) then
					local anchor = prompt.Parent :: Instance
					local override = (prompt:GetAttribute("Reach") or anchor:GetAttribute("Reach")) :: number?
					local w = PromptRule.weigh(rule, body, eye, look, home, PromptRule.reach(rule, k.own, override))
					if w and open == k then
						w -= 0.6 -- the one that is open is not given up for a hair
					end
					local thing = prompt:FindFirstChild("Thing")
					local own = if thing and thing:IsA("ObjectValue") then thing.Value else nil
					if w and w < least and (free(home, eye, character, own) or free(home, body, character, own)) then
						best, least = k, w
					end
				end
			end
		end
		return best
	end

	local since = 0
	RunService.RenderStepped:Connect(function(dt: number)
		since += dt
		if since >= rule.Every then
			since = 0
			local best = choose()
			if best ~= open then
				local last = open
				open = best
				if last then
					shut(last)
				end
				if best then
					local m = mark(best.prompt)
					if m then
						best.home = m.Position
					end
					setReach(best.prompt, OPEN)
				end
			end
		end
		-- the mark of the open one goes before the eyes, a little under the middle
		local k = open
		local camera = Workspace.CurrentCamera
		if k and k.home and camera then
			local m = mark(k.prompt)
			if m then
				m.Position = camera.CFrame * Vector3.new(0, -0.4, -AHEAD)
			end
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if ours(prompt) then
			ui.show(prompt, inputType)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if ours(prompt) then
			ui.hide(prompt)
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt, who: Player)
		if ours(prompt) and who == player then
			ui.holdBegan(prompt)
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt: ProximityPrompt, who: Player)
		if ours(prompt) and who == player then
			ui.holdEnded(prompt)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if ours(prompt) and who == player then
			ui.done(prompt)
		end
	end)
end

return PromptController
