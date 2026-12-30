--!strict
--[[
	FrightsB.spec
	The hands: the one out of the ground (Hand), those out of both walls (BothWalls), the one that helps to pull (Shoulder), the one at
	the bars (Cell), and what they have in common (Fear/Arms). The rules that hold for all frights are asked by FrightStage; here is
	what each of these is FOR: that it is where he looks when it is to be seen, and never before; that it answers what he does.

	Location: TestService.Tests.FrightsB.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fear = ReplicatedStorage.Shared.Fear
local Arms: any = require(Fear.Arms)
local BothWalls: any = require(Fear.Frights.BothWalls)
local Cell: any = require(Fear.Frights.Cell)
local Hand: any = require(Fear.Frights.Hand)
local Reel = require(Fear.Reel)
local Shoulder: any = require(Fear.Frights.Shoulder)
local Stage = require(script.Parent.FrightStage)

local FLOOR = -70
local flat = Vector3.new(1, 0, 1)
local BACK = Vector3.new(0, 0, 1)

-- How far from the middle of their picture (degrees); and is it in it at all?
local function off(s: any, at: Vector3): number
	return math.deg(math.acos(math.clamp(s.look:Dot((at - s.eye().Position).Unit), -1, 1)))
end
local function pictured(s: any, at: Vector3): boolean
	local p = s.eye():PointToObjectSpace(at)
	return p.Z < -0.1 and math.abs(p.Y) < -p.Z * 0.84 and math.abs(p.X) < -p.Z * 1.49
end

local function turned(way: Vector3, degrees: number): Vector3
	return CFrame.Angles(0, math.rad(-degrees), 0):VectorToWorldSpace(way)
end

-- What has been heard of `name`, in its order.
local function heard(s: any, name: string): { any }
	local list = {}
	for _, one in s.all do
		if one.name == name then
			table.insert(list, one)
		end
	end
	return list
end

local function used(s: any): { any }
	local list = {}
	for _, b in s.bodies do
		if b.used then
			table.insert(list, b)
		end
	end
	return list
end

-- The holes that are open just now: the middle of each.
local function holes(s: any): { Vector3 }
	local list: { Vector3 } = {}
	for _, p in s.root:GetChildren() do
		if p.Name == "Breach" and p:IsA("BasePart") and p.Transparency < 1 and p.Size.Y > 0.3 then
			local new = true
			for _, at in list do
				new = new and (at - p.Position).Magnitude > 0.7 -- (three plates are one hole)
			end
			if new then
				table.insert(list, p.Position)
			end
		end
	end
	return list
end

-- The hand of one that has only one out.
local function handOf(b: any): any
	return b and (b.hands.Right or b.hands.Left)
end

-- How far apart two points are on the level.
local function apart(a: Vector3, b: Vector3): number
	return ((a - b) * flat).Magnitude
end

-- What he does: walks on, and at some second something else.
type Does = { walk: number, seen: number?, stops: number?, turns: number?, area: string?, degrees: number? }
local function does(d: Does): (any, number) -> ()
	return function(s: any, t: number)
		s.walk = if d.stops and t >= d.stops then 0 else d.walk
		s.look = if d.turns and t >= d.turns then turned(-BACK, d.degrees or 180) else -BACK
	end
end

return function(t: any)
	--======================================================================
	-- WHAT THEY HAVE IN COMMON
	--======================================================================
	t.test("Arms: whoever looks at a hand that comes for him sees its palm", function()
		local mouth, out, up = Vector3.new(4, -66, 0), Vector3.new(-1, 0, 0), Vector3.yAxis
		for _, z in { -6, 6 } do
			local s = Stage.new()
			local eye = Vector3.new(0, -65.4, z)
			local a = Arms.new(s.w, "dead_buried", mouth, out, eye)
			a.deep = 0.05
			Arms.place(a)
			Arms.lead(a, a.side, mouth + out * 1.4, eye, -0.8)
			local hand = handOf(a.s)
			assert(hand.palm:Dot((eye - hand.at).Unit) > 0.2, ("from z %d it shows him the back of its hand"):format(z))
			assert(Arms.side(mouth, out, up, eye) == a.side, "and it is the arm that `side` names")
			Arms.away(s.w, a)
			assert(not a.s.used, "it has gone back")
			Stage.close(s)
		end
	end)

	t.test("Arms: a hand goes no farther than its arm, and never into him", function()
		local s = Stage.new({ seed = 5 })
		local eye = s.eye().Position
		local a = Arms.new(s.w, "dead_buried", Vector3.new(4, -65.5, -2), Vector3.new(-1, 0, 0), eye)
		a.deep = -0.75
		Arms.place(a)
		local shut = 0
		for i = 1, 400 do
			-- (he walks past it, close by)
			local at = eye + Vector3.new(0.8, 0, 4 - i / 40)
			if Arms.feel(a, a.side, 1 / 60, at - Vector3.new(0, 0.75, 0), at, 1.8, 1) then
				shut += 1
			end
			local hand = a.s.hands[a.side]
			assert((hand.at - Arms.shoulder(a, a.side)).Magnitude < 1.65, "it is longer than an arm")
			assert(math.abs(hand.fingers:Dot(hand.palm)) < 0.02 and math.abs(hand.palm.Magnitude - 1) < 0.02, "its palm is not square to its fingers")
			assert(i < 30 or apart(hand.at, at) > 1.5, ("it is %.2f studs from the middle of his body"):format(apart(hand.at, at)))
		end
		assert(shut >= 5, "and it shuts on nothing again and again")
		Arms.away(s.w, a)
		Stage.close(s)
	end)

	t.test("Arms: a hole opens and falls shut, and nothing is left of it", function()
		local s = Stage.new()
		local b = Arms.breach(s.w, Vector3.new(4, -66, -5), Vector3.new(-1, 0, 0))
		assert(#holes(s) == 0, "shut")
		Arms.widen(b, 1, 1)
		assert(#holes(s) == 1, "open")
		Arms.widen(b, 0, 0)
		assert(#holes(s) == 0, "shut again")
		Arms.shut(b)
		Arms.widen(b, 1, 1) -- (for good: this does nothing any more)
		assert(not s.root:FindFirstChild("Breach"), "and gone")
		Stage.close(s)
	end)

	t.test("Arms: what is made unseen of a body is seen again when it is put away", function()
		local s = Stage.new()
		local a = Arms.new(s.w, "dead_buried", Vector3.new(4, -66, -5), Vector3.new(-1, 0, 0), s.eye().Position)
		local model = Instance.new("Model")
		local parts: { [string]: Part } = {}
		local clears: { [string]: number } = { Head = 0, RightHand = 0, RightHandSkin = 0.2, Torn = 1 }
		for name, clear in clears do
			local p = Instance.new("Part")
			p.Name, p.Transparency = name, clear
			p.Parent = model
			parts[name] = p
		end
		a.s.model = model
		Arms.bare(a, { "RightHand" })
		assert(parts.Head.Transparency == 1 and parts.RightHand.Transparency == 0, "only its hand")
		assert(math.abs(parts.RightHandSkin.Transparency - 0.2) < 1e-6, "and what is on it")
		Arms.away(s.w, a)
		assert(parts.Head.Transparency == 0 and parts.Torn.Transparency == 1, "all of it as it was")
		model:Destroy()
		Stage.close(s)
	end)

	--======================================================================
	-- THE HAND
	--======================================================================
	local function hand(d: Does, calm: boolean?, more: any?): any
		local o: any = { seed = 3, seen = d.seen or 0, walk = d.walk, calm = calm, area = d.area }
		for key, value in more or {} do
			o[key] = value
		end
		return Stage.new(o)
	end
	local function rules(name: string, all: { [string]: Does }, most: number)
		for how, d in all do
			Stage.rules(name .. ", " .. how, function(calm: boolean)
				local s = hand(d, calm)
				return s, function()
					return Hand.begin(s.w)
				end
			end, does(d), most)
		end
	end

	t.test("Hand: the rules hold, the first time: who walks on, who runs", function()
		rules("Hand", { ["walked on"] = { walk = 14 }, ["run over"] = { walk = 23 } }, 9)
	end)
	t.test("Hand: the rules hold, the first time: who stops, who turns away", function()
		rules("Hand", { stopped = { walk = 14, stops = 0.15 }, ["stopped late"] = { walk = 14, stops = 0.75 }, ["left alone"] = { walk = 14, turns = 0.15 } }, 9)
	end)
	t.test("Hand: the rules hold, the second time and the fourth", function()
		rules("Hand 1", { ["walked away from"] = { walk = 14, seen = 1 }, ["turned to"] = { walk = 14, seen = 1, stops = 0.5, turns = 0.6 } }, 9)
		rules("Hand 3", { ["wherever he goes"] = { walk = 14, seen = 3 } }, 6)
	end)
	t.test("Hand: the rules hold, the third time", function()
		rules("Hand 2", {
			["walked onto"] = { walk = 12, seen = 2 }, ["looked at"] = { walk = 12, seen = 2, stops = 0.3 }, ["looked at late"] = { walk = 4, seen = 2 },
			["looked away from"] = { walk = 12, seen = 2, stops = 0.3, turns = 1 }, ["in the wood"] = { walk = 14, seen = 2, area = "wood" },
		}, 16)
	end)

	t.test("Hand: it breaks out before his feet, in his picture, with time to see it and none to stop", function()
		for _, walk in { 12, 16, 24 } do
			local s = hand({ walk = walk })
			local reel = Hand.begin(s.w)
			assert(reel, "there is room")
			local seen = 0 -- seconds from when it is out until it has him
			Stage.run(s, reel, 6, function()
				local arm = handOf(used(s)[1])
				if s.said.EarthBreaks and arm and arm.at.Y > FLOOR + 0.5 and not s.said.BlowSoft and pictured(s, arm.at) then
					seen += 1 / 60
				end
			end)
			local out, blow = heard(s, "EarthBreaks"), heard(s, "BlowSoft")
			assert(#out == 1 and #blow == 1, "it breaks out once, and takes him once")
			assert(heard(s, "Grains")[1].t < out[1].t, "the earth has moved first")
			assert(seen > 0.36 and seen < 0.6, ("walking %d he sees it for %.2f s"):format(walk, seen))
			assert(apart(blow[1].where, out[1].where) < 3.4, "and is taken where it is")
			assert(s.kicks == 1 and s.jolts == 1, "he stumbles once")
			assert(#used(s) == 0 and #holes(s) == 0, "and then the earth is as it was")
			Stage.close(s)
		end
	end)

	t.test("Hand: it breaks out where he goes, and not where he looked", function()
		-- (a hall; he looks aside when it is asked for, and goes on straight)
		local wide = { { Vector3.new(-30, FLOOR, 40), Vector3.new(30, FLOOR + 9.6, -60) } }
		for _, degrees in { -24, 24 } do
			local s = Stage.new({ seed = 2, walk = 15, look = turned(-BACK, degrees), hollows = wide })
			local reel = Hand.begin(s.w)
			Stage.run(s, reel, 5, function(_, at: number)
				s.look = if at < 0.03 then turned(-BACK, degrees) else -BACK
			end)
			local out = s.said.EarthBreaks
			assert(out, "it breaks out")
			assert(math.abs(out.where.X - s.feet.X) < 1.8, ("%.1f studs beside his way"):format(math.abs(out.where.X - s.feet.X)))
			assert(s.said.BlowSoft, "and takes him")
			Stage.close(s)
		end
	end)

	t.test("Hand: whoever stops at the first sound has it before his eyes", function()
		local s = hand({ walk = 14 })
		local reel = Hand.begin(s.w)
		local shown = 0
		Stage.run(s, reel, 9, function(_, at: number)
			s.walk = if at < 0.12 then 14 else 0
			local arm = handOf(used(s)[1])
			if arm and arm.at.Y > FLOOR + 1 then
				shown += 1 / 60
				local far = apart(arm.at, s.feet)
				assert(far > 3 and far < 7, ("it is %.1f studs from him"):format(far))
				assert(off(s, arm.at) < 45, "and not in his picture")
			end
		end)
		assert(#heard(s, "EarthBreaks") == 1 and s.said.EarthBreaks.t - s.all[1].t < 1.9, "it breaks out, and soon")
		assert(shown > 1.4, ("he sees it for %.1f s"):format(shown))
		assert(not s.said.BlowSoft and s.kicks == 0, "it has nobody to take hold of")
		Stage.close(s)
	end)

	t.test("Hand: whoever turns away from the first sound has only heard it", function()
		local s = hand({ walk = 14 })
		local long = Stage.run(s, Hand.begin(s.w), 9, does({ walk = 14, turns = 0.12 }))
		assert(#s.all == 1 and #s.bodies == 0 and s.dims == 0 and s.jolts == 0, "the earth has moved, and that is all")
		assert(long < 6, "and it is over")
		Stage.close(s)
	end)

	t.test("Hand, the second time: his foot is held at once; he turns round, and there it is, and then another before him", function()
		local s = hand({ walk = 14, seen = 1 })
		local reel = Hand.begin(s.w)
		local first: any, second: any = nil, nil
		local look = 0
		Stage.run(s, reel, 9, function(_, at: number)
			s.walk = if at < 0.6 then 14 else 0
			s.look = if at < 0.7 then -BACK else BACK
			if at > 0.75 then
				for _, b in used(s) do
					local arm = handOf(b)
					if arm and arm.at.Y > FLOOR + 1 then
						if not first then
							first = arm.at
							assert(off(s, first) < 40, "he does not see it when he turns round")
						elseif apart(arm.at, first) > 2 and not second then
							second = arm.at
							look = at
						end
					end
				end
			end
		end)
		assert(s.all[1].name == "EarthBreaks" and s.all[1].t - s.t < 0, "there is no sound before it")
		assert(s.said.BlowSoft and heard(s, "BlowSoft")[1].t - s.all[1].t < 0.25, "it has his foot at once")
		assert(first and second, "one behind him, and another")
		assert(apart(second, s.feet) < apart(first, s.feet) - 1 and off(s, second) < 45, "the second nearer, right before him")
		assert(look > 1.1 and look < 2.6, ("while he looks at the first (%.1f s)"):format(look))
		Stage.close(s)
		-- whoever goes on knows nothing of a second one
		s = hand({ walk = 14, seen = 1 })
		Stage.run(s, Hand.begin(s.w), 9)
		assert(#heard(s, "EarthBreaks") == 1, "nobody comes for one who goes on")
		Stage.close(s)
	end)

	t.test("Hand, the third time: it is there already, at the edge of his light, and takes who comes near", function()
		local s = hand({ walk = 12, seen = 2 })
		local reel = Hand.begin(s.w)
		local b = used(s)[1]
		assert(b and #holes(s) == 1 and #s.all == 0, "an arm stands out of the earth, and nothing was heard")
		assert(apart(holes(s)[1], s.feet) > 11.5, "he has not seen it come")
		Stage.run(s, reel, 9)
		assert(s.said.BlowSoft and s.kicks == 1 and not s.said.EarthBreaks, "it has his foot")
		Stage.close(s)
		-- in the wood he would see from afar that none stood there: there it comes as at the first time
		s = hand({ walk = 14, seen = 2, area = "wood" })
		reel = Hand.begin(s.w)
		assert(#s.bodies == 0, "nobody stands in the wood")
		Stage.run(s, reel, 9)
		assert(s.said.Leaves and s.said.EarthBreaks and not s.said.Grains, "it is leaves that move")
		Stage.close(s)
	end)

	t.test("Hand, the third time: whoever stops and looks at it is seen; whoever looks away does not find it again", function()
		local s = hand({ walk = 12, seen = 2 })
		local reel = Hand.begin(s.w)
		local before, after: any, low = nil :: any, nil, 1
		Stage.run(s, reel, 9, function(_, at: number)
			s.walk = if at < 0.35 then 12 else 0
			local arm = handOf(used(s)[1])
			if arm then
				local to = (s.eye().Position - arm.at).Unit
				if at > 0.9 and at < 1.1 then
					before = { palm = arm.palm:Dot(to), high = arm.at.Y, tips = arm.fingers.Y, open = used(s)[1].open }
				elseif #heard(s, "Neck") == 4 and not s.said.Drag then
					after = { palm = arm.palm:Dot(to), high = arm.at.Y, tips = arm.fingers.Y }
				end
			end
			low = math.min(low, s.w.dark.share())
		end)
		assert(before and after, "it is lifted")
		assert(before.tips < 0.35 and before.palm < 0, ("first it hangs, and is not turned to him (%.2f, %.2f)"):format(before.tips, before.palm))
		assert(after.palm > 0.6 and after.tips > 0.5 and after.high > before.high, ("then its palm is before him (%.2f, %.2f)"):format(after.palm, after.tips))
		assert(low < 0.5 and s.jolts == 0, "his flame sinks, and nothing is thrown")
		Stage.close(s)

		s = hand({ walk = 12, seen = 2 })
		reel = Hand.begin(s.w)
		Stage.run(s, reel, 9, function(_, at: number)
			s.walk = if at < 0.3 then 12 else 0
			s.look = if at > 0.9 and at < 1.6 then BACK else -BACK
			if at > 1.62 then
				assert(#used(s) == 0 and #holes(s) == 0, "he looks again, and there is nothing")
			end
		end)
		assert(not s.said.Neck and s.dims == 0, "and nothing has happened")
		Stage.close(s)
	end)

	t.test("Hand, the fourth time: it strikes from below just where he stands, wherever that is", function()
		local s = hand({ walk = 14, seen = 3 })
		local at: { Vector3 } = {}
		local n = 0
		Stage.run(s, Hand.begin(s.w), 8, function()
			local all = heard(s, "BlowSoft")
			if #all > n then
				n = #all
				table.insert(at, all[n].where)
				assert(apart(all[n].where, s.feet) < 1 and all[n].where.Y < FLOOR - 1, "under his feet")
			end
		end)
		assert(n == 4 and apart(at[1], at[4]) > 15, "four times, and it comes along with him")
		assert(#s.bodies == 0 and #holes(s) == 0 and s.dims == 0, "nobody is seen")
		Stage.close(s)
	end)

	t.test("Hand: where there is no room for it nothing is touched", function()
		local function none(why: string, options: any, change: ((any) -> ())?)
			for _, seen in { 0, 1, 2 } do
				local o = table.clone(options)
				o.seen, o.seed = seen, 3
				local s = Stage.new(o)
				if change then
					change(s)
				end
				local before = #s.root:GetDescendants()
				local reel = Hand.begin(s.w)
				-- (the second time it is right behind him, and needs neither a way ahead nor somebody who walks)
				if not (seen == 1 and options.behind) then
					assert(reel == nil, ("%s, time %d: it comes all the same"):format(why, seen + 1))
				elseif reel then
					Reel.stop(reel)
				end
				assert(#s.all == 0 or seen == 1, why .. ": something was heard")
				assert(#used(s) == 0 and #s.root:GetDescendants() == before, why .. ": something was left there")
				Stage.close(s)
			end
		end
		local short = { { Vector3.new(-4, FLOOR, 40), Vector3.new(4, FLOOR + 9.6, -5) } }
		none("he stands", { walk = 0, hollows = short, behind = true })
		none("a wall is near", { walk = 14, hollows = short, behind = true })
		none("stone lies there", { walk = 14 }, function(s)
			local stone = Instance.new("Part")
			stone.Parent = s.root
			s.w.cast = function(from: Vector3, way: Vector3): any
				local hit = s.cast(from, way)
				if hit then
					hit.thing = stone
				end
				return hit
			end
		end)
		none("a friend stands there", { walk = 14 }, function(s)
			for z = 2, -28, -3 do
				table.insert(s.others, Vector3.new(0, FLOOR, z))
			end
		end)
		none("the real ones come out of the ground there", { walk = 14 }, function(s)
			for i = 1, 5 do
				Stage.put(s, "Marks.nest" .. i, CFrame.new(3, -70, 4 - 6 * i))
				Stage.put(s, "Marks.Rise" .. i, CFrame.new(-3, -70, 2 - 6 * i))
			end
		end)
	end)

	t.test("Hand: if there is no body free the earth has moved, and that is all", function()
		for _, seen in { 0, 1, 2 } do
			local s = hand({ walk = 14, seen = seen })
			s.Shades.body = function()
				return nil
			end
			local reel = Hand.begin(s.w)
			assert((reel ~= nil) == (seen == 0), "the first time it is only known when it is to break out")
			if reel then
				assert(Stage.run(s, reel, 9) < 5, "it ends")
				assert(#s.all == 1 and s.dims == 0, "one sound")
			end
			assert(#holes(s) == 0 and not s.root:FindFirstChild("Breach"), "nothing is left")
			Stage.close(s)
		end
	end)

	--======================================================================
	-- OUT OF BOTH WALLS
	--======================================================================
	-- A passage as narrow as those of the maze, and long.
	local function passage(d: Does, calm: boolean?, more: any?): any
		local o: any = { seed = 4, seen = d.seen or 0, walk = d.walk, calm = calm, hollows = { { Vector3.new(-4, FLOOR, 60), Vector3.new(4, FLOOR + 9.6, -190) } } }
		for key, value in more or {} do
			o[key] = value
		end
		return Stage.new(o)
	end
	local function narrow(name: string, all: { [string]: Does }, most: number)
		for how, d in all do
			Stage.rules(name .. ", " .. how, function(calm: boolean)
				local s = passage(d, calm)
				return s, function()
					return BothWalls.begin(s.w)
				end
			end, does(d), most)
		end
	end
	-- The nearest face in his picture, of those that have come out of the wall; and how near it is.
	local function face(s: any): (Vector3?, number)
		local best: Vector3?, far = nil, math.huge
		for _, b in used(s) do
			local at = s.Shades.head(b)
			local d = (at - s.eye().Position).Magnitude
			if b.bow > 20 and d < far and pictured(s, at) then
				best, far = at, d
			end
		end
		return best, far
	end

	t.test("BothWalls: the rules hold, the first time: who goes on, who stops", function()
		narrow("BothWalls", { ["gone through"] = { walk = 14 }, ["stopped in"] = { walk = 14, stops = 1 } }, 13)
	end)
	t.test("BothWalls: the rules hold, the first time: who runs, who turns and runs", function()
		narrow("BothWalls", { ["run through"] = { walk = 23 }, ["fled from"] = { walk = 20, turns = 0.9 } }, 13)
	end)
	t.test("BothWalls: the rules hold, the second time", function()
		narrow("BothWalls 1", {
			["never known"] = { walk = 12, seen = 1 }, ["looked back"] = { walk = 12, seen = 1, stops = 3, turns = 3.1 },
			["walked back into"] = { walk = 14, seen = 1, turns = 3 },
		}, 14)
	end)
	t.test("BothWalls: the rules hold, the third time and the fourth", function()
		narrow("BothWalls 2", { ["gone between"] = { walk = 12, seen = 2 }, ["stood before"] = { walk = 12, seen = 2, stops = 0.6 } }, 21)
		narrow("BothWalls 3", { ["gone on"] = { walk = 12, seen = 3 } }, 6)
	end)

	t.test("BothWalls: it asks for a narrow passage, and for somebody who goes along it", function()
		local s = passage({ walk = 12 }, false, { at = Vector3.new(0, FLOOR, 20) })
		local spot = BothWalls.spot(s.w)
		assert(spot and spot.key and spot.way, "here it is narrow")
		assert(BothWalls.spot(s.w) == nil, "and it does not look again before he has gone on")
		Stage.run(s, nil, 0.5)
		assert(BothWalls.spot(s.w), "but then")
		Stage.run(s, nil, 0.5, function()
			s.walk = 5
		end)
		assert(BothWalls.spot(s.w) == nil, "not for one who all but stands")
		Stage.close(s)
		local wide = { { Vector3.new(-6, FLOOR, 60), Vector3.new(6, FLOOR + 9.6, -190) } }
		s = passage({ walk = 12 }, false, { at = Vector3.new(0, FLOOR, 30), hollows = wide })
		assert(BothWalls.spot(s.w) == nil and BothWalls.begin(s.w) == nil, "twelve studs wide he would walk past it")
		assert(#s.all == 0 and #s.root:GetDescendants() <= 1, "and nothing is touched")
		Stage.close(s)
		s = passage({ walk = 12 }, false, { at = Vector3.new(0, FLOOR, -183) })
		assert(BothWalls.spot(s.w) == nil and BothWalls.begin(s.w) == nil, "nor before the end of a passage")
		Stage.close(s)
	end)

	t.test("BothWalls, the first time: they break out before whoever goes on, on both sides, and give way to him", function()
		for _, walk in { 13, 22 } do
			local s = passage({ walk = walk })
			local reel = BothWalls.begin(s.w, BothWalls.spot(s.w))
			local known: { Vector3 } = {}
			local sides, pictures, near = { [1] = 0, [-1] = 0 }, 0, math.huge
			local long = Stage.run(s, reel, 13, function()
				for _, at in holes(s) do
					local new = true
					for _, k in known do
						new = new and (k - at).Magnitude > 0.7
					end
					if new then
						table.insert(known, at)
						sides[math.sign(at.X)] += 1
						assert(s.feet.Z - at.Z > 3.4, ("one breaks out %.1f studs before him"):format(s.feet.Z - at.Z))
					end
				end
				local some = false
				for _, b in used(s) do
					for _, h in b.hands do
						if h.at.X > -3.9 and h.at.X < 3.9 then -- (it is out of the wall)
							near = math.min(near, apart(h.at, s.feet))
							some = some or pictured(s, h.at)
						end
					end
				end
				pictures += if some then 1 / 60 else 0
			end)
			assert(#known >= 5 and #known <= 7, ("walking %d: %d of them"):format(walk, #known))
			assert(sides[1] >= 2 and sides[-1] >= 2, "out of both walls")
			assert(pictures > 1.4, ("walking %d he sees their hands for %.1f s"):format(walk, pictures))
			assert(near > 1.2, ("a hand is %.2f studs from the middle of his body"):format(near))
			assert(s.said.Tear and s.said.CrySoft and not s.said.Cry, "the great one does not come for one who goes on")
			assert(s.said.Drag and s.said.Crumbs and #holes(s) == 0, "they are dragged in, and the holes fall shut")
			assert(long < 11, "and it is over")
			Stage.close(s)
		end
	end)

	t.test("BothWalls, the first time: whoever stops has one right before his face", function()
		local s = passage({ walk = 14 })
		local reel = BothWalls.begin(s.w)
		local stood: number? = nil
		local look, least = 0, math.huge
		Stage.run(s, reel, 13, function(_, at: number)
			if at > 0.8 then
				s.walk = 0
				stood = stood or s.t
			end
			local there, far = face(s)
			if s.said.Cry and there and far < 4.2 then
				look += 1 / 60
				least = math.min(least, far)
			end
		end)
		assert(s.said.Cry and stood, "it cries")
		assert(s.said.Cry.t - (stood :: number) > 0.7 and s.said.Cry.t - (stood :: number) < 1.5, ("%.1f s after he has stopped"):format(s.said.Cry.t - (stood :: number)))
		assert(look > 1.2 and least > 2, ("he sees its face for %.1f s, %.1f studs away"):format(look, least))
		assert(s.jolts == 2 and #heard(s, "Cry") == 1, "once")
		Stage.close(s)
	end)

	t.test("BothWalls, the first time: whoever turns round to run has it before him", function()
		for _, after in { 0.8, 1.3 } do
			local s = passage({ walk = 20 })
			local reel = BothWalls.begin(s.w)
			local look = 0
			Stage.run(s, reel, 13, function(_, at: number)
				s.look = if at > after then BACK else -BACK
				local there = face(s)
				if s.said.Cry and there and there.Z > s.eye().Position.Z then
					look += 1 / 60
				end
			end)
			assert(s.said.Cry and s.said.Cry.where.Z > -20 * after - 2, "it is on the side to which he runs")
			assert(look > 0.15, ("and he sees it for %.2f s"):format(look))
			Stage.close(s)
		end
	end)

	t.test("BothWalls, the second time: they are behind him, and keep up, and whoever does not look back never knows", function()
		local s = passage({ walk = 12, seen = 1 })
		local reel = BothWalls.begin(s.w)
		local most, near = 0, math.huge
		local long = Stage.run(s, reel, 14, function(_, at: number)
			local all = used(s)
			most = math.max(most, #all)
			assert(#all >= 3 or not s.said.Breath or at > 11.9, "one breathes, and they are not there")
			for _, b in all do
				assert(not pictured(s, b.real.Position) and not pictured(s, s.Shades.head(b)), "he sees one")
				if at > 6 then
					near = math.min(near, apart(b.real.Position, s.feet))
				end
			end
		end)
		assert(most >= 3 and near < 8, ("%d of them, the nearest %.1f studs behind him"):format(most, near))
		assert(not s.said.Cry and not s.said.BreathIn and s.jolts == 0 and s.dims == 0, "nothing happens")
		assert(long > 11 and long < 13, "for twelve seconds")
		Stage.close(s)
	end)

	t.test("BothWalls, the second time: whoever looks back sees them all, quite still; and then one is right before his face", function()
		-- he stops and then turns; he turns at once; he turns and walks back
		for how, d in { { 3.9, 4 }, { 4, 4 }, { 99, 4 } } do
			local s = passage({ walk = 12, seen = 1 })
			local reel = BothWalls.begin(s.w)
			local still: { [any]: Vector3 } = {}
			local many, moved = 0, 0
			local look, least = 0, math.huge
			Stage.run(s, reel, 14, function(_, at: number)
				s.look = if at > d[2] then BACK else -BACK
				s.walk = if at > d[1] then 0 else 12
				if s.said.BreathIn and s.dims < 2 then -- (until it is black)
					many = math.max(many, #used(s))
					for _, b in used(s) do
						local h = b.hands.Right
						if h then
							moved = math.max(moved, if still[b] then (h.at - still[b]).Magnitude else 0)
							still[b] = h.at
						end
					end
				end
				local there, far = face(s)
				if s.said.Cry and there and far < 3.6 then
					look += 1 / 60
					least = math.min(least, far)
				end
			end)
			assert(s.said.BreathIn and s.said.Cry, "a breath, and then the cry")
			local between = s.said.Cry.t - s.said.BreathIn.t
			assert(between > 0.35 and between < 0.95, ("%.2f s in which nothing stirs"):format(between))
			assert(many >= 3 and moved < (if how == 3 then 0.08 else 0.03), ("%d: %d of them (%.2f)"):format(how, many, moved)) -- (their faces follow him)
			assert(look > (if how == 3 then 0.15 else 0.5) and least > 1.9, ("%d: he sees its face for %.2f s, %.1f studs away"):format(how, look, least))
			assert(#used(s) == 0 and #holes(s) == 0 and s.said.Crumbs.t - s.said.Cry.t < 1.6, "gone")
			assert(#heard(s, "Cry") == 1 and s.jolts == 1 and #s.refused == 0, "once, and no light too many")
			Stage.close(s)
		end
	end)

	t.test("BothWalls, the second time: for somebody who has asked for less motion they are drawn back while he looks", function()
		local s = passage({ walk = 12, seen = 1 }, true)
		local reel = BothWalls.begin(s.w)
		local step = 0
		local last: { [any]: Vector3 } = {}
		Stage.run(s, reel, 14, function(_, at: number)
			s.look = if at > 4 then BACK else -BACK
			s.walk = if at > 3.9 then 0 else 12
			for _, b in used(s) do
				for side, h in b.hands do
					local key = tostring(b) .. side
					if s.said.BreathIn and last[key] then
						step = math.max(step, (h.at - last[key]).Magnitude)
					end
					last[key] = h.at
				end
			end
		end)
		assert(s.said.CrySoft and not s.said.Cry and s.jolts == 0, "nobody is thrown at him")
		assert(step < 0.4, ("a hand leaps %.2f studs in one picture"):format(step))
		assert(#used(s) == 0 and #holes(s) == 0 and s.said.Crumbs, "and they are gone")
		Stage.close(s)
	end)

	t.test("BothWalls, the third time: the holes are there already, and out of one hang four fingers", function()
		local s = passage({ walk = 12, seen = 2 })
		local reel = BothWalls.begin(s.w)
		local all = holes(s)
		assert(#all >= 3, "three at least")
		local sides = {}
		for _, at in all do
			assert(s.feet.Z - at.Z > 9.5, "none opens where he sees it")
			sides[math.sign(at.X)] = true
		end
		assert(sides[1] and sides[-1], "on both sides")
		Stage.run(s, reel, 0.1)
		local b = used(s)[1]
		local h = handOf(b)
		assert(#used(s) == 1 and h and not (b.hands.Right and b.hands.Left), "one hand")
		assert(4 - math.abs(h.at.X) < 0.4 and h.fingers.Y < -0.3, "it lies over the edge, and hangs")
		local at = h.at
		Stage.run(s, reel, 20, function()
			if s.said.Nails and s.t - s.said.Nails.t > 0.5 then
				assert(#used(s) == 0, "it is drawn in")
			end
		end)
		assert(s.said.Nails and apart(s.said.Nails.where, at) < 1.5, "as he comes to it")
		assert(not s.said.Cry and s.jolts == 0, "and nothing else, for one who goes on")
		Stage.close(s)
	end)

	t.test("BothWalls, the third time: whoever stands and looks into one of them is looked at", function()
		local s = passage({ walk = 12, seen = 2 })
		local reel = BothWalls.begin(s.w)
		local target: Vector3? = nil
		local look, least = 0, math.huge
		Stage.run(s, reel, 21, function()
			if not target then
				for _, at in holes(s) do
					if (at - s.eye().Position).Magnitude < 4.8 then
						target = at
					end
				end
			end
			if target then
				s.walk = 0
				s.look = (target - s.eye().Position).Unit
				local there, far = face(s)
				if there then
					look += 1 / 60
					least = math.min(least, far)
				end
			end
		end)
		assert(s.said.Cry and look > 0.5 and least < 3.4, ("it springs out (%.1f s, %.1f studs)"):format(look, least))
		assert(#used(s) == 0 and #holes(s) == 0, "and then the holes fall shut")
		Stage.close(s)
	end)

	t.test("BothWalls, the fourth time: earth from both walls, and a breath in one of them", function()
		local s = passage({ walk = 12, seen = 3 })
		Stage.run(s, BothWalls.begin(s.w), 8)
		local left, right = false, false
		for _, name in { "Grains", "Crumbs" } do
			for _, one in heard(s, name) do
				left, right = left or one.where.X < 0, right or one.where.X > 0
			end
		end
		assert(left and right and s.crumbs > 0, "out of both")
		assert(s.said.BreathIn and math.abs(s.said.BreathIn.where.X) > 3.5, "in the wall")
		assert(#s.bodies == 0 and s.jolts == 0, "and nobody")
		Stage.close(s)
	end)

	--======================================================================
	-- THE HAND ON HIS SHOULDER
	--======================================================================
	-- A room, a lever in its wall before him, and his hand has just closed on it. What he does with it: pulls it down (1.4 s), or `lets` it
	-- go before; `turns` his head at that second, and `goes` at another.
	type Pulls = { seen: number?, lets: number?, turns: number?, degrees: number?, goes: number?, speed: number? }
	local GRIP = Vector3.new(0, FLOOR + 4, -2.6)
	local NAME = "Lever_lever_ossuary"
	local function lever(d: Pulls, calm: boolean?, more: any?): any
		local o: any = { seed = 6, seen = d.seen or 0, calm = calm, hollows = { { Vector3.new(-12, FLOOR, -3), Vector3.new(12, FLOOR + 9.6, 60) } } }
		for key, value in more or {} do
			o[key] = value
		end
		local s = Stage.new(o)
		Stage.put(s, "Marks.lever_ossuary", CFrame.new(GRIP - Vector3.new(0, 1.6, 0)))
		s.hand = { name = NAME, since = s.t, at = GRIP }
		return s
	end
	local function pulls(d: Pulls): (any, number) -> ()
		return function(s: any, t: number)
			if s.hand and t >= (d.lets or 1.4) - 1e-3 then
				s.hand = nil
				if not d.lets then
					s.opened = { name = NAME, since = s.t, at = GRIP }
				end
			end
			s.look = if d.turns and t >= d.turns then turned(-BACK, d.degrees or 180) else -BACK
			s.walk = if d.goes and t >= d.goes then d.speed or 12 else 0
		end
	end
	local function ruled(name: string, all: { [string]: Pulls }, most: number)
		for how, d in all do
			Stage.rules(name .. ", " .. how, function(calm: boolean)
				local s = lever(d, calm)
				return s, function()
					return Shoulder.begin(s.w, Shoulder.spot(s.w))
				end
			end, pulls(d), most)
		end
	end
	-- The tips of the fingers that lie on him (nil: none do).
	local function tips(s: any): Vector3?
		local h = handOf(used(s)[1])
		return h and h.at + h.fingers * 0.5
	end

	t.test("Shoulder: the rules hold, the first time", function()
		ruled("Shoulder", { pulled = {}, ["turned under"] = { turns = 1.2, degrees = 60 }, ["let go"] = { lets = 1.15 }, ["let go at once"] = { lets = 0.3 } }, 6)
	end)
	t.test("Shoulder: the rules hold, the second time and the fourth", function()
		ruled("Shoulder 1", { pulled = { seen = 1 }, ["turned to"] = { seen = 1, turns = 2.6 }, ["let go"] = { seen = 1, lets = 0.8 } }, 7)
		ruled("Shoulder 3", { pulled = { seen = 3 }, ["let go"] = { seen = 3, lets = 0.8 } }, 5)
	end)
	t.test("Shoulder: the rules hold, the third time", function()
		ruled("Shoulder 2", {
			["carried off"] = { seen = 2, turns = 2.4, goes = 2.6 }, ["torn off"] = { seen = 2, turns = 2.4, goes = 2.6, speed = 23 }, ["stood with"] = { seen = 2 },
			["let go"] = { seen = 2, lets = 1.15 },
		}, 13)
	end)

	t.test("Shoulder: it comes to two of the levers, as soon as a hand is on them, and never when there is no room for it", function()
		local s = lever({})
		local spot = Shoulder.spot(s.w)
		assert(spot and spot.key == "lever_ossuary" and spot.mark and spot.hold, "this one")
		s.cards.skulls = true
		assert(Shoulder.spot(s.w) == nil, "but not while the skulls have something to say")
		s.cards.skulls = nil
		s.hand.name = "Lever_lever_gaol"
		s.hand.at = GRIP + Vector3.new(9, 0, 0)
		assert(Shoulder.spot(s.w) == nil, "not at that of the cells: there is somebody else")
		s.hand.at = GRIP
		assert(Shoulder.spot(s.w), "(it knows a lever by where it is, too)")
		s.hand = { name = "Lever_lever_study", since = s.t, at = GRIP + Vector3.new(9, 0, 0) }
		assert(Shoulder.spot(s.w).key == "lever_study", "and that of the study")
		Stage.run(s, nil, 0.8)
		assert(Shoulder.spot(s.w) == nil, "too late: he has held it for a while")
		s.hand = nil
		assert(Shoulder.spot(s.w) == nil, "nobody holds one")
		Stage.close(s)

		s = lever({})
		s.crouched = true
		assert(Shoulder.begin(s.w, Shoulder.spot(s.w)) == nil, "nobody bends down to one who sits on his heels")
		Stage.close(s)
		-- between two walls; with a wall at his right
		s = lever({}, false, { hollows = { { Vector3.new(-1.6, FLOOR, -3), Vector3.new(1.6, FLOOR + 9.6, 60) } } })
		assert(Shoulder.begin(s.w, Shoulder.spot(s.w)) == nil and #s.bodies == 0, "no room")
		Stage.close(s)
		s = lever({}, false, { hollows = { { Vector3.new(-12, FLOOR, -3), Vector3.new(1.6, FLOOR + 9.6, 60) } } })
		local reel = Shoulder.begin(s.w, Shoulder.spot(s.w))
		assert(reel, "room at his left")
		Stage.run(s, reel, 1.2, pulls({}))
		local at = tips(s)
		assert(at and at.X < -0.1, "so it comes over that shoulder")
		assert(s.said.BreathIn.where == "left", "and it breathes there")
		Stage.close(s)
	end)

	t.test("Shoulder, the first time: a breath, the hand, its weight; and when the iron strikes it is gone", function()
		local s = lever({})
		local reel = Shoulder.begin(s.w, Shoulder.spot(s.w))
		local began = s.t
		local first: number?, gone: number? = nil, nil
		local low, high = math.huge, 0
		Stage.run(s, reel, 6, function(_, at: number)
			pulls({})(s, at)
			local b = used(s)[1]
			local tip = tips(s)
			if b and tip then
				assert(not pictured(s, s.Shades.head(b)), "he sees whose hand it is")
				if pictured(s, tip) then
					first = first or at
					low, high = math.min(low, off(s, tip)), math.max(high, off(s, tip))
					assert(tip.X > 0, "it is at his right")
				end
				assert(at < 0.75 or at > 1.9 or pictured(s, tip), ("it is out of the picture at %.2f"):format(at))
			elseif first and not gone then
				gone = at
			end
		end)
		local function after(name: string): number
			return s.said[name].t - began
		end
		assert(heard(s, "BreathIn")[1].where == "right" and math.abs(after("BreathIn") - 0.27) < 0.05, "first a breath at that ear")
		assert(first and first > 0.45 and first < 0.75, ("then the hand comes (%.2f)"):format(first or 0))
		assert(math.abs(after("Puff") - 1) < 0.06 and s.kicks == 2 and s.rumbles == 2, "it comes down, and he feels it")
		assert(#heard(s, "Neck") == 4, "four fingers shut")
		assert(math.abs(after("Whoosh") - 1.97) < 0.06, ("the iron strikes (%.2f)"):format(after("Whoosh")))
		assert(gone and gone - after("Whoosh") < 0.2, "and there is no hand")
		assert(low < 55, ("the nearest to the middle it is %.0f degrees from it"):format(low))
		assert(s.dims == 1, "his flame sinks once")
		assert(math.abs(after("Crumbs") - after("Whoosh") - 0.4) < 0.06 and s.said.Crumbs.where.Z > 0.5, "earth falls behind him")
		assert(not s.said.Breath, "and nobody says anything")
		Stage.close(s)
		-- (from then on there is no body behind him, wherever he looks)
		s = lever({})
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 6, function(_, at: number)
			pulls({ turns = 2.2 })(s, at)
			assert(at < 2.15 or #used(s) == 0, ("somebody stands there at %.2f"):format(at))
		end)
		Stage.close(s)
	end)

	t.test("Shoulder: whoever turns his head under it has nobody behind him", function()
		for _, degrees in { -50, 50 } do
			local s = lever({})
			local turns = 1.2
			local reel = Shoulder.begin(s.w, Shoulder.spot(s.w))
			local dark: number? = nil
			Stage.run(s, reel, 6, function(_, at: number)
				pulls({ turns = turns, degrees = degrees })(s, at)
				if s.dims > 0 then
					dark = dark or at
				end
				assert(at < turns + 0.13 or #used(s) == 0, "it is still there")
			end)
			assert(dark and dark - turns < 0.06, "his flame is out at once")
			assert(#heard(s, "BreathIn") == 2 and s.said.BreathIn.t > s.said.Puff.t, "a breath is drawn")
			assert(s.said.Crumbs and not s.said.Whoosh and s.dims == 1, "and there is only earth")
			Stage.close(s)
		end
		-- (whoever only looks a little aside, and back to the iron, is not let off)
		local s = lever({})
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 1.6, function(_, at: number)
			pulls({ turns = 1.05, degrees = 16 })(s, at)
		end)
		assert(#used(s) == 1 and s.dims == 0, "a glance does not send it away")
		Stage.close(s)
	end)

	t.test("Shoulder: whoever lets go is let go", function()
		local s = lever({})
		local reel = Shoulder.begin(s.w, Shoulder.spot(s.w))
		local last = 0
		Stage.run(s, reel, 6, function(_, at: number)
			pulls({ lets = 1.2 })(s, at)
			last = if #used(s) > 0 then at else last
		end)
		assert(s.said.Breath and s.said.Breath.where == "right" and s.said.Breath.t > s.said.Puff.t, "somebody breathes out")
		assert(last > 1.5 and last < 1.9, ("it slides off him until %.2f"):format(last))
		assert(not s.said.Whoosh and s.dims == 0, "slowly")
		Stage.close(s)
		-- before it has come
		s = lever({})
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 6, pulls({ lets = 0.3 }))
		assert(#s.bodies == 0 or (#used(s) == 0 and not s.said.Puff), "then nobody comes")
		assert(#s.all <= 1, "there was a breath, perhaps")
		Stage.close(s)
	end)

	t.test("Shoulder: a prompt that tells first that the hand has gone, and then that the pull is done, is a pull that is done", function()
		local s = lever({})
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 6, function(_, at: number)
			if at > 1.4 then
				s.hand = nil
			end
			if at > 1.47 and not s.opened then
				s.opened = { name = NAME, since = s.t, at = GRIP }
			end
		end)
		assert(s.said.Whoosh and not s.said.Breath, "it has waited for the iron")
		Stage.close(s)
	end)

	t.test("Shoulder, the second time: only a breath; and bare feet that go away from him, and stop when he turns round", function()
		local s = lever({ seen = 1 })
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 8, pulls({ seen = 1 }))
		assert(#s.bodies == 0, "no hand comes")
		local feet = heard(s, "BareStep")
		assert(#feet == 6 and s.said.BreathIn.where == "right", ("%d steps"):format(#feet))
		assert(feet[1].t - s.opened.since > 0.6, "not before the iron has struck")
		for i, one in feet do
			assert(one.where.Z > 1.4 and not pictured(s, one.where), "behind him")
			assert(i == 1 or (apart(one.where, s.feet) > apart(feet[i - 1].where, s.feet) + 1.5 and one.share < feet[i - 1].share), "each farther away")
		end
		Stage.close(s)
		s = lever({ seen = 1 })
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 8, pulls({ seen = 1, turns = 2.8 }))
		local some = #heard(s, "BareStep")
		assert(some >= 1 and some <= 3, ("%d steps, and then he has turned round"):format(some))
		Stage.close(s)
	end)

	t.test("Shoulder, the third time: it goes along with him, whichever way he looks, and then it grips", function()
		local s = lever({ seen = 2 })
		local reel = Shoulder.begin(s.w, Shoulder.spot(s.w))
		local began = s.t
		local seen, longest = 0, 0
		local out = 0
		local mine: { number } = {}
		s.w.onStep(function()
			table.insert(mine, s.t)
		end)
		Stage.run(s, reel, 13, function(_, at: number)
			pulls({ seen = 2 })(s, at)
			if at > 2.4 then
				-- he looks round, to all sides, and walks away
				s.look = turned(BACK, 60 * math.sin(at * 2.5))
				s.walk = 9
			end
			local tip = tips(s)
			if tip and at > 2.7 and not (s.dims > 0) then
				if pictured(s, tip) then
					seen += 1 / 60
				else
					out += 1 / 60
				end
				longest = at
			end
		end)
		assert(seen > 2.5 and out < 0.25, ("he sees it for %.1f s, and for %.1f s he does not"):format(seen, out))
		assert(longest > 5 and longest < 7.5, ("until %.1f"):format(longest))
		local feet = heard(s, "BareStep")
		assert(#feet >= 3, "other feet walk in his steps")
		for _, one in feet do
			local near = math.huge
			for _, at in mine do
				near = if one.t > at then math.min(near, one.t - at) else near
			end
			assert(near > 0.1 and near < 0.25, ("%.2f s after his own"):format(near))
		end
		assert(#heard(s, "Neck") == 7 and s.dims == 1, "it grips, and it is dark")
		assert(s.said.Crumbs and #used(s) == 0 and s.said.Crumbs.t - began > 5, "and gone")
		assert(not s.said.Whoosh, "nobody has snatched it away")
		Stage.close(s)
	end)

	t.test("Shoulder, the third time: whoever runs tears himself away", function()
		local s = lever({ seen = 2 })
		local last = 0
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 13, function(_, at: number)
			pulls({ seen = 2, turns = 2.4, goes = 2.8, speed = 22 })(s, at)
			last = if #used(s) > 0 then at else last
		end)
		assert(last < 3.2 and s.said.Whoosh and s.said.Breath and s.said.Breath.where == "behind", ("until %.2f"):format(last))
		assert(s.dims == 0, "and his flame stays")
		Stage.close(s)
	end)

	t.test("Shoulder, the fourth time: a breath at the other ear, and earth", function()
		local s = lever({ seen = 3 })
		Stage.run(s, Shoulder.begin(s.w, Shoulder.spot(s.w)), 8, pulls({ seen = 3 }))
		assert(#s.bodies == 0 and #s.all == 2 and s.said.BreathIn.where == "left" and s.said.Crumbs.where.Z > 1, "that is all")
		Stage.close(s)
	end)

	--======================================================================
	-- THE ONE IN THE CELL
	--======================================================================
	-- The hall of the cells: he stands at the lever and looks at it; the bars of a cell are at his right hand, 7.4 studs away, and it has
	-- been pulled `since` seconds ago. `looks`: he turns to the bars at that second, `away`: and away again; `goes`: and up to them.
	type Sees = { seen: number?, since: number?, at: Vector3?, solids: any?, looks: number?, away: number?, goes: number?, speed: number? }
	local GAP = Vector3.new(10, FLOOR, -0.352) -- where its face comes to (beside the bar in the very middle)
	local BARS = GAP + Vector3.new(0, 5, 0)
	local function gaol(d: Sees, calm: boolean?): any
		local s = Stage.new({ seed = 3, seen = d.seen, calm = calm, solids = d.solids, at = d.at or Vector3.new(2.6, FLOOR, 1), look = -BACK,
			hollows = { { Vector3.new(-14, FLOOR, -10), Vector3.new(10, FLOOR + 11, 34) }, { Vector3.new(9.5, FLOOR, -4), Vector3.new(20, FLOOR + 9.6, 4) } } })
		local grille = Stage.put(s, "Halls.Grille_Iron", CFrame.lookAt(BARS - Vector3.new(0, 0.2, -0.352), BARS - Vector3.new(5, 0.2, -0.352)), Vector3.new(8, 9.6, 0.4))
		grille.Color = Color3.fromRGB(96, 90, 84)
		Stage.put(s, "Bones.Skeleton", CFrame.new(16, FLOOR + 0.5, 1.5), Vector3.new(1.8, 1.2, 3.4))
		local mark = Stage.put(s, "Marks.lever_gaol", CFrame.new(2.6, FLOOR + 2.4, -3), Vector3.new(1, 4, 1))
		mark:SetAttribute("Turned", true)
		mark:SetAttribute("At", workspace:GetServerTimeNow() - (d.since or 0.4))
		-- (its body bends its knees, and is about as high as this one is)
		local body, head = s.Shades.body, s.Shades.head
		s.Shades.body = function(name: string): any
			local b = body(name)
			b.sole, b.motion = 2.5, { style = { crouch = 0 }, scale = 1 }
			return b
		end
		s.Shades.head = function(b: any): Vector3
			return head(b) - (b.real or b.at).UpVector * b.motion.style.crouch
		end
		return s
	end
	local function begun(s: any): any
		return Cell.begin(s.w, Cell.spot(s.w))
	end
	local function sees(d: Sees): (any, number) -> ()
		return function(s: any, at: number)
			local to = d.looks and at >= d.looks and not (d.away and at >= d.away)
			s.look = if to then (BARS - s.eye().Position).Unit else -BACK
			s.walk = if d.goes and at >= d.goes and s.feet.X < 8.4 then d.speed or 16 else 0
		end
	end
	local function ruled(name: string, all: { [string]: Sees }, most: number)
		for how, d in all do
			Stage.rules(name .. ", " .. how, function(calm: boolean)
				local s = gaol(d, calm)
				return s, function()
					return begun(s)
				end
			end, sees(d), most, { "Skeleton" })
		end
	end
	-- How far the grille has turned about its upper edge (degrees), and how far its foot has come out (studs).
	local function sprung(s: any): (number, number)
		local g = s.root.Halls.Grille_Iron.CFrame
		return math.deg(math.acos(math.clamp(g.UpVector.Y, -1, 1))), 10 - (g * CFrame.new(0, -4.8, 0)).Position.X
	end

	t.test("Cell: the rules hold, the first time: who looks at it to the end", function()
		ruled("Cell", { ["looked at"] = { looks = 1.2 } }, 13)
	end)
	t.test("Cell: the rules hold, the first time: who goes up to it, who looks away, who never looks", function()
		ruled("Cell", { ["gone up to"] = { looks = 1.2, goes = 1.9 }, ["looked at and left"] = { looks = 1.2, away = 2.6 }, ["not looked at"] = {} }, 9)
	end)
	t.test("Cell: the rules hold, the second time", function()
		ruled("Cell 1", { ["looked at"] = { seen = 1, looks = 1 }, ["gone up to"] = { seen = 1, looks = 1, goes = 1.4 }, ["not looked at"] = { seen = 1 } }, 11)
	end)
	t.test("Cell: the rules hold, the third time and the fourth", function()
		ruled("Cell 2", { ["looked at"] = { seen = 2, looks = 0.3 } }, 8)
		ruled("Cell 3", { ["looked at"] = { seen = 3, looks = 0.3 } }, 6)
	end)

	t.test("Cell: it comes when the lever of the cells has been pulled, to whoever is near it, and only then", function()
		local s = gaol({})
		local mark = s.root.Marks.lever_gaol
		local spot = Cell.spot(s.w)
		assert(spot and spot.key == "gaol" and math.abs(spot.since - 0.4) < 0.2, "now")
		assert((spot.cell.face - GAP).Magnitude < 0.02 and spot.cell.out.X < -0.99 and spot.cell.deep > 8, "in the gap beside the middle bar, out of the cell")
		assert(not Cell.waits(s.w), "(it is pulled: there is nothing to wait for)")
		mark:SetAttribute("At", workspace:GetServerTimeNow() - 2.7)
		assert(Cell.spot(s.w) == nil, "too late")
		mark:SetAttribute("At", workspace:GetServerTimeNow() - 0.4)
		s.feet = Vector3.new(2.6, FLOOR, 23.5)
		assert(Cell.spot(s.w) == nil, "too far away")
		mark:SetAttribute("Turned", nil)
		mark:SetAttribute("At", nil)
		assert(not Cell.waits(s.w), "and nothing waits for somebody at the other end of the hall")
		s.feet = Vector3.new(2.6, FLOOR, 6)
		assert(Cell.spot(s.w) == nil, "nobody has pulled it")
		assert(Cell.waits(s.w), "but whoever is on his way to it is to be left alone")
		Stage.close(s)
	end)

	t.test("Cell: where there is no room for it nothing is touched", function()
		local none: { [string]: Sees } = {
			["a cell with no depth"] = { solids = { { Vector3.new(12.4, FLOOR, -4), Vector3.new(20, FLOOR + 9.6, 4) } } },
			["he is at the bars"] = { at = Vector3.new(5.8, FLOOR, 0) },
			["the second time, before his eyes"] = { seen = 1, looks = 0 },
		}
		for why, d in none do
			local s = gaol(d)
			sees(d)(s, 0)
			local home = s.root.Halls.Grille_Iron.CFrame
			assert(begun(s) == nil, why)
			assert(#used(s) == 0 and #s.all == 0 and s.dims == 0 and #s.hush == 0 and s.root.Halls.Grille_Iron.CFrame == home, why .. ": and something has been touched")
			Stage.close(s)
		end
		local s = gaol({})
		s.root.Halls.Grille_Iron:Destroy()
		assert(Cell.spot(s.w) == nil and Cell.begin(s.w) == nil, "no bars")
		Stage.close(s)
	end)

	t.test("Cell, the first time: silence, bare feet in there, and then the whole of it on the bars, its face in a gap", function()
		local s = gaol({})
		local grille = s.root.Halls.Grille_Iron
		local color = grille.Color
		local reel = begun(s)
		local began = s.t
		Stage.run(s, reel, 1.15, function(_, at: number)
			if not s.said.Cry then
				assert(s.kicks == 0 and s.dims == 0 and grille.Color == color, ("something is done to him before it strikes, at %.2f"):format(at))
			end
		end)
		local steps = heard(s, "BareStep")
		assert(#steps >= 3 and steps[1].where.X > 17, "it does not come out of the back of the cell")
		assert(math.abs(steps[1].t - began - 0.45) < 0.06, ("it begins to run %.2f s after the pull"):format(steps[1].t - began + 0.4))
		for i = 2, #steps do
			assert(steps[i].where.X < steps[i - 1].where.X - 1, "they do not come nearer")
		end
		local blow = s.said.Cry.t - steps[1].t
		assert(blow > 0.3 and blow < 0.5 and s.said.Iron.t == s.said.Cry.t, ("it strikes %.2f s after the first of them"):format(blow))
		assert(s.kicks + s.jolts > 0 and s.crumbs > 0, "and nobody feels it")
		local b = used(s)[1]
		assert(b and b.name == "dead_starved" and #used(s) == 1, "it hangs there")
		local head = s.Shades.head(b)
		assert((head - GAP - Vector3.new(0, 5.75, 0)).Magnitude < 0.5, "its face is at " .. tostring(head))
		local highs: { [string]: number } = { Right = 7.4, Left = 5.2 }
		for side, y in highs do
			local bar = GAP + Vector3.new(0, y, (if side == "Right" then -1 else 1) * 8 * 0.088 * 1.5)
			assert((b.hands[side].at - bar).Magnitude < 0.3, ("its %s hand is %.2f studs from its bar"):format(side, (b.hands[side].at - bar).Magnitude))
			assert(b.open[side] > 0.7, "and not shut about it")
		end
		assert(b.stare == 0, "it looks at him before he looks at it")
		assert(s.w.dark.share() < 0.4 and grille.Color.R < color.R * 0.3, "the bars are not dark before it")
		local glow = s.glows[#s.glows]
		assert(glow and glow.on and glow.point.WorldPosition.X < head.X and (glow.point.WorldPosition - head).Magnitude < 1.5, "there is no light on its face, from before it")
		Stage.close(s)
	end)

	t.test("Cell, the first time: whoever looks at it is looked at; and a quarter of a second later its arm is out", function()
		local s = gaol({})
		local reel = begun(s)
		local began = s.t
		local stared: number?, reached: number? = nil, nil
		local wide: number = 0
		Stage.run(s, reel, 3, function(_, at: number)
			sees({ looks = 1.2 })(s, at)
			local b = used(s)[1]
			if not (b and b.hands.Right and b.open and at > 1) then
				return
			end
			if b.stare > 0.9 then
				stared = stared or at
			end
			local hand = b.hands.Right.at
			if hand.X < 8.7 then
				reached = reached or at
				wide = math.max(wide, math.abs(hand.Z - GAP.Z))
				assert((hand - s.eye().Position).Magnitude > 3, "it has hold of him")
				assert(b.hands.Left.at.X > 9.5, "and its other hand is out as well")
				assert(math.abs(s.Shades.head(b).X - 10) < 1.3, "and its head")
			else
				assert(not reached or at < reached + 0.05 or at > 1.2, "it is drawn in again")
			end
		end)
		local cries = heard(s, "Cry")
		assert(#cries == 2 and stared and reached, "it does nothing")
		local cry = cries[2].t - began
		assert(stared < 1.65 and cry > stared + 0.1 and cry < stared + 0.35, ("looks %.2f, cries %.2f"):format(stared, cry))
		assert(reached > cry - 0.02 and reached < cry + 0.15, ("its arm is out %.2f s after the cry"):format(reached - cry))
		assert(wide > 0.5, "and it does not claw about")
		Stage.close(s)
	end)

	t.test("Cell, the first time: at the third pull the iron springs out, with it on it, as far as he leaves room for it; and falls shut", function()
		local most: { number } = {}
		for i, x in { 2.6, 4.9 } do
			local s = gaol({ at = Vector3.new(x, FLOOR, 1) })
			local reel = begun(s)
			local home = s.root.Halls.Grille_Iron.CFrame
			local out, face = 0, 0
			most[i] = 0
			Stage.run(s, reel, 4.6, function(_, at: number)
				sees({ looks = 1.2 })(s, at)
				local angle, foot = sprung(s)
				most[i] = math.max(most[i], angle)
				out += if angle > 1 then 1 / 60 else 0
				assert(10 - foot - s.feet.X > 1.9, ("the iron is %.1f studs from him"):format(10 - foot - s.feet.X))
				local b = used(s)[1]
				if b and angle > 1 then
					face = math.max(face, 10 - s.Shades.head(b).X)
					assert((s.Shades.head(b) - s.eye().Position).Magnitude > 3, "it is in his face")
				end
			end)
			assert(out > 0.6 and out < 1.2, ("it is out for %.2f s"):format(out))
			assert(face > 0.5, "and it does not come with it")
			assert((s.root.Halls.Grille_Iron.CFrame.Position - home.Position).Magnitude < 0.05, "it is not shut again")
			assert(#used(s) == 1, "and it is still there")
			Stage.close(s)
		end
		assert(most[1] > 17 and most[2] > 6 and most[2] < most[1] - 3, ("%.0f degrees from far, %.0f from near"):format(most[1], most[2]))
	end)

	t.test("Cell, the first time: it begs; and then it is dark for a breath, and where it sat lie bones", function()
		local s = gaol({})
		local bones = s.root.Bones.Skeleton
		local was = bones.CFrame
		local reel = begun(s)
		local open = 0
		local gone: number?, moved: number? = nil, nil
		local long = Stage.run(s, reel, 12, function(_, at: number)
			sees({ looks = 1.2 })(s, at)
			local b, dark = used(s)[1], s.w.dark.share() < 0.05
			if b and b.open and b.hands.Right and s.Shades.head(b).Y < FLOOR + 3.4 and b.hands.Right.palm.Y > 0.5 and b.open.Right < 0.2 and b.hands.Right.at.X < 9.6 then
				open += 1 / 60
			end
			if at > 1 and not b and not gone then
				gone = at
				assert(dark, "he sees it go")
			end
			if bones.CFrame ~= was and not moved then
				moved = at
				assert(dark, "he sees them move")
			end
		end)
		assert(open > 2.4, ("its hand lies open for %.1f s"):format(open))
		assert(gone and moved and long < 11, "and it stays")
		assert(bones.Position.X > 10.2 and bones.Position.X < 11.4 and math.abs(bones.Position.Z - GAP.Z) < 0.1, "they lie at " .. tostring(bones.Position))
		assert(s.said.CrySoft and s.said.KnockDull and #heard(s, "Tick") == 3, "without a sound")
		assert(not s.w.dark.lit or s.w.dark.share() > 0.9, "and it stays dark")
		Stage.close(s)
	end)

	t.test("Cell, the first time: whoever goes up to it sees it snatched back into the dark, its arms still out to him", function()
		for _, speed in { 8, 24 } do
			local s = gaol({ at = Vector3.new(-6, FLOOR, 0) })
			local bones = s.root.Bones.Skeleton
			local was = bones.CFrame
			local reel = begun(s)
			local nearest, back = math.huge, 0
			local from: number?, till: number? = nil, nil
			Stage.run(s, reel, 9, function(_, at: number)
				sees({ looks = 1.2, goes = 1.9, speed = speed })(s, at)
				local b = used(s)[1]
				if not b then
					till = if from and not till then at else till
					return
				end
				local head = s.Shades.head(b)
				nearest = math.min(nearest, (head - s.eye().Position).Magnitude)
				back = math.max(back, head.X)
				if at > 1.9 and head.X > 12.5 and b.hands.Right then
					from = from or at
					assert(b.hands.Right.at.X < head.X - 0.4 and b.hands.Left.at.X < head.X - 0.4, "its arms are not out to him")
					assert(pictured(s, head) and b.stare == 1, "and he does not see its face go")
				end
			end)
			assert(nearest > 2.6, ("at %d studs a second he is %.1f studs from its face"):format(speed, nearest))
			assert(from and till and till - from < 0.6 and back > 16.5, "it is not drawn to the very back")
			assert(bones.CFrame == was, "and things move in there while he looks in")
			local breath = s.said.Breath
			assert(breath and breath.where.X > 17 and breath.t > s.said.Whoosh.t + 0.8, "and nothing breathes in there")
			Stage.close(s)
		end
	end)

	t.test("Cell, the first time: whoever does not look, or looks away, has only heard it, and finds bones at the bars", function()
		local ways: { [string]: Sees } = { ["never looks"] = {}, ["looks away"] = { looks = 1.2, away = 2.4 } }
		for how, d in ways do
			local s = gaol({})
			local bones = s.root.Bones.Skeleton
			local reel = begun(s)
			local gone: number? = nil
			local long = Stage.run(s, reel, 9, function(_, at: number)
				sees(d)(s, at)
				if at > 1 and #used(s) == 0 and not gone then
					gone = at
					assert(off(s, BARS) > 60, how .. ": he sees it go")
				end
			end)
			assert(gone and long < 8, how .. ": it stays")
			assert(gone > (if d.away then d.away + 0.45 else 4.5), how .. ": it does not wait for him")
			assert(bones.Position.X < 11.4, how .. ": and no bones")
			assert(#heard(s, "Cry") == (if d.looks then 2 else 1), how .. ": it cries at somebody who is not looking")
			Stage.close(s)
		end
	end)

	t.test("Cell, for somebody who has asked for less motion: the iron stands still, and it goes back on its own feet", function()
		local s = gaol({}, true)
		local reel = begun(s)
		local home = s.root.Halls.Grille_Iron.CFrame
		local last: number?, quick, back = nil, 0, 0
		Stage.run(s, reel, 14, function(_, at: number)
			sees({ looks = 1.2 })(s, at)
			assert(s.root.Halls.Grille_Iron.CFrame == home, "it leaps")
			local b = used(s)[1]
			if b and at > 5 then
				quick = math.max(quick, if last then (b.at.Position.X - last) * 60 else 0)
				last, back = b.at.Position.X, math.max(back, b.at.Position.X)
				assert(b.stare == 1, "its face is not to him")
			end
		end)
		assert(s.kicks == 0 and s.jolts == 0, "his picture is thrown about")
		assert(quick > 2 and quick < 5.5 and back > 16.5, ("it goes back with %.1f studs a second, to %.1f"):format(quick, back))
		Stage.close(s)
	end)

	t.test("Cell, the second time: it has been standing there all the while, and puts its head to one side", function()
		local s = gaol({ seen = 1 })
		local bones = s.root.Bones.Skeleton
		local was = bones.CFrame
		local reel = begun(s)
		local tilt = 0
		local gone: number? = nil
		local long = Stage.run(s, reel, 9, function(_, at: number)
			sees({ looks = 1.5 })(s, at)
			local b = used(s)[1]
			if b then
				tilt = math.min(tilt, b.tilt)
				if at > 0.1 and at < 1.5 then
					assert(math.abs(s.Shades.head(b).X - 10) < 1 and b.stare == 1, "it is not at the bars, its face to him")
					assert(#s.all == 0 and b.tilt == 0 and s.dims == 0, "it does something before he looks")
				end
			elseif at > 0.1 and not gone then
				gone = at
				assert(s.w.dark.share() < 0.05, "he sees it go")
			end
		end)
		assert(gone and gone > 3.9 and gone < 4.7 and long < 7, "it goes at " .. tostring(gone))
		assert(tilt < -24, ("it tilts its head by %.0f degrees"):format(-tilt))
		assert(not s.said.Cry and not s.said.Iron and s.kicks == 0 and bones.CFrame == was, "it does more than look")
		Stage.close(s)

		-- who does not look round hears it move its hands, and nothing else, and then it has gone
		s = gaol({ seen = 1 })
		reel = begun(s)
		long = Stage.run(s, reel, 14, sees({}))
		assert(#heard(s, "Iron") == 2 and s.said.Iron.share <= 0.15 and #s.all == 2 and s.dims == 0 and long < 11, "it makes itself known")
		Stage.close(s)
	end)

	t.test("Cell, the third time: the iron springs out, and stays out, and nobody is there", function()
		local s = gaol({ seen = 2 })
		local reel = begun(s)
		local out = 0
		Stage.run(s, reel, 9, function(_, at: number)
			sees({ looks = 0.3 })(s, at)
			local angle, foot = sprung(s)
			out += if angle > 5 then 1 / 60 else 0
			assert(#used(s) == 0, "somebody is")
			assert(10 - foot - s.feet.X > 1.9, "it strikes him")
		end)
		assert(out > 1.5 and out < 2.4, ("it is out for %.1f s"):format(out))
		assert(not s.said.Cry and s.said.Breath and s.said.BodyDown, "and it sounds like nobody")
		local steps = heard(s, "BareStep")
		local last = steps[#steps]
		assert(last.where.X > 14 and last.t > s.said.BodyDown.t + 3 and steps[1].t < s.said.BodyDown.t, "the feet do not go away again")
		assert(sprung(s) < 0.1, "it is not shut")
		Stage.close(s)
	end)

	t.test("Cell, the fourth time: three knocks on the iron", function()
		local s = gaol({ seen = 3 })
		local reel = begun(s)
		Stage.run(s, reel, 9, sees({ looks = 0.3 }))
		local knocks = heard(s, "Iron")
		assert(#s.all == 3 and #knocks == 3, "and nothing else")
		assert(math.abs((knocks[3].t - knocks[2].t) - (knocks[2].t - knocks[1].t)) < 0.04 and knocks[1].share <= 0.2, "one like the other, and soft")
		assert(#used(s) == 0 and s.dims == 0 and s.kicks == 0, "and nobody")
		Stage.close(s)
	end)

	t.test("Cell: a friend has it at the same moment, in the same gap", function()
		local blows: { number } = {}
		for i, since in { 0.2, 0.8, 1.6 } do
			local s = gaol({ since = since, at = Vector3.new(2.6 - 3 * i, FLOOR, 4 * i) })
			local reel = begun(s)
			local began = s.t
			Stage.run(s, reel, 2.5)
			blows[i] = s.said.Cry.t - began + since
			assert((s.said.Cry.where - GAP) * flat == Vector3.zero or apart(s.said.Cry.where, GAP) < 0.05, "in another gap")
			Stage.close(s)
		end
		assert(math.abs(blows[1] - blows[2]) < 0.08, ("%.2f and %.2f s after the pull"):format(blows[1], blows[2]))
		assert(blows[3] > blows[1] and blows[3] < 2.4, "(who hears of it late has it at once)")
	end)
end
