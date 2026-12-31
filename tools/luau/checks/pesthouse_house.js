'use strict';
/*
	checks/pesthouse_house.js - builds the Pest House offline with tools/BuildPestHouse.luau, in the saved castle, and measures it.

		node tools/luau/checks/pesthouse_house.js [--say]        about 15 seconds; --say tells the numbers too; exit code 1 when something is wrong

	Asked of it: is what stands there what configs/PestHouse says (the Nurse finds her ways on that plan, so a bed in another place would
	be a bed she walks through, or a wall nobody sees); is there a floor everywhere; can nobody get out of the rooms or behind the house;
	does nothing hang in the air; do no two faces that can be seen lie in one plane (they would flicker, and offline nothing flickers);
	are the parts and the lights as few as they were meant to be; does the old yard come back; is nothing loose
	(there is no gravity offline: what is not anchored falls only in the real Studio), and does every piece of the Nurse hang on her by a joint.
*/
const path = require('node:path');
const { stage, unjoined, AREA, WARD, X } = require('./pesthouse_stage.js'), { fights } = require('../planes.js'), { hangs } = require('../hangs.js');

const say = process.argv.includes('--say'), wrong = [];
const bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const S = stage({ bad: (text) => bad(`the tool: ${text}`) }), { place } = S, kit = S.kit(), ground = S.ground();
if (say) console.log(S.said);
const V = (v) => [v.X, v.Y, v.Z], house = S.house(), parts = X.partsOf(house), name = (p) => X.fullName(p).split('PestHouse.')[1] || X.fullName(p);
const cfg = place.require('ReplicatedStorage.Config.PestHouse'), Plan = place.require('ReplicatedStorage.Shared.World.PestPlan'), F = place.get(cfg, 'Floor'), G = place.get(cfg, 'Ground');
const planOf = (r) => { const [p] = place.luau('local cfg, P, r = ... return P.new(cfg, r)', cfg, Plan, r), [f] = place.luau('local p = ... return function(x, z) return p:isFree(x, z) end', p); return (x, z) => place.call(f, x, z)[0]; };
const [inside] = place.luau('local c = ... return function(x, z) return c.contains(Vector3.new(x, 4, z)) end', cfg), isIn = (x, z) => place.call(inside, x, z)[0];

// 1. how much of it there is
const lights = house.$children.length && (function count(i) { return (X.isA(i, 'Light') ? 1 : 0) + i.$children.reduce((n, c) => n + count(c), 0); })(house);
const weighs = parts.reduce((n, p) => n + (X.prop(p, 'Transparency') < 1 ? kit.triangles(p).length : 0), 0);
if (say) console.log(`${parts.length} parts, ${lights} lights, ${weighs} triangles`);
if (weighs > 6e5) bad(`${weighs} triangles: heavier than the area that stood here before (619,000)`);
if (parts.length >= 2600) bad(`${parts.length} parts, not under 2600`);
if (lights !== 11) bad(`${lights} lights, not 11 (the torch by the door, the hearth, four fires, five shared)`);

{ // no light that casts no shadow comes through a wall from outside
	const rooms = Object.entries(place.toJS(place.get(cfg, 'Rooms'))), in_ = [];
	(function walk(i) { if (i === house) return; for (const c of i.$children) { if (X.isA(c, 'PointLight') && !X.prop(c, 'Shadows') && X.isA(i, 'BasePart')) { const p = X.cframeOf(i); if (p.Z < place.get(cfg, 'Yard')) for (const [id, r] of rooms) { const d = Math.hypot(Math.max(r.X0 - p.X, 0, p.X - r.X1), Math.max(r.Z0 - p.Z, 0, p.Z - r.Z1)); if (d < X.prop(c, 'Range') - 0.01) in_.push(`${X.fullName(i).split('.').slice(-3).join('.')} reaches into ${id}`); } } walk(c); } })(place.find('Workspace.Gameplay.Battleground'));
	if (in_.length) bad(`light through a wall: ${in_.join(' | ')}`);
}

