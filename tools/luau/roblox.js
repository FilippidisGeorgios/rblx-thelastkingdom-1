'use strict';
/*
	roblox.js - a stand-in for the engine: the tree of instances, signals, parts and models, and the frame.

	A World is one running place. Two worlds share nothing but what never changes: enums, the data about classes, compiled
	code. What a class has (properties, defaults, methods, events) comes from api.json; what a method DOES is written here
	and in services.js with `describe`. A method that Roblox has and nobody wrote here gives nil, false, 0 or an empty table,
	and is noted in `world.unwritten`.

	There is no physics: a part stays where it is put. `world.hooks` is where a test hangs its own ray cast, its own joints...
*/
const { inspect } = require('node:util');
const R = require('./runtime.js');
const D = require('./datatypes.js');
const api = require('./api.json');

const { EMPTY, Host, LuaTable, Thread, Scheduler, Pcg, raise, typeOf, tostring, checkNumber, checkString, optional, truthy, toText, fromText, running } = R;
const { Enum, item, toEnumItem, Vector3, Vector2, CFrame, IDENTITY, V0, multiply, inverse, pointToWorld } = D;

//==========================================================================
// Signals
//==========================================================================
class Connection extends Host {
	constructor(signal, fn, once) {
		super();
		this.$signal = signal;
		this.$fn = fn;
		this.$once = once;
		this.$thread = null; // of a `Wait`
	}

	$index(k) {
		if (k === 'Connected') return this.$signal !== null;
		if (k === 'Disconnect' || k === 'disconnect') return disconnect;
		return raise(`${tostring(k)} is not a valid member of RBXScriptConnection`);
	}

	$text() { return 'Connection'; }
}
Object.defineProperty(Connection.prototype, '$typeof', { value: 'RBXScriptConnection' });
function disconnect(connection) {
	const signal = connection.$signal;
	if (signal !== null) {
		connection.$signal = null;
		const at = signal.$list.indexOf(connection);
		if (at >= 0) signal.$list.splice(at, 1);
	}
	return EMPTY;
}

class Signal extends Host {
	constructor(world, name) {
		super();
		this.$world = world;
		this.$name = name;
		this.$list = [];
	}

	$index(k) { return signalMethods[k] || raise(`${tostring(k)} is not a valid member of RBXScriptSignal`); }

	$text() { return `Signal ${this.$name}`; }

	/* Each handler runs as a thread of its own, the last connected first (Roblox does so too, but does not promise it). */
	$fire(...args) {
		if (this.$list.length === 0) return;
		const { scheduler, deferred } = this.$world;
		const list = this.$list.slice();
		for (let i = list.length - 1; i >= 0; i--) {
			const connection = list[i];
			if (connection.$signal === null) continue; // let go by one of the others
			if (connection.$once) disconnect(connection);
			const thread = connection.$thread || new Thread(connection.$fn);
			if (!deferred) scheduler.resume(thread, args);
			else if (connection.$once) scheduler.defer(thread, args);
			else scheduler.defer(new Thread(() => { if (connection.$signal !== null) scheduler.resume(thread, args); }), []);
		}
	}

	$close() { for (const connection of this.$list.slice()) disconnect(connection); }
}
Object.defineProperty(Signal.prototype, '$typeof', { value: 'RBXScriptSignal' });
function connect(signal, fn, once, fname) {
	if (typeof fn !== 'function') {
		if (!(fn instanceof LuaTable) || fn.mt === null) raise(`Attempt to connect failed: Passed value is not a function (${fname})`);
		fn = R.callable(fn);
	}
	const connection = new Connection(signal, fn, once);
	signal.$list.push(connection);
	return connection;
}
const signalMethods = Object.assign(Object.create(null), {
	Connect: (signal, fn) => connect(signal, fn, false, 'Connect'),
	ConnectParallel: (signal, fn) => connect(signal, fn, false, 'ConnectParallel'),
	Once: (signal, fn) => connect(signal, fn, true, 'Once'),
	* Wait(signal) {
		const connection = connect(signal, () => EMPTY, true, 'Wait');
		connection.$thread = running();
		return yield EMPTY;
	},
});
signalMethods.connect = signalMethods.Connect;
signalMethods.wait = signalMethods.Wait;

//==========================================================================
// What a class has
//==========================================================================
const PROPERTY = 1, METHOD = 2, EVENT = 3;
const behaviours = Object.create(null);
/* What the members of a class do: props { name: { get(self), set(self, value) } }, methods { name(self, ...) }, init(self). */
function describe(names, what) {
	for (const name of names.split(' ')) {
		const own = behaviours[name] || (behaviours[name] = { props: {}, methods: {}, init: [] });
		Object.assign(own.props, what.props);
		Object.assign(own.methods, what.methods);
		if (what.init) own.init.push(what.init);
	}
}

const VALUES = { // the class a value of this type must have
	Vector3: D.Vector3, Vector2: D.Vector2, Vector3int16: D.Vector3int16, CFrame: D.CFrame, OptionalCFrame: D.CFrame, Color3: D.Color3, BrickColor: D.BrickColor, UDim: D.UDim,
	UDim2: D.UDim2, Rect: D.Rect, NumberRange: D.NumberRange, NumberSequence: D.NumberSequence, ColorSequence: D.ColorSequence, Font: D.Font, Region3: D.Region3,
};
function fallbackOf(m, short) { // the value while nobody has set it
	switch (m.type) {
		case 'Bool': return short === true;
		case 'Int32': case 'Int64': case 'Float32': case 'Float64': return short || 0;
		case 'String': case 'ContentId': return fromText(short || '');
		case 'Enum': {
			const type = Enum.$types.get(m.enumName);
			return type && (type.$byValue.get(short || 0) || type.$items[0]);
		}
	}
	return D.fromShort(m.type, short || undefined);
}
function property(name, text, own) {
	const readOnly = text[0] === '!';
	const [type, enumName] = (readOnly ? text.slice(1) : text).split(':');
	const m = { kind: PROPERTY, name, type, enumName, readOnly, fallback: undefined, get: undefined, set: undefined };
	m.fallback = fallbackOf(m);
	return Object.assign(m, own);
}
function stub(className, name, code) { // a method that nobody wrote
	const id = `${className}:${name}`;
	return (self) => {
		const world = self.$world;
		world.unwritten.set(id, (world.unwritten.get(id) || 0) + 1);
		if (world.strict) raise(`${id} is not written in tools/luau`);
		switch (code) {
			case 'v': return EMPTY;
			case 'b': return false;
			case 'n': return 0;
			case 's': return '';
			case 't': return R.table([]);
			case 'g': return new Signal(world, name);
		}
		return D.fromShort(code);
	};
}

