--!strict
--[[
	RowsController (2026-12-31)
	What of the Weeping Rows (area 7) only a screen can do smoothly: the one yellow window high in the keep, which has been there since the
	road began and goes out as the first of them steps into the street; the drum of the winch, which runs while the gate rises; and the
	washing, which moves in the night wind and when somebody brushes by it. The windows and the doors are the server's (Trial/Rows).

	Place: client. Folder: Client/Controllers, booted by the Loader. It draws; nothing here changes the game.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local SheetSwing = require(ReplicatedStorage.Shared.Anim.SheetSwing)

local RowsController = {}

RowsController.Name = "RowsController"

local WHERE = { "Gameplay", "Battleground", "Decorations", "Area7", "Rows" }
local FAR = 70 -- a sheet farther off hangs still
local DRUM = 5.2 -- radians a second while the rope runs
local GLOW = Color3.fromRGB(255, 196, 112)

type Sheet = { part: BasePart, line: CFrame, drop: CFrame, half: number, swing: SheetSwing.Swing, moved: boolean }
type Turning = { part: BasePart, from: CFrame }

local H: any = nil
local linen: any = nil
local rows: Instance? = nil
local sheets: { [BasePart]: Sheet } = {}
local window: BillboardGui? = nil
local panes: { { frame: Frame, clear: number } } = {}
local drum: { Turning } = {}
local lastAt = Vector3.zero

local function find(): Instance?
	local at: Instance? = Workspace
	for _, name in WHERE do
		at = at and at:FindFirstChild(name)
	end
	return at
end

-- The window of the keep: a small warm light a thousand feet off. (A picture that hangs in the world: the mist does not swallow it.)
local function makeWindow()
	local anchor = Instance.new("Part")
	anchor.Name = "TLK_FarWindow"
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.CFrame = CFrame.new(H.Keep.At)
	anchor.Parent = Workspace
	local gui = Instance.new("BillboardGui")
	gui.Name = "FarWindow"
	gui.Size = UDim2.fromScale(13, 17)
	gui.LightInfluence = 0
	gui.MaxDistance = 2000
	gui.Parent = anchor
	for i, one in { { 1, 1, 0.94 }, { 0.6, 0.66, 0.86 }, { 0.24, 0.34, 0 } } do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(one[1], one[2])
		f.BackgroundColor3 = GLOW
		f.BackgroundTransparency = one[3]
		f.BorderSizePixel = 0
		f.ZIndex = i
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(if i == 3 then 0.12 else 0.5, 0)
		round.Parent = f
		f.Parent = gui
		table.insert(panes, { frame = f, clear = one[3] })
	end
	window = gui
end

local function hang(part: BasePart)
	local drop = CFrame.new(0, -part.Size.Y / 2, 0)
	sheets[part] = {
		part = part,
		line = part.CFrame * drop:Inverse(),
		drop = drop,
		half = part.Size.X / 2,
		swing = SheetSwing.new(part.Position.X * 0.37 + part.Position.Z * 0.53),
		moved = false,
	}
end

local function sway(dt: number, eye: Vector3, t: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local at = if root and root:IsA("BasePart") then root.Position else eye
	local speed = math.min((at - lastAt).Magnitude / math.max(dt, 0.001), 30)
	lastAt = at
	for part, s in sheets do
		if not part.Parent then
			sheets[part] = nil
			continue
		end
		local d = s.line.Position - eye
		if d.X * d.X + d.Z * d.Z > FAR * FAR then
			continue
		end
		-- a breath of wind down the yards, never the same for two
		local goal = 0.05 + 0.055 * math.sin(t * 0.9 + s.swing.seed) * math.sin(t * 0.37 + s.swing.seed * 1.7)
		if speed > 0.5 then
			local own = s.line:PointToObjectSpace(at)
			local push = SheetSwing.touch(-own.Z, math.max(0, math.abs(own.X) - s.half), speed, linen.Touch)
			if math.abs(push) > math.abs(goal) then
				goal = push
			end
		end
		SheetSwing.step(s.swing, dt, goal, linen.Swing)
		part.CFrame = s.line * CFrame.Angles(s.swing.a, 0, 0) * s.drop
	end
end

local function step(dt: number)
	local r, camera = rows, Workspace.CurrentCamera
	if not (r and camera) then
		return
	end
	local eye = camera.CFrame.Position
	local B = H.Box
	local near = eye.X > B.X0 - 60 and eye.X < B.X1 + 60 and eye.Z > B.Z0 - 60 and eye.Z < B.Z1 + 90
	local now = Workspace:GetServerTimeNow()
	local gui = window
	if gui then
		local out = r:GetAttribute("KeepOut")
		local k = if type(out) == "number" then math.clamp((now - out) / H.Keep.Fade, 0, 1) else 0
		-- (it does not simply go dark: it dips, comes back once, and is gone)
		local lit = if k <= 0 then 1 elseif k < 0.3 then 1 - k * 2 elseif k < 0.5 then 0.9 else (1 - k) * 1.2
		gui.Enabled = near and k < 1
		if gui.Enabled then
			for _, p in panes do
				p.frame.BackgroundTransparency = 1 - (1 - p.clear) * lit
			end
		end
	end
	if not near then
		return
	end
	sway(dt, eye, now % 10000)
	local winch = r:FindFirstChild("Winch", true)
	local axle, pulled = winch and winch:GetAttribute("Axle"), winch and winch:GetAttribute("Pulled")
	if winch and typeof(axle) == "CFrame" and type(pulled) == "number" then
		if #drum == 0 then
			local turns = winch:FindFirstChild("Drum")
			for _, p in (if turns then turns:GetDescendants() else {}) :: { Instance } do
				if p:IsA("BasePart") then
					table.insert(drum, { part = p, from = axle:ToObjectSpace(p.CFrame) })
				end
			end
		end
		local t = now - pulled
		local last = H.Gate.Lift[#H.Gate.Lift][1]
		if t > 0 and t < last + 0.3 then
			local angle = DRUM * math.min(t, last)
			for _, d in drum do
				d.part.CFrame = axle * CFrame.Angles(angle, 0, 0) * d.from
			end
		end
	end
end

-- What is so just now, for a check (nothing in the game asks).
function RowsController.state(): any
	local n, most = 0, 0
	for _, s in sheets do
		n += 1
		most = math.max(most, math.abs(math.deg(s.swing.a)))
	end
	return { rows = rows ~= nil, sheets = n, most = most, window = window ~= nil and window.Enabled, drum = #drum }
end

function RowsController.Init() end

function RowsController.Start()
	H = Config.get("Rows")
	if not H then
		return
	end
	linen = Config.get("PestHouse").Linen
	for _, d in CollectionService:GetTagged("TLK_Sheet") do
		if d:IsA("BasePart") then
			hang(d)
		end
	end
	CollectionService:GetInstanceAddedSignal("TLK_Sheet"):Connect(function(d: Instance)
		if d:IsA("BasePart") and not sheets[d] then
			hang(d)
		end
	end)
	RunService.PreSimulation:Connect(step)
	task.spawn(function()
		while true do
			local now = find()
			if now ~= rows then
				rows = now
				table.clear(drum)
				if now and not window then
					makeWindow()
				end
			end
			task.wait(1)
		end
	end)
end

return RowsController
