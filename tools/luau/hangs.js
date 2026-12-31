'use strict';
/*
	hangs.js - which things of a built place hang in the air, by their TRUE shapes.

	A check that lays a box about every thing calls a pillow held as soon as it is inside the box of its bed, though the cloth it should lie on
	sags half a stud below it. In the Pest House 23 things hung like that (the first letter of the game among them) and every pillow, blanket
	and body in its thirty beds, and nobody had noticed.

		const { hangs } = require('./tools/luau/hangs.js');
		hangs({ kit, things, holds })      kit = shapes(...) (its triangles), things = the parts that are seen,
		                                   holds(part, lo, hi) = true for what needs nothing else: floors, walls, what stands on the earth
		                                   -> [{ part, lo, hi }], those that touch nothing that is held, by however many steps

	Two things touch when their surfaces come nearer to each other than `near` (0.12). Some 1700 things are asked in two seconds.
*/
const X = require('./roblox.js');

const V = (v) => [v.X, v.Y, v.Z], AXES = [0, 1, 2], CELL = 8;

function bodyOf(kit, part) {
	const T = kit.triangles(part), lo = [9e9, 9e9, 9e9], hi = [-9e9, -9e9, -9e9], c = X.cframeOf(part);
	for (const t of T) for (const q of t) for (const i of AXES) { lo[i] = Math.min(lo[i], q[i]); hi[i] = Math.max(hi[i], q[i]); }
	return { part, T, lo, hi, box: T.length === 12, c: V(c), a: [[1, 0, 0], [0, 1, 0], [0, 0, 1]].map((v) => V(X.vectorToWorld(c, new X.Vector3(...v)))), h: V(X.prop(part, 'Size')).map((v) => v / 2) };
}

/* Points on the surface of `s` that lie between lo and hi, no two of them much farther apart than `step`. */
function points(s, lo, hi, step) {
	const out = [];
	for (const [A, B, C] of s.T) {
		if (AXES.some((i) => Math.min(A[i], B[i], C[i]) > hi[i] || Math.max(A[i], B[i], C[i]) < lo[i])) continue;
		const e = AXES.map((i) => B[i] - A[i]), f = AXES.map((i) => C[i] - A[i]), g = AXES.map((i) => C[i] - B[i]);
		const n = Math.min(400, Math.max(1, Math.ceil(Math.max(Math.hypot(...e), Math.hypot(...f), Math.hypot(...g)) / step)));
		for (let i = 0; i <= n; i++) for (let j = 0; j <= n - i; j++) {
			const u = i / n, v = j / n, q = [A[0] + e[0] * u + f[0] * v, A[1] + e[1] * u + f[1] * v, A[2] + e[2] * u + f[2] * v];
			if (q[0] >= lo[0] && q[0] <= hi[0] && q[1] >= lo[1] && q[1] <= hi[1] && q[2] >= lo[2] && q[2] <= hi[2]) out.push(q);
		}
	}
	return out;
}

/* How far a point is from a block (0 inside it). */
function off(q, b) {
	let d = 0;
	for (const k of AXES) { const l = Math.abs((q[0] - b.c[0]) * b.a[k][0] + (q[1] - b.c[1]) * b.a[k][1] + (q[2] - b.c[2]) * b.a[k][2]) - b.h[k]; if (l > 0) d += l * l; }
	return Math.sqrt(d);
}

function touch(a, b, near, step) {
	const lo = AXES.map((i) => Math.max(a.lo[i], b.lo[i]) - near), hi = AXES.map((i) => Math.min(a.hi[i], b.hi[i]) + near);
	if (AXES.some((i) => lo[i] > hi[i])) return false;
	if (a.box && b.box) return points(a, lo, hi, step).some((q) => off(q, b) <= near) || points(b, lo, hi, step).some((q) => off(q, a) <= near);
	if (a.box || b.box) { const [shape, block] = a.box ? [b, a] : [a, b]; return points(shape, lo, hi, step).some((q) => off(q, block) <= near); }
	const P = points(a, lo, hi, step), Q = points(b, lo, hi, step), wide = 0.3, reach = Math.max(near, step * 0.9), grid = new Map();
	for (const q of P) { const k = q.map((v) => Math.floor(v / wide)).join(); if (!grid.has(k)) grid.set(k, []); grid.get(k).push(q); }
	return Q.some((q) => {
		const [i, j, k] = q.map((v) => Math.floor(v / wide));
		for (let x = i - 1; x <= i + 1; x++) for (let y = j - 1; y <= j + 1; y++) for (let z = k - 1; z <= k + 1; z++) for (const o of grid.get(`${x},${y},${z}`) || []) if (Math.hypot(o[0] - q[0], o[1] - q[1], o[2] - q[2]) <= reach) return true;
		return false;
	});
}

function hangs({ kit, things, holds, near = 0.12, step = 0.18 }) {
	const all = things.map((p) => bodyOf(kit, p)), rows = new Map();
	const cells = function* (s) { for (let i = Math.floor((s.lo[0] - near) / CELL); i <= Math.floor((s.hi[0] + near) / CELL); i++) for (let j = Math.floor((s.lo[2] - near) / CELL); j <= Math.floor((s.hi[2] + near) / CELL); j++) yield i * 1e4 + j; };
	for (const s of all) for (const k of cells(s)) { if (!rows.has(k)) rows.set(k, []); rows.get(k).push(s); }
	const next = all.filter((s) => holds(s.part, s.lo, s.hi));
	for (const s of next) s.held = true;
	while (next.length) {
		const s = next.pop();
		for (const k of cells(s)) for (const o of rows.get(k)) if (!o.held && touch(o, s, near, step)) { o.held = true; next.push(o); }
	}
	return all.filter((s) => !s.held).map(({ part, lo, hi }) => ({ part, lo, hi }));
}

module.exports = { hangs };