// 2. what can be met, in a net of 8 studs
const solid = [...parts, ...X.partsOf(place.find(AREA)).filter((p) => !parts.includes(p)), ...X.partsOf(place.find(`${WARD}.Structure`))].filter((p) => X.prop(p, 'CanCollide')).map((p) => { const c = X.cframeOf(p), h = V(X.prop(p, 'Size')).map((v) => v / 2); return { p, c, h, r: Math.hypot(...h) }; });
const net = new Map(), doors = new Set(parts.filter((p) => /^Doors\.(front|cold|last)\./.test(name(p))));
for (const s of solid) for (let i = Math.floor((s.c.X - s.r) / 8); i <= Math.floor((s.c.X + s.r) / 8); i++) for (let j = Math.floor((s.c.Z - s.r) / 8); j <= Math.floor((s.c.Z + s.r) / 8); j++) { const k = `${i},${j}`; if (!net.has(k)) net.set(k, []); net.get(k).push(s); }
const within = (s, x, y, z) => { const q = X.pointToObject(s.c, new X.Vector3(x, y, z)); return Math.abs(q.X) <= s.h[0] && Math.abs(q.Y) <= s.h[1] && Math.abs(q.Z) <= s.h[2]; };
/* What an upright body meets at x, z (half as wide as w), its feet on the floor; the leaves of the doors do not count unless they are asked for. */
function met(x, z, w, shut = false) {
	const near = new Set();
	for (const a of [-1, 1]) for (const b of [-1, 1]) for (const s of net.get(`${Math.floor((x + a) / 8)},${Math.floor((z + b) / 8)}`) || []) near.add(s);
	for (const s of near) {
		if (doors.has(s.p) && !shut) continue;
		if (Math.hypot(s.c.X - x, s.c.Z - z) > s.r + w) continue;
		for (const y of [F + 0.5, F + 1.8, F + 3.4, F + 5.2]) for (const [a, b] of [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1], [0.7, 0.7], [-0.7, 0.7], [0.7, -0.7], [-0.7, -0.7]]) if (within(s, x + a * w, y, z + b * w)) return s.p;
	}
	return null;
}
{ // (the plan is kept in halves of a stud: a third of one is its grain)
	const free = planOf(1), thing = planOf(0.05), here = new Map(), gone = [], holes = [];
	let cells = 0;
	for (let x = -160.99; x < 168; x++) for (let z = -221.99; z < -87; z++) {
		if (free(x, z)) {
			cells++;
			const p = met(x, z, 0.65);
			if (p) here.set(name(p), [...(here.get(name(p)) || []), `${x.toFixed(0)},${z.toFixed(0)}`]);
			const under = (net.get(`${Math.floor(x / 8)},${Math.floor(z / 8)}`) || []).some((s) => /^Shell\.Floors/.test(name(s.p)) && Math.abs(s.c.Y + s.h[1] - F) < 0.09 && (within(s, x + 0.1, F - 0.2, z + 0.1) || within(s, x - 0.1, F - 0.2, z - 0.1))); // (between two boards is a seam)
			if (!under) holes.push(`${x.toFixed(0)},${z.toFixed(0)}`);
		} else if (isIn(x, z) && z < -89 && z > -219 && !thing(x, z) && !met(x, z, 0.65)) gone.push(`${x.toFixed(0)},${z.toFixed(0)}`);
	}
	for (const [n, l] of here) bad(`${n} stands where the plan says one can go: ${l.length} places, ${l.slice(0, 3).join(' | ')}`);
	if (gone.length) bad(`the plan has something where nothing stands: ${gone.length} places, ${gone.slice(0, 5).join(' | ')}`);
	if (holes.length) bad(`no floor at ${holes.length} places: ${holes.slice(0, 5).join(' | ')}`);
	if (say) console.log(`${cells} places where one can stand: free in the house, and with a floor`);
}

