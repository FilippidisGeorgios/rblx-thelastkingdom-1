'use strict';
/*
	checks/huntsman_screen.js - the Huntsman as ONE PLAYER'S SCREEN shows him (Client/Controllers/HuntsmanController), without Studio.

		node tools/luau/checks/huntsman_screen.js                       about 25 seconds; exit code 1 when something is wrong
		node tools/luau/checks/huntsman_screen.js film <folder> [still ...]      a strip of each of his stills, from the player's eyes
		node tools/luau/checks/huntsman_screen.js story <folder>                 half a minute with him: they look, turn away, look again

	A server is played beside the real client: it walks him while nobody looks, hears of every look 90 thousandths of a second late, and
	its word comes back as late. Asked of every picture: while he is before their eyes, does anything of him move?
*/
const path = require('node:path');
const { theatre } = require('../theatre.js');
const X = require('../roblox.js');
const V = (v) => [v.X, v.Y, v.Z];
const wrong = [], bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };

const T = theatre({ area: 'wood' }), { place, you } = T;
const [[him, config]] = [place.luau(`
	local m = game:GetService("ReplicatedStorage").TLK_Bodies.dead_huntsman:Clone()
	m:SetAttribute("Hunter", true)
	m:SetAttribute("Unit", "the_huntsman")
	m:SetAttribute("State", "Idle")
	m:SetAttribute("Seq", 0)
	m:SetAttribute("Move", 0)
	m:SetAttribute("Pose", "post")
	m:SetAttribute("Prey", game:GetService("Players").LocalPlayer.UserId)
	for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Name == "EyeGlow" then p:SetAttribute("Glint", "eyes") p:SetAttribute("GlintFar", 42) game:GetService("CollectionService"):AddTag(p, "TLK_Glint") end end
	m.PrimaryPart.Anchored = true
	m.Parent = workspace
	game:GetService("CollectionService"):AddTag(m, "TLK_Undead")
	return m, require(game:GetService("ReplicatedStorage").Shared.Config).get("Forest").Huntsman
`)];
const root = X.prop(him, 'PrimaryPart'), [Screen] = place.luau('return require(game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers.HuntsmanController)');
const attribute = (name, value) => place.luau('local m, n, v = ... m:SetAttribute(n, v)', him, name, value);
const floor = (x, z, near = 6) => { const r = place.world.hooks.raycast(new X.Vector3(x, near + 24, z), new X.Vector3(0, -60, 0)); return r === undefined ? near : V(r.Position)[1]; };
// how high his root stands over the ground
const ABOVE = place.luau(`local m = ... local lowest = math.huge
	for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Name:find("Foot") then lowest = math.min(lowest, p.Position.Y - p.Size.Y / 2) end end
	return m.PrimaryPart.Position.Y - lowest`, him)[0];
const state = () => place.toJS(place.call(place.get(Screen, 'state'))[0]);
const drawn = () => { const c = X.cframeOf(root); return [c.X, c.Y, c.Z, -c.$02, -c.$22]; };
const joints = place.luau('local list = {} for _, d in (...):GetDescendants() do if d:IsA("Motor6D") or d.ClassName == "AnimationConstraint" then table.insert(list, d) end end return list', him)[0];
const shape = () => place.luau(`local s = 0 local n = 1 for _, j in ... do local x, y, z = j.Transform:ToEulerAnglesXYZ() s += (x + y * 3 + z * 7) * n n += 1 end return s`, joints)[0];
const put = (x, z, look) => { const y = floor(x, z) + ABOVE, a = Math.atan2(-look[0], -look[1]); place.set(root, 'CFrame', new X.CFrame(x, y, z, Math.cos(a), 0, Math.sin(a), 0, 1, 0, -Math.sin(a), 0, Math.cos(a))); };
/* Is he truly before their eyes: inside the picture, and is there a free line to his head, his chest or a shoulder? */
function visible() {
	const at = drawn(), dx = at[0] - you.at[0], dz = at[2] - you.at[1], far = Math.hypot(dx, dz); if (far > 42) return false;
	const face = [-Math.sin(you.yaw), -Math.cos(you.yaw)], side = Math.abs(Math.atan2(face[0] * dz - face[1] * dx, face[0] * dx + face[1] * dz)) * 180 / Math.PI;
	if (side > 40) return false;
	const eye = [you.at[0], you.y + you.tall, you.at[1]], right = [-at[4], at[3]];
	return [[at[0], at[1] + 2.6, at[2]], [at[0], at[1], at[2]], [at[0] + right[0], at[1] + 1.1, at[2] + right[1]], [at[0] - right[0], at[1] + 1.1, at[2] - right[1]]].some((p) => { const d = p.map((v, i) => v - eye[i]); return place.world.hooks.raycast(new X.Vector3(...eye), new X.Vector3(...d)) === undefined; });
}

