--!strict
--[[
	SkinArt
	A picture of a weapon as a skin shows it, drawn live: a ViewportFrame with the very model the hand carries
	(Shared/SkinLook), so a square of the Equipment page never shows something else than the castle does.

	Two poses: `Lean` for a square (a sword or a bow lies corner to corner, a shield faces you) and upright for the large picture,
	which sways slowly from side to side (`Turn`; it stands still for a player who asked Roblox for less motion).
	A bow is strung here: in the hand its string is the weapon's own (configs/Gear), the skin has none.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.SkinArt (a library)
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local SkinLook = require(ReplicatedStorage.Shared.SkinLook)

local SkinArt = {}

export type Props = {
	Parent: Instance?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Turn: boolean?, -- the large picture: upright, swaying
	Dark: boolean?, -- not found yet: only its shape is seen
}

local FOV = 20
local SWAY = math.rad(52) -- to each side
local SWAY_SECONDS = 9

-- In a small square a sword or a bow is drawn shorter than it is (its thickness kept), or it would be a hair's breadth wide.
local SHORT = { starter_sword = 0.72, hunting_bow = 0.56 }

-- where the string runs on a bow model: half its length, and how far behind the grip (configs/Gear hunting_bow, unscaled)
local STRING_HALF = 2.43
local STRING_BACK = 0.268

local function rad(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Turns a model from the way it is made (along +X; a shield looks along -Z) to stand upright before a camera at +Z.
local function upright(weaponId: string): CFrame
	if weaponId == "shield" then
		return rad(0, 180, 0)
	elseif weaponId == "hunting_bow" then
		return rad(0, 90, 0) * rad(0, 0, 90)
	end
	return rad(0, 90, 0) * rad(0, 0, 90)
end

function SkinArt.mount(skinId: string, props: Props): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "SkinArt"
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Size = props.Size or UDim2.fromScale(1, 1)
	viewport.Position = props.Position or UDim2.new()
	viewport.AnchorPoint = props.AnchorPoint or Vector2.zero
	if props.Dark then
		viewport.Ambient = Color3.fromRGB(46, 47, 51)
		viewport.LightColor = Color3.fromRGB(34, 35, 38)
	else
		viewport.Ambient = Color3.fromRGB(172, 170, 168)
		viewport.LightColor = Color3.fromRGB(255, 246, 228)
	end
	viewport.LightDirection = Vector3.new(-0.5, -0.8, -1)

	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = props.Parent

	local skin = Config.get("Skins").List[skinId]
	local model = SkinLook.of(skinId)
	if not (skin and model) then
		return viewport
	end
	if skin.Weapon == "hunting_bow" then
		local line = Instance.new("Part")
		line.Name = "String"
		line.Size = Vector3.new(STRING_HALF * 2, 0.035, 0.035)
		line.Color = Color3.fromRGB(196, 188, 170)
		line.Material = Enum.Material.SmoothPlastic
		line.Anchored = true
		line.CanCollide = false
		line.CFrame = model:GetPivot() * CFrame.new(0, 0, STRING_BACK)
		line.Parent = model
	end

	-- the middle of it at the middle of the picture
	model:PivotTo(CFrame.new())
	local short = if props.Turn then nil else SHORT[skin.Weapon]
	if short then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				-- along the model's X only, whichever of the part's own sides that is
				local along = part.CFrame:VectorToObjectSpace(Vector3.xAxis)
				local at = part.Position
				local size = part.Size
				part.Size = Vector3.new(
					size.X * (if math.abs(along.X) > 0.7 then short else 1),
					size.Y * (if math.abs(along.Y) > 0.7 then short else 1),
					size.Z * (if math.abs(along.Z) > 0.7 then short else 1)
				)
				part.CFrame = part.CFrame - at + Vector3.new(at.X * short, at.Y, at.Z)
			end
		end
	end
	local box, size = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local middle = CFrame.new(-pivot:PointToObjectSpace(box.Position))
	local stand = upright(skin.Weapon)
	local longest = math.max(size.X, size.Y, size.Z)
	local isShield = skin.Weapon == "shield"
	-- lying corner to corner a long thing takes seven tenths of its length each way
	local span = if props.Turn or isShield then longest * 1.12 else longest * 0.8
	local away = (span / 2) / math.tan(math.rad(FOV / 2))
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0, away + size.Z), Vector3.zero)
	model.Parent = viewport

	if not props.Turn then
		local lean = if isShield then rad(0, -22, 0) else rad(0, 0, -45) * rad(0, -24, 0)
		model:PivotTo(lean * stand * middle)
		return viewport
	end

	model:PivotTo(rad(0, -24, 0) * stand * middle)
	local still = false
	pcall(function()
		still = GuiService.ReducedMotionEnabled
	end)
	if not still then
		local from = os.clock()
		local loop: RBXScriptConnection
		loop = RunService.RenderStepped:Connect(function()
			if not viewport:IsDescendantOf(game) then
				loop:Disconnect()
				return
			end
			local t = (os.clock() - from) / SWAY_SECONDS * math.pi * 2
			model:PivotTo(CFrame.Angles(0, math.rad(-24) + math.sin(t) * SWAY, 0) * stand * middle)
		end)
	end
	return viewport
end

return SkinArt
