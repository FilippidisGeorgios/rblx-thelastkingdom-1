'use strict';
/*
	checks/rows_place.js - the Weeping Rows, built offline with tools/BuildRows.luau in the saved place (for rows.js, which walks it and
	looks at it, and rows_play.js, which plays it).

		const built = build({ side, seed, bad, say, parts: 'shelf ground …', print, body, solid })
			{ place, castle, ground, kit, tool, make, said, cfg, num, B, AREA, V, standing(), at, size, attribute }
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const V = (v) => [v.X, v.Y, v.Z];
const B = 'Workspace.Gameplay.Battleground', AREA = `${B}.Decorations.Area7.Rows`;

function build({ side, seed, bad = () => {}, say = false, parts = 'all', print, body = false } = {}) {
	const place = open('world', { side, seed, print: print || ((kind, text) => { if (kind !== 'print') bad(`the tool: ${text}`); }) });
	place.patience = 1e9;
	const shelf = ['Props', 'RuinKit', 'WorksKit', 'TombKit', 'BodyKit'].map((n) => `ServerStorage.Assets.${n}`);
	const things = [...shelf, `${B}.Decorations.Area7`, `${B}.Chamber7.Structure`, `${B}.Chamber6.Structure`, `${B}.Shell`, ...(body ? ['ServerStorage.Assets.Undead.living_woman', 'ServerStorage.Assets.Undead.dead_villager'] : [])];
	const castle = part('ForgottenLands', ['Workspace.Terrain', ...things]);
	for (const name of things) castle.into(place, name);
	const ground = earth(castle, { x: [-200, 200], y: [-12, 40], z: [-1760, -1460] }).under(place);
	const [wards] = place.runFile(path.join(place.root, 'tools/BuildWards.luau'), 'kit');
	const [tool] = place.runFile(path.join(place.root, 'tools/BuildRows.luau'), wards);
	const said = [];
	const make = (what) => said.push(place.call(tool, what).map(String).join('\n'));
	const glb = ['ruin/ruin.glb', 'works/works.glb', 'wagon/wagon.glb', 'winch/winch.glb', 'tombs/tombs.glb', 'tombs/tombs2.glb', 'body/body.glb'].map((f) => `assets/Models/${f}`).filter((f) => require('node:fs').existsSync(path.join(place.root, f)));
	const kit = shapes(place, shelf, glb, { Sheet: 'Body_cloak', WinchFrame_Wood: 'Frame_Wood', WinchFrame_Iron: 'Frame_Iron', WinchDrum_Wood: 'Drum_Wood', WinchDrum_Rope: 'Drum_Rope', WinchDrum_Iron: 'Drum_Iron', WinchCrank_Iron: 'Crank_Iron', WinchCrank_Wood: 'Crank_Wood' });
	make(parts);
	const cfg = place.require('ReplicatedStorage.Config.Rows'), num = (...keys) => place.get(cfg, ...keys);
	if (say) console.log(said.join('\n'));
	const standing = () => ['Decorations.Area7', 'Chamber7.Structure', 'Chamber6.Structure', 'Shell'].flatMap((n) => X.partsOf(place.find(`${B}.${n}`)));
	return { place, castle, ground, kit, tool, make, said, cfg, num, B, AREA, V, standing, at: (p) => V(X.cframeOf(p).Position), size: (p) => V(X.prop(p, 'Size')), attribute: X.classInfo('Instance').members.GetAttribute.fn };
}

module.exports = { build, V, B, AREA };
