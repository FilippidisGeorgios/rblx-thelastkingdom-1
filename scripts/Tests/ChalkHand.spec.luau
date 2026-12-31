--!strict
-- The boy's handwriting (Shared/World/ChalkHand): every rule can be written, stays on its board and is as wide as it says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChalkHand = require(ReplicatedStorage.Shared.World.ChalkHand)

-- docs/Story.md, section 4: word for word
local RULES = {
	"She fears fire. Do not let yours go out.",
	"It feels the water. Stay out of it.",
	"He is blind. He hears.",
	"His light turns you to stone. Hide.",
	"He moves only when nobody looks.",
	"Do not wake them. No light. Crouch.",
	"You can see it only in the mirrors.",
	"Nothing hurts him. Let him break himself.",
	"Papa",
	"Nell",
}

return function(t: any)
	t.test("every rule of the nine places can be written", function()
		for _, rule in RULES do
			assert(ChalkHand.knows(rule), rule)
			local w = ChalkHand.write(rule, 0.7, Random.new(3))
			assert(#w.lines > #rule * 0.8 and w.wide > 0.3 * #rule * 0.7, rule .. " is too short: " .. w.wide)
			for _, line in w.lines do
				assert(#line >= 2)
				for _, p in line do
					assert(p.X > -0.2 and p.X < w.wide + 0.4 and p.Y > -0.4 and p.Y < 0.7 * 2.6, rule .. ": a point beside the board")
				end
			end
		end
		assert(not ChalkHand.knows("5?"))
	end)

	t.test("a rule is the same every time, and another one in another place", function()
		local a, b, c = ChalkHand.write("Hide.", 1, Random.new(4)), ChalkHand.write("Hide.", 1, Random.new(4)), ChalkHand.write("Hide.", 1, Random.new(5))
		assert(a.lines[1][1] == b.lines[1][1])
		assert(a.lines[1][1] ~= c.lines[1][1])
	end)

	t.test("the toys of the story can be drawn", function()
		for _, toy in { "lamb", "boat", "bird", "knight", "owl", "rattle", "puppet", "crown", "horse" } do
			local d = ChalkHand.toy(toy, 2, Random.new(1))
			assert(#d.lines >= 2, toy)
			assert(d.wide > 0.8 and d.wide < 2.6, toy)
		end
	end)

	t.test("a board lies round its middle, on the wall, readable from before it", function()
		local b = ChalkHand.board({ "Do not wake them.", "No light. Crouch." }, "rattle", 0.7, 6)
		local wall = CFrame.lookAt(Vector3.new(10, 5, -20), Vector3.new(10, 5, -19)) -- into the wall: north
		local left, right = math.huge, -math.huge
		for _, p in ChalkHand.plates(wall, b.lines, 0.07) do
			assert(math.abs(p.cframe.Position.Z + 20) < 1e-3, "it hangs before the wall")
			assert(p.long > 0.03 and p.wide > 0.03 and p.wide < 0.12)
			-- the reader looks north: his right is west
			left, right = math.min(left, p.cframe.Position.X), math.max(right, p.cframe.Position.X)
		end
		assert(right - left > 4 and right - left < b.wide + 1)
		-- the first letter of the first row, the D, stands on the reader's left: east
		local first = ChalkHand.plates(wall, { b.lines[1] }, 0.07)[1].cframe.Position
		assert(first.X > 10 + 2, "it is written backwards")
	end)
end
