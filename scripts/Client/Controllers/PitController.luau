--!strict
--[[
	PitController (2026-12-31)
	Everything in the Great Pit that moves and is not the giant, on THIS player's screen (docs/systems/GreatPit.md); and the hands and
	feet of whoever pushes the cart.

	WHAT MOVES. The server says when each thing began (attributes on `Decorations.Area5.Pit`); where it is at this moment is worked out
	here at every picture (Shared/World/PitMoves): the cart of powder, its wheels, the winch and the bridge, the lever and the points,
	the ore bucket and the rock, the weight, the beam, the miners' cart. With it goes what is heard of them (the cart's wheels, the
	winch, the fuse), the dust where something comes down, and the blast.

	PUSHING. Walk against the back of the cart and you push it. This screen says so to the server (RequestPit, again and again while it
	is so), and steers the walker: as fast as the cart goes, along the road, behind it. Whoever stands before a rolling cart is
	shoved out of its way, to the wall.

	THE SLOPE. Nobody walks up the broken rock between two rounds of the road: in the pit, and only there, a body climbs no more than
	configs/Pit.Slope degrees.

	Place: client, both places (there is no pit in the lobby). Folder: Client/Controllers, booted by the Loader. Numbers: configs/Pit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local AudioController = require(script.Parent.AudioController)
local ViewController = require(script.Parent.ViewController)
local BigWord = require(Client.UI.BigWord)
local Rumble = require(Client.UI.Rumble)

local Held = require(ReplicatedStorage.Shared.Util.Held)
local Net = require(ReplicatedStorage.Shared.Net)
local PitFx = require(ReplicatedStorage.Shared.World.PitFx)
local PitMoves = require(ReplicatedStorage.Shared.World.PitMoves)
local PitSight = require(ReplicatedStorage.Shared.World.PitSight)

local PitController = {}

PitController.Name = "PitController"

local MOVES = "TLK_PitMoves"
local PUSH = "TLK_PitPush"
local ASKS = 0.12 -- seconds between two words that I push
local WHEEL = 0.95 -- how high the middle of a wheel is over its rail, and so how large it is
local FEET = 3 -- from the middle of a body to its soles
local TAU = math.pi * 2

local player = Players.LocalPlayer

type Mover = { body: BasePart, home: CFrame, last: CFrame?, at: (now: number, f: PitMoves.Facts) -> CFrame? }
type Wheel = { part: BasePart, seat: CFrame, cart: BasePart }

local place: Instance? = nil
local movers: { Mover } = {}
local wheels: { [string]: { Wheel } } = {}
local loops: { [string]: Sound } = {}
local done: { [string]: number } = {} -- what has been seen of the moments (each by the time it was for)
local fuse: { sparks: PitFx.Sparks, at: Attachment, light: PointLight, from: Vector3, to: Vector3 }? = nil

local askedAt = -math.huge
local pushing = false
local slopeWas: number? = nil
local slopeOf: Humanoid? = nil

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

--==========================================================================
-- Taking the place on
--==========================================================================
local function thing(where: Instance, path: string): Model?
	local at: Instance? = where
	for _, name in path:split(".") do
		at = at and at:FindFirstChild(name)
	end
	return if at and at:IsA("Model") then at else nil
end

local function frameOf(m: Instance, name: string): CFrame?
	local v = m:GetAttribute(name)
	return if typeof(v) == "CFrame" then v else nil
end

local function loop(name: string, at: BasePart, spec: any)
	local s = Instance.new("Sound")
	s.Name = "TLK_" .. name
	s.SoundId = spec.Id
	s.PlaybackSpeed = spec.Speed
	s.Looped = true
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 9
	s.RollOffMaxDistance = spec.Reach
	local group = SoundService:FindFirstChild("TLK_Effects")
	if group and group:IsA("SoundGroup") then
		s.SoundGroup = group
	end
	s.Parent = at
	loops[name] = s
end

local function voice(name: string, volume: number, pace: number)
	local s = loops[name]
	if not s then
		return
	end
	if volume < 0.01 then
		if s.IsPlaying then
			s:Stop()
		end
		return
	end
	s.Volume = volume
	s.PlaybackSpeed = pace
	if not s.IsPlaying then
		s:Play()
	end
end

local function letGo()
	for _, s in loops do
		s:Destroy()
	end
	table.clear(loops)
	table.clear(movers)
	table.clear(wheels)
	table.clear(done)
	local f = fuse
	fuse = nil
	if f then
		f.sparks.gone()
		f.at:Destroy()
	end
	place = nil
end

local function takeOn(where: Instance): boolean
	local n = PitSight.numbers()
	local P = n.P
	local cart = thing(where, "Stations.Cart")
	local wagon = thing(where, "Ride.Wagon")
	-- (the pieces come one after the other: nothing is begun before both carts are here)
	if not (cart and cart.PrimaryPart and wagon and wagon.PrimaryPart) then
		return false
	end
	place = where
	local function add(path: string, make: (m: Model, home: CFrame) -> ((now: number, f: PitMoves.Facts) -> CFrame?)?)
		local m = thing(where, path)
		local body = m and m.PrimaryPart
		if not (m and body) then
			return
		end
		local home = frameOf(m, "Home") or body.CFrame
		local at = make(m, home)
		if at then
			table.insert(movers, { body = body, home = home, last = nil, at = at })
		end
	end

	local lift = PitSight.lift()
	add("Stations.Cart", function()
		return function(now, f)
			return if f.blast then nil else PitMoves.cartFrame(n.road, (PitMoves.cart(P, f, now)), lift)
		end
	end)
	add("Stations.Winch.Drum", function(_, home)
		return function(now, f)
			return home * CFrame.Angles(PitMoves.winch(P, f, now) * 4 * TAU, 0, 0)
		end
	end)
	add("Stations.Bridge", function(m)
		local lies, hinge = frameOf(m, "Lies"), frameOf(m, "Hinge")
		return if lies and hinge
			then function(now, f)
				return PitMoves.bridge(P, hinge, lies, f, now)
			end
			else nil
	end)
	add("Stations.Lever", function(m)
		local hinge = frameOf(m, "Hinge")
		return if hinge
			then function(now, f)
				return PitMoves.lever(P, hinge, f, now)
			end
			else nil
	end)
	for i = 1, 2 do
		add("Stations.Tongue" .. i, function(m)
			local main, side = frameOf(m, "Main"), frameOf(m, "Side")
			return if main and side
				then function(now, f)
					return PitMoves.tongue(P, main, side, f, now)
				end
				else nil
		end)
	end
	local swings = PitMoves.passes(P, n.road, n.ride, P.Rock.At)
	add("Stations.Bucket", function(m)
		local pivot = frameOf(m, "Pivot")
		return if pivot
			then function(now, f)
				return PitMoves.bucket(P, pivot, f, now, if f.ride then f.ride + swings else nil)
			end
			else nil
	end)
	add("Stations.Boulder", function(_, home)
		return function(now, f)
			return (PitMoves.boulder(P, home, f, now))
		end
	end)
	add("Ride.Weight", function(m)
		local up, falls = frameOf(m, "Up"), m:GetAttribute("Falls")
		return if up
			then function(now, f)
				return PitMoves.weight(up, if type(falls) == "number" then falls else 3.6, f, now)
			end
			else nil
	end)
	local comes = 0
	for _, beat in P.Ride.Beats do
		if beat.kind == "beam" then
			comes = PitMoves.passes(P, n.road, n.ride, beat.deg)
		end
	end
	add("Ride.FallenBeam", function(m)
		local lies, down = frameOf(m, "Lies"), frameOf(m, "Down")
		return if lies and down
			then function(now, f)
				return PitMoves.beam(lies, down, now, if f.ride then f.ride + comes else nil, 0.9)
			end
			else nil
	end)
	add("Ride.Wagon", function(m)
		local up = m:GetAttribute("Lift")
		local high = if type(up) == "number" then up else 2.5
		return function(now, f)
			return (PitMoves.wagon(P, n.ride, f.ride, now)) * CFrame.new(0, high, 0)
		end
	end)

	-- the wheels turn: each is taken off what it is fixed to, on this screen only
	local function wheelsOf(name: string, m: Model)
		local body = m.PrimaryPart :: BasePart
		local list: { Wheel } = {}
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and d.Name:sub(1, 8) == "RamWheel" then
				table.insert(list, { part = d, seat = body.CFrame:ToObjectSpace(d.CFrame), cart = body })
				for _, w in d:GetChildren() do
					if w:IsA("WeldConstraint") then
						w.Enabled = false
					end
				end
				d.Anchored = true
			end
		end
		wheels[name] = list
	end
	wheelsOf("Cart", cart)
	wheelsOf("Wagon", wagon)

	loop("Roll", cart.PrimaryPart :: BasePart, P.Sounds.Roll)
	loop("Rattle", wagon.PrimaryPart :: BasePart, P.Sounds.Roll)
	loop("Fuse", cart.PrimaryPart :: BasePart, P.Sounds.Fuse)
	local drum = thing(where, "Stations.Winch.Drum")
	if drum and drum.PrimaryPart then
		loop("Turn", drum.PrimaryPart, P.Sounds.Turn)
	end
	return true
end

--==========================================================================
-- At every picture, before the camera
--==========================================================================
local function turnWheels(name: string, gone: number)
	local list = wheels[name]
	if not list then
		return
	end
	local a = -gone / WHEEL
	for _, w in list do
		local at = w.cart.CFrame * w.seat
		-- (about the axle, whichever way the wheel itself was made)
		local axle = CFrame.new(at.Position) * w.cart.CFrame.Rotation
		w.part.CFrame = axle * CFrame.Angles(a, 0, 0) * axle:ToObjectSpace(at)
	end
end

-- How strongly something at `at` is felt here: 1 beside it, 0 from `far` on.
local function near(at: Vector3, far: number): number
	local camera = Workspace.CurrentCamera
	return if camera then math.clamp(1 - (camera.CFrame.Position - at).Magnitude / far, 0, 1) else 0
end

local function shake(at: Vector3, far: number, hard: number)
	local k = near(at, far)
	if k > 0.02 then
		ViewController.jolt(-hard * k, hard * k * (if math.random() < 0.5 then 0.6 else -0.6))
		if k > 0.35 then
			Rumble.play("stone", k)
		end
	end
end

-- Once, at the moment `t` (server time). One that was long ago when this screen first heard of it is not shown.
local function moment(name: string, t: number?, now: number, fn: () -> ())
	if t and now >= t and done[name] ~= t then
		done[name] = t
		if now - t < 1.2 then
			fn()
		end
	end
end

local function spark(now: number, f: PitMoves.Facts, cart: BasePart, P: any)
	local lit = f.lit
	if not lit or f.blast or now - lit > P.Fuse.Seconds + 0.5 then
		local old = fuse
		fuse = nil
		if old then
			old.sparks.gone()
			old.at:Destroy()
		end
		voice("Fuse", 0, 1)
		return
	end
	local it = fuse
	if not it then
		-- from its loose end over the front up to the first barrel (tools/BuildPit)
		local low = cart.Position.Y - PitSight.lift()
		local floor = low - cart.Position.Y
		local from, to = Vector3.new(0.9, floor + 3.6, -4.9), Vector3.new(0.2, floor + 5.4, -4.35)
		local at = Instance.new("Attachment")
		at.Name = "TLK_Fuse"
		at.Position = from
		at.Parent = cart
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 110)
		light.Range = 13
		light.Parent = at
		it = { sparks = PitFx.sparks(cart, from), at = at, light = light, from = from, to = to }
		fuse = it
	end
	local s = it :: { sparks: PitFx.Sparks, at: Attachment, light: PointLight, from: Vector3, to: Vector3 }
	local share = math.clamp((now - lit) / P.Fuse.Seconds, 0, 1)
	local p = s.from:Lerp(s.to, share)
	s.at.Position = p
	s.sparks.put(p)
	s.sparks.rate(70 + 60 * share)
	s.light.Brightness = 3 + 2.4 * math.noise(now * 17, 2)
	voice("Fuse", P.Sounds.Fuse.Volume * (0.75 + 0.5 * share), P.Sounds.Fuse.Speed * (1 + 0.12 * share))
