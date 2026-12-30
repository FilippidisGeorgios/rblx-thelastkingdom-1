'use strict';
/*
	flat.js - draws what lies flat on the screen over a picture of the offline camera: frames, their round corners, their gradients,
	how far they are turned, one inside the other. For the frights that are played on the screen itself (a shadow over the map, eyelids).

		const { flat } = require('./tools/luau/flat.js');
		flat({ width, height, rgb }, screenGui);            // the picture is changed

	The screen is taken to be 1080 high: an offset of 100 is 100 / 1080 of the picture's height. No words, and of pictures only the
	place: a sheet of paper is a sheet of one colour. Lists, grids and automatic sizes are not reckoned.
*/
const X = require('./roblox.js');
const prop = (o, k) => X.prop(o, k);
const PAPER = [206, 188, 152];

const kids = (o, kind) => o.$children.filter((c) => X.isA(c, kind));

/* a number or a colour along a sequence of keypoints */
function along(seq, t, of) {
	const all = prop1(seq, 'Keypoints');
	if (!all || !all.length) return of(null);
	if (t <= all[0].Time) return of(all[0]);
	for (let i = 1; i < all.length; i++) if (t <= all[i].Time) { const a = all[i - 1], b = all[i], k = b.Time > a.Time ? (t - a.Time) / (b.Time - a.Time) : 1, p = of(a), q = of(b); return Array.isArray(p) ? p.map((v, j) => v + (q[j] - v) * k) : p + (q - p) * k; }
	return of(all[all.length - 1]);
}
function prop1(o, k) { const v = o === undefined || o === null ? undefined : o[k]; return v && v.arr ? v.arr : v; }

function flat(picture, gui) {
	const { width: W, height: H, rgb } = picture, unit = H / 1080;
	if (!X.isA(gui, 'ScreenGui') || !prop(gui, 'Enabled')) return picture;
	const size = (u, w, h, scale) => [u.X.Scale * w + u.X.Offset * unit * scale, u.Y.Scale * h + u.Y.Offset * unit * scale];

	/* box: { cx, cy, w, h, turn } in pixels; clip: [x0, y0, x1, y1]; scale: of all the UIScales above it */
	function draw(o, up, clip, scale) {
		if (!X.isA(o, 'GuiObject') || !prop(o, 'Visible')) return;
		const own = kids(o, 'UIScale').reduce((k, s) => k * prop(s, 'Scale'), 1), all = scale * own;
		let [w, h] = size(prop(o, 'Size'), up.w, up.h, scale);
		w *= own; h *= own;
		const [px, py] = size(prop(o, 'Position'), up.w, up.h, scale), anchor = prop(o, 'AnchorPoint');
		const dx = px - up.w / 2 + (0.5 - anchor.X) * w, dy = py - up.h / 2 + (0.5 - anchor.Y) * h, c = Math.cos(up.turn), s = Math.sin(up.turn);
		const box = { cx: up.cx + dx * c - dy * s, cy: up.cy + dx * s + dy * c, w, h, turn: up.turn + prop(o, 'Rotation') * Math.PI / 180 };
		const image = X.isA(o, 'ImageLabel') || X.isA(o, 'ImageButton'), paper = image && prop(o, 'Image') !== '' && w > W * 0.2;
		const clear = paper ? prop(o, 'ImageTransparency') : prop(o, 'BackgroundTransparency');
		if (clear < 0.995 && w > 0 && h > 0) {
			const q = prop(o, 'BackgroundColor3'), color = paper ? PAPER : [q.R * 255, q.G * 255, q.B * 255];
			fill(box, color, clear, clip, kids(o, 'UICorner')[0], kids(o, 'UIGradient').find((g) => prop(g, 'Enabled')), all);
		}
		const inner = prop(o, 'ClipsDescendants') ? [Math.max(clip[0], box.cx - w / 2), Math.max(clip[1], box.cy - h / 2), Math.min(clip[2], box.cx + w / 2), Math.min(clip[3], box.cy + h / 2)] : clip;
		each(o, box, inner, all);
	}
	function each(o, box, clip, scale) {
		kids(o, 'GuiObject').map((k, i) => [prop(k, 'ZIndex'), i, k]).sort((a, b) => a[0] - b[0] || a[1] - b[1]).forEach(([, , k]) => draw(k, box, clip, scale));
	}
	function fill(b, color, clear, clip, corner, gradient, scale) {
		const c = Math.cos(b.turn), s = Math.sin(b.turn), reach = [Math.abs(b.w / 2 * c) + Math.abs(b.h / 2 * s), Math.abs(b.w / 2 * s) + Math.abs(b.h / 2 * c)];
		const x0 = Math.max(0, Math.floor(Math.max(clip[0], b.cx - reach[0]))), x1 = Math.min(W - 1, Math.ceil(Math.min(clip[2], b.cx + reach[0]))), y0 = Math.max(0, Math.floor(Math.max(clip[1], b.cy - reach[1]))), y1 = Math.min(H - 1, Math.ceil(Math.min(clip[3], b.cy + reach[1])));
		let round = 0;
		if (corner) { const r = prop(corner, 'CornerRadius'); round = Math.min(Math.min(b.w, b.h) / 2, r.Scale * Math.min(b.w, b.h) + r.Offset * unit * scale); }
		const g = gradient && { turn: prop(gradient, 'Rotation') * Math.PI / 180, off: prop(gradient, 'Offset'), show: prop(gradient, 'Transparency'), color: prop(gradient, 'Color') };
		for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
			const ex = x + 0.5 - b.cx, ey = y + 0.5 - b.cy, u = ex * c + ey * s, v = -ex * s + ey * c, ax = Math.abs(u) - b.w / 2, ay = Math.abs(v) - b.h / 2;
			// how much of this point is inside
			let cover = Math.max(0, Math.min(1, 0.5 - ax)) * Math.max(0, Math.min(1, 0.5 - ay));
			if (cover > 0 && round > 0 && ax > -round && ay > -round) cover = Math.max(0, Math.min(1, 0.5 + round - Math.hypot(ax + round, ay + round)));
			if (cover <= 0) continue;
			let show = 1 - clear, own = color;
			if (g) {
				const gc = Math.cos(g.turn), gs = Math.sin(g.turn), nx = u / b.w - g.off.X, ny = v / b.h - g.off.Y, t = Math.max(0, Math.min(1, 0.5 + (nx * gc + ny * gs) / (Math.abs(gc) + Math.abs(gs))));
				show *= 1 - along(g.show, t, (k) => (k ? k.Value : 0));
				own = along(g.color, t, (k) => (k ? [k.Value.R, k.Value.G, k.Value.B] : [1, 1, 1])).map((m, i) => m * color[i]);
			}
			const a = cover * show, i = (y * W + x) * 3;
			for (let j = 0; j < 3; j++) rgb[i + j] += (own[j] - rgb[i + j]) * a;
		}
	}
	each(gui, { cx: W / 2, cy: H / 2, w: W, h: H, turn: 0 }, [0, 0, W, H], 1);
	return picture;
}

module.exports = { flat };
