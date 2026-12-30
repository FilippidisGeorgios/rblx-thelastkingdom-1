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

local function sum(list: { number }): number
	local n = 0
	for _, v in list do
		n += v
	end
	return n
end

-- how much light all of them give at one point, in lanterns (a light falls off evenly to nothing at its end)
local function lightAt(p: Vector3, at: { Vector3 }, shares: { number }): number
	local n = 0
	for i, flame in at do
		n += shares[i] * math.max(0, 1 - (flame - p).Magnitude / (L.Range * L.Others.Reach))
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

	t.test("one friend gives a share; those that stand together share one amount", function()
		local one = LanternLight.shares({ Vector3.new(6, 5, 0) }, L.Others)
		assert(#one == 1 and one[1] == math.min(L.Others.Share, L.Others.Sum), "one friend")
		assert(#LanternLight.shares({}, L.Others) == 0)

		local crowd = {}
		for i = 1, 7 do
			table.insert(crowd, Vector3.new(i % 3, 5, i % 2)) -- shoulder to shoulder
		end
		local shares = LanternLight.shares(crowd, L.Others)
		assert(sum(shares) <= L.Others.Sum * 1.25, "seven friends in one room give " .. sum(shares))
		for _, s in shares do
			assert(s > 0, "each is still a light")
		end
	end)

	t.test("friends behind the earth take nothing from the one beside you", function()
		local at = { Vector3.new(4, 5, 0) }
		for i = 1, 6 do
			table.insert(at, Vector3.new(60 + i, 5, 0))
		end
		local shares = LanternLight.shares(at, L.Others)
		assert(shares[1] == math.min(L.Others.Share, L.Others.Sum), "he gives " .. shares[1])
		assert(shares[2] < shares[1], "and those who crowd over there share")
	end)

	t.test("however they stand, no place is ever lit by more than one lantern besides your own", function()
		local random = Random.new(7)
		for _ = 1, 300 do
			local at = {}
			local wide = random:NextNumber(1, 30)
			for i = 1, 7 do
				at[i] = Vector3.new(random:NextNumber(-wide, wide), 5, random:NextNumber(-4, 4))
			end
			local shares = LanternLight.shares(at, L.Others)
			for _ = 1, 20 do
				local p = Vector3.new(random:NextNumber(-wide, wide), random:NextNumber(2, 8), random:NextNumber(-4, 4))
				local got = lightAt(p, at, shares)
				assert(got <= 1.05, ("%.2f lanterns at one place"):format(got))
			end
		end
	end)

	t.test("whoever looks over a friend's shoulder sees by that friend's lantern", function()
		local at = { Vector3.new(0, 5, 0), Vector3.new(1, 5, 0), Vector3.new(2, 5, 0) }
		local shares = LanternLight.shares(at, L.Others, 2)
		assert(shares[2] == 1, "the friend's own is whole")
		assert(shares[1] <= L.Others.Share and shares[3] <= L.Others.Share, "the others are not")
	end)

	t.test("eight together are hardly brighter than two", function()
		assert(1 + L.Others.Sum <= 1.75 * (1 + L.Others.Share))
		assert(L.Others.Reach <= 1 and L.Others.Share <= 0.6)
	end)

	t.test("below the ground sight ends in the dark, at the same place for everybody", function()
		local fog = Zones.Profiles.Catacombs.Fog
		assert(fog, "no dark at the end of sight")
		assert(fog.Start >= L.Range * 0.7, "it would dim what your own lantern lights")
		assert(fog.End > L.Range * 2 and fog.End <= Cfg.Layout.Pitch * 1.5, "one cell and a half and no more")
		assert(fog.Color.R + fog.Color.G + fog.Color.B < 0.03, "black")
	end)

	t.test("the dark is the passages and both stairs, and not the yard above them", function()
		local x = Cfg.Layout.X0 + 3 * Cfg.Layout.Pitch
		local z = Cfg.Layout.ZTop - 3 * Cfg.Layout.Pitch
		assert(Cfg.isDark(Vector3.new(x, Cfg.Layout.FloorY + 3, z)), "a passage")
		for name, stair in Cfg.Stairs do
			assert(Cfg.isDark(Vector3.new(stair.X, -3, stair.Z)), name .. ": the first turn of the stair")
			assert(Cfg.isDark(Vector3.new(stair.X, stair.Bottom + 3, stair.Z)), name .. ": its foot")
			assert(not Cfg.isDark(Vector3.new(stair.X, stair.Top + 3, stair.Z)), name .. ": the yard above it")
		end
		assert(not Cfg.isDark(Vector3.new(x, 5, z)), "the hill")
	end)

	t.test("he is seen before he touches you, however the flame shrinks", function()
		local dread, doctor = Cfg.Dread, Cfg.Doctor
		local least = math.max(L.Least, L.Range * (1 - dread.Shrink) * 0.75)
		assert(least > doctor.KillReach * 2, ("the light ends %.1f studs from you"):format(least))
		-- the light of his own: a grey shape for a second before the touch, at the pace he walks his round
		local fog = Zones.Profiles.Catacombs.Fog
		local seenAt = fog.Start + (fog.End - fog.Start) * 0.5
		assert((seenAt - doctor.KillReach) / doctor.Speeds.Prowl > 1, "no time to be afraid")
		assert(doctor.Glow.Brightness < L.Brightness / 2 and doctor.Glow.Range < L.Range, "he is no lamp")
	end)
end
