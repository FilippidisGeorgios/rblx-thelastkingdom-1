--!strict
--[[
	FrightsA.spec
	The faces (Shared/Fear/Frights: Watcher), played in a made-up passage (Tests/FrightStage) with the rules that hold for every fright,
	and what each of them is there for. Of the face in the wall above all its one rule: it never stirs while they look at it.

	Location: TestService.Tests.FrightsA.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fear = ReplicatedStorage.Shared.Fear
local Frights = Fear.Frights
local Stage = require(script.Parent.FrightStage)
local Reel = require(Fear.Reel)
local WallFace = require(Fear.WallFace)

local Watcher = require(Frights.Watcher) :: any

local FLOOR = -70
-- (the passage of the stage: 8 wide, 40 studs to either side of them; the last two are its ends)
local WALLS: { { any } } = {
	{ 4, -65, -18, "W" }, { -4, -65, -30, "E" }, { 4, -65, 16, "W" }, { -4, -65, 28, "E" }, { 0, -65, -40, "N" }, { 0, -65, 40, "S" },
}

-- The head the face is made of lies on a shelf that only a running game has: a plain thing of its size does here.
local function withHead(fn: () -> ())
	local have = ReplicatedStorage:FindFirstChild("TLK_Bodies")
	local shelf = have
	local made: Instance? = nil
	if not (have and have:FindFirstChild("dead_guard")) then
		if not shelf then
			local f = Instance.new("Folder")
			f.Name = "TLK_Bodies"
			f.Parent = ReplicatedStorage
			shelf, made = f, f
		end
		local body = Instance.new("Model")
		body.Name = "dead_guard"
		local head = Instance.new("MeshPart")
		head.Name = "Head"
		head.Size = Vector3.new(0.622, 0.893, 0.74)
		head.Parent = body
		body.Parent = shelf
		made = made or body
	end
	local ok, why = pcall(function(): any
		fn()
		return nil
	end)
	if made then
		made:Destroy()
	end
	if not ok then
		error(why, 0)
	end
end

local function visit(story: number, options: any?): any
	local o = table.clone(options or {})
	o.seen = story
	o.rows = { Walls = WALLS }
	Watcher.memory.visit = -1
	local s = Stage.new(o)
	-- (the test puts them where they are; they are not standing about)
	s.w.speed = function()
		return if s.still then 0 else 8
	end
	return s
end

-- They stand before the face, `far` studs from its wall. False: it is in no wall just now.
local function before(s: any, far: number): boolean
	local f = s.wall
	if not (f and f.hits) then
		return false
	end
	s.feet = Vector3.new(f.middle.X, FLOOR, f.middle.Z) + f.out * far
	return true
end

-- Their look: so many degrees to the side of the face's middle.
local function look(s: any, aside: number)
	local to = (s.wall.middle - s.eye().Position) * Vector3.new(1, 0, 1)
	s.look = CFrame.Angles(0, math.rad(aside), 0):VectorToWorldSpace(to.Unit)
end

local function louds(s: any): number
	return #s.louds
end

return function(t: any)
	--======================================================================
	-- WATCHER
	--======================================================================
	t.test("the wall looks back: seen and out of sight it is one further on each time, and never before their eyes", function()
		withHead(function()
			local s = visit(0, { seed = 2 })
			local reel = Watcher.begin(s.w)
			local was, looking = nil :: any, 0
			local eyes, teeth, hole = false, false, false
			local asleepFirst = nil :: boolean?
			Stage.run(s, reel, 130, function(_, time)
				if louds(s) > 0 or not before(s, 6) then
					was = nil
					return
				end
				-- a second and a half at it, a second away
				local at = time % 2.5 < 1.5
				look(s, if at then 0 else 150)
				local l = s.wall.look
				if at then
					looking += 1
					if was and looking > 3 then
						assert(l.sleep == was.sleep and l.grin == was.grin and l.gape == was.gape and (l.turn or 0) == (was.turn or 0) and (l.hole or 0) == (was.hole or 0), "it stirred while they looked at it")
					end
					was = l
					if asleepFirst == nil and looking > 10 and (l.sleep or 0) > 0 then
						asleepFirst = l.eyes == 0 and l.grin == 0
					end
					eyes = eyes or (l.eyes > 0.4 and l.grin == 0)
					teeth = teeth or l.grin > 0.95
					hole = hole or (l.hole or 0) > 0.9
				else
					was, looking = nil, 0
				end
			end)
			assert(asleepFirst, "the first time it is asleep")
			assert(eyes and teeth and hole, ("eyes %s, teeth %s, hole %s"):format(tostring(eyes), tostring(teeth), tostring(hole)))
			assert(louds(s) == 1 and s.louds[1].name == "leap", "it did not come")
			assert(s.said.Nails and s.said.Breath and s.said.Grains, "and it is not silent")
			Stage.close(s)
		end)
	end)

	t.test("whoever only stares at it sees it blink, and nothing else", function()
		withHead(function()
			local s = visit(0, { seed = 5 })
			local reel = Watcher.begin(s.w)
			local m = Watcher.memory
			m.look, m.t = 2, 60
			local still, blinks, shut = nil :: any, 0, false
			Stage.run(s, reel, 30, function(_, time)
				if before(s, 7) then
					look(s, 6)
					local l = s.wall.look
					still = still or (if time > 4 then l else nil)
					if still then
						assert(l.sleep == still.sleep and l.grin == 0 and (l.turn or 0) == (still.turn or 0), "it stirred")
						if l.eyes < 0.15 and not shut then
							blinks += 1
						end
						shut = l.eyes < 0.15
					end
				end
			end)
			assert(blinks >= 3, blinks .. " times")
			Stage.close(s)
		end)
	end)

	t.test("at the edge of the eye its head turns after them, slowly", function()
		withHead(function()
			local s = visit(0, { seed = 5 })
			local reel = Watcher.begin(s.w)
			Watcher.memory.look, Watcher.memory.t = 3, 0
			local first, most, last = nil :: number?, 0, nil :: number?
			local moved = false
			Stage.run(s, reel, 14, function(_, time)
				if not before(s, 5) then
					return
				end
				local f = s.wall
				-- they stand to one side of it, and look past it
				s.feet += f.right * 4
				look(s, if time < 6 then 0 else 44)
				local turn = f.look.turn or 0
				if time > 6.1 then
					first = first or turn
					if last then
						most = math.max(most, math.abs(turn - last))
						moved = moved or turn ~= last
					end
					last = turn
				end
			end)
			assert(first and last, "it was not there")
			assert(math.abs(last :: number) > 15, "it looks after them: " .. tostring(last))
			assert(most < 1.2, "it jumped: " .. most)
			Stage.close(s)
		end)
	end)

	t.test("whoever stands still: out of the bare wall beside them, and only while they do not look", function()
		withHead(function()
			for seed = 1, 6 do
				local s = visit(0, { seed = seed })
				s.w.rows = { Walls = {} }
				s.still = true
				s.feet = Vector3.new(0, FLOOR, 0)
				local reel = Watcher.begin(s.w)
				Watcher.memory.look = 2
				local least, came, out = 1, nil :: number?, 0
				Stage.run(s, reel, 32, function(_, time)
					local f = s.wall
					-- (it may be at the end of the passage first, out of sight)
					if f and f.hits and (f.middle - s.feet).Magnitude < 20 then
						if not came then
							came = time
							least = f.look.sleep or 0
							local to = f.middle - s.eye().Position
							local aside = math.deg(math.acos(s.look:Dot(to.Unit)))
							assert(to.Magnitude > 4 and to.Magnitude < 9, "studs: " .. to.Magnitude)
							assert(aside > 34 and aside < 51, "degrees: " .. aside)
						end
						out = math.max(out, f.look.sleep or 0)
					end
				end)
				assert(came and came > 2.7, "it did not come, or too soon: " .. tostring(came))
				assert(least < 0.05, "it was not there and then it was: " .. least)
				assert(out > 0.8, "it did not grow: " .. out)
				Stage.close(s)
				-- and they look at it as soon as it begins
				s = visit(0, { seed = seed })
				s.w.rows = { Walls = {} }
				s.still = true
				reel = Watcher.begin(s.w)
				local half = nil :: number?
				Stage.run(s, reel, 26, function()
					local f = s.wall
					if f and f.hits and (f.middle - s.feet).Magnitude < 20 and (f.look.sleep or 0) > 0.3 then
						look(s, 0)
						half = half or f.look.sleep
						assert(math.abs((f.look.sleep or 0) - (half :: number)) < 0.03, "it went on growing")
					end
				end)
				assert(half, "it never began")
				Stage.close(s)
			end
		end)
	end)

	t.test("whoever comes to touch it sees it go back into the earth", function()
		withHead(function()
			local s = visit(0, { seed = 3 })
			local reel = Watcher.begin(s.w)
			Watcher.memory.look, Watcher.memory.t = 3, 0
			local far, gone, last = 8, false, nil :: number?
			local opened, eyes = false, nil :: number?
			Stage.run(s, reel, 25, function(_, time)
				if gone then
					return
				end
				if not before(s, far) then
					gone = last ~= nil
					return
				end
				look(s, 0)
				far = math.max(1.6, far - 0.05)
				local out = s.wall.look.sleep or 0
				if last then
					assert(out <= last + 1e-6, "it came out again")
				end
				last = out
				if out == 0 and s.wall.look.eyes == 0 then
					eyes = eyes or time -- the wall is bare
				elseif out == 0 and s.wall.look.eyes > 0.4 then
					assert(eyes and time - (eyes :: number) > 0.3, "first the wall is bare")
					opened = true
				end
			end)
			assert(gone and (last :: number) < 0.2, "it did not go: " .. tostring(last))
			assert(opened, "and then its eyes open in the bare wall")
			assert(s.said.StoneShut, "earth on earth")
			Stage.close(s)
		end)
	end)

	t.test("whoever goes by along its wall: it stays, and its head goes with them", function()
		withHead(function()
			for seed = 1, 6 do
				local s = visit(0, { seed = seed })
				s.w.rows = { Walls = { { 4, -65, -18, "W" } :: { any } } }
				s.w.around.ahead = 20 -- (no wall at the end of the passage)
				s.feet = Vector3.new(0, FLOOR, 9)
				local reel = Watcher.begin(s.w)
				Watcher.memory.look, Watcher.memory.t = 3, 0
				Stage.run(s, reel, 4)
				assert(s.wall.hits, "it is in no wall")
				local first, last, least = nil :: number?, 0, 1
				Stage.run(s, reel, 5, function(_, time)
					if s.feet.Z > -24 then
						s.feet -= Vector3.new(0, 0, 9 / 60)
						assert(s.wall.hits, "it went away as they came")
						least = math.min(least, s.wall.look.sleep or 0)
						last = s.wall.look.turn or 0
						first = first or last
					end
				end)
				assert(least > 0.8, "it went back into the earth: " .. least)
				assert(math.abs(last - (first :: number)) > 20, ("it looked after them: from %.0f to %.0f"):format(first :: number, last))
				assert(not s.said.StoneShut and louds(s) == 0)
				Stage.close(s)
			end
		end)
	end)

	t.test("when it has leapt it is met asleep, its mouth open, and later not quite asleep", function()
		withHead(function()
			local s = visit(0, { seed = 3 })
			local reel = Watcher.begin(s.w)
			local m = Watcher.memory
			m.done, m.look, m.t = true, 1, 120
			local asleep, peeps = false, false
			Stage.run(s, reel, 40, function(_, time)
				if before(s, 6) then
					look(s, if time % 5 < 2.5 then 0 else 150)
					local l = s.wall.look
					asleep = asleep or (l.eyes == 0 and l.grin > 0.5 and l.gape > 0.3)
					peeps = peeps or (asleep and l.eyes > 0.2)
				end
			end)
			assert(asleep and peeps and louds(s) == 0, ("asleep %s, one eye %s"):format(tostring(asleep), tostring(peeps)))
			Stage.close(s)
		end)
	end)

	t.test("the second time it only pretends to sleep, until they have caught it twice and look too long", function()
		withHead(function()
			local s = visit(1, { seed = 4 })
			local reel = Watcher.begin(s.w)
			Watcher.memory.t = 95
			local open, shut = false, true
			Stage.run(s, reel, 40, function(_, time)
				if louds(s) > 0 or not before(s, 6.5) then
					return
				end
				local at = time % 4 > 2 or time > 24
				look(s, if at then 0 else 52)
				local l = s.wall.look
				if time % 4 > 1.9 and time % 4 < 2 then
					open = open or l.eyes > 0.6
				elseif time % 4 > 2.4 then
					shut = shut and l.eyes < 0.05
				end
			end)
			assert(open, "its eyes were never open")
			assert(shut, "they saw them open")
			assert(louds(s) == 1, "and then they go up")
			Stage.close(s)
		end)
	end)

	t.test("the third time nothing comes: a hole, silence, nails along the wall", function()
		withHead(function()
			local s = visit(2, { seed = 9 })
			local reel = Watcher.begin(s.w)
			local holes, was, silent = 0, false, false
			Stage.run(s, reel, 320, function(_, time)
				if not before(s, 6) then
					was = false
					return
				end
				look(s, if time % 6 < 2 then 0 else 150)
				local is = (s.wall.look.hole or 0) > 0.9
				if is and not was then
					holes += 1
				end
				was = is
				silent = silent or s.hush[#s.hush] == true
			end)
			assert(louds(s) == 0, "something came")
			assert(holes >= 3 and silent and s.said.ScratchOne, ("%d holes, silent %s"):format(holes, tostring(silent)))
			assert(s.hush[#s.hush] == false, "the sounds are still away")
			Stage.close(s)
		end)
	end)

	t.test("it cannot come: then something goes by, and the sounds are back", function()
		withHead(function()
			local s = visit(0, { seed = 6 })
			s.allowLoud = false
			local reel = Watcher.begin(s.w)
			Watcher.memory.look, Watcher.memory.t = 4, 97
			local longest, from = 0, nil :: number?
			Stage.run(s, reel, 75, function(_, time)
				if before(s, 6) then
					look(s, if time % 3 < 1.2 then 0 else 150)
				end
				if s.hush[#s.hush] == true then
					from = from or time
					longest = math.max(longest, time - (from :: number))
				else
					from = nil
				end
			end)
			assert(s.said.ScratchOne, "nothing went by")
			assert(longest > 2 and longest < 9, "silent for " .. longest)
			Stage.close(s)
		end)
	end)

	t.test("something real is near: it does nothing, and is gone as soon as nobody looks", function()
		withHead(function()
			local s = visit(0, { seed = 8 })
			local reel = Watcher.begin(s.w)
			Watcher.memory.look, Watcher.memory.t = 3, 70
			Stage.run(s, reel, 5, function()
				if before(s, 6) then
					look(s, 0)
				end
			end)
			assert(s.wall.hits, "it was not there")
			s.silent = true
			local many = #s.all
			Stage.run(s, reel, 3, function()
				look(s, 0)
			end)
			assert(s.wall.hits, "it went before their eyes")
			look(s, 150)
			Stage.run(s, reel, 3)
			assert(not s.wall.hits, "it is still there")
			Stage.run(s, reel, 20)
			assert(not s.wall.hits and #s.all == many, "it made a noise")
			Stage.close(s)
		end)
	end)

	t.test("the shoulder: out of the wall, half a yard before the eyes, where they look", function()
		withHead(function()
			local left, right = 0, 0
			for seed = 1, 14 do
				local s = visit(0, { seed = seed, walk = 9 })
				local face = s.w.wallFace()
				local reel = Watcher.shoulder(s.w, face)
				local nearest, seen, side = math.huge, 0, 0
				Stage.run(s, reel, 14, function()
					local f = s.wall
					if f.hits and (f.look.leap or 0) > 0.5 then
						local eye = s.eye()
						local to = f.at.Position - eye.Position
						nearest = math.min(nearest, to.Magnitude)
						assert(math.deg(math.acos(eye.LookVector:Dot(to.Unit))) < 32, "they do not see it")
						if f.look.leap == 1 then
							seen += 1
							side = math.sign(to:Dot(eye.RightVector))
							assert(f.look.gape > 0.8 and f.look.eyes == 1, "with its mouth open")
							assert(f.at.LookVector:Dot(to.Unit) < -0.8, "its face is turned to them")
						end
					end
				end)
				assert(seen >= 15 and seen <= 26, "pictures: " .. seen)
				assert(nearest > 2 and nearest < 2.7, "studs: " .. nearest)
				assert(s.said.Cry and s.said.Crumbs and s.jolts == 1, "and it is loud")
				left += if side < 0 then 1 else 0
				right += if side > 0 then 1 else 0
				Stage.close(s)
			end
			assert(left > 2 and right > 2, ("%d left, %d right"):format(left, right))
		end)
	end)

	t.test("with less motion the shoulder keeps to its wall, some steps ahead, and its eyes go last", function()
		withHead(function()
			for seed = 1, 6 do
				local s = visit(0, { seed = seed, walk = 4, calm = true })
				local reel = Watcher.shoulder(s.w, s.w.wallFace())
				local seen, eyes, least = 0, false, math.huge
				Stage.run(s, reel, 14, function()
					local f = s.wall
					if f.hits then
						assert((f.look.leap or 0) == 0, "it leapt")
						local to = f.middle - s.eye().Position
						if f.look.gape > 0.6 then
							least = math.min(least, to.Magnitude)
							seen += if math.deg(math.acos(s.look:Dot(to.Unit))) < 50 then 1 else 0
						end
						eyes = eyes or ((f.look.sleep or 0) < 0.05 and f.look.grin == 0 and f.look.gape == 0 and f.look.eyes > 0.4)
					end
				end)
				assert(seen > 30, "pictures in which they see its mouth: " .. seen)
				assert(eyes and least > 3, ("its eyes last %s, studs %.1f"):format(tostring(eyes), least))
				assert(s.jolts == 0 and s.hush[#s.hush] == false)
				Stage.close(s)
			end
		end)
	end)

	t.test("the rules, for its loud moments", function()
		withHead(function()
			Stage.rules("the shoulder", function(calm: boolean): (any, any)
				local s = visit(0, { calm = calm, seed = 3, walk = 8 })
				return s, function()
					return Watcher.shoulder(s.w, s.w.wallFace())
				end
			end, nil, 14)
			-- (no wall anywhere: only a breath)
			Stage.rules("the shoulder in the open", function(calm: boolean): (any, any)
				local s = visit(0, { calm = calm, hollows = { { Vector3.new(-30, FLOOR, 30), Vector3.new(30, FLOOR + 12, -30) } } })
				return s, function()
					return Watcher.shoulder(s.w, s.w.wallFace())
				end
			end, nil, 10)
			for _, how in { "stare", "shut", "hole" } do
				for _, far in { 5, 8 } do
					Stage.rules("the " .. how, function(calm: boolean): (any, any)
						local s = visit(0, { calm = calm, seed = far, at = Vector3.new(0, FLOOR, -40 + far) })
						return s, function()
							local face = s.w.wallFace()
							assert(WallFace.fit(face, s.w.cast, Vector3.new(0, -65, -37.4), Vector3.new(0, 0, -1), 6))
							local eyes = if how == "stare" then 1 else 0
							WallFace.set(face, { eyes = eyes, grin = eyes, gape = 0, gaze = Vector2.zero, pupil = 1, sleep = if how == "hole" then 0 else 0.9, hole = if how == "hole" then 1 else 0 })
							return Watcher.scream(s.w, face, how)
						end
					end, function(s: any)
						local f = s.wall
						if f and f.hits and (f.look.leap or 0) > 0 then
							assert((f.at.Position - s.eye().Position).Magnitude > 2, "too near")
						end
					end, 9)
				end
			end
		end)
	end)

	t.test("the rules, for the thread: whatever they do, and whenever it ends", function()
		withHead(function()
			for story = 0, 2 do
				for _, from in { 1, 4 } do
					Stage.rules(("the wall looks back, %d"):format(story), function(calm: boolean): (any, any)
						local s = visit(story, { calm = calm, seed = 20 + story, walk = 9 })
						return s, function()
							local reel = Watcher.begin(s.w)
							Watcher.memory.look, Watcher.memory.t = if story == 2 then 3 else from, from * 24
							reel:ends(48)
							-- (whenever the threads end the great one has been ended before them)
							reel:always(function()
								for _, l in s.louds do
									if not l.over then
										l.over = true
										Reel.stop(l.reel)
									end
								end
							end)
							return reel
						end
					end, function(s: any, time: number)
						-- to and fro through the passage, now and then a look about
						if math.abs(s.feet.Z) > 34 then
							s.look = Vector3.new(0, 0, -math.sign(s.feet.Z))
						elseif time % 7 < 0.05 then
							s.look = Vector3.new(math.sin(time), 0, if s.look.Z == 0 then -1 else math.sign(s.look.Z)).Unit
						elseif time % 7 > 1.2 and time % 7 < 1.25 then
							s.look = Vector3.new(0, 0, math.sign(s.look.Z))
						end
						s.still = time % 20 > 14
					end, 49)
				end
			end
		end)
	end)
end
