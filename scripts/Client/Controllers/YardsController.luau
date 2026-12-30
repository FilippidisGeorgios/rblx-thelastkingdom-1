--!strict
--[[
	YardsController (2026-12-30)
	What the Drowned Yards look like and sound like on THIS player's screen (docs/systems/DrownedYards.md). The server says what
	is so (Server/World/Trial/Yards); everything that moves for longer than an instant is worked out here from that, so nothing of
	it is sent again and again and all of it is smooth:

	  the floats    how high each lies (Shared/World/Floats), how it rocks, how it leans toward whoever stands on it, how it is
	                thrown up by a blow from below. Their decks are moved HERE: what a player stands on is on their own screen
	  the wheels    turn while somebody turns them, and the rack of the sluice goes up beside them
	  the planks    fall over from where they stood ready
	  the boat      the child's, with its candle, always a few leaps ahead; and the little fleet, whose candles catch at the end
	  the water     splashes, rings round whoever swims, the wall of water that goes over a ledge and takes you with it
	  the dead      who have stepped into it beat it with their arms
	  under it      with your eyes under the water nothing is seen but what is near, and heard as through a wall (UI/UnderWater)

	Place: client, both places (the lobby has nothing that carries the tag). Folder: Client/Controllers, booted by the Loader.
	Numbers, sounds and words: configs/Yards.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioController = require(script.Parent.AudioController)
local LightZoneController = require(script.Parent.LightZoneController)
local ViewController = require(script.Parent.ViewController)
local ZombieAnimController = require(script.Parent.ZombieAnimController)

local BigWord = require(script.Parent.Parent.UI.BigWord)
local Rumble = require(script.Parent.Parent.UI.Rumble)
local ScreenEdges = require(script.Parent.Parent.UI.ScreenEdges)
local UnderWater = require(script.Parent.Parent.UI.UnderWater)

local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local Config = require(ReplicatedStorage.Shared.Config)
local DrownedMotion = require(ReplicatedStorage.Shared.Anim.DrownedMotion)
local Floats = require(ReplicatedStorage.Shared.World.Floats)
local Lake = require(ReplicatedStorage.Shared.World.Lake)
local LakeFx = require(ReplicatedStorage.Shared.World.LakeFx)
local Net = require(ReplicatedStorage.Shared.Net)

local YardsController = {}

YardsController.Name = "YardsController"

local FLOAT_TAG = "TLK_Float"
local DEAD_TAG = "TLK_Undead"
local NEAR = 150 -- studs from the eyes: only these floats are moved
local FEET = 3 -- from the middle of a body to its soles

type Float = {
	model: Model,
	deck: BasePart,
	size: Vector3,
	home: CFrame, -- its place, without a height
	rest: number, -- how high its top lies when there is no water left under it
	state: Floats.State,
	bears: number,
	top: number,
	lean: Vector3, -- how it leans: x and z in degrees, y unused
	pushed: Vector3, -- and how fast that changes
	phase: number,
	at: number, -- when it was last moved here
	was: boolean, -- somebody stood on it
	creak: number,
	lamp: Light?, -- the lantern that hangs over it (one has one)
	glow: BasePart?,
	bright: number,
}
type Body = { inside: boolean, next: number, at: number, last: Vector3? }

local player = Players.LocalPlayer
local cfg: any = nil

local floats: { [Model]: Float } = {}
local bodies: { [Player]: Body } = {}
local place: Instance? = nil -- the part of the yards that holds the things
local wash: { force: LinearVelocity, point: Attachment, till: number, began: number, v: Vector3 }? = nil
local edges: any = nil
local loops: { [string]: Sound } = {}
local boatAt: Vector3? = nil
local boatDir = Vector3.zAxis
type Little = { model: Model, hull: BasePart, flame: BasePart?, light: Light?, ground: number?, lit: boolean, y: number? }
local fleet: { [number]: Little } = {}
local beating: { [Model]: { stand: ZombieAnimController.Stand?, motion: DrownedMotion.Drowned?, since: number, next: number, sound: number, last: number } } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function eyes(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function rootOf(p: Player): BasePart?
	local character = p.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

--==========================================================================
-- What floats
--==========================================================================
local function learn(model: Instance)
	if not model:IsA("Model") or floats[model] then
		return
	end
	local deck = model:WaitForChild("Deck", 10)
	local home, rest, kind = model:GetAttribute("Home"), model:GetAttribute("Rest"), model:GetAttribute("Kind")
	local size = typeof(kind) == "string" and cfg.FloatKinds[kind]
	if not (deck and deck:IsA("BasePart") and typeof(home) == "CFrame" and typeof(rest) == "number" and size and model.Parent) then
		return
	end
	local folder = model.Parent
	local f: Float = {
		model = model,
		deck = deck,
		size = size,
		home = home,
		rest = rest,
		state = Floats.read(model),
		bears = cfg.Float.Bears,
		top = deck.Position.Y + cfg.Float.Hull / 2,
		lean = Vector3.zero,
		pushed = Vector3.zero,
		phase = (home.X * 0.37 + home.Z * 0.61) % (2 * math.pi),
		at = 0,
		was = false,
		creak = 0,
		lamp = nil,
		glow = nil,
		bright = 0,
	}
	local glow = model:FindFirstChild("LampGlow")
	local lamp = glow and glow:FindFirstChildWhichIsA("Light")
	if glow and glow:IsA("BasePart") and lamp then
		f.lamp, f.glow, f.bright = lamp, glow, (lamp :: any).Brightness
	end
	floats[model] = f
	local function read()
		f.state = Floats.read(model)
	end
	for _, name in { "On", "Worn", "WornAt", "Under", "Struck", "Lost" } do
		model:GetAttributeChangedSignal(name):Connect(read)
	end
	local function bears()
		local n = folder and folder:GetAttribute("Bears")
		f.bears = if typeof(n) == "number" then n else cfg.Float.Bears
	end
	bears()
	if folder then
		folder:GetAttributeChangedSignal("Bears"):Connect(bears)
	end
end

-- Where on it somebody stands: the middle of all of them, each side -1..1, and how many.
local function borne(f: Float, roots: { Vector3 }): (number, number, number)
	local x, z, n = 0, 0, 0
	for _, at in roots do
		local p = f.home:PointToObjectSpace(Vector3.new(at.X, f.home.Y, at.Z))
		local a, b = p.X / (f.size.X / 2), p.Z / (f.size.Z / 2)
		if math.abs(a) < 1.12 and math.abs(b) < 1.12 and math.abs(at.Y - FEET - f.top) < 1.4 then
			x, z, n = x + a, z + b, n + 1
		end
	end
	return if n > 0 then math.clamp(x / n, -1, 1) else 0, if n > 0 then math.clamp(z / n, -1, 1) else 0, n
end

local function moveFloat(f: Float, dt: number, now: number, level: number, roots: { Vector3 })
	local F = cfg.Float
	local top = Floats.top(F, level, f.rest, f.state, now, f.bears)
	local lost = Floats.lost(f.state, now)
	local afloat = Floats.afloat(F, level, f.rest) and not lost
	local fresh = now - f.at > 0.6
	f.at = now
	-- (a blow from below and the going under are quick; a foot on it, slow)
	local quick = if Floats.thrown(F, f.state, now) > 0 or Floats.dip(F, f.state, now) > 0 then 26 else 7
	-- (its light goes down with it: one sees it under the water a while, and then no more)
	local lamp, glow = f.lamp, f.glow
	if lamp and glow then
		local share = if lost then math.clamp(1 - (now - (f.state.lost :: number) - 2.2) / 1.6, 0, 1) else 1
		;(lamp :: any).Brightness = f.bright * share
		glow.Transparency = 0.35 + 0.65 * (1 - share)
		if (share > 0.5) ~= CollectionService:HasTag(glow, "TLK_Glint") then
			if share > 0.5 then
				CollectionService:AddTag(glow, "TLK_Glint")
			else
				CollectionService:RemoveTag(glow, "TLK_Glint")
			end
		end
	end
	f.top = if fresh then top else f.top + (top - f.top) * (1 - math.exp(-quick * dt))
	local x, z, n = borne(f, roots)
	local tilt = if afloat then F.Tilt else 0
	-- toward whoever stands on it, and it rocks a little by itself (a spring: after a leap it swings)
	local want = Vector3.new(z * tilt + (if afloat then 0.8 * math.sin(now * 0.9 + f.phase) else 0), 0, -x * tilt + (if afloat then 0.8 * math.sin(now * 1.13 + f.phase * 1.7) else 0))
	if fresh then
		f.lean, f.pushed = want, Vector3.zero
	else
		f.pushed += ((want - f.lean) * 46 - f.pushed * 6.5) * dt
		f.lean += f.pushed * dt
	end
	local bob = if afloat then 0.05 * math.sin(now * 1.24 + f.phase) + 0.03 * math.sin(now * 1.9 + f.phase * 2.3) else 0
	f.deck.CFrame = (f.home + Vector3.new(0, f.top + bob, 0)) * CFrame.Angles(math.rad(f.lean.X), 0, math.rad(f.lean.Z)) * CFrame.new(0, -F.Hull / 2, 0)

	-- a foot on it: rings go out from it, and it complains
	local on = n > 0
	if on ~= f.was then
		f.was = on
		if on and afloat then
			f.pushed += Vector3.new(z * 26, 0, -x * 26)
			LakeFx.ring(Vector3.new(f.home.X, level, f.home.Z), 1.9)
			if now > f.creak then
				f.creak = now + 0.9
				AudioController.cue(cfg.Sounds.Creak, f.deck, 0.75 + 0.35 * math.random(), 0.88 + 0.26 * math.random())
			end
		end
	elseif on and afloat and now > f.creak and Floats.worn(F, f.state, now, f.bears) > f.bears * 0.45 then
		-- it will not bear much longer
		f.creak = now + 0.75
		LakeFx.ring(Vector3.new(f.home.X, level, f.home.Z), 1.7)
		AudioController.cue(cfg.Sounds.Creak, f.deck, 1.1, 1.05 + 0.3 * math.random())
	end
end

--==========================================================================
-- Who is in the water
--==========================================================================
local function stepBody(p: Player, root: BasePart, now: number, level: number?)
	local b = bodies[p]
	if not b then
		b = { inside = false, next = 0, at = now, last = nil }
		bodies[p] = b
	end
	local at = root.Position
	local inside = Lake.has(at, level)
	local v = root.AssemblyLinearVelocity
	if inside ~= b.inside then
		b.inside = inside
		if now - b.at > 0.35 and level then
			local surface = Vector3.new(at.X, level, at.Z)
			if inside then
				local size = math.clamp(0.55 + math.max(0, -v.Y) / 42, 0.55, 1.35)
				LakeFx.splash(surface, size, p == player)
				AudioController.cue(if size > 0.75 then cfg.Sounds.Splash else cfg.Sounds.Plop, root, math.clamp(size, 0.6, 1), 0.94 + 0.12 * math.random())
				if p == player then
					ViewController.jolt(-0.9 * size, 0.5 * size * (if math.random() < 0.5 then 1 else -1))
				end
			elseif Lake.stands(level) then
				LakeFx.splash(surface, 0.4, p == player)
				AudioController.cue(cfg.Sounds.Plop, root, 0.7, 0.8 + 0.1 * math.random())
			end
		end
		b.at = now
		b.next = now + 0.4
	elseif inside and level and now >= b.next then
		-- a stroke of the arms
		local speed = flat(v).Magnitude
		local ahead = if speed > 1 then flat(v).Unit * 1.6 else Vector3.zero
		LakeFx.ring(Vector3.new(at.X, level, at.Z) + ahead, if speed > 3 then 1.5 else 1)
		if speed > 3 then
			AudioController.cue(cfg.Sounds.Plop, root, 0.24 + 0.1 * math.random(), 0.62 + 0.2 * math.random())
		end
		b.next = now + (if speed > 3 then 0.58 else 1.5)
	end
end

--==========================================================================
-- The dead who have stepped into it
--==========================================================================
local function stepDead(now: number, dt: number, level: number?)
	for _, m in CollectionService:GetTagged(DEAD_TAG) do
		if m:GetAttribute("Thrash") ~= true or not m:IsA("Model") or not m:IsDescendantOf(Workspace) then
			continue
		end
		local b = beating[m]
		if not b then
			b = { stand = nil, motion = nil, since = now, next = now, sound = 0, last = os.clock() }
			beating[m] = b
			m.Destroying:Once(function()
				beating[m] = nil
			end)
		end
		if not b.stand then
			local mine = b
			local new: ZombieAnimController.Stand = {
				at = nil,
				again = true,
				make = function(rig: ClipPlayer.Rig, _: CFrame)
					local s = mine.motion
					if not s or s.rig ~= rig then
						s = DrownedMotion.new(rig)
						mine.motion = s
					end
					local clock = os.clock()
					local step = clock - mine.last
					mine.last = clock
					return DrownedMotion.thrash(s :: DrownedMotion.Drowned, step, 1)
				end,
			}
			if ZombieAnimController.stand(m, new) then
				b.stand = new
				b.last = os.clock()
			end
		end
		local s = b.stand
		if s then
			s.again = true
		end
		-- (the water boils where he beats it, until he is under)
		local root = m.PrimaryPart
		if root and level and Lake.stands(level) and math.abs(root.Position.Y - level) < 1.6 and (root.Position - eyes()).Magnitude < 170 then
			if now >= b.next then
				b.next = now + 0.17
				LakeFx.splash(Vector3.new(root.Position.X + math.random() * 3 - 1.5, level, root.Position.Z + math.random() * 3 - 1.5), 0.5 + 0.25 * math.random())
			end
			if now >= b.sound then
				b.sound = now + 0.42
				AudioController.cue(cfg.Sounds.Splash, root, 0.4 + 0.2 * math.random(), 1.1 + 0.25 * math.random())
			end
		end
	end
end

--==========================================================================
-- The wheels, the planks, the boat
--==========================================================================
local function thing(name: string): Model?
	local f = place
	local m = f and f:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

local function wheelLoop(name: string): Sound
	local s = loops[name]
	if s then
		return s
	end
	local spec = cfg.Sounds.Turn
	local new = Instance.new("Sound")
	new.Name = name
	new.SoundId = spec.Id
	new.PlaybackSpeed = spec.Speed
	new.Looped = true
	new.Volume = 0
	new.RollOffMode = Enum.RollOffMode.InverseTapered
	new.RollOffMinDistance = 9
	new.RollOffMaxDistance = spec.Reach
	local group = SoundService:FindFirstChild("TLK_Effects")
	if group and group:IsA("SoundGroup") then
		new.SoundGroup = group
	end
	loops[name] = new
	return new
end

local turnedAt: { [Model]: number } = {} -- how far each wheel is drawn
local function stepWheel(i: number, now: number, dt: number)
	local m = thing("Sluice" .. i)
	local wheel = m and m:FindFirstChild("Wheel")
	local rack = m and m:FindFirstChild("Rack")
	local axle = m and m:GetAttribute("Axle")
	if not (m and wheel and wheel:IsA("Model") and typeof(axle) == "CFrame") then
		return
	end
	local share, since, rate = m:GetAttribute("Turned"), m:GetAttribute("TurnedAt"), m:GetAttribute("TurnRate")
	local s = if typeof(share) == "number" then share else 0
	local r = if typeof(rate) == "number" then rate else 0
	if typeof(since) == "number" and r ~= 0 then
		s += r * math.max(0, now - since)
	end
	s = math.clamp(s, 0, 1)
	local drawn = turnedAt[m] or 0
	-- (it is told a few times a second: it goes there evenly)
	local to = drawn + (s - drawn) * (1 - math.exp(-9 * dt))
	if math.abs(to - drawn) > 1e-5 or turnedAt[m] == nil then
		turnedAt[m] = to
		wheel:PivotTo(axle * CFrame.Angles(to * cfg.Sluice.Turns * 2 * math.pi, 0, 0))
		if rack and rack:IsA("Model") then
			local low = rack:GetAttribute("Low")
			if typeof(low) ~= "CFrame" then
				low = rack:GetPivot()
				rack:SetAttribute("Low", low)
			end
			rack:PivotTo((low :: CFrame) + Vector3.new(0, 3.2 * to, 0))
		end
	end
	-- the iron complains while it turns
	local loop = wheelLoop("Turn" .. i)
	local hub = wheel:FindFirstChildWhichIsA("BasePart")
	if loop.Parent ~= hub and hub then
		loop.Parent = hub
	end
	local want = if r > 0 then cfg.Sounds.Turn.Volume else 0
	loop.Volume += (want - loop.Volume) * math.min(1, dt * 6)
	if want > 0 and not loop.IsPlaying then
		loop:Play()
	elseif want == 0 and loop.IsPlaying and loop.Volume < 0.01 then
		loop:Stop()
	end
end

local function stepPlank(i: number, now: number)
	local m = thing("ReadyPlank" .. i)
	local laid, lie, from = m and m:GetAttribute("Laid"), m and m:GetAttribute("Lie"), m and m:GetAttribute("Stand")
	if not (m and typeof(laid) == "number" and typeof(lie) == "CFrame" and typeof(from) == "CFrame") then
		return
	end
	local t = (now - laid) / cfg.Plank.Seconds
	if t < 0 or t > 1.4 then
		return -- (the server has laid it)
	end
	local share = math.clamp(t, 0, 1) ^ 2
	m:PivotTo(from:Lerp(lie, share) + Vector3.new(0, 1.6 * math.sin(share * math.pi), 0))
end

-- How high the bed of the lake lies there. (Not ZombieAnimController's ground, which looks a step up and a step down only; and the
-- water itself would be struck by a ray that is not told to go through it.)
local bed = RaycastParams.new()
bed.FilterType = Enum.RaycastFilterType.Include
bed.FilterDescendantsInstances = { Workspace.Terrain }
bed.IgnoreWater = true
local function bottom(at: Vector3): number
	local hit = Workspace:Raycast(Vector3.new(at.X, 14, at.Z), Vector3.new(0, -18, 0), bed)
	return if hit then hit.Position.Y else 2
end

local function stepBoat(now: number, dt: number, level: number?)
	local m = thing("Boat")
	local hull = m and m.PrimaryPart
	local goal = m and m:GetAttribute("Goal")
	if not (m and hull) then
		return
	end
	local at = boatAt or hull.Position
	if typeof(goal) == "Vector3" then
		local way = flat(goal - at)
		if way.Magnitude > 90 then
			at = goal -- (a new run)
		elseif way.Magnitude > 0.3 then
			boatDir = boatDir:Lerp(way.Unit, math.min(1, dt * 1.2))
			at += way.Unit * math.min(way.Magnitude, cfg.Boat.Speed * dt)
		end
	end
	local ground = bottom(at)
	local y = math.max(if Lake.stands(level) then (level :: number) + cfg.Boat.Over else -100, ground + 0.12)
	local afloat = y > ground + 0.4
	boatAt = Vector3.new(at.X, y, at.Z)
	local rock = if afloat then 1 else 0
	local dir = if boatDir.Magnitude > 0.05 then boatDir.Unit else Vector3.zAxis
	hull.CFrame = CFrame.lookAlong(Vector3.new(at.X, y + rock * 0.05 * math.sin(now * 2.1), at.Z), dir) * CFrame.Angles(math.rad(rock * 3 * math.sin(now * 1.7)), 0, math.rad(if afloat then 5 * math.sin(now * 1.27) else 14))
end

-- The little fleet: dark boats that drift about the lake. The water puts them down along the way to the gate, and from `LitAt` on
-- (the trial sets it) their candles catch one after another.
local function little(i: number): Little?
	local one = fleet[i]
	if one and one.model.Parent then
		return one
	end
	local m = thing("Fleet" .. i)
	local hull = m and m.PrimaryPart
	if not (m and hull) then
		return nil
	end
	local flame = m:FindFirstChild("Flame")
	local new: Little = {
		model = m,
		hull = hull,
		flame = if flame and flame:IsA("BasePart") then flame else nil,
		light = if flame then flame:FindFirstChildWhichIsA("Light", true) else nil,
		ground = nil,
		lit = false,
		y = nil,
	}
	fleet[i] = new
	return new
end

local function stepFleet(now: number, dt: number, level: number?, camera: Vector3)
	local spec = cfg.Fleet
	local things = place
	local litAt = things and things:GetAttribute("LitAt")
	for i, home in spec.At do
		local one = little(i)
		if not one then
			continue
		end
		local on = type(litAt) == "number" and now >= litAt + (i - 1) * spec.Each
		if on ~= one.lit then
			one.lit = on
			local flame, light = one.flame, one.light
			if light then
				light.Enabled = on
			end
			if flame then
				flame.Transparency = if on then 0 else 1
				if on then
					CollectionService:AddTag(flame, "TLK_Glint")
					if now - (litAt :: number) < 30 then -- (whoever comes later finds them burning)
						AudioController.cue(cfg.Sounds.Lit, flame, 1, 0.94 + 0.12 * math.random())
					end
				else
					CollectionService:RemoveTag(flame, "TLK_Glint")
				end
			end
		end
		if (home - camera).Magnitude > 420 then
			continue
		end
		local ground = one.ground
		if not ground then
			ground = bottom(home) + 0.12
			one.ground = ground
		end
		local low = ground :: number
		local y = math.max(if Lake.stands(level) then (level :: number) + cfg.Boat.Over else -100, low)
		local was = one.y
		if was and was - y < 1 then
			y = math.max(y, was - 5 * dt) -- (the last hand's breadth of water goes all at once)
		end
		one.y = y
		-- (the last bit of water sets each down where it belongs)
		local free = math.clamp((y - low - 0.3) / 2, 0, 1)
		local a, b = now * 0.11 + i * 1.7, now * 0.083 + i * 2.3
		local at = Vector3.new(home.X + spec.Drift * free * math.sin(a), y + free * 0.05 * math.sin(now * 2.1 + i), home.Z + spec.Drift * free * math.cos(b))
		one.hull.CFrame = CFrame.new(at) * CFrame.Angles(0, i * 1.1 + 0.5 * free * math.sin(now * 0.07 + i), 0) * CFrame.Angles(math.rad(free * 3 * math.sin(now * 1.7 + i)), 0, math.rad(if free > 0 then free * 5 * math.sin(now * 1.27 + i) + (1 - free) * 14 else 14))
	end
end

--==========================================================================
-- What is heard of the lake itself
--==========================================================================
local function lakeLoop(name: string, spec: any): Sound
	local s = loops[name]
	if s then
		return s
	end
	local new = Instance.new("Sound")
	new.Name = "TLK_Lake" .. name
	new.SoundId = spec.Id
	new.PlaybackSpeed = spec.Speed
	new.Looped = true
	new.Volume = 0
	local group = SoundService:FindFirstChild("TLK_Place") or SoundService:FindFirstChild("TLK_Effects")
	if group and group:IsA("SoundGroup") then
		new.SoundGroup = group
	end
	new.Parent = SoundService
	loops[name] = new
	return new
end

local function ease(s: Sound, want: number, dt: number, quick: number)
	s.Volume += (want - s.Volume) * math.min(1, dt * quick)
	if want > 0.004 and not s.IsPlaying then
		s:Play()
	elseif want <= 0.004 and s.IsPlaying and s.Volume < 0.004 then
		s:Stop()
	end
end

local function stepSounds(now: number, dt: number, level: number?)
	local L = cfg.Lake
	local at = eyes()
	local stands = Lake.stands(level)
	-- how far from the lake the ears are
	local dx = math.max(L.X0 - at.X, at.X - L.X1, 0)
	local dz = math.max(L.Z0 - at.Z, at.Z - L.Z1, 0)
	local near = math.clamp(1 - math.sqrt(dx * dx + dz * dz) / 60, 0, 1)
	ease(lakeLoop("Lap", cfg.Sounds.Lap), if stands then cfg.Sounds.Lap.Volume * near else 0, dt, 1.4)
	-- it goes out through the sluice
	local from, seconds = Workspace:GetAttribute("LakeAt"), Workspace:GetAttribute("LakeFor")
	local going = typeof(from) == "number" and typeof(seconds) == "number" and seconds > 1 and now - from < seconds
	ease(lakeLoop("Drain", cfg.Sounds.Drain), if going then cfg.Sounds.Drain.Volume * 0.3 * near else 0, dt, 0.9)
end

--==========================================================================
-- Eyes under the water
--==========================================================================
local function stepUnder(dt: number)
	local at = eyes()
	local level = Lake.level()
	local under = level ~= nil and Lake.stands(level) and at.Y < level - 0.05 and cfg.wet(at.X, at.Z) and at.Y > -30
	-- (it closes over you at once; when you come up the light of the night is back before the last of the blur)
	UnderWater.set(if under then 1 else 0, dt)
	LightZoneController.over(if under then "Under" else nil)
end

--==========================================================================
-- What the server tells once
--==========================================================================
local function washAway(push: Vector3, seconds: number)
	local root = rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) or humanoid.Health <= 0 then
		return
	end
	local old = wash
	if old then
		old.force:Destroy()
		old.point:Destroy()
	end
	local point = Instance.new("Attachment")
	point.Name = "TLK_Wash"
	point.Parent = root
	local force = Instance.new("LinearVelocity")
	force.Name = "TLK_Wash"
	force.Attachment0 = point
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	force.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	force.MaxAxesForce = Vector3.new(1e6, 0, 1e6)
	force.VectorVelocity = flat(push)
	force.Parent = root
	root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, push.Y, root.AssemblyLinearVelocity.Z)
	wash = { force = force, point = point, till = os.clock() + seconds, began = os.clock(), v = flat(push) }
	ViewController.jolt(2.6, -2.2)
	Rumble.play("body", 1)
	-- the water over your eyes
	if edges and not ScreenEdges.still() then
		edges.all(0.75)
		task.delay(0.16, function()
			for i = 1, 14 do
				edges.all(0.75 * (1 - i / 14) ^ 1.6)
				task.wait(0.05)
			end
			edges.all(0)
		end)
	end
end

local function stepWash()
	local w = wash
	if w and (os.clock() >= w.till or not w.force.Parent) then
		w.force:Destroy()
		w.point:Destroy()
		wash = nil
	end
end

local HEARD: { [string]: (any) -> () } = {
	splash = function(told)
		if typeof(told.at) == "Vector3" and typeof(told.size) == "number" and (told.at - eyes()).Magnitude < 260 then
			-- (whoever it is about sees it before them, not round their eyes)
			local own = (told.at - eyes()).Magnitude < 7
			local camera = Workspace.CurrentCamera
			local ahead = if own and camera then flat(camera.CFrame.LookVector) else Vector3.zero
			LakeFx.splash(if ahead.Magnitude > 0.1 then told.at + ahead.Unit * 2.6 else told.at, told.size, own)
		end
	end,
	strike = function(told)
		local f: Float? = nil
		for model, one in floats do
			if model.Name == told.float then
				f = one
			end
		end
		if not f then
			return
		end
		f.pushed += Vector3.new((math.random() - 0.5) * 190, 0, (math.random() - 0.5) * 190)
		local level = Lake.level() or f.top
		LakeFx.splash(Vector3.new(f.home.X, level, f.home.Z), 2)
		local root = rootOf(player)
		if root then
			local far = flat(root.Position - f.home.Position).Magnitude
			if far < 6 then
				ViewController.jolt(3, 2.4 * (if math.random() < 0.5 then 1 else -1))
				Rumble.play("body", 1)
			elseif far < 40 then
				ViewController.jolt(0.5 * (1 - far / 40), 0)
			end
		end
	end,
	wave = function(told)
		if typeof(told.at) == "Vector3" and typeof(told.toward) == "Vector3" then
			LakeFx.wave(told.at, told.toward, 13)
			local far = (told.at - eyes()).Magnitude
			if far < 50 then
				ViewController.jolt(0.9 * (1 - far / 50), 0)
			end
		end
	end,
	wash = function(told)
		if typeof(told.push) == "Vector3" and typeof(told.seconds) == "number" then
			washAway(told.push, told.seconds)
		end
	end,
	run = function()
		task.delay(0.6, function()
			BigWord.show(cfg.Run, 2.2)
		end)
	end,
}

--==========================================================================
-- At every picture
--==========================================================================
local function step(dt: number)
	stepWash()
	if next(floats) == nil then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local level = Lake.level(now)
	local camera = eyes()
	local L = cfg.Lake
	-- (somebody in another area has nothing of this)
	if camera.X < L.X0 - 200 or camera.X > L.X1 + 200 or camera.Z < L.Z0 - 200 or camera.Z > L.Z1 + 200 or camera.Y < -30 then
		stepSounds(now, dt, nil)
		return
	end
	local roots: { Vector3 } = {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root then
			table.insert(roots, root.Position)
			if (root.Position - camera).Magnitude < 200 then
				stepBody(p, root, now, level)
			end
		end
	end
	if level then
		for model, f in floats do
			if not model.Parent then
				floats[model] = nil
			elseif flat(f.home.Position - camera).Magnitude < NEAR then
				moveFloat(f, dt, now, level, roots)
			end
		end
	end
	stepDead(now, dt, level)
	for i in cfg.Quays do
		stepWheel(i, now, dt)
		stepPlank(i, now)
	end
	stepBoat(now, dt, level)
	stepFleet(now, dt, level, camera)
	stepSounds(now, dt, level)
end

local function findPlace(model: Instance)
	-- (Yards/Floats/Float1 -> Yards/Things)
	local yards = model.Parent and model.Parent.Parent
	local things = yards and yards:FindFirstChild("Things")
	if things then
		place = things
	end
end

-- What is so just now, for a check (nothing in the game asks).
function YardsController.state(): any
	local n = 0
	for _ in floats do
		n += 1
	end
	return { floats = n, place = place, boat = boatAt, washed = wash ~= nil, byModel = floats }
end

function YardsController.Init() end

function YardsController.Start()
	cfg = Config.get("Yards")
	edges = ScreenEdges.layer("Lake", Color3.fromRGB(20, 32, 40), 0.5)
	local function add(model: Instance)
		task.spawn(function()
			learn(model)
			findPlace(model)
		end)
	end
	CollectionService:GetInstanceAddedSignal(FLOAT_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(FLOAT_TAG):Connect(function(model)
		floats[model :: Model] = nil
	end)
	for _, model in CollectionService:GetTagged(FLOAT_TAG) do
		add(model)
	end
	Players.PlayerRemoving:Connect(function(p)
		bodies[p] = nil
	end)
	Net.getEvent("LakeEvent").OnClientEvent:Connect(function(told: any)
		local f: ((any) -> ())? = if typeof(told) == "table" then HEARD[told.kind] else nil
		if f then
			f(told)
		end
	end)
	RunService.PreSimulation:Connect(step)
	-- (after the camera of this picture has been set)
	RunService:BindToRenderStep("TLK_UnderWater", Enum.RenderPriority.Camera.Value + 3, stepUnder)
end

return YardsController
