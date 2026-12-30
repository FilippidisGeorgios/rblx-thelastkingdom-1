'use strict';
/*
	checks/yards_climb.js - can everybody who falls into the lake of the Drowned Yards get out of it again, and how soon?

		node tools/luau/checks/yards_climb.js [12|7] [--say] [--map=<file.png>]      exit code 1 when something is wrong

	The game's own SwimController is asked (its `ledge`), in the yards that tools/BuildYards.luau makes, at that height of the lake:
	  every float, from twelve sides: does it lead up onto it
	  every square of the water (four studs), eight ways: is there anything to climb; and from the others: how far is it to swim to
	  the nearest that has something
	--map draws the lake: green = here one gets out, the rest darker the farther it is, white = nothing leads out of here.
*/
const X = require('../roblox.js');
const { png } = require('../look.js');
const { build, boxes, V } = require('./yards_place.js');

const args = process.argv.slice(2), say = args.includes('--say'), map = (args.find((a) => a.startsWith('--map=')) || '').slice(6), wrong = [];
const bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const built = build({ side: 'client', bad }), { place, num, standing, floats, attribute } = built;
const LEVEL = Number(args.find((a) => /^\d+$/.test(a)) || 12), FAR = 40; // (three seconds of swimming)

// the castle's walls too, and the floats to where they lie at this height
built.kit.solid(standing.filter((p) => !/\.Decorations\./.test(X.fullName(p))));
place.luau(`for _, f in workspace.Gameplay.Battleground.Decorations.Area2.Yards.Floats:GetChildren() do
	local deck = f.Deck
	local up = math.max(${LEVEL} + ${num('Float', 'Over')}, f:GetAttribute("Rest")) - (deck.Position.Y + deck.Size.Y / 2)
	for _, p in f:GetChildren() do if p:IsA("BasePart") then p.CFrame += Vector3.new(0, up, 0) end end
end`);
built.kit.solid(floats.map((f) => f.$children.find((c) => c.$name === 'Deck'))); // (now that they lie where they lie)
const solids = standing.filter((p) => X.prop(p, 'CanCollide'));
boxes(place, solids);
place.luau('game:GetService("Players").LocalPlayer:LoadCharacter()');
const [ask] = place.luau(`
	workspace:SetAttribute("LakeFrom", ${LEVEL}) workspace:SetAttribute("LakeTo", ${LEVEL}) workspace:SetAttribute("LakeAt", 0) workspace:SetAttribute("LakeFor", 0)
	local cfg = require(game.ReplicatedStorage.Config.Yards)
	local Swim = require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.SwimController)
	Swim.Start()
	local hits = RaycastParams.new() hits.RespectCanCollide = true
	return function(what, x, z, dx, dz)
		if what == "wet" then return cfg.wet(x, z) end
		if what == "swim" then
			-- (from the middle of a square they swim to whatever stands that way first)
			local hit = workspace:Raycast(Vector3.new(x, ${LEVEL} - 0.4, z), Vector3.new(dx, 0, dz) * 4.6, hits)
			if hit then x, z = hit.Position.X - dx * 1.1, hit.Position.Z - dz * 1.1 end
		end
		local top, way, touching = Swim.ledge(Vector3.new(x, ${LEVEL} - 0.24, z), Vector3.new(dx, 0, dz), ${LEVEL})
		if not top then return nil end
		return top.X, top.Y, top.Z, touching
	end
`);
/* Is there room for a swimmer whose middle is here? (Every solid by its own shape: a round tower is round.) */
const S = 8, squares = new Map(), square = (i, j) => (i + 512) * 4096 + j + 512, shapeOf = (p) => { const m = p.$children.find((c) => X.isA(c, 'SpecialMesh')), k = m ? X.prop(m, 'MeshType').Name : X.isA(p, 'Part') ? X.prop(p, 'Shape').Name : 'Block'; return k === 'Sphere' ? 'Ball' : k; };
for (const p of solids) {
	const c = X.cframeOf(p), s = V(X.prop(p, 'Size')).map((v) => v / 2), axes = [V(c.XVector), V(c.YVector), V(c.ZVector)], half = [0, 1, 2].map((k) => axes.reduce((sum, a, n) => sum + Math.abs(a[k]) * s[n], 0));
	if (c.Y + half[1] < LEVEL - 2 || c.Y - half[1] > LEVEL + 1.4) continue;
	const one = { o: V(c.Position), axes, s, shape: shapeOf(p) };
	for (let i = Math.floor((c.X - half[0]) / S); i <= Math.floor((c.X + half[0]) / S); i++) for (let j = Math.floor((c.Z - half[2]) / S); j <= Math.floor((c.Z + half[2]) / S); j++) { const k = square(i, j); (squares.get(k) || squares.set(k, []).get(k)).push(one); }
}
const inside = (q, p) => { const d = p.map((v, k) => v - q.o[k]), l = q.axes.map((a, n) => (d[0] * a[0] + d[1] * a[1] + d[2] * a[2]) / q.s[n]); return q.shape === 'Ball' ? l[0] ** 2 + l[1] ** 2 + l[2] ** 2 < 1 : Math.abs(l[0]) < 1 && (q.shape === 'Cylinder' ? l[1] ** 2 + l[2] ** 2 < 1 : Math.abs(l[1]) < 1 && Math.abs(l[2]) < 1); };
const BODY = []; for (const y of [-2, -1, 0, 1]) for (let a = 0; a < 8; a++) BODY.push([0.8 * Math.cos(a * Math.PI / 4), y, 0.8 * Math.sin(a * Math.PI / 4)]);
const free = (x, z) => place.call(ask, 'wet', x, z)[0] === true && BODY.every((b) => { const p = [x + b[0], LEVEL + b[1], z + b[2]]; return !(squares.get(square(Math.floor(p[0] / S), Math.floor(p[2] / S))) || []).some((q) => inside(q, p)); });
const up = (x, z, dx, dz, how = 'up') => { const r = place.call(ask, how, x, z, dx, dz); return r[0] === undefined || r[0] === null ? null : { at: [r[0], r[1], r[2]], touching: r[3] }; };

