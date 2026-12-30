'use strict';
/*
	checks/yards_play.js - the Drowned Yards PLAYED on the server, in the real yards, without Studio.

		node tools/luau/checks/yards_play.js [--say] [showing|swim|float|wheel|lure|feed|run|slow|again ...]     exit code 1 when something is wrong

	The game's own Trial/Yards and Trial/Drowned run with the yards that tools/BuildYards.luau makes, and somebody swims, stands,
	turns a wheel and runs. Asked: does it come only for who is in the water; is there time to climb out after a blow of its own; does
	one who crouches keep his place at the wheel; do a barrel and one of the dead draw it off; can one who runs get to the gate, and
	does one who dawdles not; does the gate shut behind them, and is everything as before when it begins again.
*/
const X = require('../roblox.js');
const { build, boxes, V, AREA } = require('./yards_place.js');

const say = process.argv.includes('--say'), only = process.argv.slice(2).filter((a) => !a.startsWith('--')), wrong = [];
const bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const began = Date.now();
const built = build({ side: 'server', seed: 7, body: true, bad, print: (kind, text, trace) => { if (kind === 'error') bad(`${text}\n${trace || ''}`); else if (kind === 'warn') bad(`warned: ${text}`); } });
const { place, num, standing } = built, attribute = built.attribute;
built.kit.solid(standing.filter((p) => !/\.Decorations\./.test(X.fullName(p)))); // (the walls of the castle too)
boxes(place, standing.filter((p) => X.prop(p, 'CanCollide') && !X.fullName(p).includes('.Floats.')));
place.luau(`
	require(game.ServerScriptService.Server.World.Trial.LakeWater).Real = false -- (this terrain knows no water)
	require(game.ReplicatedStorage.Shared.Net) -- (makes the remotes)
	local World = game.ServerScriptService.Server.World
	-- (no fight is running here: everybody lives, and whoever is taken is only counted)
	_G.taken = {}
	local Death = require(World.DeathService)
	Death.isAlive = function(player) return player:GetAttribute("Gone") ~= true end
	local Catch = require(World.Trial.Catch)
	Catch.free = function(player) return player:GetAttribute("Safe") ~= true end
	Catch.take = function(by, id, player) table.insert(_G.taken, player.Name) player:SetAttribute("Safe", true) return true end
	_G.gate = 0
	require(World.AreaService).setOpenFraction = function(_, share) _G.gate = share end
`);
const [L1, L2] = [num('Lake', 'Levels', 1), num('Lake', 'Levels', 2)], FEET = 3;
const wire = (name) => place.sent.filter((m) => /LakeEvent$/.test(m.remote)).map((m) => ({ ...(place.toJS(m.args[0]) || {}), to: m.to })).filter((m) => m.kind === name);

