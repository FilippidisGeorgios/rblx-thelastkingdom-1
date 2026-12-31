'use strict';
/*
	look.js - a photograph of the offline place, drawn on the processor: to SEE what a tool has built without Studio.

		const { look } = require('./tools/luau/look.js');
		look({ ground, kit, parts, from: [x, y, z], to: [x, y, z], file: 'picture.png' });

	ground: tools/luau/earth.js (its skin is drawn); kit: tools/luau/shapes.js (the real shapes of our meshes); parts: what is to
	be seen. The light is one lamp (`lamp: { at, range, power }`, else in the hand of whoever looks) and a little of it everywhere
	(`even`, 0..1); `lamps`: more of them, each with its `color` [r, g, b] 0..1; `fog: [from, to]` in studs, `haze: [r, g, b]` 0..255 (what
	is seen where it ends: black), `fov` in degrees from top to bottom, `width`, `height`. No shadows, no pictures on the things, flat sides: it is good for asking "does this stand where it
	should", not "is this beautiful".
	`sheer: true`: what is half see-through is drawn after all the rest and lets it through (else it is drawn solid).
	`soft: true`: what is brighter than six tenths is pressed together instead of cut off, as the engine does it (near a fire all was white).
	`meshes: [{ pos, nrm, idx, tone }]`: skins of many small triangles with round sides (bodies.js); `sheets: [{ at, size, spots }]`:
	what is drawn on the screen at a place in the world, over everything (a BillboardGui that is AlwaysOnTop).
*/
const fs = require('node:fs');
const zlib = require('node:zlib');
const X = require('./roblox.js');

const EARTH = { Grass: [98, 104, 62], LeafyGrass: [84, 98, 56], Ground: [104, 86, 66], Mud: [84, 68, 54], Rock: [106, 104, 100], Slate: [94, 95, 97], Limestone: [128, 122, 110], Sand: [150, 136, 108], Sandstone: [140, 118, 92], Basalt: [62, 62, 66], Pavement: [120, 118, 114], Cobblestone: [110, 108, 104] };
const V = (v) => [v.X, v.Y, v.Z];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const unit = (a) => { const l = Math.hypot(...a) || 1; return a.map((v) => v / l); };

function png(file, width, height, rgb) {
	const table = png.table || (png.table = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; }));
	const crc = (b) => { let c = 0xffffffff; for (const v of b) c = table[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
	const piece = (name, data) => { const b = Buffer.alloc(12 + data.length); b.writeUInt32BE(data.length, 0); b.write(name, 4, 'latin1'); data.copy(b, 8); b.writeUInt32BE(crc(b.subarray(4, 8 + data.length)), 8 + data.length); return b; };
	const head = Buffer.alloc(13); head.writeUInt32BE(width, 0); head.writeUInt32BE(height, 4); head[8] = 8; head[9] = 2;
	const raw = Buffer.alloc((width * 3 + 1) * height);
	for (let y = 0; y < height; y++) Buffer.from(rgb.buffer, y * width * 3, width * 3).copy(raw, y * (width * 3 + 1) + 1);
	fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), piece('IHDR', head), piece('IDAT', zlib.deflateSync(raw)), piece('IEND', Buffer.alloc(0))]));
}

