'use strict';
/*
	makeapi.js - builds api.json: the classes of Roblox with their properties, defaults, methods and events, and the enums.

	Run it again only when Roblox has something new that the mock does not know:  node tools/luau/makeapi.js

	Nothing is downloaded. It reads two things that are on this computer already: the class database inside Rojo's program
	(classes, properties, defaults, enums) and the type file of the luau-lsp extension (methods, events, callbacks).

	A class in api.json: [superclass, flags, properties, defaults, methods, events]
		flags       c = can be made with Instance.new, s = a service
		properties  name: type, with "!" in front when read-only, "=Other" for a second name of another property
		defaults    only where they are not zero, false or empty; a class takes those of its superclass
		methods     name: what it gives back (v nothing or nil, b n s t a boolean, number, string, table, g a signal, or a type)
*/
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

function rojoPath() {
	const dir = path.join(os.homedir(), '.aftman', 'tool-storage', 'rojo-rbx', 'rojo');
	const versions = fs.readdirSync(dir).sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
	return path.join(dir, versions[versions.length - 1], process.platform === 'win32' ? 'rojo.exe' : 'rojo');
}
/* The database stands inside the program as plain JSON: from the brace before "Version" to the one that closes it. */
function readDatabase(file) {
	const b = fs.readFileSync(file);
	let start = b.indexOf('"Classes": {');
	if (start < 0) throw new Error(`no class database in ${file}`);
	while (b[start] !== 0x7b) start--;
	let depth = 0, inString = false, i = start;
	for (; i < b.length; i++) {
		const c = b[i];
		if (inString) { if (c === 0x5c) i++; else if (c === 0x22) inString = false; } else if (c === 0x22) inString = true;
		else if (c === 0x7b) depth++;
		else if (c === 0x7d && --depth === 0) break;
	}
	return JSON.parse(b.toString('utf8', start, i + 1));
}

const NUMBERS = new Set(['Float32', 'Float64', 'Int32', 'Int64']);
const PLAIN = new Set(['Bool', 'String', 'ContentId', 'Vector3', 'Vector2', 'NumberRange', 'UDim', 'Vector3int16']);
/* A default as small JSON; undefined when it is nothing special. */
function encode(value) {
	const [type, v] = Object.entries(value)[0];
	if (NUMBERS.has(type)) return v === 0 ? undefined : v;
	if (type === 'Enum') return v;
	if (type === 'Bool') return v || undefined;
	if (PLAIN.has(type)) return v === '' || (Array.isArray(v) && v.every((x) => x === 0)) ? undefined : v;
	switch (type) {
		case 'Color3': return v.every((x) => x === 0) ? undefined : v;
		case 'Color3uint8': return v.map((x) => x / 255);
		case 'CFrame': return [...v.position, ...v.orientation.flat()].join() === '0,0,0,1,0,0,0,1,0,0,0,1' ? undefined : [...v.position, ...v.orientation.flat()];
		case 'UDim2': return v.flat().every((x) => x === 0) ? undefined : v.flat();
		case 'Rect': return v.flat().every((x) => x === 0) ? undefined : v.flat();
		case 'NumberSequence': return v.keypoints.map((k) => [k.time, k.value, k.envelope]);
		case 'ColorSequence': return v.keypoints.map((k) => [k.time, ...k.color]);
		case 'Font': return [v.family, v.weight, v.style];
	}
	return undefined;
}

function readTypes(file) { // class: { methods, events, others }
	const out = {};
	let at = null;
	for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
		const open = /^declare extern type (\w+)(?: extends (\w+))? with/.exec(line);
		if (open) { at = out[open[1]] = { methods: {}, events: [], callbacks: [], fields: {} }; continue; }
		if (line === 'end') { at = null; continue; }
		if (!at) continue;
		const method = /^\t+function (\w+)\(self/.exec(line);
		if (method) {
			if (method[1].startsWith('__')) continue;
			let i = line.indexOf('('), depth = 0;
			for (; i < line.length; i++) { if (line[i] === '(') depth++; else if (line[i] === ')' && --depth === 0) break; }
			at.methods[method[1]] = resultCode(line.slice(i + 1).replace(/^:\s*/, '').trim());
			continue;
		}
		const field = /^\t+(\w+): (.*)$/.exec(line);
		if (!field) continue;
		if (field[2].startsWith('RBXScriptSignal')) at.events.push(field[1]);
		else if (field[2].startsWith('(') && field[2].includes('->')) at.callbacks.push(field[1]);
		else at.fields[field[1]] = field[2];
	}
	return out;
}
const DATATYPES = new Set(['Vector3', 'Vector2', 'CFrame', 'UDim2', 'Color3', 'NumberRange', 'Rect', 'Region3', 'Font']);
function resultCode(type) {
	if (type === 'boolean') return 'b';
	if (type === 'number') return 'n';
	if (type === 'string') return 's';
	if (type.startsWith('{') && !type.endsWith('?')) return 't';
	if (type.startsWith('RBXScriptSignal')) return 'g';
	return DATATYPES.has(type) ? type : 'v';
}

