--!strict
--[[
	ZombieAnims
	The motion of the dead, authored here in code: no upload, no asset ids. Same rules and the same angle convention
	as the player's clips (docs/systems/Animation.md §1).

	PLAYED BY CLIPPLAYER (2026-11-14). Until 0.47 these were KeyframeSequences registered with KeyframeSequenceProvider,
	whose ids "are temporary and cannot be used outside of Studio": the dead stood still in the published game. They
	are now ClipPlayer clips (Shared/Anim/ClipPlayer), written onto the joints' Transform by ZombieAnimController, the way
	the player's own body has been moved since 0.45.

	--------------------------------------------------------------------------
	WHAT A CLIP IS

	A pose is a rotation (and sometimes a shift) of one JOINT away from its REST,
	and the rest of each body is baked into its Motor6Ds by tools/BuildUndead —
	a shambler is already hunched and reaching with no clip playing. So these
	clips are written as deltas: "the right arm draws back 52 degrees", not "the
	right arm is at 38". The same walk therefore sits on a stooped shambler, a
	stiff pikeman and a hooded gravedigger, and each looks like itself.

	    X  swings a limb that hangs down forward (+); on a part that stands up
	       (torso, head) +X leans it BACK
	    Y  twists
	    Z  takes a limb out to the character's right
	    a shift (T) moves the joint in the parent's frame: -Z is forward

	A bone that is absent from a keyframe is not touched: an attack keys the arms
	and torso and the legs go on doing whatever they were doing.

	--------------------------------------------------------------------------
	THE SET

	  Standing, walking, running, a blow taken and where it looks are NOT here any more (2026-12-24): they are worked out
	  live, with feet that stay where they are put (Shared/Anim/ZombieMotion). These are laid over that:

	  Crawl       a body with no legs, hand over hand along the floor (and its own death, where it lies)
	  Aggro x3    the first sight of you: a cry with the head thrown up; low, the head cracking from side to side; a shudder
	  Death x7    on its face, on its back, to its knees and over, spun round (left, right), folded up where it stood,
	              headlong in the middle of a run. ZombieMotion.lie keeps every one of them on the ground
	  Attacks     shove, two swipes, maul, lunge, rake, overhead, haul with bare hands (HANDS: a path for each hand);
	              draw, sweep, the cuts of the knight and the King with what they hold: each built from the
	              unit's own Windup / Strike / Recover (configs/Enemies), so the
	              clip and the server agree on when the blow lands

	ONE JOINT AFTER ANOTHER (2026-12-24). A clip is written as whole poses, and played like that every joint arrives at
	once, like a machine. `overlap` samples it again with each joint a little later than the one that carries it: the hips
	lead, the chest follows, then the shoulder, the elbow, the hand, and the head last.

	Every attack follows the rules of Animation.md: it loads the other way first
	(anticipation), arrives at the top and HOLDS (the last quarter of the windup:
	that is the telegraph; the hold still creeps, a body is never frozen), accelerates
	into the strike, goes a little past it, rebounds, settles, and settles again.
	A blow also has a STEP (`Attack.step`): the feet are ZombieMotion's, and the front one
	goes out with the strike and comes back after it.

	Location: ReplicatedStorage.Shared.Anim.ZombieAnims — pure construction, safe to require from either side.
]]


local ZombieAnims = {}

local rad = math.rad

local function deg(x: number, y: number, z: number): CFrame
	return CFrame.Angles(rad(x), rad(y), rad(z))
end

