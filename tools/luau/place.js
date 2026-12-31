'use strict';
/*
	place.js - one of the two places of the game, opened in Node.

		const { open } = require('./tools/luau/place.js');
		const place = open('world', { side: 'server' });           // or 'default', the Kingdom Hub
		const Moves = place.require('ReplicatedStorage.Shared.Anim.SwordMoves');
		const [hand] = place.call(place.get(Moves, 'hand'));       // Moves.hand(): always an array of the results
		place.call(place.get(Moves, 'guard'), true, 0, place.toLua({}), hand);
		place.numbers(place.get(hand, 'p'));                       // hand.p, a Vector3, as [x, y, z]
		place.run(2);                                              // two seconds of game time

	The tree is built from the Rojo project file; a module is compiled when somebody requires it. Luau values are plain
	here: nil is undefined, numbers and booleans are themselves, strings are byte strings (`place.toLua('é')`), tables are
	LuaTables (`place.toJS(t)`, `place.get(t, 'a', 'b')`), functions can be called with `place.call`.

	Options, all of them optional: side ('server' or 'client'), boxes (true: rays meet the boxes of the parts, see boxes.js),
	print(kind, text, trace) (gets every line at once), seed, epoch, studio, deferred, latency, strict (see World in
	roblox.js), player (whom a client is: { name, userId, join }), placeId, gameId, root (another repository).
*/
const fs = require('node:fs');
const path = require('node:path');
const R = require('./runtime.js');
const X = require('./roblox.js');
const { PLAIN_METHODS, LuauSyntaxError } = require('./compile.js');

const { EMPTY, Thread, LuaError, fromText, toText } = R;
const ROOT = path.resolve(__dirname, '..', '..');
const UNIVERSE = 10544437905; // the GameId that both places share (scripts/Shared/Constants.luau tells of it)
const PROJECTS = { default: 'default.project.json', hub: 'default.project.json', world: 'world.project.json' };

/* What `place.call` and `place.require` throw: a Luau error with the lines it came through. */
class LuauError extends Error {
	constructor(e) {
		super(e.value instanceof R.LuaTable ? toText(X.pretty(e.value, '')) : e.message);
		this.name = 'LuauError';
		this.value = e.value;
		this.trace = toText(e.trace);
		this.stack = `LuauError: ${this.message}\n${this.trace.replace(/^/gm, '    at ')}\n${this.stack.split('\n').slice(1).join('\n')}`;
	}
}

const asError = (e) => (e instanceof LuaError ? new LuauError(e) : e);

//==========================================================================
// Files
//==========================================================================
/* Names of engine methods that some file of the project defines itself: such a call may yield after all (see compile.js). */
const definedIn = new Map();
function definedNames(root) {
	let names = definedIn.get(root);
	if (names === undefined) {
		names = new Set();
		const all = [...PLAIN_METHODS].join('|');
		const pattern = new RegExp(`function\\s+[\\w.]*[.:](${all})\\b|\\b(${all})\\s*=(?!=)`, 'g');
		const walk = (dir) => {
			for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
				const file = path.join(dir, e.name);
				if (e.isDirectory()) walk(file);
				else if (/\.luau?$/.test(e.name)) for (const m of fs.readFileSync(file, 'latin1').matchAll(pattern)) names.add(m[1] || m[2]);
			}
		};
		for (const dir of ['scripts', 'configs']) if (fs.existsSync(path.join(root, dir))) walk(path.join(root, dir));
		definedIn.set(root, names);
	}
	return names;
}

const compiled = new Map(); // code is the same for every place, so it is compiled once
function chunk(file, name, luauNames) {
	const { mtimeMs } = fs.statSync(file);
	const key = `${file}\0${name}`;
	let entry = compiled.get(key);
	if (entry === undefined || entry.mtimeMs !== mtimeMs) {
		entry = { mtimeMs, make: compileText(fs.readFileSync(file, 'latin1'), name, luauNames) };
		compiled.set(key, entry);
	}
	return entry.make;
}
function compileText(source, name, luauNames) {
	try { return R.load(source.replace(/^\xef\xbb\xbf/, ''), name, luauNames); } catch (e) {
		if (e instanceof LuauSyntaxError) throw new LuaError(e.message);
		throw e;
	}
}

