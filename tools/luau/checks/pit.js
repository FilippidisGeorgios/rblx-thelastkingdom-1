'use strict';
/*
	checks/pit.js - builds the Great Pit offline with tools/BuildPit.luau in the saved place, and goes through it with rays.

		node tools/luau/checks/pit.js [--say] [road] [ride] [dark] [ways] [count]      (no name: all of them)
		exit code 1 when something is wrong

	Asked of it:
	  road   does the road lie where its line says; does the cart of powder pass everywhere (5 wide, 6.6 high); is there room beside it
	  ride   does the miners' cart pass, with the heads of those who sit in it; what does it meet, and is it only what it is meant to
	  dark   from no place of the road is it farther than `Shelter` studs to a place where his light never falls; the pockets, the side
	         tunnels, the winch are dark; and the places he can light are lit
	  ways   the side tunnels are high enough and not steep; nobody walks up from one round to the next; whoever falls comes to a road
	  count  how many parts there are, and what stands in the air
*/
const X = require('../roblox.js');
const { build } = require('./pit_place.js');

const args = process.argv.slice(2), say = args.includes('--say'), names = args.filter((a) => !a.startsWith('--')), wants = (n) => names.length === 0 || names.includes(n);
const wrong = [], bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const built = build({ bad, say, parts: 'shelf earth road timber stations things ride' });
const { place, kit, standing, num } = built;
const all = X.partsOf(place.find(built.AREA));
kit.solid(all);

