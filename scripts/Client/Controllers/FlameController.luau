--!strict
--[[
	FlameController (2026-12-31)
	Every flame of the Pest House, as THIS player's screen draws it (docs/systems/PestHouse.md). The server says only what is true: which
	flame burns (`Lit`), how many seconds a torch has left (`TorchLeft` of `TorchFull`), where the Nurse is. All that moves is made here,
	so that nothing of it goes over the wire and it is smooth on every screen.

	THE COMPASS. Every flame within sixty studs of her leans away from her, the more the nearer she is, through walls and doors; when she is
	very near it trembles. Nobody is told so. Candles, fever fires, the hearth, the torch in your hand and those of your friends all say the
	same thing at the same moment, and when she goes, they all stand up again.

	THE CLOCK. The flame of a torch goes down as its seconds do; in its last third the light draws in, in its last five seconds it dips
	(Shared/World/TorchFlame has the rules). Who runs sees it small and torn: it is being eaten. A run does not lean it: that would
	drown the compass just when it is wanted most.

	A TORCH'S FLAME is four pieces on welds (World/TorchService). They stand up in the world whatever the hand does with the stick: it is only
	their welds that are written, at every picture, after the hand is where it is.

	THE FRIENDS' TORCHES are small warm lights in the dark: a share of their light, no shadows, as with the lanterns (Shared/LanternLight).
	While you lie fallen and look over a friend's shoulder, that friend's torch is yours.

	WHO IS OFFERED WHAT. A candle gives fire only to whoever needs some: the prompts carry the word (`Needs`), and the answers for this
	player are given here to Controllers/PromptController.

	What it costs: only flames that burn and are within `FAR` of the eyes, thirty times a second; those nobody leans on and nobody stands
	near are not touched at all.

	Place: client, both places (in the lobby there is no such flame and no torch: it looks twice a second and does nothing).
	Folder: Client/Controllers, booted by the Loader; it only draws. The numbers: configs/PestHouse (Torch, Lean, Gust).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ScreenEdges = require(script.Parent.Parent.UI.ScreenEdges)
local PromptController = require(script.Parent.PromptController)
local ViewController = require(script.Parent.ViewController)

local Config = require(ReplicatedStorage.Shared.Config)
local FlameBend = require(ReplicatedStorage.Shared.Anim.FlameBend)
local Dark = require(ReplicatedStorage.Shared.Fear.Dark)
local LanternLight = require(ReplicatedStorage.Shared.LanternLight)
local TorchFlame = require(ReplicatedStorage.Shared.World.TorchFlame)

local FlameController = {}

FlameController.Name = "FlameController"

local FLAMES = "TLK_Flame"
local UNDEAD = "TLK_Undead"
local TORCH = "HeldTorch"
local STEP = "TLK_Flames"

local FAR = 120 -- studs from the eyes: beyond it a flame is a point (GlintController) and does not lean
local BREATH = 42 -- and beyond this one does not see that it lives
local EACH = 1 / 30 -- the flames of the house are drawn so often
local LOOK = 0.25 -- and looked for so often
local FRIENDS = 70 -- a friend's torch nearer than this is drawn at every picture
local SLACK = 0.7 -- seconds of flame this screen may be ahead of the server's last word
local WISPS = 6 -- candles that smoke at one time
local WISP_FAR = 46

type Flame = {
	part: BasePart,
	kind: string,
	foot: Vector3,
	high: number,
	seed: number,
	x: number, -- how it leans now: degrees toward +X and +Z
	z: number,
	upright: boolean, -- it stands as the server left it
	house: Instance?,
	fires: { { it: ParticleEmitter, own: Vector3 } }?, -- the fire over it, where it has one
	sent: Vector3, -- what they were last told
	link: RBXScriptConnection,
}

type Torch = {
	model: Model,
	core: BasePart,
	light: PointLight?,
	fire: ParticleEmitter?,
	holds: { Weld },
	pieces: { BasePart },
	whole: { Vector3 }, -- how large each piece is when the flame is new
	rows: { { number } },
	owner: Player,
	seed: number,
	told: number, -- the server's last word of what is left
	left: number, -- and what this screen counts
	x: number,
	z: number,
	run: number, -- 0..1: it is being carried at a run
	ends: number?, -- the seconds until it is out, as its last dips count them
	size: number, -- how large the flame is drawn
	drawn: number, -- how large its pieces are
	share: number, -- of its light, on this screen
	wantShare: number,
}

local player = Players.LocalPlayer
local house: any = nil
local T: any = nil -- its Torch
local L: any = nil -- its Lean

local flames: { [BasePart]: Flame } = {}
local near: { Flame } = {}
local torches: { [Model]: Torch } = {}
local mine: Torch? = nil

local her: Model? = nil
local herAt: Vector3? = nil

local moved: { BasePart } = {}
local places: { CFrame } = {}
local seeds = 0

local wisps: { { at: Attachment, smoke: ParticleEmitter } } = {}
local nextWisp = 1

--==========================================================================
-- Which way, and how far
--==========================================================================
--[[
	The lean she gives a flame at `at`: degrees toward +X and +Z, and how much it trembles. Level: a flame at her feet and one over her
	head are pushed the same way.
]]
local function pushed(at: Vector3): (number, number, number)
	local h = herAt
	if not h then
		return 0, 0, 0
	end
	local x, z = at.X - h.X, at.Z - h.Z
	local far = math.sqrt(x * x + z * z)
	local degrees = FlameBend.degrees(far, L)
	if degrees <= 0 then
		return 0, 0, 0
	elseif far < 0.05 then
		return degrees, 0, 1
	end
	return x / far * degrees, z / far * degrees, FlameBend.shiver(far, L)
end

--[[
	The wind of the broken window (Trial/PestHouse sets `Wind` on the house: the server's time when it came). What still burns lies down
	before it, away from the window, comes up, is beaten down again, and stands when it is over.
]]
local function blown(at: Vector3, since: number): (number, number)
	local G = house.Gust
	if since < 0 or since > G.Wind then
		return 0, 0
	end
	local W = house.Window
	local x, z = at.X - W.x, at.Z - W.z
	local far = math.sqrt(x * x + z * z)
	if far < 0.1 then
		return 0, 0
	end
	local dies = 1 - math.clamp((since - 1.6) / (G.Wind - 1.6), 0, 1)
	local gusts = 0.72 + 0.28 * math.sin(since * 5.3) * math.sin(since * 2.1 + 0.6)
	local k = math.clamp(since / 0.12, 0, 1) * dies * gusts * (0.45 + 0.55 * math.clamp(1 - far / 140, 0, 1))
	return x / far * 74 * k, z / far * 74 * k
end

local function windOf(at: Instance?): number
	local wind = if at then at:GetAttribute("Wind") else nil
	return if type(wind) == "number" then Workspace:GetServerTimeNow() - wind else math.huge
end

-- The turn that lays "up" over by (x, z) degrees.
local function laid(x: number, z: number): (CFrame, number)
	local degrees = math.sqrt(x * x + z * z)
	if degrees < 0.01 then
		return CFrame.identity, 0
	end
	return CFrame.fromAxisAngle(Vector3.new(z / degrees, 0, -x / degrees), math.rad(degrees)), degrees
end

-- The living part of it: a slow breath always, and her nearness in it. Degrees toward +X and +Z.
local function alive(now: number, seed: number, x: number, z: number, tremble: number, calm: boolean): (number, number)
	local bx, bz = FlameBend.breath(now, seed)
	if tremble <= 0 then
		return bx, bz
	end
	local along, across = FlameBend.shake(now, seed, tremble * (if calm then 0.35 else 1), L)
	local long = math.sqrt(x * x + z * z)
	if long < 0.5 then
		return bx + along, bz + across
	end
	local ux, uz = x / long, z / long
	return bx + ux * along - uz * across, bz + uz * along + ux * across
end

--==========================================================================
-- The flames of the house
--==========================================================================
-- A thread of smoke where a flame has just gone out.
local function wisp(at: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - at).Magnitude > WISP_FAR then
		return
	end
	local w = wisps[nextWisp]
	if not w then
		local a = Instance.new("Attachment")
		a.Name = "TLK_Wisp"
		a.Parent = Workspace.Terrain
		local s = Instance.new("ParticleEmitter")
		s.Texture = "rbxasset://textures/particles/smoke_main.dds"
		s.Rate = 0
		s.Lifetime = NumberRange.new(1.1, 1.9)
		s.Speed = NumberRange.new(0.7, 1.2)
		s.SpreadAngle = Vector2.new(5, 5)
		s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 0.5) })
		s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		s.Color = ColorSequence.new(Color3.fromRGB(128, 122, 114))
		s.LightInfluence = 1
		s.Parent = a
		w = { at = a, smoke = s }
		wisps[nextWisp] = w
	end
	nextWisp = nextWisp % WISPS + 1
	w.at.WorldPosition = at
	w.smoke:Emit(5)