/* The instance a file or folder becomes by Rojo's rules; null for what Rojo leaves out. */
function fromDisk(world, at, name) {
	if (fs.statSync(at).isDirectory()) {
		const names = fs.readdirSync(at).sort();
		const init = names.find((n) => /^init(\.server|\.client)?\.luau?$/.test(n));
		const folder = init === undefined ? world.create('Folder') : fromDisk(world, path.join(at, init), name);
		folder.$name = fromText(name);
		for (const n of names) {
			if (n === init) continue;
			const child = fromDisk(world, path.join(at, n), n);
			if (child !== null) X.setParent(child, folder);
		}
		return folder;
	}
	const [, base, ending] = /^(.*?)(\.server\.luau?|\.client\.luau?|\.luau?|\.json|\.txt)$/.exec(name) || [];
	if (base === undefined || /\.(meta|model|project)$/.test(base)) {
		if (!/^\.git|\.md$/.test(name)) world.skipped.push(at);
		return null;
	}
	const made = world.create(ending === '.txt' ? 'StringValue' : ending.startsWith('.server') ? 'Script' : ending.startsWith('.client') ? 'LocalScript' : 'ModuleScript');
	made.$name = fromText(base);
	if (ending === '.txt') made.$values.Value = fs.readFileSync(at, 'latin1');
	else made.$values.$file = at;
	return made;
}
const HIDDEN = new Set(['ServerScriptService', 'ServerStorage']); // a client never gets to see what is in these
function build(world, root, node, name, parent) { // a node of a project file
	if (world.side === 'client' && HIDDEN.has(name) && !world.whole) return;
	const isService = parent === world.game;
	let instance = isService ? world.service(name) : null;
	if (node.$path !== undefined) {
		const at = path.join(root, typeof node.$path === 'string' ? node.$path : node.$path.optional);
		if (fs.existsSync(at)) {
			const made = fromDisk(world, at, path.basename(at));
			if (instance === null) instance = made;
			else for (const child of made.$children.slice()) X.setParent(child, instance);
		}
	}
	if (instance === null) instance = X.childNamed(parent, name) || world.create(node.$className || (X.classInfo(name) && !X.classInfo(name).creatable ? name : 'Folder'));
	if (!isService) { instance.$name = fromText(name); if (instance.$parent !== parent) X.setParent(instance, parent); }
	for (const [k, v] of Object.entries(node.$properties || {})) setFromProject(world, instance, k, v);
	for (const [k, v] of Object.entries(node.$attributes || {})) instance.$index('SetAttribute')(instance, k, R.toLua(v));
	for (const [k, v] of Object.entries(node)) if (k[0] !== '$') build(world, root, v, k, instance);
}
function setFromProject(world, instance, k, v) { // plain values, and arrays for vectors and colours
	const m = instance.$class.members[k];
	if (m === undefined) { world.skipped.push(`${X.fullName(instance)}.${k}`); return; }
	const value = Array.isArray(v) ? X.fromShort(m.type, v) : R.toLua(v);
	if (value === undefined || typeof value === 'object' && value instanceof R.LuaTable) world.skipped.push(`${X.fullName(instance)}.${k}`);
	else X.write(instance, m, value);
}

//==========================================================================
// A place
//==========================================================================
class Place {
	constructor(which, options = {}) {
		const root = options.root || ROOT;
		const file = path.resolve(root, PROJECTS[which] || which);
		const project = JSON.parse(fs.readFileSync(file, 'utf8'));
		const world = new X.World(options);
		this.which = which;
		this.root = root;
		this.world = world;
		this.game = world.game;
		this.workspace = world.workspace;
		this.globals = world.globals;
		this.patience = 600; // seconds of game time that `call` waits for a function that yields
		this.luauNames = options.luauNames || definedNames(root);
		world.skipped = []; // files and properties of the project that mean nothing here
		world.whole = options.whole === true; // a client's place that holds the server's modules too (a check may ask one of them; none is started)
		world.chunkOf = (script) => this.chunkOf(script);
		const constants = path.join(root, 'scripts', 'Shared', 'Constants.luau');
		const id = (name) => { const m = fs.existsSync(constants) && new RegExp(`\\b${name}\\s*=\\s*(\\d+)`).exec(fs.readFileSync(constants, 'latin1')); return m ? Number(m[1]) : 0; };
		Object.assign(world.game.$values, {
			PlaceId: options.placeId === undefined ? id(PROJECTS[which] === PROJECTS.world ? 'ForgottenLands' : 'KingdomHub') : options.placeId,
			GameId: options.gameId === undefined ? UNIVERSE : options.gameId, JobId: '00000000-0000-4000-A000-000000000000', PlaceVersion: 1, CreatorId: 1,
		});
		for (const [name, node] of Object.entries(project.tree)) if (name[0] !== '$') build(world, path.dirname(file), node, name, world.game);
		for (const name of ['Players', 'Lighting', 'ReplicatedStorage', 'RunService']) world.service(name);
		if (options.boxes) Object.assign(world.hooks, require('./boxes.js')(world));
		if (world.side === 'client') this.addPlayer({ character: false, ...options.player });
	}