-- A shift (parent's frame) and then a rotation.
local function move(px: number, py: number, pz: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(px, py, pz) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end

type Ease = "in" | "out" | "smooth" | "flat"
type Pose = { [string]: CFrame }
type Frame = { time: number, ease: Ease?, pose: Pose }

-- A pose that is `f` of the way from rest to `p` (f in 0..1).
local function part(p: Pose, f: number): Pose
	local out: Pose = {}
	for bone, cf in p do
		out[bone] = CFrame.new():Lerp(cf, f)
	end
	return out
end

-- A pose that is `f` of the way from `a` to `b`, over the bones of either.
local function between(a: Pose, b: Pose, f: number): Pose
	local out: Pose = {}
	for bone, cf in a do
		out[bone] = cf:Lerp(b[bone] or CFrame.new(), f)
	end
	for bone, cf in b do
		if not a[bone] then
			out[bone] = CFrame.new():Lerp(cf, f)
		end
	end
	return out
end

-- The rest pose for the bones of `p`: every one of them at identity.
local function rest(p: Pose): Pose
	local out: Pose = {}
	for bone in p do
		out[bone] = CFrame.new()
	end
	return out
end

local SAMPLES = 12

local function wrap(x: number): number
	return x - math.floor(x)
end

--[[
	THE CRAWL (2026-11-03). A body with no legs lies on its chest (CrawlerBody) and pulls itself along hand over hand:
	one arm reaches out ahead, high and wide, and comes down; then it pulls, the elbow bending as the weight comes onto
	it and straightening as the body slides up to the hand, while the other arm reaches for the next hold. The shoulders
	roll toward the pulling arm, the hips drag the other way, the head lolls late, and the body surges a little at each
	pull (the root itself goes at an even pace: the AI moves it). Before this the crawler played the standing walk.

	Arms: +X lifts a reaching arm further out ahead (CrawlerBody turned the shoulders until the hands lie on the floor
	in front), -X brings it back down under the chest; +X on a forearm bends the elbow.
]]
local CRAWL_SECONDS = 1.3 -- two pulls

-- one arm at phase p (0 = the hand lands, far out): its swing, its elbow and how far out to the side
local function crawlArm(p: number): (number, number, number)
	p = wrap(p)
	if p < 0.55 then
		local q = p / 0.55
		return 16 - 38 * q, 34 * math.sin(math.pi * q) + 4 * q, 4 * (1 - q)
	end
	local q = (p - 0.55) / 0.45
	local e = 0.5 - 0.5 * math.cos(math.pi * q)
	return -22 + 38 * e, 4 + 20 * math.sin(math.pi * q) - 4 * e, 10 * math.sin(math.pi * q)
end

local function crawlFrames(): { Frame }
	local frames: { Frame } = {}
	local tau = 2 * math.pi
	for i = 0, SAMPLES do
		local t = i / SAMPLES
		local rSwing, rElbow, rOut = crawlArm(t)
		local lSwing, lElbow, lOut = crawlArm(t + 0.5)
		-- +1 while the right arm pulls, -1 while the left does
		local side = math.cos(tau * (t - 0.14))
		-- the surge: at the middle of each pull the body slides up toward the hand
		local surge = 0.5 - 0.5 * math.cos(2 * tau * (t - 0.02))
		frames[i + 1] = {
			time = t * CRAWL_SECONDS,
			ease = "flat",
			pose = {
				LowerTorso = move(0, 0.04 * surge, -0.22 * surge, 0, -5 * side, 4 * side),
				UpperTorso = deg(3 * surge, 9 * side, -7 * side),
				Head = deg(-5 + 7 * math.cos(2 * tau * (t - 0.2)), -6 * math.cos(tau * (t - 0.3)), 5 * math.cos(tau * (t - 0.32))),
				RightUpperArm = deg(rSwing, 0, rOut),
				RightLowerArm = deg(rElbow, 0, 0),
				LeftUpperArm = deg(lSwing, 0, -lOut),
				LeftLowerArm = deg(lElbow, 0, 0),
			},
		}
	end
	return frames
end

-- A crawler dies where it lies: it rears once, then the chest and the face go down into the dirt, the arms slack.
local function crawlDeathFrames(): { Frame }
	return {
		{ time = 0, ease = "smooth", pose = { LowerTorso = move(0, 0, 0), UpperTorso = deg(0, 0, 0), Head = deg(0, 0, 0), RightUpperArm = deg(0, 0, 0), LeftUpperArm = deg(0, 0, 0), RightLowerArm = deg(0, 0, 0), LeftLowerArm = deg(0, 0, 0) } },
		{ time = 0.18, ease = "out", pose = { LowerTorso = move(0, 0.05, 0), UpperTorso = deg(14, 0, 4), Head = deg(22, 8, 0), RightUpperArm = deg(10, 0, 6), LeftUpperArm = deg(14, 0, -8), RightLowerArm = deg(10, 0, 0), LeftLowerArm = deg(6, 0, 0) } },
		{ time = 0.55, ease = "in", pose = { LowerTorso = move(0, -0.25, 0, 0, 0, 4), UpperTorso = deg(-10, 0, 8), Head = deg(-34, 26, 6), RightUpperArm = deg(-14, 0, 16), LeftUpperArm = deg(-8, 0, -20), RightLowerArm = deg(4, 0, 0), LeftLowerArm = deg(0, 0, 0) } },
		{ time = 0.8, ease = "out", pose = { LowerTorso = move(0, -0.3, 0, 0, 0, 5), UpperTorso = deg(-12, 0, 9), Head = deg(-38, 30, 6), RightUpperArm = deg(-18, 0, 20), LeftUpperArm = deg(-10, 0, -24), RightLowerArm = deg(2, 0, 0), LeftLowerArm = deg(0, 0, 0) } },
	}
end

--[[
	THE SECOND CRAWL (2026-11-14). The crawler now lies with its hips and legs on the ground and its chest up, its right
	arm cut off above the elbow, its left arm (shorter) held up toward you at rest (Domain/CrawlerBody). It comes ONE
	PULL AT A TIME: the arm reaches higher, slams down on the floor ahead, and the body is dragged up to it in one lurch
	while the stump shoves at the ground and the legs trail; then the arm comes up again.

	The root goes at an even pace (the AI moves it), so the body is drawn BEHIND the root while the hand reaches (it
	stays where it is on the ground) and catches up in the lurch: the hips are shifted back (+Z) by as much as the root
	moves, then forward in one surge. A clip authored for CRAWL2_PACE, played faster for a faster crawler, moves the
	body by the same distance a cycle, so this holds at any pace.
]]
-- (2026-12-26: it was 6 studs a second and 0.62: nearly four studs to a pull, and an arm is a stud and three quarters long)
ZombieAnims.CRAWL2_PACE = 4.4 -- studs a second the clip is authored for
ZombieAnims.CRAWL2_SECONDS = 0.7 -- one pull

local function smoothstep(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- the left arm at phase p: shoulder swing, elbow, shoulder out (degrees, deltas from the raised rest)
local function pullArm(p: number): (number, number, number)
	if p < 0.3 then -- reaching further, the claw up
		local q = smoothstep(p / 0.3)
		return 16 * q, -12 * q, 4 * q
	elseif p < 0.48 then -- the slam
		local q = (p - 0.3) / 0.18
		q = q * q
		return 16 - 74 * q, -12 + 12 * q, 4 - 4 * q
	elseif p < 0.86 then -- the pull: the body is dragged past the planted hand
		local q = smoothstep((p - 0.48) / 0.38)
		return -58 - 40 * q, 46 * q, -6 * q
	end
	local q = smoothstep((p - 0.86) / 0.14) -- up again
	return -98 + 98 * q, 46 - 46 * q, -6 + 6 * q
end

-- where in a pull the hand is down on the floor, and where it leaves it (shares of the clip)
local CRAWL_PLANT, CRAWL_LIFT = 0.47, 0.83

local function crawl2Frames(): { Frame }
	local frames: { Frame } = {}
	local T = ZombieAnims.CRAWL2_SECONDS
	local D = ZombieAnims.CRAWL2_PACE * T -- the root's travel in one pull
	local n = 16
	for i = 0, n do
		local p = i / n
		-- the hips behind the root while the hand reaches, then the surge (centred on the root)
		local back = if p < 0.5 then D * 0.8 * p else D * 0.4 * (1 - smoothstep((p - 0.5) / 0.5))
		back -= D * 0.19
		local surge = math.max(0, math.sin(math.pi * math.clamp((p - 0.48) / 0.4, 0, 1)))
		local slam = math.exp(-((p - 0.48) / 0.05) ^ 2)
		-- the chest is never far from the floor (an arm that pulls has to lie along it), goes down with the arm as it
		-- reaches, is drawn up a little over the planted hand, sinks once more behind it and is pushed up again
		local dip = if p < 0.22 then 16
			elseif p < CRAWL_PLANT then 16 + 27 * smoothstep((p - 0.22) / (CRAWL_PLANT - 0.22))
			elseif p < 0.65 then 43 - 7 * smoothstep((p - CRAWL_PLANT) / (0.65 - CRAWL_PLANT))
			elseif p < CRAWL_LIFT then 36 + 5 * smoothstep((p - 0.65) / (CRAWL_LIFT - 0.65))
			else 16 + 25 * (1 - smoothstep((p - CRAWL_LIFT) / (1 - CRAWL_LIFT)))
		local sx, el, out = pullArm(p)
		frames[i + 1] = {
			time = p * T,
			ease = "flat",
			pose = {
				LowerTorso = move(0, 0.03 * surge, back, 0, -4 * surge, 3 * surge),
				UpperTorso = deg(4 - dip - 3 * slam, 9 * surge, -4 * surge),
				Head = deg(0.8 * dip - 6 * slam, -6 * surge, 4 * math.sin(2 * math.pi * p)),
				LeftUpperArm = deg(sx, 0, out),
				LeftLowerArm = deg(el, 0, 0),
				LeftHand = deg(-20 * slam + 12 * surge, 0, 0),
				-- the stump shoves at the ground as the body comes
				RightUpperArm = deg(-26 * surge + 6 * slam, 0, 8 * surge),
				-- the legs trail, the knees giving a little
				RightUpperLeg = deg(3 * surge, 0, -3 * surge),
				LeftUpperLeg = deg(-2 * surge, 0, 2 * surge),
				RightLowerLeg = deg(-6 * math.sin(2 * math.pi * (p + 0.2)), 0, 0),
				LeftLowerLeg = deg(-5 * math.sin(2 * math.pi * (p + 0.65)), 0, 0),
			},
		}
	end
	return frames
end

-- The second crawler's idle: it does not lie still, the hand opening and closing in the air, the head working.
local function crawl2IdleFrames(): { Frame }
	local function f(t: number, a: number, h: number, s: number): Frame
		return { time = t, ease = "smooth", pose = { LeftUpperArm = deg(a, 0, a * 0.3), LeftLowerArm = deg(-a * 0.6, 0, 0), Head = deg(h, h * 1.5, 0), RightUpperArm = deg(s, 0, 0), UpperTorso = deg(a * 0.2, 0, 0) } }
	end
	return { f(0, 0, 0, 0), f(0.9, 8, 4, -10), f(1.5, -4, -3, 4), f(2.4, 10, 6, -14), f(3.2, 0, 0, 0) }
end

-- It dies where it lies: the arm gives, the chest goes down onto the floor, the face into the dirt.
local function crawlDeath2Frames(): { Frame }
	local z: Pose = { LowerTorso = move(0, 0, 0), UpperTorso = deg(0, 0, 0), Head = deg(0, 0, 0), LeftUpperArm = deg(0, 0, 0), LeftLowerArm = deg(0, 0, 0), RightUpperArm = deg(0, 0, 0) }
	return {
		{ time = 0, ease = "smooth", pose = z },
		{ time = 0.16, ease = "out", pose = { LowerTorso = move(0, 0.05, 0.1), UpperTorso = deg(10, 0, 4), Head = deg(20, 10, 0), LeftUpperArm = deg(24, 0, 10), LeftLowerArm = deg(-10, 0, 0), RightUpperArm = deg(16, 0, 0) } },
		{ time = 0.55, ease = "in", pose = { LowerTorso = move(0, -0.05, 0, 0, 0, 3), UpperTorso = deg(-52, 0, 8), Head = deg(-30, 24, 6), LeftUpperArm = deg(-80, 0, -20), LeftLowerArm = deg(30, 0, 0), RightUpperArm = deg(-30, 0, 10) } },
		{ time = 0.8, ease = "out", pose = { LowerTorso = move(0, -0.08, 0, 0, 0, 4), UpperTorso = deg(-62, 0, 9), Head = deg(-36, 28, 6), LeftUpperArm = deg(-92, 0, -26), LeftLowerArm = deg(36, 0, 0), RightUpperArm = deg(-34, 0, 12) } },
	}
end

--==========================================================================
-- AGGRO: the first sight of you
--==========================================================================
local function aggroClips(): { { Frame } }
	--[[
		Nobody opens the arms wide at the sight of something (2026-12-26: a row of them did, all together, like scarecrows).
		The arms stay by the body and are never alike: one starts to come up, the other hangs. What tells is the head.
	]]
	-- 1. the cry: the chin drops, then the chest arches and the head comes up with it, shaking
	local cry: Pose = {
		Head = deg(27, 0, 0),
		UpperTorso = deg(12, 0, 0),
		RightUpperArm = deg(13, 0, 5),
		LeftUpperArm = deg(-9, 0, -4),
		RightLowerArm = deg(30, 0, 0),
		LeftLowerArm = deg(15, 0, 0),
		LowerTorso = move(0, -0.1, 0.14, 4),
	}
	local function shake(t: number, y: number): Frame
		local p = table.clone(cry)
		p.Head = deg(27, y, y * 0.8)
		p.UpperTorso = deg(12, -y * 0.5, 0)
		return { time = t, ease = "flat", pose = p }
	end
	local one: { Frame } = {
		{ time = 0, ease = "smooth", pose = rest(cry) },
		{ time = 0.14, ease = "out", pose = { Head = deg(-14, 0, 0), UpperTorso = deg(-11, 0, 0), RightUpperArm = deg(6, 0, 0), LeftUpperArm = deg(8, 0, 0), RightLowerArm = deg(10, 0, 0), LeftLowerArm = deg(6, 0, 0), LowerTorso = move(0, -0.16, 0, -3) } },
		{ time = 0.34, ease = "in", pose = cry },
		shake(0.46, 7),
		shake(0.54, -8),
		shake(0.62, 6),
		shake(0.7, -4),
		{ time = 0.92, ease = "smooth", pose = rest(cry) },
	}
	-- 2. low, the head cracking over to one side, then to the other, and out it comes, one hand already on its way to you
	local low: Pose = { Head = deg(-6, -14, -34), UpperTorso = deg(-14, 0, -6), RightUpperArm = deg(8, 0, 3), LeftUpperArm = deg(12, 0, -3), RightLowerArm = deg(14, 0, 0), LeftLowerArm = deg(26, 0, 0), LowerTorso = move(0, -0.34, 0.05, -4) }
	local other = table.clone(low)
	other.Head = deg(2, 18, 30)
	other.UpperTorso = deg(-15, 6, 6)
	local out: Pose = { Head = deg(26, 0, 6), UpperTorso = deg(-18, 0, 0), RightUpperArm = deg(10, 0, 6), LeftUpperArm = deg(38, 0, -5), RightLowerArm = deg(26, 0, 0), LeftLowerArm = deg(34, 0, 0), LowerTorso = move(0, -0.26, -0.4, -8) }
	local two: { Frame } = {
		{ time = 0, ease = "smooth", pose = rest(low) },
		{ time = 0.12, ease = "out", pose = low },
		{ time = 0.3, ease = "smooth", pose = part(low, 1.05) },
		{ time = 0.36, ease = "in", pose = other },
		{ time = 0.5, ease = "smooth", pose = part(other, 1.05) },
		{ time = 0.62, ease = "in", pose = out },
		{ time = 0.72, ease = "out", pose = part(out, 0.86) },
		{ time = 0.94, ease = "smooth", pose = rest(low) },
	}
	-- 3. the shudder: it starts at the hips and runs up through it, then the face comes up
	local three: { Frame } = {}
	for i = 0, 18 do
		local t = i / 18 * 0.9
		local up = math.sin(math.pi * math.clamp(t / 0.62, 0, 1))
		local k = math.sin(t * 46) * up
		local rise = math.exp(-((t - 0.62) / 0.16) ^ 2)
		three[i + 1] = {
			time = t,
			ease = "flat",
			pose = {
				LowerTorso = move(0.05 * k, -0.18 * up, 0, 0, 5 * k, 0),
				UpperTorso = deg(-10 * up + 20 * rise, -8 * k, 5 * k),
				Head = deg(-18 * up + 40 * rise, 12 * k, 14 * k),
				RightUpperArm = deg(12 * up - 8 * rise, 0, 4 * up + 4 * k),
				LeftUpperArm = deg(5 * up - 6 * rise, 0, -3 * up + 4 * k),
				RightLowerArm = deg(30 * up, 0, 0),
				LeftLowerArm = deg(16 * up, 0, 0),
			},
		}
	end
	return { one, two, three }
end

--==========================================================================
-- DEATHS: how a body turns and folds as it goes down. How HIGH it is at each moment is not said here:
-- ZombieMotion.lie sets its lowest point on the ground.
--==========================================================================
type Fall = {
	t: number,
	e: Ease,
	h: { number }, -- the hips: x, z (studs), pitch, yaw, roll
	c: { number }, -- the chest: pitch, yaw, roll
	n: { number }, -- the head: pitch, yaw, roll
	ra: { number }, -- each arm: forward, out, elbow
	la: { number },
	rl: { number }, -- each leg: forward, out, knee
	ll: { number },
}

local function fall(keys: { Fall }): { Frame }
	local frames: { Frame } = {}
	for i, k in keys do
		frames[i] = {
			time = k.t,
			ease = k.e,
			pose = {
				LowerTorso = move(k.h[1], 0, k.h[2], k.h[3], k.h[4], k.h[5]),
				UpperTorso = deg(k.c[1], k.c[2], k.c[3]),
				Head = deg(k.n[1], k.n[2], k.n[3]),
				RightUpperArm = deg(k.ra[1], 0, k.ra[2]),
				RightLowerArm = deg(k.ra[3], 0, 0),
				LeftUpperArm = deg(k.la[1], 0, -k.la[2]),
				LeftLowerArm = deg(k.la[3], 0, 0),
				RightHand = deg(k.ra[3] * 0.3, 0, 0),
				LeftHand = deg(k.la[3] * 0.3, 0, 0),
				RightUpperLeg = deg(k.rl[1], 0, k.rl[2]),
				RightLowerLeg = deg(-k.rl[3], 0, 0),
				LeftUpperLeg = deg(k.ll[1], 0, -k.ll[2]),
				LeftLowerLeg = deg(-k.ll[3], 0, 0),
			},
		}
	end
	return frames
end

local Z5, Z3 = { 0, 0, 0, 0, 0 }, { 0, 0, 0 }

-- the King on both knees, the head down (8 ends here and 9 begins here)
local KNELT = { h = { 0, -0.75, -4, 0, 0 }, c = { -12, 0, 0 }, n = { -20, 0, 0 }, ra = { 2, 10, 8 }, la = { 2, 10, 8 }, rl = { 8, 4, 98 }, ll = { 8, 4, 98 } }

-- the falls after which a body is still alive: it goes on breathing where it is
ZombieAnims.ALIVE_AFTER = { [8] = true }

local function deathClips(): { { Frame } }
	return {
		-- 1. ON ITS FACE (struck from behind, or simply done): the jolt, both knees, a moment there with the head coming
		--    up as if to look, then the whole front of it goes down, the hands too late; it bounces once
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.12, e = "out", h = { 0, -0.1, -4, 0, 0 }, c = { 10, 5, 3 }, n = { 16, 0, 4 }, ra = { -22, 12, 10 }, la = { -14, 10, 14 }, rl = { 14, 0, 22 }, ll = { 6, 0, 14 } },
			{ t = 0.36, e = "in", h = { 0.05, -0.75, -8, 6, 3 }, c = { -16, 7, 2 }, n = { -18, 8, 6 }, ra = { 8, 10, 24 }, la = { 14, 8, 30 }, rl = { 22, 3, 86 }, ll = { 12, 3, 66 } },
			{ t = 0.46, e = "out", h = { 0.05, -0.95, -8, 8, 4 }, c = { -24, 8, 3 }, n = { -26, 10, 8 }, ra = { 20, 8, 20 }, la = { 24, 6, 26 }, rl = { 16, 4, 100 }, ll = { 12, 4, 98 } },
			{ t = 0.66, e = "smooth", h = { 0.05, -1.05, -12, 9, 5 }, c = { -12, 8, 3 }, n = { 12, 10, 8 }, ra = { 10, 6, 12 }, la = { 12, 6, 16 }, rl = { 12, 4, 98 }, ll = { 8, 4, 96 } },
			{ t = 0.96, e = "in", h = { 0.1, -2.1, -84, 12, 5 }, c = { -6, 6, 2 }, n = { 10, 12, 6 }, ra = { 104, 14, 26 }, la = { 62, 22, 34 }, rl = { 4, 5, 34 }, ll = { 0, 6, 26 } },
			{ t = 1.05, e = "out", h = { 0.1, -2.25, -92, 12, 4 }, c = { 5, 6, 2 }, n = { -14, 26, 4 }, ra = { 122, 22, 30 }, la = { 50, 32, 40 }, rl = { -4, 7, 40 }, ll = { -4, 8, 22 } },
			{ t = 1.18, e = "out", h = { 0.1, -2.3, -87, 12, 4 }, c = { 2, 6, 2 }, n = { 4, 30, 4 }, ra = { 116, 24, 26 }, la = { 44, 34, 36 }, rl = { -2, 8, 24 }, ll = { -3, 9, 8 } },
			{ t = 1.42, e = "in", h = { 0.1, -2.32, -90, 12, 4 }, c = { 0, 6, 2 }, n = { -6, 34, 4 }, ra = { 120, 26, 24 }, la = { 42, 36, 32 }, rl = { -2, 9, 2 }, ll = { -3, 10, 2 } },
		}),
		-- 2. ON ITS BACK (struck in front): thrown, a step it cannot make, the seat hits first, then the shoulders, then
		--    the head; a knee stays up for a moment and falls out to the side
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.14, e = "out", h = { 0, 0.4, 10, -6, 0 }, c = { 20, -8, 0 }, n = { -14, 0, 0 }, ra = { 40, 30, 20 }, la = { 34, 34, 24 }, rl = { -14, 3, 16 }, ll = { 22, 3, 34 } },
			{ t = 0.42, e = "in", h = { 0, 1.1, 34, -8, -3 }, c = { -14, -6, 0 }, n = { -30, 0, 4 }, ra = { 66, 46, 30 }, la = { 60, 52, 34 }, rl = { 62, 5, 64 }, ll = { 46, 6, 40 } },
			{ t = 0.54, e = "out", h = { 0, 1.35, 46, -8, -4 }, c = { -26, -5, 0 }, n = { -26, 0, 6 }, ra = { 40, 56, 34 }, la = { 36, 62, 36 }, rl = { 74, 6, 60 }, ll = { 58, 8, 36 } },
			{ t = 0.76, e = "in", h = { 0, 1.6, 86, -8, -4 }, c = { 6, -4, 0 }, n = { -22, 0, 8 }, ra = { 34, 74, 30 }, la = { 40, 80, 28 }, rl = { 66, 8, 58 }, ll = { 34, 10, 18 } },
			{ t = 0.84, e = "out", h = { 0, 1.62, 90, -8, -4 }, c = { 2, -4, 0 }, n = { 14, -14, 8 }, ra = { 10, 82, 24 }, la = { 14, 86, 22 }, rl = { 60, 10, 66 }, ll = { 20, 12, 10 } },
			{ t = 0.98, e = "out", h = { 0, 1.64, 86, -8, -4 }, c = { -5, -4, 0 }, n = { 2, -20, 8 }, ra = { 16, 80, 20 }, la = { 18, 84, 18 }, rl = { 54, 14, 74 }, ll = { 14, 14, 6 } },
			{ t = 1.5, e = "smooth", h = { 0, 1.66, 89, -8, -4 }, c = { 0, -4, 0 }, n = { 6, -30, 8 }, ra = { 8, 84, 16 }, la = { 8, 88, 14 }, rl = { 30, 40, 62 }, ll = { 6, 16, 4 } },
		}),
		-- 3. TO ITS KNEES AND OVER: down on both knees, the arms hang, the head falls, and slowly it tips onto its side
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.12, e = "out", h = { 0, 0.1, 3, 0, 0 }, c = { 6, 0, -3 }, n = { 10, 0, -4 }, ra = { -10, 8, 8 }, la = { -8, 8, 8 }, rl = { 12, 0, 22 }, ll = { 16, 0, 28 } },
			{ t = 0.42, e = "in", h = { 0, -0.75, -2, 0, 0 }, c = { -4, 0, 0 }, n = { 4, 0, 0 }, ra = { 16, 6, 12 }, la = { 14, 6, 12 }, rl = { 16, 4, 88 }, ll = { 14, 4, 86 } },
			{ t = 0.52, e = "out", h = { 0, -0.9, -4, 0, 0 }, c = { -14, 0, 0 }, n = { -12, 0, 0 }, ra = { -4, 5, 8 }, la = { -4, 5, 8 }, rl = { 14, 6, 100 }, ll = { 12, 6, 98 } },
			{ t = 0.8, e = "smooth", h = { 0, -0.3, 2, 0, 0 }, c = { -6, 0, 2 }, n = { -34, 4, 6 }, ra = { 4, 4, 4 }, la = { 4, 4, 4 }, rl = { 56, 8, 142 }, ll = { 54, 8, 140 } },
			{ t = 1.12, e = "smooth", h = { 0.1, -0.3, 0, 4, -14 }, c = { -26, 4, -10 }, n = { -38, 8, -10 }, ra = { 26, 6, 10 }, la = { 20, 6, 10 }, rl = { 58, 8, 142 }, ll = { 56, 8, 140 } },
			{ t = 1.44, e = "in", h = { 1.1, -0.35, 0, 10, -84 }, c = { -34, 6, -6 }, n = { -22, 8, 14 }, ra = { 62, 8, 20 }, la = { 30, -10, 26 }, rl = { 70, 4, 104 }, ll = { 58, 4, 92 } },
			{ t = 1.54, e = "out", h = { 1.15, -0.35, 0, 10, -90 }, c = { -30, 6, 4 }, n = { -18, 8, -20 }, ra = { 70, 4, 24 }, la = { 44, -22, 30 }, rl = { 66, 2, 96 }, ll = { 50, 8, 84 } },
			{ t = 1.8, e = "smooth", h = { 1.2, -0.35, -8, 12, -88 }, c = { -26, 8, 0 }, n = { -22, 10, -14 }, ra = { 74, 2, 20 }, la = { 58, -30, 26 }, rl = { 60, 0, 88 }, ll = { 44, -4, 74 } },
		}),
		-- 4. SPUN ROUND to its right (struck on the left): the arms fly out, one leg cannot follow, down on its back
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.12, e = "out", h = { 0.15, 0, 0, -28, -6 }, c = { 4, -34, -8 }, n = { 4, 26, -10 }, ra = { -26, 40, 20 }, la = { 40, 34, 20 }, rl = { 10, 6, 18 }, ll = { -8, 4, 12 } },
			{ t = 0.4, e = "smooth", h = { 0.3, -0.3, -14, -108, -4 }, c = { -8, -26, -4 }, n = { -8, -14, 4 }, ra = { 10, 78, 26 }, la = { 24, 66, 24 }, rl = { 40, 10, 66 }, ll = { 4, 6, 30 } },
			{ t = 0.72, e = "in", h = { 0.35, -1.5, -80, -168, 0 }, c = { 10, -8, 0 }, n = { -16, -10, 0 }, ra = { 34, 86, 30 }, la = { 30, 80, 26 }, rl = { 56, 10, 62 }, ll = { 18, 10, 18 } },
			{ t = 0.82, e = "out", h = { 0.35, -1.62, -91, -174, 2 }, c = { -2, -4, 0 }, n = { 14, 12, 0 }, ra = { 6, 92, 24 }, la = { 8, 86, 20 }, rl = { 48, 14, 68 }, ll = { 10, 14, 8 } },
			{ t = 0.96, e = "out", h = { 0.35, -1.66, -86, -176, 2 }, c = { -6, -2, 0 }, n = { 0, 22, 0 }, ra = { 12, 90, 20 }, la = { 14, 84, 18 }, rl = { 42, 18, 70 }, ll = { 8, 16, 4 } },
			{ t = 1.4, e = "smooth", h = { 0.35, -1.68, -89, -178, 2 }, c = { 0, 0, 0 }, n = { 4, 34, 0 }, ra = { 6, 96, 14 }, la = { 6, 88, 16 }, rl = { 22, 42, 56 }, ll = { 4, 18, 2 } },
		}),
		-- 5. SPUN ROUND to its left (struck on the right)
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.12, e = "out", h = { -0.15, 0, 0, 28, 6 }, c = { 4, 34, 8 }, n = { 4, -26, 10 }, ra = { 40, 34, 20 }, la = { -26, 40, 20 }, rl = { -8, 4, 12 }, ll = { 10, 6, 18 } },
			{ t = 0.4, e = "smooth", h = { -0.3, -0.3, -14, 108, 4 }, c = { -8, 26, 4 }, n = { -8, 14, -4 }, ra = { 24, 66, 24 }, la = { 10, 78, 26 }, rl = { 4, 6, 30 }, ll = { 40, 10, 66 } },
			{ t = 0.72, e = "in", h = { -0.35, -1.5, -80, 168, 0 }, c = { 10, 8, 0 }, n = { -16, 10, 0 }, ra = { 30, 80, 26 }, la = { 34, 86, 30 }, rl = { 18, 10, 18 }, ll = { 56, 10, 62 } },
			{ t = 0.82, e = "out", h = { -0.35, -1.62, -91, 174, -2 }, c = { -2, 4, 0 }, n = { 14, -12, 0 }, ra = { 8, 86, 20 }, la = { 6, 92, 24 }, rl = { 10, 14, 8 }, ll = { 48, 14, 68 } },
			{ t = 0.96, e = "out", h = { -0.35, -1.66, -86, 176, -2 }, c = { -6, 2, 0 }, n = { 0, -22, 0 }, ra = { 14, 84, 18 }, la = { 12, 90, 20 }, rl = { 8, 16, 4 }, ll = { 42, 18, 70 } },
			{ t = 1.4, e = "smooth", h = { -0.35, -1.68, -89, 178, -2 }, c = { 0, 0, 0 }, n = { 4, -34, 0 }, ra = { 6, 88, 16 }, la = { 6, 96, 14 }, rl = { 4, 18, 2 }, ll = { 22, 42, 56 } },
		}),
		-- 6. FOLDED UP where it stood, all the strings cut at once: the knees go out, it sits, folds over and rolls off
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.1, e = "out", h = { 0, 0, 0, 0, 0 }, c = { 5, 0, 0 }, n = { -20, 0, 8 }, ra = { -4, 14, 6 }, la = { -4, 14, 6 }, rl = { 14, 6, 24 }, ll = { 12, 6, 22 } },
			{ t = 0.4, e = "in", h = { 0, 0.7, 4, 6, 2 }, c = { -20, 4, 4 }, n = { -26, 4, 10 }, ra = { 34, 26, 24 }, la = { 30, 24, 28 }, rl = { 108, 26, 128 }, ll = { 104, 28, 126 } },
			{ t = 0.5, e = "out", h = { 0, 0.95, 8, 6, 4 }, c = { -46, 4, 6 }, n = { -36, 4, 10 }, ra = { 10, 20, 14 }, la = { 8, 18, 14 }, rl = { 124, 36, 130 }, ll = { 122, 38, 126 } },
			{ t = 0.72, e = "smooth", h = { 0, 0.95, 6, 8, 12 }, c = { -34, 6, 12 }, n = { -30, 6, 16 }, ra = { 14, 14, 10 }, la = { 18, 12, 14 }, rl = { 118, 38, 124 }, ll = { 116, 42, 120 } },
			{ t = 1.02, e = "in", h = { -1, 0.9, 14, 14, 82 }, c = { -26, 6, 4 }, n = { -16, 6, -14 }, ra = { 52, -14, 26 }, la = { 66, 10, 24 }, rl = { 62, 16, 88 }, ll = { 70, 14, 96 } },
			{ t = 1.12, e = "out", h = { -1.05, 0.9, 18, 14, 90 }, c = { -22, 6, -6 }, n = { -12, 6, 18 }, ra = { 60, -24, 30 }, la = { 72, 6, 26 }, rl = { 54, 10, 78 }, ll = { 64, 8, 88 } },
			{ t = 1.4, e = "smooth", h = { -1.1, 0.9, 28, 16, 88 }, c = { -18, 8, 0 }, n = { -14, 10, 12 }, ra = { 66, -30, 24 }, la = { 76, 4, 22 }, rl = { 46, 4, 68 }, ll = { 58, 4, 80 } },
		}),
		-- 7. HEADLONG, in the middle of a run: the feet are gone from under it, it lands on its chest and slides, the
		--    legs coming over behind and flopping down
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.12, e = "in", h = { 0, -0.6, -22, 0, 4 }, c = { -8, 6, 0 }, n = { 14, 0, 0 }, ra = { 40, 20, 30 }, la = { 60, 16, 26 }, rl = { 30, 0, 74 }, ll = { -20, 0, 26 } },
			{ t = 0.34, e = "flat", h = { 0, -2, -72, 0, 8 }, c = { 4, 8, 0 }, n = { 24, 0, 0 }, ra = { 112, 20, 24 }, la = { 128, 18, 20 }, rl = { -6, 4, 60 }, ll = { -22, 4, 40 } },
			{ t = 0.46, e = "in", h = { 0.05, -2.7, -98, 2, 8 }, c = { 12, 6, 0 }, n = { 10, 10, 0 }, ra = { 138, 24, 20 }, la = { 146, 26, 16 }, rl = { -16, 6, 72 }, ll = { -20, 6, 84 } },
			{ t = 0.64, e = "out", h = { 0.15, -3.5, -101, 4, 6 }, c = { 14, 4, 0 }, n = { 2, 24, 0 }, ra = { 146, 30, 24 }, la = { 60, 40, 40 }, rl = { -14, 8, 66 }, ll = { -16, 9, 90 } },
			{ t = 0.9, e = "in", h = { 0.2, -3.95, -90, 6, 4 }, c = { 0, 4, 0 }, n = { -8, 32, 0 }, ra = { 142, 32, 26 }, la = { 44, 42, 38 }, rl = { -3, 9, 6 }, ll = { -3, 11, 8 } },
			{ t = 1.02, e = "out", h = { 0.2, -4, -88, 6, 4 }, c = { 1, 4, 0 }, n = { -2, 34, 0 }, ra = { 140, 32, 26 }, la = { 42, 42, 36 }, rl = { -2, 9, 16 }, ll = { -2, 11, 14 } },
			{ t = 1.25, e = "in", h = { 0.2, -4, -90, 6, 4 }, c = { 0, 4, 0 }, n = { -6, 36, 0 }, ra = { 140, 32, 26 }, la = { 42, 42, 36 }, rl = { -2, 9, 2 }, ll = { -2, 11, 2 } },
		}),
		-- 8. THE KING KNEELS (Trial/King.kneel), and stays so until he is let go: one knee, then the other, the head last
		fall({
			{ t = 0, e = "smooth", h = Z5, c = Z3, n = Z3, ra = Z3, la = Z3, rl = Z3, ll = Z3 },
			{ t = 0.2, e = "out", h = { 0, 0.15, 6, -4, 0 }, c = { 12, -8, -3 }, n = { 14, -4, -4 }, ra = { -16, 10, 10 }, la = { 22, 8, 16 }, rl = { 10, 0, 16 }, ll = { -6, 0, 10 } },
			{ t = 0.7, e = "in", h = { 0, -0.35, -6, -6, -4 }, c = { -12, -6, -4 }, n = { -14, -4, -4 }, ra = { 12, 12, 14 }, la = { 30, 8, 12 }, rl = { -4, 2, 92 }, ll = { 78, 6, 86 } },
			{ t = 0.82, e = "out", h = { 0, -0.4, -8, -6, -5 }, c = { -20, -6, -5 }, n = { -20, -4, -4 }, ra = { 18, 12, 10 }, la = { 34, 6, 10 }, rl = { -6, 2, 96 }, ll = { 82, 6, 92 } },
			{ t = 1.35, e = "smooth", h = { 0, -0.4, -4, -5, -4 }, c = { -8, -4, -3 }, n = { 4, 2, -2 }, ra = { 14, 12, 12 }, la = { 30, 6, 12 }, rl = { -4, 2, 94 }, ll = { 82, 6, 90 } },
			{ t = 1.75, e = "in", h = { 0, -0.75, -8, 0, 0 }, c = { -18, 0, 0 }, n = { -16, 0, 0 }, ra = { 14, 10, 12 }, la = { 14, 10, 12 }, rl = { 14, 4, 96 }, ll = { 14, 4, 96 } },
			{ t = 1.87, e = "out", h = { 0, -0.8, -10, 0, 0 }, c = { -26, 0, 0 }, n = { -24, 0, 0 }, ra = { 6, 10, 8 }, la = { 6, 10, 8 }, rl = { 12, 4, 100 }, ll = { 12, 4, 100 } },
			{ t = 2.6, e = "smooth", h = { 0, -0.8, -2, 0, 0 }, c = { 2, 0, 0 }, n = { 16, 0, 0 }, ra = { 2, 14, 12 }, la = { 2, 14, 12 }, rl = { 6, 4, 98 }, ll = { 6, 4, 98 } },
			{ t = 3.3, e = "smooth", h = KNELT.h, c = KNELT.c, n = KNELT.n, ra = KNELT.ra, la = KNELT.la, rl = KNELT.rl, ll = KNELT.ll },
		}),
		-- 9. AND LET GO (Trial/King.released): from his knees he looks up, one breath goes out of him, and he goes down
		--    on his face under his own cloak
		fall({
			{ t = 0, e = "smooth", h = KNELT.h, c = KNELT.c, n = KNELT.n, ra = KNELT.ra, la = KNELT.la, rl = KNELT.rl, ll = KNELT.ll },
			{ t = 0.75, e = "smooth", h = { 0, -0.8, 0, 0, 0 }, c = { 12, 0, 0 }, n = { 26, 0, 0 }, ra = { -4, 22, 14 }, la = { -4, 22, 14 }, rl = { 4, 4, 96 }, ll = { 4, 4, 96 } },
			{ t = 1.5, e = "smooth", h = { 0, -0.75, -2, 0, 0 }, c = { 4, 0, 0 }, n = { 16, 0, 0 }, ra = { 0, 12, 10 }, la = { 0, 12, 10 }, rl = { 6, 4, 97 }, ll = { 6, 4, 97 } },
			{ t = 1.95, e = "in", h = { 0, -0.85, -8, 2, 1 }, c = { -14, 2, 0 }, n = { -18, 4, 2 }, ra = { -4, 8, 6 }, la = { -4, 8, 6 }, rl = { 10, 4, 100 }, ll = { 10, 4, 100 } },
			{ t = 2.6, e = "in", h = { 0.05, -2.1, -86, 8, 3 }, c = { -4, 4, 2 }, n = { -8, 10, 4 }, ra = { 40, 24, 26 }, la = { 22, 24, 28 }, rl = { 4, 5, 30 }, ll = { 2, 6, 24 } },
			{ t = 2.7, e = "out", h = { 0.05, -2.2, -91, 8, 3 }, c = { 3, 4, 2 }, n = { 4, 18, 4 }, ra = { 46, 30, 30 }, la = { 26, 30, 32 }, rl = { -2, 6, 28 }, ll = { -3, 7, 18 } },
			{ t = 3.05, e = "in", h = { 0.05, -2.24, -90, 8, 3 }, c = { 0, 4, 2 }, n = { -4, 24, 4 }, ra = { 44, 32, 28 }, la = { 24, 32, 30 }, rl = { -2, 8, 2 }, ll = { -3, 9, 2 } },
		}),
	}
