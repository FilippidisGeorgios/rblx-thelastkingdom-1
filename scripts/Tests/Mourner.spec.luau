--!strict
-- Specs for the brain of the seven women of the Weeping Rows (Domain/MournerBrain): what they notice, how they run, what ends it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MournerBrain = require(ServerScriptService.Server.Domain.MournerBrain)
local Rows = require(ReplicatedStorage.Config.Rows)

local V = Vector3.new

-- a small stage: a brain, a clock, one person or more, and a list of everything that has happened
local function stage(people: { any }?): any
	local s: any = { now = 100, shut = {}, people = people or {}, log = {} }
	for _, d in Rows.Doors do
		s.shut[d.id] = false
	end
	s.brain = MournerBrain.new(Rows, function()
		return 0.5
	end)
	-- (nobody gets up to walk by herself in here, unless a case wants it)
	s.brain.nextWalk = math.huge
	s.brain.shown = true
	function s.run(seconds: number, each: ((number) -> ())?)
		local t = 0
		while t < seconds do
			t += 0.1
			s.now += 0.1
			if each then
				each(t)
			end
			for _, e in s.brain:step(s.now, 0.1, { people = s.people, shut = s.shut }) do
				table.insert(s.log, { kind = e.kind, who = e.who, at = e.at, id = e.id, door = e.door, t = s.now })
			end
		end
	end
	function s.saw(kind: string, who: string): any
		for _, e in s.log do
			if e.kind == kind and e.who == who then
				return e
			end
		end
		return nil
	end
	function s.woman(id: string): any
		return s.brain.byId[id]
	end
	return s
end

local function person(x: number, z: number, more: any?): any
	local p: any = { id = "P", at = V(x, 5, z), speed = 0, light = false, free = true, stood = 0 }
	for k, v in (more or {}) :: { [string]: any } do
		p[k] = v
	end
	return p
end

