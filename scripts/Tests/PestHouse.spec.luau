--!strict
--[[
	PestHouse.spec
	The ground plan of the Pest House (configs/PestHouse) as somebody finds it who walks through it (Shared/World/PestPlan): everything can
	be reached, nothing closes anybody in, one flame is enough from fire to fire, the linen is a maze and no wall, and the place where the
	wind comes shows both the window and the candle to run to. And how its sheets swing (Shared/Anim/SheetSwing).

	Location: TestService.Tests.PestHouse.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PestPlan = require(ReplicatedStorage.Shared.World.PestPlan)
local SheetSwing = require(ReplicatedStorage.Shared.Anim.SheetSwing)
local H: any = require(ReplicatedStorage.Config.PestHouse)

local V = Vector3.new

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local function door(id: string): any
	for _, d in H.Doors do
		if d.id == id then
			return d
		end
	end
	error("no door " .. id)
end

local function candle(id: string): any
	for _, c in H.Candles do
		if c.id == id then
			return c
		end
	end
	error("no candle " .. id)
end

return function(t: any)
	-- a living body: 2 wide. The yard and the passage behind the last door belong to its way, not to hers
	local people = PestPlan.new(H, 1, {
		more = { { id = "yard", X0 = -14, X1 = 14, Z0 = -88, Z1 = -66 }, { id = "gate", X0 = 134, X1 = 172, Z0 = -240, Z1 = -221 } },
	})
	local hers = PestPlan.new(H, H.Nurse.Radius, { shut = { wash = true } })

	-- where somebody stands who does something to a thing at `at`: the nearest free place from which he sees it
	local function before(at: Vector3, reach: number): Vector3?
		for r = 1.5, reach - 0.5, 0.5 do
			for i = 0, 31 do
				local a = i / 32 * math.pi * 2
				local p = V(at.X + math.cos(a) * r, H.Floor, at.Z + math.sin(a) * r)
				if people:isFree(p.X, p.Z) and people:roomAt(p.X, p.Z) == people:roomAt(at.X, at.Z) then
					return p
				end
			end
		end
		return nil
	end

	t.test("there is no pocket: whoever stands anywhere in the house can walk out of it", function()
		for _, plan in { people, hers } do
			local size = 1 -- (every second place of the fine map: a body is two wide)
			local x0, z0 = plan.x0 + 0.25, plan.z0 + 0.25
			local cols, rows = math.floor(plan.cols * 0.5 / size), math.floor(plan.rows * 0.5 / size)
			local free: { boolean } = table.create(cols * rows, false)
			local count = 0
			for r = 0, rows - 1 do
				for c = 0, cols - 1 do
					if plan:isFree(x0 + c * size, z0 + r * size) then
						free[r * cols + c + 1] = true
						count += 1
					end
				end
			end
			local start = math.floor((-103 - z0) / size) * cols + math.floor((-60 - x0) / size) + 1
			assert(free[start], "the corridor is free")
			local queue, head = { start }, 1
			free[start] = false
			while head <= #queue do
				local n = queue[head]
				head += 1
				for _, d in { 1, -1, cols, -cols } do
					if free[n + d] then
						free[n + d] = false
						table.insert(queue, n + d)
					end
				end
			end
			-- (a place or two at the end of a slit between two things is no pocket)
			assert(count - #queue <= 6, ("%d of %d places are shut in"):format(count - #queue, count))
		end
	end)

	t.test("every room is reached from the yard, and from each of them the way out", function()
		for _, r in H.Rooms do
			local mid = people:near((r.X0 + r.X1) / 2, (r.Z0 + r.Z1) / 2, 14)
			assert(mid, r.id)
			assert(people:way(0, -78, (mid :: Vector3).X, (mid :: Vector3).Z), "to " .. r.id)
			assert(people:way((mid :: Vector3).X, (mid :: Vector3).Z, 153, -230), "out of " .. r.id)
		end
	end)

	t.test("54 candles, 30 of them in the corridor; each can be reached, and each has a name of its own", function()
		assert(#H.Candles == 54)
		local names, hall = {}, 0
		for _, c in H.Candles do
			assert(not names[c.id], c.id)
			names[c.id] = true
			hall += if c.on == "corridor" then 1 else 0
			local p = before(c.at, H.Candle.Reach)
			assert(p, c.id .. ": nobody can stand before it")
			assert(people:way(0, -78, (p :: Vector3).X, (p :: Vector3).Z), c.id)
		end
		assert(hall == 30 and #H.Pairs == 15)
		assert(names[H.Gust.Star], "and the star")
	end)

	t.test("four fever fires, each one in the open; whoever lights it stands in its ring", function()
		assert(#H.Fires == 4)
		for _, f in H.Fires do
			local free = 0
			for i = 0, 15 do
				local a = i / 16 * math.pi * 2
				if people:isFree(f.at.X + math.cos(a) * 3.6, f.at.Z + math.sin(a) * 3.6) then
					free += 1
				end
			end
			assert(free >= 8, ("%s: %d of 16 sides are free"):format(f.id, free))
			assert(H.Fire.Reach < H.Fire.Ring)
		end
	end)

	t.test("one flame is enough: from fire to fire for one who walks, in the hardest run too", function()
		local stops = { V(-20, 0, -103) }
		for _, f in H.Fires do
			table.insert(stops, before(f.at, 6) :: Vector3)
		end
		for i = 1, #stops - 1 do
			local way = people:way(stops[i].X, stops[i].Z, stops[i + 1].X, stops[i + 1].Z)
			assert(way, "a way to fire " .. i)
			local seconds = PestPlan.long(stops[i], way :: { Vector3 }) / 16
			assert(seconds < H.Torch.Hard * 0.85, ("to fire %d: %.1f seconds"):format(i, seconds))
			assert(seconds > 5, ("to fire %d: %.1f seconds, that is no way"):format(i, seconds))
		end
	end)

	t.test("whoever runs with his flame gets no farther than two rooms", function()
		local far = H.Torch.Full / H.Torch.RunRate * 24
		local way = people:way(-20, -103, -121, -201) :: { Vector3 }
		assert(far < PestPlan.long(V(-20, 0, -103), way), "the way to the first fire is longer than one flame at a run")
	end)

	t.test("the linen room is a maze from both ends and a wall from none", function()
		local linen, still, fire = door("linen"), door("still"), H.Fires[2].at
		local stand = before(fire, 6) :: Vector3
		for _, from in { V(linen.x + 2.4, 0, linen.z), V(still.x - 2.4, 0, still.z) } do
			assert(not people:sees(from.X, from.Z, fire.X, fire.Z), "one does not see the fire from the door")
			local way = people:way(from.X, from.Z, stand.X, stand.Z) :: { Vector3 }
			assert(way and #way >= 3, "at least two turns")
			local long, direct = PestPlan.long(from, way), flat(from - stand).Magnitude
			assert(long > direct * 1.05 and long < direct * 1.9, ("%.0f instead of %.0f"):format(long, direct))
		end
		-- two ways round: somebody (or her ring) in the one does not close it
		local from = V(linen.x + 2.4, 0, linen.z)
		local way = people:way(from.X, from.Z, stand.X, stand.Z) :: { Vector3 }
		local middle = way[math.max(1, #way // 2)]
		assert(people:way(from.X, from.Z, stand.X, stand.Z, { { at = middle, r = 5 } }), "there is another way")
	end)

	t.test("the still room winds: from its door to the fire there is no straight way", function()
		local still, fire = door("still"), before(H.Fires[3].at, 6) :: Vector3
		assert(not people:sees(still.x + 2, still.z, fire.X, fire.Z))
		local way = people:way(still.x + 2, still.z, fire.X, fire.Z) :: { Vector3 }
		assert(#way >= 3)
	end)

	t.test("whoever has just lit the third fire has the window and the star before his eyes", function()
		local fire, star = H.Fires[3].at, candle(H.Gust.Star).at
		-- he comes along the lane from the west and stands before the basket
		local at = V(fire.X - 4.4, 0, fire.Z)
		assert(people:isFree(at.X, at.Z))
		local look = flat(fire - at).Unit
		local function off(p: Vector3): number
			return math.deg(math.acos(math.clamp(look:Dot(flat(p - at).Unit), -1, 1)))
		end
		assert(off(star) < 50, ("the star is %.0f degrees off"):format(off(star)))
		assert(off(V(H.Window.x, 0, H.Window.z)) < 52, ("the window is %.0f degrees off"):format(off(V(H.Window.x, 0, H.Window.z))))
		assert(people:sees(at.X, at.Z, star.X, star.Z), "and nothing stands between him and the star")
		assert(flat(star - at).Magnitude > 100, "it is a long way")
	end)

	t.test("the run to the star is no straight line: three biers lie on it, and there is room beside each", function()
		local cold, star = door("cold"), candle(H.Gust.Star).at
		local a, b = V(cold.x, 0, cold.z), flat(star)
		local on = 0
		for _, bier in H.Biers do
			local p = V(bier.x, 0, bier.z)
			local k = math.clamp((p - a):Dot(b - a) / (b - a):Dot(b - a), 0, 1)
			if (a + (b - a) * k - p).Magnitude < 1.8 then
				on += 1
				assert(bier.moon, "and those three lie in the moon")
			end
		end
		assert(on == 3, tostring(on))
		assert(not people:isClear(cold.x + 2, cold.z, star.X - 3, star.Z))
		local way = people:way(cold.x + 2, cold.z, star.X - 2, star.Z + 1.5) :: { Vector3 }
		assert(PestPlan.long(V(cold.x + 2, 0, cold.z), way) < (b - a).Magnitude * 1.15, "but a short way round")
	end)

	t.test("her places: each is dark, free for her, joined to the others, and far enough from each other", function()
		local haunts = H.Nurse.Haunts
		assert(#haunts >= 20)
		for i, h in haunts do
			assert(hers:isFree(h.X, h.Z), ("place %d (%.0f, %.0f) is not free"):format(i, h.X, h.Z))
			assert(H.isDark(h), "place " .. i)
			assert(hers:way(-137, -103, h.X, h.Z), "a way to place " .. i)
			for j = 1, i - 1 do
				assert((haunts[j] - h).Magnitude > 10, ("places %d and %d are one"):format(i, j))
			end
		end
		-- wherever somebody stands there is one of them at least `Again` from him and one no farther than 90
		for _, r in H.Rooms do
			if r.Dark then
				for x = r.X0 + 5, r.X1 - 5, 12 do
					for z = r.Z0 + 5, r.Z1 - 5, 12 do
						local off, near = 0, math.huge
						for _, h in haunts do
							local d = (h - V(x, H.Floor, z)).Magnitude
							if d >= H.Nurse.Again then
								off += 1
								near = math.min(near, d)
							end
						end
						assert(off >= 2 and near < 90, ("%s %.0f %.0f: %d, the nearest %.0f"):format(r.id, x, z, off, near))
					end
				end
			end
		end
	end)

	t.test("from wherever she can stand she gets on, in the narrowest gap too", function()
		-- (a gap between two sheets that no knot of the net lies in: she stood in one for good)
		local whole = hers:sides({})
		local places, lost = 0, {}
		for x = -157.3, 167, 1.7 do
			for z = -219.3, -89, 1.7 do
				if hers:isFree(x, z) then
					places += 1
					if hers:sideOf(whole, x, z) == 0 then
						table.insert(lost, ("%.1f %.1f"):format(x, z))
					end
				end
			end
		end
		assert(places > 5000, "too few asked: " .. places)
		assert(#lost == 0, #lost .. " places without a way on: " .. table.concat(lost, " | ", 1, math.min(#lost, 6)))
	end)

	t.test("the fires that burn cut the house in sides: on one side there is a way, from one to another there is none", function()
		local shut = { wash = true }
		for id in H.Gust.Shut do
			shut[id] = true
		end
		local before_ = PestPlan.new(H, H.Nurse.Radius, { shut = shut })
		local rings: { PestPlan.Ring } = {}
		local n = 5
		local function dice(): number
			n = (n * 16807) % 2147483647
			return n / 2147483647
		end
		for i = 1, 2 do
			table.insert(rings, { at = H.Fires[i].at, r = H.Fire.Ring })
			local sides = before_:sides(rings)
			local same, other = 0, 0
			while same + other < 60 do
				local a, b = V(-156 + dice() * 216, 0, -217 + dice() * 116), V(-156 + dice() * 216, 0, -217 + dice() * 116)
				local sa, sb = before_:sideOf(sides, a.X, a.Z), before_:sideOf(sides, b.X, b.Z)
				local clear = not PestPlan.inRing(a.X, a.Z, rings, 3) and not PestPlan.inRing(b.X, b.Z, rings, 3)
				if clear and before_:isFree(a.X, a.Z) and before_:isFree(b.X, b.Z) and sa ~= 0 and sb ~= 0 then
					local way = before_:way(a.X, a.Z, b.X, b.Z, rings)
					assert((way ~= nil) == (sa == sb), ("%d fires, %.1f %.1f (side %d) to %.1f %.1f (side %d)"):format(i, a.X, a.Z, sa, b.X, b.Z, sb))
					-- and how far everything is from a place says the same
					if same + other < 6 then
						local far = before_:along(before_:field(b.X, b.Z, rings), a.X, a.Z)
						assert((far < math.huge) == (sa == sb), "the field knows of no fire")
						assert(not way or math.abs(far - PestPlan.long(a, way)) < 0.12 * far + 6, "and how far it is")
					end
					if sa == sb then
						same += 1
					else
						other += 1
					end
				end
			end
			assert(same > 5 and other > 5, ("%d fires cut nothing: %d, %d"):format(i, same, other))
		end
	end)

	t.test("a sleeper for every one that a full party meets; each has a place to stand up in, and none lies in the ring of a fever fire", function()
		assert(#H.Sleepers.List == H.Sleepers.Many.full and H.Sleepers.Many.count == 7)
		for _, s in H.Sleepers.List do
			assert(people:isFree(s.up.X, s.up.Z), s.id .. " stands in something")
			assert(people:way(s.up.X, s.up.Z, -60, -103), s.id .. " is shut in")
			assert(flat(s.up - s.at).Magnitude < 10, s.id)
			for i, f in H.Fires do
				if i < 4 then
					assert(flat(s.at - f.at).Magnitude > H.Fire.Ring * 0.6, ("%s lies beside fire %d"):format(s.id, i))
				end
			end
		end
	end)

	t.test("what is dark and what is not", function()
		assert(not H.isDark(V(5, 5, -98)) and H.contains(V(5, 5, -98)), "the washing room is hers never")
		assert(not H.contains(V(0, 5, -78)), "the yard is no room")
		assert(H.isDark(V(-60, 5, -103)) and H.isDark(V(-100, 5, -150)) and H.isDark(V(100, 5, -150)))
		assert(not H.isDark(V(-60, 40, -103)), "nor is the sky above it")
		assert(H.roomAt(V(149, 5, -210)) == "nook")
	end)

	t.test("what is written is short: three lines, and words of a twelve-year-old", function()
		assert(#H.Page.lines == 3)
		local function check(text: string)
			assert(#text <= 60, text)
			assert(not text:lower():find("chamber"), text)
		end
		for _, line in H.Page.lines do
			check(line)
		end
		for _, list in { H.Lines, H.Notes } do
			for _, text in list do
				check(text)
			end
		end
	end)
	--======================================================================
	-- The sheets on their lines (Shared/Anim/SheetSwing)
	--======================================================================
	local L = H.Linen

	t.test("a sheet gives way to whoever goes by, away from him, and hangs still for whoever stands", function()
		local before_ = SheetSwing.touch(1, 0, 16, L.Touch)
		local behind = SheetSwing.touch(-1, 0, 16, L.Touch)
		assert(before_ < -math.rad(5) and math.abs(before_ + behind) < 1e-9, "one before it pushes it back, one behind it pushes it forward")
		assert(SheetSwing.touch(1, 0, 0, L.Touch) == 0, "who stands beside it does not move it")
		assert(SheetSwing.touch(L.Touch.Reach + 0.01, 0, 24, L.Touch) == 0 and SheetSwing.touch(0.5, L.Touch.Reach, 24, L.Touch) == 0)
		local last = math.huge
		for far = 0, 36 do
			local push = math.abs(SheetSwing.touch(far / 10, 0, 16, L.Touch))
			assert(push <= last + 1e-9, "nearer is more")
			last = push
		end
	end)

	t.test("it swings out and comes to rest, on a quick machine and on a slow one", function()
		local at = {}
		for _, dt in { 1 / 144, 1 / 60, 1 / 30, 1 / 12, 0.2 } do
			local s = SheetSwing.new(3)
			s.a = math.rad(30)
			local moves, time, most = true, 0, 0
			while moves and time < 40 do
				time += dt
				moves = SheetSwing.step(s, dt, 0, L.Swing)
				most = math.max(most, math.abs(s.a))
				assert(s.a == s.a and most <= math.rad(30.5), ("%.3f s a picture: %.1f degrees"):format(dt, math.deg(most)))
			end
			assert(not moves and s.a == 0 and time > 1.5 and time < 16, ("%.3f s a picture: still after %.1f s"):format(dt, time))
			table.insert(at, time)
		end
		assert(math.abs(at[1] - at[3]) < 1.5, ("%.1f s and %.1f s"):format(at[1], at[3]))
		-- held out by a shoulder it stays there, and no storm throws it over its line
		local s = SheetSwing.new(1)
		for _ = 1, 600 do
			SheetSwing.step(s, 1 / 60, math.rad(20), L.Swing)
		end
		assert(math.abs(math.deg(s.a) - 20) < 0.5)
		for _ = 1, 600 do
			SheetSwing.step(s, 1 / 60, math.rad(400), L.Swing)
			assert(math.abs(math.deg(s.a)) <= 70.001)
		end
	end)

	t.test("the wind throws every sheet out, no two alike, and lets go of them", function()
		assert(SheetSwing.wind(-0.1, 1, L.Wind) == 0 and SheetSwing.wind(0, 1, L.Wind) == 0)
		local alike = 0
		for seed = 1, 40 do
			local most, last = 0, SheetSwing.wind(0.9, seed, L.Wind)
			for i = 0, L.Wind.Seconds * 20 do
				most = math.max(most, math.deg(SheetSwing.wind(i / 20, seed, L.Wind)))
			end
			assert(most > 12 and most < 70, ("sheet %d is thrown %.0f degrees"):format(seed, most))
			local after = math.abs(math.deg(SheetSwing.wind(L.Wind.Seconds + 2, seed, L.Wind)))
			assert(after < L.Wind.Left * 1.6 + 2, ("sheet %d, the wind is over: %.1f degrees"):format(seed, after))
			if math.abs(last - SheetSwing.wind(0.9, seed + 1, L.Wind)) < math.rad(0.05) then
				alike += 1
			end
		end
		assert(alike < 6, alike .. " of 40 go like the one beside them")
	end)
end
