/*
 rbxl.js - reads a place or model file of Roblox (.rbxl, .rbxm) from the disk: every instance, its properties and the tree.
 Only for our own files, offline: the film is made from the very castle of the game (tools/film/README.md).

   const { read } = require('./rbxl.js');
   const place = read('backups/.../ForgottenLands_AutoRecovery.rbxl');   // { roots, all, strings }
   place.all[i] = { class, name, props, parent, children }

 CFrames come as [x,y,z, r00,r01,r02, r10,r11,r12, r20,r21,r22], vectors as arrays, enums and brick colours as numbers.
*/
const fs = require('fs');
const zlib = require('zlib');

function lz4(src, size) {
	const out = Buffer.allocUnsafe(size);
	let i = 0, o = 0;
	while (i < src.length) {
		const token = src[i++];
		let n = token >> 4;
		if (n === 15) { let b; do { b = src[i++]; n += b; } while (b === 255); }
		src.copy(out, o, i, i + n);
		i += n; o += n;
		if (i >= src.length) break;
		const back = src[i] | (src[i + 1] << 8);
		i += 2;
		let m = token & 15;
		if (m === 15) { let b; do { b = src[i++]; m += b; } while (b === 255); }
		m += 4;
		let from = o - back;
		for (let k = 0; k < m; k++) out[o++] = out[from++];
	}
	return out;
}

class Reader {
	constructor(b) { this.b = b; this.p = 0; }
	u8() { return this.b[this.p++]; }
	u32() { const v = this.b.readUInt32LE(this.p); this.p += 4; return v; }
	i32() { const v = this.b.readInt32LE(this.p); this.p += 4; return v; }
	f32() { const v = this.b.readFloatLE(this.p); this.p += 4; return v; }
	f64() { const v = this.b.readDoubleLE(this.p); this.p += 8; return v; }
	bytes(n) { const v = this.b.subarray(this.p, this.p + n); this.p += n; return v; }
	str() { return this.bytes(this.u32()); }
	// n numbers of four bytes, their bytes laid out by place (all the high bytes first)
	words(n) {
		const { b, p } = this, out = new Uint32Array(n);
		for (let i = 0; i < n; i++) out[i] = ((b[p + i] << 24) | (b[p + n + i] << 16) | (b[p + 2 * n + i] << 8) | b[p + 3 * n + i]) >>> 0;
		this.p += 4 * n;
		return out;
	}
	ints(n) { const w = this.words(n), out = new Int32Array(n); for (let i = 0; i < n; i++) out[i] = (w[i] >>> 1) ^ -(w[i] & 1); return out; }
	refs(n) { const v = this.ints(n); for (let i = 1; i < n; i++) v[i] += v[i - 1]; return v; }
	floats(n) {
		const w = this.words(n);
		for (let i = 0; i < n; i++) w[i] = ((w[i] >>> 1) | (w[i] << 31)) >>> 0;
		return new Float32Array(w.buffer);
	}
}

// the 24 turns that Roblox writes as one number
function turnOf(id) {
	const n = [[1, 0, 0], [0, 1, 0], [0, 0, 1], [-1, 0, 0], [0, -1, 0], [0, 0, -1]];
	const x = n[Math.floor((id - 1) / 6)], y = n[(id - 1) % 6];
	const z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]];
	return [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]];
}

function vectors(r, n) {
	const x = r.floats(n), y = r.floats(n), z = r.floats(n), out = new Array(n);
	for (let i = 0; i < n; i++) out[i] = [x[i], y[i], z[i]];
	return out;
}

function frames(r, n) {
	const turns = new Array(n);
	for (let i = 0; i < n; i++) {
		const id = r.u8();
		if (id === 0) { const m = []; for (let k = 0; k < 9; k++) m.push(r.f32()); turns[i] = m; } else turns[i] = turnOf(id);
	}
	const at = vectors(r, n);
	return at.map((p, i) => [...p, ...turns[i]]);
}

