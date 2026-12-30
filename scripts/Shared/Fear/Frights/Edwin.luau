--!strict
--[[
	Frights.Edwin (2026-12-30)
	EDWIN'S LANTERN. By the charcoal burners' hut hangs a slate, on which his wife has scratched: "Edwin went out for wood. I see his
	lantern from here. It has not moved in three nights." And there it is: far among the trees burns a small light, and does not move.
	Whoever goes there sees somebody stand beside it. The light goes out, and he stands there still. Then theirs goes out too; and there
	is nobody. An armful of wood lies on the ground.

	HE THINKS IT IS SHE. Somebody stands at his door (they have read the slate; or they have found his wood). Whenever they do not look the
	light is nearer: at 28 studs it hangs in somebody's hand; at 17 he holds it up, to see who is there. Then he is not there any more.
	Then it grows bright before them, and steps come up behind.

	    they turn round   a dead man comes on, and holds his lantern up to their face, and draws in his breath: is it you?
	    +1.4              it is not she. His breath goes out, his head sinks, his arm sinks
	    +2.0              black; and light; nobody. Far off burns the small light, where it has always burned
	    they do not       he waits. Then he comes round them, and looks them in the face

	WHILE THEY LIGHT THE FIRE, both hands at it and their back to the wood, it grows bright before them too, and the steps come. Who only
	goes on lights the fire: a ring creaks, and there is no light behind them any more. Who turns round meets him.

	HE COMES HOME. The fire burns; whatever crept out of the leaves lies still again. And the light that has not moved in three nights
	begins to move. He comes through the trees into the light of the fire, and stands, and looks at it. He could not find the way in the
	dark. Then he sees his house. He goes slowly, and faster, and faster, past them and round the corner.

	    0.5, 0.95         he knocks, as one does who does not want to frighten anybody
	    1.9               somebody in there begins to hum, a line of a lullaby
	    2.4               he looks round once, to whoever lit the fire
	    he goes in        and the humming breaks off, in the middle of the line. His light stands in the doorway
	    they come to see  he turns round to them. He nods. Slowly it grows dark, theirs too. Nobody. On the floor stands his lantern,
	                      cold, and there lies the wood he went out for

	THE SECOND TIME nobody has to read of him: he comes. He looks into their face, and bends down, and sets his lantern on the ground
	before them. Black; and in the black it burns up again, alone. They need it more than he does.

	THE THIRD TIME a light burns in the hut when they come, and somebody hums. They go in: it breaks off. Nobody. Two knocks behind them. In
	the doorway stands Edwin with his armful of wood, and waits until they let him in.

	He hurts nobody and never cries out. He is nowhere while the Huntsman is near. With less motion the lights only sink.

	A thread: it lasts as long as they are in the wood. What is face to face asks for its moment (`w.loud`).

	Location: ReplicatedStorage.Shared.Fear.Frights.Edwin
]]

local CollectionService = game:GetService("CollectionService")

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Lamp = require(Fear.Lamp)
local Reel = require(Fear.Reel)

local Edwin = {}

local BODY = "dead_villager"
local STANCE, HOW = "cured_villager", 1 -- (he stands and walks as the living do)
local TITLE = "Scratched on a slate" -- (configs/Forest.Pages)
local HOUR = 3600

-- the charcoal burners' clearing (tools/BuildForest)
local STOOD = Vector3.new(46, 3.2, -1442) -- where it has not moved: 41 studs from the slate, 51 from the fire, in clear sight of both
local SLATE = Vector3.new(86, 2, -1450)
local FIRE = Vector3.new(96, 2.2, -1436)
local DOOR = Vector3.new(80.8, 2.4, -1449.3) -- the middle of the hut's doorway,
local OUT = Vector3.new(-0.342, 0, -0.94) -- which way it looks,
local ALONG = Vector3.new(0.94, 0, -0.342) -- and along its wall, toward the slate
local WAITS = DOOR + OUT * 1.7 + ALONG * 0.9 -- there he stands and knocks,
local POST = DOOR + OUT * 0.45 + ALONG * 2.15 + Vector3.new(0, 4.1, 0) -- on this
local WITHIN = DOOR - OUT * 4.4
local CORNER = DOOR - OUT * 5.6 + ALONG * 2.4

type Leg = { to: Vector3, speed: number, rest: number? }
local HOME: { Leg } = {
	{ to = Vector3.new(70, 2, -1438), speed = 6.5 },
	{ to = Vector3.new(87.8, 2, -1437), speed = 4.6, rest = 1.9 }, -- into the light of the fire
	{ to = Vector3.new(91.5, 3, -1443.5), speed = 3 }, -- there is his house
	{ to = Vector3.new(88.6, 2, -1451.6), speed = 6.4 }, -- round the corner
	{ to = Vector3.new(84.4, 2, -1452.6), speed = 7 },
	{ to = WAITS, speed = 3 },
}