	//---------------------------------------------------------------- scripts
	/* The names a script sees: its own globals first, then those of the place. */
	environment(script) {
		const { globals } = this;
		const own = new Map([['script', script]]);
		const find = (name) => (own.has(name) ? own.get(name) : globals[name]);
		return {
			get: find,
			set(name, v) { own.set(name, v); },
			import(full) {
				const dot = full.indexOf('.');
				if (dot < 0) return find(full);
				const library = find(full.slice(0, dot));
				return library === undefined ? undefined : R.get(library, full.slice(dot + 1));
			},
		};
	}

	chunkOf(script) {
		const file = script.$values.$file;
		if (file === undefined) return () => EMPTY; // made with Instance.new: there is nothing in it
		if (file.endsWith('.json')) return () => R.toLua(JSON.parse(fs.readFileSync(file, 'utf8')));
		return chunk(file, X.fullName(script), this.luauNames)(this.environment(script));
	}

	/* An instance by its full name: 'ReplicatedStorage.Shared.Net', also with a dot in a name ('...Tests.Gear.spec'). */
	find(full, from = this.game) {
		for (const child of from.$children) {
			const name = toText(child.$name);
			if (full === name) return child;
			if (full.startsWith(`${name}.`)) { const found = this.find(full.slice(name.length + 1), child); if (found !== undefined) return found; }
		}
		return undefined;
	}

	/* What a module returns. `module`: its full name, or the ModuleScript. */
	require(module) {
		const script = typeof module === 'string' ? this.find(module) : module;
		if (script === undefined) throw new Error(`there is no ${module} in this place`);
		try { return this.call(this.globals.require, script)[0]; } catch (e) { throw asError(this.world.loadErrors.get(script) || e); }
	}

	/* Runs a piece of Luau: place.luau('return CFrame.Angles(...)', 0, 1, 0)[0]. Gives an array of its results. */
	luau(source, ...args) {
		const script = this.world.create('Script');
		script.$name = 'Luau';
		let main;
		try { main = compileText(fromText(source), 'Luau', this.luauNames)(this.environment(script)); } catch (e) { throw asError(e); }
		return this.call(main, ...args);
	}

	/* Runs a file as a script: the one of the tree that comes from this file, or a new one in ServerScriptService. */
	runFile(file, ...args) {
		file = path.resolve(file);
		let script = [this.game, ...X.descendants(this.game)].find((d) => d.$values.$file === file);
		if (script === undefined) {
			const { world } = this, client = world.side === 'client';
			script = world.create(client ? 'LocalScript' : 'Script');
			script.$name = fromText(path.basename(file).replace(/(\.(server|client))?\.luau?$/, ''));
			script.$values.$file = file;
			X.setParent(script, client ? X.childNamed(world.localPlayer, 'PlayerScripts') : world.service('ServerScriptService'));
		}
		let main;
		try { main = this.chunkOf(script); } catch (e) { throw asError(e); }
		return this.call(main, ...args);
	}

	/* Calls a Luau function with Luau values; gives an array of its results. If it yields, time goes on until it is done. */
	call(fn, ...args) {
		const { scheduler } = this.world;
		let done;
		if (typeof fn !== 'function') fn = R.callable(fn);
		R.resumeThread(new Thread(function* node() {
			try { const r = fn(...args); done = { results: R.spread(fn.$g ? yield* r : r) }; } catch (error) { done = { error }; }
			return EMPTY;
		}), []);
		scheduler.flush();
		const end = scheduler.now + this.patience;
		while (done === undefined) {
			if (scheduler.now > end) throw new Error(`the function still waits after ${this.patience} seconds of game time (place.patience)`);
			this.step();
		}
		if (done.error === undefined) return done.results;
		throw asError(done.error);
	}

