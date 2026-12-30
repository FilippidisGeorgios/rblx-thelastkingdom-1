'use strict';
/*
	checks/huntsman.js - the Huntsman of the King's Wood, on the server, in the real wood, without Studio.

		node tools/luau/checks/huntsman.js [--say] [looks|first|three|walk|inside ...]     about half a minute; exit code 1 when something is wrong

	The game's own Trial/Forest and Trial/Huntsman run with the wood's own trunks and earth, and somebody walks, stands and looks
	about. Asked: does he move only while nobody looks; does he come up behind whoever lights the first fire, and stop there; is he
	gone when it burns; can he walk out of a fire's light; does he stand otherwise each time; does he stand half behind a trunk.
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const say = process.argv.includes('--say'), only = process.argv.slice(2).filter((a) => !a.startsWith('--')), wrong = [];
const bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const V = (v) => [v.X, v.Y, v.Z], ROOT = 'Workspace.Gameplay.Battleground.Decorations.Area6.Forest', BODY = 'ServerStorage.Assets.Undead.dead_huntsman';
const castle = part('ForgottenLands', ['Workspace.Terrain', ROOT, BODY]);

/* A new wood with one player in it, and the trial running. */
function wood(seed) {
	const errors = [], place = open('world', { side: 'server', seed, print: (kind, text, trace) => { if (kind === 'error') { errors.push(text); bad(`${text}\n${trace || ''}`); } else if (say && kind === 'warn') console.log(`        (${text.slice(0, 160)})`); } });
	place.patience = 1e9;
	for (const name of [ROOT, BODY]) castle.into(place, name);
	earth(castle, { x: [-420, 260], y: [-40, 60], z: [-1560, -1180] }).under(place);
	const parts = X.partsOf(place.find(ROOT)).filter((p) => p.$name === 'Trunk' || !(X.isA(p, 'MeshPart') || X.isA(p, 'UnionOperation')) || Math.max(...V(X.prop(p, 'Size'))) < 9);
	shapes(place, null, []).solid(parts);
	const [api] = place.luau(`
		local notes = {}
		local Server = game:GetService("ServerScriptService").Server
		local R = game:GetService("ReplicatedStorage")
		require(R.Shared.Net) -- (makes the remotes)
		local Forest = require(Server.World.Trial.Forest)
		-- (no fight is running here: everybody may be taken, and nobody is)
		_G.taken = 0
		local Catch = require(Server.World.Trial.Catch)
		Catch.free = function() return true end
		Catch.take = function() _G.taken += 1 return false end
		local folder = Instance.new("Folder") folder.Name = "TrialStuff" folder.Parent = workspace
		local ctx = { area = 6, folder = folder, done = function() table.insert(notes, "DONE") end, progress = function() end,
			note = function(text) table.insert(notes, text) end, warn = function(text) warn(text) end }
		local trial = Forest.create(ctx, {})
		return { trial = trial, notes = notes, folder = folder }
	`);
	const me = place.addPlayer({ name: 'Edda' });
	const body = () => X.prop(me, 'Character'), you = { at: [153, -1256], yaw: 180, y: 2 };
	const height = (x, z, near = 6) => { const r = place.world.hooks.raycast(new X.Vector3(x, near + 24, z), new X.Vector3(0, -60, 0)); return r === undefined ? near : V(r.Position)[1]; };
	const floor = (x, z) => { const [y] = place.luau(`local x, z = ... local p = RaycastParams.new() p.FilterType = Enum.RaycastFilterType.Include p.FilterDescendantsInstances = { workspace.Terrain } local h = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -90, 0), p) return h and h.Position.Y or 2`, x, z); return y; };
	function stand() {
		const c = body(), a = -you.yaw * Math.PI / 180, cs = Math.cos(a), sn = Math.sin(a), y = floor(...you.at);
		if (!c) return;
		const frame = (h) => new X.CFrame(you.at[0], y + h, you.at[1], cs, 0, sn, 0, 1, 0, -sn, 0, cs);
		const root = c.$children.find((q) => q.$name === 'HumanoidRootPart'), head = c.$children.find((q) => q.$name === 'Head');
		place.set(root, 'CFrame', frame(3)); if (head) place.set(head, 'CFrame', frame(4.6));
		const was = you.was || you.at; you.was = you.at.slice();
		place.set(root, 'AssemblyLinearVelocity', new X.Vector3((you.at[0] - was[0]) / 0.05, 0, (you.at[1] - was[1]) / 0.05));
	}
	place.luau('local api = ... api.trial.start()', api);
	const hunter = () => place.luau('local api = ... return api.trial.dev.hunter().model()', api)[0];
	const him = () => { const m = hunter(), c = m && X.cframeOf(X.prop(m, 'PrimaryPart')); return c ? { at: [c.X, c.Z], y: c.Y, look: [-c.$02, -c.$22], frozen: attribute(m, 'Frozen') === true, pose: attribute(m, 'Pose'), prey: attribute(m, 'Prey'), trunk: attribute(m, 'TrunkAt'), gutter: attribute(m, 'Gutter') } : null; };
	const brain = (code, ...a) => place.luau(`local api, a, b, c = ... local brain = api.trial.dev.hunter().brain() ${code}`, api, ...a);
	const far = () => { const h = him(); return Math.hypot(h.at[0] - you.at[0], h.at[1] - you.at[1]); };
	/* `each(t)` at every tenth of a second. */
	function run(seconds, each) { for (let t = 0; t < seconds - 1e-9; t += 0.05) { if (each) each(t); stand(); place.run(0.05); } }
	const lookAt = (x, z) => { you.yaw = -Math.atan2(-(x - you.at[0]), -(z - you.at[1])) * 180 / Math.PI; };
	const prompt = (name) => X.partsOf(place.luau('return (...).folder', api)[0]).filter((p) => p.$name === name).flatMap((p) => p.$children).find((q) => X.isA(q, 'ProximityPrompt'));
	const signal = (p, name) => place.fire(place.luau(`return (...).${name}`, p)[0], me);
	const notes = () => place.toJS(place.luau('return (...).notes', api)[0]) || [];
	/* On along these points, their face to where they go: `speed` studs a second, for so many seconds (or to the end). */
	function walk(way, speed, seconds = 999, each) {
		let leg = 0;
		for (let t = 0; t < seconds - 1e-9 && leg < way.length; t += 0.05) {
			const dx = way[leg][0] - you.at[0], dz = way[leg][1] - you.at[1], d = Math.hypot(dx, dz);
			if (d < speed * 0.05 + 0.2) { leg++; continue; }
			lookAt(...way[leg]); you.at[0] += dx / d * speed * 0.05; you.at[1] += dz / d * speed * 0.05;
			run(0.05); if (each && each(t) === false) return t;
		}
		return leg;
	}
	/* What was said to the screens: the names of the frights, and the sounds everybody hears. */
	const told = () => place.sent.filter((m) => /FrightEvent$/.test(m.remote) && m.method === 'FireClient').map((m) => place.toJS(m.args[0]));
	const cues = (id) => { const f = place.find('Workspace.Cues'); return f ? f.$children.filter((p) => p.$children.some((s) => X.prop(s, 'SoundId') === id)).length : 0; };
	return { place, api, me, you, him, hunter, brain, far, run, walk, lookAt, prompt, signal, notes, floor, errors, height, told, cues };
}
const STEP = 'rbxassetid://9114523358', BRANCH = 'rbxassetid://9120800171';
const attribute = (m, name) => X.classInfo('Instance').members.GetAttribute.fn(m, name);
const FIRES = { orchard: [-96, -1268], camp: [96, -1436], hollow: [-266, -1436] };