const infos = new Map();
function classInfo(name) {
	const known = infos.get(name);
	if (known !== undefined) return known;
	const data = api.classes[name];
	if (data === undefined) return null;
	const [superName, flags, props, defaults, methods, events] = data;
	const base = superName === '' ? null : classInfo(superName);
	const own = behaviours[name] || { props: {}, methods: {}, init: [] };
	const members = Object.assign(Object.create(null), base && base.members);
	const info = {
		name, base, members, creatable: flags.includes('c'), service: flags.includes('s'),
		kinds: new Set(base === null ? [] : base.kinds).add(name),
		init: [...(base === null ? [] : base.init), ...own.init],
	};
	for (const p of Object.keys(props)) {
		if (props[p][0] !== '=' && !/^!?(Attributes|Tags)$/.test(props[p])) members[p] = property(p, props[p], own.props[p]);
	}
	for (const p of Object.keys(own.props)) { // a subclass that does it its own way, or something api.json has not heard of
		if (!(p in props)) members[p] = members[p] && members[p].kind === PROPERTY ? { ...members[p], ...own.props[p] } : property(p, own.props[p].type || '!Any', own.props[p]);
	}
	for (const p of Object.keys(defaults)) {
		const m = members[p];
		if (m !== undefined && m.kind === PROPERTY) members[p] = { ...m, fallback: fallbackOf(m, defaults[p]) };
	}
	for (const p of Object.keys(props)) if (props[p][0] === '=') members[p] = members[props[p].slice(1)];
	for (const e of events) if (!(e in own.props)) members[e] = { kind: EVENT, name: e };
	for (const m of Object.keys(methods)) { // (the API lists some methods again on a subclass: then the one that is written stays)
		if (!(m in own.methods) && !(members[m] && members[m].written)) members[m] = { kind: METHOD, fn: stub(name, m, methods[m]) };
	}
	for (const m of Object.keys(own.methods)) members[m] = { kind: METHOD, fn: own.methods[m], written: true };
	for (const m of [...Object.keys(methods), ...events]) { // the old names in small letters
		const big = m[0].toUpperCase() + m.slice(1);
		if (big !== m && members[big] !== undefined) members[m] = members[big];
	}
	infos.set(name, info);
	return info;
}

const cannot = (m, v, expected) => raise(`Unable to assign property ${m.name}. ${expected} expected, got ${typeOf(v)}`);
function numberFor(m, v) {
	if (typeof v === 'number') return v;
	const x = typeof v === 'string' ? Number(v.trim() || NaN) : NaN;
	return x === x ? x : cannot(m, v, 'number');
}
function convert(m, v) { // a value as the property keeps it
	switch (m.type) {
		case 'Float32': return Math.fround(numberFor(m, v));
		case 'Float64': return numberFor(m, v);
		case 'Int32': case 'Int64': return Math.trunc(numberFor(m, v)) + 0;
		case 'Bool': return truthy(v);
		case 'String': case 'ContentId': return typeof v === 'string' ? v : typeof v === 'number' ? tostring(v) : cannot(m, v, 'string');
		case 'Enum': return toEnumItem(m.enumName, v) || (typeof v === 'string' || typeof v === 'number' ? raise(`Invalid value "${v}" for enum ${m.enumName}`) : cannot(m, v, `Enum.${m.enumName}`));
		case 'Ref': return v === undefined || v instanceof Instance ? v : cannot(m, v, 'Instance');
		case 'Callback': return v === undefined || typeof v === 'function' ? v : cannot(m, v, 'function');
	}
	const Class = VALUES[m.type];
	return Class === undefined || v instanceof Class ? v : cannot(m, v, m.type);
}

//==========================================================================
// An instance
//==========================================================================
class Instance extends Host {
	constructor(world, info) {
		super();
		this.$world = world;
		this.$class = info;
		this.$name = info.name;
		this.$parent = null;
		this.$children = [];
		this.$values = Object.create(null); // the properties that were set
		this.$attributes = null;
		this.$tags = null;
		this.$signals = null; // by event name; "p:Name" when a property changes, "a:Name" an attribute
		this.$waiting = null; // WaitForChild: [{ name, thread, open }]
		this.$dead = false;
		for (const init of info.init) init(this);
	}

	$index(k) {
		const m = this.$class.members[k];
		if (m !== undefined) {
			if (m.kind === PROPERTY) return read(this, m);
			return m.kind === METHOD ? m.fn : this.$signal(m.name);
		}
		const child = typeof k === 'string' ? childNamed(this, k) : undefined;
		return child !== undefined ? child : raise(`${tostring(k)} is not a valid member of ${this.$class.name} "${fullName(this)}"`);
	}

	$newindex(k, v) {
		const m = this.$class.members[k];
		if (m === undefined || m.kind !== PROPERTY) raise(`${tostring(k)} is not a valid member of ${this.$class.name} "${fullName(this)}"`);
		if (m.readOnly) raise(`Unable to assign property ${tostring(k)}. Property is read only`);
		write(this, m, v);
	}

	$text() { return this.$name; }

	$signal(key) {
		if (this.$signals === null) this.$signals = new Map();
		let signal = this.$signals.get(key);
		if (signal === undefined) {
			signal = new Signal(this.$world, key.replace(/^[pa]:/, ''));
			this.$signals.set(key, signal);
			if (key === 'AncestryChanged') this.$world.ancestry++;
		}
		return signal;
	}

	$fire(key, ...args) {
		const signal = this.$signals === null ? undefined : this.$signals.get(key);
		if (signal !== undefined) signal.$fire(...args);
	}

	[inspect.custom]() { return `${this.$class.name} "${toText(fullName(this))}"`; }
}
Object.defineProperty(Instance.prototype, '$typeof', { value: 'Instance' });

function read(self, m) {
	if (m.get !== undefined) return m.get(self);
	const v = self.$values[m.name];
	return v === undefined ? m.fallback : v;
}
const prop = (self, name) => read(self, self.$class.members[name]); // the same by name, for the code here
function write(self, m, v) {
	v = convert(m, v);
	if (m.set !== undefined) { m.set(self, v); return; }
	store(self, m.name, v);
}
const sameValue = (a, b) => a === b || (a instanceof Host && a.$eq(b)) || (a !== a && b !== b);
/* Keeps a value and tells whoever listens, if it is another one than before. */
function store(self, name, v) {
	const m = self.$class.members[name];
	const old = self.$values[name];
	if (sameValue(old === undefined && m !== undefined ? m.fallback : old, v)) return false;
	self.$values[name] = v;
	if (name === 'Size' && self.$world.parts !== null) self.$world.parts.moved(self);
	if (m === undefined || m.type !== 'Callback') changed(self, name);
	return true;
}
function changed(self, name) {
	if (self.$signals === null) return;
	self.$fire(`p:${name}`);
	if (!self.$class.kinds.has('ValueBase')) self.$fire('Changed', name);
	else if (name === 'Value') self.$fire('Changed', prop(self, 'Value'));
}

const isA = (v, className) => v instanceof Instance && v.$class.kinds.has(className);
function childNamed(self, name) {
	for (const child of self.$children) if (child.$name === name) return child;
	return undefined;
}
function isInside(self, ancestor) { // below it; not the thing itself
	for (let p = self.$parent; p !== null; p = p.$parent) if (p === ancestor) return true;
	return false;
}
function fullName(self) {
	let out = self.$name;
	for (let p = self.$parent; p !== null && p !== p.$world.game; p = p.$parent) out = `${p.$name}.${out}`;
	return out;
}
/* Everything below, a parent before its children. */
function descendants(self, out = []) {
	for (const child of self.$children) {
		out.push(child);
		if (child.$children.length > 0) descendants(child, out);
	}
	return out;
}

