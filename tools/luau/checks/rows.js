'use strict';
/*
	checks/rows.js - the Weeping Rows as tools/BuildRows.luau builds them, asked offline (docs/plans/designs/weeping-rows.md).

		node tools/luau/checks/rows.js [count ways tight doors keep ropes reach seats flicker hang]
		                                                              (nothing named: all but the last two, 3 s; those: a minute)

	count   how many parts, and that none stands outside the walls
	ways    where the women's map says "free" nothing solid stands in somebody's way, from his ankles to over his head
	tight   whoever walks and squeezes along every wall gets into every lane, yard and house, and nowhere else
	doors   each of the fourteen leaves fills its hole, and swings open without going through a table or a bed
	keep    the one window high in the keep is seen from the court and from Gate Street
	ropes   no rope of the gate goes through a roof
	reach   bells, candles, winch, letters, rattle: seen from where somebody stands who wants them
	seats   nobody sits in a wall, and whoever leans on one has one behind her
	flicker which faces that can be seen lie in one plane with another (tools/luau/planes.js)
	hang    what touches nothing that stands (tools/luau/hangs.js)
*/
const { build, V } = require('./rows_place.js');
const X = require('../roblox.js');

const wanted = process.argv.slice(2).filter((a) => !a.startsWith('--'));
const want = (name) => !wanted.length || wanted.includes(name);
let wrong = 0;
const bad = (text) => { wrong++; if (wrong < 60) console.log(`  WRONG  ${text}`); };
const good = (text) => console.log(`  ok     ${text}`);

const t0 = Date.now();
const b = build({ side: 'server', seed: 3, bad });
const { place, num, at, size, attribute, kit } = b;
const root = place.find(b.AREA);
const parts = X.partsOf(root), all = b.standing();
const G = num('Ground'), F = num('Floor');
const list = (...keys) => { const t = num(...keys), out = []; for (let i = 1; place.get(t, i) !== undefined; i++) out.push(place.get(t, i)); return out; };
const rooms = list('Rooms').map((r) => Object.fromEntries(['id', 'kind', 'X0', 'X1', 'Z0', 'Z1'].map((k) => [k, place.get(r, k)])));
const doors = list('Doors').map((r) => Object.fromEntries(['id', 'x', 'z', 'along', 'house'].map((k) => [k, place.get(r, k)])));
const gaps = list('Gaps').map((r) => Object.fromEntries(['x', 'z', 'along', 'wide'].map((k) => [k, place.get(r, k)])));
const roomAt = (x, z, by = 0) => rooms.find((r) => x > r.X0 - by && x < r.X1 + by && z > r.Z0 - by && z < r.Z1 + by);

/* What somebody cannot walk through, by cells of eight studs. */
const inLeaf = (p) => { for (let q = p; q; q = q.$parent) if (q.$name === 'Doors' || q.$name === 'Leaf') return true; return false; };
function solids(from, ask) {
	const cells = new Map();
	for (const p of from) {
		if (!X.prop(p, 'CanCollide') || !ask(p)) continue;
		const c = X.cframeOf(p), s = V(X.prop(p, 'Size')).map((v) => v / 2);
		const m = [[c.$00, c.$01, c.$02], [c.$10, c.$11, c.$12], [c.$20, c.$21, c.$22]], o = [c.X, c.Y, c.Z];
		const h = m.map((row) => Math.abs(row[0]) * s[0] + Math.abs(row[1]) * s[1] + Math.abs(row[2]) * s[2]);
		if (o[1] - h[1] > G + 9 || o[1] + h[1] < G + 0.75) continue; // over the head, or lower than a step
		const it = { p, o, m, s, h };
		for (let i = Math.floor((o[0] - h[0] - 1) / 8); i <= Math.floor((o[0] + h[0] + 1) / 8); i++) for (let k = Math.floor((o[2] - h[2] - 1) / 8); k <= Math.floor((o[2] + h[2] + 1) / 8); k++) { const key = i + ',' + k; if (!cells.has(key)) cells.set(key, []); cells.get(key).push(it); }
	}
	// the first solid thing in a column as wide as a body at (x, z)
	return (x, z, r = 0.95, heights = [1, 2.2, 3.4, 4.6, 5.4]) => {
		for (const it of cells.get(Math.floor(x / 8) + ',' + Math.floor(z / 8)) || []) {
			if (Math.abs(x - it.o[0]) > it.h[0] + r || Math.abs(z - it.o[2]) > it.h[2] + r) continue;
			for (const y of heights) {
				const d = [x - it.o[0], G + y - it.o[1], z - it.o[2]];
				// the nearest point of the box to the middle of the column
				const l = [0, 1, 2].map((j) => it.m[0][j] * d[0] + it.m[1][j] * d[1] + it.m[2][j] * d[2]);
				const n = l.map((v, j) => Math.max(-it.s[j], Math.min(it.s[j], v)));
				const w = it.m.map((row) => row[0] * (l[0] - n[0]) + row[1] * (l[1] - n[1]) + row[2] * (l[2] - n[2]));
				if (Math.hypot(w[0], w[2]) < r && Math.abs(w[1]) < 0.3) return it.p;
			}
		}
		return null;
	};
}
const stands = solids(all, (p) => !inLeaf(p));

