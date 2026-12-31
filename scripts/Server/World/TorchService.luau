--!strict
--[[
	TorchService (2026-12-30)
	The burning torch of the Pest House, in the left hand (docs/systems/PestHouse.md). Its flame is the clock: it burns down by the rules
	of Shared/World/TorchFlame, three times as fast while its bearer runs, and when it is out the stick stays in the hand and smokes until
	it is lit again at another flame.

	WHAT IT IS. A model `HeldTorch` welded to the left hand: a stick, a head wound with rag, a flame of a few pieces, one PointLight. The
	server says only what is TRUE of it, as attributes on that model, so that whoever comes later sees it too: `TorchLit`, `TorchLeft`
	(seconds, told twice a second), `TorchFull`. How it looks (how large, how bright, whither it leans) every screen draws for itself:
	Client/Controllers/FlameController. (A light the server set thirty times a second would be sent thirty times a second.)

	THE LEFT HAND. The sword stays in the right. Both hands on a bow or a spear and a torch do not go together: the weapon is put away and
	stays away while the torch is held. The shield hangs on the back (World/ShieldService asks for the model), a lantern on the belt.

	WHOSE CLOCK. The place decides whether it burns down where somebody stands (`clock`: not in the washing room, not before the Nurse has
	stepped back). Who may take fire, and where, is the place's too (Trial/PestHouse); here is only the torch.

	Not `Trial/Torch`: that is the older one of the chapel, in the right hand.

	Place: Forgotten Lands ONLY (Server/World).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Server = script.Parent.Parent
local GameService = require(Server.Services.GameService)
local LanternService = require(script.Parent.LanternService)
local WeaponVisualService = require(script.Parent.WeaponVisualService)
local Cue = require(script.Parent.Trial.Cue)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Net = require(ReplicatedStorage.Shared.Net)
local Scaling = require(ReplicatedStorage.Shared.Scaling)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)
local TorchFlame = require(ReplicatedStorage.Shared.World.TorchFlame)

local TorchService = {}

TorchService.Name = "TorchService"

local log = Logger.new("TorchService")

local MODEL = "HeldTorch"
local TICK = 0.1
local TELL = 0.5 -- how often a burning torch's age is told to the screens

type Held = {
	character: Model,
	model: Model,
	core: BasePart,
	lit: boolean,
	left: number,
	full: number,
	told: number,
	hand: boolean, -- a lantern was in this hand before
}

local held: { [Player]: Held } = {}
local running = false
local clock: (Player, Vector3) -> boolean = function()
	return true
end
local outHandlers: { (Player) -> () } = {}

local function rules(): any
	return Config.get("PestHouse").Torch
end

--==========================================================================
-- The thing in the hand
--==========================================================================
local function loose(p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false -- (it stands in the middle of its own light)
end

local function part(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, variant: string?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.MaterialVariant = variant or ""
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	loose(p)
	p.Parent = parent
	return p
end

local function shelf(path: { string }): BasePart?
	local at: Instance? = ServerStorage:FindFirstChild("Assets")
	for _, name in path do
		at = at and at:FindFirstChild(name)
	end
	return if at and at:IsA("BasePart") then at else nil
end

-- a mesh of the shelf, alone and unlit
local function mesh(parent: Instance, name: string, path: { string }, size: Vector3): BasePart?
	local k = shelf(path)
	if not k then
		return nil
	end
	local p = k:Clone()
	for _, d in p:GetChildren() do
		if not d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	p.Name = name
	p.Size = size
	loose(p)
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart, offset: CFrame)
	local w = Instance.new("Weld")
	w.Name = "Hold"
	w.Part0 = a
	w.Part1 = b
	w.C0 = offset
	w.Parent = b
end

local WOOD = Color3.fromRGB(112, 92, 72)
local RAG = Color3.fromRGB(58, 46, 38)
local STRING = Color3.fromRGB(84, 70, 54)
-- from the foot of the flame to its tip
local FLAME = { Color3.fromRGB(255, 142, 52), Color3.fromRGB(255, 184, 92), Color3.fromRGB(255, 172, 80), Color3.fromRGB(255, 140, 50) }

local function build(hand: BasePart): (Model, BasePart)
	local cfg = rules()
	local grip: CFrame = cfg.InHand
	local stick = cfg.Stick
	local model = Instance.new("Model")
	model.Name = MODEL

	local along = CFrame.Angles(0, 0, math.rad(90)) -- (a drum lies along its X)
	local long = stick.Below + stick.Above
	local wood = part(model, "Stick", Vector3.new(long, stick.Wide, stick.Wide), WOOD, Enum.Material.Wood, "TLK_OakBeam1", Enum.PartType.Cylinder)
	weld(hand, wood, grip * CFrame.new(0, (stick.Above - stick.Below) / 2, 0) * along)
	local top = stick.Above
	local size = Vector3.new(0.44, 0.78, 0.48)
	local brand = mesh(model, "Brand", { "TombKit", "Torch", "Torch_Brand" }, size) or part(model, "Brand", size, RAG, Enum.Material.Fabric, "TLK_Burlap")
	weld(hand, brand, grip * CFrame.new(0, top - 0.2, 0))
	for i, y in { top - 0.5, top - 0.28 } do
		local cord = part(model, "Cord" .. i, Vector3.new(0.07, 0.34, 0.34), STRING, Enum.Material.Fabric, "TLK_Burlap", Enum.PartType.Cylinder)
		weld(hand, cord, grip * CFrame.new(0, y, 0) * along)
	end

	-- where it burns: the light, the fire, the smoke of a dead one
	local core = part(model, "Core", Vector3.new(0.2, 0.2, 0.2), FLAME[1], Enum.Material.Neon)
	core.Transparency = 1
	core:SetAttribute("GlintFar", Config.get("PestHouse").Torch.Glint)
	weld(hand, core, grip * CFrame.new(0, top + 0.12, 0))
	local light = Instance.new("PointLight")
	light.Name = "TorchLight"
	light.Color = cfg.Color
	light.Range = cfg.Range
	light.Brightness = cfg.Brightness
	light.Shadows = cfg.Shadows
	light.Enabled = false
	light.Parent = core
	-- (NOT tagged "TLK_Lod": that controller takes a light to stand still. World/LanternService learned it in play)

	-- the flame itself. Every screen bends it (its pieces hang on `Core`, and only their welds are moved)
	local flame = cfg.Flame
	local y = 0
	for i, share in flame.Shares do
		local high = flame.High * share * 1.9 -- (they run into each other)
		local wide = flame.Wide * (1.06 - 0.19 * i)
		local s = Vector3.new(wide, high, wide)
		local piece = mesh(model, "Flame" .. i, { "TombKit", "Candle", "Flame" }, s) or part(model, "Flame" .. i, s, FLAME[1], Enum.Material.Neon, nil, Enum.PartType.Ball)
		piece.Color = FLAME[math.min(i, #FLAME)]
		piece.Transparency = 1
		weld(core, piece, CFrame.new(0, y + flame.High * share / 2, 0))
		y += flame.High * share
	end

	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Fire"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Rate = 16
	fire.Lifetime = NumberRange.new(0.25, 0.5)
	fire.Speed = NumberRange.new(1.2, 2.2)
	fire.SpreadAngle = Vector2.new(8, 8)
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.1) })
	fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 176, 80), Color3.fromRGB(255, 90, 30))
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Enabled = false
	fire.Parent = core
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = 5
	smoke.Lifetime = NumberRange.new(1.2, 2.2)
	smoke.Speed = NumberRange.new(0.8, 1.4)
	smoke.SpreadAngle = Vector2.new(6, 6)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.7) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	smoke.Color = ColorSequence.new(Color3.fromRGB(96, 92, 90))
	smoke.Enabled = false
	smoke.Parent = core

	model.PrimaryPart = core
	return model, core
