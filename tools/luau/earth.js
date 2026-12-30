'use strict';
/*
	earth.js - terrain for the offline place: the earth of a SAVED place, that tools can dig in and rays can meet.

		const { earth } = require('./tools/luau/earth.js');
		const ground = earth('ForgottenLands', { x: [-192, 192], y: [-104, 88], z: [-1000, -720] });   // studs, a piece of it
		ground.under(place);             // workspace.Terrain reads and writes it, workspace:Raycast meets it (beside the boxes)
		ground.ray([0, 5, -800], [0, -1, 0], 40)   ->  { d, p, n, m }  or null
		ground.changed                   // how many cells were written since it was opened

	The skin is the one Roblox draws, as near as we know it: one point to every cell of eight voxels, at the mean of the
	crossings, a crossing 4 x occupancy from the middle of the voxel that is full. Measured against rays of Studio in the
	Catacombs (2026-12-30): 0.3 studs off, rms. WriteVoxels and ReadVoxels are exact; FillBlock, FillBall, FillCylinder and
	FillWedge take the depth of a voxel's middle under the surface for its occupancy, which is close to the engine and not
	the same. Water is no ground: rays go through it. A cast of a ball or a block goes as the ray of its middle.
*/
const X = require('./roblox.js');
const R = require('./runtime.js');
const { fileOf } = require('./saved.js');

const NAMES = ['Air', 'Water', 'Grass', 'Slate', 'Concrete', 'Brick', 'Sand', 'WoodPlanks', 'Rock', 'Glacier', 'Snow', 'Sandstone', 'Mud', 'Basalt', 'Ground', 'CrackedLava', 'Asphalt', 'Cobblestone', 'Ice', 'LeafyGrass', 'Salt', 'Limestone', 'Pavement'];
const ID = new Map(NAMES.map((n, i) => [n, i]));
const THIN = 0.004; // less than this is air

class Earth {
	constructor(grid, box) {
		const cell = (v, up) => (up ? Math.ceil : Math.floor)(v / 4);
		this.x0 = cell(box.x[0]); this.y0 = cell(box.y[0]); this.z0 = cell(box.z[0]);
		this.nx = cell(box.x[1], true) - this.x0; this.ny = cell(box.y[1], true) - this.y0; this.nz = cell(box.z[1], true) - this.z0;
		this.occ = new Float32Array(this.nx * this.ny * this.nz);
		this.mat = new Uint8Array(this.occ.length);
		this.changed = 0;
		this.columns = new Map(); // of the skin: 2 x 2 cells each (8 studs), made when a ray comes by
		if (grid) this.read(grid);
	}

	read(s) {
		let p = 2, cx = 0, cy = 0, cz = 0;
		const word = (i) => (s[p + i] << 24 | s[p + 3 + i] << 16 | s[p + 6 + i] << 8 | s[p + 9 + i]) | 0;
		while (p < s.length - 12) {
			cx += word(0); cy += word(1); cz += word(2); p += 12;
			const bx = cx * 32 - this.x0, by = cy * 32 - this.y0, bz = cz * 32 - this.z0;
			const near = bx < this.nx && bx + 32 > 0 && by < this.ny && by + 32 > 0 && bz < this.nz && bz + 32 > 0;
			for (let i = 0; i < 32768;) {
				const b = s[p++], k = b & 63;
				let o = k ? 255 : 0, n = 1;
				if (b & 64) o = s[p++];
				if (b & 128) { const c = s[p++]; if (c === 0) p++; else n = c + 1; }
				if (near && k) for (let j = i; j < i + n; j++) {
					const x = bx + (j & 31), z = bz + ((j >> 5) & 31), y = by + (j >> 10);
					if (x >= 0 && x < this.nx && y >= 0 && y < this.ny && z >= 0 && z < this.nz) { const q = (x * this.ny + y) * this.nz + z; this.mat[q] = k; this.occ[q] = o / 255; }
				}
				i += n;
			}
		}
	}

	at(x, y, z) { return x < 0 || y < 0 || z < 0 || x >= this.nx || y >= this.ny || z >= this.nz ? -1 : (x * this.ny + y) * this.nz + z; }

	solid(x, y, z) { const q = this.at(x, y, z); return q < 0 || this.mat[q] === 1 ? 0 : this.occ[q]; }