if (want('count')) {
	const names = {};
	for (const p of parts) { const n = X.fullName(p).slice(b.AREA.length + 1).split('.')[0]; names[n] = (names[n] || 0) + 1; }
	if (parts.length > 8000) bad(`${parts.length} parts`); else good(`${parts.length} parts: ${Object.entries(names).map(([k, v]) => `${k} ${v}`).join(', ')}`);
	for (const p of parts) { const c = X.cframeOf(p); if (X.prop(p, 'Transparency') < 1 && (Math.abs(c.X) > 181 || c.Z > -1487 || c.Z < -1727)) bad(`${X.fullName(p).slice(b.AREA.length + 1)} stands outside the walls: ${c.X.toFixed(0)}, ${c.Z.toFixed(0)}`); }
	for (const p of parts) if (!X.prop(p, 'Anchored')) bad(`${p.$name} is loose`);
}

/* The map of the women, asked in one go. */
const [free] = place.luau(`
	local R = game:GetService("ReplicatedStorage")
	local H, Plan = require(R.Config.Rows), require(R.Shared.World.PestPlan)
	local plan = Plan.new(H, H.Run.Body)
	return function(points) local out = {} for i, p in points do out[i] = if plan:isFree(p[1], p[2]) then "1" else "0" end return table.concat(out) end
`);
const isFree = (points) => String(place.call(free, place.toLua(points))[0]);

if (want('ways')) {
	const points = [];
	for (const r of rooms) for (let x = r.X0 + 0.5; x < r.X1; x += 1) for (let z = r.Z0 + 0.5; z < r.Z1; z += 1) if (z > -1720) points.push([x, z]);
	const map = isFree(points), stood = new Map();
	let n = 0, shut = 0;
	points.forEach(([x, z], i) => {
		if (map[i] !== '1') return;
		n++;
		const p = stands(x, z, 0.8); // (the map is drawn in steps of half a stud)
		if (p) { shut++; const key = X.fullName(p).slice(b.AREA.length + 1).replace(/\.\w+$/, ''); if (!stood.has(key)) stood.set(key, [0, x, z, p.$name]); stood.get(key)[0]++; }
	});
	for (const [key, [k, x, z, name]] of stood) bad(`${key}.${name} stands in the way at ${k} places, first ${x.toFixed(1)}, ${z.toFixed(1)} (${(roomAt(x, z) || {}).id})`);
	if (!shut) good(`${n} places the women's map calls free are free`);
}

