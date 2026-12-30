--!strict
--[[
	SwordMoves.spec
	The sword as it cuts (Shared/Anim/SwordMoves) and the hands that are put on it (Shared/Anim/ViewArms, WeaponPose), measured
	instead of looked at: at the moment of the blow the EDGE leads, the blade is in the middle of your own picture, before the
	blow it is out of the way of whoever is struck, no point goes into the ground, nothing jumps, a cut begins where the blade
	is with the speed it has, the four cuts go round in their order, and a hand that is told where the hilt is has it there.

	Location: TestService.Tests.SwordMoves.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Anim = ReplicatedStorage.Shared.Anim
local ClipPlayer = require(Anim.ClipPlayer)
local PlayerActionAnims = require(Anim.PlayerActionAnims)
local SwordMoves = require(Anim.SwordMoves)
local ViewArms = require(Anim.ViewArms)
local WeaponPose = require(Anim.WeaponPose)
local Shield: any = require(ReplicatedStorage.Config.Shield)

local CUTS = { "sword_fell", "sword_back", "sword_crown" }
local LONGEST = 5.4 -- studs from the fist to the point of the longest sword there is
local OUTER = 3.5 -- the middle of the half that cuts
local GROUND = -3.2 -- under a body's middle
local TICK = 1 / 240

-- the square R15 body, as measured on one (studs)
local function squareRig(): any
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z)
	end
	local a0: { [string]: CFrame } = {
		LowerTorso = at(0, -1, 0), UpperTorso = at(0, 0.2, 0), Head = at(0, 0.85, 0),
		RightUpperArm = at(0.97, 0.6, 0), RightLowerArm = at(0, -0.36, 0), RightHand = at(0, -0.53, 0),
		LeftUpperArm = at(-0.97, 0.6, 0), LeftLowerArm = at(0, -0.36, 0), LeftHand = at(0, -0.53, 0),
		RightUpperLeg = at(0.5, -0.2, 0), RightLowerLeg = at(0, -0.4, 0), RightFoot = at(0, -0.55, 0),
		LeftUpperLeg = at(-0.5, -0.2, 0), LeftLowerLeg = at(0, -0.4, 0), LeftFoot = at(0, -0.55, 0),
	}
	local a1: { [string]: CFrame } = {
		LowerTorso = at(0, -0.2, 0), UpperTorso = at(0, -0.85, 0), Head = at(0, -0.58, 0),
		RightUpperArm = at(-0.5, 0.42, 0), RightLowerArm = at(0, 0.27, 0), RightHand = at(0, 0.13, 0),
		LeftUpperArm = at(0.5, 0.42, 0), LeftLowerArm = at(0, 0.27, 0), LeftHand = at(0, 0.13, 0),
		RightUpperLeg = at(0, 0.42, 0), RightLowerLeg = at(0, 0.38, 0), RightFoot = at(0, 0.1, 0),
		LeftUpperLeg = at(0, 0.42, 0), LeftLowerLeg = at(0, 0.38, 0), LeftFoot = at(0, 0.1, 0),
	}
	return { joints = {}, a0 = a0, a1 = a1, character = nil, count = 15, complete = true }
end

local IN_HAND = CFrame.new(0, -0.7, 0) * CFrame.Angles(math.rad(-50), math.rad(90), 0) -- the starter sword's own grip

local handAt: (eye: boolean, name: string, t: number) -> SwordMoves.Hand

-- Where the hand is when a move begins, as the game begins it: a cut in the guard, the draw at the hip, and the blade is
-- thrown back from stone out of the middle of any cut, with the speed it has there.
local function starts(eye: boolean, name: string): { SwordMoves.Hand }
	local list: { SwordMoves.Hand } = {}
	if name == "sword_stone" then
		for _, cut in SwordMoves.CHAIN do
			for _, late in { 0, 0.03, 0.06 } do
				local at = SwordMoves.BODY[cut].hit + late
				local before, hand = handAt(eye, cut, at - 1 / 60), handAt(eye, cut, at)
				SwordMoves.pace(hand, before.p, before.d, 1 / 60)
				table.insert(list, hand)
			end
		end
		return list
	end
	local hand = SwordMoves.hand()
	SwordMoves.guard(eye, 0, {}, hand)
	if name == "sword_draw" then
		hand.p = if eye then SwordMoves.HIP_EYE else SwordMoves.HIP_BODY
		hand.d, hand.x = SwordMoves.HIP_LOOK.Unit, Vector3.new(0, 0.86, 0.5).Unit
	end
	table.insert(list, hand)
	return list
end

-- the move as it is made and back into the guard: calls `each(t, hand)` all along, once for every way it can begin
local function along(eye: boolean, name: string, each: (t: number, hand: SwordMoves.Hand) -> ())
	local move = (if eye then SwordMoves.EYE else SwordMoves.BODY)[name]
	for _, start in starts(eye, name) do
		local guard, hand = SwordMoves.hand(), SwordMoves.hand()
		SwordMoves.guard(eye, 0, {}, guard)
		SwordMoves.guard(eye, 0, {}, hand)
		local run = SwordMoves.begin(move, start)
		local t = 0
		while t <= move.length do
			SwordMoves.sample(run, t, guard, hand)
			each(t, hand)
			t += TICK
		end
	end
end

function handAt(eye: boolean, name: string, t: number): SwordMoves.Hand
	local move = (if eye then SwordMoves.EYE else SwordMoves.BODY)[name]
	local guard, hand = SwordMoves.hand(), SwordMoves.hand()
	SwordMoves.guard(eye, 0, {}, guard)
	SwordMoves.guard(eye, 0, {}, hand)
	SwordMoves.sample(SwordMoves.begin(move, hand), t, guard, hand)
	return hand
end

-- which way the cutting half of the blade is going at `t`
local function going(eye: boolean, name: string, t: number): Vector3
	local a, b = handAt(eye, name, t - 0.006), handAt(eye, name, t + 0.006)
	return ((b.p + b.d * OUTER) - (a.p + a.d * OUTER)) / 0.012
end

local TALL = math.tan(math.rad(40)) -- the picture is 80 degrees high
local WIDE = TALL * 16 / 9

local function seen(at: Vector3): boolean
	return at.Z < -0.1 and math.abs(at.Y / at.Z) < TALL and math.abs(at.X / at.Z) < WIDE
end

local function sound(v: Vector3): boolean
	return v == v and v.Magnitude < 100
end

return function(t: any)
	t.test("every attack of a blade is written for your own eyes and for everybody else's, with the blow at one moment", function()
		for kindName, kind in PlayerActionAnims.KINDS :: any do
			if not kind.blade then
				continue
			end
			for _, name in kind.attacks do
				local eye, body = SwordMoves.EYE[name], SwordMoves.BODY[name]
				assert(eye ~= nil and body ~= nil, kindName .. ": " .. name .. " is not written twice")
				assert(eye.hit == body.hit and eye.back == body.back and eye.length == body.length, name .. ": the two do not keep the same time")
				assert(eye.heard < eye.hit and eye.hit < eye.back and eye.back < eye.length, name .. ": heard, then struck, then home")
				assert(PlayerActionAnims.CONTACT[name] == body.hit, name .. ": what shows a blow does not know when it is struck")
			end
		end
	end)

	t.test("no two cuts of one weapon last the same (the house rule)", function()
		for kindName, kind in PlayerActionAnims.KINDS :: any do
			local seenLengths: { [number]: string } = {}
			for _, name in if kind.blade then kind.attacks else {} do
				local key = math.round(SwordMoves.BODY[name].length * 1000)
				assert(seenLengths[key] == nil, kindName .. ": " .. name .. " lasts as long as " .. tostring(seenLengths[key]))
				seenLengths[key] = name
			end
		end
	end)

	t.test("nothing in a move jumps, and the blade's frame is always a true one", function()
		for _, eye in { true, false } do
			local set: { [string]: any } = if eye then SwordMoves.EYE else SwordMoves.BODY
			for name in set do
				local lastP: Vector3?, lastD: Vector3?, lastX: Vector3? = nil, nil, nil
				along(eye, name, function(at, hand)
					if at == 0 then
						lastP, lastD, lastX = nil, nil, nil -- it begins again, another way
					end
					local where = ("%s (%s) at %.3f"):format(name, if eye then "eyes" else "body", at)
					assert(sound(hand.p) and sound(hand.d) and sound(hand.x), where .. ": not a number")
					assert(math.abs(hand.d.Magnitude - 1) < 1e-3 and math.abs(hand.x.Magnitude - 1) < 1e-3, where .. ": not unit vectors")
					assert(math.abs(hand.d:Dot(hand.x)) < 1e-3, where .. ": the edge does not stand across the blade")
					if lastP and lastD and lastX then
						assert((hand.p - lastP).Magnitude < 60 * TICK, ("%s: the fist jumps %.2f studs"):format(where, (hand.p - lastP).Magnitude))
						assert((hand.d - lastD).Magnitude < 60 * TICK, ("%s: the point jumps"):format(where))
						assert((hand.x - lastX).Magnitude < 75 * TICK, ("%s: the edge flips by %.2f"):format(where, (hand.x - lastX).Magnitude))
					end
					lastP, lastD, lastX = hand.p, hand.d, hand.x
				end)
			end
		end
	end)

	t.test("at the blow the edge leads, and the thrust goes home by the point", function()
		for _, eye in { true, false } do
			local whose = if eye then " (eyes)" else " (body)"
			for _, name in CUTS do
				local move = SwordMoves.EYE[name]
				for _, at in { move.hit - 0.015, move.hit, move.hit + 0.015 } do
					local hand = handAt(eye, name, at)
					local go = going(eye, name, at)
					local across = go - hand.d * go:Dot(hand.d)
					assert(go.Magnitude > 25, ("%s%s: at %.3f the edge only goes %.0f studs a second"):format(name, whose, at, go.Magnitude))
					local lead = across.Unit:Dot(hand.x)
					assert(lead > 0.8, ("%s%s: at %.3f it strikes with the flat (%.2f)"):format(name, whose, at, lead))
				end
			end
			local hand = handAt(eye, "sword_thrust", SwordMoves.EYE.sword_thrust.hit)
			local go = going(eye, "sword_thrust", SwordMoves.EYE.sword_thrust.hit)
			assert(go.Magnitude > 9 and go.Unit:Dot(hand.d) > 0.9, "the thrust" .. whose .. " does not go where the point looks")
		end
	end)

	t.test("in your own picture: the blade goes through the middle at the blow, and hides nobody while it is wound up", function()
		for _, name in SwordMoves.CHAIN do
			local move = SwordMoves.EYE[name]
			local hand = handAt(true, name, move.hit)
			local inside, nearest = 0, math.huge
			for i = 1, 9 do
				local at = hand.p + hand.d * (0.5 * i)
				if seen(at) then
					inside += 1
				end
				-- how far from the dot it passes, as a share of half the picture's height
				if at.Z < -0.1 then
					nearest = math.min(nearest, Vector2.new(at.X / -at.Z, at.Y / -at.Z).Magnitude / TALL)
				end
			end
			assert(inside >= 6, ("%s: only %d of 9 points of the blade are in the picture at the blow"):format(name, inside))
			assert(nearest < 0.45, ("%s: at the blow it passes %.2f of the picture's half away from the dot"):format(name, nearest))
			-- just before it falls the middle of the picture is free (the thrust looks at its man from the hip)
			if name ~= "sword_thrust" then
				local wound = handAt(true, name, move.times[3])
				for i = 1, 10 do
					local at = wound.p + wound.d * (0.5 * i)
					local off = Vector2.new(at.X / -at.Z, at.Y / -at.Z).Magnitude / TALL
					assert(at.Z >= -0.1 or off > 0.5, ("%s: wound up it stands before whoever is to be struck"):format(name))
				end
			end
		end
	end)

	t.test("no point goes into the ground, not even of the longest sword", function()
		for name in SwordMoves.BODY do
			along(false, name, function(at, hand)
				local point = hand.p + hand.d * LONGEST
				local height = point.Y - (hand.body.dip or 0) - GROUND
				assert(height > 0.05, ("%s at %.3f: the point is %.2f studs over the ground"):format(name, at, height))
			end)
		end
	end)

	t.test("a cut begins where the blade is, with the speed it has", function()
		local guard, hand = SwordMoves.hand(), SwordMoves.hand()
		for _, eye in { true, false } do
			local set = if eye then SwordMoves.EYE else SwordMoves.BODY
			for _, first in SwordMoves.CHAIN do
				for _, second in SwordMoves.CHAIN do
					for _, when in { 0.1, 0.3, 0.62 } do
						SwordMoves.guard(eye, 0, {}, guard)
						SwordMoves.guard(eye, 0, {}, hand)
						local run = SwordMoves.begin(set[first], hand)
						SwordMoves.sample(run, when - 1 / 60, guard, hand)
						local wasP, wasD = hand.p, hand.d
						SwordMoves.sample(run, when, guard, hand)
						SwordMoves.pace(hand, wasP, wasD, 1 / 60)
						local p, d, x, vp = hand.p, hand.d, hand.x, hand.vp
						local following = SwordMoves.begin(set[second], hand)
						SwordMoves.sample(following, 0, guard, hand)
						local what = ("%s into %s after %.2f"):format(first, second, when)
						assert((hand.p - p).Magnitude < 1e-3 and (hand.d - d).Magnitude < 2e-3 and (hand.x - x).Magnitude < 2e-3, what .. ": the blade jumps")
						SwordMoves.sample(following, 0.002, guard, hand)
						local speed = (hand.p - p) / 0.002
						local wanted = if vp.Magnitude > 16 then vp.Unit * 16 else vp
						assert((speed - wanted).Magnitude < 4, ("%s: it had %.1f studs a second and goes on with %.1f"):format(what, wanted.Magnitude, speed.Magnitude))
					end
				end
			end
		end
	end)

	t.test("the four cuts go round in their order; left alone, the backhand is left out", function()
		local chain = SwordMoves.CHAIN
		local last, done = 0, {}
		for _ = 1, 6 do
			last = SwordMoves.next(chain, last, 0.6)
			table.insert(done, chain[last])
		end
		assert(table.concat(done, " ") == "sword_fell sword_back sword_crown sword_thrust sword_fell sword_back", table.concat(done, " "))
		assert(chain[SwordMoves.next(chain, 1, 3)] == "sword_crown", "gone home to the right it does not begin on the left")
		assert(SwordMoves.next({ "sword_fell" }, 1, 0.6) == 1, "a weapon with one cut makes that one")
	end)

	t.test("the picture goes with the blow and is home again: small, and nothing left of it", function()
		local out: { [string]: number } = {}
		for _, name in SwordMoves.CHAIN do
			assert(not SwordMoves.view(name, -0.01, out), name .. ": nothing before it begins")
			assert(not SwordMoves.view(name, 5, out), name .. ": nothing long after")
			local at, felt = 0, 0
			local lastPitch = 0
			while SwordMoves.view(name, at, out) do
				assert(math.abs(out.pitch) < 4 and math.abs(out.yaw) < 2.6 and math.abs(out.roll) < 3.2, name .. ": it throws the dot off whoever is struck")
				assert(math.abs(out.up) < 0.25 and math.abs(out.ahead) < 0.3, name .. ": it throws the eyes about")
				assert(at == 0 or math.abs(out.pitch - lastPitch) < 60 * TICK, name .. ": it jumps")
				felt = math.max(felt, math.abs(out.pitch) + math.abs(out.yaw))
				lastPitch = out.pitch
				at += TICK
			end
			assert(felt > 0.8, name .. ": it is not felt")
			local rest = math.abs(out.pitch) + math.abs(out.yaw) + math.abs(out.roll) + math.abs(out.up) + math.abs(out.ahead)
			assert(rest < 0.02, ("%s: %.3f of it is left when it ends"):format(name, rest))
		end
	end)

	t.test("the scratch runs the way the edge went", function()
		local function way(name: string): Vector3
			local v = SwordMoves.stroke(name)
			assert(v ~= nil and math.abs(v.Magnitude - 1) < 1e-3, name)
			return v
		end
		assert(way("sword_fell").X < -0.4 and way("sword_fell").Y < 0, "the first falls to the left")
		assert(way("sword_back").X > 0.8, "the backhand goes to the right")
		assert(way("sword_crown").Y < -0.7, "the third straight down")
		assert(way("sword_thrust").Z < -0.8, "the thrust ahead")
		assert(SwordMoves.stroke("sword_draw") == nil, "drawing it strikes nobody")
	end)

	t.test("whatever the body is about, the sword is held soundly", function()
		local hand = SwordMoves.hand()
		for _, eye in { true, false } do
			for bits = 0, 31 do
				local mood: { [string]: number } = {}
				for i, name in { "rest", "duck", "run", "shield", "wall" } do
					mood[name] = if bit32.btest(bits, bit32.lshift(1, i - 1)) then 1 else 0
				end
				for now = 0, 9 do
					SwordMoves.guard(eye, now * 0.7, mood, hand)
					assert(sound(hand.p) and math.abs(hand.d.Magnitude - 1) < 1e-3 and math.abs(hand.d:Dot(hand.x)) < 1e-3, "a hold is broken")
				end
			end
		end
		-- a wall before the eyes: the point goes up and back
		local free, near = SwordMoves.hand(), SwordMoves.hand()
		SwordMoves.guard(true, 0, {}, free)
		SwordMoves.guard(true, 0, { wall = 1 }, near)
		assert(near.d.Z > free.d.Z + 0.5 and near.d.Y > 0.7, "before a wall the blade stands up")
	end)

	--======================================================================
	-- The arms
	--======================================================================
	t.test("in your own picture the hilt is exactly where it is told, all through every cut", function()
		local rig = squareRig()
		local eyes = CFrame.new(0, 1.45, -0.2) -- in the chest's space
		local home = rig.a0.RightUpperArm
		for name in SwordMoves.EYE do
			along(true, name, function(at, hand)
				local want = eyes * SwordMoves.frame(hand.p, hand.d, hand.x)
				local pose: { [string]: CFrame } = {}
				local seat = ViewArms.place(rig, pose, "Right", IN_HAND, want, eyes * Vector3.new(0.85, -1.05, 0.25), Vector3.new(0.6, -0.8, 0.2))
				assert(seat ~= nil, name .. ": no arm")
				assert(rig.a0.RightUpperArm == home, "the rig keeps its own shoulder")
				rig.a0.RightUpperArm = seat
				local got = ClipPlayer.hand(rig, pose, "Right") * IN_HAND
				rig.a0.RightUpperArm = home
				local off = (got.Position - want.Position).Magnitude
				assert(off < 0.01, ("%s at %.3f: the hilt is %.3f studs from where it should be"):format(name, at, off))
				assert(got.YVector:Dot(want.YVector) > 0.9999 and got.XVector:Dot(want.XVector) > 0.9999, ("%s at %.3f: it is turned"):format(name, at))
			end)
		end
	end)

	t.test("in your own picture the shield is exactly where it is told", function()
		local rig = squareRig()
		local eyes = CFrame.new(0, 1.45, -0.2)
		local home = rig.a0.LeftUpperArm
		for name, place in Shield.Places.Eye do
			local want: CFrame = eyes * place
			local pose: { [string]: CFrame } = {}
			local seat = ViewArms.placeLower(rig, pose, "Left", Shield.Arm.At, want)
			assert(seat ~= nil, name .. ": no arm")
			rig.a0.LeftUpperArm = seat
			local got = ClipPlayer.link(rig, pose, "LeftUpperArm") * ClipPlayer.link(rig, pose, "LeftLowerArm") * Shield.Arm.At
			rig.a0.LeftUpperArm = home
			assert((got.Position - want.Position).Magnitude < 0.01, name .. ": the shield is not where it is told")
			assert(got.LookVector:Dot(want.LookVector) > 0.9999 and got.YVector:Dot(want.YVector) > 0.9999, name .. ": it is turned")
		end
	end)

	-- (the developer, 2026-12-30: "near the chest, but not taking the screen: a few centimetres above the life bar, not as far
	-- as the bag, a very small gap; as it is now, only straighter, more in line")
	t.test("in your own picture the shield stands straight in its corner, clear of the bag, on every screen", function()
		local places = Shield.Places
		-- where a point is in the picture: across from the middle and up from it, in halves of the picture's height
		local function at(p: Vector3, fov: number): (number, number)
			local half = math.tan(math.rad(fov) / 2)
			return p.X / -p.Z / half, p.Y / -p.Z / half
		end
		local boards = { Vector3.new(1.022, 1.275, 0), Vector3.new(0.826, 1.38, 0), Vector3.new(1.145, 1.431, 0) }
		local screens = { { 1920, 1080 }, { 1366, 768 }, { 2560, 1440 }, { 1024, 768 }, { 844, 390 } }
		for name, place in places.Eye do
			assert(place.LookVector.Z < -0.99 and math.abs(place.RightVector.Y) < 0.03, name .. ": it is crooked")
			for _, own in boards do
				for _, screen in screens do
					for _, fov in { 60, 80, 100 } do
						local bag = 137 / (screen[2] / 2) -- its left edge, 137 pixels left of the middle
						local set = ViewArms.framed(place, places.Corner, own, fov, bag + places.Gap / (screen[2] / 2))
						local x, y = at(set * own, fov)
						assert(x < -bag - 0.01, ("%s: on %d x %d it reaches the bag"):format(name, screen[1], screen[2]))
						assert(y < -0.25, name .. ": it takes the screen")
						assert((set.Rotation * place.Rotation:Inverse()).LookVector.Z < -0.9999, name .. ": it is turned")
					end
				end
			end
		end
		-- the height of its upper rim (0 the top of the picture, 1 the bottom): ready a little above the life bar (0.9), lower
		-- when nobody fights or when you run, higher when it is raised, and even then under whoever comes
		local function rim(place: CFrame): number
			local _, y = at(place * Vector3.new(0, 1.27, -0.3), 80)
			return 0.5 - 0.5 * y
		end
		local eye = places.Eye
		assert(rim(eye.Low) > 0.7 and rim(eye.Low) < 0.8, "ready it is a little above the life bar")
		assert(rim(eye.Hang) > rim(eye.Low) and rim(eye.Run) > rim(eye.Low), "lower at rest and in a run")
		assert(rim(eye.Up) > 0.58 and rim(eye.Up) < rim(eye.Low) - 0.06, "raised it goes up, and whoever comes is seen over it")
	end)

	t.test("as everybody else sees it: at the blow the fist has the hilt, the feet stand on the ground", function()
		for _, name in SwordMoves.CHAIN do
			local rig = squareRig()
			local move = SwordMoves.BODY[name]
			local hand = handAt(false, name, move.hit)
			local pose: { [string]: CFrame } = {}
			WeaponPose.stance(rig, pose, hand.body, 1, 1)
			local hold: WeaponPose.Hold = { kind = "sword", side = "Right", hiltInHand = IN_HAND, otherGrip = CFrame.new(), stringBack = 0, stringDraw = 0, rest = 0 }
			local want = SwordMoves.frame(hand.p, hand.d, hand.x)
			WeaponPose.blade(rig, pose, want, hold, 0, 0.6, Vector3.zero, 1)
			local got = ClipPlayer.chest(rig, pose) * ClipPlayer.hand(rig, pose, "Right") * IN_HAND
			assert(got.YVector:Dot(want.YVector) > 0.999, name .. ": the blade does not point where it should")
			local off = (got.Position - want.Position).Magnitude
			assert(off < 0.45, ("%s: at the blow the arm is %.2f studs too short for the cut"):format(name, off))
			-- the feet
			local hips = ClipPlayer.link(rig, pose, "LowerTorso")
			local tall = rig.a0.LowerTorso.Position.Y - (0.82 + 0.93)
			for _, side in { "Right", "Left" } do
				local foot = hips * ClipPlayer.link(rig, pose, side .. "UpperLeg") * ClipPlayer.link(rig, pose, side .. "LowerLeg") * ClipPlayer.link(rig, pose, side .. "Foot")
				local ankle = foot * rig.a1[side .. "Foot"].Position
				assert(foot.YVector.Y > 0.995, ("%s: the %s foot does not lie flat"):format(name, side))
				assert(math.abs(ankle.Y - tall) < 0.12, ("%s: the %s ankle is %.2f studs off the ground's height"):format(name, side, ankle.Y - tall))
			end
		end
	end)

	t.test("the weight of a thing in the hand: it hangs back in a turn, sinks in a jump, and comes to rest", function()
		local sway = ViewArms.sway()
		local function step(seconds: number, turning: number, rise: number)
			local yaw = sway.lastYaw or 0
			for _ = 1, math.floor(seconds * 60) do
				yaw += turning / 60
				ViewArms.step(sway, { yaw = yaw, pitch = 0, aside = 0, rise = rise, stiff = 1 }, 1 / 60)
				assert(math.abs(sway.yaw) < 14 and math.abs(sway.pitch) < 12 and math.abs(sway.drop) < 0.6, "it is flung about")
			end
		end
		step(0.5, 0, 0)
		assert(math.abs(sway.yaw) < 1e-6 and math.abs(sway.drop) < 1e-6, "standing still it does not move")
		step(0.4, 3, 0)
		assert(sway.yaw < -2, "turning to the left it hangs to the right")
		step(1.5, 0, 0)
		assert(math.abs(sway.yaw) < 0.05 and math.abs(sway.roll) < 0.05, "and is at rest a moment later")
		step(0.3, 0, 40)
		assert(sway.drop > 0.05, "going up it sinks")
		step(1.5, 0, 0)
		ViewArms.knock(sway, 0, -46, 10, 2.6, 0.5)
		step(0.1, 0, 0)
		assert(math.abs(sway.pitch) > 0.5, "a knock is felt")
		step(1.5, 0, 0)
		assert(math.abs(sway.pitch) < 0.05 and math.abs(sway.drop) < 0.01, "and is over")
		-- a whole turn of the head past south is no spin of 360 degrees
		ViewArms.step(sway, { yaw = 3.1, pitch = 0, aside = 0, rise = 0, stiff = 1 }, 1 / 60)
		step(1, 0, 0)
		ViewArms.step(sway, { yaw = -3.1, pitch = 0, aside = 0, rise = 0, stiff = 1 }, 1 / 60)
		assert(math.abs(sway.turn) < 5.1, "from 3.1 to -3.1 is a small step to the left")
	end)
end
