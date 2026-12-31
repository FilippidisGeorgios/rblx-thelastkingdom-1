'use strict';
/*
	planes.js - which faces of a built place lie in ONE plane, look different, and can be seen. In Roblox such faces flicker (the stone of the one
	shows through the other, another way with every step); offline nothing flickers, so a picture shows at best a grainy strip and nobody notices.

		const { fights } = require('../planes.js');
		const { pairs, seen } = fights({ kit, mine, others, eyes, open, name });
			kit      of shapes.js (its rays are the last word on what hides what)
			mine     the parts that are asked about: of every pair at least one is of these
			others   what stands round about: it hides, and it can lie in one plane with something of mine
			eyes     [[x, y, z], ...] where the eyes of somebody who plays can be: a grid of 3 studs over all that can be reached does
			open     a Set of parts that hide nothing (the leaves of doors)
			name     how a part is called in the answer
			seen     Map: "a and b" -> ["x,y,z", ...]

	tools/SeamAudit.luau asks the same in a running Studio, and also for cracks; but it knows neither boxes thinner than 0.2 nor slanted ones, it does not ask
	whether anybody can see the place, and its `mend` shuts every slit narrower than half a stud, the meant ones too.
	The cure is always the same: let one of the two stand out, or end earlier, by 0.02 or more.
*/
const X = require('./roblox.js');

const HAIR = 0.015, CELL = 8, FAR = 70;
const V = (v) => [v.X, v.Y, v.Z], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], add = (a, b, k) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k];
const cell = (q) => q.map((n) => Math.floor(n / CELL)).join();

function put(map, at, e, what) {
	for (let i = Math.floor((at[0] - e[0]) / CELL); i <= Math.floor((at[0] + e[0]) / CELL); i++) for (let j = Math.floor((at[1] - e[1]) / CELL); j <= Math.floor((at[1] + e[1]) / CELL); j++) for (let k = Math.floor((at[2] - e[2]) / CELL); k <= Math.floor((at[2] + e[2]) / CELL); k++) {
		const c = `${i},${j},${k}`;
		if (!map.has(c)) map.set(c, []);
		map.get(c).push(what);
	}
}
const within = (b, q) => { const d = sub(q, b.at); return b.ax.every((a, i) => Math.abs(dot(d, a)) < b.s[i] / 2); };
function crosses(b, from, way, far) {
	let lo = 0, hi = far;
	const d = sub(b.at, from);
	for (let i = 0; i < 3; i++) {
		const e = dot(d, b.ax[i]), f = dot(way, b.ax[i]), h = b.s[i] / 2;
		if (Math.abs(f) < 1e-9) { if (Math.abs(e) > h) return false; continue; }
		const p = (e - h) / f, q = (e + h) / f;
		lo = Math.max(lo, Math.min(p, q));
		hi = Math.min(hi, Math.max(p, q));
		if (lo > hi) return false;
	}
	return true;
}

