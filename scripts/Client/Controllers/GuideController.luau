--!strict
--[[
	GuideController
	The way to the train, for a player who has never ridden: small black arrows drawn on the earth as with a burnt stick,
	from the middle of the camp to the foot of the ramp. They come up one after the other, as if somebody were drawing them
	while walking ahead, fade, and are drawn again. They end at the ramp and point at no wagon: which one to take is the
	player's own choice.

	Who sees them: the player attribute `NewToTheRoad` (Server/Hub/GuideService). Seen by that player alone. They are gone
	while the opening film plays, while the player is on the platform, and for good after the first run.

	Everything that may be tuned is in configs/Hub -> Guide.

	Place: client (Kingdom Hub only in practice).
	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.GuideController
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Logger = require(ReplicatedStorage.Shared.Util.Logger)

local GuideController = {}

GuideController.Name = "GuideController"

local log = Logger.new("GuideController")

-- The picture on the top of a part has its head toward the part's back: it is turned to look along the way.
local ABOUT = CFrame.Angles(0, math.pi, 0)

type Mark = { part: BasePart, decal: Decal, home: CFrame, along: number }

local cfg: any = nil
local marks: { Mark } = {}
local folder: Folder? = nil
local shown = 0 -- 0 nothing, 1 all of it: the whole trail comes and goes softly
local startedAt = 0

-- The ground under a point of the trail, whatever lies on it.
local function groundAt(x: number, z: number): (number, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	if folder then
		table.insert(ignore, folder)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(x, cfg.From.Y + 6, z), Vector3.new(0, -14, 0), params)
	if hit then
		return hit.Position.Y, hit.Normal
	end
	return cfg.From.Y, Vector3.yAxis
end

local function draw()
	local holder = Instance.new("Folder")
	holder.Name = "GuideArrows"
	folder = holder
	local from: Vector3, to: Vector3 = cfg.From, cfg.To
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	local way = flat.Unit
	local side = Vector3.new(-way.Z, 0, way.X)
	local count = math.floor(length / cfg.Spacing) + 1
	for i = 1, count do
		local along = (i - 1) * cfg.Spacing
		-- a hand drew them: each a little off the line and a little turned
		local sway = math.sin(i * 2.4) * cfg.Sway
		local at = from + way * along + side * sway
		local y, up = groundAt(at.X, at.Z)
		local turn = math.rad(math.sin(i * 5.1) * 5)
		local home = CFrame.lookAt(Vector3.new(at.X, y + 0.05, at.Z), Vector3.new(at.X, y + 0.05, at.Z) + way, up) * CFrame.Angles(0, turn, 0)
		local part = Instance.new("Part")
		part.Name = "Arrow"
		part.Size = Vector3.new(cfg.Size, 0.05, cfg.Size)
		part.CFrame = home * ABOUT
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Top
		decal.Texture = cfg.Image
		decal.Transparency = 1
		decal.Parent = part
		part.Parent = holder
		local mark: Mark = { part = part, decal = decal, home = home, along = along }
		table.insert(marks, mark)
	end
	holder.Parent = workspace
end

local function wipe()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(marks)
end

-- How strongly one arrow is seen `t` seconds after the drawing hand passed it.
local function strength(t: number): number
	if t < 0 then
		return 0
	end
	if t < cfg.Rise then
		return t / cfg.Rise
	end
	if t < cfg.Rise + cfg.Hold then
		return 1
	end
	return math.max(0, 1 - (t - cfg.Rise - cfg.Hold) / cfg.Fall)
end

local function step(dt: number)
	local player = Players.LocalPlayer
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local new = player:GetAttribute("NewToTheRoad") == true
	local film = player:GetAttribute("TLK_Opening") == "play"
	local near = root ~= nil and root:IsA("BasePart") and root.Position.Z > cfg.To.Z - 3
	local want = if new and near and not film then 1 else 0
	if want == 1 and #marks == 0 then
		startedAt = os.clock() + cfg.FirstWait
		draw()
	end
	if #marks == 0 then
		return
	end
	shown += math.clamp(want - shown, -dt / 0.6, dt / 0.6)
	if shown <= 0 and not new then
		wipe()
		return
	end
	local now = os.clock() - startedAt
	for _, mark in marks do
		local late = mark.along / cfg.Speed
		local seen = 0
		local rise = 1
		if now >= 0 then
			-- the wave of this round, and the tail of the one before it
			local round = math.floor((now - late) / cfg.Every)
			if round >= 0 then
				local t = (now - late) - round * cfg.Every
				seen = strength(t)
				rise = math.min(1, t / (cfg.Rise * 1.6))
			end
		end
		mark.decal.Transparency = 1 - seen * shown * cfg.Strength
		-- it is laid down forward, the last hand's breadth of it, as the stroke is drawn
		mark.part.CFrame = mark.home * CFrame.new(0, 0, (1 - rise) * 0.7) * ABOUT
	end
end

function GuideController.Init()
	cfg = Config.get("Hub").Guide
end

function GuideController.Start()
	if not cfg.Enabled or (game.PlaceId ~= 0 and game.PlaceId ~= Constants.PlaceIds.KingdomHub) then
		return
	end
	RunService.Heartbeat:Connect(step)
	log:info("ready")
end

return GuideController