// 3. who starts in the washing room, all doors open, comes into every room and to nothing else; who starts in the yard, all doors shut, to nothing but the yard
const flood = (x0, z0, shut, north = -219) => { // (what is behind the last door is the castle's gate)
	const seen = new Set([`${x0},${z0}`]), next = [[x0, z0]];
	while (next.length) {
		const [i, j] = next.pop();
		for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
			const x = i + a, z = j + b, k = `${x},${z}`;
			if (seen.has(k) || Math.abs(x) > 176 || z < north || z > -60) continue;
			if (met(x + 0.01, z + 0.01, 0.6, shut)) continue;
			seen.add(k);
			next.push([x, z]);
		}
	}
	return [...seen].map((k) => k.split(',').map(Number));
};
{
	const doorway = planOf(1);
	const yard = (x, z) => z > -89 || (x > 34 && z > -109);
	const strays = flood(0, -95, false).filter(([x, z]) => !isIn(x, z) && !yard(x, z) && !doorway(x, z));
	if (strays.length) bad(`one gets out of the rooms: ${strays.length} places, ${strays.slice(0, 5).join(' | ')}`);
	const behind = flood(0, -70, true).filter(([x, z]) => !yard(x, z));
	if (behind.length) bad(`one gets behind the house from the yard: ${behind.length} places, ${behind.slice(0, 5).join(' | ')}`);
	const all = flood(0, -95, false), rooms = place.toJS(place.luau('local c = ... local t = {} for _, r in c.Rooms do table.insert(t, { r.id, r.X0, r.X1, r.Z0, r.Z1 }) end return t', cfg)[0]);
	for (const [id, x0, x1, z0, z1] of rooms) { const n = all.filter(([x, z]) => x > x0 && x < x1 && z > z0 && z < z1).length; if (n < (x1 - x0) * (z1 - z0) * 0.4) bad(`of the ${id} only ${n} places can be reached`); }
}

// 4. nothing hangs in the air: every thing that is seen touches, by its true shape, another that touches the house's floors, walls or roofs
{
	const seen = parts.filter((p) => X.prop(p, 'Transparency') < 0.95 && p.$name !== 'Shaft' && p.$name !== 'Flame').map((p) => {
		const lo = [9e9, 9e9, 9e9], hi = [-9e9, -9e9, -9e9];
		for (const t of kit.triangles(p)) for (const q of t) for (let i = 0; i < 3; i++) { lo[i] = Math.min(lo[i], q[i]); hi[i] = Math.max(hi[i], q[i]); }
		return { p, lo, hi };
	});
	const loose = new Map();
	for (const s of hangs({ kit, things: seen.map((s) => s.p), holds: (p, lo) => /^Shell\./.test(name(p)) || lo[1] <= G + 0.05 })) loose.set(name(s.part), [...(loose.get(name(s.part)) || []), s.lo.map((v, i) => ((v + s.hi[i]) / 2).toFixed(1)).join(',')]);
	for (const [n, l] of loose) bad(`${n} hangs in the air: ${l.length}, at ${l.slice(0, 3).join(' | ')}`);
	// and what has feet has them on the floor: not in the air, not sunk
	for (const s of seen) {
		if (/^Lamb/.test(name(s.p)) || !/^(Bier|Cot_Wood|Chest_Wood|Chair_Wood|Leg|Foot|Upright|Basket|Stand|ChildBed|Tub|Bucket|Oven|Case|Stem|Post|Shoe)$/.test(s.p.$name) || /^(Outside|Shell)/.test(name(s.p))) continue;
		const off = s.lo[1] - F;
		if (off > 0.12 || off < -0.4) bad(`${name(s.p)} at ${s.lo[0].toFixed(1)},${s.lo[2].toFixed(1)} has its foot ${off.toFixed(2)} from the floor`);
	}
}