function build(db, types) {
	const classes = {};
	const names = Object.keys(db.Classes).sort();
	const supers = (name) => { const list = []; for (let c = name; c; c = db.Classes[c] && db.Classes[c].Superclass) list.push(c); return list; };
	for (const name of names) {
		const from = db.Classes[name];
		const properties = {};
		for (const p of Object.keys(from.Properties).sort()) {
			const q = from.Properties[p];
			if (q.Scriptability === 'None') continue;
			if (q.Kind.Alias) { properties[p] = `=${q.Kind.Alias.AliasFor}`; continue; }
			const type = q.DataType.Enum ? `Enum:${q.DataType.Enum}` : q.DataType.Value;
			properties[p] = (q.Tags.includes('ReadOnly') || q.Scriptability === 'Read' ? '!' : '') + type;
		}
		const seen = types[name] || { methods: {}, events: [], callbacks: [], fields: {} };
		for (const c of seen.callbacks) properties[c] = 'Callback';
		const flags = (from.Tags.includes('NotCreatable') ? '' : 'c') + (from.Tags.includes('Service') ? 's' : '');
		classes[name] = [from.Superclass || '', flags, properties, {}, seen.methods, seen.events];
	}
	// the default of a property stands where the property is declared; a class that differs says so itself
	const readable = (name, p) => supers(name).some((c) => p in classes[c][2]);
	const votes = {};
	for (const name of names) {
		for (const [p, value] of Object.entries(db.Classes[name].DefaultProperties)) {
			const home = supers(name).find((c) => p in classes[c][2]);
			if (!home) continue;
			const key = JSON.stringify(encode(value)) || '';
			const of = votes[`${home}.${p}`] = votes[`${home}.${p}`] || {};
			of[key] = (of[key] || 0) + 1;
		}
	}
	for (const [id, of] of Object.entries(votes)) {
		const [home, p] = id.split('.');
		const best = Object.entries(of).sort((a, b) => b[1] - a[1])[0][0];
		if (best !== '') classes[home][3][p] = JSON.parse(best);
	}
	const byDepth = names.slice().sort((a, b) => supers(a).length - supers(b).length);
	const zero = JSON.stringify(null);
	for (const name of byDepth) {
		for (const [p, value] of Object.entries(db.Classes[name].DefaultProperties)) {
			if (!readable(name, p)) continue;
			const holder = supers(name).find((c) => p in classes[c][3]);
			const inherited = holder ? JSON.stringify(classes[holder][3][p]) : zero;
			const own = JSON.stringify(encode(value)) || zero;
			if (own !== inherited) classes[name][3][p] = JSON.parse(own); // null: back to zero
		}
	}
	const enums = {};
	for (const name of Object.keys(db.Enums).sort()) {
		const { items } = db.Enums[name];
		enums[name] = Object.fromEntries(Object.entries(items).sort((a, b) => a[1] - b[1]));
	}
	return { version: db.Version.join ? db.Version.join('.') : String(db.Version), enums, classes };
}

function main() {
	const api = build(readDatabase(rojoPath()), readTypes(path.join(os.homedir(), '.luau-lsp', 'globalTypes.d.luau')));
	const lines = (o) => Object.entries(o).map(([k, v]) => `${JSON.stringify(k)}:${JSON.stringify(v)}`).join(',\n');
	const text = `{"version":${JSON.stringify(api.version)},\n"enums":{\n${lines(api.enums)}\n},\n"classes":{\n${lines(api.classes)}\n}}\n`;
	JSON.parse(text);
	const file = path.join(__dirname, 'api.json');
	fs.writeFileSync(file, text);
	console.log(`${file}: Roblox ${api.version}, ${Object.keys(api.classes).length} classes, ${Object.keys(api.enums).length} enums, ${Math.round(text.length / 1024)} KB`);
}
main();
