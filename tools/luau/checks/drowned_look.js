'use strict';
/*
	checks/drowned_look.js - strips of how the Drowned One moves (Shared/Anim/DrownedMotion), without Studio: its skeleton is moved by
	the game's own module, its skin is drawn by the offline camera.

		node tools/luau/checks/drowned_look.js <out.png> <script> [view=side|front|top|eyes|face] [every=0.1] [cols=6] [wide=300] [high=220] [hair=1]

	<script>: what it does, one after the other: "Swim 2 @9; Hunt 1.5 @44 near; Rear 1.3; Wave 0.5"   (what, seconds, @speed, near: close to you)
	Thrash (with size=1): one of the dead who cannot swim, laid on his face as the server lays him.
	hair=1: the body that tools/BuildYards.luau makes, with its hair and its weed. view: `eyes` is what somebody sees whom it comes for. The line of the water is drawn as a net of thin lines.
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { bodies } = require('../bodies.js');
const { look, png } = require('../look.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const [file, script, ...rest] = process.argv.slice(2);
const o = { view: 'side', every: 0.1, cols: 6, wide: 300, high: 220, from: 0, size: 1.5, ...Object.fromEntries(rest.map((a) => a.split('='))) };
for (const k of ['every', 'cols', 'wide', 'high', 'from', 'size']) o[k] = Number(o[k]);
const place = open('world', { side: 'client', print: (kind, text) => { if (kind !== 'print') console.log(kind, text); } });
part('ForgottenLands', ['ServerStorage.Assets.Undead.dead_starved']).into(place, 'ServerStorage.Assets.Undead.dead_starved');
if (o.hair) {
	place.luau(`
		local at = workspace
		for _, name in { "Gameplay", "Battleground", "Decorations" } do
			local f = Instance.new("Folder") f.Name = name f.Parent = at at = f
		end
		for _, name in { "Area2", "Area3" } do local f = Instance.new("Folder") f.Name = name f.Parent = at end
	`);
	const [wards] = place.runFile(path.join(place.root, 'tools/BuildWards.luau'), 'kit');
	place.call(place.runFile(path.join(place.root, 'tools/BuildYards.luau'), wards)[0], 'body');
}
const [api] = place.luau(`
	local size = ...
	local shelf = game.ServerStorage.Assets.Undead
	local m = (shelf:FindFirstChild("the_drowned") or shelf.dead_starved):Clone()
	m.Name = "dead_starved" -- (whose skin this computer has)
	m:ScaleTo(size)
	m.Parent = workspace
	local Clip = require(game.ReplicatedStorage.Shared.Anim.ClipPlayer)
	local Motion = require(game.ReplicatedStorage.Shared.Anim.DrownedMotion)
	local rig = Clip.rig(m)
	local s = Motion.new(rig)
	local box, whole = m:GetBoundingBox()
	return {
		model = m, s = s, over = m:GetPivot().Position.Y - (box.Position.Y - whole.Y / 2),
		step = function(dt, at, given)
			local pose, open
			if given.does == "Thrash" then
				pose, open = Motion.thrash(s, dt, 1)
			else
				pose, open = Motion.step(s, dt, at, given)
			end
			Clip.write(rig, pose)
			m.HumanoidRootPart.CFrame = at
			return open
		end,
	}
`, o.size);
const model = place.get(api, 'model'), over = place.get(api, 'over');
const strands = model.$children.filter((c) => c.$name === 'Strand' || c.$name === 'Rag'), kit = shapes(place, [], []);
const skins = bodies(process.env.TLK_BODIES || path.join(process.env.TEMP || '/tmp', 'film'));
console.log(`its middle is ${over.toFixed(2)} over its soles; arms ${place.get(api, 's', 'k').toFixed(2)}, legs ${place.get(api, 's', 'u').toFixed(2)}`);

const acts = script.split(';').map((a) => { const w = a.trim().split(/\s+/); return { does: w[0], seconds: Number(w[1] || 1), speed: Number((w.find((q) => q[0] === '@') || '@0').slice(1)), near: w.includes('near') }; });
const WET = new Set(['Swim', 'Hunt', 'Rear', 'Wave', 'Knock', 'TakeWet', 'Thrash']), DEEP = { Thrash: 0.7, Swim: 2.6, Hunt: 1.1, Rear: -1.4, Wave: -1.4, Knock: 3.4, TakeWet: 0.8 };
const V = (v) => [v.X, v.Y, v.Z];
const LEVEL = 12, GROUND = 2, pictures = [], dt = 1 / 60;
let z = 0, y = null, t = 0, next = o.from, speed = 0;
/* thin lines at a height */
function net(h, x0, z0, tone) {
	const pos = [], nrm = [], idx = [], line = (a, b, c, d) => { const n = pos.length / 3; pos.push(a, h, b, c, h, b, c, h, d, a, h, d); for (let i = 0; i < 4; i++) nrm.push(0, 1, 0); idx.push(n, n + 1, n + 2, n, n + 2, n + 3); };
	const X0 = Math.round(x0 / 2) * 2, Z0 = Math.round(z0 / 2) * 2;
	for (let i = -8; i <= 8; i += 2) { line(X0 + i - 0.03, Z0 - 10, X0 + i + 0.03, Z0 + 10); line(X0 - 10, Z0 + i - 0.03, X0 + 10, Z0 + i + 0.03); }
	return { pos: Float32Array.from(pos), nrm: Float32Array.from(nrm), idx: Uint32Array.from(idx), tone };
}
for (const act of acts) {
	const wet = WET.has(act.does), does = act.does.replace(/Wet|Dry/, ''), wanted = wet ? LEVEL - DEEP[act.does] : act.does === 'Lie' ? GROUND - 0.2 + 1.5 : GROUND + over;
	if (y === null) { y = wanted; speed = act.speed; }
	for (let since = 0; since < act.seconds; since += dt) {
		speed += Math.max(-120 * dt, Math.min(60 * dt, act.speed - speed));
		z -= speed * dt; y += (wanted - y) * (1 - Math.exp(-(act.does === 'Rise' ? 2 : 4) * dt)); t += dt;
		const far = act.near ? 6 : does === 'Rear' || does === 'Wave' ? 14 : does === 'Bars' ? 9 : 24, eye = does === 'Take' ? [0, (wet ? LEVEL + 1.26 : GROUND + 4.5), z - 2.7] : [act.near ? 0.4 : 2, wet ? LEVEL + 5 : GROUND + 5, z - far];
		const given = place.luau('local d, s, v, l, n, e, g = ... return { does = d, since = s, speed = v, level = l, near = n, look = Vector3.new(e[1], e[2], e[3]), ground = function() return g end }', does, since, speed, wet ? LEVEL : undefined, act.near ? 6 : undefined, place.luau(`return {${eye.join(',')}}`)[0], wet ? -10 : GROUND)[0];
		const openHands = place.call(place.get(api, 'step'), dt, does === 'Thrash' ? new X.CFrame(0, y, z, 1, 0, 0, 0, Math.cos(1.31), Math.sin(1.31), 0, -Math.sin(1.31), Math.cos(1.31)) : new X.CFrame(0, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1), given);
		void openHands;
		if (t >= next) {
			next += o.every;
			if (strands.length || o.view === 'eyes' || o.view === 'face') place.solveJoints(X.prop(model, 'PrimaryPart'));
			const views = { side: [[-11, y + 1.6, z - 0.6], [0, y - 0.2, z - 0.6]], front: [[0.8, y + 1.2, z - 9.5], [0, y - 0.2, z]], top: [[0.01, y + 13, z - 0.5], [0, y, z - 0.6]], back: [[4, y + 3, z + 9], [0, y - 0.4, z - 1]], eyes: [eye, does === 'Take' ? V(X.cframeOf(model.$children.find((c) => c.$name === 'Head')).Position) : [0, y + 0.3, z]], face: (() => { const h = V(X.cframeOf(model.$children.find((c) => c.$name === 'Head')).Position), l = V(X.cframeOf(model.$children.find((c) => c.$name === 'Head')).LookVector); return [[h[0] + l[0] * 4.6 + 0.9, h[1] + 0.5, h[2] + l[2] * 4.6], [h[0], h[1] - 0.7, h[2]]]; })() };
			const [from, to] = views[o.view];
			const picture = look({ width: o.wide, height: o.high, fov: o.view === 'eyes' ? 70 : 46, from, to, even: 0.3, kit, parts: strands, meshes: [...skins.stand(model).map((m) => ({ ...m, tone: [188, 196, 198] })), net(wet ? LEVEL : GROUND, 0, z, wet ? [60, 110, 150] : [130, 110, 80])], lamp: { at: [from[0] - 3, from[1] + 5, from[2] + 1], range: 60, power: 0.95, color: [1, 1, 1] } });
			pictures.push({ picture, text: `${does} ${since.toFixed(2)}` });
		}
	}
}
const rows = Math.ceil(pictures.length / o.cols), W = o.cols * (o.wide + 2), H = rows * (o.high + 2), sheet = new Uint8ClampedArray(W * H * 3).fill(40);
pictures.forEach(({ picture }, i) => { const X0 = (i % o.cols) * (o.wide + 2), Y0 = Math.floor(i / o.cols) * (o.high + 2); for (let q = 0; q < o.high; q++) sheet.set(picture.rgb.subarray(q * o.wide * 3, (q + 1) * o.wide * 3), ((Y0 + q) * W + X0) * 3); });
png(file, W, H, sheet);
console.log(pictures.map((p, i) => `${i % o.cols === 0 ? '\n' : ''}${p.text}`).join('  '));
process.exit(0);