end

local function forget(part: Instance)
	local f = flames[part :: BasePart]
	if f then
		f.link:Disconnect()
		flames[part :: BasePart] = nil
	end
end

local function adopt(part: Instance)
	local foot = part:GetAttribute("Foot")
	if not part:IsA("BasePart") or flames[part] or typeof(foot) ~= "Vector3" then
		return
	end
	local kind = part:GetAttribute("Flame")
	seeds += 1
	local f: Flame
	f = {
		part = part,
		kind = if type(kind) == "string" then kind else "candle",
		foot = foot,
		high = part.Size.Y,
		seed = seeds,
		x = 0,
		z = 0,
		upright = true,
		house = part:FindFirstAncestor("PestHouse"),
		fires = nil,
		sent = Vector3.zero,
		link = part:GetAttributeChangedSignal("Lit"):Connect(function()
			if part:GetAttribute("Lit") ~= true and f.kind == "candle" then
				wisp(foot + Vector3.new(0, 0.3, 0))
			end
			f.x, f.z = 0, 0 -- (a new one catches upright, and lies down before one's eyes)
		end),
	}
	flames[part] = f
end

-- the fire over a basket or a hearth goes the same way as its tongues: the first of them has it in charge
local function firesOf(f: Flame)
	local model = f.part.Parent
	if f.fires or f.kind == "candle" or f.kind == "lamp" or not model or model:FindFirstChild("Flame") ~= f.part then
		return
	end
	local core = model:FindFirstChild("Core")
	local list = {}
	for _, d in (if core then core:GetChildren() else {}) do
		if d:IsA("ParticleEmitter") then
			table.insert(list, { it = d, own = d.Acceleration })
		end
	end
	if #list > 0 then
		f.fires = list
	end
end

local function drawHouse(dt: number, now: number, eye: Vector3, calm: boolean)
	if #near == 0 then
		return
	end
	local ease = 1 - math.exp(-L.Quick * dt)
	local quick = 1 - math.exp(-16 * dt)
	local since = windOf(near[1].house)
	local windy = since >= 0 and since <= house.Gust.Wind
	table.clear(moved)
	table.clear(places)
	for _, f in near do
		local wx, wz, tremble = pushed(f.foot)
		local k = ease
		if windy then
			local bx, bz = blown(f.foot, since)
			wx, wz, k = wx * 0.4 + bx, wz * 0.4 + bz, quick
		end
		f.x += (wx - f.x) * k
		f.z += (wz - f.z) * k
		local x, z = f.x, f.z
		if (f.foot - eye).Magnitude < BREATH then
			local ax, az = alive(now, f.seed, x, z, tremble, calm)
			x, z = x + ax, z + az
		elseif x * x + z * z < 0.05 then
			if f.upright then
				continue
			end
			x, z = 0, 0
		end
		f.upright = x == 0 and z == 0
		table.insert(moved, f.part)
		table.insert(places, CFrame.new(f.foot) * laid(x, z) * CFrame.new(0, f.high / 2, 0))
		local fires = f.fires
		if fires then
			local way = Vector3.new(f.x, 0, f.z)
			if (way - f.sent).Magnitude > 2.5 then
				f.sent = way
				for _, e in fires do
					e.it.Acceleration = e.own + way * 0.16
				end
			end
		end
	end
	if #moved > 0 then
		Workspace:BulkMoveTo(moved, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

--==========================================================================
-- The torches
--==========================================================================
local function torchOf(owner: Player): Torch?
	local character = owner.Character
	local model = character and character:FindFirstChild(TORCH)
	if not (model and model:IsA("Model")) then
		return nil
	end
	local had = torches[model]
	if had then
		return had
	end
	local core = model:FindFirstChild("Core")
	if not (core and core:IsA("BasePart")) then
		return nil
	end
	local holds: { Weld }, pieces: { BasePart }, whole: { Vector3 } = {}, {}, {}
	for i = 1, #T.Flame.Shares do
		local p = model:FindFirstChild("Flame" .. i)
		local w = p and p:FindFirstChild("Hold")
		if not (p and p:IsA("BasePart") and w and w:IsA("Weld")) then
			return nil -- (it has not all come yet)
		end
		pieces[i], holds[i], whole[i] = p, w, p.Size
	end
	local light, fire = core:FindFirstChild("TorchLight"), core:FindFirstChild("Fire")
	seeds += 1
	local left = model:GetAttribute("TorchLeft")
	local t: Torch = {
		model = model,
		core = core,
		light = if light and light:IsA("PointLight") then light else nil,
		fire = if fire and fire:IsA("ParticleEmitter") then fire else nil,
		holds = holds,
		pieces = pieces,
		whole = whole,
		rows = {},
		owner = owner,
		seed = seeds,
		told = -1,
		left = if type(left) == "number" then left else 0,
		x = 0,
		z = 0,
		run = 0,
		ends = nil,
		size = 1,
		drawn = 1,
		share = 1,
		wantShare = 1,
	}
	torches[model] = t
	return t
end

local function lit(t: Torch): boolean
	return t.model:GetAttribute("TorchLit") == true
end

-- What is left, between two words of the server (it speaks twice a second; while the clock stands it is silent).
local function count(t: Torch, dt: number, rate: number)
	local said = t.model:GetAttribute("TorchLeft")
	local told = if type(said) == "number" then said else 0
	if told ~= t.told then
		t.told = told
		if math.abs(told - t.left) > 3 then
			t.left = told
		else
			t.left += (told - t.left) * 0.4
		end
	end
	t.left = math.max(0, told - SLACK * rate, t.left - dt * rate)
end

local function resize(t: Torch, size: number)
	if math.abs(size - t.drawn) < 0.02 then
		return
	end
	t.drawn = size
	local wide = 0.5 + 0.5 * size
	for i, p in t.pieces do
		p.Size = t.whole[i] * Vector3.new(wide, size, wide)
	end
end

local function drawTorch(t: Torch, dt: number, now: number, calm: boolean)
	local full = t.model:GetAttribute("TorchFull")
	local whole = if type(full) == "number" and full > 0 then full else T.Full
	local root = t.owner.Character and t.owner.Character.PrimaryPart
	local v = if root then root.AssemblyLinearVelocity else Vector3.zero
	local running = math.sqrt(v.X * v.X + v.Z * v.Z) > T.Fast
	t.run += ((if running then 1 else 0) - t.run) * (1 - math.exp(-7 * dt))
	local rate = if running then T.RunRate else T.Rate
	count(t, dt, rate)
	if not lit(t) then
		t.x, t.z = 0, 0
		return
	end

	local at = t.core.Position
	local wx, wz, tremble = pushed(at)
	local ease = 1 - math.exp(-L.Quick * dt)
	local since = windOf(if near[1] then near[1].house else nil)
	if since >= 0 and since <= house.Gust.Wind then
		local bx, bz = blown(at, since)
		wx, wz, ease = wx * 0.5 + bx * 0.6, wz * 0.5 + bz * 0.6, 1 - math.exp(-14 * dt)
	end
	t.x += (wx - t.x) * ease
	t.z += (wz - t.z) * ease
	-- (a run tears at it: it flutters, but it goes on pointing)
	local ax, az = alive(now, t.seed, t.x, t.z, math.max(tremble, t.run * 0.45), calm)
	local x, z = t.x + ax, t.z + az

	t.ends = if t.left < T.Gutter then TorchFlame.ends(t.ends, t.left, rate, dt) else nil
	local dips = TorchFlame.gutter(t.left, T, t.ends)
	t.size = TorchFlame.size(t.left, whole) * (1 - 0.26 * t.run) * (0.55 + 0.45 * dips)
	resize(t, t.size)

	-- the four pieces, each on the end of the one below
	local degrees = math.sqrt(x * x + z * z)
	local out = if degrees > 0.01 then Vector3.new(x / degrees, 0, z / degrees) else Vector3.xAxis
	local axis = Vector3.new(out.Z, 0, -out.X)
	local rows = FlameBend.pieces(T.Flame.Shares, T.Flame.High * t.size, math.min(degrees, 78), t.rows)
	local home = t.core.CFrame:Inverse()
	for i, hold in t.holds do
		local row = rows[i]
		hold.C0 = home * (CFrame.new(at + out * row[1] + Vector3.new(0, row[2], 0)) * CFrame.fromAxisAngle(axis, math.rad(row[3])))
	end

	if t.owner == player and player:GetAttribute("Caught") == true then
		return -- (its light is CaughtController's to put out)
	end
	local light = t.light
	if light then
		local b = FlameBend.breath(now * 1.7, t.seed)
		local waver = 1 + b * 0.012 + (if calm then 0 else tremble * 0.05 * math.sin(now * 17.3 + t.seed))
		t.share += (t.wantShare - t.share) * (1 - math.exp(-3 * dt))
		light.Range = TorchFlame.range(t.left, whole, T) * (1 - 0.06 * t.run)
		light.Brightness = T.Brightness * dips * waver * (1 - 0.14 * t.run) * t.share * (if t.owner == player then Dark.share() else 1)
	end
	local fire = t.fire
	if fire then
		fire.Acceleration = Vector3.new(x * 0.12, 5, z * 0.12)
	end
end

--==========================================================================
-- Who is there
--==========================================================================
local function lookForHer()
	local m = her
	if m and m.Parent then
		return
	end
	her = nil
	for _, d in CollectionService:GetTagged(UNDEAD) do
		if d:IsA("Model") and d.PrimaryPart and (d:GetAttribute("Type") == house.Nurse.Id or d:GetAttribute("Unit") == house.Nurse.Id) and d:IsDescendantOf(Workspace) then
			her = d
			return
		end
	end
end

local function whereIsShe()
	local m = her
	local root = m and m.PrimaryPart
	local hunts = m and m:GetAttribute("Hunts")
	-- (0: she is on her way down through the floor, or waits under it)
	herAt = if m and m.Parent and root and type(hunts) == "number" and hunts > 0 then root.Position else nil
end

local lightsAt: { Vector3 } = {}
local lightsOf: { Torch } = {}

local function lookAround(eye: Vector3)
	lookForHer()
	table.clear(near)
	for part, f in flames do
		if part:GetAttribute("Lit") == true and part.Parent and (f.foot - eye).Magnitude < FAR then
			firesOf(f)
			table.insert(near, f)
		end
	end
	for model in torches do
		if not model:IsDescendantOf(Workspace) then
			torches[model] = nil
		end
	end
	-- the friends' lights
	table.clear(lightsAt)
	table.clear(lightsOf)
	local friend, whole = ViewController.watching(), nil :: number?
	for _, other in Players:GetPlayers() do
		local t = if other ~= player then torchOf(other) else nil
		if t then
			table.insert(lightsOf, t)
			table.insert(lightsAt, t.core.Position)
			if other == friend then
				whole = #lightsOf
			end
		end
	end
	if #lightsOf > 0 then
		local shares = LanternLight.shares(lightsAt, Config.get("Catacombs").Lantern.Others, whole)
		for i, t in lightsOf do
			t.wantShare = shares[i]
			if t.light then
				t.light.Shadows = T.Shadows and i == whole
			end
		end
	end
end

--==========================================================================
-- What this player is offered
--==========================================================================
local function heldBy(who: Player?): (boolean, boolean, number, number)
	local character = who and who.Character
	local model = character and character:FindFirstChild(TORCH)
	if not model then
		return false, false, 0, 1
	end
	local left, full = model:GetAttribute("TorchLeft"), model:GetAttribute("TorchFull")
	return true, model:GetAttribute("TorchLit") == true, if type(left) == "number" then left else 0, if type(full) == "number" and full > 0 then full else 1
end

local function offers(needs: string): (ProximityPrompt) -> boolean
	return function(_prompt: ProximityPrompt): boolean
		local has, burns, left, full = heldBy(player)
		return TorchFlame.offers(needs, has, burns, left, full, T)
	end
end

-- the fire of a friend's torch: never of one's own
local function fromFriend(prompt: ProximityPrompt): boolean
	local id = prompt:GetAttribute("Owner")
	if type(id) ~= "number" or id == player.UserId then
		return false
	end
	local has, burns, left = heldBy(player)
	local _, his, hisLeft = heldBy(Players:GetPlayerByUserId(id))
	return TorchFlame.fromFriend(has, burns, left, his, hisLeft, T)
end

--==========================================================================
-- What is so just now, for a check (nothing in the game asks).
function FlameController.state(): any
	local t = mine
	return {
		her = herAt,
		near = #near,
		torch = if t and t.model.Parent then { left = t.left, size = t.size, x = t.x, z = t.z, run = t.run, lit = lit(t), share = t.share } else nil,
	}
end

function FlameController.Init() end

function FlameController.Start()
	house = Config.get("PestHouse")
	T, L = house.Torch, house.Lean
	for _, part in CollectionService:GetTagged(FLAMES) do
		adopt(part)
	end
	CollectionService:GetInstanceAddedSignal(FLAMES):Connect(adopt)
	CollectionService:GetInstanceRemovedSignal(FLAMES):Connect(forget)

	for _, needs in { "torch", "flame", "fire", "any" } do
		PromptController.needs(needs, offers(needs))
	end
	PromptController.needs("friend", fromFriend)

	local lookAt, waited = 0, 0
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local now, eye = os.clock(), camera.CFrame.Position
		if now >= lookAt then
			lookAt = now + (if next(flames) or next(torches) then LOOK else LOOK * 2)
			lookAround(eye)
		end
		whereIsShe()
		local calm = ScreenEdges.still()
		mine = torchOf(player)
		if mine then
			drawTorch(mine, dt, now, calm)
		end
		waited += dt
		local due = waited >= EACH
		for _, t in lightsOf do
			if t.model.Parent and (due or (t.core.Position - eye).Magnitude < FRIENDS) then
				drawTorch(t, if (t.core.Position - eye).Magnitude < FRIENDS then dt else waited, now, calm)
			end
		end
		if due then
			drawHouse(math.min(waited, 0.25), now, eye, calm)
			waited = 0
		end
	end)
end

return FlameController