	/* Starts a function as a thread of its own, as task.spawn does. */
	spawn(fn, ...args) { const thread = this.world.scheduler.spawn(fn, args); this.world.scheduler.flush(); return thread; }

	/* Runs the scripts of this place as a server or a client does when it starts. Errors go to `output`. */
	boot() {
		const { world } = this;
		const start = (root, className) => {
			for (const script of [root, ...X.descendants(root)]) {
				if (script.$class.name !== className || script.$values.$file === undefined || X.prop(script, 'Disabled')) continue;
				let main;
				try { main = this.chunkOf(script); } catch (e) { world.report(e); continue; }
				this.spawn(main);
			}
		};
		if (world.side === 'server') {
			start(world.workspace, 'Script');
			start(world.service('ServerScriptService'), 'Script');
			return this;
		}
		const player = world.localPlayer;
		start(world.service('ReplicatedFirst'), 'LocalScript');
		const starter = X.childNamed(world.service('StarterPlayer'), 'StarterPlayerScripts');
		for (const [from, to] of [[world.service('StarterGui'), 'PlayerGui'], [starter, 'PlayerScripts']]) {
			const into = X.childNamed(player, to);
			for (const child of from === undefined ? EMPTY : from.$children) X.setParent(X.clone(child), into);
			start(into, 'LocalScript');
		}
		return this;
	}

	/* The end of the server: what BindToClose was given. */
	close() { for (const fn of this.game.$closing || EMPTY) this.call(fn); }

	//---------------------------------------------------------------- time
	step(dt) { this.world.step(dt); return this; }

	run(seconds, dt = 1 / 60) { for (let n = Math.round(seconds / dt); n > 0; n--) this.world.step(dt); return this; }

	get now() { return this.world.scheduler.now; }

	//---------------------------------------------------------------- people and what they do
	addPlayer(options) { return X.addPlayer(this.world, options); }

	removePlayer(player) { X.removePlayer(player); }

	press(what, options) { return X.input(this.world, 'Begin', what, options); }

	release(what, options) { return X.input(this.world, 'End', what, options); }

	click(button) { X.click(button); }

	/* Fires any signal: place.fire(place.get(prompt, 'Triggered'), player). */
	fire(signal, ...args) { signal.$fire(...args); this.world.scheduler.flush(); }

	//---------------------------------------------------------------- looking in
	/* What was printed so far: [{ kind: 'print' | 'warn' | 'error', text, time }]. */
	get output() { return this.world.lines; }

	get sent() { return this.world.sent; }

	get unwritten() { return this.world.unwritten; }

	get hooks() { return this.world.hooks; }

	service(name) { return this.world.service(name); }

	/* Puts every part that hangs from this one where its joints say. Nothing here does that by itself. */
	solveJoints(part) { return X.solveJoints(part); }

	/* place.get(t, 'a', 'b') is t.a.b in Luau. */
	get(v, ...keys) { return keys.reduce((o, k) => R.get(o, typeof k === 'string' ? fromText(k) : k), v); }

	set(o, k, v) { R.set(o, typeof k === 'string' ? fromText(k) : k, v); }

	toJS(v) { return R.toJS(v); }

	toLua(v) { return R.toLua(v); }

	/* place.make('Vector3', 1, 2, 3) is Vector3.new(1, 2, 3); place.numbers gives the numbers back (12 for a CFrame, as GetComponents). */
	make(type, ...args) { return this.call(this.get(this.globals[type], 'new'), ...args)[0]; }

	numbers(v) {
		if (!(v instanceof R.Datatype)) throw new TypeError(`no datatype: ${toText(R.tostring(v))}`);
		return Object.values(v).flatMap((x) => (typeof x === 'number' ? [x] : x instanceof R.Datatype ? this.numbers(x) : []));
	}
}

module.exports = { open: (which, options) => new Place(which, options), Place, LuauError, definedNames, ROOT };
