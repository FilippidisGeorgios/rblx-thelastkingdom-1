--!strict
--[[
	UnderWater (2026-12-30)
	Your eyes and ears under the black water of the Drowned Yards (docs/systems/DrownedYards.md): nothing is seen but what is
	near, everything runs into everything, and what sounds above sounds far off. Whoever falls in is under for half a second;
	that half second is to be the worst place of the whole lake.

	    UnderWater.set(share)        0: above it .. 1: under it. Said at every picture; it goes there quickly by itself
	    UnderWater.now()             how much of it is shown

	The dark at the end of sight is a profile of configs/LightZones ("Under"), put on by Controllers/LightZoneController.over.
	It takes nothing from anybody: no key, no view, no time.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.UnderWater
]]

local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local UnderWater = {}

local IN, OUT = 22, 5.5 -- how quickly it closes over you, and goes off again
local MUFFLED = { "TLK_Effects", "TLK_Ambience", "TLK_Place" }

local shown = 0
local want = 0
local tint: ColorCorrectionEffect? = nil
local blur: BlurEffect? = nil
local ears: { EqualizerSoundEffect } = {}

local function made()
	if tint and tint.Parent then
		return
	end
	local t = Instance.new("ColorCorrectionEffect")
	t.Name = "TLK_UnderTint"
	t.Enabled = false
	t.Parent = Lighting
	tint = t
	local b = Instance.new("BlurEffect")
	b.Name = "TLK_UnderBlur"
	b.Enabled = false
	b.Size = 0
	b.Parent = Lighting
	blur = b
	for _, e in ears do
		e:Destroy()
	end
	table.clear(ears)
	for _, name in MUFFLED do
		local group = SoundService:FindFirstChild(name)
		if group and group:IsA("SoundGroup") then
			local e = Instance.new("EqualizerSoundEffect")
			e.Name = "TLK_Under"
			e.Enabled = false
			e.Parent = group
			table.insert(ears, e)
		end
	end
end

function UnderWater.now(): number
	return shown
end

function UnderWater.set(share: number, dt: number)
	want = math.clamp(share, 0, 1)
	if want == 0 and shown == 0 then
		return
	end
	made()
	shown += (want - shown) * (1 - math.exp(-(if want > shown then IN else OUT) * dt))
	if want == 0 and shown < 0.01 then
		shown = 0
	end
	local on = shown > 0
	local t, b = tint, blur
	if t then
		t.Enabled = on
		t.Brightness = -0.1 * shown
		t.Contrast = 0.12 * shown
		t.Saturation = -0.45 * shown
		t.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(104, 138, 150), shown)
	end
	if b then
		b.Enabled = on
		b.Size = 11 * shown
	end
	for _, e in ears do
		e.Enabled = on
		e.HighGain = -46 * shown
		e.MidGain = -17 * shown
		e.LowGain = 4 * shown
	end
end

return UnderWater
