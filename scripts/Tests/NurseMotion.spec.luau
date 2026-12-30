--!strict
--[[
	NurseMotion.spec
	How the Nurse of the Pest House moves (Shared/Anim/NurseMotion), measured instead of looked at: no number that is none, nothing that
	jumps from one picture to the next, nothing that moves when she stands, the hem behind her, her hands where they are to be.

	Location: TestService.Tests.NurseMotion.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anim = ReplicatedStorage.Shared.Anim
local ClipPlayer = require(Anim.ClipPlayer)
local NurseMotion = require(Anim.NurseMotion)
local House: any = require(ReplicatedStorage.Config.PestHouse)

local D = House.Nurse.Drawn
local TICK = 1 / 60
local SOLE = 3.6
local SIDES: { [string]: number } = { Right = 1, Left = -1 }

-- a body a good deal taller than a man, its arms bent and laid one over the other at rest, the origin of its breast not in its middle
local function rig(): any
	local size = 1.4
	local a0: { [string]: CFrame }, a1: { [string]: CFrame }, joints: { [string]: any } = {}, {}, {}
	local function joint(name: string, x0: number, y0: number, x1: number, y1: number, turn: CFrame?)
		a0[name] = CFrame.new(x0 * size, y0 * size, 0) * (turn or CFrame.identity)
		a1[name] = CFrame.new(x1 * size, y1 * size, 0)
		joints[name] = true
	end
	local ASIDE = 0.5
	joint("LowerTorso", 0, 0.62, 0, 0.05)
	joint("UpperTorso", 0, 0.4, ASIDE, -0.84)
	joint("Head", ASIDE, 0.56, 0, -0.44, CFrame.Angles(math.rad(-7), 0, 0))
	for side, x in SIDES do
		joint(side .. "UpperArm", ASIDE + 0.5 * x, 0.28, -0.3 * x, 0.42, CFrame.Angles(math.rad(12), 0, 0))
		joint(side .. "LowerArm", 0, -0.4, 0, 0.4, CFrame.Angles(math.rad(75), math.rad(40 * x), 0))
		joint(side .. "Hand", 0, -0.45, 0, 0.15)
		joint(side .. "UpperLeg", 0.3 * x, -0.16, 0, 0.5)
		joint(side .. "LowerLeg", 0, -0.8, 0, 0.6)
		joint(side .. "Foot", 0, -0.64, 0, 0.15)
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

-- the pieces of her cloth that move, sewn on as the tool sews them
local function pieces(r: any): { [string]: any }
	local list: { [string]: any } = {}
	local m = NurseMotion.new(r, D, SOLE)
	for name, how in NurseMotion.CLOTH do
		local host = if how.hangs == "skirt" then "LowerTorso" else "Head"
		list[name] = { host = host, hangs = how.hangs, home = m.rest[host].Rotation:Inverse() * CFrame.new(0, -1, 0), at = how.at } -- (plumb)
	end
	return list
end

-- where her hands and her head are in her own space (y up from the floor, -Z the way she looks)
local function ends(r: any, pose: any): { [string]: Vector3 }
	local chest = CFrame.new(0, SOLE, 0) * ClipPlayer.chest(r, pose)
	return {
		Right = (chest * ClipPlayer.hand(r, pose, "Right")).Position,
		Left = (chest * ClipPlayer.hand(r, pose, "Left")).Position,
		Head = (chest * ClipPlayer.link(r, pose, "Head")).Position,
	}
end

--[[
	She goes `speed` studs a second along `way` (her own space) for so long. `each` sees every picture; answers where she is then.
]]
type Told = { seconds: number, speed: number, way: Vector3?, eyes: Vector3?, prey: Vector3? }
local function play(m: any, from: CFrame, parts: { Told }, each: (number, CFrame, any) -> ()): CFrame
	local at, t = from, 0
	for _, part in parts do
		local own = (part.way or -Vector3.zAxis) * part.speed * TICK
		for _ = 1, math.floor(part.seconds / TICK + 0.5) do
			at = at * CFrame.new(own)
			t += TICK
			each(t, at, NurseMotion.step(m, TICK, at, { eyes = if part.eyes then at * part.eyes else nil, prey = if part.prey then at * part.prey else nil }))
		end
	end
	return at
end

local HOME = CFrame.new(20, SOLE, -140) * CFrame.Angles(0, 1.1, 0)
local EYES = Vector3.new(2, 1.2, -9)
local FACE = Vector3.new(0.2, 4.6 - SOLE, -2.4) -- of somebody she has

return function(t: any)
	t.test("whatever she does, every number is one, and nothing of her jumps", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		local cloth, hosts = pieces(r), {}
		local last: { [string]: Vector3 }? = nil
		local most, name = 0, ""
		play(m, HOME, {
			{ seconds = 1, speed = 0, eyes = EYES },
			{ seconds = 2, speed = 17, eyes = EYES },
			{ seconds = 1.5, speed = 0, eyes = Vector3.new(-6, 1, -3) },
			{ seconds = 1.5, speed = 14, way = Vector3.zAxis, eyes = EYES },
			{ seconds = 1, speed = 30, eyes = EYES },
			{ seconds = 1, speed = 9, way = Vector3.xAxis },
			{ seconds = 1.6, speed = 0, prey = FACE },
			{ seconds = 1, speed = 0, eyes = EYES },
		}, function(at, _, pose)
			for part, c in pose do
				assert(sound(c), ("%s has no place at %.2f s"):format(part, at))
			end
			NurseMotion.hosts(m, pose, hosts)
			for piece, row in cloth do
				assert(sound(NurseMotion.cloth(m, hosts, row)), ("%s hangs nowhere at %.2f s"):format(piece, at))
			end
			local now = ends(r, pose)
			for part, p in now do
				local step = if last then (p - (last :: any)[part]).Magnitude else 0
				if step > most then
					most, name = step, ("%s at %.2f s"):format(part, at)
				end
			end
			last = now
		end)
		assert(most < 0.36, ("%s goes %.2f studs in one picture"):format(name, most))
	end)

	t.test("when she stands and nobody is there, nothing of her moves at all", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		local first: any = nil
		play(m, HOME, { { seconds = 1, speed = 0 }, { seconds = 6, speed = 0 } }, function(at, _, pose)
			if at > 1 then
				first = first or ends(r, pose)
				for part, p in ends(r, pose) do
					assert((p - first[part]).Magnitude < 1e-3, part .. " moves")
				end
			end
		end)
	end)

	t.test("her hands lie as they were laid, unless she comes quickly for somebody", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		local rest = ends(r, {})
		local function forward(told: Told): number
			local far = 0
			play(m, HOME, { told }, function(_, _, pose)
				far = ends(r, pose).Right.Z
			end)
			return far - rest.Right.Z
		end
		assert(math.abs(forward({ seconds = 2, speed = 7, eyes = EYES })) < 0.4, "far off she only goes")
		assert(math.abs(forward({ seconds = 2, speed = 14, way = Vector3.zAxis, eyes = EYES })) < 0.4, "nor when she gives way to a flame")
		local out = forward({ seconds = 2, speed = 17, eyes = EYES })
		assert(out < -0.7, ("she stretches them out before her: %.2f"):format(out))
		assert(math.abs(forward({ seconds = 2, speed = 0, eyes = EYES })) < 0.05, "and lays them back")
	end)

	t.test("the hem comes after her: all of her leans into the way she goes, the cloth hangs behind, and straight again when she stands", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		local cloth, hosts = pieces(r), {}
		-- the foot of the front fall of her gown, in her own space
		local function hem(pose: any): Vector3
			NurseMotion.hosts(m, pose, hosts)
			local row = cloth.GownFront
			return (CFrame.new(0, SOLE, 0) * hosts.LowerTorso * NurseMotion.cloth(m, hosts, row) * CFrame.new(0, -4, 0)).Position
		end
		local still: Vector3, going: Vector3, after: Vector3 = Vector3.zero, Vector3.zero, Vector3.zero
		play(m, HOME, { { seconds = 1, speed = 0 } }, function(_, _, pose)
			still = hem(pose)
		end)
		local far = play(m, HOME, { { seconds = 2.5, speed = 17 } }, function(_, _, pose)
			going = hem(pose)
			assert(ends(r, pose).Head.Z < ends(r, {}).Head.Z + 0.02, "her head is not left behind")
		end)
		play(m, far, { { seconds = 4, speed = 0 } }, function(_, _, pose)
			after = hem(pose)
		end)
		local trails = going.Z - still.Z
		assert(trails > 0.7 and trails < 2.4, ("it trails %.2f studs"):format(trails))
		assert((after - still).Magnitude < 0.03, ("%.2f studs from where it hung"):format((after - still).Magnitude))
	end)

	t.test("the veil before her face is never blown into it, the one behind her head never through her back", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		local cloth, hosts = pieces(r), {}
		local function lower(pose: any, name: string): number
			NurseMotion.hosts(m, pose, hosts)
			local c = CFrame.new(0, SOLE, 0) * hosts.Head * NurseMotion.cloth(m, hosts, cloth[name])
			return (c.Rotation * Vector3.new(0, -1, 0)).Z -- (its foot goes back: more than 0)
		end
		play(m, HOME, { { seconds = 2, speed = 17 } }, function(_, _, pose)
			assert(lower(pose, "FaceVeil") < 0.02, "into her face")
		end)
		play(m, HOME, { { seconds = 2, speed = 14, way = Vector3.zAxis } }, function(at, _, pose)
			if at > 1.6 then
				assert(lower(pose, "VeilNape") > -0.02, "through her back")
				assert(lower(pose, "FaceVeil") < -0.08, "going back, it is lifted from her face")
			end
		end)
	end)

	t.test("her face finds whoever is nearest, slowly, as far as a neck goes, and nobody behind her", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		play(m, HOME, { { seconds = 0.2, speed = 0, eyes = Vector3.new(6, 1, -6) } }, function() end)
		assert(math.abs(math.deg(m.yaw)) < 22, "not at once")
		play(m, HOME, { { seconds = 3, speed = 0, eyes = Vector3.new(6, 1, -6) } }, function() end)
		assert(math.abs(math.deg(m.yaw) + 45) < 4, ("%.0f"):format(math.deg(m.yaw)))
		play(m, HOME, { { seconds = 4, speed = 0, eyes = Vector3.new(-9, 1, 1) } }, function() end)
		assert(math.abs(math.deg(m.yaw) - D.Look.Side) < 3, ("%.0f"):format(math.deg(m.yaw)))
		play(m, HOME, { { seconds = 4, speed = 0, eyes = Vector3.new(0.5, 1, 9) } }, function() end)
		assert(math.abs(math.deg(m.yaw)) < 3, "she looks ahead")
	end)

	t.test("when both have stood for a while she lays her head to one side, and takes it up when she goes", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		play(m, HOME, { { seconds = 2.5, speed = 0, eyes = EYES } }, function() end)
		assert(math.deg(m.tilt) < 0.5)
		play(m, HOME, { { seconds = 7, speed = 0, eyes = EYES } }, function() end)
		assert(math.abs(math.deg(m.tilt) - D.Tilt.Degrees) < 1.5, ("%.1f"):format(math.deg(m.tilt)))
		play(m, HOME, { { seconds = 1.5, speed = 9, eyes = EYES } }, function() end)
		assert(math.deg(m.tilt) < 1.5)
	end)

	t.test("whom she takes she bends over, and her hands come to both sides of his face", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		local got: any = nil
		play(m, HOME, { { seconds = 0.5, speed = 17, eyes = EYES }, { seconds = 1, speed = 0, prey = FACE } }, function(_, _, pose)
			got = ends(r, pose)
		end)
		local prey = FACE + Vector3.new(0, SOLE, 0)
		local rest = ends(r, {})
		assert(rest.Head.Y - got.Head.Y > 0.25 and got.Head.Z < rest.Head.Z - 0.8, "she is bent over him")
		for side, x in SIDES do
			local d = got[side] - prey
			assert(d.X * x > 0.2 and d.Magnitude < 1.25, ("her %s hand is %.2f, %.2f, %.2f from his face"):format(side, d.X, d.Y, d.Z))
		end
	end)

	t.test("where she is suddenly somewhere else, nothing of her swings: she has been there all the time", function()
		local r = rig()
		local m = NurseMotion.new(r, D, SOLE)
		play(m, HOME, { { seconds = 2, speed = 17, eyes = EYES } }, function() end)
		play(m, HOME + Vector3.new(40, 0, 8), { { seconds = TICK, speed = 0, eyes = EYES } }, function() end)
		assert(m.x == 0 and m.z == 0 and m.clothX == 0 and m.clothZ == 0 and m.hands == 0)
	end)
end
