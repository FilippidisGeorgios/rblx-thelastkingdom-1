--!strict
--[[
	AreaService
	The thing that turns nine decorated rooms into a run: it knows which chamber
	each player is standing in, it SHUTS the way forward until that chamber's
	work is done, and it tells the client enough to draw the corner of the
	screen.

	--------------------------------------------------------------------------
	WHY A GATE AND NOT A TELEPORT

	The alternative — sensing "objective complete" and warping the party on — is
	less code and much worse. A castle you are moved through is a corridor; a
	castle whose doors you open is a place. The gate also does the teaching for
	free: a player who walks into a shut portcullis, turns round, and finds the
	room still full of the dead has understood the rule without being told it.

	So every chamber gets a real portcullis in its existing arch, it starts
	down, and it grinds UP when the chamber is cleared. Nothing else moves.

	--------------------------------------------------------------------------
	WHAT COUNTS AS "CLEARED" IS NOT DECIDED HERE

	This service owns the gate and the HUD; it does not own the puzzle. Area 1's
	barricade, area 3's recipe and area 5's forge all finish by calling
	`AreaService.clear(index)`. Keeping the condition out of here is what lets
	nine different mechanics share one gate.

	--------------------------------------------------------------------------
	TESTING IT BEFORE THE MECHANICS EXIST

	Nothing calls `clear()` yet. To walk the castle in the meantime, Play, set
	the command bar to **Server**, and run:

		require(game.ServerScriptService.Server.World.AreaService).clear(1)

	or flip DEV_OPEN_ALL below to start a session with every gate up.

	Place: Forgotten Lands ONLY (Server/World). Phase: Areas.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Server = script.Parent.Parent
local GameService = require(Server.Services.GameService)
local Net = require(ReplicatedStorage.Shared.Net)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Config = require(ReplicatedStorage.Shared.Config)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local AreaService = {}

AreaService.Name = "AreaService"

local log = Logger.new("AreaService")

-- Start a session with every gate already up. For walking the map while the
-- per-area mechanics are still being written; never true in a real build.
local DEV_OPEN_ALL = false

--==========================================================================
-- THE CASTLE'S NUMBERS
--
-- Read from configs/Castle.luau, which tools/BuildBattleground reads too. The
-- castle is built by a tool and gated by a service; until 2026-10-19 each kept
-- its own copy of these and the only thing tying them together was that the
-- copies agreed. Now there is one copy, so a resize cannot leave the gates
-- standing where the walls used to be.
--
-- From the tool:
--     gapX  = HALF_W - GAP_W / 2 - 12        (odd chambers east, even west)
--     zFar  = Z_START - index * CHAMBER_D
--     voussoirs sweep a half-circle of radius GAP_W/2 from y = SPRING_Y
--     Span (the mass over the arch) sits at y = 55, 14 tall  ->  48 .. 62
--     terrain is filled to y = 0
--==========================================================================
local Castle = Config.get("Castle")
local HALF_W: number = Castle.HalfWidth
local Z_START: number = Castle.ZStart
local CHAMBERS: number = Castle.Chambers
local CHAMBER_D: number = Castle.ChamberDepth
local GAP_W: number = Castle.GapWidth -- the opening in each cross-wall
local GAP_INSET: number = Castle.GapInset -- how far the opening sits in from the curtain
local WALL_T: number = Castle.WallThickness

local FLOOR_Y = 0
local SPRING_Y = 26 -- where the arch starts curving
local SPAN_BOTTOM = 48 -- underside of the masonry over the arch

--==========================================================================
-- THE PORTCULLIS
--==========================================================================
local GRILLE_H = 30 -- floor to four studs into the arch
local TRAVEL = 26 -- lifted, its feet rest level with the springing
local LIFT_SECONDS = 3.2

local BARS = 11
local BAR_T = 1.6
local BAR_SPAN = GAP_W - 5 -- so the outer bars clear the jambs

local SPIKE_H = 2.4

--[[
	Where the chains hang from, and how far apart.

	Both numbers are dictated by the arch, not by taste. The voussoirs sweep a
	half-circle of radius 23 from y = SPRING_Y, so the void the chains fall
	through narrows fast: at x = 14 the stone is already down at y ~= 44, and a
	chain out there would run straight through the arch ring. At x = 8 the void
	reaches y ~= 47.6, which is where the masonry over the arch begins — so the
	chains disappear INTO stone rather than through it.
]]
local CHAIN_X = 8
local CHAIN_TOP = SPAN_BOTTOM + 4

-- The runners stop below the springing course. Above that the doorway is no
-- longer a rectangle, and a channel carried any higher clips the first
-- voussoir on each side.
local RUNNER_H = SPRING_Y - 3

-- How often a player's chamber is recomputed. Twenty times a second would be
-- free and pointless: a player crosses a 200-stud room in seconds, and the HUD
-- only changes when they pass a wall.
local POLL_SECONDS = 0.35

--==========================================================================
local PALETTE = {
	iron = Color3.fromRGB(56, 48, 44),
	ironDark = Color3.fromRGB(38, 33, 31),
	rust = Color3.fromRGB(92, 54, 34),
}

--[[
	The nine, in the order the player meets them. Labels are ENGLISH because
	they are shown in game; the Greek names live in the tools and the docs.
]]
local AREAS = {
	{ label = "PEST HOUSE", subtitle = "Keep your fire alive." }, -- the Outer Ward (docs/systems/PestHouse.md)
	{ label = "THE DROWNED YARDS", subtitle = "It feels the water." }, -- the stables and the kitchens, under one lake (docs/systems/DrownedYards.md)
	{ label = "THE DROWNED YARDS", subtitle = "It feels the water." }, -- (one place with the second: configs/Castle.Joined)
	{ label = "CATACOMBS", subtitle = "Do not run. Do not speak." },
	{ label = "THE GREAT PIT", subtitle = "Stay out of his light." }, -- it took the smithy's place (docs/systems/GreatPit.md)
	{ label = "THE KING'S WOOD", subtitle = "Do not turn your back." }, -- it took the Great Hall's place (docs/systems/Forest.md)
	{ label = "THE ROWS", subtitle = "The only cheerful place in the castle." },
	{ label = "INNER WARD", subtitle = "The line broke here." },
	{ label = "KEEP STEPS", subtitle = "Whatever it was, it went in there." },
}

--==========================================================================
--[[
	`offset` is how far the grille sits above where it was built: 0 is fully
	down, TRAVEL is fully withdrawn.

	An offset rather than an absolute Y, because the grille is a Model of many
	parts at many heights whose pivot is one bar and not the doorway. "Move to
	y = 45" has no single right answer; "sit 12 above your home" always does.
	`home` is captured once at build time so repeated moves can never drift.
]]
type Gate = {
	index: number,
	model: Model,
	grille: Model,
	home: CFrame,
	chains: { BasePart },
	offset: number,
	open: boolean,
	token: number,
}

local gates: { [number]: Gate } = {}
local cleared: { [number]: boolean } = {}
local lastArea: { [number]: number } = {} -- keyed by UserId

--[[
	THE INVISIBLE BARRIER.

	Every area's content starts when a player first walks into it — the waves,
	the mechanic, the lot. There is no trigger part: the position poll below
	already knows the moment somebody crosses a wall, and reading a position
	catches a player who spawns past the line, is put down by a checkpoint, or
	clips the corner at speed. A Touched volume misses all three.

	Fires ONCE per area per run. "Walking back in restarts the wave" is not a
	mechanic, it is an exploit.
]]
local entered: { [number]: boolean } = {}
local clearedHandlers: { (number) -> () } = {}
local enterHandlers: { [number]: { (Player) -> () } } = {}

local areaEvent: RemoteEvent? = nil

--==========================================================================
-- Geometry
--==========================================================================

-- The z range of chamber `index`, near edge first (the player walks -z).
local function chamberBounds(index: number): (number, number)
	local zNear = Z_START - (index - 1) * CHAMBER_D
	return zNear, zNear - CHAMBER_D
end

-- Where chamber `index` lets you through to the next one. Odd chambers open on
-- the east, even on the west — the serpentine.
local function passageCentre(index: number): Vector3
	local _, zFar = chamberBounds(index)
	local gapX = HALF_W - GAP_W / 2 - GAP_INSET
	local x = if index % 2 == 1 then gapX else -gapX
	return Vector3.new(x, FLOOR_Y, zFar)
end

--[[
	Which chamber is this position in? Returns nil outside the castle — the
	approach, the moat, the spawn pad — so the HUD can hide rather than claim
	the player is in chamber 1 while they are still on the road.
]]
local function areaAt(position: Vector3): number?
	if position.Z > Z_START or position.Z < Z_START - CHAMBERS * CHAMBER_D then
		return nil
	end
	if math.abs(position.X) > HALF_W then
		-- the King's Wood goes out through the broken west wall: beyond it, it is still area 6
		local forest = Config.get("Forest")
		if forest.contains(position) then
			return forest.Area
		end
		return nil
	end
	local index = math.floor((Z_START - position.Z) / CHAMBER_D) + 1
	if index < 1 or index > CHAMBERS then
		return nil
	end
	return Castle.Joined[index] or index
end

--==========================================================================
-- Building one gate
--==========================================================================
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

--[[
	The tool already leaves a row of thin static bars in the arch head — the
	rusted remains of the portcullis that used to hang there. Now that a real
	one hangs there instead, the remains are two grilles in one doorway. They go.
]]
local function clearRemnantBars(chamber: Instance?)
	local structure = chamber and chamber:FindFirstChild("Structure")
	local passage = structure and structure:FindFirstChild("Passage")
	if not passage then
		return
	end
	for _, child in passage:GetChildren() do
		if child.Name == "Bar" then
			child:Destroy()
		end
	end
end

--[[
	Builds one portcullis into the arch of chamber `index`.

	A grille rather than a slab, for two reasons that are both gameplay: the
	player can SEE the next chamber through it, so the gate reads as a door and
	not as the end of the map — and the dead on the far side are visible while
	still being unreachable, which is most of the dread this castle has to
	offer.

	The bars are 2.5 studs apart, which looks right and does NOT stop a
	character: Roblox collision would happily walk a player through a gap that
	size. So a single invisible slab rides inside the grille and does the actual
	stopping. The visible thing and the solid thing are separate on purpose —
	the day the art changes, the rule does not.
]]
local function buildGate(index: number, parent: Instance): Gate?
	local centre = passageCentre(index)

	local model = Instance.new("Model")
	model.Name = ("Gate%d"):format(index)

	--------------------------------------------------------------------------
	-- The runners it slides in, and the slot its feet drop into. Two iron-shod
	-- channels against the jambs and a sill across the threshold: they are what
	-- makes a grille hanging in a hole read as a mechanism instead of a prop.
	--------------------------------------------------------------------------
	for side = -1, 1, 2 do
		part(
			model,
			"Runner",
			Vector3.new(1.8, RUNNER_H, WALL_T - 3),
			CFrame.new(centre + Vector3.new(side * (GAP_W / 2 - 0.9), RUNNER_H / 2, 0)),
			PALETTE.ironDark,
			Enum.Material.Metal
		)
	end

	part(
		model,
		"Threshold",
		Vector3.new(GAP_W - 2, 0.5, 3.2),
		CFrame.new(centre + Vector3.new(0, 0.15, 0)),
		PALETTE.ironDark,
		Enum.Material.Metal
	)

	--------------------------------------------------------------------------
	-- The grille, in its own Model so the whole thing moves as one.
	--------------------------------------------------------------------------
	local grille = Instance.new("Model")
	grille.Name = "Grille"

	local first: BasePart? = nil
	local barBody = GRILLE_H - SPIKE_H

	-- The modelled one (oak bars, iron straps and shoes; tools/blender/make_ruin.py, put in the place by tools/MendStone.luau).
	-- Built of plain parts only where the kit is missing.
	local assets = ServerStorage:FindFirstChild("Assets")
	local kit = assets and assets:FindFirstChild("RuinKit")
	local wood, iron = kit and kit:FindFirstChild("Grille_Wood"), kit and kit:FindFirstChild("Grille_Iron")
	local modelled = wood ~= nil and iron ~= nil
	if wood and iron then
		for _, source in { wood :: BasePart, iron :: BasePart } do
			local piece = source:Clone()
			local own = source:GetAttribute("Own")
			piece:SetAttribute("Own", nil)
			piece.CFrame = CFrame.new(centre) * (if typeof(own) == "CFrame" then own else CFrame.new(0, GRILLE_H / 2, 0))
			piece.Anchored = true
			piece.CanCollide = false
			piece.Parent = grille
			first = first or piece
		end
	end

	for i = 0, if modelled then -1 else BARS - 1 do
		local x = -BAR_SPAN / 2 + BAR_SPAN * (i / (BARS - 1))

		local bar = part(
			grille,
			"Bar",
			Vector3.new(BAR_T, barBody, BAR_T),
			CFrame.new(centre + Vector3.new(x, SPIKE_H + barBody / 2, 0)),
			PALETTE.iron,
			Enum.Material.CorrodedMetal
		)
		bar.CanCollide = false -- the Barrier below does the stopping
		if not first then
			first = bar
		end

		--[[
			The foot. Two diamond-plan blocks, wide then narrow, which taper to
			something that reads as a point from any angle a player will ever
			see it from. A wedge would be a truer spike and a worse bet: its
			slope faces one way, and half of these would end up pointing at the
			wall.
		]]
		local a = part(
			grille,
			"Spike",
			Vector3.new(BAR_T * 1.1, SPIKE_H * 0.55, BAR_T * 1.1),
			CFrame.new(centre + Vector3.new(x, SPIKE_H * 0.72, 0)) * CFrame.Angles(0, math.rad(45), 0),
			PALETTE.iron,
			Enum.Material.CorrodedMetal
		)
		a.CanCollide = false
		local b = part(
			grille,
			"SpikeTip",
			Vector3.new(BAR_T * 0.55, SPIKE_H * 0.6, BAR_T * 0.55),
			CFrame.new(centre + Vector3.new(x, SPIKE_H * 0.3, 0)) * CFrame.Angles(0, math.rad(45), 0),
			PALETTE.ironDark,
			Enum.Material.CorrodedMetal
		)
		b.CanCollide = false
	end

	-- Horizontal ties. Rust-coloured, because on a real portcullis these are
	-- the straps that hold it together and they are the first thing to go.
	for _, frac in if modelled then {} else { 0.2, 0.54, 0.87 } do
		local tie = part(
			grille,
			"Tie",
			Vector3.new(BAR_SPAN + BAR_T, 1.3, BAR_T * 0.9),
			CFrame.new(centre + Vector3.new(0, GRILLE_H * frac, 0)),
			PALETTE.rust,
			Enum.Material.CorrodedMetal
		)
		tie.CanCollide = false
	end

	-- The thing that actually stops you.
	local barrier = part(
		grille,
		"Barrier",
		Vector3.new(GAP_W - 2, GRILLE_H, 2.4),
		CFrame.new(centre + Vector3.new(0, GRILLE_H / 2, 0)),
		PALETTE.iron,
		Enum.Material.Metal
	)
	barrier.Transparency = 1
	barrier.CanCollide = true
	barrier.CastShadow = false

	if not first then
		model:Destroy()
		return nil
	end

	grille.PrimaryPart = first
	grille.Parent = model

	--------------------------------------------------------------------------
	-- The chains. Anchored high inside the masonry and shortening as the gate
	-- comes up, so the lift has something to be caused BY. A gate that rises
	-- with nothing attached to it is a floating prop.
	--------------------------------------------------------------------------
	local chains: { BasePart } = {}
	for side = -1, 1, 2 do
		local chain = part(
			model,
			"Chain",
			Vector3.new(0.9, CHAIN_TOP - GRILLE_H, 0.9),
			CFrame.new(centre + Vector3.new(side * CHAIN_X, (CHAIN_TOP + GRILLE_H) / 2, 0)),
			PALETTE.ironDark,
			Enum.Material.CorrodedMetal
		)
		chain.CanCollide = false
		table.insert(chains, chain)
	end

	model.Parent = parent

	return {
		index = index,
		model = model,
		grille = grille,
		home = grille:GetPivot(),
		chains = chains,
		offset = 0,
		open = false,
		token = 0,
	}
end

--==========================================================================
-- Moving it
--==========================================================================

-- Puts the grille and its chains at `value` studs above home. Absolute, never
-- incremental: an interrupted lift resumes from wherever it actually is
-- instead of accumulating a per-frame rounding error into a crooked gate.
local function applyOffset(gate: Gate, value: number)
	gate.offset = value
	gate.grille:PivotTo(gate.home + Vector3.new(0, value, 0))

	local top = GRILLE_H + value
	local length = math.max(CHAIN_TOP - top, 0.2)
	for _, chain in gate.chains do
		local at = chain.Position
		chain.Size = Vector3.new(chain.Size.X, length, chain.Size.Z)
		chain.Position = Vector3.new(at.X, CHAIN_TOP - length / 2, at.Z)
	end
end

--[[
	Raises or drops the grille.

	Slow, and not linear. A portcullis is a ton of iron on a hand winch: it
	starts hard, finds its rhythm, and is eased down at the end rather than
	arriving. The judder is the winch biting — it decays to nothing so the gate
	still lands exactly where the maths says, and it is the whole difference
	between a machine and a part being moved right-to-left.
]]
local function animate(gate: Gate, opening: boolean)
	local from = gate.offset
	local target = if opening then TRAVEL else 0
	local distance = math.abs(target - from)

	gate.token += 1
	local token = gate.token

	if distance < 0.01 then
		gate.open = opening
		applyOffset(gate, target)
		return
	end

	task.spawn(function()
		local duration = LIFT_SECONDS * (distance / TRAVEL)
		local elapsed = 0

		while elapsed < duration do
			local dt = RunService.Heartbeat:Wait()
			if gate.token ~= token then
				return -- something newer took over; leave the gate where it is
			end
			elapsed = math.min(elapsed + dt, duration)

			local a = elapsed / duration
			local eased = a * a * (3 - 2 * a) -- smoothstep: heavy start, soft stop
			local judder = math.sin(elapsed * 17) * 0.28 * (1 - a)
			applyOffset(gate, from + (target - from) * eased + judder)
		end

		applyOffset(gate, target)
		gate.open = opening
	end)
end

--==========================================================================
-- Telling the client
--==========================================================================

-- Chamber 9 has no passage onward: the way out of the Keep Steps is the tower,
-- so it must never be described as shut.
local function hasGate(index: number): boolean
	return index < CHAMBERS
end

local function payloadFor(index: number?)
	if not index then
		return { kind = "outside" }
	end
	local meta = AREAS[index]
	return {
		kind = "area",
		index = index,
		label = if meta then meta.label else ("AREA " .. index),
		subtitle = if meta then meta.subtitle else "",
		locked = hasGate(index) and not cleared[index],
	}
end

local function tell(player: Player, index: number?)
	if areaEvent then
		areaEvent:FireClient(player, payloadFor(index))
	end
end

local function tellEveryoneIn(index: number)
	for _, player in Players:GetPlayers() do
		if lastArea[player.UserId] == index then
			tell(player, index)
		end
	end
end

--==========================================================================
-- API — the mechanics call these
--==========================================================================

--[[
	The chamber's work is done: raise its gate and let the party through.
	Idempotent, so a mechanic that fires twice does not re-run the lift.
]]
function AreaService.clear(index: number)
	if cleared[index] then
		return
	end
	cleared[index] = true

	local gate = gates[index]
	if gate then
		animate(gate, true)
	end
	log:info(("area %d cleared — gate rising"):format(index))
	tellEveryoneIn(index)
	for _, handler in clearedHandlers do
		task.spawn(handler, index)
	end
end

--[[
	A run that begins at a later camp (World/JourneyService): the gates of areas 1 to `index` stand open, and nothing in those
	areas ever begins. Nobody is told: they were not cleared, so no camp is lit in them and nobody is paid for them.
]]
function AreaService.passOver(index: number)
	for i = 1, math.min(index, CHAMBERS) do
		cleared[i] = true
		entered[i] = true
		local gate = gates[i]
		if gate then
			gate.open = true
			gate.token += 1
			applyOffset(gate, TRAVEL)
		end
	end
end

-- Called with the chamber's index each time one is cleared (the camp lights itself on this).
function AreaService.onCleared(handler: (number) -> ())
	table.insert(clearedHandlers, handler)
end

-- Shuts a chamber again. Used when a run restarts, and by any mechanic that
-- wants to trap the party in a room they have already walked through.
function AreaService.lock(index: number)
	if not cleared[index] then
		return
	end
	cleared[index] = false

	local gate = gates[index]
	if gate then
		animate(gate, false)
	end
	tellEveryoneIn(index)
end

function AreaService.isCleared(index: number): boolean
	return cleared[index] == true
end

--[[
	Puts a gate at `fraction` of the way up, right now, with no easing.

	This is for a mechanic that RAISES the gate itself rather than opening it in
	one go — area 2's winch, which creeps it up while you turn and lets it slip
	back while you fight. The gate IS the progress bar, which beats any bar that
	could be drawn on the screen: you look at the thing you are trying to get
	through and you can see how far you have got.

	It bumps the animation token, so a lift or a drop already in flight stops
	dead rather than fighting the caller for the same grille.
]]
function AreaService.setOpenFraction(index: number, fraction: number)
	local gate = gates[index]
	if not gate then
		return
	end
	gate.token += 1
	applyOffset(gate, math.clamp(fraction, 0, 1) * TRAVEL)
end

--[[
	The middle of chamber `index`'s doorway, at floor level.

	Public because the per-area mechanics build ON the gate — area 1's barricade
	is lashed across this one's grille — and the alternative is every mechanic
	keeping its own copy of the castle's dimensions. One copy, in this file, is
	already one more than ideal.
]]
function AreaService.passageOf(index: number): Vector3
	return passageCentre(index)
end

-- The gate's Model, so a mechanic can parent its own parts into it and have
-- them cleaned up with it.
function AreaService.gateModel(index: number): Model?
	local gate = gates[index]
	return if gate then gate.model else nil
end

--[[
	Call `fn` the first time any player walks into chamber `index`.

	This is how an area's content starts — its waves, its mechanic, its
	instruction at the top of the screen. Register in Start; the poll does the
	rest.

	If the area has ALREADY been entered by the time you register (a mechanic
	that boots late, a system added mid-run), `fn` runs immediately with the
	nearest player rather than never running at all. Silently doing nothing is
	the failure mode that costs a playtest to find.
]]
function AreaService.onEnter(index: number, fn: (Player) -> ())
	local list = enterHandlers[index]
	if not list then
		list = {}
		enterHandlers[index] = list
	end
	table.insert(list, fn)

	if entered[index] then
		for _, player in Players:GetPlayers() do
			if lastArea[player.UserId] == index then
				task.spawn(fn, player)
				return
			end
		end
	end
end

function AreaService.hasEntered(index: number): boolean
	return entered[index] == true
end

local function fireEntered(index: number, player: Player)
	if entered[index] then
		return
	end
	entered[index] = true

	local list = enterHandlers[index]
	if not list then
		return
	end
	log:info(("area %d entered by %s"):format(index, player.Name))
	for _, fn in list do
		-- Spawned, so one mechanic erroring cannot stop the others from
		-- starting. An area that half-starts is worse than one that logs.
		task.spawn(function()
			local ok, err = pcall(fn, player)
			if not ok then
				log:warn(("area %d enter handler failed: %s"):format(index, tostring(err)))
			end
		end)
	end
end

-- Which chamber is this player standing in? nil outside the castle.
function AreaService.areaOf(player: Player): number?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	return areaAt(root.Position)
end

-- Puts every gate back down and forgets which rooms have been visited, so the
-- next run's areas start their content again. Called at the start of a run.
function AreaService.resetAll()
	for index = 1, CHAMBERS do
		AreaService.lock(index)
		entered[index] = nil
	end
end

--==========================================================================
function AreaService.Init() end

function AreaService.Start()
	if GameService.getPlaceRole() ~= Constants.PlaceRole.World then
		log:info("not the Forgotten Lands place; no gates")
		return
	end

	--[[
		Gates are only built where the castle actually is. In a place that has
		never had BuildBattleground run, Workspace.Gameplay.Battleground is
		missing and there is nothing to gate — build nothing rather than
		scattering eight portcullises across an empty baseplate.
	]]
	local gameplay = Workspace:FindFirstChild("Gameplay")
	local battleground = gameplay and gameplay:FindFirstChild("Battleground")
	if not battleground then
		log:info("no Battleground in this place — no gates built")
		return
	end

	areaEvent = Net.getEvent("AreaEvent")

	local built = 0
	-- Chambers 1..8 only; the ninth is closed by the tower, not by iron.
	for index = 1, CHAMBERS - 1 do
		local chamber = battleground:FindFirstChild(("Chamber%d"):format(index))
		clearRemnantBars(chamber)

		-- (one opening has no gate: configs/Castle.Open)
		local gate = if Castle.Open[index] then nil else buildGate(index, chamber or battleground)
		if gate then
			gates[index] = gate
			built += 1
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		lastArea[player.UserId] = nil
	end)

	--[[
		Poll rather than use trigger volumes. A part at each wall is more
		precise and much more fragile: it misses a player who spawns past it, a
		player put down by a checkpoint, and anyone who clips the corner.
		Reading a position answers "where are you" for all three without a
		special case.
	]]
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < POLL_SECONDS then
			return
		end
		accumulator = 0

		for _, player in Players:GetPlayers() do
			local index = AreaService.areaOf(player)
			local key = player.UserId
			if lastArea[key] ~= index then
				lastArea[key] = index
				tell(player, index)
				if index then
					fireEntered(index, player)
				end
			end
		end
	end)

	if DEV_OPEN_ALL then
		for index = 1, CHAMBERS - 1 do
			AreaService.clear(index)
		end
		log:warn("DEV_OPEN_ALL is on — every gate starts up")
	end

	log:info(("ready — %d gates, all shut"):format(built))
end

return AreaService