/* A trial that begins now, with one player on the dam. */
let folderCount = 0;
function yards() {
	place.sent.length = 0;
	const [api] = place.luau(`
		local n = ...
		local notes = {}
		_G.taken = {} _G.gate = 0
		workspace:SetAttribute("LakeFrom", nil)
		local Yards = require(game.ServerScriptService.Server.World.Trial.Yards)
		local folder = Instance.new("Folder") folder.Name = "Trial" .. n folder.Parent = workspace
		local box = {}
		local ctx = { area = 2, folder = folder, progress = function() end, warn = function(text) warn(text) end,
			done = function() table.insert(notes, "DONE") if box.trial then box.trial.stop() end end,
			note = function(text) table.insert(notes, text) end }
		box.trial = Yards.create(ctx, {})
		return { trial = box.trial, notes = notes, folder = folder }
	`, ++folderCount);
	for (const p of X.prop(place.find('Players'), 'NumPlayers') ? place.luau('return game.Players:GetPlayers()')[0].arr : []) p.$destroy ? p.$destroy() : place.luau('(...):Destroy()', p);
	const me = place.addPlayer({ name: 'Edda' });
	const you = { at: [150, 16.2, -266], yaw: 0, vy: 0 };
	const lua = (code, ...a) => place.luau(`local api, a, b, c = ... ${code}`, api, ...a);
	const level = () => place.luau('return require(game.ReplicatedStorage.Shared.World.Lake).level() or -99')[0];
	function stand() {
		const c = X.prop(me, 'Character');
		if (!c) return;
		const a = you.yaw * Math.PI / 180, cs = Math.cos(a), sn = Math.sin(a), root = c.$children.find((q) => q.$name === 'HumanoidRootPart');
		place.set(root, 'CFrame', new X.CFrame(you.at[0], you.at[1], you.at[2], cs, 0, sn, 0, 1, 0, -sn, 0, cs));
	}
	function run(seconds, each) { for (let t = 0; t < seconds - 1e-9; t += 0.05) { if (each && each(t) === false) return t; stand(); place.run(0.05); } return seconds; }
	const face = (x, z) => { you.yaw = Math.atan2(-(x - you.at[0]), -(z - you.at[2])) * 180 / Math.PI; };
	const state = () => lua('return api.trial.dev.state()')[0];
	const it = () => { const m = lua('return api.trial.dev.hunter().model()')[0]; if (!m) return null; const c = X.cframeOf(X.prop(m, 'PrimaryPart')); return { at: [c.X, c.Y, c.Z], state: lua('return api.trial.dev.hunter().state()')[0], does: attribute(m, 'Do'), hunts: attribute(m, 'Hunts'), model: m }; };
	const far = () => { const i = it(); return i ? Math.hypot(i.at[0] - you.at[0], i.at[2] - you.at[2]) : Infinity; };
	const prompt = (name) => X.partsOf(lua('return api.folder')[0]).filter((p) => p.$name === name).flatMap((p) => p.$children).find((q) => X.isA(q, 'ProximityPrompt'));
	const signal = (p, name) => place.fire(place.luau(`return (...).${name}`, p)[0], me);
	const notes = () => place.toJS(lua('return api.notes')[0]) || [];
	const taken = () => place.toJS(place.luau('return _G.taken')[0]) || [];
	/* To the floor of a mark, or into the water beside a point. */
	const on = (x, top, z) => { you.at = [x, top + FEET, z]; };
	const swim = (x, z) => { you.at = [x, level() - 0.24, z]; };
	/* On along these points over the ground, so many studs a second; `pace(t)` may change it. */
	function walk(points, pace, each) {
		let leg = 0, t = 0;
		while (leg < points.length && t < 200) {
			const dx = points[leg][0] - you.at[0], dz = points[leg][1] - you.at[2], d = Math.hypot(dx, dz), v = typeof pace === 'number' ? pace : pace(t);
			if (d < v * 0.05 + 0.2) { leg++; continue; }
			face(points[leg][0], points[leg][1]);
			you.at[0] += dx / d * v * 0.05; you.at[2] += dz / d * v * 0.05;
			if (each && each(t) === false) return t;
			run(0.05); t += 0.05;
		}
		return t;
	}
	const start = (seconds = 0.5) => { stand(); lua('api.trial.start()'); run(seconds); };
	const wake = () => lua('api.trial.dev.wake()');
	const put = (x, z) => lua('api.trial.dev.hunter().put(Vector3.new(a, 0, b))', x, z);
	const ready = () => run(20, () => !lua('return api.trial.dev.hunter() ~= nil')[0] || undefined);
	/* Who is there, for finding out what went wrong. */
	const dump = () => place.luau(`
		local out = {}
		for _, m in workspace:GetChildren() do
			if m:GetAttribute("EnemyId") then
				table.insert(out, m:GetAttribute("EnemyId") .. " " .. tostring(m:GetPivot().Position) .. " " .. tostring(m:GetAttribute("State")) .. (if m:GetAttribute("Thrash") then " in the water" else ""))
			end
		end
		for _, p in game.Players:GetPlayers() do
			local c = p.Character
			table.insert(out, p.Name .. " " .. tostring(c and c.HumanoidRootPart.Position) .. " health " .. tostring(c and c.Humanoid.Health))
		end
		return table.concat(out, " | ")
	`)[0];
	return { dump, api, me, you, lua, level, run, face, state, it, far, prompt, signal, notes, taken, on, swim, walk, start, wake, put, ready, stand };
}
const crouch = (w, on) => place.luau('local p, v = ... p:SetAttribute("Crouching", if v then true else nil)', w.me, on);
const cap = (v, n = 1) => v.map((q) => q.toFixed(n)).join(', ');