//==========================================================================
// EVERY FLOAT
//==========================================================================
const began = Date.now();
let sides = 0, good = 0;
for (const f of floats) {
	const deck = f.$children.find((c) => c.$name === 'Deck'), size = V(X.prop(deck, 'Size')), home = X.cframeOf(deck), top = home.Y + size[1] / 2, rest = attribute(f, 'Rest');
	if (rest > LEVEL + num('Float', 'Over')) continue; // (it lies dry at this height)
	const c = Math.cos, s = Math.sin, right = V(home.RightVector), look = V(home.LookVector), here = [];
	for (let k = 0; k < 12; k++) {
		const a = (k + 0.3) * Math.PI / 6, hx = size[0] / 2 + 1, hz = size[2] / 2 + 1, t = Math.min(hx / Math.abs(c(a) || 1e-9), hz / Math.abs(s(a) || 1e-9)), lx = c(a) * t, lz = s(a) * t;
		const x = home.X + right[0] * lx + look[0] * lz, z = home.Z + right[2] * lx + look[2] * lz;
		if (!free(x, z)) continue;
		const d = Math.hypot(home.X - x, home.Z - z), r = up(x, z, (home.X - x) / d, (home.Z - z) / d);
		sides++;
		const ok = r && r.touching && Math.abs(r.at[1] - top) < 0.2;
		if (ok) good++;
		here.push(ok ? 1 : 0);
	}
	const share = here.reduce((a, b) => a + b, 0) / Math.max(1, here.length);
	if (say) console.log(`${f.$name.padEnd(8)} ${attribute(f, 'Kind').padEnd(8)} ${here.join('')}`);
	if (!here.length) bad(`${f.$name} at ${home.X.toFixed(0)}, ${home.Z.toFixed(0)}: no water round it`);
	else if (share < 0.5) bad(`${f.$name} at ${home.X.toFixed(0)}, ${home.Z.toFixed(0)}: one gets up on it from ${here.filter(Boolean).length} of ${here.length} sides`);
}
console.log(`the lake at ${LEVEL}: onto a float from ${good} of ${sides} sides  (${((Date.now() - began) / 1000).toFixed(1)} s)`);

