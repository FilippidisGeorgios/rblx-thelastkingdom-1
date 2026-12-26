--!strict
--[[
	BowMotion.spec (2026-12-26)
	The archer's whole shot, sixty pictures a second, on a body of plain parts: the string hand is at the jaw when the arrow
	goes and the arrow points at you; the string does not stay in the hand after it; the hand goes to the quiver for the next
	one; the next one is on the string at the end; and nothing jumps on the way.

	Location: TestService.Tests.BowMotion.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BowMotion = require(ReplicatedStorage.Shared.Anim.BowMotion)
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)

local V = Vector3.new
local DT = 1 / 60
local WINDUP = 0.9

local function part(parent: Instance, name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size = name, size
	p.Parent = parent
	return p
end

local function point(parent: Instance, name: string, cf: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.Name, a.CFrame = name, cf
	a.Parent = parent
	return a
end

local function joint(name: string, a: Part, b: Part, c0: Vector3, c1: Vector3): Motor6D
	local m = Instance.new("Motor6D")
	m.Name, m.Part0, m.Part1 = name, a, b
	m.C0, m.C1 = CFrame.new(c0), CFrame.new(c1)
	m.Parent = b
	return m
end

-- A standing archer: the root at the origin, looking down -Z, the bow in the left hand.
local function archer(armed: boolean): Model
	local model = Instance.new("Model")
	local root = part(model, "HumanoidRootPart", V(2, 5.5, 1))
	local hips, chest, head = part(model, "LowerTorso", V(1.4, 0.6, 0.9)), part(model, "UpperTorso", V(1.7, 1.6, 0.9)), part(model, "Head", V(1, 1.1, 1))
	joint("Root", root, hips, Vector3.zero, Vector3.zero)
	joint("Waist", hips, chest, V(0, 0.3, 0), V(0, -0.8, 0))
	joint("Neck", chest, head, V(0, 0.8, 0), V(0, -0.5, 0))
	local hands: { [string]: Part } = {}
	for _, side in { "Right", "Left" } do
		local s = if side == "Right" then 1 else -1
		local upper, lower = part(model, side .. "UpperArm", V(0.5, 1.2, 0.5)), part(model, side .. "LowerArm", V(0.45, 1, 0.45))
		local hand = part(model, side .. "Hand", V(0.4, 0.5, 0.3))
		joint(side .. "Shoulder", chest, upper, V(s, 0.6, 0), V(0, 0.5, 0))
		joint(side .. "Elbow", upper, lower, V(0, -0.6, 0), V(0, 0.5, 0))
		joint(side .. "Wrist", lower, hand, V(0, -0.5, 0), V(0, 0.25, 0))
		-- the line through a closed fist runs from its little finger to its thumb: forward, when the arm hangs
		point(hand, "Fist", CFrame.fromMatrix(V(0, -0.2, 0), V(0, 0, -1), V(0, -1, 0)))
		hands[side] = hand
	end
	model.PrimaryPart = root
	if not armed then
		return model
	end
	point(hands.Left, "ArrowRest", CFrame.new(0.05, -0.32, -0.14))
	local wood = Instance.new("Model")
	wood.Name = "bow_long"
	wood.Parent = model
	local stave = part(wood, "stave", V(0.1, 0.1, 5))
	stave.CFrame = hands.Left.CFrame * CFrame.new(0, -0.2, 0)
	point(stave, "Tip1", CFrame.new(0, 0.5, -2.5))
	point(stave, "Tip2", CFrame.new(0, 0.5, 2.5))
	local nocked = Instance.new("Model")
	nocked.Name = "Nocked"
	nocked.Parent = model
	local core = part(nocked, "ArrowCore", V(0.05, 0.05, 0.05))
	part(nocked, "shaft", V(2.6, 0.05, 0.05))
	local nock = Instance.new("Motor6D")
	nock.Name, nock.Part0, nock.Part1 = "ArrowNock", hands.Right, core
	nock.Parent = hands.Right
	return model
end

type Moment = { t: number, left: Vector3, right: Vector3, head: Vector3, rest: Vector3, string: Vector3, seen: boolean }

-- Half a second of waiting, the draw, the shot and what comes after it, seen from the root.
local function shoot(goal: Vector3): ({ Moment }, any)
	local model = archer(true)
	local rig = ClipPlayer.rig(model, true)
	assert(rig, "the archer has a rig")
	local b: any = BowMotion.new(model, rig)
	assert(b, "the archer has a bow")
	local m = { tall = 1, bulk = {}, springs = { kx = { v = 0 } } }
	local film: { Moment } = {}
	for i = -30, math.ceil((WINDUP + BowMotion.DONE + 0.3) / DT) do
		if i == 0 then
			BowMotion.draw(b, WINDUP)
		end
		local pose: { [string]: CFrame } = {}
		BowMotion.compose(b, m, rig, pose, DT, CFrame.identity, goal)
		BowMotion.thread(b, rig, pose)
		local chest = ClipPlayer.chest(rig, pose)
		local left, right = chest * ClipPlayer.hand(rig, pose, "Left"), chest * ClipPlayer.hand(rig, pose, "Right")
		table.insert(film, {
			t = i * DT,
			left = left * b.fist.Left.Position,
			right = right * b.fist.Right.Position,
			head = (chest * ClipPlayer.link(rig, pose, "Head")).Position,
			rest = left * b.rest,
			string = left * b.point.Position,
			seen = b.shown,
		})
	end
	model:Destroy()
	return film, b
end

local function at(film: { Moment }, t: number): Moment
	local best = film[1]
	for _, f in film do
		if math.abs(f.t - t) < math.abs(best.t - t) then
			best = f
		end
	end
	return best
end

return function(t)
	t.test("a body without a bow has no archer's arms", function()
		local model = archer(false)
		local rig = ClipPlayer.rig(model, true)
		assert(rig)
		assert(BowMotion.new(model, rig) == nil, "a bow out of nothing")
		model:Destroy()
	end)

	t.test("when the arrow goes the string hand is at the jaw, the bow arm out, and the arrow points at you", function()
		for _, goal in { V(0, 1, -40), V(9, 1, -40), V(0, 14, -30), V(-8, -12, -30) } do
			local f = at((shoot(goal)), WINDUP - 2 * DT)
			local from = f.right - f.head
			assert(from.Magnitude < 1.15, `the string hand is {from.Magnitude} from the middle of the head`)
			assert(from.Y < 0.1, "the string hand is over the eye")
			assert((f.left - f.right).Magnitude > 1.7, `drawn only {(f.left - f.right).Magnitude}`)
			local arrow, line = (f.rest - f.right).Unit, (goal - f.head).Unit
			local off = math.deg(math.acos(math.clamp(arrow:Dot(line), -1, 1)))
			assert(off < 9, `the arrow points {off} degrees past {goal}`)
		end
	end)

	t.test("the string is in the fingers before the shot, straight after it, and in them again at the end", function()
		local film, b = shoot(V(0, 1, -40))
		local before, after, done = at(film, WINDUP - 2 * DT), at(film, WINDUP + 0.35), film[#film]
		assert((before.string - before.right).Magnitude < 0.02, "the string is not in the fingers")
		assert(before.seen, "no arrow on the string")
		assert((after.string - after.right).Magnitude > 0.8, "the string stays in the hand")
		assert(not after.seen, "the arrow is still there")
		assert((done.string - done.right).Magnitude < 0.02, "the string is not in the fingers")
		assert(done.seen, "no next arrow")
		assert(b.t == nil, "the shot never ends")
	end)

	t.test("between two arrows the hand goes over the shoulder, to the quiver", function()
		local film = shoot(V(0, 1, -40))
		local f = at(film, WINDUP + 0.76)
		assert(f.right.Z > 0.15, `behind the shoulder, not at {f.right.Z}`)
		assert(f.right.Y > 1.4, `and above it, not at {f.right.Y}`)
	end)

	t.test("nothing jumps on the way", function()
		local film = shoot(V(4, 2, -40))
		for i = 2, #film do
			local a, f = film[i - 1], film[i]
			assert((f.left - a.left).Magnitude < 0.25, `the bow hand jumps {(f.left - a.left).Magnitude} at {f.t}`)
			assert((f.right - a.right).Magnitude < 0.3, `the string hand jumps {(f.right - a.right).Magnitude} at {f.t}`)
		end
	end)
end
