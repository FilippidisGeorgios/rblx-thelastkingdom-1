--!strict
--[[
	LinenController (2026-12-31)
	The cloth of the Pest House on THIS player's screen (docs/systems/PestHouse.md): washing on its lines, curtains between the beds,
	blankets. The server says two moments of it by the clock, for all: `Wind` on the house (when the window came in) and `Drawn` on each
	of those who lie awake (when the blanket goes over the head). The rest is this screen's own:

	    THE SHEETS       hang still. Who goes by close to one pushes it (a player, and the Nurse); the gust throws them all out
	    THE BLANKETS     are drawn over the heads, and then go up and down a little: somebody breathes under there
	    THE WIND         comes in with dust from the window, and shakes the picture once
	    THE SHADOW       that is not theirs: once, among the sheets, in the light of their own torch, something tall goes beside them on
	                     the cloth. It is made of her own cloth, flat and black: who has seen her in the corridor knows it. A friend beside
	                     them sees nothing: it is on one screen only

	Pieces of the house come and go with streaming, so each is taken on when it arrives.

	COST. A sheet that hangs still costs one comparison; nothing further than `Linen.Far` is moved, and nothing at all while the house is
	not here (looked for once in two seconds).

	Place: client, both places (in the lobby there is no such house). Folder: Client/Controllers, booted by the Loader; it only draws.
	Every number: configs/PestHouse.Linen. The arithmetic: Shared/Anim/SheetSwing.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AudioController = require(script.Parent.AudioController)
local ViewController = require(script.Parent.ViewController)
local Rumble = require(script.Parent.Parent.UI.Rumble)
local ScreenEdges = require(script.Parent.Parent.UI.ScreenEdges)

local Config = require(ReplicatedStorage.Shared.Config)
local SheetSwing = require(ReplicatedStorage.Shared.Anim.SheetSwing)

local LinenController = {}

LinenController.Name = "LinenController"

local WHERE = { "Gameplay", "Battleground", "Decorations", "Area1", "PestHouse" }
local DARK = Color3.fromRGB(13, 11, 9)
local EDGE = 0.58 -- how much of the cloth is seen through the soft edge of the shadow
local HERS = { "VeilTop", "Veil", "Gown", "GownFront" } -- what of her makes the shadow (tools/BuildNurse)

type Sheet = {
	part: BasePart,
	line: CFrame, -- its middle on the line it hangs on, looking where it looks
	drop: CFrame, -- from there to its own middle
	half: number, -- half as wide as it is
	swing: SheetSwing.Swing,
	way: number, -- the wind goes to the side it looks to (1), or to the other (-1)
	moved: boolean,
}
type Blanket = { part: BasePart, from: CFrame, to: CFrame, at: number, seed: number }
type Goes = { root: BasePart, at: Vector3, speed: number }
type Rack = { a: Vector3, along: Vector3, long: number }
type Scrap = { part: BasePart, x: number, y: number, z: number, core: boolean, turn: CFrame }
type Shadow = {
	rack: Rack,
	side: Vector3, -- from the cloth to them
	deep: number, -- how far the cloth stands out from its line
	dir: number, -- 1: from the rack's beginning to its end
	x: number, -- where it is, from the beginning
	speed: number,
	seen: number, -- 0 .. 1
	phase: string, -- With | Stands | Goes | Out
	t: number, -- seconds in this phase
	stopped: boolean, -- they had stopped before it did
	scraps: { Scrap },
}

local player = Players.LocalPlayer
local H: any = nil -- configs/PestHouse
local L: any = nil -- its Linen

local house: Instance? = nil
local sheets: { Sheet } = {}
local known: { [Instance]: boolean } = {}
local arrives: RBXScriptConnection? = nil
local racks: { Rack } = {}
local blankets: { Blanket } = {}
local going: { [BasePart]: Goes } = {}
local windAt = -math.huge -- (server time)
local blown = false -- has this screen had the wind
local stage: Folder? = nil

local shadow: Shadow? = nil
local shown = false -- once is enough
local among, along = 0, 0 -- seconds among the sheets, and of them going along one line

--==========================================================================
-- THE SHEETS
--==========================================================================
local function hang(part: BasePart)
	local drop = CFrame.new(0, -part.Size.Y / 2, 0)
	local line = part.CFrame * drop:Inverse()
	table.insert(sheets, {
		part = part,
		line = line,
		drop = drop,
		half = part.Size.X / 2,
		swing = SheetSwing.new(part.Position.X * 0.37 + part.Position.Z * 0.53),
		way = if line.LookVector:Dot(L.Way) >= 0 then 1 else -1,
		moved = false,
	})
end

-- who goes about just now, and how fast: by what is drawn, not by what the physics says of it
local function walkers(dt: number)
	local function one(root: Instance?)
		if not (root and root:IsA("BasePart")) then
			return
		end
		local g = going[root]
		local at = root.Position
		if not g then
			going[root] = { root = root, at = at, speed = 0 }
			return
		end
		local d = at - g.at
		local speed = math.sqrt(d.X * d.X + d.Z * d.Z) / math.max(dt, 1e-3)
		g.at = at
		g.speed += ((if speed < 60 then speed else 0) - g.speed) * (1 - math.exp(-dt * 12))
	end
	for _, p in Players:GetPlayers() do
		one(p.Character and p.Character:FindFirstChild("HumanoidRootPart"))
	end
	for root in going do
		if not root.Parent then
			going[root] = nil
		end
	end
end

local function she(): BasePart?
	for _, m in Workspace:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Unit") == H.Nurse.Id or m:GetAttribute("Type") == H.Nurse.Id then
			return (m :: Model).PrimaryPart
		end
	end
	return nil
end

local function sway(dt: number, eye: Vector3, since: number)
	for _, s in sheets do
		local at = s.line.Position
		local dx, dz = at.X - eye.X, at.Z - eye.Z
		if dx * dx + dz * dz > L.Far * L.Far then
			if s.moved then
				s.moved, s.swing.a, s.swing.v = false, 0, 0
				s.part.CFrame = s.line * s.drop
			end
			continue
		end
		local goal = if since >= 0 then s.way * SheetSwing.wind(since, s.swing.seed, L.Wind) else 0
		for _, g in going do
			if g.speed > 0.5 and math.abs(g.at.X - at.X) < 12 and math.abs(g.at.Z - at.Z) < 12 then
				local own = s.line:PointToObjectSpace(g.at)
				local push = SheetSwing.touch(-own.Z, math.max(0, math.abs(own.X) - s.half), g.speed, L.Touch)
				if math.abs(push) > math.abs(goal) then
					goal = push
				end
			end
		end
		if goal == 0 and not s.moved then
			continue
		end
		s.moved = SheetSwing.step(s.swing, dt, goal, L.Swing)
		s.part.CFrame = s.line * CFrame.Angles(s.swing.a, 0, 0) * s.drop
	end
end

--==========================================================================
-- THE BLANKETS
--==========================================================================
local function under(eye: Vector3)
	local now = Workspace:GetServerTimeNow()
	for _, b in blankets do
		if (b.to.Position - eye).Magnitude > L.Far then
			continue
		end
		local k = math.clamp((now - b.at) / L.Draw, 0, 1)
		local e = k * k * (3 - 2 * k)
		-- (over the chin, not through it; and then it goes up and down with a breath)
		local up = 0.55 * math.sin(math.pi * e) + (if k >= 1 then 0.045 * math.sin(now * 1.35 + b.seed) else 0)
		b.part.CFrame = b.from:Lerp(b.to, e) + Vector3.new(0, up, 0)
	end
end

local function watchHead(h: Instance)
	local over = h:FindFirstChild("Over")
	local to = over and over:GetAttribute("To")
	if not (over and over:IsA("BasePart") and typeof(to) == "CFrame") then
		return
	end
	local from = over.CFrame
	local function drawn()
		local at = h:GetAttribute("Drawn")
		if type(at) == "number" then
			for _, b in blankets do
				if b.part == over then
					return
				end
			end
			table.insert(blankets, { part = over, from = from, to = to, at = at, seed = over.Position.Z })
		end
	end
	h:GetAttributeChangedSignal("Drawn"):Connect(drawn)
	drawn()
end

--==========================================================================
-- THE WIND
--==========================================================================
local function dust()
	local w = H.Window
	local at = Instance.new("Part")
	at.Name = "Wind"
	at.Anchored = true
	at.CanCollide, at.CanQuery, at.CanTouch, at.CastShadow = false, false, false, false
	at.Transparency = 1
	at.Size = Vector3.new(w.Wide, w.Head - w.Sill, 0.2)
	at.CFrame = CFrame.new(w.x, H.Floor + (w.Sill + w.Head) / 2, w.z - 0.4) -- (it looks into the room)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.EmissionDirection = Enum.NormalId.Front
	e.Color = ColorSequence.new(Color3.fromRGB(126, 128, 136))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.4, 0.88), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 4.4) })
	e.Lifetime = NumberRange.new(0.7, 1.5)
	e.Speed = NumberRange.new(16, 32)
	e.SpreadAngle = Vector2.new(22, 14)
	e.Drag = 1.6
	e.Rate = 26
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Parent = at
	at.Parent = stage
	e:Emit(26)
	task.delay(2.4, function()
		e.Enabled = false
	end)
	Debris:AddItem(at, 5)
