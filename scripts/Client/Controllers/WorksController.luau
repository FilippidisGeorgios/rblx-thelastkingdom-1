--!strict
--[[
	WorksController
	Draws the works of the areas as they are worked (configs/Works): the supper bell, the cauldrons of burning fat, the ram and
	the gate it breaks. The server only writes on their models what was done and when; how each moves is
	Shared/Anim/WorksMotion; every frame between, the fire, the sparks, the sounds and the shake of it are this player's own.

	  tag TLK_Works, attribute Works =
	    "bell"      `RungAt`: children of `Swing` swing about `Axis`
	    "cauldron"  `PulledAt`, `HotAt`: children of `Pot` go over about `Axis`; the fat burns before it
	    "ram"       `Gone`, `Pace`, `GoneAt`, `SwungAt`, `WayEnd`: the whole of it along its way, `Wheel1..4` turning, `Beam` swinging
	    "gate"      `Blows`, `BlowAt`: its boards jump at every blow, and at the last they fall

	(`Axis` is a CFrame in the model's own space: X across.)

	Place: client; these things stand only in the Forgotten Lands.
	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.WorksController
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Motion = require(ReplicatedStorage.Shared.Anim.WorksMotion)
local AudioController = require(script.Parent.AudioController)
local ViewController = require(script.Parent.ViewController)

local WorksController = {}

WorksController.Name = "WorksController"

local TAG = "TLK_Works"
local FAR = 260 -- nothing is drawn farther than this

type Held = { part: BasePart, rest: CFrame }
type Work = { model: Model, step: (now: number, dt: number) -> (), last: () -> () }

local works: { [Model]: Work } = {}

local function near(at: Vector3, reach: number): number
	local camera = Workspace.CurrentCamera
	return if camera then math.clamp(1 - (camera.CFrame.Position - at).Magnitude / reach, 0, 1) else 0
end

local function number(model: Model, name: string): number
	return tonumber(model:GetAttribute(name)) or 0
end

-- Where each part stood when it was first seen: the server never moves one, so that is always its place at rest, however late it
-- came in and whatever has been drawn since.
local first: { [BasePart]: CFrame } = {}
setmetatable(first :: any, { __mode = "k" })

local function gather(from: Instance?, base: CFrame): { Held }
	local out: { Held } = {}
	if from then
		for _, p in from:GetDescendants() do
			if p:IsA("BasePart") then
				local at = first[p] or p.CFrame
				first[p] = at
				table.insert(out, { part = p, rest = base:ToObjectSpace(at) })
			end
		end
	end
	return out
end

local function place(list: { Held }, at: CFrame)
	for _, h in list do
		h.part.CFrame = at * h.rest
	end
end

-- One part nobody can touch, for a sound or a fire.
local function spot(parent: Instance, at: CFrame, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = "Spot"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size or Vector3.one
	p.CFrame = at
	p.Parent = parent
	return p
end

local FLAME = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function emitter(parent: Instance, set: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in set do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function curve(...: number): NumberSequence
	local keys = {}
	local list = { ... }
	for i = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i + 1]))
	end
	return NumberSequence.new(keys)
end

--==========================================================================
-- THE BELL
--==========================================================================
local function bellOf(model: Model): Work
	local base = model:GetPivot()
	local axis = base * (model:GetAttribute("Axis") :: any)
	local swing = gather(model:FindFirstChild("Swing"), axis)
	local at = 0
	local side = 0
	local still = true
	return {
		model = model,
		last = function() end,
		step = function(now: number)
			local rung = number(model, "RungAt")
			if rung ~= at then
				at = rung
				side = 0
				still = false
			end
			local t = now - at
			if still then
				return
			end
			local lean = Motion.ring(t)
			place(swing, axis * CFrame.Angles(lean, 0, 0))
			-- the clapper falls against it at the end of each swing
			local now2 = math.sign(Motion.ring(t + 0.02) - lean)
			if side ~= 0 and now2 ~= side and t > 0 and t < Motion.RINGS - 0.9 and swing[1] then
				AudioController.at("SupperBell", swing[1].part, math.exp(-t * 0.3))
			end
			side = now2
			if t > Motion.RINGS then
				still = true
				place(swing, axis)
			end
		end,
	}
end

--==========================================================================
-- THE CAULDRON
--==========================================================================
local GLOW = Color3.fromRGB(196, 72, 14)
local CHAR, GLOWING = "rbxassetid://110681251094979", "rbxassetid://108917847925581"

local function cauldronOf(model: Model): Work
	local cfg = Config.get("Works").Supper
	local base = model:GetPivot()
	local axis = base * (model:GetAttribute("Axis") :: any)
	local pot = gather(model:FindFirstChild("Pot"), axis)
	local fat = model:FindFirstChild("Fat", true) :: BasePart?
	local heat = model:FindFirstChild("Heat", true) :: BasePart?
	local lamp = heat and heat:FindFirstChildWhichIsA("PointLight")
	local pulled = number(model, "PulledAt")
	local folder: Folder? = nil
	local poured, still = true, true
	local ground: { ParticleEmitter } = {}
	local light: PointLight? = nil
	local burning: Sound? = nil
	local embers: ImageLabel? = nil

	local function wet(k: number) -- how full and hot it looks
		if fat then
			fat.Transparency = if k <= 0.02 then 1 else 0
			fat.Color = Color3.fromRGB(60, 30, 14):Lerp(GLOW, k)
		end
		local steam: { Instance } = if fat then fat:GetChildren() else {}
		for _, e in steam do
			if e:IsA("ParticleEmitter") then
				e.Enabled = k >= 0.98
			end
		end
		if lamp and lamp:IsA("PointLight") then
			lamp.Brightness = 1.1 + 1.2 * k
		end
	end

	local function clear()
		if folder then
			folder:Destroy()
			folder = nil
		end
		table.clear(ground)
		light, burning, embers = nil, nil, nil
	end

	local function spill()
		clear()
		local f = Instance.new("Folder")
		f.Name = "TLK_Fat"
		f.Parent = Workspace
		folder = f
		local long, wide = cfg.Fire.Long, cfg.Fire.Wide
		local lies = base * CFrame.new(0, 0.12, -3 - long / 2)
		-- three pieces: it runs out and does not appear all at once
		for i = 1, 3 do
			local part = spot(f, lies * CFrame.new(0, 0.2, long / 2 - long * (i - 0.5) / 3), Vector3.new(wide * (0.72 + 0.14 * i), 0.3, long / 3))
			task.delay((i - 1) * 0.12, function()
				if folder ~= f then
					return
				end
				table.insert(ground, emitter(part, {
					Texture = FLAME, Rate = 80, Lifetime = NumberRange.new(0.55, 1.2), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(8, 8),
					Size = curve(0, 1.2, 0.3, 4.4, 1, 0.6), Transparency = curve(0, 0.2, 0.6, 0.4, 1, 1), LightEmission = 1, LightInfluence = 0, Rotation = NumberRange.new(-25, 25),
					Color = ColorSequence.new(Color3.fromRGB(255, 176, 84), Color3.fromRGB(214, 62, 16)), EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				}))
				table.insert(ground, emitter(part, {
					Texture = SMOKE, Rate = 7, Lifetime = NumberRange.new(1.6, 2.8), Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(14, 14),
					Size = curve(0, 1.6, 1, 6), Transparency = curve(0, 1, 0.2, 0.72, 1, 1), Color = ColorSequence.new(Color3.fromRGB(34, 28, 24)),
					EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				}))
			end)
		end
		-- the ground it has run over: black earth with a ragged edge, and embers in it that no light touches (tools/fx/burn.js)
		local bed = spot(f, lies * CFrame.new(0, 0.03, 0), Vector3.new(wide * 1.24, 0.05, long * 1.16))
		bed.Name = "Bed"
		local char = Instance.new("Decal")
		char.Name = "Char"
		char.Face = Enum.NormalId.Top
		char.Texture = CHAR
		char.Parent = bed
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Embers"
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 32
		gui.LightInfluence = 0
		gui.Brightness = 1.6
		gui.ZOffset = 0.02
		gui.Adornee = bed
		gui.Parent = bed
		local picture = Instance.new("ImageLabel")
		picture.Name = "Glow"
		picture.BackgroundTransparency = 1
		picture.Size = UDim2.fromScale(1, 1)
		picture.Image = GLOWING
		picture.Parent = gui
		embers = picture
		local mid = spot(f, lies * CFrame.new(0, 3, 0))
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 142, 62)
		l.Range = 30
		l.Brightness = 3.2
		l.Shadows = false
		l.Parent = mid
		light = l
		AudioController.at("FatPour", mid)
		local s = Instance.new("Sound")
		s.SoundId = Config.get("Audio").FatBurn.Ids[1]
		s.Looped = true
		s.Volume = Config.get("Audio").FatBurn.Volume
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 8
		s.RollOffMaxDistance = 90
		s.Parent = mid
		s:Play()
		burning = s
		local k = near(mid.Position, 40)
		ViewController.jolt(-0.7 * k, 0.4 * k)
	end

	return {
		model = model,
		last = clear,
		step = function(now: number)
			local at = number(model, "PulledAt")
			if at ~= pulled then
				pulled = at
				poured, still = false, false
				if now - at > 1 then
					poured = true -- come late: only what is left of it
				end
				if heat then
					AudioController.at("ChainPull", heat)
				end
			end
			if still then
				if fat and fat:GetAttribute("Seen") ~= true then
					fat:SetAttribute("Seen", true)
					wet(1)
				end
				return
			end
			local t = now - pulled
			local tip = Motion.tip(t)
			place(pot, axis * CFrame.Angles(-tip, 0, 0))
			if not poured and t >= cfg.Pour * 0.8 then
				poured = true
				spill()
			end
			if t < 0.45 then
				wet(1)
			else
				-- empty; then it fills and comes to the boil
				wet(math.clamp((t - 5) / (cfg.Ready - 5), 0, 1))
			end
			local left = cfg.Pour + cfg.Fire.Seconds - t
			if light then
				light.Brightness = 3.2 * math.clamp(left / 1.6, 0, 1) * (0.86 + 0.14 * math.noise(now * 7, model:GetPivot().X))
			end
			if burning then
				burning.Volume = Config.get("Audio").FatBurn.Volume * math.clamp(left / 1.6, 0, 1)
			end
			if left < 0.4 then
				for _, e in ground do
					e.Enabled = false
				end
			end
			if embers then
				-- it spreads, burns, sinks to embers, and goes out some time after the flames
				local cold = math.clamp((left + 3) / 5, 0, 1)
				embers.ImageTransparency = 1 - cold * (0.82 + 0.18 * math.noise(now * 3.1, model:GetPivot().Z))
				local bed = embers.Parent and embers.Parent.Parent
				local char = bed and bed:FindFirstChild("Char")
				if char and char:IsA("Decal") then
					char.Transparency = math.clamp((-left - 1) / 4, 0, 1)
				end
			end
			if t > cfg.Ready + 0.2 and left < -5 then
				still = true
				clear()
				place(pot, axis)
				wet(1)
			end
		end,
	}
end

--==========================================================================
-- THE RAM
--==========================================================================
local WHEEL = 1.55

local function ramOf(model: Model): Work
	local cfg = Config.get("Works").Ram
	local home = model:GetPivot()
	local own = gather(model, home)
	local wheels: { { held: { Held }, axis: CFrame } } = {}
	local beam = gather(model:FindFirstChild("Beam"), home)
	local moved: { [BasePart]: boolean } = {}
	for _, h in beam do
		moved[h.part] = true
	end
	for i = 1, 4 do
		local w = model:FindFirstChild("Wheel" .. i)
		if w and w:IsA("Model") then
			local axis = home:ToObjectSpace(w:GetPivot())
			local held = gather(w, w:GetPivot())
			for _, h in held do
				moved[h.part] = true
			end
			table.insert(wheels, { held = held, axis = axis })
		end
	end
	local body: { Held } = {}
	for _, h in own do
		if not moved[h.part] then
			table.insert(body, h)
		end
	end

	local way: Motion.Way? = nil
	local wayEnd: Vector3? = nil
	local shown: number? = nil
	local speed = 0
	local swung, struck = number(model, "SwungAt"), true
	local roll: Sound? = nil
	local dirty = true
	local bump = 0

	local function sounds(on: number)
		if not roll and on > 0.01 and body[1] then
			local def = Config.get("Audio").RamRoll
			local s = Instance.new("Sound")
			s.SoundId = def.Ids[1]
			s.Looped = true
			s.Volume = 0
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance = 10
			s.RollOffMaxDistance = def.RollOffMax
			s.Parent = body[1].part
			s:Play()
			roll = s
		end
		if roll then
			local def = Config.get("Audio").RamRoll
			roll.Volume = def.Volume * on
			roll.PlaybackSpeed = def.PitchMin + (def.PitchMax - def.PitchMin) * on
		end
	end

	return {
		model = model,
		last = function()
			if roll then
				roll:Destroy()
			end
		end,
		step = function(now: number, dt: number)
			local goal = model:GetAttribute("WayEnd")
			if typeof(goal) ~= "Vector3" then
				return -- nobody has begun
			end
			if goal ~= wayEnd then
				wayEnd = goal
				local points = table.clone(cfg.Way)
				table.insert(points, goal)
				way = Motion.way(points)
			end
			local w = way :: Motion.Way
			local pace = number(model, "Pace")
			local want = math.min(w.length, number(model, "Gone") + pace * math.max(0, now - number(model, "GoneAt")))
			if not shown then
				shown = want
			end
			-- it takes up and loses speed like the weight it is, and never jumps
			local s = shown :: number
			local target = pace + math.clamp((want - s) * 1.6, -3, 3)
			speed += (target - speed) * (1 - math.exp(-dt * 2.6))
			if math.abs(want - s) > 14 then
				s, speed = want, pace
			end
			s = math.clamp(s + speed * dt, 0, w.length)
			local moving = math.abs(speed) > 0.03
			local at = number(model, "SwungAt")
			if at ~= swung then
				swung = at
				struck = now - at > 1.5
				dirty = true
				if not struck and beam[1] then
					AudioController.at("RamDraw", beam[1].part)
				end
			end
			local t = now - swung
			local swinging = swung > 0 and t < Motion.SWING
			shown = s
			sounds(math.clamp(speed / cfg.Speed, 0, 1.3))
			if not (moving or swinging or dirty) then
				return
			end
			dirty = moving or swinging
			local rough = math.clamp(speed / cfg.Speed, 0, 1)
			bump += speed * dt
			local frame = Motion.along(w, s)
				* CFrame.new(0, 0.05 * rough * math.noise(bump * 0.9, 1.7), 0)
				* CFrame.Angles(math.rad(0.7) * rough * math.noise(bump * 0.5, 8.1), 0, math.rad(1.1) * rough * math.noise(bump * 0.6, 3.3))
			local off = Motion.swing(t)
			if swinging then
				-- the whole of it rocks against the blow
				frame *= CFrame.new(0, 0, -0.06 * off)
			end
			place(body, frame)
			for _, wheel in wheels do
				place(wheel.held, frame * wheel.axis * CFrame.Angles(-s / WHEEL, 0, 0))
			end
			-- it hangs: at the ends of its swing it is a little higher
			local lift = math.min(0.6, off * off * 0.045)
			place(beam, frame * CFrame.new(0, lift + 0.05 * rough * math.sin(bump * 1.3), off + 0.12 * rough * math.sin(bump * 0.8)))
			if swinging and not struck and t >= Motion.HIT then
				struck = true
				if beam[1] then
					AudioController.at("RamBlow", beam[1].part)
				end
				local k = near(frame.Position, 60)
				ViewController.jolt(-2.8 * k, (if math.random() < 0.5 then -1 else 1) * 1.6 * k)
			end
		end,
	}
end

--==========================================================================
-- THE GATE
--==========================================================================
local function gateOf(model: Model): Work
	type Board = { held: { Held }, foot: CFrame, late: number, turn: number, x: number }
	local boards: { Board } = {}
	for _, b in model:GetChildren() do
		if b:IsA("Model") and b.Name:sub(1, 5) == "Board" then
			local foot = b:GetPivot()
			local x = model:GetPivot():PointToObjectSpace(foot.Position).X
			table.insert(boards, { held = gather(b, foot), foot = foot, late = math.abs(x) * 0.028 + math.random() * 0.22, turn = (math.random() - 0.5) * 16, x = x })
		end
	end
	local at, blows = number(model, "BlowAt"), number(model, "Blows")
	local still = blows == 0
	local thud: { [Board]: boolean } = {}
	local bits: Folder? = nil

	local function splinters(strong: number)
		if bits then
			bits:Destroy()
		end
		local f = Instance.new("Folder")
		f.Name = "TLK_Splinters"
		f.Parent = Workspace
		bits = f
		local mid = spot(f, model:GetPivot() * CFrame.new(0, 4.6, 1.2), Vector3.new(5, 3, 1))
		local e = emitter(mid, {
			Texture = SMOKE, Rate = 0, Lifetime = NumberRange.new(0.9, 1.9), Speed = NumberRange.new(4, 14), SpreadAngle = Vector2.new(60, 60), Drag = 2.5,
			Size = curve(0, 1.4, 1, 6), Transparency = curve(0, 0.55, 1, 1), Color = ColorSequence.new(Color3.fromRGB(112, 96, 76)), EmissionDirection = Enum.NormalId.Back,
		})
		e:Emit(math.floor(16 * strong))
		for _ = 1, math.floor(9 * strong) do
			local p = Instance.new("Part")
			p.Name = "Splinter"
			p.Size = Vector3.new(0.16 + math.random() * 0.3, 0.8 + math.random() * 1.9, 0.1 + math.random() * 0.12)
			p.Material = Enum.Material.Wood
			p.Color = Color3.fromRGB(122, 92, 62)
			p.CanTouch, p.CanQuery = false, false
			p.CollisionGroup = "Default"
			p.CFrame = mid.CFrame * CFrame.new((math.random() - 0.5) * 6, (math.random() - 0.5) * 4, 0.6) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			p.AssemblyLinearVelocity = mid.CFrame:VectorToWorldSpace(Vector3.new((math.random() - 0.5) * 26, 10 + math.random() * 16, 8 + math.random() * 18))
			p.AssemblyAngularVelocity = Vector3.new(math.random() * 20, math.random() * 20, math.random() * 20)
			p.Parent = f
		end
		task.delay(9, function()
			f:Destroy()
		end)
	end

	local function draw(now: number)
		local t = now - at
		local down = blows >= Config.get("Works").Ram.Swings
		local lean = math.rad(1.3) * (blows - (if down then 1 else 0))
		for _, b in boards do
			local close = math.exp(-math.abs(b.x) / 9)
			local jump = if t >= 0 and t < 1.6 then math.rad(5) * close * math.exp(-t * 5) * math.cos(t * 26) else 0
			if not down then
				place(b.held, b.foot * CFrame.new(0, 0, -0.35 * blows * close) * CFrame.Angles(-lean * close - jump, 0, math.rad(b.turn * 0.05) * blows * close))
			else
				-- they go over, one after the other, away from the ram, and knock once when they lie
				local k = math.max(0, t - b.late)
				local fall = math.min(1, (k / 1.25) ^ 2.1)
				local after = k - 1.25
				local bounce = if after > 0 then math.rad(3.4) * math.exp(-after * 4) * math.abs(math.sin(after * 9)) else 0
				local up = 0.36 + 0.09 * (b.x % 3)
				place(b.held, b.foot * CFrame.new(0, up * fall, -1.6 * fall) * CFrame.Angles(0, math.rad(b.turn) * fall, 0) * CFrame.Angles(-math.rad(90) * fall + bounce, 0, 0))
				if after > 0 and not thud[b] then
					thud[b] = true
					if t < 5 and b.held[1] then
						AudioController.at("BoardFall", b.held[1].part)
						local n = near(b.foot.Position, 50)
						ViewController.jolt(-0.5 * n, 0.3 * n)
					end
				end
			end
		end
	end

	return {
		model = model,
		last = function()
			if bits then
				bits:Destroy()
			end
		end,
		step = function(now: number)
			local b = number(model, "BlowAt")
			if b ~= at then
				at, blows = b, number(model, "Blows")
				still = false
				if now - at < 1.5 then
					splinters(if blows >= 3 then 2.4 else 1)
					if boards[1] then
						AudioController.at("WoodBreak", boards[1].held[1].part, if blows >= 3 then 1.25 else 1)
					end
				end
				if blows >= Config.get("Works").Ram.Swings then
					for _, d in model:GetDescendants() do
						if d:IsA("BasePart") then
							d.CanCollide = false
						end
					end
				end
			end
			if still then
				return
			end
			draw(now)
			if now - at > 6 then
				still = true
			end
		end,
	}
end

--==========================================================================
-- The heap over the way out of area 8: a stone of the siege engine throws a third of it into the yard
--==========================================================================
local function heapOf(model: Model): Work
	type Stone = { part: BasePart, from: CFrame, to: Vector3, blow: number, late: number, high: number, turn: Vector3, lay: boolean }
	local stones: { Stone } = {}
	local base = model:GetPivot() -- on the ground in the middle of the way out, looking (-Z) out of the yard
	for _, p in model:GetDescendants() do
		local blow = p:GetAttribute("Blow")
		if p:IsA("BasePart") and typeof(blow) == "number" and blow > 0 then
			if not first[p] then
				first[p] = p.CFrame
			end
			local from = first[p] :: CFrame
			local own = base:PointToObjectSpace(from.Position)
			-- each stone's own dice, the same at every look: out into the yard, and aside, so that the way itself is clear
			local dice = Random.new(math.floor(own.X * 97 + own.Y * 13 + own.Z * 31))
			local side = if own.X + dice:NextNumber(-6, 6) >= 0 then 1 else -1
			local lies = Vector3.new(side * dice:NextNumber(13, 34), p.Size.Y * 0.3, own.Z + dice:NextNumber(9, 34))
			local hit = Vector3.new(0, 24 - 8 * blow, 4)
			table.insert(stones, {
				part = p, from = from, to = base * lies, blow = blow, late = (own - hit).Magnitude * 0.012 + dice:NextNumber(0, 0.1),
				high = dice:NextNumber(3, 13) + (3 - blow) * 1.5, turn = Vector3.new(dice:NextNumber(-5, 5), dice:NextNumber(-3, 3), dice:NextNumber(-5, 5)), lay = false,
			})
		end
	end
	local blows, at = number(model, "Blows"), number(model, "BlowAt")
	local since: { number } = {}
	for i = 1, blows do
		since[i] = 0
	end
	local still = false
	local dust: Part? = nil

	local function clouds(n: number)
		if dust then
			dust:Destroy()
		end
		local d = spot(Workspace, base * CFrame.new(0, 26 - 8 * n, 6), Vector3.new(30, 6, 6))
		dust = d
		local e = emitter(d, {
			Texture = SMOKE, Rate = 0, Lifetime = NumberRange.new(2.2, 5), Speed = NumberRange.new(6, 26), SpreadAngle = Vector2.new(70, 70), Drag = 2.2,
			Size = curve(0, 5, 0.3, 13, 1, 22), Transparency = curve(0, 0.35, 0.4, 0.62, 1, 1), Color = ColorSequence.new(Color3.fromRGB(126, 118, 106)),
			Acceleration = Vector3.new(0, 1.5, 0), RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360),
		})
		e:Emit(60)
		task.delay(6, function()
			d:Destroy()
		end)
		AudioController.at("HeapBreak", d)
		task.delay(0.55, function()
			if d.Parent then
				AudioController.at("HeapFall", d)
			end
		end)
		local share = near(base.Position, 190)
		ViewController.jolt(-2.4 * share, 1.5 * share)
	end

	return {
		model = model,
		last = function()
			if dust then
				dust:Destroy()
			end
		end,
		step = function(now: number)
			local b = number(model, "BlowAt")
			if b ~= at then
				at, blows = b, number(model, "Blows")
				since[blows] = at
				still = false
				if now - at < 2 then
					clouds(blows)
				end
			end
			if still then
				return
			end
			local moving = false
			for _, s in stones do
				if s.blow <= blows then
					local t = now - (since[s.blow] or 0) - s.late
					if t <= 0 then
						moving = true
						continue
					end
					local p, lies = Motion.thrown(s.from.Position, s.to, s.high, t)
					if not lies then
						moving = true
						s.part.CFrame = CFrame.new(p) * CFrame.Angles(s.turn.X * t, s.turn.Y * t, s.turn.Z * t) * s.from.Rotation
						s.part.CanCollide = false
					else
						-- it lies in the yard a while, then the ground takes it: the way stays clear
						local gone = math.clamp((t - 26 - s.late * 9) / 4, 0, 1)
						if not s.lay then
							s.lay = true
							s.part.CanCollide = false
							s.part.CFrame = CFrame.new(s.to) * CFrame.Angles(s.turn.X, s.turn.Y, s.turn.Z) * s.from.Rotation
						end
						if gone > 0 and gone < 1 then
							s.part.CFrame = CFrame.new(s.to - Vector3.new(0, gone * s.part.Size.Y, 0)) * CFrame.Angles(s.turn.X, s.turn.Y, s.turn.Z) * s.from.Rotation
						elseif gone >= 1 then
							s.part.Transparency = 1
						end
						moving = moving or gone < 1
					end
				end
			end
			still = not moving
		end,
	}
