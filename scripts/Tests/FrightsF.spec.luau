--!strict
--[[
	FrightsF.spec
	The frights of what is heard, of the child, of the one that runs, and of the coffins (Shared/Fear/Frights: Runs, Counts, InCoffin, Knocks,
	HoldsLid), each played in a made-up place (Tests/FrightStage) with the rules that hold for all of them, and then asked for what it is there for.

	Location: TestService.Tests.FrightsF.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Frights = ReplicatedStorage.Shared.Fear.Frights
local Stage = require(script.Parent.FrightStage)

local Counts = require(Frights.Counts)
local HoldsLid = require(Frights.HoldsLid) :: any
local InCoffin = require(Frights.InCoffin) :: any
local Knocks = require(Frights.Knocks) :: any
local Motion = require(ReplicatedStorage.Shared.Anim.FixtureMotion)
local Runs = require(Frights.Runs)

local V = Vector3.new

-- a long passage along -Z, nine wide
local LONG = { { V(-4.5, -70, 60), V(4.5, -60.4, -60) } }

local function steps(s: any): number
	local n = 0
	for _, one in s.all do
		n += if one.name == "BareStep" then 1 else 0
	end
	return n
end

local function body(s: any): any
	for _, b in s.bodies do
		if b.used then
			return b
		end
	end
	return nil
end

local function said(s: any, name: string): number
	local n = 0
	for _, one in s.all do
		n += if one.name == name then 1 else 0
	end
	return n
end

-- Each time it was heard: { name, where, share, t }.
local function heard(s: any, name: string): { any }
	local list = {}
	for _, one in s.all do
		if one.name == name then
			table.insert(list, one)
		end
	end
	return list
end

-- The chalk on the walls: how many plates of it can be seen, and where their middle is; `which`: the n-th drawing (nil: the last).
local function chalk(s: any, which: number?): (number, Vector3?)
	local n, sum, i = 0, Vector3.zero, 0
	for _, d in s.root:GetChildren() do
		if d.Name == "Chalk" then
			i += 1
			if which and i ~= which then
				continue
			end
			n, sum = 0, Vector3.zero
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") and p.Position.Y > -100 and p.Size.Magnitude > 0.12 then
					n += 1
					sum += p.Position
				end
			end
		end
	end
	return n, if n > 0 then sum / n else nil
end

-- They look at `at`.
local function looksAt(s: any, at: Vector3)
	s.look = (at - s.eye().Position).Unit
end

--[[
	A passage ten wide, and a coffin on its foot by the left wall, open to the right; `leans`: degrees its head leans into the passage
	(below 0: on to the wall); `dead`: somebody wrapped lies in it. Before it is the point `s.before`.
]]
local HALL = { { V(-5, -70, 60), V(5, -60.4, -60) } }
local function coffin(options: any, z: number, dead: boolean?, leans: number?): any
	options.hollows = options.hollows or HALL
	local s = Stage.new(options)
	local a = math.rad(leans or 13)
	local up, out = V(math.sin(a), math.cos(a), 0), V(math.cos(a), -math.sin(a), 0)
	local at = V(-3.6, -66.6, z)
	s.wood = Stage.put(s, "Halls.Coffin_Wood", CFrame.fromMatrix(at, out:Cross(up), out, up), V(2.6, 1.34, 6.77))
	if dead then
		s.linen = Stage.put(s, "Halls.Shroud_Linen", CFrame.fromMatrix(at - up * 0.15, -up, out, out:Cross(up)), V(5.7, 1.16, 1.58))
	end
	s.up, s.out, s.before = up, out, at + out * 1.8 + up * 1.2
	return s
end

-- They look at `at` for `seconds` while a fright (InCoffin) is asked, as the controller asks it. The last answer.
local function asked(s: any, at: Vector3, seconds: number, fright: any?): any
	looksAt(s, at)
	local spot = nil
	for _ = 1, math.round(seconds / 0.2) do
		s.t += 0.2
		spot = (fright or InCoffin).spot(s.w)
	end
	return spot
end

-- The three times it comes, each with its moment: 0 they have looked into it and are past; 1 it comes before them far off; 2 they look
-- at the wrapped one.
local function coffinTime(seen: number, calm: boolean?, leans: number?): (any, any)
	if seen % 3 == 0 then
		local s = coffin({ seen = seen, seed = 31 + seen, calm = calm, at = V(0.5, -70, -1) }, -6, false, leans)
		assert(not asked(s, s.before, 1), "it begins while they look into it")
		s.feet = V(0.5, -70, -12)
		return s, asked(s, V(0.5, -65.4, -40), 0.2)
	elseif seen % 3 == 1 then
		local s = coffin({ seen = seen, seed = 31 + seen, calm = calm, at = V(0.5, -70, 9) }, -6.6, false, leans)
		return s, asked(s, V(0, -66, -40), 0.2)
	end
	local s = coffin({ seen = seen, seed = 31 + seen, calm = calm, at = V(1.6, -70, -2) }, -6, true, leans)
	return s, asked(s, s.before, 0.8)
end

--[[
	Five chests as the place has them (Marks.pocket1 .. 5), `opened` of them open already, and he crouches before the next one with his hand on it,
	in its small room; behind him is the hole, and a passage. The lid's hinge is at the far side.
]]
local DEN = { { V(-4, -70, -7), V(4, -64.6, 3) }, { V(-1.5, -70, 2.9), V(1.5, -66.6, 9.1) }, { V(-5, -70, 9), V(5, -60.4, 44) } }
local FULL = 78
local SHUT = { CFrame.new(0, 0.27, -0.86), CFrame.new(0, 0.2, -0.86) } -- how its wood and its iron lie to the hinge
local function den(options: any, opened: number?): any
	options.hollows, options.at = DEN, options.at or V(0.5, -70, -0.6)
	local s = Stage.new(options)
	local n = (opened or 2) + 1
	for i = 1, 5 do
		local box = Instance.new("Model")
		box.Name = "pocket" .. i
		box:SetAttribute("Turned", if i < n then true else nil)
		box.Parent = Stage.put(s, "Marks")
	end
	s.hinge, s.rim = CFrame.new(0, -68.77, -5.5) * CFrame.Angles(0, math.pi, 0), V(0, -68.6, -3.9)
	s.chest = Stage.put(s, "Marks.pocket" .. n)
	s.chest:SetAttribute("Hinge", s.hinge)
	s.chest:SetAttribute("Full", FULL)
	s.wood = Stage.put(s, ("Marks.pocket%d.Lid.ChestLid_Wood"):format(n), s.hinge * SHUT[1], V(2.75, 0.55, 1.82))
	s.iron = Stage.put(s, ("Marks.pocket%d.Lid.ChestLid_Iron"):format(n), s.hinge * SHUT[2], V(1.84, 0.74, 1.85))
	s.crouched, s.since = true, s.t - 0.1
	s.name = "Pocket" .. n
	s.hand = { name = s.name, since = s.since, at = s.rim }
	looksAt(s, s.rim)
	return s
end

-- So many degrees its lid stands open.
local function lidOf(s: any): number
	local up = s.hinge:VectorToObjectSpace(s.wood.CFrame.UpVector)
	return math.deg(math.atan2(up.Z, up.Y))
end

-- He holds it for a second; a moment later the server has opened it, and its lid comes up by its own clock (FixtureController). Then
-- `after(s, seconds since)`. `lets`: at that second he lets go; `again`: and at that one he takes hold of it once more.
local function holding(after: ((s: any, t: number) -> ())?, lets: number?, again: number?): (any, number) -> ()
	return function(s: any, t: number)
		local second = again ~= nil and t >= again
		local ends = if second then again :: number + 1 else lets or 0.9
		if second and not s.second then
			s.second = true
			s.hand = { name = s.name, since = s.t, at = s.rim }
		end
		if t < ends then
			return
		end
		s.hand = nil
		if lets and not second then
			return
		end
		if not s.opened and t >= ends + 0.05 then
			s.opened = { name = s.name, since = s.t, at = s.rim }
		end
		if not s.open and t >= ends + 0.12 then
			s.open = s.t
			s.chest:SetAttribute("Turned", true)
		end
		if s.open then
			local since = s.t - s.open
			if not s.risen then
				s.risen = since >= Motion.LID
				local turned = s.hinge * CFrame.Angles(math.rad(if s.risen then FULL else Motion.lid(since, FULL)), 0, 0)
				s.wood.CFrame, s.iron.CFrame = turned * SHUT[1], turned * SHUT[2]
			end
			if after then
				after(s, since)
			end
		end
	end
end

return function(t: any)
	--======================================================================
	-- RUNS
	--======================================================================
	t.test("it runs: every ending, whatever they do", function()
		for seen = 0, 3 do
			for how, each in {
				["stands there"] = function() end,
				["walks on"] = function(s: any)
					s.walk = 12
				end,
				["runs at it"] = function(s: any)
					s.walk = 20
				end,
				["turns round, and runs"] = function(s: any, at: number)
					s.look = if at > 1.6 then V(0, 0, 1) else V(0, 0, -1)
					s.walk = if at > 1.6 then 20 else 0
				end,
				["turns round when it is past"] = function(s: any, at: number)
					s.look = if at > 3.6 then V(0, 0, 1) else V(0, 0, -1)
				end,
			} :: { [string]: any } do
				Stage.rules(("Runs %d, who %s"):format(seen, how), function(calm: boolean): (any, any)
					local s = Stage.new({ seen = seen, seed = 11 + seen, calm = calm, hollows = LONG })
					return s, Runs.begin(s.w)
				end, each, 26)
			end
		end
	end)

	t.test("it runs: out of the dark ahead, past the shoulder, and behind them it stops dead", function()
		for seed = 1, 6 do
			local s = Stage.new({ seen = 0, seed = seed, hollows = LONG })
			local reel = Runs.begin(s.w)
			local first, side, passed, held = nil :: number?, 0, false, 0
			Stage.run(s, reel, 7, function(x)
				local b = body(x)
				if b then
					local at = b.at.Position
					first = first or at.Z
					held += if at.Z < -3 and at.Z > -8 then 1 / 60 else 0
					if at.Z > 0 and not passed then
						passed, side = true, at.X
					end
				end
			end)
			assert(first and first < -40, "it does not come from far ahead: " .. tostring(first))
			assert(passed and math.abs(side) > 1.9 and math.abs(side) < 3, "it passed at " .. side)
			assert(held > 0.25, ("it was in the light for %.2f s"):format(held))
			assert(s.said.Cry and s.said.Whoosh and s.jolts == 1, "it went past without a sound")
			-- the last step, seven studs behind
			local last = nil :: any
			for _, one in s.all do
				last = if one.name == "BareStep" then one else last
			end
			assert(math.abs(last.where.Z - 7) < 0.6, "the steps stop at " .. last.where.Z)
			assert(not body(s), "it still stands there")
			assert(steps(s) > 10, "that is no running: " .. steps(s))
			Stage.close(s)
		end
	end)

	t.test("it runs: who turns round finds nobody, but two prints that point at him", function()
		local s = Stage.new({ seen = 0, seed = 3, hollows = LONG })
		local reel = Runs.begin(s.w)
		local saw, prints = false, 0
		local over = Stage.run(s, reel, 20, function(x, at)
			if at > 3.7 and at < 9 then
				x.look = V(0, -0.3, 1).Unit
				saw = saw or body(x) ~= nil
				local chalk = x.root:FindFirstChild("Chalk")
				prints = math.max(prints, if chalk then #chalk:GetChildren() else 0)
			elseif at >= 9 then
				x.look = V(0, 0, -1)
			end
		end)
		assert(not saw, "there was somebody")
		assert(prints >= 14, "no prints: " .. prints)
		assert(s.crumbs > 0 and s.said.Grains, "nothing falls out of the roof")
		assert(over > 9 and over < 9.5, "the prints went at " .. over .. ", and not when he looked away")
		Stage.close(s)
	end)

	t.test("it runs: the second time out of their back, wherever they look by then", function()
		for _, turns in { false, true } do
			local s = Stage.new({ seen = 1, seed = 5, hollows = LONG })
			local reel = Runs.begin(s.w)
			local first, faces = nil :: number?, 0
			Stage.run(s, reel, 6, function(x, at)
				if turns and at > 0.7 then
					x.look = V(0, 0, 1)
				end
				local b = body(x)
				if b then
					first = first or (b.at.Position - x.feet):Dot(x.look)
					if (b.at.Position - x.feet):Dot(x.look) > 3 then
						faces = math.max(faces, b.stare)
					end
				end
			end)
			assert(first and first < -10, "it begins before their eyes: " .. tostring(first))
			assert(faces > 0.8, "it does not look back")
			assert(s.said.Breath and s.said.Breath.where == "behind", "nothing breathes behind them")
			Stage.close(s)
		end
	end)

	t.test("it runs: the third time it stands there, then it is dark, then it is not there", function()
		local s = Stage.new({ seen = 2, seed = 5, hollows = LONG })
		local reel = Runs.begin(s.w)
		local stood, tilt, dark, after = 0, 0, false, false
		Stage.run(s, reel, 8, function(x)
			local b = body(x)
			dark = dark or x.w.dark.share() < 0.03
			if b and not b.trip then
				stood += 1 / 60
				tilt = math.max(tilt, math.abs(b.tilt))
				assert((b.at.Position - x.feet).Magnitude > 5, "it stands too near")
			end
			after = after or (dark and x.w.dark.share() > 0.2 and b ~= nil)
		end)
		assert(stood > 0.9 and tilt > 20, ("it stood for %.2f s, its head at %.0f"):format(stood, tilt))
		assert(dark and not after, "it is there when the light comes back")
		assert(s.nearest > 2, "too near: " .. s.nearest)
		Stage.close(s)
	end)

	t.test("it runs: the fourth time there is nobody, only steps that stop at their back", function()
		for _, turns in { false, true } do
			local s = Stage.new({ seen = 3, seed = 5, hollows = LONG })
			local reel = Runs.begin(s.w)
			local at_, before = 0, 0
			Stage.run(s, reel, 9, function(x, at)
				assert(not body(x), "there is somebody")
				if turns and at > 1.6 and at_ == 0 then
					x.look, at_, before = V(0, 0, 1), at, steps(x)
				end
			end)
			local last = nil :: any
			for _, one in s.all do
				last = if one.name == "BareStep" then one else last
			end
			if turns then
				assert(steps(s) == before + 1 and last.where.Z < -2, "no step behind their new back")
			else
				assert(last.where.Z > 1.5 and last.where.Z < 3 and s.said.Breath, "it stopped at " .. last.where.Z)
			end
			Stage.close(s)
		end
	end)

	t.test("it runs: where there is no room for it nothing happens at all", function()
		local function none(why: string, options: any)
			for seen = 0, 3 do
				options.seen = seen
				local s = Stage.new(options)
				local reel = Runs.begin(s.w)
				assert(not reel, why .. ", the " .. seen .. ". time")
				assert(not body(s) and #s.all == 0 and #s.glows == 0, why .. ": it has touched something")
				Stage.close(s)
			end
		end
		none("a short way", { hollows = { { V(-4.5, -70, 40), V(4.5, -60, -20) } } })
		none("a wall at their back", { hollows = { { V(-4.5, -70, 5), V(4.5, -60, -60) } } })
		-- what needs a lane finds none; the fourth, which nobody sees, needs none
		for seen = 0, 2 do
			local s = Stage.new({ seen = seen, hollows = { { V(-3, -70, 60), V(3, -60, -60) } } })
			assert(not Runs.begin(s.w), "it ran through the wall, the " .. seen .. ". time")
			Stage.close(s)
		end
		-- a pillar on one side: it takes the other
		for seed = 1, 6 do
			local s = Stage.new({ seen = 0, seed = seed, hollows = LONG, solids = { { V(1.2, -70, -4), V(4.5, -60, -5) } } })
			local reel = Runs.begin(s.w)
			local side = 0
			Stage.run(s, reel, 5, function(x)
				local b = body(x)
				if b and b.at.Position.Z > -5 and b.at.Position.Z < 0 then
					side = math.max(side, b.at.Position.X)
				end
			end)
			assert(reel and side < 0.5, "through the pillar: " .. side)
			Stage.close(s)
		end
	end)

	--======================================================================
	-- THE COFFINS
	--======================================================================
	t.test("the coffin: every time it comes, whatever they do", function()
		for seen = 0, 3 do
			for how, each in {
				["goes on"] = function(s: any)
					s.walk = if s.feet.Z > -34 then 9 else 0
				end,
				["looks at it"] = function(s: any, at: number)
					if at > 0.8 then
						looksAt(s, s.before)
					end
				end,
				["looks round, and away, and again"] = function(s: any, at: number)
					looksAt(s, if at % 2.4 < 1.2 then s.before else V(3, -65, -40))
				end,
				["goes up to it"] = function(s: any)
					looksAt(s, s.before)
					s.walk = if (s.before - s.eye().Position).Magnitude > 1.2 then 10 else 0
				end,
				["turns round when something is behind him"] = function(s: any, at: number)
					if at > 3 then
						local copy = s.copies[1]
						looksAt(s, if copy and copy.Parent and copy.Position.Y > -100 then copy.Position + V(0, 2, 0) else V(1.6, -65, 12))
					end
				end,
			} :: { [string]: any } do
				-- (they lean into the room as they stand there today, and on to the wall as they should)
				for _, leans in { 13, -9 } do
					Stage.rules(("InCoffin %d, who %s"):format(seen, how), function(calm: boolean): (any, any)
						local s, spot = coffinTime(seen, calm, leans)
						assert(spot, "it does not see its moment, the " .. seen .. ". time")
						return s, function()
							return InCoffin.begin(s.w, spot)
						end
					end, each, 32)
				end
			end
		end
	end)

	t.test("the coffin: it was empty; whoever looks round finds him in it, and he wakes, springs, and is gone", function()
		local s, spot = coffinTime(0)
		assert(spot.how == "was empty", spot.how)
		local reel = InCoffin.begin(s.w, spot)
		local lay, woke, sprang, dark, after = nil :: CFrame?, nil :: number?, nil :: number?, false, false
		local long = Stage.run(s, reel, 12, function(x, at)
			if at > 1.5 then
				looksAt(x, x.before)
			end
			local b = body(x)
			if b and b.real then
				if at < 2 then
					lay = lay or b.real
					assert((b.real.Position - (lay :: CFrame).Position).Magnitude < 0.01 and b.stare == 0, "he stirs before he is seen")
					assert((x.wood.Position - b.real.Position):Dot(x.out) < 0.4 and (x.wood.Position - b.real.Position).Magnitude < 1.5, "he is not in the coffin")
				end
				woke = woke or (if b.stare > 0.5 then at else nil)
				sprang = sprang or (if (b.real.Position - x.wood.Position).Magnitude > 3 then at else nil)
			end
			dark = dark or x.w.dark.share() < 0.03
			after = after or (dark and x.w.dark.share() > 0.2 and b ~= nil)
		end)
		assert(s.hush[1] == true and s.said.Creak, "nothing tells them that there is somebody")
		assert(woke and woke > 2.1 and woke < 2.6, "his head came up at " .. tostring(woke))
		assert(sprang and sprang > (woke :: number) + 1.2, "he sprang at " .. tostring(sprang))
		assert(s.said.Cry and s.jolts == 1 and s.nearest < 1.8 and s.near > 0.15, ("his face came to %.2f, for %.2f s"):format(s.nearest, s.near))
		assert(dark and not after, "he is still there when the light comes back")
		assert(long > 6 and s.said.Breath.where == "behind", "nobody breathes behind them")
		Stage.close(s)
	end)

	t.test("the coffin: who looks away while he wakes has him behind; who never looks round hears him come", function()
		for _, looks in { true, false } do
			local s, spot = coffinTime(0)
			local before = nil :: number?
			Stage.run(s, InCoffin.begin(s.w, spot), 14, function(x, at)
				looksAt(x, if looks and at > 1 and at < 2.4 then x.before else V(0.5, -65.4, -40))
				if looks and at > 2.6 then
					before = before or steps(x)
					assert(not body(x), "he is still in it")
				end
			end)
			assert(not s.said.Cry and s.jolts == 0 and s.nearest > 2.5, "he sprang")
			assert(s.said.Breath and s.said.Breath.where == "behind", "no breath")
			local feet = {}
			for _, one in s.all do
				if one.name == "BareStep" then
					table.insert(feet, one.where.Z - s.feet.Z)
				end
			end
			assert(#feet == (if looks then 1 else 3) and feet[#feet] > 2 and feet[#feet] < 3 and feet[1] >= feet[#feet], "his steps: " .. table.concat(feet, ", "))
			Stage.close(s)
		end
	end)

	t.test("the coffin: the second time he stirs only while nobody looks, and lies there dead when all is over", function()
		local s, spot = coffinTime(1)
		assert(spot.how == "lies in it", spot.how)
		local reel = InCoffin.begin(s.w, spot)
		local stages, was, looking, sprang, dead = 0, nil :: any, true, false, 0
		Stage.run(s, reel, 30, function(x, at)
			-- (they go up to seven studs; two seconds they look, one they look away)
			x.walk = 0
			if not sprang then
				looking = at % 3 < 2
				looksAt(x, if looking then x.before else V(4, -65, 60))
				if looking and (x.before - x.feet).Magnitude * 1 > 8.6 and at < 2 then
					x.walk = 9
				end
			else
				looksAt(x, if dead < 2 then x.before else V(4, -65, 60))
			end
			local b = body(x)
			if x.said.Cry then
				sprang = true
			end
			if b and b.real and not sprang then
				local now_ = math.round(b.stare * 10) + math.round(b.bow)
				if was and now_ ~= was then
					stages += 1
					assert(at % 3 >= 2 or at % 3 < 0.05, ("he moves before their eyes, at %.2f"):format(at))
				end
				was = now_
			end
			if sprang and b and b.real and x.w.dark.share() > 0.5 and (b.real.Position - x.wood.Position).Magnitude < 1.5 then
				dead += 1 / 60
				assert(b.stare == 0, "he is not dead")
			end
		end)
		assert(stages >= 2, "he does not get on: " .. stages)
		assert(sprang and s.said.Neck and s.said.KnockWood, "he does not spring in the end")
		assert(dead > 1 and not body(s), ("he lay there for %.1f s after it"):format(dead))
		Stage.close(s)
	end)

	t.test("the coffin: the third time the wrapped one falls together, stands behind them, and falls on them", function()
		local s, spot = coffinTime(2)
		assert(spot.how == "wrapped", spot.how)
		local size, at_ = s.linen.Size, s.linen.CFrame
		local low, stood, turned = 9, nil :: Vector3?, nil :: number?
		local fell, back = 0, false
		Stage.run(s, InCoffin.begin(s.w, spot), 20, function(x, at)
			low = math.min(low, x.linen.Size.X)
			local copy = x.copies[1]
			local there = copy and copy.Parent and copy.Position.Y > -100
			if there and not turned then
				stood = copy.Position
				local to = (copy.Position - x.eye().Position) * V(1, 0, 1)
				assert(to.Magnitude > 2.4 and to.Magnitude < 4.8 and to.Unit:Dot((x.look * V(1, 0, 1)).Unit) < 0.3, "he does not stand behind them")
				turned = if steps(x) >= 3 then at else nil
			end
			if turned and at > turned + 0.5 then
				if there then
					looksAt(x, copy.Position + V(0, 2, 0))
					fell = math.max(fell, math.deg(math.acos(math.clamp(math.abs(copy.CFrame.RightVector.Y), 0, 1))))
				else
					looksAt(x, x.before)
				end
			end
			back = back or (turned ~= nil and not there and x.linen.Size == size)
		end)
		assert(low < size.X * 0.3 and s.crumbs > 0, "the linen does not fall together: " .. low)
		assert(stood and turned and fell > 25, "he does not fall: " .. fell)
		assert(s.said.BodyDown and s.jolts >= 1 and s.dims >= 1, "it is no blow")
		assert(back and (s.linen.CFrame.Position - at_.Position).Magnitude < 0.01, "he is not in the coffin again")
		Stage.close(s)
	end)

	t.test("the coffin: only where they saw that it was empty, only out of their sight, and only with room", function()
		-- never looked into it
		local s = coffin({ seen = 0, at = V(0.5, -70, -12) }, -6)
		assert(not asked(s, V(0.5, -65.4, -40), 2), "they have not looked into it")
		-- looked, but long ago; looked, and it is too far off; looked, and a wall is between
		s.feet = V(0.5, -70, -1)
		asked(s, s.before, 1)
		s.feet = V(0.5, -70, -12)
		s.t += 14
		assert(not asked(s, V(0.5, -65.4, -40), 0.2), "they have forgotten it")
		s.feet = V(0.5, -70, -1)
		asked(s, s.before, 1)
		s.feet = V(0.5, -70, -20)
		assert(not asked(s, V(0.5, -65.4, -40), 0.2), "it is too far off")
		s.feet = V(0.5, -70, -12)
		assert(asked(s, V(0.5, -65.4, -40), 0.2), "it does not see its moment")
		Stage.close(s)
		s = coffin({ seen = 0, at = V(0.5, -70, -1), solids = { { V(-5, -70, -9), V(-0.4, -60, -9.6) } } }, -6)
		asked(s, s.before, 1)
		s.feet = V(-1.5, -70, -12)
		assert(not asked(s, V(0.5, -65.4, -40), 0.2), "through the wall")
		Stage.close(s)
		-- the second: not when they look at it already; the third: not with their back at a wall
		s = coffin({ seen = 1, at = V(0.5, -70, 1) }, -6)
		assert(not asked(s, s.before, 1), "he comes into it before their eyes")
		Stage.close(s)
		s = coffin({ seen = 2, at = V(1.6, -70, -2), hollows = { { V(-5, -70, -1), V(3, -60.4, -9) } } }, -6, true)
		assert(not asked(s, s.before, 1), "there is no room behind them")
		Stage.close(s)
		-- without a coffin, without a body: nothing, and nothing is touched
		for seen = 0, 2 do
			s = Stage.new({ seen = seen })
			assert(not InCoffin.spot(s.w) and not InCoffin.begin(s.w), "there is no coffin")
			Stage.close(s)
			local s2, spot = coffinTime(seen)
			if seen < 2 then
				s2.Shades.body = function()
					return nil
				end
				assert(not InCoffin.begin(s2.w, spot) and #s2.all == 0 and #s2.glows == 0, "without a body")
			end
			Stage.close(s2)
		end
	end)

	--======================================================================
	-- SOMEBODY KNOCKS
	--======================================================================
	-- The wrapped one, and his moment: they are past him, or (every third time) before him.
	local function knockTime(seen: number, calm: boolean?, leans: number?): (any, any)
		local s = coffin({ seen = seen, seed = 71 + seen, calm = calm, at = V(1.4, -70, -1) }, -6, true, leans)
		local spot = asked(s, s.before, 0.8, Knocks)
		if seen % 3 ~= 2 then
			assert(not spot, "it begins while they look at him")
			s.feet = V(1.4, -70, -12)
			spot = asked(s, V(1.4, -65.4, -40), 0.2, Knocks)
		end
		return s, spot
	end
	-- Degrees he leans out of the boards of his coffin.
	local function leaning(s: any): number
		local along = s.linen.CFrame.RightVector
		return math.deg(math.acos(math.clamp(math.abs(along:Dot(s.up)), 0, 1)))
	end

	t.test("the knocks: every time, whatever they do", function()
		for seen = 0, 2 do
			for how, each in {
				["goes on"] = function(s: any)
					s.walk = if s.feet.Z > -30 then 9 else 0
				end,
				["looks at him"] = function(s: any, at: number)
					if at > 0.7 then
						looksAt(s, s.before)
					end
				end,
				["looks round, and away, and again"] = function(s: any, at: number)
					looksAt(s, if at % 2 < 1 then s.before else V(3, -65, -40))
				end,
				["goes up to him"] = function(s: any)
					looksAt(s, s.before)
					s.walk = if (s.before - s.eye().Position).Magnitude > 1.2 then 10 else 0
				end,
			} :: { [string]: any } do
				for _, leans in { 13, -9 } do
					Stage.rules(("Knocks %d, who %s"):format(seen, how), function(calm: boolean): (any, any)
						local s, spot = knockTime(seen, calm, leans)
						assert(spot, "it does not see its moment, the " .. seen .. ". time")
						return s, function()
							return Knocks.begin(s.w, spot)
						end
					end, each, 26)
				end
			end
		end
	end)

	t.test("the knocks: it stops in the middle of one; he hangs there, and is snatched back before their eyes", function()
		for _, leans in { 13, -9 } do
			local s, spot = knockTime(0, false, leans)
			local still, back, at_ = 0, nil :: number?, nil :: CFrame?
			local long = Stage.run(s, Knocks.begin(s.w, spot), 12, function(x, at)
				if at > 1.3 then
					looksAt(x, x.before)
				end
				if at > 1.4 and not back then
					at_ = at_ or x.linen.CFrame
					if (x.linen.CFrame.Position - (at_ :: CFrame).Position).Magnitude < 0.001 then
						still += 1 / 60
						-- (far from upright, whichever way the coffin leans)
						local up = math.deg(math.acos(math.abs(x.linen.CFrame.RightVector.Y)))
						assert(up > 33 and up < 48 and leaning(x) > 25, ("he hangs %.1f degrees from upright"):format(up))
					else
						back = at
					end
				end
			end)
			assert(said(s, "KnockDull") == 2, "he goes on knocking while they look: " .. said(s, "KnockDull"))
			assert(still > 1.1 and back and back < 2.9 and said(s, "KnockWood") == 1, ("he hung there for %.1f s"):format(still))
			assert(leaning(s) < 0.01 and long < 7, "he is not in his coffin")
			Stage.close(s)
		end
	end)

	t.test("the knocks: they come nearer, they look away, they never look round", function()
		local s, spot = knockTime(0)
		local back = Stage.run(s, Knocks.begin(s.w, spot), 12, function(x, at)
			looksAt(x, x.before)
			x.walk = if at > 1.2 and (x.before - x.eye().Position).Magnitude > 2 then 6 else 0
		end)
		assert(said(s, "KnockWood") == 1 and back < 4, "he lets them come up to him: " .. back)
		Stage.close(s)
		s, spot = knockTime(0)
		Stage.run(s, Knocks.begin(s.w, spot), 12, function(x, at)
			looksAt(x, if at > 1.3 and at < 2.2 then x.before else V(1.4, -65.4, -40))
		end)
		local dull = heard(s, "KnockDull")
		assert(#dull == 3 and dull[3].t - dull[2].t > 1 and said(s, "KnockWood") == 0, "no knock behind them")
		Stage.close(s)
		s, spot = knockTime(0)
		Stage.run(s, Knocks.begin(s.w, spot), 12)
		dull = heard(s, "KnockDull")
		assert(#dull == 4 and dull[4].t - dull[3].t > 2 and leaning(s) < 0.01, "no last knock: " .. #dull)
		Stage.close(s)
	end)

	t.test("the knocks: the second time the coffin is empty, and it is the empty one that knocks", function()
		local s, spot = knockTime(1)
		local was, wood = s.linen.CFrame, s.wood.CFrame
		local jerks, empty, there, lit = 0, 0, 0, 0
		Stage.run(s, Knocks.begin(s.w, spot), 14, function(x, at)
			-- (round by way of the wall: nobody turns in no time)
			looksAt(x, if at > 1.6 and at < 4.6 then x.before elseif at > 4.6 and at < 4.75 then V(40, -65.4, 6) else V(1.4, -65.4, -40))
			local far = (x.linen.Position - x.wood.Position).Magnitude
			if at > 1.7 and at < 4.6 then
				assert(far > 100, "he is in it")
				empty += 1 / 60
				assert((x.wood.Position - wood.Position).Magnitude < 0.6, "the coffin is not where it was")
				jerks += if (x.wood.CFrame.LookVector - wood.LookVector).Magnitude > 0.004 then 1 else 0
			elseif at > 4.8 and far > 1 then
				-- he stands before them, upright, on the ground
				local to = x.linen.Position - x.eye().Position
				assert(math.abs(x.linen.CFrame.RightVector.Y) > 0.999 and math.abs(x.linen.Position.Y + 70 - 2.8) < 0.1, "he does not stand")
				assert(to.Magnitude > 8 and to.Unit:Dot(x.look) > 0.8, "he is not before them")
				there += 1 / 60
			elseif at > 4.8 then
				lit += if x.w.dark.share() > 0.9 then 1 / 60 else 0
			end
		end)
		assert(there > 0.8 and there < 1.1 and s.dims == 1 and lit > 0.1, ("he stood there for %.1f s"):format(there))
		assert(empty > 2 and jerks > 10 and jerks < 90, "the empty one does not jerk: " .. jerks)
		assert(said(s, "KnockDull") == 5, "knocks: " .. said(s, "KnockDull"))
		assert(s.linen.CFrame == was and s.wood.CFrame == wood, "it is not as it was")
		Stage.close(s)
	end)

	t.test("the knocks: the third time somebody answers him, and he listens", function()
		for _, turns in { true, false } do
			local s, spot = knockTime(2)
			local out, before = 0, nil :: number?
			Stage.run(s, Knocks.begin(s.w, spot), 16, function(x, at)
				if turns and at > 3.4 and at < 4.8 then
					looksAt(x, V(4, -65, 60))
				else
					looksAt(x, x.before)
				end
				out = math.max(out, leaning(x))
				if at > 4.9 then
					before = before or leaning(x)
				end
			end)
			local mine, theirs = 0, 0
			for _, one in heard(s, "KnockDull") do
				if (one.where - s.wood.Position).Magnitude < 5 then
					mine += 1
				else
					theirs += 1
					local far = one.where - s.eye().Position
					assert(far.Magnitude > 9 and far:Dot(s.before - s.eye().Position) < 0, "the answer does not come from far behind them")
				end
			end
			assert(mine == 3 and theirs >= 1 and theirs <= 3, ("he knocks %d times, it answers %d"):format(mine, theirs))
			assert(out > 19 and before and (before > 19) == turns and said(s, "KnockWood") == 1, "he does not listen: " .. tostring(before))
			Stage.close(s)
		end
	end)

	t.test("the knocks: only one whom they have looked at, only when they are past him", function()
		local s = coffin({ seen = 0, at = V(1.4, -70, -12) }, -6, true)
		assert(not asked(s, V(1.4, -65.4, -40), 2, Knocks), "they have never seen him")
		s.feet = V(1.4, -70, -1)
		asked(s, s.before, 0.8, Knocks)
		s.feet = V(1.4, -70, -20)
		assert(not asked(s, V(1.4, -65.4, -40), 0.4, Knocks), "too far off")
		Stage.close(s)
		s = coffin({ seen = 0, at = V(1.4, -70, -1) }, -6, false)
		asked(s, s.before, 0.8, Knocks)
		s.feet = V(1.4, -70, -12)
		assert(not asked(s, V(1.4, -65.4, -40), 0.4, Knocks) and not Knocks.begin(s.w), "nobody lies in it")
		Stage.close(s)
	end)

	--======================================================================
	-- THE CHILD WHO COUNTS
	--======================================================================
	local SHORT = { Lasts = 15, Walk = 24, Stand = 1, Rest = 1 }

	t.test("the child: whatever they do, he leaves nothing behind and shows nothing he may not", function()
		for seen = 0, 3 do
			for how, each in {
				["stands still"] = function() end,
				["walks, and stands"] = function(s: any, at: number)
					s.walk = if at % 6 < 3.5 then 12 else 0
				end,
				["looks at what he writes, looks away, and turns round"] = function(s: any, at: number)
					local n, where = chalk(s)
					if where and n > 4 then
						local k = at % 6
						if k < 2 or k > 4 then
							looksAt(s, where)
						else
							s.look = V(0, 0, if k < 3 then -1 else 1)
						end
					end
					s.walk = if at > 11 then 14 else 0
				end,
			} :: { [string]: any } do
				Stage.rules(("Counts %d, who %s"):format(seen, how), function(calm: boolean): (any, any)
					local s = Stage.new({ seen = seen, seed = 21 + seen, calm = calm, hollows = LONG, rows = SHORT })
					s.memory = s.w.facts
					return s, function()
						return Counts.begin(s.w)
					end
				end, each, 26)
			end
		end
	end)

	t.test("the child: two small steps behind them for each of theirs, and one more when they stand", function()
		for seed = 1, 4 do
			local s = Stage.new({ seed = seed, hollows = { { V(-4.5, -70, 60), V(4.5, -60.4, -400) } }, rows = { Lasts = 60, Walk = 30, Stand = 90, Rest = 1 } })
			local reel = Counts.begin(s.w)
			local stood, before, mine = nil :: number?, 0, 0
			local stop = s.w.onStep(function()
				mine += 1
			end)
			local first = nil :: number?
			Stage.run(s, reel, 14, function(x, at)
				x.walk = if stood then 0 else 14
				if not first and steps(x) > 0 then
					first = mine
				end
				if first and not stood and mine >= first + 4 then
					stood, before = at, steps(x)
				end
			end)
			stop()
			assert(stood, "he never followed them")
			assert(before >= 7 and before <= 10, ("%d small steps for five of theirs"):format(before))
			for _, one in s.all do
				if one.name == "BareStep" then
					assert(one.where.Z - s.feet.Z > 5 and math.abs(one.where.X) < 0.5, "a step where they have not been: " .. tostring(one.where))
				end
			end
			-- those of his that were on their way, and the one a third of a second later
			local late = 0
			for _, one in s.all do
				if one.name == "BareStep" and one.t - (100 + seed) > (stood :: number) + 0.3 then
					late += 1
				end
			end
			assert(late >= 1 and late <= 3, "after they stood still there came " .. late)
			Stage.close(s)
		end
	end)

	t.test("the child: who turns round hears nothing; who goes back after him hears him run", function()
		local s = Stage.new({ seed = 2, hollows = { { V(-4.5, -70, 60), V(4.5, -60.4, -400) } }, rows = { Lasts = 60, Walk = 30, Stand = 90, Rest = 20 } })
		local reel = Counts.begin(s.w)
		local turned, before, quiet, there = nil :: number?, 0, 0, 0
		Stage.run(s, reel, 12, function(x, at)
			x.walk = if turned and at < turned + 1.2 then 0 else 14
			if not turned and steps(x) >= 5 then
				turned, before, there = at, steps(x), x.feet.Z
				x.look = V(0, 0, 1)
			end
			if turned and at < turned + 1.2 then
				quiet = steps(x)
			end
		end)
		assert(turned and quiet - before <= 1, "he went on, before their eyes")
		assert(steps(s) >= quiet + 6, "he did not run: " .. steps(s) - quiet)
		local last = s.all[#s.all]
		assert(last.where.Z > there + 20, ("he ran the wrong way: from %.0f to %.0f"):format(there, last.where.Z))
		Stage.close(s)
	end)

	t.test("the child: he follows nobody who is not alone, whom something else frightens, or who creeps", function()
		for why, set in {
			["with a friend"] = function(s: any)
				s.w.facts.alone = false
			end,
			["while something is going on"] = function(s: any)
				s.silent = true
			end,
			["creeping"] = function(s: any)
				s.crouched = true
			end,
		} :: { [string]: any } do
			local s = Stage.new({ seed = 2, hollows = { { V(-4.5, -70, 60), V(4.5, -60.4, -400) } }, rows = { Lasts = 60, Walk = 30, Stand = 90, Rest = 1 }, walk = 9 })
			set(s)
			local reel = Counts.begin(s.w)
			Stage.run(s, reel, 14)
			assert(#s.all == 0, why .. ": " .. #s.all .. " sounds")
			Stage.close(s)
		end
	end)

	t.test("the child: he writes where they do not look, five at a time, and not one stroke more once they stir", function()
		for seed = 1, 5 do
			local s = Stage.new({ seed = seed, hollows = LONG, rows = { Lasts = 40, Walk = 900, Stand = 2, Rest = 60 } })
			local reel = Counts.begin(s.w)
			local began, stirred, at_ = nil :: number?, nil :: number?, 0
			Stage.run(s, reel, 12, function(x, at)
				local n, where = chalk(x)
				if where and not began then
					began = at
					assert((where - x.eye().Position).Unit:Dot(x.look) < 0.4, "before their eyes")
					assert((where - x.eye().Position).Magnitude < 7.5, "too far off")
				end
				if not stirred and said(x, "ScratchOne") == 3 and n >= 3 then
					stirred, at_ = at, said(x, "ScratchOne")
					looksAt(x, where :: Vector3)
				end
			end)
			assert(began and began > 1.9, "he began after " .. tostring(began))
			assert(stirred and said(s, "ScratchOne") <= at_ + 1, "he goes on writing")
			assert(steps(s) >= 6, "he does not run")
			assert(s.crumbs >= 0 and not body(s), "somebody stands there")
			Stage.close(s)
		end
	end)

	t.test("the child: 5, then 10, then 15; and the next visit goes on from there", function()
		local facts = {}
		local had = {}
		for part = 1, 3 do
			local s = Stage.new({ seed = 4, hollows = { { V(-5.5, -70, 60), V(5.5, -60.4, -60) } }, rows = { Lasts = 30, Walk = 900, Stand = 1, Rest = 60 }, facts = facts })
			s.w.visit = 41
			if part == 2 then
				s.cards.turn = false
			end
			local reel = Counts.begin(s.w)
			local most = 0
			Stage.run(s, reel, 7, function(x)
				local n = chalk(x)
				most = math.max(most, n)
			end)
			table.insert(had, most)
			Stage.close(s)
		end
		-- (the second is no strokes, but what he has seen; the third has two groups, the old one beside the new)
		assert(had[1] >= 5 and had[3] >= had[1] * 2 - 2, table.concat(had, ", "))
		local s = Stage.new({ seed = 4, seen = 1, hollows = { { V(-5.5, -70, 60), V(5.5, -60.4, -60) } }, rows = { Lasts = 30, Walk = 900, Stand = 1, Rest = 60 } })
		local reel = Counts.begin(s.w)
		local most = 0
		Stage.run(s, reel, 9, function(x)
			most = math.max(most, (chalk(x)))
		end)
		assert(most >= had[1] * 3, "the second visit begins with " .. most)
		Stage.close(s)
	end)

	-- They stand; they look at what he drew, look away, look back. Then `turns`.
	local function warned(options: any, turns: boolean, set: ((s: any) -> ())?): any
		local facts = {}
		local s0 = Stage.new({ seed = 3, hollows = LONG, rows = { Lasts = 30, Walk = 900, Stand = 0.5, Rest = 60 }, facts = facts, seen = options.seen })
		Stage.run(s0, Counts.begin(s0.w), 4)
		Stage.close(s0)
		options.facts, options.rows, options.hollows = facts, { Lasts = 40, Walk = 900, Stand = 0.5, Rest = 90 }, LONG
		local s = Stage.new(options)
		if set then
			set(s)
		end
		local reel = Counts.begin(s.w)
		local n, m, state, since = 0, nil :: Vector3?, 0, 0
		s.first, s.grew, s.behind = 0, 0, 0
		Stage.run(s, reel, 24, function(x, at)
			local now_, where = chalk(x)
			if state == 0 and now_ >= 5 and at - since > 2.5 then
				m, state, since = where, 1, at
				looksAt(x, m :: Vector3)
			elseif state == 1 then
				x.first = math.max(x.first, now_)
				if at - since > 1.5 then
					state, since = 2, at
					x.look = -((m :: Vector3) - x.eye().Position).Unit * V(1, 0, 1)
					x.look = x.look.Unit
				end
			elseif state == 2 then
				x.grew = math.max(x.grew, now_)
				if at - since > 2.5 then
					state, since = 3, at
					looksAt(x, m :: Vector3)
				end
			elseif state == 3 then
				local b = body(x)
				if b then
					x.behind += 1 / 60
					assert((b.at.Position - x.eye().Position).Unit:Dot(x.look) < 0.3, "he stands before their eyes")
				end
				if at - since > 2.6 and turns then
					state, since = 4, at
					x.look = -x.look
				end
			end
		end)
		s.ended = state
		return s
	end

	t.test("the child: what he has seen: the little man, then the other behind him, and that only while they look away", function()
		for seed = 1, 4 do
			local s = warned({ seed = seed, seen = 0 }, true)
			assert(s.ended == 4, "they never came so far: " .. s.ended)
			assert(s.first >= 5 and s.grew > s.first + 4, ("%d plates, then %d"):format(s.first, s.grew))
			assert(s.behind > 0.8, "nobody stands behind them")
			assert(s.said.Cry and s.jolts == 1, "he does not bend down over them")
			assert(s.nearest < 1.6 and s.near < 0.6, ("%.2f studs, for %.2f s"):format(s.nearest, s.near))
			assert(not body(s) and s.hush[#s.hush] == false, "he is still there")
			Stage.close(s)
		end
	end)

	t.test("the child: who does not turn round has only the breath at his back", function()
		local s = warned({ seed = 2, seen = 0 }, false)
		assert(s.behind > 0.8 and not s.said.Cry and s.jolts == 0, "he came without being looked at")
		assert(s.said.Breath and not body(s), "no breath")
		Stage.close(s)
	end)

	t.test("the child: nobody stands there for one who wants less motion, on the second visit, or if something else is due", function()
		for why, how in {
			["less motion"] = { options = { seed = 2, seen = 0, calm = true } },
			["the second visit"] = { options = { seed = 2, seen = 1 } },
			["something else is due"] = {
				options = { seed = 2, seen = 0 },
				set = function(s: any)
					s.allowLoud = false
				end,
			},
		} :: { [string]: any } do
			local s = warned(how.options, true, how.set)
			assert(s.ended == 4 and s.behind == 0 and not s.said.Cry and s.jolts == 0, why .. ": there was somebody")
			assert(s.said.Breath, why .. ": not even a breath")
			Stage.close(s)
		end
	end)

	t.test("the child: he does not stir near the hunter, over the map, or behind the page that somebody else has", function()
		for why, set in {
			["the hunter is near"] = function(s: any)
				s.hunterAt, s.hunterFar = V(0, -70, -30), 30
			end,
			["over the map"] = function(s: any)
				s.reading, s.silent = "", true
			end,
			["the page that is somebody else's"] = function(s: any)
				s.reading, s.silent, s.cards.turn = "The baker's page", true, true
			end,
			["a friend stands there"] = function(s: any)
				s.w.facts.friend = true
			end,
		} :: { [string]: any } do
			local s = Stage.new({ seed = 2, hollows = LONG, rows = { Lasts = 40, Walk = 900, Stand = 1, Rest = 1 } })
			set(s)
			Stage.run(s, Counts.begin(s.w), 8)
			assert(#s.all == 0 and chalk(s) == 0, why .. ": he writes")
			Stage.close(s)
		end
		-- and over any other page he does
		local s = Stage.new({ seed = 2, hollows = LONG, rows = { Lasts = 40, Walk = 900, Stand = 1, Rest = 1 } })
		s.reading, s.silent = "The baker's page", true
		Stage.run(s, Counts.begin(s.w), 8)
		assert(said(s, "ScratchOne") >= 5, "he does not write while they read")
		Stage.close(s)
	end)

	t.test("the child: he gets out: past them on the way up, a song from up there, and 400 on the last wall", function()
		local up = Config.get("Catacombs").Stairs.Up
		local rise = (up.Top - up.Bottom) / (up.Turns * math.pi * 2)
		local hand = if up.Clockwise then 1 else -1
		local function point(by: number, out: number): Vector3
			local a = math.rad(up.Door) + hand * by
			return V(up.X + math.cos(a) * out, up.Bottom + by * rise, up.Z + math.sin(a) * out)
		end
		local s = Stage.new({ seed = 2, at = point(1, 10), hollows = { { V(up.X - 14.4, -72, up.Z - 14.4), V(up.X + 14.4, 8, up.Z + 14.4) } }, rows = { Lasts = 90, Walk = 900, Stand = 90, Rest = 1 } })
		local reel = Counts.begin(s.w)
		local by = 1
		local below, passed, there = false, false, nil :: Vector3?
		Stage.run(s, reel, 14, function(x)
			by = math.min(by + 1.35 / 60, 18.4)
			x.feet = point(by, 10)
			x.look = (point(by + 0.7, 11) - point(by, 10)).Unit
			x.w.speed = function()
				return 14
			end
			local last = x.said.BareStep
			if last then
				local far = last.where.Y - x.feet.Y
				below = below or far < -4
				passed = passed or (below and far > 6)
			end
			local n, where = chalk(x)
			there = if n > 10 then where else there
		end)
		assert(below and passed, "he did not come from below and pass them")
		assert(s.said.Puff and s.dims == 1, "the flame does not feel him")
		assert(s.said.Hum and s.said.Hum.where.Y > -14, "nobody sings up there")
		assert(there and there.Y > -10 and there.Y < -4, "400 stands at " .. tostring(there))
		assert(steps(s) > 25 and not body(s), "too few steps")
		Stage.close(s)
	end)

	--======================================================================
	-- HOLDS LID
	--======================================================================
	t.test("it holds the lid: every ending, whatever he does", function()
		local function out(s: any, t: number, from: number)
			if t > from then
				s.look = V(0, 0, 1)
				s.walk = if s.feet.Z < 20 then 7 else 0
			end
		end
		for seen = 0, 2 do
			for how, row in {
				["stays before it"] = { each = holding(), most = 90 },
				["creeps out"] = { most = 30, each = holding(function(s: any, t: number)
					out(s, t, 3)
				end) },
				["turns away, and looks back"] = { near = true, most = 40, each = holding(function(s: any, t: number)
					looksAt(s, if t > 2.4 and t < 4.8 then V(0, -66, 9) else s.rim)
					out(s, t, 9)
				end) },
				["turns away for good"] = { most = 60, each = holding(function(s: any, t: number)
					looksAt(s, if t > 2.4 then V(0, -66, 9) else s.rim)
				end) },
				["goes at once"] = { most = 30, each = holding(function(s: any, t: number)
					out(s, t, 0.1)
				end) },
				["lets go"] = { near = true, most = 20, each = holding(nil, 0.6) },
				["lets go, and takes hold again"] = { most = 40, each = holding(function(s: any, t: number)
					out(s, t, 3)
				end, 0.6, 2.4) },
			} :: { [string]: any } do
				if seen == 1 and row.most == 90 then
					continue -- (the second time it ends as the first)
				end
				local places = { V(0.5, -70, -0.6) }
				if row.near then
					table.insert(places, V(-0.3, -70, -2.8)) -- (as near as a chest lets anybody come)
				end
				for _, at in places do
					Stage.rules(("HoldsLid %d, who %s"):format(seen, how), function(calm: boolean): (any, any)
						local s = den({ seen = seen, seed = 5 + seen, calm = calm, at = at })
						return s, function()
							return HoldsLid.begin(s.w)
						end
					end, row.each, row.most, { "ChestLid_Wood", "ChestLid_Iron" })
				end
			end
		end
	end)

	t.test("it holds the lid: up, and pulled shut; up again with a hand on its edge; and at rest when it opens", function()
		local s = den({ seen = 0, seed = 3 })
		local first, between, second, last, most, hand = 0, 0, 0, 0, 0, nil :: Vector3?
		local fell = nil :: number?
		local each = holding(function(x: any, t: number)
			if t > 3 then
				x.look, x.walk = V(0, 0, 1), if x.feet.Z < 20 then 7 else 0
			end
			if t > 2 and not fell and said(x, "KnockWood") == 3 then
				fell = x.feet.Z
				assert(lidOf(x) < 0.01, "it is heard to fall shut, and stands open")
			end
		end)
		Stage.run(s, HoldsLid.begin(s.w), 30, function(x, t)
			each(x, t)
			local h, deg = x.t - x.since, lidOf(x)
			if h < 0.44 then
				first = math.max(first, deg)
			elseif h > 0.48 and h < 0.55 then
				between = math.max(between, deg)
			elseif h > 0.58 and h < 0.88 then
				second = math.max(second, deg)
				if h > 0.72 and not hand then
					local b = body(x)
					local held = b and (b.hands.Right or b.hands.Left)
					hand = held and x.wood.CFrame:PointToObjectSpace(held.at)
				end
			elseif h > 0.92 and not x.open then
				last = math.max(last, deg)
			end
			most = math.max(most, if x.open then 0 else deg)
		end)
		assert(first > 6 and second > 10 and most < 17, ("it comes up by %.1f and by %.1f degrees"):format(first, second))
		assert(between < 0.01 and last < 0.01, ("shut it stands open by %.1f and %.1f degrees"):format(between, last))
		assert(hand and math.abs(hand.X) < 1.1 and math.abs(hand.Y + 0.27) < 0.45 and math.abs(hand.Z + 0.91) < 0.4, "the hand is not on the edge: " .. tostring(hand))
		assert(said(s, "Nails") == 2 and said(s, "Squeal") == 2 and said(s, "Grains") == 1, "one does not hear it")
		for _, one in s.all do
			assert((one.where - s.rim).Magnitude < 2.6, one.name .. " does not come from the chest")
		end
		assert(fell and fell > 3, "it falls shut while he is before it")
		assert(said(s, "KnockWood") == 3 and said(s, "ScratchOne") == 1, "nothing scratches in it")
		assert(math.abs(lidOf(s) - FULL) < 0.01, "in the end it does not stand as the server has it: " .. lidOf(s))
		Stage.close(s)
	end)

	t.test("it holds the lid: the second time a face looks out from under it, and there is nothing in it", function()
		local s = den({ seen = 1, seed = 3 })
		local head, wide, fast, before, shut = nil :: Vector3?, 0, 0, 0, 0
		local each = holding(function(x: any, t: number)
			looksAt(x, if t > 3 then V(0, -66, 9) else x.rim)
		end)
		Stage.run(s, HoldsLid.begin(s.w), 4, function(x, t)
			each(x, t)
			local h, deg = x.t - x.since, lidOf(x)
			if x.open then
				return
			end
			fast, before = math.max(fast, math.abs(deg - before)), deg
			wide = math.max(wide, deg)
			shut = if h > 0.97 then math.max(shut, deg) else shut
			if h > 0.6 and not head then
				local b = body(x)
				assert(b and b.stare == 1, "it does not look at him")
				head = (x.w.shades.head(b) - x.hinge.Position) * V(1, 1, 1)
			end
		end)
		assert(wide >= 14 and wide <= 32, "the lid comes up by " .. wide)
		assert(head and math.abs(head.X) < 1 and head.Y > -0.15 and head.Y < 0.4 and head.Z > 0.7 and head.Z < 1.72, "its face is not in the gap: " .. tostring(head))
		assert(fast < 3, ("it is no blow, and goes %.1f degrees in a picture"):format(fast))
		assert(shut < 0.01, "it is not shut when it opens")
		assert(s.said.Breath and s.said.Creak and not s.said.Squeal and not s.said.Nails, "one does not hear it breathe")
		assert(s.kicks == 0 and s.jolts == 0, "it pulls at him")
		Stage.close(s)
	end)

	t.test("it holds the lid: the third time nothing, until he has turned away; an arm, and it shuts it", function()
		local s = den({ seen = 2, seed = 3 })
		local moved, low, stood, taken, shutAt, seen = 0, nil :: number?, nil :: number?, nil :: Vector3?, nil :: number?, nil :: number?
		local each = holding(function(x: any, t: number)
			local away = (t > 2.6 and t < 5) or t > 8.4
			looksAt(x, if away then V(0, -66, 9) else x.rim)
			local b = body(x)
			local held = b and (b.hands.Right or b.hands.Left)
			if t > 4.4 and t < 5 then
				low, stood = lidOf(x), held and held.at.Y - x.hinge.Position.Y
			elseif t >= 5 and t < 8.4 and held then
				seen = seen or t
				if not shutAt then
					local deg = lidOf(x)
					taken = if deg > 40 then x.wood.CFrame:PointToObjectSpace(held.at) else taken
				end
				shutAt = shutAt or (if said(x, "KnockWood") > 0 then t else nil)
			end
		end)
		local reel = HoldsLid.begin(s.w)
		local over = Stage.run(s, reel, 20, function(x, t)
			each(x, t)
			moved = if x.open then moved else math.max(moved, lidOf(x))
		end)
		assert(moved < 0.01, "the lid moves while he holds it: " .. moved)
		assert(said(s, "Nails") == 2 and not s.said.Squeal, "it gives itself away")
		assert(low and low < FULL - 10 and low > 40, "behind his back it stands at " .. tostring(low))
		assert(stood and stood > 0.8, "no arm stands in it: " .. tostring(stood))
		assert(taken and math.abs(taken.Y + 0.27) < 0.5 and math.abs(taken.Z + 0.91) < 0.45, "it does not take the edge: " .. tostring(taken))
		assert(shutAt and shutAt > 6 and shutAt < 7.4, "he looks at 5, and it is shut at " .. tostring(shutAt))
		assert(said(s, "KnockWood") == 1 and s.said.Scratch, "one does not hear it shut")
		assert(over < 10.5 and math.abs(lidOf(s) - FULL) < 0.01, "in the end it does not stand as the server has it: " .. lidOf(s))
		Stage.close(s)

		-- and one who does not turn away: it comes down by itself, stops; and then the arm
		s = den({ seen = 2, seed = 3 })
		local stops, rises = nil :: number?, nil :: number?
		local stays = holding(function(x: any, t: number)
			local b = body(x)
			local held = b and (b.hands.Right or b.hands.Left)
			stops = stops or (if t > 2.2 and lidOf(x) < 62.1 then t else nil)
			rises = rises or (if t > 2.2 and held and held.at.Y > x.hinge.Position.Y then t else nil)
		end)
		Stage.run(s, HoldsLid.begin(s.w), 11, stays)
		assert(stops and rises and rises > stops + 0.3, ("it stops at %s, the arm comes at %s"):format(tostring(stops), tostring(rises)))
		assert(lidOf(s) < 0.01 and said(s, "KnockWood") == 1, "it does not shut")
		Stage.close(s)
	end)

	t.test("it holds the lid: whoever lets go hears it go down, and scratch; and has one more pull", function()
		for seen = 0, 1 do
			local s = den({ seen = seen, seed = 3 })
			local down = nil :: number?
			local each = holding(nil, 0.6)
			local over = Stage.run(s, HoldsLid.begin(s.w), 20, function(x, t)
				each(x, t)
				down = down or (if t > 0.62 and lidOf(x) < 0.01 then t else nil)
			end)
			assert(down and down < 1.3, "it does not go down: " .. tostring(down))
			assert(said(s, if seen == 0 then "Scratch" else "Breath") >= 1, "there is nobody in it")
			assert(over > 8 and over < 11, "it waits for " .. over)
			assert(lidOf(s) < 0.01 and not s.chest:GetAttribute("Turned"), "it is open, and nobody has opened it")
			assert(s.hush[#s.hush] == false, "the place stays silent")
			Stage.close(s)
		end
		local s = den({ seen = 0, seed = 3 })
		Stage.run(s, HoldsLid.begin(s.w), 6, holding(nil, 0.6, 2.4))
		assert(said(s, "Squeal") == 3 and math.abs(lidOf(s) - FULL) < 0.01, "the second hold: " .. said(s, "Squeal") .. " pulls, open by " .. lidOf(s))
		Stage.close(s)
	end)

	t.test("it holds the lid: the third chest, and as soon as he takes hold of it", function()
		-- it is asked for only then
		for opened, answers in { [0] = false, [1] = false, [2] = true, [3] = true, [4] = true } do
			local s = den({}, opened)
			assert((HoldsLid.spot(s.w) ~= nil) == answers, opened .. " are open: " .. tostring(HoldsLid.spot(s.w)))
			Stage.close(s)
		end
		local late = den({})
		late.hand.since -= 0.4
		assert(HoldsLid.spot(late.w) == nil, "he has held it for a while, and now it begins")
		Stage.close(late)
		for why, set in {
			["his hand is not on it"] = function(s: any)
				s.hand = nil
			end,
			["it is something else"] = function(s: any)
				s.hand.name = "Strongbox"
			end,
			["there is no such chest"] = function(s: any)
				s.hand.name = "Pocket9"
			end,
			["it is open"] = function(s: any)
				s.chest:SetAttribute("Turned", true)
			end,
			["it has no lid"] = function(s: any)
				s.chest.Lid:Destroy()
			end,
			["it has no hinge"] = function(s: any)
				s.chest:SetAttribute("Hinge", nil)
			end,
		} :: { [string]: any } do
			local s = den({})
			set(s)
			local many = #s.root:GetDescendants()
			assert(HoldsLid.spot(s.w) == nil, why .. ": and it is asked for")
			assert(HoldsLid.begin(s.w) == nil, why .. ": and it begins")
			assert(#s.root:GetDescendants() == many and #s.bodies == 0 and #s.all == 0, why .. ": it has touched something")
			Stage.close(s)
		end
	end)

	t.test("it holds the lid: nothing else begins while he is in the room of the chest that may be the one", function()
		for opened = 0, 4 do
			local s = den({}, opened)
			local name = "Marks." .. s.chest.Name
			Stage.put(s, name .. "_hole", CFrame.new(0, -68.4, 6), V(2, 3, 6))
			Stage.put(s, name .. ".Body", CFrame.new(0, -69.2, -4.6), V(2.7, 1.6, 1.7))
			assert(HoldsLid.waits(s.w) == (opened >= 2), opened .. " are open, and it says " .. tostring(HoldsLid.waits(s.w)))
			s.feet = V(20, -70, 30)
			assert(not HoldsLid.waits(s.w), "he is far away, and it waits")
			Stage.close(s)
		end
	end)

	t.test("it holds the lid: with less motion nothing jerks; and it does without a body", function()
		for seen = 0, 1 do
			local s = den({ seen = seen, seed = 3, calm = true })
			local fast, before, wide = 0, 0, 0
			local each = holding()
			Stage.run(s, HoldsLid.begin(s.w), 1.05, function(x, t)
				each(x, t)
				local deg = lidOf(x)
				fast, before, wide = math.max(fast, math.abs(deg - before)), deg, math.max(wide, deg)
			end)
			assert(wide > 8, "it does not give at all")
			assert(fast < 3 and s.rumbles == 0, ("%.1f degrees in a picture"):format(fast))
			assert(not s.said.Squeal and s.said.KnockWood.share <= 0.6, "it is loud")
			Stage.close(s)
		end
		for seen = 0, 2 do
			local s = den({ seen = seen, seed = 3 })
			s.w.shades.body = function()
				return nil
			end
			Stage.run(s, HoldsLid.begin(s.w), 1.05, holding())
			assert(said(s, "Squeal") == 2 and said(s, "KnockWood") == 2, "without a body it does nothing")
			Stage.close(s)
		end
	end)

	t.test("it holds the lid: over as soon as he turns round, if a great one waits here or it has not been opened", function()
		for _, why in { "room", "hole", "refused" } do
			for seen = 0, 2 do
				local s = den({ seen = seen, seed = 3 })
				s.cards[why] = true
				local reel, open = HoldsLid.begin(s.w), if why == "refused" then 0 else FULL
				local each = holding(function(x: any, t: number)
					if why == "refused" then
						x.chest:SetAttribute("Turned", nil)
						x.wood.CFrame, x.iron.CFrame = x.hinge * SHUT[1], x.hinge * SHUT[2]
					end
					looksAt(x, if t > 6 then V(0, -66, 9) else x.rim)
				end)
				local over = Stage.run(s, reel, 20, each)
				assert(over > 6 and over < 7.4, why .. ": it is over at " .. over)
				assert(math.abs(lidOf(s) - open) < 0.01 and not s.said.ScratchOne and not s.said.Scratch, why .. ": it has moved the lid")
				Stage.close(s)
			end
		end
	end)
end
