--!strict
--[[
	Rumble
	What the hands feel (2026-12-30): the shake of a phone or of a gamepad, for a blow taken, a blade that rings on stone, a
	shield that is struck, and for every beat of the heart while something hunts you. Most players hold a phone, many with
	the sound off: this reaches them where a sound does not.

	    Rumble.play("hurt")          -- a row of configs/HitFeel.Rumble
	    Rumble.play("heart", 0.4)    -- the same, at two fifths of its strength

	A device that cannot shake stays still by itself, and how strong it is in all is the player's own setting in Roblox
	("Haptics"). One thing of each name is made and played again, so a crowd of blows does not leave a crowd of instances.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.Rumble (a library: it creates nothing until asked).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local Rumble = {}

type Made = { effect: HapticEffect, strength: number }

local made: { [string]: Made } = {}

-- `keys` ({ milliseconds, 0..1 }) at `strength`, as the engine wants them
local function wave(keys: { { number } }, strength: number): { FloatCurveKey }
	local out: { FloatCurveKey } = {}
	for i, key in keys do
		out[i] = FloatCurveKey.new(key[1], math.clamp(key[2] * strength, 0, 1), Enum.KeyInterpolationMode.Linear)
	end
	return out
end

function Rumble.play(name: string, share: number?)
	local keys = Config.get("HitFeel").Rumble[name]
	local strength = math.clamp(share or 1, 0, 1)
	if not keys or strength < 0.03 then
		return
	end
	-- (an effect of the picture must never stop the game: a device without haptics may refuse any of this)
	pcall(function()
		local have: Made? = made[name]
		if have and not have.effect.Parent then
			have = nil
		end
		local it: Made
		if have then
			it = have
		else
			local effect = Instance.new("HapticEffect")
			effect.Name = "Rumble_" .. name
			effect.Type = Enum.HapticEffectType.Custom
			effect.Parent = Workspace
			it = { effect = effect, strength = -1 }
			made[name] = it
		end
		if math.abs(it.strength - strength) > 0.04 then
			it.strength = strength
			it.effect:SetWaveformKeys(wave(keys, strength))
		end
		it.effect:Play()
	end)
end

return Rumble