end

--==========================================================================
-- ATTACKS
-- Each kind is { cock, hit [, stuck] }: the pose held at the end of the windup,
-- and the pose of the strike. The frames between are made from them.
--==========================================================================
type Attack = {
	cock: Pose,
	hit: Pose,
	stuck: number?, -- hold the strike pose for this fraction of the recover (a spade in the ground)
	settle: number?, -- the fraction of the recover the body takes to come back (default 1)
	-- the foot that goes out with the strike, and how far (studs on a body of the common size)
	step: { foot: string, forward: number }?,
}

local ATTACKS: { [string]: Attack } = {
	--======================================================================
	-- BARE HANDS. Only the hips, the chest and the head are here: where the two hands go is in HANDS below.
	--======================================================================
	-- both hands for your collar: the chest opens, the hands come up spread, then a step and the whole weight behind them;
	-- the chin comes up last, to bite
	shove = {
		step = { foot = "Left", forward = 1.05 },
		cock = { LowerTorso = move(0, -0.06, 0.26, 3, 0, 0), UpperTorso = deg(13, 9, -3), Head = deg(9, -9, 6) },
		hit = { LowerTorso = move(0, -0.3, -1.3, -6, 0, 0), UpperTorso = deg(-9, -7, 3), Head = deg(16, 6, -9) },
	},
	-- the courier: down into a crouch with the arms thrown back, a hitch, and a spring
	lunge = {
		step = { foot = "Right", forward = 1.5 },
		cock = { LowerTorso = move(0, -0.62, 0.3, -8, 0, 0), UpperTorso = deg(-12, 0, 0), Head = deg(20, 0, 4) },
		hit = { LowerTorso = move(0, 0.06, -1.7, -14, 0, 0), UpperTorso = deg(4, 0, 0), Head = deg(20, 0, -6) },
		settle = 0.6,
	},
	-- the gravedigger: both fists up and back over his head, a long moment at the top, then the whole of him drops with
	-- them, and he stays bent over what he hit
	overhead = {
		step = { foot = "Left", forward = 1 },
		cock = { LowerTorso = move(0, 0.08, 0.34, 7, 0, 0), UpperTorso = deg(20, 0, 0), Head = deg(-2, 0, 0) },
		hit = { LowerTorso = move(0, -0.55, -1.2, -14, 0, 0), UpperTorso = deg(-34, 0, 0), Head = deg(20, 0, 0) },
		stuck = 0.5,
	},
	-- the man at arms: one hand feels for you, the other is drawn back at the hip; then a long step and that arm goes out as
	-- far as an arm goes, the shoulder turned in behind it, shuts on you and drags
	haul = {
		step = { foot = "Right", forward = 1.45 },
		cock = { LowerTorso = move(0, -0.2, 0.32, 0, -20, 0), UpperTorso = deg(4, -30, -4), Head = deg(4, 42, 2) },
		hit = { LowerTorso = move(0, -0.4, -1.65, -8, 26, 0), UpperTorso = deg(-14, 40, 4), Head = deg(14, -54, -4) },
		settle = 0.95,
	},
	-- the pikeman: the pole draws back along the body, the feet plant, then it goes
	thrust = {
		step = { foot = "Left", forward = 1.1 },
		cock = {
			UpperTorso = deg(4, 14, 0),
			RightUpperArm = deg(-28, 0, 0),
			RightLowerArm = deg(-40, 0, 0),
			LeftUpperArm = deg(-22, 0, 0),
			LeftLowerArm = deg(-30, 0, 0),
			LowerTorso = move(0, 0, 0.25),
			RightUpperLeg = deg(10, 0, 0),
			LeftUpperLeg = deg(-10, 0, 0),
		},
		hit = {
			UpperTorso = deg(-10, -12, 0),
			RightUpperArm = deg(24, 0, 0),
			RightLowerArm = deg(20, 0, 0),
			LeftUpperArm = deg(20, 0, 0),
			LeftLowerArm = deg(14, 0, 0),
			LowerTorso = move(0, -0.08, -0.7),
			RightUpperLeg = deg(16, 0, 0),
			LeftUpperLeg = deg(-14, 0, 0),
		},
	},
	-- the archer: the string hand comes back to the cheek, held, and let go
	draw = {
		cock = {
			UpperTorso = deg(0, -6, 0),
			RightUpperArm = deg(-18, 0, -22),
			RightLowerArm = deg(-34, 0, 0),
			Head = deg(0, 4, 0),
		},
		hit = {
			UpperTorso = deg(2, 4, 0),
			RightUpperArm = deg(14, 0, 8),
			RightLowerArm = deg(28, 0, 0),
			Head = deg(3, -2, 0),
		},
	},
	-- the Hollow Knight: the whole body winds to the right behind a sword drawn back over the
	-- shoulder (the plate groans), a long hold, then one wide cut across the front as the hips
	-- unwind and the weight comes onto the front foot. The head keeps the target while the body turns.
	sweep = {
		step = { foot = "Right", forward = 1 },
		cock = {
			LowerTorso = move(0, -0.35, 0.3, -4, -32, 0),
			UpperTorso = deg(12, -72, 0),
			Head = deg(-4, 46, 0),
			RightUpperArm = deg(-38, 0, 72),
			RightLowerArm = deg(62, 0, 0),
			LeftUpperArm = deg(24, 0, 42),
			LeftLowerArm = deg(72, 0, 0),
			RightUpperLeg = deg(10, 0, 0),
			RightLowerLeg = deg(-18, 0, 0),
			LeftUpperLeg = deg(-6, 0, 0),
			LeftLowerLeg = deg(12, 0, 0),
		},
		hit = {
			LowerTorso = move(0, -0.12, -0.85, 2, 44, 0),
			UpperTorso = deg(-8, 84, 0),
			Head = deg(0, -52, 0),
			RightUpperArm = deg(72, 0, 14),
			RightLowerArm = deg(10, 0, 0),
			LeftUpperArm = deg(78, 0, 36),
			LeftLowerArm = deg(12, 0, 0),
			RightUpperLeg = deg(-30, 0, 0),
			RightLowerLeg = deg(8, 0, 0),
			LeftUpperLeg = deg(18, 0, 0),
			LeftLowerLeg = deg(-12, 0, 0),
		},
		settle = 0.85,
	},
	-- the shieldman: the shield draws back on the shoulder, the sword rises, then the bash
	bash = {
		step = { foot = "Left", forward = 1 },
		cock = {
			UpperTorso = deg(0, -14, 0),
			LeftUpperArm = deg(-24, 0, 0),
			LeftLowerArm = deg(-30, 0, 0),
			RightUpperArm = deg(40, 0, 0),
			RightLowerArm = deg(20, 0, 0),
			LowerTorso = move(0, 0, 0.2),
		},
		hit = {
			UpperTorso = deg(-6, 16, 0),
			LeftUpperArm = deg(30, 0, 0),
			LeftLowerArm = deg(24, 0, 0),
			RightUpperArm = deg(-30, 0, 0),
			RightLowerArm = deg(-12, 0, 0),
			LowerTorso = move(0, -0.05, -0.6),
		},
	},
}