function listeners(from, key) { // the signals of that name from here up that somebody listens to
	const out = [];
	for (let p = from; p !== null; p = p.$parent) {
		const signal = p.$signals === null ? undefined : p.$signals.get(key);
		if (signal !== undefined && signal.$list.length > 0) out.push(signal);
	}
	return out;
}
function setParent(self, parent) {
	const world = self.$world;
	const old = self.$parent;
	if (parent === undefined) parent = null;
	if (parent === old) return;
	const called = (p) => (p === null ? 'NULL' : p.$name);
	if (self.$dead || self === world.game || (self.$class.service && old === world.game)) raise(`The Parent property of ${self.$name} is locked, current parent: ${called(old)}, new parent ${called(parent)}`);
	if (parent === self) raise(`Attempt to set ${fullName(self)} as its own parent`);
	if (parent !== null && isInside(parent, self)) raise(`Attempt to set parent of ${fullName(self)} to ${fullName(parent)} would result in circular reference`);
	if (parent !== null && parent.$world !== world) raise(`${fullName(parent)} belongs to another place`);
	let all = null;
	const everything = () => all || (all = [self, ...descendants(self)]);
	const { game } = world;
	const was = old !== null && (old === game || isInside(old, game)), is = parent !== null && (parent === game || isInside(parent, game));
	for (const signal of listeners(old, 'DescendantRemoving')) for (const d of everything()) signal.$fire(d);
	if (was && !is) for (const d of world.tagged === 0 ? EMPTY : everything()) if (d.$tags !== null) for (const tag of d.$tags) world.tag(tag).removed.$fire(d);
	if (old !== null) old.$children.splice(old.$children.indexOf(self), 1);
	self.$parent = parent;
	if (world.parts !== null) {
		const within = (p) => p !== null && (p === world.workspace || isInside(p, world.workspace)), now = within(parent);
		if (now !== within(old)) for (const d of everything()) if (isA(d, 'BasePart')) { if (now) world.parts.add(d); else world.parts.remove(d); }
	}
	if (old !== null) old.$fire('ChildRemoved', self);
	if (parent !== null && self.$parent === parent) {
		parent.$children.push(self);
		if (parent.$waiting !== null) childArrived(parent, self);
		parent.$fire('ChildAdded', self);
		for (const signal of listeners(parent, 'DescendantAdded')) for (const d of everything()) signal.$fire(d);
		if (is && !was) for (const d of world.tagged === 0 ? EMPTY : everything()) if (d.$tags !== null) for (const tag of d.$tags) world.tag(tag).added.$fire(d);
	}
	if (world.ancestry > 0) for (const d of everything()) d.$fire('AncestryChanged', self, parent === null ? undefined : parent);
	changed(self, 'Parent');
}
function childArrived(parent, child) {
	for (const waiter of parent.$waiting.slice()) if (waiter.name === child.$name) stopWaiting(parent, waiter, [child]);
}
function stopWaiting(parent, waiter, args) {
	if (!waiter.open) return;
	waiter.open = false;
	parent.$waiting.splice(parent.$waiting.indexOf(waiter), 1);
	parent.$world.scheduler.defer(waiter.thread, args);
}

function destroy(self) {
	if (self.$dead) return;
	self.$fire('Destroying');
	setParent(self, null);
	self.$dead = true;
	for (const child of self.$children.slice()) destroy(child);
	if (self.$tags !== null) for (const tag of self.$tags) self.$world.tag(tag).all.delete(self);
	if (self.$signals !== null) for (const signal of self.$signals.values()) signal.$close();
}

/* A copy with everything below it; references among the copied point to the copies. `world`: into another place. */
function clone(self, world = self.$world) {
	const copies = new Map();
	const copy = (one) => {
		if (!prop(one, 'Archivable')) return null;
		const c = new Instance(world, one.$class);
		copies.set(one, c);
		c.$name = one.$name;
		Object.assign(c.$values, one.$values);
		if (one.$attributes !== null) c.$attributes = new Map(one.$attributes);
		if (one.$tags !== null && one.$tags.size > 0) {
			c.$tags = new Set(one.$tags);
			world.tagged++;
			for (const tag of c.$tags) world.tag(tag).all.add(c);
		}
		for (const child of one.$children) {
			const below = copy(child);
			if (below !== null) { below.$parent = c; c.$children.push(below); }
		}
		return c;
	};
	const top = copy(self);
	if (top === null) return undefined;
	for (const c of copies.values()) {
		for (const k of Object.keys(c.$values)) {
			const v = c.$values[k];
			if (v instanceof Instance) c.$values[k] = copies.get(v) || (v.$world === world ? v : undefined);
		}
	}
	return top;
}

const ATTRIBUTE_TYPES = new Set(['string', 'boolean', 'number', 'UDim', 'UDim2', 'BrickColor', 'Color3', 'Vector2', 'Vector3', 'CFrame', 'NumberSequence', 'ColorSequence', 'NumberRange', 'Rect', 'Font', 'EnumItem']);
const need = (v) => (v === undefined ? raise('Argument 1 missing or nil') : checkString(v, 1, 'name'));
const list = (array) => new LuaTable(array, null);