end

--==========================================================================
-- The woman at the window (area 7): she breathes, she hums, and when somebody comes near she is gone like smoke
--==========================================================================
local FADE = 2.6
local PALE = 0.12 -- how far she is seen through while she stands there

local function motherOf(model: Model): Work
	local base = model:GetPivot()
	local held = gather(model, base)
	local at = number(model, "GoneAt")
	local song: Sound? = nil
	local smoke: ParticleEmitter? = nil
	local shown = -1

	local function clear(t: number)
		if t ~= shown then
			shown = t
			for _, h in held do
				h.part.Transparency = if h.part.Name == "HumanoidRootPart" then 1 else t
			end
		end
	end
	local middle = held[1] and held[1].part
	for _, h in held do
		h.part.CastShadow = false
		if h.part.Name == "UpperTorso" then
			middle = h.part
		end
	end

	return {
		model = model,
		last = function()
			if song then
				song:Destroy()
			end
			if smoke then
				smoke:Destroy()
			end
		end,
		step = function(now: number)
			at = number(model, "GoneAt")
			local t = if at > 0 then now - at else -1
			local cfg = Config.get("Audio").Lullaby
			if model:GetAttribute("Sings") == true and t < 0 and not song and middle then
				local s = Instance.new("Sound")
				s.Name = "Lullaby"
				s.SoundId = cfg.Ids[1]
				s.Looped = true
				s.Volume = cfg.Volume
				s.RollOffMode = Enum.RollOffMode.InverseTapered
				s.RollOffMinDistance = cfg.Near
				s.RollOffMaxDistance = cfg.RollOffMax
				s.Parent = middle
				s:Play()
				song = s
			end
			if t < 0 then
				-- a breath every four seconds, and a slow sway with the song
				local sway = math.sin(now * 1.31) * math.rad(1.1)
				place(held, base * CFrame.Angles(math.sin(now * 1.57) * math.rad(0.35), 0, sway) * CFrame.new(0, math.sin(now * 1.57) * 0.012, 0))
				clear(PALE)
				return
			end
			local k = math.clamp(t / FADE, 0, 1)
			if song then
				song.Volume = cfg.Volume * (1 - k) ^ 2
				if k >= 1 then
					song:Destroy()
					song = nil
				end
			end
			if k < 1 and not smoke and middle then
				smoke = emitter(middle, {
					Texture = SMOKE, Rate = 34, Lifetime = NumberRange.new(1.2, 2.6), Speed = NumberRange.new(0.3, 1.2), SpreadAngle = Vector2.new(180, 180),
					Size = curve(0, 1.1, 1, 3.2), Transparency = curve(0, 1, 0.2, 0.72, 1, 1), Color = ColorSequence.new(Color3.fromRGB(206, 200, 190)),
					Acceleration = Vector3.new(0, 1.6, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-14, 14), LightInfluence = 0.6,
				})
			end
			if smoke and k > 0.6 then
				smoke.Enabled = false
			end
			if shown < 1 then
				place(held, base * CFrame.new(0, 0.5 * k * k, 0))
				clear(PALE + (1 - PALE) * k ^ 0.8)
			end
		end,
	}
