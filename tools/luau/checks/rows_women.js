'use strict';
/*
	checks/rows_women.js - the bodies that tools/BuildMourner.luau makes, in every pose of Shared/Anim/MournerMotion, drawn by the offline camera.

		node tools/luau/checks/rows_women.js <out.png> [view=side|front|both] [wide=250] [high=230] [only=heels,run]
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { bodies } = require('../bodies.js');
const { look, png } = require('../look.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const [file, ...rest] = process.argv.slice(2);
const o = { view: 'both', wide: 250, high: 230, only: '', ...Object.fromEntries(rest.map((a) => a.split('='))) };
o.wide = Number(o.wide); o.high = Number(o.high);
const place = open('world', { side: 'client', print: (kind, text) => { if (kind !== 'print') console.log(kind, text); } });
const castle = part('ForgottenLands', ['ServerStorage.Assets.Undead.living_woman', 'ServerStorage.Assets.BodyKit']);
castle.into(place, 'ServerStorage.Assets.Undead.living_woman'); castle.into(place, 'ServerStorage.Assets.BodyKit');
console.log(place.runFile(path.join(place.root, 'tools/BuildMourner.luau')).map(String).join(' '));
const kit = shapes(place, ['ServerStorage.Assets.BodyKit'], [path.join(place.root, 'assets/Models/body/body.glb')], {});
const [make] = place.luau(`
	local Clip = require(game.ReplicatedStorage.Shared.Anim.ClipPlayer)
	local Motion = require(game.ReplicatedStorage.Shared.Anim.MournerMotion)
	return function(name, doing, seat, speed, seconds, x)
		local m = game.ServerStorage.Assets.Undead[name]:Clone()
		m.Name = "living_woman" -- (whose skin this computer has)
		m.Parent = workspace
		local rig = Clip.rig(m)
		local sole = m:GetAttribute("Sole")
		local s = Motion.new(rig, sole, 3)
		local z, look = 0, Vector3.new(x + 3, 5, -9)
		for i = 1, seconds * 60 do
			z -= speed / 60
			local at = CFrame.new(x, sole, z)
			local pose = Motion.step(s, 1 / 60, at, { doing = doing, seat = seat, look = look + Vector3.new(0, 0, z) })
			Clip.write(rig, pose)
			m.HumanoidRootPart.CFrame = at
		end
		local ends = {}
		for _, n in { "Head", "RightHand", "LeftHand", "RightFoot", "LeftFoot", "LowerTorso" } do ends[n] = m[n] end
		return m, z, ends
	end
`);
const POSES = [
	['the_mourner', 'weep', 'heels', 0], ['the_mourner', 'weep', 'wall', 0], ['the_mourner', 'weep', 'step', 0], ['the_mourner', 'weep', 'rock', 0], ['the_mourner', 'weep', 'stand', 0], ['the_mourner', 'weep', 'well', 0],
	['the_mourner', 'weep', 'bowed', 0], ['the_mourner', 'weep', 'bench', 0], ['the_mourner', 'listen', 'heels', 0], ['the_mourner', 'rise', 'heels', 0], ['the_mourner', 'run', 'heels', 23], ['the_mourner', 'wander', 'heels', 5],
	['the_mourner', 'knock', 'heels', 0], ['the_mourner', 'hold', 'heels', 0], ['the_mourner', 'long', 'heels', 0], ['the_mourner', 'inside', 'heels', 0], ['the_mother', 'wander', 'carry', 9.5], ['the_mother', 'gaze', 'carry', 0],
	['the_mother', 'lay', 'carry', 0], ['the_mother', 'hand', 'carry', 0], ['the_mother', 'key', 'carry', 0],
].filter((p) => !o.only || o.only.split(',').some((q) => p[1] === q || p[2] === q));
const skins = bodies(path.join(process.env.TEMP, 'film')), pictures = [];
const floor = (z) => { const pos = [], nrm = [], idx = []; for (let i = -6; i <= 6; i++) for (const [a, b, c, d] of [[i - 0.02, z - 6, i + 0.02, z + 6], [-6, z + i - 0.02, 6, z + i + 0.02]]) { const n = pos.length / 3; pos.push(a, 0, b, c, 0, b, c, 0, d, a, 0, d); for (let k = 0; k < 4; k++) nrm.push(0, 1, 0); idx.push(n, n + 1, n + 2, n, n + 2, n + 3); } return { pos: Float32Array.from(pos), nrm: Float32Array.from(nrm), idx: Uint32Array.from(idx), tone: [92, 96, 104] }; };
for (const [name, doing, seat, speed] of POSES) {
	const [model, z, ends] = place.call(make, name, doing, seat, speed, 1.6, 0);
	place.solveJoints(X.prop(model, 'PrimaryPart'));
	const low = ['RightFoot', 'LeftFoot', 'RightHand', 'LeftHand', 'LowerTorso', 'Head'].map((n) => { const p = place.get(ends, n), c = X.cframeOf(p), s = X.prop(p, 'Size'); return [n, c.Y - s.Y / 2]; });
	console.log(`${doing} ${seat}`.padEnd(16), low.map(([n, y]) => `${n} ${y.toFixed(2)}`).join('  '));
	const cloth = X.partsOf(model).filter((p) => /^Shawl|^Lamp/.test(p.$name));
	for (const view of o.view === 'both' ? ['side', 'front'] : [o.view]) {
		const from = view === 'side' ? [-9.5, 3.6, z - 2.5] : [3.2, 3.4, z - 9.5];
		pictures.push(look({ width: o.wide, height: o.high, fov: 44, from, to: [0, 2.5, z - 0.4], even: 0.3, kit, parts: cloth, meshes: [...skins.stand(model).map((m) => ({ ...m, tone: [176, 172, 166] })), floor(z)] }));
	}
	model.$parent && place.luau('(...):Destroy()', model);
}
const cols = 8, rows = Math.ceil(pictures.length / cols), W = cols * (o.wide + 2), Hh = rows * (o.high + 2), sheet = new Uint8ClampedArray(W * Hh * 3).fill(40);
pictures.forEach((p, i) => { const x0 = (i % cols) * (o.wide + 2), y0 = Math.floor(i / cols) * (o.high + 2); for (let q = 0; q < o.high; q++) sheet.set(p.rgb.subarray(q * o.wide * 3, (q + 1) * o.wide * 3), ((y0 + q) * W + x0) * 3); });
png(file, W, Hh, sheet);
process.exit(0);
