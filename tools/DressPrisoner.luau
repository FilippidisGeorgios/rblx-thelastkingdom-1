--!strict
--[[
	DressPrisoner.luau (2026-12-25)

	WHERE  Kingdom's gameplay place (Forgotten Lands), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.DressPrisoner.Source)()      (safe to run again)

	THE TAVERN (area 7)   Decorations.Area7.Tavern.PrisonerChair: a chair of hewn oak and four real ropes in place of the nine
	    blocks (tools/blender/make_captive.py, asset captive_v1). It stands where it stood, turned to the door, so that the first
	    thing one sees on coming in is him. What the trial needs (Server/World/Trial/Rescue, Shared/Anim/CaptiveMotion):
	      SeatPoint   the middle of the top of the seat, facing the way he sits; attribute `Floor` = the height of the floor
	      Ropes       Rope_Chest_1, Rope_Chest_2, Rope_Ankles, Rope_Wrists (attribute `Rest`: where each lies);
	                  Rope_Heap = what a fallen one looks like (unseen; the trial copies it)
	      Block       an unseen box: nobody walks through the chair
	THE MARSHAL'S TABLES (area 8)   the two maps were blank sheets: the castle drawn in ink, its nine areas from the gate to the
	    keep; the counters on the one in the camp were green and red blocks: turned pieces of wood; the bandages were three
	    planks: rolled linen.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local InsertService = game:GetService("InsertService")

local CAPTIVE = 81226755330204

local decorations = (workspace :: any).Gameplay.Battleground.Decorations
local M = Enum.Material
local rad = math.rad
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local INK = c(46, 32, 24)
local FONT = Font.new("rbxasset://fonts/families/Fondamento.json")

local recording = ChangeHistoryService:TryBeginRecording("DressPrisoner")

type Look = { m: Enum.Material, color: Color3, v: string? }
local ROPE: Look = { m = M.Fabric, color = c(136, 112, 80), v = "TLK_Burlap" }
local LOOK: { [string]: Look } = {
	Seat_Wood = { m = M.Wood, color = c(104, 80, 58), v = "TLK_OakBeam1" },
	Rope_Chest_1 = ROPE,
	Rope_Chest_2 = ROPE,
	Rope_Wrists = ROPE,
	Rope_Ankles = ROPE,
	Rope_Heap = ROPE,
	Counter_1 = { m = M.SmoothPlastic, color = c(58, 42, 32) },
	Counter_2 = { m = M.SmoothPlastic, color = c(120, 104, 80) },
	Counter_3 = { m = M.SmoothPlastic, color = c(58, 42, 32) },
	Linen_1 = { m = M.Plaster, color = c(186, 174, 150) }, -- cloth this small stripes under Fabric
	Linen_2 = { m = M.Plaster, color = c(178, 166, 142) },
}

local kit: { [string]: { p: MeshPart, own: CFrame } } = {}
do
	local ok, version = pcall(function()
		return InsertService:GetLatestAssetVersionAsync(CAPTIVE)
	end)
	local raw = if ok and version then InsertService:LoadAssetVersion(version) else InsertService:LoadAsset(CAPTIVE)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild("Captive" .. name, true) :: BasePart).Position
	end
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for name, l in LOOK do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		assert(d, "DressPrisoner: the asset has no " .. name)
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color = l.m, l.v or "", l.color
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		kit[name] = { p = p, own = frame:ToObjectSpace(d.CFrame) }
	end
	raw:Destroy()
end

local function put(name: string, at: CFrame, parent: Instance, shadow: boolean): MeshPart
	local k = kit[name]
	local p = k.p:Clone()
	p.CFrame = at * k.own
	p.CastShadow = shadow
	p.Parent = parent
	return p
end

--==========================================================================
-- THE CHAIR
--==========================================================================
local SEAT = 1.34 -- the top of the seat above the floor (make_captive.py)
do
	local chair = decorations.Area7.Tavern:FindFirstChild("PrisonerChair") :: Model
	chair:ClearAllChildren()
	chair.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local FLOOR = 3.95
	local spot = Vector3.new(62.6, FLOOR, -1600.2)
	local at = CFrame.lookAt(spot, spot + Vector3.new(-0.93, 0, -0.36))
	put("Seat_Wood", at, chair, true)
	local point = Instance.new("Part")
	point.Name = "SeatPoint"
	point.Size = Vector3.new(0.4, 0.4, 0.4)
	point.CFrame = at * CFrame.new(0, SEAT, 0)
	point.Transparency = 1
	point.Anchored = true
	point.CanCollide, point.CanQuery, point.CanTouch, point.CastShadow = false, false, false, false
	point:SetAttribute("Floor", FLOOR)
	point.Parent = chair
	local block = Instance.new("Part")
	block.Name = "Block"
	block.Size = Vector3.new(2.5, 4, 2.2)
	block.CFrame = at * CFrame.new(0, 2, 0.1)
	block.Transparency = 1
	block.Anchored = true
	block.CanQuery, block.CanTouch, block.CastShadow = false, false, false
	block.Parent = chair
	local ropes = Instance.new("Folder")
	ropes.Name = "Ropes"
	for _, name in { "Rope_Chest_1", "Rope_Chest_2", "Rope_Ankles", "Rope_Wrists" } do
		local r = put(name, at, ropes, true)
		r:SetAttribute("Rest", r.CFrame)
	end
	local heap = put("Rope_Heap", at * CFrame.new(0, 0, 0), ropes, false)
	heap.Transparency = 1
	ropes.Parent = chair
	chair:SetAttribute("Dressed", true)
end

--==========================================================================
-- THE MAPS
--==========================================================================
--[[
	The castle as somebody drew it from memory: its two long walls, a tower at each corner and gate, the seven cross walls, what
	stands in each area, its name. Everything is lines; every line is laid a little crooked. It is read from the sheet's own back (+Z).
]]
local function draw(sheet: BasePart, seed: number)
	for _, old in sheet:GetChildren() do
		if old:IsA("SurfaceGui") then
			old:Destroy()
		end
	end
	local rng = Random.new(seed)
	local PX = 110
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Drawn"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PX
	gui.LightInfluence = 1
	gui.MaxDistance = 40
	-- the top of a part is drawn turned: its X runs along the part's Z. All that follows is on a page turned back.
	local W, H = sheet.Size.X * PX, sheet.Size.Z * PX
	local page = Instance.new("Frame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.Position = UDim2.fromScale(0.5, 0.5)
	page.Size = UDim2.fromOffset(W, H)
	page.Rotation = 90
	page.Parent = gui

	local function line(x0: number, y0: number, x1: number, y1: number, thick: number, clear: number?)
		local a, b = Vector2.new(x0, y0), Vector2.new(x1, y1)
		local whole = (b - a).Magnitude
		local n = math.max(1, math.floor(whole / 60))
		local last = a
		for i = 1, n do
			local to = a:Lerp(b, i / n)
			if i < n then
				to += Vector2.new(rng:NextNumber(-1.2, 1.2), rng:NextNumber(-1.2, 1.2))
			end
			local d = to - last
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = INK
			f.BackgroundTransparency = (clear or 0.12) + rng:NextNumber(0, 0.14)
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromOffset((last.X + to.X) / 2, (last.Y + to.Y) / 2)
			f.Size = UDim2.fromOffset(d.Magnitude + 1, thick * rng:NextNumber(0.85, 1.15))
			f.Rotation = math.deg(math.atan2(d.Y, d.X))
			f.Parent = page
			last = to
		end
	end
	local function ring(x: number, y: number, r: number, thick: number, filled: boolean?)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = INK
		f.BackgroundTransparency = if filled then 0.3 else 1
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(r * 2, r * 2)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = f
		local stroke = Instance.new("UIStroke")
		stroke.Color = INK
		stroke.Thickness = thick
		stroke.Transparency = 0.15
		stroke.Parent = f
		f.Parent = page
	end
	local function words(text: string, x: number, y: number, size: number, tilt: number?)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromOffset(x, y)
		t.Size = UDim2.fromOffset(W / 3, size * 1.3)
		t.FontFace = FONT
		t.TextSize = size
		t.Text = text
		t.TextColor3 = INK
		t.TextTransparency = 0.1
		t.Rotation = tilt or rng:NextNumber(-2, 2)
		t.AutoLocalize = false
		t.Parent = page
	end
	local function house(x: number, y: number, w: number, h: number)
		line(x - w / 2, y, x + w / 2, y, 1.6)
		line(x - w / 2, y, x - w / 2, y - h, 1.6)
		line(x + w / 2, y, x + w / 2, y - h, 1.6)
		line(x - w / 2 - 2, y - h, x, y - h * 1.75, 1.6)
		line(x + w / 2 + 2, y - h, x, y - h * 1.75, 1.6)
	end
	local function tree(x: number, y: number, s: number)
		line(x, y, x, y - s * 0.45, 1.8)
		for k = 0, 2 do
			local r = s * (0.36 - k * 0.09)
			line(x - r, y - s * (0.42 + k * 0.2), x, y - s * (0.72 + k * 0.2), 1.4)
			line(x + r, y - s * (0.42 + k * 0.2), x, y - s * (0.72 + k * 0.2), 1.4)
		end
	end

	local left, right = W * 0.07, W * 0.93
	local mid = H * 0.54
	local half = H * 0.255
	-- the border of the sheet, once ruled and half rubbed out
	for _, e in { { 0.025, 0.06, 0.975, 0.06 }, { 0.025, 0.95, 0.975, 0.95 }, { 0.025, 0.06, 0.025, 0.95 }, { 0.975, 0.06, 0.975, 0.95 } } do
		line(W * e[1], H * e[2], W * e[3], H * e[4], 1.2, 0.5)
	end
	-- the two long walls, each two lines
	for _, s in { -1, 1 } do
		line(left, mid + s * half, right, mid + s * half, 3)
		line(left, mid + s * (half + 6), right, mid + s * (half + 6), 1.4)
	end
	-- the cross walls with their gates
	local step = (right - left) / 9
	for i = 0, 9 do
		local x = left + i * step
		local heavy = i == 0 or i == 9
		line(x, mid - half, x, mid - H * 0.045, if heavy then 3 else 2.2)
		line(x, mid + H * 0.045, x, mid + half, if heavy then 3 else 2.2)
		for _, s in { -1, 1 } do
			ring(x, mid + s * (half + 2), if heavy then H * 0.034 else H * 0.022, 2, heavy)
			if i > 0 and i < 9 then
				ring(x, mid + s * H * 0.05, H * 0.010, 1.6, true)
			end
		end
	end
	-- the road through all the gates
	local n = 44
	for k = 0, n - 1, 2 do
		local x0, x1 = left - step * 0.25 + (right - left + step * 0.1) * k / n, left - step * 0.25 + (right - left + step * 0.1) * (k + 1) / n
		line(x0, mid + math.sin(k * 0.7) * 3, x1, mid + math.sin((k + 1) * 0.7) * 3, 1.5, 0.35)
	end
	local at = function(area: number): number
		return left + (area - 0.5) * step
	end
	local up, low = mid - half * 0.42, mid + half * 0.86
	-- 1 the muster yard: two barracks; 2 stables and coops; 3 the kitchens' great house
	house(at(1) - step * 0.2, up, step * 0.26, H * 0.05)
	house(at(1) + step * 0.2, up, step * 0.26, H * 0.05)
	house(at(2), up, step * 0.5, H * 0.045)
	house(at(3), low, step * 0.44, H * 0.07)
	-- 4 the chapel, its cross, the graves
	house(at(4) - step * 0.1, up, step * 0.24, H * 0.07)
	line(at(4) - step * 0.1, up - H * 0.122, at(4) - step * 0.1, up - H * 0.17, 1.6)
	line(at(4) - step * 0.15, up - H * 0.152, at(4) - step * 0.05, up - H * 0.152, 1.6)
	for k = 0, 5 do
		local x, y = at(4) - step * 0.25 + (k % 3) * step * 0.24, low - math.floor(k / 3) * H * 0.075
		line(x, y, x, y - H * 0.038, 1.6)
		line(x - H * 0.011, y - H * 0.027, x + H * 0.011, y - H * 0.027, 1.6)
	end
	-- 5 the smithy, and the mouth of the mine in the wall
	house(at(5) + step * 0.12, low, step * 0.3, H * 0.055)
	ring(at(5) - step * 0.25, mid - half * 0.7, H * 0.028, 2, true)
	-- 6 the wood
	for k = 0, 9 do
		tree(at(6) - step * 0.38 + (k % 5) * step * 0.19 + rng:NextNumber(-3, 3), (if k < 5 then up + H * 0.02 else low) + rng:NextNumber(-5, 5), math.min(H * 0.12, step * 0.42))
	end
	-- 7 the rows of houses; 8 the fallen tower and the tents; 9 the keep
	for k = 0, 2 do
		house(at(7) + (k - 1) * step * 0.29, up, step * 0.2, H * 0.04)
		house(at(7) + (k - 1) * step * 0.29, low, step * 0.2, H * 0.04)
	end
	for k = 0, 2 do
		local x = at(8) + (k - 1) * step * 0.28
		line(x - step * 0.1, low, x, low - H * 0.075, 1.6)
		line(x + step * 0.1, low, x, low - H * 0.075, 1.6)
		line(x - step * 0.1, low, x + step * 0.1, low, 1.6)
	end
	ring(at(8), up - H * 0.03, H * 0.05, 2.2)
	line(at(8) - step * 0.2, up - H * 0.10, at(8) + step * 0.2, up + H * 0.04, 2.2)
	for _, s in { -1, 1 } do
		line(at(9) + s * step * 0.27, mid - half * 0.55, at(9) + s * step * 0.27, mid + half * 0.55, 3)
		line(at(9) - step * 0.27, mid + s * half * 0.55, at(9) + step * 0.27, mid + s * half * 0.55, 3)
		ring(at(9) + step * 0.27, mid + s * half * 0.55, H * 0.026, 2.4, true)
		ring(at(9) - step * 0.27, mid + s * half * 0.55, H * 0.026, 2.4, true)
	end
	-- the names over the wall and under it, by turns
	local names = { "Outer Ward", "Stables", "Kitchens", "Chapel", "Smithy & Mine", "King's Wood", "The Rows", "Inner Ward", "The Keep" }
	local small = math.min(H * 0.062, step * 0.24)
	for i, name in names do
		words(name, at(i), if i % 2 == 1 then mid - half - H * 0.085 else mid + half + H * 0.085, small)
	end
	words("The Castle of Asterfall", W * 0.5, H * 0.115, H * 0.085, 0)
	-- where the line was meant to hold: a stroke across, gone over more than once
	for k = 0, 2 do
		line(at(8) - step * 0.49 + k * 2, mid - half * 1.2 + k, at(8) - step * 0.44 - k * 2, mid + half * 1.2, 2.6)
	end
	gui.Parent = sheet
end

local PAPER = c(150, 130, 98)
local camp = decorations.Area8.Camp
local house = decorations.Area8.MarshalsHouse
for i, sheet in { camp.Trestle.Map, house.Map } :: { BasePart } do
	sheet.Material, sheet.MaterialVariant, sheet.Color = M.Plaster, "TLK_Parchment", PAPER
	draw(sheet, 40 + i)
end

-- the counters: the men he had (dark), the towers he held (pale)
do
	local old = {}
	for _, p in camp.Trestle:GetChildren() do
		if p.Name == "Marker" or p.Name == "Counter" then
			table.insert(old, p)
		end
	end
	for _, p in old do
		p:Destroy()
	end
	local sheet = camp.Trestle.Map :: BasePart
	local top = sheet.Size.Y / 2
	-- along the sheet's X as the map is read (left = the gate), across it
	for i, m in {
		{ 1, 0.715, -0.12 }, { 1, 0.725, 0.03 }, { 1, 0.735, 0.17 }, { 3, 0.665, -0.02 }, { 3, 0.675, 0.09 }, { 2, 0.80, -0.03 }, { 3, 0.40, 0.42 }, { 3, 0.445, 0.40 },
	} do
		local counter = put(("Counter_%d"):format(m[1]), sheet.CFrame * CFrame.new((m[2] - 0.5) * sheet.Size.X, top, m[3] * sheet.Size.Z) * CFrame.Angles(0, i * 1.3, 0), camp.Trestle, true)
		counter.Name = "Counter"
	end
	-- one is down, and has rolled
	local down = put("Counter_1", sheet.CFrame * CFrame.new(0.105 * sheet.Size.X, top + 0.15, -0.10 * sheet.Size.Z) * CFrame.Angles(0, 0.7, rad(97)), camp.Trestle, true)
	down.Name = "Counter"
end

-- the linen
local rolls = 0
for _, p in camp:GetChildren() do
	if p.Name == "Bandage" and p:IsA("BasePart") and not p:IsA("MeshPart") then
		rolls += 1
		local look = p.CFrame.LookVector
		local at = CFrame.new(p.Position - Vector3.new(0, p.Size.Y / 2, 0)) * CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
		local new = put(if rolls % 2 == 1 then "Linen_1" else "Linen_2", at, camp, true)
		new.Name = "Bandage"
		p:Destroy()
	end
end
-- and at the two ends of the table: the middle of it is where the surgeon's letter lies (two rolls were sitting on it)
do
	local free = { big = { Vector3.new(-97.74, 0, -1850.69), Vector3.new(-100.15, 0, -1853.32) }, small = { Vector3.new(-99.08, 0, -1853.65) } }
	for _, p in camp:GetChildren() do
		if p.Name == "Bandage" and p:IsA("MeshPart") then
			local spot = table.remove(if p.Size.Z > 0.7 then free.big else free.small, 1)
			if spot then
				p.CFrame = p.CFrame.Rotation + Vector3.new(spot.X, p.Position.Y, spot.Z)
			end
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return ("[DressPrisoner] the chair and its ropes; two maps drawn; counters set; %d rolls of linen"):format(rolls)
