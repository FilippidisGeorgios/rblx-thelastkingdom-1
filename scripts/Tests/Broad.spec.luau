--!strict
--[[
	Broad.spec
	A body made broader (Server/Domain/Broad): wider and deeper by what was asked, no taller, the joints at the same places of the
	skin, the mask still on the face, the bones of the fingers still in the hand, and the root, from which every reach is
	measured, as it was.

	Location: TestService.Tests.Broad.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Broad = require(ServerScriptService.Server.Domain.Broad)
local Enemies: any = require(ReplicatedStorage.Config.Enemies)

local BY = { Trunk = 1.2, Limbs = 1.1, Head = 1.05, Hands = 1.15 }

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 1e-3
end

-- a small body: root, hips, chest, head with a mask and a feather on the mask, an arm with a hand that has a finger of two bones
local function body(): (Model, (name: string) -> any)
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, at: CFrame): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, at
		p.Anchored = false
		p.Parent = model
		return p
	end
	local function motor(name: string, a: Part, b: Part, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1, m.C0, m.C1 = name, a, b, c0, c1
		m.Parent = b
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 5, 1), CFrame.new())
	local hips = part("LowerTorso", Vector3.new(2, 1.6, 1.6), CFrame.new(0, 0.2, 0))
	local chest = part("UpperTorso", Vector3.new(1.9, 3.2, 1.7), CFrame.new(0, 2.2, -0.5))
	local head = part("Head", Vector3.new(1, 1.2, 1), CFrame.new(0, 3.5, -1.1) * CFrame.Angles(math.rad(-30), 0, 0))
	local arm = part("RightUpperArm", Vector3.new(0.75, 1.5, 0.9), CFrame.new(1, 2.4, -0.6))
	local fore = part("RightLowerArm", Vector3.new(0.75, 1.1, 0.8), CFrame.new(1, 1.4, -0.6))
	local hand = part("RightHand", Vector3.new(0.5, 1, 0.6), CFrame.new(1, 0.5, -0.6))
	motor("Root", root, hips, CFrame.new(0, 1.35, 0), CFrame.new(0, 1.17, 0.22))
	motor("Waist", hips, chest, CFrame.new(0, 1.57, 0.25), CFrame.new(0, -0.6, 0.23))
	motor("Neck", chest, head, CFrame.new(0, 1.02, 0.28), CFrame.new(0, -0.5, 0.24))
	motor("RightShoulder", chest, arm, CFrame.new(0.71, 0.62, 0.28), CFrame.new(-0.43, 0.33, 0))
	motor("RightElbow", arm, fore, CFrame.new(0.03, -0.53, 0), CFrame.new(-0.2, 0.43, 0.13))
	motor("RightWrist", fore, hand, CFrame.new(0.15, -0.33, -0.14), CFrame.new(-0.06, 0.49, 0.12))
	hand:SetAttribute("Bulk", Vector3.new(0.3, 0.8, 0.2))
	hand:SetAttribute("BulkFrame", CFrame.new(0.1, 0, 0.05))
	-- the mask before the face, a feather on the mask
	local mask = part("Beak", Vector3.new(0.4, 0.4, 1.2), head.CFrame * CFrame.new(0, 0, -0.9))
	local feather = part("Feather", Vector3.new(0.1, 0.6, 0.1), mask.CFrame * CFrame.new(0, 0.5, 0.3))
	for _, two in { { head, mask }, { mask, feather } } do
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = two[1], two[2]
		w.Parent = two[2]
	end
	local first = Instance.new("Bone")
	first.Name = "Index1"
	first.CFrame = CFrame.new(0.1, -0.4, 0) * CFrame.Angles(0, 0, math.rad(90))
	first.Parent = hand
	local second = Instance.new("Bone")
	second.Name = "Index2"
	second.CFrame = CFrame.new(0, -0.2, 0.1)
	second.Parent = first
	return model, function(name: string): any
		return model:FindFirstChild(name, true)
	end
end

