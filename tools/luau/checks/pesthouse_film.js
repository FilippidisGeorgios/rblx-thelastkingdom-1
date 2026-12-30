'use strict';
/*
	checks/pesthouse_film.js - pictures of the Pest House from a player's own eyes, with the real client drawing it (pesthouse_eyes.js):
	their hand and torch, the flames as they lean, the Nurse in her cloth, the light that is really there.

		node tools/luau/checks/pesthouse_film.js <scene> <out.png>        the scenes are at the foot of this file; none named: their names

	As a module: `camera(E)` gives an opened screen `E.see({ wide, high, bright })`, `E.take(label)` and `E.sheet(file, cols)`.
	The bodies' shapes come from the folder of the films ($TEMP/film: tools/luau/bodies.js); without it she is only her cloth.
*/
const fs = require('node:fs');
const { X } = require('./pesthouse_stage.js');
const { look, png } = require('../look.js');
const { bodies } = require('../bodies.js');
const { flat } = require('../flat.js');

const FOLDER = `${process.env.TEMP}/film`, FLAT = new Set(['DocumentUi', 'ScreenEdges']);
const V = (v) => [v.X, v.Y, v.Z];
const DIGITS = { 0: [7, 5, 5, 5, 7], 1: [2, 6, 2, 2, 7], 2: [7, 1, 7, 4, 7], 3: [7, 1, 7, 1, 7], 4: [5, 5, 7, 1, 1], 5: [7, 4, 7, 1, 7], 6: [7, 4, 7, 5, 7], 7: [7, 1, 1, 2, 2], 8: [7, 5, 7, 5, 7], 9: [7, 5, 7, 1, 7], '.': [0, 0, 0, 0, 2] };
function write(rgb, width, x, y, text, size = 2) {
	for (const c of text) {
		(DIGITS[c] || []).forEach((row, j) => { for (let i = 0; i < 3; i++) if (row & (4 >> i)) for (let a = 0; a < size; a++) for (let b = 0; b < size; b++) { const q = ((y + j * size + a) * width + x + i * size + b) * 3; rgb[q] = 255; rgb[q + 1] = 210; rgb[q + 2] = 120; } });
		x += 4 * size;
	}
}