end

local function windCame(root: BasePart?)
	local at = house and house:GetAttribute("Wind")
	if type(at) ~= "number" then
		windAt, blown = -math.huge, false
		return
	end
	windAt = at
	if blown then
		return
	end
	blown = true
	if Workspace:GetServerTimeNow() - at > 3 or not root then
		return -- (who comes in later finds it open)
	end
	local far = (root.Position - Vector3.new(H.Window.x, H.Floor, H.Window.z)).Magnitude
	if far > 110 then
		return
	end
	dust()
	Rumble.play("fright", 0.6 * (1 - far / 160))
	if not ScreenEdges.still() then
		ViewController.jolt(2.2 * (1 - far / 130), -1.4 * (1 - far / 130))
	end
end

--==========================================================================
-- THE SHADOW THAT IS NOT THEIRS
--==========================================================================
--[[
	Her own cloth from the shelf of bodies, seen from the front, as thin as a finger: `core` is the shadow, the rest a wider soft edge
	behind it. `x`, `y`: on the cloth, from the middle of the shadow and from the floor.
]]
local function cutOut(): { Scrap }
	local shelf = ReplicatedStorage:FindFirstChild("TLK_Bodies")
	local her = shelf and shelf:FindFirstChild("dead_nurse")
	local root = her and her:IsA("Model") and her.PrimaryPart
	local scraps: { Scrap } = {}
	if not (her and root) then
		return scraps
	end
	local sole = her:GetAttribute("Sole")
	local floor = root.Position.Y - (if type(sole) == "number" then sole else 3.6)
	local rule = L.Shadow
	local tall = H.Nurse.Height
	local small = rule.Head / tall
	for i, name in HERS do
		local piece = her:FindFirstChild(name)
		if not (piece and piece:IsA("BasePart")) then
			continue
		end
		local own = root.CFrame:ToObjectSpace(piece.CFrame)
		local top = math.min(piece.Position.Y - floor + piece.Size.Y / 2, tall) * small
		local foot = math.max((piece.Position.Y - floor - piece.Size.Y / 2) * small, rule.Foot)
		for _, core in { true, false } do
			local p = piece:Clone()
			p:ClearAllChildren()
			p.Name = "Shadow"
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Color = DARK
			p.Material = Enum.Material.Fabric
			p.MaterialVariant = ""
			p.Transparency = 1
			if p:IsA("MeshPart") then
				p.TextureID = ""
			end
			local wide = if core then 1 else 1.16
			p.Size = Vector3.new(piece.Size.X * small * wide, top - foot + (if core then 0 else 0.16), 0.03)
			p.Parent = stage
			table.insert(scraps, {
				part = p,
				x = own.X * small,
				y = (top + foot) / 2 + (if core then 0 else 0.08),
				z = i * 0.012 + (if core then 0.06 else 0),
				core = core,
				turn = CFrame.Angles(0, if own.LookVector.Z > 0 then math.pi else 0, 0), -- (some of them are the same cloth, turned round)
			})
		end
	end
	return scraps