end

--==========================================================================
local KINDS: { [string]: (Model) -> Work } = { bell = bellOf, cauldron = cauldronOf, ram = ramOf, gate = gateOf, heap = heapOf, mother = motherOf }

local function add(thing: Instance)
	if not thing:IsA("Model") or works[thing] or not thing:IsDescendantOf(Workspace) then
		return
	end
	local make = KINDS[tostring(thing:GetAttribute("Works"))]
	if make then
		works[thing] = make(thing)
		-- its parts may come in after it (streaming): then it is put together again
		local waiting = false
		thing.DescendantAdded:Connect(function(d)
			if waiting or not d:IsA("BasePart") then
				return
			end
			waiting = true
			task.delay(0.2, function()
				waiting = false
				local w = works[thing]
				if w then
					w.last()
					works[thing] = make(thing)
				end
			end)
		end)
	end
end

function WorksController.Init() end

function WorksController.Start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(thing)
		local w = works[thing :: Model]
		if w then
			works[thing :: Model] = nil
			w.last()
		end
	end)
	for _, thing in CollectionService:GetTagged(TAG) do
		add(thing)
	end
	RunService.RenderStepped:Connect(function(dt: number)
		if next(works) == nil then
			return
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye, now = camera.CFrame.Position, Workspace:GetServerTimeNow()
		for model, w in works do
			if model:GetAttribute("Works") == "ram" or (model:GetPivot().Position - eye).Magnitude < FAR then
				w.step(now, dt)
			end
		end
	end)
end

return WorksController