end

local function step()
	local where = PitSight.place()
	if where ~= place then
		letGo()
	end
	if not where then
		return
	end
	if not place and not takeOn(where) then
		return
	end
	local f = PitSight.facts()
	if not f then
		return
	end
	local n = PitSight.numbers()
	local P = n.P
	local now = PitSight.now()
	for _, m in movers do
		local at = m.at(now, f)
		local last = m.last
		if at and not (last and at:FuzzyEq(last, 1e-4)) then
			m.last = at
			m.body.CFrame = at
		end
	end
	local gone, speed = PitMoves.cart(P, f, now)
	if not f.blast then
		turnWheels("Cart", gone)
	end
	local line, pace, far = PitMoves.wagon(P, n.ride, f.ride, now)
	turnWheels("Wagon", far)

	-- what is heard of them
	local S = P.Sounds
	voice("Roll", if f.blast then 0 else S.Roll.Volume * math.clamp(speed / 10, 0, 1.2), S.Roll.Speed * (0.8 + 0.25 * math.clamp(speed / 11, 0, 1.2)))
	voice("Rattle", S.Roll.Volume * 1.6 * math.clamp(pace / 26, 0, 1.2), S.Roll.Speed * (0.9 + 0.8 * math.clamp(pace / 32, 0, 1.2)))
	voice("Turn", if f.winchRate > 0 and not f.bridge then S.Turn.Volume else 0, S.Turn.Speed)

	-- where something comes down
	local bridge = f.bridge and f.bridge + P.Bridge.Falls
	moment("bridge", bridge, now, function()
		for _, d in { P.Bridge.From, P.Bridge.To } do
			PitFx.dust(n.road:at(n.road:sAt(d)).Position, 6)
		end
		shake(n.road:at(n.road:sAt(P.Bridge.To)).Position, 95, 6)
	end)
	moment("struck", f.rope and f.rope + P.Rock.Swings, now, function()
		local at = n.road:at(n.road:sAt(P.Rock.At)).Position + Vector3.new(0, 4, 0)
		PitFx.chips(at + Vector3.new(0, 1, 0), 16, 1.1, 20)
		PitFx.dust(at, 3)
		shake(at, 70, 4)
	end)
	moment("fallen", f.rope and f.rope + P.Rock.Falls, now, function()
		local rock = thing(where, "Stations.Boulder")
		local at = if rock and rock.PrimaryPart then rock.PrimaryPart.Position else n.road:at(n.road:sAt(P.Rock.At)).Position
		PitFx.dust(Vector3.new(at.X, P.Floor + 0.5, at.Z), 9)
		PitFx.chips(at, 12, 1.4, 16)
		shake(at, 110, 7)
	end)
	moment("lit", f.lit, now, function()
		if near(n.road:at(gone).Position, 60) > 0 then
			BigWord.show(P.Words.Away, 1.7)
		end
	end)
	moment("weight", f.ride and f.ride + 0.42, now, function()
		PitFx.dust(line.Position, 3)
		shake(line.Position, 40, 5)
	end)
	moment("beam", f.ride and f.ride + PitMoves.passes(P, n.road, n.ride, P.Ride.Beats[4].deg) - 0.9, now, function()
		local at = n.road:at(n.road:sAt(P.Ride.Beats[4].deg)).Position + Vector3.new(0, 5, 0)
		PitFx.dust(at, 4)
		AudioController.cue(S.Timber, at)
	end)

	local cart = thing(where, "Stations.Cart")
	if cart and cart.PrimaryPart then
		spark(now, f, cart.PrimaryPart, P)
	end