end

local function place(s: Shadow)
	local rule = L.Shadow
	local r = s.rack
	local mid = r.a + r.along * s.x + s.side * (s.deep + rule.Before)
	local face = CFrame.lookAt(mid, mid + s.side)
	for _, c in s.scraps do
		c.part.CFrame = face * CFrame.new(c.x, c.y, -c.z) * c.turn
		c.part.Transparency = if c.core then 1 - s.seen else 1 - s.seen * (1 - EDGE)
	end
end

local function drop(s: Shadow)
	for _, c in s.scraps do
		c.part:Destroy()
	end
	shadow = nil
end

-- How far the cloth of a line stands out from it, with all its folds.
local function depth(r: Rack): number
	local deep = 0.35
	for _, s in sheets do
		local to = Vector3.new(s.line.X, H.Floor, s.line.Z) - r.a
		local x = to:Dot(r.along)
		local off = (to - r.along * x).Magnitude
		if off < 1.5 and x > 0 and x < r.long then
			deep = math.max(deep, off + s.part.Size.Z / 2)
		end
	end
	return deep
end

-- The line of cloth they go along just now, with enough of it before them, and the place on it where it would be.
local function lineBeside(root: BasePart, eye: CFrame, going_: Vector3): (Rack?, Vector3, number, number)
	local rule = L.Shadow
	local at = root.Position
	for _, r in racks do
		local to = at - r.a
		local x = to:Dot(r.along)
		local off = Vector3.new(to.X, 0, to.Z) - r.along * x
		local far = off.Magnitude
		local dir = if going_:Dot(r.along) >= 0 then 1 else -1
		local ahead = if dir == 1 then r.long - x else x
		if far >= rule.Side[1] and far <= rule.Side[2] and x > -2 and x < r.long + 2 and ahead >= rule.Cloth and math.abs(going_:Dot(r.along)) >= rule.Walk then
			local where = x + dir * rule.Ahead
			local spot = r.a + r.along * where + Vector3.new(0, 4, 0)
			local flat = Vector3.new(eye.LookVector.X, 0, eye.LookVector.Z)
			local way = Vector3.new(spot.X - eye.X, 0, spot.Z - eye.Z)
			if flat.Magnitude > 0.05 and way.Magnitude > 0.1 and flat.Unit:Dot(way.Unit) > 0.72 then
				return r, off.Unit, dir, where
			end
		end
	end
	return nil, Vector3.zero, 1, 0
