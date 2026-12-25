--!strict
--[[
	LoadLobbyKit.luau (2026-12-25)

	WHERE  the lobby place (The Last Kingdom / Kingdom Hub), Edit mode.
	RUN    from a bundle:  loadstring(bundle.__Tools.LoadLobbyKit.Source)()      (safe to run again: the kit is made afresh)

	Fills ServerStorage.Assets (which Rojo does not own) with everything the lobby is dressed with, ready to be dragged out by
	hand as well:

	  MaterialService   our own surfaces, the same as in the gameplay place (old oak lying and standing, planks, shingles, old
	                    iron, plaster, linen, wool, burlap, hay, parchment, bark)
	  Assets.LobbyKit   one Model for each thing, its parts already in their materials, its pivot the thing's own origin (the
	                    ground under its middle, its front toward -Z). `Solid` boxes, unseen, are what a player bumps into.
	                    From our own models: chapel_v1, camp_v1 (made for the lobby), props_v1, hall, yard, wards, garth, vault.
	  Assets.LobbyFolk  the people (tools/PackLobbyFolk), Assets.LobbyProps and Assets.LobbyArms the borrowed props and arms
	  Assets.LobbySpare what was taken out of the lobby. Nothing of the developer's is ever thrown away.

	Fires: a part named FireCore (unseen) with our flame, sparks and a light. The light's strength is not said here: a model
	named "Torch ..", "Campfire ..", "Lantern .." is tuned by Server/Hub/LightService from configs/Hub.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

assert(workspace:FindFirstChild("Lobby"), "LoadLobbyKit: no workspace.Lobby - is this the lobby place?")
local recording = ChangeHistoryService:TryBeginRecording("LoadLobbyKit")

--==========================================================================
-- surfaces
--==========================================================================
local function id(n: number): string
	return if n == 0 then "" else ("rbxassetid://%.0f"):format(n)
end
local M = Enum.Material
local O, R = Enum.MaterialPattern.Organic, Enum.MaterialPattern.Regular
-- name, base, studs per tile, pattern, colour, normal, roughness, metalness
for _, v in {
	{ "TLK_OakBeam", M.Wood, 5, O, 100475087719153, 106712003079633, 80915681026848, 0 },
	{ "TLK_OakBeam1", M.Wood, 5, O, 86130233271699, 119182003545125, 128321440949899, 0 },
	{ "TLK_OldPlanks", M.WoodPlanks, 7, R, 76693368478081, 124678667072098, 100456827525026, 0 },
	{ "TLK_Bark", M.Wood, 4, R, 115866764465363, 72193459677901, 0, 0 },
	{ "TLK_Shingles", M.RoofShingles, 5, R, 136582154380314, 90660440282910, 98433117068347, 0 },
	{ "TLK_Daub", M.Plaster, 9, O, 98527037949794, 107849628742154, 118950546740428, 0 },
	{ "TLK_Parchment", M.Plaster, 3.2, R, 139320327089386, 129539465657451, 122895649263777, 0 },
	{ "TLK_OldIron", M.Metal, 1.6, R, 101374688266885, 96519256966402, 120226919582169, 75096235921833 },
	{ "TLK_Mail", M.Metal, 0.75, R, 90285831442584, 110010652597625, 109149753940263, 93440141884982 },
	{ "TLK_Burlap", M.Fabric, 2, R, 97960319003290, 138734752715460, 82210178545859, 0 },
	{ "TLK_Canvas", M.Fabric, 3.4, R, 104713869424485, 83820504505951, 130265650726452, 0 },
	{ "TLK_OldLinen", M.Fabric, 2.4, R, 104713869424485, 83820504505951, 130265650726452, 0 },
	{ "TLK_OldWool", M.Fabric, 2.6, R, 112176065942300, 124869327368845, 117126805658076, 0 },
	{ "TLK_Hay", M.Grass, 3, O, 102746899133323, 85939905986938, 133726122813097, 0 },
	{ "RotCloth", M.Fabric, 3, O, 103526307766434, 111089111941976, 137401094849551, 98529154060368 },
	{ "RotLeather", M.Leather, 3, O, 84399907976247, 70995572127575, 113440676013331, 82204180534301 },
	{ "RotSkin", M.Concrete, 2.5, O, 94990711775313, 73501754680872, 104494191809987, 88865441482338 },
} :: { { any } } do
	local found = MaterialService:FindFirstChild(v[1])
	local mv: MaterialVariant
	if found and found:IsA("MaterialVariant") then
		mv = found
	else
		mv = Instance.new("MaterialVariant")
		mv.Name = v[1]
	end
	mv.BaseMaterial, mv.StudsPerTile, mv.MaterialPattern = v[2], v[3], v[4]
	mv.ColorMap, mv.NormalMap, mv.RoughnessMap, mv.MetalnessMap = id(v[5]), id(v[6]), id(v[7]), id(v[8])
	mv.Parent = MaterialService
end

--==========================================================================
-- what each piece is made of
--==========================================================================
local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
type Look = { m: Enum.Material, color: Color3, v: string?, t: number? }
local OAK: Look = { m = M.Wood, color = c(112, 92, 76), v = "TLK_OakBeam1" }
local UPRIGHT: Look = { m = M.Wood, color = c(118, 98, 78), v = "TLK_OakBeam" }
local GREYWOOD: Look = { m = M.Wood, color = c(124, 108, 94), v = "TLK_OakBeam1" }
local GREYPOST: Look = { m = M.Wood, color = c(124, 108, 94), v = "TLK_OakBeam" }
local DARKOAK: Look = { m = M.Wood, color = c(84, 68, 56), v = "TLK_OakBeam1" }
local IRON: Look = { m = M.Metal, color = c(112, 106, 100), v = "TLK_OldIron" }
local STONE: Look = { m = M.Slate, color = c(116, 112, 105) }
local DRESSED: Look = { m = M.Slate, color = c(140, 134, 124) }
local ROPE: Look = { m = M.Fabric, color = c(118, 98, 72), v = "TLK_Burlap" }
local LINEN: Look = { m = M.Fabric, color = c(156, 142, 116), v = "TLK_Burlap" }
local CLOTH: Look = { m = M.Fabric, color = c(176, 164, 138), v = "TLK_OldLinen" }
local WOOL: Look = { m = M.Fabric, color = c(116, 102, 84), v = "TLK_OldWool" }
local CANVAS: Look = { m = M.Fabric, color = c(168, 152, 124), v = "TLK_Canvas" }
local CLAY: Look = { m = M.Concrete, color = c(140, 98, 70) }
local HAY: Look = { m = M.Grass, color = c(205, 196, 176), v = "TLK_Hay" }
local STRAW: Look = { m = M.SmoothPlastic, color = c(168, 144, 100) }
local PAGE: Look = { m = M.Plaster, color = c(188, 168, 128), v = "TLK_Parchment" }
local LEATHER: Look = { m = M.Leather, color = c(84, 58, 42) }
local INK: Look = { m = M.SmoothPlastic, color = c(40, 30, 24) }
local WAX: Look = { m = M.SmoothPlastic, color = c(196, 182, 148) }
local FLAME: Look = { m = M.Neon, color = c(255, 178, 92) }
local BRONZE: Look = { m = M.Metal, color = c(112, 84, 46) }
local PAINT: Look = { m = M.Wood, color = c(186, 168, 126), v = "TLK_OakBeam1" }
local SHINGLE: Look = { m = M.Wood, color = c(92, 82, 74), v = "TLK_OakBeam1" }
local EARTH: Look = { m = M.Ground, color = c(78, 67, 54) }
local RUSH: Look = { m = M.Grass, color = c(150, 136, 112), v = "TLK_Hay" }
local FAR: Look = { m = M.SmoothPlastic, color = c(30, 34, 42) }
local PEWTER: Look = { m = M.Metal, color = c(150, 146, 138), v = "TLK_OldIron" }

local ASSETS: { { id: number, stem: string, looks: { [string]: Look } } } = {
	{
		id = 123682888307723, stem = "Chapel",
		looks = {
			Chapel_Wall = { m = M.Plaster, color = c(150, 140, 122), v = "TLK_Daub" }, Chapel_Stone = STONE, Chapel_Dress = DRESSED,
			Chapel_Floor = { m = M.Slate, color = c(98, 94, 88) }, Chapel_Timber = OAK, Chapel_Boards = DARKOAK, Chapel_Shingle = SHINGLE,
			Chapel_Glass = { m = M.Neon, color = c(150, 92, 40) }, Chapel_Lead = { m = M.Metal, color = c(40, 40, 42) },
			Chapel_Door = UPRIGHT, Chapel_DoorIron = IRON,
			Altar_Stone = DRESSED, Altar_Cloth = CLOTH, Star_Bronze = { m = M.Metal, color = c(140, 106, 58) }, Star_Stone = DRESSED,
			Shrine_Bronze = { m = M.Metal, color = c(140, 106, 58) }, Shrine_Glass = { m = M.Glass, color = c(190, 200, 196), t = 0.72 }, Shrine_Wood = OAK, Shrine_Foot = DRESSED,
			Alms_Wood = OAK, Alms_Iron = IRON, Scales_Bronze = BRONZE, Bowl_Wood = OAK, Bowl_Dust = { m = M.Sand, color = c(186, 178, 160) },
			Corona_Iron = IRON, Corona_Wax = WAX, Kneeler_Wood = OAK,
		},
	},
	{
		id = 111611980893606, stem = "Camp",
		looks = {
			Well_Stone = STONE, Well_Wood = OAK, Well_Shingle = SHINGLE, Well_Rope = ROPE, Well_Dark = { m = M.SmoothPlastic, color = c(12, 14, 16) },
			Stall_Wood = GREYWOOD, Stall_Canvas = CANVAS, Bracket_Iron = IRON, Board_Wood = OAK, Plate_Wood = OAK,
			Mark_Anvil = PAINT, Mark_Mug = PAINT, Mark_Loaf = PAINT, Mark_Star = PAINT, Mark_Shield = PAINT,
			Mark_1 = PAINT, Mark_2 = PAINT, Mark_3 = PAINT, Mark_4 = PAINT, Guide_Wood = GREYWOOD,
			Saddle_Leather = LEATHER, Saddle_Wood = GREYWOOD, Saddle_Iron = IRON, Rail_Wood = GREYWOOD,
			LogSeat_1 = { m = M.Wood, color = c(112, 96, 82), v = "TLK_Bark" }, LogSeat_2 = { m = M.Wood, color = c(104, 90, 78), v = "TLK_Bark" },
			Tripod_Iron = IRON, Pot_Iron = { m = M.Metal, color = c(74, 70, 68), v = "TLK_OldIron" },
			Far_Castle = FAR, Far_Ridge_1 = FAR, Far_Ridge_2 = FAR,
		},
	},
	{
		id = 118694719078057, stem = "Props",
		looks = {
			Brazier_Iron = IRON, Brazier_Coal = { m = M.Slate, color = c(34, 30, 28) }, Tent_Canvas = CANVAS,
			Stake_A = GREYPOST, Tuft_A = RUSH, Tuft_B = RUSH, Wheel_Wood = GREYWOOD, Wheel_Iron = IRON, Rope_Coil = ROPE, Bucket_Wood = OAK, Bucket_Iron = IRON,
		},
	},
	{
		id = 130506544596097, stem = "Hall",
		looks = {
			Torch_Iron = IRON, Torch_Brand = { m = M.Wood, color = c(58, 46, 38), v = "TLK_OakBeam" }, Goblet = PEWTER, Plate = PEWTER,
			Jug = { m = M.Concrete, color = c(124, 90, 66) }, Candle_Wax = { m = M.SmoothPlastic, color = c(168, 152, 118) }, Candle_Iron = IRON, Chair_Wood = OAK,
		},
	},
	{
		id = 97218187263181, stem = "Yard",
		looks = {
			Dummy_Sack = { m = M.Fabric, color = c(150, 134, 110), v = "TLK_Burlap" }, Dummy_Rope = ROPE, Dummy_Straw = { m = M.Grass, color = c(236, 214, 166), v = "TLK_Hay" }, Dummy_Wood = UPRIGHT,
		},
	},
	{
		id = 87215916338969, stem = "Wards",
		looks = {
			Rack_Wood = OAK, Spear_Wood = GREYPOST, Spear_Iron = IRON, Wattle = { m = M.Wood, color = c(128, 108, 84), v = "TLK_Bark" }, Spade_Wood = UPRIGHT, Spade_Iron = IRON,
			Stone_1 = STONE, Stone_2 = STONE, Stone_3 = STONE, Stone_4 = STONE, Stone_5 = STONE, Mound_1 = EARTH, Mound_2 = EARTH, Mound_3 = EARTH,
			WCross_1_Wood = GREYWOOD, WCross_2_Wood = GREYWOOD, WCross_3_Wood = GREYWOOD, WCross_1_Rope = ROPE, WCross_2_Rope = ROPE, WCross_3_Rope = ROPE,
		},
	},
	{
		id = 103825904926810, stem = "Garth",
		looks = {
			Truss_Hay = HAY, Truss_Rope = ROPE, Barrow_Wood = OAK, Barrow_Iron = IRON, Lectern_Wood = OAK, Tome_Pages = PAGE, Tome_Cover = LEATHER, Tome_Ink = INK,
			Volume_Cover = LEATHER, Volume_Pages = PAGE, Candle_1_Wax = WAX, Candle_1_Wick = INK, Candle_2_Wax = WAX, Candle_2_Wick = INK, Candle_3_Wax = WAX, Candle_3_Wick = INK,
			Stick_Iron = IRON, Flame = FLAME, Straw_1 = STRAW, Straw_2 = STRAW, Straw_3 = STRAW,
		},
	},
	{
		id = 117159333563133, stem = "Vault",
		looks = {
			Chest_Wood = OAK, Chest_Iron = IRON, Chest_Linen = LINEN, ChestLid_Wood = OAK, ChestLid_Iron = IRON, Coins = { m = M.Metal, color = c(176, 134, 58) },
			Cask_Wood = UPRIGHT, Cask_Iron = IRON, Box_Wood = GREYWOOD, Jar_1_Clay = CLAY, Jar_1_Cloth = LINEN, Jar_1_Rope = ROPE, Jar_2_Clay = CLAY, Jar_2_Wood = GREYWOOD,
			Ham_Meat = { m = M.Leather, color = c(84, 57, 41) }, Ham_Bone = { m = M.Plaster, color = c(158, 146, 120) }, Ham_Rope = ROPE,
			Sack_Cloth = LINEN, Sack_Rope = ROPE, Loaf = { m = M.Sand, color = c(134, 96, 58) }, Blanket = WOOL, Rag_1 = WOOL,
			Table_Wood = OAK, Trestle_Wood = OAK, Bench_Wood = OAK, Bell_Bronze = BRONZE, BellClapper_Iron = IRON, BellHang_Iron = IRON,
			Hammer_Wood = UPRIGHT, Hammer_Iron = IRON, Letter_Page = { m = M.Plaster, color = c(206, 184, 140), v = "TLK_Parchment" }, Letter_Ink = INK,
		},
	},
}

type Piece = { p: MeshPart, own: CFrame }
local pieces: { [string]: Piece } = {}
for _, a in ASSETS do
	local raw = InsertService:LoadAsset(a.id)
	local function marker(name: string): Vector3
		return (raw:FindFirstChild(a.stem .. name, true) :: BasePart).Position
	end
	-- the frame the models were built in (the importer turns a glTF half a turn)
	local o = marker("_M0")
	local x = (marker("_MX") - o).Unit
	local y = marker("_MY") - o
	y = (y - x * y:Dot(x)).Unit
	local frame = CFrame.fromMatrix(o, x, y, x:Cross(y))
	for name, l in a.looks do
		local found = raw:FindFirstChild(name, true)
		local d = found and (if found:IsA("MeshPart") then found else found:FindFirstChildWhichIsA("MeshPart")) :: MeshPart?
		if not d then
			warn("LoadLobbyKit: " .. a.stem .. " has no " .. name)
			continue
		end
		local p = d:Clone()
		p:ClearAllChildren()
		p.Name = name
		p.TextureID = ""
		p.Material, p.MaterialVariant, p.Color, p.Transparency = l.m, l.v or "", l.color, l.t or 0
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		pieces[name] = { p = p, own = frame:ToObjectSpace(d.CFrame) }
	end
	raw:Destroy()
end

--==========================================================================
-- the things
--==========================================================================
local assets = ServerStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ServerStorage
local function shelf(name: string, fresh: boolean): Instance
	local s = assets:FindFirstChild(name)
	if s and fresh then
		s:Destroy()
		s = nil
	end
	if not s then
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = assets
		s = f
	end
	return s :: Instance
end
shelf("LobbySpare", false)
local kit = shelf("LobbyKit", true)

local AT = CFrame.new
local V = Vector3.new
local rad = math.rad

local function fire(at: Vector3, size: number, sparks: boolean, range: number?): Part
	local p = Instance.new("Part")
	p.Name = "FireCore"
	p.Size = V(size * 0.5, 0.2, size * 0.5)
	p.CFrame = AT(at)
	p.Transparency, p.Anchored = 1, true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	local f = Instance.new("ParticleEmitter")
	f.Name = "Flames"
	f.Texture = "rbxasset://textures/particles/fire_main.dds"
	f.Rate = 14 + 6 * size
	f.Lifetime = NumberRange.new(0.5, 1)
	f.Speed = NumberRange.new(1.5 * size, 3 * size)
	f.Acceleration = V(0, 3, 0)
	f.SpreadAngle = Vector2.new(10, 10)
	f.LightEmission, f.LightInfluence = 1, 0
	f.Rotation = NumberRange.new(0, 0)
	f.Color = ColorSequence.new(c(255, 170, 70), c(255, 90, 30))
	f.Size = NumberSequence.new(1.4 * size, 0.2)
	f.Transparency = NumberSequence.new(0.2, 1)
	f.Parent = p
	if sparks then
		local s = Instance.new("ParticleEmitter")
		s.Name = "Sparks"
		s.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		s.Rate = 3 * size
		s.Lifetime = NumberRange.new(1.5, 3)
		s.Speed = NumberRange.new(2, 5)
		s.Acceleration = V(0.5, 2, 0)
		s.SpreadAngle = Vector2.new(30, 30)
		s.LightEmission, s.LightInfluence = 1, 0
		s.Color = ColorSequence.new(c(255, 160, 60))
		s.Size = NumberSequence.new(0.12)
		s.Parent = p
	end
	if range then
		local a = Instance.new("Attachment")
		a.Name = "TLK_Flame"
		a.Position = V(0, 0.8 * size, 0)
		a.Parent = p
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows = range, 1.4, c(255, 178, 104), false
		l.Parent = a
	end
	return p
end

type Set = { { any } } -- { piece, where, colour? }
local function make(name: string, set: Set, solid: { { any } }?, more: ((Model) -> ())?): Model
	local m = Instance.new("Model")
	m.Name = name
	for _, s in set do
		local k = pieces[s[1]]
		if not k then
			warn("LoadLobbyKit: no piece " .. s[1])
			continue
		end
		local p = k.p:Clone()
		p.CFrame = (s[2] or CFrame.identity) * k.own
		if s[3] then
			p.Color = s[3]
		end
		-- small things throw no shadow of their own: a shadow is a second drawing
		p.CastShadow = math.max(p.Size.X, p.Size.Y, p.Size.Z) > 1.6 and p.Transparency < 0.5 and p.Material ~= M.Neon
		p.Parent = m
	end
	for _, b in solid or {} do
		local p = Instance.new("Part")
		p.Name = "Solid"
		p.Size, p.CFrame = b[1], b[2]
		p.Transparency, p.Anchored, p.CastShadow = 1, true, false
		p.CanQuery, p.CanTouch = true, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
	end
	if more then
		more(m)
	end
	m.WorldPivot = CFrame.identity
	m.Parent = kit
	return m
end

-- the well
make("Well", {
	{ "Well_Stone" }, { "Well_Wood" }, { "Well_Shingle" }, { "Well_Rope" }, { "Well_Dark" },
	{ "Bucket_Wood", AT(0.86, 2.62, 1.9) }, { "Bucket_Iron", AT(0.86, 2.62, 1.9) },
}, { { V(5.0, 3.2, 3.6), AT(0, 1.2, 0) }, { V(3.6, 3.2, 5.0), AT(0, 1.2, 0) }, { V(0.5, 7, 0.5), AT(2.12, 4, 0) }, { V(0.5, 7, 0.5), AT(-2.12, 4, 0) } })
-- the market stall, bare; what lies on it is put there by the dressing tool
make("Stall", { { "Stall_Wood" }, { "Stall_Canvas" } }, { { V(9.2, 3.3, 2.9), AT(0, 1.65, -0.8) }, { V(0.4, 8, 0.4), AT(4.3, 4, 2.1) }, { V(0.4, 8, 0.4), AT(-4.3, 4, 2.1) } })
for _, mark in { "Anvil", "Mug", "Loaf", "Star", "Shield" } do
	make("Sign " .. mark, { { "Bracket_Iron" }, { "Board_Wood" }, { "Mark_" .. mark } })
end
for i = 1, 4 do
	make("Plate " .. i, { { "Plate_Wood" }, { "Mark_" .. i } })
end
make("Guide Post", { { "Guide_Wood" } }, { { V(0.6, 8, 0.6), AT(0, 4, 0) } })
make("Saddle Rack", { { "Saddle_Leather" }, { "Saddle_Wood" }, { "Saddle_Iron" } }, { { V(1.9, 4, 3.0), AT(0, 2, 0) } })
make("Hitching Rail", { { "Rail_Wood" } }, { { V(7.2, 3.5, 0.5), AT(0, 1.75, 0) } })
make("Log Seat 1", { { "LogSeat_1" } }, { { V(5, 1.6, 1.2), AT(0, 0.8, 0) } })
make("Log Seat 2", { { "LogSeat_2" } }, { { V(5, 1.6, 1.2), AT(0, 0.8, 0) } })
make("Tripod", { { "Tripod_Iron" }, { "Pot_Iron", AT(0.16, 3.0, 0) } })
make("Far Castle", { { "Far_Castle" } })
make("Far Ridge 1", { { "Far_Ridge_1" } })
make("Far Ridge 2", { { "Far_Ridge_2" } })
-- light and fire
make("Torch Basket", { { "Brazier_Iron" }, { "Brazier_Coal" } }, { { V(1.8, 3.6, 1.8), AT(0, 1.8, 0) } }, function(m)
	local _, size = m:GetBoundingBox()
	fire(V(0, size.Y - 0.35, 0), 0.8, true, 13).Parent = m
end)
make("Torch Wall", { { "Torch_Iron" }, { "Torch_Brand" } }, nil, function(m)
	fire(V(0, 1.55, -1.72), 0.55, false, 13).Parent = m
end)
make("Tent", { { "Tent_Canvas" } })
make("Stake", { { "Stake_A" } })
make("Rushes 1", { { "Tuft_A" } })
make("Rushes 2", { { "Tuft_B" } })
make("Rope Coil", { { "Rope_Coil" } })
make("Bucket", { { "Bucket_Wood" }, { "Bucket_Iron" } })
make("Wheel", { { "Wheel_Wood" }, { "Wheel_Iron" } })
make("Straw Man", { { "Dummy_Sack" }, { "Dummy_Rope" }, { "Dummy_Straw" }, { "Dummy_Wood" } }, { { V(1.8, 6, 1.4), AT(0, 3, 0) } })
make("Spear Rack", { { "Rack_Wood" } }, { { V(5, 4, 1.4), AT(0, 2, 0) } })
make("Spear", { { "Spear_Wood" }, { "Spear_Iron" } })
make("Wattle", { { "Wattle" } })
make("Spade", { { "Spade_Wood" }, { "Spade_Iron" } })
make("Truss", { { "Truss_Hay" }, { "Truss_Rope" } }, { { V(3.6, 2.1, 2.2), AT(0, 1.05, 0) } })
make("Barrow", { { "Barrow_Wood" }, { "Barrow_Iron" } }, { { V(2, 2, 4), AT(0, 1, 0) } })
make("Lectern", { { "Lectern_Wood" }, { "Tome_Pages" }, { "Tome_Cover" }, { "Tome_Ink" } }, { { V(1.8, 4, 1.4), AT(0, 2, 0) } })
make("Volume", { { "Volume_Cover" }, { "Volume_Pages" } })
for i = 1, 3 do
	make("Candle " .. i, { { ("Candle_%d_Wax"):format(i) }, { ("Candle_%d_Wick"):format(i) } })
	make("Straw " .. i, { { "Straw_" .. i } })
end
make("Candlestick", { { "Stick_Iron" }, { "Candle_3_Wax" }, { "Candle_3_Wick" } })
make("Flame", { { "Flame" } })
make("Table Candle", { { "Candle_Wax" }, { "Candle_Iron" } })
make("Goblet", { { "Goblet" } })
make("Plate", { { "Plate" } })
make("Jug", { { "Jug" } })
make("Chair", { { "Chair_Wood" } })
-- stores
make("Cask", { { "Cask_Wood" }, { "Cask_Iron" } }, { { V(2.2, 3, 2.2), AT(0, 1.5, 0) } })
make("Box", { { "Box_Wood" } }, { { V(2.4, 2, 2), AT(0, 1, 0) } })
make("Jar 1", { { "Jar_1_Clay" }, { "Jar_1_Cloth" }, { "Jar_1_Rope" } })
make("Jar 2", { { "Jar_2_Clay" }, { "Jar_2_Wood" } })
make("Ham", { { "Ham_Meat" }, { "Ham_Bone" }, { "Ham_Rope" } })
make("Sack", { { "Sack_Cloth" }, { "Sack_Rope" } })
make("Loaf", { { "Loaf" } })
make("Blanket", { { "Blanket" } })
make("Small Table", { { "Table_Wood" } }, { { V(2.6, 2.5, 1.6), AT(0, 1.25, 0) } })
make("Trestle Table", { { "Trestle_Wood" } }, { { V(6, 3.3, 2.4), AT(0, 1.65, 0) } })
make("Bench", { { "Bench_Wood" } }, { { V(4, 1.6, 1), AT(0, 0.8, 0) } })
make("Chest", { { "Chest_Wood" }, { "Chest_Iron" }, { "Chest_Linen" }, { "ChestLid_Wood" }, { "ChestLid_Iron" } }, { { V(3.2, 2, 1.8), AT(0, 1, 0) } })
make("Bell", { { "Bell_Bronze" }, { "BellClapper_Iron" }, { "BellHang_Iron" } })
make("Hammer", { { "Hammer_Wood" }, { "Hammer_Iron" } })
make("Letter", { { "Letter_Page" }, { "Letter_Ink" } })
-- the graves beside it
for i = 1, 5 do
	make("Headstone " .. i, { { "Stone_" .. i } })
end
for i = 1, 3 do
	make("Grave Cross " .. i, { { ("WCross_%d_Wood"):format(i) }, { ("WCross_%d_Rope"):format(i) } })
	make("Grave " .. i, { { "Mound_" .. i } })
end
-- the chapel, by its own tool
make("Chapel Shell", {
	{ "Chapel_Wall" }, { "Chapel_Stone" }, { "Chapel_Dress" }, { "Chapel_Floor" }, { "Chapel_Timber" }, { "Chapel_Boards" }, { "Chapel_Shingle" },
	{ "Chapel_Glass" }, { "Chapel_Lead" }, { "Chapel_Door" }, { "Chapel_DoorIron" },
})
make("Altar", { { "Altar_Stone" }, { "Altar_Cloth" } }, { { V(6.4, 3.5, 2.7), AT(0, 1.75, 0) } })
make("Star", { { "Star_Bronze" }, { "Star_Stone" } })
make("Shrine", { { "Shrine_Foot" }, { "Shrine_Bronze", AT(0, 2.6, 0) }, { "Shrine_Glass", AT(0, 2.6, 0) }, { "Shrine_Wood", AT(0, 2.6, 0) } }, { { V(3.8, 4.4, 2.3), AT(0, 2.2, 0) } })
make("Alms Box", { { "Alms_Wood" }, { "Alms_Iron" } }, { { V(1.5, 3.5, 1.4), AT(0, 1.75, 0) } })
make("Scales", { { "Scales_Bronze" } })
make("Bowl", { { "Bowl_Wood" }, { "Bowl_Dust" } })
make("Corona", { { "Corona_Iron" }, { "Corona_Wax" } })
make("Kneeler", { { "Kneeler_Wood" } }, { { V(4.8, 1.6, 1), AT(0, 0.8, 0) } })

--==========================================================================
-- the people, and what is borrowed ready made
--==========================================================================
local pack = InsertService:LoadAsset(108970090048129)
local inside = pack:FindFirstChild("LobbyPack", true) or pack
for from, to in { Folk = "LobbyFolk", Props = "LobbyProps", Arms = "LobbyArms" } do
	local s = shelf(to, true)
	local src = inside:FindFirstChild(from, true)
	assert(src, "LoadLobbyKit: the pack has no " .. from)
	for _, m in src:GetChildren() do
		m.Parent = s
	end
end
pack:Destroy()

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local lines = {}
for _, m in kit:GetChildren() do
	local cf, size = (m :: Model):GetBoundingBox()
	table.insert(lines, ("%s %.1f x %.1f x %.1f  y%.1f..%.1f z%.1f..%.1f"):format(m.Name, size.X, size.Y, size.Z, cf.Y - size.Y / 2, cf.Y + size.Y / 2, cf.Z - size.Z / 2, cf.Z + size.Z / 2))
end
for _, m in (assets :: any).LobbyProps:GetChildren() do
	local cf, size = (m :: Model):GetBoundingBox()
	local at = (m :: Model):GetPivot():ToObjectSpace(cf)
	table.insert(lines, ("prop %s %.1f x %.1f x %.1f  middle from pivot %.1f %.1f %.1f"):format(m.Name, size.X, size.Y, size.Z, at.X, at.Y, at.Z))
end
table.sort(lines)
return function()
	return table.concat(lines, "\n")
end
