--!strict
--[[
	LanternService
	The lantern: the one light a body carries in the dark places (docs/systems/Catacombs.md). The table by the mountain of
	area 4 gives one to each player who takes it (`give`); from then on it hangs from their left hand and is lit, for
	everyone to see, to the end of the run (the forest will not be walkable without it).

	WHAT IT IS. The item `lantern` in the backpack (so the top of the screen, the pack and the run's record all know it),
	and a small model welded to the left hand with ONE PointLight in it: its range, strength and colour are
	`configs/Catacombs.Lantern`. The light casts shadows, so that a wall stops it (without that the maze would glow
	through its own walls). The light is the same for every player whatever picture quality they chose.

	It looks once a second at who holds the item, so a body that died and came back, or one that took the lantern after
	the others, gets it without anything having to tell this service.

	THE BELT (2026-11-10, docs/systems/Gear.md). A player may hang the lantern on the belt, at the left hip
	(`RequestLanternBelt`; the client offers it while the mouse is free), so that both hands are free; it burns there
	just the same. Taking a weapon that needs both hands (a spear, a bow) hangs it up by itself. The model says where
	it is with its attribute `OnBelt`, which the clients read to know whether the left arm holds it up.

	Place: Forgotten Lands ONLY (Server/World).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Server = script.Parent.Parent
local GameService = require(Server.Services.GameService)
local GearModels = require(Server.Domain.GearModels)
local BackpackService = require(script.Parent.BackpackService)
local WeaponVisualService = require(script.Parent.WeaponVisualService)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local LanternService = {}

LanternService.Name = "LanternService"

local log = Logger.new("LanternService")

local MODEL = "HeldLantern"

local IRON = Color3.fromRGB(46, 41, 38)
local BRASS = Color3.fromRGB(150, 118, 62)

local function part(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	-- (the flame stands in the middle of all this iron: only the corner posts may throw a shadow)
	p.CastShadow = string.find(name, Config.get("Catacombs").Lantern.Stripes, 1, true) == 1
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	local w = Instance.new("Weld")
	w.Part0 = a
	w.Part1 = b
	w.C0 = offset
	w.Parent = b
end

-- The lantern, hanging below the hand: a glass box in an iron frame, a cap, a ring, a flame and the light.
local function build(hand: BasePart): Model
	local cfg = Config.get("Catacombs").Lantern
	local model = Instance.new("Model")
	model.Name = MODEL

	-- everything is placed relative to the hand: the ring at the hand, the body hanging 0.9 below it
	-- (a cylinder's axis is its X: this one is a thin disc standing in the plane of the hand)
	-- (2026-11-02, more real: an old hand lantern of black iron and aged brass, with a bail to hold it by, a domed cap with a
	-- chimney, four corner posts with rims, panes of smoky glass, a pot with a stub of candle and a small teardrop flame)
	local RUST = Color3.fromRGB(58, 40, 30)
	local AGED = Color3.fromRGB(112, 88, 48)
	-- the bail: a ring in the hand, two thin wires up from the cap's sides to an arch
	local ring = part(model, "Ring", Vector3.new(0.07, 0.42, 0.42), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
	weld(hand, ring, CFrame.new(0, -0.3, 0))
	for i, s in { -1, 1 } do
		local wire = part(model, "Bail" .. i, Vector3.new(0.04, 0.5, 0.04), IRON, Enum.Material.Metal)
		weld(hand, wire, CFrame.new(s * 0.2, -0.62, 0) * CFrame.Angles(0, 0, math.rad(-s * 18)))
	end
	local arch = part(model, "Arch", Vector3.new(0.04, 0.04, 0.34), IRON, Enum.Material.Metal)
	weld(hand, arch, CFrame.new(0, -0.38, 0) * CFrame.Angles(0, math.rad(90), 0))

	-- the cap: a wide dome, a chimney and a small knob
	local dome = part(model, "Dome", Vector3.new(0.2, 0.7, 0.7), IRON, Enum.Material.Metal, Enum.PartType.Cylinder)
	weld(hand, dome, CFrame.new(0, -0.84, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local chimney = part(model, "Chimney", Vector3.new(0.16, 0.34, 0.34), RUST, Enum.Material.Metal, Enum.PartType.Cylinder)
	weld(hand, chimney, CFrame.new(0, -0.74, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local knob = part(model, "Knob", Vector3.new(0.12, 0.12, 0.12), AGED, Enum.Material.Metal, Enum.PartType.Ball)
	weld(hand, knob, CFrame.new(0, -0.62, 0))

	-- rims, top and bottom
	for _, y in { -0.93, -1.5 } do
		local rim = part(model, "Rim", Vector3.new(0.6, 0.07, 0.6), IRON, Enum.Material.Metal)
		weld(hand, rim, CFrame.new(0, y, 0))
	end

	-- panes of smoky glass
	local glass = part(model, "Glass", Vector3.new(0.46, 0.52, 0.46), cfg.Color:Lerp(Color3.fromRGB(120, 100, 70), 0.4), Enum.Material.Glass)
	glass.Transparency = 0.6
	glass.Reflectance = 0.04
	weld(hand, glass, CFrame.new(0, -1.21, 0))

	for i, c in { { 0.26, 0.26 }, { -0.26, 0.26 }, { 0.26, -0.26 }, { -0.26, -0.26 } } do
		local bar = part(model, "Bar" .. i, Vector3.new(0.05, 0.6, 0.05), IRON, Enum.Material.Metal)
		weld(hand, bar, CFrame.new(c[1], -1.22, c[2]))
		local foot = part(model, "Foot" .. i, Vector3.new(0.07, 0.1, 0.07), RUST, Enum.Material.Metal)
		weld(hand, foot, CFrame.new(c[1], -1.58, c[2]))
	end
	-- a cross band round the middle
	local band = part(model, "Band", Vector3.new(0.52, 0.04, 0.52), AGED, Enum.Material.Metal)
	weld(hand, band, CFrame.new(0, -1.22, 0))

	-- the oil pot and a stub of candle with its wick
	local pot = part(model, "Pot", Vector3.new(0.12, 0.34, 0.34), AGED, Enum.Material.Metal, Enum.PartType.Cylinder)
	weld(hand, pot, CFrame.new(0, -1.44, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local candle = part(model, "Candle", Vector3.new(0.2, 0.1, 0.1), Color3.fromRGB(226, 210, 170), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	candle.Size = Vector3.new(0.26, 0.11, 0.11)
	weld(hand, candle, CFrame.new(0, -1.31, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local wick = part(model, "Wick", Vector3.new(0.02, 0.1, 0.02), Color3.fromRGB(30, 24, 20), Enum.Material.Fabric)
	weld(hand, wick, CFrame.new(0, -1.22, 0))

	-- the flame: a small teardrop (a round body and a small tip), the body is the one that carries the light
	local tip = part(model, "FlameTip", Vector3.new(0.09, 0.09, 0.09), Color3.fromRGB(255, 232, 170), Enum.Material.Neon, Enum.PartType.Ball)
	weld(hand, tip, CFrame.new(0, -1.03, 0))
	local flame = part(model, "Flame", Vector3.new(0.16, 0.16, 0.16), Color3.fromRGB(255, 190, 110), Enum.Material.Neon, Enum.PartType.Ball)
	weld(hand, flame, CFrame.new(0, -1.13, 0))

	-- the cover: a sleeve of dark wool that is pulled down over the glass (LanternService.setCovered; only the rims are seen under it)
	local cover = part(model, "Cover", Vector3.new(0.64, 0.66, 0.64), Color3.fromRGB(40, 36, 32), Enum.Material.Fabric)
	cover.Transparency = 1
	weld(hand, cover, CFrame.new(0, -1.17, 0))

	local light = Instance.new("PointLight")
	light.Name = "LanternLight"
	light.Color = cfg.Color
	light.Range = cfg.Range
	light.Brightness = cfg.Brightness
	light.Shadows = cfg.Shadows
	light.Parent = flame
	-- NOT tagged "TLK_Lod": that controller reads a light's place once, when it arrives, and cuts it off when the camera is
	-- far from there. A lantern walks. (Found in play: it went out 135 studs from where it was first lit.)

	model.PrimaryPart = flame
	return model
end

--[[
	A lantern standing on a surface, the same one a hand carries (2026-11-03: the table at the catacombs showed an older,
	plainer one than the one you are given). `at` is where its feet stand. It is anchored by an unseen part where a hand
	would be; its light is softer and casts no shadow.
]]
function LanternService.display(parent: Instance, at: CFrame): Model
	local anchor = Instance.new("Part")
	anchor.Name = "Hang"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = at * CFrame.new(0, 1.63, 0)
	local model = build(anchor)
	model.Name = "LanternDisplay"
	anchor.Parent = model
	local light = model:FindFirstChild("LanternLight", true)
	if light and light:IsA("PointLight") then
		local spec = Config.get("Catacombs").Lantern.Table
		light.Range = spec.Range
		light.Brightness = spec.Brightness
		light.Shadows = false
	end
	model.Parent = parent
	return model
end

local function handOf(character: Model): BasePart?
	local hand = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function hasLantern(player: Player): boolean
	local item = Config.get("Catacombs").Lantern.Item
	local ok, n = pcall(BackpackService.count, player, item)
	return ok and n > 0
end

-- Below the ground, in the King's Wood and in the pest house the lantern (or the torch) is the only light a body carries: the glow of
-- a blade or a charm is put out while they are there, and lit again as they come out. (Their own light is never touched.)
local function quietOtherLights(character: Model)
	local at = character:GetPivot().Position
	local quiet = Config.get("Catacombs").isDark(at) or Config.get("Forest").contains(at) or Config.get("PestHouse").isDark(at) or Config.get("Rows").contains(at)
	local held = character:FindFirstChild(MODEL)
	local torch = character:FindFirstChild("HeldTorch")
	for _, d in character:GetDescendants() do
		if d:IsA("Light") and not (held and d:IsDescendantOf(held)) and not (torch and d:IsDescendantOf(torch)) then
			if quiet and d.Enabled then
				d:SetAttribute("TLK_QuietWas", true)
				d.Enabled = false
			elseif not quiet and d:GetAttribute("TLK_QuietWas") then
				d:SetAttribute("TLK_QuietWas", nil)
				d.Enabled = true
			end
		end
	end
end

-- What a covered lantern looks like. How far it still shines is each screen's to say (DreadController, LanternShadeController).
local function showCover(player: Player, held: Instance)
	local on = player:GetAttribute("LanternCovered") == true
	if (held:GetAttribute("Covered") == true) ~= on then
		held:SetAttribute("Covered", if on then true else nil)
		local cover = held:FindFirstChild("Cover")
		if cover and cover:IsA("BasePart") then
			cover.Transparency = if on then 0 else 1
		end
	end
end

local function clearHook(character: Model)
	local hook = character:FindFirstChild("BeltHook")
	if hook then
		hook:Destroy()
	end
end

local function refresh(player: Player)
	local character = player.Character
	if not character then
		return
	end
	quietOtherLights(character)
	local held = character:FindFirstChild(MODEL)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local wants = hasLantern(player) and humanoid ~= nil and humanoid.Health > 0
	local onBelt = player:GetAttribute("LanternBelt") == true
	-- hung in the wrong place (the player moved it): made again where it belongs
	if held and wants and (held:GetAttribute("OnBelt") == true) ~= onBelt then
		held:Destroy()
		held = nil
		clearHook(character)
	end
	if wants and not held then
		local anchor: BasePart? = nil
		if onBelt then
			clearHook(character)
			anchor = GearModels.beltHook(character, Config.get("Gear").LanternBelt)
		else
			anchor = handOf(character)
		end
		if anchor then
			local made = build(anchor)
			made:SetAttribute("OnBelt", if onBelt then true else nil)
			showCover(player, made)
			made.Parent = character
		end
	elseif held and not wants then
		held:Destroy()
		clearHook(character)
	end
end

--[[
	Hangs `player`'s lantern on the belt (`on` true) or puts it back in the left hand. It is remembered for the next
	lantern too (a player with none yet).
]]
function LanternService.setBelt(player: Player, on: boolean)
	if (player:GetAttribute("LanternBelt") == true) == on then
		return
	end
	player:SetAttribute("LanternBelt", if on then true else nil)
	refresh(player)
end

-- Pulls the cover over `player`'s lantern (`on` true) or off it.
function LanternService.setCovered(player: Player, on: boolean)
	player:SetAttribute("LanternCovered", if on then true else nil)
	local held = player.Character and player.Character:FindFirstChild(MODEL)
	if held then
		showCover(player, held)
	end
end

-- Whether `player` carries a light that others see: a lantern without its cover, or a burning torch.
function LanternService.isOpen(player: Player): boolean
	local character = player.Character
	local held = character and character:FindFirstChild(MODEL)
	if held and held:GetAttribute("Covered") ~= true then
		return true
	end
	local torch = character and character:FindFirstChild("HeldTorch")
	return torch ~= nil and torch:GetAttribute("Lit") ~= false
end

-- Where `player`'s lantern burns (its flame), or nil without one.
function LanternService.flameOf(player: Player): Vector3?
	local held = player.Character and player.Character:FindFirstChild(MODEL)
	local flame = held and held:FindFirstChild("Flame")
	return if flame and flame:IsA("BasePart") then flame.Position else nil
end

--[[
	Hands the lantern to `player` (the table's prompt calls this). Returns false when they already have it.
]]
function LanternService.give(player: Player): boolean
	if hasLantern(player) then
		return false
	end
	BackpackService.add(player, Config.get("Catacombs").Lantern.Item, 1, true)
	refresh(player)
	return true
end

function LanternService.has(player: Player): boolean
	return hasLantern(player)
end

function LanternService.Init() end

function LanternService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end
	Net.getEvent("RequestLanternBelt").OnServerEvent:Connect(function(player: Player, on: any)
		if type(on) ~= "boolean" then
			return
		end
		-- both hands on a spear or a bow, or a torch in the left one: the lantern stays on the belt
		local inHand = WeaponVisualService.inHand(player)
		local def = inHand and Config.get("Gear").Weapons[inHand]
		local character = player.Character
		if not on and ((def and def.TwoHanded) or (character and character:FindFirstChild("HeldTorch"))) then
			return
		end
		LanternService.setBelt(player, on)
	end)
	Net.getEvent("RequestLanternCover").OnServerEvent:Connect(function(player: Player, on: any)
		if type(on) == "boolean" and hasLantern(player) then
			LanternService.setCovered(player, on)
		end
	end)
	WeaponVisualService.onChanged(function(player: Player, weaponId: string?)
		local def = weaponId and Config.get("Gear").Weapons[weaponId]
		if def and def.TwoHanded and hasLantern(player) then
			LanternService.setBelt(player, true)
		end
	end)
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(refresh, player)
				if not ok then
					log:warn("refresh: " .. tostring(err))
				end
			end
			task.wait(1)
		end
	end)
	log:info("ready")
end

return LanternService
