--!strict
--[[
	BuildWeaponModels.luau (2026-12-26)

	WHERE  BOTH places, Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.BuildWeaponModels.Source)()      (safe to run again: it makes them afresh)

	Puts the bodies of the weapon skins in `ReplicatedStorage.WeaponModels`, one Model for each `Base` (and `Preview`) that
	configs/Skins names. They stand there, and not in ServerStorage, because the Equipment page shows them on the player's own
	screen; Rojo claims nothing of that name, so they stay when the plugin connects.

	FRAMES. A model's WorldPivot is where the hand closes (the identity), and
	  a sword, a bow   runs along +X from it, the flat of a blade across Z, a bow's belly (the archer's side) toward +Z
	  a shield         its face to -Z, its top to +Y, the arm behind it at z 0
	Shared/SkinLook copies them and paints the parts by NAME (configs/Skins, `Paint`).

	WHERE THE SHAPES COME FROM: our own uploaded meshes (the soldiers' kit, tools/blender/make_kit.py; the King's and the
	knight's arms, make_arms.py; the finer ones, make_skins.py), the smith's shield of the lobby, and the developer's own sword.
	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local recording = ChangeHistoryService:TryBeginRecording("BuildWeaponModels")
local V, rgb = Vector3.new, Color3.fromRGB
local METAL, LEATHER, WOOD, SMOOTH = Enum.Material.Metal, Enum.Material.Leather, Enum.Material.Wood, Enum.Material.SmoothPlastic

local SKINS = 115630211644475 -- weapon_skins_v1 (tools/blender/make_skins.py)

-- one mesh: part name, mesh, size, place in the model, colour, material, variant
type Piece = { any }
local FLIP = CFrame.fromMatrix(V(), V(-1, 0, 0), V(0, 1, 0), V(0, 0, -1)) -- how the kit's meshes came in: turned half round
local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z) * FLIP
end
-- the star shield was modelled lying along +X with its face to +Y: stood up, its face to -Z
local LYING = CFrame.fromMatrix(V(), V(0, 0, 1), V(1, 0, 0), V(0, 1, 0))
local STAND = CFrame.fromMatrix(V(), V(0, 1, 0), V(0, 0, -1), V(-1, 0, 0))
local function stood(x: number, y: number): CFrame
	return STAND * CFrame.new(x, y, 0) * LYING
end

