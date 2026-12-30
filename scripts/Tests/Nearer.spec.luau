--!strict
--[[
	Nearer.spec
	What is hung near the eyes so that the fog does not swallow it (Shared/Nearer), and the numbers that are none (Shared/Anim/Finite): a
	body that has one of them in it is not drawn any more. Until 30 Dec 2026 nobody had ever seen, in the game itself, a far candle, the
	face at the end of a passage, or the hand out of the ground, and no check had said so: these are the checks.

	Location: TestService.Tests.Nearer.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Finite = require(ReplicatedStorage.Shared.Anim.Finite)
local Nearer = require(ReplicatedStorage.Shared.Nearer)
local Shades = require(ReplicatedStorage.Shared.Fear.Shades)

local NONE = 0 / 0

return function(t: any)
	t.test("what is far hangs on the line to it, before the fog, and is made smaller by as much", function()
		local part = Instance.new("Part")
		local eye, goal = Vector3.new(10, -66, -800), Vector3.new(-40, -65, -790)
		local k = Nearer.put(part, eye, goal)
		local way = part.Position - eye
		assert(math.abs(way.Magnitude - Nearer.AT) < 1e-3, `it hangs {way.Magnitude} studs before the eyes`)
		assert(way.Unit:Dot((goal - eye).Unit) > 0.99999, "it hangs beside the line to where it is")
		assert(math.abs(k - Nearer.AT / (goal - eye).Magnitude) < 1e-5, `made smaller by {k}`)
		-- (as large to the eye as it would be there: a thing of 2 studs over there, and of 2 * k here)
		assert(math.abs(2 * k / way.Magnitude - 2 / (goal - eye).Magnitude) < 1e-5, "it is not as large as it looks from there")
		part:Destroy()
	end)

	t.test("what is near hangs where it is; and who stands in it gets a place as well", function()
		local part = Instance.new("Part")
		local eye = Vector3.new(1, 2, 3)
		assert(Nearer.put(part, eye, eye + Vector3.new(0, 0, 3)) == 1 and part.Position == eye + Vector3.new(0, 0, 3), "it was moved")
		assert(Nearer.put(part, eye, eye) == 1 and Finite.broken(part.CFrame) == nil, "no place for what is where the eyes are")
		part:Destroy()
	end)

	t.test("a number that is none is found, wherever it hides, and by its name", function()
		assert(Finite.broken({ a = 1, b = { Vector3.one, CFrame.identity } :: { any }, c = "text", d = true }) == nil, "something is wrong with what is well")
		assert(Finite.broken({ feet = { { yaw = NONE } } }) == "feet.1.yaw", "the yaw of the foot")
		assert(Finite.broken({ at = CFrame.lookAt(Vector3.one, Vector3.one) }) == "at", "a frame that looks nowhere")
		assert(Finite.broken(Vector3.zero.Unit) == "", "the direction of nothing")
		assert(Finite.pose({ Head = CFrame.identity }) and not Finite.pose({ Head = CFrame.identity, Neck = CFrame.new(NONE, 0, 0) }), "a pose")
	end)

	t.test("a body is put somewhere, even straight under what it is to look at", function()
		for _, toward in { Vector3.new(0, 6, 0), Vector3.zero, Vector3.new(0, -6, 0), Vector3.new(3, 1, 0) } do
			local s: any = { sole = 2.6, motion = { landed = 0 } }
			Shades.put(s, Vector3.zero, toward)
			assert(Finite.broken(s.at) == nil, `looking to {toward} it stands nowhere`)
			assert((s.at.Position - Vector3.new(0, 2.6, 0)).Magnitude < 1e-3 and math.abs(s.at.LookVector.Y) < 1e-4, "it does not stand upright on its feet")
		end
	end)
end