end

local function torchBurns(character: Model): boolean
	local torch = character:FindFirstChild("HeldTorch")
	return torch ~= nil and torch:GetAttribute("TorchLit") == true
end

local lastRoot = Vector3.zero
local pace = Vector3.zero

local function goesBeside(dt: number, character: Model, root: BasePart, eye: CFrame)
	local rule = L.Shadow
	local moved = (root.Position - lastRoot) / math.max(dt, 1e-3)
	lastRoot = root.Position
	pace += ((if moved.Magnitude < 60 then moved else Vector3.zero) - pace) * (1 - math.exp(-dt * 9))
	local s = shadow
	if not s then
		if shown then
			return
		end
		local inIt = H.roomAt(root.Position) == "linen" and torchBurns(character)
		among = if inIt then among + dt else 0
		if among < rule.After then
			return
		end
		local rack, side, dir, x = lineBeside(root, eye, Vector3.new(pace.X, 0, pace.Z))
		along = if rack then along + dt else 0
		if not rack or along < 0.5 then
			return
		end
		local her = she()
		if her and (her.Parent :: Instance):GetAttribute("Hunts") ~= 0 and (her.Position - root.Position).Magnitude < rule.Her then
			return
		end
		local scraps = cutOut()
		shown = true
		if #scraps == 0 then
			return
		end
		shadow = { rack = rack, side = side, deep = depth(rack), dir = dir, x = x, speed = 0, seen = 0, phase = "With", t = 0, stopped = false, scraps = scraps }
		place(shadow :: Shadow)
		return
	end

	s.t += dt
	local r = s.rack
	local own = (root.Position - r.a):Dot(r.along) -- where they are, along the line
	local left = if s.dir == 1 then r.long - s.x else s.x
	local lit = torchBurns(character) and (root.Position - (r.a + r.along * s.x)).Magnitude < 30
	if not lit and s.phase ~= "Out" then
		s.phase, s.t = "Out", 0
	end
	local flatPace = pace:Dot(r.along) * s.dir
	if s.phase == "With" then
		s.seen = math.min(1, s.seen + dt / 0.35)
		local want = own + s.dir * rule.Ahead
		s.x += (want - s.x) * (1 - math.exp(-dt * 7))
		local stood = flatPace < 1.5
		if s.t > rule.With[1] and stood or s.t > rule.With[2] or left < 6 then
			s.phase, s.t, s.stopped = "Stands", 0, stood
		end
	elseif s.phase == "Stands" then
		s.seen = 1
		if s.t > (if s.stopped then rule.Stands[2] else rule.Stands[1]) then
			s.phase, s.t = "Goes", 0
		end
	elseif s.phase == "Goes" then
		s.speed = math.min(rule.Speed, s.speed + rule.Speed * dt / 0.45)
		s.x += s.dir * s.speed * dt
		s.seen = math.clamp(left / 1.6, 0, 1)
		if left <= 0 then
			-- round the end of the line; the last sheet moves, as if somebody had gone past it
			local e = r.a + r.along * (if s.dir == 1 then r.long else 0)
			local best, near = nil :: Sheet?, 9
			for _, sheet in sheets do
				local d = (Vector3.new(sheet.line.X, e.Y, sheet.line.Z) - e).Magnitude
				if d < near then
					best, near = sheet, d
				end
			end
			if best then
				best.swing.v += (if best.line.LookVector:Dot(s.side) > 0 then 1 else -1) * 1.5
				best.moved = true
				AudioController.cue(H.Sounds.Blanket, best.part, 0.8)
			end
			drop(s)
			return
		end
	else
		s.seen -= dt / 0.16
		if s.seen <= 0 then
			drop(s)
			return
		end
	end
	place(s)
