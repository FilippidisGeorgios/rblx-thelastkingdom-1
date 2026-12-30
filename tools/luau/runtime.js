'use strict';
/*
	runtime.js - what compiled Luau stands on: tables, metatables, operators, errors, threads, the clock, the library.

	How a value looks here is told at the top of compile.js. A function written in JavaScript for Luau to call (a "native")
	takes Luau values and gives back one value as itself, or none or several as an array. It never changes an array it was
	given. If it may yield it is a generator function (`function*`), and that is also how callers know: `f.$g`.
*/
const vm = require('node:vm');
const { inspect } = require('node:util');
const S = require('./strings.js');
const { compile } = require('./compile.js');

const { numberToString, stringToNumber, toText, fromText } = S;

const GeneratorFunction = Object.getPrototypeOf(function* () {}); // eslint-disable-line no-empty-function
if (!('$g' in Function.prototype)) {
	Object.defineProperty(Function.prototype, '$g', { value: false });
	Object.defineProperty(GeneratorFunction, '$g', { value: true });
}

const EMPTY = Object.freeze([]); // no value at all
const first = (r) => (Array.isArray(r) ? r[0] : r);
const spread = (r) => (Array.isArray(r) ? r : [r]);
const truthy = (v) => v !== undefined && v !== false;

//==========================================================================
// Values
//==========================================================================
/*
	arr: the items 1..n, the last of them never nil, so `#t` is its length
	rec, map: everything else, in the order it was put in. Of the two only one is used: `rec`, a JavaScript object, while
	all the keys are strings (that makes `self.name` fast), and `map` once there is another kind of key.
*/
class LuaTable {
	constructor(arr, rec) {
		this.arr = arr;
		this.rec = rec;
		this.map = null;
		this.mt = null;
		this.frozen = false;
	}

	[inspect.custom](depth, options) { return inspect(toJS(this), options); }
}

function Bare() {} // an object without anything of JavaScript's in it
Bare.prototype = Object.create(null);

const shapes = new Map();
/* A constructor for records with these keys. The same keys give the same one, so they all look alike to V8. */
function shape(keys) {
	const id = keys.join('\0');
	let made = shapes.get(id);
	if (!made) {
		const names = keys.map((_, k) => `v${k}`);
		made = new Function(...names, keys.map((key, k) => `this[${JSON.stringify(key)}] = v${k};`).join('')); // eslint-disable-line no-new-func
		made.prototype = Bare.prototype;
		shapes.set(id, made);
	}
	return made;
}

/* Something of the engine: an instance, a signal, an enum. `$` begins every name that Luau code cannot see. */
class Host {
	$index(k) { return raise(`${name(k)} is not a valid member of ${this.$typeof}`); }

	$newindex(k) { return raise(`${name(k)} cannot be assigned to`); }

	$text() { return this.$typeof; }

	$eq() { return false; }

	[Symbol.toPrimitive]() { return toText(this.$text()); }

	[inspect.custom]() { return `${this.$typeof}(${toText(this.$text())})`; }
}
Object.setPrototypeOf(Host.prototype, null); // no `toString`, no `constructor`: only what is written here
Host.prototype.$typeof = 'userdata';
delete Host.prototype.constructor;

/* A Vector3, a CFrame...: its members are JavaScript fields, getters and methods of the same name. */
class Datatype extends Host {
	$index(k) {
		if (typeof k === 'string' && k.charCodeAt(0) !== 36) {
			const v = this[k];
			if (v !== undefined || k in this) return v;
		}
		return raise(`${name(k)} is not a valid member of ${this.$typeof}`);
	}
}
delete Datatype.prototype.constructor;

const name = (k) => (typeof k === 'string' ? k : tostring(k));

function type(v) {
	switch (typeof v) {
		case 'undefined': return 'nil';
		case 'number': return 'number';
		case 'string': return 'string';
		case 'boolean': return 'boolean';
		case 'function': return 'function';
	}
	if (v instanceof LuaTable) return 'table';
	if (v instanceof Thread) return 'thread';
	return v.$typeof === 'Vector3' ? 'vector' : 'userdata';
}
const typeOf = (v) => (v instanceof Host ? v.$typeof : type(v));

//==========================================================================
// Errors and the lines they happened on
//==========================================================================
/* An error on its way up: any Luau value. */
class LuaError {
	constructor(value, sites) {
		this.value = value;
		this.sites = sites || callSites();
	}

	get message() { return toText(tostring(this.value)); }

	get trace() { return traceText(framesOf(this.sites)); }

	toString() { return this.message; }

	[inspect.custom]() { return `LuaError: ${this.message}\n${toText(this.trace)}`; }
}

const chunks = new Map(); // file name of the compiled code: { name, lines, functions }
const internalFaults = []; // errors of this tool itself, caught by a pcall of the game's: specs.js shows them

function callSites() {
	const { prepareStackTrace, stackTraceLimit } = Error;
	const holder = {};
	Error.prepareStackTrace = (_, sites) => sites;
	Error.stackTraceLimit = 250;
	Error.captureStackTrace(holder, callSites);
	const sites = holder.stack;
	Error.prepareStackTrace = prepareStackTrace;
	Error.stackTraceLimit = stackTraceLimit;
	return sites;
}
// natives that count as a function of their own on the way from one Luau function to another
const LEVELS = new Set(['pcall', 'xpcall', 'plainPcall', 'plainXpcall', 'sort', 'gsub', 'foreach', 'foreachi']);
/* The Luau functions that were running, the innermost first; { chunk: null } is a native. */
function framesOf(sites) {
	const out = [];
	for (const site of sites) {
		const file = site.getFileName();
		const info = chunks.get(file);
		if (info) {
			if (site.getLineNumber() === 1) continue; // the readers and writers of fields, all on the first line
			const line = info.lines[site.getLineNumber()] || 0;
			const made = site.getFunctionName() || '';
			out.push({ chunk: info.name, line, name: made.replace(/_$/, '') });
		} else if (file === __filename) {
			const fname = site.getFunctionName();
			if (fname === 'resumeThread') break; // another thread began here
			if (out.length > 0 && LEVELS.has(fname)) out.push({ chunk: null, line: 0, name: fname });
		}
	}
	return out;
}
function where(level, sites) { // "Full.Name:12: ", or nothing when that level is not Luau code
	const frame = framesOf(sites)[level - 1];
	return frame && frame.chunk !== null ? `${frame.chunk}:${frame.line}: ` : '';
}
const traceText = (list) => list.filter((f) => f.chunk !== null)
	.map((f) => `${f.chunk}:${f.line}${f.name ? ` function ${f.name}` : ''}`).join('\n');

/* Throws a Luau error with the place it happened in front. */
function raise(message, level = 1) {
	const sites = callSites();
	throw new LuaError(where(level, sites) + message, sites);
}
/* The Luau value of anything that was thrown. */
function errorValue(e) {
	if (e instanceof LuaError) return e.value;
	if (e instanceof RangeError && /call stack/.test(e.message)) return 'stack overflow';
	internalFaults.push(e);
	return fromText(`fault of the runner: ${e && e.stack ? e.stack : e}`);
}
const argError = (n, fname, message) => raise(`invalid argument #${n} to '${fname}' (${message})`);
const typeError = (n, fname, expected, got) => argError(n, fname, `${expected} expected, got ${typeOf(got)}`);

function checkTable(v, n, fname) {
	return v instanceof LuaTable ? v : typeError(n, fname, 'table', v);
}
function checkNumber(v, n, fname) {
	if (typeof v === 'number') return v;
	const x = typeof v === 'string' ? stringToNumber(v) : undefined;
	return x === undefined ? typeError(n, fname, 'number', v) : x;
}
function checkInteger(v, n, fname) { return Math.trunc(checkNumber(v, n, fname)); }
function checkString(v, n, fname) {
	if (typeof v === 'string') return v;
	return typeof v === 'number' ? numberToString(v) : typeError(n, fname, 'string', v);
}
function checkFunction(v, n, fname) {
	return typeof v === 'function' ? v : typeError(n, fname, 'function', v);
}

//==========================================================================
// Tables
//==========================================================================
const isDigit = (c) => c >= 48 && c <= 57;
// JavaScript puts keys that look like numbers before all others, so they may not be in a `rec`
const fitsRecord = (k) => !isDigit(k.charCodeAt(0));
// a Vector3 is a value: two equal ones are the same key
const keyOf = (k) => (typeof k === 'object' && k.$key !== undefined ? k.$key() : k);

function rawget(t, k) {
	if (typeof k === 'string') {
		const { rec } = t;
		if (rec !== null) return rec[k];
		return t.map === null ? undefined : t.map.get(k);
	}
	if (typeof k === 'number' && k >= 1 && k <= t.arr.length) {
		const v = t.arr[k - 1];
		if (v !== undefined) return v;
	}
	return t.map === null || k === undefined ? undefined : t.map.get(keyOf(k));
}