//==========================================================================
// THE WHOLE LAKE
//==========================================================================
const T = 4, X0 = num('Lake', 'X0'), X1 = num('Lake', 'X1'), Z0 = num('Lake', 'Z0'), Z1 = num('Lake', 'Z1'), W = Math.round((X1 - X0) / T), H = Math.round((Z1 - Z0) / T);
// (only where there is something solid near enough is a ray worth its time)
const near = new Uint8Array(W * H);
for (const p of solids) {
	const c = X.cframeOf(p), s = V(X.prop(p, 'Size')).map((v) => v / 2), axes = [V(c.XVector), V(c.YVector), V(c.ZVector)], half = [0, 1, 2].map((k) => axes.reduce((sum, a, n) => sum + Math.abs(a[k]) * s[n], 0));
	if (c.Y + half[1] < LEVEL - 0.7 || c.Y - half[1] > LEVEL + 5.6) continue;
	for (let i = Math.max(0, Math.floor((c.X - half[0] - 4 - X0) / T)); i <= Math.min(W - 1, Math.floor((c.X + half[0] + 4 - X0) / T)); i++) for (let j = Math.max(0, Math.floor((c.Z - half[2] - 4 - Z0) / T)); j <= Math.min(H - 1, Math.floor((c.Z + half[2] + 4 - Z0) / T)); j++) near[j * W + i] = 1;
}
/* Where one can fall in: so far from anything that can be stood upon as a leap goes. */
// (at the first height the way goes over the northern yard only; at the second also down the west of the southern one. Whoever swims
// off into the rest of it has gone there of their own will, and it is told, not judged)
const onTheWay = (k) => { const x = X0 + (k % W + 0.5) * T, z = Z0 + (Math.floor(k / W) + 0.5) * T; return z > -440 || (x < -110 && (LEVEL < 10 || z > -480)); };
const LEAP = 18, falls = new Uint8Array(W * H), from = new Map();
for (const p of solids) {
	const c = X.cframeOf(p), s = V(X.prop(p, 'Size')).map((v) => v / 2), axes = [V(c.XVector), V(c.YVector), V(c.ZVector)], half = [0, 1, 2].map((k) => axes.reduce((sum, a, n) => sum + Math.abs(a[k]) * s[n], 0)), top = c.Y + half[1];
	if (top < LEVEL + 0.4 || top > LEVEL + 6 || half[0] < 1 || half[2] < 1 || !/\.Decorations\./.test(X.fullName(p))) continue; // (the castle's own walls are too high for anybody)
	for (let i = Math.max(0, Math.floor((c.X - half[0] - LEAP - X0) / T)); i <= Math.min(W - 1, Math.floor((c.X + half[0] + LEAP - X0) / T)); i++) for (let j = Math.max(0, Math.floor((c.Z - half[2] - LEAP - Z0) / T)); j <= Math.min(H - 1, Math.floor((c.Z + half[2] + LEAP - Z0) / T)); j++) { falls[j * W + i] = 1; (from.get(j * W + i) || from.set(j * W + i, new Map()).get(j * W + i)).set(X.fullName(p).replace(/^.*?Battleground\./, '').replace(/\.[^.]*$/, ''), top); }
}
const open = new Uint8Array(W * H), out = new Uint8Array(W * H), far = new Float32Array(W * H).fill(Infinity);
let asked = 0;
for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
	const x = X0 + (i + 0.5) * T, z = Z0 + (j + 0.5) * T, k = j * W + i;
	if (!free(x, z)) continue;
	open[k] = 1;
	if (!near[k]) continue;
	for (let q = 0; q < 8 && !out[k]; q++) { asked++; if (up(x, z, Math.cos(q * Math.PI / 4), Math.sin(q * Math.PI / 4), 'swim')) out[k] = 1; }
}
let edge = [];
for (let k = 0; k < W * H; k++) if (out[k]) { far[k] = 0; edge.push(k); }
while (edge.length) {
	const next = [];
	for (const k of edge) for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]) {
		const i = k % W + a, j = Math.floor(k / W) + b, n = j * W + i;
		if (i < 0 || j < 0 || i >= W || j >= H || !open[n] || (a && b && (!open[k + a] || !open[k + b * W]))) continue;
		const d = far[k] + T * Math.hypot(a, b);
		if (d < far[n] - 1e-6) { far[n] = d; next.push(n); }
	}
	edge = next;
}
let water = 0, most = 0, worst = 0, sum = 0, all = 0; const lost = [], long = [], aside = [];
for (let k = 0; k < W * H; k++) if (open[k] && ++all && falls[k]) { water++; if (far[k] === Infinity) lost.push(k); else { sum += far[k]; if (far[k] > most) { most = far[k]; worst = k; } if (far[k] > FAR) (onTheWay(k) ? long : aside).push(k); } }
const where = (k) => `${(X0 + (k % W + 0.5) * T).toFixed(0)}, ${(Z0 + (Math.floor(k / W) + 0.5) * T).toFixed(0)}`;
console.log(`${all} squares of water; ${water} within a leap of something one can stand on, ${out.reduce((a, b) => a + b, 0)} from which one gets out; to the nearest on the middle ${(sum / Math.max(1, water - lost.length)).toFixed(1)} studs, at most ${most.toFixed(0)} (at ${where(worst)}); ${asked} asked  (${((Date.now() - began) / 1000).toFixed(1)} s)`);
if (lost.length) {
	// (a few squares under a roof or behind the piers of the forge: whoever swims in there swims out the way they came; a pool of many
	// is a trap)
	const seen = new Set(), pools = [];
	for (const k of lost) { if (seen.has(k)) continue; const pool = [k]; seen.add(k); for (let q = 0; q < pool.length; q++) for (const d of [1, -1, W, -W]) { const n = pool[q] + d; if (lost.includes(n) && !seen.has(n)) { seen.add(n); pool.push(n); } } pools.push(pool); }
	for (const p of pools.sort((a, b) => b.length - a.length).slice(0, 12)) { if (say || p.length > 8) (p.length > 8 ? bad : console.log)(`${p.length} squares round ${where(p[0])} lead nowhere`); }
}
if (long.length) {
	// by what they lie near: a thing nobody gets back onto
	const near = new Map();
	for (const k of long) for (const [name, top] of from.get(k)) { const n = near.get(name) || near.set(name, { n: 0, top, k, far: 0 }).get(name); n.n++; if (far[k] > n.far) { n.far = far[k]; n.k = k; } }
	bad(`${long.length} squares are farther than ${FAR} studs from any way out, by ${[...near].sort((a, b) => b[1].n - a[1].n).slice(0, 14).map(([name, v]) => `\n         ${name} (top ${v.top.toFixed(1)}): ${v.n}, up to ${v.far.toFixed(0)} at ${where(v.k)}`).join('')}`);
}
if (aside.length) console.log(`(${aside.length} more, off the way)`);
if (map) {
	const U = 5, w = W * U, h = H * U, rgb = new Uint8ClampedArray(w * h * 3);
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = W - 1 - Math.floor(x / U), j = H - 1 - Math.floor(y / U), k = j * W + (W - 1 - i), c = !open[k] ? [70, 62, 54] : out[k] ? [70, 170, 90] : far[k] === Infinity ? [255, 255, 255] : [30, 60 + 60 * Math.max(0, 1 - far[k] / 40), 90 + 130 * Math.max(0, 1 - far[k] / 40)]; rgb.set(c, (y * w + x) * 3); }
	png(map, w, h, rgb);
}
console.log(wrong.length ? `${wrong.length} wrong` : `the lake at ${LEVEL}: everybody gets out`);
process.exit(wrong.length ? 1 : 0);