-- the shambler's other blows: a claw across from the right or from the left, and both arms up and down on you
local function swipe(s: number): Attack -- s: 1 the right hand, -1 the left
	return {
		step = { foot = if s > 0 then "Right" else "Left", forward = 1 },
		cock = { LowerTorso = move(0, -0.14, 0.24, 0, -16 * s, 0), UpperTorso = deg(8, -32 * s, -6 * s), Head = deg(0, 40 * s, 8 * s) },
		hit = { LowerTorso = move(0, -0.32, -1.1, -6, 22 * s, 0), UpperTorso = deg(-15, 40 * s, 7 * s), Head = deg(14, -50 * s, -6 * s) },
		settle = 0.95,
	}
end
ATTACKS.swipeRight = swipe(1)
ATTACKS.swipeLeft = swipe(-1)
ATTACKS.maul = {
	step = { foot = "Right", forward = 0.95 },
	cock = { LowerTorso = move(0, 0.04, 0.3, 6, 0, 0), UpperTorso = deg(19, -5, 0), Head = deg(4, 5, 7) },
	hit = { LowerTorso = move(0, -0.42, -1.15, -11, 0, 0), UpperTorso = deg(-24, 6, 0), Head = deg(24, -5, -8) },
}
-- the courier's other blow: it does not spring, it rakes, one hand after the other, coming in low
ATTACKS.rake = {
	step = { foot = "Left", forward = 1.2 },
	cock = { LowerTorso = move(0, -0.4, 0.24, -4, -20, 0), UpperTorso = deg(-2, -32, -7), Head = deg(14, 46, 8) },
	hit = { LowerTorso = move(0, -0.28, -1.4, -10, 20, 0), UpperTorso = deg(-6, 36, 8), Head = deg(18, -50, -8) },
	settle = 0.85,
}