end

local function handOf(character: Model): BasePart?
	local hand = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
	return if hand and hand:IsA("BasePart") then hand else nil
end

-- what is true of it, for everybody
local function show(h: Held)
	local model = h.model
	model:SetAttribute("TorchLit", h.lit)
	model:SetAttribute("TorchLeft", math.floor(h.left * 100 + 0.5) / 100)
	model:SetAttribute("TorchFull", h.full)
	h.told = os.clock()
	for _, p in model:GetChildren() do
		if string.sub(p.Name, 1, 5) == "Flame" and p:IsA("BasePart") then
			p.Transparency = if h.lit then 0 else 1
		end
	end
	for _, d in h.core:GetChildren() do
		if d.Name == "TorchLight" or d.Name == "Fire" then
			(d :: any).Enabled = h.lit
		elseif d.Name == "Smoke" then
			(d :: any).Enabled = not h.lit
		end
	end
end

-- a weapon for two hands goes away while the torch is held
local function freeHand(player: Player)
	local id = WeaponVisualService.inHand(player)
	local def = id and Config.get("Gear").Weapons[id]
	if def and def.TwoHanded then
		WeaponVisualService.setDrawn(player, false)
		local hint = Net.getEvent("ObjectiveHint")
		hint:FireClient(player, { source = "torch", text = Config.get("PestHouse").Notes.Hand })
		task.delay(3, function()
			if player.Parent then
				hint:FireClient(player, { source = "torch", text = nil })
			end
		end)
	end
