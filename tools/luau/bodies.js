'use strict';
/*
	bodies.js - the game's own one-piece bodies as they stand just now, for the offline camera (look.js, theatre.js).

		const { bodies } = require('./tools/luau/bodies.js');
		const all = bodies(folder);                 // holds bodies.json and mesh/<asset>.npz (tools/film/README.md)
		const m = all.stand(place, model);          // { pos, nrm, idx, tone }: the whole skin of it in the world, bent by its joints

	The model is one of ServerStorage.Assets.Undead (tools/luau/saved.js brings it): fifteen MeshParts on Motor6Ds, bones for the
	fingers. What its joints say (C0, Transform, C1) is worked out here, so nothing has to move the parts first. A mesh is one body
	standing with its arms out, every bone turned like the world: a point goes with its bones from there to where they are now. (The
	joints of the place rest otherwise: the dead are saved in their stoop.) A mesh that is not on this computer is lent by its twin
	on the other side or by another body. Points nearer than `cell` studs become one: these meshes have a hundred thousand
	triangles, a small picture needs a fifth of them.
*/
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const X = require('./roblox.js');

const LEND = ['dead_burned', 'dead_buried', 'dead_guard', 'dead_gravedigger', 'dead_starved', 'dead_spearman', 'dead_soldier', 'dead_scullion', 'dead_villager', 'dead_archer', 'dead_huntsman', 'dead_doctor'];
const NEXT = { UpperTorso: 'Head', LeftUpperArm: 'LeftLowerArm', LeftLowerArm: 'LeftHand', LeftHand: 'LeftHandMiddle2', RightUpperArm: 'RightLowerArm', RightLowerArm: 'RightHand', RightHand: 'RightHandMiddle2', LeftUpperLeg: 'LeftLowerLeg', LeftLowerLeg: 'LeftFoot', LeftFoot: 'LeftToeBase', RightUpperLeg: 'RightLowerLeg', RightLowerLeg: 'RightFoot', RightFoot: 'RightToeBase', Head: 'HeadBase', LowerTorso: 'UpperTorso' };
const TONE = { bone: [150, 137, 116], flesh: [128, 118, 105], cloth: [94, 85, 74], dark: [58, 55, 55], grey: [106, 104, 100], red: [80, 60, 56], leather: [76, 62, 52] }; // sRGB
const DRESS = {
	dead_guard: { Head: 'bone', Torso: 'red', Hand: 'flesh', Arm: 'grey', Leg: 'cloth', Foot: 'leather' },
	dead_buried: { Head: 'bone', Torso: 'grey', Hand: 'flesh', Arm: 'flesh', Leg: 'cloth', Foot: 'flesh' },
	dead_doctor: { Head: 'bone', Torso: 'dark', Hand: 'bone', Arm: 'dark', Leg: 'dark', Foot: 'leather' },
	dead_huntsman: { Head: 'dark', Torso: 'dark', Hand: 'flesh', Arm: 'dark', Leg: 'dark', Foot: 'leather' },
	any: { Head: 'flesh', Torso: 'cloth', Hand: 'flesh', Arm: 'cloth', Leg: 'dark', Foot: 'leather' },
};
const otherSide = (b) => (b.startsWith('Left') ? `Right${b.slice(4)}` : b.startsWith('Right') ? `Left${b.slice(5)}` : b);

/* The arrays of a .npz file: { name: { data, shape } }. */
function npz(file) {
	const b = fs.readFileSync(file), out = {};
	let e = b.length - 22;
	while (b.readUInt32LE(e) !== 0x06054b50) e--;
	for (let n = b.readUInt16LE(e + 10), p = b.readUInt32LE(e + 16); n > 0; n--) {
		const how = b.readUInt16LE(p + 10), size = b.readUInt32LE(p + 20), nl = b.readUInt16LE(p + 28), at = b.readUInt32LE(p + 42), name = b.toString('latin1', p + 46, p + 46 + nl).replace(/\.npy$/, '');
		const from = at + 30 + b.readUInt16LE(at + 26) + b.readUInt16LE(at + 28);
		let d = b.subarray(from, from + size);
		if (how === 8) d = zlib.inflateRawSync(d);
		const wide = d[6] === 1 ? 2 : 4, hl = wide === 2 ? d.readUInt16LE(8) : d.readUInt32LE(8), head = d.toString('latin1', 8 + wide, 8 + wide + hl), body = Buffer.from(d.subarray(8 + wide + hl));
		const kind = /'descr': '([^']+)'/.exec(head)[1], shape = (/'shape': \(([^)]*)\)/.exec(head)[1].match(/\d+/g) || []).map(Number);
		const Of = { '<f4': Float32Array, '<i4': Int32Array, '<u4': Uint32Array }[kind];
		out[name] = { shape, data: Of ? new Of(body.buffer, body.byteOffset, body.length / 4) : body.toString('utf16le').replace(/\0/g, '') };
		p += 46 + nl + b.readUInt16LE(p + 30) + b.readUInt16LE(p + 32);
	}
	return out;
}

