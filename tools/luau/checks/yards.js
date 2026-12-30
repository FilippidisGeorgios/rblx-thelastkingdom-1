'use strict';
/*
	checks/yards.js - builds the Drowned Yards offline with tools/BuildYards.luau in the saved place, and walks them.

		node tools/luau/checks/yards.js [--say] [--plan=<folder>] [--looks=<folder> [level x,y,z,x,y,z,name ...]]
		exit code 1 when something is wrong; --plan draws the map of what can be stood on, --looks takes photographs

	Asked of it: can one get from the dam to the first wheel dry, by each of the ways, and with what jumps; from there to the second
	wheel at the lower water; from there to the gate over the ground; how far is the nearest edge for somebody in the water; does
	every float lie free on the water and on something when the water is gone; how many parts are there.

	A player: 5.2 high, a jump of 3.82 (38.7 up, gravity 196.2), 16 studs a second (24 when running). Whoever stands needs something
	under the middle of the body, so a gap measured here is a little wider than the one that is seen.
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const { look, png } = require('../look.js');
const X = require('../roblox.js');

const args = process.argv.slice(2), say = args.includes('--say'), option = (name) => { const a = args.find((v) => v.startsWith(`--${name}=`)); return a && a.slice(name.length + 3); };
const wrong = [], bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const V = (v) => [v.X, v.Y, v.Z];

//==========================================================================
// THE PLACE, BUILT
//==========================================================================
const B = 'Workspace.Gameplay.Battleground', AREA = `${B}.Decorations.Area2.Yards`;
const place = open('world', { print: (kind, text) => { if (kind !== 'print') bad(`the tool: ${text}`); } });
place.patience = 1e9;
const things = ['ServerStorage.Assets.RuinKit', 'ServerStorage.Assets.WorksKit', 'ServerStorage.Assets.ForestKit', 'ServerStorage.Assets.Props', 'ServerStorage.Assets.Forest', `${B}.Decorations.Area2`, `${B}.Decorations.Area3`, `${B}.Chamber2.Structure`, `${B}.Chamber3.Structure`, `${B}.Shell`, 'ServerStorage.CellarTerrainBackup'];
const castle = part('ForgottenLands', ['Workspace.Terrain', ...things]);
for (const name of things) castle.into(place, name);
const ground = earth(castle, { x: [-200, 200], y: [-24, 96], z: [-760, -200] }).under(place);
const [wards] = place.runFile(path.join(place.root, 'tools/BuildWards.luau'), 'kit');
const [tool] = place.runFile(path.join(place.root, 'tools/BuildYards.luau'), wards);
const said = [place.call(tool, 'shelf earth stone houses kept things')];

const cfg = place.require('ReplicatedStorage.Config.Yards'), num = (...keys) => place.get(cfg, ...keys);
const kit = shapes(place, ['ServerStorage.Assets.RuinKit', 'ServerStorage.Assets.WorksKit'], ['assets/Models/ruin/ruin.glb', 'assets/Models/wagon/wagon.glb', 'assets/Models/works/works.glb']);
const at = (p) => V(X.cframeOf(p).Position), size = (p) => V(X.prop(p, 'Size')), attribute = X.classInfo('Instance').members.GetAttribute.fn;
// (the floats ask with rays what they will lie on: the rays must meet the stones too)
kit.solid(['Decorations.Area2', 'Decorations.Area3'].flatMap((n) => X.partsOf(place.find(`${B}.${n}`))));
said.push(place.call(tool, 'floats'));
if (say) console.log(said.map((s) => s.map(String).join('\n')).join('\n'));
const yards = place.find(AREA), all = X.partsOf(yards);
const standing = ['Decorations.Area2', 'Decorations.Area3', 'Chamber2.Structure', 'Chamber3.Structure', 'Shell'].flatMap((n) => X.partsOf(place.find(`${B}.${n}`)));
const floats = place.find(`${AREA}.Floats`).$children;
if (say) {
	const count = {};
	for (const p of all) { const [a, b] = X.fullName(p).split('Yards.')[1].split('.'); const k = a === 'Houses' ? `${a}.${b}` : a; count[k] = (count[k] || 0) + 1; }
	console.log(`parts: ${all.length} of the Yards; ${Object.entries(count).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} ${v}`).join(', ')}`);
	console.log(`with what was kept: ${['Decorations.Area2', 'Decorations.Area3'].flatMap((n) => X.partsOf(place.find(`${B}.${n}`))).length}`);
}

//==========================================================================
// PHOTOGRAPHS
//==========================================================================
const album = option('looks');
if (album) {
	// the water: tiles, for the drawer cuts off no skin that begins behind the eye
	const sheet = (y) => { const T = 8, pos = [], nrm = [], idx = []; for (let x = -184; x < 184; x += T) for (let z = -728; z < -232; z += T) { if (x >= 122 && z >= -268) continue; const n = pos.length / 3; pos.push(x, y, z, x + T, y, z, x + T, y, z + T, x, y, z + T); for (let k = 0; k < 4; k++) nrm.push(0, 1, 0); idx.push(n, n + 1, n + 2, n, n + 2, n + 3); } return { pos, nrm, idx, tone: [46, 62, 78] }; };
	const views = args.filter((a) => !a.startsWith('--'));
	for (const v of views) {
		const [l, a, b, c, d, e, f, name] = v.split(',').map((n, i) => (i < 7 ? Number(n) : n));
		// the floats go to where they lie at this height
		place.run(`for _, f in workspace.Gameplay.Battleground.Decorations.Area2.Yards.Floats:GetChildren() do
			local deck = f.Deck
			local up = math.max(${l} + ${num('Float', 'Over')}, f:GetAttribute("Rest")) - (deck.Position.Y + deck.Size.Y / 2)
			for _, p in f:GetChildren() do if p:IsA("BasePart") then p.CFrame += Vector3.new(0, up, 0) end end
		end`);
		const lake = l > 0 ? [sheet(l)] : [];
		look({ ground, kit, parts: standing, meshes: lake, from: [a, b, c], to: [d, e, f], file: path.join(album, `${name}.png`), width: 1120, height: 560, far: 420, even: 0.6, fog: [140, 620], lamp: { range: 90, power: 0.6 } });
		console.log(name);
	}
	process.exit(wrong.length ? 1 : 0); // (photographs only: nothing is walked)
}

//==========================================================================
// WHAT IS SOLID, COLUMN BY COLUMN (half studs)
//==========================================================================
const S = 0.5, X0 = -184, Z0 = -744, W = 368 / S, H = 520 / S;
const spans = Array.from({ length: W * H }, () => null); // [low, high, how flat its top is, low, …]
const cell = (x, z) => { const i = Math.floor((x - X0) / S), j = Math.floor((z - Z0) / S); return i < 0 || j < 0 || i >= W || j >= H ? -1 : i * H + j; };
const px = (q) => X0 + (Math.floor(q / H) + 0.5) * S, pz = (q) => Z0 + (q % H + 0.5) * S;
function fillSpans(parts) {
	const met = new Map();
	for (const p of parts) {
		const [cx, , cz] = at(p), r = Math.hypot(...size(p)) / 2;
		if (cx + r < X0 || cx - r > X0 + W * S || cz + r < Z0 || cz - r > Z0 + H * S) continue;
		met.clear();
		for (const [a, b, c] of kit.triangles(p)) {
			const e = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], f = [c[0] - a[0], c[1] - a[1], c[2] - a[2]], n = [e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0]], l = Math.hypot(...n);
			if (l < 1e-9 || Math.abs(n[1]) / l < 1e-4) continue;
			const flat = Math.abs(n[1]) / l;
			const i0 = Math.max(0, Math.ceil((Math.min(a[0], b[0], c[0]) - X0) / S - 0.5)), i1 = Math.min(W - 1, Math.floor((Math.max(a[0], b[0], c[0]) - X0) / S - 0.5)), j0 = Math.max(0, Math.ceil((Math.min(a[2], b[2], c[2]) - Z0) / S - 0.5)), j1 = Math.min(H - 1, Math.floor((Math.max(a[2], b[2], c[2]) - Z0) / S - 0.5));
			for (let i = i0; i <= i1; i++) for (let j = j0; j <= j1; j++) {
				const x = X0 + (i + 0.5) * S, z = Z0 + (j + 0.5) * S, area = e[0] * f[2] - e[2] * f[0], u = ((x - a[0]) * f[2] - (z - a[2]) * f[0]) / area, v = (e[0] * (z - a[2]) - e[2] * (x - a[0])) / area;
				if (u < -1e-9 || v < -1e-9 || u + v > 1 + 1e-9) continue;
				const q = i * H + j, y = a[1] + u * e[1] + v * f[1], m = met.get(q);
				if (!m) met.set(q, [y, y, flat]);
				else { if (y < m[0]) m[0] = y; if (y > m[1]) { m[1] = y; m[2] = flat; } }
			}
		}
		for (const [q, m] of met) (spans[q] || (spans[q] = [])).push(...m);
	}
}
const collides = (p) => X.prop(p, 'CanCollide');
fillSpans(standing.filter((p) => collides(p) && !X.fullName(p).includes('.Floats.')));
const floor = new Float32Array(W * H);
{ // the ground, every two studs, and between them by reckoning
	const N = 4, gw = Math.ceil(W / N) + 1, gh = Math.ceil(H / N) + 1, g = new Float32Array(gw * gh);
	for (let i = 0; i < gw; i++) for (let j = 0; j < gh; j++) { const hit = ground.ray([X0 + i * N * S, 40, Z0 + j * N * S], [0, -1, 0], 80); g[i * gh + j] = hit ? hit.p[1] : -20; }
	for (let i = 0; i < W; i++) for (let j = 0; j < H; j++) { const a = i / N, b = j / N, m = Math.floor(a), n = Math.floor(b), u = a - m, v = b - n; floor[i * H + j] = (g[m * gh + n] * (1 - u) + g[(m + 1) * gh + n] * u) * (1 - v) + (g[m * gh + n + 1] * (1 - u) + g[(m + 1) * gh + n + 1] * u) * v; }
}

//==========================================================================
// WALKING
//==========================================================================
const TALL = 5.2, WIDE = 0.8, UP = 38.7, GRAVITY = 196.2;
/* The world at one height of the water: floats included, and the planks that lie ready laid down where they belong (or not). */
function world(level, laid) {
	const over = num('Float', 'Over'), extra = new Map();
	for (const f of floats) {
		const deck = f.$children.find((c) => c.$name === 'Deck'), was = X.cframeOf(deck), s = size(deck), rest = attribute(f, 'Rest');
		const top = Math.max(level + over, rest), c = Math.cos, h = s[0] / 2, d = s[2] / 2, right = V(was.XVector), back = V(was.ZVector), r = Math.hypot(h, d);
		void c;
		for (let i = Math.floor((was.X - r - X0) / S); i <= (was.X + r - X0) / S; i++) for (let j = Math.floor((was.Z - r - Z0) / S); j <= (was.Z + r - Z0) / S; j++) {
			if (i < 0 || j < 0 || i >= W || j >= H) continue;
			const x = X0 + (i + 0.5) * S - was.X, z = Z0 + (j + 0.5) * S - was.Z;
			if (Math.abs(x * right[0] + z * right[2]) <= h && Math.abs(x * back[0] + z * back[2]) <= d) extra.set(i * H + j, [top - s[1], top, 1]);
		}
	}
	for (const name of laid || []) {
		const p = place.find(`${AREA}.Things.${name}`), lie = attribute(p, 'Lie'), boards = X.partsOf(p), long = Math.max(...boards.map((b) => size(b)[2])), wide = 2.4, f = V(lie.ZVector), r = V(lie.XVector);
		for (let a = -long / 2; a <= long / 2; a += 0.2) for (let b = -wide / 2; b <= wide / 2; b += 0.2) { const y = lie.Y + f[1] * a, q = cell(lie.X + f[0] * a + r[0] * b, lie.Z + f[2] * a + r[2] * b); extra.set(q, [y - 0.28, y, 1]); }
	}
	const at = (q) => { const e = extra.get(q); return e ? [...(spans[q] || []), ...e] : spans[q]; };
	const free = (q, low, high) => { const s = at(q); if (s) for (let k = 0; k < s.length; k += 3) if (s[k] < high && s[k + 1] > low) return false; return floor[q] < high; };
	const ring = []; for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) if (Math.hypot(a, b) * S <= WIDE + 0.01) ring.push(a * H + b);
	const tops = new Map();
	/* The heights one can stand at over a cell. */
	const stands = (q) => {
		if (q < 0) return [];
		let t = tops.get(q);
		if (t) return t;
		t = [];
		const s = at(q) || [], heights = [];
		for (let k = 0; k < s.length; k += 3) if (s[k + 2] > 0.55) heights.push(s[k + 1]);
		heights.push(floor[q]);
		for (const h of heights) if (h > level - 0.1 && h < 40 && !t.some((v) => Math.abs(v - h) < 0.05) && ring.every((o) => free(q + o, h + 1.35, h + TALL - 0.2))) t.push(h);
		tops.set(q, t);
		return t;
	};
	return { level, at, free, stands, floats: extra };
}
/*
	The quickest way for a walker: from, to are [x, z, height]. `allowed(x, z)` keeps to one of the ways; `speed` 16 or 24 for jumps.
	Gives { time, jumps: [{ from, to, wide, rise }], path } or null, and what was reached.
*/
function walk(w, from, to, allowed = () => true, speed = 16) {
	const key = (q, h) => q * 256 + Math.round(h * 4), best = new Map(), back = new Map(), heap = [];
	const push = (n) => { let i = heap.length; heap.push(n); while (i && heap[(i - 1) >> 1].t > n.t) { heap[i] = heap[(i - 1) >> 1]; i = (i - 1) >> 1; heap[i] = n; } };
	const pop = () => { const top = heap[0], last = heap.pop(); if (heap.length) { let i = 0; for (;;) { let c = i * 2 + 1; if (c >= heap.length) break; if (c + 1 < heap.length && heap[c + 1].t < heap[c].t) c++; if (heap[c].t >= last.t) break; heap[i] = heap[c]; i = c; } heap[i] = last; } return top; };
	const near = (p) => { let b = null; for (let a = -4; a <= 4; a++) for (let c = -4; c <= 4; c++) { const q = cell(p[0] + a * S, p[1] + c * S); for (const h of w.stands(q)) { const d = Math.hypot(a, c) * S + Math.abs(h - p[2]); if (d < 3 && (!b || d < b.d)) b = { q, h, d }; } } return b; };
	const a = near(from), z = to && near(to);
	if (!a || (to && !z)) return { lost: !a ? 'nobody can stand where it begins' : 'nobody can stand where it ends', seen: best };
	push({ q: a.q, h: a.h, t: 0 }); best.set(key(a.q, a.h), 0);
	const STEPS = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]];
	const visit = (q, h, t, n, jump) => { const k = key(q, h), was = best.get(k); if (was !== undefined && was <= t) return; best.set(k, t); back.set(k, { k: key(n.q, n.h), q: n.q, h: n.h, jump }); push({ q, h, t }); };
	const goal = z && key(z.q, z.h);
	while (heap.length) {
		const n = pop(), k = key(n.q, n.h);
		if (best.get(k) < n.t) continue;
		if (k === goal) break;
		let edge = false;
		for (const [i, j] of STEPS) {
			const q = n.q + i * H + j;
			let there = false;
			if (allowed(px(q), pz(q))) for (const h of w.stands(q)) if (h - n.h <= 1.25 && n.h - h <= 2.6) { there = true; visit(q, h, n.t + Math.hypot(i, j) * S / 16, n); }
			if (!there) edge = true;
		}
		if (!edge) continue;
		for (let d = 0; d < 32; d++) {
			const dx = Math.cos(d * Math.PI / 16), dz = Math.sin(d * Math.PI / 16);
			for (let far = 1; far <= speed * 0.47; far += 0.5) {
				const q = cell(px(n.q) + dx * far, pz(n.q) + dz * far);
				if (q < 0 || !allowed(px(q), pz(q))) continue;
				for (const h of w.stands(q)) {
					const rise = h - n.h;
					if (rise > 3.6 || rise < -14 || (rise <= 1.25 && far < 1.2)) continue;
					// (with a jump, or only stepping off: under a lintel nobody jumps)
					for (const up of rise < -0.3 ? [0, UP] : [UP]) {
						const T = (up + Math.sqrt(up * up - 2 * GRAVITY * rise)) / GRAVITY;
						if (far > speed * T + (up ? 0 : 0.7)) continue;
						if (best.has(key(q, h)) && best.get(key(q, h)) <= n.t + T + 0.25) continue;
						let clear = true;
						for (let s = 0.5; s < far && clear; s += 0.5) {
							const t = s / far * T, y = n.h + up * t - GRAVITY / 2 * t * t;
							for (const side of [-0.7, 0, 0.7]) { const c = cell(px(n.q) + dx * s - dz * side, pz(n.q) + dz * s + dx * side); if (c < 0 || !w.free(c, Math.max(y, Math.min(n.h, h)) + 0.4, y + TALL - 0.3)) { clear = false; break; } }
						}
						if (clear) { visit(q, h, n.t + T + 0.25, n, { wide: far, rise, off: up === 0 }); break; }
					}
				}
			}
		}
	}
	if (!z) return { seen: best };
	if (!best.has(goal)) return { lost: 'no way', seen: best, to };
	const jumps = [], way = [];
	for (let k = goal, q = z.q, h = z.h; ;) { way.push([px(q), pz(q), h]); const b = back.get(k); if (!b) break; if (b.jump) jumps.push({ from: [px(b.q), pz(b.q), b.h], to: [px(q), pz(q), h], ...b.jump }); k = b.k; q = b.q; h = b.h; }
	return { time: best.get(goal), jumps: jumps.reverse(), way: way.reverse(), seen: best };
}

