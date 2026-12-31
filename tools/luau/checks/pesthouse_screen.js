'use strict';
/*
	checks/pesthouse_screen.js - the Pest House as ONE PLAYER'S SCREEN shows it, without Studio: the whole real client is started in the house
	that tools/BuildPestHouse.luau builds, and what the server would say is said to it; in the last scenes it is given exactly what the whole
	real server said when it played them (pesthouse_tape.js).

		node tools/luau/checks/pesthouse_screen.js [scene ...]        exit code 1 when something is wrong
		scenes: compass clock prompts nurse linen shadow blankets dark arms        (none named: these, about a minute)
		        corridor ward gust caught sleeper last                              (played by the server; or `tapes`: all six)

	Controllers: FlameController, NurseController, LinenController; and what the shared ones do in this house: PromptController,
	LanternShadeController, GlintController, LanternController, ZombieAnimController, LightZoneController, CaughtController.
*/
const { eyes } = require('./pesthouse_eyes.js');

const wrong = [], bad = (text) => { wrong.push(text); console.log(`WRONG  ${String(text).slice(0, 900)}`); };
const E = eyes({ bad }), { place, X, V, num } = E, F = num('Floor'), FULL = num('Torch', 'Full');
const run = (seconds, each) => E.run(seconds, each), state = (name, ...keys) => place.get(E.state(name), ...keys);
const flat = (a, b) => Math.hypot(a[0] - b[0], a[a.length - 1] - b[b.length - 1]), deg = (r) => r * 180 / Math.PI;
const child = (thing, name) => thing && thing.$children.find((c) => c.$name === name), attribute = (thing, name) => X.attributesOf ? X.attributesOf(thing).get(name) : place.luau('local t, n = ... return t:GetAttribute(n)', thing, name)[0];
const cframe = (part) => X.cframeOf(part), at = (part) => V(cframe(part).Position);
/* They stand still, look, and the sticks in the hand are new. */
const begin = (where, yaw, pitch = 0) => { E.nurse(null); E.burns(false); E.torch(null); E.you.at = [where[0], F, where[1]]; E.you.yaw = yaw; E.you.pitch = pitch; run(1.2); };
/* How a flame leans: degrees from upright, and toward where (x, z). */
const lean = (part) => { const c = cframe(part); return { by: deg(Math.acos(Math.max(-1, Math.min(1, c.$11)))), to: [c.$01, c.$21] }; };
/* The flame of the own torch: from its foot to its tip. */
const torchLean = () => { const core = at(child(E.held, 'Core')), top = child(E.held, 'Flame4'), c = cframe(top), half = V(X.prop(top, 'Size'))[1] / 2, tip = [c.X + c.$01 * half, c.Y + c.$11 * half, c.Z + c.$21 * half], d = tip.map((v, i) => v - core[i]); return { by: deg(Math.atan2(Math.hypot(d[0], d[2]), d[1])), to: [d[0], d[2]], high: Math.hypot(...d) }; };
/* Degrees between two ways on the floor. */
const between = (a, b) => { const la = Math.hypot(...a), lb = Math.hypot(...b); return la < 1e-6 || lb < 1e-6 ? 180 : deg(Math.acos(Math.max(-1, Math.min(1, (a[0] * b[0] + a[1] * b[1]) / la / lb)))); };
const least = (list) => list.reduce((a, b) => Math.min(a, b), Infinity), most = (list) => list.reduce((a, b) => Math.max(a, b), -Infinity);
/* Everything that is drawn before their eyes is somewhere. */
function there(what) {
	for (const thing of [E.her, E.held]) for (const p of thing ? X.partsOf(thing) : []) if (!E.finite(cframe(p))) { bad(`${what}: ${p.$name} of ${thing.$name} is nowhere`); return false; }
	if (!E.finite(X.prop(E.camera, 'CFrame'))) { bad(`${what}: the eyes are nowhere`); return false; }
	return true;
}