/* The server beside it. */
function server(start) {
	const s = { at: start.slice(), clock: 0, sent: 0, lines: [], looks: [], still: 'post', frozen: false, gutter: 0, speed: 8.5, hold: false };
	const LATE = 0.09, see = { reach: 42, half: 62 };
	s.step = (dt) => {
		s.clock += dt;
		s.looks.push([s.clock, you.at.slice(), you.yaw]);
		while (s.looks.length > 1 && s.looks[1][0] <= s.clock - LATE) s.looks.shift();
		if (s.clock - s.sent >= 0.1) { // ten times a second it thinks, and says what is so
			s.sent += 0.1;
			const [, at, yaw] = s.looks[0], dx = s.at[0] - at[0], dz = s.at[1] - at[1], far = Math.hypot(dx, dz), face = [-Math.sin(yaw), -Math.cos(yaw)], side = Math.abs(Math.atan2(face[0] * dz - face[1] * dx, face[0] * dx + face[1] * dz)) * 180 / Math.PI;
			const watched = far <= see.reach && side - Math.atan2(1.8, far) * 180 / Math.PI <= see.half;
			const dark = s.darkTill && s.clock < s.darkTill;
			s.frozen = watched && !dark;
			if (!s.frozen && !s.hold && far > 4) { s.at[0] -= dx / far * s.speed * 0.1; s.at[1] -= dz / far * s.speed * 0.1; }
			if (!watched && s.next) s.still = s.next(far);
			s.lines.push([s.clock + LATE, s.at.slice(), [-dx / far, -dz / far], s.frozen, s.still, s.gutter]);
		}
		while (s.lines.length && s.lines[0][0] <= s.clock) { const [, at, look, frozen, still, gutter] = s.lines.shift(); put(at[0], at[1], look); attribute('Frozen', frozen ? true : undefined); attribute('Pose', still); if (gutter) attribute('Gutter', gutter); }
	};
	return s;
}
const step = (s) => { s.step(1 / 60); T.step(); };

/* What is heard of him, and what the picture does: [seconds, name, share]. */
const SOUNDS = place.luau(`
	local list = {}
	local Shared = game:GetService("ReplicatedStorage").Shared
	local C = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers
	local Voice, Fright, View = require(Shared.Fear.Voice), require(C.FrightController), require(C.ViewController)
	local say, silence, jolt = Voice.say, Fright.silence, View.jolt
	Voice.say = function(name, ...) table.insert(list, { os.clock(), name }) return say(name, ...) end
	Fright.silence = function(s) table.insert(list, { os.clock(), "silence", s }) return silence(s) end
	View.jolt = function(pitch, ...) table.insert(list, { os.clock(), "jolt", pitch }) return jolt(pitch, ...) end
	return list
`)[0];
const heard = () => { const list = place.toJS(SOUNDS); return Array.isArray(list) ? list : Object.values(list); };

if (process.argv[2] === 'film') film(process.argv[3], process.argv.slice(4)); else if (process.argv[2] === 'story') story(process.argv[3]); else check();

