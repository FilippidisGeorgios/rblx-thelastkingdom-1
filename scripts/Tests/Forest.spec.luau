--!strict
--[[
	Forest.spec
	The Huntsman of the King's Wood moves only when nobody looks at him: he stands still while he is in view, walks when he is
	not, never comes for somebody in a fire's light, is always slower than a walking body, comes a few steps nearer when the
	lantern gutters but never kills by that alone, and goes away after he has had somebody. The wood's numbers hold together.

	Location: TestService.Tests.Forest.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local HuntsmanBrain = require(ServerScriptService.Server.Domain.HuntsmanBrain)
local Cfg: any = require(ReplicatedStorage.Config.Forest)

local H = Cfg.Huntsman
local HERE = Vector3.new(0, 2, 0)

local function inBox(p: Vector3, box: any): boolean
	return p.X >= math.min(box.X0, box.X1) and p.X <= math.max(box.X0, box.X1) and p.Z <= math.max(box.Z0, box.Z1) and p.Z >= math.min(box.Z0, box.Z1)
end

local function one(at: Vector3, safe: boolean?): { any }
	return { { id = "p1", at = at, safe = safe == true } }
end

-- a brain that has already come out of the dark
local function awake(): any
	local brain = HuntsmanBrain.new(H, { Vector3.new(200, 2, 0), Vector3.new(-200, 2, 0) })
	brain.away = 0
	return brain
end

return function(t: any)
	t.test("you have him in view in front of you, not behind you, and not past the dark", function()
		local eye, look = Vector3.new(0, 7, 0), Vector3.new(0, 0, -1)
		assert(HuntsmanBrain.inView(H.See, eye, look, Vector3.new(0, 4, -20)), "in front")
		assert(HuntsmanBrain.inView(H.See, eye, Vector3.new(0, -0.6, -1), Vector3.new(0, 4, -20)), "looking a little down")
		assert(not HuntsmanBrain.inView(H.See, eye, look, Vector3.new(0, 4, 20)), "behind")
		assert(not HuntsmanBrain.inView(H.See, eye, look, Vector3.new(20, 4, 0)), "at your shoulder")
		assert(not HuntsmanBrain.inView(H.See, eye, look, Vector3.new(0, 4, -H.See.Reach - 2)), "too far to be seen")
	end)

	t.test("the wood is quiet at first, then he comes", function()
		local brain = HuntsmanBrain.new(H, { Vector3.new(200, 2, 0) })
		local a = brain:update(0.1, 0, HERE, false, one(Vector3.new(0, 2, -40)))
		assert(a.state == "Away" and a.goal == nil, "quiet")
		local now = 0
		for _ = 1, math.ceil(H.FirstSeconds / 0.1) + 1 do
			now += 0.1
			a = brain:update(0.1, now, HERE, false, one(Vector3.new(0, 2, -40)))
		end
		assert(a.state == "Stalk" and a.goal == Vector3.new(0, 2, -40), "then he comes")
	end)

	t.test("looked at he does not move; looked away from, after a glance, he does", function()
		local brain = awake()
		local who = one(Vector3.new(0, 2, -40))
		local a = brain:update(0.1, 1, HERE, true, who)
		assert(a.state == "Still" and a.goal == nil and a.speed == 0, "still")
		a = brain:update(0.1, 1 + H.Wake * 0.5, HERE, false, who)
		assert(a.state == "Still", "a glance away is forgiven")
		a = brain:update(0.1, 1 + H.Wake + 0.1, HERE, false, who)
		assert(a.state == "Stalk" and a.goal == who[1].at, "he walks")
	end)

	t.test("he is quicker with every fire, and never as quick as a walking body", function()
		local brain = awake()
		local last = 0
		for n = 0, #Cfg.Fires do
			brain:setLit(n)
			local s = brain:stalkSpeed()
			assert(s > last and s < 16, "speed with " .. n)
			last = s
		end
		assert(H.Speeds.Far < 16, "and far off too")
	end)

	t.test("on you, unseen, he takes you; in a fire's light he does not come for you", function()
		local brain = awake()
		local a = brain:update(0.1, 1, HERE, false, one(Vector3.new(0, 2, -H.KillReach + 0.2)))
		assert(a.take == "p1", "taken")
		brain = awake()
		a = brain:update(0.1, 1, HERE, false, one(Vector3.new(0, 2, -H.KillReach + 0.2), true))
		assert(a.take == nil and a.state == "Lurk", "safe in the light")
	end)

	t.test("held by your eyes at arm's length he does not take you, unless you walk into him", function()
		local brain = awake()
		local a = brain:update(0.1, 1, HERE, true, one(Vector3.new(0, 2, -H.KillReach + 0.2)))
		assert(a.take == nil, "eyes hold him")
		a = brain:update(0.1, 1.1, HERE, true, one(Vector3.new(0, 2, -H.TouchReach + 0.2)))
		assert(a.take == "p1", "walked into")
	end)

	t.test("nobody stares for ever: the lantern gutters once, he comes nearer, and a stare never kills", function()
		local brain = awake()
		local here = HERE
		local you = Vector3.new(0, 2, -30)
		local gutters = 0
		local now = 0
		for _ = 1, 900 do
			now += 0.1
			local a = brain:update(0.1, now, here, true, one(you))
			if a.gutter then
				gutters += 1
			end
			assert(a.take == nil, "a stare never kills")
			if a.goal then
				assert(a.state == "Gutter", "he moves only in that breath")
				here += (a.goal - here).Unit * a.speed * 0.1
			end
		end
		assert(gutters >= 5, "it gutters again and again: " .. gutters)
		local left = (you - here).Magnitude
		assert(left < 20 and left >= H.Gutter.Nearest - 1, "nearer, never at your throat: " .. left)
	end)

	t.test("one pair of eyes holds him for all; he goes for the nearest who is not in the light", function()
		local brain = awake()
		local far, near = Vector3.new(0, 2, -50), Vector3.new(10, 2, 0)
		local a = brain:update(0.1, 1, HERE, false, { { id = "a", at = near, safe = true }, { id = "b", at = far, safe = false } })
		assert(a.goal == far, "the one outside the light")
	end)

	t.test("after he has had somebody he goes to the far end and stays there a while", function()
		local brain = awake()
		brain:leave(HERE, one(Vector3.new(150, 2, 0)))
		local a = brain:update(0.1, 1, HERE, false, one(Vector3.new(150, 2, 0)))
		assert(a.state == "Away" and a.goal == Vector3.new(-200, 2, 0), "far from everybody")
		local now = 1
		for _ = 1, math.ceil(H.AwaySeconds / 0.1) + 2 do
			now += 0.1
			a = brain:update(0.1, now, Vector3.new(-200, 2, 0), false, one(Vector3.new(150, 2, 0)))
		end
		assert(a.state == "Stalk", "and then he comes again")
	end)

	t.test("nobody in the wood: he rests", function()
		local brain = awake()
		assert(brain:update(0.1, 1, HERE, false, {}).state == "Rest")
	end)

	t.test("the wood's numbers hold together", function()
		assert(#Cfg.Fires == 3, "three fires")
		assert(#H.Speeds.Stalk == #Cfg.Fires + 1, "a speed for each")
		assert(H.KillReach < Cfg.Fire.Glow, "a fire's light is wider than his reach")
		assert(H.Gutter.Nearest > H.KillReach + 3, "a gutter never brings him on you")
		assert(H.Speeds.Stalk[1] * Cfg.Fire.Hold < H.See.Reach, "seen at the edge of sight, he does not arrive while you light a fire")
		for i, p in H.Hides do
			assert(inBox(p, Cfg.Inner) or inBox(p, Cfg.Hollow), "hide " .. i .. " is in the wood")
		end
		for _, f in Cfg.Fires do
			assert(inBox(f.at, Cfg.Inner) or inBox(f.at, Cfg.Hollow), f.id .. " is in the wood")
		end
	end)
end
