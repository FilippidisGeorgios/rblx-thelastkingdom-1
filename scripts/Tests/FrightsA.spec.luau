--!strict
--[[
	FrightsA.spec
	The faces (Shared/Fear/Frights: Watcher, EndOfPassage) and the words on the lids (Words), played in a made-up passage
	(Tests/FrightStage) with the rules that hold for every fright, and what each of them is there for. Of the face in the wall above all
	its one rule: it never stirs while they look at it.

	Location: TestService.Tests.FrightsA.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fear = ReplicatedStorage.Shared.Fear
local Frights = Fear.Frights
local Stage = require(script.Parent.FrightStage)
local Reel = require(Fear.Reel)
local WallFace = require(Fear.WallFace)

local EndOfPassage = require(Frights.EndOfPassage) :: any
local Watcher = require(Frights.Watcher) :: any
local Words = require(Frights.Words) :: any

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

-- THE FACE AT THE END. A crossing of two ways, each of them 40 studs to either side, and black at its ends.
local ENDS: { { any } } = { { 0, -65, -40, "N" }, { 0, -65, 40, "S" }, { 40, -65, 0, "W" }, { -40, -65, 0, "E" } }
local function crossing(seen: number, options: any?): any
	local o = table.clone(options or {})
	o.seen = seen
	o.rows = { Walls = ENDS }
	o.hollows = { { Vector3.new(-4, FLOOR, 40), Vector3.new(4, FLOOR + 9.6, -40) }, { Vector3.new(-40, FLOOR, 4), Vector3.new(40, FLOOR + 9.6, -4) } }
	return Stage.new(o)
end

-- What of it is to be seen: its eyes, its teeth, and how far off it stands. (Nil: nothing.)
local function shown(s: any): (boolean, number, number)
	local far = s.farFace
	if not (far and far.shown) then
		return false, 0, math.huge
	end
	local eyes, teeth = false, 0
	for _, f in far.gui:GetChildren() do
		if f:IsA("GuiObject") and f.Visible then
			eyes = eyes or f.Name == "eye"
			teeth += if f.Name == "tooth" then 1 else 0
		end
	end
	return eyes, teeth, (far.part.Position - s.eye().Position).Magnitude
end

-- THE LIDS. One stands across the passage, six studs before them; `TO`: they look at it, `FROM`: it is at their back.
local TO, FROM = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)
local function lid(text: string, options: any?, far: number?): (any, any)
	local s = Stage.new(options)
	local at = Vector3.new(0, -66, -(far or 6))
	local plate = Stage.put(s, "Words.Words", CFrame.lookAt(at, at + FROM) * CFrame.Angles(math.rad(9), 0, 0), Vector3.new(1.9, 2.6, 0.06))
	local gui = Instance.new("SurfaceGui")
	gui.Parent = plate
	local label = Instance.new("TextLabel")
	label.Text, label.TextTransparency, label.Size = text, 0.1, UDim2.fromScale(1, 1)
	label.Parent = gui
	return s, label
end

-- They read it for a second and look away, and are asked for a place as in the game, five times a second.
local function readThenAway(s: any): any
	local spot, askAt = nil :: any, 0
	Stage.run(s, nil, 1.8, function(_, time)
		s.look = if time < 1 then TO else FROM
		if time >= askAt and not spot then
			askAt += 0.2
			spot = Words.spot(s.w)
			assert(time > 1 or not spot, "while they are reading it")
		end
	end)
	return spot
end

-- So much is cut into the wood: studs of strokes (the dust does not count).
local function cutIn(s: any): number
	local long = 0
	for _, m in s.root:GetChildren() do
		if m.Name == "Chalk" then
			for _, p in m:GetChildren() do
				long += if p.Position.Y > -200 and p.Size.Y > 0.055 then p.Size.Y else 0
			end
		end
	end
	return long
end

local function says(): string
	return table.concat(Words.says, " ")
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

	t.test("the third time: the hands that go by tear the wall beside them, run on ahead, and nothing of it stays", function()
		withHead(function()
			local s = visit(2, { seed = 9 })
			local reel = Watcher.begin(s.w)
			local from, start, way = nil :: number?, Vector3.zero, Vector3.zero
			local front, early, most, behind, plates, later = -math.huge, 0, 0, math.huge, 0, nil :: number?
			Stage.run(s, reel, 200, function(_, time)
				if not from then
					if before(s, 6) then
						look(s, if time % 6 < 2 then 0 else 150)
					end
					if s.said.ScratchOne then
						-- (the way along the wall, on the side they look to)
						from, start, way = time, s.eye().Position, Vector3.new(0, 0, math.sign(s.look.Z))
					end
					return
				end
				local since = time - (from :: number)
				if since > 3.5 then
					-- they are at the other end of the passage
					s.feet = Vector3.new(0, FLOOR, if start.Z < 0 then 38 else -38)
					later = if since > 4 then later or cutIn(s) else nil
					return
				end
				local now, much = -math.huge, 0
				for _, m in s.root:GetChildren() do
					for _, p in if m.Name == "Chalk" then m:GetChildren() else {} do
						if p.Position.Y > -200 then
							local x = (p.Position - start):Dot(way)
							now, behind, much = math.max(now, x), math.min(behind, x), much + 1
							assert(math.abs(math.abs(p.Position.X) - 4) < 0.1, "a furrow that is not in the wall")
						end
					end
				end
				assert(now >= front, "it went back")
				front, most, plates = now, math.max(most, cutIn(s)), math.max(plates, much)
				early = if since < 0.45 then most else early
			end)
			assert(early > 3 and most > early * 2 and most > 40, ("it tears on and on: %.1f, then %.1f studs"):format(early, most))
			assert(behind < -2 and front > 10, ("from behind them to far ahead: %.1f to %.1f"):format(behind, front))
			assert(plates < 130, plates .. " plates")
			assert(later == 0, "they are far off, and it is still there")
			Stage.close(s)

			-- the thread is broken off while they run
			s = visit(2, { seed = 9 })
			reel = Watcher.begin(s.w)
			Watcher.memory.look, Watcher.memory.t = 4, 97
			local torn = 0
			Stage.run(s, reel, 60, function(_, time)
				if s.said.ScratchOne then
					torn = math.max(torn, cutIn(s))
					if torn > 10 then
						Reel.stop(reel)
					end
				elseif before(s, 6) then
					look(s, if time % 6 < 2 then 0 else 150)
				end
			end)
			assert(torn > 10 and cutIn(s) == 0, ("broken off: %.1f studs, then %.1f"):format(torn, cutIn(s)))
			assert(s.hush[#s.hush] == false, "broken off, and the sounds are still away")
			Stage.close(s)

			-- nothing beside them that nails could run along: then it is only heard
			s = visit(2, { seed = 9 })
			reel = Watcher.begin(s.w)
			Watcher.memory.look, Watcher.memory.t = 4, 97
			local cast, cut = s.w.cast, 0
			Stage.run(s, reel, 60, function(_, time)
				if before(s, 6) and not s.said.ScratchOne then
					look(s, if time % 6 < 2 then 0 else 150)
				end
				s.w.cast = if s.hush[#s.hush] == true then function()
					return nil
				end else cast
				cut = math.max(cut, cutIn(s))
			end)
			assert(s.said.ScratchOne and s.said.Breath, "nothing was heard")
			assert(cut == 0, "it tore the air")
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

	--======================================================================
	-- END OF PASSAGE
	--======================================================================
	t.test("the face at the end: only where a long way lies free before them, and has for half a second", function()
		local cases: { { any } } = {
			{ "a long way", true, {} },
			{ "they look aside", false, { look = Vector3.new(-1, 0, -1) } },
			{ "its end is too near", false, { at = Vector3.new(0, FLOOR, -12) } },
			{ "something stands in it", false, { solids = { { Vector3.new(-1, FLOOR, -20), Vector3.new(1, FLOOR + 8, -21) } } } },
			{ "a friend stands in it", false, { friend = Vector3.new(0.5, FLOOR, -22) } },
		}
		for _, case in cases do
			local name, may, options = case[1], case[2], case[3]
			local s = crossing(0, options)
			s.others = if options.friend then { options.friend } else {}
			local found, first = nil :: any, 0
			Stage.run(s, nil, 1.2, function(_, time)
				if not found and math.floor(time * 60 + 0.5) % 12 == 0 then
					found = EndOfPassage.spot(s.w)
					first = time
				end
			end)
			assert((found ~= nil) == may, name)
			if may then
				assert(first >= 0.5 and found.at.Z == -40 and found.key == "wall1", ("at once, or elsewhere: %.1f %s"):format(first, found.key))
			else
				assert(EndOfPassage.begin(s.w) == nil and not (s.farFace and s.farFace.shown) and #s.hush == 0, name .. ": it did something all the same")
			end
			Stage.close(s)
		end
	end)

	t.test("the face at the end, the first time: it waits, and shuts its eyes before anybody can come to it", function()
		local s = crossing(0, { walk = 9 })
		local reel = EndOfPassage.begin(s.w)
		local eyesFirst, grin, nearest, shutAt = nil :: boolean?, 0, math.huge, 0
		local long = Stage.run(s, reel, 20, function(_, time)
			local eyes, teeth, far = shown(s)
			if eyes and eyesFirst == nil then
				eyesFirst = teeth == 0 -- (the eyes come before the grin)
			end
			grin = math.max(grin, teeth)
			if eyes then
				nearest = math.min(nearest, far)
			elseif time > 1 and shutAt == 0 then
				shutAt = time
				assert(teeth > 10, "its teeth are there longer than its eyes")
			elseif shutAt > 0 and time > shutAt + 0.7 then
				assert(teeth == 0, "it is still there")
			end
			-- (they go on to the wall, and stand before it)
			if s.feet.Z < -32 then
				s.walk = 0
			end
		end)
		assert(eyesFirst and grin > 20 and nearest > 17 and nearest < 21, ("grin %d, nearest %.1f"):format(grin, nearest))
		assert(s.said.Scratch and s.said.Scratch.where == Vector3.new(0, -65, -40) and s.crumbs > 0, "and nothing in the wall")
		assert(s.hush[1] == true and s.hush[#s.hush] == false and long < 9)
		Stage.close(s)

		-- whoever looks away and back: nobody
		s = crossing(0)
		reel = EndOfPassage.begin(s.w)
		Stage.run(s, reel, 12, function(_, time)
			s.look = if time > 2 and time < 3 then Vector3.zAxis else -Vector3.zAxis
			assert(time < 2.9 or not s.farFace.shown, "it is there again")
		end)
		assert(s.said.ScratchOne, "and nothing at their back")
		Stage.close(s)

		-- whoever only stands and looks: its mouth goes down, and it is gone after eight seconds
		s = crossing(0)
		reel = EndOfPassage.begin(s.w)
		local eighth = false
		Stage.run(s, reel, 15, function(_, time)
			local eyes = shown(s)
			eighth = eighth or (eyes and time > 7.5)
			assert(time < 8.8 or not s.farFace.shown, "it stays")
		end)
		assert(eighth)
		Stage.close(s)
	end)

	t.test("the face at the end, the second time: nearer each time the flame sinks, and at their eyes only in the black", function()
		for _, calm in { false, true } do
			local s = crossing(1, { calm = calm })
			local reel = EndOfPassage.begin(s.w)
			local steps: { number } = {} -- how far it stood, each time it had come nearer
			local inBlack = math.huge
			local long = Stage.run(s, reel, 20, function()
				local eyes, _, far = shown(s)
				if eyes and s.w.dark.share() > 0.2 then
					assert(far > 13.5, ("%.1f studs, and the flame burns"):format(far))
				end
				if eyes and far < 13.5 then
					inBlack = math.min(inBlack, far)
				elseif eyes and (#steps == 0 or far < steps[#steps] - 1) then
					table.insert(steps, far)
				end
			end)
			assert(#steps == 3 and steps[1] > 38 and steps[2] < 29 and steps[3] < 20, table.concat(steps, " "))
			assert(s.said.BreathIn and s.dims == 3 and #s.refused == 0, ("%s, %d, %s"):format(tostring(s.said.BreathIn), s.dims, table.concat(s.refused, "; ")))
			if calm then
				assert(inBlack == math.huge, "with less motion it does not come")
			else
				assert(inBlack > 5 and inBlack < 6, ("%.1f"):format(inBlack))
			end
			assert(long < 13.5 and not s.farFace.shown, ("%.1f"):format(long))
			Stage.close(s)
		end
	end)

	t.test("the face at the end, the third time: it is afraid of what stands behind them", function()
		for _, turns in { false, true } do
			local s = crossing(2, { walk = 9 })
			local reel = EndOfPassage.begin(s.w)
			local goneAt = 0
			Stage.run(s, reel, 14, function(_, time)
				s.walk = if time < 1.5 then 9 else 0
				if turns and time > 2.6 then
					s.look = Vector3.zAxis
				end
				local eyes, _, far = shown(s)
				if eyes then
					assert(far > 23, ("they come nearer to it: %.1f"):format(far))
				elseif time > 0.5 and goneAt == 0 then
					goneAt = time
				end
			end)
			assert(if turns then goneAt > 2.6 and goneAt < 3.3 else goneAt > 4.3 and goneAt < 4.7, ("gone at %.1f"):format(goneAt))
			local step, breath = s.said.BareStep, s.said.Breath
			assert(step and breath and breath.where == "behind" and breath.t > step.t, "and now nobody is behind them")
			assert((step.where - s.feet):Dot(s.look) < -2.5, "the foot is not at their back")
			assert(not s.farFace.shown and s.hush[#s.hush] == false)
			Stage.close(s)
		end
	end)

	t.test("the face at the end, the fourth time: down whichever way they turn, and nearer", function()
		local s = crossing(3)
		local reel = EndOfPassage.begin(s.w)
		local WAYS = { -Vector3.zAxis, Vector3.xAxis, Vector3.zAxis, -Vector3.xAxis }
		local far: { number } = {}
		local long = Stage.run(s, reel, 20, function(_, time)
			local n = math.min(4, 1 + time // 1.6)
			s.look = WAYS[n]
			local eyes, _, studs = shown(s)
			if eyes and time % 1.6 > 1 and n > #far then
				assert(((s.farFace.part.Position - s.eye().Position).Unit - WAYS[n]).Magnitude < 0.05, "it is not where they look")
				far[n] = studs
			end
		end)
		assert(#far == 4 and far[2] < far[1] and far[3] < far[2] and far[4] < far[3] and far[4] > 20, table.concat(far, " "))
		assert(s.said.Breath and (s.said.Breath.where == "left" or s.said.Breath.where == "right"), "and at last at their ear")
		assert(long < 9 and not s.farFace.shown)
		Stage.close(s)

		-- whoever only looks to it again: nothing
		s = crossing(3)
		reel = EndOfPassage.begin(s.w)
		Stage.run(s, reel, 12, function(_, time)
			s.look = if time > 1.5 and time < 1.9 then (Vector3.zAxis + Vector3.xAxis * 1.2).Unit else -Vector3.zAxis
			assert(time < 2 or not s.farFace.shown, "it is there again")
		end)
		Stage.close(s)
	end)

	t.test("the rules, for the face at the end: whatever they do", function()
		local ways: { { any } } = {
			{ "standing", function() end },
			{ "going to it", function(s: any)
				s.walk = 14
			end },
			{ "looking about", function(s: any, time: number)
				local a = time // 1.7 * 1.6
				s.look = Vector3.new(math.sin(a), 0, -math.cos(a))
			end },
			{ "with a friend", function(s: any, time: number)
				s.others = { Vector3.new(0, FLOOR, if time > 1.4 then -9 else 6) }
			end },
		}
		for seen = 0, 3 do
			for i, way in ways do
				Stage.rules(("the face at the end, %d, %s"):format(seen, way[1]), function(calm: boolean): (any, any)
					local s = crossing(seen, { calm = calm, seed = 5 * seen + i })
					return s, function()
						return EndOfPassage.begin(s.w)
					end
				end, way[2], 20)
			end
		end
	end)

	--======================================================================
	-- WORDS
	--======================================================================
	t.test("the words: he writes on while nobody looks, stops when they do, and then his nails go down the wood", function()
		local s, label = lid("HELP M-")
		local spot = readThenAway(s)
		assert(spot and spot.lid.label == label, "it is not the lid they have read")
		local reel = Words.begin(s.w, spot)
		local before, caught, still, after = 0, 0, 0, 0
		local long = Stage.run(s, reel, 20, function(_, time)
			s.look = if time > 1.5 and time < 7 then TO else FROM
			if time < 1.5 then
				before = cutIn(s)
				assert(time < 0.2 or (says() == "HELP ME HELP ME HELP ME" and label.TextTransparency < 0.5), "the old words, and what he goes on with")
			elseif time < 1.6 then
				caught = cutIn(s)
			elseif time < 2.5 then
				still = cutIn(s)
				assert(math.abs(still - caught) < 1e-3, "it was still being cut before their eyes")
			elseif time < 6.9 then
				after = cutIn(s)
			end
		end)
		assert(before > 3 and before < 40 and caught > 3, ("cut while unseen: %.1f, %.1f"):format(before, caught))
		assert(after > still + 12, ("no nails went down the wood: %.1f, %.1f"):format(still, after))
		assert(s.said.Scratch and s.said.KnockDull and s.said.KnockDull.t > s.said.Scratch.t, "and he falls")
		assert(long > 7 and long < 8.5, ("over when nobody looks any more: %.1f"):format(long))
		assert(label.Size == UDim2.fromScale(1, 1) and math.abs(label.TextTransparency - 0.1) < 1e-3 and cutIn(s) == 0, "the old words are not back")
		assert(s.dims == 0, "and the flame has nothing to do with it")
		Stage.close(s)
	end)

	t.test("the words: whoever never looks round hears it to the end", function()
		local s = lid("HE HEARS")
		local reel = Words.begin(s.w, readThenAway(s))
		local most = 0
		local long = Stage.run(s, reel, 30, function()
			s.look = FROM
			most = math.max(most, cutIn(s))
		end)
		assert(most > 30 and s.said.Scratch and s.said.KnockDull, "he was not dragged away")
		assert(long < 16, ("%.1f"):format(long))
		Stage.close(s)
	end)

	t.test("the words, the second time: behind you. And still behind you", function()
		for _, stares in { false, true } do
			local s, label = lid("SHH", { seen = 1 })
			local spot = readThenAway(s)
			local from = s.t
			local reel = Words.begin(s.w, spot)
			local first, second, then_ = "", "", nil :: number?
			local long = Stage.run(s, reel, 30, function(_, time)
				s.look = if time < 1 or (not stares and time > 2 and time < 3.8) or time > 9 then FROM else TO
				if time > 0.5 and time < 1.9 then
					first = says()
					assert(label.TextTransparency == 1 and cutIn(s) > 10, "the old words are gone")
				elseif time > 3.9 and time < 8.9 and #Words.says > 0 then
					second = says()
				end
				then_ = then_ or (if s.said.Breath then cutIn(s) else nil)
			end)
			assert(then_ and then_ > 20, "it breathes before it is written")
			assert(first == "BEHIND YOU" and second == "BEHIND YOU STILL", first .. " / " .. second)
			local breath = s.said.Breath
			assert(breath and breath.where == "behind" and s.dims >= 1, "nobody stands behind them")
			assert(stares or (breath.t - from > 4.2 and breath.t - from < 5), ("as soon as they have read it: %.1f"):format(breath.t - from))
			assert(long < 11 and label.TextTransparency < 0.5, "over, and the old words are back")
			Stage.close(s)
		end
	end)

	t.test("the words: of the friend beside them, and only when there is one", function()
		for _, far in { 5, 40 } do
			local s = lid("STAND STILL", { seen = 1 })
			s.others = { Vector3.new(2, FLOOR, far) }
			local reel = Words.begin(s.w, readThenAway(s))
			local first, second = "", ""
			Stage.run(s, reel, 30, function(_, time)
				s.look = if time < 1 or (time > 2 and time < 3.8) or time > 7 then FROM else TO
				if time > 1 and time < 1.9 then
					first = says()
				elseif time > 4 and time < 6 then
					second = says()
				end
			end)
			if far < 14 then
				assert(first == "THAT IS NOT YOUR FRIEND" and second == "DO NOT TELL IT", first .. " / " .. second)
			else
				assert(first == "BEHIND YOU", first)
			end
			Stage.close(s)
		end
	end)

	t.test("the words, the third time: do not turn round. For those who turn round, and for those who do not", function()
		for _, turns in { true, false } do
			local s, label = lid("HELP M-", { seen = 2 })
			local reel = Words.begin(s.w, readThenAway(s))
			local last, looked, later = 0, "", ""
			local long = Stage.run(s, reel, 40, function(_, time)
				-- (at three seconds a glance aside: he waits)
				s.look = if time < 1 or (time > 3 and time < 3.5) or (turns and time > 9 and time < 10.5) or time > 24 then FROM else TO
				local now = cutIn(s)
				if time < 1 then
					assert(time < 0.1 or (label.TextTransparency == 1 and now == 0), "the lid is not bare")
				elseif time > 3.1 and time < 3.5 then
					assert(now == last, "he writes on while nobody looks")
				elseif time < 8.9 then
					assert(now > last - 0.2, "something went away again")
					looked = says()
				elseif time > 10.6 and time < 23 and #Words.says > 0 then
					later = says()
				end
				last = now
			end)
			assert(looked == "DO NOT TURN ROUND", looked)
			if turns then
				assert(later == "IT SAW YOU" and s.said.BlowSoft and s.rumbles > 0, later)
			else
				assert(later == "DO NOT TURN ROUND GOOD" or later == "GOOD", later)
				assert(s.said.BreathIn and s.said.BreathIn.where == "behind", "nobody draws breath")
				local ears: { [string]: boolean } = {}
				for _, one in s.all do
					if one.name == "Breath" then
						ears[one.where] = true
					end
				end
				assert(ears.left and ears.right and not s.said.BlowSoft, "at the one ear, and at the other")
			end
			assert(long < 26 and label.TextTransparency < 0.5, ("%.1f"):format(long))
			Stage.close(s)
		end
	end)

	t.test("the words, the third time: whoever turns round is seen, if it is black there: eyes that find them, and shut", function()
		-- a long way behind them; the same with less motion; only a glance; a wall there; a friend there
		for _, who in { "far", "softly", "glance", "wall", "friend" } do
			local s = lid("HELP M-", {
				seen = 2,
				calm = who == "softly",
				hollows = if who == "wall" then { { Vector3.new(-4, FLOOR, 15), Vector3.new(4, FLOOR + 9.6, -40) } } else nil,
			})
			s.others = if who == "friend" then { Vector3.new(1, FLOOR, 9) } else {}
			local spot = readThenAway(s)
			local begun = s.t
			local reel = Words.begin(s.w, spot)
			local opens, shuts = nil :: number?, nil :: number?
			local later = ""
			Stage.run(s, reel, 40, function(_, time)
				s.look = if time < 1 or (time > 9 and time < (if who == "glance" then 9.7 else 13)) then FROM else TO
				local eyes, teeth, studs = shown(s)
				if eyes or teeth > 0 then
					assert(time > 9 and time < 12 and studs > 20 and studs < 25, ("%s: at %.1f, %.1f studs off"):format(who, time, studs))
					assert(not shuts, "it is there again")
					opens = opens or time
				elseif opens then
					shuts = shuts or time
				end
				if time > 13.2 and #Words.says > 0 then
					later = says()
				end
			end)
			assert(who == "glance" or later == "IT SAW YOU", who .. ": " .. later)
			local nail = math.huge -- the first one at the lid after they have turned round
			for _, one in s.all do
				if one.name == "ScratchOne" and one.t - begun > 9 then
					nail = math.min(nail, one.t - begun)
				end
			end
			if who == "wall" or who == "friend" then
				assert(not opens, who .. ": it may not be seen there")
				assert(nail > 11 and nail < 12, ("%s: the lid is scratched at %.1f"):format(who, nail))
			else
				assert(opens and shuts and opens < 9.6, who .. ": there is nobody")
				local there = (shuts :: number) - (opens :: number)
				local least, most = if who == "glance" then 0.1 else 1.3, if who == "glance" then 0.7 elseif who == "softly" then 3 else 1.8
				assert(there > least and there < most, ("%s: there for %.2f s"):format(who, there))
				assert(nail > (shuts :: number) + 0.3, "the nails wait until it is gone")
			end
			Stage.close(s)
		end
	end)

	t.test("the words, the fourth time: you came back. Why", function()
		local s, label = lid("DO NOT RU-", { seen = 3 })
		local reel = Words.begin(s.w, readThenAway(s))
		local first, second = "", ""
		local long = Stage.run(s, reel, 30, function(_, time)
			s.look = if time < 1 or (time > 2.5 and time < 5) or time > 7.5 then FROM else TO
			if time > 1 and time < 2.5 then
				first = tostring(cutIn(s) > 15) .. " " .. table.concat(Words.says, " ", 1, 3)
			elseif time > 5.5 and time < 7 then
				second = says()
			end
		end)
		assert(first == "true YOU CAME BACK" and second == "YOU CAME BACK WHY", first .. " / " .. second)
		assert(s.said.Breath and typeof(s.said.Breath.where) == "Vector3", "the sigh comes out of the wood")
		assert(long < 9 and label.TextTransparency < 0.5, ("%.1f"):format(long))
		Stage.close(s)
	end)

	t.test("the words: only at a lid they have read, only at their back, and one they walk toward from the third time on", function()
		-- nothing there
		local s = Stage.new({ seen = 2 })
		local many = #s.root:GetDescendants()
		assert(Words.spot(s.w) == nil and Words.begin(s.w) == nil and #s.root:GetDescendants() == many, "a place without lids")
		Stage.close(s)
		-- not read: they stand with their backs to it, or behind it
		for _, at in { Vector3.new(0, FLOOR, 0), Vector3.new(0, FLOOR, -11) } do
			s = lid("SHH", { seen = 1, at = at })
			Stage.run(s, nil, 3, function(_, time)
				s.look = if at.Z < -1 and time < 1.5 then FROM else if at.Z < -1 then TO else FROM
				assert(Words.spot(s.w) == nil, "they have not read it")
			end)
			Stage.close(s)
		end
		-- read, and forgotten
		s = lid("SHH")
		Stage.run(s, nil, 14, function(_, time)
			s.look = if time < 1 then TO else FROM
			assert(time < 11 or Words.spot(s.w) == nil, "too late")
			if time < 1 then
				Words.spot(s.w)
			end
		end)
		Stage.close(s)
		-- what they have read in one visit they have not read in the next
		s = lid("SHH", { seen = 2, walk = 9 }, 19)
		s.feet = Vector3.new(0, FLOOR, -13)
		for _ = 1, 4 do
			Words.spot(s.w)
		end
		s.feet = Vector3.new(0, FLOOR, 0)
		assert(Words.spot(s.w) == nil, "they have read this one")
		s.w.visit += 1
		assert(Words.spot(s.w) ~= nil, "in another visit it is new")
		Stage.close(s)
		-- out of the dark, straight ahead
		for seen = 0, 3 do
			s = lid("SHH", { seen = seen, walk = 9 }, 19)
			local spot = Words.spot(s.w)
			assert((spot ~= nil) == (seen >= 2), ("seen %d"):format(seen))
			if spot then
				assert(spot.ahead)
				local reel = Words.begin(s.w, spot)
				Stage.run(s, reel, 1, function()
					assert(s.said.ScratchOne == nil, "nobody calls them: they are coming")
				end)
				assert(says() == if seen == 2 then "" else "YOU CAME BACK", says())
				Reel.stop(reel)
				assert(cutIn(s) == 0 and says() == "")
			end
			Stage.close(s)
		end
	end)

	t.test("the rules, for the words: whatever they do", function()
		local ways: { { any } } = {
			{ "to and fro", function(s: any, time: number)
				s.look = if time % 3.2 < 1.4 then FROM else TO
			end },
			{ "staring", function(s: any, time: number)
				s.look = if time < 0.6 then FROM else TO
			end },
			{ "gone", function(s: any)
				s.look = FROM
			end },
		}
		for seen = 0, 3 do
			for i, way in ways do
				Stage.rules(("the words, %d, %s"):format(seen, way[1]), function(calm: boolean): (any, any)
					local s = lid(if i == 1 then "HELP M-" else "DO NOT RU-", { seen = seen, calm = calm, look = FROM, seed = 3 * seen + i })
					s.others = if i == 2 then { Vector3.new(1, FLOOR, 3) } else {}
					return s, function()
						return Words.begin(s.w)
					end
				end, way[2], 32)
			end
		end
	end)
end
