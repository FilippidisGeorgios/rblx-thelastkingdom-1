'use strict';
/*
	shapes.js - the real triangles of our own meshes, for measuring what a builder tool has set up offline.

		const { shapes } = require('./tools/luau/shapes.js');
		const kit = shapes(place, 'ServerStorage.Assets.TombKit', ['assets/Models/tombs/tombs.glb', 'assets/Models/tombs/tombs2.glb']);
		                                    (the first may be an array: several shelves)
		kit.triangles(part)                 a part's triangles in the world (a box when it is no mesh of the kit)
		kit.ray(o, way, max, parts)         { d, part, t } the first of these parts and its triangle, or null
		kit.solid(parts)                    from now on workspace:Raycast meets those of them that can be touched, by their true
		                                    shapes, beside whatever it met before (the earth)

	A mesh of the kit tells in its attribute `Own` where its own origin lies (the builders use it too), so a part that a tool
	has set, turned and made larger can be put back over the model it was made from. A mesh of one of the files that is not in the kit
	is laid into the part's box, with the half turn that Studio's importer gives every model.

	A tool may give a mesh another name than its file has ("Sheet" for the folds of a cloak): shapes(place, kit, files, { Sheet: 'Body_cloak' }),
	or the part says it itself, in the attribute `Cut` ("Body_cloak").
*/
const fs = require('node:fs');
const path = require('node:path');
const X = require('./roblox.js');

const V = (v) => [v.X, v.Y, v.Z];
const COUNT = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 };

function models(file) {
	const b = fs.readFileSync(file), n = b.readUInt32LE(12), j = JSON.parse(b.toString('utf8', 20, 20 + n)), bin = b.subarray(20 + n + 8), out = new Map();
	const read = (i) => {
		const a = j.accessors[i], v = j.bufferViews[a.bufferView], at = (v.byteOffset || 0) + (a.byteOffset || 0), size = COUNT[a.type], rows = [];
		const [step, get] = { 5126: [4, 'readFloatLE'], 5125: [4, 'readUInt32LE'], 5123: [2, 'readUInt16LE'], 5121: [1, 'readUInt8'] }[a.componentType];
		for (let k = 0; k < a.count; k++) { const row = []; for (let c = 0; c < size; c++) row.push(bin[get](at + k * (v.byteStride || size * step) + c * step)); rows.push(size === 1 ? row[0] : row); }
		return rows;
	};
	for (const node of j.nodes) {
		if (node.mesh === undefined || out.has(node.name)) continue;
		const points = [], faces = [];
		for (const p of j.meshes[node.mesh].primitives) { const from = points.length, index = read(p.indices); points.push(...read(p.attributes.POSITION)); for (let k = 0; k < index.length; k += 3) faces.push([from + index[k], from + index[k + 1], from + index[k + 2]]); }
		out.set(node.name, { points, faces });
	}
	return out;
}

function meets(o, d, [A, B, C]) {
	const e1x = B[0] - A[0], e1y = B[1] - A[1], e1z = B[2] - A[2], e2x = C[0] - A[0], e2y = C[1] - A[1], e2z = C[2] - A[2];
	const px = d[1] * e2z - d[2] * e2y, py = d[2] * e2x - d[0] * e2z, pz = d[0] * e2y - d[1] * e2x, det = e1x * px + e1y * py + e1z * pz;
	if (Math.abs(det) < 1e-9) return -1;
	const sx = o[0] - A[0], sy = o[1] - A[1], sz = o[2] - A[2], u = (sx * px + sy * py + sz * pz) / det;
	if (u < 0 || u > 1) return -1;
	const qx = sy * e1z - sz * e1y, qy = sz * e1x - sx * e1z, qz = sx * e1y - sy * e1x, v = (d[0] * qx + d[1] * qy + d[2] * qz) / det;
	return v < 0 || u + v > 1 ? -1 : (e2x * qx + e2y * qy + e2z * qz) / det;
}