-- the two that cannot be killed (2026-12-27): no blow. It leans down to your face and both hands take your head, and stay
ATTACKS.seize = {
	step = { foot = "Right", forward = 0.5 },
	cock = { LowerTorso = move(0, 0.05, 0.12, 3, 0, 0), UpperTorso = deg(8, -4, 0), Head = deg(4, 4, 5) },
	hit = { LowerTorso = move(0, -0.2, -0.35, -7, 0, 0), UpperTorso = deg(-17, 3, 0), Head = deg(34, -3, -11) }, -- (his face comes up to yours)
	stuck = 0.72,
}

--[[
	WHERE THE BARE HANDS GO (2026-12-26). In the body's own space, studs on a body whose shoulders are 4.6 up: x to its
	right, y above the ground, z back (you are at -z). For each hand:
	    p     where the hand is                        f   where its fingers point
	    n     where its palm looks                     e   where the elbow points (down and out when it is not said)
	    open  -1 the fingers spread, 0 as they hang, 1 a fist
	`cock` is held at the end of the windup, `arc` is on the way, `hit` is the strike, `drag` where the hand goes with what it
	has caught. `late` seconds after the other hand. At the strike the path bends to where you are (ZombieMotion.hands).
	The left hand is the right one in a mirror, unless it is said.
]]
export type Reach = { p: Vector3, f: Vector3, n: Vector3, e: Vector3?, open: number? }
export type HandPath = { cock: Reach, arc: Reach?, hit: Reach, drag: Reach?, late: number?, weight: number? }

local V = Vector3.new

local function mirror(h: HandPath, late: number?, by: Vector3?): HandPath
	local function flip(r: Reach?): Reach?
		if not r then
			return nil
		end
		local function m(v: Vector3): Vector3
			return V(-v.X, v.Y, v.Z)
		end
		return { p = m(r.p) + (by or Vector3.zero), f = m(r.f), n = m(r.n), e = r.e and m(r.e), open = r.open }
	end
	return { cock = flip(h.cock) :: Reach, arc = flip(h.arc), hit = flip(h.hit) :: Reach, drag = flip(h.drag), late = late, weight = h.weight }
end

local SEIZE: HandPath = {
	cock = { p = V(0.72, 4.45, -1.15), f = V(0.12, 0.8, -0.6), n = V(-0.1, -0.5, -1), open = -0.9 },
	hit = { p = V(0.4, 4.2, -3.75), f = V(-0.1, 0.28, -1), n = V(-0.5, -0.85, 0), open = -0.7 },
	drag = { p = V(0.3, 3.65, -2.75), f = V(-0.2, 0.05, -1), n = V(-0.55, -0.85, 0), open = 0.7 },
}
local CLAW: HandPath = {
	cock = { p = V(1.5, 4.95, 0.05), f = V(0.2, 0.85, -0.3), n = V(-0.45, 0.1, -1), e = V(1, -0.5, 0.5), open = -0.8 },
	arc = { p = V(1.05, 4.75, -2.5), f = V(0.05, 0.35, -1), n = V(-0.95, -0.2, -0.1), e = V(1, -0.5, 0), open = -0.5 },
	hit = { p = V(0.05, 4.25, -3.35), f = V(-0.65, 0, -0.8), n = V(-0.75, -0.4, 0.5), e = V(1, -0.5, 0), open = -0.15 },
	drag = { p = V(-1.0, 3.2, -2.35), f = V(-0.85, -0.45, -0.35), n = V(-0.3, -0.5, 0.85), e = V(0.9, -0.6, 0), open = 0.35 },
}
-- what the hand that does not strike does meanwhile: held out in front, then flung back for balance
local BALANCE: HandPath = {
	cock = { p = V(0.7, 3.95, -1.5), f = V(-0.15, 0.35, -0.9), n = V(-0.5, -0.85, 0), open = -0.2 },
	hit = { p = V(1.15, 3.3, -0.15), f = V(0.2, -0.75, -0.35), n = V(-0.9, 0, 0.4), open = 0 },
	weight = 0.85,
}
local HEAVE: HandPath = {
	cock = { p = V(0.75, 6.0, -0.35), f = V(-0.1, 0.9, 0.2), n = V(-0.2, 0.2, -1), e = V(1, 0.1, -0.5), open = -0.8 },
	arc = { p = V(0.6, 5.75, -2.3), f = V(-0.05, 0.5, -0.9), n = V(-0.2, -0.6, -0.9), e = V(1, -0.2, -0.3), open = -0.6 },
	hit = { p = V(0.4, 4.35, -3.4), f = V(-0.1, -0.2, -1), n = V(-0.25, -1, 0), e = V(1, -0.4, 0), open = -0.3 },
	drag = { p = V(0.4, 2.95, -2.5), f = V(-0.1, -0.7, -0.75), n = V(-0.35, -0.65, 0.6), open = 0.55 },
}
ZombieAnims.HANDS = {
	shove = { Right = SEIZE, Left = mirror(SEIZE, 0.05, V(0, -0.12, 0.1)) },
	swipeRight = { Right = CLAW, Left = mirror(BALANCE) },
	swipeLeft = { Right = BALANCE, Left = mirror(CLAW) },
	maul = { Right = HEAVE, Left = mirror(HEAVE, 0.06, V(0, -0.15, 0.15)) },
	lunge = {
		Right = {
			cock = { p = V(1.05, 3.5, 0.75), f = V(0.15, -0.7, 0.6), n = V(-0.7, 0.2, 0.6), e = V(0.7, 0.2, 1), open = -0.4 },
			arc = { p = V(0.85, 3.8, -2.2), f = V(0, 0.2, -1), n = V(-0.6, -0.8, 0), open = -0.9 },
			hit = { p = V(0.4, 3.95, -4.3), f = V(-0.1, 0.3, -1), n = V(-0.5, -0.85, 0), open = -0.9 },
			drag = { p = V(0.32, 3.5, -3.3), f = V(-0.2, 0, -1), n = V(-0.6, -0.8, 0), open = 0.8 },
		},
	},
	rake = { Right = CLAW, Left = mirror(CLAW, 0.17) },
	overhead = {
		Right = {
			cock = { p = V(0.3, 6.15, -0.1), f = V(-0.25, 0.7, 0.6), n = V(-1, -0.1, 0), e = V(1, 0.2, -0.4), open = 1 },
			arc = { p = V(0.28, 6.0, -2.0), f = V(-0.2, 0.55, -0.85), n = V(-1, -0.1, 0), e = V(1, 0, -0.2), open = 1 },
			hit = { p = V(0.24, 4.1, -3.4), f = V(-0.2, -0.25, -1), n = V(-1, -0.2, 0), e = V(1, -0.3, 0), open = 1 },
			drag = { p = V(0.26, 2.35, -2.7), f = V(-0.2, -0.6, -0.85), n = V(-1, -0.2, 0), e = V(1, -0.3, 0), open = 1 },
		},
	},
	haul = {
		Right = {
			cock = { p = V(1.05, 3.55, 0.45), f = V(0, -0.15, -1), n = V(-0.95, -0.2, 0), e = V(0.6, -0.2, 1), open = -0.3 },
			hit = { p = V(0.12, 4.45, -4.6), f = V(-0.05, 0.2, -1), n = V(-0.5, -0.85, 0), open = -0.8 },
			drag = { p = V(0.3, 3.6, -2.9), f = V(-0.15, 0, -1), n = V(-0.6, -0.8, 0), open = 0.95 },
		},
		Left = {
			cock = { p = V(-0.45, 4.35, -2.35), f = V(0.1, 0.25, -1), n = V(0.3, -0.95, 0), open = -0.7 },
			hit = { p = V(-1.15, 3.35, 0.1), f = V(-0.2, -0.75, -0.3), n = V(0.9, 0, 0.4), open = 0 },
			weight = 0.9,
		},
	},
} :: { [string]: { Right: HandPath?, Left: HandPath? } }
do
	local take: HandPath = {
		cock = { p = V(0.95, 4.7, -1.5), f = V(-0.1, 0.6, -0.8), n = V(-0.7, 0, -0.7), e = V(1, -0.2, 0.2), open = -0.9 },
		hit = { p = V(0.6, 4.75, -2.62), f = V(-0.25, 0.35, -0.9), n = V(-1, -0.05, 0.1), e = V(1, -0.5, 0.1), open = -0.35 },
		drag = { p = V(0.46, 4.8, -2.4), f = V(-0.35, 0.4, -0.85), n = V(-1, 0, 0.2), e = V(1, -0.5, 0.1), open = 0.25 },
	}
	ZombieAnims.HANDS.seize = { Right = take, Left = mirror(take, 0.05, V(0, -0.1, 0.05)) }