end

local function newFull(): number
	return TorchFlame.full(rules(), Scaling.getRunDanger() / 100)
end

local function put(player: Player, lit: boolean, left: number, full: number): boolean
	local character = player.Character
	local hand = character and handOf(character)
	if not character or not hand then
		return false
	end
	local old = held[player]
	-- (whatever he held goes first: a friend has lifted him, and the dead stick of his fall is still in his hand)
	for _, thing in character:GetChildren() do
		if thing.Name == MODEL then
			thing:Destroy()
		end
	end
	if old and old.model.Parent then
		old.model:Destroy()
	end
	local model, core = build(hand)
	model.Parent = character
	local h: Held = {
		character = character,
		model = model,
		core = core,
		lit = lit,
		left = left,
		full = full,
		told = 0,
		hand = if old then old.hand else LanternService.has(player) and player:GetAttribute("LanternBelt") ~= true,
	}
	held[player] = h
	show(h)
	if h.hand then
		LanternService.setBelt(player, true)
	end
	freeHand(player)
	return true
end

--==========================================================================
-- It burns down
--==========================================================================
local function out(player: Player, h: Held)
	h.lit = false
	h.left = 0
	show(h)
	Cue.play(h.core.Position, Config.get("PestHouse").Sounds.Out)
	for _, handler in outHandlers do
		task.spawn(handler, player)
	end
end

local function step(dt: number)
	for player, h in held do
		local character = player.Character
		local humanoid = h.character:FindFirstChildOfClass("Humanoid")
		if character ~= h.character or not humanoid or humanoid.Health <= 0 or not h.character.Parent then
			-- (whoever has fallen: the fire is out, the stick stays in the hand that lies there)
			if h.model.Parent and h.lit then
				h.lit = false
				h.left = 0
				show(h)
			end
			held[player] = nil
			continue
		end
		if not h.model.Parent or not h.core.Parent then
			-- (a body that got new hands: laid into the new one, as old as it was)
			put(player, h.lit, h.left, h.full)
			continue
		end
		local root = h.character.PrimaryPart
		if h.lit and root and clock(player, root.Position) then
			local v = root.AssemblyLinearVelocity
			h.left = TorchFlame.burn(h.left, dt, Vector3.new(v.X, 0, v.Z).Magnitude, rules())
			if h.left <= 0 then
				out(player, h)
			elseif os.clock() - h.told >= TELL then
				h.model:SetAttribute("TorchLeft", math.floor(h.left * 100 + 0.5) / 100)
				h.told = os.clock()
			end
		end
	end