function trim(arr) { // no nil at the end
	let n = arr.length;
	while (n > 0 && arr[n - 1] === undefined) n--;
	if (n !== arr.length) arr.length = n;
	return arr;
}
function toMap(t) {
	const map = new Map();
	if (t.rec !== null) for (const k of Object.keys(t.rec)) if (t.rec[k] !== undefined) map.set(k, t.rec[k]);
	t.rec = null;
	t.map = map;
	return map;
}
function rawset(t, k, v) {
	if (typeof k === 'string') {
		if (t.map !== null) {
			if (v === undefined) t.map.delete(k);
			else t.map.set(k, v);
		} else if (v === undefined) {
			if (t.rec !== null && t.rec[k] !== undefined) delete t.rec[k];
		} else if (fitsRecord(k)) {
			if (t.rec === null) t.rec = new Bare();
			t.rec[k] = v;
		} else toMap(t).set(k, v);
		return;
	}
	if (typeof k === 'number') {
		const { arr } = t;
		const n = arr.length;
		if (k >= 1 && k <= n && k === Math.floor(k)) {
			arr[k - 1] = v;
			if (v === undefined && k === n) trim(arr);
			return;
		}
		if (k === n + 1) {
			if (v === undefined) return;
			arr.push(v);
			if (t.map !== null) { // what came before its turn joins the others
				for (let next = arr.length + 1, x; (x = t.map.get(next)) !== undefined; next++) { arr.push(x); t.map.delete(next); }
			}
			return;
		}
		if (k !== k) raise('table index is NaN');
	} else if (k === undefined) raise('table index is nil');
	else k = keyOf(k);
	if (v === undefined) {
		if (t.map !== null) t.map.delete(k);
	} else (t.map === null ? toMap(t) : t.map).set(k, v);
}

/* The next key and value after k, as an array; a single nil after the last. */
const nextState = new WeakMap(); // table: where the last call to `next` was
function next(t, k) {
	const { arr } = t;
	const whole = typeof k === 'number' && k >= 1 && k === Math.floor(k);
	let state;
	if (k === undefined || (whole && k <= arr.length)) {
		for (let i = k === undefined ? 0 : k; i < arr.length; i++) if (arr[i] !== undefined) return [i + 1, arr[i]];
	} else {
		k = keyOf(k);
		state = nextState.get(t);
		if (state === undefined || state.keys[state.at - 1] !== k) { // not where the last call left off
			const keys = hashKeys(t);
			const at = keys.indexOf(k);
			// a number that is nowhere was at the end of the array part, and has been cleared since
			if (at < 0 && !whole) raise("invalid key to 'next'");
			state = at < 0 ? undefined : { keys, at: at + 1 };
			if (state !== undefined) nextState.set(t, state);
		}
	}
	if (state === undefined) { // the array part is done
		if (t.rec === null && t.map === null) return undefined;
		state = { keys: hashKeys(t), at: 0 };
		nextState.set(t, state);
	}
	while (state.at < state.keys.length) {
		const key = state.keys[state.at++];
		const v = rawget(t, key);
		if (v !== undefined) return [key, v];
	}
	nextState.delete(t);
	return undefined;
}
const hashKeys = (t) => (t.rec !== null ? Object.keys(t.rec) : t.map !== null ? Array.from(t.map.keys()) : EMPTY);

//==========================================================================
// Reading, writing and calling, with metatables
//==========================================================================
const meta = (mt, key) => (mt.rec !== null ? mt.rec[key] : mt.map === null ? undefined : mt.map.get(key));
const metaOf = (v, key) => (v instanceof LuaTable && v.mt !== null ? meta(v.mt, key) : undefined);

function drive(gen) { // runs a function that must not yield here
	const step = gen.next();
	if (step.done) return step.value;
	return raise('attempt to yield across metamethod/C-call boundary');
}
/* the same for a function the compiler took for one that never yields */
function drivePlain(gen) {
	const step = gen.next();
	if (step.done) return step.value;
	return raise('fault of the runner: this function yields, but it was compiled as one that never does (compile.js, PLAIN_METHODS)');
}
function call(f, ...args) { // from a native, without yielding
	if (typeof f !== 'function') f = callable(f);
	const r = f(...args);
	return f.$g ? drive(r) : r;
}

function indexError(o, k) {
	return raise(`attempt to index ${typeOf(o)} with ${typeof k === 'string' ? `'${k}'` : typeOf(k)}`);
}
function get(o, k) {
	for (let i = 0; i < 100; i++) {
		if (o instanceof LuaTable) {
			const v = rawget(o, k);
			if (v !== undefined || o.mt === null) return v;
			const h = meta(o.mt, '__index');
			if (h === undefined) return undefined;
			if (typeof h === 'function') return first(call(h, o, k));
			o = h;
		} else if (o instanceof Host) return o.$index(k);
		else if (typeof o === 'string') return stringMethods[k];
		else return indexError(o, k);
	}
	return raise("'__index' chain too long; possibly a loop");
}
function set(o, k, v) {
	for (let i = 0; i < 100; i++) {
		if (o instanceof LuaTable) {
			const h = o.mt === null ? undefined : meta(o.mt, '__newindex');
			if (h === undefined || rawget(o, k) !== undefined) {
				if (o.frozen) raise('attempt to modify a readonly table');
				rawset(o, k, v);
				return;
			}
			if (typeof h === 'function') { call(h, o, k, v); return; }
			o = h;
		} else if (o instanceof Host) { o.$newindex(k, v); return; } else indexError(o, k);
	}
	raise("'__newindex' chain too long; possibly a loop");
}
function indexAny(o, k) { // o[k]
	if (o instanceof LuaTable && typeof k === 'number' && k >= 1 && k <= o.arr.length) {
		const v = o.arr[k - 1];
		if (v !== undefined) return v;
	}
	return get(o, k);
}
function setAny(o, k, v) { // o[k] = v
	if (o instanceof LuaTable && !o.frozen && v !== undefined && typeof k === 'number' && k >= 1 && k <= o.arr.length && k === Math.floor(k) && o.mt === null) o.arr[k - 1] = v;
	else set(o, k, v);
}

/* Something that is not a function is called: its __call, or an error once the arguments are worked out. */
function callable(f) {
	const h = metaOf(f, '__call');
	if (typeof h === 'function') {
		if (h.$g) return function* (...args) { return yield* h(f, ...args); };
		return (...args) => h(f, ...args);
	}
	return () => raise(`attempt to call a ${typeOf(f)} value`);
}
function callableMethod(o, k, f) {
	if (f !== undefined) return callable(f);
	return () => raise(`attempt to call missing method '${k}' of ${typeOf(o)}`);
}

//==========================================================================
// Operators
//==========================================================================
const mod = (a, b) => a - Math.floor(a / b) * b; // as Luau writes it: the sign of b
// (JavaScript has NaN where C says 1: for 1 ^ nan and (-1) ^ inf)
const pow = (a, b) => (b === 2 ? a * a : b === 3 ? a * a * a : b === 0.5 ? Math.sqrt(a) : a === 1 || (a === -1 && Math.abs(b) === Infinity) ? 1 : a ** b);
const NUMERIC = {
	add: (a, b) => a + b, sub: (a, b) => a - b, mul: (a, b) => a * b, div: (a, b) => a / b, mod, pow, idiv: (a, b) => Math.floor(a / b),
};
function arithmetic(op, a, b) { // when they are not two numbers
	const own = `$${op}`;
	if (a instanceof Host && a[own] !== undefined) {
		const r = a[own](a, b);
		if (r !== undefined) return r;
	}
	if (b instanceof Host && b[own] !== undefined) {
		const r = b[own](a, b);
		if (r !== undefined) return r;
	}
	const x = typeof a === 'string' ? stringToNumber(a) : typeof a === 'number' ? a : undefined;
	const y = typeof b === 'string' ? stringToNumber(b) : typeof b === 'number' ? b : undefined;
	if (x !== undefined && y !== undefined) return NUMERIC[op](x, y);
	let h = metaOf(a, `__${op}`);
	if (h === undefined) h = metaOf(b, `__${op}`);
	if (h !== undefined) return first(call(h, a, b));
	const ta = typeOf(a), tb = typeOf(b);
	return raise(`attempt to perform arithmetic (${op}) on ${ta === tb ? ta : `${ta} and ${tb}`}`);
}
const add = (a, b) => (typeof a === 'number' && typeof b === 'number' ? a + b : arithmetic('add', a, b));
const sub = (a, b) => (typeof a === 'number' && typeof b === 'number' ? a - b : arithmetic('sub', a, b));
const mul = (a, b) => (typeof a === 'number' && typeof b === 'number' ? a * b : arithmetic('mul', a, b));
const div = (a, b) => (typeof a === 'number' && typeof b === 'number' ? a / b : arithmetic('div', a, b));
const modulo = (a, b) => (typeof a === 'number' && typeof b === 'number' ? mod(a, b) : arithmetic('mod', a, b));
const power = (a, b) => (typeof a === 'number' && typeof b === 'number' ? pow(a, b) : arithmetic('pow', a, b));
const idiv = (a, b) => (typeof a === 'number' && typeof b === 'number' ? Math.floor(a / b) : arithmetic('idiv', a, b));
function unm(a) {
	if (typeof a === 'number') return -a;
	if (a instanceof Host && a.$unm !== undefined) return a.$unm(a);
	const x = typeof a === 'string' ? stringToNumber(a) : undefined;
	if (x !== undefined) return -x;
	const h = metaOf(a, '__unm');
	if (h !== undefined) return first(call(h, a, a));
	return raise(`attempt to perform arithmetic (unm) on ${typeOf(a)}`);
}
function len(a) {
	if (typeof a === 'string') return a.length;
	if (a instanceof LuaTable) {
		const h = a.mt === null ? undefined : meta(a.mt, '__len');
		if (h === undefined) return a.arr.length;
		const n = first(call(h, a));
		return typeof n === 'number' ? n : raise("'__len' must return a number");
	}
	return raise(`attempt to get length of a ${typeOf(a)} value`);
}
function concat(a, b) {
	const ta = typeof a, tb = typeof b;
	if ((ta === 'string' || ta === 'number') && (tb === 'string' || tb === 'number')) {
		return (ta === 'string' ? a : numberToString(a)) + (tb === 'string' ? b : numberToString(b));
	}
	let h = metaOf(a, '__concat');
	if (h === undefined) h = metaOf(b, '__concat');
	if (h !== undefined) return first(call(h, a, b));
	return raise(`attempt to concatenate ${typeOf(a)} with ${typeOf(b)}`);
}
function rawequal(a, b) {
	return a === b || (a instanceof Datatype && a.$typeof === 'Vector3' && a.$eq(b));
}
function eq(a, b) {
	if (a === b) return true;
	if (typeof a !== 'object' || typeof b !== 'object') return false;
	if (a instanceof Host) return b instanceof Host && a.$eq(b);
	const h = metaOf(a, '__eq');
	return h !== undefined && h === metaOf(b, '__eq') && truthy(first(call(h, a, b)));
}
function compare(a, b, op, event) {
	let h = metaOf(a, event);
	if (h !== undefined && h === metaOf(b, event)) return truthy(first(call(h, a, b)));
	if (op === '<=' && (h = metaOf(b, '__lt')) !== undefined && h === metaOf(a, '__lt')) return !truthy(first(call(h, b, a)));
	return raise(`attempt to compare ${typeOf(a)} ${op} ${typeOf(b)}`);
}
const same = (a, b) => typeof a === typeof b && (typeof a === 'number' || typeof a === 'string');
const lt = (a, b) => (same(a, b) ? a < b : compare(a, b, '<', '__lt'));
const le = (a, b) => (same(a, b) ? a <= b : compare(a, b, '<=', '__le'));
const gt = (a, b) => (same(a, b) ? a > b : compare(b, a, '<', '__lt'));
const ge = (a, b) => (same(a, b) ? a >= b : compare(b, a, '<=', '__le'));

