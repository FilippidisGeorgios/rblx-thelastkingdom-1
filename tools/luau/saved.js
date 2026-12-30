'use strict';
/*
	saved.js - brings things of a SAVED place (.rbxl) into the offline place: the castle, the marks, the bodies on their shelf.

		const { open } = require('./tools/luau/place.js');
		const { saved } = require('./tools/luau/saved.js');
		const place = open('world'), castle = saved('ForgottenLands');       // the newest of backups/ with that name
		castle.into(place, 'Workspace.Gameplay.Battleground.Decorations.Area4.Catacombs');
		castle.into(place, 'ServerStorage.Assets.TombKit');

	What stands above the thing in the tree is made too (alone, without its other children). Properties, attributes, tags and
	references come along; what the offline engine does not know is left out. The file is read once (5 seconds for the castle) and
	is kept until `forget()`: a long run says that when it has what it needs, for a read castle takes half a gigabyte.

	Whoever needs only some things of it, again and again, says which:
		const castle = part('ForgottenLands', ['Workspace.Terrain', 'ServerStorage.Assets.TombKit']);
	The first time they are cut out of the file and laid in the temporary folder; from then on that takes no time and no memory.
	The earth is one lump of voxels: tools/luau/earth.js.
*/
const { execFileSync } = require('node:child_process');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const v8 = require('node:v8');
const { read } = require('../film/rbxl.js');
const X = require('./roblox.js');

const ROOT = path.resolve(__dirname, '..', '..');
const ALIAS = { size: 'Size', Color3uint8: 'Color', shape: 'Shape', MaterialVariantSerialized: 'MaterialVariant', Health_XML: 'Health', MeshContent: 'MeshId', TextureContent: 'TextureID', WorldPivotData: 'WorldPivot', Part0Internal: 'Part0', Part1Internal: 'Part1' };
const SKIP = new Set(['AttributesSerialize', 'Tags', 'Name', 'UniqueId', 'HistoryId', 'SourceAssetId', 'DefinesCapabilities', 'Capabilities', 'ScriptGuid']);

/* Attributes as Roblox writes them: a count, then name, kind, value. */
function attributes(b) {
	const out = {};
	if (!b || b.length < 4) return out;
	let p = 0;
	const u32 = () => { const v = b.readUInt32LE(p); p += 4; return v; }, f32 = () => { const v = b.readFloatLE(p); p += 4; return v; };
	const str = () => { const n = u32(), s = b.toString('latin1', p, p + n); p += n; return s; };
	const v3 = () => new X.Vector3(f32(), f32(), f32());
	for (let n = u32(); n > 0; n--) {
		const name = str(), kind = b[p++];
		switch (kind) {
			case 0x02: out[name] = str(); break;
			case 0x03: out[name] = b[p++] !== 0; break;
			case 0x04: out[name] = b.readInt32LE(p); p += 4; break;
			case 0x05: out[name] = f32(); break;
			case 0x06: out[name] = b.readDoubleLE(p); p += 8; break;
			case 0x09: out[name] = new X.UDim(f32(), b.readInt32LE((p += 4) - 4)); break;
			case 0x0e: u32(); break; // a brick colour: nobody here uses one
			case 0x0f: out[name] = new X.Color3(f32(), f32(), f32()); break;
			case 0x10: out[name] = new X.Vector2(f32(), f32()); break;
			case 0x11: out[name] = v3(); break;
			case 0x14: {
				const at = [f32(), f32(), f32()], id = b[p++];
				const turn = id === 0 ? Array.from({ length: 9 }, f32) : turnOf(id);
				out[name] = new X.CFrame(...at, ...turn);
				break;
			}
			case 0x1b: out[name] = new X.NumberRange(f32(), f32()); break;
			default: return out; // (from here on nothing can be read)
		}
	}
	return out;
}
function turnOf(id) {
	const n = [[1, 0, 0], [0, 1, 0], [0, 0, 1], [-1, 0, 0], [0, -1, 0], [0, 0, -1]];
	const x = n[Math.floor((id - 1) / 6)], y = n[(id - 1) % 6];
	const z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]];
	return [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]];
}