describe('Object', {
	props: { ClassName: { get: (self) => self.$class.name } },
	methods: {
		IsA: (self, className) => self.$class.kinds.has(className),
		GetPropertyChangedSignal(self, name) {
			const m = self.$class.members[need(name)];
			return m !== undefined && m.kind === PROPERTY ? self.$signal(`p:${m.name}`) : raise(`${name} is not a valid property name.`);
		},
	},
});
describe('Instance', {
	props: {
		Name: {
			get: (self) => self.$name,
			set(self, v) {
				if (v === self.$name) return;
				self.$name = v;
				changed(self, 'Name');
				if (self.$parent !== null && self.$parent.$waiting !== null) childArrived(self.$parent, self);
			},
		},
		Parent: { get: (self) => (self.$parent === null ? undefined : self.$parent), set: setParent },
	},
	methods: {
		AddTag(self, tag) {
			need(tag);
			if (self.$tags === null) self.$tags = new Set();
			if (!self.$tags.has(tag)) {
				self.$tags.add(tag);
				self.$world.tagged++;
				self.$world.tag(tag).all.add(self);
				if (isInside(self, self.$world.game)) self.$world.tag(tag).added.$fire(self);
			}
			return EMPTY;
		},
		RemoveTag(self, tag) {
			if (self.$tags === null || !self.$tags.delete(need(tag))) return EMPTY;
			self.$world.tag(tag).all.delete(self);
			if (isInside(self, self.$world.game)) self.$world.tag(tag).removed.$fire(self);
			return EMPTY;
		},
		HasTag: (self, tag) => self.$tags !== null && self.$tags.has(need(tag)),
		GetTags: (self) => list(self.$tags === null ? [] : [...self.$tags]),
		ClearAllChildren(self) { for (const child of self.$children.slice()) destroy(child); return EMPTY; },
		Clone: (self) => clone(self),
		Destroy(self) { destroy(self); return EMPTY; },
		Remove(self) { setParent(self, null); for (const child of self.$children.slice()) setParent(child, null); return EMPTY; },
		FindFirstChild(self, name, recursive) {
			need(name);
			const child = childNamed(self, name);
			return child !== undefined || !truthy(recursive) ? child : descendants(self).find((d) => d.$name === name);
		},
		FindFirstDescendant: (self, name) => descendants(self).find((d) => d.$name === need(name)),
		FindFirstChildOfClass: (self, className) => self.$children.find((c) => c.$class.name === need(className)),
		FindFirstChildWhichIsA: (self, className, recursive) => (truthy(recursive) ? descendants(self) : self.$children).find((c) => c.$class.kinds.has(need(className))),
		FindFirstAncestor(self, name) { need(name); for (let p = self.$parent; p !== null; p = p.$parent) if (p.$name === name) return p; return undefined; },
		FindFirstAncestorOfClass(self, className) { need(className); for (let p = self.$parent; p !== null; p = p.$parent) if (p.$class.name === className) return p; return undefined; },
		FindFirstAncestorWhichIsA(self, className) { need(className); for (let p = self.$parent; p !== null; p = p.$parent) if (p.$class.kinds.has(className)) return p; return undefined; },
		GetChildren: (self) => list(self.$children.slice()),
		GetDescendants: (self) => list(descendants(self)),
		QueryDescendants: (self, selector) => list(query(self, need(selector))),
		GetFullName: (self) => fullName(self),
		GetDebugId: (self) => `0_${self.$id || (self.$id = ++self.$world.serial)}`,
		IsDescendantOf: (self, ancestor) => (ancestor === undefined ? self.$parent === null : isInside(self, ancestor)),
		IsAncestorOf: (self, other) => isInside(other, self),
		GetAttribute: (self, name) => (self.$attributes === null ? undefined : self.$attributes.get(need(name))),
		GetAttributes: (self) => R.table(self.$attributes || new Map()),
		SetAttribute(self, name, v) {
			if (!/^[\w./-]{1,100}$/.test(need(name)) || name.startsWith('RBX')) raise(`Attribute name "${name}" is not valid`);
			if (v !== undefined && !ATTRIBUTE_TYPES.has(typeOf(v))) raise(`${typeOf(v)} is not a supported attribute type`);
			if (self.$attributes === null) self.$attributes = new Map();
			if (sameValue(self.$attributes.get(name), v)) return EMPTY;
			if (v === undefined) self.$attributes.delete(name);
			else self.$attributes.set(name, v);
			self.$fire(`a:${name}`);
			self.$fire('AttributeChanged', name);
			return EMPTY;
		},
		GetAttributeChangedSignal: (self, name) => self.$signal(`a:${need(name)}`),
		* WaitForChild(self, name, timeout) {
			const found = childNamed(self, need(name));
			if (found !== undefined) return found;
			const { scheduler } = self.$world;
			const waiter = { name, thread: running(), open: true };
			(self.$waiting || (self.$waiting = [])).push(waiter);
			const later = (seconds, f) => scheduler.after(seconds, new Thread(() => { if (waiter.open) f(); return EMPTY; }), []);
			if (timeout !== undefined) later(checkNumber(timeout, 2, 'WaitForChild'), () => stopWaiting(self, waiter, []));
			else later(5, () => self.$world.output('warn', `Infinite yield possible on '${fullName(self)}:WaitForChild("${name}")'`));
			return R.first(yield EMPTY);
		},
	},
});

