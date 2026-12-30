--!strict
--[[
	Frights.Steps (2026-12-30)
	ONE STEP TOO MANY. While they walk, each of their own steps has another right behind it, a hair later and a hair lower: one is not
	sure. It comes a little nearer with each. They stop to listen. Half a second later comes one more step.

	    the first time    one more, and then nothing; whoever turns round sees an empty passage
	    the second        two more, three studs away
	    the third         it does not stop with them: it walks on, past the shoulder, and off into the dark before them
	    the fourth        and it is barefoot

	It is never slow and heavy (that is the Doctor) and never comes while he is near.

	Location: ReplicatedStorage.Shared.Fear.Frights.Steps
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local Steps = {}

local LATE = 0.09 -- seconds after their own
local DOWN = 4.6 -- studs from the eyes to the floor

function Steps.begin(w: Fright.World): Reel.Reel?
	local a = w.around
	if not a then
		return nil
	end
	local which = w.seen % 4
	local r = Reel.new()
	local side = Fright.side(w)
	local many = w.random:NextInteger(8, 14)
	local gap, came, wait = 7, 0, 0
	local way = a.way -- where they are walking
	local name = if which == 3 then "BareStep" else "BootStep"

	local function behind(studs: number): Vector3
		return w.eye().Position - Vector3.new(0, DOWN, 0) - way * studs + way:Cross(Vector3.yAxis) * side * 0.7
	end
	local stop = w.onStep(function(run: number, duck: number)
		if duck > 0.5 or came >= many then
			return
		end
		came += 1
		way = w.around.way
		-- (their own foot has just come down: the other one follows)
		wait = LATE * (1 - 0.4 * run)
		gap = math.max(4, gap - 0.3)
	end)
	r:always(stop)
	r:during(0, 16, function(_, _, dt)
		if wait > 0 then
			wait -= dt
			if wait <= 0 then
				w.say(name, behind(gap), 0.7 + 0.3 * math.min(1, came / 10))
			end
		end
	end)
	local function over()
		r:cut()
		if came < 3 then
			return -- (they hardly walked: nothing was heard, nothing is given away)
		end
		if which == 1 then
			r:at(0.45, function()
				w.say(name, behind(3.6))
			end)
			r:at(0.95, function()
				w.say(name, behind(3))
			end)
		elseif which >= 2 then
			-- on past them
			local from, out = w.eye().Position - Vector3.new(0, DOWN, 0), w.around.right * side * 1.7
			for i = 0, 8 do
				r:at(0.4 + i * 0.42, function()
					w.say(name, from + out + way * (-3.4 + i * 2.6), 1 - math.max(0, i - 3) * 0.13)
				end)
			end
			r:at(1.7, function()
				w.dark.dim(0.72, 0.3, 0.6, 0.35)
			end)
		else
			r:at(0.55, function()
				w.say(name, behind(gap))
			end)
		end
		r:at(1.2, function() end)
	end
	-- they stand still: then it comes. Whoever turns round finds nobody, and it is over
	r:when(1, 16, function()
		return w.speed() < 1.2 and came > 0
	end, over)
	r:when(1, 16, function()
		return came >= 3 and w.around.way:Dot(way) < 0.2
	end, function()
		r:cut()
		r:at(0.1, function() end)
	end)
	r:ends(16)
	return r
end

return Steps :: Fright.Module