if (want('tight')) {
	const step = 0.5, seen = new Set(), key = (i, k) => i * 4096 + k;
	const start = [Math.round(-154 / step), Math.round(-1500 / step)], todo = [start], into = new Set();
	const passage = (x, z) => z > -1491.4 && x < -130; // (the way they came: the camp)
	seen.add(key(start[0] + 1000, start[1] + 4000));
	let out = 0;
	while (todo.length) {
		const [i, k] = todo.pop(), x = i * step, z = k * step;
		if (passage(x, z) || z < -1719) continue;
		const r = roomAt(x, z);
		if (r) into.add(r.id);
		else if (!roomAt(x, z, 1.3)) { if (out++ < 6) bad(`somebody gets out of the lanes at ${x}, ${z}`); continue; }
		for (const [a, c] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
			const id = key(i + a + 1000, k + c + 4000);
			if (seen.has(id)) continue;
			seen.add(id);
			if (!stands((i + a) * step, (k + c) * step, 0.8)) todo.push([i + a, k + c]);
		}
	}
	for (const r of rooms) if (!into.has(r.id)) bad(`nobody gets into ${r.id}`);
	if (!out && into.size === rooms.length) good(`${seen.size} steps along every wall: into all ${rooms.length} lanes, yards and houses, and nowhere else`);
}

if (want('doors')) {
	const folder = place.find(`${b.AREA}.Doors`);
	let n = 0;
	for (const d of doors) {
		const leaf = folder.$children.find((c) => c.$name === d.id);
		if (!leaf) { bad(`no leaf for ${d.id}`); continue; }
		const hinge = attribute(leaf, 'HingeAt'), opens = attribute(leaf, 'Opens');
		// shut: it covers the hole from side to side
		const along = d.along === 'x' ? 'X' : 'Z', mid = d.along === 'x' ? d.x : d.z;
		const boards = X.partsOf(leaf).filter((p) => p.$name === 'Board');
		const ends = boards.flatMap((p) => { const c = X.cframeOf(p), s = X.prop(p, 'Size').X / 2, a = along === 'X' ? Math.abs(c.$00) : Math.abs(c.$20); return [c[along] - a * s - mid, c[along] + a * s - mid]; });
		if (Math.min(...ends) > -2.05 || Math.max(...ends) < 2.05 || Math.min(...ends) < -2.3 || Math.max(...ends) > 2.3) bad(`${d.id} does not fill its hole: ${Math.min(...ends).toFixed(2)} to ${Math.max(...ends).toFixed(2)}`);
		// open: nothing solid where its boards are then
		const house = rooms.find((r) => r.id === d.house), t = opens * Math.PI / 180;
		for (const p of boards) for (const y of [1.2, 3, 5]) {
			const c = X.cframeOf(p), dx = c.X - hinge.X, dz = c.Z - hinge.Z, x = hinge.X + dx * Math.cos(t) + dz * Math.sin(t), z = hinge.Z - dx * Math.sin(t) + dz * Math.cos(t);
			if (!(x > house.X0 - 0.4 && x < house.X1 + 0.4 && z > house.Z0 - 0.4 && z < house.Z1 + 0.4)) bad(`${d.id} opens out of its house: ${x.toFixed(1)}, ${z.toFixed(1)}`);
			const hit = stands(x, z, 0.22, [y]);
			if (hit && Math.hypot(x - hinge.X, z - hinge.Z) > 0.9) bad(`${d.id} open goes into ${X.fullName(hit).slice(b.AREA.length + 1)}`);
		}
		n++;
	}
	if (n === doors.length) good(`${n} doors fill their holes and open inward`);
}

if (want('keep')) {
	const k = V(num('Keep', 'At'));
	const high = all.filter((p) => X.prop(p, 'Transparency') < 1);
	let hid = 0, n = 0;
	for (const [x, z] of [[-158, -1500], [-154, -1500], [-150, -1500], [-154, -1510], [-157, -1514], [-154, -1522], [-154, -1530], [-151, -1540], [-157, -1540]]) {
		const o = [x, G + 5, z], d = k.map((v, i) => v - o[i]), hit = kit.ray(o, d, 420, high);
		n++;
		if (hit) { hid++; console.log(`         from ${x}, ${z} it stands behind ${X.fullName(hit.part).split('.').slice(-3).join('.')}`); }
	}
	if (hid > 4) bad(`the window in the keep is hidden from ${hid} of ${n} places`); else good(`the window in the keep is seen from ${n - hid} of ${n} places`);
}