function camera(E) {
	const { place, kit, house } = E, all = fs.existsSync(`${FOLDER}/bodies.json`) ? bodies(FOLDER, { cell: Number(process.env.CELL || 0.05) }) : null;
	const ground = E.S.ground();
	const base = X.partsOf(house), rest = X.partsOf(place.find('Workspace.Gameplay.Battleground.Decorations.Area1')).filter((p) => { for (let q = p; q; q = q.$parent) if (q === house) return false; return true; });
	const shown = (p) => X.prop(p, 'Transparency') < 0.9 && (X.prop(p, 'LocalTransparencyModifier') ?? 0) < 0.9;
	const inside = (at) => place.call(place.get(E.cfg, 'roomAt'), new X.Vector3(...at))[0];
	const taken = [];
	/* What they see just now: { width, height, rgb }. */
	E.see = ({ wide = 480, high = 270, bright = 0, from, to, fov, fog } = {}) => {
		const c = X.prop(E.camera, 'CFrame');
		from = from || [c.X, c.Y, c.Z]; to = to || [c.X - c.$02, c.Y - c.$12, c.Z - c.$22];
		const room = inside(E.you.at), air = bright ? null : fog || (room === 'corridor' || room === 'wash' ? [60, 170] : room ? [8, 34] : [40, 220]), far = air ? air[1] : 120;
		const parts = [], meshes = [], lamps = [];
		const lights = (o) => { for (const l of o.$children) if (X.isA(l, 'PointLight') && X.prop(l, 'Enabled') && X.prop(l, 'Brightness') > 0.01) { const p = X.cframeOf(o), q = X.prop(l, 'Color'); if (Math.hypot(p.X - from[0], p.Y - from[1], p.Z - from[2]) < far + X.prop(l, 'Range')) lamps.push({ at: [p.X, p.Y, p.Z], range: X.prop(l, 'Range') * 1.4, power: X.prop(l, 'Brightness') * 0.8, color: [q.R, q.G, q.B] }); } };
		const add = (p) => { const q = X.cframeOf(p), s = X.prop(p, 'Size'); if (p.$parent && Math.hypot(q.X - from[0], q.Z - from[2]) - Math.hypot(s.X, s.Z) / 2 < far && shown(p)) parts.push(p); lights(p); };
		base.forEach(add); rest.forEach(add);
		for (const m of place.service('Workspace').$children) {
			if (m === X.prop(E.me, 'Character')) { X.partsOf(m).forEach((p) => { if (p.$name !== 'HumanoidRootPart' && p.$name !== 'Head') add(p); else lights(p); }); continue; }
			if (/^dead_|^the_nurse|^living_/.test(m.$name) && X.isA(m, 'Model')) {
				const r = X.prop(m, 'PrimaryPart'); if (!r || X.cframeOf(r).Y < -30) continue;
				X.partsOf(m).forEach(lights);
				if (all && all.knows(m)) { meshes.push(...all.stand(m)); X.partsOf(m).filter((p) => p.$children.some((w) => w.$name === 'Sewn')).forEach((p) => { if (shown(p)) parts.push(p); }); } else X.partsOf(m).forEach((p) => { if (p !== r && shown(p)) parts.push(p); });
			} else if (m.$name === 'TLK_Shades' || m.$name === 'TLK_Linen') X.partsOf(m).forEach(add);
		}
		const picture = look({ ground, kit, parts, meshes, sheer: true, from, to, lamp: bright ? { at: from, range: 60, power: bright, color: [1, 0.97, 0.92] } : { at: from, range: 1, power: 0 }, lamps, even: bright ? 0.2 : 0.02, fog: air, far, fov: fov || X.prop(E.camera, 'FieldOfView'), width: wide, height: high });
		if (!bright) points(picture, X.prop(E.camera, 'CFrame'));
		const pane = place.find(`Players.${E.me.$name}.PlayerGui`);
		for (const g of pane ? pane.$children.filter((q) => X.isA(q, 'ScreenGui') && FLAT.has(q.$name)) : []) flat(picture, g);
		return picture;
	};
	/* Flames far off, as Client/Controllers/GlintController draws them: a point, never smaller than one of the picture's. */
	function points(picture, c) {
		const folder = place.service('Workspace').$children.find((q) => q.$name === 'TLK_Glints'), { width: w, height: h, rgb } = picture, k = h / 2 / Math.tan(X.prop(E.camera, 'FieldOfView') * Math.PI / 360);
		for (const g of folder ? folder.$children.filter((q) => X.isA(q, 'BillboardGui')) : []) {
			const q = X.prop(g, 'Enabled') && X.prop(g, 'Adornee'); if (!q || !q.$parent) continue;
			const d = X.pointToObject(c, X.prop(q, 'Position')); if (d.Z > -0.5) continue;
			const x = w / 2 + d.X / -d.Z * k, y = h / 2 - d.Y / -d.Z * k, core = g.$children.filter((f) => X.isA(f, 'Frame')).pop(), show = 1 - X.prop(core, 'BackgroundTransparency'), col = X.prop(core, 'BackgroundColor3'), size = Math.max(0.8, X.prop(g, 'Size').X.Offset * X.prop(core, 'Size').X.Scale / 2 * h / 1080);
			for (let j = Math.floor(y - size * 3); j <= y + size * 3; j++) for (let i = Math.floor(x - size * 3); i <= x + size * 3; i++) {
				if (i < 0 || j < 0 || i >= w || j >= h) continue;
				const away = Math.hypot(i + 0.5 - x, j + 0.5 - y), a = show * (away < size ? 1 : away < size * 3 ? 0.16 : 0), p = (j * w + i) * 3;
				[col.R, col.G, col.B].forEach((v, n) => { rgb[p + n] += (v * 255 - rgb[p + n]) * a; });
			}
		}
	}
	E.take = (label, o) => { taken.push({ label: typeof label === 'number' ? label.toFixed(2) : String(label ?? ''), ...E.see(o) }); };
	E.sheet = (file, cols = 4) => {
		const { width: w, height: h } = taken[0], rows = Math.ceil(taken.length / cols), W = cols * (w + 4) + 4, H = rows * (h + 4) + 4, out = new Uint8ClampedArray(W * H * 3).fill(40);
		taken.forEach((p, i) => { const x0 = 4 + (i % cols) * (w + 4), y0 = 4 + Math.floor(i / cols) * (h + 4); for (let y = 0; y < h; y++) out.set(p.rgb.subarray(y * w * 3, (y + 1) * w * 3), ((y0 + y) * W + x0) * 3); write(out, W, x0 + 5, y0 + 5, p.label); });
		png(file, W, H, out); console.log(`${file}  ${taken.length} pictures, ${W} x ${H}`);
		taken.length = 0;
	};
	return E;
}

module.exports = { camera };
