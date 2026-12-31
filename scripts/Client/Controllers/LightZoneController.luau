--!strict
--[[
	LightZoneController
	Makes the rooms that are shut in dark: while the player stands inside a light zone (a tagged, invisible box in the
	place; see `configs/LightZones`) the flat ambient light and the sky's reflection are turned down, and they come back
	when the player leaves. Torches and fires are then the only light.

	It changes the PLACE's light, the same for every player, whatever picture quality they chose, and it touches
	only the properties `configs/LightZones` allows (a spec checks the list). It remembers the place's own values
	when it starts and returns to exactly those.

	WHERE SIGHT ENDS (a profile's `Fog`, 2026-12-30). Roblox draws `Lighting.FogEnd` only while there is no Atmosphere in
	Lighting: going in, the dark is set far away, the Atmosphere is taken out (on this screen) and the dark comes near; going
	out, the dark goes far away again and the Atmosphere is put back, thin at first (whole at once it was a jump).

	WHOSE EYES. The zone is asked for the player's own body, and for the CAMERA when that is somewhere else: whoever has fallen in
	the yard and looks over the shoulder of a friend under the ground must see the friend's dark.

	SOMETHING ELSE FOR A MOMENT (`over`, 2026-12-30). Whose eyes are under the water of the Drowned Yards has the light of that,
	wherever the boxes are: Client/Controllers/YardsController says so and takes it back.

	Streaming: the boxes are found by their tag and follow it as they stream in and out. The server may give a box another `Profile`
	while it stands (the last room of the Pest House, once its fire burns): whoever is in it sees the one go over into the other.

	Place: client (boots in both places; the Hub has no zones, so it does nothing there).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local LightZone = require(ReplicatedStorage.Shared.LightZone)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local LightZoneController = {}

LightZoneController.Name = "LightZoneController"

local log = Logger.new("LightZoneController")

local STEP_SECONDS = 0.2

-- Lighting properties a zone may change, and where each lives.
local LIGHTING_KEYS = { "Ambient", "OutdoorAmbient", "Brightness", "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" }
local FOG_KEYS = { "FogStart", "FogEnd", "FogColor" }
-- so far away that a dark which begins there is not seen: where it comes from and goes back to
local FAR_START, FAR_END = 260, 700
local HAZE_SECONDS = 1.2 -- in which the place's own haze comes back
local ELSEWHERE = 14 -- studs from the body: from here on it is not its own eyes that see

local cfg: any = nil
local parts: { [BasePart]: { profile: string, priority: number, told: RBXScriptConnection? } } = {}
local baseline: { [string]: any } = {}
local atmosphere: Atmosphere? = nil
local current: string? = nil -- the profile now applied, nil = the place's own light
local tweens: { Tween } = {}
local dark = false -- the Atmosphere is out and the dark ends the sight
local darkToken = 0
local forced: string? = nil -- the profile that wins over every box (LightZoneController.over)
local byForce = false -- the profile now applied was put on by that

local function capture()
	for _, key in LIGHTING_KEYS do
		baseline[key] = (Lighting :: any)[key]
	end
	for _, key in FOG_KEYS do
		baseline[key] = (Lighting :: any)[key]
	end
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		baseline.AtmosphereDensity = atmosphere.Density
	end
end

local register: (Instance) -> ()
function register(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local profile = instance:GetAttribute("Profile")
	if type(profile) ~= "string" or not cfg.Profiles[profile] then
		log:warn(("light zone %s has no valid Profile attribute"):format(instance:GetFullName()))
		return
	end
	local priority = instance:GetAttribute("Priority")
	local before = parts[instance]
	parts[instance] = {
		profile = profile,
		priority = if type(priority) == "number" then priority else 0,
		told = if before
			then before.told
			else instance:GetAttributeChangedSignal("Profile"):Connect(function()
				register(instance)
			end),
	}
end

-- The dark at the end of sight: near (`fog`), or away (nil).
local function setDark(fog: any?, density: number?, info: TweenInfo)
	darkToken += 1
	local token = darkToken
	if fog then
		if not dark then
			dark = true
			Lighting.FogColor = fog.Color
			Lighting.FogStart, Lighting.FogEnd = FAR_START, FAR_END
			if atmosphere then
				atmosphere.Parent = nil
			end
		end
		local near = TweenService:Create(Lighting, info, { FogStart = fog.Start, FogEnd = fog.End, FogColor = fog.Color })
		table.insert(tweens, near)
		near:Play()
		return
	end
	if not dark then
		return
	end
	local away = TweenService:Create(Lighting, info, { FogStart = FAR_START, FogEnd = FAR_END })
	table.insert(tweens, away)
	away:Play()
	task.delay(info.Time + 0.05, function()
		if token ~= darkToken then
			return -- (in again before it was gone)
		end
		dark = false
		for _, key in FOG_KEYS do
			(Lighting :: any)[key] = baseline[key]
		end
		if atmosphere then
			atmosphere.Density = 0
			atmosphere.Parent = Lighting
			local haze = TweenService:Create(atmosphere, TweenInfo.new(HAZE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Density = density or baseline.AtmosphereDensity,
			})
			table.insert(tweens, haze)
			haze:Play()
		end
	end)
end

-- Moves the light toward profile `name` (nil = the place's own) over `seconds`.
local function apply(name: string?, seconds: number)
	for _, tween in tweens do
		tween:Cancel()
	end
	tweens = {}
	local profile = if name then cfg.Profiles[name] else nil
	local info = TweenInfo.new(math.max(seconds, 0.05), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

	local goal: { [string]: any } = {}
	for _, key in LIGHTING_KEYS do
		goal[key] = if profile and profile[key] ~= nil then profile[key] else baseline[key]
	end
	local tween = TweenService:Create(Lighting, info, goal)
	table.insert(tweens, tween)
	tween:Play()

	local density = if profile and profile.AtmosphereDensity ~= nil then profile.AtmosphereDensity else baseline.AtmosphereDensity
	setDark(profile and profile.Fog, density, info)
	if atmosphere and atmosphere.Parent and baseline.AtmosphereDensity ~= nil then
		local atmo = TweenService:Create(atmosphere, info, { Density = density })
		table.insert(tweens, atmo)
		atmo:Play()
	end
end

local function step()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local list: { LightZone.Zone } = {}
	for part, info in parts do
		if part.Parent then
			table.insert(list, { id = info.profile, cframe = part.CFrame, size = part.Size, priority = info.priority })
		end
	end
	local at = root.Position + Vector3.new(0, 2, 0)
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - at).Magnitude > ELSEWHERE then
		at = camera.CFrame.Position
	end
	local zone = LightZone.pick(list, at)
	local want = forced or (if zone then zone.id else nil)
	if want == current then
		return
	end
	-- going into a room takes that room's fade in; leaving takes the room being left's fade out
	local seconds
	if current and byForce and not forced then
		seconds = cfg.Profiles[current].FadeOut -- (up out of the water: back at once, into whatever room it is)
	elseif want then
		seconds = cfg.Profiles[want].FadeIn
	else
		seconds = (current and cfg.Profiles[current].FadeOut) or 1.5
	end
	current = want
	byForce = forced ~= nil
	apply(want, seconds)
end

-- For as long as it is said, profile `name` is the light, wherever they are; nil: the boxes again.
function LightZoneController.over(name: string?)
	if forced ~= name and cfg then
		forced = name
		step()
	end
end

function LightZoneController.Init() end

function LightZoneController.Start()
	cfg = Config.get("LightZones")
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		capture()
		for _, instance in CollectionService:GetTagged(cfg.Tag) do
			register(instance)
		end
		CollectionService:GetInstanceAddedSignal(cfg.Tag):Connect(register)
		CollectionService:GetInstanceRemovedSignal(cfg.Tag):Connect(function(instance)
			local box = if instance:IsA("BasePart") then parts[instance] else nil
			if box then
				parts[instance :: BasePart] = nil
				if box.told then
					box.told:Disconnect()
				end
			end
		end)
		while true do
			if next(parts) ~= nil or current ~= nil then
				step()
			end
			task.wait(STEP_SECONDS)
		end
	end)
end

return LightZoneController