//==========================================================================
// 1. AT THE FIRST HEIGHT: from the dam to the first wheel
//==========================================================================
const [L1, L2] = [num('Lake', 'Levels', 1), num('Lake', 'Levels', 2)];
const f1 = (v) => v.toFixed(1);
const report = (name, from, to, w, allowed) => {
	let r = walk(w, from, to, allowed);
	if (r.lost) { const run = walk(w, from, to, allowed, 24); if (!run.lost) { console.log(`(${name}: only for somebody who runs)`); r = run; } }
	if (r.lost) {
		// how far one came: the place reached that lies nearest to where it should end
		let near = null;
		if (r.to) for (const k of r.seen.keys()) { const q = k >> 8, d = Math.hypot(px(q) - r.to[0], pz(q) - r.to[1]); if (!near || d < near.d) near = { d, q, h: (k & 255) / 4 }; }
		bad(`${name}: ${r.lost}${near ? `; one comes to ${f1(px(near.q))}, ${f1(pz(near.q))} (${f1(near.h)})` : ''}`);
		return r;
	}
	const wide = r.jumps.slice().sort((a, b) => b.wide - a.wide);
	if (say) console.log(`${name}: ${r.time.toFixed(0)} s of walking, ${r.jumps.length} jumps, the widest ${wide.slice(0, 4).map((j) => `${f1(j.wide)} (${j.rise >= 0 ? '+' : ''}${f1(j.rise)}) at ${j.from.map((v) => v.toFixed(0)).join(',')}`).join(' | ')}`);
	return r;
};
const wheel = (i) => { const w = num('Quays', i, 'Wheel'); return [w.X + 2.4, w.Z, w.Y]; };
const high = world(L1), DAM = [150, -267.5, 13.2];
const WAYS = {
	'the north way': (x, z) => z > -322 || x < -138,
	'the south way': (x, z) => x > 112 || z < -392 || x < -140,
	'the middle way': (x, z) => (x > 40 && z > -322) || (x <= 40 && x > -60),
};
const north = report('north, from the dam to the first wheel', DAM, wheel(1), high, WAYS['the north way']);
const south = report('south, from the dam to the first wheel, the plank laid', DAM, wheel(1), world(L1, ['ReadyPlank1']), WAYS['the south way']);
const bold = walk(high, DAM, wheel(1), WAYS['the south way'], 24);
if (bold.lost) bad('south without the plank: not even for somebody who runs');
const middle = report('the middle, from the dam to the hay barn', DAM, [-31, -412, 13.3], high, WAYS['the middle way']);
//==========================================================================
// 2. AT THE SECOND: from the first wheel to the second
//==========================================================================
const low = world(L2, ['ReadyPlank2']);
const down = report('at the lower water, from the first wheel to the second', wheel(1), wheel(2), low);
//==========================================================================
// 3. NO WATER: from the second wheel to the gate
//==========================================================================
const dry = world(-30);
const out = report('over the ground, from the second wheel to the gate', wheel(2), [153, -716, 2], dry, (x, z) => z < -500);

