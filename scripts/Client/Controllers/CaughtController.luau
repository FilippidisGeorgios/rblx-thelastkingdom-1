--!strict
--[[
	CaughtController
	The last thing you see when the Doctor or the Huntsman has you (2026-12-27, the developer: "he kills you at once, with a
	beautiful killing effect"). The server (World/Trial/Catch) has stood the two of you face to face and holds you; this draws
	the second that is left:

	  * everything you were hearing stops. Your head is turned to him, whichever way you were looking, and you see his FACE;
	  * he comes the last step into the picture (the view closes in, shakes, leans), your lantern gutters and goes out;
	  * a deep blow, and the dark shuts from the edges. When it opens you are on the ground (World/DeathService,
	    ViewController's fallen view), or on your feet again if something saved you.

	Nothing is seen of a wound: no blood.

	Place: client (boots in both places; only the Forgotten Lands sends `CaughtEvent`).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local CaughtController = {}

CaughtController.Name = "CaughtController"

local player = Players.LocalPlayer
local busy = false

--[[
	One of them does not come to you: he takes you up to him (the Overseer's hook, 2026-12-31). `eyes` says at every picture where your
	eyes are on the way; from there his face is looked at, however far it is. Nil, and it is as with the others.
]]
local carriers: { [string]: () -> Vector3? } = {}
function CaughtController.carry(kind: string, eyes: () -> Vector3?)
	carriers[kind] = eyes
end

local function flatSound(spec: any)
	local s = Instance.new("Sound")
	s.SoundId = spec.Id
	s.Volume = spec.Volume
	s.PlaybackSpeed = spec.Speed or 1
	if spec.Start then
		s.TimePosition = spec.Start
	end
	s.Parent = SoundService
	s:Play()
	task.delay(spec.Cut or 5, function()
		TweenService:Create(s, TweenInfo.new(0.3), { Volume = 0 }):Play()
		task.wait(0.35)
		s:Destroy()
	end)
end

-- The dark that shuts: four soft edges and the whole.
local function curtain(): (ScreenGui, { Frame }, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Caught"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui:SetAttribute("TLK_NoMouse", true)
	gui.Parent = player:WaitForChild("PlayerGui")
	local edges = {}
	local sides: { { any } } = {
		{ Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.42), 90 },
		{ Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.42), 270 },
		{ Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.36, 1), 0 },
		{ Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.36, 1), 180 },
	}
	for _, spec in sides do
		local f = Instance.new("Frame")
		f.AnchorPoint = spec[1]
		f.Position = spec[2]
		f.Size = spec[3]
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Parent = gui
		local g = Instance.new("UIGradient")
		g.Rotation = spec[4]
		g.Transparency = NumberSequence.new(0, 1)
		g.Parent = f
		table.insert(edges, f)
	end
	local whole = Instance.new("Frame")
	whole.Size = UDim2.fromScale(1, 1)
	whole.BackgroundColor3 = Color3.new(0, 0, 0)
	whole.BackgroundTransparency = 1
	whole.BorderSizePixel = 0
	whole.ZIndex = 3
	whole.Parent = gui
	return gui, edges, whole
end

local function faceOf(by: Model): BasePart?
	local head = by:FindFirstChild("Head", true)
	return if head and head:IsA("BasePart") then head else by.PrimaryPart
end

local function play(by: Model, seconds: number, spec: any, carrier: (() -> Vector3?)?)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local eyes = character and character:FindFirstChild("Head")
	local face = faceOf(by)
	if busy or not (camera and character and eyes and eyes:IsA("BasePart") and face) then
		return
	end
	busy = true
	player:SetAttribute("Caught", true) -- (DreadController: the heart and the drone stop)

	local gui, edges, whole = curtain()
	for _, e in edges do
		TweenService:Create(e, TweenInfo.new(seconds * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0.05 }):Play()
	end
	local blur = Instance.new("BlurEffect")
	blur.Name = "CaughtBlur"
	blur.Size = 0
	blur.Parent = Lighting

	-- a little light on his face from below, as if the lantern swung up: it goes out with the lantern
	local glow = Instance.new("PointLight")
	glow.Color = spec.Glow
	glow.Range = spec.Range or 9
	glow.Brightness = 0
	glow.Shadows = false
	local lamp = Instance.new("Attachment")
	lamp.Parent = Workspace.Terrain
	glow.Parent = lamp

	flatSound(spec.Rush)
	local struck = false

	local from = camera.CFrame
	local fov = camera.FieldOfView
	local began = os.clock()
	camera.CameraType = Enum.CameraType.Scriptable
	local held = character:FindFirstChild("HeldTorch") or character:FindFirstChild("HeldLantern")
	local light = held and (held:FindFirstChild("TorchLight", true) or held:FindFirstChild("LanternLight", true))
	local bright = if light and light:IsA("PointLight") then light.Brightness else 0

	local function frame(t: number)
		-- the head is turned to him: fast, past him a little, and settles
		local turn = math.clamp(t / 0.26, 0, 1)
		local k = 1 + 1.9 * (turn - 1) ^ 3 + 0.9 * (turn - 1) ^ 2
		-- his face, from a little under it, and closer and closer
		local mid = face.Position + Vector3.new(0, face.Size.Y * spec.FaceUp, 0)
		-- (you are in front of the FACE, wherever his head hangs: at the height of the eyes one saw only the crown of a bowed
		-- head. Never from under the floor, never from above)
		local out = eyes.Position - mid
		out = Vector3.new(out.X, 0, out.Z)
		out = if out.Magnitude > 0.1 then out.Unit else by:GetPivot().LookVector
		local look = face.CFrame.LookVector
		if look:Dot(out) > 0.2 then
			out = Vector3.new(look.X, math.clamp(look.Y, -0.62, 0.12), look.Z).Unit
		end
		local near = spec.From + (spec.To - spec.From) * math.clamp((t - 0.16) / 0.6, 0, 1) ^ 2
		local at = mid + out * near + Vector3.new(0, -0.15 + 0.1 * t, 0)
		local up = carrier and carrier()
		if up and (up - mid).Magnitude > 0.5 then
			at = up
			out = (up - mid).Unit
		end
		local want = CFrame.lookAt(at, mid)
		-- (from the eyes to there; the first moment is only the turn of the head)
		local cf = from:Lerp(want, math.clamp(k, 0, 1.06))
		-- it shakes harder and harder until the blow
		local shake = (0.25 + 1.5 * t * t) * spec.Shake
		local n = os.clock() * 27
		cf *= CFrame.Angles(math.rad(math.noise(n, 1) * 2.4 * shake), math.rad(math.noise(n, 2) * 2.4 * shake), math.rad(math.noise(n * 0.6, 3) * 5 * shake + 7 * t))
		camera.CFrame = cf
		camera.FieldOfView = fov + (spec.Fov - fov) * math.clamp(t / 0.8, 0, 1)
		lamp.WorldPosition = at + Vector3.new(0, -1.1, 0) - out * 0.4
		-- the lantern gutters and is out before the end
		local gutter = math.clamp(1.15 - t * 1.35, 0, 1) * (0.55 + 0.45 * math.noise(n * 0.7, 9) * 2)
		glow.Brightness = 1.3 * math.clamp(gutter, 0, 1) * math.clamp(t / 0.12, 0, 1)
		if light and light:IsA("PointLight") then
			light.Brightness = bright * math.clamp(gutter, 0, 1)
		end
		blur.Size = 14 * math.clamp((t - 0.72) / 0.28, 0, 1)
	end

	-- nothing of your own is in this picture: no blade, no shield, no pack
	local own: { any } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(own, d)
		end
	end
	RunService:BindToRenderStep("TLKCaughtOwn", Enum.RenderPriority.Last.Value + 5, function()
		for _, d in own do
			d.LocalTransparencyModifier = 1
		end
	end)

	-- and nothing of the screen's furniture: only he and the dark
	local furniture: { ScreenGui } = {}
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g.DisplayOrder < 20 then
			g.Enabled = false
			table.insert(furniture, g)
		end
	end

	local done = false
	RunService:BindToRenderStep("TLKCaught", Enum.RenderPriority.Camera.Value + 30, function()
		local t = math.clamp((os.clock() - began) / seconds, 0, 1)
		if face.Parent and eyes.Parent then
			frame(t)
		end
		if t >= 0.82 and not struck then
			struck = true
			flatSound(spec.Blow)
			TweenService:Create(whole, TweenInfo.new(seconds * 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
		end
		if t >= 1 and not done then
			done = true
			RunService:UnbindFromRenderStep("TLKCaught")
			-- the camera goes back to whoever has it (the fallen view, or your own eyes); the dark opens on that
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = fov
			task.delay(0.55, function()
				RunService:UnbindFromRenderStep("TLKCaughtOwn")
				for _, f in edges do
					TweenService:Create(f, TweenInfo.new(1.1), { BackgroundTransparency = 1 }):Play()
				end
				TweenService:Create(whole, TweenInfo.new(1.1, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(blur, TweenInfo.new(0.9), { Size = 0 }):Play()
				player:SetAttribute("Caught", nil)
				for _, g in furniture do
					g.Enabled = true
				end
				task.wait(1.2)
				gui:Destroy()
				blur:Destroy()
				lamp:Destroy()
				busy = false
			end)
		end
	end)
end

function CaughtController.Init() end

function CaughtController.Start()
	Net.getEvent("CaughtEvent").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" or typeof(payload.by) ~= "Instance" or not payload.by:IsA("Model") then
			return
		end
		local cfg = Config.get("Caught")
		play(payload.by, tonumber(payload.seconds) or 1, cfg[payload.kind] or cfg.doctor, carriers[payload.kind])
	end)
end

return CaughtController