/* A ball, a drum or a wedge of size 1 about its own middle: { points, faces }. */
const ROUND = (() => {
	const ball = { points: [], faces: [] }, drum = { points: [], faces: [] }, N = 12, M = 7;
	for (let j = 0; j <= M; j++) for (let i = 0; i < N; i++) { const a = i / N * 2 * Math.PI, b = (j / M - 0.5) * Math.PI; ball.points.push([Math.cos(a) * Math.cos(b) / 2, Math.sin(b) / 2, Math.sin(a) * Math.cos(b) / 2]); }
	for (let j = 0; j < M; j++) for (let i = 0; i < N; i++) { const a = j * N + i, b = j * N + (i + 1) % N; ball.faces.push([a, b, a + N], [b, b + N, a + N]); }
	for (const x of [-0.5, 0.5]) for (let i = 0; i < N; i++) { const a = i / N * 2 * Math.PI; drum.points.push([x, Math.cos(a) / 2, Math.sin(a) / 2]); }
	for (let i = 0; i < N; i++) { const b = (i + 1) % N; drum.faces.push([i, b, i + N], [b, b + N, i + N]); if (i > 1) drum.faces.push([0, i - 1, i], [N, N + i - 1, N + i]); }
	// (its slope goes up from the front, -Z, to the back)
	const wedge = { points: [-0.5, 0.5].flatMap((x) => [[x, -0.5, -0.5], [x, -0.5, 0.5], [x, 0.5, 0.5]]), faces: [[0, 3, 4], [0, 4, 1], [1, 4, 5], [1, 5, 2], [0, 3, 5], [0, 5, 2], [0, 1, 2], [3, 5, 4]] };
	return { ball, drum, wedge };
})();
function roundOf(part) {
	const mesh = part.$children.find((c) => X.isA(c, 'SpecialMesh'));
	const kind = mesh ? X.prop(mesh, 'MeshType').Name : X.isA(part, 'Part') ? X.prop(part, 'Shape').Name : X.isA(part, 'WedgePart') ? 'Wedge' : 'Block';
	return kind === 'Sphere' || kind === 'Ball' ? ROUND.ball : kind === 'Cylinder' ? ROUND.drum : kind === 'Wedge' ? ROUND.wedge : null;
}