//==========================================================================
// 4. WHOEVER IS IN THE WATER: how far is it to an edge?
//==========================================================================
function shores(w, name) {
	const wet = (q) => { const x = px(q), z = pz(q); return !(x > num('Lake', 'Court', 'X') && z > num('Lake', 'Court', 'Z')) && floor[q] < w.level - 2 && w.free(q, w.level - 1.4, w.level + 0.2); };
	const far = new Float32Array(W * H).fill(-1), list = [];
	for (let q = 0; q < W * H; q++) {
		if (!wet(q)) continue;
		// an edge to climb: something to stand on, up to five and a half over the water, within reach of the arms
		let edge = false;
		for (const [i, j] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const c = q + i * H + j; if (c < 0 || c >= W * H || wet(c)) continue; for (let r = 2; r <= 6 && !edge; r++) { const e = q + (i * H + j) * r; if (e >= 0 && e < W * H && w.stands(e).some((h) => h < w.level + 5.5)) edge = true; } }
		if (edge) { far[q] = 0; list.push(q); }
	}
	for (let k = 0; k < list.length; k++) for (const o of [1, -1, H, -H]) { const q = list[k] + o; if (q >= 0 && q < W * H && far[q] < 0 && wet(q)) { far[q] = far[list[k]] + S; list.push(q); } }
	let most = 0, where = 0, n = 0, late = 0, never = 0;
	for (let q = 0; q < W * H; q++) { if (!wet(q) || px(q) < -176 || px(q) > 176) continue; n++; if (far[q] < 0) { never++; continue; } if (far[q] > 24) late++; if (far[q] > most) { most = far[q]; where = q; } }
	if (say) console.log(`in the water, ${name}: the farthest from any edge is ${f1(most)} (${f1(px(where))}, ${f1(pz(where))}); ${(late / n * 100).toFixed(1)} of a hundred places are more than 24 away; ${(never / n * 100).toFixed(1)} have no way to any`);
	return far;
}
const farHigh = shores(high, 'high'), farLow = shores(low, 'low');