	put(x, y, z, material, occupancy) {
		const q = this.at(x, y, z);
		if (q < 0) return;
		// (Studio keeps a byte and cuts off what is left over: found on the 3762 half full cells of the Catacombs)
		const o = material === 0 ? 0 : Math.floor(Math.max(0, Math.min(1, occupancy)) * 255 + 1e-6) / 255, m = o === 0 && material !== 1 ? 0 : material;
		if (this.occ[q] === Math.fround(o) && this.mat[q] === m) return;
		this.occ[q] = o; this.mat[q] = m;
		this.changed++;
		for (const cx of [x - 1, x + 1]) for (const cz of [z - 1, z + 1]) this.columns.delete(((cx >> 1) + 512) * 4096 + (cz >> 1) + 512);
	}

	/* deep(x, y, z): how deep a point (studs) lies in what is being filled; the cells of the box lo..hi are looked at. */
	fill(lo, hi, material, deep) {
		const id = ID.get(material);
		if (id === undefined) throw new Error(`no terrain material ${material}`);
		const from = (v, o) => Math.floor(v / 4) - o - 1, to = (v, o) => Math.ceil(v / 4) - o + 1;
		for (let x = from(lo[0], this.x0); x <= to(hi[0], this.x0); x++) for (let y = from(lo[1], this.y0); y <= to(hi[1], this.y0); y++) for (let z = from(lo[2], this.z0); z <= to(hi[2], this.z0); z++) {
			const q = this.at(x, y, z);
			if (q < 0) continue;
			const share = Math.max(0, Math.min(1, deep((x + this.x0) * 4 + 2, (y + this.y0) * 4 + 2, (z + this.z0) * 4 + 2) / 4 + 0.5));
			if (share <= THIN) continue;
			if (id === 0) this.put(x, y, z, this.mat[q], Math.min(this.occ[q], 1 - share));
			else if (share >= this.occ[q]) this.put(x, y, z, id, share);
		}
	}

	//---------------------------------------------------------------- the skin
	column(cx, cz) {
		const key = (cx + 512) * 4096 + cz + 512;
		let tris = this.columns.get(key);
		if (tris !== undefined) return tris;
		tris = [];
		const { ny } = this, points = new Map();
		const vert = (x, y, z) => { // the cell between eight voxels, (x, y, z) the lowest
			const k = (x * 1024 + y) * 1024 + z;
			let v = points.get(k);
			if (v !== undefined) return v;
			let px = 0, py = 0, pz = 0, n = 0;
			for (let a = 0; a < 8; a++) for (const bit of [1, 2, 4]) {
				if (a & bit) continue;
				const oa = this.solid(x + (a & 1), y + ((a >> 1) & 1), z + ((a >> 2) & 1)), b = a | bit, ob = this.solid(x + (b & 1), y + ((b >> 1) & 1), z + ((b >> 2) & 1));
				if ((oa > THIN) === (ob > THIN)) continue;
				const t = oa > THIN ? Math.min(oa, 1) : 1 - Math.min(ob, 1);
				px += (a & 1) + (bit === 1 ? t : 0); py += ((a >> 1) & 1) + (bit === 2 ? t : 0); pz += ((a >> 2) & 1) + (bit === 4 ? t : 0);
				n++;
			}
			v = n ? [(x + this.x0 + px / n) * 4 + 2, (y + this.y0 + py / n) * 4 + 2, (z + this.z0 + pz / n) * 4 + 2] : null;
			points.set(k, v);
			return v;
		};
		const quad = (a, b, c, d, m) => { if (a && b && c && d) tris.push([a, b, c, m], [a, c, d, m]); };
		for (let x = Math.max(1, cx * 2); x < Math.min(this.nx - 1, cx * 2 + 2); x++) for (let z = Math.max(1, cz * 2); z < Math.min(this.nz - 1, cz * 2 + 2); z++) for (let y = 1; y < ny - 1; y++) {
			const s = this.solid(x, y, z) > THIN;
			const side = (x2, y2, z2) => { const o = this.solid(x2, y2, z2) > THIN; return o === s ? 0 : this.mat[s ? this.at(x, y, z) : this.at(x2, y2, z2)]; };
			let m = side(x + 1, y, z);
			if (m) quad(vert(x, y - 1, z - 1), vert(x, y, z - 1), vert(x, y, z), vert(x, y - 1, z), m);
			if ((m = side(x, y + 1, z))) quad(vert(x - 1, y, z - 1), vert(x, y, z - 1), vert(x, y, z), vert(x - 1, y, z), m);
			if ((m = side(x, y, z + 1))) quad(vert(x - 1, y - 1, z), vert(x, y - 1, z), vert(x, y, z), vert(x - 1, y, z), m);
		}
		this.columns.set(key, tris);
		return tris;
	}