const addresses = new WeakMap();
let lastAddress = 0x1d4c0a80;
function address(v) {
	let a = addresses.get(v);
	if (a === undefined) {
		lastAddress += 0x40;
		a = `0x${lastAddress.toString(16).padStart(16, '0')}`;
		addresses.set(v, a);
	}
	return a;
}
function tostring(v) {
	switch (typeof v) {
		case 'string': return v;
		case 'number': return numberToString(v);
		case 'undefined': return 'nil';
		case 'boolean': return v ? 'true' : 'false';
		case 'function': return `function: ${address(v)}`;
	}
	if (v instanceof Host) return v.$text();
	const h = metaOf(v, '__tostring');
	if (h !== undefined) {
		const s = first(call(h, v));
		return typeof s === 'string' ? s : raise("'__tostring' must return a string");
	}
	return `${type(v)}: ${address(v)}`;
}

//==========================================================================
// Loops
//==========================================================================
/* `for k, v in ...`: with `fn` null `step` goes on by itself (a table, ipairs), else the compiled code calls `fn`. */
class Loop {
	constructor(fn, s, c) {
		this.fn = fn;
		this.s = s;
		this.c = c;
		this.i = 0;
		this.keys = null;
		this.k = undefined;
		this.v = undefined;
		this.all = EMPTY;
	}

	step() {
		const t = this.s;
		if (this.c === 0) { // ipairs: up to the first nil
			const v = rawget(t, ++this.i);
			this.k = this.i;
			this.v = v;
			return v !== undefined;
		}
		if (this.keys === null) {
			const { arr } = t;
			while (this.i < arr.length) {
				const v = arr[this.i++];
				if (v !== undefined) { this.k = this.i; this.v = v; return true; }
			}
			this.keys = hashKeys(t);
			this.i = 0;
		}
		while (this.i < this.keys.length) {
			const k = this.keys[this.i++];
			const v = rawget(t, k);
			if (v !== undefined) { this.k = k; this.v = v; return true; }
		}
		return false;
	}

	take(r) {
		if (Array.isArray(r)) { this.k = r[0]; this.v = r[1]; this.all = r; } else { this.k = r; this.v = undefined; this.all = EMPTY; }
		this.c = this.k;
		return this.k !== undefined;
	}

	more(n) { return this.all[n]; }
}
const luaNext = (t, k) => next(checkTable(t, 1, 'next'), k);
const ipairsNext = (t, i) => { const v = rawget(t, i + 1); return v === undefined ? undefined : [i + 1, v]; };
function iterate(f, s, c) {
	if (typeof f === 'function') {
		if (f === luaNext && c === undefined && s instanceof LuaTable) return new Loop(null, s, undefined);
		if (f === ipairsNext && c === 0) return new Loop(null, s, 0);
		return new Loop(f, s, c);
	}
	const h = metaOf(f, '__iter');
	if (h !== undefined) {
		const r = spread(call(h, f));
		return iterate(r[0], r[1], r[2]);
	}
	if (metaOf(f, '__call') !== undefined) return new Loop(callable(f), s, c);
	if (f instanceof LuaTable) return new Loop(null, f, undefined);
	return raise(`attempt to iterate over a ${typeOf(f)} value`);
}
const loopNumber = (v, what) => (typeof v === 'number' ? v : raise(`invalid 'for' ${what} (number expected, got ${typeOf(v)})`));

//==========================================================================
// Threads and the clock
//==========================================================================
class Thread {
	constructor(fn) {
		this.fn = fn;
		this.gen = null;
		this.status = 'suspended'; // or running, normal (it resumed another), dead
	}
}
let current = null;

/* Runs a suspended thread on until it yields or ends; gives back what it yielded or returned. Errors come through. */
function resumeThread(thread, args) {
	const before = current;
	if (before !== null) before.status = 'normal';
	current = thread;
	thread.status = 'running';
	let ended = true;
	try {
		let step;
		if (thread.gen === null) {
			const { fn } = thread;
			const r = fn(...args);
			if (!fn.$g) return r;
			thread.gen = r;
			step = r.next();
		} else step = thread.gen.next(args);
		ended = step.done;
		return step.value;
	} finally {
		thread.status = ended ? 'dead' : 'suspended';
		current = before;
		if (before !== null) before.status = 'running';
	}
}
function closeThread(thread) {
	thread.status = 'dead';
	if (thread.gen !== null) thread.gen.return();
}
const running = () => current;

/* A virtual clock and everything that waits for it. Time only moves when the host says so. */
class Scheduler {
	constructor(report) {
		this.now = 0;
		this.report = report; // (error, thread): an error nobody caught
		this.waiting = []; // a heap, the next one due first
		this.serial = 0;
		this.deferred = [];
	}

	resume(thread, args) {
		if (thread.status !== 'suspended') return;
		try { resumeThread(thread, args); } catch (e) { this.report(e, thread); }
	}

	thread(what, n, fname) {
		if (what instanceof Thread) return what;
		if (typeof what === 'function') return new Thread(what);
		return metaOf(what, '__call') === undefined ? typeError(n, fname, 'function', what) : new Thread(callable(what));
	}

	spawn(what, args) {
		const thread = this.thread(what, 1, 'spawn');
		if (thread.status === 'dead') raise('cannot spawn non-suspended coroutine with arguments');
		this.resume(thread, args);
		return thread;
	}

	defer(what, args) {
		const thread = this.thread(what, 1, 'defer');
		this.deferred.push({ thread, args });
		return thread;
	}

	/* wakes `thread` once `seconds` have gone by; without `args` it gets the time that really passed */
	after(seconds, thread, args) {
		seconds = Math.max(0, seconds || 0);
		this.push({ due: this.now + seconds, serial: ++this.serial, since: this.now, seconds, thread, args });
	}

	push(item) {
		const heap = this.waiting;
		let i = heap.length;
		heap.push(item);
		while (i > 0) {
			const up = (i - 1) >> 1;
			if (!earlier(item, heap[up])) break;
			heap[i] = heap[up];
			i = up;
		}
		heap[i] = item;
	}

	pop() {
		const heap = this.waiting;
		const top = heap[0];
		const last = heap.pop();
		if (heap.length > 0) {
			let i = 0;
			for (;;) {
				let child = 2 * i + 1;
				if (child >= heap.length) break;
				if (child + 1 < heap.length && earlier(heap[child + 1], heap[child])) child++;
				if (!earlier(heap[child], last)) break;
				heap[i] = heap[child];
				i = child;
			}
			heap[i] = last;
		}
		return top;
	}

	/* everything whose time has come; what these add waits for the next frame */
	wake() {
		const limit = this.serial;
		const later = [];
		while (this.waiting.length > 0 && this.waiting[0].due <= this.now + 1e-9) {
			const item = this.pop();
			if (item.serial > limit) later.push(item);
			else {
				// sixty steps of 1/60 are a hair less than 1: whoever waited a second must not find that it was less
				if (item.due > this.now) this.now = item.due;
				this.resume(item.thread, item.args || [Math.max(this.now - item.since, item.seconds)]);
			}
		}
		for (const item of later) this.push(item);
		this.flush();
	}

	/* what was deferred, and what that defers in its turn */
	flush() {
		for (let n = 0; this.deferred.length > 0; n++) {
			if (n > 1000) { this.deferred.length = 0; raise('deferred work never comes to an end'); }
			const list = this.deferred;
			this.deferred = [];
			for (const { thread, args } of list) this.resume(thread, args);
		}
	}
}
const earlier = (a, b) => a.due < b.due || (a.due === b.due && a.serial < b.serial);

//==========================================================================
// Random numbers: PCG32, the one Luau and Roblox use
//==========================================================================
class Pcg {
	constructor(seed) { this.seed(seed); }