const scenes = {
	/* The first showing: one of the dead steps into the water, and it comes for him. */
	showing() {
		// (he waits for whoever climbs the dam to look at him: they turn their back on him for a while first)
		const w = yards(); w.on(150, 13.2, -267); w.face(182, -250); w.start();
		w.run(9); if (wire('splash').length) bad('he falls in while nobody looks at him');
		w.face(126, -284.5);
		let stepped = null, came = null, near = 0, lost = null;
		const raft = place.find('Workspace.Gameplay.Battleground.Decorations.Area2.Yards.Floats.Float43');
		w.run(12, (t) => {
			const i = w.it();
			if (stepped === null && wire('splash').length) stepped = t;
			if (i && i.state === 'show') near = Math.max(near, 1);
			if (came === null && w.notes().includes(num('Met'))) came = t;
			if (lost === null && attribute(raft, 'Lost')) lost = t;
		});
		if (lost === null || lost < came) bad(`his raft goes down at ${lost}`);
		const deck = raft.$children.find((p) => p.$name === 'Deck');
		const lies = X.cframeOf(deck).Y;
		if (lies > 4) bad(`the server's raft lies at ${lies.toFixed(1)}, not on the ground`);
		if (stepped === null) bad(`nobody stepped into the water: ${w.dump()}`);
		if (came === null) bad(`it did not come for him: ${w.state()}`);
		if (came !== null && (came < 2 || came > 9)) bad(`the first showing took ${came.toFixed(1)} s`);
		if (w.taken().length) bad('somebody dry was taken');
		return `he falls in after ${stepped && stepped.toFixed(1)} s, it has him after ${came && came.toFixed(1)}, his raft goes down after ${lost && lost.toFixed(1)}`;
	},
	/* In the water: how long until it has you, from how far; and dry again after a moment: nothing. */
	swim() {
		const out = [];
		for (const far of [120, 60, 30]) {
			const w = yards(); w.on(150, 13.2, -230); w.start(); w.run(3); w.wake();
			w.swim(30, -340); w.put(30 - far, -340); w.run(0.05);
			const d = w.far();
			const t = w.run(20, () => w.taken().length === 0);
			if (t >= 20) bad(`from ${far} studs it never came: ${w.state()}`);
			const lies = attribute(X.prop(w.me, 'Character'), 'LieAt');
			void lies;
			out.push(`${d.toFixed(0)} studs: ${t.toFixed(1)} s`);
		}
		// a second and a half in the water, a hundred studs from it, and out again
		const w = yards(); w.on(107, 13.2, -296.5); w.start(); w.run(3); w.wake(); w.put(0, -330);
		w.run(1); w.swim(103, -303); w.run(1.5); w.on(107, 13.2, -296.5); w.run(8);
		if (w.taken().length) bad('taken although out again after a second and a half');
		// where they stood last, dry
		w.swim(103, -303); w.run(12, () => w.taken().length === 0);
		const lies = attribute(X.prop(w.me, 'Character'), 'LieAt');
		if (!lies) bad('nobody says where the taken one lies'); else if (Math.hypot(lies.X - 107, lies.Z + 296.5) > 3 || Math.abs(lies.Y - 13.2) > 1) bad(`the taken one is to lie at ${cap(V(lies))}`);
		return out.join(', ');
	},
	/* On a raft: it comes, and strikes it; whoever falls has time to get out. */
	float() {
		const w = yards(); w.on(94.5, 13.2, -278); w.start(); w.run(2);
		const f = place.find(`${AREA}.Floats`).$children.find((c) => c.$name === 'Float' + (place.toJS(place.get(built.cfg, 'Floats')).findIndex((q) => q.x === 94.5) + 1));
		w.run(16); w.wake(); w.put(40, -330); w.on(94.5, L1 + 0.9, -287); w.run(0.1);
		let struck = null, after = 0;
		const t = w.run(9, () => { if (attribute(f, 'Struck')) { struck = true; return false; } if (attribute(f, 'Under')) return false; });
		if (t >= 9) bad('the raft bore somebody for nine seconds');
		w.swim(94.5, -287); after = w.run(6, () => w.taken().length === 0);
		if (struck && after < 2.4) bad(`struck, and taken ${after.toFixed(1)} s later: no time to climb`);
		// and with it far away the raft goes under by itself
		const v = yards(); v.on(94.5, 13.2, -278); v.start(); v.run(1); v.on(94.5, L1 + 0.9, -287); v.run(0.1);
		const alone = v.run(9, () => !attribute(f, 'Under'));
		if (Math.abs(alone - num('Float', 'Bears')) > 0.6) bad(`a raft bears ${alone.toFixed(1)} s`);
		return `${struck ? 'struck' : 'under'} after ${t.toFixed(1)} s, taken ${after.toFixed(1)} s after that; alone it goes under after ${alone.toFixed(1)}`;
	},
	/* At the wheel: the waves, the crouching, the time it takes; and then the water sinks and the dead come out of it. */
	wheel() {
		const w = yards(); w.start(); w.wake(); w.on(-153.4, 13.2, -355); w.run(6);
		const p = w.prompt('Sluice1');
		if (!p) { bad('no prompt at the first wheel'); return ''; }
		w.signal(p, 'PromptButtonHoldBegan');
		let washed = 0, warned = 0, ducked = 0, seen = 0;
		// first somebody who does not duck
		w.run(14, () => { const i = w.it(); if (i.does === 'Rear') warned = 1; const n = wire('wash').length; if (n > seen) { seen = n; washed++; return false; } });
		if (!warned || !washed) bad(`no wave in fourteen seconds at the wheel: ${w.state()}`);
		// then one who does
		const t = w.run(60, () => {
			const i = w.it();
			if (!i) return false;
			const down = i.does === 'Rear' || i.does === 'Wave';
			crouch(w, down); if (down) ducked++;
			return w.level() > L1 - 0.01;
		});
		crouch(w, null);
		if (t >= 60) bad(`the wheel is not turned after a minute: ${w.state()}, filled ${attribute(p, 'Filled')}`);
		if (wire('wash').length > seen) bad('a wave took somebody who crouched');
		w.run(11);
		if (Math.abs(w.level() - L2) > 0.01) bad(`the lake stands at ${w.level()}`);
		if (!w.notes().includes(num('Half'))) bad('nobody says that the water sinks');
		if (w.prompt('Sluice2') && !X.prop(w.prompt('Sluice2'), 'Enabled')) bad('the second wheel cannot be turned');
		if (w.taken().length) bad('somebody dry was taken');
		return `the first wave took them after the warning; ducking it takes ${t.toFixed(0)} s more, with ${wire('wave').length} waves`;
	},
	/* A barrel draws it off. */
	lure() {
		const w = yards(); w.start(); w.on(-150, 13.2, -346); w.wake(); w.run(4); w.put(-60, -360); w.run(0.2);
		const barrel = place.luau('return workspace.Gameplay.Battleground.Decorations.Area2.Yards.Things:FindFirstChild("Barrel1")')[0];
		let gone = null; const looks = (from) => (t) => { if (gone === null && !X.prop(barrel, 'Parent')) gone = from + t; };
		w.signal(w.prompt('Barrel1'), 'Triggered');
		w.run(1.2);
		const lured = w.it().state, land = [-146.6 + num('Barrel', 'Out'), -344.4];
		if (lured !== 'Lured') bad(`a barrel fell in, and it is in "${lured}"`);
		// somebody else swims by at a hundred studs' distance: it goes for them all the same
		w.run(5, looks(1.2));
		const i = w.it(), d = Math.hypot(i.at[0] - land[0], i.at[2] - land[1]);
		if (d > 20) bad(`it is ${d.toFixed(0)} studs from the barrel`);
		// it finds it, and has it under
		w.run(14, looks(6.2));
		if (gone === null) bad('the barrel floats for ever'); else if (gone > 9) bad(`it does not find the barrel: that goes down after ${gone.toFixed(1)} s by itself`);
		if (w.it().state === 'Lured') bad('it never tires of the barrel');
		return `it goes round it at ${d.toFixed(0)} studs, has it under after ${gone === null ? '-' : gone.toFixed(1)} s, then "${w.it().state}"`;
	},
	/* One of the dead is thrown in: it has him, and is away for a while. */
	feed() {
		const w = yards(); w.start(); w.on(150, 13.2, -230); w.run(3); w.wake(); w.put(40, -340); w.run(0.2);
		const id = w.lua('return api.trial.dev.feed()')[0];
		if (id === 'nobody') { bad('nobody could be thrown in'); return ''; }
		let had = null;
		const t = w.run(9, () => { const i = w.it(); if (i.state === 'Away') { had = true; return false; } });
		if (!had) bad(`it did not take him: ${w.state()}`);
		// now one can swim in peace
		w.swim(40, -300); const calm = w.run(25, () => w.taken().length === 0);
		if (calm < num('Drowned', 'Away') - 3) bad(`only ${calm.toFixed(1)} s of calm`);
		return `it has him after ${t.toFixed(1)} s; then ${calm.toFixed(1)} s of calm`;
	},
	/* The last of the water, and the run. `pace`: how fast they go. */
	run(name = 'one who runs', pace = (t) => (t % 9 < 6 ? 24 : 16), expect = 'out') {
		const w = yards(); w.start(); w.on(-150, 13.2, -346); w.run(6);
		w.lua('api.trial.dev.open(1)'); w.run(11); w.on(-172, 8.2, -657); w.run(2);
		w.lua('api.trial.dev.open(2)');
		const seen = []; let last = '';
		const watch = () => { const i = w.it(); const s = i ? i.state : 'gone'; if (s !== last) { seen.push(s); last = s; } };
		w.run(11, () => { watch(); });
		if (w.level() > 0.01) bad(`the lake is not out: ${w.level()}`);
		if (!w.notes().includes('DONE')) bad('the gate does not rise');
		if (wire('run').length !== 1) bad('nobody says RUN');
		w.run(3, watch);
		// the way over the ground, as the map has it
		const [way] = w.lua('local s = api.trial.dev.hunter().survey() return s.land:way(Vector3.new(-153, 2, -664), Vector3.new(153, 2, -722))');
		if (!way) { bad('the map of the ground has no way to the gate'); return ''; }
		const points = way.arr.map((p) => [p.X, p.Z]);
		w.on(-153, 2, -660);
		let nearest = Infinity, closest = '';
		const t = w.walk([...points, [153, -734], [153, -760]], pace, () => { watch(); w.you.at[1] = 2 + FEET; const i = w.it(); if (i && i.state === 'land') { const d = w.far(); if (d < nearest) { nearest = d; closest = cap([w.you.at[0], w.you.at[2]], 0); } } return w.taken().length === 0; });
		if (expect === 'out' && w.taken().length) bad(`${name}: taken after ${t.toFixed(0)} s at ${cap([w.you.at[0], w.you.at[2]], 0)}`);
		if (expect === 'taken' && !w.taken().length) bad(`${name}: got away (nearest ${nearest.toFixed(0)})`);
		if (expect === 'taken' || w.taken().length) return `${name}: taken after ${t.toFixed(0)} s, at ${cap([w.you.at[0], w.you.at[2]], 0)}`;
		w.run(1.2, watch);
		if (place.luau('return _G.gate')[0] > 0.01) bad(`${name}: the gate does not fall`);
		if (!w.notes().includes(num('Shut'))) bad('nobody says that the gate is down');
		w.run(6, watch);
		const i = w.it(); if (!i || i.does !== 'Bars') bad(`it is not at the bars: ${w.state()}`); else if (Math.hypot(i.at[0] - 153, i.at[2] + 721.5) > 3) bad(`it strikes at ${cap(i.at)}`);
		w.run(32, watch);
		if (w.it()) bad('it is still there half a minute later');
		if (place.luau('return _G.gate')[0] < 0.99) bad('the gate does not rise again');
		return `${name}: out after ${t.toFixed(0)} s, it was never nearer than ${nearest.toFixed(0)} (at ${closest}); it: ${seen.join(' ')}`;
	},
	slow() { return this.run('one who dawdles', () => 11, 'taken'); },
	/* Somebody has shut themselves up where it cannot come: it stands before them, and then it goes away. */
	hidden() {
		const w = yards(); w.start(); w.on(-150, 13.2, -346); w.run(6);
		w.lua('api.trial.dev.open(1)'); w.run(11); w.on(-172, 8.2, -657); w.run(2); w.lua('api.trial.dev.open(2)'); w.run(14);
		w.on(-110, 3.93, -690);
		let t = 0; const seen = []; let last = '', near = Infinity;
		w.run(40, () => { t += 0.05; const i = w.it(), s = i.state; if (s === 'land') near = Math.min(near, w.far()); if (s !== last) { seen.push(`${s}@${t.toFixed(0)}`); last = s; } return !(seen.length > 4); });
		if (!seen.some((s) => s.startsWith('home'))) bad(`it does not go away from one it cannot come to: ${seen.join(' ')}`);
		return `it comes as near as ${near.toFixed(0)}: ${seen.join(' ')}${w.taken().length ? ' (and it has them)' : ''}`;
	},
	/* It has had the only one there was, and they get up where they fell (one who tests does): it goes back, and they have a start again. */
	fed() {
		const w = yards(); w.start(); w.on(-150, 13.2, -346); w.run(6);
		w.lua('api.trial.dev.open(1)'); w.run(11); w.on(-172, 8.2, -657); w.run(2); w.lua('api.trial.dev.open(2)'); w.run(14);
		w.on(-132, 2, -690);
		let t = 0; const seen = []; let last = '';
		const watch = () => { const i = w.it(); const s = i ? i.state : 'gone'; if (s !== last) { seen.push(`${s}@${t.toFixed(0)}`); last = s; } };
		const until = (what, most) => { const from = t; while (t - from < most && !what()) { w.run(0.25); t += 0.25; watch(); } return what(); };
		if (!until(() => w.taken().length > 0, 40)) return bad(`it never came to one who stands on the ground: ${seen.join(" ")} ${w.state()}`) || "";
		const at = t;
		until(() => w.it().state === 'lie', 25);
		const back = t - at;
		if (w.it().state !== 'lie') bad(`it does not go back into its pool: ${seen.join(' ')}`);
		if (w.taken().length > 1) bad('it had them again before it was back');
		until(() => w.taken().length > 1, 40);
		const start = t - at - back;
		if (w.taken().length < 2) bad('it never comes again'); else if (start < 8) bad(`they have only ${start.toFixed(1)} s before it is there again`);
		return `back in its pool ${back.toFixed(1)} s after it had them, and at them again ${start.toFixed(1)} s later: ${seen.join(' ')}`;
	},
	walker() { return this.run('one who only walks', () => 16, 'either'); },
	/* Everything again in the same castle: the planks, the barrels, the floats, the lake. */
	again() {
		const w = yards(); w.start(); w.run(1);
		if (Math.abs(w.level() - L1) > 0.01) bad(`the lake stands at ${w.level()}`);
		const things = place.find(`${AREA}.Things`).$children.map((c) => c.$name);
		for (const name of ['Barrel1', 'ReadyPlank1', 'ReadyPlank2']) if (!things.includes(name)) bad(`${name} is gone for good`);
		return `the lake at ${w.level()}`;
	},
};

for (const name of Object.keys(scenes)) {
	if (only.length && !only.includes(name)) continue;
	const t = Date.now();
	try { const text = scenes[name](); console.log(`${name.padEnd(8)} ${text || ''}  (${((Date.now() - t) / 1000).toFixed(1)} s)`); } catch (e) { bad(`${name}: ${e.stack || e}`); }
}
console.log(wrong.length ? `${wrong.length} things are wrong` : `the Drowned Yards, played: all is well (${((Date.now() - began) / 1000).toFixed(0)} s)`);
process.exit(wrong.length ? 1 : 0);