const scenes = {
	/* Every flame leans away from her, as far as the rule says; when she is gone it stands. */
	compass() {
		const rule = (far) => num('Lean', 'Most') * Math.max(0, Math.min(1, (num('Lean', 'From') - far) / (num('Lean', 'From') - num('Lean', 'To')))), out = [];
		begin([-60, -103], 90); E.torch({}); run(1.5);
		const names = E.find('Candles').$children.filter((c) => { const f = child(c, 'Flame'); return f && Math.hypot(at(f)[0] + 60, at(f)[2] + 103) < 26 && place.luau('return (...):GetAttribute("Lit")', f)[0] === true; });
		if (names.length < 6) bad(`only ${names.length} candles burn round (-60, -103)`);
		const quiet = most(names.map((c) => lean(child(c, 'Flame')).by)), alone = torchLean().by;
		if (quiet > 5 || alone > 6) bad(`with nobody there a candle leans ${quiet.toFixed(1)} degrees, the torch ${alone.toFixed(1)}`);
		let jump = 0;
		for (const [far, side] of [[45, 0], [30, 0], [20, 0], [12.5, 0], [14, 90], [14, 180], [14, 270]]) {
			const a = side * Math.PI / 180, her = [-60 - far * Math.cos(a), -103 + far * Math.sin(a)];
			E.nurse(her, [-60, 0, -103]); let last = torchLean().by; run(1.3, () => { const now = torchLean().by; jump = Math.max(jump, Math.abs(now - last)); last = now; });
			const by = [], off = []; run(0.5, () => { const t = torchLean(), core = at(child(E.held, 'Core')); by.push(t.by); off.push(between(t.to, [core[0] - her[0], core[2] - her[1]])); });
			const core = at(child(E.held, 'Core')), want = rule(flat(core, her)), mean = by.reduce((x, y) => x + y) / by.length;
			if (Math.abs(mean - want) > 6) bad(`she is ${far} off (${side}): the torch leans ${mean.toFixed(0)} degrees, not ${want.toFixed(0)}`);
			if (want > 12 && most(off) > 24) bad(`she is ${far} off (${side}): the torch points ${most(off).toFixed(0)} degrees beside the way from her`);
			for (const c of names) { const f = child(c, 'Flame'), p = at(f), l = lean(f), w = rule(flat(p, her)); if (Math.abs(l.by - w) > 9) bad(`she is ${far} off (${side}): candle ${c.$name} leans ${l.by.toFixed(0)} degrees, not ${w.toFixed(0)}`); else if (w > 15 && between(l.to, [p[0] - her[0], p[2] - her[1]]) > 24) bad(`she is ${far} off (${side}): candle ${c.$name} points another way`); }
			if (side === 0) out.push(`${far} off: ${mean.toFixed(0)}`);
		}
		if (jump > 9) bad(`the flame of the torch jumps ${jump.toFixed(1)} degrees in one picture`);
		// (under the floor she is not there, whatever stands about)
		E.nurse([-60, -91], [-60, 0, -103], { hunts: 0 }); run(1.6);
		const up = most(names.map((c) => lean(child(c, 'Flame')).by)), own = torchLean().by; if (up > 5 || own > 6) bad(`she is gone, and a candle still leans ${up.toFixed(1)} degrees, the torch ${own.toFixed(1)}`);
		there('compass');
		return `${names.length} candles and the torch; ${out.join(', ')} degrees; most in one picture ${jump.toFixed(1)}`;
	},
	/* The torch burns down: its flame first, then its light, then it dips, then it is out; a run eats it. */
	clock() {
		const out = [];
		for (const [name, speed, seconds] of [['walking', 0, FULL], ['running', 24, FULL / num('Torch', 'RunRate')]]) {
			begin([speed ? 110 : -60, speed ? -50 : -103], 90); E.torch({ left: FULL }); run(0.8); E.burns(true);
			const light = child(child(E.held, 'Core'), 'TorchLight'), rows = []; let went = null;
			run(seconds + 1.5, (t) => {
				if (speed) E.you.at[0] -= speed / 60;
				const lit = place.luau('return (...):GetAttribute("TorchLit")', E.held)[0] === true;
				if (!lit && went === null) went = t;
				rows.push({ t, lit, range: X.prop(light, 'Range'), power: X.prop(light, 'Brightness'), on: X.prop(light, 'Enabled'), high: torchLean().high });
			});
			E.burns(false);
			if (went === null) { bad(`${name}: the torch does not go out`); continue; }
			if (Math.abs(went - seconds) > 0.9) bad(`${name}: it goes out after ${went.toFixed(1)} s, not ${seconds.toFixed(1)}`);
			const when = (share) => rows[Math.min(rows.length - 1, Math.round(went * share * 60))], first = when(0.05), half = when(0.5), late = when(0.9), end = rows[rows.length - 1];
			if (Math.abs(first.range - num('Torch', 'Range')) > 1.3 || Math.abs(half.range - first.range) > 0.8) bad(`${name}: its light reaches ${first.range.toFixed(1)}, half way ${half.range.toFixed(1)}`);
			if (late.range > num('Torch', 'Range') * 0.75) bad(`${name}: near its end the light still reaches ${late.range.toFixed(1)}`);
			if (!(half.high < first.high * 0.86 && late.high < half.high * 0.86)) bad(`${name}: the flame stands ${first.high.toFixed(2)}, ${half.high.toFixed(2)}, ${late.high.toFixed(2)} high`);
			if (end.on) bad(`${name}: it is out, and its light burns`);
			// (never more than two dips in one second: docs/systems/Fear.md)
			const dips = []; for (let i = 1; i < rows.length - 1; i++) if (rows[i].lit && rows[i].power < rows[i - 1].power && rows[i].power <= rows[i + 1].power && rows[i].power < num('Torch', 'Brightness') * 0.75) if (!dips.length || rows[i].t - dips[dips.length - 1] > 0.2) dips.push(rows[i].t);
			for (let i = 2; i < dips.length; i++) if (dips[i] - dips[i - 2] < 1) bad(`${name}: it dips three times within ${(dips[i] - dips[i - 2]).toFixed(2)} s`);
			if (dips.length < 1) bad(`${name}: it does not dip before it goes out`);
			out.push(`${name} ${went.toFixed(1)} s, light ${first.range.toFixed(0)} to ${late.range.toFixed(0)}, ${dips.length} dips`);
		}
		return out.join('; ');
	},
	/* An E stands only before somebody who can use it. */
	prompts() {
		begin([-60, -103], 90);
		const P = place.luau('return require(game:GetService("ReplicatedStorage").Config.PestHouse).Prompts')[0], made = {};
		const [make] = place.luau(`
			local Util = require(game:GetService("ServerScriptService").Server.World.Trial.Util)
			local folder = Instance.new("Folder")
			folder.Name = "Pest prompts"
			folder.Parent = workspace
			return function(name, words, needs, x, y, z)
				local p = Util.prompt(folder, Vector3.new(x, y, z), name, words[1], words[2], 0.6, 7)
				p:SetAttribute("Needs", needs)
				return p
			end`);
		// (all in one place before their eyes, and only one of them at a time is there at all)
		const kinds = { torch: 'Torch', any: 'Torch', fire: 'Candle', flame: 'Relight', none: 'Fire' };
		for (const [needs, words] of Object.entries(kinds)) made[needs] = place.call(make, `Try_${needs}`, place.get(P, words), needs === 'none' ? undefined : needs, E.you.at[0] - 3.4, F + 4.2, E.you.at[2])[0];
		Object.values(made).forEach((p) => place.set(p, 'Enabled', false));
		const cases = [['no torch', null, 'torch any none'], ['a new torch', { left: FULL }, 'flame none'], ['a low torch', { left: FULL * 0.4 }, 'any fire flame none'], ['a dead torch', { left: FULL, lit: false }, 'any fire none']];
		let asked = 0;
		for (const [name, torch, want] of cases) {
			E.torch(torch); run(0.3);
			for (const needs of Object.keys(kinds)) {
				place.set(made[needs], 'Enabled', true); run(0.35);
				const open = X.prop(made[needs], 'MaxActivationDistance') > 0, should = want.split(' ').includes(needs); asked++;
				if (open !== should) bad(`${name}: "${needs}" is ${open ? '' : 'not '}offered`);
				place.set(made[needs], 'Enabled', false); run(0.25);
			}
		}
		place.luau('workspace["Pest prompts"]:Destroy()');
		return `${asked} times asked, answered as Shared/World/TorchFlame says`;
	},
	/* She glides: no step, no bob; her head follows; the cloth trails and hangs; and she takes. */
	nurse() {
		begin([-60, -103], 90); E.torch({});
		E.nurse([-96, -103], [-60, 0, -103]); run(1.5);
		if (state('NurseController', 'stands') !== true || state('NurseController', 'sewn') !== 7) bad(`she is not drawn: ${state('NurseController', 'stands')}, ${state('NurseController', 'sewn')} pieces of cloth`);
		const part = (name) => child(E.her, name), rootAt = () => cframe(X.prop(E.her, 'PrimaryPart')), local = (p) => { const r = rootAt(), c = cframe(p), d = [c.X - r.X, c.Y - r.Y, c.Z - r.Z]; return [d[0] * r.$00 + d[1] * r.$10 + d[2] * r.$20, d[0] * r.$01 + d[1] * r.$11 + d[2] * r.$21, d[0] * r.$02 + d[1] * r.$12 + d[2] * r.$22]; };
		const cloth = ['GownFront', 'GownBack', 'GownRight', 'GownLeft', 'Apron', 'Gown', 'Veil', 'FaceVeil'].map(part).filter(Boolean); if (cloth.length < 8) bad(`only ${cloth.length} of 8 pieces of her cloth`);
		const body = ['Head', 'UpperTorso', 'LowerTorso', 'LeftHand', 'RightHand', 'LeftUpperLeg', 'RightUpperLeg'].map(part).filter(Boolean);
		// she stands: nothing of her moves more than a breath
		let was = cloth.map(local), stir = 0; run(2, () => { const now = cloth.map(local); now.forEach((p, i) => { stir = Math.max(stir, Math.hypot(...p.map((v, k) => v - was[i][k]))); }); was = now; });
		if (stir > 0.03) bad(`she stands, and her cloth moves ${stir.toFixed(3)} studs in one picture`);
		// she comes, 17 studs a second, from 36 to 14: her height does not change, her hem hangs back, nothing jumps
		let x = -96, bob = [], jump = 0, back = 0, wasBody = [...cloth, ...body].map(local);
		run(1.3, () => { x += 17 / 60; E.nurse([x, -103], [-60, 0, -103]); if (!there('she comes')) return false; const now = [...cloth, ...body].map(local); now.forEach((p, i) => { jump = Math.max(jump, Math.hypot(...p.map((v, k) => v - wasBody[i][k]))); }); wasBody = now; bob.push(at(part('LowerTorso'))[1]); back = Math.max(back, local(part('GownBack'))[2] - local(part('GownFront'))[2]); return true; });
		if (most(bob) - least(bob) > 0.25) bad(`she bobs ${(most(bob) - least(bob)).toFixed(2)} studs as she comes`);
		if (jump > 0.22) bad(`something of her jumps ${jump.toFixed(2)} studs in one picture`);
		const speed = state('NurseController', 'pose', 'speed'); if (speed < 14 || speed > 20) bad(`the screen thinks she goes ${speed.toFixed(1)} studs a second`);
		run(1.5, () => { E.nurse([x, -103], [-60, 0, -103]); }); const quiet = state('NurseController', 'pose', 'speed'); if (quiet > 0.5) bad(`she stands, and the screen thinks she goes ${quiet.toFixed(1)}`);
		// they go past her, 5 studs to the side: her face turns after them, no quicker than a neck
		let turn = 0, yaw = state('NurseController', 'pose', 'yaw'); const from = yaw;
		run(2, (t) => { E.you.at = [-60 - Math.min(1, t / 1.6) * 8, F, -98]; const now = state('NurseController', 'pose', 'yaw'); turn = Math.max(turn, Math.abs(now - yaw)); yaw = now; });
		if (Math.abs(yaw - from) < 12) bad(`they go round her, and her head turns only ${Math.abs(yaw - from).toFixed(0)} degrees`);
		if (turn > 6) bad(`her head jumps ${turn.toFixed(1)} degrees in one picture`);
		// and she takes them: both hands at the sides of the head
		E.you.at = [x + 3.4, F, -103]; run(0.4, () => { E.nurse([x, -103], E.you.at); }); E.nurse([x, -103], E.you.at, { takes: X.prop(E.me, 'UserId') });
		run(1, () => there('she takes'));
		const head = at(child(X.prop(E.me, 'Character'), 'Head')), far = ['LeftHand', 'RightHand'].map((n) => { const p = at(part(n)); return Math.hypot(...p.map((v, i) => v - head[i])); });
		if (most(far) > 1.9) bad(`her hands are ${far.map((v) => v.toFixed(2))} studs from the head she takes`);
		E.nurse(null); E.say(E.her, 'Takes', undefined); run(0.3);
		return `still: ${stir.toFixed(3)} studs a picture; coming: bobs ${(most(bob) - least(bob)).toFixed(2)}, the skirt ${back.toFixed(1)} deep; head turned ${Math.abs(yaw - from).toFixed(0)} degrees; hands ${far.map((v) => v.toFixed(1)).join(' and ')} from the head`;
	},
	/* The sheets give way to a shoulder and hang again; the wind lays them out and lets them go. */
	linen() {
		begin([-66, -148], -90); E.torch({}); run(2.5);
		if (state('LinenController', 'sheets') < 60) bad(`only ${state('LinenController', 'sheets')} hanging cloths are known`);
		let touched = 0, jump = 0; const hung = E.find('Rooms.linen').$children.filter((c) => c.$name === 'Rack').flatMap((r) => r.$children.filter((c) => c.$name === 'Sheet')).filter((s) => at(s)[2] > -146 && at(s)[2] < -142); let was = hung.map(at);
		run(3.2, (t) => { E.you.at = [-66 + t * 14, F, -145.6]; touched = Math.max(touched, state('LinenController', 'most')); const now = hung.map(at); now.forEach((p, i) => { jump = Math.max(jump, Math.hypot(...p.map((v, k) => v - was[i][k]))); }); was = now; });
		if (hung.length < 3) bad(`only ${hung.length} sheets hang along z -144`);
		if (touched < 5) bad(`they go along the sheets, and none swings more than ${touched.toFixed(1)} degrees`);
		if (jump > 0.8) bad(`a sheet jumps ${jump.toFixed(2)} studs in one picture`);
		E.you.at = [-20, F, -150]; run(9); const rest = state('LinenController', 'moving') ? state('LinenController', 'most') : 0; if (rest > 3) bad(`nine seconds later a sheet still swings ${rest.toFixed(1)} degrees`);
		E.say(E.house, 'Wind', E.now()); let blown = 0; run(2.5, () => { blown = Math.max(blown, state('LinenController', 'most')); there('the wind'); });
		if (blown < 20 || blown > 75) bad(`the wind lays them out ${blown.toFixed(0)} degrees`);
		run(14); const after = state('LinenController', 'most'); if (after > 8) bad(`the wind is over, and a sheet still swings ${after.toFixed(1)} degrees`);
		E.say(E.house, 'Wind', undefined);
		return `${hung.length} sheets along the way: ${touched.toFixed(0)} degrees by a shoulder, ${blown.toFixed(0)} by the wind, ${after.toFixed(1)} afterwards`;
	},
	/* Once in a life, beside whoever walks along a line of sheets: a shadow that is not theirs. */
	shadow() {
		begin([-66, -150], -90); E.torch({}); run(3.6);
		let x = -62, seen = 0, jump = 0, last = null, phases = [], stood = 0;
		const [parts] = place.luau('return workspace:FindFirstChild("TLK_Linen")');
		run(12, () => {
			const S = E.state('LinenController'), s = place.get(S, 'shadow'); if (x < -22 && seen < 90) x += 13 / 60; E.you.at = [x, F, -150];
			if (s) { const a = V(place.get(s, 'at')), phase = String(place.get(s, 'phase')); seen++; if (phases[phases.length - 1] !== phase) phases.push(phase); if (last) jump = Math.max(jump, Math.hypot(a[0] - last[0], a[2] - last[2])); if (last && Math.hypot(a[0] - last[0], a[2] - last[2]) < 0.01) stood++; last = a; for (const p of X.partsOf(parts)) if (!E.finite(cframe(p))) { bad('a piece of the shadow is nowhere'); return false; } }
			return true;
		});
		if (!seen) bad('no shadow comes on the sheets'); if (jump > 0.8) bad(`the shadow jumps ${jump.toFixed(2)} studs in one picture`);
		if (state('LinenController', 'shadow')) bad('the shadow does not go'); if (state('LinenController', 'shown') !== true) bad('the screen does not remember that it has shown it');
		const left = X.partsOf(parts).length; if (left) bad(`${left} pieces of the shadow are left`);
		// (a second time: never)
		let again = false; x = -62; run(7, () => { x += 13 / 60; E.you.at = [Math.min(x, -20), F, -150]; if (state('LinenController', 'shadow')) again = true; }); if (again) bad('it comes a second time');
		return `${(seen / 60).toFixed(1)} s on the cloth (${phases.join(', ')}), ${jump.toFixed(2)} studs a picture at most, gone, and it does not come again`;
	},
	/* Who lies with open eyes draws the blanket over the head, and breathes under it. */
	blankets() {
		begin([-126, -184], 0); E.torch({}); run(0.5);
		const heads = E.find('Hiding').$children.filter((c) => c.$name.startsWith('Head')); if (heads.length !== 4) bad(`${heads.length} heads lie with open eyes`);
		const over = (h) => child(h, 'Over'), to = (h) => V(place.luau('return (...):GetAttribute("To").Position', over(h))[0]), from = heads.map((h) => at(over(h)));
		heads.forEach((h) => E.say(h, 'Drawn', E.now())); let was = heads.map((h) => at(over(h))), jump = 0;
		run(num('Linen', 'Draw') + 0.3, () => { const now = heads.map((h) => at(over(h))); now.forEach((p, i) => { jump = Math.max(jump, Math.hypot(...p.map((v, k) => v - was[i][k]))); }); was = now; });
		heads.forEach((h, i) => { const off = Math.hypot(...at(over(h)).map((v, k) => v - to(h)[k])); if (off > 0.12) bad(`the blanket of ${h.$name} lies ${off.toFixed(2)} studs beside its place`); if (Math.hypot(...from[i].map((v, k) => v - to(h)[k])) < 1) bad(`the blanket of ${h.$name} had no way to go`); });
		if (jump > 0.09) bad(`a blanket jumps ${jump.toFixed(2)} studs in one picture`);
		const near = at(over(heads[1])), high = []; run(5, () => { high.push(at(over(heads[1]))[1] - near[1]); }); const breath = most(high) - least(high); if (breath < 0.03 || breath > 0.2) bad(`under the blanket somebody breathes ${breath.toFixed(2)} studs`);
		return `four drawn, ${jump.toFixed(3)} studs a picture, breathing ${breath.toFixed(2)}`;
	},
	/* The dark places: the own hand is not white beside the torch, a friend's torch is a point far off, the lantern has nothing to say. */
	dark() {
		begin([-60, -103], 90);
		// (Roblox gives every body its colours; the figure of the offline Studio has none)
		const [hand] = place.luau('local b = Instance.new("BodyColors") b.LeftArmColor3 = Color3.fromRGB(226, 178, 142) b.Parent = ... return b', X.prop(E.me, 'Character')), colour = () => place.luau('local c = (...).LeftArmColor3 return c.R + c.G + c.B', hand)[0]; run(0.4); const plain = colour();
		E.torch({}); run(1.2); const beside = colour(); E.flame(false); run(1.2); const out = colour();
		if (!(beside < plain * 0.6)) bad(`beside the burning torch the own hand is ${(beside / plain).toFixed(2)} of its colour`); if (Math.abs(out - plain) > 0.02) bad('the torch is out, and the hand keeps the shade');
		E.flame(true, FULL); E.you.at = [0, F, -98]; run(1.2); if (Math.abs(colour() - plain) > 0.02) bad('in the washing room, where the hearth burns, the hand is shaded');
		// a friend at the other end of the corridor, with a torch
		E.you.at = [-26, F, -103]; const friend = place.addPlayer({ name: 'Edda', userId: 77 }); run(0.5);
		place.luau(`
			local p, x, y, z = ...
			p.Character:PivotTo(CFrame.new(x, y, z))
			local T = require(game:GetService("ServerScriptService").Server.World.TorchService)
			T.give(p) T.light(p)`, friend, -100, F + 3, -103);
		// (nothing offline carries a friend's hand and what it holds)
		const bones = () => place.solveJoints(X.prop(X.prop(friend, 'Character'), 'PrimaryPart')); place.world.steppers.push(bones);
		run(3); const core = place.luau('return (...).Character.HeldTorch.Core', friend)[0], shows = () => place.luau(`
			-- (a point hangs on the line to what shines, nearer: Shared/Nearer)
			local eye = workspace.CurrentCamera.CFrame.Position
			for _, g in workspace.TLK_Glints:GetChildren() do
				if g:IsA("BillboardGui") and g.Enabled and g.Adornee and (g.Adornee.Position - eye).Unit:Angle(((...).Position - eye).Unit) < 0.012 then return true end
			end
			return false`, core)[0];
		const lit = shows(); if (lit !== true) bad("the friend's torch 74 studs off is not shown as a point");
		const light = child(core, 'TorchLight'), share = X.prop(light, 'Brightness') / num('Torch', 'Brightness'); if (share > 0.8) bad(`the friend's torch gives ${share.toFixed(2)} of its light on this screen`); if (X.prop(light, 'Shadows')) bad("the friend's torch casts shadows on this screen");
		place.luau('require(game:GetService("ServerScriptService").Server.World.TorchService).snuff(...)', friend); run(1.5); if (shows() === true) bad("the friend's torch is out, and its point still shines");
		// and whose flame leans, when she is beside the friend
		place.luau('require(game:GetService("ServerScriptService").Server.World.TorchService).light(...)', friend); E.you.at = [-46, F, -103]; E.nurse([-86, -103], [-100, 0, -103]); run(1.5);
		const own = torchLean(), his = child(X.prop(friend, 'Character').$children.find((c) => c.$name === 'HeldTorch'), 'Flame4'), l = lean(his); if (l.by < 40 || l.to[0] > 0) bad(`she stands beside the friend, and that torch leans ${l.by.toFixed(0)} degrees the wrong way`); if (own.to[0] < 0 || Math.abs(own.by - num('Lean', 'Most') * 20 / 48) > 8) bad(`she is 40 studs off on the other side, and the own torch leans ${own.by.toFixed(0)}`);
		E.nurse(null); place.world.steppers.splice(place.world.steppers.indexOf(bones), 1); place.removePlayer(friend); run(0.5);
		return `the hand ${(beside / plain).toFixed(2)} beside the flame; a friend's torch is a point at 74 studs, gives ${share.toFixed(2)} of its light, and leans the other way (${l.by.toFixed(0)}, the own ${own.by.toFixed(0)})`;
	},
	/* A sleeper in a ring of light: his arms before his face, and there they stay; out of it they sink. */
	arms() {
		begin([-126, -150], 0); E.torch({});
		const [m] = place.luau(`
			local m = game:GetService("ReplicatedStorage").TLK_Bodies.dead_villager:Clone()
			m.Name = "dead_try"
			m:SetAttribute("Unit", "undead_shambler") m:SetAttribute("Type", "undead_shambler") m:SetAttribute("State", "Idle") m:SetAttribute("Seq", 0) m:SetAttribute("Move", 0)
			m.PrimaryPart.Anchored = true
			m:PivotTo(CFrame.lookAt(Vector3.new(-126, ${F} + 3, -158), Vector3.new(-126, ${F} + 3, -150)))
			m.Parent = workspace
			game:GetService("CollectionService"):AddTag(m, "TLK_Undead")
			return m`);
		run(1); const far = () => { const h = at(child(m, 'Head')); return ['LeftHand', 'RightHand'].map((n) => { const p = at(child(m, n)); return { off: Math.hypot(...p.map((v, i) => v - h[i])), up: p[1] - h[1] }; }); };
		const hang = far(); E.say(m, 'Guard', 'face'); run(0.6); const up = far(); let away = 0; run(3, (t) => { if (t > 1 && t < 1.02) { E.say(m, 'Seq', 1); } away = Math.max(away, ...far().map((h) => h.off)); });
		if (up.some((h) => h.off > 2.1 || h.up < -1.1)) bad(`in the light his hands are ${up.map((h) => `${h.off.toFixed(1)} off, ${h.up.toFixed(1)} up`).join('; ')}`); if (away > 2.3) bad(`he stands in the light, and his arms go ${away.toFixed(1)} from his face`);
		if (hang.some((h) => h.up > -1.5)) bad('before the light came his arms were up already');
		E.say(m, 'Guard', undefined); run(1.2); const down = far(); if (down.some((h) => h.up > -1.5)) bad(`the light is gone, and his hands are still ${down.map((h) => h.up.toFixed(1))} over his head`);
		place.luau('(...):Destroy()', m); run(0.3);
		return `hands ${up.map((h) => h.off.toFixed(1)).join(' and ')} from the face, held for three seconds; else ${hang.map((h) => (-h.up).toFixed(1)).join(' and ')} under it`;
	},
};

