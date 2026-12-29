--!strict
--[[
	Scratch
	The line a blade leaves where it met a wall (2026-12-30): a pale skid on stone, a bright one on iron, a dark gash with a
	lip of fresh wood on a post. It lies along the way the blade was going, it takes the light of the place (in the dark there
	is nothing to see), it is there for a few seconds and then it is gone. Six at the most, used again and again, on this
	player's own screen only.

	    Scratch.draw(at, normal, along, "stone", 9, { character })

	It never hangs in the air: before it is drawn both of its ends are felt for, and it is made shorter until they lie on the
	same face (a narrow post gets a nick, not a line that sticks out of it).

	Drawn with frames and gradients on a thin invisible plate: no picture is loaded.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.Scratch (a library: it creates nothing until asked).
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Scratch = {}

local MOST = 6 -- this many at once; the oldest is used again
local WIDE, HIGH = 1.8, 0.36 -- studs of the plate
local DOTS = 100 -- pixels to a stud
local LENGTHS = { 1.5, 0.95, 0.5 } -- studs, the first that fits
local NICK = 0.16 -- a point that went straight in, or a face too small for a line
local FADE = 1.6 -- seconds it takes to go

-- the colour of the line itself, and of the second line close beside it
local LOOKS: { [string]: { line: Color3, lip: Color3, clear: number } } = {
	stone = { line = Color3.fromRGB(198, 194, 186), lip = Color3.fromRGB(30, 28, 27), clear = 0.18 },
	iron = { line = Color3.fromRGB(208, 212, 216), lip = Color3.fromRGB(36, 34, 33), clear = 0.1 },
	wood = { line = Color3.fromRGB(20, 14, 10), lip = Color3.fromRGB(168, 134, 96), clear = 0.05 },
}

type Plate = { part: Part, lines: { Frame }, turn: number, tweens: { Tween } }

local holder: Folder? = nil
local plates: { Plate } = {}
local nextPlate = 0

-- it bites hard, and then the edge skids off: strong at one end, thin at the other
local SKID = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.05, 0),
	NumberSequenceKeypoint.new(0.45, 0.22),
	NumberSequenceKeypoint.new(1, 1),
})

local function build(parent: Instance): Plate
	local part = Instance.new("Part")
	part.Name = "Scratch"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(WIDE, HIGH, 0.05)
	part.Parent = parent
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Lines"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = DOTS
	gui.LightInfluence = 1
	gui.MaxDistance = 45
	gui.Enabled = false
	gui.ClipsDescendants = true
	gui.Parent = part
	local lines: { Frame } = {}
	for i = 1, 3 do
		local f = Instance.new("Frame")
		f.Name = "Line" .. i
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BorderSizePixel = 0
		local g = Instance.new("UIGradient")
		g.Transparency = SKID
		g.Parent = f
		f.Parent = gui
		lines[i] = f
	end
	return { part = part, lines = lines, turn = 0, tweens = {} }
end

local function place(): Folder
	local have = holder
	if have and have.Parent then
		return have
	end
	local folder = Instance.new("Folder")
	folder.Name = "TLK_Scratches"
	folder.Parent = Workspace
	holder = folder
	table.clear(plates)
	nextPlate = 0
	return folder
end

local function plate(): Plate
	local folder = place()
	nextPlate = nextPlate % MOST + 1
	if not plates[nextPlate] then
		plates[nextPlate] = build(folder)
	end
	return plates[nextPlate]
end

-- Do both ends of a line `long` studs long, through `at` along `way`, lie on the face that looks along `normal`?
local function lies(at: Vector3, normal: Vector3, way: Vector3, long: number, params: RaycastParams): boolean
	for _, side in { -0.5, 0.5 } do
		local spot = at + way * (long * side)
		local hit = Workspace:Raycast(spot + normal * 0.4, normal * -0.8, params)
		if not hit or hit.Normal:Dot(normal) < 0.93 or math.abs((hit.Position - spot):Dot(normal)) > 0.1 then
			return false
		end
	end
	return true
end

--[[
	A scratch at `at` on the face that looks along `normal`, along `way` (the way the blade was going, in the world), gone
	after `seconds`. `past` is what the feeling for its ends does not see (the bodies near).
]]
function Scratch.draw(at: Vector3, normal: Vector3, way: Vector3, kind: string, seconds: number, past: { Instance })
	local look = LOOKS[kind]
	if not look then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = past
	params.RespectCanCollide = true
	params.IgnoreWater = true

	-- the way of the blade, laid on the face
	local along = way - normal * way:Dot(normal)
	local long = NICK
	if along.Magnitude > 0.3 then
		along = along.Unit
		for _, try in LENGTHS do
			if lies(at, normal, along, try, params) then
				long = try
				break
			end
		end
	else
		-- it went straight in: a short nick, a little aslant
		local side = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		along = (side - normal * side:Dot(normal)).Unit
	end

	local it = plate()
	it.turn += 1
	local turn = it.turn
	for _, tween in it.tweens do
		tween:Cancel()
	end
	table.clear(it.tweens)
	it.part.CFrame = CFrame.lookAt(at + normal * 0.03, at + normal * 1.03, along:Cross(normal))

	local dots = long * DOTS
	local slant = (math.random() - 0.5) * 7
	local rows = {
		{ size = UDim2.fromOffset(dots, 3), at = 0, turn = 0, color = look.line, clear = look.clear },
		{ size = UDim2.fromOffset(dots * 0.96, 2), at = 3, turn = 0, color = look.lip, clear = 0.35 },
		{ size = UDim2.fromOffset(dots * 0.5, 2), at = -6 - math.random() * 3, turn = slant, color = look.line, clear = 0.45 },
	}
	for i, f in it.lines do
		local row = rows[i]
		f.Size = row.size
		f.Position = UDim2.new(0.5, (math.random() - 0.5) * dots * 0.06, 0.5, row.at)
		f.Rotation = row.turn
		f.BackgroundColor3 = row.color
		f.BackgroundTransparency = row.clear
	end
	local gui = it.part:FindFirstChildOfClass("SurfaceGui")
	if gui then
		gui.Enabled = true
	end
	task.delay(seconds, function()
		if it.turn ~= turn then
			return -- used again since
		end
		for _, f in it.lines do
			local tween = TweenService:Create(f, TweenInfo.new(FADE), { BackgroundTransparency = 1 })
			table.insert(it.tweens, tween)
			tween:Play()
		end
		task.wait(FADE + 0.1)
		if it.turn == turn and gui then
			gui.Enabled = false
		end
	end)
end

return Scratch
