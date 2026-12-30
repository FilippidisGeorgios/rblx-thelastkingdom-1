--!strict
--[[
	DrownedMotion.spec (TestService.Tests): how the Drowned One moves (Shared/Anim/DrownedMotion), measured instead of looked at: no
	number that is none, nothing that jumps from one picture to the next, a hand that has struck the ground stays there while the body
	goes over it, and when it takes somebody its face is before theirs.

	Run: see Tests/TestRunner, or `node tools/luau/specs.js world DrownedMotion`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anim = ReplicatedStorage.Shared.Anim
local ClipPlayer = require(Anim.ClipPlayer)
local DrownedMotion = require(Anim.DrownedMotion)

local TICK = 1 / 60
local LEVEL = 12
local ASIDE = 0.4
local SIDES: { [string]: number } = { Right = 1, Left = -1 }
local STATES = { "Swim", "Hunt", "Rear", "Wave", "Knock", "Take", "Lie", "Rise", "Crawl", "Bars" }

-- A body half as large again as a man, with joints that are not straight at rest (the dead are saved in their stoop) and a breast
-- whose own origin is not in its middle (as on the bodies of one skin).
local function rig(): any
	local size = 1.5
	local a0: { [string]: CFrame }, a1: { [string]: CFrame }, joints: { [string]: any } = {}, {}, {}
	local function joint(name: string, x0: number, y0: number, x1: number, y1: number, stoop: number)
		a0[name] = CFrame.new(x0 * size, y0 * size, 0) * CFrame.Angles(math.rad(stoop), 0, 0)
		a1[name] = CFrame.new(x1 * size, y1 * size, 0)
		joints[name] = true
	end
	joint("LowerTorso", 0, -1, 0, -0.2, 4)
	joint("UpperTorso", 0, 0.2, ASIDE, -0.85, -14)
	joint("Head", ASIDE, 0.85, 0, -0.58, 10)
	for side, x in SIDES do
		joint(side .. "UpperArm", ASIDE + 0.97 * x, 0.6, -0.5 * x, 0.42, 6 * x)
		joint(side .. "LowerArm", 0, -0.6, 0, 0.5, 9)
		joint(side .. "Hand", 0, -0.55, 0, 0.13, 0)
		joint(side .. "UpperLeg", 0.5 * x, -0.2, 0, 0.42, -5)
		joint(side .. "LowerLeg", 0, -0.5, 0, 0.5, 8)
		joint(side .. "Foot", 0, -0.55, 0, 0.1, 0)
	end
	return { joints = joints, a0 = a0, a1 = a1, character = nil, count = 15, complete = true }
end

local function sound(c: CFrame): boolean
	for _, x in { c:GetComponents() } do
		if x ~= x or math.abs(x) == math.huge then
			return false
		end
	end
	return true
end

local function flatGround(): number
	return 2
end

-- where its hands and its head are, in the space of its middle
local function ends(r: any, pose: any): { [string]: Vector3 }
	local chest = ClipPlayer.chest(r, pose)
	return {
		Right = (chest * ClipPlayer.hand(r, pose, "Right")).Position,
		Left = (chest * ClipPlayer.hand(r, pose, "Left")).Position,
		Head = (chest * ClipPlayer.link(r, pose, "Head")).Position,
	}
end

-- One state after the other, as the server says them; `each` sees every picture.
type Part = { does: string, seconds: number, speed: number, near: number? }
local function play(r: any, wet: boolean, parts: { Part }, each: (string, number, CFrame, any) -> ())
	local s = DrownedMotion.new(r)
	local at = CFrame.new(0, if wet then LEVEL - 0.5 else 5, 0)
	for _, part in parts do
		local t = 0
		while t < part.seconds do
			at *= CFrame.new(0, 0, -part.speed * TICK)
			local look = at * Vector3.new(1.5, 1.5, -(part.near or 14))
			local pose = DrownedMotion.step(s, TICK, at, {
				does = part.does, since = t, speed = part.speed, turn = 0.4 * math.sin(t), level = if wet then LEVEL else nil,
				near = part.near, look = look, ground = flatGround,
			})
			each(part.does, t, at, pose)
			t += TICK
		end
	end
end

local WET: { Part } = {
	{ does = "Swim", seconds = 3, speed = 9 }, { does = "Hunt", seconds = 2.5, speed = 21, near = 30 }, { does = "Hunt", seconds = 1.2, speed = 21, near = 8 },
	{ does = "Rear", seconds = 1.1, speed = 0, near = 7 }, { does = "Wave", seconds = 0.5, speed = 0, near = 7 }, { does = "Swim", seconds = 1.5, speed = 9 },
	{ does = "Hunt", seconds = 1.5, speed = 21, near = 20 }, { does = "Knock", seconds = 1, speed = 0, near = 5 }, { does = "Hunt", seconds = 1, speed = 21, near = 6 },
	{ does = "Take", seconds = 1.1, speed = 0, near = 2.7 }, { does = "Swim", seconds = 1.5, speed = 9 },
}
local DRY: { Part } = {
	{ does = "Lie", seconds = 1.5, speed = 0 }, { does = "Rise", seconds = 1.9, speed = 0, near = 26 }, { does = "Crawl", seconds = 4, speed = 18, near = 20 },
	{ does = "Take", seconds = 1.1, speed = 0, near = 2.7 }, { does = "Crawl", seconds = 2, speed = 18, near = 20 }, { does = "Bars", seconds = 6, speed = 0, near = 8 },
}

return function(t: any)
	t.test("whatever it does, wherever you are, every number is one", function()
		local r = rig()
		local s = DrownedMotion.new(r)
		local rng = Random.new(7)
		local at = CFrame.new(3, 11.5, -300) * CFrame.Angles(0, 1, 0)
		local head = at * Vector3.new(0, 3, 0)
		for i = 1, 900 do
			local looks: { Vector3? } = { head, at.Position, at * Vector3.new(0, 0, 40), at * Vector3.new(0, 60, 0), at * Vector3.new(0, 1.2, -2.7) }
			local does = STATES[rng:NextInteger(1, #STATES)]
			local pose = DrownedMotion.step(s, if i % 5 == 0 then 0 elseif i % 7 == 0 then 0.4 else TICK, at, {
				does = does, since = rng:NextNumber(0, 6), speed = rng:NextNumber(0, 24), turn = rng:NextNumber(-4, 4), level = if i % 3 == 0 then nil else LEVEL,
				near = if i % 4 == 0 then nil else rng:NextNumber(0, 40), look = looks[i % 6 + 1], ground = if i % 2 == 0 then flatGround else nil,
			})
			for part, c in pose do
				assert(sound(c), ("%s, picture %d: its %s is nowhere"):format(does, i, part))
			end
		end
		local thrash = DrownedMotion.new(r)
		for i = 1, 200 do
			for part, c in DrownedMotion.thrash(thrash, TICK, (i % 11) / 10) do
				assert(sound(c), ("beating the water: its %s is nowhere"):format(part))
			end
		end
	end)

	t.test("nothing of it jumps from one picture to the next", function()
		for _, wet in { true, false } do
			local r = rig()
			local last: { [string]: Vector3 }? = nil
			play(r, wet, if wet then WET else DRY, function(does, since, _, pose)
				local now = ends(r, pose)
				if last then
					-- (the two blows are quick)
					local most = if does == "Wave" or does == "Knock" then 1.6 else 0.9
					for name, p in now do
						local far = (p - last[name]).Magnitude
						assert(far < most, ("its %s goes %.2f studs in one picture, %.2f s into %s"):format(name, far, since, does))
					end
				end
				last = now
			end)
		end
	end)

	t.test("what both its arms do alike they do on both sides of it alike", function()
		local list: { { does: string, speed: number, near: number } } = {
			{ does = "Rear", speed = 0, near = 9 }, { does = "Hunt", speed = 21, near = 6 }, { does = "Knock", speed = 0, near = 5 },
		}
		for _, how in list do
			local r = rig()
			local s = DrownedMotion.new(r)
			local at = CFrame.new(0, LEVEL - 0.5, 0)
			local right, left = 0, 0
			for i = 1, 180 do
				local pose = DrownedMotion.step(s, TICK, at, { does = how.does, since = math.min(i * TICK, 0.4), speed = how.speed, near = how.near, level = LEVEL, look = at * Vector3.new(0, 1.3, -how.near), ground = nil })
				if i > 60 then
					local chest = ClipPlayer.chest(r, pose)
					local breast = chest * CFrame.new(ASIDE * 1.5, 0, 0)
					right += breast:PointToObjectSpace((chest * ClipPlayer.hand(r, pose, "Right")).Position).X / 120
					left += breast:PointToObjectSpace((chest * ClipPlayer.hand(r, pose, "Left")).Position).X / 120
				end
			end
			assert(right > 0.5 and left < -0.5, ("%s: its hands are %.2f to the right and %.2f to the left"):format(how.does, right, -left))
			assert(math.abs(right + left) < 0.25, ("%s: %.2f to the right, %.2f to the left"):format(how.does, right, -left))
		end
	end)

	t.test("a hand that has struck the ground stays there while the body goes over it", function()
		local r = rig()
		local s = DrownedMotion.new(r)
		local at = CFrame.new(0, 5, 0)
		local slid, pictures, least = 0, 0, math.huge
		for i = 1, 420 do
			at *= CFrame.new(0, 0, -18 * TICK)
			local pose = DrownedMotion.step(s, TICK, at, { does = "Crawl", since = i * TICK, speed = 18, look = at * Vector3.new(0, 1, -20), ground = flatGround })
			if i > 90 then
				local chest = at * ClipPlayer.chest(r, pose)
				for side, hand in s.hands do
					local is = (chest * ClipPlayer.hand(r, pose, side)).Position
					least = math.min(least, is.Y)
					if hand.planted then
						pictures += 1
						slid = math.max(slid, (is - hand.at).Magnitude)
					end
				end
			end
		end
		assert(pictures > 200, ("on the ground in only %d pictures"):format(pictures))
		assert(slid < 0.6, ("it slides by %.2f studs"):format(slid))
		assert(least > 1.7, ("a hand goes %.2f studs into the ground"):format(2 - least))
		assert(s.slaps >= 10, ("it struck the ground only %d times in seven seconds"):format(s.slaps))
	end)

	t.test("when it takes somebody its face is before theirs, and it goes down with them", function()
		for _, wet in { true, false } do
			local r = rig()
			local s = DrownedMotion.new(r)
			local at = CFrame.new(0, if wet then LEVEL - 0.5 else 5, 0)
			local eyes = at.Position + Vector3.new(0, if wet then 1.3 else 1.6, -2.7)
			local deepest, best = math.huge, math.huge
			for i = 0, 63 do
				local pose = DrownedMotion.step(s, TICK, at, { does = "Take", since = i * TICK, speed = 0, level = if wet then LEVEL else nil, near = 2.7, look = eyes, ground = flatGround })
				local head = at * (ClipPlayer.chest(r, pose) * ClipPlayer.link(r, pose, "Head")).Position
				if i >= 14 and i <= 20 then
					local off = head - eyes
					best = math.min(best, math.max(math.abs(off.X), math.abs(off.Y)))
					assert(off.Z > 0.9 and off.Z < 3.2, ("its head is %.2f studs before their eyes"):format(off.Z))
				end
				deepest = math.min(deepest, head.Y)
			end
			assert(best < 0.7, ("its head is %.2f studs beside or over their eyes"):format(best))
			if wet then
				assert(deepest < LEVEL - 0.6, "it does not go under")
			end
		end
	end)
end
