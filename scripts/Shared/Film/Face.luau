--!strict
--[[
	Face (2026-12-28)
	What the people of our films feel, on their faces (docs/systems/Films.md). A look is a handful of the engine's FaceControls;
	a face goes from one look to another in its own time, blinks by itself, and its eyes go where they are told.

	A body whose head cannot move (a helmet, a face of stone) is simply left as it is: everything here is asked first.

	Location: ReplicatedStorage.Shared.Film.Face
]]

local Face = {}

export type Look = { [string]: number }

-- both sides of a face at once
local PAIR = {
	Smile = "LipCornerPuller", Cheeks = "CheekRaiser", Sad = "LipCornerDown", Inner = "InnerBrowRaiser", Outer = "OuterBrowRaiser",
	Lower = "BrowLowerer", Shut = "EyeClosed", Wide = "EyeUpperLidRaiser", Dimple = "Dimpler", Stretch = "LipStretcher",
	Upper = "UpperLipRaiser", Under = "LowerLipDepressor",
}

--[[
	The looks. Small numbers: a real face hardly moves, and these stand close to the lens.
]]
Face.LOOKS = {
	calm = {},
	smile = { Smile = 0.5, Cheeks = 0.35, Shut = 0.08 },
	glad = { Smile = 0.85, Cheeks = 0.75, Outer = 0.2, JawDrop = 0.1, Shut = 0.12 },
	laugh = { Smile = 1, Cheeks = 0.9, Outer = 0.35, JawDrop = 0.35, Shut = 0.25 },
	tender = { Smile = 0.32, Cheeks = 0.25, Inner = 0.35, Shut = 0.3 },
	awe = { Inner = 0.55, Outer = 0.6, Wide = 0.55, JawDrop = 0.22 },
	worry = { Inner = 0.75, Corrugator = 0.5, LipPresser = 0.35, Sad = 0.15 },
	sad = { Inner = 0.95, Sad = 0.6, ChinRaiser = 0.45, Shut = 0.22, Corrugator = 0.25 },
	brave = { Inner = 0.55, Smile = 0.28, LipPresser = 0.4, ChinRaiser = 0.35, Shut = 0.1 }, -- smiles so that the child will not be afraid
	grave = { Lower = 0.4, Corrugator = 0.4, LipPresser = 0.4 },
	pain = { Lower = 0.6, Corrugator = 0.6, Cheeks = 0.5, Stretch = 0.4, Shut = 0.45, Inner = 0.4 },
	closed = { Shut = 1, Inner = 0.2 },
	asleep = { Shut = 1, Smile = 0.1 },
	weep = { Inner = 1, Sad = 0.75, ChinRaiser = 0.7, Shut = 0.55, Corrugator = 0.45, Cheeks = 0.25 },
} :: { [string]: Look }

-- the plain names of the engine, written out once
local function spell(look: Look): Look
	local out: Look = {}
	for name, v in look do
		local both = (PAIR :: { [string]: string })[name]
		if both then
			out["Left" .. both], out["Right" .. both] = v, v
		else
			out[name] = v
		end
	end
	return out
end
local spelled: { [string]: Look } = {}
for name, look in Face.LOOKS do
	spelled[name] = spell(look)
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function blend(a: Look, b: Look, k: number): Look
	local out: Look = {}
	for name, v in a do
		out[name] = v * (1 - k)
	end
	for name, v in b do
		out[name] = (out[name] or 0) + v * k
	end
	return out
end

--[[
	keys { { at, look, over } }: at `at` the face begins to change into `look`, and is there `over` seconds later (0.7 when it
	is not said).
]]
function Face.at(keys: { { any } }, t: number): Look
	local now = spelled[keys[1][2]] or {}
	for i = 2, #keys do
		local k = keys[i]
		if t <= k[1] then
			break
		end
		now = blend(now, spelled[k[2]] or {}, smooth((t - k[1]) / (k[3] or 0.7)))
	end
	return now
end

-- 0 open .. 1 shut: a blink every few seconds, never on the same beat, now and then a double one.
function Face.blink(t: number, seed: number): number
	local span = 3.3
	local turn = math.floor(t / span)
	local function dice(n: number): number
		return (math.sin((turn + n) * 12.9898 + seed * 78.233) * 43758.5453) % 1
	end
	local into = t - turn * span
	local function lid(at: number): number
		local d = math.abs(into - at)
		return if d < 0.09 then 1 - (d / 0.09) ^ 2 else 0
	end
	local at = 0.4 + dice(0) * 2.3
	return math.max(lid(at), if dice(5) > 0.72 then lid(at + 0.26) else 0)
end

-- The face of a head, or nil.
function Face.of(model: Instance): FaceControls?
	local head = model:FindFirstChild("Head")
	return if head then head:FindFirstChildOfClass("FaceControls") else nil
end

local EYES = { "EyesLookLeft", "EyesLookRight", "EyesLookUp", "EyesLookDown" }
local names: { [string]: boolean } = {}
for _, look in spelled do
	for name in look do
		names[name] = true
	end
end
names.LeftEyeClosed, names.RightEyeClosed = true, true

--[[
	Writes a face. `eyes`: where they look, from the middle: x to their left (+) .. right (-), y up .. down, -1..1.
	`speak`: 0..1, how much the mouth is talking or humming now.
]]
function Face.write(face: FaceControls, look: Look, t: number, seed: number, eyes: Vector2?, speak: number?)
	local f = face :: any
	local shut = Face.blink(t, seed)
	local talk = speak or 0
	for name in names do
		local v = look[name] or 0
		if name == "LeftEyeClosed" or name == "RightEyeClosed" then
			v = math.max(v, shut)
		elseif talk > 0 and name == "JawDrop" then
			v += talk * 0.3 * math.max(0, 0.45 + math.noise(t * 4.2, seed) * 1.3)
		end
		v = math.clamp(v, 0, 1)
		if math.abs(f[name] - v) > 0.004 then
			f[name] = v
		end
	end
	-- eyes are never still: small jumps, a third of a second apart
	local e = eyes or Vector2.zero
	local jump = math.floor(t * 2.7)
	local x = e.X + 0.09 * math.noise(jump * 3.1, seed + 40)
	local y = e.Y + 0.06 * math.noise(jump * 2.3, seed + 60)
	local want = { math.max(0, x), math.max(0, -x), math.max(0, y), math.max(0, -y) }
	for i, name in EYES do
		f[name] = math.clamp(want[i], 0, 1)
	end
end

return Face
