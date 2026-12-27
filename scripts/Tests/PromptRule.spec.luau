--!strict
--[[
	PromptRule.spec
	The "E" is there when you are near, when you face the thing, and not otherwise.

	Location: TestService.Tests.PromptRule.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PromptRule = require(ReplicatedStorage.Shared.PromptRule)
local Rule: any = require(ReplicatedStorage.Config.Prompts)

local BODY = Vector3.new(0, 3, 0)
local EYE = Vector3.new(0, 4.6, 0)
local AHEAD = Vector3.new(0, 0, -1)

return function(t: any)
	t.test("the reach is 30% shorter than the prompt's own", function()
		assert(math.abs(PromptRule.reach(Rule, 10, nil) - 7) < 1e-6)
		assert(PromptRule.reach(Rule, 10, 12) == 12, "a reach of its own is taken as it is")
		assert(PromptRule.reach(Rule, 5, nil) == Rule.Least, "not nearer than an arm and a step")
		assert(PromptRule.reach(Rule, 3, nil) == 3, "and never farther than it was")
	end)

	t.test("standing right at the thing it may be used", function()
		assert(PromptRule.weigh(Rule, BODY, EYE, AHEAD, Vector3.new(0, 3, -0.4), 7) ~= nil, "at the chest")
		assert(PromptRule.weigh(Rule, BODY, EYE, AHEAD, Vector3.new(0.2, 0.2, 0.1), 7) ~= nil, "at the feet")
	end)

	t.test("before you and slantwise before you, not beside or behind", function()
		local function at(deg: number, d: number): number?
			local a = math.rad(deg)
			return PromptRule.weigh(Rule, BODY, EYE, AHEAD, Vector3.new(math.sin(a) * d, 3, -math.cos(a) * d), 7)
		end
		assert(at(0, 5) ~= nil and at(45, 5) ~= nil and at(-45, 5) ~= nil, "ahead and slantwise")
		assert(at(90, 5) == nil and at(180, 5) == nil and at(-120, 5) == nil, "beside, behind")
		assert(at(180, 1.5) == nil, "behind, however near")
		assert(at(0, 7.5) == nil, "too far")
	end)

	t.test("a high thing is measured from the head, a low one from the knee", function()
		local d = PromptRule.distance(Rule, BODY, Vector3.new(0, 9, 0))
		assert(math.abs(d - (6 - Rule.BodyHigh)) < 1e-6)
	end)

	t.test("of two things the one that is looked at is chosen", function()
		local left = PromptRule.weigh(Rule, BODY, EYE, AHEAD, Vector3.new(-2, 4.6, -4), 7) :: number
		local ahead = PromptRule.weigh(Rule, BODY, EYE, AHEAD, Vector3.new(0, 4.6, -4.6), 7) :: number
		assert(ahead < left)
	end)

	t.test("a wall is never the thing, a chest at the mark is", function()
		assert(PromptRule.isThing(Rule, 0.2, Vector3.new(3, 2, 2)))
		assert(not PromptRule.isThing(Rule, 0.2, Vector3.new(40, 12, 1)), "a wall")
		assert(not PromptRule.isThing(Rule, 2, Vector3.new(3, 2, 2)), "a chest that stands between")
	end)
end
