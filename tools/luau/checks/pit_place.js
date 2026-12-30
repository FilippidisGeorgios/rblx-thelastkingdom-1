'use strict';
/*
	checks/pit_place.js - the Great Pit, built offline with tools/BuildPit.luau in the saved place (for pit.js, which walks it, and
	pit_play.js, which plays it).

		const built = build({ side, seed, bad, say, parts: 'shelf earth …', print })
			{ place, castle, ground, kit, tool, cfg, num, B, AREA, V, standing(), at, size, attribute, track }
		track   { at(s) -> { p, right, up, way }, sAt(degrees), degAt(s), near(point) -> [s, side, up], length, w(d), y(d), polar(x, z) }
*/
const path = require('node:path');
const { open } = require('../place.js');
const { part } = require('../saved.js');
const { earth } = require('../earth.js');
const { shapes } = require('../shapes.js');
const X = require('../roblox.js');

const V = (v) => [v.X, v.Y, v.Z];
const B = 'Workspace.Gameplay.Battleground', AREA = `${B}.Decorations.Area5.Pit`;

function build({ side, seed, bad = () => {}, say = false, parts = 'shelf earth', print, body = false } = {}) {
	const place = open('world', { side, seed, print: print || ((kind, text) => { if (kind !== 'print') bad(`the tool: ${text}`); }) });
	place.patience = 1e9;
	const things = ['ServerStorage.Assets.RuinKit', 'ServerStorage.Assets.WorksKit', 'ServerStorage.Assets.TombKit', 'ServerStorage.Assets.Props', 'ServerStorage.Assets.Forest', `${B}.Decorations.Area5`, `${B}.Chamber5.Structure`, `${B}.Chamber4.Structure`, `${B}.Shell`, 'ServerStorage.Assets.Undead.living_man', 'ServerStorage.Assets.Undead.living_archer', ...(body ? ['ServerStorage.Assets.Undead.dead_gravedigger'] : [])];
	const castle = part('ForgottenLands', ['Workspace.Terrain', ...things]);
	for (const name of things) castle.into(place, name);
	const ground = earth(castle, { x: [-200, 200], y: [-60, 72], z: [-1244, -940] }).under(place);
	const [wards] = place.runFile(path.join(place.root, 'tools/BuildWards.luau'), 'kit');
	const [pose] = place.runFile(path.join(place.root, 'tools/PoseBody.luau'));
	const [tool] = place.runFile(path.join(place.root, 'tools/BuildPit.luau'), wards, pose);
	const said = [];
	const make = (what) => said.push(place.call(tool, what).map(String).join('\n'));
	const kit = shapes(place, ['ServerStorage.Assets.RuinKit', 'ServerStorage.Assets.WorksKit', 'ServerStorage.Assets.TombKit'], ['assets/Models/ruin/ruin.glb', 'assets/Models/works/works.glb', 'assets/Models/tombs/tombs.glb', 'assets/Models/tombs/tombs2.glb'].filter((f) => require('node:fs').existsSync(path.join(place.root, f))));
	make(parts);
	const cfg = place.require('ReplicatedStorage.Config.Pit'), num = (...keys) => place.get(cfg, ...keys);
	if (say) console.log(said.join('\n'));
	const [api] = place.luau(`
		local R = game:GetService("ReplicatedStorage")
		local P, Track = require(R.Config.Pit), require(R.Shared.World.Track)
		local road, shape = Track.spiral(P), Track.shape(P)
		return {
			at = function(s) local c = road:at(s) local p, r, w = c.Position, c.RightVector, c.LookVector return p.X, p.Y, p.Z, r.X, r.Y, r.Z, w.X, w.Y, w.Z end,
			sAt = function(d) return road:sAt(d) end, degAt = function(s) return road:degAt(s) end,
			near = function(x, y, z) return road:near(Vector3.new(x, y, z)) end,
			w = shape.w, y = shape.y, polar = shape.polar, floor = shape.floor, bare = shape.bare, length = road.length,
		}
	`);
	const fn = (name) => (...a) => place.call(place.get(api, name), ...a);
	const track = { sAt: (d) => fn('sAt')(d)[0], degAt: (s) => fn('degAt')(s)[0], near: (p) => fn('near')(...p), w: (d) => fn('w')(d)[0], y: (d) => fn('y')(d)[0], polar: (x, z) => fn('polar')(x, z), floor: (d) => fn('floor')(d)[0], bare: (d) => fn('bare')(d)[0], length: place.get(api, 'length'),
		at: (s) => { const v = fn('at')(s); return { p: v.slice(0, 3), right: v.slice(3, 6), way: v.slice(6, 9) }; } };
	track.by = (s, sideways, up = 0, along = 0) => { const f = track.at(s); return [0, 1, 2].map((k) => f.p[k] + f.right[k] * sideways + (k === 1 ? up : 0) + f.way[k] * along); };
	const standing = () => ['Decorations.Area5', 'Chamber5.Structure', 'Chamber4.Structure', 'Shell'].flatMap((n) => X.partsOf(place.find(`${B}.${n}`)));
	return { place, castle, ground, kit, tool, make, said, cfg, num, B, AREA, V, track, standing, at: (p) => V(X.cframeOf(p).Position), size: (p) => V(X.prop(p, 'Size')), attribute: X.classInfo('Instance').members.GetAttribute.fn };
}

module.exports = { build, V, B, AREA };
