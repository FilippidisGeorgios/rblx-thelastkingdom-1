/*
 export_bodies.js - where each piece of each of the dead (and of the living) sits, out of a place file.
   node tools/film/export_bodies.js <place.rbxl> <found.json> <out.json>
 found.json: { meshId: file } of the meshes that lie on this computer; the out file has, for every body of fifteen pieces under
 ServerStorage.Assets, the mesh, the place and the size of each piece. Only the file on this computer is read.
*/
const fs = require('fs');
const { read, each } = require('./rbxl.js');
const [file, foundFile, outFile] = process.argv.slice(2);
if (!outFile) { console.error('node tools/film/export_bodies.js <place.rbxl> <found.json> <out.json>'); process.exit(1); }

const WANTED = ['MeshContent', 'CFrame', 'size', 'InitialSize', 'ColorMapContent', 'NormalMapContent'];
const PIECES = ['Head', 'UpperTorso', 'LowerTorso', ...['Left', 'Right'].flatMap((s) => ['UpperArm', 'LowerArm', 'Hand', 'UpperLeg', 'LowerLeg', 'Foot'].map((p) => s + p))];
const id = (s) => (s || '').replace(/\D/g, '');

const place = read(file, (cls, prop) => WANTED.includes(prop));
const found = JSON.parse(fs.readFileSync(foundFile));
const assets = place.roots.find((o) => o.class === 'ServerStorage').children.find((c) => c.name === 'Assets');
const out = {};
each(assets, (m) => {
	if (m.class !== 'Model') return;
	const has = {};
	for (const c of m.children) if (c.class === 'MeshPart' && PIECES.includes(c.name)) has[c.name] = c;
	if (Object.keys(has).length < 10) return;
	const name = (m.parent ? m.parent.name + '/' : '') + m.name;
	console.log(name, Object.values(has).filter((o) => found[id(o.props.MeshContent)]).length + '/' + Object.keys(has).length, 'pieces with a mesh here');
	out[name] = { parts: Object.fromEntries(Object.entries(has).map(([n, o]) => [n, { mesh: id(o.props.MeshContent), cf: o.props.CFrame, size: o.props.size, init: o.props.InitialSize }])) };
});
fs.writeFileSync(outFile, JSON.stringify(out));