end
-- the crawler has the left one only, and comes from the floor (its shoulder is two studs up, not four and a half)
ZombieAnims.HANDS.grab = {
	Left = {
		cock = { p = V(-1.05, 2.75, -1.0), f = V(-0.15, 0.85, -0.4), n = V(0.2, -0.3, -1), e = V(-1, -0.3, 0.4), open = -0.9 },
		arc = { p = V(-0.75, 2.7, -2.6), f = V(0, 0.4, -1), n = V(0.2, -0.8, -0.6), e = V(-1, -0.2, 0.2), open = -0.8 },
		hit = { p = V(-0.2, 2.0, -3.7), f = V(0.15, 0.05, -1), n = V(0.35, -0.95, 0), e = V(-1, -0.2, 0.2), open = -0.6 },
		drag = { p = V(-0.35, 0.75, -2.9), f = V(0.2, -0.45, -0.9), n = V(0.35, -0.9, 0.3), e = V(-1, 0.1, 0.2), open = 0.7 },
	},
}
ZombieAnims.HANDS.lunge.Left = mirror(ZombieAnims.HANDS.lunge.Right :: HandPath, 0.03, V(0, -0.1, 0.15))
ZombieAnims.HANDS.overhead.Left = mirror(ZombieAnims.HANDS.overhead.Right :: HandPath, 0, V(0, 0.16, 0.05))

-- the second crawler (CrawlerVersion 2): it rears up on its one arm and claws at your legs
ATTACKS.grab = {
	cock = {
		UpperTorso = deg(14, -10, 0),
		Head = deg(12, 6, 0),
		LeftUpperArm = deg(34, 0, 12),
		LeftLowerArm = deg(40, 0, 0),
		RightUpperArm = deg(-30, 0, 6),
		LowerTorso = move(0, 0.05, 0.25),
	},
	hit = {
		UpperTorso = deg(-20, 12, 0),
		Head = deg(-12, -6, 0),
		LeftUpperArm = deg(-46, 0, -4),
		LeftLowerArm = deg(-20, 0, 0),
		RightUpperArm = deg(-40, 0, 10),
		LowerTorso = move(0, -0.02, -0.8),
	},
	settle = 0.8,
}

--[[
	WEAPON ATTACKS (2026-11-14). A body that holds its weapon in a fist (tools/zombie/Grip) attacks by moving the WEAPON:
	the clip below moves the body (hips, chest, head, legs) and a GRIP track (ZombieAnims.GRIPS) moves the fist along a
	path in the chest's space; ZombieAnimController solves the arm to it every frame (Shared/Anim/ArmIK) and the second
	hand follows the haft. So a thrust goes where a thrust goes, whatever the arm is built like.
]]
ATTACKS.spearThrust = {
		step = { foot = "Left", forward = 1.3 },
	cock = { LowerTorso = move(0, -0.12, 0.3, 0, -10, 0), UpperTorso = deg(4, 18, 0), Head = deg(0, -12, 0), RightUpperLeg = deg(12, 0, 0), RightLowerLeg = deg(-14, 0, 0), LeftUpperLeg = deg(-8, 0, 0) },
	hit = { LowerTorso = move(0, -0.2, -0.85, -4, 8, 0), UpperTorso = deg(-12, -16, 0), Head = deg(4, 10, 0), RightUpperLeg = deg(-22, 0, 0), RightLowerLeg = deg(-10, 0, 0), LeftUpperLeg = deg(30, 0, 0), LeftLowerLeg = deg(-34, 0, 0) },
}
ATTACKS.knightCleave = {
		step = { foot = "Right", forward = 1.2 },
	cock = { LowerTorso = move(0, -0.25, 0.3, 0, -22, 0), UpperTorso = deg(10, -38, 0), Head = deg(-4, 30, 0), RightUpperLeg = deg(10, 0, 0), RightLowerLeg = deg(-16, 0, 0), LeftUpperLeg = deg(-6, 0, 0), LeftLowerLeg = deg(10, 0, 0) },
	hit = { LowerTorso = move(0, -0.4, -0.9, -6, 26, 0), UpperTorso = deg(-22, 34, 0), Head = deg(8, -24, 0), RightUpperLeg = deg(-28, 0, 0), RightLowerLeg = deg(6, 0, 0), LeftUpperLeg = deg(24, 0, 0), LeftLowerLeg = deg(-28, 0, 0) },
	settle = 0.85,
}
ATTACKS.knightSweep = {
		step = { foot = "Right", forward = 1.1 },
	cock = { LowerTorso = move(0, -0.35, 0.3, -4, -32, 0), UpperTorso = deg(12, -60, 0), Head = deg(-4, 42, 0), RightUpperLeg = deg(10, 0, 0), RightLowerLeg = deg(-18, 0, 0), LeftUpperLeg = deg(-6, 0, 0), LeftLowerLeg = deg(12, 0, 0) },
	hit = { LowerTorso = move(0, -0.12, -0.85, 2, 44, 0), UpperTorso = deg(-8, 70, 0), Head = deg(0, -48, 0), RightUpperLeg = deg(-30, 0, 0), RightLowerLeg = deg(8, 0, 0), LeftUpperLeg = deg(18, 0, 0), LeftLowerLeg = deg(-12, 0, 0) },
	settle = 0.85,
}
ATTACKS.kingCut = {
		step = { foot = "Right", forward = 1 },
	cock = { LowerTorso = move(0, -0.15, 0.25, 0, -16, 0), UpperTorso = deg(6, -30, 0), Head = deg(0, 22, 0), RightUpperLeg = deg(8, 0, 0), RightLowerLeg = deg(-10, 0, 0) },
	hit = { LowerTorso = move(0, -0.25, -0.7, -4, 20, 0), UpperTorso = deg(-14, 28, 0), Head = deg(4, -18, 0), RightUpperLeg = deg(-20, 0, 0), LeftUpperLeg = deg(18, 0, 0), LeftLowerLeg = deg(-20, 0, 0) },
}
ATTACKS.kingCleave = {
		step = { foot = "Right", forward = 1.5 },
	cock = { LowerTorso = move(0, -0.3, 0.35, 4, -12, 0), UpperTorso = deg(16, -20, 0), Head = deg(-6, 14, 0), RightUpperLeg = deg(14, 0, 0), RightLowerLeg = deg(-20, 0, 0), LeftUpperLeg = deg(-8, 0, 0) },
	hit = { LowerTorso = move(0, -0.5, -1.0, -10, 16, 0), UpperTorso = deg(-30, 18, 0), Head = deg(12, -12, 0), RightUpperLeg = deg(-30, 0, 0), RightLowerLeg = deg(10, 0, 0), LeftUpperLeg = deg(28, 0, 0), LeftLowerLeg = deg(-34, 0, 0) },
	settle = 0.9,
}

-- the grip paths: per attack kind, per hand, the fist's place (studs, the chest's axes: x right, y up, z back) and turn
-- (degrees: yaw about up, + turns the weapon to its left; pitch about x, + lifts its point) AWAY FROM ITS REST hold
export type GripPose = { p: Vector3, yaw: number?, pitch: number?, roll: number? }
ZombieAnims.GRIPS = {
	spearThrust = {
		Right = { cock = { p = Vector3.new(0.12, 0.04, 0.7), yaw = -4, pitch = 3 }, hit = { p = Vector3.new(-0.3, 0.3, -1.7), yaw = 6, pitch = 6 } },
	},
	knightCleave = {
		Right = { cock = { p = Vector3.new(0.55, 1.55, 0.75), yaw = -10, pitch = 118 }, hit = { p = Vector3.new(-0.9, -0.55, -0.7), yaw = 42, pitch = -48 }, arc = Vector3.new(0.2, 0.35, -0.75) },
	},
	knightSweep = {
		Right = { cock = { p = Vector3.new(0.9, 0.55, 0.55), yaw = -85, pitch = -4 }, hit = { p = Vector3.new(-0.85, 0.35, -0.75), yaw = 75, pitch = -6 }, arc = Vector3.new(0.25, 0, -0.7) },
	},
	kingCut = {
		Right = { cock = { p = Vector3.new(0.45, 1.5, 0.6), yaw = -6, pitch = 125 }, hit = { p = Vector3.new(-0.75, -0.35, -0.95), yaw = 40, pitch = -35 }, arc = Vector3.new(0.2, 0.3, -0.7) },
		Left = { cock = { p = Vector3.new(0.05, 0.1, -0.1) }, hit = { p = Vector3.new(0.15, 0, 0.3), yaw = 8 } },
	},
	kingCleave = {
		Right = { cock = { p = Vector3.new(0.2, 1.8, 0.7), yaw = 0, pitch = 140 }, hit = { p = Vector3.new(-0.4, -0.7, -1.1), yaw = 20, pitch = -60 }, arc = Vector3.new(0.1, 0.45, -0.6) },
	},
} :: { [string]: { [string]: { cock: GripPose, hit: GripPose, arc: Vector3? } } }

-- THE BLOCK (the King): the shield comes up across the front, the sword drawn back, the knees bend. Held while the
-- server says "Guard".
local BLOCK_BODY: Pose = { LowerTorso = move(0, -0.25, 0.1), UpperTorso = deg(-6, 14, 0), Head = deg(-6, -10, 0), RightUpperLeg = deg(16, 0, 0), RightLowerLeg = deg(-22, 0, 0), LeftUpperLeg = deg(-10, 0, 0), LeftLowerLeg = deg(-8, 0, 0) }
ZombieAnims.BLOCK_GRIP = {
	Left = { p = Vector3.new(0.45, 0.55, -0.4), yaw = -22, pitch = 6 },
	Right = { p = Vector3.new(0.2, 0.25, 0.45), pitch = 18 },
} :: { [string]: GripPose }
ZombieAnims.BLOCK_IN = 0.14

-- THE ARMS BEFORE THE FACE (the sleepers of the Pest House in a light: the server says "Guard" = "face"). One forearm goes across
-- the eyes, the other hand is held out against the light; the body leans back from it and the face is turned down and aside.
local SHADE_BODY: Pose = { LowerTorso = move(0, -0.22, 0.16), UpperTorso = deg(9, 17, 0), Head = deg(-17, 24, -5), RightUpperLeg = deg(12, 0, 0), RightLowerLeg = deg(-20, 0, 0), LeftUpperLeg = deg(-6, 0, 0), LeftLowerLeg = deg(-12, 0, 0) }
ZombieAnims.SHADE = {
	Right = { p = V(-0.34, 5.42, -1.08), f = V(-0.95, 0.3, -0.1), n = V(0.05, -0.25, -1), e = V(1, -0.5, -0.55), open = -0.15 },
	Left = { p = V(-0.62, 4.72, -1.78), f = V(0.16, 0.95, -0.3), n = V(0.12, -0.1, -1), e = V(-0.8, -1, 0.1), open = -0.75 },
} :: { [string]: Reach }
ZombieAnims.SHADE_IN = 0.24