	seed(seed) { // a whole number, taken as 64 bits
		const s = BigInt.asUintN(64, BigInt(Math.trunc(seed)));
		this.hi = 0;
		this.lo = 0;
		this.next();
		const lo = this.lo + Number(s & 0xffffffffn);
		this.lo = lo >>> 0;
		this.hi = (this.hi + Number(s >> 32n) + (lo > 0xffffffff ? 1 : 0)) >>> 0;
		this.next();
	}

	next() { // 32 random bits
		const { hi, lo } = this;
		// state = state * 0x5851F42D4C957F2D + 105, in two halves
		const a = lo & 0xffff, b = lo >>> 16;
		const ac = a * 0x7F2D, ad = a * 0x4C95, bc = b * 0x7F2D, bd = b * 0x4C95;
		const mid = (ac >>> 16) + (ad & 0xffff) + (bc & 0xffff);
		const low = (((mid & 0xffff) << 16) | (ac & 0xffff)) >>> 0;
		let high = bd + (ad >>> 16) + (bc >>> 16) + (mid >>> 16);
		high += Math.imul(lo, 0x5851F42D) + Math.imul(hi, 0x4C957F2D);
		const sum = low + 105;
		this.lo = sum >>> 0;
		this.hi = (high + (sum > 0xffffffff ? 1 : 0)) >>> 0;
		// the output is made of the old state
		const tl = lo ^ ((lo >>> 18) | (hi << 14)), th = hi ^ (hi >>> 18);
		const x = ((tl >>> 27) | (th << 5)) >>> 0;
		const turn = hi >>> 27;
		return ((x >>> turn) | (x << ((32 - turn) & 31))) >>> 0;
	}

	float() { // 0 <= x < 1
		const lo = this.next(), hi = this.next();
		return hi / 0x100000000 + lo / 0x10000000000000000;
	}

	integer(l, u) { // l <= x <= u
		const n = u - l + 1;
		const r = this.next();
		return l + (n <= 0x200000 ? Math.floor(n * r / 0x100000000) : Number((BigInt(n) * BigInt(r)) >> 32n));
	}

	clone() {
		const p = Object.create(Pcg.prototype);
		p.hi = this.hi;
		p.lo = this.lo;
		return p;
	}
}

//==========================================================================
// Perlin noise, as math.noise makes it (in 32-bit floats)
//==========================================================================
const PERMUTATION = new Uint8Array([
	151, 160, 137, 91, 90, 15, 131, 13, 201, 95, 96, 53, 194, 233, 7, 225, 140, 36, 103, 30, 69, 142, 8, 99, 37, 240, 21, 10, 23,
	190, 6, 148, 247, 120, 234, 75, 0, 26, 197, 62, 94, 252, 219, 203, 117, 35, 11, 32, 57, 177, 33, 88, 237, 149, 56, 87, 174, 20,
	125, 136, 171, 168, 68, 175, 74, 165, 71, 134, 139, 48, 27, 166, 77, 146, 158, 231, 83, 111, 229, 122, 60, 211, 133, 230, 220,
	105, 92, 41, 55, 46, 245, 40, 244, 102, 143, 54, 65, 25, 63, 161, 1, 216, 80, 73, 209, 76, 132, 187, 208, 89, 18, 169, 200, 196,
	135, 130, 116, 188, 159, 86, 164, 100, 109, 198, 173, 186, 3, 64, 52, 217, 226, 250, 124, 123, 5, 202, 38, 147, 118, 126, 255,
	82, 85, 212, 207, 206, 59, 227, 47, 16, 58, 17, 182, 189, 28, 42, 223, 183, 170, 213, 119, 248, 152, 2, 44, 154, 163, 70, 221,
	153, 101, 155, 167, 43, 172, 9, 129, 22, 39, 253, 19, 98, 108, 110, 79, 113, 224, 232, 178, 185, 112, 104, 218, 246, 97, 228,
	251, 34, 242, 193, 238, 210, 144, 12, 191, 179, 162, 241, 81, 51, 145, 235, 249, 14, 239, 107, 49, 192, 214, 31, 181, 199, 106,
	157, 184, 84, 204, 176, 115, 121, 50, 45, 127, 4, 150, 254, 138, 236, 205, 93, 222, 114, 67, 29, 24, 72, 243, 141, 128, 195, 78,
	66, 215, 61, 156, 180, 151,
]);
const GRADIENTS = [
	[1, 1, 0], [-1, 1, 0], [1, -1, 0], [-1, -1, 0], [1, 0, 1], [-1, 0, 1], [1, 0, -1], [-1, 0, -1],
	[0, 1, 1], [0, -1, 1], [0, 1, -1], [0, -1, -1], [1, 1, 0], [0, -1, 1], [-1, 1, 0], [0, -1, -1],
];
function noise(x, y, z) {
	const f = Math.fround;
	x = f(x % 256); y = f(y % 256); z = f(z % 256);
	const xl = Math.floor(x), yl = Math.floor(y), zl = Math.floor(z);
	const xi = xl & 255, yi = yl & 255, zi = zl & 255;
	const xf = f(x - xl), yf = f(y - yl), zf = f(z - zl);
	const fade = (t) => f(f(f(t * t) * t) * f(f(t * f(f(t * 6) - 15)) + 10));
	const lerp = (t, a, b) => f(a + f(t * f(b - a)));
	const grad = (hash, gx, gy, gz) => { const g = GRADIENTS[hash & 15]; return f(f(f(g[0] * gx) + f(g[1] * gy)) + f(g[2] * gz)); };
	const u = fade(xf), v = fade(yf), w = fade(zf);
	const p = PERMUTATION;
	const a = (p[xi] + yi) & 255, aa = (p[a] + zi) & 255, ab = (p[a + 1] + zi) & 255;
	const b = (p[xi + 1] + yi) & 255, ba = (p[b] + zi) & 255, bb = (p[b + 1] + zi) & 255;
	const x1 = f(xf - 1), y1 = f(yf - 1), z1 = f(zf - 1);
	const la = lerp(u, grad(p[aa], xf, yf, zf), grad(p[ba], x1, yf, zf));
	const lb = lerp(u, grad(p[ab], xf, y1, zf), grad(p[bb], x1, y1, zf));
	const la1 = lerp(u, grad(p[aa + 1], xf, yf, z1), grad(p[ba + 1], x1, yf, z1));
	const lb1 = lerp(u, grad(p[ab + 1], xf, y1, z1), grad(p[bb + 1], x1, y1, z1));
	return lerp(w, lerp(v, la, lb), lerp(v, la1, lb1));
}

//==========================================================================
// The library
//==========================================================================
/* A library table: its functions, and no writing to it. */
function libraryTable(fields) {
	const t = new LuaTable([], new Bare());
	for (const k of Object.keys(fields)) t.rec[k] = fields[k];
	t.frozen = true;
	return t;
}
const guarded = (f) => { // a mistake in a pattern or a format is an error of the Luau code
	try { return f(); } catch (e) {
		if (e instanceof S.PatternError) return raise(e.message);
		throw e;
	}
};
const optional = (v, fallback, check, n, fname) => (v === undefined ? fallback : check(v, n, fname));

function sliceOf(s, i, j) { // the positions of string.sub, from 0, the end not included
	const n = s.length;
	if (i < 0) i = Math.max(n + i + 1, 1); else if (i === 0) i = 1;
	if (j < 0) j = n + j + 1; else if (j > n) j = n;
	return i > j ? [0, 0] : [i - 1, j];
}

