--!strict
--[[
	GlintController (2026-12-30)
	A flame far off in the dark is a point of light. Where sight ends (configs/LightZones, a profile's `Fog`) a candle at the end of a
	passage and a friend's lantern would be black like everything else; here they are drawn as points on this player's own screen,
	small, with the flicker of a flame, and hidden by whatever stands between (a ray of its own, five times a second).

	For whom: the candles under the ground (they lead to the letters), the lanterns of the others (so that friends find each other),
	and the eyes of those who hunt: two pale points far down a passage, coming, or standing between the trees. The Huntsman's are
	seen exactly as far as a look holds him (configs/Forest.Huntsman.See): who sees his eyes has him.

	`cross` puts one out for a moment: something has gone past in front of it (Client/Controllers/FrightController).

	The other way round: the soft line round a letter (Server/Domain/PropModels.glow) shines through any dark, so from afar it hung there
	as an empty ring in the black. It is drawn only as far as the place lets them see.

	The points hang in the world, not in the PlayerGui: a Folder in there is thrown away at every spawn, with all that is in it (seen in
	Studio on 30 Dec: none of them had ever been drawn). And near the eyes, before the fog (Shared/Nearer), so that a blade held up hides them.

	Only a picture: it lights nothing and the server knows nothing of it. In a place without such things it does nothing.
	Place: client (boots in both places). Folder: Client/Controllers, booted by the Loader.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local LightZone = require(ReplicatedStorage.Shared.LightZone)
local Nearer = require(ReplicatedStorage.Shared.Nearer)

local GlintController = {}

GlintController.Name = "GlintController"

local LOOK_EVERY = 0.2 -- seconds between two looks at what stands between
local LANTERNS_EVERY = 1 -- and between two looks for the lanterns of the others
local EASE = 14 -- how quickly a point comes and goes
local NEAR_GLOW = "TLK_NearGlow" -- the lines round letters
local SIGHT = 0.45 -- they are drawn as far as this share of where the fog is whole: no farther than a lantern shows the letter itself
local AS_WIDE = 30 -- studs: there a point is as wide as its `Size` says
local OWN = 1.4 -- studs: what a ray meets this near to the flame is its own candle or lantern

type Kind = { Far: number, Size: number, Halo: number, Color: Color3, Flicker: number, Front: boolean? }
export type Glint = {
	part: BasePart,
	kind: string,
	spec: Kind,
	far: number,
	gui: BillboardGui,
	hung: Part, -- where the point hangs, on the line to it
	core: Frame,
	ring: Frame, -- the light close about it
	halo: Frame, -- and in the air
	wide: number, -- how wide it is drawn (dots, with its halo)
	want: number, -- how much of it should be seen
	now: number,
	out: number, -- until when something stands before it (os.clock)
	seed: number,
}

local cfg: any = nil
local catacombs: any = nil
local pestHouse: any = nil
local holder: Folder? = nil
local glints: { [BasePart]: Glint } = {}

local function dot(parent: Instance, share: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(share, share)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = f
	return f
end

local function add(part: BasePart, kind: string)
	local spec = cfg.Kinds[kind]
	if not spec or glints[part] then
		return
	end
	local hung = Instance.new("Part")
	hung.Name = "GlintAt"
	hung.Size = Vector3.new(0.05, 0.05, 0.05)
	hung.Transparency = 1
	hung.Anchored = true
	hung.CanCollide, hung.CanQuery, hung.CanTouch, hung.CastShadow = false, false, false, false
	hung.CFrame = part.CFrame
	hung.Parent = holder
	local gui = Instance.new("BillboardGui")
	gui.Name = "Glint"
	gui.Adornee = hung
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromOffset(spec.Size * spec.Halo, spec.Size * spec.Halo)
	gui.Enabled = false
	gui.Parent = holder
	local own = part:GetAttribute("GlintFar")
	glints[part] = {
		part = part,
		kind = kind,
		spec = spec,
		far = if type(own) == "number" then own else spec.Far,
		gui = gui,
		hung = hung,
		halo = dot(gui, 1, spec.Color),
		ring = dot(gui, 0.42, spec.Color),
		core = dot(gui, 1 / spec.Halo, spec.Color:Lerp(Color3.new(1, 1, 1), 0.35)),
		wide = spec.Size * spec.Halo,
		want = 0,
		now = 0,
		out = 0,
		seed = part.Position.X * 0.71 + part.Position.Z * 1.37,
	}
end

local function drop(part: BasePart)
	local g = glints[part]
	if g then
		g.gui:Destroy()
		g.hung:Destroy()
		glints[part] = nil
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- What nothing hides: all bodies are looked through, the ground and the walls are not.
local function bodies(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

local function look(eye: Vector3)
	params.FilterDescendantsInstances = bodies()
	for part, g in glints do
		if not part.Parent then
			drop(part)
			continue
		end
		local to = part.Position - eye
		local far = to.Magnitude
		local want = 0
		if far < g.far and far > cfg.From then
			want = LightZone.glint(far, g.far, cfg.From, cfg.Full)
			if g.spec.Front then
				local body = part:FindFirstAncestorOfClass("Model")
				local root = body and body.PrimaryPart
				if root and root.CFrame.LookVector:Dot(-to.Unit) < 0.2 then
					want = 0
				end
				if body then
					local list = params.FilterDescendantsInstances
					table.insert(list, body)
					params.FilterDescendantsInstances = list
				end
			elseif g.kind == "lantern" then
				local light = part:FindFirstChildOfClass("PointLight")
				if not light or light.Brightness < 0.05 or not light.Enabled then
					want = 0
				end
			elseif g.kind == "candle" then
				-- (one that somebody has put out: LodWant. One that is only too far to light anything still shines)
				local light = part:FindFirstChildOfClass("PointLight")
				if light and light:GetAttribute("LodWant") == false then
					want = 0
				end
			end
			if want > 0 then
				local hit = Workspace:Raycast(eye, to, params)
				if hit and hit.Distance < far - OWN then
					want = 0
				end
			end
			-- (as things far off do, only less: at ninety studs a flame would be less than a dot)
			local wide = g.spec.Size * g.spec.Halo * math.clamp((AS_WIDE / far) ^ 0.6, 0.62, 1.6)
			if want > 0 and math.abs(wide - g.wide) > 0.5 then
				g.wide = wide
				g.gui.Size = UDim2.fromOffset(wide, wide)
			end
		end
		g.want = want
	end
end

local function lines(eye: Vector3)
	local far = Lighting.FogEnd * SIGHT
	for _, h in CollectionService:GetTagged(NEAR_GLOW) do
		local on = (h :: Highlight).Adornee
		if on and on:IsA("PVInstance") then
			(h :: Highlight).Enabled = (on:GetPivot().Position - eye).Magnitude < far
		end
	end
end

-- the lanterns of the others, while they are in the dark
local function lanterns()
	for _, other in Players:GetPlayers() do
		local body = if other ~= Players.LocalPlayer then other.Character else nil
		local held = body and body:FindFirstChild("HeldLantern")
		local flame = held and held:FindFirstChild("Flame")
		if body and flame and flame:IsA("BasePart") then
			if catacombs.isDark(body:GetPivot().Position) then
				add(flame, "lantern")
			else
				drop(flame)
			end
		end
		-- a burning torch in the Pest House: far off it is a point as well
		local torch = body and body:FindFirstChild("HeldTorch")
		local core = torch and torch:FindFirstChild("Core")
		if body and torch and core and core:IsA("BasePart") then
			if torch:GetAttribute("TorchLit") == true and pestHouse.isDark(body:GetPivot().Position) then
				add(core, "lantern")
			else
				drop(core)
			end
		end
	end
end

-- a candle under the ground: the ball of its flame carries the light (tools/BuildCatacombs)
local function candle(light: Instance)
	local flame = light.Parent
	if light:IsA("PointLight") and flame and flame:IsA("BasePart") and flame.Name == "Flame" and catacombs.isDark(flame.Position) then
		add(flame, "candle")
	end
end

local function tagged(part: Instance)
	local kind = part:GetAttribute("Glint")
	if part:IsA("BasePart") and type(kind) == "string" then
		add(part, kind)
	end
end

--[[
	A point that is seen just now, `from` to `to` studs away and within `half` (the cosine) of where the player looks; the one
	nearest the middle of the picture. For whoever wants something to go past in front of it.
]]
function GlintController.seen(eye: CFrame, from: number, to: number, half: number): Glint?
	local best, most = nil :: Glint?, half
	for _, g in glints do
		if (g.kind == "candle" or g.kind == "lantern") and g.want > 0.5 then
			local way = g.part.Position - eye.Position
			local mid = way.Unit:Dot(eye.LookVector)
			if way.Magnitude >= from and way.Magnitude <= to and mid > most then
				best, most = g, mid
			end
		end
	end
	return best
end

-- Something goes past in front of it: it is gone for `seconds`.
function GlintController.cross(g: Glint, seconds: number)
	g.out = os.clock() + seconds
end

function GlintController.Init() end

function GlintController.Start()
	cfg = Config.get("LightZones").Glints
	catacombs = Config.get("Catacombs")
	pestHouse = Config.get("PestHouse")
	local f = Instance.new("Folder")
	f.Name = "TLK_Glints"
	f.Parent = Workspace
	holder = f

	for _, light in CollectionService:GetTagged("TLK_Lod") do
		candle(light)
	end
	CollectionService:GetInstanceAddedSignal("TLK_Lod"):Connect(candle)
	for _, part in CollectionService:GetTagged(cfg.Tag) do
		tagged(part)
	end
	CollectionService:GetInstanceAddedSignal(cfg.Tag):Connect(tagged)

	RunService:BindToRenderStep("TLK_Glints", Enum.RenderPriority.Camera.Value + 60, function() -- (after all that moves the camera)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		for part, g in glints do
			if g.gui.Enabled then
				Nearer.put(g.hung, eye, part.Position)
			end
		end
	end)

	local nextLook, nextLanterns, t = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		if now >= nextLanterns then
			nextLanterns = now + LANTERNS_EVERY
			lanterns()
		end
		local camera = Workspace.CurrentCamera
		if camera and now >= nextLook then
			nextLook = now + LOOK_EVERY
			look(camera.CFrame.Position)
			lines(camera.CFrame.Position)
		end
		if next(glints) == nil then
			return
		end
		t += dt
		local k = 1 - math.exp(-dt * EASE)
		for _, g in glints do
			local shut = now < g.out or g.part:GetAttribute("GlintShut") == true
			local want = if shut then 0 else g.want
			if want == 0 and g.now < 0.01 then
				if g.gui.Enabled then
					g.gui.Enabled = false
				end
				continue
			end
			-- (what goes past in front of a flame cuts it off, it does not dim it)
			g.now += (want - g.now) * (if shut then math.min(1, k * 3) else k)
			g.gui.Enabled = true
			local flame = 1 - g.spec.Flicker * math.clamp(0.5 + math.noise(t * 2.6, g.seed) + 0.6 * math.noise(t * 9, g.seed + 5), 0, 1)
			g.core.BackgroundTransparency = 1 - g.now * flame
			g.ring.BackgroundTransparency = 1 - g.now * flame * 0.2
			g.halo.BackgroundTransparency = 1 - g.now * flame * 0.07
		end
	end)
end

return GlintController