	/* The first of the earth from `o` along `way` (any length), at most `max` studs away. */
	ray(o, way, max = 400) {
		const long = Math.hypot(...way);
		if (long === 0) return null;
		const [dx, dy, dz] = way.map((v) => v / long);
		const seen = new Set();
		let best = max, hit = null;
		const flat = Math.hypot(dx, dz), far = flat < 1e-9 ? 0 : max + 4;
		for (let s = 0; s <= far; s += 4) {
			if (s - 12 > best) break;
			const cx = Math.floor((o[0] + dx * s) / 4 - this.x0) >> 1, cz = Math.floor((o[2] + dz * s) / 4 - this.z0) >> 1;
			for (const [ax, az] of [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]) { // (a corner of the skin may stick into the next column)
				const key = (cx + ax + 512) * 4096 + cz + az + 512;
				if (seen.has(key)) continue;
				seen.add(key);
				for (const [A, B, C, m] of this.column(cx + ax, cz + az)) {
					const e1x = B[0] - A[0], e1y = B[1] - A[1], e1z = B[2] - A[2], e2x = C[0] - A[0], e2y = C[1] - A[1], e2z = C[2] - A[2];
					const px = dy * e2z - dz * e2y, py = dz * e2x - dx * e2z, pz = dx * e2y - dy * e2x, det = e1x * px + e1y * py + e1z * pz;
					if (Math.abs(det) < 1e-9) continue;
					const tx = o[0] - A[0], ty = o[1] - A[1], tz = o[2] - A[2], u = (tx * px + ty * py + tz * pz) / det;
					if (u < -1e-6 || u > 1 + 1e-6) continue;
					const qx = ty * e1z - tz * e1y, qy = tz * e1x - tx * e1z, qz = tx * e1y - ty * e1x, v = (dx * qx + dy * qy + dz * qz) / det;
					if (v < -1e-6 || u + v > 1 + 1e-6) continue;
					const t = (e2x * qx + e2y * qy + e2z * qz) / det;
					if (t < 1e-4 || t >= best) continue;
					best = t;
					const nx = e1y * e2z - e1z * e2y, ny = e1z * e2x - e1x * e2z, nz = e1x * e2y - e1y * e2x, sign = nx * dx + ny * dy + nz * dz > 0 ? -1 : 1, l = Math.hypot(nx, ny, nz) * sign;
					hit = { n: [nx / l, ny / l, nz / l], m };
				}
			}
		}
		return hit && { d: best, p: [o[0] + dx * best, o[1] + dy * best, o[2] + dz * best], n: hit.n, m: NAMES[hit.m] };
	}

	/* Is this point in the earth? */
	inside(x, y, z) { const up = this.ray([x, y, z], [0, 1, 0]), down = this.ray([x, y, z], [0, -1, 0]); return !!(up && up.n[1] > 0) || !!(down && down.n[1] < 0) || (!up && !down); }

	//---------------------------------------------------------------- in a place
	under(place) {
		const { world } = place, terrain = place.workspace.$index('Terrain');
		terrain.$earth = this;
		const before = world.hooks.raycast;
		world.hooks.raycast = (origin, direction, params, shape) => {
			const other = before ? before(origin, direction, params, shape) : undefined;
			if (params !== undefined) {
				const chosen = params.FilterDescendantsInstances.arr.some((p) => { for (let t = terrain; t; t = t.$parent) if (t === p) return true; return false; });
				if (chosen !== (params.FilterType.Name === 'Include')) return other;
			}
			const h = this.ray([origin.X, origin.Y, origin.Z], [direction.X, direction.Y, direction.Z], Math.hypot(direction.X, direction.Y, direction.Z));
			if (!h || (other !== undefined && other.Distance <= h.d)) return other;
			return world.hit({ Instance: terrain, Position: new X.Vector3(...h.p), Normal: new X.Vector3(...h.n), Distance: h.d, Material: X.item('Material', h.m) });
		};
		return this;
	}
}