/* What the server really said, seen by this screen: nothing is nowhere, nothing jumps, no line of an error; and what each scene is about. */
const tapes = {
	corridor: { from: 14, to: 'corner', ask: (r, m) => {
		const stands = r.rows.filter((q) => q.t > m.stands && q.t < m.step && q.her), go = r.rows.filter((q) => q.t > m.step && q.t < m.on && q.her); if (!stands.length || !go.length) return bad('corridor: she is not seen');
		const off = stands.map((q) => q.far), first = go[0].her[0], last = go[go.length - 1].her[0]; if (least(off) < 17 || most(off) > 24) bad(`corridor: she stands ${least(off).toFixed(1)} to ${most(off).toFixed(1)} off`); if (first - last < 2) bad(`corridor: they go a step forward, she goes back ${(first - last).toFixed(1)}`);
		const by = most(stands.filter((q) => q.torch !== null).map((q) => q.torch)); if (by < 28) bad(`corridor: she stands 20 off, and the flame leans only ${by.toFixed(0)} degrees`); return `she stands ${off[0].toFixed(1)} off, goes back ${(first - last).toFixed(1)}, the flame leans ${by.toFixed(0)}`;
	} },
	ward: { from: 'fire', to: 'end', ask: () => { const n = state('LinenController', 'blankets'); if (n < 4) bad(`ward: ${n} blankets are drawn`); return `${n} blankets drawn`; } },
	gust: { from: 'fire', to: 'end', ask: (r, m) => {
		const dark = r.rows.filter((q) => q.t > m.wind + 1 && q.t < m.star - 0.5); if (!dark.length || dark.some((q) => q.lit)) bad('gust: the torch burns on in the wind'); const lit = r.rows.filter((q) => q.t > m.lit + 0.5); if (!lit.length || !lit.every((q) => q.lit)) bad('gust: at the star the torch does not catch'); return `${(m.star - m.wind).toFixed(1)} s in the dark`;
	} },
	/* She has them: from then on the picture is hers (Controllers/CaughtController). Her face is in the middle of it, comes nearer and nearer, and nothing of their own is before it. */
	caught: { from: 'out', to: 'end', ask: (r, m) => {
		const near = least(r.rows.filter((q) => q.her && q.t <= m.caught + 0.1).map((q) => q.far)); if (near > 4.5) bad(`caught: she takes them from ${near.toFixed(1)} studs`);
		const seen = r.rows.filter((q) => q.face), turned = seen.filter((q) => q.t > seen[0].t + 0.35); if (!turned.length) return bad('caught: the picture never turns to her face');
		const side = most(turned.map((q) => q.face.side)), ends = turned[turned.length - 1].face.off, first = turned[0].face.off; if (side > 14) bad(`caught: her face is ${side.toFixed(0)} degrees beside the middle`); if (ends > 2.4 || first < ends) bad(`caught: her face comes from ${first.toFixed(1)} to ${ends.toFixed(1)} studs`);
		if (turned.some((q) => !q.face.bare)) bad('caught: their own torch stands before her face'); if (seen[0].t > m.caught + 0.25) bad('caught: the picture turns to her too late');
		return `out ${(m.caught - m.out).toFixed(1)} s, she is ${near.toFixed(1)} off when she has them; her face comes from ${first.toFixed(1)} to ${ends.toFixed(1)} studs, at most ${side.toFixed(0)} degrees beside the middle`;
	} },
	sleeper: { from: 'out', to: 'end', ask: (r, m) => `up ${(m.up - m.out).toFixed(1)} s after the flame died` },
	last: { from: 'fire', to: 'end', ask: () => {
		const [far] = place.luau('return game:GetService("Lighting").FogEnd'); if (far < 100) bad(`last: the door is open, and one sees ${far.toFixed(0)} studs far`); const lamps = E.find('Lamps').$children.filter((l) => place.luau('local l = ... return l:GetAttribute("Lit") == true or (l:FindFirstChild("Flame") and l.Flame:GetAttribute("Lit") == true)', l)[0] === true).length; if (lamps < 4) bad(`last: ${lamps} of 4 lamps burn over the door`); return `${lamps} lamps burn; one sees ${far.toFixed(0)} studs far`;
	} },
};
function played(name) {
	const { show } = require('./pesthouse_film.js'), rows = []; let last = null, jump = 0, told, held, since = 0; const T = tapes[name];
	const { tape } = show(name, { E, bad, from: T.from, to: T.to, each: (t, f) => {
		const her = E.her && at(X.prop(E.her, 'PrimaryPart')), about = her && her[1] > -10 && place.luau('return ((...):GetAttribute("Hunts") or 0) > 0', E.her)[0], eye = E.you.at, lit = !!(E.held && f.torch && f.torch[0]);
		if (!there(name)) return false; if (E.held !== held) { held = E.held; since = 0; } since++; // (a new stick is put into a hand that is not drawn yet)
		const lies = lit && E.left === told && since > 4 ? torchLean().by : null; told = E.left; // (a word of the server's about the torch stands it upright till the next picture is drawn)
		if (lies !== null && last !== null) jump = Math.max(jump, Math.abs(lies - last)); last = lies;
		let face = null; if (her && String(X.prop(E.camera, 'CameraType').Name) === 'Scriptable') {
			const c = X.prop(E.camera, 'CFrame'), to = at(child(E.her, 'Head')).map((v, i) => v - [c.X, c.Y, c.Z][i]), off = Math.hypot(...to), stick = E.held && child(E.held, 'Stick');
			if (!E.finite(c)) bad(`${name}: the picture is nowhere`); face = { off, side: Math.acos(Math.min(1, -(to[0] * c.$02 + to[1] * c.$12 + to[2] * c.$22) / off)) * 180 / Math.PI, bare: !stick || X.prop(stick, 'LocalTransparencyModifier') >= 0.99 };
		}
		rows.push({ t, her: about ? her : null, far: her ? flat(her, eye) : Infinity, lit, torch: lies, face }); return true;
	} });
	if (jump > 16) bad(`${name}: the flame jumps ${jump.toFixed(0)} degrees in one picture`); if (!rows.length) bad(`${name}: nothing was shown`);
	return `${rows.length} pictures; ${T.ask({ rows }, tape.marks)}`;
}

const asked = process.argv.slice(2), names = asked.includes('tapes') ? Object.keys(tapes) : asked.length ? asked : Object.keys(scenes);
for (const name of names) {
	const from = Date.now(); let said;
	try { said = scenes[name] ? scenes[name]() : tapes[name] ? played(name) : bad(`there is no scene ${name}`); } catch (e) { bad(`${name}: ${e && e.stack || e}`); }
	console.log(`${name.padEnd(9)} ${said || ''}  (${((Date.now() - from) / 1000).toFixed(1)} s)`);
}
console.log(wrong.length ? `${wrong.length} things are wrong` : 'the screen shows the house as it should');
process.exitCode = Math.min(wrong.length, 250);