end

local function run()
	if running then
		return
	end
	running = true
	task.spawn(function()
		local last = os.clock()
		while next(held) do
			task.wait(TICK)
			local now = os.clock()
			local ok, err = pcall(step, math.min(now - last, 0.5))
			last = now
			if not ok then
				log:warn("step: " .. tostring(err))
			end
		end
		running = false
	end)
end

--==========================================================================
-- What a place asks of it
--==========================================================================
-- A burning torch into the left hand of `player`; the one he has is lit anew. `burntOut`: a dead one, to be lit somewhere.
function TorchService.give(player: Player, burntOut: boolean?): boolean
	if held[player] then
		return if burntOut then true else TorchService.light(player)
	end
	local full = newFull()
	if not put(player, not burntOut, if burntOut then 0 else full, full) then
		return false
	end
	if not burntOut then
		Cue.play(held[player].core.Position, Config.get("PestHouse").Sounds.Take)
	end
	run()
	return true
end

-- Lights the torch in the hand of `player` with a whole new flame, or one of `left` seconds. False without one.
function TorchService.light(player: Player, left: number?): boolean
	local h = held[player]
	if not h then
		return false
	end
	h.full = newFull()
	h.left = math.min(left or h.full, h.full)
	h.lit = true
	show(h)
	Cue.play(h.core.Position, Config.get("PestHouse").Sounds.Take)
	return true
end

-- Puts it out (the wind).
function TorchService.snuff(player: Player)
	local h = held[player]
	if h and h.lit then
		out(player, h)
	end
end

-- Takes it out of the hand.
function TorchService.clear(player: Player)
	local h = held[player]
	if not h then
		return
	end
	held[player] = nil
	h.model:Destroy()
	if h.hand then
		LanternService.setBelt(player, false)
	end
end

function TorchService.has(player: Player): boolean
	return held[player] ~= nil
end

function TorchService.isLit(player: Player): boolean
	local h = held[player]
	return h ~= nil and h.lit
end

-- Seconds of flame left, and how many a new one has.
function TorchService.left(player: Player): (number, number)
	local h = held[player]
	return if h then h.left else 0, if h then h.full else newFull()
end

-- The part it burns on (a prompt for a friend hangs there), or nil.
function TorchService.core(player: Player): BasePart?
	local h = held[player]
	return if h and h.model.Parent then h.core else nil
end

-- `player` holds his torch to the one of `friend`: he has as much flame then as the friend has (TorchFlame.fromFriend).
function TorchService.share(player: Player, friend: Player): boolean
	local mine, his = held[player], held[friend]
	if player == friend or not mine or not his or not TorchFlame.fromFriend(true, mine.lit, mine.left, his.lit, his.left, rules()) then
		return false
	end
	return TorchService.light(player, his.left)
end

-- Whether what a flame or a ring offers is for him just now (TorchFlame.offers).
function TorchService.offers(player: Player, needs: string): boolean
	local h = held[player]
	if h then
		return TorchFlame.offers(needs, true, h.lit, h.left, h.full, rules())
	end
	return TorchFlame.offers(needs, false, false, 0, 1, rules())
end

-- Whether a torch burns down where its bearer stands: `rule(player, at)`; nil: everywhere.
function TorchService.setClock(rule: ((Player, Vector3) -> boolean)?)
	clock = rule or function()
		return true
	end
end

-- Told of every torch that goes out while its bearer lives.
function TorchService.onOut(handler: (Player) -> ())
	table.insert(outHandlers, handler)
end

function TorchService.Init() end

function TorchService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		return
	end
	WeaponVisualService.onChanged(function(player: Player, weaponId: string?, drawn: boolean)
		if drawn and weaponId and held[player] then
			task.defer(freeHand, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		held[player] = nil
	end)
end

return TorchService
