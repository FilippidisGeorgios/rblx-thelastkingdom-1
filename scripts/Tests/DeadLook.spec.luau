--!strict
--[[
	DeadLook.spec
	The bodies of one skin: that only they are turned at spawn, that skin and cloth go each by its own list, that a body of
	one tone stays of one tone, and that the older bodies are left alone.

	Location: TestService.Tests.DeadLook.spec
]]

local ServerScriptService = game:GetService("ServerScriptService")
local DeadLook = require(ServerScriptService.Server.Domain.DeadLook)

local function body(oneBody: boolean): Model
	local model = Instance.new("Model")
	if oneBody then
		model:SetAttribute("OneBody", true)
	end
	for _, name in { "Head", "UpperTorso", "RightUpperArm", "RightHand" } do
		local part = Instance.new("MeshPart")
		part.Name = name
		local look = Instance.new("SurfaceAppearance")
		look.Color = Color3.new(0.5, 0.5, 0.5)
		look.Parent = part
		part.Parent = model
	end
	return model
end

local function colour(model: Model, part: string): Color3
	return (model:FindFirstChild(part) :: any):FindFirstChildOfClass("SurfaceAppearance").Color
end

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end

return function(t: any)
	t.test("the first of each list changes nothing", function()
		local model = body(true)
		assert(DeadLook.vary(model, 0, 0), "it is a body of one skin")
		assert(near(colour(model, "Head"), Color3.new(0.5, 0.5, 0.5)), "the skin as it was")
		assert(near(colour(model, "UpperTorso"), Color3.new(0.5, 0.5, 0.5)), "the cloth as it was")
	end)

	t.test("skin goes by the list of skins, cloth by the list of cloths", function()
		local model = body(true)
		DeadLook.vary(model, 0.99, 0.99)
		local skin, cloth = DeadLook.SKIN[#DeadLook.SKIN], DeadLook.CLOTH[#DeadLook.CLOTH]
		assert(near(colour(model, "Head"), Color3.new(0.5 * skin.R, 0.5 * skin.G, 0.5 * skin.B)), "the face")
		assert(near(colour(model, "RightHand"), colour(model, "Head")), "the hand is of the same skin as the face")
		assert(near(colour(model, "RightUpperArm"), Color3.new(0.5 * cloth.R, 0.5 * cloth.G, 0.5 * cloth.B)), "the sleeve")
	end)

	t.test("a part that says it is bare is skin, a body of one tone is all of one", function()
		local model = body(true);
		(model:FindFirstChild("RightUpperArm") :: Instance):SetAttribute("Bare", true)
		DeadLook.vary(model, 0.5, 0.99)
		assert(near(colour(model, "RightUpperArm"), colour(model, "Head")), "a bare arm is of the skin")
		local same = body(true)
		same:SetAttribute("OneTone", true)
		DeadLook.vary(same, 0.5, 0.99)
		assert(near(colour(same, "UpperTorso"), colour(same, "Head")), "one tone from head to foot")
	end)

	t.test("the older bodies are left as they are, and no roll falls off a list", function()
		local old = body(false)
		assert(not DeadLook.vary(old, 0.9, 0.9), "not one of these")
		assert(near(colour(old, "Head"), Color3.new(0.5, 0.5, 0.5)), "untouched")
		assert(DeadLook.vary(body(true), 1, 1), "the very end of the roll")
	end)
end