//==========================================================================
// 5. THE FLOATS: free on the water, and lying on something when it is gone
//==========================================================================
for (const w of [high, low]) for (const f of floats) {
	const deck = f.$children.find((c) => c.$name === 'Deck'), c = X.cframeOf(deck), s = size(deck), rest = attribute(f, 'Rest'), kind = attribute(f, 'Kind');
	const top = Math.max(w.level + num('Float', 'Over'), rest);
	if (rest > w.level + num('Float', 'Over')) continue; // (it lies already)
	const hull = kind === 'raft' || kind === 'door' || kind === 'bed' ? 1 : 2.3;
	let hit = null;
	for (const p of standing) {
		if (!collides(p) || X.fullName(p).includes('.Floats.')) continue;
		const [x, y, z] = at(p), r = Math.hypot(...size(p)) / 2;
		if (Math.hypot(x - c.X, z - c.Z) > r + Math.hypot(s[0], s[2]) / 2) continue;
		void y;
		const right = V(c.XVector), back = V(c.ZVector);
		for (const t of kit.triangles(p)) for (const v of t) { if (v[1] < top - hull || v[1] > top + 0.5) continue; const dx = v[0] - c.X, dz = v[2] - c.Z; if (Math.abs(dx * right[0] + dz * right[2]) < s[0] / 2 - 0.1 && Math.abs(dx * back[0] + dz * back[2]) < s[2] / 2 - 0.1) hit = p; }
	}
	if (hit) bad(`${f.$name} (${kind} at ${f1(c.X)}, ${f1(c.Z)}) goes into ${X.fullName(hit).split('Battleground.')[1]} at the height ${w.level}`);
}
for (let i = 0; i < floats.length; i++) for (let j = 0; j < i; j++) {
	const [a, b] = [floats[i], floats[j]].map((f) => X.cframeOf(f.$children.find((c) => c.$name === 'Deck'))), [sa, sb] = [floats[i], floats[j]].map((f) => size(f.$children.find((c) => c.$name === 'Deck')));
	// (two boxes lie apart when one of their four sides tells them apart)
	const axes = [a.XVector, a.ZVector, b.XVector, b.ZVector].map(V), d = [b.X - a.X, 0, b.Z - a.Z], reach = (c, s, n) => Math.abs(V(c.XVector)[0] * n[0] + V(c.XVector)[2] * n[2]) * s[0] / 2 + Math.abs(V(c.ZVector)[0] * n[0] + V(c.ZVector)[2] * n[2]) * s[2] / 2;
	const gap = Math.max(...axes.map((n) => Math.abs(d[0] * n[0] + d[2] * n[2]) - reach(a, sa, n) - reach(b, sb, n)));
	if (gap < 0.5) bad(`${floats[i].$name} and ${floats[j].$name} touch (${f1(gap)})`);
}

