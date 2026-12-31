'use strict';
/*
	checks/pesthouse_film.js - pictures of the Pest House from a player's own eyes, with the real client drawing it (pesthouse_eyes.js):
	their hand and torch, the flames as they lean, the Nurse in her cloth, the light that is really there.

		node tools/luau/checks/pesthouse_film.js                                    which scenes there are
		node tools/luau/checks/pesthouse_film.js corridor out.png                   a strip of one
		node tools/luau/checks/pesthouse_film.js corridor out.png 20 30 1.5         these seconds of it, a picture every one and a half

	W, H, COLS (the environment): how large, how many beside one another. LOOK=90,-5: yaw and pitch instead of the scene's own.
	LIFT=1.6: the dark of the finished picture lifted, for whoever looks at a strip by daylight (the game itself is as dark as without it).
	A scene is played by the whole server once (pesthouse_tape.js: it is kept in $TEMP/film/pest; FRESH=1 plays it anew) and then given to
	the whole client.

	As a module: `camera(E)` gives an opened screen `E.see({ wide, high, bright })`, `E.take(label)` and `E.sheet(file, cols)`.
	The bodies' shapes come from the folder of the films ($TEMP/film: tools/luau/bodies.js); without it she is only her cloth.
*/
const fs = require('node:fs');
const { X } = require('./pesthouse_stage.js');
const { look, png } = require('../look.js');
const { bodies } = require('../bodies.js');
const { flat } = require('../flat.js');