return function(t: any)
	t.test("wider and deeper by what was asked, no taller; the root as it was", function()
		local model, at = body()
		Broad.make(model, BY)
		assert(near(at("HumanoidRootPart").Size, Vector3.new(2, 5, 1)), "the root is what everything is measured from")
		assert(near(at("UpperTorso").Size, Vector3.new(1.9 * 1.2, 3.2, 1.7 * 1.2)), "the chest is wider and deeper and as high as it was")
		assert(near(at("RightLowerArm").Size, Vector3.new(0.75 * 1.1, 1.1, 0.8 * 1.1)), "the arm is thicker and no longer")
		assert(near(at("Head").Size, Vector3.new(1, 1.2, 1) * 1.05), "a head grows the same every way")
		assert(near(at("RightHand").Size, Vector3.new(0.5, 1, 0.6) * 1.15), "and a hand")
	end)

	t.test("every joint is still at its place of the skin", function()
		local model, at = body()
		Broad.make(model, BY)
		local shoulder, neck, root = at("RightShoulder"), at("Neck"), at("Root")
		assert(near(root.C0.Position, Vector3.new(0, 1.35, 0)), "in the root nothing has moved")
		assert(near(root.C1.Position, Vector3.new(0, 1.17, 0.22 * 1.2)), "the hips hang from the same place of the hips")
		assert(near(shoulder.C0.Position, Vector3.new(0.71 * 1.2, 0.62, 0.28 * 1.2)), "the shoulder is as much further out as the chest is wider")
		assert(near(shoulder.C1.Position, Vector3.new(-0.43 * 1.1, 0.33, 0)), "and the arm hangs from its own top")
		assert(near(neck.C1.Position, Vector3.new(0, -0.5, 0.24) * 1.05), "the head sits on its own neck")
	end)

	t.test("the mask is still on the face and the feather on the mask, tied anew where they are now", function()
		local model, at = body()
		local head, mask, feather = at("Head"), at("Beak"), at("Feather")
		Broad.make(model, BY)
		local rel = head.CFrame:ToObjectSpace(mask.CFrame)
		assert(near(rel.Position, Vector3.new(0, 0, -0.9) * 1.05), "the mask stands before the face as it did, a hair further out")
		assert(near(mask.Size, Vector3.new(0.4, 0.4, 1.2) * 1.05), "and is as much larger as the head")
		assert(near(mask.CFrame:ToObjectSpace(feather.CFrame).Position, Vector3.new(0, 0.5, 0.3) * 1.05), "the feather goes with the mask")
		local ties = 0
		for _, d in model:GetDescendants() do
			if d:IsA("WeldConstraint") then
				ties += 1
				assert(d.Part0 and d.Part1, "a tie holds two things")
			end
		end
		assert(ties == 2, ("two ties, not %d"):format(ties))
	end)

	t.test("the bones of a finger stay in the hand, each in the one before it; what the body says of its limbs is true again", function()
		local model, at = body()
		local first, second = at("Index1"), at("Index2")
		local tipWas = first.CFrame * second.CFrame
		Broad.make(model, BY)
		assert(near(first.CFrame.Position, Vector3.new(0.1, -0.4, 0) * 1.15), "the first bone")
		assert(near((first.CFrame * second.CFrame).Position, tipWas.Position * 1.15), "and the one that hangs in it")
		local hand = at("RightHand")
		assert(near(hand:GetAttribute("Bulk"), Vector3.new(0.3, 0.8, 0.2) * 1.15), "how big the hand is")
		assert(near(hand:GetAttribute("BulkFrame").Position, Vector3.new(0.1, 0, 0.05) * 1.15), "and where")
	end)

	t.test("twice is once", function()
		local model, at = body()
		Broad.make(model, BY)
		local size = at("UpperTorso").Size
		Broad.make(model, BY)
		assert(near(at("UpperTorso").Size, size), "a master is only made broader once")
	end)

	t.test("the Doctor is 15 to 20% broader, and nobody else is", function()
		for id, def in Enemies do
			if typeof(def) == "table" and def.Broad then
				assert(id == "plague_doctor", id .. " is broader than it was modelled")
				for _, share in { def.Broad.Trunk, def.Broad.Limbs } do
					assert(share >= 1.15 and share <= 1.2, "the developer's figure is 15 to 20%")
				end
				assert(def.Broad.Head >= 1 and def.Broad.Head <= def.Broad.Trunk and def.Broad.Hands <= 1.2, "the head no more than the body")
			end
		end
		assert(Enemies.plague_doctor.Broad ~= nil, "the Doctor")
	end)
end