if (want('ropes')) {
	const works = place.find(`${b.AREA}.Works`), roofs = parts.filter((p) => !/\.(Works|post)\./.test(X.fullName(p)) && X.prop(p, 'Transparency') < 1 && X.cframeOf(p).Y > G + 7);
	let n = 0, through = 0;
	for (const m of works.$children) if (/^Rope_/.test(m.$name)) for (const p of X.partsOf(m)) {
		if (p.$name !== 'Rope') continue;
		const c = X.cframeOf(p), l = X.prop(p, 'Size').X, o = [c.X - c.$00 * l / 2, c.Y - c.$10 * l / 2, c.Z - c.$20 * l / 2], hit = kit.ray(o, [c.$00, c.$10, c.$20], l, roofs);
		n++;
		if (hit) { through++; if (through < 8) bad(`${m.$name} goes through ${X.fullName(hit.part).slice(b.AREA.length + 1)} at ${o.map((v) => v.toFixed(0)).join(', ')}`); }
	}
	if (!through) good(`${n} pieces of rope hang free of every roof`);
}

if (want('reach')) {
	const eyes = 4.6, seen = all.filter((p) => X.prop(p, 'CanQuery') && X.prop(p, 'Transparency') < 1);
	const clear = (from, to, name) => { const d = to.map((v, i) => v - from[i]), long = Math.hypot(...d), hit = kit.ray(from, d, long - 0.7, seen); if (hit) bad(`${name}: ${X.fullName(hit.part).split('.').slice(-3).join('.')} stands before it`); else good(`${name}, ${long.toFixed(1)} studs`); };
	const works = place.find(`${b.AREA}.Works`), bells = works.$children.find((c) => c.$name === 'Bells');
	for (const m of bells.$children) { const p = V(attribute(m, 'Mouth')), bell = list('Bells').find((q) => place.get(q, 'id') === m.$name), n = place.get(bell, 'out') === 'N' ? 1 : -1; for (const dx of [-3, 3]) clear([p[0] + dx, G + eyes, p[2] + n * 2.4], [p[0], p[1] - 0.4, p[2]], `the bell of ${m.$name}`); }
	for (const w of list('Windows')) {
		const h = place.get(w, 'house'), out = place.get(w, 'out'), x = place.get(w, 'x'), z = place.get(w, 'z'), o = { N: [0, 1], S: [0, -1], E: [1, 0], W: [-1, 0] }[out];
		const flame = [x - o[0] * 0.45, F + num('Window', 'Sill') + 1.2, z - o[1] * 0.45];
		clear([x - o[0] * 4.9, F + eyes, z - o[1] * 4.9], flame, `the candle of ${h}, from her table`);
		if (h !== num('First', 'house')) clear([x + o[0] * 4, G + eyes, z + o[1] * 4], flame, `the candle of ${h}, from the lane`); // (her shutter is shut at first)
	}
	const at3 = V(num('Winch', 'At'));
	clear([146, G + eyes, -1646.5], at3, 'the winch');
	clear([28, G + eyes, -1607], V(num('Toy', 'At')), 'the rattle');
	const chalk = V(num('Chalk', 'At'));
	clear([-152, G + eyes, -1500], [chalk[0], chalk[1], chalk[2] + 0.3], 'the rule on the wall');
	for (const p of place.find(`${b.AREA}.Marks.Letters`).$children) { const c = V(X.cframeOf(p).Position), from = { Anne: [c[0] - 0.4, F + eyes, c[2] - 3.2], Mast: [c[0] - 5, G + eyes, c[2] - 1], Stall: [c[0] - 4, G + eyes, c[2]] }[p.$name]; clear(from, [c[0], c[1] + 0.3, c[2]], `the letter ${p.$name}`); }
}