const unwritten = (name) => () => raise(`${name} is not written in tools/luau`);
const stringMethods = Object.assign(Object.create(null), {
	pack: unwritten('string.pack'),
	packsize: unwritten('string.packsize'),
	unpack: unwritten('string.unpack'),
	byte(s, i, j) {
		s = checkString(s, 1, 'byte');
		i = optional(i, 1, checkInteger, 2, 'byte');
		j = optional(j, i, checkInteger, 3, 'byte');
		if (i < 0) i = s.length + i + 1;
		if (j < 0) j = s.length + j + 1;
		const out = [];
		for (let k = Math.max(i, 1); k <= Math.min(j, s.length); k++) out.push(s.charCodeAt(k - 1));
		return out;
	},
	char(...codes) {
		return codes.map((c, k) => {
			const v = checkInteger(c, k + 1, 'char');
			return v >= 0 && v <= 255 ? String.fromCharCode(v) : argError(k + 1, 'char', 'invalid value');
		}).join('');
	},
	find(s, pattern, init, plain) {
		s = checkString(s, 1, 'find');
		pattern = checkString(pattern, 2, 'find');
		init = optional(init, undefined, checkInteger, 3, 'find');
		return guarded(() => S.find(s, pattern, init, truthy(plain)));
	},
	format(fmt, ...args) {
		fmt = checkString(fmt, 1, 'format');
		let k = 0;
		return guarded(() => S.format(fmt, (kind) => {
			if (k >= args.length) raise(`missing argument #${k + 2}`);
			const v = args[k++];
			return kind === 'n' ? checkNumber(v, k + 1, 'format') : kind === 's' ? checkString(v, k + 1, 'format') : tostring(v);
		}));
	},
	gmatch(s, pattern) {
		const step = S.gmatch(checkString(s, 1, 'gmatch'), checkString(pattern, 2, 'gmatch'));
		return () => guarded(step);
	},
	gsub(s, pattern, replacement, max) {
		s = checkString(s, 1, 'gsub');
		pattern = checkString(pattern, 2, 'gsub');
		max = optional(max, Infinity, checkInteger, 4, 'gsub');
		if (typeof replacement === 'string' || typeof replacement === 'number') {
			return guarded(() => S.gsub(s, pattern, tostring(replacement), null, max));
		}
		const isTable = replacement instanceof LuaTable;
		if (!isTable && typeof replacement !== 'function') typeError(3, 'gsub', 'string/function/table', replacement);
		return guarded(() => S.gsub(s, pattern, null, (m, a, e) => {
			const caught = m.captures(a, e, true);
			const v = isTable ? get(replacement, caught[0]) : first(call(replacement, ...caught));
			if (!truthy(v)) return undefined;
			return typeof v === 'string' || typeof v === 'number' ? tostring(v) : raise(`invalid replacement value (a ${typeOf(v)})`);
		}, max));
	},
	len: (s) => checkString(s, 1, 'len').length,
	lower: (s) => checkString(s, 1, 'lower').replace(/[A-Z]+/g, (x) => x.toLowerCase()),
	match(s, pattern, init) {
		s = checkString(s, 1, 'match');
		pattern = checkString(pattern, 2, 'match');
		init = optional(init, undefined, checkInteger, 3, 'match');
		return guarded(() => S.match(s, pattern, init));
	},
	rep(s, n) {
		s = checkString(s, 1, 'rep');
		n = checkInteger(n, 2, 'rep');
		if (n * s.length > 2 ** 28) raise('resulting string too large');
		return n > 0 ? s.repeat(n) : '';
	},
	reverse(s) {
		s = checkString(s, 1, 'reverse');
		let out = '';
		for (let i = s.length - 1; i >= 0; i--) out += s[i];
		return out;
	},
	split(s, separator) {
		s = checkString(s, 1, 'split');
		separator = optional(separator, ',', checkString, 2, 'split');
		return new LuaTable(s.split(separator), null);
	},
	sub(s, i, j) {
		s = checkString(s, 1, 'sub');
		const [from, to] = sliceOf(s, checkInteger(i, 2, 'sub'), optional(j, -1, checkInteger, 3, 'sub'));
		return s.slice(from, to);
	},
	upper: (s) => checkString(s, 1, 'upper').replace(/[a-z]+/g, (x) => x.toUpperCase()),
});

/* table.sort step by step as Luau does it, so that equal items end up in the same order as in Roblox */
function sort(t, f) {
	checkTable(t, 1, 'sort');
	if (t.frozen) raise('attempt to modify a readonly table');
	if (f !== undefined) checkFunction(f, 2, 'sort');
	const { arr } = t;
	const n = arr.length;
	const test = f === undefined ? lt : f.$g ? (a, b) => truthy(first(drive(f(a, b)))) : (a, b) => truthy(first(f(a, b)));
	const less = (i, j) => {
		const r = test(arr[i], arr[j]);
		if (arr.length !== n) raise('table modified during sorting');
		return r;
	};
	const swap = (i, j) => { const x = arr[i]; arr[i] = arr[j]; arr[j] = x; };
	const sift = (l, u, root) => {
		const count = u - l + 1;
		while (root * 2 + 2 < count) {
			const left = root * 2 + 1;
			let best = root;
			if (less(l + best, l + left)) best = left;
			if (less(l + best, l + left + 1)) best = left + 1;
			if (best === root) return;
			swap(l + root, l + best);
			root = best;
		}
		const last = root * 2 + 1;
		if (last === count - 1 && less(l + root, l + last)) swap(l + root, l + last);
	};
	const part = (l, u, limit) => {
		while (l < u) {
			if (limit === 0) { // taking too long: a heap sort
				const count = u - l + 1;
				for (let i = (count >> 1) - 1; i >= 0; i--) sift(l, u, i);
				for (let i = count - 1; i > 0; i--) { swap(l, l + i); sift(l, l + i - 1, 0); }
				return;
			}
			if (less(u, l)) swap(u, l);
			if (u - l === 1) return;
			const m = l + ((u - l) >> 1);
			if (less(m, l)) swap(m, l);
			else if (less(u, m)) swap(m, u);
			if (u - l === 2) return;
			const p = u - 1;
			swap(m, p);
			let i = l, j = p;
			for (;;) {
				while (less(++i, p)) if (i >= u) raise('invalid order function for sorting');
				while (less(p, --j)) if (j <= l) raise('invalid order function for sorting');
				if (j < i) break;
				swap(i, j);
			}
			swap(p, i);
			limit = (limit >> 1) + (limit >> 2);
			if (i - l < u - i) { part(l, i - 1, limit); l = i + 1; } else { part(i + 1, u, limit); u = i - 1; }
		}
	};
	part(0, n - 1, n);
	return EMPTY;
}

const writable = (t, fname) => {
	checkTable(t, 1, fname);
	return t.frozen ? raise('attempt to modify a readonly table') : t;
};
const tableFunctions = {
	clear(t) {
		writable(t, 'clear');
		t.arr.length = 0;
		t.rec = null;
		t.map = null;
		return EMPTY;
	},
	clone(t) {
		checkTable(t, 1, 'clone');
		if (t.mt !== null && meta(t.mt, '__metatable') !== undefined) argError(1, 'clone', 'table has a protected metatable');
		const c = new LuaTable(t.arr.slice(), null);
		if (t.rec !== null) {
			c.rec = new Bare();
			for (const k of Object.keys(t.rec)) if (t.rec[k] !== undefined) c.rec[k] = t.rec[k];
		} else if (t.map !== null) c.map = new Map(t.map);
		c.mt = t.mt;
		return c;
	},
	concat(t, separator, i, j) {
		checkTable(t, 1, 'concat');
		separator = optional(separator, '', checkString, 2, 'concat');
		i = optional(i, 1, checkInteger, 3, 'concat');
		j = optional(j, t.arr.length, checkInteger, 4, 'concat');
		const out = [];
		for (let k = i; k <= j; k++) {
			const v = rawget(t, k);
			if (typeof v !== 'string' && typeof v !== 'number') raise(`invalid value (${typeOf(v)}) at index ${k} in table for 'concat'`);
			out.push(tostring(v));
		}
		return out.join(separator);
	},
	create(n, v) {
		n = checkInteger(n, 1, 'create');
		if (n < 0 || n > 2 ** 26) argError(1, 'create', 'size out of range');
		return new LuaTable(v === undefined ? [] : new Array(n).fill(v), null);
	},
	find(t, v, init) {
		checkTable(t, 1, 'find');
		init = optional(init, 1, checkInteger, 3, 'find');
		if (init < 1) argError(3, 'find', 'index out of range');
		for (let k = init; ; k++) {
			const x = rawget(t, k);
			if (x === undefined) return undefined;
			if (eq(x, v)) return k;
		}
	},
	foreach(t, f) {
		checkTable(t, 1, 'foreach');
		const loop = new Loop(null, t, undefined);
		while (loop.step()) { const r = first(call(f, loop.k, loop.v)); if (r !== undefined) return r; }
		return EMPTY;
	},
	foreachi(t, f) {
		checkTable(t, 1, 'foreachi');
		for (let i = 1; i <= t.arr.length; i++) { const r = first(call(f, i, t.arr[i - 1])); if (r !== undefined) return r; }
		return EMPTY;
	},
	freeze(t) {
		checkTable(t, 1, 'freeze');
		if (t.frozen) argError(1, 'freeze', 'table is already frozen');
		if (t.mt !== null && meta(t.mt, '__metatable') !== undefined) argError(1, 'freeze', 'table has a protected metatable');
		t.frozen = true;
		return t;
	},
	getn: (t) => checkTable(t, 1, 'getn').arr.length,
	insert(t, a, b) {
		const { arr } = writable(t, 'insert');
		if (arguments.length === 2) {
			if (t.map === null && a !== undefined) arr.push(a);
			else rawset(t, arr.length + 1, a);
			return EMPTY;
		}
		if (arguments.length !== 3) raise("wrong number of arguments to 'insert'");
		const at = checkInteger(a, 2, 'insert');
		if (at >= 1 && at <= arr.length) {
			const last = arr[arr.length - 1];
			arr.splice(at - 1, 0, b);
			arr.pop(); // the last one goes in by the front door: something may be waiting behind it
			rawset(t, arr.length + 1, last);
		} else rawset(t, at, b);
		return EMPTY;
	},
	isfrozen: (t) => checkTable(t, 1, 'isfrozen').frozen,
	maxn(t) {
		checkTable(t, 1, 'maxn');
		let n = t.arr.length;
		if (t.map !== null) for (const k of t.map.keys()) if (typeof k === 'number' && k > n) n = k;
		return n;
	},
	move(from, f, e, to, into) {
		checkTable(from, 1, 'move');
		f = checkInteger(f, 2, 'move');
		e = checkInteger(e, 3, 'move');
		to = checkInteger(to, 4, 'move');
		into = into === undefined ? from : checkTable(into, 5, 'move');
		if (into.frozen) raise('attempt to modify a readonly table');
		if (to > e || to <= f || into !== from) for (let i = 0; i <= e - f; i++) rawset(into, to + i, rawget(from, f + i));
		else for (let i = e - f; i >= 0; i--) rawset(into, to + i, rawget(from, f + i));
		return into;
	},
	pack(...values) {
		const n = values.length;
		const t = new LuaTable(trim(values), new Bare());
		t.rec.n = n;
		return t;
	},
	remove(t, at) {
		const { arr } = writable(t, 'remove');
		const n = arr.length;
		at = optional(at, n, checkInteger, 2, 'remove');
		if (at < 1 || at > n) return EMPTY;
		const v = arr[at - 1];
		if (at === n) arr.pop();
		else arr.splice(at - 1, 1);
		trim(arr);
		return v;
	},
	sort,
	unpack(t, i, j) {
		checkTable(t, 1, 'unpack');
		if (i === undefined && j === undefined) return t.arr.slice();
		i = optional(i, 1, checkInteger, 2, 'unpack');
		j = optional(j, t.arr.length, checkInteger, 3, 'unpack');
		if (j - i >= 1e6) raise('too many results to unpack');
		const out = [];
		for (let k = i; k <= j; k++) out.push(rawget(t, k));
		return out;
	},
};

