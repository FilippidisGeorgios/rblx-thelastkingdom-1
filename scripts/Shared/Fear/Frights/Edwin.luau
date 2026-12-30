--!strict
--[[
	Frights.Edwin (2026-12-30)
	EDWIN'S LANTERN. By the door of the charcoal burners' hut hangs a slate, on which his wife has scratched: "Edwin went out for wood. I
	see his lantern from here. It has not moved in three nights." And there it is. Far among the trees burns a small light, and does not
	move. Whoever goes there sees that somebody stands beside it. Then it is out. An armful of wood lies on the ground.

	HE THINKS IT IS SHE. Somebody stands at his door (they have read the slate; or they have found his wood). Whenever they do not look the
	light is nearer: 28 studs, 17. Then it is not there any more. Then the wall before them grows bright, and steps come up behind them.

	    they turn round   a dead man stands six studs from them. He lifts his lantern up to their face, to see who it is
	    +1.3              it is not she. His head sinks, his arm sinks. A breath
	    +1.8              it is dark; and light; nobody. Far off in the wood burns the small light, where it has always burned

	HE COMES HOME. They light the watch-fire, with both hands and their back to the wood. While they hold it the light comes up behind
	them. It catches: and he stands there, and looks not at them but past them. He could not find the way in the dark. Now he sees his
	house. He goes, slowly at first and then faster and faster, right at them, and past them, and round the corner to his door.

	    0.5, 0.95         he knocks, as one does who does not want to frighten anybody
	    1.9               somebody in there begins to hum, a line of a lullaby
	    2.4               he looks round once, to whoever lit the fire
	    he goes in        and the humming breaks off, in the middle of the line. The light stands in the doorway
	    they come to see  he looks over his shoulder. Slowly it grows dark, theirs too. And nobody is there. On his sill stands the
	                      lantern, cold, and beside it lies the wood he went out for

	  If it burned before he was behind them, the light that has not moved in three nights begins to move, and he comes through the trees.
	  Who lets go of the fire has him no more at his back; who turns round too early sees him stand there, and then the dark.

	THE NEXT TIMES he comes nearer without having been read of; and the third time a light burns in the hut already, and somebody hums.

	He hurts nobody and cries never. He is nowhere while the Huntsman is within 45 studs. With less motion the lights only sink.

	A thread: it lasts as long as they are in the wood. (Both hands on the fire are in the way of every loud fright, so he comes up
	behind them here and not by `w.loud`.)

	Location: ReplicatedStorage.Shared.Fear.Frights.Edwin
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Lamp = require(Fear.Lamp)
local Reel = require(Fear.Reel)

local Edwin = {}

local BODY = "dead_villager"
local STANCE, HOW = "cured_villager", 1 -- (he stands and walks as the living do)
local TITLE = "Scratched on a slate" -- (configs/Forest.Pages)

-- the charcoal burners' clearing (tools/BuildForest)
local STOOD = Vector3.new(46, 3.2, -1442) -- where it has not moved: 41 studs from the slate, 51 from the fire, in clear sight of both
local SLATE = Vector3.new(86, 2, -1450)
local FIRE = Vector3.new(96, 2.2, -1436)
local DOOR = Vector3.new(80.8, 2.2, -1449.3) -- the middle of the doorway, and which way it looks
local OUT = Vector3.new(-0.342, 0, -0.94).Unit
local BEFORE = DOOR + OUT * 2.1
local WITHIN = DOOR - OUT * 2.9
local SILL = DOOR + Vector3.new(2.3, 0, -1.7) -- beside the door, on the side of the slate
local HOME = { Vector3.new(91.5, 3, -1443.5), Vector3.new(88.6, 2, -1451.6), Vector3.new(84.4, 2, -1452.3), BEFORE } -- from the fire, round the corner

local NIGH = 22 -- studs: so near they do not come to the light in the wood
local AGAIN = 32 -- and so far they must be before it burns there once more
local NEARER = { 28, 17 } -- studs from them, one time after another
local LOOKED, AWAY = 0.25, 0.6 -- seconds: they have seen it; they do not see it any more
local UNTIL = 7 -- seconds: then it is nearer though they never looked
local BEHIND = { 14, 6.4 } -- studs: from there he comes up behind them, and there he stops
local COMES = 3.6 -- studs a second
local WHO = 1.3 -- seconds he looks at them
local KEEPS = 4.2 -- studs: so far round them he goes, and so near they may come to him
local HUNTER, NEARLY = 45, 25 -- studs to the real one: he is nowhere; and when he is on his way home
local SEES = 15 -- studs from his door: from there they see him in it

--==========================================================================
-- SMALL THINGS
--==========================================================================
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

local function level(v: Vector3): Vector3
	local flat = v * FLAT
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
end

-- `from`, turned toward `to` (both level), by at most `most` degrees.
local function toward(from: Vector3, to: Vector3, most: number): Vector3
	local angle = math.deg(math.atan2(from:Cross(to).Y, from:Dot(to)))
	return Fright.turned(from, -math.clamp(angle, -most, most))
end

-- Somebody can stand there: ground, and room.
local function room(w: Fright.World, from: Vector3, way: Vector3, far: number): Vector3?
	local p = from + way * far
	local y = w.ground(Vector3.new(p.X, from.Y + 2, p.Z))
	if not y or math.abs(y - from.Y) > 3 then
		return nil
	end
	local chest = Vector3.new(p.X, y + 3.4, p.Z)
	for _, d in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		if w.cast(chest, d * 1.2) then
			return nil
		end
	end
	return Vector3.new(p.X, y, p.Z)
end

--==========================================================================
function Edwin.begin(w: Fright.World): Reel.Reel?
	local made = Lamp.new(w)
	if not made then
		return nil
	end
	local lamp = made
	local r = Reel.new()

	--======================================================================
	-- HE, AND HIS LANTERN
	--======================================================================
	local s: any = nil -- his body: only while he is near enough to be seen
	local there = false
	local at, face = STOOD, level(DOOR - STOOD)
	local pace, gone, lift, fresh = 0, 0, 0, true
	local wood: { Instance } = {}
	local hum: any = nil
	local scene: Reel.Reel? = nil -- (the loud one, while it runs)

	local function off(p: Vector3): number
		return ((p - w.eye().Position) * FLAT).Magnitude
	end
	local function eyesTo(p: Vector3): Vector3
		return p + Vector3.new(0, 4.4, 0)
	end
	local function nobody()
		there = false
		if s then
			w.shades.away(s)
			s = nil
		end
		Lamp.hide(lamp)
	end
	local function stands(floor: Vector3, looks: Vector3)
		nobody()
		there, fresh = true, true
		at, face = floor, level(looks - floor)
		pace, gone, lift = 0, 0, 0
	end
	-- Everything of him where it is just now: at every picture.
	local function shows(dt: number)
		if not there then
			return
		end
		local near = off(at) < 50
		if near and not s then
			s = w.shades.body(BODY)
			if s then
				w.shades.put(s, at, at + face, STANCE, HOW)
				s.looks = false
				s.onStep = function(p: Vector3)
					w.say("BootStep", p, 1.6)
				end
			end
		elseif s and off(at) > 56 then
			w.shades.away(s)
			s = nil
		end
		if s then
			s.at = CFrame.lookAlong(at + UP * s.sole, face)
			Lamp.carried(lamp, s, lift, if fresh then nil else dt, "Right", { gone = gone, speed = pace })
		else
			Lamp.hold(lamp, CFrame.lookAlong(at + UP * 2.5, face) * Vector3.new(1.3, -0.55, -0.3), if fresh then nil else dt)
		end
		fresh = false
	end
	-- Toward `goal`: round them, and round the fire. True: he is there.
	local function goes(goal: Vector3, speed: number, dt: number): boolean
		local to = (goal - at) * FLAT
		local far = to.Magnitude
		if far < 0.4 then
			return true
		end
		local way = to.Unit
		for _, round in { { w.feet(), KEEPS }, { FIRE, 3.6 } } do
			local from = (at - (round[1] :: Vector3)) * FLAT
			local keeps = round[2] :: number
			local d = from.Magnitude
			if d < keeps + 3 and d > 0.05 and way:Dot(from) < 0 and far > d - keeps then
				local side = way:Cross(UP)
				if from:Dot(side) < 0 then
					side = -side
				end
				local k = math.clamp((keeps + 3 - d) / 3, 0, 1)
				way = (way * (1 - k) + side * k + from.Unit * math.clamp(keeps - d, 0, 1) * 1.5).Unit
			end
		end
		pace += (speed - pace) * (1 - math.exp(-dt * 2.6))
		face = toward(face, way, 260 * dt)
		local next_ = at + way * math.min(pace * dt, far)
		local y = w.ground(next_ + UP)
		local high = if y and math.abs(y - at.Y) < 2.5 then at.Y + (y - at.Y) * (1 - math.exp(-dt * 12)) else at.Y
		at = Vector3.new(next_.X, high, next_.Z)
		gone += pace * dt
		return false
	end

	-- His wood: five billets out of the pile of the clearing.
	local function lays(floor: Vector3, turn: number, loose: number)
		if #wood == 0 then
			local camp = w.find("Places.CharcoalCamp")
			local billet = camp and camp:FindFirstChild("Billet")
			if not (billet and billet:IsA("BasePart")) then
				return
			end
			for _ = 1, 5 do
				local copy = w.shades.copy(billet)
				if copy and copy:IsA("BasePart") then
					copy.Size = Vector3.new(2.7, 0.5, 0.5)
					table.insert(wood, copy)
				end
			end
		end
		for i, billet in wood do
			local high, aside = if i > 3 then 0.68 else 0.25, if i > 3 then (i - 4.5) * 0.52 else (i - 2) * 0.54
			local own = turn + loose * (i * 47 % 61 - 30)
			local spread = Vector3.new(loose * (i * 29 % 13 - 6) * 0.12, 0, loose * (i * 17 % 11 - 5) * 0.16)
			local here = CFrame.new(floor) * CFrame.Angles(0, math.rad(turn), 0) * CFrame.new(spread + Vector3.new(0, 0, aside))
			local y = w.ground(here.Position + UP) or floor.Y;
			(billet :: BasePart).CFrame = CFrame.new(here.X, y + high * (1 - loose * 0.4), here.Z) * CFrame.Angles(0, math.rad(own), 0)
		end
	end

	r:always(function()
		if scene then
			Reel.stop(scene)
			scene = nil
		end
		if hum then
			hum.stop(0.2)
		end
		nobody()
		Lamp.away(lamp)
		for _, billet in wood do
			w.shades.drop(billet)
		end
		table.clear(wood)
	end)

	--======================================================================
	-- WHAT HE KNOWS OF THEM
	--======================================================================
	local function hunterFar(): number
		local _, far = w.hunter()
		return far
	end
	local function burns(): boolean
		local m = w.find("Marks.Fire_camp")
		return m ~= nil and (m:GetAttribute("Catches") == true or m:GetAttribute("Burns") == true)
	end
	local function flame(): Vector3
		return Lamp.flame(lamp)
	end
	-- Where he could come up behind them.
	local function back(): (Vector3?, Vector3?)
		local feet = w.feet()
		local look = level(w.eye().LookVector)
		for _, far in { BEHIND[1], 11 } do
			for _, aside in { 0, 18, -18, 36, -36, 54, -54 } do
				local way = Fright.turned(-look, aside)
				local first, last = room(w, feet, way, far), room(w, feet, way, BEHIND[2])
				if first and last and not w.cast(first + UP * 3, (last - first)) then
					return first, last
				end
			end
		end
		return nil, nil
	end

	local phase = "wood"
	local since = 0 -- seconds of this phase
	local out = -99 -- when his light went out
	local called, met, tries = false, false, 0
	local seen, unseen, step = 0, 0, 0
	local goal, rest = 1, 0
	local legs: { { to: Vector3, speed: number, rest: number? } } = {}
	local before = false -- (the hum was heard as he came in)
	local read, held = false, 0
	local stop: Vector3 = STOOD

	local function now(name: string)
		phase, since = name, 0
		seen, unseen = 0, 0
	end
	-- He was seen, and must go: the light fails, and he is not there.
	local function lost(next_: string)
		w.dark.dim(0, 0.45, 1.1, 0.08)
		Lamp.out(lamp, 0.08)
		out = w.now()
		now("lost")
		stop = if next_ == "within" then WITHIN else STOOD
	end

	--======================================================================
	-- FACE TO FACE
	--======================================================================
	-- He is at `from` and comes to `to`, behind them (or he stands there already). When they turn round: who are you?
	local function meets(from: Vector3, to: Vector3): boolean
		local q = Reel.new()
		q:always(function()
			nobody()
			scene = nil
			met, called, out = true, false, w.now()
			now("wood")
		end)
		local function sinks()
			q:cut()
			q:at(0, function()
				w.say("Breath", eyesTo(at), 1.4, 0.8)
			end)
			q:during(0, 0.62, function(k, _, dt)
				lift = 1 - Fright.ease(k)
				if s then
					s.bow, s.stare = 15 * Fright.ease(k), 1 - 0.7 * Fright.ease(k)
				end
				shows(dt)
			end)
			q:at(0.42, function()
				w.dark.dim(0, 0.6, 1.3, 0.2)
			end)
			q:at(0.62, function()
				Lamp.out(lamp, 0.06)
			end)
			q:at(if w.calm then 1 else 0.7, nobody)
			q:ends(3)
		end
		local function looks()
			q:cut()
			q:at(0, function()
				w.say("Squeal", lamp.point, 0.8)
				if s then
					s.looks = true
				end
			end)
			q:during(0, WHO, function(k, t, dt)
				pace = 0
				face = toward(face, level(w.eye().Position - at), 200 * dt)
				lift = Fright.ease(math.min(1, t / 0.4))
				if s then
					s.stare = Fright.ease(math.min(1, t / 0.3))
				end
				shows(dt)
				if k >= 1 or off(at) < KEEPS then
					sinks()
				end
			end)
		end
		q:at(0, function()
			stands(from, to)
			Lamp.light(lamp, 1.5, 20)
			shows(0)
		end)
		local arrived = 0
		q:during(0, 9, function(k, _, dt)
			local is = goes(to, COMES, dt)
			if is then
				arrived += dt
				pace = 0
			end
			shows(dt)
			if Fright.sees(w, eyesTo(at), 38) then
				looks()
			elseif k >= 1 or arrived > 3.2 or off(at) > 24 then
				-- (they never turned round)
				w.say("Breath", "behind", 1.4, 0.8)
				q:cut()
				q:at(0.5, nobody)
				q:ends(1)
			end
		end)
		scene = q
		if not w.loud("edwin", q) then
			scene = nil
			return false
		end
		return true
	end

	--======================================================================
	-- WHAT HE DOES
	--======================================================================
	local doing: { [string]: (dt: number) -> () } = {}

	-- It stands in the wood, and has not moved.
	function doing.wood(dt: number)
		if there then
			shows(dt)
			if off(at) < NIGH or hunterFar() < HUNTER then
				Lamp.out(lamp, 0.12)
				w.say("Puff", flame(), 1.2)
				out = w.now()
				nobody()
			end
		elseif w.now() - out > 5 and off(STOOD) > AGAIN and hunterFar() >= HUNTER and Fright.unseen(w, eyesTo(STOOD)) then
			stands(STOOD, DOOR)
			Lamp.light(lamp, 1.2)
			shows(dt)
		end
		if #wood == 0 and off(STOOD) < 60 and Fright.unseen(w, STOOD) then
			lays(STOOD + Vector3.new(1.4, 0, 1.6), 24, 1)
		end
		if #wood > 0 and off(STOOD) < 7 and Fright.sees(w, STOOD + UP * 0.6, 40) then
			seen += dt
			called = called or (seen > 0.8 and not met)
		end
		if called and not met and w.now() - out > 0.8 and hunterFar() >= HUNTER then
			step = if off(STOOD) < AGAIN then 1 else 0 -- (at his wood: he stands on their way back)
			now("nearer")
		end
	end

	-- Whenever they do not look it is nearer.
	function doing.nearer(dt: number)
		if there then
			shows(dt)
			if hunterFar() < HUNTER then
				Lamp.out(lamp, 0.12)
				out = w.now()
				nobody()
				now("wood")
				return
			end
			if s and off(at) < 11 and Fright.sees(w, eyesTo(at), 40) and not w.quiet() then
				-- they go up to him: well then
				if meets(at, at) then
					return
				end
			end
			if off(at) < 8 then
				lost("wood")
				return
			end
			if Fright.sees(w, flame(), 36) then
				if seen == 0 and step == #NEARER then
					w.say("Squeal", lamp.point, 0.6)
				end
				seen += dt
				unseen = 0
			elseif Fright.unseen(w, flame()) then
				unseen += dt
			end
		else
			unseen += dt
		end
		if not ((unseen > AWAY and seen > LOOKED) or unseen > UNTIL or (not there and unseen > AWAY)) then
			return
		end
		if step < #NEARER then
			-- the next place: that way, and where they do not look just now
			local feet = w.feet()
			local way = level((if there then at else STOOD) - feet)
			for _, aside in { 0, 14, -14, 28, -28, 45, -45, 65, -65, 100, -100, 140, -140 } do
				local p = room(w, feet, Fright.turned(way, aside), NEARER[step + 1])
				if p and Fright.unseen(w, eyesTo(p), 60) and not w.cast(w.eye().Position, eyesTo(p) - w.eye().Position) then
					step += 1
					stands(p, DOOR)
					Lamp.light(lamp, 1.2)
					shows(dt)
					seen, unseen = 0, 0
					return
				end
			end
			unseen = if there then AWAY - 0.4 else AWAY - 0.5 -- (soon once more)
		elseif not w.quiet() and hunterFar() >= HUNTER then
			local from, to = back()
			if from and to and Fright.unseen(w, eyesTo(from)) and meets(from, to) then
				return
			end
			unseen = AWAY - 0.4
		end
		if since > 60 then
			nobody()
			met, out = true, w.now()
			now("wood")
		end
	end

	-- They light the fire, and their back is to the wood.
	function doing.behind(dt: number)
		local there_ = goes(stop, COMES, dt)
		if there_ then
			pace = 0
			face = toward(face, level(FIRE - at), 120 * dt)
		end
		shows(dt)
		if burns() then
			legs, goal, rest = {}, 1, 0.9
			for i, p in HOME do
				legs[i] = { to = p, speed = if i == 1 then 5 elseif i == #HOME then 3.4 else 6.6 }
			end
			now("home")
		elseif Fright.sees(w, eyesTo(at), 40) then
			-- (they turn round before it burns: he looks at the cold fire, and is gone)
			seen += dt
			if seen > 1 or off(at) < KEEPS then
				lost("wood")
			end
		elseif hunterFar() < HUNTER or (not w.hold() and since > 0.8) or since > 8 then
			Lamp.out(lamp, 0.15)
			out = w.now()
			nobody()
			now("wood")
		end
	end

	-- Home.
	function doing.home(dt: number)
		if hunterFar() < NEARLY or off(at) < 3 or since > 40 then
			lost("within")
			return
		end
		if rest > 0 then
			rest -= dt
			pace = 0
			face = toward(face, level(FIRE - at), 120 * dt)
		else
			local leg = legs[goal]
			if not leg then
				now("door")
			elseif goes(leg.to, leg.speed, dt) then
				goal += 1
				rest = leg.rest or 0
			end
		end
		shows(dt)
	end

	function doing.door(dt: number)
		if hunterFar() < NEARLY or off(at) < 2.6 then
			lost("within")
			return
		end
		local was, is = since - dt, since
		local function comes(t: number): boolean
			return was < t and is >= t
		end
		if is < 3.9 then
			pace = 0
			face = toward(face, -OUT, 200 * dt)
		end
		if comes(0.5) or comes(0.95) then
			w.say("KnockWood", DOOR + UP * 4, 0.8, 1.15)
		end
		if comes(1.9) then
			before = off(DOOR) < 45
			hum = w.say("Hum", eyesTo(WITHIN), 2)
		end
		if s then
			-- (he looks round to them, and is not surprised any more)
			local k = math.clamp((is - 2.4) / 0.5, 0, 1) - math.clamp((is - 3.6) / 0.4, 0, 1)
			s.looks = k > 0
			s.stare = 0.42 * Fright.ease(k)
			lift = 0.3 * Fright.ease(k)
		end
		if is > 3.9 and goes(WITHIN, 2.6, dt) then
			pace = 0
			now("within")
		end
		if hum and ((WITHIN - at) * FLAT).Magnitude < 1.9 then
			hum.stop(0.12)
			hum = nil
		end
		shows(dt)
	end

	-- He is home. The light stands in the doorway until they come to see.
	function doing.within(dt: number)
		if not there then
			if hunterFar() >= HUNTER and (Fright.unseen(w, eyesTo(WITHIN)) or w.dark.share() < 0.1) then
				stands(WITHIN, WITHIN - OUT)
				Lamp.light(lamp, 1.4, 15)
			else
				return
			end
		elseif hunterFar() < NEARLY then
			Lamp.out(lamp, 0.3)
			nobody()
			return
		end
		shows(dt)
		local far = off(DOOR)
		local sees = far < SEES and Fright.sees(w, eyesTo(WITHIN), 44)
		if not before and not hum and far < 26 then
			hum = w.say("Hum", eyesTo(WITHIN), 2)
			before = true
		end
		seen += if sees then dt else 0
		if hum and (seen > 0.15 or not hum.alive()) then
			hum.stop(0.12)
			hum = nil
		end
		if seen > 0.9 or far < 4.5 or (since > 90 and Fright.unseen(w, eyesTo(WITHIN))) then
			now("rest")
		end
	end

	function doing.rest(dt: number)
		if s then
			s.looks = true
			s.stare = 0.42 * Fright.ease(math.min(1, since / 0.5))
		end
		shows(dt)
		if since > 1.1 and lamp.lit then
			Lamp.out(lamp, 0.9)
			if off(DOOR) < 30 then
				w.dark.dim(0, 0.5, 1.9, 0.9)
			end
		end
		if since > 2.1 then
			nobody()
			lays(SILL + Vector3.new(1.3, 0, 0.1), 20, 0.08)
			now("over")
		end
	end

	-- His lantern stands on the ground beside his door, and is cold.
	function doing.over()
		local y = w.ground(SILL + UP)
		Lamp.stand(lamp, Vector3.new(SILL.X, y or SILL.Y, SILL.Z), OUT)
	end

	-- (nobody sees anything: it is dark)
	function doing.lost(dt: number)
		if since > 0.1 then
			nobody()
			local to = if stop == WITHIN then "within" else "wood"
			if to == "wood" then
				tries += 1
			end
			now(to)
		else
			shows(dt)
		end
	end

	if w.seen % 3 == 2 then
		phase = "within"
	elseif w.seen % 3 == 1 then
		called = false
	end
	r:during(0, math.huge, function(_, _, dt)
		if scene then
			return
		end
		since += dt
		-- the slate: they read it, and look up
		if w.page() == TITLE and off(SLATE) < 16 then
			read = true
		elseif read and w.page() == nil then
			read = false
			called = called or not met
		end
		-- (the second time he comes though nobody has read of him)
		if w.seen % 3 == 1 and not met and not called and there and off(FIRE) < 34 and since > 5 then
			called = true
		end
		if phase == "wood" or phase == "nearer" then
			local hand = w.hold()
			held = if hand and (hand.name == "FirePrompt_camp" or hand.name == "Fire_camp") then held + dt else 0
			if held > 0.35 and not burns() and tries < 2 and hunterFar() >= HUNTER then
				local from, to = back()
				if from and to and Fright.unseen(w, eyesTo(from)) then
					stands(from, to)
					stop = to
					Lamp.light(lamp, 1.5, 20)
					now("behind")
				else
					held = -0.4
				end
			elseif held == 0 and burns() then
				if off(FIRE) > 70 then
					nobody()
					now("within")
				elseif not w.quiet() and hunterFar() > NEARLY + 8 and since > 1.5 then
					-- the light that has not moved in three nights
					if not there then
						if Fright.unseen(w, eyesTo(STOOD)) or off(STOOD) > 46 then
							stands(STOOD, DOOR)
							Lamp.light(lamp, 1.2)
						end
					end
					if there then
						legs, goal, rest = { { to = Vector3.new(70, 2, -1438), speed = 7 }, { to = Vector3.new(87.8, 2, -1437), speed = 5.5, rest = 1.5 } }, 1, 0.6
						for i, p in HOME do
							table.insert(legs, { to = p, speed = if i == #HOME then 3.4 else 6 })
						end
						now("home")
					end
				end
			end
		end
		doing[phase](dt)
	end)
	return r
end

return Edwin :: Fright.Module