/* The simple selectors: Class, .Tag, #Name, [Property = value], put together, one inside another, several with commas. */
function query(self, selector) {
	const parse = (text) => {
		const tests = [];
		const rest = text.replace(/([.#]?)([\w*]+)|\[\s*(\$?)(\w+)\s*(?:=\s*("[^"]*"|[^\]]+?)\s*)?\]/g, (_, mark, name, attribute, key, value) => {
			if (key !== undefined) {
				const wanted = value === undefined ? undefined : value.replace(/^"|"$/g, '');
				tests.push((d) => {
					const m = d.$class.members[key];
					const v = attribute ? d.$attributes && d.$attributes.get(key) : m && m.kind === PROPERTY ? read(d, m) : undefined;
					return v !== undefined && v !== null && (wanted === undefined || tostring(v) === wanted);
				});
			} else if (mark === '.') tests.push((d) => d.$tags !== null && d.$tags.has(name));
			else if (mark === '#') tests.push((d) => d.$name === name);
			else if (name !== '*') tests.push((d) => d.$class.kinds.has(name));
			return '';
		});
		if (rest.trim() !== '') raise(`QueryDescendants: the selector "${text}" is not understood in tools/luau`);
		return (d) => tests.every((test) => test(d));
	};
	const found = new Set();
	for (const one of selector.split(',')) {
		const steps = one.trim().split(/\s*(>>|>|\s)\s*(?![^[]*\])/); // test, sign, test, sign, test
		let from = [self];
		for (let i = 0; i < steps.length; i += 2) {
			const test = parse(steps[i]);
			const direct = steps[i - 1] === '>';
			from = [...new Set(from.flatMap((f) => (direct ? f.$children : descendants(f)).filter(test)))];
		}
		for (const d of from) found.add(d);
	}
	return descendants(self).filter((d) => found.has(d));
}

//==========================================================================
// Parts, attachments, joints
//==========================================================================
const cframeOf = (part) => {
	const { partCFrame } = part.$world.hooks; // a test with its own joints or physics says where a part is
	return (partCFrame && partCFrame(part)) || part.$values.CFrame || IDENTITY;
};
const at = (cf, p) => new CFrame(p.X, p.Y, p.Z, cf.$00, cf.$01, cf.$02, cf.$10, cf.$11, cf.$12, cf.$20, cf.$21, cf.$22);
const RAD = Math.PI / 180;
const degrees = (cf, order) => new Vector3(...D.toEuler(cf, order).map((a) => a / RAD));
const turned = (cf, order, v) => at(D.fromEuler(order, v.X * RAD, v.Y * RAD, v.Z * RAD), cf);

/* In Studio a thing that is put where there is no place (0/0 in its CFrame) is not drawn any more, and nobody says a word. Here it is an error,
   on the line that does it. */
function somewhere(self, cf) {
	const sum = cf.X + cf.Y + cf.Z + cf.$00 + cf.$01 + cf.$02 + cf.$10 + cf.$11 + cf.$12 + cf.$20 + cf.$21 + cf.$22;
	if (!Number.isFinite(sum)) raise(`${self.$class.name || self.ClassName || 'a thing'} ${prop(self, 'Name')} is put where there is no place (its CFrame holds numbers that are none): ${cf.$text ? cf.$text() : cf}`);
}
/* The new place of anything with a CFrame property, and word to those who listen to it. */
function putAt(self, cf) {
	const old = self.$values.CFrame || IDENTITY;
	if (old.$eq(cf)) return;
	somewhere(self, cf);
	self.$values.CFrame = cf;
	if (self.$world.parts !== null) self.$world.parts.moved(self);
	if (self.$signals === null) return;
	changed(self, 'CFrame');
	if (!old.Position.$eq(cf.Position)) changed(self, 'Position');
	if (!old.Rotation.$eq(cf.Rotation) && self.$class.members.Orientation !== undefined) { changed(self, 'Orientation'); changed(self, 'Rotation'); }
}
const placed = (where) => ({ // Position, Orientation and Rotation out of one CFrame
	CFrame: { get: where, set: putAt },
	Position: { get: (self) => where(self).Position, set: (self, v) => putAt(self, at(where(self), v)) },
	Orientation: { get: (self) => degrees(where(self), 'YXZ'), set: (self, v) => putAt(self, turned(where(self), 'YXZ', v)) },
	Rotation: { get: (self) => degrees(where(self), 'XYZ'), set: (self, v) => putAt(self, turned(where(self), 'XYZ', v)) },
});

const eighth = (c) => new D.Color3(...[c.R, c.G, c.B].map((v) => Math.round(Math.max(0, Math.min(1, v)) * 255) / 255)); // a part's colour has 8 bits
describe('BasePart', {
	props: {
		...placed(cframeOf),
		Size: { set: (self, v) => { store(self, 'Size', new Vector3(Math.max(0.001, v.X), Math.max(0.001, v.Y), Math.max(0.001, v.Z))); } },
		Color: { set: (self, v) => { store(self, 'Color', eighth(v)); } },
		BrickColor: { get: (self) => D.nearestBrick(prop(self, 'Color')), set: (self, v) => { store(self, 'Color', v.Color); } },
		AssemblyMass: { get: (self) => massOf(self) },
		AssemblyRootPart: { get: (self) => self },
		AssemblyCenterOfMass: { get: (self) => cframeOf(self).Position },
		ExtentsCFrame: { get: cframeOf },
		ExtentsSize: { get: (self) => prop(self, 'Size') },
		Mass: { get: (self) => massOf(self) },
	},
	methods: {
		GetMass: (self) => massOf(self),
		ApplyImpulse(self, v) { const mass = massOf(self); store(self, 'AssemblyLinearVelocity', new Vector3(...['X', 'Y', 'Z'].map((k) => prop(self, 'AssemblyLinearVelocity')[k] + v[k] / mass))); return EMPTY; },
		GetVelocityAtPosition: (self) => prop(self, 'AssemblyLinearVelocity'),
		GetConnectedParts: (self) => list([self, ...jointsOf(self).map((j) => j.part)]),
		GetJoints: (self) => list(jointsOf(self).map((j) => j.joint)),
		CanSetNetworkOwnership: () => true,
		IsGrounded: (self) => prop(self, 'Anchored'),
		GetNoCollisionConstraints: () => list([]),
	},
});
function massOf(part) {
	const size = prop(part, 'Size');
	const custom = part.$values.CustomPhysicalProperties;
	return Math.fround(size.X * size.Y * size.Z * (custom ? custom.Density : 0.7));
}

const underOf = (attachment) => { // what it hangs on, in the world
	const parent = attachment.$parent;
	return isA(parent, 'BasePart') ? cframeOf(parent) : isA(parent, 'Attachment') ? worldOf(parent) : IDENTITY;
};
const worldOf = (attachment) => multiply(underOf(attachment), attachment.$values.CFrame || IDENTITY);
// sets it so that its place in the world becomes cf (reckoned from what it hangs on, not from where it was: an error of the last
// figure would double with every time it is set, and after a hundred pictures be greater than the world)
const intoWorld = (attachment, cf) => putAt(attachment, multiply(inverse(underOf(attachment)), cf));
describe('Attachment', {
	props: {
		...placed((self) => self.$values.CFrame || IDENTITY),
		Axis: { get: (self) => (self.$values.CFrame || IDENTITY).XVector },
		SecondaryAxis: { get: (self) => (self.$values.CFrame || IDENTITY).YVector },
		WorldCFrame: { get: worldOf, set: intoWorld },
		WorldPosition: { get: (self) => worldOf(self).Position, set: (self, v) => intoWorld(self, at(worldOf(self), v)) },
		WorldOrientation: { get: (self) => degrees(worldOf(self), 'YXZ'), set: (self, v) => intoWorld(self, turned(worldOf(self), 'YXZ', v)) },
		WorldRotation: { get: (self) => degrees(worldOf(self), 'XYZ') },
		WorldAxis: { get: (self) => worldOf(self).XVector },
		WorldSecondaryAxis: { get: (self) => worldOf(self).YVector },
	},
});

const bends = { Transform: { set: (self, v) => { somewhere(self, v); store(self, 'Transform', v); } } };
describe('Motor6D', { props: bends });
describe('AnimationConstraint', { props: bends });
const offsetOf = (joint) => { // from the first part to the second
	const v = joint.$values;
	if (isA(joint, 'JointInstance')) return multiply(multiply(v.C0 || IDENTITY, v.Transform || IDENTITY), inverse(v.C1 || IDENTITY));
	if (isA(joint, 'AnimationConstraint')) return multiply(multiply(prop(v.Attachment0, 'CFrame'), v.Transform || IDENTITY), inverse(prop(v.Attachment1, 'CFrame')));
	return v.$offset; // a WeldConstraint keeps the parts as they were when it got them
};
const endsOf = (joint) => (isA(joint, 'AnimationConstraint')
	? ['Attachment0', 'Attachment1'].map((k) => joint.$values[k] && joint.$values[k].$parent)
	: [joint.$values.Part0, joint.$values.Part1]);
const isJoint = (d) => isA(d, 'JointInstance') || isA(d, 'WeldConstraint') || isA(d, 'AnimationConstraint');
function jointsOf(part, among) {
	let top = part;
	while (top.$parent !== null && top.$parent !== part.$world.game) top = top.$parent;
	const out = [];
	for (const joint of among || [top, ...descendants(top)].filter(isJoint)) {
		const [a, b] = endsOf(joint);
		if (!a || !b) continue;
		if (a === part) out.push({ joint, part: b, offset: offsetOf(joint) });
		else if (b === part) out.push({ joint, part: a, offset: inverse(offsetOf(joint)) });
	}
	return out;
}
/*
	Puts every part that hangs from `root` where its joints say. There is no solver here, so nothing does this by itself:
	a test that wants to know where a hand is calls it after it has set the joints.
*/
function solveJoints(root) {
	let top = root;
	while (top.$parent !== null && top.$parent !== root.$world.game && top.$parent !== root.$world.workspace) top = top.$parent;
	const among = [top, ...descendants(top)].filter(isJoint);
	const done = new Set([root]);
	for (const from of done) {
		for (const { part, offset } of jointsOf(from, among)) {
			if (done.has(part)) continue;
			putAt(part, multiply(cframeOf(from), offset));
			done.add(part);
		}
	}
	return done.size;
}
const weldEnd = (name) => ({
	set(self, v) {
		if (!store(self, name, v)) return;
		const { Part0: a, Part1: b } = self.$values;
		self.$values.$offset = a && b ? multiply(inverse(cframeOf(a)), cframeOf(b)) : undefined;
	},
});
describe('WeldConstraint', { props: { Part0: weldEnd('Part0'), Part1: weldEnd('Part1'), Active: { get: (self) => Boolean(self.$values.Part0 && self.$values.Part1) && prop(self, 'Enabled') } } });
describe('JointInstance', { props: { Active: { get: (self) => Boolean(self.$values.Part0 && self.$values.Part1) && prop(self, 'Enabled') } } });

//==========================================================================
// Models
//==========================================================================
const partsOf = (self) => descendants(self).filter((d) => isA(d, 'BasePart'));
/* The box around these parts in the axes of `frame`: [its middle as a CFrame, its size]. */
function boundsOf(parts, frame) {
	if (parts.length === 0) return [frame, V0];
	const low = [Infinity, Infinity, Infinity], high = [-Infinity, -Infinity, -Infinity];
	const back = inverse(frame);
	for (const part of parts) {
		const c = multiply(back, cframeOf(part)), s = prop(part, 'Size');
		const half = [
			(Math.abs(c.$00) * s.X + Math.abs(c.$01) * s.Y + Math.abs(c.$02) * s.Z) / 2,
			(Math.abs(c.$10) * s.X + Math.abs(c.$11) * s.Y + Math.abs(c.$12) * s.Z) / 2,
			(Math.abs(c.$20) * s.X + Math.abs(c.$21) * s.Y + Math.abs(c.$22) * s.Z) / 2,
		];
		[c.X, c.Y, c.Z].forEach((v, k) => { low[k] = Math.min(low[k], v - half[k]); high[k] = Math.max(high[k], v + half[k]); });
	}
	const middle = new Vector3(...low.map((v, k) => (v + high[k]) / 2));
	return [at(frame, pointToWorld(frame, middle)), new Vector3(...low.map((v, k) => high[k] - v))];
}
/* No solid is cut or joined here: a union is a box round all its parts, and what is left of a cut part is its whole box. */
const solid = (boxOf) => (self, parts, collision, detail) => {
	const made = self.$world.create('UnionOperation'), [cframe, size] = boxOf(self, parts.arr);
	for (const k of ['Color', 'Material', 'MaterialVariant', 'Reflectance', 'Transparency', 'Anchored', 'CanCollide', 'CanTouch', 'CanQuery', 'CastShadow', 'CollisionGroup']) if (k in self.$values) made.$values[k] = self.$values[k];
	Object.assign(made.$values, { CFrame: cframe, Size: size });
	if (collision !== undefined) made.$values.CollisionFidelity = collision;
	if (detail !== undefined) made.$values.RenderFidelity = detail;
	return made;
};
const whole = solid((self) => [cframeOf(self), prop(self, 'Size')]);
describe('BasePart', { methods: { UnionAsync: solid((self, parts) => boundsOf([self, ...parts], cframeOf(self))), SubtractAsync: whole, IntersectAsync: whole } });
const primaryOf = (model) => { const p = model.$values.PrimaryPart; return p && isInside(p, model) ? p : undefined; };
function boundingBox(model) {
	const primary = primaryOf(model);
	return boundsOf(partsOf(model), primary ? cframeOf(primary).Rotation : IDENTITY);
}
function pivotOf(self) {
	if (isA(self, 'BasePart')) return multiply(cframeOf(self), prop(self, 'PivotOffset'));
	if (!isA(self, 'Model')) return self.$values.CFrame || IDENTITY;
	const primary = primaryOf(self);
	if (primary) return pivotOf(primary);
	return self.$values.WorldPivot || boundingBox(self)[0]; // the middle, as long as nobody has set it
}
function pivotTo(self, target) {
	if (isA(self, 'BasePart')) { putAt(self, multiply(target, inverse(prop(self, 'PivotOffset')))); return; }
	if (!isA(self, 'Model')) { putAt(self, target); return; }
	const back = inverse(pivotOf(self)), primary = primaryOf(self);
	const moved = (cf) => multiply(target, multiply(back, cf));
	const below = descendants(self);
	// (the primary part is put, not moved: turned a hundred times out of its own last turning it would grow, for each time doubles the error)
	for (const d of below) if (isA(d, 'BasePart')) putAt(d, d === primary ? multiply(target, inverse(prop(d, 'PivotOffset'))) : moved(cframeOf(d)));
	for (const d of below) if (d.$values.WorldPivot !== undefined) d.$values.WorldPivot = moved(d.$values.WorldPivot);
	if (self.$values.WorldPivot !== undefined || !primaryOf(self)) self.$values.WorldPivot = target;
}
const checkCFrame = (v, fname) => D.need(CFrame, v, 1, fname);
describe('PVInstance', {
	methods: {
		GetPivot: pivotOf,
		PivotTo(self, target) { pivotTo(self, checkCFrame(target, 'PivotTo')); return EMPTY; },
	},
});

const times = (v, k) => new Vector3(v.X * k, v.Y * k, v.Z * k);
function scaleTo(model, scale) {
	scale = checkNumber(scale, 1, 'ScaleTo');
	if (!(scale > 0)) raise('Scale must be greater than 0');
	const by = scale / (model.$values.$scale || 1);
	const pivot = pivotOf(model).Position;
	const away = (p) => new Vector3(pivot.X + (p.X - pivot.X) * by, pivot.Y + (p.Y - pivot.Y) * by, pivot.Z + (p.Z - pivot.Z) * by);
	const near = (cf) => at(cf, times(cf.Position, by));
	for (const d of descendants(model)) {
		const v = d.$values;
		if (isA(d, 'BasePart')) {
			store(d, 'Size', times(prop(d, 'Size'), by));
			putAt(d, at(cframeOf(d), away(cframeOf(d).Position)));
			if (v.PivotOffset) v.PivotOffset = near(v.PivotOffset);
		} else if (isA(d, 'Attachment')) putAt(d, near(v.CFrame || IDENTITY));
		else if (isA(d, 'JointInstance')) { if (v.C0) v.C0 = near(v.C0); if (v.C1) v.C1 = near(v.C1); } else if (isA(d, 'WeldConstraint') && v.$offset) v.$offset = near(v.$offset);
		else if (isA(d, 'DataModelMesh')) { if (d.$class.name !== 'BlockMesh') store(d, 'Scale', times(prop(d, 'Scale'), by)); store(d, 'Offset', times(prop(d, 'Offset'), by)); } else if (isA(d, 'Model')) {
			v.$scale = (v.$scale || 1) * by;
			if (v.WorldPivot) v.WorldPivot = at(v.WorldPivot, away(v.WorldPivot.Position));
		}
	}
	model.$values.$scale = scale;
}
describe('Model', {
	props: {
		WorldPivot: { get: (self) => self.$values.WorldPivot || boundingBox(self)[0], set: (self, v) => { self.$values.WorldPivot = v; changed(self, 'WorldPivot'); } },
		PrimaryPart: { get: primaryOf },
		Scale: { get: (self) => self.$values.$scale || 1 },
	},
	methods: {
		GetBoundingBox: boundingBox,
		GetExtentsSize: (self) => boundingBox(self)[1],
		GetScale: (self) => self.$values.$scale || 1,
		ScaleTo(self, scale) { scaleTo(self, scale); return EMPTY; },
		MoveTo(self, p) { const pivot = pivotOf(self); pivotTo(self, at(pivot, D.need(Vector3, p, 1, 'MoveTo'))); return EMPTY; },
		TranslateBy(self, by) { const pivot = pivotOf(self); pivotTo(self, pivot.$add(pivot, D.need(Vector3, by, 1, 'TranslateBy'))); return EMPTY; },
		GetPrimaryPartCFrame: (self) => (primaryOf(self) ? cframeOf(primaryOf(self)) : raise('Model:GetPrimaryPartCFrame() failed because no PrimaryPart has been set, or the PrimaryPart no longer exists.')),
		SetPrimaryPartCFrame(self, cf) {
			const primary = primaryOf(self) || raise('Model:SetPrimaryPartCFrame() failed because no PrimaryPart has been set, or the PrimaryPart no longer exists.');
			pivotTo(self, multiply(checkCFrame(cf, 'SetPrimaryPartCFrame'), prop(primary, 'PivotOffset')));
			return EMPTY;
		},
		BreakJoints(self) { for (const d of descendants(self)) if (isA(d, 'JointInstance')) destroy(d); return EMPTY; },
	},
});

describe('Camera', {
	props: {
		ViewportSize: { get: (self) => self.$world.viewport },
		CoordinateFrame: { get: (self) => prop(self, 'CFrame'), set: putAt },
		CFrame: { set: putAt },
	},
	methods: {
		WorldToViewportPoint: (self, p) => onScreen(self, D.need(Vector3, p, 1, 'WorldToViewportPoint')),
		WorldToScreenPoint: (self, p) => onScreen(self, D.need(Vector3, p, 1, 'WorldToScreenPoint')),
		ViewportPointToRay: (self, x, y, depth) => throughScreen(self, checkNumber(x, 1, 'ViewportPointToRay'), checkNumber(y, 2, 'ViewportPointToRay'), depth || 0),
		ScreenPointToRay: (self, x, y, depth) => throughScreen(self, checkNumber(x, 1, 'ScreenPointToRay'), checkNumber(y, 2, 'ScreenPointToRay'), depth || 0),
	},
});
function onScreen(camera, p) { // [x and y in pixels with the depth as z, is it in the picture?]
	const v = D.pointToObject(prop(camera, 'CFrame'), p), { X: w, Y: h } = camera.$world.viewport;
	const k = h / 2 / Math.tan(prop(camera, 'FieldOfView') * RAD / 2), depth = -v.Z;
	const x = w / 2 + (v.X / depth) * k, y = h / 2 - (v.Y / depth) * k;
	return [new Vector3(x, y, depth), depth > 0 && x >= 0 && x <= w && y >= 0 && y <= h];
}
function throughScreen(camera, x, y, depth) {
	const cf = prop(camera, 'CFrame'), { X: w, Y: h } = camera.$world.viewport;
	const k = h / 2 / Math.tan(prop(camera, 'FieldOfView') * RAD / 2);
	const direction = D.vectorToWorld(cf, new Vector3((x - w / 2) / k, (h / 2 - y) / k, -1)).Unit;
	return new D.Ray(new Vector3(cf.X + direction.X * depth, cf.Y + direction.Y * depth, cf.Z + direction.Z * depth), direction);
}

//==========================================================================
// Interface: where things are on the screen, without layouts (UIListLayout and its like move nothing here)
//==========================================================================
const TOP_BAR = 58;
function onPage(self) { // [x, y, width, height]
	if (!isA(self, 'GuiObject')) {
		const { X: w, Y: h } = self.$world.viewport;
		if (!isA(self, 'ScreenGui')) return [0, 0, ...(isA(self, 'BillboardGui') ? [prop(self, 'Size').X.Offset, prop(self, 'Size').Y.Offset] : [w, h])];
		return prop(self, 'IgnoreGuiInset') || prop(self, 'ScreenInsets').Name === 'None' ? [0, -TOP_BAR, w, h] : [0, 0, w, h - TOP_BAR];
	}
	const parent = isA(self.$parent, 'GuiBase2d') ? onPage(self.$parent) : [0, 0, 0, 0];
	const size = prop(self, 'Size'), position = prop(self, 'Position'), anchor = prop(self, 'AnchorPoint');
	const constraint = prop(self, 'SizeConstraint').Name;
	const scale = self.$children.find((c) => c.$class.name === 'UIScale');
	const k = scale === undefined ? 1 : prop(scale, 'Scale');
	const w = (size.X.Scale * parent[constraint === 'RelativeYY' ? 3 : 2] + size.X.Offset) * k;
	const h = (size.Y.Scale * parent[constraint === 'RelativeXX' ? 2 : 3] + size.Y.Offset) * k;
	return [parent[0] + position.X.Scale * parent[2] + position.X.Offset - anchor.X * w, parent[1] + position.Y.Scale * parent[3] + position.Y.Offset - anchor.Y * h, w, h];
}
describe('GuiBase2d', {
	props: {
		AbsolutePosition: { get: (self) => new Vector2(...onPage(self).slice(0, 2)) },
		AbsoluteSize: { get: (self) => new Vector2(...onPage(self).slice(2)) },
	},
});

//==========================================================================
// The world: one running place
//==========================================================================
class World {
	/*
		side       'server' or 'client'
		studio     what RunService:IsStudio() says (true)
		seed       of math.random and Random.new() without a seed: the same run every time
		epoch      the time of day when the clock stands at 0, in seconds since 1970 (now)
		deferred   signals wait for the next resumption point, as with SignalBehavior = Deferred (false)
		latency    seconds every ...Async method of a service takes (0)
		strict     a method of the engine that is not written here is an error
		print      (kind, text): gets every line as it comes
	*/
	constructor(options = {}) {
		this.side = options.side || 'server';
		this.studio = options.studio !== false;
		this.deferred = options.deferred === true;
		this.latency = options.latency || 0;
		this.strict = options.strict === true;
		this.epoch = options.epoch === undefined ? Date.now() / 1000 : options.epoch;
		this.random = new Pcg(options.seed === undefined ? 20261230 : options.seed);
		this.scheduler = new Scheduler((e) => this.report(e));
		this.lines = []; // what was printed: { kind: 'print' | 'warn' | 'error', text, time }
		this.print = options.print || null;
		this.unwritten = new Map(); // methods of the engine that were called and are not written here: how often
		this.sent = []; // what went over remotes and teleports: { remote, method, to, args }
		this.serial = 0;
		this.ancestry = 0; // how many signals AncestryChanged there are
		this.tagged = 0;
		this.tags = new Map();
		this.steppers = []; // (dt): moves tweens and the like on, once a frame
		this.parts = null; // with boxes.js: hears of every part of the workspace that comes, goes, moves or grows
		this.viewport = new Vector2(1920, 1080);
		this.seconds = 1; // how long a sound or an animation lasts: nobody knows the real length here
		/*
			raycast(origin, direction, params, shape)  a RaycastResult (world.hit) or undefined; shape { radius } or { cframe, size } for the casts of a body
			overlap(kind, where, size, params)         the parts in a box, a ball or a part, as an array
			partCFrame(part)                           where a part is, for a test with its own joints or physics
			path(from, to, params)                     the points of a way as Vector3s, null for no way
		*/
		this.hooks = { raycast: null, overlap: null, partCFrame: null, path: null };
		services.prepare(this);
		this.game = new Instance(this, classInfo('DataModel'));
		this.game.$name = 'Game';
		this.services = new Map();
		this.workspace = this.service('Workspace');
		this.globals = Object.assign(R.luauGlobals(this), D.datatypeGlobals({ random: this.random, now: () => this.epoch + this.scheduler.now }), globalsOf(this));
	}

	/* a new instance of any class, also of those Luau cannot make */
	create(className, parent, values = {}) {
		const instance = new Instance(this, classInfo(className) || raise(`Unable to create an Instance of type "${className}"`));
		for (const k of Object.keys(values)) write(instance, instance.$class.members[k], values[k]);
		if (parent) setParent(instance, parent);
		return instance;
	}

	service(name) {
		let service = this.services.get(name);
		if (service === undefined) {
			const info = classInfo(name);
			if (info === null) this.unwritten.set(`service ${name}`, 1);
			service = new Instance(this, info || { ...classInfo('Instance'), name });
			this.services.set(name, service);
			service.$parent = this.game;
			this.game.$children.push(service);
			this.game.$fire('ServiceAdded', service);
			this.game.$fire('ChildAdded', service);
		}
		return service;
	}

	tag(name) { // the signals of CollectionService for it, and all that have it
		let of = this.tags.get(name);
		if (of === undefined) this.tags.set(name, of = { added: new Signal(this, 'InstanceAdded'), removed: new Signal(this, 'InstanceRemoved'), all: new Set() });
		return of;
	}

	output(kind, text, trace) { // text in bytes, as Luau has it
		const line = { kind, text: toText(text), time: this.scheduler.now };
		if (trace) line.trace = toText(trace);
		this.lines.push(line);
		if (this.print !== null) this.print(kind, line.text, line.trace);
	}

	show(values) { return values.map((v) => (v instanceof LuaTable && v.mt === null ? pretty(v, '') : tostring(v))).join(' '); }

	report(e) { // an error that nobody caught
		this.output('error', this.show([R.errorValue(e)]), e instanceof R.LuaError && e.trace);
	}

	hit(fields) { return new D.RaycastResult(fields); }

	/* One frame of `dt` seconds, in the order of the engine. */
	step(dt = 1 / 60) {
		const { scheduler } = this;
		const run = this.service('RunService');
		const fire = (name, ...args) => { run.$fire(name, ...args); scheduler.flush(); };
		scheduler.now += dt;
		if (this.side === 'client') {
			fire('RenderStepped', dt);
			fire('PreRender', dt);
			// (whether these come before or after the events above is not published)
			for (const bound of (run.$bound || []).slice()) if (run.$bound.includes(bound)) { scheduler.resume(new Thread(bound.fn), [dt]); scheduler.flush(); }
		}
		fire('PreAnimation', dt);
		fire('PreSimulation', dt);
		fire('Stepped', scheduler.now, dt);
		for (const f of this.steppers.slice()) f(dt);
		scheduler.flush();
		fire('PostSimulation', dt);
		scheduler.wake();
		fire('Heartbeat', dt);
	}
}

/* A table as Studio's output shows it. */
function pretty(t, indent, seen = new Set()) {
	if (seen.has(t)) return '*** cycle table reference detected ***';
	seen.add(t);
	const lines = [];
	const inner = `${indent}   `;
	const show = (v) => (typeof v === 'string' ? `"${v}"` : v instanceof LuaTable && v.mt === null ? pretty(v, inner, seen) : tostring(v));
	t.arr.forEach((v, k) => lines.push(`${inner}[${k + 1}] = ${show(v)}`));
	for (const [k, v] of t.rec !== null ? Object.entries(t.rec) : t.map || EMPTY) if (v !== undefined) lines.push(`${inner}[${typeof k === 'string' ? `"${k}"` : tostring(k)}] = ${show(v)}`);
	seen.delete(t);
	return lines.length === 0 ? '{}' : `{\n${lines.join(',\n')}\n${indent}}`;
}

const missing = (what) => () => raise(`${what} is not written in tools/luau`);
class MissingLibrary extends Host {
	constructor(name) { super(); this.$name = name; }

	$index(k) { return raise(`${this.$name}.${tostring(k)} is not written in tools/luau`); }

	$text() { return this.$name; }
}
function globalsOf(world) {
	return {
		game: world.game, Game: world.game, workspace: world.workspace, Workspace: world.workspace,
		Instance: R.libraryTable({
			new(className, parent) {
				const info = classInfo(checkString(className, 1, 'new'));
				if (info === null || !info.creatable) raise(`Unable to create an Instance of type "${className}"`);
				const instance = new Instance(world, info);
				if (parent !== undefined) setParent(instance, D.need(Instance, parent, 2, 'new'));
				return instance;
			},
			fromExisting(from) {
				const copy = new Instance(world, D.need(Instance, from, 1, 'fromExisting').$class);
				copy.$name = from.$name;
				Object.assign(copy.$values, from.$values);
				if (from.$attributes !== null) copy.$attributes = new Map(from.$attributes);
				return copy;
			},
		}),
		require: requireIn(world),
		settings: () => world.settings || (world.settings = settingsOf(world)),
		UserSettings: () => world.userSettings || (world.userSettings = world.create('UserSettings')),
		version: () => api.version, Version: () => api.version,
		printidentity() { world.output('print', 'Current identity is 2'); return EMPTY; },
		buffer: new MissingLibrary('buffer'), vector: new MissingLibrary('vector'), SharedTable: new MissingLibrary('SharedTable'),
		loadstring: missing('loadstring'), getfenv: missing('getfenv'), setfenv: missing('setfenv'), newproxy: missing('newproxy'),
	};
}
function settingsOf(world) {
	const settings = world.create('GlobalSettings');
	for (const [name, className] of [['Rendering', 'RenderSettings'], ['Physics', 'PhysicsSettings'], ['Studio', 'Studio'], ['Network', 'NetworkSettings']]) {
		if (classInfo(className) !== null) { const child = world.create(className, settings); child.$name = name; }
	}
	return settings;
}

/*
	`require`: each module runs once, as a thread of its own. `world.chunkOf(script)` gives its compiled code (place.js).
	world.loadErrors: the modules that failed, with the error.
*/
function requireIn(world) {
	world.modules = new Map(); // module: { state: 'loading' | 'done' | 'failed', value, waiting: its threads, needs: the entry it waits for }
	world.loadErrors = new Map();
	const loaders = new Map(); // thread that loads a module: the entry
	return function* require(module) {
		if (!isA(module, 'ModuleScript')) raise(typeof module === 'number' ? 'Modules of the asset library are out of reach of tools/luau' : 'Attempted to call require with invalid argument(s).');
		const mine = loaders.get(running());
		let entry = world.modules.get(module);
		if (entry !== undefined && entry.state === 'loading' && mine !== undefined) {
			for (let e = entry; e !== null; e = e.needs) if (e === mine) raise('Requested module was required recursively');
		}
		if (mine !== undefined) mine.needs = entry || null;
		if (entry === undefined) {
			entry = { state: 'loading', value: undefined, waiting: [], needs: null };
			world.modules.set(module, entry);
			if (mine !== undefined) mine.needs = entry;
			const finish = (state, value) => {
				entry.state = state;
				entry.value = value;
				loaders.delete(thread);
				for (const waiting of entry.waiting) world.scheduler.defer(waiting, []);
			};
			const thread = new Thread(function* load() {
				try {
					const main = world.chunkOf(module);
					const r = main();
					const results = R.spread(main.$g ? yield* r : r);
					if (results.length !== 1) throw new R.LuaError(`${fullName(module)}: Module code did not return exactly one value`);
					finish('done', results[0]);
				} catch (e) {
					world.loadErrors.set(module, e);
					world.report(e);
					finish('failed');
				}
				return EMPTY;
			});
			loaders.set(thread, entry);
			R.resumeThread(thread, []);
		}
		if (entry.state === 'loading') { // it waits for something: so do we
			entry.waiting.push(running());
			yield EMPTY;
		}
		if (mine !== undefined) mine.needs = null;
		if (entry.state === 'failed') raise('Requested module experienced an error while loading');
		return entry.value;
	};
}

Object.assign(module.exports, D, {
	api, World, Instance, Signal, Connection, describe, classInfo, isA, prop, store, write, changed, childNamed, descendants, isInside, fullName, setParent, destroy, clone,
	cframeOf, putAt, partsOf, boundsOf, boundingBox, pivotOf, pivotTo, scaleTo, solveJoints, worldOf, onPage, pretty, list,
});
const services = require('./services.js'); // it hangs on what is written above
Object.assign(module.exports, services);