/* A value of the file as the offline engine keeps it; undefined when it means nothing here. */
function value(m, v) {
	if (v === null || v === undefined) return undefined;
	switch (m.type) {
		case 'Vector3': return Array.isArray(v) ? new X.Vector3(...v) : undefined;
		case 'Vector2': return Array.isArray(v) ? new X.Vector2(...v) : undefined;
		case 'CFrame': return Array.isArray(v) ? new X.CFrame(...v) : undefined;
		case 'Color3': return Array.isArray(v) ? new X.Color3(...v) : undefined;
		case 'UDim2': return Array.isArray(v) ? new X.UDim2(new X.UDim(v[0], v[1]), new X.UDim(v[2], v[3])) : undefined;
		case 'UDim': return Array.isArray(v) ? new X.UDim(...v) : undefined;
		case 'NumberRange': return Array.isArray(v) ? new X.NumberRange(...v) : undefined;
		case 'Float32': case 'Float64': case 'Int32': case 'Int64': case 'Enum': return typeof v === 'number' ? v : undefined;
		case 'Bool': return typeof v === 'boolean' ? v : undefined;
		case 'String': case 'ContentId': return Buffer.isBuffer(v) ? v.toString('latin1') : typeof v === 'string' ? Buffer.from(v, 'utf8').toString('latin1') : undefined;
		default: return undefined;
	}
}

const files = new Map();
function fileNamed(name) {
	let file = name;
	if (!fs.existsSync(file)) {
		const all = [];
		for (const d of fs.readdirSync(path.join(ROOT, 'backups'), { withFileTypes: true })) {
			if (d.isDirectory()) for (const f of fs.readdirSync(path.join(ROOT, 'backups', d.name))) if (f.startsWith(name) && f.endsWith('.rbxl')) all.push(path.join(ROOT, 'backups', d.name, f));
		}
		file = all.sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs)[0];
		if (file === undefined) throw new Error(`no saved place ${name} in backups/`);
	}
	return file;
}
function saved(name) {
	const file = fileNamed(name);
	if (!files.has(file)) files.set(file, new Saved(read(file)));
	return files.get(file);
}

class Saved {
	constructor(place) {
		this.place = place;
		this.made = new WeakMap(); // by world: what stands for each thing of the file
	}

	/* A thing of the file by its full name (dots between). */
	find(full) {
		let list = this.place.roots, o;
		for (const n of full.split('.')) { o = list.find((c) => c.name === n || (c.class === n && !c.parent)); if (!o) return undefined; list = o.children; }
		return o;
	}

	/*
		Puts the thing with this full name into the place, where it stood. `keep(o)` false: not this one and nothing in it.
		Gives the instance (or undefined when the file has no such thing).
	*/
	into(place, full, keep = () => true) {
		const { world } = place;
		if (!this.made.has(world)) this.made.set(world, new Map());
		const made = this.made.get(world), refs = [];
		const names = full.split('.');
		let list = this.place.roots, parent = null, o;
		for (let k = 0; k < names.length; k++) {
			o = list.find((c) => c.name === names[k] || (k === 0 && c.class === names[k]));
			if (!o) return undefined;
			list = o.children;
			if (k === names.length - 1) break;
			parent = k === 0 ? world.service(o.class) : made.get(o) || (parent && X.childNamed(parent, Buffer.from(o.name, 'utf8').toString('latin1'))) || this.make(world, o, parent, made, refs);
			made.set(o, parent);
		}
		const go = (thing, into) => {
			if (!keep(thing)) return undefined;
			const one = made.get(thing) || this.make(world, thing, into, made, refs);
			if (one) for (const c of thing.children) go(c, one);
			return one;
		};
		const top = go(o, parent);
		for (const [one, name, to] of refs) { const other = made.get(to); if (other) X.write(one, one.$class.members[name], other); }
		return top;
	}

