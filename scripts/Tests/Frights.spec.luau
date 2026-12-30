--!strict
--[[
	Frights.spec
	The first frights (Shared/Fear/Frights), each played in a made-up passage (Tests/FrightStage) with the rules that hold for all of
	them: it ends, everything is put back, whenever it is broken off; the light and the sounds stay within their limits. And what
	each is there for: that the skull is there, that one step too many comes only when they stand still.

	Location: TestService.Tests.Frights.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Frights = ReplicatedStorage.Shared.Fear.Frights
local Stage = require(script.Parent.FrightStage)

local LightsOut = require(Frights.LightsOut)
local Nothing = require(Frights.Nothing)
local Steps = require(Frights.Steps)

local CFG = Config.get("Frights")

return function(t: any)
	t.test("the numbers: every kind is whole, and every sound of the small ones is there", function()
		local sizes = { small = true, mid = true, big = true }
		for area, def in CFG.Areas do
			for name, kind in def.Kinds do
				local at = area .. "." .. name
				assert(sizes[kind.size], at .. ": what size is " .. tostring(kind.size))
				assert(type(kind.weight) == "number", at)
				assert(kind.weight > 0 or kind.Chance or kind.Card or kind.Told or not kind.Module, at .. ": nobody ever asks for it")
				assert(kind.Module or kind.weight == 0, at .. ": what does it do?")
				if kind.Module == "Nothing" then
					for _, row in kind.With do
						assert(not row.say or CFG.Sounds[row.say], at .. ": no sound " .. tostring(row.say))
					end
				end
			end
		end
	end)

	t.test("no sound is louder than a fright may be, and a loud clip says so", function()
		for name, row in CFG.Sounds do
			assert(row.Id or row.Ids, name)
			assert(row.Volume > 0 and row.Volume <= 1, name)
			if row.Peak then
				assert(row.Volume * row.Peak <= 0.601, name .. ": " .. row.Volume * row.Peak)
			end
		end
	end)

	t.test("the small nothings, all of them", function()
		for area, def in CFG.Areas do
			for name, kind in def.Kinds do
				if kind.Module == "Nothing" then
					for seed = 1, 5 do
						local function make(calm: boolean): (any, any)
							local s = Stage.new({ area = area, seed = seed, calm = calm, rows = kind.With })
							return s, Nothing.begin(s.w)
						end
						Stage.rules(name, make, nil, 4)
					end
				end
			end
		end
	end)

	t.test("no small sound comes from where the hunter is", function()
		local step = CFG.Areas.tombs.Kinds.step
		local heard = 0
		for seed = 1, 60 do
			local s = Stage.new({ seed = seed, rows = step.With })
			-- he is right behind them, down the passage
			s.hunterAt, s.hunterFar = s.feet + Vector3.new(0, 3, 70), 85
			local reel = Nothing.begin(s.w)
			if reel then
				Stage.run(s, reel, 4)
			end
			heard += if s.said.BareStep then 1 else 0
			Stage.close(s)
		end
		assert(heard == 0, heard .. " steps out of his own passage")
	end)

	t.test("the light goes out, and the skull is there: every ending of it", function()
		for seen = 0, 3 do
			local s: any
			local function make(calm: boolean): (any, any)
				s = Stage.new({ seen = seen, seed = 3 + seen, calm = calm, walk = 10 })
				return s, LightsOut.begin(s.w)
			end
			Stage.rules("LightsOut " .. seen, make, nil, 9)
			-- and what each is
			local one = Stage.new({ seen = seen, seed = 4 })
			local reel = LightsOut.begin(one.w)
			local dark, closest = false, math.huge
			Stage.run(one, reel, 9, function(x)
				dark = dark or x.w.dark.share() < 0.05
				closest = math.min(closest, x.nearest)
			end)
			assert(dark, "it never was dark")
			assert(one.said.Breath, "no breath")
			if seen == 0 or seen == 3 then
				assert(closest < 2.3 and one.said.Cry and one.jolts == 1, "no skull")
			else
				assert(closest > 5 and not one.said.Cry, "this time nobody is near")
			end
			Stage.close(one)
		end
	end)

	t.test("one step too many: it comes when they stand still, not before", function()
		for seen = 0, 3 do
			local function make(calm: boolean): (any, any)
				local s = Stage.new({ seen = seen, seed = 5, calm = calm, walk = 12, hollows = { { Vector3.new(-4, -70, 40), Vector3.new(4, -60, -200) } } })
				return s, Steps.begin(s.w)
			end
			Stage.rules("Steps " .. seen, make, function(s: any, at: number)
				s.walk = if at < 4 then 12 else 0
			end, 12)
			local s, reel = make(false)
			local stopped, after = 0, 0
			Stage.run(s, reel, 12, function(x, at)
				if at >= 4 and x.walk > 0 then
					x.walk = 0
					stopped = #x.all
				end
			end)
			after = #s.all - stopped
			assert(stopped >= 5, "too few steps behind them: " .. stopped)
			assert(after == ({ 1, 2, 9, 9 })[seen + 1], ("%d more after they stood still, the %d. time"):format(after, seen + 1))
			Stage.close(s)
		end
	end)

	t.test("one step too many: whoever turns round finds nobody, and it is over", function()
		local s = Stage.new({ seed = 5, walk = 12, hollows = { { Vector3.new(-4, -70, 90), Vector3.new(4, -60, -90) } } })
		local reel = Steps.begin(s.w)
		local n = 0
		local over = Stage.run(s, reel, 12, function(x, at)
			if at >= 3 then
				x.look = Vector3.new(0, 0, 1)
				n = if n == 0 then #x.all else n
			end
		end)
		assert(over < 4.5 and #s.all <= n + 1, "it went on for " .. over)
		Stage.close(s)
	end)
end