// everything below runs inside the offline game, with its own rays
const [run] = place.luau(`
	local R = game:GetService("ReplicatedStorage")
	local P, Track, Lamp = require(R.Config.Pit), require(R.Shared.World.Track), require(R.Shared.World.Lamp)
	local road, shape = Track.spiral(P), Track.shape(P)
	local ride = Track.ride(P, road)
	local pit = workspace.Gameplay.Battleground.Decorations.Area5.Pit
	local V = Vector3.new
	local T = {}

	local moving = {}
	for _, name in { "Cart", "Bridge", "Boulder", "Bucket", "Lever", "Tongue1", "Tongue2", "HoldRope", "Fallen" } do
		table.insert(moving, pit.Stations[name])
	end
	for _, name in { "Wagon", "Bay", "FallenBeam", "Weight", "GoRope" } do
		table.insert(moving, pit.Ride[name])
	end
	local function params(out)
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Exclude
		p.FilterDescendantsInstances = out
		return p
	end
	local still = params(moving)
	local onlyEarth = RaycastParams.new()
	onlyEarth.FilterType = Enum.RaycastFilterType.Include
	onlyEarth.FilterDescendantsInstances = { workspace.Terrain }

	-- what a box, open below, that goes along \`line\` meets: its sides and its top, by rays across it
	local function sweep(line, s0, s1, half, low, high, p, step)
		local met = {}
		for s = s0, s1, step or 1.5 do
			local c = line:at(s)
			for up = low, high, 1.1 do
				for side = -1, 1, 2 do
					local h = workspace:Raycast((c * CFrame.new(0, up, 0)).Position, c.RightVector * side * half, p)
					if h then
						table.insert(met, { s, side * h.Distance, up, h.Instance:GetFullName():match("Area5%.(.+)") or h.Instance.Name })
					end
				end
			end
			for side = -half, half, half / 2 do
				local h = workspace:Raycast((c * CFrame.new(side, low, 0)).Position, V(0, high - low, 0), p)
				if h then
					table.insert(met, { s, side, low + h.Distance, h.Instance:GetFullName():match("Area5%.(.+)") or h.Instance.Name })
				end
			end
		end
		return met
	end
	local function told(met, deg)
		local out, last = {}, nil
		for _, m in met do
			if last ~= m[4] .. math.floor(m[1] / 5) then
				last = m[4] .. math.floor(m[1] / 5)
				table.insert(out, ("s %.0f (%.0f deg), %.1f to the side, %.1f up: %s"):format(m[1], if deg then road:degAt(m[1]) else 0, m[2], m[3], m[4]))
			end
		end
		return out
	end

	function T.road()
		local off, worst, n, far = 0, 0, 0, {}
		local s1, s2 = road:sAt(P.Bridge.From), road:sAt(P.Bridge.To)
		for s = 2, road:sAt(720) + 34, 1.5 do
			if not (s > s1 - 1 and s < s2 + 1) then
				for _, side in { -6, -3, 0, 3 } do
					local from = road:at(s) * CFrame.new(side, 4.4, 0)
					local h = workspace:Raycast(from.Position, V(0, -14, 0), onlyEarth)
					if not h then
						table.insert(far, ("no ground at %.0f deg, %d to the side"):format(road:degAt(s), side))
					else
						local d = h.Position.Y - (from.Y - 4.4)
						off += d
						n += 1
						worst = math.max(worst, math.abs(d))
						if math.abs(d) > 1.25 then
							table.insert(far, ("%.0f deg, %d to the side: %.1f"):format(road:degAt(s), side, d))
						end
					end
				end
			end
		end
		local cart = told(sweep(road, 8, road:sAt(720) - P.Fuse.Stop + 4.7, P.Cart.Size.X / 2 + 0.25, 1.3, 6.8, still), true)
		return off / n, worst, far, cart
	end

	function T.ride()
		-- sitting: heads at about 6; what is meant to hang lower are the beats
		local met = told(sweep(ride, 0, ride.length, 2.75, 1.3, 6.4, still))
		-- and what is laid or has come down by then
		local with = {}
		for _, name in { "Bay" } do
			table.insert(with, pit.Ride[name])
		end
		return met, ride.length
	end

	-- is it dark there while he goes round, wherever the cart is that belongs to this part of the road
	local function litShare(p, cartS, crouched, lids)
		local cartY = road:at(cartS).Position.Y
		local home = Lamp.home(P)
		local az = Lamp.azimuth(P, p)
		local lit, asked = 0, 0
		for k = -7, 7 do
			local yaw = az + math.rad(k * P.Lamp.Half / 7.5)
			local st = { mode = "Round", t = 0, yaw = yaw, from = home, lamp = home, spin = 0 }
			local pose = Lamp.pose(P, road, st, 10, cartY)
			local seen = 0
			for _, m in Lamp.marks(p, pose.lamp, crouched) do
				if Lamp.lights(P, pose, m) and not workspace:Raycast(pose.lamp, m - pose.lamp, still) then
					seen += 1
				end
			end
			asked += 1
			if seen >= P.Stone.Marks then
				lit += 1
			end
		end
		return lit / asked
	end
	T.litShare = litShare

	function T.dark()
		-- along the road, a body wherever it can stand: which places are dark
		local dark, row = {}, {}
		local s1, s2 = road:sAt(P.Bridge.From), road:sAt(P.Bridge.To)
		for s = 24, road:sAt(720) - 6, 1 do
			local best = 1
			for _, side in { -7, -4.8, 0, 3.2 } do
				if not (s > s1 and s < s2) then
					local p = (road:at(s) * CFrame.new(side, 2.6, 0)).Position
					best = math.min(best, litShare(p, s, false))
				end
			end
			if best == 0 then
				table.insert(dark, s)
			end
			table.insert(row, best)
		end
		-- the pockets and the tunnels: their dark ends count as a place of the road at their door
		local holes = {}
		for i, d in P.Pockets do
			local p = pit.Marks["Pocket" .. i].Position
			local share = litShare(p, road:sAt(d), false)
			table.insert(holes, { ("pocket at %d deg"):format(d), road:sAt(d), share })
			if share == 0 then
				table.insert(dark, road:sAt(d))
			end
		end
		local marks = pit.Marks
		for _, m in { { "RespawnA", P.Bridge.Adit, true }, { "Winch", P.Bridge.Adit, false }, { "DeadA3", P.Bridge.Adit, false }, { "RespawnB", P.Crane.Adit, true }, { "Chest2", P.Crane.Adit, false }, { "RespawnC", P.Rock.Adit, true }, { "DeadC1", P.Rock.Adit, false }, { "DeadC2", P.Rock.Adit, false } } do
			local at = marks[m[1]].Position
			if m[1]:match("^Dead") or m[1] == "Chest2" then
				at += V(0, 2.6, 0)
			elseif m[1] == "Winch" then
				at += V(0, -0.4, -1.6)
			end
			local s = road:sAt(m[2])
			local worst = 0
			for _, cart in { 13, s, math.min(road.length, s + 120) } do
				worst = math.max(worst, litShare(at, cart, false))
			end
			table.insert(holes, { m[1], s, worst })
			if worst == 0 then
				table.insert(dark, s)
			end
		end
		table.sort(dark)
		local gaps, last = {}, 24
		for _, s in dark do
			if s - last > P.Shelter then
				table.insert(gaps, ("%.0f studs from %.0f to %.0f deg"):format(s - last, road:degAt(last), road:degAt(s)))
			end
			last = math.max(last, s)
		end
		local open = 0
		for _, v in row do
			if v > 0.3 then
				open += 1
			end
		end
		return gaps, holes, #dark, open / #row
	end

	function T.ways()
		local out = {}
		-- heads: how high it is over the way in, stud by stud
		local function tunnel(name, a, b)
			local long = (b - a).Magnitude
			local lastY = nil
			for k = 0, math.floor(long) do
				local p = a:Lerp(b, k / long)
				local floor = workspace:Raycast(p + V(0, 3, 0), V(0, -9, 0), still)
				if not floor then
					table.insert(out, ("%s: no floor %d studs in"):format(name, k))
				else
					local y = floor.Position.Y
					local roof = workspace:Raycast(V(p.X, y + 0.6, p.Z), V(0, 9, 0), still)
					if roof and roof.Distance + 0.6 < 5.4 then
						table.insert(out, ("%s: only %.1f high %d studs in (%s)"):format(name, roof.Distance + 0.6, k, roof.Instance.Name))
					end
					if lastY and math.abs(y - lastY) > 1.1 then
						table.insert(out, ("%s: a step of %.1f, %d studs in"):format(name, y - lastY, k))
					end
					lastY = y
				end
			end
		end
		local m = pit.Marks
		local function low(name) local p = m[name].Position return p end
		local function door(d, side) return (road:at(road:sAt(d)) * CFrame.new(side, 1, 0)).Position end
		tunnel("A in", door(P.Bridge.Adit, -5), (road:at(road:sAt(P.Bridge.Adit)) * CFrame.new(-P.Road.Outer - 16, 0, 0)).Position * V(1, 0, 1) + V(0, -11.8, 0))
		tunnel("A winch", low("DeadA1"), V(-33, low("DeadA1").Y, -1196))
		tunnel("A back", low("DeadA1"), low("DeadA3"))
		tunnel("B", door(P.Crane.Adit, -5), door(P.Crane.Adit, -P.Road.Outer - 9))
		tunnel("B back", door(P.Crane.Adit, -P.Road.Outer - 9), low("Chest2"))
		tunnel("C", door(P.Rock.Adit, -5), low("DeadC3"))
		tunnel("C left", low("DeadC3"), low("DeadC1"))
		tunnel("C right", low("DeadC3"), low("DeadC2"))
		for i, d in P.Pockets do
			tunnel("pocket " .. d, pit.Marks["Pocket" .. i].Position - V(0, 2.4, 0), (pit.Marks["Pocket" .. i].CFrame * CFrame.new(0, -2.4, (if i % 2 == 0 then 1 else -1) * 5.6)).Position)
		end
		-- from the lower round one cannot walk up: every way of 10 degrees has a face somewhere that is steeper than one can climb
		local easy = {}
		for d = 150, 358, 4 do
			local low2, high = shape.w(d + 360) - P.Road.Outer, shape.w(d) + P.Road.Inner
			local a = shape.point(d, low2 + 1, shape.y(d + 360))
			local steepest, was = 0, nil
			for k = 0, 40 do
				local w = low2 + 1 + (high - low2 - 2) * k / 40
				local p = shape.point(d, w, 0)
				local h = workspace:Raycast(V(p.X, 40, p.Z), V(0, -90, 0), onlyEarth)
				if h then
					if was then
						local run = (V(p.X, 0, p.Z) - V(was.X, 0, was.Z)).Magnitude
						steepest = math.max(steepest, math.deg(math.atan2(math.abs(h.Position.Y - was.Y), run)))
					end
					was = h.Position
				end
			end
			if steepest < P.Slope + 4 then
				table.insert(easy, ("%d deg: %.0f"):format(d, steepest))
			end
			a = a
		end
		return out, easy
	end
	return T
`);
const tell = (list, most = 24) => { const a = place.toJS(list); (Array.isArray(a) ? a : Object.values(a)).slice(0, most).forEach((t) => console.log(`   ${t}`)); return (Array.isArray(a) ? a : Object.values(a)).length; };