	make(world, o, parent, made, refs) {
		const info = X.classInfo(o.class);
		if (info === null || /Script$/.test(o.class)) return undefined;
		const one = world.create(o.class, null);
		one.$name = Buffer.from(o.name, 'utf8').toString('latin1');
		const later = [];
		for (const [key, v] of Object.entries(o.props)) {
			const name = ALIAS[key] || key, m = info.members[name];
			if (SKIP.has(key) || m === undefined || m.fn !== undefined || m.type === undefined || m.readOnly) continue;
			if (m.type === 'Ref') { if (v && typeof v === 'object') refs.push([one, name, v]); continue; }
			const x = value(m, v);
			if (x !== undefined) later.push([name, m, x]);
		}
		// (the size before the place: a part grows about its middle)
		later.sort((a, b) => (a[0] === 'CFrame') - (b[0] === 'CFrame'));
		for (const [, m, x] of later) { try { X.write(one, m, x); } catch { /* a value this engine does not take */ } }
		const set = info.members.SetAttribute.fn;
		for (const [name, v] of Object.entries(attributes(o.props.AttributesSerialize))) if (v !== undefined && !name.startsWith('RBX')) set(one, name, v); // (Roblox keeps names with RBX to itself)
		if (o.props.Tags && o.props.Tags.length) for (const t of o.props.Tags.toString('latin1').split('\0')) if (t) info.members.AddTag.fn(one, t);
		if (parent) X.setParent(one, parent);
		made.set(o, one);
		return one;
	}
}

/* Only these things of a place, by their full names, with all that is in them (what they refer to outside is lost). */
const CUT = 2; // another number when what is written changes (2: the welds too)
function part(name, wanted) {
	const file = fileNamed(name), was = fs.statSync(file);
	const key = crypto.createHash('sha1').update(JSON.stringify([CUT, file, was.mtimeMs, was.size, [...wanted].sort()])).digest('hex').slice(0, 20);
	const at = path.join(os.tmpdir(), 'tlk_parts', `${path.basename(file, '.rbxl')}_${key}.bin`);
	// (by a process of its own: the half gigabyte goes with it)
	if (!fs.existsSync(at)) execFileSync(process.execPath, ['--max-old-space-size=2600', __filename, 'cut', file, at, ...wanted], { stdio: ['ignore', 'inherit', 'inherit'] });
	const list = v8.deserialize(fs.readFileSync(at));
	for (const o of list) { o.children = []; o.parent = null; }
	for (const o of list) {
		if (o.up >= 0) { o.parent = list[o.up]; o.parent.children.push(o); }
		for (const k in o.props) { const v = o.props[k]; if (v && v.$at !== undefined) o.props[k] = list[v.$at]; }
	}
	return new Saved({ all: list, roots: list.filter((o) => !o.parent) });
}

function cut(file, at, wanted) {
	const whole = new Saved(read(file)), index = new Map(), list = [];
	const add = (o) => {
		if (index.has(o)) return index.get(o);
		const up = o.parent ? add(o.parent) : -1;
		index.set(o, list.length);
		list.push({ class: o.class, name: o.name, props: o.props, up });
		return index.get(o);
	};
	const all = (o) => { add(o); o.children.forEach(all); };
	for (const one of wanted) { const o = whole.find(one); if (!o) throw new Error(`${one} is not in ${file}`); all(o); }
	for (const o of list) {
		const props = {};
		for (const [k, v] of Object.entries(o.props)) props[k] = v && typeof v === 'object' && v.children ? (index.has(v) ? { $at: index.get(v) } : null) : v;
		o.props = props;
	}
	fs.mkdirSync(path.dirname(at), { recursive: true });
	fs.writeFileSync(`${at}.${process.pid}`, v8.serialize(list));
	fs.renameSync(`${at}.${process.pid}`, at);
}

/* The files that were read are half a gigabyte in memory: whoever has taken what they need says so. */
function forget() { files.clear(); }

module.exports = { saved, part, fileOf: saved, forget, attributes };

if (require.main === module && process.argv[2] === 'cut') cut(process.argv[3], process.argv[4], process.argv.slice(5));
