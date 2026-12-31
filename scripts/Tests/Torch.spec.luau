--!strict
--[[
	Torch.spec
	The torch of the Pest House as a clock (Shared/World/TorchFlame) and its flame as a compass (Shared/Anim/FlameBend), with the numbers
	the game has (configs/PestHouse).

	Location: TestService.Tests.Torch.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TorchFlame = require(ReplicatedStorage.Shared.World.TorchFlame)
local FlameBend = require(ReplicatedStorage.Shared.Anim.FlameBend)
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local ViewArms = require(ReplicatedStorage.Shared.Anim.ViewArms)
local WeaponPose = require(ReplicatedStorage.Shared.Anim.WeaponPose)
local House: any = require(ReplicatedStorage.Config.PestHouse)

local T, L = House.Torch, House.Lean

-- how many seconds a new flame lasts for somebody who goes so fast
local function lasts(speed: number, danger: number): number
	local left, t = TorchFlame.full(T, danger), 0
	while left > 0 and t < 200 do
		left = TorchFlame.burn(left, 0.1, speed, T)
		t += 0.1
	end
	return t
end

-- a body of an ordinary size, standing
local function rig(): any
	local a0: { [string]: CFrame }, a1: { [string]: CFrame }, joints: { [string]: any } = {}, {}, {}
	local function joint(name: string, x0: number, y0: number, x1: number, y1: number)
		a0[name], a1[name], joints[name] = CFrame.new(x0, y0, 0), CFrame.new(x1, y1, 0), true
	end
	joint("LowerTorso", 0, -1, 0, -0.2)
	joint("UpperTorso", 0, 0.2, 0, -0.85)
	joint("Head", 0, 0.85, 0, -0.58)
	for side, x in { Right = 1, Left = -1 } do
		joint(side .. "UpperArm", 0.97 * x, 0.6, -0.5 * x, 0.42)
		joint(side .. "LowerArm", 0, -0.33, 0, 0.26)
		joint(side .. "Hand", 0, -0.5, 0, 0.13)
		joint(side .. "UpperLeg", 0.5 * x, -0.2, 0, 0.42)
		joint(side .. "LowerLeg", 0, -0.4, 0, 0.38)
		joint(side .. "Foot", 0, -0.55, 0, 0.1)
	end
	return { joints = joints, a0 = a0, a1 = a1, character = nil, count = 15, complete = true }
end

return function(t: any)
	t.test("in one's own picture it stands low at the left, its flame inside the picture, the same on every screen", function()
		-- where the foot of the flame is seen: shares of half the picture's width and height
		local Eye = T.Eye
		local up = Eye.Way.Unit * (T.Stick.Above + 0.12)
		for _, screen in { { 80, 16 / 9 }, { 80, 4 / 3 }, { 70, 16 / 9 }, { 95, 16 / 10 }, { 80, 19.5 / 9 } } do
			local fov, aspect = screen[1], screen[2]
			local half = math.tan(math.rad(fov) / 2)
			local fist = ViewArms.cornered(Eye.At, fov, aspect)
			local foot, tip = fist + up, fist + up + Vector3.new(0, T.Flame.High, 0)
			local x, y = foot.X / -foot.Z / (half * aspect), foot.Y / -foot.Z / half
			local top = tip.Y / -tip.Z / half
			assert(x < -0.5 and x > -0.8, ("%d degrees, %.2f: %.2f aside"):format(fov, aspect, x))
			assert(y < 0 and y > -0.45, ("%d degrees, %.2f: %.2f high"):format(fov, aspect, y))
			assert(top < 0.6, ("%d degrees: its tip is %.2f high, in the way"):format(fov, top))
			assert(fist.Y / -fist.Z / half < -1, "the fist is under the edge of the picture")
		end
	end)

	t.test("on the body the fist is where it is told, before the shoulder and away from the face, whatever the look", function()
		local r = rig()
		for _, pitch in { 0, -1.2, 1.1 } do
			local pose: { [string]: CFrame } = {}
			WeaponPose.torch(r, pose, T.InHand, T.Carry.At, T.Carry.Way, pitch, Vector3.zero, 1)
			local stick = ClipPlayer.chest(r, pose) * ClipPlayer.hand(r, pose, "Left") * T.InHand
			if pitch == 0 then
				assert((stick.Position - T.Carry.At).Magnitude < 0.12, tostring(stick.Position))
			end
			local flame = stick * Vector3.new(0, T.Stick.Above + T.Flame.High / 2, 0)
			local head = (ClipPlayer.chest(r, pose) * ClipPlayer.link(r, pose, "Head")).Position
			assert((flame - head).Magnitude > 1.3, ("looking %.1f the fire is %.2f from the face"):format(pitch, (flame - head).Magnitude))
			assert(stick.UpVector.Y > 0.7, "it stands up")
		end
	end)

	t.test("a torch that is not in the hand moves no arm", function()
		local r = rig()
		local pose: { [string]: CFrame } = {}
		WeaponPose.torch(r, pose, T.InHand, T.Carry.At, T.Carry.Way, 0, Vector3.zero, 0)
		assert(next(pose) == nil)
	end)

	t.test("a torch burns 25 seconds for one who walks, 20 in the hardest run, and a third of that for one who runs", function()
		assert(math.abs(lasts(16, 0) - 25) < 0.2 and math.abs(lasts(0, 0) - 25) < 0.2)
		assert(math.abs(lasts(16, 1) - 20) < 0.2)
		assert(math.abs(lasts(24, 0) - 25 / 3) < 0.2)
		assert(lasts(16, 5) == lasts(16, 1), "never harder than the hardest")
	end)

	t.test("whoever walks gets farther with one flame than whoever runs", function()
		assert(lasts(16, 0) * 16 > lasts(24, 0) * 24 * 1.9)
	end)

	t.test("its light is whole for two thirds of the time, then draws in evenly, and never jumps", function()
		local full = T.Full
		assert(TorchFlame.range(full, full, T) == T.Range and TorchFlame.range(full * 0.34, full, T) == T.Range)
		local was = T.Range
		for i = 100, 1, -1 do
			local r = TorchFlame.range(full * i / 100, full, T)
			assert(r <= was + 1e-6 and was - r < 0.4 and r >= T.Least, "evenly")
			was = r
		end
		assert(TorchFlame.range(0, full, T) == 0, "out is out")
	end)

	t.test("as long as it burns at all, its light reaches as far as the ring that holds her", function()
		assert(TorchFlame.range(0.01, T.Full, T) >= T.Ring - 0.01)
	end)

	t.test("the flame itself is seen to go down from the first second", function()
		assert(TorchFlame.size(T.Full, T.Full) == 1)
		assert(TorchFlame.size(T.Full * 0.6, T.Full) < 0.84)
		assert(TorchFlame.size(0.1, T.Full) > 0.4 and TorchFlame.size(0, T.Full) == 0)
	end)

	t.test("in the last seconds it dips, deeper and deeper, never more than twice in a second", function()
		assert(TorchFlame.gutter(T.Gutter + 0.1, T) == 1)
		local dips, down, deepest = 0, false, { 1, 1 }
		for i = 0, T.Gutter * 100 do
			local left = T.Gutter - i / 100
			local g = TorchFlame.gutter(left, T)
			assert(g >= 0 and g <= 1)
			if g < 0.9 and not down then
				down = true
				dips += 1
			elseif g > 0.95 then
				down = false
			end
			local half = if left > T.Gutter / 2 then 1 else 2
			if left > 0.05 then
				deepest[half] = math.min(deepest[half], g)
			end
		end
		assert(dips >= 5 and dips <= T.Gutter * 2, ("%d dips"):format(dips))
		assert(deepest[2] < deepest[1], "deeper towards the end")
		assert(TorchFlame.gutter(0, T) == 0)
	end)

	t.test("a run eats the flame three times as fast, and its last dips come no quicker for it", function()
		-- (how long they walk before they run, in the last five seconds)
		for walked = 0, 45 do
			local left, ends, time = T.Gutter, nil :: number?, 0
			local at: { number }, down = {}, false
			while left > 0 do
				local rate = if time < walked / 10 then T.Rate else T.RunRate
				left -= rate / 60
				time += 1 / 60
				ends = TorchFlame.ends(ends, left, rate, 1 / 60)
				local g = TorchFlame.gutter(left, T, ends)
				if g < 0.8 and not down then
					down = true
					table.insert(at, time)
				elseif g > 0.9 then
					down = false
				end
			end
			for i = 3, #at do
				assert(at[i] - at[i - 2] > 1, ("%.1f s walked: three dips within %.2f s"):format(walked / 10, at[i] - at[i - 2]))
			end
			if walked == 0 then
				assert(#at >= 2, ("one who runs sees it dip %d times"):format(#at))
			end
		end
		-- and whoever walks to the end sees the last dip end it
		local ends: number? = nil
		for i = T.Gutter * 60, 1, -1 do
			ends = TorchFlame.ends(ends, i / 60, T.Rate, 1 / 60)
		end
		assert(math.abs((ends :: number) - 1 / 60) < 0.02)
	end)

	t.test("fire is taken anew when it is out or low, not while it is fresh", function()
		assert(TorchFlame.mayTake(false, 0, T.Full, T))
		assert(TorchFlame.mayTake(true, T.Full * 0.5, T.Full, T))
		assert(not TorchFlame.mayTake(true, T.Full * 0.9, T.Full, T))
	end)

	t.test("a flame is offered only to whoever can use it", function()
		local full = T.Full
		local none = function(needs: string): boolean
			return TorchFlame.offers(needs, false, false, 0, full, T)
		end
		local new = function(needs: string): boolean
			return TorchFlame.offers(needs, true, true, full, full, T)
		end
		local low = function(needs: string): boolean
			return TorchFlame.offers(needs, true, true, full * 0.4, full, T)
		end
		local dead = function(needs: string): boolean
			return TorchFlame.offers(needs, true, false, 0, full, T)
		end
		assert(none("torch") and not new("torch") and not low("torch") and not dead("torch"), "a stick for whoever has none")
		assert(not none("fire") and not new("fire") and low("fire") and dead("fire"), "fire for a stick that needs it")
		assert(not none("flame") and new("flame") and low("flame") and not dead("flame"), "a dead candle is lit by a burning torch")
		assert(none("any") and not new("any") and low("any") and dead("any"), "the ring by the door serves both")
		assert(none("") and new("") and dead(""), "and what asks for nothing is for everybody")
	end)

	t.test("a friend's torch gives what it has itself: two alone in the dark cannot keep each other burning", function()
		assert(TorchFlame.fromFriend(true, false, 0, true, 3, T), "a dead torch takes even the last of it")
		assert(not TorchFlame.fromFriend(false, false, 0, true, 20, T), "without a stick there is nothing to light")
		assert(not TorchFlame.fromFriend(true, false, 0, false, 0, T), "nor from a dead one")
		assert(TorchFlame.fromFriend(true, true, 8, true, 8 + T.Friend, T))
		assert(not TorchFlame.fromFriend(true, true, 8, true, 8 + T.Friend - 0.5, T), "for so little nobody is asked")
		-- they burn, and give to each other whenever it is offered: it ends all the same
		local a, b, seconds = T.Full, T.Full, 0
		while (a > 0 or b > 0) and seconds < 200 do
			a, b, seconds = TorchFlame.burn(a, 0.1, 13, T), TorchFlame.burn(b, 0.1, 24, T), seconds + 0.1
			if TorchFlame.fromFriend(true, a > 0, a, b > 0, b, T) then
				a = b
			elseif TorchFlame.fromFriend(true, b > 0, b, a > 0, a, T) then
				b = a
			end
		end
		assert(seconds < T.Full + 1, ("%.0f seconds"):format(seconds))
	end)

	t.test("the flame stands upright when she is far, and lies over at twelve studs", function()
		assert(FlameBend.degrees(60, L) == 0 and FlameBend.degrees(400, L) == 0)
		assert(math.abs(FlameBend.degrees(12, L) - 55) < 1e-6 and FlameBend.degrees(3, L) == FlameBend.degrees(12, L))
		-- it says something long before she is there: at forty studs one sees it
		assert(FlameBend.degrees(40, L) > 20, tostring(FlameBend.degrees(40, L)))
		local was = -1
		for far = 70, 0, -1 do
			local d = FlameBend.degrees(far, L)
			assert(d >= was, "the nearer, the more")
			was = d
		end
	end)

	t.test("it trembles only when she is near, and only so much", function()
		assert(FlameBend.shiver(20, L) == 0 and FlameBend.shiver(10, L) == 0.5 and FlameBend.shiver(0, L) == 1)
		local most = 0
		for i = 1, 600 do
			local a, b = FlameBend.shake(i / 60, 3, 1, L)
			most = math.max(most, math.abs(a), math.abs(b))
		end
		assert(most > L.Shake * 0.6 and most <= L.Shake + 1e-6, tostring(most))
		local a, b = FlameBend.shake(1, 1, 0, L)
		assert(a == 0 and b == 0)
	end)

	t.test("the line from the foot of the flame to its tip leans as it was told, and the tip more than the foot", function()
		local shares = { 0.34, 0.28, 0.22, 0.16 }
		for _, degrees in { 0, 15, 35, 55 } do
			local pieces = FlameBend.pieces(shares, 1.4, degrees)
			assert(#pieces == 4)
			-- the tip: the middle of the last piece and half of it more
			local last = pieces[4]
			local a = math.rad(last[3])
			local x, y = last[1] + math.sin(a) * 1.4 * 0.16 / 2, last[2] + math.cos(a) * 1.4 * 0.16 / 2
			local lean = math.deg(math.atan2(x, y))
			assert(math.abs(lean - degrees) <= degrees * 0.12 + 0.01, ("%d: %.1f"):format(degrees, lean))
			assert(pieces[1][3] <= pieces[4][3], "the foot stands, the tip lies")
			assert(y > 0.4, "and it never hangs down")
		end
	end)

	t.test("the same tables are used again", function()
		local out = {}
		local a = FlameBend.pieces({ 0.6, 0.4 }, 1, 10, out)
		local first = a[1]
		local b = FlameBend.pieces({ 0.6, 0.4 }, 1, 20, out)
		assert(a == b and b[1] == first)
	end)
end
