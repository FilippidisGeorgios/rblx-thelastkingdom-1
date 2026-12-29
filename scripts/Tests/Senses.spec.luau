--!strict
--[[
	Senses.spec
	Validates what a blow and a fear look like (Shared/Senses): which edge a blow reddens, that it comes at once and is gone in
	three to five seconds, that a crowd of blows never fills the picture, and that a heart beats twice and quickens as the
	hunter comes near.

	Location: TestService.Tests.Senses.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Senses = require(ReplicatedStorage.Shared.Senses)

return function(t: any)
	local rules = Config.get("HitFeel").Hurt.Edge

	local function near(a: number, b: number, by: number?): boolean
		return math.abs(a - b) <= (by or 1e-3)
	end

	t.test("a blow from the left reddens the left edge, from behind the bottom one", function()
		local top, right, bottom, left = Senses.sides(Vector3.new(-1, 0, 0))
		assert(left == 1 and right == 0 and near(top, 0) and near(bottom, 0), "from the left")
		top, right, bottom, left = Senses.sides(Vector3.new(0, 0, 4))
		assert(bottom == 1 and top == 0 and left == 0 and right == 0, "from behind (+Z is behind the eyes)")
		top, right, bottom, left = Senses.sides(Vector3.new(0, 9, -2))
		assert(top == 1 and bottom == 0, "from ahead; how high it comes from does not count")
		top, right, bottom, left = Senses.sides(Vector3.new(3, 0, -3))
		assert(near(top, right) and top > 0.7 and bottom == 0 and left == 0, "between two sides both have most of it")
	end)

	t.test("a blow from nobody knows where has no side", function()
		for _, way in { false, Vector3.zero, Vector3.new(0, 5, 0) } :: { any } do
			local top, right, bottom, left = Senses.sides(if way then way else nil)
			assert(top == 0 and right == 0 and bottom == 0 and left == 0, "no side at all")
		end
	end)

	t.test("it comes at once and goes slowly, without a jump", function()
		assert(Senses.fade(-1, 0.05, 3) == 0 and Senses.fade(3, 0.05, 3) == 0, "nothing before and nothing after")
		assert(near(Senses.fade(0.05, 0.05, 3), 1), "all there after its rise")
		local last, most = Senses.fade(0, 0.05, 3), 0
		for i = 1, 360 do
			local v = Senses.fade(i / 120, 0.05, 3)
			most = math.max(most, math.abs(v - last))
			last = v
		end
		assert(most < 0.35, "no jump between two pictures: " .. most)
		assert(Senses.fade(1.5, 0.05, 3) > 0.4, "half of it is still there half way")
	end)

	t.test("a wound is gone in three to five seconds, the heavy one last", function()
		local light = Senses.wound(10, 0.02, nil, rules)
		local heavy = Senses.wound(10, 0.9, nil, rules)
		assert(light.seconds >= 3 and light.seconds < heavy.seconds and heavy.seconds <= 5, "3 to 5 seconds")
		assert(light.strength < heavy.strength and near(heavy.strength, 1), "the heavier the stronger")
		local list = { light, heavy }
		local top = Senses.edges(list, 10 + light.seconds + 0.01, rules)
		assert(#list == 1 and top > 0, "the light one is over, the heavy one is not")
		top = Senses.edges(list, 10 + heavy.seconds, rules)
		assert(#list == 0 and top == 0, "nothing left, and nothing left in the list")
	end)

	t.test("the side it came from is redder than the others", function()
		local list = { Senses.wound(0, 0.25, Vector3.new(1, 0, 0), rules) }
		local top, right, bottom, left = Senses.edges(list, rules.Rise, rules)
		assert(right > left * 1.8 and near(top, bottom) and near(left, top), "right most, the rest alike")
		assert(left > 0.05, "and a little all round")
	end)

	t.test("a crowd of blows never fills the picture", function()
		local list = {}
		for i = 1, 30 do
			list[i] = Senses.wound(i * 0.01, 0.5, Vector3.new(0, 0, -1), rules)
		end
		local top, right, bottom, left = Senses.edges(list, 0.4, rules)
		assert(top <= rules.Most and right <= rules.Most and bottom <= rules.Most and left <= rules.Most, "never over the most")
		assert(rules.Most <= 0.8, "and even that is seen through")
	end)

	t.test("little life left is felt more the less there is, and not at all by the dead", function()
		assert(Senses.low(1, 0.3) == 0 and Senses.low(0.3, 0.3) == 0, "nothing over the line")
		assert(Senses.low(0.2, 0.3) > 0 and Senses.low(0.05, 0.3) > Senses.low(0.2, 0.3), "more the less there is")
		assert(Senses.low(0, 0.3) == 0, "nobody left to feel it")
	end)

	t.test("a heart beats twice, the second time weaker", function()
		assert(Senses.beat(-0.1) == 0 and Senses.beat(0) == 0, "nothing before it begins")
		assert(near(Senses.beat(0.05), 1), "the first blow")
		local between = Senses.beat(0.24)
		local second = Senses.beat(Senses.SECOND_AFTER + 0.05)
		assert(between < 0.1 and second > 0.4 and second < 0.7, "a gap, then the second blow")
		assert(Senses.beat(0.62) == 0, "and it is over")
	end)

	t.test("it quickens as he comes near", function()
		local last = 0
		for i = 0, 10 do
			local rate = Senses.rate(i / 10, 62, 150)
			assert(rate > last, "always quicker")
			last = rate
		end
		assert(near(Senses.rate(0, 62, 150), 62) and near(Senses.rate(1, 62, 150), 150), "from rest to its most")
		assert(near(Senses.rate(7, 62, 150), 150), "and never quicker than that")
		assert(60 / 150 > Senses.SECOND_AFTER + 0.05, "two beats never fall into each other")
	end)

	t.test("nearness goes from nothing far away to one at his feet", function()
		assert(Senses.nearness(80, 55, 8) == 0 and Senses.nearness(55, 55, 8) == 0, "far")
		assert(Senses.nearness(8, 55, 8) == 1 and Senses.nearness(2, 55, 8) == 1, "at his feet")
		assert(near(Senses.nearness(31.5, 55, 8), 0.5), "half way")
		assert(Senses.nearness(math.huge, 55, 8) == 0, "nobody there")
	end)
end