function fights({ kit, mine, others = [], eyes, open = new Set(), name = X.fullName }) {
	const own = new Set(mine), stuff = [...mine, ...others.filter((p) => !own.has(p))].filter((p) => X.prop(p, 'Transparency') < 0.6);
	const isBox = (p) => X.isA(p, 'Part') && /Block/.test(String(X.prop(p, 'Shape'))) && !p.$children.some((c) => X.isA(c, 'SpecialMesh'));
	const round = stuff.filter((p) => !isBox(p) && !open.has(p)).map((p) => ({ p, at: V(X.cframeOf(p)), r: Math.hypot(...V(X.prop(p, 'Size'))) / 2 })); // (towers, thatch, cloth: they hide things too)
	const all = new Map(), sides = new Map(), pairs = new Set();
	let id = 0;
	for (const p of stuff.filter(isBox)) {
		const c = X.cframeOf(p), col = X.prop(p, 'Color'), s = V(X.prop(p, 'Size')), at = V(c), ax = [[1, 0, 0], [0, 1, 0], [0, 0, 1]].map((a) => V(X.vectorToWorld(c, new X.Vector3(...a))));
		const b = { p, at, s, ax, mine: own.has(p), look: `${X.prop(p, 'Material')}/${X.prop(p, 'MaterialVariant')}/${[col.R, col.G, col.B].map((n) => Math.round(n * 255))}` };
		if (!open.has(p)) put(all, at, [0, 1, 2].map((k) => ax.reduce((n, a, i) => n + Math.abs(a[k]) * s[i] / 2, 0)), b);
		for (let d = 0; d < 3; d++) for (const to of [1, -1]) {
			const n = ax[d].map((v) => v * to), u = ax[(d + 1) % 3], v = ax[(d + 2) % 3], hu = s[(d + 1) % 3] / 2, hv = s[(d + 2) % 3] / 2, mid = add(at, n, s[d] / 2);
			put(sides, mid, [0, 1, 2].map((k) => Math.abs(u[k]) * hu + Math.abs(v[k]) * hv + HAIR), { b, n, u, v, hu, hv, at: mid, id: id++ });
		}
	}
	const hidden = (q, not) => (all.get(cell(q)) || []).some((b) => !not.includes(b) && within(b, q));
	const isSeen = (q, n) => {
		const near = eyes.map((e) => ({ e, d: Math.hypot(...sub(e, q)) })).filter(({ e, d }) => d < FAR && dot(sub(e, q), n) > 0.15).sort((a, b) => a.d - b.d);
		return near.filter((_, i) => i < 40 || i % 12 === 0).some(({ e, d }) => {
			const way = sub(e, q).map((v) => v / d), done = new Set();
			for (let t = 0; t <= d + 2; t += 2) for (const b of all.get(cell(add(q, way, Math.min(t, d)))) || []) { if (done.has(b)) continue; done.add(b); if (crosses(b, q, way, d)) return false; }
			const by = round.filter(({ at, r }) => { const w = sub(at, q), t = Math.max(0, Math.min(d, dot(w, way))); return Math.hypot(...sub(w, way.map((v) => v * t))) < r; }).map((s) => s.p);
			return !by.length || !kit.ray(q, way, d, by);
		});
	};
	const seen = new Map();
	for (const list of sides.values()) for (let i = 0; i < list.length; i++) for (let j = i + 1; j < list.length; j++) {
		const a = list[i], c = list[j];
		if (a.b === c.b || !(a.b.mine || c.b.mine) || a.b.look === c.b.look || dot(a.n, c.n) < 0.99995 || Math.abs(dot(sub(c.at, a.at), a.n)) > HAIR) continue;
		const k = a.id < c.id ? `${a.id}-${c.id}` : `${c.id}-${a.id}`;
		if (pairs.has(k)) continue;
		pairs.add(k);
		// the smaller of the two in 12 x 12 spots: which of them lie on the other face too, and under nothing else
		const [small, big] = a.hu * a.hv < c.hu * c.hv ? [a, c] : [c, a], N = 12, spots = [];
		for (let p = 0; p < N; p++) for (let q = 0; q < N; q++) {
			const at = add(add(small.at, small.u, small.hu * ((2 * p + 1) / N - 1)), small.v, small.hv * ((2 * q + 1) / N - 1)), d = sub(at, big.at), out = add(at, small.n, 0.04);
			if (Math.abs(dot(d, big.u)) < big.hu && Math.abs(dot(d, big.v)) < big.hv && !hidden(out, [a.b, c.b])) spots.push(out);
		}
		if (spots.length * small.hu * small.hv * 4 / (N * N) < 0.02 || ![0, 0.33, 0.66, 0.99].some((f) => isSeen(spots[Math.floor(f * spots.length)], small.n))) continue;
		const n = [name(a.b.p), name(c.b.p)].sort().join(' and ');
		seen.set(n, [...(seen.get(n) || []), spots[0].map((v) => v.toFixed(1)).join(',')]);
	}
	return { pairs: pairs.size, seen };
}

module.exports = { fights };
