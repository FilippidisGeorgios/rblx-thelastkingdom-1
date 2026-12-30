--!strict
--[[
	PromptSight
	Does something solid stand between a prompt's mark and whoever wants to use it? The other half of Shared/PromptRule: that one
	is numbers only, this one asks the world. Both the client (PromptController) and the audit of the running game
	(tools/play/PlaySetup, `_G.prompts`) use it, so that what the audit finds is what a player finds.

	    PromptSight.reaches(rule, mark, eye, body, character, own)     is the way from the mark to the eyes or to the chest free

	Asked FROM the mark: a ray does not see the solid it starts inside. That is not enough for a hollow thing: a barrel's mesh
	is a shell, the ray starts in the empty middle and meets the staves from within ("a wall"), and no player ever saw the
	"Push" of a barrel. So whatever has the mark inside its box, and is no wall, is the thing itself. Bodies do not count, and
	neither does the thing the prompt says it belongs to (an ObjectValue `Thing` in it: a tree's trunk, a smith's bench).

	Location: ReplicatedStorage.Shared.PromptSight
]]

local Workspace = game:GetService("Workspace")

local PromptRule = require(script.Parent.PromptRule)

local PromptSight = {}

local way = RaycastParams.new()
way.FilterType = Enum.RaycastFilterType.Exclude
way.RespectCanCollide = true
way.IgnoreWater = true

local round = OverlapParams.new()
round.RespectCanCollide = true

-- What the mark lies in: its own thing.
local function things(rule: PromptRule.Rule, mark: Vector3): { Instance }
	local list: { Instance } = {}
	for _, part in Workspace:GetPartBoundsInBox(CFrame.new(mark), Vector3.one * 0.05, round) do
		if not PromptRule.isWall(rule, part.Size) then
			table.insert(list, part)
		end
	end
	return list
end

local function free(rule: PromptRule.Rule, from: Vector3, to: Vector3, ignore: { Instance }, own: Instance?): boolean
	for _ = 1, 5 do
		way.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(from, to - from, way)
		if not hit then
			return true
		end
		local thing = hit.Instance
		local body = thing:FindFirstAncestorOfClass("Model")
		if thing:IsA("Terrain") then
			return false
		elseif own and thing:IsDescendantOf(own) then
			table.insert(ignore, own)
		elseif body and body:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, body)
		elseif PromptRule.isThing(rule, hit.Distance, (thing :: BasePart).Size) then
			table.insert(ignore, thing)
		else
			return false
		end
	end
	return false
end

function PromptSight.reaches(rule: PromptRule.Rule, mark: Vector3, eye: Vector3, body: Vector3, character: Instance?, own: Instance?): boolean
	local ignore = things(rule, mark)
	if character then
		table.insert(ignore, character)
	end
	return free(rule, mark, eye, ignore, own) or free(rule, mark, body, ignore, own)
end

return PromptSight