end

--==========================================================================
-- Whoever pushes
--==========================================================================
local function me(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end

local function tell(on: boolean)
	local now = os.clock()
	if on then
		if now - askedAt > ASKS then
			askedAt = now
			Net.getEvent("RequestPit"):FireServer({ kind = "push", on = true })
		end
		pushing = true
	elseif pushing then
		pushing = false
		askedAt = -math.huge
		Net.getEvent("RequestPit"):FireServer({ kind = "push", on = false })
	end
end

local function push()
	local character, root, humanoid = me()
	local f = if place then PitSight.facts() else nil
	if not (character and root and humanoid and f) or f.blast or root.Anchored or Held.is(character) then
		tell(false)
		return
	end
	local n = PitSight.numbers()
	local C = n.P.Cart
	local s, speed = PitSight.cart(PitSight.now())
	local line = n.road:at(s)
	if (root.Position - line.Position).Magnitude > C.Size.Z / 2 + C.Reach + 6 then
		tell(false)
		return
	end
	local on, side, up = n.road:near(root.Position)
	local gap = s - C.Size.Z / 2 - on -- so far behind its back
	local way = flat(humanoid.MoveDirection)
	local ahead = flat(n.road:at(on).LookVector).Unit
	if way.Magnitude < 0.1 or way.Unit:Dot(ahead) < 0.55 or gap > C.Reach or gap < -1 or math.abs(side) > C.Beside or math.abs(up - FEET) > 3.2 then
		tell(false)
		return
	end
	tell(true)
	-- behind it, as fast as it goes; a little faster until the hands are on it. And to its middle: whoever walks at its edge is
	-- drawn in, so that nobody loses it in a bend
	local close = math.clamp((gap - 0.9) * 5, -3, 7)
	local go = ahead * math.max(speed + close, 1.5)
	local want = math.clamp(side, -1.7, 1.7)
	local across = Vector3.new(-ahead.Z, 0, ahead.X) -- (to the right of the road: the side of the pit)
	go += across * math.clamp((want - side) * 4, -5, 5)
	local share = go.Magnitude / math.max(1, humanoid.WalkSpeed)
	humanoid:Move(if share > 1 then go.Unit else go / math.max(1, humanoid.WalkSpeed), false)
end

-- Before the physics: whoever stands before the rolling cart is shoved before it and to the wall; and how steep a body climbs.
local function before(dt: number)
	local character, root, humanoid = me()
	local inside = place ~= nil and root ~= nil and PitSight.has(root.Position)
	local of = slopeOf
	if of and (not inside or of ~= humanoid) then
		if of.Parent and slopeWas then
			of.MaxSlopeAngle = slopeWas
		end
		slopeOf, slopeWas = nil, nil
	end
	if not (inside and character and root and humanoid) then
		return
	end
	if slopeOf ~= humanoid then
		slopeOf, slopeWas = humanoid, humanoid.MaxSlopeAngle
		humanoid.MaxSlopeAngle = PitSight.numbers().P.Slope
	end
	local f = PitSight.facts()
	if not f or f.blast or root.Anchored then
		return
	end
	local n = PitSight.numbers()
	local size = n.P.Cart.Size
	local s, speed = PitSight.cart(PitSight.now())
	if speed < 0.5 then
		return
	end
	local c = PitMoves.cartFrame(n.road, s, PitSight.lift())
	local p = c:PointToObjectSpace(root.Position)
	local front = -size.Z / 2 - 1.1
	if math.abs(p.X) < size.X / 2 + 0.8 and p.Z < 1 and p.Z > front and math.abs(p.Y) < size.Y / 2 + 2 then
		local out = if p.X > 1.7 then 1 else -1
		local to = c * Vector3.new(p.X + out * 15 * dt, p.Y, math.min(p.Z, front + 0.15))
		root.CFrame = root.CFrame.Rotation + Vector3.new(to.X, root.Position.Y, to.Z)
		local v = c.LookVector * speed
		root.AssemblyLinearVelocity = Vector3.new(v.X, root.AssemblyLinearVelocity.Y, v.Z)
	end
end

--==========================================================================
-- The powder
--==========================================================================
local function blast(at: Vector3)
	PitFx.burst(at)
	local P = PitSight.numbers().P
	local k = near(at, 210)
	if k > 0 then
		ViewController.jolt(-15 * k, 9 * k)
		Rumble.play("hurt", 0.4 + 0.6 * k)
	end
	local character, root, humanoid = me()
	if character and root and humanoid and not root.Anchored and (root.Position - at).Magnitude < P.Fuse.Throws then
		-- thrown down: nobody is hurt by it, but nobody forgets it
		local away = flat(root.Position - at)
		local dir = if away.Magnitude > 0.3 then away.Unit else root.CFrame.LookVector * -1
		humanoid:ChangeState(Enum.HumanoidStateType.FallingDown)
		root.AssemblyLinearVelocity = dir * 44 + Vector3.new(0, 24, 0)
	end
	-- stones go on coming down for a while
	task.spawn(function()
		for _ = 1, 9 do
			task.wait(0.15 + 0.5 * math.random())
			local p = at + Vector3.new((math.random() - 0.5) * 16, 6 + 6 * math.random(), (math.random() - 0.5) * 8)
			PitFx.chips(p, 3, 0.7, 5)
			PitFx.dust(p, 0.8)
		end
	end)
end

-- What is so just now, for a check (nothing in the game asks).
function PitController.state(): any
	local n = 0
	for _, list in wheels do
		n += #list
	end
	return { place = place, movers = #movers, wheels = n, pushing = pushing, slope = slopeWas, fuse = fuse ~= nil }
end

function PitController.Init() end

function PitController.Start()
	RunService:BindToRenderStep(PUSH, Enum.RenderPriority.Character.Value + 7, push)
	RunService:BindToRenderStep(MOVES, Enum.RenderPriority.Camera.Value - 3, step)
	RunService.PreSimulation:Connect(before)
	Net.getEvent("PitEvent").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" and payload.kind == "blast" and typeof(payload.at) == "Vector3" then
			blast(payload.at)
		end
	end)
end

return PitController