const FOLDER = `${process.env.TEMP}/film`, FLAT = new Set(['DocumentUi', 'ScreenEdges', 'Caught']);
const LIFT = Number(process.env.LIFT || 1);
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
	const taken = [];
	/* What they see just now: { width, height, rgb }. */
	E.see = ({ wide = 480, high = 270, bright = 0, from, to, fov, fog } = {}) => {
		const c = X.prop(E.camera, 'CFrame');
		from = from || [c.X, c.Y, c.Z]; to = to || [c.X - c.$02, c.Y - c.$12, c.Z - c.$22];
		// the air as Controllers/LightZoneController has made it just now
		const L = place.service('Lighting'), ends = X.prop(L, 'FogEnd'), q = X.prop(L, 'FogColor'), dim = X.prop(L, 'Ambient');
		const air = bright ? null : fog || (ends < 1000 ? [X.prop(L, 'FogStart'), ends] : [40, 220]), far = air ? air[1] : 120, haze = bright ? null : [q.R * 255, q.G * 255, q.B * 255].map((v) => (ends < 1000 ? v : 6));
		const parts = [], meshes = [], lamps = [];
		const lights = (o) => { for (const l of o.$children) if (X.isA(l, 'Attachment')) lights(l); else if (X.isA(l, 'PointLight') && X.prop(l, 'Enabled') && X.prop(l, 'Brightness') > 0.01) { const p = X.isA(o, 'Attachment') ? X.prop(o, 'WorldPosition') : X.cframeOf(o), q = X.prop(l, 'Color'); if (Math.hypot(p.X - from[0], p.Y - from[1], p.Z - from[2]) < far + X.prop(l, 'Range')) lamps.push({ at: [p.X, p.Y, p.Z], range: X.prop(l, 'Range') * 1.4, power: X.prop(l, 'Brightness') * 0.8, color: [q.R, q.G, q.B] }); } };
		const add = (p) => { const q = X.cframeOf(p), s = X.prop(p, 'Size'); if (p.$parent && Math.hypot(q.X - from[0], q.Z - from[2]) - Math.hypot(s.X, s.Z) / 2 < far && shown(p)) parts.push(p); lights(p); };
		base.forEach(add); rest.forEach(add);
		place.service('Workspace').$children.filter((m) => X.isA(m, 'Terrain')).forEach(lights); // (the glow under a face that has them: Controllers/CaughtController)
		for (const m of place.service('Workspace').$children) {
			if (m === X.prop(E.me, 'Character')) { X.partsOf(m).forEach((p) => { if (p.$name !== 'HumanoidRootPart' && p.$name !== 'Head') add(p); else lights(p); }); continue; }
			if (/^dead_|^living_/.test(m.$name) && X.isA(m, 'Model')) {
				const r = X.prop(m, 'PrimaryPart'); if (!r || X.cframeOf(r).Y < -30) continue;
				X.partsOf(m).forEach(lights);
				if (all && all.knows(m)) { meshes.push(...all.stand(m)); X.partsOf(m).filter((p) => p.$children.some((w) => w.$name === 'Sewn')).forEach((p) => { if (shown(p)) parts.push(p); }); } else X.partsOf(m).forEach((p) => { if (p !== r && shown(p)) parts.push(p); });
			} else if (m.$name === 'TLK_Shades' || m.$name === 'TLK_Linen') X.partsOf(m).forEach(add);
		}
		const picture = look({ ground, kit, parts, meshes, sheer: true, soft: true, from, to, lamp: bright ? { at: from, range: 60, power: bright, color: [1, 0.97, 0.92] } : { at: from, range: 1, power: 0 }, lamps, even: bright ? 0.2 : 0.012 + (dim.R + dim.G + dim.B) / 3, fog: air, haze, far, fov: fov || X.prop(E.camera, 'FieldOfView'), width: wide, height: high });
		if (!bright) points(picture, X.prop(E.camera, 'CFrame'));
		const pane = place.find(`Players.${E.me.$name}.PlayerGui`);
		for (const g of pane ? pane.$children.filter((q) => X.isA(q, 'ScreenGui') && FLAT.has(q.$name)) : []) flat(picture, g);
		if (LIFT !== 1) for (let i = 0; i < picture.rgb.length; i++) picture.rgb[i] = 255 * (picture.rgb[i] / 255) ** (1 / LIFT);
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

/*
	THE SCENES: what the person does on the server, and where they look (the yaw and the pitch, by the marks of the tape). Without `look`:
	where the person of the server looks. `from`, `to` (marks or seconds), `every`: which pictures are taken if nothing else is said.
*/
const toward = (f, x, z, y = 6.9) => { const dx = x - f.you[0], dz = z - f.you[1]; return { yaw: Math.atan2(-dx, -dz) * 180 / Math.PI, pitch: Math.atan2(y - 6.9, Math.hypot(dx, dz)) * 180 / Math.PI }; };
/* From one look to another in `s` seconds from `t0` on. */
const turning = (a, b, t, t0, s = 0.5) => { const k = Math.min(1, Math.max(0, (t - t0) / s)), e = k * k * (3 - 2 * k), w = b.yaw - a.yaw; return { yaw: a.yaw + (w - 360 * Math.round(w / 360)) * e, pitch: a.pitch + (b.pitch - a.pitch) * e }; };
const scenes = {
	/* the candles go out towards them, she stands, they take a step and she takes one back */
	corridor: { from: 14, to: 29.4, every: 1.2, look: () => ({ yaw: 90, pitch: 0 }), *play(G, me, { begins, off }) {
		yield* begins(me); yield* me.walk([-26, -103], 13); yield* me.until(() => G.nurse.here && off(G, me) < 21 && G.nurse.speed < 0.5, 30); G.mark('stands');
		yield* me.turn([-100, -103]); yield* me.stay(2.2); G.mark('step'); yield* me.step(-4, 0, 7); yield* me.stay(1.6); G.mark('on'); yield* me.walk([-134, -103], 11); G.mark('corner'); yield* me.walk([-137, -118], 11); yield* me.stay(1);
	} },
	/* the first fire: the ward is light, and those who lie awake draw their blankets over their heads */
	ward: { from: 'fire', to: 'end', every: 0.7, look: (t, f, m) => turning(toward(f, -121, -206, 6), toward(f, -146.5, -181, 4.6), t, m.fire + 1.2, 0.8), *play(G, me, { begins, later }) {
		yield* begins(me); later(G); me.at = [-123.4, -202]; yield* me.turn([-121, -206]); yield* me.use('Fire_ward'); G.mark('fire'); yield* me.stay(7); G.mark('end');
	} },
	/* beside one who lies with his eyes open, when the fire catches: he draws his blanket over his head */
	blankets: { from: 'before', to: 'end', every: 0.45, look: (t, f) => toward(f, -121.6, -187.8, 4.9), *play(G, me, { begins, later }) {
		yield* begins(me); later(G); me.at = [-126, -184.2]; yield* me.turn([-121.4, -187.8]); yield* me.stay(1); G.mark('before'); yield* me.stay(0.4); G.place.call(G.fn.light, 'ward'); G.mark('fire'); yield* me.stay(4.4); G.mark('end');
	} },
	/* the third fire: the window comes in, every flame dies, and far away one candle burns */
	gust: { from: 'fire', to: 'star', every: 0.75, look: (t, f, m) => (t < m.wind + 1.5 ? toward(f, 55, -108, 7.5) : t < m.go ? turning(toward(f, 55, -108, 7.5), toward(f, 63, -131, 6), t, m.wind + 1.5, 0.7) : null), *play(G, me, { begins, later }) {
		yield* begins(me); later(G); G.place.call(G.fn.light, 'ward'); G.place.call(G.fn.light, 'linen'); me.at = [47, -120]; yield* me.stay(0.3); yield* me.use('Fire_still'); G.mark('fire');
		yield* me.until(() => G.windAt !== undefined, 5); G.mark('wind'); yield* me.stay(2.4); G.mark('go'); me.flood(() => true); yield* me.walk([145.5, -199.5], 20, 3); G.mark('star'); yield* me.use('Candle_star'); G.mark('lit'); yield* me.stay(3); G.mark('end');
	} },
	/* one whose flame has died, and who does not go: she comes, and has them */
	caught: { from: 'out', to: 'end', every: 0.6, look: (t, f, m, her) => (her ? toward(f, her[0], her[2], 7.4) : { yaw: 0, pitch: 0 }), *play(G, me, { begins, later }) {
		yield* begins(me); later(G, 1); me.at = [-116, -150]; yield* me.stay(0.5); yield* me.turn([-116, -200]); G.place.luau('local p = game:GetService("Players"):GetPlayers()[1] require(game:GetService("ServerScriptService").Server.World.TorchService).light(p, 1.2)');
		yield* me.until(() => !me.torch.lit, 10); G.mark('out'); yield* me.until(() => me.caught || !me.alive, 40); G.mark('caught'); yield* me.stay(1.6); G.mark('end');
	} },
	/* beside a bed, in the dark: somebody gets up; and in the light again, he stands with his arms before his face */
	sleeper: { from: 'up', to: 'end', every: 0.6, look: (t, f, m, her, up) => (up ? toward(f, up[0], up[2], 6) : toward(f, m.x, m.z, 4.6)), *play(G, me, { begins, later, more }) {
		const s = G.cfg.Sleepers.List[0]; yield* begins(me); later(G); me.at = [s.up[0] - 4.2, s.up[2] + 4.6]; G.mark('x', s.up[0]); G.mark('z', s.up[2]); yield* me.stay(1);
		G.place.luau('local p = game:GetService("Players"):GetPlayers()[1] require(game:GetService("ServerScriptService").Server.World.TorchService).light(p, 1)'); yield* me.until(() => !me.torch.lit, 10); G.mark('out'); yield* me.until(() => more(G).up.length > 0, 10); G.mark('up'); yield* me.stay(0.7);
		G.place.luau('local p = game:GetService("Players"):GetPlayers()[1] require(game:GetService("ServerScriptService").Server.World.TorchService).light(p)'); G.mark('light'); yield* me.stay(3); G.mark('end');
	} },
	/* the last fire, and the last door */
	last: { from: 'fire', to: 'end', every: 0.6, look: (t, f, m) => (t < m.fire + 1 ? toward(f, 151, -203.5, 6) : t < m.fire + 2.4 ? turning(toward(f, 151, -203.5, 6), toward(f, 142.4, -211.6, 5), t, m.fire + 1, 0.6) : turning(toward(f, 142.4, -211.6, 5), toward(f, 153, -221, 7), t, m.fire + 2.4, 0.5)), *play(G, me, { begins, later }) {
		yield* begins(me); later(G); for (const id of ['ward', 'linen', 'still']) G.place.call(G.fn.light, id); yield* me.until(() => G.windAt !== undefined, 5); me.at = [147, -201]; yield* me.stay(0.2); yield* me.use('Candle_star'); yield* me.walk([150, -199], 9, 1); yield* me.use('Fire_last'); G.mark('fire'); yield* me.stay(1); yield* me.walk([147.4, -205.4], 7, 0.6); yield* me.stay(5); G.mark('end');
	} },
};

/* One scene as an opened screen would see it: `each(t, frame)` before every picture of it. */
function show(name, { from, to, each, E, bad, look } = {}) {
	const { record, replay, keep } = require('./pesthouse_tape.js'), play = require('./pesthouse_play.js'), S = scenes[name];
	const tape = keep(name, () => record((G, me) => S.play(G, me, play), { bad })), at = (v) => (typeof v === 'string' ? tape.marks[v] : v);
	E = E || camera(require('./pesthouse_eyes.js').eyes({ bad }));
	const about = (f, hers) => { const d = f.dead.find((q) => (q[3][q[3].indexOf('Type') + 1] === 'the_nurse') === hers && q[2][1] > -10); return d && d[2]; };
	replay(E, tape, { from: at(from ?? S.from) - 0.6, to: at(to ?? S.to), look: look || (S.look && ((t, f) => S.look(t, f, tape.marks, about(f, true), about(f, false)))), each });
	return { E, tape };
}

if (require.main === module) {
	const [name, file, from, to, every] = process.argv.slice(2), S = scenes[name], env = process.env;
	if (!S || !file) { console.log(`node tools/luau/checks/pesthouse_film.js <${Object.keys(scenes).join(' | ')}> <out.png> [from to every]`); process.exit(1); }
	let next, pause = Number(every || S.every), wrong = 0;
	const own = env.LOOK && env.LOOK.split(',').map(Number), open = camera(require('./pesthouse_eyes.js').eyes({ bad: (t) => { wrong++; console.log(`BAD  ${String(t).slice(0, 700)}`); } }));
	const { tape } = show(name, { E: open, from: from && Number(from), to: to && Number(to), look: own && (() => ({ yaw: own[0], pitch: own[1] || 0 })), bad: (t) => { wrong++; console.log(`BAD  ${String(t).slice(0, 700)}`); }, each: (t) => {
		if (next === undefined) next = t + 0.6; if (t < next) return; next += pause; open.take(t, { wide: Number(env.W || 480), high: Number(env.H || 270), bright: Number(env.BRIGHT || 0) });
	} });
	console.log(Object.entries(tape.marks).map(([k, v]) => `${k} ${v.toFixed(1)}`).join(', '));
	open.sheet(file, Number(env.COLS || 4)); process.exitCode = wrong;
}

module.exports = { camera, scenes, show };