-- studs
local NIGH, AGAIN = 22, 32 -- so near they do not come to the light in the wood; and so far off they must be before it burns once more
local NEARER = { 28, 17 } -- from them, one time after another
local BEHIND = { 14, 5.8 } -- from there he comes up behind them, and there he stops
local NEAR, BENDS, KEEPS = 3.7, 4.6, 3.5 -- so near he comes to look into their face (to set his lantern down); and he goes past them no nearer than this
local HUNTER, NEARLY = 45, 25 -- to the real one: he is nowhere; and when he is on his way home
local SIDES = { 0, 18, -18, 36, -36, 58, -58 } -- degrees: where there is room for him, one place after another
local PICTURE, EDGE = 50, 62 -- degrees from the middle: he is before their eyes; and the last of him is out of the picture

-- seconds
local LOOKED, AWAY = 0.25, 0.6 -- they have seen it; they do not see it any more
local UNTIL = 7 -- then it is nearer though they never looked
local WHO = 1.4 -- he looks at them

--==========================================================================
-- SMALL THINGS
--==========================================================================
local FLAT, UP = Vector3.new(1, 0, 1), Vector3.yAxis

local function level(v: Vector3): Vector3
	local flat = v * FLAT
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
end

-- How far to the right of `from` lies `to` (both level; degrees, to the left -).
local function aside(from: Vector3, to: Vector3): number
	return -math.deg(math.atan2(from:Cross(to).Y, from:Dot(to)))
end

-- `from`, turned toward `to` by at most `most` degrees.
local function toward(from: Vector3, to: Vector3, most: number): Vector3
	return Fright.turned(from, math.clamp(aside(from, to), -most, most))
end

-- 0 before `from`, 1 after `to`, softly.
local function between(t: number, from: number, to: number): number
	return Fright.ease(math.clamp((t - from) / (to - from), 0, 1))
end

local function high(floor: Vector3): Vector3
	return floor + Vector3.new(0, 4.4, 0)
end