function bodies(folder, { cell = 0.05 } = {}) {
	const told = JSON.parse(fs.readFileSync(path.join(folder, 'bodies.json'), 'utf8')), read = new Map(), whole = new Map();

	/* A mesh in the space of its body, thinned out: { pos, nrm, idx, J: { bone: [x, y, z] }, names, ids, w } */
	function mesh(id) {
		if (read.has(id)) return read.get(id);
		const file = path.join(folder, 'mesh', `${id}.npz`);
		let m = null;
		if (fs.existsSync(file)) {
			const s = npz(file);
			if (s.bones) {
				let text = s.bones.data;
				if (!text.startsWith('[')) text = Buffer.from(text, 'latin1').toString('latin1'); // (never seen)
				const bones = JSON.parse(text), root = bones.find((b) => b[0] === 'HumanoidRootNode').at(-1), J = {};
				for (const b of bones) J[b[0]] = b.at(-1).map((v, k) => v - root[k]);
				m = thin(s, root, J, bones.map((b) => b[0]));
			}
		}
		read.set(id, m);
		return m;
	}
	function thin(s, root, J, names) {
		const P = s.pos.data, N = s.nrm.data, I = s.idx.data, ids = s.sk_ids.data, w = s.sk_w.data, n = P.length / 3, to = new Uint32Array(n), cells = new Map(), sum = [];
		for (let i = 0; i < n; i++) {
			// (the two sides of a thin thing do not become one: the way a point faces counts too)
			const key = `${Math.round(P[i * 3] / cell)},${Math.round(P[i * 3 + 1] / cell)},${Math.round(P[i * 3 + 2] / cell)},${N[i * 3] > 0 ? 1 : 0}${N[i * 3 + 1] > 0 ? 1 : 0}${N[i * 3 + 2] > 0 ? 1 : 0}`;
			let c = cells.get(key);
			if (c === undefined) { c = sum.length; cells.set(key, c); sum.push({ n: 0, p: [0, 0, 0], v: [0, 0, 0], i }); }
			const q = sum[c];
			q.n++;
			for (let k = 0; k < 3; k++) { q.p[k] += P[i * 3 + k]; q.v[k] += N[i * 3 + k]; }
			to[i] = c;
		}
		const pos = new Float32Array(sum.length * 3), nrm = new Float32Array(sum.length * 3), ids2 = new Int32Array(sum.length * 4), w2 = new Float32Array(sum.length * 4), idx = [];
		sum.forEach((q, c) => {
			const l = Math.hypot(...q.v) || 1;
			let all = 0;
			for (let k = 0; k < 3; k++) { pos[c * 3 + k] = q.p[k] / q.n - root[k]; nrm[c * 3 + k] = q.v[k] / l; }
			for (let k = 0; k < 4; k++) all += Math.max(0, w[q.i * 4 + k]);
			for (let k = 0; k < 4; k++) { ids2[c * 4 + k] = ids[q.i * 4 + k]; w2[c * 4 + k] = Math.max(0, w[q.i * 4 + k]) / (all || 1); }
		});
		for (let t = 0; t < I.length; t += 3) { const a = to[I[t]], b = to[I[t + 1]], c = to[I[t + 2]]; if (a !== b && b !== c && a !== c) idx.push(a, b, c); }
		return { pos, nrm, idx: Uint32Array.from(idx), J, names, ids: ids2, w: w2 };
	}
	function mirrored(m) {
		if (!m) return null;
		const pos = m.pos.slice(), nrm = m.nrm.slice(), idx = m.idx.slice(), J = {};
		for (let i = 0; i < pos.length; i += 3) { pos[i] = -pos[i]; nrm[i] = -nrm[i]; }
		for (let i = 0; i < idx.length; i += 3) { const a = idx[i + 1]; idx[i + 1] = idx[i + 2]; idx[i + 2] = a; }
		for (const [k, v] of Object.entries(m.J)) J[otherSide(k)] = [-v[0], v[1], v[2]];
		return { ...m, pos, nrm, idx, J, names: m.names.map(otherSide) };
	}

	/* Whose skin it wears: its own name, or what it says itself (the attribute `BodyOf`: a body made anew from another, larger or
	   smaller; and on one of its limbs: this one is of yet another body). */
	const called = (thing, or) => { const of = X.classInfo('Instance').members.GetAttribute.fn(thing, 'BodyOf'); return typeof of === 'string' ? of : or; };
	const list = (name) => told[`Undead/${name}`] || told[`ZombieCandidates/${name}`];
	function made(model) {
		const name = called(model, String(model.$name)), parts = { ...list(name).parts };
		let key = name;
		for (const c of model.$children) { const of = X.isA(c, 'MeshPart') && called(c); if (of && parts[c.$name]) { parts[c.$name] = list(of).parts[c.$name]; key += `,${c.$name}=${of}`; } }
		return { name, parts, key };
	}

	/* Everything of one body that does not change: its pieces in its own space, and where its joints rest. */
	function body(model) {
		const { name, parts, key } = made(model);
		if (whole.has(key)) return whole.get(key);
		const pieces = [], J = {};
		const long = (p, q) => (p && q ? Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]) : 0);
		for (const p of Object.values(parts)) { const m = mesh(p.mesh); if (m) for (const [b, j] of Object.entries(m.J)) J[b] = J[b] || j; }
		for (const part of Object.keys(parts)) {
			let m = mesh(parts[part].mesh), own = true;
			if (!m && otherSide(part) !== part && parts[otherSide(part)]) m = mirrored(mesh(parts[otherSide(part)].mesh));
			for (const other of part.endsWith('UpperArm') ? ['dead_starved', ...LEND] : LEND) { // (its arm is whole; the others' end before the elbow)
				if (m) break;
				const o = told[`Undead/${other}`];
				if (!o || !o.parts[part]) continue;
				own = false;
				m = mesh(o.parts[part].mesh) || (otherSide(part) !== part ? mirrored(mesh(o.parts[otherSide(part)].mesh)) : null);
			}
			if (!m) continue;
			const k = parts[part].size.map((v, i) => v / parts[part].init[i]);
			let full = (k[0] + k[1] + k[2]) / 3;
			if (!own) { // as long as this one's own bone
				const mine = long(J[NEXT[part]], J[part]), theirs = long(m.J[NEXT[part]], m.J[part]);
				if (mine && theirs) full *= Math.max(0.8, Math.min(1.25, mine / theirs));
			}
			const dress = DRESS[name] || DRESS.any, kind = dress[Object.keys(dress).find((q) => part.includes(q))];
			pieces.push({ part, pos: m.pos, nrm: m.nrm, idx: m.idx, ids: m.ids, w: m.w, J: m.names.map((b) => m.J[b]), names: m.names, full, tone: TONE[kind] });
		}
		const b = { pieces, J };
		whole.set(key, b);
		return b;
	}

	/* The frame of every bone as it is now: where its joint is, turned as its part (or finger) is turned. */
	function frames(model) {
		const out = new Map(), parts = new Map(model.$children.filter((c) => X.isA(c, 'BasePart')).map((c) => [String(c.$name), c])), joints = [];
		for (const p of parts.values()) for (const j of p.$children) if (X.isA(j, 'Motor6D')) joints.push(j);
		const root = parts.get('HumanoidRootPart'), at = new Map([[root, X.cframeOf(root)]]);
		for (let more = true; more;) {
			more = false;
			for (const j of joints) {
				const a = X.prop(j, 'Part0'), b = X.prop(j, 'Part1');
				if (!at.has(a) || at.has(b)) continue;
				const c1 = X.prop(j, 'C1'), p = mul(mul(mul(at.get(a), X.prop(j, 'C0')), X.prop(j, 'Transform')), inv(c1));
				at.set(b, p);
				out.set(String(b.$name), mul(p, new X.CFrame(c1.X, c1.Y, c1.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)));
				more = true;
			}
		}
		const visit = (bone, from) => { const c = mul(mul(from, X.prop(bone, 'CFrame')), X.prop(bone, 'Transform')); out.set(String(bone.$name), c); for (const k of bone.$children) if (X.isA(k, 'Bone')) visit(k, c); };
		for (const [p, c] of at) for (const k of p.$children) if (X.isA(k, 'Bone')) visit(k, c);
		return out;
	}
	function mul(a, b) {
		const v = (r, c) => a[`$${r}0`] * b[`$0${c}`] + a[`$${r}1`] * b[`$1${c}`] + a[`$${r}2`] * b[`$2${c}`];
		return new X.CFrame(a.X + a.$00 * b.X + a.$01 * b.Y + a.$02 * b.Z, a.Y + a.$10 * b.X + a.$11 * b.Y + a.$12 * b.Z, a.Z + a.$20 * b.X + a.$21 * b.Y + a.$22 * b.Z, v(0, 0), v(0, 1), v(0, 2), v(1, 0), v(1, 1), v(1, 2), v(2, 0), v(2, 1), v(2, 2));
	}
	function inv(a) {
		return new X.CFrame(-(a.$00 * a.X + a.$10 * a.Y + a.$20 * a.Z), -(a.$01 * a.X + a.$11 * a.Y + a.$21 * a.Z), -(a.$02 * a.X + a.$12 * a.Y + a.$22 * a.Z), a.$00, a.$10, a.$20, a.$01, a.$11, a.$21, a.$02, a.$12, a.$22);
	}
	const flat = (c) => [c.$00, c.$01, c.$02, c.X, c.$10, c.$11, c.$12, c.Y, c.$20, c.$21, c.$22, c.Z];

	/* The pieces of a body as it stands now, each { pos, nrm, idx, tone } in the world. */
	function stand(model) {
		const b = body(model), now = frames(model), out = [], own = called(model) && made(model).parts;
		const unseen = new Set(model.$children.filter((c) => X.isA(c, 'BasePart') && X.prop(c, 'Transparency') > 0.9).map((c) => String(c.$name))); // (what a fright has hidden of a body: Fear/Arms.bare)
		for (const p of b.pieces) {
			if (unseen.has(p.part)) continue;
			const limb = own && model.$children.find((c) => String(c.$name) === p.part), n = p.pos.length / 3, pos = new Float32Array(n * 3), nrm = new Float32Array(n * 3);
			const s1 = p.full * (limb ? X.prop(limb, 'Size').Y / own[p.part].size[1] : 1);
			// (a limb whose painted skin was taken off has the plain colour of its part)
			const c0 = limb && !limb.$children.some((c) => X.isA(c, 'SurfaceAppearance')) ? X.prop(limb, 'Color') : null, tone = c0 ? [c0.R * 255, c0.G * 255, c0.B * 255] : p.tone;
			// (a bone the model has not: the end of a finger goes with the one before it)
			const M = p.names.map((name, i) => {
				const known = [name, name.replace(/3$/, '2'), p.part].find((q) => now.has(q)), c = flat(now.get(known)), j = p.J[p.names.indexOf(known)] || p.J[i];
				return c.map((v, q) => (q % 4 < 3 ? v * s1 : v - s1 * (c[q - 3] * j[0] + c[q - 2] * j[1] + c[q - 1] * j[2])));
			});
			for (let i = 0; i < n; i++) {
				const x = p.pos[i * 3], y = p.pos[i * 3 + 1], z = p.pos[i * 3 + 2], u = p.nrm[i * 3], v = p.nrm[i * 3 + 1], s = p.nrm[i * 3 + 2];
				for (let k = 0; k < 4; k++) {
					const w = p.w[i * 4 + k], m = M[p.ids[i * 4 + k]];
					if (w <= 0 || !m) continue;
					for (let r = 0; r < 3; r++) { pos[i * 3 + r] += w * (m[r * 4] * x + m[r * 4 + 1] * y + m[r * 4 + 2] * z + m[r * 4 + 3]); nrm[i * 3 + r] += w * (m[r * 4] * u + m[r * 4 + 1] * v + m[r * 4 + 2] * s); }
				}
			}
			out.push({ part: p.part, pos, nrm, idx: p.idx, tone });
		}
		return out;
	}
	return { stand, body, frames, knows: (model) => Boolean(list(called(model, String(model.$name)))) };
}

module.exports = { bodies, npz };