function look(o) {
	const { width = 960, height = 540, fov = 70, from, to, even = 0.12, fog = null, haze } = o;
	const f = unit(sub(to, from)), r = unit(cross(f, [0, 1, 0])), u = cross(r, f), k = height / 2 / Math.tan(fov * Math.PI / 360);
	const lamp = { at: [0, 1, 2].map((i) => from[i] + r[i] * 0.9 - u[i] * 0.9 + f[i] * 0.9), range: 22, power: 1.5, color: [1, 1, 1], ...o.lamp };
	const lamps = [lamp, ...(o.lamps || [])].filter((l) => l.power > 0);
	const far = o.far || 120, depth = new Float32Array(width * height).fill(Infinity), out = new Uint8ClampedArray(width * height * 3).fill(3);
	const top = o.soft ? (v) => (v <= 153 ? v : 153 + 102 * (1 - Math.exp((153 - v) / 102))) : (v) => v;
	if (haze) for (let q = 0; q < out.length; q++) out[q] = haze[q % 3];
	const h3 = haze || [0, 0, 0];
	const draw = (tri, color, glows, solid = 1) => {
		const cut = glows ? (v) => v : top;
		const c = tri.map((p) => { const d = sub(p, from); return [dot(d, r), dot(d, u), dot(d, f)]; });
		if (c.every((p) => p[2] < 0.15) || c.every((p) => p[2] > far)) return;
		let poly = c.map((p, i) => ({ c: p, w: tri[i] }));
		if (c.some((p) => p[2] < 0.15)) { // cut off what is behind the eye
			const cut = [];
			poly.forEach((a, i) => { const b = poly[(i + 1) % poly.length], ina = a.c[2] >= 0.15, inb = b.c[2] >= 0.15; if (ina) cut.push(a); if (ina !== inb) { const t = (0.15 - a.c[2]) / (b.c[2] - a.c[2]); cut.push({ c: a.c.map((v, j) => v + (b.c[j] - v) * t), w: a.w.map((v, j) => v + (b.w[j] - v) * t) }); } });
			poly = cut;
		}
		const n = unit(cross(sub(tri[1], tri[0]), sub(tri[2], tri[0])));
		const s = poly.map((p) => ({ x: width / 2 + p.c[0] / p.c[2] * k, y: height / 2 - p.c[1] / p.c[2] * k, z: 1 / p.c[2], w: p.w }));
		for (let i = 1; i + 1 < s.length; i++) {
			const [a, b, d] = [s[0], s[i], s[i + 1]], area = (b.x - a.x) * (d.y - a.y) - (d.x - a.x) * (b.y - a.y);
			if (Math.abs(area) < 1e-6) continue;
			const x0 = Math.max(0, Math.floor(Math.min(a.x, b.x, d.x))), x1 = Math.min(width - 1, Math.ceil(Math.max(a.x, b.x, d.x))), y0 = Math.max(0, Math.floor(Math.min(a.y, b.y, d.y))), y1 = Math.min(height - 1, Math.ceil(Math.max(a.y, b.y, d.y)));
			for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
				const px = x + 0.5, py = y + 0.5, wb = ((px - a.x) * (d.y - a.y) - (d.x - a.x) * (py - a.y)) / area, wd = ((b.x - a.x) * (py - a.y) - (px - a.x) * (b.y - a.y)) / area, wa = 1 - wb - wd;
				if (wa < 0 || wb < 0 || wd < 0) continue;
				const iz = wa * a.z + wb * b.z + wd * d.z, z = 1 / iz, q = y * width + x;
				if (z >= depth[q]) continue;
				if (solid === 1) depth[q] = z;
				const w = [0, 1, 2].map((j) => (wa * a.z * a.w[j] + wb * b.z * b.w[j] + wd * d.z * d.w[j]) * z);
				let red = 1, green = 1, blue = 1;
				if (!glows) {
					red = green = blue = even;
					for (const m of lamps) {
						const l = sub(m.at, w), dist = Math.hypot(...l), fall = Math.max(0, 1 - (dist / m.range) ** 2) ** 2, much = m.power * fall * (0.35 + 0.65 * Math.abs(dot(n, l) / (dist || 1)));
						red += much * m.color[0]; green += much * m.color[1]; blue += much * m.color[2];
					}
				}
				const air = fog ? Math.max(0, Math.min(1, (fog[1] - z) / (fog[1] - fog[0]))) : 1;
				const lost = 1 - air;
				if (solid === 1) { out[q * 3] = cut(color[0] * red * air + h3[0] * lost); out[q * 3 + 1] = cut(color[1] * green * air + h3[1] * lost); out[q * 3 + 2] = cut(color[2] * blue * air + h3[2] * lost); } else [red, green, blue].forEach((v, j) => { out[q * 3 + j] += (Math.min(255, cut(color[j] * v * air + h3[j] * lost)) - out[q * 3 + j]) * solid; });
			}
		}
	};
	/* A skin: its points are lit one by one, and the light goes smoothly from point to point. */
	const drawMesh = ({ pos, nrm, idx, tone }) => {
		const n = pos.length / 3, sx = new Float32Array(n), sy = new Float32Array(n), sz = new Float32Array(n), col = new Float32Array(n * 3);
		for (let i = 0; i < n; i++) {
			const x = pos[i * 3], y = pos[i * 3 + 1], z = pos[i * 3 + 2], dx = x - from[0], dy = y - from[1], dz = z - from[2], deep = dx * f[0] + dy * f[1] + dz * f[2];
			sz[i] = deep;
			if (deep < 0.12 || deep > far) continue;
			sx[i] = width / 2 + (dx * r[0] + dy * r[1] + dz * r[2]) / deep * k;
			sy[i] = height / 2 - (dx * u[0] + dy * u[1] + dz * u[2]) / deep * k;
			const nl = Math.hypot(nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2]) || 1;
			let red = even, green = even, blue = even;
			for (const m of lamps) {
				const lx = m.at[0] - x, ly = m.at[1] - y, lz = m.at[2] - z, dist = Math.hypot(lx, ly, lz) || 1, fall = Math.max(0, 1 - (dist / m.range) ** 2) ** 2;
				const much = m.power * fall * Math.max(0, 0.12 + 0.88 * (nrm[i * 3] * lx + nrm[i * 3 + 1] * ly + nrm[i * 3 + 2] * lz) / dist / nl);
				red += much * m.color[0]; green += much * m.color[1]; blue += much * m.color[2];
			}
			const air = fog ? Math.max(0, Math.min(1, (fog[1] - deep) / (fog[1] - fog[0]))) : 1;
			col[i * 3] = top(tone[0] * red * air + h3[0] * (1 - air)); col[i * 3 + 1] = top(tone[1] * green * air + h3[1] * (1 - air)); col[i * 3 + 2] = top(tone[2] * blue * air + h3[2] * (1 - air));
		}
		for (let t = 0; t < idx.length; t += 3) {
			const a = idx[t], b = idx[t + 1], c = idx[t + 2];
			if (sz[a] < 0.12 || sz[b] < 0.12 || sz[c] < 0.12 || sz[a] > far || sz[b] > far || sz[c] > far) continue;
			const ax = sx[a], ay = sy[a], bx = sx[b], by = sy[b], cx = sx[c], cy = sy[c], area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
			if (area > -1e-7 && area < 1e-7) continue;
			const x0 = Math.max(0, Math.floor(Math.min(ax, bx, cx))), x1 = Math.min(width - 1, Math.ceil(Math.max(ax, bx, cx))), y0 = Math.max(0, Math.floor(Math.min(ay, by, cy))), y1 = Math.min(height - 1, Math.ceil(Math.max(ay, by, cy)));
			for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
				const px = x + 0.5, py = y + 0.5, wb = ((px - ax) * (cy - ay) - (cx - ax) * (py - ay)) / area, wc = ((bx - ax) * (py - ay) - (px - ax) * (by - ay)) / area, wa = 1 - wb - wc;
				if (wa < 0 || wb < 0 || wc < 0) continue;
				const z = 1 / (wa / sz[a] + wb / sz[b] + wc / sz[c]), q = y * width + x;
				if (z >= depth[q]) continue;
				depth[q] = z;
				for (let j = 0; j < 3; j++) out[q * 3 + j] = wa * col[a * 3 + j] + wb * col[b * 3 + j] + wc * col[c * 3 + j];
			}
		}
	};
	if (o.ground) {
		const g = o.ground, near = (v, z) => Math.floor(v / 4 - z) >> 1, R = Math.ceil(far / 8);
		for (let cx = near(from[0], g.x0) - R; cx <= near(from[0], g.x0) + R; cx++) for (let cz = near(from[2], g.z0) - R; cz <= near(from[2], g.z0) + R; cz++) for (const [A, B, C, m] of g.column(cx, cz)) draw([A, B, C], EARTH[require('./earth.js').NAMES[m]] || [110, 100, 90], false);
	}
	const later = [];
	for (const p of o.parts || []) {
		const unseen = X.prop(p, 'Transparency') > 0.9;
		if (unseen && p.$name !== 'Trunk') continue; // (a trunk stands in for its tree, whose own mesh nobody here can read)
		const c = X.prop(p, 'Color'), color = unseen ? [74, 60, 48] : [c.R * 255, c.G * 255, c.B * 255], glows = X.prop(p, 'Material').Name === 'Neon', at = V(X.cframeOf(p).Position);
		if (Math.hypot(...sub(at, from)) - Math.hypot(...V(X.prop(p, 'Size'))) / 2 > far) continue;
		const solid = o.sheer && !unseen ? 1 - X.prop(p, 'Transparency') : 1;
		if (solid < 0.97) { later.push({ p, color, glows, solid, deep: Math.hypot(...sub(at, from)) }); continue; }
		for (const t of o.kit.triangles(p)) draw(t, color, glows);
	}
	for (const m of o.meshes || []) drawMesh(m);
	// (the sides that look away are not drawn at all: a thin cloth has two, and only one of them veils what is behind it)
	for (const { p, color, glows, solid } of later.sort((a, b) => b.deep - a.deep)) for (const t of o.kit.triangles(p)) if (dot(cross(sub(t[1], t[0]), sub(t[2], t[0])), sub(from, t[0])) > 0) draw(t, color, glows, solid);
	for (const s of o.sheets || []) { // drawn last, over everything: spots { x, y (studs right and up of `at`), w, h, turn, color, show, round }
		const d = sub(s.at, from), deep = dot(d, f);
		if (deep < 0.3) continue;
		const mx = width / 2 + dot(d, r) / deep * k, my = height / 2 - dot(d, u) / deep * k, e = k / deep;
		for (const p of s.spots) {
			const x = mx + p.x * e, y = my - p.y * e, hw = Math.max(0.5, p.w * e / 2), hh = Math.max(0.5, p.h * e / 2), c = Math.cos((p.turn || 0) * Math.PI / 180), n = Math.sin((p.turn || 0) * Math.PI / 180), big = Math.hypot(hw, hh);
			for (let j = Math.max(0, Math.floor(y - big)); j <= Math.min(height - 1, y + big); j++) for (let i = Math.max(0, Math.floor(x - big)); i <= Math.min(width - 1, x + big); i++) {
				const a = i + 0.5 - x, b = j + 0.5 - y, v = (a * c + b * n) / hw, w = (b * c - a * n) / hh;
				if (p.round ? v * v + w * w > 1 : Math.abs(v) > 1 || Math.abs(w) > 1) continue;
				const q = (j * width + i) * 3;
				for (let z = 0; z < 3; z++) out[q + z] = out[q + z] * (1 - p.show) + p.color[z] * p.show;
			}
		}
	}
	if (o.file) png(o.file, width, height, out);
	return { width, height, rgb: out, depth };
}

module.exports = { look, png };