const unary = (f, fname) => (x) => f(typeof x === 'number' ? x : checkNumber(x, 1, fname));
const roundAway = (x) => { const t = Math.trunc(x); return Math.abs(x - t) >= 0.5 ? t + Math.sign(x) : t; };
function mathFunctions(host) {
	const n = checkNumber;
	const out = {
		atan2: (y, x) => Math.atan2(n(y, 1, 'atan2'), n(x, 2, 'atan2')),
		clamp(x, low, high) {
			x = n(x, 1, 'clamp'); low = n(low, 2, 'clamp'); high = n(high, 3, 'clamp');
			if (!(low <= high)) argError(3, 'clamp', 'max must be greater than or equal to min');
			const v = x < low ? low : x;
			return v > high ? high : v;
		},
		fmod: (a, b) => n(a, 1, 'fmod') % n(b, 2, 'fmod'),
		frexp(x) {
			x = n(x, 1, 'frexp');
			if (x === 0 || !Number.isFinite(x)) return [x, 0];
			let e = Math.max(-1023, Math.floor(Math.log2(Math.abs(x))) + 1);
			let m = x * 2 ** -e;
			while (Math.abs(m) < 0.5) { m *= 2; e--; }
			while (Math.abs(m) >= 1) { m /= 2; e++; }
			return [m, e];
		},
		ldexp: (m, e) => n(m, 1, 'ldexp') * 2 ** checkInteger(e, 2, 'ldexp'),
		lerp(a, b, t) {
			a = n(a, 1, 'lerp'); b = n(b, 2, 'lerp'); t = n(t, 3, 'lerp');
			return t === 1 ? b : a + (b - a) * t;
		},
		log(x, base) {
			x = n(x, 1, 'log');
			if (base === undefined) return Math.log(x);
			base = n(base, 2, 'log');
			return base === 2 ? Math.log2(x) : base === 10 ? Math.log10(x) : Math.log(x) / Math.log(base);
		},
		map(x, inLow, inHigh, outLow, outHigh) {
			[x, inLow, inHigh, outLow, outHigh].forEach((v, k) => n(v, k + 1, 'map'));
			return outLow + (x - inLow) * (outHigh - outLow) / (inHigh - inLow);
		},
		max(...values) {
			let best = n(values[0], 1, 'max');
			for (let k = 1; k < values.length; k++) { const v = n(values[k], k + 1, 'max'); if (v > best) best = v; }
			return best;
		},
		min(...values) {
			let best = n(values[0], 1, 'min');
			for (let k = 1; k < values.length; k++) { const v = n(values[k], k + 1, 'min'); if (v < best) best = v; }
			return best;
		},
		modf(x) {
			x = n(x, 1, 'modf');
			const whole = Math.trunc(x);
			return [whole, Math.abs(x) === Infinity ? 0 : x - whole];
		},
		noise: (x, y, z) => noise(n(x, 1, 'noise'), optional(y, 0, n, 2, 'noise'), optional(z, 0, n, 3, 'noise')),
		pow: (a, b) => pow(n(a, 1, 'pow'), n(b, 2, 'pow')),
		random(l, u) {
			switch (arguments.length) {
				case 0: return host.random.float();
				case 1:
					l = checkInteger(l, 1, 'random');
					if (l < 1) argError(1, 'random', 'interval is empty');
					return host.random.integer(1, l);
				case 2:
					l = checkInteger(l, 1, 'random');
					u = checkInteger(u, 2, 'random');
					if (l > u) argError(2, 'random', 'interval is empty');
					if (u - l >= 0xffffffff) argError(2, 'random', 'interval is too large');
					return host.random.integer(l, u);
			}
			return raise('wrong number of arguments');
		},
		randomseed(seed) { host.random.seed(checkInteger(seed, 1, 'randomseed') | 0); return EMPTY; },
	};
	const one = {
		abs: Math.abs, acos: Math.acos, asin: Math.asin, atan: Math.atan, ceil: Math.ceil, cos: Math.cos, cosh: Math.cosh,
		deg: (x) => x * (180 / Math.PI), exp: Math.exp, floor: Math.floor, isfinite: Number.isFinite, isinf: (x) => Math.abs(x) === Infinity,
		isnan: (x) => x !== x, log10: Math.log10, rad: (x) => x * (Math.PI / 180), round: roundAway, sign: (x) => (x > 0 ? 1 : x < 0 ? -1 : 0),
		sin: Math.sin, sinh: Math.sinh, sqrt: Math.sqrt, tan: Math.tan, tanh: Math.tanh,
	};
	for (const k of Object.keys(one)) out[k] = unary(one[k], k);
	return { ...out, pi: Math.PI, huge: Infinity, nan: NaN, e: Math.E, phi: (1 + Math.sqrt(5)) / 2, sqrt2: Math.SQRT2, tau: 2 * Math.PI };
}

const u32 = (v, n, fname) => checkNumber(v, n, fname) >>> 0;
const shift = (x, by) => (by <= -32 || by >= 32 ? 0 : by >= 0 ? (x << by) >>> 0 : x >>> -by); // to the left
const mask = (width) => (width >= 32 ? 0xffffffff : (2 ** width) - 1);
function field(f, w, fname) {
	f = checkInteger(f, 2, fname);
	w = optional(w, 1, checkInteger, 3, fname);
	if (f < 0) argError(2, fname, 'field cannot be negative');
	if (w < 1) argError(3, fname, 'width must be positive');
	if (f + w > 32) raise('trying to access non-existent bits');
	return [f, w];
}
const bitFunctions = {
	arshift(x, by) { x = u32(x, 1, 'arshift'); by = checkInteger(by, 2, 'arshift'); return by < 0 ? shift(x, -by) : (x | 0) >> Math.min(by, 31) >>> 0; },
	band: (...v) => v.reduce((a, x, k) => a & u32(x, k + 1, 'band'), -1) >>> 0,
	bnot: (x) => ~u32(x, 1, 'bnot') >>> 0,
	bor: (...v) => v.reduce((a, x, k) => a | u32(x, k + 1, 'bor'), 0) >>> 0,
	btest: (...v) => v.reduce((a, x, k) => a & u32(x, k + 1, 'btest'), -1) !== 0,
	bxor: (...v) => v.reduce((a, x, k) => a ^ u32(x, k + 1, 'bxor'), 0) >>> 0,
	byteswap(x) { x = u32(x, 1, 'byteswap'); return ((x >>> 24) | ((x >>> 8) & 0xff00) | ((x << 8) & 0xff0000) | (x << 24)) >>> 0; },
	countlz: (x) => Math.clz32(u32(x, 1, 'countlz')),
	countrz(x) { x = u32(x, 1, 'countrz'); return x === 0 ? 32 : 31 - Math.clz32(x & -x); },
	extract(x, f, w) { x = u32(x, 1, 'extract'); [f, w] = field(f, w, 'extract'); return ((x >>> f) & mask(w)) >>> 0; },
	lrotate(x, by) { x = u32(x, 1, 'lrotate'); by = checkInteger(by, 2, 'lrotate') & 31; return by === 0 ? x : ((x << by) | (x >>> (32 - by))) >>> 0; },
	lshift: (x, by) => shift(u32(x, 1, 'lshift'), checkInteger(by, 2, 'lshift')),
	replace(x, v, f, w) {
		x = u32(x, 1, 'replace');
		v = u32(v, 2, 'replace');
		[f, w] = field(f, w, 'replace');
		const m = mask(w);
		return ((x & ~(m << f)) | ((v & m) << f)) >>> 0;
	},
	rrotate: (x, by) => bitFunctions.lrotate(x, -checkInteger(by, 2, 'rrotate')),
	rshift: (x, by) => shift(u32(x, 1, 'rshift'), -checkInteger(by, 2, 'rshift')),
};

