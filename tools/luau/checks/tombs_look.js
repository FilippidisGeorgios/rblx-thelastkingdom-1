'use strict';
/*
	checks/tombs_look.js - photographs of the Catacombs as tools/BuildTombs.luau builds them, without Studio.

		node tools/luau/checks/tombs_look.js <folder> [x,y,z,x,y,z,name ...]        from where, to where (y over the floor)
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const { look } = require('../look.js');
const X = require('../roblox.js');

const [folder, ...views] = process.argv.slice(2);
const place = open('world', { print: () => {} });
place.patience = 1e9;
const AREA = 'Workspace.Gameplay.Battleground.Decorations.Area4', things = ['ServerStorage.Assets.TombKit', `${AREA}.Catacombs`], castle = part('ForgottenLands', ['Workspace.Terrain', ...things]);
for (const name of things) castle.into(place, name);
const ground = earth(castle, { x: [-200, 200], y: [-104, 96], z: [-1000, -720] }).under(place);
const [tool] = place.runFile(path.join(place.root, 'tools/BuildTombs.luau'));
for (const part of ['earth', 'things']) place.call(tool, part);
const kit = shapes(place, 'ServerStorage.Assets.TombKit', ['assets/Models/tombs/tombs.glb', 'assets/Models/tombs/tombs2.glb']);
const parts = X.partsOf(place.find(`${AREA}.Catacombs`));
const F = place.get(place.require('ReplicatedStorage.Config.Catacombs'), 'Layout', 'FloorY');
for (const v of views) {
	const n = v.split(','), [a, b, c, d, e, f] = n.map(Number);
	look({ ground, kit, parts, from: [a, F + b, c], to: [d, F + e, f], file: path.join(folder, `${n[6]}.png`), width: 800, height: 450 });
	console.log(n[6]);
}
