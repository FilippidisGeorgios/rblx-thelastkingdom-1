'use strict';
/*
	checks/yards_place.js - the Drowned Yards, built offline with tools/BuildYards.luau in the saved place (for yards.js, which walks
	them, and yards_play.js, which plays them).

		const built = build({ side, bad, say, body })   { place, castle, ground, kit, cfg, num, at, size, attribute, standing, floats, B, AREA, V }
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const V = (v) => [v.X, v.Y, v.Z];
const B = 'Workspace.Gameplay.Battleground', AREA = `${B}.Decorations.Area2.Yards`;

function build({ side, seed, bad = () => {}, say = false, body = false, print } = {}) {
	const place = open('world', { side, seed, print: print || ((kind, text) => { if (kind !== 'print') bad(`the tool: ${text}`); }) });
	place.patience = 1e9;
	const things = ['ServerStorage.Assets.RuinKit', 'ServerStorage.Assets.WorksKit', 'ServerStorage.Assets.ForestKit', 'ServerStorage.Assets.Props', 'ServerStorage.Assets.Forest', `${B}.Decorations.Area2`, `${B}.Decorations.Area3`, `${B}.Chamber2.Structure`, `${B}.Chamber3.Structure`, `${B}.Shell`, 'ServerStorage.CellarTerrainBackup', ...(body ? ['ServerStorage.Assets.Undead.dead_starved'] : [])];
	const castle = part('ForgottenLands', ['Workspace.Terrain', ...things]);
	for (const name of things) castle.into(place, name);
	const ground = earth(castle, { x: [-200, 200], y: [-24, 96], z: [-760, -200] }).under(place);
	const [wards] = place.runFile(path.join(place.root, 'tools/BuildWards.luau'), 'kit');
	const [tool] = place.runFile(path.join(place.root, 'tools/BuildYards.luau'), wards);
	const said = [place.call(tool, `shelf earth stone houses kept things${body ? ' body' : ''}`)];
	const cfg = place.require('ReplicatedStorage.Config.Yards'), num = (...keys) => place.get(cfg, ...keys);
	const kit = shapes(place, ['ServerStorage.Assets.RuinKit', 'ServerStorage.Assets.WorksKit'], ['assets/Models/ruin/ruin.glb', 'assets/Models/wagon/wagon.glb', 'assets/Models/works/works.glb']);
	// (the floats ask with rays what they will lie on: the rays must meet the stones too)
	const parts = () => ['Decorations.Area2', 'Decorations.Area3', 'Chamber2.Structure', 'Chamber3.Structure', 'Shell'].flatMap((n) => X.partsOf(place.find(`${B}.${n}`)));
	kit.solid(['Decorations.Area2', 'Decorations.Area3'].flatMap((n) => X.partsOf(place.find(`${B}.${n}`))));
	said.push(place.call(tool, 'floats'));
	if (say) console.log(said.map((s) => s.map(String).join('\n')).join('\n'));
	return { place, castle, ground, kit, cfg, num, B, AREA, V, standing: parts(), floats: place.find(`${AREA}.Floats`).$children, at: (p) => V(X.cframeOf(p).Position), size: (p) => V(X.prop(p, 'Size')), attribute: X.classInfo('Instance').members.GetAttribute.fn };
}

/*
	workspace:GetPartBoundsInBox for the offline place: which of `parts` meet a box. (A part by its own box, turned as it is; mesh or not.)
	The parts stay where they are: they are sorted once into squares of eight studs.
*/
function boxes(place, parts) {
	const S = 8, squares = new Map(), key = (i, j) => i * 4096 + j;
	for (const p of parts) {
		const c = X.cframeOf(p), s = V(X.prop(p, 'Size')).map((v) => v / 2), o = V(c.Position), axes = [V(c.XVector), V(c.YVector), V(c.ZVector)], half = [0, 1, 2].map((k) => axes.reduce((sum, a, n) => sum + Math.abs(a[k]) * s[n], 0));
		const one = { p, o, s, axes, half };
		for (let i = Math.floor((o[0] - half[0]) / S) + 512; i <= Math.floor((o[0] + half[0]) / S) + 512; i++) for (let j = Math.floor((o[2] - half[2]) / S) + 512; j <= Math.floor((o[2] + half[2]) / S) + 512; j++) { const k = key(i, j); (squares.get(k) || squares.set(k, []).get(k)).push(one); }
	}
	place.world.hooks.overlap = (kind, where, size, params) => {
		if (kind !== 'box') return [];
		const c = V(where.Position), h = V(size).map((v) => v / 2), named = params ? params.FilterDescendantsInstances.arr : [], only = params && params.FilterType.Name === 'Include', solid = params && params.RespectCanCollide, most = (params && params.MaxParts) || Infinity, out = [];
		const seen = new Set();
		for (let i = Math.floor((c[0] - h[0]) / S) + 512; i <= Math.floor((c[0] + h[0]) / S) + 512; i++) for (let j = Math.floor((c[2] - h[2]) / S) + 512; j <= Math.floor((c[2] + h[2]) / S) + 512; j++) for (const q of squares.get(key(i, j)) || []) {
			if (seen.has(q)) continue;
			seen.add(q);
			const d = q.o.map((v, k) => v - c[k]);
			if ([0, 1, 2].some((k) => Math.abs(d[k]) > q.half[k] + h[k])) continue;
			if (q.axes.some((a, n) => Math.abs(d[0] * a[0] + d[1] * a[1] + d[2] * a[2]) > q.s[n] + Math.abs(a[0]) * h[0] + Math.abs(a[1]) * h[1] + Math.abs(a[2]) * h[2])) continue;
			if (solid && !X.prop(q.p, 'CanCollide')) continue;
			let chosen = false;
			for (let t = q.p; t && !chosen; t = t.$parent) chosen = named.includes(t);
			if (chosen !== Boolean(only) || q.p.$parent === null) continue;
			out.push(q.p);
			if (out.length >= most) return out;
		}
		return out;
	};
}

module.exports = { build, boxes, V, B, AREA };
