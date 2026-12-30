'use strict';
/*
	checks/yards_screen.js - the Drowned Yards as ONE PLAYER'S SCREEN shows them, without Studio: the whole real client is started in
	the yards that tools/BuildYards.luau makes, and what the server would say is said to it.

		node tools/luau/checks/yards_screen.js [scene ...]          exit code 1 when something is wrong
		scenes: floats swim things events dead drowned              (none named: all, about a minute; two calls side by side are quicker)

	Controllers: YardsController (what floats, turns, falls and splashes), SwimController (your own body in the water and out of it),
	DrownedController (the Drowned One).
*/
const X = require('../roblox.js');
const { build, boxes, V } = require('./yards_place.js');
const { remotes, bodiesFollow } = require('../theatre.js');

const wrong = [], bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
let place;
const errors = new Set();
const built = build({ side: 'client', body: true, bad, print: (kind, text, trace) => { if (kind === 'error' && !errors.has(text)) { errors.add(text); bad(`${text}${trace ? `\n${trace}` : ''}`); } } });
place = built.place;
const { num, attribute, floats, standing } = built, LEVEL = 12, OVER = num('Float', 'Over');
built.kit.solid(standing.filter((p) => !/\.Decorations\./.test(X.fullName(p))));
built.kit.solid(floats.map((f) => f.$children.find((c) => c.$name === 'Deck')));
boxes(place, standing.filter((p) => X.prop(p, 'CanCollide')));
place.luau(`
	local shelf = Instance.new("Folder")
	shelf.Name = "TLK_Bodies"
	for _, m in game:GetService("ServerStorage").Assets.Undead:GetChildren() do m:Clone().Parent = shelf end
	shelf.Parent = game:GetService("ReplicatedStorage")
	workspace:SetAttribute("LakeFrom", ${LEVEL}) workspace:SetAttribute("LakeTo", ${LEVEL}) workspace:SetAttribute("LakeAt", 0) workspace:SetAttribute("LakeFor", 0)
`);
// (the tools that built the ground were run as scripts of the player's: they are not to be started with the rest)
place.luau('for _, s in game:GetService("Players").LocalPlayer.PlayerScripts:GetChildren() do if s.Name:find("^Build") then s:Destroy() end end');
remotes(place);
bodiesFollow(place);
place.boot();
const [me, root, humanoid, camera] = place.luau(`
	local p = game:GetService("Players").LocalPlayer
	p:LoadCharacter()
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	return p, p.Character.PrimaryPart, p.Character:FindFirstChildOfClass("Humanoid"), workspace.CurrentCamera
`);
const [pushes] = place.luau('return function(h, way) h:Move(way, false) end'), push = (h, way) => place.call(pushes, h, way);
const [Yards, Swim, Drowned] = place.luau(`
	local C = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers
	return require(C.YardsController), require(C.SwimController), require(C.DrownedController)
`);
const ask = (controller) => place.call(place.get(controller, 'state'))[0], state = (controller, ...keys) => place.get(ask(controller), ...keys);
const now = () => place.luau('return workspace:GetServerTimeNow()')[0];
const say = (thing, name, value) => place.luau('local t, n, v = ... t:SetAttribute(n, v)', thing, name, value);
const tell = (told) => place.fire(place.luau('return game:GetService("ReplicatedStorage").Remotes.LakeEvent.OnClientEvent')[0], place.toLua(told));
const things = (name) => place.find(`${built.AREA}.Things`).$children.find((c) => c.$name === name);
const at = (p) => V(X.cframeOf(p).Position), finite = (c) => [c.X, c.Y, c.Z, c.$00, c.$01, c.$02, c.$10, c.$11, c.$12, c.$20, c.$21, c.$22].every(Number.isFinite);
const DRY = [107, 16.3, -297.4]; // (on the boards of the dovecote)
const you = { at: DRY.slice(), yaw: 0, held: true, move: null };
/* They stand where they are put (`held`), or are where the client has carried them. */
function step(dt = 1 / 60) {
	const a = you.yaw * Math.PI / 180, cs = Math.cos(a), sn = Math.sin(a);
	if (you.held) place.set(root, 'CFrame', new X.CFrame(...you.at, cs, 0, sn, 0, 1, 0, -sn, 0, cs)); else you.at = at(root);
	push(humanoid, you.move ? new X.Vector3(...you.move) : new X.Vector3(0, 0, 0));
	place.set(camera, 'CFrame', new X.CFrame(you.at[0], you.at[1] + 1.6, you.at[2], cs, 0, sn, 0, 1, 0, -sn, 0, cs));
	place.run(dt);
}
function run(seconds, each) { for (let t = 0; t < seconds - 1e-9; t += 1 / 60) { step(); if (each && each(t) === false) return t; } return seconds; }
const deckOf = (i) => floats[i].$children.find((c) => c.$name === 'Deck');
/* How high the middle of a float's top is drawn, and how it leans (degrees). */
const drawn = (i) => { const c = X.cframeOf(deckOf(i)), h = V(X.prop(deckOf(i), 'Size'))[1] / 2; return { top: c.Y + c.$11 * h, lean: Math.acos(Math.min(1, c.$11)) * 180 / Math.PI, ok: finite(c) }; };

