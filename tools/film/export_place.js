/*
 export_place.js - takes the world out of a place file, so that Blender can light and film the very castle of the game.
   node tools/film/export_place.js <place.rbxl> <out folder>
 Writes  world.json (names, materials, lights, fires), parts.f32, meshes.f32, terrain.json + terrain.bin.
 Nothing is asked of Roblox: only the file on this computer is read. Units stay studs, axes stay Roblox's (y up).
*/
const fs = require('fs');
const { read, path, each } = require('./rbxl.js');
const [file, out] = process.argv.slice(2);
fs.mkdirSync(out, { recursive: true });
const place = read(file);
const world = place.roots.find((o) => o.class === 'Workspace');

const list = () => { const at = new Map(), all = []; return { all, of(v) { const k = v == null ? '' : String(v); if (!at.has(k)) { at.set(k, all.length); all.push(k); } return at.get(k); } }; };
const names = list(), variants = list(), groups = list(), meshIds = list(), looks = list();
variants.of('');
const id = (s) => (s || '').replace(/\D/g, '');

const parts = [], meshes = [], lights = [], fires = [], bodies = [];
const SHAPE = { Part: (o) => o.props.shape ?? 1, WedgePart: () => 3, CornerWedgePart: () => 4, UnionOperation: () => 9 };

function group(o) {
	const p = [];
	for (let q = o.parent; q && q !== world; q = q.parent) p.unshift(q.name);
	return p.slice(0, 6).join('/');
}

function common(o) {
	const p = o.props;
	return [...p.CFrame, ...p.size, ...(p.Color3uint8 || [0.6, 0.6, 0.6]), p.Transparency || 0, p.Material || 256, variants.of(p.MaterialVariantSerialized || ''), p.Reflectance || 0, groups.of(group(o)), names.of(o.name)];
}

each(world, (o) => {
	const p = o.props;
	if (p.CFrame && p.size && o.class !== 'Terrain') {
		if (o.class === 'MeshPart') {
			const sa = o.children.find((c) => c.class === 'SurfaceAppearance');
			const look = sa ? 'S' + [sa.props.ColorMapContent, sa.props.NormalMapContent, sa.props.RoughnessMapContent, sa.props.MetalnessMapContent].map(id).join('/') + '/' + (sa.props.AlphaMode || 0) + '/' + (sa.props.Color || [1, 1, 1]).map((x) => x.toFixed(3)).join(',') : p.TextureContent ? 'T' + id(p.TextureContent) : '';
			meshes.push([...common(o), meshIds.of(id(p.MeshContent)), ...p.InitialSize, looks.of(look)]);
		} else if (SHAPE[o.class]) {
			const sm = o.children.find((c) => c.class === 'SpecialMesh');
			parts.push([...common(o), sm ? 20 + (sm.props.MeshType || 0) : SHAPE[o.class](o), ...(sm && sm.props.Scale ? sm.props.Scale : [1, 1, 1])]);
		}
	}
	if (o.class === 'PointLight' || o.class === 'SpotLight' || o.class === 'SurfaceLight') {
		let h = o.parent;
		const off = h.class === 'Attachment' ? h.props.CFrame : null;
		if (h.class === 'Attachment') h = h.parent;
		if (h && h.props.CFrame) lights.push({ kind: o.class, name: o.name, on: p.Enabled !== false, at: h.props.CFrame, off, range: p.Range, bright: p.Brightness, color: p.Color, shadow: p.Shadows, angle: p.Angle, face: p.Face, host: h.name, group: group(h) });
	}
	if (o.class === 'Fire' || o.class === 'ParticleEmitter') {
		let h = o.parent;
		if (h && h.class === 'Attachment') h = h.parent;
		if (h && h.props.CFrame) fires.push({ kind: o.class, name: o.name, on: p.Enabled !== false, at: h.props.CFrame, size: h.props.size, host: h.name, group: group(h), color: p.Color, texture: p.Texture || p.TextureContent || null });
	}
});

const write = (name, rows) => {
	const n = rows.length, w = n ? rows[0].length : 0, a = new Float32Array(n * w);
	rows.forEach((r, i) => { if (r.length !== w) throw new Error(name + ' row ' + i + ' has ' + r.length + ' not ' + w); a.set(r, i * w); });
	fs.writeFileSync(`${out}/${name}.f32`, Buffer.from(a.buffer));
	return { n, w };
};
const info = { parts: write('parts', parts), meshes: write('meshes', meshes) };

// ------------------------------------------------------------------ the ground: 32 x 32 x 32 cells of 4 studs in a piece
const terrain = place.all.find((o) => o.class === 'Terrain');
if (terrain && terrain.props.SmoothGrid && terrain.props.SmoothGrid.length > 2) {
	const s = terrain.props.SmoothGrid, chunks = [], body = [];
	let p = 2, cx = 0, cy = 0, cz = 0;
	const word = (i) => (s[p + i] << 24 | s[p + 3 + i] << 16 | s[p + 6 + i] << 8 | s[p + 9 + i]) | 0;
	while (p < s.length - 12) {
		cx += word(0); cy += word(1); cz += word(2); p += 12;
		const m = Buffer.alloc(32768), a = Buffer.alloc(32768), w = Buffer.alloc(32768);
		let i = 0, full = true, empty = true;
		while (i < 32768) {
			const b = s[p++], k = b & 63;
			let occ = k ? 255 : 0, n = 1, wet = 0;
			if (b & 64) occ = s[p++];
			if (b & 128) { const c = s[p++]; if (c === 0) wet = s[p++]; else n = c + 1; } // nothing said of how many: the cell holds water as well
			if (k === 1) { wet = occ; occ = 0; }
			if (occ !== 255) full = false;
			if (occ || wet) empty = false;
			m.fill(k, i, i + n); a.fill(occ, i, i + n); if (wet) w.fill(wet, i, i + n);
			i += n;
		}
		if (i !== 32768) throw new Error('the ground does not read');
		chunks.push([cx, cy, cz, empty ? 0 : full ? 2 : 1]);
		if (!empty) body.push(m, a, w);
	}
	fs.writeFileSync(`${out}/terrain.bin`, Buffer.concat(body));
	fs.writeFileSync(`${out}/terrain.json`, JSON.stringify({ chunks, colors: terrain.props.MaterialColors ? terrain.props.MaterialColors.toString('base64') : null, water: terrain.props.WaterColor }));
	info.terrain = chunks.length;
}

const lighting = place.roots.find((o) => o.class === 'Lighting');
const plain = (o) => Object.fromEntries(Object.entries(o.props).filter(([, v]) => !Buffer.isBuffer(v)));
fs.writeFileSync(`${out}/world.json`, JSON.stringify({
	names: names.all, variants: variants.all, groups: groups.all, meshIds: meshIds.all, looks: looks.all, lights, fires, info,
	lighting: { ...plain(lighting), kids: lighting.children.map((c) => ({ class: c.class, ...plain(c) })) },
	tiles: Object.fromEntries(place.all.filter((o) => o.class === 'MaterialVariant').map((o) => [o.name, { base: o.props.BaseMaterial, tile: o.props.StudsPerTile, color: id(o.props.ColorMapContent), normal: id(o.props.NormalMapContent), rough: id(o.props.RoughnessMapContent), metal: id(o.props.MetalnessMapContent) }])),
}));
console.log(info, 'lights', lights.length, 'fires', fires.length, 'groups', groups.all.length, 'meshes used', meshIds.all.length, 'looks', looks.all.length);