function byteAt(s, i, fallback, n, fname) { // a position in bytes, negative from the end
	i = optional(i, fallback, checkInteger, n, fname);
	return i >= 0 ? i : i < -s.length ? 0 : s.length + i + 1;
}
const isContinuation = (s, i) => (s.charCodeAt(i) & 0xC0) === 0x80;
const utf8Functions = {
	char: (...codes) => codes.map((c, k) => {
		const v = checkInteger(c, k + 1, 'char');
		return v >= 0 && v <= 0x10FFFF ? S.charBytes(v) : argError(k + 1, 'char', 'value out of range');
	}).join(''),
	charpattern: '[\x00-\x7F\xC2-\xF4][\x80-\xBF]*',
	codepoint(s, i, j) {
		s = checkString(s, 1, 'codepoint');
		i = byteAt(s, i, 1, 2, 'codepoint');
		j = byteAt(s, j, i, 3, 'codepoint');
		if (i < 1) argError(2, 'codepoint', 'out of range');
		if (j > s.length) argError(3, 'codepoint', 'out of range');
		const out = [];
		for (let k = i - 1; k < j;) {
			const c = S.decodeAt(s, k) || raise('invalid UTF-8 code');
			out.push(c[0]);
			k += c[1];
		}
		return out;
	},
	codes(s) {
		s = checkString(s, 1, 'codes');
		return [(_, i) => {
			let k = i; // from 1: the character that was given last
			if (k > 0) { while (k < s.length && isContinuation(s, k)) k++; }
			if (k >= s.length) return undefined;
			const c = S.decodeAt(s, k) || raise('invalid UTF-8 code');
			return [k + 1, c[0]];
		}, s, 0];
	},
	graphemes(s) { // one code point at a time: joined signs are not known here
		s = checkString(s, 1, 'graphemes');
		let k = 0;
		return () => {
			if (k >= s.length) return undefined;
			const from = k;
			k += (S.decodeAt(s, k) || [0, 1])[1];
			return [from + 1, k];
		};
	},
	len(s, i, j) {
		s = checkString(s, 1, 'len');
		i = byteAt(s, i, 1, 2, 'len');
		j = byteAt(s, j, -1, 3, 'len');
		let n = 0;
		for (let k = i - 1; k < j; n++) {
			const c = S.decodeAt(s, k);
			if (c === null) return [undefined, k + 1];
			k += c[1];
		}
		return n;
	},
	offset(s, n, i) {
		s = checkString(s, 1, 'offset');
		n = checkInteger(n, 2, 'offset');
		let k = byteAt(s, i, n >= 0 ? 1 : s.length + 1, 3, 'offset') - 1;
		if (k < 0 || k > s.length) argError(3, 'offset', 'position out of range');
		if (n === 0) { while (k > 0 && isContinuation(s, k)) k--; return k + 1; }
		if (isContinuation(s, k)) raise('initial position is a continuation byte');
		if (n < 0) {
			while (n < 0 && k > 0) { do k--; while (k > 0 && isContinuation(s, k)); n++; }
		} else {
			n--;
			while (n > 0 && k < s.length) { do k++; while (isContinuation(s, k)); n--; }
		}
		return n === 0 ? k + 1 : undefined;
	},
	nfcnormalize: (s) => fromText(toText(checkString(s, 1, 'nfcnormalize')).normalize('NFC')),
	nfdnormalize: (s) => fromText(toText(checkString(s, 1, 'nfdnormalize')).normalize('NFD')),
};

function* pcall(f, ...args) {
	if (typeof f !== 'function') f = callable(f);
	try {
		const r = f(...args);
		const v = f.$g ? yield* r : r;
		return Array.isArray(v) ? [true, ...v] : [true, v];
	} catch (e) { return [false, errorValue(e)]; }
}
function plainPcall(f, ...args) { // of a function that is known never to yield
	try {
		const r = f(...args);
		return Array.isArray(r) ? [true, ...r] : [true, r];
	} catch (e) { return [false, errorValue(e)]; }
}
let handled = null; // the error a handler of xpcall is looking at: debug.traceback tells of it
function handle(handler, e) {
	const before = handled;
	handled = e instanceof LuaError ? e : null;
	try { return [false, ...spread(call(handler, errorValue(e)))]; } catch (e2) { return [false, errorValue(e2)]; } finally { handled = before; }
}
function* xpcall(f, handler, ...args) {
	checkFunction(handler, 2, 'xpcall');
	if (typeof f !== 'function') f = callable(f);
	try {
		const r = f(...args);
		const v = f.$g ? yield* r : r;
		return Array.isArray(v) ? [true, ...v] : [true, v];
	} catch (e) { return handle(handler, e); }
}
function plainXpcall(f, handler, ...args) {
	checkFunction(handler, 2, 'xpcall');
	try {
		const r = f(...args);
		return Array.isArray(r) ? [true, ...r] : [true, r];
	} catch (e) { return handle(handler, e); }
}

const checkThread = (v, n, fname) => (v instanceof Thread ? v : typeError(n, fname, 'thread', v));
const coroutineFunctions = {
	close(thread) {
		checkThread(thread, 1, 'close');
		if (thread.status === 'running' || thread.status === 'normal') raise(`cannot close ${thread.status} coroutine`);
		if (thread.status !== 'dead') closeThread(thread);
		return thread.failed === undefined ? true : [false, thread.failed];
	},
	create: (f) => new Thread(checkFunction(f, 1, 'create')),
	isyieldable: () => current !== null,
	resume(thread, ...args) {
		checkThread(thread, 1, 'resume');
		if (thread.status !== 'suspended') return [false, `cannot resume ${thread.status === 'normal' ? 'non-suspended' : thread.status} coroutine`];
		try { return [true, ...spread(resumeThread(thread, args))]; } catch (e) {
			thread.failed = errorValue(e);
			return [false, thread.failed];
		}
	},
	running: () => (current === null ? undefined : current),
	status: (thread) => checkThread(thread, 1, 'status').status,
	wrap(f) {
		const thread = new Thread(checkFunction(f, 1, 'wrap'));
		return (...args) => {
			if (thread.status !== 'suspended') raise(`cannot resume ${thread.status === 'normal' ? 'non-suspended' : thread.status} coroutine`);
			return resumeThread(thread, args);
		};
	},
	* yield(...values) { return yield values; },
};

function traceback(message, level) {
	if (message instanceof Thread) return '';
	const list = handled !== null ? framesOf(handled.sites) : framesOf(callSites()).slice(optional(level, 1, checkInteger, 2, 'traceback') - 1);
	return (message === undefined ? '' : `${tostring(message)}\n`) + traceText(list) + '\n';
}
const nothing = () => EMPTY;
const debugFunctions = {
	info(what, options, ...rest) { // debug.info([thread,] level or function, options)
		if (what instanceof Thread) return debugFunctions.info(options, ...rest);
		options = checkString(options, 2, 'info');
		let found = { chunk: null, line: 0, name: '' }, f = what;
		if (typeof what === 'number') {
			found = framesOf(callSites())[what - 1];
			f = undefined;
			if (!found) return EMPTY;
		} else checkFunction(what, 1, 'info');
		return [...options].map((o) => {
			switch (o) {
				case 's': return found.chunk || '[C]';
				case 'l': return found.line || -1;
				case 'n': return f ? f.name.replace(/_$/, '') : found.name;
				case 'f': return f;
			}
			return raise('invalid option');
		});
	},
	traceback,
	profilebegin: nothing,
	profileend: nothing,
	setmemorycategory: nothing,
	resetmemorycategory: nothing,
	getmemorycategory: () => '',
};

const DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
function osDate(fmt, seconds) {
	// "!" asks for UTC; Roblox gives UTC on a server either way, and so does this
	fmt = fmt.replace(/^!/, '');
	const d = new Date(seconds * 1000);
	const year = d.getUTCFullYear(), month = d.getUTCMonth(), day = d.getUTCDate(), hour = d.getUTCHours();
	const yday = Math.floor((Date.UTC(year, month, day) - Date.UTC(year, 0, 1)) / 86400000);
	if (fmt.startsWith('*t')) {
		return table({ year, month: month + 1, day, hour, min: d.getUTCMinutes(), sec: d.getUTCSeconds(), wday: d.getUTCDay() + 1, yday: yday + 1, isdst: false });
	}
	const two = (v) => String(v).padStart(2, '0');
	const h12 = hour % 12 === 0 ? 12 : hour % 12;
	const one = (c) => {
		switch (c) {
			case 'a': return DAYS[d.getUTCDay()].slice(0, 3);
			case 'A': return DAYS[d.getUTCDay()];
			case 'b': return MONTHS[month].slice(0, 3);
			case 'B': return MONTHS[month];
			case 'c': return ['a', 'b', 'd', 'X', 'Y'].map(one).join(' ');
			case 'd': return two(day);
			case 'D': case 'x': return `${two(month + 1)}/${two(day)}/${two(year % 100)}`;
			case 'F': return `${year}-${two(month + 1)}-${two(day)}`;
			case 'H': return two(hour);
			case 'I': return two(h12);
			case 'j': return String(yday + 1).padStart(3, '0');
			case 'm': return two(month + 1);
			case 'M': return two(d.getUTCMinutes());
			case 'p': return hour < 12 ? 'AM' : 'PM';
			case 'S': return two(d.getUTCSeconds());
			case 'T': case 'X': return `${two(hour)}:${two(d.getUTCMinutes())}:${two(d.getUTCSeconds())}`;
			case 'U': return two(Math.floor((yday + 7 - d.getUTCDay()) / 7));
			case 'w': return String(d.getUTCDay());
			case 'W': return two(Math.floor((yday + 7 - ((d.getUTCDay() + 6) % 7)) / 7));
			case 'y': return two(year % 100);
			case 'Y': return String(year);
			case 'Z': return 'UTC';
			case 'z': return '+0000';
			case '%': return '%';
		}
		return raise('invalid conversion specifier');
	};
	return fmt.replace(/%(.?)/g, (_, c) => one(c));
}

