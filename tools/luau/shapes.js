'use strict';
/*
	shapes.js - the real triangles of our own meshes, for measuring what a builder tool has set up offline.

		const { shapes } = require('./tools/luau/shapes.js');
		const kit = shapes(place, 'ServerStorage.Assets.TombKit', ['assets/Models/tombs/tombs.glb', 'assets/Models/tombs/tombs2.glb']);
		kit.triangles(part)                 a part's triangles in the world (a box when it is no mesh of the kit)
		kit.ray(o, way, max, parts)         { d, part } the first of these parts, or null

	A mesh of the kit tells in its attribute `Own` where its own origin lies (the builders use it too), so a part that a tool
	has set, turned and made larger can be put back over the model it was made from.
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

function shapes(place, kitName, files) {
	const kit = place.find(kitName), known = new Map(), done = new Map();
	for (const f of files) for (const [name, m] of models(path.resolve(place.root, f))) if (!known.has(name)) known.set(name, m);
	const attribute = X.classInfo('Instance').members.GetAttribute.fn;
	const originals = new Map(kit.$children.filter((c) => X.isA(c, 'BasePart')).map((c) => [c.$name, c]));

	function triangles(part) {
		const c = X.cframeOf(part), size = V(X.prop(part, 'Size')), before = done.get(part);
		if (before && before.c === c) return before.t;
		const first = originals.get(part.$name), model = known.get(part.$name), frame = first && attribute(first, 'Own');
		let world, faces;
		if (model && frame instanceof X.CFrame) {
			const was = V(X.prop(first, 'Size')), k = size.map((v, i) => v / was[i]);
			// the kit's half turn about y leaves the sizes on their own axes
			const place2 = (p) => V(X.pointToWorld(c, X.vectorToObject(frame, new X.Vector3((p[0] - frame.X) * k[0], (p[1] - frame.Y) * k[1], (p[2] - frame.Z) * k[2]))));
			world = model.points.map(place2);
			faces = model.faces;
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
		let best = max, hit = null;
		for (const part of parts) {
			const c = X.cframeOf(part), reach = Math.hypot(...V(X.prop(part, 'Size'))) / 2, to = [c.X - o[0], c.Y - o[1], c.Z - o[2]];
			const along = Math.max(0, Math.min(best, to[0] * d[0] + to[1] * d[1] + to[2] * d[2]));
			if (Math.hypot(to[0] - d[0] * along, to[1] - d[1] * along, to[2] - d[2] * along) > reach) continue;
			for (const t of triangles(part)) { const s = meets(o, d, t); if (s > 1e-4 && s < best) { best = s; hit = part; } }
		}
		return hit && { d: best, part: hit };
	}
	return { triangles, ray, isMesh: (part) => known.has(part.$name) && originals.has(part.$name) };
}

module.exports = { shapes, models };