-- Which attack each type uses (a list: one is picked at each blow).
local KIND: { [string]: string } = {
	undead_shambler = "shove",
	undead_crawler = "grab", -- rearing up on its one arm (the first, legless crawler shoved like the shambler)
	undead_runner = "lunge",
	undead_brute_heavy = "overhead",
	undead_spearman = "haul",
	undead_sentinel = "bash",
	undead_knight = "overhead", -- two iron fists: his sword went with the spears (2026-12-26)
	the_king = "kingCut",
	the_drowned = "seize",
	the_huntsman = "seize", -- (none of the four strikes a blow since 2026-12-27: Server/World/Trial/Catch)
	plague_doctor = "seize",
	the_nurse = "seize",
	-- the people who were cured and fight beside the players
	cured_villager = "overhead",
	cured_villager_bow = "draw",
}
ZombieAnims.VARIANTS = {
	undead_shambler = { "shove", "swipeRight", "maul", "swipeLeft" },
	undead_runner = { "lunge", "rake" },
	undead_spearman = { "haul", "shove" },
	undead_brute_heavy = { "overhead", "overhead", "swipeRight" },
	undead_knight = { "overhead", "haul", "swipeRight" },
	cured_villager = { "overhead", "swipeRight", "shove" },
} :: { [string]: { string } }

local function attackFrames(a: Attack, W: number, S: number, R: number): { Frame }
	local frames: { Frame } = {}
	local function add(t: number, ease: Ease, pose: Pose)
		table.insert(frames, { time = t, ease = ease, pose = pose })
	end
	local zero: Pose = {}
	for bone in a.cock do
		zero[bone] = CFrame.new()
	end
	for bone in a.hit do
		zero[bone] = CFrame.new()
	end

	add(0, "smooth", zero)
	-- it loads the other way first: a small step toward the strike, before the cock
	add(W * 0.18, "out", part(a.hit, 0.16))
	-- the windup arrives at the top early, so the last quarter of it is a HOLD (that is what the player reads); the
	-- hold creeps on a little further back, the way a drawn arm does
	add(W * 0.72, "smooth", part(a.cock, 0.96))
	add(W, "smooth", part(a.cock, 1.05))
	-- the strike accelerates into the target, and goes past it
	add(W + S * 0.85, "in", a.hit)
	add(W + S * 1.15, "out", part(a.hit, 1.07))
	if a.stuck then
		-- in the ground: it jars, and stays while the body pulls at it
		add(W + S + R * 0.16, "smooth", part(a.hit, 0.95))
		add(W + S + R * a.stuck * 0.8, "smooth", part(a.hit, 1.02))
		add(W + S + R * a.stuck, "in", part(a.hit, 0.9))
		add(W + S + R, "smooth", zero)
	else
		-- it rebounds a little toward the cock, comes back past its rest, then settles
		local settle = a.settle or 1
		add(W + S + R * 0.34 * settle, "smooth", between(a.hit, a.cock, 0.2))
		add(W + S + R * 0.74 * settle, "smooth", part(a.hit, 0.07))
		add(W + S + R * settle, "smooth", zero)
		if settle < 1 then
			add(W + S + R, "flat", zero)
		end
	end
	return frames
end

--[[
	Each joint a little after the one that carries it (seconds, against the clip's own time: the hips and chest a hair
	early, the hands late), sampled thirty times a second and joined by straight lines.
]]
local LAG: { [string]: number } = {
	LowerTorso = -0.035,
	UpperTorso = -0.012,
	Head = 0.05,
	RightUpperArm = 0.012,
	LeftUpperArm = 0.022,
	RightLowerArm = 0.045,
	LeftLowerArm = 0.055,
	RightHand = 0.07,
	LeftHand = 0.08,
	RightUpperLeg = -0.01,
	LeftUpperLeg = 0.01,
	RightLowerLeg = 0.015,
	LeftLowerLeg = 0.03,
}

local function overlap(ClipPlayer: any, frames: { Frame }, scale: number?): { Frame }
	local clip = ClipPlayer.clip("whole", frames, false)
	local length = clip.length
	local groups: { [number]: { string } } = {}
	for _, bone in clip.bones do
		local lag = (LAG[bone] or 0) * (scale or 1)
		groups[lag] = groups[lag] or {}
		table.insert(groups[lag], bone)
	end
	local n = math.max(2, math.ceil((length + 0.1) * 30))
	local out: { Frame } = {}
	for i = 0, n do
		local t = (length + 0.1) * i / n
		local pose: Pose = {}
		for lag, bones in groups do
			local whole: Pose = {}
			ClipPlayer.sample(clip, math.clamp(t - lag, 0, length), whole, 1)
			for _, bone in bones do
				pose[bone] = whole[bone]
			end
		end
		out[i + 1] = { time = t, ease = "flat", pose = pose }
	end
	return out
end

--==========================================================================
-- GRIP TRACKS: the weapon's path for an attack, keyed like attackFrames
--==========================================================================
export type GripKey = { time: number, ease: Ease, p: Vector3, yaw: number, pitch: number, roll: number }

local function gp(g: GripPose?, f: number): GripKey
	local p = g and g.p or Vector3.zero
	return { time = 0, ease = "smooth", p = p * f, yaw = (g and g.yaw or 0) * f, pitch = (g and g.pitch or 0) * f, roll = (g and g.roll or 0) * f }
end

local function gmix(a: GripKey, b: GripKey, f: number): GripKey
	return { time = 0, ease = "smooth", p = a.p:Lerp(b.p, f), yaw = a.yaw + (b.yaw - a.yaw) * f, pitch = a.pitch + (b.pitch - a.pitch) * f, roll = a.roll + (b.roll - a.roll) * f }
end

-- The grip keys of attack `kind` for each hand that has a path, at the server's timings.
function ZombieAnims.gripTrack(kind: string, t: Timing): { [string]: { GripKey } }?
	local spec = ZombieAnims.GRIPS[kind]
	local a = ATTACKS[kind]
	if not spec or not a then
		return nil
	end
	local W, S, R = t.windup, t.strike, t.recover
	local out = {}
	for side, g in spec do
		local zero, cock, hit = gp(nil, 0), gp(g.cock, 1), gp(g.hit, 1)
		local keys: { GripKey } = {}
		local function add(time: number, ease: Ease, k: GripKey)
			k.time, k.ease = time, ease
			table.insert(keys, k)
		end
		add(0, "smooth", gp(nil, 0))
		add(W * 0.18, "out", gp(g.hit, 0.16))
		add(W * 0.74, "smooth", gp(g.cock, 0.96))
		add(W, "smooth", gp(g.cock, 1.04))
		-- a blade does not go from the shoulder to the target in a straight line: half way it is out on its arc
		if g.arc then
			local half = gmix(cock, hit, 0.5)
			half.p += g.arc
			add(W + S * 0.55, "in", half)
			add(W + S * 0.95, "flat", gp(g.hit, 1))
		else
			add(W + S * 0.95, "in", gp(g.hit, 1))
		end
		local settle = a.settle or 1
		add(W + S * 1.2, "out", gmix(cock, hit, 1.06))
		add(W + S + R * 0.38 * settle, "smooth", gmix(hit, cock, 0.18))
		add(W + S + R * 0.76 * settle, "smooth", gp(g.hit, 0.07))
		add(W + S + R * settle, "smooth", zero)
		if settle < 1 then
			add(W + S + R, "flat", gp(nil, 0))
		end
		out[side] = keys
	end
	return out
end

--==========================================================================
-- HAND TRACKS: the bare hands' paths for an attack, keyed like attackFrames
--==========================================================================
export type HandKey = { time: number, ease: Ease, w: number, p: Vector3, f: Vector3, n: Vector3, e: Vector3, open: number, aim: number }

-- The keys of both hands of attack `kind` at the server's timings (nil: not a blow with bare hands). `w` is how much of the
-- path there is over the hanging arm: nothing at the start, nothing at the end.
function ZombieAnims.handTrack(kind: string, t: Timing): { [string]: { HandKey } }?
	local spec = ZombieAnims.HANDS[kind]
	if not spec then
		return nil
	end
	local W, S, R = t.windup, t.strike, t.recover
	local out: { [string]: { HandKey } } = {}
	local paths: { [string]: HandPath } = spec :: any
	for side, h in paths do
		local most, late = h.weight or 1, h.late or 0
		local out1 = if side == "Right" then 0.7 else -0.7
		local keys: { HandKey } = {}
		local function add(time: number, ease: Ease, r: Reach, w: number, aim: number, toward: Reach?, k: number?)
			local p, f, n, open = r.p, r.f.Unit, r.n.Unit, r.open or 0
			if toward then
				local by = k or 0
				p, f, n, open = p:Lerp(toward.p, by), f:Lerp(toward.f.Unit, by), n:Lerp(toward.n.Unit, by), open + ((toward.open or 0) - open) * by
			end
			table.insert(keys, { time = time, ease = ease, w = w * most, p = p, f = f, n = n, e = (r.e or V(out1, -1, 0.35)).Unit, open = math.clamp(open, -1, 1), aim = aim })
		end
		local drag = h.drag or h.hit
		add(W * 0.1, "smooth", h.cock, 0, 0)
		add(W * 0.7 + late, "smooth", h.cock, 1, 0.15)
		add(W + late * 0.6, "smooth", h.cock, 1, 0.2, h.hit, -0.05) -- the hold creeps on, a little further back
		if h.arc then
			add(W + S * 0.5 + late, "in", h.arc, 1, 0.6)
			add(W + S * 0.95 + late, "flat", h.hit, 1, 1)
		else
			add(W + S * 0.95 + late, "in", h.hit, 1, 1)
		end
		add(W + S * 1.1 + 0.04 + late, "out", h.hit, 1, 1, drag, 0.1)
		add(W + S + R * 0.36 + late, "smooth", drag, 0.9, 0.5)
		add(W + S + R * 0.9, "smooth", drag, 0, 0)
		out[side] = keys
	end
	return out
end

--[[
	THE CRAWLER'S ARM (2026-12-26). While the hand is down it STAYS on its spot of the floor: the root goes on at an even
	pace, so in the root's space the hand goes straight back at that pace, and the body is seen to be dragged over it. Then
	it is lifted out to the side, brought round low, and thrown forward again. The fingers turn outward as the shoulder
	passes the hand, as a wrist must. In step with the clip `crawl2`; used with ZombieMotion.hands.
]]
local function crawlHand(): { [string]: { HandKey } }
	local T = ZombieAnims.CRAWL2_SECONDS
	local D = ZombieAnims.CRAWL2_PACE * T
	local z = -1.5 -- where it comes down
	local keys: { HandKey } = {}
	local function key(p: number, ease: Ease, at: Vector3, f: Vector3, n: Vector3, e: Vector3, open: number)
		table.insert(keys, { time = p * T, ease = ease, w = 1, p = at, f = f.Unit, n = n.Unit, e = e.Unit, open = open, aim = 1 })
	end
	local over = { V(-1.15, 1.5, -1.35), V(-0.1, 0.1, -1), V(0.5, -0.85, 0), V(-1, 0.3, 0.3) }
	key(0, "flat", over[1], over[2], over[3], over[4], 0.1)
	key(0.24, "smooth", V(-0.85, 2.15, -2.15), V(0, 0.45, -1), V(0.1, -0.9, -0.45), V(-1, 0, 0.3), -0.7)
	key(CRAWL_PLANT, "in", V(-0.7, 0.13, z), V(0.1, -0.06, -1), V(0, -1, 0.06), V(-1, 0.5, 0.3), -0.5)
	key(0.65, "flat", V(-0.7, 0.13, z + D * (0.65 - CRAWL_PLANT)), V(-0.45, -0.1, -0.9), V(0, -1, 0.1), V(-1, 0.6, 0.2), 0.1)
	key(CRAWL_LIFT, "flat", V(-0.7, 0.13, z + D * (CRAWL_LIFT - CRAWL_PLANT)), V(-1, -0.2, -0.15), V(-0.2, -1, 0.1), V(-0.9, 0.7, 0.1), 0.3)
	key(0.91, "out", V(-1.1, 0.65, -0.75), V(-0.75, -0.3, -0.6), V(0.2, -0.95, 0.2), V(-0.8, 0.7, 0.2), 0.35)
	key(1, "flat", over[1], over[2], over[3], over[4], 0.1)
	return { Left = keys }