const scenes = {
	/* He moves only while nobody looks, and never stands twice in the same way. */
	looks() {
		const w = wood(), { you } = w;
		you.at = [-60, -1300]; you.yaw = 0;
		w.brain('brain.away = 0');
		w.run(0.5);
		const stills = [];
		let last = null, moved = 0;
		for (let i = 0; i < 14; i++) {
			// they turn their back and walk on a little, then look at him for one second
			const h = w.him(); w.lookAt(...h.at); you.yaw += 180;
			const turn = -you.yaw * Math.PI / 180, go = i % 4 === 3 ? 0 : 7;
			w.run(1.5, () => { you.at[0] -= Math.sin(turn) * go * 0.05; you.at[1] -= Math.cos(turn) * go * 0.05; });
			const q = w.him(); if (!q || w.far() < 5) break;
			w.lookAt(...q.at);
			w.run(0.2);
			const a = w.him(), d = w.far();
			w.run(0.8, () => { const b = w.him(); if (Math.hypot(b.at[0] - a.at[0], b.at[1] - a.at[1]) > 0.02) moved++; });
			if (!w.him().frozen && w.him().gutter === undefined) { if (d < 40) bad(`looked at from ${d.toFixed(0)} studs he is not still`); continue; }
			stills.push(`${a.pose}@${d.toFixed(0)}`);
			if (a.pose === last) bad(`twice running: ${last}`);
			last = a.pose;
			if (a.trunk !== undefined && say) console.log(`        behind the trunk at ${V(a.trunk).map((v) => v.toFixed(1))}, he at ${a.at.map((v) => v.toFixed(1))}`);
		}
		if (moved) bad(`he moved ${moved} times while they looked`);
		if (stills.length < 4) bad(`only ${stills.length} looks: ${stills}`);
		return stills.join(' ');
	},
	/* The first who reads the board has him behind them when they turn; he takes nobody for a while; then he is gone. */
	board() {
		const out = [];
		for (const [name, at] of [['before it', [114.5, -1262]], ['behind it', [114.5, -1268.6]]]) {
			const w = wood(), { you, place } = w, board = [114.5, -1266];
			you.at = at.slice(); w.lookAt(...board); w.run(1);
			const p = X.partsOf(place.find('Workspace')).flatMap((q) => q.$children).find((q) => X.isA(q, 'ProximityPrompt') && /Board|Read/.test(q.$parent.$name + (q.$parent.$parent ? q.$parent.$parent.$name : '')));
			if (!p) { bad('no mark to read the board'); return ''; }
			w.signal(p, 'Triggered'); w.run(0.3);
			const far = w.far(), h = w.him(), told = w.told().map((m) => m.kind);
			if (far > 19 || far < 12) bad(`${name}: he stands ${far.toFixed(0)} studs from the reader`);
			if (!told.includes('board')) bad(`${name}: their screen was told ${JSON.stringify(told)}`);
			w.run(6); if (Math.abs(w.far() - far) > 0.1) bad(`${name}: he did not wait`);
			w.lookAt(...h.at); w.run(1.5);
			if (!w.him().frozen || !w.notes().some((n) => /only moves/.test(n))) bad(`${name}: they turn round, and the rule is not told: ${w.notes()}`);
			you.yaw += 180; w.run(6);
			const near = w.far(), taken = place.luau('return _G.taken')[0];
			if (near < 7.5 || taken) bad(`${name}: he was to be gentle: ${near.toFixed(1)} studs, taken ${taken}`);
			w.run(7); const gone = w.far(); if (gone < 45) bad(`${name}: he was to be gone: ${gone.toFixed(0)} studs`);
			out.push(`${name}: ${far.toFixed(1)} behind, ${h.pose}, then ${near.toFixed(1)}, then ${gone.toFixed(0)}`);
		}
		return out.join(' | ');
	},
	/* Nobody reads it: he stands on the way they came. */
	past() {
		const w = wood(), { you } = w;
		you.at = [153, -1250];
		let met = null;
		w.walk([[128, -1290], [70, -1342], [88, -1400]], 14, 12, () => { if (w.told().length || w.cues(BRANCH)) { met = [w.far(), you.at.slice()]; return false; } });
		if (!met) { bad('nobody read the board, and he did not come'); return ''; }
		const h = w.him(); w.run(1.5); const wait = w.far();
		w.lookAt(...h.at); w.run(0.6);
		if (!w.him().frozen || Math.abs(wait - met[0]) > 0.5) bad(`he did not wait: ${met[0].toFixed(0)} -> ${wait.toFixed(0)}`);
		return `at (${met[1].map((v) => v.toFixed(0))}) a branch, and he stands ${met[0].toFixed(0)} studs behind (${h.pose})`;
	},
	/* Three fires burn: he is after them all the way to the gate, and whoever runs or walks is not taken. */
	road() {
		const out = [], WAY = [[-30, -1392], [-96, -1440], [-153, -1462], [-153, -1490]];
		for (const [name, speed, from] of [['running', 22, [4, -1330]], ['walking', 14, [4, -1330]], ['through the trees', 14, [-170, -1300]]]) {
			const w = wood(), { you, place } = w;
			you.at = from.slice(); w.lookAt(...(name === 'through the trees' ? WAY[2] : WAY[0]));
			w.brain('brain.away = 0'); for (const f of ['orchard', 'camp', 'hollow']) w.place.luau('local api, f = ... api.trial.dev.light(f)', w.api, f);
			w.run(5.3); place.luau('(...).trial.stop()', w.api);
			let least = 999, most = 0, began = null, steps = 0, had = 0; const way = name === 'through the trees' ? WAY.slice(2) : WAY;
			w.walk(way, speed, 60, () => { const n = w.told().filter((m) => m.kind === 'road').length; if (n && !began) began = you.at.slice(); if (began && you.at[1] > -1458) { const d = w.far(); least = Math.min(least, d); if (w.told().length) most = Math.max(most, d); const c = w.cues(STEP); if (c > had) steps += c - had; had = c; } });
			if (!began) { bad(`${name}: the last road did not begin`); continue; }
			w.run(0.3); const edge = w.him(), taken = place.luau('return _G.taken')[0];
			if (taken) bad(`${name}: they were taken ${taken} times`);
			if (most > 48) bad(`${name}: he fell ${most.toFixed(0)} studs behind`);
			if (least < 5) bad(`${name}: he came within ${least.toFixed(1)} studs of somebody who moves`);
			if (Math.hypot(edge.at[0] + 153, edge.at[1] + 1457) > 14) bad(`${name}: he does not stand at the edge of the wood but at ${edge.at.map((v) => v.toFixed(0))}`);
			// they stand and look back: he stays as long as they look; then he is taken away
			w.lookAt(...edge.at); w.run(14); if (!w.him()) bad(`${name}: he was taken away while they looked`);
			you.yaw += 180; w.run(5); if (w.him()) bad(`${name}: he is still there`);
			out.push(`${name}: from (${began.map((v) => v.toFixed(0))}), ${least.toFixed(0)} to ${most.toFixed(0)} behind, ${steps} steps`);
		}
		// who stands still with their back to him is taken
		const w = wood(), { you, place } = w; you.at = [-40, -1400]; w.lookAt(...WAY[1]);
		w.brain('brain.away = 0'); for (const f of ['orchard', 'camp', 'hollow']) w.place.luau('local api, f = ... api.trial.dev.light(f)', w.api, f);
		w.run(5.3); w.walk([[-70, -1421]], 14); w.run(6);
		if (!place.luau('return _G.taken')[0]) bad('somebody stands on the last road with their back to him, and he does not take them');
		return out.join(' | ');
	},
	/* The first fire: he comes up behind them; the horn is blown there; when it burns he is gone. */
	first() {
		const out = [];
		for (const [name, fire] of Object.entries(FIRES)) for (const side of [0, 90, 180, 270]) {
			const w = wood(), { you } = w, a = side * Math.PI / 180;
			you.at = [fire[0] + Math.sin(a) * 4.5, fire[1] + Math.cos(a) * 4.5]; w.lookAt(...fire);
			w.brain('brain.away = 0');
			w.run(0.3);
			const p = w.prompt(`FirePrompt_${name}`); if (!p) { bad(`no prompt at ${name}`); continue; }
			w.signal(p, 'PromptButtonHoldBegan');
			w.run(0.15);
			const start = w.far(), at0 = w.him().at;
			w.run(2.7);
			const near = w.far(), h = w.him();
			w.signal(p, 'Triggered');
			w.run(0.3);
			if (start > 45) { out.push(`${name}/${side}: no lane`); continue; }
			const back = [you.at[0] - fire[0], you.at[1] - fire[1]], to = [h.at[0] - you.at[0], h.at[1] - you.at[1]], off = Math.acos((back[0] * to[0] + back[1] * to[1]) / Math.hypot(...back) / Math.hypot(...to)) * 180 / Math.PI;
			if (Math.abs(near - 9.5) > 1.6) bad(`${name}/${side}: he stands at ${near.toFixed(1)} studs, not 9.5 (from ${start.toFixed(0)}, ${at0.map((v) => v.toFixed(0))})`);
			if (off > 56) bad(`${name}/${side}: ${off.toFixed(0)} degrees off their back`);
			// they turn round and look at him till it burns; then they look away
			w.lookAt(...w.him().at); w.run(0.2);
			const met = w.him(), at1 = w.far(); if (at1 < 3.8 || at1 > near + 0.3) bad(`${name}/${side}: they turn round and he is ${at1.toFixed(1)} studs away`);
			w.run(5.2);
			const still = w.him(), went = Math.hypot(still.at[0] - met.at[0], still.at[1] - met.at[1]); if (went > 0.05 || !still.frozen) bad(`${name}/${side}: he moved while they looked (${went.toFixed(1)}), frozen ${still.frozen}`);
			you.yaw += 180; w.run(1);
			if (w.far() < 45) bad(`${name}/${side}: it burns and he is still there, ${w.far().toFixed(0)} studs off`);
			out.push(`${name}/${side}: ${start.toFixed(0)}->${near.toFixed(1)}, ${off.toFixed(0)} off`);
		}
		return `${out.filter((q) => !/no lane/.test(q)).length} of ${out.length}  ${say ? out.join(' | ') : ''}`;
	},
	/* All three in one run: he comes up; a silence; steps that run up, and nobody. */
	three() {
		const w = wood(), { you, place } = w, step = STEP;
		place.luau(`_G.cues = {} local C = require(game:GetService("ServerScriptService").Server.World.Trial.Cue) local was = C.play
			C.play = function(at, cue) table.insert(_G.cues, { x = at.X, z = at.Z, id = cue.Id }) return was(at, cue) end`);
		const out = [];
		let n = 0;
		for (const [name, fire] of Object.entries(FIRES)) {
			you.at = [fire[0] + 3.2, fire[1] + 3.2]; w.lookAt(...fire); you.yaw += 180;
			// (he is on his way to them, and far)
			w.brain('brain.away = 0 brain.gentleTill = -math.huge'); w.run(0.3);
			if (n) { place.luau('local m, x, y, z = ... m:PivotTo(CFrame.new(x, y + 4, z))', w.hunter(), fire[0] + (fire[0] < 0 ? 75 : -75), w.floor(fire[0] + (fire[0] < 0 ? 75 : -75), fire[1] + 30), fire[1] + 30); w.run(0.2); }
			w.lookAt(...fire); w.run(0.1);
			const sent0 = place.sent.length;
			place.luau('_G.cues = {}');
			const p = w.prompt(`FirePrompt_${name}`), was = w.far();
			w.signal(p, 'PromptButtonHoldBegan'); w.run(2.9);
			const hush = place.sent.slice(sent0).filter((m) => /Fright/.test(m.name || m.remote || JSON.stringify(m).slice(0, 200)));
			if (!hush.length) bad(`${name}: nobody was told to be silent`);
			const cues = (place.toJS(place.luau('return _G.cues')[0]) || []).filter((c) => c.id === step), at = cues.map((c) => Math.hypot(c.x - you.at[0], c.z - you.at[1])), him = w.far();
			// (his own steps lie where he is; the steps of nobody come up from 24 studs)
			const ghost = at.filter((d) => d < 25);
			if (n === 0 && !(him < 11.2)) bad(`${name}, the first: he is ${him.toFixed(1)} studs away`);
			if (n === 1 && (ghost.length || him < 30)) bad(`${name}, the second: ${ghost.length} steps, he at ${him.toFixed(0)}`);
			if (n === 2 && (ghost.length < 6 || Math.min(...ghost) > 6 || ghost.some((d, i) => i && d > ghost[i - 1] + 0.1))) bad(`${name}, the third: steps at ${ghost.map((d) => d.toFixed(0))}`);
			out.push(`${name}: he ${was.toFixed(0)}->${him.toFixed(0)}, steps ${ghost.map((d) => d.toFixed(0)).join(' ') || 'none'}`);
			w.signal(p, 'Triggered'); w.run(6);
			n++;
		}
		return out.join(' | ');
	},
	/* They walk through the wood and look back at him now and then: what do they find? */
	walk() {
		const sum = [];
		for (const seed of [1, 2, 3]) {
			const w = wood(seed), { you, place } = w, way = [[150, -1262], [96, -1300], [36, -1290], [-20, -1330], [-96, -1290], [-60, -1360], [0, -1400], [60, -1420], [96, -1420], [30, -1380], [-40, -1400], [-120, -1380]];
			let leg = 1, looks = 0, half = 0, wrongHalf = 0, gone = 0, nearest = 999, moved = 0, taken = 0; const poses = {};
			w.brain('brain.away = 0');
			you.at = way[0].slice();
			for (let i = 0; i < 26; i++) {
				// on along the way for some seconds
				w.run(1.6 + (i * 7 % 5) * 0.5, () => { const to = way[leg % way.length], dx = to[0] - you.at[0], dz = to[1] - you.at[1], d = Math.hypot(dx, dz); if (d < 2) leg++; else { w.lookAt(...to); const quick = i % 3 === 2 ? 0 : 7; you.at[0] += dx / d * 0.05 * quick; you.at[1] += dz / d * 0.05 * quick; } });
				taken = place.luau('return _G.taken')[0];
				const before = w.him(); if (!before) break;
				w.lookAt(...before.at); w.run(0.15);
				const a = w.him(), d = w.far(), away = place.luau('return (...).trial.dev.hunter().brain().state', w.api)[0] === 'Away';
				if (d < 42 && a.frozen) {
					looks++; poses[a.pose] = (poses[a.pose] || 0) + 1; nearest = Math.min(nearest, d);
					w.run(0.7, () => { const b = w.him(); if (Math.hypot(b.at[0] - a.at[0], b.at[1] - a.at[1]) > 0.02) moved++; });
					if (a.pose === 'peek') {
						const t = V(a.trunk), side = [-(a.at[1] - you.at[1]) / d, (a.at[0] - you.at[0]) / d], off = Math.abs((t[0] - you.at[0]) * side[0] + (t[2] - you.at[1]) * side[1] - 0), wide = t[1], from = Math.hypot(t[0] - you.at[0], t[2] - you.at[1]);
						half++; if (off > wide + 1.4 || from > d) wrongHalf++;
						if (say) console.log(`        half behind a trunk ${(wide * 2).toFixed(1)} thick: his middle ${off.toFixed(1)} beside its middle, ${d.toFixed(0)} studs off, the trunk at ${from.toFixed(0)}`);
					}
				} else if (away) gone++;
			}
			if (moved) bad(`seed ${seed}: he moved ${moved} times while they looked`);
			if (wrongHalf) bad(`seed ${seed}: ${wrongHalf} of ${half} times not half behind his trunk`);
			if (looks < 6) bad(`seed ${seed}: seen only ${looks} times`);
			sum.push(`${looks} looks (${Object.entries(poses).map(([k, v]) => k + (v > 1 ? ' x' + v : '')).join(', ')}), ${half} behind a trunk, ${gone} times gone, nearest ${nearest.toFixed(0)}, taken ${taken}`);
		}
		return sum.join('\n         ');
	},
	/* A fire begins to burn over him: he can walk out. */
	inside() {
		const w = wood(), { you } = w, fire = FIRES.orchard;
		you.at = [fire[0] + 60, fire[1] - 20]; you.yaw = 90;
		w.brain('brain.away = 0'); w.run(0.2);
		w.place.luau('local api = ... api.trial.dev.light("orchard")', w.api);
		w.run(5.2);
		w.place.luau('local m, x, y, z = ... m:PivotTo(CFrame.new(x, y, z))', w.hunter(), fire[0] + 6, w.floor(fire[0] + 6, fire[1]) + 4, fire[1]);
		w.run(0.1);
		const a = Math.hypot(w.him().at[0] - fire[0], w.him().at[1] - fire[1]);
		w.run(6);
		const b = Math.hypot(w.him().at[0] - fire[0], w.him().at[1] - fire[1]);
		if (b < 16.5) bad(`he cannot leave the light: ${a.toFixed(1)} then ${b.toFixed(1)}`);
		return `${a.toFixed(1)} -> ${b.toFixed(1)} studs from the fire`;
	},
};
const began = Date.now();
for (const [name, play] of Object.entries(scenes)) if (!only.length || only.includes(name)) console.log(`${name.padEnd(8)} ${play()}`);
console.log(wrong.length ? `${wrong.length} wrong` : `the Huntsman: all is well (${((Date.now() - began) / 1000).toFixed(0)} s)`);
process.exit(wrong.length ? 1 : 0);