function values(r, type, n, shared) {
	const out = new Array(n);
	switch (type) {
		case 0x01: for (let i = 0; i < n; i++) out[i] = r.str(); return out;
		case 0x02: for (let i = 0; i < n; i++) out[i] = r.u8() !== 0; return out;
		case 0x03: return Array.from(r.ints(n));
		case 0x04: return Array.from(r.floats(n));
		case 0x05: for (let i = 0; i < n; i++) out[i] = r.f64(); return out;
		case 0x06: { const s = r.floats(n), o = r.ints(n); for (let i = 0; i < n; i++) out[i] = [s[i], o[i]]; return out; }
		case 0x07: { const a = r.floats(n), b = r.floats(n), c = r.ints(n), d = r.ints(n); for (let i = 0; i < n; i++) out[i] = [a[i], c[i], b[i], d[i]]; return out; }
		case 0x09: case 0x0a: for (let i = 0; i < n; i++) out[i] = r.u8(); return out;
		case 0x0b: case 0x12: return Array.from(r.words(n));
		case 0x0c: case 0x0e: return vectors(r, n);
		case 0x0d: { const x = r.floats(n), y = r.floats(n); for (let i = 0; i < n; i++) out[i] = [x[i], y[i]]; return out; }
		case 0x10: return frames(r, n);
		case 0x13: return Array.from(r.refs(n));
		case 0x15: for (let i = 0; i < n; i++) { const k = r.u32(), v = []; for (let j = 0; j < k; j++) v.push([r.f32(), r.f32(), r.f32()]); out[i] = v; } return out;
		case 0x16: for (let i = 0; i < n; i++) { const k = r.u32(), v = []; for (let j = 0; j < k; j++) v.push([r.f32(), r.f32(), r.f32(), r.f32(), r.f32()]); out[i] = v; } return out;
		case 0x17: for (let i = 0; i < n; i++) out[i] = [r.f32(), r.f32()]; return out;
		case 0x1a: { const a = r.bytes(n), b = r.bytes(n), c = r.bytes(n); for (let i = 0; i < n; i++) out[i] = [a[i] / 255, b[i] / 255, c[i] / 255]; return out; }
		case 0x1c: { const w = r.words(n); for (let i = 0; i < n; i++) out[i] = shared[w[i]]; return out; }
		case 0x1e: { // a CFrame that may not be there (the pivot of a model): the frames, then which of them count
			r.u8();
			const at = frames(r, n);
			r.u8();
			for (let i = 0; i < n; i++) out[i] = r.u8() !== 0 ? at[i] : null;
			return out;
		}
		case 0x22: { // Content: what kind each is, then the addresses, then objects
			const kinds = r.ints(n), k = r.u32(), uris = [];
			for (let i = 0; i < k; i++) uris.push(r.str().toString('utf8'));
			let j = 0;
			for (let i = 0; i < n; i++) out[i] = kinds[i] === 1 ? uris[j++] : null;
			return out;
		}
		default: return null; // not needed for a picture
	}
}

const TEXT = new Set(['Name', 'MeshId', 'TextureID', 'TextureId', 'MeshContent', 'TextureContent', 'Texture', 'ColorMap', 'NormalMap', 'RoughnessMap', 'MetalnessMap', 'MaterialVariantSerialized', 'BaseMaterial']);

function read(file, wanted) {
	const b = Buffer.isBuffer(file) ? file : fs.readFileSync(file);
	if (b.toString('latin1', 0, 8) !== '<roblox!') throw new Error('not a place file');
	let p = 32;
	const classes = new Map(), byRef = new Map(), all = [];
	let shared = [];
	const unread = {};
	while (p < b.length) {
		const name = b.toString('latin1', p, p + 4).replace(/\0/g, '');
		const packed = b.readUInt32LE(p + 4), size = b.readUInt32LE(p + 8);
		p += 16;
		let data;
		if (packed === 0) { data = b.subarray(p, p + size); p += size; } else {
			const raw = b.subarray(p, p + packed);
			data = raw.length > 4 && raw.readUInt32LE(0) === 0xfd2fb528 ? zlib.zstdDecompressSync(raw) : lz4(raw, size);
			p += packed;
		}
		if (name === 'END') break;
		const r = new Reader(data);
		if (name === 'SSTR') {
			r.u32();
			const n = r.u32();
			for (let i = 0; i < n; i++) { r.bytes(16); shared.push(Buffer.from(r.str())); }
		} else if (name === 'INST') {
			const id = r.u32(), cls = r.str().toString('latin1');
			r.u8();
			const n = r.u32(), refs = r.refs(n), list = [];
			for (let i = 0; i < n; i++) {
				const o = { class: cls, name: cls, props: {}, parent: null, children: [], ref: refs[i] };
				byRef.set(refs[i], o); list.push(o); all.push(o);
			}
			classes.set(id, { cls, list });
		} else if (name === 'PROP') {
			const c = classes.get(r.u32()), prop = r.str().toString('latin1');
			if (r.p >= data.length) continue;
			const type = r.u8();
			if (wanted && prop !== 'Name' && !wanted(c.cls, prop)) continue;
			const v = values(r, type, c.list.length, shared);
			if (!v) { unread[type.toString(16)] = (unread[type.toString(16)] || 0) + 1; continue; }
			for (let i = 0; i < v.length; i++) {
				let one = v[i];
				if (TEXT.has(prop) && Buffer.isBuffer(one)) one = one.toString('utf8');
				if (prop === 'Name') c.list[i].name = one; else c.list[i].props[prop] = one;
			}
		} else if (name === 'PRNT') {
			r.u8();
			const n = r.u32(), kids = r.refs(n), parents = r.refs(n);
			for (let i = 0; i < n; i++) {
				const k = byRef.get(kids[i]), q = byRef.get(parents[i]);
				if (k && q) { k.parent = q; q.children.push(k); }
			}
		}
	}
	for (const o of all) for (const k in o.props) if (typeof o.props[k] === 'number' && REFS.has(k)) o.props[k] = byRef.get(o.props[k]) || null;
	return { all, roots: all.filter((o) => !o.parent), unread };
}
const REFS = new Set(['PrimaryPart', 'Part0', 'Part1', 'Part0Internal', 'Part1Internal', 'Attachment0', 'Attachment1', 'Adornee']); // (Internal: a WeldConstraint's)

function path(o) { const s = []; for (; o; o = o.parent) s.unshift(o.name); return s.join('.'); }
function find(root, dotted) { let o = root; for (const n of dotted.split('.')) { o = o && o.children.find((c) => c.name === n); } return o; }
function each(o, fn) { fn(o); for (const c of o.children) each(c, fn); }

module.exports = { read, path, find, each };