/*
	The global names of Luau itself. `host` gives what belongs to one place:
	scheduler, random (a Pcg), epoch (seconds since 1970 when the clock stood at 0), output(kind, text).
*/
function luauGlobals(host) {
	const { scheduler } = host;
	const show = host.show ? (values) => host.show(values) : (values) => values.map(tostring).join(' ');
	const say = (kind) => (...values) => { host.output(kind, show(values)); return EMPTY; };
	const delayed = (t, what, args) => {
		const thread = scheduler.thread(what, 2, 'delay');
		scheduler.after(t === undefined ? 0 : checkNumber(t, 1, 'delay'), thread, args);
		return thread;
	};
	function* wait(t) {
		scheduler.after(t === undefined ? 0 : checkNumber(t, 1, 'wait'), current, null);
		return first(yield EMPTY);
	}
	const globals = {
		assert(...values) {
			if (values.length === 0) raise("missing argument #1 to 'assert'");
			if (truthy(values[0])) return values;
			throw new LuaError(values.length > 1 ? values[1] : 'assertion failed!');
		},
		error(value, level) {
			level = optional(level, 1, checkInteger, 2, 'error');
			const sites = callSites();
			throw new LuaError(typeof value === 'string' && level > 0 ? where(level, sites) + value : value, sites);
		},
		getmetatable(v) {
			if (v instanceof Host || typeof v === 'string') return 'The metatable is locked';
			if (!(v instanceof LuaTable) || v.mt === null) return undefined;
			const guard = meta(v.mt, '__metatable');
			return guard === undefined ? v.mt : guard;
		},
		ipairs: (t) => [ipairsNext, checkTable(t, 1, 'ipairs'), 0],
		next: luaNext,
		pairs: (t) => [luaNext, checkTable(t, 1, 'pairs'), undefined],
		pcall,
		print: say('print'),
		rawequal,
		rawget: (t, k) => rawget(checkTable(t, 1, 'rawget'), k),
		rawlen: (t) => (typeof t === 'string' ? t.length : checkTable(t, 1, 'rawlen').arr.length),
		rawset(t, k, v) { rawset(writable(t, 'rawset'), k, v); return t; },
		select(n, ...values) {
			if (n === '#') return values.length;
			n = checkInteger(n, 1, 'select');
			if (n < 0) n = values.length + n + 1;
			if (n < 1) argError(1, 'select', 'index out of range');
			return values.slice(n - 1);
		},
		setmetatable(t, mt) {
			checkTable(t, 1, 'setmetatable');
			if (mt !== undefined) checkTable(mt, 2, 'setmetatable');
			if (t.frozen) raise('attempt to modify a readonly table');
			if (t.mt !== null && meta(t.mt, '__metatable') !== undefined) raise('cannot change a protected metatable');
			t.mt = mt === undefined ? null : mt;
			return t;
		},
		tonumber(v, base) {
			if (base === undefined || base === 10) return typeof v === 'number' ? v : typeof v === 'string' ? stringToNumber(v) : undefined;
			base = checkInteger(base, 2, 'tonumber');
			if (base < 2 || base > 36) argError(2, 'tonumber', 'base out of range');
			let s = checkString(v, 1, 'tonumber').trim().toLowerCase();
			const minus = s[0] === '-';
			s = s.replace(/^[+-]/, '');
			if (base === 16) s = s.replace(/^0x/, '');
			if (s === '' || [...s].some((c) => !(parseInt(c, 36) < base))) return undefined;
			let x = 0;
			for (const c of s) x = x * base + parseInt(c, 36);
			return minus ? -x : x;
		},
		tostring,
		type,
		typeof: typeOf,
		unpack: tableFunctions.unpack,
		warn: say('warn'),
		xpcall,
		_VERSION: 'Luau',
		_G: new LuaTable([], null),
		shared: new LuaTable([], null),
		math: libraryTable(mathFunctions(host)),
		string: libraryTable(stringMethods),
		table: libraryTable(tableFunctions),
		bit32: libraryTable(bitFunctions),
		utf8: libraryTable(utf8Functions),
		coroutine: libraryTable(coroutineFunctions),
		debug: libraryTable(debugFunctions),
		os: libraryTable({
			clock: () => scheduler.now,
			date(fmt, seconds) { return osDate(optional(fmt, '%c', checkString, 1, 'date'), optional(seconds, host.epoch + scheduler.now, checkNumber, 2, 'date')); },
			difftime: (a, b) => checkNumber(a, 1, 'difftime') - optional(b, 0, checkNumber, 2, 'difftime'),
			time(t) {
				if (t === undefined) return Math.floor(host.epoch + scheduler.now);
				checkTable(t, 1, 'time');
				const of = (k, fallback) => {
					const v = get(t, k);
					return v === undefined && fallback === undefined ? raise(`field '${k}' missing in date table`) : v === undefined ? fallback : checkInteger(v, 1, 'time');
				};
				return Date.UTC(of('year'), of('month') - 1, of('day'), of('hour', 12), of('min', 0), of('sec', 0)) / 1000;
			},
		}),
		task: libraryTable({
			cancel(thread) {
				checkThread(thread, 1, 'cancel');
				if (thread.status === 'running' || thread.status === 'normal') raise('cannot cancel thread');
				if (thread.status !== 'dead') closeThread(thread);
				return EMPTY;
			},
			defer: (what, ...args) => scheduler.defer(what, args),
			delay: (t, what, ...args) => delayed(t, what, args),
			desynchronize: nothing,
			spawn: (what, ...args) => scheduler.spawn(what, args),
			synchronize: nothing,
			wait,
		}),
		// the old names of the same
		delay(t, f) { delayed(t, f, []); return EMPTY; },
		elapsedTime: () => scheduler.now,
		spawn(f) { delayed(0, f, []); return EMPTY; },
		tick: () => host.epoch + scheduler.now,
		time: () => scheduler.now,
		* wait(t) { const passed = yield* wait(t); return [passed, scheduler.now]; },
		gcinfo: () => 0,
		collectgarbage: () => 0,
	};
	globals.Wait = globals.wait;
	globals.Spawn = globals.spawn;
	globals.Delay = globals.delay;
	return globals;
}

//==========================================================================
// Running compiled code
//==========================================================================
const forCompiled = { // the names compile.js uses
	$T: LuaTable, $D: Datatype, $N: EMPTY, $add: add, $sub: sub, $mul: mul, $div: div, $mod: modulo, $pow: power, $idiv: idiv, $unm: unm,
	$cat: concat, $len: len, $eq: eq, $lt: lt, $le: le, $gt: gt, $ge: ge, $ix: indexAny, $si: setAny, $get: get, $set: set,
	$f: first, $sp: spread, $cf: callable, $cm: callableMethod, $iter: iterate, $shape: shape, $ta: trim, $drive: drivePlain, $num: loopNumber,
	$str: tostring, $modn: mod, $pown: pow, $ns: numberToString, $pcall: plainPcall, $xpcall: plainXpcall,
	$tk(t, ...pairs) { for (let i = 0; i < pairs.length; i += 2) rawset(t, pairs[i], pairs[i + 1]); return t; },
};
let chunkSerial = 0;
/*
	Compiles a chunk. The result is a function that takes the environment, { import(path), get(name), set(name, value) },
	and gives the function of the whole chunk.
*/
function load(source, chunkName, luauNames) {
	const { code, lines, functions } = compile(source, { chunk: chunkName, luauNames });
	const filename = `luau:${++chunkSerial}:${chunkName}`;
	chunks.set(filename, { name: chunkName, lines, functions });
	return new vm.Script(code, { filename }).runInThisContext()(forCompiled);
}

//==========================================================================
// Between Luau and Node
//==========================================================================
/* A Luau table out of an object, an array or a Map of Luau values. */
function table(from) {
	if (Array.isArray(from)) return new LuaTable(trim(from.slice()), null);
	const t = new LuaTable([], null);
	for (const [k, v] of from instanceof Map ? from : Object.entries(from)) rawset(t, k, v);
	return t;
}
/* JavaScript to Luau, all the way down: text, arrays, objects, Maps. Functions and Luau values stay as they are. */
function toLua(v) {
	if (typeof v === 'string') return fromText(v);
	if (v === null) return undefined;
	if (typeof v !== 'object' || v instanceof LuaTable || v instanceof Host || v instanceof Thread) return v;
	if (Array.isArray(v)) return new LuaTable(trim(v.map(toLua)), null);
	const t = new LuaTable([], null);
	for (const [k, x] of v instanceof Map ? v : Object.entries(v)) rawset(t, toLua(k), toLua(x));
	return t;
}
/* Luau to JavaScript: a list becomes an array, a table with names an object, any other a Map. Engine values stay. */
function toJS(v, seen = new Map()) {
	if (typeof v === 'string') return toText(v);
	if (!(v instanceof LuaTable)) return v;
	if (seen.has(v)) return seen.get(v);
	const keys = hashKeys(v).filter((k) => rawget(v, k) !== undefined);
	let out;
	if (keys.length === 0) {
		seen.set(v, out = []);
		for (const x of v.arr) out.push(toJS(x, seen));
	} else if (v.arr.length === 0 && keys.every((k) => typeof k === 'string')) {
		seen.set(v, out = {});
		for (const k of keys) out[toText(k)] = toJS(rawget(v, k), seen);
	} else {
		seen.set(v, out = new Map());
		v.arr.forEach((x, k) => out.set(k + 1, toJS(x, seen)));
		for (const k of keys) out.set(toJS(k, seen), toJS(rawget(v, k), seen));
	}
	return out;
}

module.exports = {
	EMPTY, LuaTable, Host, Datatype, LuaError, Thread, Scheduler, Pcg,
	first, spread, truthy, type, typeOf, tostring, raise, argError, typeError, errorValue, internalFaults,
	checkTable, checkNumber, checkInteger, checkString, checkFunction, optional,
	rawget, rawset, get, set, call, callable, eq, resumeThread, closeThread, running,
	luauGlobals, libraryTable, load, table, toLua, toJS, toText, fromText, inspect, mod,
};