//==========================================================================
// What scripts call on workspace.Terrain
//==========================================================================
const V = (v) => [v.X, v.Y, v.Z];
const { list } = X;
const own = (name, f) => { // (without an earth under it the terrain stays as it was: quiet)
	const { members } = X.classInfo('Terrain'), was = members[name].fn;
	const fn = (self, ...args) => (self.$earth === undefined ? was(self, ...args) : f(self.$earth, ...args) || []);
	members[name] = { ...members[name], fn, written: true };
};
const cells = (e, region, resolution) => {
	if (resolution !== 4) R.raise('Resolution has to be equal to 4');
	const c = region.CFrame, s = region.Size, low = [c.X - s.X / 2, c.Y - s.Y / 2, c.Z - s.Z / 2], n = V(s).map((v) => Math.round(v / 4));
	if (low.some((v) => Math.abs(v / 4 - Math.round(v / 4)) > 1e-4)) R.raise('Region has to be aligned to the grid (use Region3:ExpandToGrid)');
	return { x: Math.round(low[0] / 4) - e.x0, y: Math.round(low[1] / 4) - e.y0, z: Math.round(low[2] / 4) - e.z0, n };
};
const box = (points) => [0, 1, 2].map((k) => [Math.min(...points.map((p) => p[k])), Math.max(...points.map((p) => p[k]))]);
const corners = (c, h) => { const out = []; for (const x of [-1, 1]) for (const y of [-1, 1]) for (const z of [-1, 1]) out.push(V(X.pointToWorld(c, new X.Vector3(x * h[0], y * h[1], z * h[2])))); return out; };
const shape = (e, c, h, material, deep) => { const [x, y, z] = box(corners(c, h)); e.fill([x[0], y[0], z[0]], [x[1], y[1], z[1]], material.Name, (px, py, pz) => deep(V(X.pointToObject(c, new X.Vector3(px, py, pz))))); };

own('ReadVoxels', (e, region, resolution) => {
	const { x, y, z, n } = cells(e, region, resolution);
	const grid = (f) => { const t = list(Array.from({ length: n[0] }, (_, i) => list(Array.from({ length: n[1] }, (_, j) => list(Array.from({ length: n[2] }, (_, k) => f(e.at(x + i, y + j, z + k)))))))); R.rawset(t, 'Size', new X.Vector3(...n)); return t; };
	return [grid((q) => X.item('Material', NAMES[q < 0 ? 0 : e.mat[q]])), grid((q) => (q < 0 ? 0 : e.occ[q]))];
});
own('WriteVoxels', (e, region, resolution, materials, occupancies) => {
	const { x, y, z, n } = cells(e, region, resolution);
	for (let i = 0; i < n[0]; i++) for (let j = 0; j < n[1]; j++) for (let k = 0; k < n[2]; k++) e.put(x + i, y + j, z + k, ID.get(materials.arr[i].arr[j].arr[k].Name), occupancies.arr[i].arr[j].arr[k]);
});
own('FillBlock', (e, c, size, material) => { const h = V(size).map((v) => v / 2); shape(e, c, h, material, (p) => Math.min(...p.map((v, k) => h[k] - Math.abs(v)))); });
own('FillBall', (e, middle, radius, material) => { const m = V(middle); e.fill(m.map((v) => v - radius), m.map((v) => v + radius), material.Name, (x, y, z) => radius - Math.hypot(x - m[0], y - m[1], z - m[2])); });
own('FillCylinder', (e, c, height, radius, material) => shape(e, c, [radius, height / 2, radius], material, (p) => Math.min(radius - Math.hypot(p[0], p[2]), height / 2 - Math.abs(p[1]))));
own('FillWedge', (e, c, size, material) => { // its slope goes up from -Z to +Z
	const h = V(size).map((v) => v / 2), l = Math.hypot(h[1], h[2]);
	shape(e, c, h, material, (p) => Math.min(...p.map((v, k) => h[k] - Math.abs(v)), (p[2] * h[1] - p[1] * h[2]) / l));
});
own('ReplaceMaterial', (e, region, resolution, from, to) => {
	const { x, y, z, n } = cells(e, region, resolution);
	for (let i = 0; i < n[0]; i++) for (let j = 0; j < n[1]; j++) for (let k = 0; k < n[2]; k++) { const q = e.at(x + i, y + j, z + k); if (q >= 0 && NAMES[e.mat[q]] === from.Name) e.put(x + i, y + j, z + k, ID.get(to.Name), e.occ[q] || 1); }
});
own('Clear', (e) => { e.occ.fill(0); e.mat.fill(0); e.columns.clear(); });

/* The earth of a saved place (its name, its file, or what saved.js gave of it), or bare air for `name` null; `where`: the piece of it that is wanted, in studs. */
function earth(name, where) {
	if (name === null) return new Earth(null, where);
	const { place } = (name.place ? name : fileOf(name)), terrain = place.all.find((o) => o.class === 'Terrain');
	return new Earth(terrain.props.SmoothGrid, where);
}

module.exports = { earth, Earth, NAMES };