function check() {
	const began = Date.now(), stills = place.toJS(place.get(config, 'Stills')).map((r) => r.name).filter((n) => n !== 'peek');
	let seen = 0, slid = 0, bent = 0, late = 0, most = 0, looks = 0, cuts = 0, i = 0;
	// they stand in the wood, turn their back on him and come round again, now slowly, now in a snap
	for (const [at, start] of [[[-60, -1300], [-60, -1346]], [[96, -1300], [60, -1316]], [[-20, -1400], [10, -1372]]]) {
		you.at = at.slice(); you.y = 3; T.face(0);
		const s = server(start); s.next = () => stills[Math.floor(i / 97) % stills.length];
		s.hold = true; for (let t = 0; t < 1.3; t += 1 / 60) step(s); // (he is born far from everybody: nobody sees the first second)
		s.hold = false;
		let last = null;
		for (let t = 0; t < 14; t += 1 / 60, i++) {
			if (Math.abs(t % 2) < 1 / 120 && t > 0.5) { looks++; const back = Math.round(t / 2) % 2 === 0, to = [s.at[0], you.y + 4.6, s.at[1]]; T.face(to, 0); const y = you.yaw; you.yaw = y + (back ? 0 : Math.PI); T.face(back ? to : -(y + Math.PI) * 180 / Math.PI, 0.25); }
			step(s);
			const v = visible(), now = { at: drawn(), shape: shape(), still: state().pose };
			if (v && last && last.v) {
				seen++;
				const moved = Math.hypot(now.at[0] - last.at[0], now.at[2] - last.at[2]), turned = Math.abs(now.at[3] - last.at[3]) + Math.abs(now.at[4] - last.at[4]);
				if (moved > 1e-3 || turned > 1e-3) { slid++; if (slid < 4) bad(`he slid ${moved.toFixed(2)} studs before their eyes at ${t.toFixed(2)} s`); }
				if (Math.abs(now.shape - last.shape) > 1e-4) { bent++; if (bent < 4) bad(`he stirred before their eyes at ${t.toFixed(2)} s (${last.still} -> ${now.still})`); }
				if (s.frozen) { const off = Math.hypot(now.at[0] - s.at[0], now.at[2] - s.at[1]); most = Math.max(most, off); if (off > 2.5) late++; }
			}
			if (v && last && !last.v) cuts++;
			last = { ...now, v };
		}
		if (state().him === undefined) bad('the controller has not found him');
	}
	if (seen < 300) bad(`he was seen in only ${seen} pictures`);
	if (late) bad(`${late} pictures show him more than 2.5 studs from where the server has him`);
	console.log(`${looks} turns, found ${cuts} times, ${seen} pictures of him: slid in ${slid}, stirred in ${bent}; at most ${most.toFixed(1)} studs from where the server had him`);

	// the lanterns gutter while they stare: he is gone, and then nearer, in another still
	{
		you.at = [-60, -1300]; you.y = 3; T.face([-60, 7, -1330]);
		const s = server([-60, -1322]); s.next = () => 'tilt'; for (let t = 0; t < 1.5; t += 1 / 60) step(s);
		const a = state(), d0 = Math.hypot(drawn()[0] - you.at[0], drawn()[2] - you.at[1]);
		s.gutter = 1; s.darkTill = s.clock + 0.75; s.still = 'low'; s.speed = 9; s.next = null;
		let gone = 0; for (let t = 0; t < 1.4; t += 1 / 60) { step(s); if (state().hidden) gone++; }
		const b = state(), d1 = Math.hypot(drawn()[0] - you.at[0], drawn()[2] - you.at[1]);
		if (gone < 40) bad(`while the lanterns were out he was gone for only ${gone} pictures`);
		if (b.hidden || b.pose !== 'low' || d0 - d1 < 4) bad(`after the dark: ${d0.toFixed(1)} -> ${d1.toFixed(1)} studs, ${a.pose} -> ${b.pose}, hidden ${b.hidden}`);
		console.log(`the lanterns gutter: gone for ${(gone / 60).toFixed(2)} s, then ${d0.toFixed(1)} -> ${d1.toFixed(1)} studs, ${a.pose} -> ${b.pose}`);
	}
	// he is found nearer: far off a silence, near a cry; not again before six seconds; while the horn's silence lasts, softer
	{
		const s = server([-60, -1334]); s.hold = true; s.next = (far) => (far < 12 ? 'reach' : 'post');
		const turn = (z, wait = 1) => { T.face(180); s.at = [-60, z]; for (let t = 0; t < wait; t += 1 / 60) step(s); const n = heard().length; T.face([-60, 7, -1330]); for (let t = 0; t < 0.4; t += 1 / 60) step(s); return heard().slice(n).map((h) => h[1] + (h[1] === 'jolt' ? h[2] : '')).join(' '); };
		you.at = [-60, -1300]; you.y = 3;
		const said = [turn(-1334, 22), turn(-1333), turn(-1327), turn(-1310, 7), turn(-1306), turn(-1305, 7), turn(-1330)];
		place.luau('require(game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers.FrightController).silence(8)');
		said.push(turn(-1310, 6));
		const want = ['silence', '', 'silence', 'Cry Iron Blow jolt1.6', '', '', '', 'CrySoft jolt0.6'];
		said.forEach((q, k) => { if (q !== want[k]) bad(`found at ${[34, 33, 27, 10, 6, 5, 30, 10][k]} studs: "${q}", not "${want[k]}"`); });
		console.log(`found nearer: ${said.map((q) => q || '-').join(' | ')}`);
	}
	// he has somebody: he moves again
	{
		attribute('State', 'Windup'); attribute('Seq', 1); T.step(); T.step();
		if (state().at) bad('he has somebody and still stands like a statue');
		attribute('State', 'Idle'); attribute('Seq', 2); for (let t = 0; t < 0.6; t += 1 / 60) T.step();
		if (!state().at) bad('he has nobody any more, and does not stand');
	}
	for (const [, kind, text] of T.heard) if (kind === 'error') bad(text);
	console.log(wrong.length ? `${wrong.length} wrong` : `the Huntsman on the screen: all is well (${((Date.now() - began) / 1000).toFixed(0)} s)`);
	process.exit(wrong.length ? 1 : 0);
}