function shapes(place, kitName, files, names = {}) {
	const kits = (Array.isArray(kitName) ? kitName : kitName ? [kitName] : []).map((name) => place.find(name)), known = new Map(), done = new Map();
	for (const f of files) for (const [name, m] of models(path.resolve(place.root, f))) if (!known.has(name)) known.set(name, m);
	const attribute = X.classInfo('Instance').members.GetAttribute.fn;
	const originals = new Map(kits.flatMap((kit) => kit.$children).filter((c) => X.isA(c, 'BasePart')).map((c) => [c.$name, c]));
	const modelOf = (part) => { const cut = attribute(part, 'Cut'); return known.get(typeof cut === 'string' ? cut : Object.hasOwn(names, part.$name) ? names[part.$name] : part.$name); };

	function triangles(part) {
		const c = X.cframeOf(part), size = V(X.prop(part, 'Size')), before = done.get(part);
		if (before && before.c === c) return before.t;
		const first = originals.get(part.$name), model = modelOf(part), frame = first && attribute(first, 'Own');
		let world, faces;
		if (model && frame instanceof X.CFrame) {
			const was = V(X.prop(first, 'Size')), k = size.map((v, i) => v / was[i]);
			// the kit's half turn about y leaves the sizes on their own axes
			const place2 = (p) => V(X.pointToWorld(c, X.vectorToObject(frame, new X.Vector3((p[0] - frame.X) * k[0], (p[1] - frame.Y) * k[1], (p[2] - frame.Z) * k[2]))));
			world = model.points.map(place2);
			faces = model.faces;
		} else if (model && X.isA(part, 'MeshPart')) {
			if (!model.box) { const lo = [9e9, 9e9, 9e9], hi = [-9e9, -9e9, -9e9]; for (const p of model.points) p.forEach((v, i) => { lo[i] = Math.min(lo[i], v); hi[i] = Math.max(hi[i], v); }); model.box = { mid: lo.map((v, i) => (v + hi[i]) / 2), size: lo.map((v, i) => Math.max(1e-3, hi[i] - v)) }; }
			const { mid, size: was } = model.box, k = size.map((v, i) => v / was[i]);
			world = model.points.map((p) => V(X.pointToWorld(c, new X.Vector3((mid[0] - p[0]) * k[0], (p[1] - mid[1]) * k[1], (mid[2] - p[2]) * k[2]))));
			faces = model.faces;
		} else if (roundOf(part)) {
			const shape = roundOf(part);
			world = shape.points.map((p) => V(X.pointToWorld(c, new X.Vector3(p[0] * size[0], p[1] * size[1], p[2] * size[2]))));
			faces = shape.faces;
		} else {
			const h = size.map((v) => v / 2);
			world = [];
			for (const x of [-1, 1]) for (const y of [-1, 1]) for (const z of [-1, 1]) world.push(V(X.pointToWorld(c, new X.Vector3(x * h[0], y * h[1], z * h[2]))));
			faces = [[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]];
		}
		const t = faces.map((f) => f.map((i) => world[i]));
		done.set(part, { c, t });
		return t;
	}

	function ray(o, way, max, parts) {
		const long = Math.hypot(...way), d = way.map((v) => v / long);
		let best = max, hit = null, side = null;
		for (const part of parts) {
			const c = X.cframeOf(part), reach = Math.hypot(...V(X.prop(part, 'Size'))) / 2, to = [c.X - o[0], c.Y - o[1], c.Z - o[2]];
			const along = Math.max(0, Math.min(best, to[0] * d[0] + to[1] * d[1] + to[2] * d[2]));
			if (Math.hypot(to[0] - d[0] * along, to[1] - d[1] * along, to[2] - d[2] * along) > reach) continue;
			for (const t of triangles(part)) { const s = meets(o, d, t); if (s > 1e-4 && s < best) { best = s; hit = part; side = t; } }
		}
		return hit && { d: best, part: hit, t: side };
	}

	function solid(parts) {
		// (a mesh that is not of the kit is known only as its box: a large one, a tree's crown, would be a wall)
		const list = parts.filter((p) => X.prop(p, 'CanCollide') && X.prop(p, 'CanQuery') && (modelOf(p) || !X.isA(p, 'MeshPart') || Math.max(...V(X.prop(p, 'Size'))) < 9));
		const at = new Float64Array(list.length * 4), { world } = place, before = world.hooks.raycast;
		list.forEach((p, i) => { const c = X.cframeOf(p); at.set([c.X, c.Y, c.Z, Math.hypot(...V(X.prop(p, 'Size'))) / 2], i * 4); });
		world.hooks.raycast = (origin, direction, params, shape) => {
			const other = before ? before(origin, direction, params, shape) : undefined, o = V(origin), w = V(direction), full = Math.hypot(...w), max = other ? other.Distance : full;
			if (full < 1e-9) return other;
			const d = w.map((v) => v / full), near = [], named = params === undefined ? [] : params.FilterDescendantsInstances.arr, only = params !== undefined && params.FilterType.Name === 'Include';
			for (let i = 0; i < list.length; i++) {
				const x = at[i * 4] - o[0], y = at[i * 4 + 1] - o[1], z = at[i * 4 + 2] - o[2], reach = at[i * 4 + 3], along = Math.max(0, Math.min(max, x * d[0] + y * d[1] + z * d[2]));
				if ((x - d[0] * along) ** 2 + (y - d[1] * along) ** 2 + (z - d[2] * along) ** 2 > reach * reach) continue;
				let chosen = false;
				for (let t = list[i]; t && !chosen; t = t.$parent) chosen = named.includes(t);
				if (chosen === only && list[i].$parent !== null) near.push(list[i]);
			}
			const h = near.length ? ray(o, d, max, near) : null;
			if (!h) return other;
			const [A, B, C] = h.t, e = B.map((v, k) => v - A[k]), f = C.map((v, k) => v - A[k]), n = [e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0]], l = Math.hypot(...n) || 1, s = n[0] * d[0] + n[1] * d[1] + n[2] * d[2] > 0 ? -1 : 1;
			return world.hit({ Instance: h.part, Position: new X.Vector3(...o.map((v, k) => v + d[k] * h.d)), Normal: new X.Vector3(...n.map((v) => v / l * s)), Distance: h.d, Material: X.prop(h.part, 'Material') });
		};
		return list.length;
	}
	return { triangles, ray, solid, isMesh: (part) => known.has(part.$name) && originals.has(part.$name) };
}

module.exports = { shapes, models };