local IRON, STEEL = rgb(120, 122, 126), rgb(176, 180, 186)
local BUILDS: { [string]: { Scale: number?, Move: CFrame?, Pieces: { Piece } } } = {
	arming_sword = {
		Scale = 1.22,
		Pieces = {
			{ "Grip", 88513101608825, V(0.46, 0.1259, 0.1259), at(-0.005, 0, -0.0075), rgb(70, 47, 33), LEATHER },
			{ "Guard", 134700032800198, V(0.8087, 0.9969, 0.1196), at(-0.0532, 0, -0.0075), rgb(128, 122, 116), METAL },
			{ "Blade", 95988309260665, V(3.09, 0.236, 0.06), at(1.845, 0, -0.0075), rgb(170, 168, 166), METAL },
		},
	},
	knight_sword = {
		Move = CFrame.new(0.1, 0, 0),
		Pieces = {
			{ "Pommel", 108854864392587, V(0.26, 0.27, 0.27), at(-0.73, 0, -0.0075), IRON, METAL },
			{ "Grip", 84947609387744, V(0.86, 0.208, 0.208), at(-0.19, 0, -0.0075), rgb(38, 28, 22), LEATHER },
			{ "Blade", 112650783348924, V(3.88, 0.31, 0.072), at(2.31, 0, -0.0075), STEEL, METAL },
			{ "Guard", 91425849503869, V(0.1741, 1.302, 0.13), at(0.367, 0, -0.0075), IRON, METAL },
		},
	},
	king_sword = {
		Scale = 1.14,
		Pieces = {
			{ "Guard", 99943695547997, V(0.255, 1.09, 0.104), at(0.3575, 0, -0.0075), rgb(196, 150, 70), METAL },
			{ "Pommel", 98032623732723, V(0.32, 0.32, 0.15), at(-0.42, 0, -0.0075), rgb(196, 150, 70), METAL },
			{ "Grip", 104586305789370, V(0.49, 0.1706, 0.1706), at(-0.025, 0, -0.0075), rgb(186, 142, 64), LEATHER },
			{ "Blade", 97596138655183, V(3.56, 0.28, 0.06), at(2.12, 0, -0.0075), rgb(196, 200, 208), METAL },
		},
	},
	-- (the bows are at the kit's own size: configs/Gear makes them 1.12 as it does the plain one)
	long_bow = {
		Pieces = {
			{ "Leather", 93750547604762, V(0.6, 0.178, 0.1638), at(0, 0, -0.0015), rgb(70, 47, 33), LEATHER },
			{ "Wood", 76653770783974, V(5.16, 0.1491, 0.3385), at(0, 0, 0.1128), rgb(140, 96, 58), WOOD },
			{ "Horn", 103434052307678, V(5.248, 0.188, 0.406), at(0, 0, 0.1015), rgb(44, 36, 30), SMOOTH },
		},
	},
	-- the smith's own, the one that hangs in the lobby (the developer, 2026-12-26: "it is very beautiful")
	smith_shield = {
		Pieces = {
			{ "Shield", 16221386923, V(3.4081, 4.25, 0.8113) * 0.6, CFrame.new(0, 0, -0.26), rgb(163, 162, 165), METAL, "", 16221393556 },
		},
	},
	kite_shield = {
		Move = CFrame.new(0, 0.42, -0.14),
		Scale = 0.95,
		Pieces = {
			{ "Grip", 139867154060664, V(0.09, 1.25, 0.05), at(0, -0.1, -0.1575), rgb(126, 98, 68), WOOD },
			{ "Leather", 83694250282653, V(0.6376, 0.6789, 0.1975), at(0, -0.11, -0.0722), rgb(70, 47, 33), LEATHER },
			{ "Iron", 103954190847253, V(1.7394, 2.9059, 0.4444), at(0, -0.6786, -0.1703), rgb(132, 130, 128), METAL },
			{ "Brass", 121978210120743, V(1.204, 1.2023, 0.1643), at(-0.002, -0.02, -0.1923), rgb(150, 116, 62), METAL },
			{ "Paint", 108428810683767, V(1.6676, 2.8401, 0.3161), at(0, -0.68, -0.0945), rgb(84, 30, 34), WOOD },
		},
	},
	star_shield = {
		Move = CFrame.new(0, 0.3, -0.1),
		Pieces = {
			{ "Star", 86339539167190, V(1.24, 1.24, 0.2189), stood(0.18, 0.278), rgb(204, 158, 72), METAL },
			{ "Face", 116897887221213, V(2.2, 2.7712, 0.3427), stood(-0.3856, 0.0762), rgb(76, 12, 22), SMOOTH },
			-- (the face once more, a hair behind it: bare wood, or the arm would lie on the painted side's own colour)
			{ "Inner", 116897887221213, V(2.12, 2.68, 0.34), stood(-0.3856, 0.046), rgb(62, 44, 32), WOOD },
			{ "Back", 106422926406950, V(0.95, 0.97, 0.1728), stood(0.215, 0.0511), rgb(68, 44, 30), LEATHER },
			{ "Rim", 86315848076370, V(2.2905, 2.8617, 0.4217), stood(-0.3858, 0.0807), rgb(190, 146, 68), METAL },
		},
	},
}

-- the three of make_skins.py: objects named <base>_<part> in one uploaded model
local LOOKS: { [string]: { any } } = {
	Wood = { rgb(96, 62, 40), WOOD },
	Horn = { rgb(208, 198, 174), SMOOTH },
	Leather = { rgb(48, 36, 32), LEATHER },
	Metal = { rgb(196, 158, 86), METAL },
	Blade = { rgb(88, 84, 94), METAL },
	Guard = { rgb(70, 62, 68), METAL },
	Pommel = { rgb(70, 62, 68), METAL },
	Grip = { rgb(40, 28, 32), LEATHER },
	Stone = { rgb(120, 10, 34), Enum.Material.Glass },
}
local SCALES: { [string]: number } = { recurve_bow = 1, royal_bow = 1, night_sword = 1 }

local function quiet(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
end

local out = Instance.new("Folder")
out.Name = "WeaponModels"
local report: { string } = {}

local function keep(name: string, model: Model, scale: number?)
	model.Name = name
	model.WorldPivot = CFrame.new()
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	model.Parent = out
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			quiet(d)
			n += 1
		end
	end
	table.insert(report, ("%s %d"):format(name, n))
end

for name, build in BUILDS do
	local model = Instance.new("Model")
	for _, p in build.Pieces do
		local part = InsertService:CreateMeshPartAsync("rbxassetid://" .. p[2], Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
		part.Name = p[1]
		part.Size = p[3]
		part.CFrame = (build.Move or CFrame.new()) * p[4]
		part.Color, part.Material, part.MaterialVariant = p[5], p[6], p[7] or ""
		part.TextureID = if p[8] then "rbxassetid://" .. p[8] else ""
		part.DoubleSided = p[8] ~= nil
		part.Parent = model
	end
	keep(name, model, build.Scale)
end

do
	local raw = InsertService:LoadAsset(SKINS)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild("Skins" .. name, true) :: BasePart).Position
	end
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	local models: { [string]: Model } = {}
	for _, d in raw:GetDescendants() do
		if d:IsA("MeshPart") then
			-- (a mesh stands by itself or inside a Model of its name)
			local full = if string.find(d.Name, "_") then d.Name else (d.Parent :: Instance).Name
			local base, partName = string.match(full, "^(.+)_(%u%l+)$")
			if base and SCALES[base] and LOOKS[partName] then
				models[base] = models[base] or Instance.new("Model")
				local p = d:Clone()
				p:ClearAllChildren()
				p.Name, p.TextureID = partName, ""
				p.Color, p.Material = LOOKS[partName][1], LOOKS[partName][2]
				p.CFrame = frame:ToObjectSpace(d.CFrame)
				p.Parent = models[base]
			end
		end
	end
	raw:Destroy()
	for base, model in models do
		keep(base, model, SCALES[base])
	end
end

-- the developer's own sword, as a picture only (in the game it is theirs, ServerStorage.Assets.Weapons)
do
	local part = Instance.new("Part")
	part.Name = "Sword"
	part.Size = V(0.55, 0.3, 5.82)
	part.Color, part.Material = rgb(163, 162, 165), SMOOTH
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId, mesh.TextureId = "rbxassetid://77403584", "rbxassetid://77403631"
	mesh.Scale = V(0.75, 0.75, 0.945)
	mesh.Parent = part
	-- Domain/GearModels.gripSeat: the fist 0.86 of the way from the middle to the near end, the blade along the grip's +Y
	local seat = CFrame.new(0, 0, -5.82 / 2 * 0.86) * CFrame.Angles(math.rad(90), 0, 0)
	part.CFrame = CFrame.Angles(0, 0, math.rad(-90)) * seat:Inverse()
	local model = Instance.new("Model")
	part.Parent = model
	keep("old_sword", model)
end

local old = ReplicatedStorage:FindFirstChild("WeaponModels")
if old then
	old:Destroy()
end
out.Parent = ReplicatedStorage
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
table.sort(report)
return "WeaponModels: " .. table.concat(report, ", ")