/* Half a minute with him, as they see it: every glance is a picture or two, and what is heard at it is printed. */
function story(folder) {
	const pictures = [], said = [], from = [-60, -1300]; you.at = from.slice(); you.y = 3; T.face(0);
	const s = server([-52, -1338]), rows = place.toJS(place.get(config, 'Stills')).filter((r) => !r.trunk && !r.away); let k = 1, last = '';
	s.speed = 5; s.next = (far) => { const fit = rows.filter((r) => far >= r.from && far <= r.to && r.name !== last); return fit.length ? fit[Math.floor(s.clock * 1.7) % fit.length].name : s.still; };
	const see = () => pictures.push({ t: +s.clock.toFixed(1), ...T.see({ wide: 460, high: 300 }) });
	const go = (seconds, each) => { for (let t = 0; t < seconds; t += 1 / 60) { if (each) each(t); step(s); } };
	for (let i = 0; i < 9; i++) {
		const n = heard().length, him = () => [s.at[0], you.y + 4.6, s.at[1]];
		T.face(him(), 0.3); go(0.12); go(0.22); see(); go(0.9); see(); last = s.still;
		said.push(`${s.clock.toFixed(1)} s: ${Math.hypot(s.at[0] - you.at[0], s.at[1] - you.at[1]).toFixed(0)} studs, ${s.still}${heard().slice(n).map((h) => ' ' + h[1]).join('')}`);
		T.face(you.yaw * -180 / Math.PI + 170, 0.35); go(1.1);
		if (Math.hypot(s.at[0] - you.at[0], s.at[1] - you.at[1]) < 5) break;
	}
	T.sheet(pictures, 4, path.join(folder, 'story.png'));
	console.log(said.join('\n'));
	for (const [, kind, text] of T.heard) if (kind === 'error') console.log(`ERROR  ${text}`);
}

/* A strip for each still: far, middle, near, from the side. */
function film(folder, only) {
	const rows = place.toJS(place.get(config, 'Stills')), W = 460, H = 300, pictures = [], names = [];
	for (const r of rows) {
		if (only.length && !only.includes(r.name)) continue;
		const from = Math.max(r.from, 3.5), to = Math.min(r.to, 34);
		const list = [from, (from + to) / 2, to].map((d) => [d, 0]); list.push([Math.max(from, 9), 1]);
		for (const [d, side] of list) {
			you.at = [-60, -1300]; you.y = 3;
			let at = [-60 + 1.5, -1300 - d];
			if (r.name === 'peek') { // a true trunk, about so far off
				const t = place.luau(`local x, z, far = ... local best, off = nil, 1e9
					for _, tree in workspace.Gameplay.Battleground.Decorations.Area6.Forest.MeshTrees:GetChildren() do local t = tree:FindFirstChild("Trunk") if t then local r = math.min(t.Size.X, t.Size.Y, t.Size.Z) / 2 local d = math.abs(Vector3.new(t.Position.X - x, 0, t.Position.Z - z).Magnitude - far) if r >= 0.9 and d < off then best, off = t, d end end end
					return { best.Position.X, math.min(best.Size.X, best.Size.Y, best.Size.Z) / 2, best.Position.Z }`, -60, -1300, Math.min(26, d + 12))[0], [tx, tr, tz] = place.toJS(t);
				const away = [tx + 60, tz + 1300], far = Math.hypot(...away), u = away.map((v) => v / far); at = [tx - u[1] * tr + u[0] * (0.9 + tr * 0.35), tz + u[0] * tr + u[1] * (0.9 + tr * 0.35)];
				place.luau('local m, x, y, z = ... m:SetAttribute("TrunkAt", Vector3.new(x, y, z))', him, tx, tr, tz);
			} else place.luau('(...):SetAttribute("TrunkAt", nil)', him);
			attribute('Pose', r.name); attribute('Frozen', undefined); attribute('State', 'Idle');
			T.face(180); put(at[0], at[1], [you.at[0] - at[0], you.at[1] - at[1]]);
			for (let t = 0; t < 0.5; t += 1 / 60) T.step();
			if (side) { const a = drawn(); you.at = [a[0] + 7, a[2] + 2]; }
			T.face([drawn()[0], drawn()[1] + 0.8, drawn()[2]]); T.step(); T.step();
			pictures.push({ t: Math.round(d), ...T.see({ wide: W, high: H, bright: side ? 1 : 0 }) });
		}
		names.push(r.name);
	}
	T.sheet(pictures, 4, path.join(folder, `stills${only.length ? '_' + only.join('_') : ''}.png`));
	console.log(`rows: ${names.join(', ')} (columns: near, middle, far, from the side in the light)`);
	for (const [, kind, text] of T.heard) if (kind === 'error') console.log(`ERROR  ${text}`);
}