{ // the child's corner, by the true shapes (its cot is so high that anything over it counted as held): the lamb's head lies on the pillow, her
	// name is on the board and not before it, and there is a picture in the frame
	const of = (n) => parts.filter((p) => p.$name === n), at = (p) => X.cframeOf(p), head = of('Head').find((p) => /^Lamb/.test(name(p)));
	const under = head && kit.ray(V(at(head)), [0, -1, 0], 4, of('ChildBedLinen')), gap = under ? under.d - X.prop(head, 'Size').Y / 2 : 9;
	if (gap > 0.1 || gap < -0.15) bad(`the lamb's head is ${gap.toFixed(2)} over its pillow`);
	const strokes = of('Chalk').filter((p) => !/^Rule/.test(name(p))), off = strokes.map((p) => { const c = at(p), board = kit.ray([c.X, c.Y, c.Z + 1], [0, 0, -1], 3, of('ChildBed')); return board ? c.Z - (c.Z + 1 - board.d) : 9; });
	if (strokes.length !== 11 || off.some((d) => d < -0.02 || d > 0.05)) bad(`her name on the bed board: ${strokes.length} strokes, off it by ${off.map((d) => d.toFixed(2)).join(' ')}`);
	const print = (function find(i) { return X.isA(i, 'Decal') && i.$name === 'Print' ? i : i.$children.reduce((f, c) => f || find(c), null); })(house);
	if (!print || !/^rbxassetid:\/\/\d+$/.test(String(X.prop(print, 'Texture')))) bad('the frame beside the cot has no picture in it');
	else if (say) console.log(`the lamb's head ${gap.toFixed(2)} over its pillow, her name in ${strokes.length} strokes, the picture ${X.prop(print, 'Texture')}`);
}

{ // THE RULE in the boy's hand beside the front door: word for word (docs/Story.md), on its boards, no higher than he reaches, and nothing before
	// it for whoever comes from the yard or takes his torch
	const strokes = parts.filter((p) => /^Rule\.Chalk/.test(name(p))), at = (p) => V(X.cframeOf(p)), others = parts.filter((p) => !/^Rule\.Chalk/.test(name(p)) && X.prop(p, 'Transparency') < 0.95);
	const C = place.luau(`local C = require(game.ReplicatedStorage.Config.PestHouse).Chalk return table.concat(C.Rows, " ") .. "|" .. C.Toy`)[0];
	if (C !== 'She fears fire. Do not let yours go out.|lamb') bad(`the chalk says "${C}"`);
	const top = Math.max(...strokes.map((p) => at(p)[1])) - G, off = strokes.filter((p) => { const c = at(p), wall = kit.ray([c[0], c[1], c[2] + 1], [0, 0, -1], 3, others); return !wall || Math.abs(wall.d - 1) > 0.02; });
	const eyes = [[4, G + 5, -70], [5, G + 5, -80], [9, G + 5, -79]], hidden = eyes.map((e) => strokes.filter((p) => { const c = at(p), way = c.map((v, i) => v - e[i]), far = Math.hypot(...way), h = kit.ray(e, way.map((v) => v / far), far - 0.08, others); return !!h; }).length);
	if (strokes.length < 150 || off.length || top > 4.75 || hidden.some((n) => n > strokes.length * 0.04)) bad(`the rule in chalk: ${strokes.length} strokes, ${off.length} not on the boards, the highest ${top.toFixed(1)} over the ground, hidden from the yard, from the torch, from before it: ${hidden.join(', ')}`);
	else if (say) console.log(`the rule in chalk: ${strokes.length} strokes, the highest ${top.toFixed(1)} over the ground, hidden from the yard, from the torch, from before it: ${hidden.join(', ')}`);
}

