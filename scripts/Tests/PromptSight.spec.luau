--!strict
--[[
	PromptSight.spec
	A wall between is a wall; the thing itself, hollow or not, is none.

	Location: TestService.Tests.PromptSight.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PromptSight = require(ReplicatedStorage.Shared.PromptSight)
local Rule: any = require(ReplicatedStorage.Config.Prompts)

local FAR = Vector3.new(4000, 900, 4000) -- (away from everything of the place)
local MARK = FAR + Vector3.new(0, 3, 0)

local function solid(parent: Instance, size: Vector3, at: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = true
	p.Size = size
	p.Position = FAR + at
	p.Parent = parent
	return p
end

return function(t: any)
	local function with(make: (Folder) -> (), ask: (Folder) -> ())
		local f = Instance.new("Folder")
		f.Name = "PromptSightSpec"
		f.Parent = Workspace
		local ok, why = pcall(function()
			make(f)
			ask(f)
		end)
		f:Destroy()
		assert(ok, why)
	end
	local body = FAR + Vector3.new(0, 3, 5)
	local eye = body + Vector3.new(0, 1.6, 0)
	local function reaches(own: Instance?): boolean
		return PromptSight.reaches(Rule, MARK, eye, body, nil, own)
	end

	t.test("nothing between: it may be used", function()
		assert(reaches(nil))
	end)

	t.test("a wall between is a wall", function()
		with(function(f)
			solid(f, Vector3.new(14, 12, 0.6), Vector3.new(0, 4, 2.5))
		end, function()
			assert(not reaches(nil))
		end)
	end)

	t.test("so is a crate that stands between", function()
		with(function(f)
			solid(f, Vector3.new(3, 8, 2), Vector3.new(0, 4, 2.6))
		end, function()
			assert(not reaches(nil))
		end)
	end)

	t.test("the box round the mark is the thing itself, wherever in it the mark lies", function()
		with(function(f)
			solid(f, Vector3.new(3, 4, 3), Vector3.new(0.3, 2.2, 0.9))
		end, function()
			assert(reaches(nil))
		end)
	end)

	t.test("a thing of many pieces is told by the prompt", function()
		with(function(f)
			local barrel = Instance.new("Model")
			barrel.Name = "Barrel"
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				local stave = solid(barrel, Vector3.new(1.1, 3.6, 0.2), Vector3.new(math.sin(a) * 1.3, 2, math.cos(a) * 1.3))
				stave.CFrame = CFrame.new(stave.Position) * CFrame.Angles(0, a, 0)
			end
			barrel.Parent = f
		end, function(f)
			assert(not reaches(nil), "its staves are 1.2 studs from the mark")
			assert(reaches(f:FindFirstChild("Barrel")))
		end)
	end)
end
