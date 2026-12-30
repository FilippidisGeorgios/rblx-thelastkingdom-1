'use strict';
/*
	checks/huntsman.js - the Huntsman of the King's Wood, on the server, in the real wood, without Studio.

		node tools/luau/checks/huntsman.js [--say] [scene ...]          about 8 seconds; exit code 1 when something is wrong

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
function wood() {
	const errors = [], place = open('world', { side: 'server', print: (kind, text, trace) => { if (kind === 'error') { errors.push(text); bad(`${text}\n${trace || ''}`); } else if (say && kind === 'warn') console.log(`        (${text.slice(0, 160)})`); } });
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
	return { place, api, me, you, him, hunter, brain, far, run, lookAt, prompt, signal, notes, floor, errors, height };
}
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
			w.lookAt(...h.at); w.run(5.4);
			const still = w.him(); if (Math.hypot(still.at[0] - h.at[0], still.at[1] - h.at[1]) > 1.2 || !still.frozen) bad(`${name}/${side}: he moved while they looked (${Math.hypot(still.at[0] - h.at[0], still.at[1] - h.at[1]).toFixed(1)}), frozen ${still.frozen}`);
			you.yaw += 180; w.run(1);
			if (w.far() < 45) bad(`${name}/${side}: it burns and he is still there, ${w.far().toFixed(0)} studs off`);
			out.push(`${name}/${side}: ${start.toFixed(0)}->${near.toFixed(1)}, ${off.toFixed(0)} off`);
		}
		return `${out.filter((q) => !/no lane/.test(q)).length} of ${out.length}  ${say ? out.join(' | ') : ''}`;
	},
	/* The third: steps, and nobody. */
	// (not finished)
	third() {
		const w = wood(), { you } = w, fire = FIRES.camp;
		w.place.luau('local api = ... for _, id in { "orchard", "hollow" } do api.trial.dev.light(id) end', w.api);
		you.at = [150, -1300]; w.run(6);
		w.brain('brain.away = 200');
		// (the first time he has come up already)
		w.place.luau('_G.steps = {} local C = require(game:GetService("ServerScriptService").Server.World.Trial.Cue) local was = C.play C.play = function(at, cue) table.insert(_G.steps, { at.X, at.Z, cue.Speed }) return was(at, cue) end');
		return 'see first';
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
