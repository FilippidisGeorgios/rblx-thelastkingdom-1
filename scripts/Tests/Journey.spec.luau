--!strict
--[[
	Journey.spec
	How far somebody has come, where a party may begin, and what a forged request gets.

	Location: TestService.Tests.Journey.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Journey = require(ServerScriptService.Server.Domain.Journey)
local ProfileSchema = require(ServerScriptService.Server.Domain.ProfileSchema)
local Places: any = require(ReplicatedStorage.Config.Places)
local Castle: any = require(ReplicatedStorage.Config.Castle)

return function(t: any)
	t.test("the farthest camp is kept, and never goes back", function()
		local r = Journey.new()
		assert(r.far == 0)
		assert(Journey.reach(r, 3) and r.far == 3, "farther than ever")
		assert(not Journey.reach(r, 1) and r.far == 3, "a nearer one changes nothing")
		assert(not Journey.reach(r, 3), "nor the same one")
	end)

	t.test("one may begin at every camp up to the farthest, the road first", function()
		assert(#Journey.choices(Places.List, 0) == 1 and Journey.choices(Places.List, 0)[1].after == 0, "a new player has the road")
		local some = Journey.choices(Places.List, 4)
		assert(#some == 4 and some[4].id == "pit", ("four places, to the pit: %d"):format(#some))
		assert(#Journey.choices(Places.List, 99) == #Places.List)
	end)

	t.test("nothing that is asked for is believed", function()
		local list = Places.List
		assert(Journey.begin(list, 5, 5) == 5)
		assert(Journey.begin(list, 8, 3) == 3, "not farther than they have come")
		assert(Journey.begin(list, 2, 8) == 1, "there is no camp in the middle of the lake: the one before it")
		for _, bad in { "5", -1, 0 / 0, true, {}, math.huge * 0 } :: { any } do
			assert(Journey.begin(list, bad, 8) == 0, "the road for " .. tostring(bad))
		end
		assert(Journey.begin(list, nil, 8) == 0)
		assert(Journey.begin(list, math.huge, 6) == 6)
		assert(Journey.placeAt(list, 3).id == "catacombs" and Journey.placeAt(list, 2) == nil)
	end)

	t.test("the places are the castle's: every camp stands in a gate that is there, in order", function()
		local last = -1
		for i, place in Places.List do
			assert(place.after > last, place.id .. ": in order")
			last = place.after
			assert(place.area > place.after, place.id .. ": its area lies behind its camp")
			assert(place.after == 0 or not Castle.Open[place.after], place.id .. ": a camp needs a gate")
			assert(Castle.Joined[place.area] == nil, place.id .. ": the first number of a joined place")
			assert(i > 1 or place.after == 0, "the first begins on the road")
		end
	end)

	t.test("a profile from before it, or a spoilt one, is made whole", function()
		local p = ProfileSchema.default()
		assert(p.journey.far == 0)
		local old: any = ProfileSchema.default()
		old.version, old.journey = 10, nil
		assert(ProfileSchema.migrate(old).journey.far == 0)
		old.journey = { far = "seven" }
		assert(ProfileSchema.migrate(old).journey.far == 0)
		old.journey = { far = 6 }
		assert(ProfileSchema.migrate(old).journey.far == 6)
	end)
end
