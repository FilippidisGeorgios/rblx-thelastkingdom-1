--!strict
--[[
	LanternShadeController (2026-12-27)

	The lantern hangs on the belt, an arm's length from the player's own hands. What it lights ten steps away is right, and
	so the blade and the hand beside it burned white like a lamp. While a lantern burns in a dark place (below the ground, in the King's
	Wood) this client draws ITS OWN hands and weapon darker, as an eye that is used to the dark would see them. Nobody
	else sees it, nothing is lit less, and it is put back outside.

	A blade is a SpecialMesh (VertexColor) or a mesh with a SurfaceAppearance (Color); a hand is drawn with the player's own
	shirt and skin (Shirt.Color3, BodyColors).

	Place: client (Forgotten Lands). Folder: Client/Controllers, booted by the Loader.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local LanternShadeController = {}

local SHADE = 0.42
local TICK = 0.3

local player = Players.LocalPlayer
local was: { [Instance]: { [string]: { from: any, to: any } } } = {}

local function dark(value: any): any
	if typeof(value) == "Vector3" then
		return value * SHADE
	end
	return Color3.new(value.R * SHADE, value.G * SHADE, value.B * SHADE)
end

local function shade(instance: Instance, prop: string)
	local now = (instance :: any)[prop]
	local mine = was[instance] or {}
	was[instance] = mine
	if mine[prop] and mine[prop].to == now then
		return
	end
	-- (new, or somebody gave it another colour since: a skin of the blade)
	local to = dark(now)
	;(instance :: any)[prop] = to
	mine[prop] = { from = now, to = (instance :: any)[prop] }
end

local function back()
	for instance, mine in was do
		for prop, kept in mine do
			if instance.Parent and (instance :: any)[prop] == kept.to then
				(instance :: any)[prop] = kept.from
			end
		end
	end
	table.clear(was)
end

local function step()
	local character = player.Character
	local held = character and character:FindFirstChild("HeldLantern")
	if not character or not held then
		if next(was) then
			back()
		end
		return
	end
	local at = character:GetPivot().Position
	local inDark = at.Y < (Config.get("Catacombs").DarkBelow or -20) or Config.get("Forest").contains(at)
	if not inDark then
		if next(was) then
			back()
		end
		return
	end
	for _, child in character:GetChildren() do
		if child:IsA("Shirt") then
			shade(child, "Color3")
		elseif child:IsA("BodyColors") then
			shade(child, "RightArmColor3")
			shade(child, "LeftArmColor3")
		elseif child:IsA("Model") and string.sub(child.Name, 1, 7) == "Weapon_" then
			for _, d in child:GetDescendants() do
				if d:IsA("SpecialMesh") then
					shade(d, "VertexColor")
				elseif d:IsA("SurfaceAppearance") then
					shade(d, "Color")
				end
			end
		end
	end
end

function LanternShadeController.Init() end

function LanternShadeController.Start()
	player.CharacterAdded:Connect(function()
		table.clear(was)
	end)
	task.spawn(function()
		while true do
			pcall(step)
			task.wait(TICK)
		end
	end)
end

return LanternShadeController