-- `far` studs from `from`: somebody with a lantern can stand there.
local function room(w: Fright.World, from: Vector3, way: Vector3, far: number): Vector3?
	local p = from + way * far
	local y = w.ground(Vector3.new(p.X, from.Y + 2, p.Z))
	if not y or math.abs(y - from.Y) > 3 then
		return nil
	end
	for _, d in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		if w.cast(Vector3.new(p.X, y + 3, p.Z), d * 1.9) then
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
	local which = w.seen % 3
	local r = Reel.new()

	--======================================================================
	-- HE, HIS LANTERN, HIS WOOD
	--======================================================================
	local s: any = nil -- his body: only while he is near enough to be seen
	local there = false
	local at, face = STOOD, -OUT
	local pace, gone, lift = 0, 0, 0
	local still = true -- (it was put there just now: nothing swings)
	local wood: { BasePart } = {}
	local hum: any = nil
	local given: Vector3? = nil -- where he has set his lantern down for them
	local cold = CORNER -- where it stands when he does not need it any more

	local function off(p: Vector3): number
		return ((p - w.eye().Position) * FLAT).Magnitude
	end
	-- ... and how far from him they will be by the time it is dark.
	local function soon(): number
		local way = level(at - w.eye().Position)
		return off(at) - w.speed() * (if w.calm then 0.9 else 0.3) * math.max(0, level(w.eye().LookVector):Dot(way))
	end
	-- His own light goes out, within `seconds`.
	local cools = 0 -- (then nothing of it is left)
	local function quench(seconds: number)
		local long = if w.calm then math.max(seconds, 0.6) else seconds
		if lamp.lit then
			cools = w.now() + long
		end
		Lamp.out(lamp, long)
	end
	-- Nobody sees him go: it is dark, his own light is out too; or he is not before their eyes.
	local function hidden(): boolean
		local dark = w.dark.share() < (if w.calm then 0.3 else 0.1) and not lamp.lit and w.now() >= cools
		return dark or Fright.unseen(w, high(at), EDGE)
	end

	-- Nobody gets at him: whoever comes too near, before them he gives way. (Bent forward his head is farther out than his feet.)
	local function yields()
		local from = (at - w.eye().Position) * FLAT
		local keeps = 3.42 + 2 * math.sin(math.rad(if s then s.bow else 0))
		if from.Magnitude < keeps then
			at += level(from) * (keeps - from.Magnitude)
		end
		if s then
			s.at = CFrame.lookAlong(at + UP * s.sole, face)
		end
	end

	-- Everything of him, where it is just now.
	local function shows(dt: number)
		yields()
		local far = off(at)
		if s and far > 56 then
			w.shades.away(s)
			s = nil
		elseif not s and far < 50 then
			local body: any = w.shades.body(BODY)
			if body then
				w.shades.put(body, at, at + face, STANCE, HOW)
				body.looks = false
				body.onStep = function(p: Vector3)
					w.say("BootStep", p, 1.6)
				end
				s = body
			end
		end
		local swing = if still then nil else dt
		if s then
			Lamp.carried(lamp, s, lift, swing, "Right", { gone = gone, speed = pace })
		else
			Lamp.hold(lamp, CFrame.lookAlong(at + UP * (2.5 + 3.1 * lift), face) * Vector3.new(1.3, -0.55, -0.3), swing)
		end
		still = false
	end
	local function nobody()
		there = false
		if s then
			w.shades.away(s)
			s = nil
		end
	end
	local function nowhere()
		nobody()
		Lamp.hide(lamp)
	end
	local function stands(floor: Vector3, looks: Vector3, power: number, held: number?)
		nowhere()
		there, still = true, true
		at, face = floor, level(looks - floor)
		pace, gone, lift = 0, 0, held or 0
		Lamp.light(lamp, power, 18)
		shows(0)
	end
	-- Toward `goal`: round them, and round the fire. True: he is there.
	local function goes(goal: Vector3, speed: number, dt: number): boolean
		local to = (goal - at) * FLAT
		local far = to.Magnitude
		if far < 0.4 then
			pace = 0
			return true
		end
		local way = to.Unit
		for _, round in { { at = w.feet(), keeps = KEEPS }, { at = FIRE, keeps = 3.6 } } do
			local from = (at - round.at) * FLAT
			local d = from.Magnitude
			if d < round.keeps + 3 and d > 0.05 and way:Dot(from) < 0 and far > d - round.keeps then
				local side = way:Cross(UP)
				if from:Dot(side) < 0 then
					side = -side
				end
				local k = math.clamp((round.keeps + 3 - d) / 3, 0, 1)
				way = (way * (1 - k) + side * k + from.Unit * math.clamp(round.keeps - d, 0, 1) * 1.5).Unit
			end
		end
		pace += (speed - pace) * (1 - math.exp(-dt * 2.6))
		face = toward(face, way, 260 * dt)
		local next_ = at + way * math.min(pace * dt, far)
		local y = w.ground(next_ + UP * 2)
		local up = if y and math.abs(y - at.Y) < 2.5 then (y - at.Y) * (1 - math.exp(-dt * 12)) else 0
		at = Vector3.new(next_.X, at.Y + up, next_.Z)
		gone += pace * dt
		return false
	end

	-- Five billets, as those of the clearing's own pile.
	local function billets(): { BasePart }
		local camp = if #wood == 0 then w.find("Places.CharcoalCamp") else nil
		local billet = camp and camp:FindFirstChild("Billet")
		for _ = 1, if billet then 5 else 0 do
			local copy = w.shades.copy(billet :: Instance)
			if copy and copy:IsA("BasePart") then
				copy.Size = Vector3.new(2.5, 0.46, 0.46)
				table.insert(wood, copy)
			end
		end
		return wood
	end
	-- They lie on the ground: in a heap (`loose` 0), or as they fell (1).
	local function lays(floor: Vector3, loose: number)
		for i, billet in billets() do
			local top = i > 3
			local out = if top then (i - 4.5) * 0.48 else (i - 2) * 0.5
			local here = CFrame.new(floor) * CFrame.Angles(0, 0.4, 0) * CFrame.new(loose * (i * 29 % 13 - 6) * 0.12, 0, out + loose * (i * 17 % 11 - 5) * 0.16)
			local y = (w.ground(here.Position + UP) or floor.Y) + (if top then 0.62 - 0.27 * loose else 0.23)
			billet.CFrame = CFrame.new(here.X, y, here.Z) * CFrame.Angles(0, 0.4 + math.rad(loose * (i * 47 % 61 - 30)), 0)
		end
	end
	-- Or in his arms.
	local function bears()
		for i, billet in billets() do
			local row = math.floor((i - 1) / 2)
			billet.CFrame = s.at * CFrame.new((i * 7 % 5 - 2) * 0.1, 0.4 + row * 0.4, -1.05 - (if row == 2 then 0.23 else (i - 1) % 2 * 0.46)) * CFrame.Angles(0, math.rad(i * 13 % 9 - 4), 0)
		end
		for side, out in { Right = 1, Left = -1 } :: { [string]: number } do
			s.hands[side] = { at = s.at * Vector3.new(0.72 * out, 0.08, -1.2), fingers = s.at:VectorToWorldSpace(Vector3.new(-0.55 * out, 0.1, -0.8)).Unit, palm = UP, weight = 1 }
		end
		s.open = { Right = 0.5, Left = 0.5 }
	end

	--======================================================================
	-- WHAT IS SO
	--======================================================================
	local phase, since = "wood", 0 -- what he is doing, and for how many seconds
	local after = "wood" -- (what comes when he has gone)
	local out = -99 -- when his light went out
	local scene: Reel.Reel? = nil -- face to face, while it runs
	local mine = false -- (and nobody else makes it go on)
	local read, called, met = false, false, false
	local tries = 0 -- how often he has come up behind them
	local seen, unseen = 0, 0 -- seconds
	local safe = true

	local function now(name: string)
		phase, since, seen, unseen = name, 0, 0, 0
	end
	local mark: Instance? = nil
	local function fire(is: string): boolean
		if not (mark and mark.Parent) then
			mark = w.find("Marks.Fire_camp")
		end
		return mark ~= nil and (mark :: Instance):GetAttribute(is) == true
	end
	-- Black. The fire of the clearing shines on him through his own walls, and burns too far off to go with the flames near them
	-- (Fear/Dark, Candles): for that breath it goes too.
	local function black(seconds: number, back: number, fall: number): boolean
		local is = w.dark.dim(0, seconds, back, fall)
		for _, light in if is and fire("Burns") then CollectionService:GetTagged("TLK_Lod") else {} do
			local p = light.Parent
			if light:IsA("PointLight") and p and p:IsA("BasePart") and ((p.Position - FIRE) * FLAT).Magnitude < 1 then
				if w.calm then
					w.dark.one(light, 0.25, seconds, math.max(back, 1), math.max(fall, 0.65)) -- (as Dark.dim itself does it then)
				else
					w.dark.one(light, 0, seconds, back, fall)
				end
			end
		end
		return is
	end
	local function hums(on: boolean)
		if on and not hum then
			hum = w.say("Hum", high(WITHIN), 2)
		elseif hum and not on then
			hum.stop(0.12)
			hum = nil
		end
	end
	-- He must go, and nobody sees him go: his light is out, and if he stands before their eyes theirs is too, for a breath.
	local going = false
	local function leaves(next_: string)
		quench(0.1)
		hums(false)
		out, after, going = w.now(), next_, false
		now("lost")
	end
	-- Places are tried one at a time and twelve in a second: each of them asks for some rays.
	local n, again = 0, 0
	local function may(): boolean
		local due = w.now() >= again
		if due then
			n, again = n + 1, w.now() + 0.08
		end
		return due
	end
	-- Can he come up behind them, this way?
	local function back(): (Vector3?, Vector3?)
		local way = Fright.turned(-level(w.eye().LookVector), SIDES[n % #SIDES + 1])
		local last = room(w, w.feet(), way, BEHIND[2])
		local first = last and room(w, w.feet(), way, if n % 14 < 7 then BEHIND[1] else 11)
		if first and last and Fright.unseen(w, high(first)) and not w.cast(first + UP * 3, last - first) then
			return first, last
		end
		return nil, nil
	end

	r:always(function()
		if scene then
			Reel.stop(scene)
		end
		hums(false)
		nowhere()
		Lamp.away(lamp)
		for _, billet in wood do
			w.shades.drop(billet)
		end
	end)

	--======================================================================
	-- FACE TO FACE
	--======================================================================
	-- It is not she.
	local function sinks(q: Reel.Reel)
		q:cut()
		local going = false
		local held, stare, bow = lift, if s then s.stare else 0, if s then s.bow else 0
		q:at(0, function()
			w.say("Breath", high(at), 1.4, 0.8)
		end)
		q:during(0, 2.8, function(_, t, dt)
			if not there then
				return
			end
			local down = between(t, 0, 0.8)
			lift = held * (1 - down)
			if s then
				s.looks, s.stare, s.bow = false, stare * (1 - down), bow + (32 - bow) * down
			end
			shows(dt)
			if not going and (t > 0.6 or soon() < 3.5) then
				going = black(0.6, 1.3, 0.15)
				if going then
					quench(0.15)
				end
			end
			if (going and hidden()) or t > 1.8 then
				nowhere()
			end
		end)
	end

	-- He sets his lantern down before them, and lets go of it.
	local function gives(q: Reel.Reel)
		q:cut()
		local before = at + face * 1.7
		local floor = Vector3.new(before.X, w.ground(before + UP * 2) or at.Y, before.Z)
		local from, going = lamp.ring, false
		q:at(1.1, function()
			w.say("Iron", floor, 0.25, 0.8)
		end)
		q:during(0, 5, function(_, t, dt)
			local down, up = between(t, 0, 1.1), between(t, 1.3, 2)
			Lamp.hold(lamp, from:Lerp(floor + UP * Lamp.FOOT, down), dt)
			if s then
				s.looks, s.stare, s.bow = true, 1 - down + up, 14 + 44 * down - 48 * up
				s.hands.Right = { at = lamp.ring + UP * 0.2, fingers = -UP, palm = -face, weight = 1 - up }
				s.open = { Right = 0.8 * (1 - between(t, 1.12, 1.3)) }
				yields()
			end
			if not going and (t > 2.5 or soon() < 3.5) then
				going = black(0.7, 1.3, 0.12)
				if going then
					quench(0.12)
				end
			end
			if (going and hidden()) or t > 4 then
				-- (black: and then it burns there, alone)
				nobody()
				given = floor
				Lamp.stand(lamp, floor)
				Lamp.out(lamp, 0.04)
				q:cut()
				q:at(0.35, function()
					Lamp.light(lamp, 2, 18)
				end)
				q:ends(2.4)
			end
		end)
	end

	-- He is at `from` and comes to `to`, behind them (or he stands there already). They turn round: is it you?
	-- (`sure`: he has been seen, it cannot be put off.)
	local function meets(from: Vector3, to: Vector3, sure: boolean?): boolean
		local q = Reel.new()
		local asked = false
		q:always(function()
			scene = nil
			if given then
				nobody()
			else
				nowhere()
			end
			tries += 1
			met, called, out = met or asked or tries > 2, false, w.now() -- (whoever never turned round has not met him yet)
			now("wood")
			w.hush(false)
		end)
		local function asks()
			asked = true
			-- (he comes to stand before them, not at the edge of the picture)
			local here, look = level(at - w.feet()), level(w.eye().LookVector)
			local way, looked = Fright.turned(look, math.clamp(aside(look, here), -18, 18)), 0
			local near = if which == 1 then BENDS else NEAR
			if not room(w, w.feet(), way, near) then
				way = here
			end
			local long = math.max(0, off(at) - near) / 3.4 + 0.5 -- (so long he comes on; the brazier may be in his way)
			q:cut()
			q:at(0, function()
				w.hush(true)
				w.say("Squeal", lamp.point, 0.8)
				w.say("BreathIn", high(at), 1.3)
			end)
			q:during(0, long + 3, function(k, t, dt)
				if t < long and off(at) > near + 0.4 then
					goes(w.feet() + way * near, 3.4, dt)
				else
					pace = 0
					looked += if Fright.sees(w, high(at), 45) then dt else 0
				end
				face = toward(face, level(w.eye().Position - at), 240 * dt)
				lift = math.max(lift, between(t, 0, 0.45))
				if s then
					s.looks, s.stare, s.bow = true, between(t, 0, 0.26), 14 * between(looked, 0, 0.7)
				end
				shows(dt)
				local done = looked > WHO or k >= 1 -- (or they have him only at the edge of the picture)
				if done and which == 1 then
					gives(q)
				elseif done or soon() < 3.5 or fire("Catches") then
					sinks(q)
				end
			end)
		end
		-- They do not turn round. He comes round them, to see their face.
		local function round(): Vector3?
			local here = level(at - w.feet())
			local turn = aside(here, level(w.eye().LookVector))
			-- (past their left side: then the lantern in his right hand is between him and them)
			local ways: { number } = if math.abs(turn) > 150 then { 55, -55 } else { math.clamp(turn, -55, 55), math.clamp(turn, -30, 30) }
			for _, way in ways do
				local p = room(w, w.feet(), Fright.turned(here, way), 5.2)
				if p and not w.cast(at + UP * 3, p - at) then
					return p
				end
			end
			return nil
		end
		local goal, waits, stuck = to, 0, false
		q:during(0, 14, function(k, _, dt)
			if not there then
				stands(from, to, 2)
			end
			if waits > 1.3 and not stuck then
				lift = math.min(0.6, lift + dt * 0.6)
				if ((goal - at) * FLAT).Magnitude < 1.6 then
					local next_ = round()
					goal, stuck = next_ or goal, next_ == nil
				end
			end
			waits += if goes(goal, 3.5, dt) then dt else 0
			if s then
				s.looks = true
			end
			shows(dt)
			if Fright.sees(w, high(at), if stuck then EDGE else PICTURE) then
				asks()
			elseif off(at) > 24 then
				q:ends(q.t) -- (they have gone on, and never knew)
			elseif k >= 1 or waits > 3.4 then
				-- there is no way round them. Even now they may turn round
				w.say("Breath", "behind", 1.4, 0.8)
				q:cut()
				q:during(0, 1.3, function(j, _, dt_)
					shows(dt_)
					if Fright.sees(w, high(at), EDGE) then
						asks()
					elseif j >= 1 then
						nowhere()
					end
				end)
			end
		end)
		scene = q
		mine = not w.loud("edwin", q)
		if mine and not sure then
			scene = nil
			return false
		end
		return true
	end

	-- (The third time.) They are in his house, and he stands in the doorway.
	local function knocks()
		local q = Reel.new()
		local floor = DOOR + OUT * math.max(0.9, 4.6 - (w.feet() - DOOR):Dot(-OUT))
		q:always(function()
			scene = nil
			lays(floor, 0.08)
			nowhere()
			now("over")
		end)
		for _, t in { 0, 0.42, 5, 5.42 } do
			q:at(t, function()
				w.say("KnockWood", POST, 0.9, 1.1)
			end)
		end
		q:during(0, 14, function(k, t, _)
			if not there then
				there, at, face = true, Vector3.new(floor.X, w.ground(floor + UP) or DOOR.Y, floor.Z), -OUT
				s = w.shades.body(BODY)
				if not s then
					Reel.stop(q)
					return
				end
				w.shades.put(s, at, at + face, STANCE, HOW)
			end
			yields()
			bears()
			if k >= 1 then
				quench(0.3)
			elseif t > 0.3 and Fright.sees(w, high(at), PICTURE) then
				q:cut()
				q:at(1.4, function()
					w.say("Breath", high(at), 1.2, 0.8)
				end)
				local dim = false
				q:during(0, 5, function(_, u, _)
					if there then
						s.stare, s.tilt, s.bow = between(u, 0.1, 0.4), 15 * between(u, 1, 1.9), 9 * between(u, 1.3, 2.1)
						yields()
						bears()
						if not dim and (u > 2.2 or soon() < 3.5) then
							local fall = if soon() < 3.5 then 0.12 else 0.35
							dim = black(0.6, 1.6, fall)
							quench(fall)
						end
						if (dim and hidden()) or u > 4 then
							lays(floor, 0.08)
							nobody()
						end
					end
				end)
			end
		end)
		scene, mine = q, false
		if not w.loud("edwin", q) then
			scene = nil
		end
	end

	--======================================================================
	-- WHAT HE DOES
	--======================================================================
	local doing: { [string]: (dt: number) -> () } = {}

	-- It stands in the wood, and has not moved.
	function doing.wood(dt: number)
		if given then
			-- (his lantern burns where he has left it for them)
			if off(given) > 10 and Fright.unseen(w, given, EDGE) and (off(given) > 26 or fire("Burns")) then
				given = nil
				nowhere()
				out = w.now()
			end
			return
		elseif there then
			shows(dt)
			if off(at) < NIGH then
				w.say("Puff", Lamp.flame(lamp), 1.2)
				quench(0.1)
				now("dark")
				return
			end
		elseif safe and w.now() - out > 5 and off(STOOD) > AGAIN and Fright.unseen(w, high(STOOD)) then
			stands(STOOD, DOOR, 1.2)
		end
		if #wood == 0 and off(STOOD) < 60 and Fright.unseen(w, STOOD) then
			lays(STOOD + Vector3.new(1.4, 0, 1.6), 1)
		elseif off(STOOD) < 8 and Fright.sees(w, STOOD + UP * 0.6, 40) then
			seen += dt
			called = called or (seen > 0.8 and not met)
		end
		if called and safe and w.now() - out > 0.8 then
			now("nearer")
		end
	end

	-- They have come near, and it is out. He stands there still.
	function doing.dark(dt: number)
		if s then
			s.looks, s.stare = true, between(-off(at), -16, -11)
		end
		shows(dt)
		if soon() < 5.5 or hidden() or since > 6 then
			leaves("wood")
		end
	end

	-- Whenever they do not look it is nearer.
	local step = 0
	function doing.nearer(dt: number)
		if not there then
			-- (who has found his wood: he stands on their way back)
			step = if off(STOOD) < AGAIN then 1 else step
			unseen += dt
		else
			shows(dt)
			local eye, flame = w.eye(), Lamp.flame(lamp)
			if off(at) < 8 then
				leaves("wood")
				return
			elseif off(at) < 11 and Fright.sees(w, high(at), 40) and meets(at, at) then
				return -- (they went up to him: well then)
			elseif Fright.sees(w, flame, 36) then
				seen, unseen = seen + dt, 0
			elseif eye.LookVector:Dot((flame - eye.Position).Unit) < 0.47 then
				unseen += dt
			end
		end
		if since > 60 and unseen > 0 then
			nowhere()
			called, out = false, w.now()
			now("wood")
		elseif (unseen > UNTIL or (unseen > AWAY and (seen > LOOKED or not there))) and may() then
			local feet, eye, far = w.feet(), w.eye().Position, NEARER[step + 1]
			if not far then
				local from, to = back()
				if from and to and not w.quiet() then
					nowhere()
					meets(from, to)
				end
				return
			end
			-- the next place: that way, in clear sight, and where they do not look just now
			local way = level((if there then at elseif step == 0 then STOOD else DOOR) - feet)
			local p = room(w, feet, Fright.turned(way, SIDES[n % #SIDES + 1]), far)
			if p and Fright.unseen(w, high(p)) and not w.cast(eye, high(p) - eye) and not w.cast(eye, p + UP * 2.4 - eye) then
				step += 1
				stands(p, feet, 1.4, if NEARER[step + 1] then 0 else 0.75) -- (the last time he holds it up, to see who is there)
				if s then
					s.looks = true
				end
				seen, unseen = 0, 0
			end
		end
	end

	-- They light the fire, and their back is to the wood.
	local stop, held = STOOD, 0
	function doing.fire(dt: number)
		if goes(stop, 3.6, dt) then
			face = toward(face, level(w.feet() - at), 120 * dt)
		end
		shows(dt)
		held = if w.hold() then 0 else held + dt
		if Fright.sees(w, high(at), PICTURE) then
			seen += dt
			if not met then
				meets(at, at, true)
			elseif seen > 1.4 or soon() < 3.5 then
				leaves("wood")
			end
		elseif fire("Catches") or held > 1.4 then
			w.say("Squeal", lamp.point, 0.6)
			leaves("wood")
		end
	end

	-- The light that has not moved in three nights.
	local goal, rest = 1, 0
	function doing.comes(dt: number)
		local leg = HOME[goal]
		if soon() < 3.5 then
			leaves("within")
			return
		elseif rest > 0 then
			rest -= dt
			face = toward(face, level((if rest < 0.7 then DOOR else FIRE) - at), 130 * dt)
		elseif not leg then
			now("door")
		elseif goes(leg.to, leg.speed, dt) then
			goal, rest = goal + 1, leg.rest or 0
		end
		shows(dt)
	end

	function doing.door(dt: number)
		if soon() < 3.5 then
			leaves("within")
			return
		end
		local t, was = since, since - dt
		if t > 4 then
			if goes(WITHIN, 2.6, dt) then
				now("within")
			elseif (at - DOOR):Dot(-OUT) > 1 then
				hums(false)
			end
			shows(dt)
			return
		end
		-- (he looks round to them, and is not surprised any more)
		local round = between(t, 2.4, 2.9) - between(t, 3.5, 4)
		face = toward(face, if round > 0.1 then toward(-OUT, level(w.eye().Position - at), 70) else -OUT, 160 * dt)
		if s then
			-- his other hand, a fist, to the post
			local up = between(t, 0.05, 0.4) - between(t, 1.1, 1.6)
			local from = math.min(math.abs(t - 0.5), math.abs(t - 0.95), 0.22) * 2.6
			s.hands.Left = { at = POST + OUT * from, fingers = (UP - OUT * 0.5).Unit, palm = -ALONG, weight = up }
			s.open = { Left = up }
			s.looks, s.stare = round > 0, 0.6 * round
		end
		shows(dt)
		for _, hit in { 0.5, 0.95 } do
			if t >= hit and was < hit then
				w.say("KnockWood", POST, 0.8, 1.15)
			end
		end
		hums(t > 1.9)
	end

	-- He is home. His light stands in the doorway until they come to see.
	function doing.within(dt: number)
		if there then
			shows(dt)
			seen += if off(DOOR) < 15 and Fright.sees(w, high(at), 44) then dt else 0
			if seen > 0.6 or soon() < 5 then
				going = false
				now("rest")
			end
		elseif safe and off(WITHIN) > 12 and Fright.unseen(w, high(WITHIN)) then
			-- (whoever has run at him before his door finds nobody in there either: not until they go)
			stands(WITHIN, WITHIN - OUT, 1.4)
		end
	end

	-- He turns round to them, and nods: it was they who lit the fire.
	function doing.rest(dt: number)
		face = toward(face, level(w.eye().Position - at), 170 * dt)
		if s then
			s.looks, s.stare, s.bow = true, 0.8 * between(since, 0.4, 1), 30 * (between(since, 1.6, 2.2) - between(since, 2.4, 3.1))
		end
		shows(dt)
		local runs = soon() < 3.5
		if not going and (since > 3.3 or runs) then
			-- (slowly; quick only for whoever runs at him, and not while their light is still coming back)
			local fall = if runs and w.dark.share() > 0.98 then 0.12 else 0.9
			quench(fall)
			going = black(0.5, 1.9, fall)
		elseif (going and hidden()) or since > 7 then
			nowhere()
			lays(WITHIN - ALONG * 1.2, 0.08)
			cold = WITHIN + ALONG * 1.1
			now("over")
		end
	end

	-- His lantern stands on the floor, and is cold.
	function doing.over()
		Lamp.stand(lamp, cold, OUT)
	end

	function doing.lost(dt: number)
		-- (farther off nobody sees him without his light, unless the fire's is on him)
		local near = off(at) < 20 or (fire("Burns") and ((at - FIRE) * FLAT).Magnitude < 26)
		if near and not going and not Fright.unseen(w, high(at), EDGE) then
			going = black(0.45, 1.1, 0.08)
		end
		shows(dt)
		if hidden() or since > (if near then 3 else 1) then
			nowhere()
			now(after)
		end
	end

	-- (The third time.) A light in the hut, and somebody hums.
	local sung = false
	function doing.house(dt: number)
		Lamp.stand(lamp, cold, OUT)
		if not lamp.lit and Fright.unseen(w, cold) then
			Lamp.light(lamp, 1.5, 16)
		end
		local from = w.feet() - DOOR
		local deep = from:Dot(-OUT)
		local inside = deep > 0.4 and deep < 6.6 and math.abs(from:Dot(ALONG)) < 3.6
		if hum and (inside or off(DOOR) < 5 or not safe) then
			hums(false)
		elseif not sung and safe and off(DOOR) < 30 then
			sung = true
			hums(true)
		end
		seen = if inside and Fright.unseen(w, high(DOOR), EDGE) then seen + dt else 0
		if seen > 0.9 and safe and not w.quiet() then
			seen = 0
			knocks()
		end
	end

	--======================================================================
	-- WHAT CALLS HIM
	--======================================================================
	local came = 0 -- how often he stood behind them at the fire
	local function calls(dt: number)
		-- they have read the slate, and look up. (The second time nobody has to read of him.)
		local title, hand = w.page(), w.hold()
		if title == TITLE and off(SLATE) < 16 then
			read = true
		elseif (read and not title) or (which == 1 and there and since > 5 and off(FIRE) < 34) then
			read, called = false, called or not met
		end
		if given then
			return
		end
		held = if hand and hand.name == "FirePrompt_camp" then held + dt else 0
		if held > 0.35 and came < 2 and safe and w.facts.fires ~= 2 and (not there or Fright.unseen(w, high(at), EDGE)) and may() then
			-- they light the fire. (At the third the Huntsman's own steps come up: Trial/Huntsman)
			local from, to = back()
			if from and to then
				came += 1
				stands(from, to, 2)
				stop, held = to, 0
				w.dark.dim(0.5, 1.7, 0.9, 1)
				now("fire")
			end
		elseif fire("Burns") and since > 2 and not w.quiet() then
			if off(FIRE) > 70 then
				nowhere()
				now("within")
			elseif not there then
				if safe and (off(STOOD) > 46 or Fright.unseen(w, high(STOOD))) then
					stands(STOOD, DOOR, 1.2)
				end
			elseif since > 8 or Fright.sees(w, Lamp.flame(lamp), 45) then
				w.say("Branch", at, 0.8)
				goal, rest = if ((at - HOME[2].to) * FLAT).Magnitude < 18 then 2 else 1, 0
				now("comes")
			end
		end
	end

	if which == 2 then
		phase = "house"
	end
	r:during(0, HOUR, function(_, _, dt)
		local homeward = phase == "comes" or phase == "door"
		local _, him = w.hunter()
		safe = him >= (if homeward then NEARLY else HUNTER)
		if scene then
			if mine and safe then
				Reel.step(scene, dt)
			elseif mine then
				black(0.3, 0.6, 0.05)
				Reel.stop(scene)
			end
			return
		end
		since += dt
		if there and not safe and phase ~= "lost" then
			leaves(if homeward or phase == "within" or phase == "rest" then "within" else "wood")
		end
		if phase == "wood" or phase == "nearer" then
			calls(dt)
		end
		doing[phase](dt)
	end)
	return r
end

return Edwin :: Fright.Module
