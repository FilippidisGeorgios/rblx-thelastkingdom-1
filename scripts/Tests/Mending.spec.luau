--!strict
--[[
	Mending.spec
	Validates life coming back by itself (Domain/Mending, configs/Combat.Mend) against the developer's own figures: nothing for
	four seconds after a blow; then 3% every two seconds on the easy mode and 1% on the hard one; a new blow stops it at once.

	Location: TestService.Tests.Mending.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Config = require(ReplicatedStorage.Shared.Config)
local Mending = require(ServerScriptService.Server.Domain.Mending)

return function(t: any)
	local rules = Config.get("Combat").Mend

	-- what comes back in all between `from` and `to`, asked every `step` seconds
	local function given(state: any, from: number, to: number, mode: string?, step: number): number
		local sum = 0
		for i = 1, math.floor((to - from) / step + 0.5) do
			sum += Mending.due(state, from + i * step, rules, mode)
		end
		return sum
	end

	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-6
	end

	t.test("nothing for four seconds after a blow", function()
		local state = Mending.new(100)
		assert(given(state, 100, 104, "Normal", 0.25) == 0, "not yet")
		assert(given(state, 104, 104.4, "Normal", 0.1) == 0, "and the first piece takes its time")
	end)

	t.test("then 3% every two seconds on the easy mode, 1% on the hard one", function()
		assert(near(given(Mending.new(0), 0, 6, "Normal", 0.25), 0.03), "3% after six seconds")
		assert(near(given(Mending.new(0), 0, 14, "Normal", 0.25), 0.15), "15% after fourteen")
		assert(near(given(Mending.new(0), 0, 6, "Hard", 0.25), 0.01), "1% on the hard mode")
		assert(near(given(Mending.new(0), 0, 204, "Hard", 0.25), 1), "a whole life in two hundred seconds")
	end)

	t.test("it does not matter how often it is asked", function()
		for _, step in { 0.05, 0.25, 0.5, 1 } do
			assert(near(given(Mending.new(0), 0, 24, "Normal", step), 0.3), "asked every " .. step)
		end
	end)

	t.test("a new blow stops it, and the four seconds begin again", function()
		local state = Mending.new(0)
		given(state, 0, 8, "Normal", 0.25)
		Mending.fight(state, 8)
		assert(given(state, 8, 12, "Normal", 0.25) == 0, "nothing while it waits")
		assert(near(given(state, 12, 14, "Normal", 0.25), 0.03), "and then as before")
	end)

	t.test("nothing is saved up", function()
		local state = Mending.new(0)
		local first = Mending.due(state, 500, rules, "Normal")
		assert(near(first, 0.03), "one share at the most: " .. first)
		assert(Mending.due(state, 500.1, rules, "Normal") == 0, "and the next one waits")
	end)

	t.test("a mode nobody knows is the easy one", function()
		assert(near(given(Mending.new(0), 0, 6, nil, 0.25), 0.03), "before the run has a mode")
		assert(near(given(Mending.new(0), 0, 6, "Nightmare", 0.25), 0.03), "or has another")
	end)

	t.test("the figures are the developer's", function()
		assert(rules.After == 4 and rules.Every == 2 and rules.Share.Normal == 0.03 and rules.Share.Hard == 0.01, "4 s, 2 s, 3%, 1%")
	end)
end
