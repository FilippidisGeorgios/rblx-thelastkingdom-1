'use strict';
/*
	checks/tombs.js - builds the Catacombs offline with tools/BuildTombs.luau, on the earth of the saved place, and measures them.

		node tools/luau/checks/tombs.js [--say]          about 15 seconds; --say tells the numbers too; exit code 1 when something is wrong

	Asked of it, because each of these was wrong once (2026-12-30): does everything stand on the ground, are the ends of beams in
	the earth, is there room under the miners' timber for the hunter's hat, do the roots hang high enough, and can every lever,
	bell, paper and chest be reached: the chests ONLY bent down, and never by the Doctor.
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const say = process.argv.includes('--say'), wrong = [];
const bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const ROOM = 'Workspace.Gameplay.Battleground.Decorations.Area4';
const place = open('world', { print: (kind, text) => { if (kind !== 'print') bad(`the tool: ${text}`); } });
place.patience = 1e9;
const things = ['ServerStorage.Assets.TombKit', `${ROOM}.Catacombs`, `${ROOM}.WallTorches`], castle = part('ForgottenLands', ['Workspace.Terrain', ...things]);
for (const name of things) castle.into(place, name);
const ground = earth(castle, { x: [-200, 200], y: [-104, 96], z: [-1000, -720] }).under(place);
const [tool] = place.runFile(path.join(place.root, 'tools/BuildTombs.luau'));
const texts = ['earth', 'things'].map((part) => place.call(tool, part).map(String).join(' '));
if (say) console.log(texts.join('\n'));

const F = place.get(place.require('ReplicatedStorage.Config.Catacombs'), 'Layout', 'FloorY');
const kit = shapes(place, 'ServerStorage.Assets.TombKit', ['assets/Models/tombs/tombs.glb', 'assets/Models/tombs/tombs2.glb']);
const V = (v) => [v.X, v.Y, v.Z], at = (p) => V(X.cframeOf(p).Position), sizeOf = (p) => V(X.prop(p, 'Size'));
const where = (p) => `${X.fullName(p).split('Catacombs.')[1]} (${at(p).map((v) => v.toFixed(1)).join(', ')})`;
const parts = X.partsOf(place.find(`${ROOM}.Catacombs`)).filter((p) => at(p)[1] < -50 && !/\.Stairs\./.test(X.fullName(p)));
const seen = parts.filter((p) => X.prop(p, 'Transparency') < 0.99);
const points = (p) => kit.triangles(p).flat();

// 1. what has feet stands on the ground: not in the air, not sunk
for (const p of seen) {
	if (!/^(Chest_Wood|Table_Wood|Chair_Wood|Cot_Wood|Tomb_Stone|Coffin_Wood|Bier_Wood|Shelves_Stone|Column_Stone|Pier_Stone|Rubble_Stone|Skeleton)$/.test(p.$name)) continue;
	const all = points(p), low = Math.min(...all.map((q) => q[1]));
	const gaps = all.filter((q) => q[1] < low + 0.15).map((q) => { const g = ground.ray([q[0], q[1] + 1.2, q[2]], [0, -1, 0], 12); return g && q[1] - g.p[1]; }).filter((g) => g !== null);
	const gap = gaps.length ? Math.max(...gaps) : -9;
	if (gap > 0.35) bad(`${where(p)} hangs ${gap.toFixed(2)} over the ground`);
	if (!gaps.length && low < F - 0.9) bad(`${where(p)} is sunk ${(F - low).toFixed(2)} in the floor`);
}
// 2. what goes from wall to wall has both ends in the earth; an arm out of a wall one of them
for (const p of seen) {
	const kind = /^(Board|Beam)$/.test(p.$name) ? 2 : p.$name === 'RopeArm' ? 1 : 0;
	if (!kind) continue;
	const size = sizeOf(p), k = size.indexOf(Math.max(...size)), c = X.cframeOf(p), d = V([c.XVector, c.YVector, c.ZVector][k]);
	const deep = [1, -1].filter((s) => { const h = ground.ray(at(p), d.map((v) => v * s), 60); return h && size[k] / 2 - h.d > 0.25; }).length;
	if (deep < kind) bad(`${where(p)}: ${deep} of its ends in the earth, not ${kind}`);
}
// 3. room under the timber of the ways, and under the roots
let least = Infinity, root = Infinity;
for (const p of seen.filter((q) => q.$name === 'Frame_Wood' && Math.max(...sizeOf(q)) > 8)) {
	const [x, , z] = at(p), up = kit.ray([x, F + 2, z], [0, 1, 0], 20, seen);
	const free = 2 + (up ? up.d : 20);
	least = Math.min(least, free);
	if (free < 7.4) bad(`${where(p)}: only ${free.toFixed(2)} free under it`);
}
for (const p of seen.filter((q) => /^Roots/.test(q.$name))) { const low = Math.min(...points(p).map((q) => q[1])) - F; root = Math.min(root, low); if (low < 5.8) bad(`${where(p)} hangs down to ${low.toFixed(1)}`); }
if (say) console.log(`least room under the timber ${least.toFixed(2)}, lowest root ${root.toFixed(1)}`);

// 4. who can go where: a grid of half studs
const S = 0.5, X0 = -184, Z0 = -980, W = 368 / S, H = 260 / S;
const solid = parts.filter((p) => X.prop(p, 'CanCollide')).map((p) => ({ c: X.cframeOf(p), h: sizeOf(p).map((v) => v / 2), r: Math.hypot(...sizeOf(p)) / 2 }));
function ways(r, tall) {
	const ok = new Uint8Array(W * H);
	for (let i = 0; i < W; i += 2) for (let j = 0; j < H; j += 2) {
		const x = X0 + i * S, z = Z0 + j * S, g = ground.ray([x, F + 2.6, z], [0, -1, 0], 5);
		if (!g || g.p[1] - F > 1.6) continue;
		const up = ground.ray([x, g.p[1] + 0.5, z], [0, 1, 0], 14);
		if (!up || up.d + 0.5 < tall) continue;
		let free = true;
		for (const h of [1.8, 3]) for (let k = 0; k < 8 && free; k++) if (ground.ray([x, F + h, z], [Math.cos(k * Math.PI / 4), 0, Math.sin(k * Math.PI / 4)], r)) free = false;
		if (free) for (const [a, b] of [[0, 0], [1, 0], [0, 1], [1, 1]]) if (i + a < W && j + b < H) ok[(i + a) * H + j + b] = 1;
	}
	for (const { c, h, r: reach } of solid) {
		const R = reach + r, from = (v, o) => Math.max(0, Math.floor((v - R - o) / S)), to = (v, o, n) => Math.min(n - 1, Math.ceil((v + R - o) / S));
		for (let i = from(c.X, X0); i <= to(c.X, X0, W); i++) for (let j = from(c.Z, Z0); j <= to(c.Z, Z0, H); j++) {
			if (!ok[i * H + j]) continue;
			for (const y of [r + 0.45, tall / 2, tall - r]) { const q = V(X.pointToObject(c, new X.Vector3(X0 + i * S, F + y, Z0 + j * S))); if (Math.hypot(...q.map((v, k) => Math.max(0, Math.abs(v) - h[k]))) < r) { ok[i * H + j] = 0; break; } }
		}
	}
	return ok;
}
function reached(ok, x, z) {
	const been = new Uint8Array(W * H), stack = [], s = Math.round((x - X0) / S) * H + Math.round((z - Z0) / S);
	for (let a = -4; a <= 4; a++) for (let b = -4; b <= 4; b++) if (ok[s + a * H + b]) { been[s + a * H + b] = 1; stack.push(s + a * H + b); }
	while (stack.length) { const q = stack.pop(); for (const d of [1, -1, H, -H]) if (ok[q + d] && !been[q + d]) { been[q + d] = 1; stack.push(q + d); } }
	return (x2, z2, near) => { const n = Math.ceil(near / S), i = Math.round((x2 - X0) / S), j = Math.round((z2 - Z0) / S); for (let a = -n; a <= n; a++) for (let b = -n; b <= n; b++) if (Math.hypot(a, b) * S <= near && been[(i + a) * H + j + b]) return true; return false; };
}
const marks = place.find(`${ROOM}.Catacombs.Marks`).$children, start = at(marks.find((m) => m.$name === 'SafeRoom'));
const spot = (m) => at(X.isA(m, 'BasePart') ? m : X.partsOf(m)[0]);
const who = { 'a player bent down': [1, 4], 'a player on his feet': [1, 5.2], 'the Doctor': [1.5, 7.3] };
for (const [name, [r, tall]] of Object.entries(who)) {
	const can = reached(ways(r, tall), start[0], start[2]), lost = [], open2 = [];
	for (const m of marks) {
		if (!/^(pocket\d|lever_|bell\d|P\d|map|nest\d|DoctorStart|picture)/.test(m.$name) || /_hole$/.test(m.$name)) continue;
		const [x, , z] = spot(m), there = can(x, z, /^pocket/.test(m.$name) ? 4.5 : 8);
		if (/^pocket/.test(m.$name) && name !== 'a player bent down') { if (there) open2.push(m.$name); } else if (!there) lost.push(m.$name);
	}
	if (lost.length) bad(`${name} cannot reach ${lost.join(', ')}`);
	if (open2.length) bad(`${name} gets into ${open2.join(', ')}`);
	if (say && !lost.length && !open2.length) console.log(`${name}: everything as it should be`);
}
console.log(wrong.length ? `${wrong.length} things are wrong` : 'the Catacombs: all is well');
process.exitCode = wrong.length ? 1 : 0;