if (want('seats')) {
	let n = 0;
	for (const w of list('Women')) { let i = 0; for (const s of (() => { const t = place.get(w, 'seats'), o = []; for (let k = 1; place.get(t, k) !== undefined; k++) o.push(place.get(t, k)); return o; })()) {
		i++; n++;
		const [x, z, face, pose] = ['x', 'z', 'face', 'pose'].map((k) => place.get(s, k)), name = `${place.get(w, 'id')} ${i} (${pose})`;
		const hit = stands(x, z, 0.62, pose === 'stand' ? [1.2, 3, 5] : [1.2, 2.6]);
		if (hit && !['bench', 'well', 'stand'].includes(pose)) bad(`${name} sits in ${X.fullName(hit).slice(b.AREA.length + 1)}`);
		if (['wall', 'step', 'rock'].includes(pose)) {
			const a = face * Math.PI / 180, look = [-Math.sin(a), -Math.cos(a)];
			const hit2 = kit.ray([x, G + 2.6, z], [-look[0], 0, -look[1]], 4, all.filter((p) => X.prop(p, 'Transparency') < 1 && Math.hypot(X.cframeOf(p).X - x, X.cframeOf(p).Z - z) < 24));
			if (!hit2 || hit2.d > 1.9) bad(`${name} has no wall behind her: ${hit2 ? hit2.d.toFixed(2) : 'none'}`); else if (hit2.d < 0.75) bad(`${name}: the wall is ${hit2.d.toFixed(2)} behind her middle`);
		}
	} }
	good(`${n} seats looked at`);
}

if (wanted.includes('flicker')) {
	const { fights } = require('../planes.js');
	const eyes = [];
	for (const r of rooms) for (let x = r.X0 + 1.5; x < r.X1; x += 4) for (let z = r.Z0 + 1.5; z < r.Z1; z += 4) if (z > -1718) eyes.push([x, (r.kind === 'house' ? F : G) + 4.8, z]);
	const open = new Set(X.partsOf(place.find(`${b.AREA}.Doors`)));
	const short = (p) => { const n = X.fullName(p); return n.startsWith(b.AREA) ? n.slice(b.AREA.length + 1) : n.split('.').slice(-2).join('.'); };
	const { pairs, seen } = fights({ kit, mine: parts, others: all.filter((p) => !parts.includes(p) && X.cframeOf(p).Y < 60), eyes, open, name: short });
	for (const [name, places] of [...seen]) { const over = places.filter((q) => Number(q.split(',')[1]) > G + 0.05); if (over.length) seen.set(name, over); else seen.delete(name); } // (what lies in the earth nobody sees)
	for (const [name, places] of [...seen].sort((p, q) => q[1].length - p[1].length)) bad(`${name}: ${places.length} times, first ${places[0]}`);
	if (!seen.size) good(`${pairs} pairs of faces in one plane, none of them to be seen`);
}

if (wanted.includes('hang')) {
	const { hangs } = require('../hangs.js');
	const things = parts.filter((p) => X.prop(p, 'Transparency') < 1), count = {};
	const holds = (p, lo) => lo[1] < G + 0.2 || /\.(Chalk)\./.test(X.fullName(p));
	for (const h of hangs({ kit, things, holds })) { const n = X.fullName(h.part).slice(b.AREA.length + 1); (count[n] = count[n] || []).push(V(X.cframeOf(h.part)).map((v) => v.toFixed(1)).join(',')); }
	for (const [n, l] of Object.entries(count)) bad(`${n} hangs in the air: ${l.length}, first ${l[0]}`);
	if (!Object.keys(count).length) good(`${things.length} things, not one hangs in the air`);
}

console.log(wrong ? `\n${wrong} WRONG  (${((Date.now() - t0) / 1000).toFixed(1)} s)` : `\nall well  (${((Date.now() - t0) / 1000).toFixed(1)} s)`);
process.exitCode = wrong ? 1 : 0;
