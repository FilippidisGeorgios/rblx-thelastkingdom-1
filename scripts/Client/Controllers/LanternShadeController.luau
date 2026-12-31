--!strict
--[[
	LanternShadeController (2026-12-27)

	The lantern hangs on the belt, an arm's length from the player's own hands. What it lights ten steps away is right, and
	so the blade and the hand beside it burned white like a lamp. While a lantern burns in a dark place (below the ground, in the King's
	Wood) this client draws ITS OWN hands and weapon darker, as an eye that is used to the dark would see them. Nobody
	else sees it, nothing is lit less, and it is put back outside.

	THE OTHER WAY ROUND (2026-12-27): in the yards and the houses, where there is other light, the same lantern made every pale wall a
	white sheet, and the widow's house (area 7) had no night left in it. There a lantern gives `Lantern.Outside` of its light.

	A BURNING TORCH (2026-12-31, the Pest House: World/TorchService) is held as near to the hand and is brighter: the same shade for it.
	What becomes of its flame and its light is Controllers/FlameController's. A lantern in that house gives what it gives in any house: there
	the torch is the light.

	THE LANTERNS OF THE OTHERS (2026-12-30, the developer: with many players "the whole place is lit very easily"). In the dark each
	of them gives a share of its light and of its reach on this screen, and those that stand together share one amount
	(Shared/LanternLight). While you lie fallen and look over a friend's shoulder, that friend's lantern is yours. They cast no shadow: so short a light does not reach through the earth, and eight shadow-casting
	lights in one passage are dear. The player's own does cast one: a shape between your light and the wall is the size of the wall.

	A blade is a SpecialMesh (VertexColor) or a mesh with a SurfaceAppearance (Color); a hand is drawn with the player's own
	shirt and skin (Shirt.Color3, BodyColors).

	Place: client (Forgotten Lands). Folder: Client/Controllers, booted by the Loader.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LanternLight = require(Shared:WaitForChild("LanternLight"))
local ViewController = require(script.Parent.ViewController)

local LanternShadeController = {}

local SHADE = 0.42
local TICK = 0.3
local OWN_LIGHT = 0.33 -- how much of a weapon's own light its owner sees

local EASE = 0.3 -- how much of the way a lantern goes at each look, toward the light it should give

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

local function isDark(at: Vector3): boolean
	return Config.get("Catacombs").isDark(at) or Config.get("Forest").contains(at)
end

-- What shines beside his own hands just now, in the dark.
local function besideFire(character: Model): boolean
	local at = character:GetPivot().Position
	local torch = character:FindFirstChild("HeldTorch")
	if torch and torch:GetAttribute("TorchLit") == true then
		return Config.get("PestHouse").isDark(at)
	end
	return character:FindFirstChild("HeldLantern") ~= nil and isDark(at)
end

-- the lanterns of the others (the player's own is DreadController's, which also makes it waver)
local function lanterns()
	local cfg = Config.get("Catacombs").Lantern
	local lights: { PointLight } = {}
	local at: { Vector3 } = {}
	local friend = ViewController.watching()
	local whole: number? = nil
	for _, other in Players:GetPlayers() do
		local body = if other ~= player then other.Character else nil
		local held = body and body:FindFirstChild("HeldLantern")
		local light = held and held:FindFirstChild("LanternLight", true)
		if body and light and light:IsA("PointLight") then
			table.insert(lights, light)
			table.insert(at, body:GetPivot().Position)
			if other == friend then
				whole = #lights
			end
		end
	end
	if #lights == 0 then
		return
	end
	local shares = LanternLight.shares(at, cfg.Others, whole)
	for i, light in lights do
		local deep = isDark(at[i])
		local lamp = light:FindFirstAncestor("HeldLantern")
		local covered = lamp ~= nil and lamp:GetAttribute("Covered") == true
		local want = cfg.Brightness * (if deep then shares[i] else cfg.Outside) * (if covered then cfg.Cover.Share else 1)
		if math.abs(light.Brightness - want) > 0.01 then
			light.Brightness += (want - light.Brightness) * EASE
		end
		light.Range = (if covered then cfg.Cover.Range else cfg.Range) * (if deep and i ~= whole then cfg.Others.Reach else 1)
		light.Shadows = cfg.Shadows and (not deep or i == whole)
	end
end

-- A blade that carries a light of its own stood in that light, and was white from end to end. The player's own eyes see
-- a third of it (it is still there for the others, and the steel has its shape again).
local function blades(character: Model)
	for _, child in character:GetChildren() do
		if child:IsA("Model") and string.sub(child.Name, 1, 7) == "Weapon_" then
			for _, d in child:GetDescendants() do
				if d:IsA("Light") and not d:GetAttribute("OwnEyes") then
					d:SetAttribute("OwnEyes", true)
					d.Brightness *= OWN_LIGHT
				end
			end
		end
	end
end

local function step()
	lanterns()
	local character = player.Character
	if character then
		blades(character)
	end
	if not character or not besideFire(character) then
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