const scenes = {
	/* Each lies where the arithmetic says; it gives under a foot, leans toward it, goes under worn out, is thrown up by a blow. */
	floats() {
		you.at = DRY.slice(); run(1.5);
		if (state(Yards, 'floats') !== floats.length) bad(`the screen knows ${state(Yards, 'floats')} of ${floats.length} floats`);
		const i = floats.findIndex((f) => f.$name === 'Float3'), f = floats[i], home = attribute(f, 'Home');
		let highest = -99, lowest = 99, lean = 0;
		run(2, () => { const d = drawn(i); if (!d.ok) bad('a float is nowhere'); highest = Math.max(highest, d.top); lowest = Math.min(lowest, d.top); lean = Math.max(lean, d.lean); });
		if (Math.abs((highest + lowest) / 2 - LEVEL - OVER) > 0.12 || highest - lowest > 0.3) bad(`left alone it lies between ${lowest.toFixed(2)} and ${highest.toFixed(2)}`);
		if (lean < 0.3 || lean > 2.5) bad(`left alone it leans up to ${lean.toFixed(1)} degrees`);
		// somebody steps onto its edge
		say(f, 'On', true); say(f, 'Worn', 0); say(f, 'WornAt', now());
		const edge = place.luau('return (...) * Vector3.new(2, 0, 0)', home)[0];
		let last = drawn(i).top, jump = 0; lean = 0;
		run(num('Float', 'Bears') * 0.9, () => { you.at = [edge.X, drawn(i).top + 3, edge.Z]; const d = drawn(i); jump = Math.max(jump, Math.abs(d.top - last)); last = d.top; lean = Math.max(lean, d.lean); });
		const deep = LEVEL + OVER - last;
		if (deep < 0.7 || deep > 1.4) bad(`worn out it lies ${deep.toFixed(2)} deeper`);
		if (lean < 2 || lean > 11) bad(`under a foot it leans up to ${lean.toFixed(1)} degrees`);
		if (jump > 0.12) bad(`it jumps ${jump.toFixed(2)} studs in one picture`);
		// and it goes under
		say(f, 'On', false); say(f, 'Worn', num('Float', 'Bears')); say(f, 'WornAt', now()); say(f, 'Under', now());
		you.at = DRY.slice(); lowest = 99; run(1.5, () => { lowest = Math.min(lowest, drawn(i).top); });
		if (lowest > LEVEL - 2) bad(`it goes under only to ${lowest.toFixed(1)}`);
		run(num('Float', 'Gone') + num('Float', 'Rest')); const back = drawn(i).top; if (Math.abs(back - LEVEL - OVER) > 0.3) bad(`it comes back to ${back.toFixed(1)}`);
		// struck from below
		say(f, 'Struck', now()); tell({ kind: 'strike', float: 'Float3' }); highest = 0; lean = 0;
		run(0.5, () => { const d = drawn(i); highest = Math.max(highest, d.top); lean = Math.max(lean, d.lean); });
		if (highest < LEVEL + OVER + 0.8) bad(`the blow throws it up only to ${highest.toFixed(1)}`);
		return `gives ${deep.toFixed(2)}, under to ${lowest.toFixed(1)}, thrown to ${highest.toFixed(1)} leaning ${lean.toFixed(0)} degrees`;
	},
	/* In the water: the push is laid flat; held against an edge, or with jump, they are up on it. */
	swim() {
		const out = [], i = floats.findIndex((f) => f.$name === 'Float3'), home = V(attribute(floats[i], 'Home').Position);
		run(1);
		// (against the raft; with jump, from farther; onto the wall of the dam: higher)
		for (const [name, from, dir, jump, most] of [['pushing', [home[0], LEVEL - 0.24, home[2] - 4.3], [0, 0, 1], false, 1.1], ['jumping', [home[0], LEVEL - 0.24, home[2] - 4.6], [0, 0, 1], true, 1.1], ['a wall', [-118, LEVEL - 0.24, -408.4], [0, 0, -1], false, 1.3]]) {
			you.held = true; you.at = from.slice(); you.yaw = dir[2] > 0 ? 180 : 0; you.move = null; run(0.7);
			if (!state(Swim, 'wet')) bad(`${name}: the screen does not know that they are in the water`);
			you.held = false; you.move = [dir[0] * 0.9, -0.44, dir[2] * 0.9]; // (they look down as they push)
			if (jump) place.fire(place.luau('return game:GetService("UserInputService").JumpRequest')[0]);
			let began = null, steps = 0, last = at(root), flatPush = null;
			const t = run(2.5, (s) => {
				if (state(Swim, 'pushing') && !flatPush) flatPush = V(state(Swim, 'pushing'));
				if (began === null && state(Swim, 'climbing')) began = s;
				const p = at(root); steps = Math.max(steps, Math.hypot(...p.map((v, k) => v - last[k]))); last = p;
				if (!finite(X.cframeOf(root))) { bad(`${name}: they are nowhere`); return false; }
				return !(began !== null && !state(Swim, 'climbing'));
			});
			you.move = null;
			const p = at(root), up = p[1] - 3 - LEVEL;
			if (began === null) bad(`${name}: they do not get out`);
			else if (up < 0.4 || t > most) bad(`${name}: after ${t.toFixed(2)} s they stand ${up.toFixed(2)} over the water at ${p.map((v) => v.toFixed(1))}`);
			if (flatPush && Math.abs(flatPush[1]) > 1e-6) bad(`${name}: the push is not laid flat`);
			if (steps > 0.75) bad(`${name}: ${steps.toFixed(2)} studs in one picture`);
			out.push(`${name} ${t.toFixed(2)} s, up ${up.toFixed(1)}`);
			you.held = true; you.at = DRY.slice(); run(0.4);
		}
		return out.join('; ');
	},
	/* The wheels and the racks, the planks, the boat. */
	things() {
		you.at = DRY.slice(); run(1);
		const out = [];
		for (const i of [1, 2]) {
			const m = things(`Sluice${i}`), wheel = m.$children.find((c) => c.$name === 'Wheel'), rack = m.$children.find((c) => c.$name === 'Rack'), pivot = (o) => place.luau('return (...):GetPivot()', o)[0], low = pivot(rack).Y;
			say(m, 'Turned', 0); say(m, 'TurnedAt', now()); say(m, 'TurnRate', 0.1);
			let last = pivot(wheel), most = 0, sum = 0;
			run(4, () => { const c = pivot(wheel), d = place.luau('local a, b = ... local _, w = (a:Inverse() * b):ToAxisAngle() return math.deg(w)', last, c)[0]; most = Math.max(most, d); sum += d; last = c; if (!finite(c)) bad('a wheel is nowhere'); });
			say(m, 'TurnRate', 0); say(m, 'Turned', 0.4); run(0.6);
			const want = 0.4 * num('Sluice', 'Turns') * 360, up = pivot(rack).Y - low;
			if (Math.abs(sum - want) > want * 0.2) bad(`wheel ${i} has turned ${sum.toFixed(0)} degrees of ${want.toFixed(0)}`);
			if (most > 9) bad(`wheel ${i} jumps ${most.toFixed(1)} degrees`);
			if (Math.abs(up - 1.28) > 0.15) bad(`rack ${i} went up ${up.toFixed(2)}`);
			const plank = place.find(`${built.AREA}.Things`).$children.find((c) => c.$name === `ReadyPlank${i}`), lie = attribute(plank, 'Lie');
			say(plank, 'Stand', pivot(plank)); say(plank, 'Laid', now()); run(num('Plank', 'Seconds') + 0.2);
			const off = place.luau('local m, l = ... return (m:GetPivot().Position - l.Position).Magnitude', plank, lie)[0];
			if (off > 0.4) bad(`plank ${i} lies ${off.toFixed(2)} studs beside its place`);
			out.push(`wheel ${sum.toFixed(0)} degrees, rack ${up.toFixed(1)}, plank ${off.toFixed(2)}`);
		}
		const boat = things('Boat'), hull = X.prop(boat, 'PrimaryPart'), before = at(hull);
		say(boat, 'Goal', new X.Vector3(before[0] - 30, 12, before[2] + 10));
		let last = before, quick = 0; run(5, () => { const p = at(hull); if (last !== before) quick = Math.max(quick, Math.hypot(p[0] - last[0], p[2] - last[2]) * 60); last = p; });
		if (quick > num('Boat', 'Speed') * 1.05) bad(`the boat goes ${quick.toFixed(1)} studs a second`);
		if (Math.hypot(last[0] - before[0], last[2] - before[2]) < 8) bad('the boat does not go');
		if (Math.abs(last[1] - LEVEL - num('Boat', 'Over')) > 0.2) bad(`the boat lies at ${last[1].toFixed(2)}`);
		return `${out.join('; ')}; the boat ${quick.toFixed(1)} studs a second`;
	},
	/* What the server tells once; and the lake goes down. */
	events() {
		you.at = DRY.slice(); run(1);
		tell({ kind: 'splash', at: new X.Vector3(90, 12, -300), size: 1.4 }); run(0.3);
		tell({ kind: 'wave', at: new X.Vector3(90, 12, -320), toward: new X.Vector3(96, 13, -287) }); run(1.2);
		tell({ kind: 'wash', push: new X.Vector3(20, 14, 30), seconds: 0.5 }); run(0.2);
		if (!state(Yards, 'washed') || !root.$children.some((c) => c.$name === 'TLK_Wash' && X.isA(c, 'LinearVelocity'))) bad('the wave does not take them');
		run(0.6); if (state(Yards, 'washed') || root.$children.some((c) => c.$name === 'TLK_Wash')) bad('the wave does not let go of them');
		tell({ kind: 'run' }); run(1);
		tell({ kind: 'nothing' }); tell({}); tell(5); run(0.1);
		// down one step: the floats go with it, evenly
		const i = floats.findIndex((f) => f.$name === 'Float3');
		place.luau(`workspace:SetAttribute("LakeFrom", ${LEVEL}) workspace:SetAttribute("LakeTo", 7) workspace:SetAttribute("LakeFor", 5) workspace:SetAttribute("LakeAt", workspace:GetServerTimeNow())`);
		let last = drawn(i).top, jump = 0; run(6, () => { const d = drawn(i).top; jump = Math.max(jump, Math.abs(d - last)); last = d; });
		const rest = attribute(floats[i], 'Rest'), want = Math.max(7 + OVER, rest);
		if (Math.abs(last - want) > 0.25) bad(`after the first step it lies at ${last.toFixed(2)}, not ${want.toFixed(2)}`);
		if (jump > 0.2) bad(`with the water it goes ${jump.toFixed(2)} studs in one picture`);
		place.luau(`workspace:SetAttribute("LakeFrom", ${LEVEL}) workspace:SetAttribute("LakeTo", ${LEVEL}) workspace:SetAttribute("LakeFor", 0) workspace:SetAttribute("LakeAt", 0)`); run(1);
		return `the water goes down: ${jump.toFixed(2)} studs in one picture at most`;
	},
	/* The little fleet: dark while it drifts; the water puts it down on the way to the gate, and its candles catch one after another. */
	fleet() {
		you.at = [-60, 14, -650]; run(0.5);
		const many = place.luau('return #require(game:GetService("ReplicatedStorage").Config.Yards).Fleet.At')[0], boats = Array.from({ length: many }, (_, i) => things(`Fleet${i + 1}`));
		if (boats.some((b) => !b)) return bad('a boat of the little fleet is missing') || '';
		const flame = (b) => b.$children.find((c) => c.$name === 'Flame'), burns = (b) => X.prop(flame(b), 'Transparency') < 0.5 && X.prop(flame(b).$children.find((c) => X.isA(c, 'Light')), 'Enabled');
		if (boats.some(burns)) bad('a candle burns before its time');
		const hull = (b) => at(X.prop(b, 'PrimaryPart')), afloat = hull(boats[0]);
		if (Math.abs(afloat[1] - LEVEL) > 0.3) bad(`it lies at ${afloat[1].toFixed(2)} on a lake of ${LEVEL}`);
		place.luau(`workspace:SetAttribute("LakeFrom", 7) workspace:SetAttribute("LakeTo", 0) workspace:SetAttribute("LakeFor", 5) workspace:SetAttribute("LakeAt", workspace:GetServerTimeNow())`);
		say(place.find(`${built.AREA}.Things`), 'LitAt', now() + 1); run(0.05); // (the water of this check has just been set five studs lower)
		let last = boats.map(hull), jump = 0; const caught = [];
		run(6.5, () => { const p = boats.map(hull); p.forEach((q, i) => { if (caught.length || q[1] < 7.2) jump = Math.max(jump, Math.hypot(q[0] - last[i][0], q[1] - last[i][1], q[2] - last[i][2])); }); last = p; const n = boats.filter(burns).length; if (n > caught.length) caught.push(n); });
		if (caught.length !== many) bad(`the candles catch in ${caught.length} steps, not ${many}`);
		const order = boats.map((b, i) => { const home = place.luau(`return require(game:GetService("ReplicatedStorage").Config.Yards).Fleet.At[${i + 1}]`)[0]; return Math.hypot(hull(b)[0] - home.X, hull(b)[2] - home.Z); });
		if (Math.max(...order) > 0.05) bad(`one lies ${Math.max(...order).toFixed(2)} studs beside its place`);
		if (last.some((p) => p[1] > 5)) bad(`one hangs at ${Math.max(...last.map((p) => p[1])).toFixed(1)}`);
		if (jump > 0.25) bad(`one goes ${jump.toFixed(2)} studs in one picture`);
		say(place.find(`${built.AREA}.Things`), 'LitAt', undefined); run(0.2);
		if (boats.some(burns)) bad('a new run finds them burning');
		place.luau(`workspace:SetAttribute("LakeFrom", ${LEVEL}) workspace:SetAttribute("LakeTo", ${LEVEL}) workspace:SetAttribute("LakeFor", 0) workspace:SetAttribute("LakeAt", 0)`); run(1);
		return `${many} boats, ${caught.length} candles one after another, ${jump.toFixed(2)} studs in one picture at most, they lie at ${last.map((p) => p[1].toFixed(1)).join(' ')}`;
	},
	/* One of the dead who has fallen in. */
	dead() {
		you.at = DRY.slice(); run(0.5);
		const [m, joints] = place.luau(`
			local m = game:GetService("ReplicatedStorage").TLK_Bodies.dead_starved:Clone()
			m.Name = "dead_starved"
			m:SetAttribute("State", "Idle") m:SetAttribute("Seq", 0) m:SetAttribute("Move", 0) m:SetAttribute("Unit", "starved")
			m.PrimaryPart.Anchored = true
			m:PivotTo(CFrame.new(90, ${LEVEL} - 0.6, -310) * CFrame.Angles(math.rad(-82), 0, 0))
			m.Parent = workspace
			game:GetService("CollectionService"):AddTag(m, "TLK_Undead")
			local list = {} for _, d in m:GetDescendants() do if d:IsA("Motor6D") or d.ClassName == "AnimationConstraint" then table.insert(list, d) end end
			return m, list
		`);
		run(0.8); say(m, 'Thrash', true);
		const shape = () => place.luau('local s, n = 0, 1 for _, j in ... do local x, y, z = j.Transform:ToEulerAnglesXYZ() s += (x + y * 3 + z * 7) * n n += 1 end return s', joints)[0];
		let moved = 0, last = shape(), odd = 0; run(2, () => { const s = shape(); if (!Number.isFinite(s)) odd++; if (Math.abs(s - last) > 1e-3) moved++; last = s; });
		if (odd) bad('his body is nowhere'); if (moved < 90) bad(`he stirs in only ${moved} of 120 pictures`);
		place.luau('(...):Destroy()', m); run(0.3);
		return `stirs in ${moved} of 120 pictures`;
	},
	/* The Drowned One: every thing it does, as the server says it. */
	drowned() {
		you.at = [96, LEVEL - 0.24, -300]; run(0.5);
		const [m, joints] = place.luau(`
			local m = game:GetService("ServerStorage").Assets.Undead.the_drowned:Clone()
			m.Name = "the_drowned"
			for k, v in { Unit = "the_drowned", Type = "the_drowned", State = "Idle", Seq = 0, Move = 0, Do = "Swim", DoAt = workspace:GetServerTimeNow(), Hunts = 0.2 } do m:SetAttribute(k, v) end
			m.PrimaryPart.Anchored = true
			m:PivotTo(CFrame.new(60, ${LEVEL} - 2.6, -340))
			m.Parent = workspace
			game:GetService("CollectionService"):AddTag(m, "TLK_Undead")
			local list = {} for _, d in m:GetDescendants() do if d:IsA("Motor6D") or d.ClassName == "AnimationConstraint" then table.insert(list, d) end end
			return m, list
		`);
		const body = X.prop(m, 'PrimaryPart'), p = at(body);
		run(1);
		if (!state(Drowned, 'model')) { bad('the screen has not found it'); return ''; }
		if (!state(Drowned, 'stands')) bad('it is not posed');
		const heads = m.$children.find((c) => c.$name === 'Head'), out = [];
		let yaw = Math.atan2(-(you.at[0] - p[0]), -(you.at[2] - p[2]));
		const put = () => place.set(body, 'CFrame', new X.CFrame(...p, Math.cos(yaw), 0, Math.sin(yaw), 0, 1, 0, -Math.sin(yaw), 0, Math.cos(yaw)));
		const act = (does, seconds, speed, y) => {
			say(m, 'Do', does); say(m, 'DoAt', now());
			let last = null, quick = 0, odd = 0;
			run(seconds, () => {
				const dx = you.at[0] - p[0], dz = you.at[2] - p[2], far = Math.hypot(dx, dz) || 1, go = Math.min(speed / 60, Math.max(0, far - 2.7));
				yaw = Math.atan2(-dx, -dz); p[0] += dx / far * go; p[2] += dz / far * go; p[1] += (y - p[1]) * 0.08; put();
				const head = at(heads); if (!head.every(Number.isFinite) || joints.arr.some((j) => !finite(X.prop(j, 'Transform')))) odd++;
				if (last) quick = Math.max(quick, Math.hypot(...head.map((v, k) => v - last[k]))); last = head;
			});
			if (odd) bad(`${does}: it is nowhere in ${odd} pictures`);
			if (quick > 1.6) bad(`${does}: its head goes ${quick.toFixed(2)} studs in one picture`);
			out.push(`${does} ${state(Drowned, 'speed').toFixed(0)}`);
		};
		act('Swim', 1.5, 12, LEVEL - 2.6); act('Hunt', 1.6, 40, LEVEL - 1.1); act('Rear', 1, 0, LEVEL + 1.4); act('Wave', 0.4, 0, LEVEL + 1.4); act('Hunt', 0.6, 20, LEVEL - 1.1); act('Knock', 0.8, 0, LEVEL - 3); act('Take', 1, 0, LEVEL - 0.8);
		// the lake is out: it lies in its pool, rises, runs, strikes the bars
		place.luau('workspace:SetAttribute("LakeFrom", 1.4) workspace:SetAttribute("LakeTo", 1.4)');
		const g = place.world.hooks.raycast(new X.Vector3(-130, 9, -604), new X.Vector3(0, -30, 0)), floor = g === undefined ? 1 : g.Position.Y;
		you.at = [-118, floor + 4, -560]; p[0] = -132; p[1] = floor + 3; p[2] = -604;
		act('Lie', 1, 0, floor + 3); act('Rise', 1.9, 0, floor + 4); act('Crawl', 2, 18, floor + 4.6);
		if (state(Drowned, 'slaps') < 3) bad(`its hands struck the ground ${state(Drowned, 'slaps')} times`);
		act('Take', 0.9, 0, floor + 4.6); act('Bars', 2, 0, floor + 4.6);
		place.luau('(...):Destroy()', m); run(1);
		if (state(Drowned, 'model')) bad('it is gone and the screen still holds it');
		place.luau(`workspace:SetAttribute("LakeFrom", ${LEVEL}) workspace:SetAttribute("LakeTo", ${LEVEL})`);
		return out.join(', ');
	},
};
const asked = process.argv.slice(2).filter((a) => scenes[a]);
for (const name of asked.length ? asked : Object.keys(scenes)) { const began = Date.now(); const line = scenes[name](); console.log(`${name.padEnd(9)}${line}  (${((Date.now() - began) / 1000).toFixed(1)} s)`); }
console.log(wrong.length ? `${wrong.length} wrong` : 'the screen of the Drowned Yards: all is well');
process.exit(wrong.length ? 1 : 0);
