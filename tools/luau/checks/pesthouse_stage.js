'use strict';
/*
	checks/pesthouse_stage.js - the Pest House set up offline, for its checks and its pictures: the saved castle, the shelf, and the
	house as tools/BuildPestHouse.luau builds it. Not a check by itself: pesthouse_house.js, pesthouse_people.js and pesthouse_eyes.js ask for it.

		const { stage } = require('./pesthouse_stage.js');
		const S = stage();        { place, castle, said, tool, house(), kit(), ground() }
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const AREA = 'Workspace.Gameplay.Battleground.Decorations.Area1', WARD = 'Workspace.Gameplay.Battleground.Chamber1';
const SHELF = ['TombKit', 'WorksKit', 'BodyKit', 'AlbumKit', 'Props', 'PropsRaw.castle_props_v1', 'Undead.dead_starved', 'Undead.living_woman',
	'Undead.dead_soldier', 'Undead.dead_buried', 'Undead.dead_villager', 'Undead.dead_scullion', 'Undead.dead_burned'].map((n) => `ServerStorage.Assets.${n}`);
/* The files our own meshes came from, and which of them a thing of the house is that the tool has given another name. */
const FILES = ['tombs/tombs2', 'tombs/tombs', 'vault/vault', 'works/works', 'garth/garth', 'hall/hall', 'props/props', 'album/frame', 'body/body'].map((n) => `assets/Models/${n}.glb`);
const NAMES = {
	Sheet: 'Body_cloak', Curtain: 'Body_cloak', Apron: 'Body_cloak', Covered: 'Shroud_Linen', Bier: 'Bier_Wood', Basket: 'Brazier_Iron', Coal: 'Brazier_Coal', Stand: 'Lectern_Wood',
	Kettle: 'Cauldron_Iron', Bucket: 'Bucket_Wood', BucketIron: 'Bucket_Iron', Logs: 'PitLogs_Wood', ChildBed: 'ChildBed_Wood', ChildBedLinen: 'ChildBed_Linen', Wax: 'Candle_2_Wax', Brand: 'Torch_Brand', Flame1: 'Flame', Flame2: 'Flame', Flame3: 'Flame', Flame4: 'Flame',
};

function stage({ bring = [], options, build = true, bad = (text) => { throw new Error(text); } } = {}) {
	const names = [AREA, `${WARD}.Structure`, 'MaterialService', ...SHELF, ...bring], castle = part('ForgottenLands', ['Workspace.Terrain', ...names]);
	const place = open('world', { print: (kind, text, trace) => { if (kind !== 'print') bad(`${kind}: ${text}${trace ? `\n${trace}` : ''}`); }, ...options });
	place.patience = 1e9;
	for (const name of names) castle.into(place, name);
	const [tool] = build ? place.runFile(path.join(place.root, 'tools/BuildPestHouse.luau')) : [];
	const said = build ? String(place.call(tool)[0]) : '';
	return {
		place, castle, said, tool,
		house: () => place.find(`${AREA}.PestHouse`),
		kit: () => shapes(place, 'ServerStorage.Assets.TombKit', FILES, NAMES),
		ground: () => earth(castle, { x: [-200, 200], y: [-20, 90], z: [-260, 40] }).under(place),
	};
}

module.exports = { stage, AREA, WARD, FILES, NAMES, X };