//==========================================================================
// THE MAP
//==========================================================================
const folder = option('plan');
if (folder) {
	const draw = (w, ways, far, file) => {
		const seen = new Set(ways.filter(Boolean).flatMap((r) => (r && r.seen ? [...r.seen.keys()] : [])).map((k) => k >> 8)), rgb = new Uint8ClampedArray(W * H * 3);
		const put = (i, j, c) => { const o = ((H - 1 - j) * W + i) * 3; rgb[o] = c[0]; rgb[o + 1] = c[1]; rgb[o + 2] = c[2]; }; // (north is up, east is right)
		for (let i = 0; i < W; i++) for (let j = 0; j < H; j++) {
			const q = i * H + j, tops = w.stands(q), s = w.at(q);
			let top = floor[q];
			if (s) for (let k = 0; k < s.length; k += 3) if (s[k + 1] > top) top = s[k + 1];
			let c;
			if (tops.length) { const h = Math.max(...tops.filter((v) => v < w.level + 9)), k = Math.max(0, Math.min(1, (h - w.level) / 6)); c = seen.has(q) ? [90 + 150 * k, 200 - 40 * k, 90] : [150, 150, 90 + 40 * k]; if (!Number.isFinite(h)) c = [130, 120, 120]; } else if (top < w.level - 0.4) { const d = far ? far[q] : 0; c = d < 0 ? [90, 0, 110] : d > 24 ? [110, 40, 60] : d > 16 ? [50, 50, 110] : [24, 52, 84]; } else c = [70, 62, 60];
			put(i, j, c);
		}
		for (const r of ways) for (const [x, z] of (r && r.way) || []) { const q = cell(x, z); put(Math.floor(q / H), q % H, [255, 255, 255]); }
		for (const r of ways) for (const J of (r && r.jumps) || []) for (let t = 0; t <= 1; t += 0.05) { const q = cell(J.from[0] + (J.to[0] - J.from[0]) * t, J.from[1] + (J.to[1] - J.from[1]) * t); put(Math.floor(q / H), q % H, [255, 70, 50]); }
		png(path.join(folder, file), W, H, rgb);
	};
	draw(high, [north, south, middle], farHigh, 'yards_12.png');
	draw(low, [down], farLow, 'yards_7.png');
	draw(dry, [out], null, 'yards_0.png');
}

console.log(wrong.length ? `${wrong.length} things are wrong` : 'the Drowned Yards: all is well');
process.exitCode = wrong.length ? 1 : 0;