return function(t: any)
	t.test("whoever goes by dark and crouched, three steps from her, is not noticed", function()
		local p = person(100, -1529.6, { speed = 8 })
		local s = stage({ p })
		s.run(4, function(at)
			p.at = V(102 - at * 4, 5, -1531)
		end)
		assert(s.woman("joan").doing == "weep", "she " .. s.woman("joan").doing)
	end)

	t.test("an open lantern far off: first she is still, and then she gets up", function()
		local s = stage({ person(76, -1531, { light = true }) })
		s.run(3)
		local hush, wake = s.saw("hush", "joan"), s.saw("wake", "joan")
		assert(hush and wake, "she saw nothing")
		assert(wake.t - hush.t >= 0.6, ("only %.1f s of warning"):format(wake.t - hush.t))
		assert(wake.t - 100 <= 1.6, ("it took her %.1f s"):format(wake.t - 100))
	end)

	t.test("a lantern that is covered in time: she weeps again", function()
		local p = person(76, -1531, { light = true })
		local s = stage({ p })
		s.run(0.7)
		assert(s.saw("hush", "joan"), "she did not stop")
		p.light = false
		s.run(4)
		assert(not s.saw("wake", "joan"), "she got up")
		assert(s.saw("weep", "joan"), "she does not weep again")
		assert(s.woman("joan").attention < 0.05, "she still listens")
	end)

	t.test("no light through a wall, and none through a shut door", function()
		local s = stage({ person(95, -1548, { light = true }) }) -- in Joan's house, behind the wall she leans on
		s.run(3)
		assert(not s.saw("wake", "joan"), "she saw it through the wall")
		local a = stage({ person(134.6 - 6, -1677, { light = true }) }) -- in Rose's house, straight behind its door
		a.woman("rose").at = V(146, 2, -1677)
		a.shut.rose_front = true
		a.run(3)
		assert(not a.saw("wake", "rose"), "she saw it through the door")
		a.shut.rose_front = false
		a.run(3)
		assert(a.saw("wake", "rose"), "she does not see it through the open door")
	end)

	t.test("quick feet wake her in a second, slow ones give you time, and she is never woken by them through two houses", function()
		local fast = stage({ person(110, -1529, { speed = 23 }) })
		fast.run(1.3)
		assert(fast.saw("wake", "joan"), "running past her does not wake her")
		local slow = stage({ person(103, -1529, { speed = 15 }) })
		slow.run(1.4)
		assert(slow.saw("hush", "joan") and not slow.saw("wake", "joan"), "walking near her")
		slow.run(1.4)
		assert(slow.saw("wake", "joan"), "walking near her for so long does not wake her")
		local far = stage({ person(100, -1588, { speed = 23 }) }) -- in the yard behind the house
		far.run(3)
		assert(not far.saw("wake", "joan"), "she heard him through the house")
	end)

	t.test("touching her is enough", function()
		local s = stage({ person(95.8, -1533.6) })
		s.run(0.2)
		assert(s.saw("wake", "joan"), "he sits in her lap and she weeps on")
	end)

	t.test("she runs after the one who woke her, and takes him; a walker cannot get away from her, a runner can for a while", function()
		local p = person(80, -1530, { light = true, speed = 16 })
		local s = stage({ p })
		s.run(8, function()
			local doing = s.woman("joan").doing
			if doing == "rise" or doing == "run" then
				p.at = V(math.max(p.at.X - 1.6, 15), 5, -1530)
			end
		end)
		local take = s.saw("take", "joan")
		assert(take and take.id == "P", "she did not get him")
		local q = person(80, -1530, { light = true, speed = 24 })
		local r = stage({ q })
		r.run(4.5, function()
			if r.woman("joan").doing == "run" or r.woman("joan").doing == "rise" then
				if q.at.X > 20 then
					q.at = V(q.at.X - 2.4, 5, -1530.5)
				else
					q.at = V(20, 5, q.at.Z - 2.4)
				end
			end
		end)
		assert(not r.saw("take", "joan"), "she got a runner in the first seconds")
	end)

	t.test("a door shut in her face: she beats on it, and sits down before it", function()
		local p = person(99, -1545, { light = true })
		local s = stage({ p })
		s.brain:noise(s.now, V(99, 3, -1536.5), "Slam", "P")
		s.brain:noise(s.now, V(99, 3, -1536.5), "Slam", "P")
		s.run(0.2)
		assert(s.saw("wake", "joan"), "two slammed doors do not wake her")
		p.light = false
		s.shut.joan_front, s.shut.joan_back = true, true
		s.run(3)
		local knock = s.saw("knock", "joan")
		assert(knock and knock.door == "joan_front", "she does not beat on the door")
		assert(not s.saw("take", "joan"), "she took him through a shut door")
		s.run(6)
		assert(s.woman("joan").doing == "weep", "she " .. s.woman("joan").doing)
		assert(math.abs(s.woman("joan").at.Z + 1534.3) < 1.2, ("she sits at %.1f"):format(s.woman("joan").at.Z))
		assert(s.woman("joan").seat.pose == "bowed", "she sits " .. s.woman("joan").seat.pose)
	end)

	t.test("he is dark and still round the corner: she loses him, looks about her and goes down", function()
		local p = person(80, -1530, { light = true })
		local s = stage({ p })
		s.run(2.5)
		assert(s.saw("run", "joan"), "she does not run")
		p.light, p.at = false, V(16, 5, -1570)
		s.run(14)
		assert(s.saw("lost", "joan"), "she never loses him")
		assert(not s.saw("take", "joan"), "she found him in the dark")
		assert(s.woman("joan").doing == "weep", "she " .. s.woman("joan").doing)
		assert(s.woman("joan").dull > s.now - 12, "she is as sharp as before")
	end)

	t.test("a candle in her window brings her home, from her seat and from the chase", function()
		local s = stage({ person(100, -1580) })
		s.shut.joan_front, s.shut.joan_back = true, true
		assert(s.brain:light("joan"), "it is nobody's")
		s.run(12, function()
			local e = s.saw("open", "joan")
			if e then
				s.shut[e.door] = false
			end
		end)
		assert(s.saw("open", "joan"), "she did not open her door")
		assert(s.saw("in", "joan"), "she did not come home")
		assert(s.saw("shut", "joan"), "she leaves her door open")
		local chair = Rows.chair("joan") :: Vector3
		assert((s.woman("joan").at - chair).Magnitude < 0.1, "she does not sit at her table")

		local p = person(60, -1530, { light = true, speed = 16 })
		local c = stage({ p })
		c.woman("joan").at = V(80, 2, -1530)
		c.run(1.6)
		c.brain:light("joan")
		c.run(20, function()
			p.at = c.woman("joan").at + V(0, 3, 0)
		end)
		assert(not c.saw("take", "joan"), "she takes somebody on her way home")
		assert(c.saw("in", "joan"), "she did not come home from the chase")
	end)

	t.test("the gate wakes every one that still sits outside, and not one that is at home", function()
		local s = stage({ person(152, -1690, { speed = 24 }) })
		s.brain:light("rose")
		s.run(14)
		assert(s.saw("in", "rose"), "Rose is not home")
		local n = s.brain:wakeAll(s.now)
		assert(n == 6, "woken: " .. n)
		s.run(3)
		assert(s.woman("agnes").doing == "run", "Agnes " .. s.woman("agnes").doing)
		assert(s.woman("rose").doing == "inside", "Rose " .. s.woman("rose").doing)
	end)

	t.test("they come as far as the gate, stand there, and go down", function()
		local s = stage({ person(152, -1740, { speed = 0 }) })
		s.brain:wakeAll(s.now)
		s.run(16)
		assert(s.saw("gate", "agnes") and s.saw("gate", "rose"), "they are not at the gate")
		for _, w in s.brain.women do
			assert(w.at.Z >= Rows.Gate.Z - 0.1, w.id .. " went through")
		end
		s.run(30)
		assert(s.woman("rose").doing == "weep", "Rose " .. s.woman("rose").doing)
		assert(not s.saw("take", "rose"), "she reached through the gate")
	end)

	t.test("the first showing: to the window, the candle out, and down under it", function()
		local s = stage({ person(-150, -1564) })
		s.brain.shown = false
		assert(s.brain:show(s.now), "no showing")
		assert(not s.brain:show(s.now), "twice")
		s.run(9)
		for _, kind in { "shutter", "wake", "there", "blown", "sit", "weep" } do
			assert(s.saw(kind, "anne"), "no " .. kind)
		end
		local there = s.saw("there", "anne").t - s.saw("shutter", "anne").t
		assert(there > 3 and there < 4.4, ("she is there after %.1f s"):format(there))
		assert(s.brain.shown, "it never ends")
		assert((s.woman("anne").at - V(-95.5, 2, -1568.7)).Magnitude < 0.3, "she does not sit under her window")
	end)

	t.test("now and then one of them gets up and goes to her other seat, only one, and weeps on her way", function()
		local s = stage({})
		s.brain.nextWalk = -1
		s.run(75)
		local walks = 0
		for _, e in s.log do
			walks += if e.kind == "walk" then 1 else 0
		end
		assert(walks == 1, "walks: " .. walks)
		local there = false
		for _, w in s.brain.women do
			there = there or w.number == 2
		end
		assert(there, "nobody sits on her other seat")
	end)

	t.test("whoever only stands there: one of them comes and sits down by him", function()
		local p = person(125, -1552, { stood = 60 })
		local s = stage({ p })
		s.brain.nextWalk = s.now + 5
		s.run(40)
		local least = math.huge
		for _, w in s.brain.women do
			least = math.min(least, (V(w.at.X, 5, w.at.Z) - p.at).Magnitude)
		end
		assert(least < 8, ("the nearest sits %.0f away"):format(least))
		assert(not s.saw("take", "joan"), "and takes him")
	end)

	t.test("the film of the toy: nobody notices anything", function()
		local s = stage({ person(78, -1531, { light = true }) })
		s.brain:hush(s.now, 5)
		s.run(4.5)
		assert(not s.saw("wake", "joan"), "she got up in the film")
	end)

	t.test("the window of the boy's house: all are still, and none gets up", function()
		local s = stage({ person(40, -1612, { light = true }) })
		s.shut.home_front = true
		s.brain:stare(s.now, V(34.5, 7, -1614.4))
		local hushed = 0
		s.run(Rows.HomeStill - 0.5)
		for _, w in s.brain.women do
			hushed += if w.doing == "stare" then 1 else 0
		end
		assert(hushed == 7, "still: " .. hushed)
		s.run(1.5)
		assert(s.woman("agnes").doing == "weep", "Agnes " .. s.woman("agnes").doing)
	end)
end