end
ZombieAnims.CRAWL_HAND = crawlHand()

-- The grip at `t` seconds along a track (holding the last key after its end).
function ZombieAnims.sampleGrip(ClipPlayer: any, keys: { GripKey }, t: number): (Vector3, number, number, number)
	local n = #keys
	if n == 0 then
		return Vector3.zero, 0, 0, 0
	end
	if t <= keys[1].time then
		local k = keys[1]
		return k.p, k.yaw, k.pitch, k.roll
	end
	for i = 1, n - 1 do
		local a, b = keys[i], keys[i + 1]
		if t < b.time then
			local span = b.time - a.time
			local f = if span > 0 then ClipPlayer.ease(b.ease, (t - a.time) / span) else 1
			return a.p:Lerp(b.p, f), a.yaw + (b.yaw - a.yaw) * f, a.pitch + (b.pitch - a.pitch) * f, a.roll + (b.roll - a.roll) * f
		end
	end
	local k = keys[n]
	return k.p, k.yaw, k.pitch, k.roll
end

--==========================================================================
-- HOLDS: what the arms of a body that carries a weapon do while it stands and walks
--==========================================================================
--[[
	A body that holds a weapon (STYLE below) walks and idles with clips that leave its arms alone, and its arms play its
	HOLD instead: the weapon carried at the ready, breathing with the body, the point wandering a little. The rest pose
	(the weapon in the hands) is baked into the body's joints (tools/zombie/Arms), so a hold is small deltas.
]]
local function holdFrames(style: string): { Frame }
	local S = 1.6
	local function f(t: number, a: number, b: number, c: number): Frame
		local pose: Pose = {
			RightUpperArm = deg(a, 0, b * 0.5),
			RightLowerArm = deg(b, 0, 0),
			LeftUpperArm = deg(-a * 0.6, 0, -b * 0.4),
			LeftLowerArm = deg(c, 0, 0),
		}
		if style == "spear" then
			-- the point weaves: a hunter's spear, never quite still
			pose.RightHand = deg(c * 0.5, a * 0.6, 0)
		elseif style == "sword2h" or style == "sword" then
			pose.RightHand = deg(-a * 0.5, 0, c * 0.4)
		end
		return { time = t, ease = "smooth", pose = pose }
	end
	return {
		f(0, 0, 0, 0),
		f(S * 0.5, 2.5 * S, -2, 1.5),
		f(S, -1, 1.5, -1),
		f(S * 1.5, 3, -1, 2),
		f(S * 2, 0, 0, 0),
	}
end

-- How each type holds what it holds (nil: empty hands, its arms swing with the walk).
--   hold     the HOLD clip its arms play
--   twoHands the other hand is put on the weapon every frame (ZombieAnimController): the weapon's second grip is an
--            Attachment called "Grip2"
ZombieAnims.STYLE = {
	the_king = { hold = "sword" },
	cured_villager_bow = { hold = "bow" },
} :: { [string]: { hold: string, twoHands: string? } }

--==========================================================================
-- Building (ClipPlayer clips: played by writing the joints' Transform, so they play in the published game too)
--==========================================================================
export type Timing = { windup: number, strike: number, recover: number }

export type Set = {
	aggro: { any },
	aggroArmed: { any }, -- the arms left out: they belong to the weapon
	crawl: any, -- the first (legless) crawler: its walk and run alike
	crawlDeath: any,
	crawl2: any, -- the second crawler (CrawlerVersion 2)
	crawl2Idle: any,
	crawlDeath2: any,
	death: { any },
	attack: { [string]: any }, -- by kind
	grips: { [string]: { [string]: { GripKey } }? }, -- by kind: the weapon's path, per hand
	hands: { [string]: { [string]: { HandKey } }? }, -- by kind: the bare hands' paths
	hold: { [string]: any }, -- by style
	kindOf: { [string]: string }, -- by enemy type
	length: { [string]: number }, -- seconds, by kind
	windup: { [string]: number }, -- of which these before the strike
	steps: { [string]: { Step } }, -- by kind: when a foot goes out, and when it comes back
}

-- At `at` seconds into the attack `foot` steps `forward` studs out from where it likes to stand, over `dur` seconds
-- (0 forward: it comes back).
export type Step = { at: number, foot: string, forward: number, dur: number }

local function strip(frames: { Frame }, bones: { string }): { Frame }
	for _, fr in frames do
		for _, b in bones do
			fr.pose[b] = nil
		end
	end
	return frames
end

local ARMS = { "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm", "RightHand", "LeftHand" }

--[[
	Builds the whole set as ClipPlayer clips. `timings` is by ATTACK KIND: { windup, strike, recover }, so an attack clip
	lasts exactly as long as the server's attack does. Two units may share a kind and not its pace (the gravedigger's claw is
	slower than the shambler's): the timing called "kind@unit" is that unit's own, and so is the clip (`ZombieAnims.of`).
	`ClipPlayer` is handed in (Shared/Anim/ClipPlayer).
]]
function ZombieAnims.build(ClipPlayer: any, timings: { [string]: Timing }): Set
	local function clip(name: string, frames: { Frame }, looped: boolean)
		return ClipPlayer.clip(name, frames, looped)
	end
	local set: Set = {
		aggro = {},
		aggroArmed = {},
		crawl = clip("ZombieCrawl", crawlFrames(), true),
		crawlDeath = clip("ZombieCrawlDeath", crawlDeathFrames(), false),
		crawl2 = clip("ZombieCrawl2", crawl2Frames(), true),
		crawl2Idle = clip("ZombieCrawl2Idle", crawl2IdleFrames(), true),
		crawlDeath2 = clip("ZombieCrawlDeath2", crawlDeath2Frames(), false),
		death = {},
		attack = {},
		grips = {},
		hands = {},
		hold = {},
		kindOf = KIND,
		length = {},
		windup = {},
		steps = {},
	}
	for i, frames in aggroClips() do
		set.aggro[i] = clip("ZombieAggro" .. i, overlap(ClipPlayer, frames), false)
	end
	for i, frames in aggroClips() do
		set.aggroArmed[i] = clip("ZombieAggroArmed" .. i, overlap(ClipPlayer, strip(frames, ARMS)), false)
	end
	for i, frames in deathClips() do
		set.death[i] = clip("ZombieDeath" .. i, overlap(ClipPlayer, frames, 1.3), false)
	end
	local all: { [string]: string } = {}
	for kind in ATTACKS do
		all[kind] = kind
	end
	for name in timings do
		local kind = string.match(name, "^(.-)@")
		if kind and ATTACKS[kind] then
			all[name] = kind
		end
	end
	for kind, base in all do
		local a = ATTACKS[base]
		local t = timings[kind] or { windup = 0.8, strike = 0.15, recover = 0.6 }
		local frames = attackFrames(a, t.windup, t.strike, t.recover)
		set.length[kind] = frames[#frames].time
		set.windup[kind] = t.windup
		set.attack[kind] = clip("ZombieAttack_" .. kind, overlap(ClipPlayer, frames), false)
		if a.step then
			local W, S, R = t.windup, t.strike, t.recover
			local out = math.min(0.32, W * 0.12 + S * 0.8)
			set.steps[kind] = {
				{ at = W + S * 0.8 - out, foot = a.step.foot, forward = a.step.forward, dur = out },
				{ at = W + S + R * (if a.stuck then a.stuck else 0.42), foot = a.step.foot, forward = 0, dur = math.min(0.42, R * 0.5) },
			}
		end
		set.grips[kind] = ZombieAnims.gripTrack(base, t)
		set.hands[kind] = ZombieAnims.handTrack(base, t)
	end
	-- the block: into the guard and held there
	set.attack.block = clip("ZombieBlock", {
		{ time = 0, ease = "smooth", pose = rest(BLOCK_BODY) },
		{ time = ZombieAnims.BLOCK_IN, ease = "out", pose = BLOCK_BODY },
		{ time = ZombieAnims.BLOCK_IN + 0.01, ease = "flat", pose = BLOCK_BODY },
	}, false)
	-- the arms before the face: up at once, and there as long as it is light
	set.attack.shade = clip("ZombieShade", {
		{ time = 0, ease = "smooth", pose = rest(SHADE_BODY) },
		{ time = ZombieAnims.SHADE_IN, ease = "out", pose = SHADE_BODY },
		{ time = ZombieAnims.SHADE_IN + 0.01, ease = "flat", pose = SHADE_BODY },
	}, false)
	local shade: { [string]: { HandKey } } = {}
	for side, r in ZombieAnims.SHADE do
		local function key(time: number, ease: Ease, w: number): HandKey
			return { time = time, ease = ease, w = w, p = r.p, f = r.f.Unit, n = r.n.Unit, e = (r.e :: Vector3).Unit, open = r.open or 0, aim = 0 }
		end
		-- (the left hand a breath after the right)
		local late = if side == "Left" then 0.08 else 0
		shade[side] = { key(0, "smooth", 0), key(ZombieAnims.SHADE_IN + late, "out", 1), key(ZombieAnims.SHADE_IN + late + 0.01, "flat", 1) }
	end
	set.hands.shade = shade
	for _, style in { "spear", "sword2h", "sword", "bow", "tool" } do
		set.hold[style] = clip("ZombieHold_" .. style, holdFrames(style), true)
	end
	return set
end

-- The name under which `unit`'s own `kind` of blow is in a set.
function ZombieAnims.of(set: Set, kind: string, unit: string): string
	local own = kind .. "@" .. unit
	return if set.attack[own] then own else kind
end

-- Every timing the set needs: each unit's blows at the pace of its own AI block (configs/Enemies). The leaders that are walked by
-- their own trial and have no such block (the Doctor, the Huntsman) say their pace in `leaders` (unit -> { Windup, Strike, Recover }).
function ZombieAnims.timings(enemies: { [string]: any }, leaders: { [string]: any }?): { [string]: Timing }
	local timings: { [string]: Timing } = {}
	for unit, kind in KIND do
		local def = enemies[unit]
		local ai = (def and def.AI) or (leaders and leaders[unit])
		if ai then
			local t = { windup = ai.Windup or 0.8, strike = ai.Strike or 0.15, recover = ai.Recover or 0.6 }
			for _, k in { kind, table.unpack(ZombieAnims.VARIANTS[unit] or {}) } do
				timings[k .. "@" .. unit] = t
				timings[k] = timings[k] or t
			end
		end
	end
	return timings
end

-- Only the falls (deathClips 1..7), for a body that is not one of the dead: a player goes down the same ways
-- (Client/Controllers/BodyAnimController).
function ZombieAnims.falls(ClipPlayer: any): { any }
	local out = {}
	for i, frames in deathClips() do
		out[i] = ClipPlayer.clip("Fall" .. i, overlap(ClipPlayer, frames, 1.3), false)
	end
	return out
end

-- The raw frames of an attack kind at given timings (tools/zombie/PoseLab photographs them).
function ZombieAnims.attackFrames(kind: string, t: Timing): { Frame }?
	local a = ATTACKS[kind]
	return if a then attackFrames(a, t.windup, t.strike, t.recover) else nil
end

ZombieAnims.KIND = KIND
ZombieAnims.ATTACKS = ATTACKS

return ZombieAnims