end

--==========================================================================
local function step(dt: number)
	local h, camera = house, Workspace.CurrentCamera
	if not (h and camera) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local eye = camera.CFrame
	if h:GetAttribute("Wind") ~= (if windAt > -math.huge then windAt else nil) then
		windCame(if root and root:IsA("BasePart") then root else nil)
	end
	-- (a stone's throw from the house there is nothing to do)
	if eye.X < H.Box.X0 - L.Far or eye.X > H.Box.X1 + L.Far or eye.Z < H.Box.Z0 - L.Far or eye.Z > H.Box.Z1 + L.Far then
		return
	end
	walkers(dt)
	sway(dt, eye.Position, if windAt > -math.huge then Workspace:GetServerTimeNow() - windAt else -1)
	under(eye.Position)
	if character and root and root:IsA("BasePart") then
		goesBeside(dt, character, root, eye)
	end
end

local function find(): Instance?
	local at: Instance? = Workspace
	for _, name in WHERE do
		at = at and at:FindFirstChild(name)
	end
	return at
end

local function adopt(h: Instance)
	house = h
	table.clear(sheets)
	table.clear(blankets)
	table.clear(racks)
	windAt, blown = -math.huge, false
	table.clear(known)
	local function takeOn(d: Instance)
		if known[d] or not d:IsA("BasePart") then
			return
		elseif d.Name == "Sheet" or d.Name == "Curtain" or d.Name == "Apron" then
			known[d] = true
			hang(d)
		elseif d.Name == "Over" and d.Parent then
			known[d] = true
			watchHead(d.Parent)
		end
	end
	for _, d in h:GetDescendants() do
		takeOn(d)
	end
	if arrives then
		arrives:Disconnect()
	end
	arrives = h.DescendantAdded:Connect(takeOn)
	for _, r in H.Racks do
		local a, b = Vector3.new(r[1], H.Floor, r[2]), Vector3.new(r[3], H.Floor, r[4])
		local along_ = (b - a).Unit
		table.insert(racks, { a = a, along = along_, long = (b - a).Magnitude })
	end
end

-- What is so just now, for a check or a test (nothing in the game asks).
function LinenController.state(): any
	local moving, most = 0, 0
	for _, s in sheets do
		if s.moved then
			moving += 1
			most = math.max(most, math.abs(math.deg(s.swing.a)))
		end
	end
	return {
		house = house ~= nil,
		sheets = #sheets,
		racks = #racks,
		moving = moving,
		most = most,
		blankets = #blankets,
		wind = windAt > -math.huge,
		shown = shown,
		among = among,
		shadow = shadow and { phase = shadow.phase, x = shadow.x, seen = shadow.seen, scraps = #shadow.scraps, at = shadow.rack.a + shadow.rack.along * shadow.x },
	}
end

function LinenController.Init() end

function LinenController.Start()
	H = Config.get("PestHouse")
	L = H.Linen
	local f = Instance.new("Folder")
	f.Name = "TLK_Linen"
	f.Parent = Workspace
	stage = f
	RunService.PreSimulation:Connect(step)
	task.spawn(function()
		while true do
			local h = house
			if not (h and h.Parent) then
				house = nil
				local new = find()
				if new and new:FindFirstChild("Rooms") then
					adopt(new)
				end
			else
				local her = she()
				if her and not going[her] then
					going[her] = { root = her, at = her.Position, speed = 0 }
				end
			end
			task.wait(2)
		end
	end)
end

return LinenController
