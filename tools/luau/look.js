'use strict';
/*
	look.js - a photograph of the offline place, drawn on the processor: to SEE what a tool has built without Studio.

		const { look } = require('./tools/luau/look.js');
		look({ ground, kit, parts, from: [x, y, z], to: [x, y, z], file: 'picture.png' });

	ground: tools/luau/earth.js (its skin is drawn); kit: tools/luau/shapes.js (the real shapes of our meshes); parts: what is to
	be seen. The light is one lamp (`lamp: { at, range, power }`, else in the hand of whoever looks) and a little of it everywhere
	(`even`, 0..1); `fog: [from, to]` in studs, `fov` in degrees from top to bottom, `width`, `height`. No shadows, no pictures on
	the things, flat sides: it is good for asking "does this stand where it should", not "is this beautiful".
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
	const { width = 960, height = 540, fov = 70, from, to, even = 0.12, fog = null } = o;
	const f = unit(sub(to, from)), r = unit(cross(f, [0, 1, 0])), u = cross(r, f), k = height / 2 / Math.tan(fov * Math.PI / 360);
	const lamp = { at: [0, 1, 2].map((i) => from[i] + r[i] * 0.9 - u[i] * 0.9 + f[i] * 0.9), range: 22, power: 1.5, ...o.lamp };
	const far = o.far || 120, depth = new Float32Array(width * height).fill(Infinity), out = new Uint8ClampedArray(width * height * 3).fill(3);
	const draw = (tri, color, glows) => {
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
				depth[q] = z;
				const w = [0, 1, 2].map((j) => (wa * a.z * a.w[j] + wb * b.z * b.w[j] + wd * d.z * d.w[j]) * z);
				let light = 1;
				if (!glows) {
					const l = sub(lamp.at, w), dist = Math.hypot(...l), fall = Math.max(0, 1 - (dist / lamp.range) ** 2) ** 2;
					light = even + lamp.power * fall * (0.35 + 0.65 * Math.abs(dot(n, l) / (dist || 1)));
				}
				if (fog) light *= Math.max(0, Math.min(1, (fog[1] - z) / (fog[1] - fog[0])));
				for (let j = 0; j < 3; j++) out[q * 3 + j] = color[j] * light;
			}
		}
	};
	if (o.ground) {
		const g = o.ground, near = (v, z) => Math.floor(v / 4 - z) >> 1, R = Math.ceil(far / 8);
		for (let cx = near(from[0], g.x0) - R; cx <= near(from[0], g.x0) + R; cx++) for (let cz = near(from[2], g.z0) - R; cz <= near(from[2], g.z0) + R; cz++) for (const [A, B, C, m] of g.column(cx, cz)) draw([A, B, C], EARTH[require('./earth.js').NAMES[m]] || [110, 100, 90], false);
	}
	for (const p of o.parts || []) {
		if (X.prop(p, 'Transparency') > 0.9) continue;
		const c = X.prop(p, 'Color'), color = [c.R * 255, c.G * 255, c.B * 255], glows = X.prop(p, 'Material').Name === 'Neon', at = V(X.cframeOf(p).Position);
		if (Math.hypot(...sub(at, from)) - Math.hypot(...V(X.prop(p, 'Size'))) / 2 > far) continue;
		for (const t of o.kit.triangles(p)) draw(t, color, glows);
	}
	if (o.file) png(o.file, width, height, out);
	return { width, height, rgb: out, depth };
}

module.exports = { look, png };
