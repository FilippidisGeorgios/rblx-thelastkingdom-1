--!strict
--[[
	LanternLight.spec
	The lantern as the developer asked for it on 2026-12-28: it reaches 2/5 of what it did, the light of many lanterns does not
	add up, and the dark ends the sight of every player at the same distance, whatever picture quality they chose.

	Location: TestService.Tests.LanternLight.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LanternLight = require(ReplicatedStorage.Shared.LanternLight)
local Cfg: any = require(ReplicatedStorage.Config.Catacombs)
local Zones: any = require(ReplicatedStorage.Config.LightZones)

local L = Cfg.Lantern
local EYE = Vector3.new(0, 5, 0)

local function sum(list: { number }): number
	local n = 0
	for _, v in list do
		n += v
	end
	return n
end

return function(t: any)
	t.test("the lantern reaches two fifths of what it did, and does not reach the next passage", function()
		assert(math.abs(L.Range / 23.6 - 2 / 5) < 0.01, "reaches " .. L.Range)
		-- from the middle of a passage to the nearest earth of the one beside it
		assert(L.Range < Cfg.Layout.Pitch - Cfg.Layout.HalfWidth, "it would glow through the earth where no shadow is drawn")
		assert(L.Range > Cfg.Layout.HalfWidth + 2, "both walls of a passage are still seen")
	end)

	t.test("one friend gives a share; many share one amount; those far off do not count", function()
		local one = LanternLight.shares(EYE, { Vector3.new(6, 5, 0) }, L.Others)
		assert(#one == 1 and one[1] == math.min(L.Others.Share, L.Others.Sum), "one friend")
		local many = {}
		for i = 1, 7 do
			table.insert(many, Vector3.new(i, 5, 2))
		end
		local shares = LanternLight.shares(EYE, many, L.Others)
		assert(sum(shares) <= L.Others.Sum + 1e-6, "seven friends give " .. sum(shares))
		for _, s in shares do
			assert(s > 0, "each is still a light")
		end
		table.insert(many, Vector3.new(400, 5, 0))
		local with = LanternLight.shares(EYE, many, L.Others)
		assert(with[1] == shares[1] and with[8] == L.Others.Share, "one far off takes nothing from the near ones")
		assert(#LanternLight.shares(EYE, {}, L.Others) == 0)
	end)

	t.test("eight together are hardly brighter than two", function()
		assert(1 + L.Others.Sum <= 1.75 * (1 + L.Others.Share))
		assert(L.Others.Reach <= 1 and L.Others.Share <= 0.6)
	end)

	t.test("below the ground sight ends in the dark, at the same place for everybody", function()
		local fog = Zones.Profiles.Catacombs.Fog
		assert(fog, "no dark at the end of sight")
		assert(fog.Start >= L.Range * 0.7, "it would dim what your own lantern lights")
		assert(fog.End > L.Range * 2 and fog.End <= Cfg.Layout.Pitch * 2.5, "two cells and no more")
		assert(fog.Color.R + fog.Color.G + fog.Color.B < 0.03, "black")
	end)
end