{ // no two faces that look different lie in one plane where somebody can see it: seen from wherever one comes to, in the house, in the yard before it, behind the last door
	const eyes = [...flood(0, -70, true), ...flood(0, -95, false), ...flood(153, -224, true, -250)].filter(([x, z]) => x % 3 === 0 && z % 3 === 0).map(([x, z]) => [x, (isIn(x, z) ? F : G) + 5, z]);
	const { pairs, seen } = fights({ kit, mine: parts, others: [...X.partsOf(place.find(AREA)), ...X.partsOf(place.find(`${WARD}.Structure`))], eyes, open: doors, name });
	for (const [n, l] of seen) bad(`${n} lie in one plane and would flicker: ${l.length} times, at ${l.slice(0, 3).join(' | ')}`);
	if (say) console.log(`${pairs} pairs of faces lie in one plane, ${[...seen.values()].flat().length} of them where they can be seen (${eyes.length} places to look from)`);
}

{ // streaming promises 64 studs and the corridor is 122 long: every piece of the house comes whole
	const pieces = [...['Shell', 'Outside', 'Doors', 'Candles', 'Fires', 'Shared', 'Hiding', 'Lamps', 'Solid', 'Zones', 'Window'].map((n) => house.$children.find((c) => c.$name === n)), ...house.$children.find((c) => c.$name === 'Rooms').$children];
	const loose = pieces.filter((m) => !m || !X.isA(m, 'Model') || !/Atomic/.test(String(X.prop(m, 'ModelStreamingMode'))));
	if (loose.length) bad(`${loose.map((m) => m ? m.$name : 'a piece that is not there').join(', ')}: would reach a screen in bits`);
}

// 5. the whole of it stays under the castle's wall, and where it was meant to stand
for (const p of parts) { const c = X.cframeOf(p), r = X.prop(p, 'Size').Y / 2; if (c.Y + r > 62) bad(`${name(p)} is higher than the castle's wall`); if (c.Z > -78) bad(`${name(p)} stands in the arrival yard`); }

{ // nothing is loose; and her body, as tools/BuildNurse.luau makes it, is one thing on one anchored root
	const loose = parts.filter((p) => !X.prop(p, 'Anchored'));
	if (loose.length) bad(`${loose.length} parts are not anchored: ${loose.slice(0, 5).map(name).join(', ')}`);
	place.runFile(path.join(place.root, 'tools/BuildNurse.luau'));
	const her = place.find('ServerStorage.Assets.Undead.dead_nurse'), root = her && X.prop(her, 'PrimaryPart');
	if (!root || !X.prop(root, 'Anchored')) bad('the Nurse has no anchored root: she would fall');
	else { const off = unjoined(place, her, root); if (off.length) bad(`the Nurse: ${off.slice(0, 6).join('; ')}`); else if (say) console.log(`the Nurse: ${X.partsOf(her).length} parts on one anchored root, each by a joint`); }
}

// 6. it may be built again, and the old yard comes back
{
	const away = place.find('ServerStorage.Assets.Retired.Area1').$children.length, before = parts.length;
	const again = String(place.call(S.tool)[0]);
	const now = X.partsOf(S.house()).length;
	if (now !== before) bad(`built again it has ${now} parts, not ${before}`);
	if (!/; 0 old things/.test(again)) bad(`built again it moved things a second time: ${again}`);
	place.call(S.tool, 'undo');
	if (S.house()) bad('"undo" leaves the house standing');
	const left = place.find('ServerStorage.Assets.Retired.Area1').$children.length, old = ['Ruin', 'Woodshed', 'Barracks', 'Camp', 'MusterYard', 'BurntStore', 'WatchPlatform', 'Barricade', 'LastStand', 'SergeantsHouse'].filter((n) => !place.find(`${AREA}.${n}`));
	if (left || old.length) bad(`"undo" leaves ${left} old things away; missing: ${old.join(', ') || 'none'}`);
	if (say) console.log(`${away} old things went, and came back`);
}
void ground;
console.log(wrong.length ? `${wrong.length} wrong` : 'the house is as it was drawn');
process.exit(wrong.length ? 1 : 0);
