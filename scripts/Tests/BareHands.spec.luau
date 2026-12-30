--!strict
--[[
	BareHands.spec (2026-12-26)
	The dead carry nothing (the developer: "no sticks, sceptres, lances"), so what they do with their hands is all there is:
	every blow of theirs has a path for the hands that starts and ends at a hanging arm and lands in front of the body; a
	hand is turned the way it is said, whatever way it was drawn in its part; a body steps forward only as far as there is
	room; and one that goes to its knees is on its knees, not on the tips of its toes.

	Location: TestService.Tests.BareHands.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local ZombieAnims = require(ReplicatedStorage.Shared.Anim.ZombieAnims)
local ZombieMotion = require(ReplicatedStorage.Shared.Anim.ZombieMotion)
local Enemies: any = require(ReplicatedStorage.Config.Enemies)

-- A whole standing body of plain parts, its soles 2.75 studs under the root.
local function body(): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3): Part
		local p = Instance.new("Part")
		p.Name, p.Size = name, size
		p.Parent = model
		return p
	end
	local function joint(name: string, a: Part, b: Part, c0: Vector3, c1: Vector3)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1 = name, a, b
		m.C0, m.C1 = CFrame.new(c0), CFrame.new(c1)
		m.Parent = b
	end
	local V = Vector3.new
	local root = part("HumanoidRootPart", V(2, 5.5, 1))
	local hips = part("LowerTorso", V(1.4, 0.6, 0.9))
	local chest = part("UpperTorso", V(1.7, 1.6, 0.9))
	local head = part("Head", V(1, 1.1, 1))
	joint("Root", root, hips, V(0, 0, 0), V(0, 0, 0))
	joint("Waist", hips, chest, V(0, 0.3, 0), V(0, -0.8, 0))
	joint("Neck", chest, head, V(0, 0.8, 0), V(0, -0.5, 0))
	for _, side in { "Right", "Left" } do
		local s = if side == "Right" then 1 else -1
		local upperArm, lowerArm, hand = part(side .. "UpperArm", V(0.5, 1.2, 0.5)), part(side .. "LowerArm", V(0.45, 1, 0.45)), part(side .. "Hand", V(0.4, 0.5, 0.3))
		joint(side .. "Shoulder", chest, upperArm, V(s, 0.6, 0), V(0, 0.5, 0))
		joint(side .. "Elbow", upperArm, lowerArm, V(0, -0.6, 0), V(0, 0.5, 0))
		joint(side .. "Wrist", lowerArm, hand, V(0, -0.5, 0), V(0, 0.25, 0))
		local upperLeg, lowerLeg, foot = part(side .. "UpperLeg", V(0.7, 1.2, 0.7)), part(side .. "LowerLeg", V(0.6, 1.1, 0.6)), part(side .. "Foot", V(0.6, 0.3, 1.1))
		joint(side .. "Hip", hips, upperLeg, V(0.4 * s, -0.2, 0), V(0, 0.6, 0))
		joint(side .. "Knee", upperLeg, lowerLeg, V(0, -0.6, 0), V(0, 0.55, 0))
		joint(side .. "Ankle", lowerLeg, foot, V(0, -0.55, 0), V(0, 0.1, 0.3))
	end
	model.PrimaryPart = root
	return model
end

return function(t)
	t.test("none of the dead holds anything but the King his sword (a bow is only for a living one)", function()
		for unit, style in ZombieAnims.STYLE do
			assert(unit == "the_king" or (style.hold == "bow" and not string.find(unit, "^undead_")), unit .. " holds " .. style.hold)
			assert(style.twoHands == nil, unit .. " holds something with both hands")
		end
	end)

	t.test("every blow with bare hands has its paths: nothing at the start, all of it at the hit, nothing at the end", function()
		local time = { windup = 0.8, strike = 0.15, recover = 0.6 }
		for unit, kind in ZombieAnims.KIND do
			if ZombieAnims.STYLE[unit] then
				continue
			end
			for _, k in { kind, table.unpack(ZombieAnims.VARIANTS[unit] or {}) } do
				if k == "bash" then
					continue -- the sentinel's old blow, with a shield (he is only in the opening film now)
				end
				local track = ZombieAnims.handTrack(k, time)
				assert(track, unit .. ": no hands for " .. k)
				local reached = false
				for side, keys in track do
					assert(keys[1].w == 0 and keys[#keys].w == 0, k .. " " .. side .. " does not begin and end at the hanging arm")
					for i = 2, #keys do
						assert(keys[i].time >= keys[i - 1].time, k .. " " .. side .. ": its keys are out of order")
					end
					for _, key in keys do
						assert(key.p.Y > 0 and key.p.Y < 7 and math.abs(key.p.X) < 2.6, k .. " " .. side .. " leaves the body's own space")
						if key.aim == 1 and key.p.Z < -2.5 and key.w > 0.8 then
							reached = true
						end
					end
				end
				assert(reached, k .. " never reaches out in front")
			end
		end
	end)

	t.test("a unit's blows go at its own pace, the leaders' at the pace their trial says", function()
		local timings = ZombieAnims.timings(Enemies, { plague_doctor = { Windup = 0.9, Strike = 0.2, Recover = 1.5 } })
		assert(timings["shove@undead_shambler"].windup == Enemies.undead_shambler.AI.Windup)
		assert(timings["seize@plague_doctor"].recover == 1.5, "the Doctor has no pace of his own")
		assert(timings["draw@cured_villager_bow"], "the cured archer does not draw his bow")
	end)

	t.test("the room between two bodies: a whole step from afar, hardly one from near, and never through them", function()
		local model = body()
		local rig = ClipPlayer.rig(model) :: ClipPlayer.Rig
		local motion = ZombieMotion.new(rig, model.PrimaryPart :: BasePart, "undead_shambler", 1, 3)
		local last = 0
		for _, away in { 2, 3.5, 4.5, 8 } do
			local pose: { [string]: CFrame } = { LowerTorso = CFrame.new(0, -0.3, -1.7) }
			local step = ZombieMotion.room(motion, pose, CFrame.new(), Vector3.new(0, 1, -away))
			assert(step >= last and step >= 0.2 and step <= 1, ("the step at %.1f studs is %.2f"):format(away, step))
			assert(-pose.LowerTorso.Z <= math.max(0.16, away - 1.5), "its hips are inside the other one")
			last = step
		end
		assert(last == 1, "from afar it does not take its whole step")
		model:Destroy()
	end)

	t.test("in a light it cannot bear: both hands before its face, the chest leant back, and so it stays", function()
		local model = body()
		local rig = ClipPlayer.rig(model) :: ClipPlayer.Rig
		local motion = ZombieMotion.new(rig, model.PrimaryPart :: BasePart, "undead_shambler", 1, 3)
		local set = ZombieAnims.build(ClipPlayer, {})
		local track, clip = set.hands.shade :: any, set.attack.shade
		local before: { [string]: Vector3 } = {}
		for _, at in { 0.4, 1.5 } do
			local pose: { [string]: CFrame } = {}
			ClipPlayer.sample(clip, math.min(at, clip.length), pose, 1)
			ZombieMotion.hands(motion, rig, pose, CFrame.new(), track, at, 1, nil)
			local chest = ClipPlayer.chest(rig, pose)
			local face = chest * ClipPlayer.link(rig, pose, "Head")
			assert(chest.UpVector.Z > 0.08, "it does not lean back from the light")
			for _, side in { "Right", "Left" } do
				local hand = (chest * ClipPlayer.hand(rig, pose, side)).Position
				local away = hand - face.Position
				assert(hand.Z < face.Position.Z - 0.35, ("the %s hand is not before the face (%.2f)"):format(side, away.Z))
				assert(away.Magnitude < 2.1, ("the %s hand is %.2f studs from the face"):format(side, away.Magnitude))
				assert(before[side] == nil or (before[side] - hand).Magnitude < 0.02, "it does not stay so")
				before[side] = hand
			end
		end
		model:Destroy()
	end)

	t.test("a hand drawn aslant in its part is turned back; one that says nothing is its part", function()
		local model = body()
		local aslant = CFrame.Angles(0.4, 0.2, -0.7)
		model:FindFirstChild("RightHand"):SetAttribute("BulkFrame", aslant + Vector3.new(0, 0.1, 0))
		local rig = ClipPlayer.rig(model) :: ClipPlayer.Rig
		local off = ClipPlayer.palm(rig, "Right") * aslant
		assert(off.Position.Magnitude < 1e-4 and (off.LookVector - Vector3.new(0, 0, -1)).Magnitude < 1e-4, "the palm does not undo the slant")
		assert(ClipPlayer.palm(rig, "Left") == CFrame.identity)
		model:Destroy()
	end)

	t.test("on its knees: both knees on the floor, the shins behind them, nothing under it", function()
		local model = body()
		local rig = ClipPlayer.rig(model) :: ClipPlayer.Rig
		local motion = ZombieMotion.new(rig, model.PrimaryPart :: BasePart, "undead_shambler", 1, 3)
		local clip = ZombieAnims.falls(ClipPlayer)[3]
		local floor = -motion.ground
		for _, at in { 0.55, 0.65, 0.8 } do -- (after that it begins to tip onto its side)
			local pose: { [string]: CFrame } = {}
			ClipPlayer.sample(clip, at, pose, 1)
			ZombieMotion.lie(motion, rig, pose, 1, 1 / 60)
			local hips = ClipPlayer.link(rig, pose, "LowerTorso")
			for _, side in { "Right", "Left" } do
				local thigh = hips * ClipPlayer.link(rig, pose, side .. "UpperLeg")
				local shin = thigh * ClipPlayer.link(rig, pose, side .. "LowerLeg")
				local foot = shin * ClipPlayer.link(rig, pose, side .. "Foot")
				local knee, ankle = (thigh * rig.a0[side .. "LowerLeg"]).Position, (shin * rig.a0[side .. "Foot"]).Position
				assert(math.abs(knee.Y - floor - 0.3) < 0.2, ("%s knee %.2f off the floor at %.2f s"):format(side, knee.Y - floor - 0.3, at))
				assert(ankle.Y - floor < 0.5 and ankle.Z > knee.Z + 0.6, side .. " shin does not lie behind the knee")
				assert(foot.Position.Y > floor - 0.05, side .. " foot is under the floor")
			end
		end
		model:Destroy()
	end)

	--[[
		Until 2026-12-26 the foot that stayed behind waited for its turn, and the hips went down by six tenths of a leg to
		reach it: every one of the dead did the splits each time it set off, and nobody had looked at anything but the walk.
	]]
	t.test("setting off from standing: a short step, and the body stays up over its feet", function()
		local function deepest(model: Model, kind: string, variant: number, pace: number): (number, number)
			local rig = ClipPlayer.rig(model) :: ClipPlayer.Rig
			local motion = ZombieMotion.new(rig, model.PrimaryPart :: BasePart, kind, variant, 3)
			local at = CFrame.new(0, motion.ground, 0)
			local dt, most, before = 1 / 60, 0, 0
			for i = 1, 150 do
				local time = (i - 60) * dt -- it stands for a second, then goes as the server lets it (Domain/Pace)
				local v = if time <= 0 then 0 else pace * math.min(1, 0.2 + time / 0.5) -- Pace.FROM, Pace.SECONDS
				at *= CFrame.new(0, 0, -v * dt)
				local pose: { [string]: CFrame } = {}
				ZombieMotion.body(motion, pose, dt, at, false, nil)
				ZombieMotion.legs(motion, rig, pose, dt, at)
				if time > 0 then
					most = math.max(most, motion.drop / motion.leg)
				else
					before = motion.landed
				end
			end
			return most, motion.landed - before
		end
		-- the plain body has short legs, straight at the knee: it goes down further than any real one
		local plain = body()
		for _, way in { { "undead_shambler", 1, 9, 0.36 }, { "undead_shambler", 5, 9, 0.36 }, { "undead_knight", 1, 8, 0.36 }, { "undead_runner", 1, 15, 0.46 } } do
			local kind, variant, pace, limit = way[1] :: string, way[2] :: number, way[3] :: number, way[4] :: number
			local down, steps = deepest(plain, kind, variant, pace)
			assert(down < limit, ("%s %d goes down %.0f%% of a leg as it sets off"):format(kind, variant, down * 100))
			assert(steps >= 3, ("%s %d took %d steps in a second and a half"):format(kind, variant, steps))
		end
		plain:Destroy()
		-- and the real ones, where they are
		local assets = ServerStorage:FindFirstChild("Assets")
		local store = assets and assets:FindFirstChild("Undead")
		for unit, def in if store then Enemies else {} do
			for _, name in def.Body or {} do
				local one = (store :: Instance):FindFirstChild(name)
				if one and one:IsA("Model") and one:GetAttribute("Hangs") and def.AI then
					local down = deepest(one, unit, 1, def.AI.MoveSpeed)
					assert(down < 0.3, ("%s as %s goes down %.0f%% of a leg as it sets off"):format(name, unit, down * 100))
				end
			end
		end
	end)

	t.test("at the first sight of you nobody opens the arms wide", function()
		local model = body()
		local rig = ClipPlayer.rig(model) :: ClipPlayer.Rig
		local set = ZombieAnims.build(ClipPlayer, ZombieAnims.timings(Enemies))
		for n, clip in set.aggro do
			for i = 0, 20 do
				local pose: { [string]: CFrame } = {}
				ClipPlayer.sample(clip, clip.length * i / 20, pose, 1)
				for _, side in { "Right", "Left" } do
					local arm = pose[side .. "UpperArm"]
					local out = if arm then math.deg(math.asin(math.clamp(math.abs(arm.YVector.X), 0, 1))) else 0
					assert(out < 14, ("cry %d: the %s arm is %.0f degrees out from the side"):format(n, side, out))
				end
			end
		end
		assert(rig ~= nil)
		model:Destroy()
	end)

	t.test("every body a unit may wear is in the library (where the library is)", function()
		local assets = ServerStorage:FindFirstChild("Assets")
		local store = assets and assets:FindFirstChild("Undead")
		if not store then
			return -- the lobby has none
		end
		for unit, def in Enemies do
			for _, name in def.Body or {} do
				assert(store:FindFirstChild(name), unit .. " wears " .. name .. ", which is not there")
			end
		end
	end)
end