if (wants('road')) {
	const [mean, worst, far, cart] = place.call(place.get(run, 'road'));
	const n = Object.keys(place.toJS(far)).length, c = Object.keys(place.toJS(cart)).length;
	console.log(`road: ${mean.toFixed(2)} studs from its line in the middle, ${worst.toFixed(1)} at the worst; ${n} places more than 1.25 off`);
	if (n > 14) { bad('the road does not lie where its line says'); tell(far); } else if (say) tell(far);
	if (c) { bad('something stands in the way of the cart'); tell(cart); } else console.log('road: the cart of powder passes everywhere');
}
if (wants('ride')) {
	const [met, long] = place.call(place.get(run, 'ride'));
	const list = Object.values(place.toJS(met));
	console.log(`ride: ${long.toFixed(0)} studs`);
	if (list.length) { bad('something stands in the way of the ride'); tell(met, 30); } else console.log('ride: the way is free');
}
if (wants('dark')) {
	const [gaps, holes, n, open] = place.call(place.get(run, 'dark'));
	console.log(`dark: ${n} places along the road where his light never falls; ${(open * 100).toFixed(0)} of a hundred studs lie open to it`);
	for (const h of Object.values(place.toJS(holes))) { const [name, , share] = Array.isArray(h) ? h : Object.values(h); if (share > 0) bad(`${name}: lit ${(share * 100).toFixed(0)} of a hundred times`); else if (say) console.log(`   ${name}: dark`); }
	if (Object.keys(place.toJS(gaps)).length) { bad('too far from one dark place to the next'); tell(gaps); }
}
if (wants('ways')) {
	const [out, easy] = place.call(place.get(run, 'ways'));
	if (Object.keys(place.toJS(out)).length) { bad('a tunnel is too low, or has a step'); tell(out, 40); } else console.log('ways: the side tunnels and pockets can be walked');
	if (Object.keys(place.toJS(easy)).length) { bad('one could walk up from one round to the next'); tell(easy); } else console.log('ways: nobody walks up the rock');
}
if (wants('count')) {
	const count = {};
	for (const p of all) { const [a, b] = X.fullName(p).split('.Pit.')[1].split('.'); const k = a === 'Things' || a === 'Stations' || a === 'Ride' ? `${a}.${b}` : a; count[k] = (count[k] || 0) + 1; }
	console.log(`count: ${all.length} parts; ${Object.entries(count).sort((a, b) => b[1] - a[1]).slice(0, 26).map(([k, v]) => `${k} ${v}`).join(', ')}`);
	if (all.length > 2600) bad('too many parts');
}
void standing; void num;
console.log(wrong.length ? `${wrong.length} WRONG` : 'pit: all well');
process.exit(wrong.length ? 1 : 0);
