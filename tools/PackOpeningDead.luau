--!strict
--[[
	PackOpeningDead.luau (2026-12-26)

	WHERE  the gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.PackOpeningDead.Source)()             says what it would send
	       loadstring(bundle.__Tools.PackOpeningDead.Source)()("upload")                    sends it to the group (permanent)
	       loadstring(bundle.__Tools.PackOpeningDead.Source)()("upload", { "living_king" })  only these bodies, in a pack of their own

	The dead of the opening scene (configs/Opening.TheDead: `body`), as they are met in the castle: one skin each, nothing in
	their hands. A pack of their own, so that a new body does not mean the whole castle again (tools/PackOpening).
	tools/LoadOpening.luau takes it out in the lobby place and puts it in the place of the older ones.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GROUP = 32361153

local cfg = require((ReplicatedStorage :: any).Config.Opening:Clone()) :: any
local pack = Instance.new("Folder")
pack.Name = "OpeningDead"
local report = {}
local function add(body: string)
	if not pack:FindFirstChild(body) then
		local m = ((ServerStorage :: any).Assets.Undead:FindFirstChild(body) :: Model):Clone()
		assert(m:GetAttribute("OneBody"), body .. " is not a body of one skin")
		for _, x in m:GetDescendants() do
			if x:IsA("BasePart") then
				x.CanCollide, x.CanQuery, x.CanTouch, x.Massless = false, false, false, true
				x.Anchored = x.Name == "HumanoidRootPart"
			elseif x:IsA("LuaSourceContainer") or x:IsA("Sound") then
				x:Destroy()
			end
		end
		m:PivotTo(CFrame.new(0, 2.5, 0))
		m.Parent = pack
		table.insert(report, ("%s %d"):format(body, #m:GetDescendants()))
	end
end

return function(what: string?, only: { string }?): string
	local bodies = only
	if not bodies then
		bodies = {}
		for _, d in cfg.TheDead do
			table.insert(bodies :: { string }, d.body)
		end
	end
	for _, body in bodies :: { string } do
		add(body)
	end
	if what ~= "upload" then
		pack:Destroy()
		return table.concat(report, "\n")
	end
	local result, id = (AssetService :: any):CreateAssetAsync(pack, Enum.AssetType.Model, {
		Name = if only then "opening scene, " .. table.concat(only, " ") else "opening scene, the dead",
		Description = "People of the opening scene in the lobby",
		CreatorId = GROUP,
		CreatorType = Enum.AssetCreatorType.Group,
	})
	pack:Destroy()
	return tostring(result) .. " " .. tostring(id)
end
