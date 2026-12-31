'use strict';
/*
	specs.js - runs the specs of scripts/Tests without Roblox, as scripts/Tests/TestRunner.luau does in Studio.

		node tools/luau/specs.js [default|world] [name part] [--quiet] [--slow] [--one] [--strict] [--root=folder]

	Without a place: both, one after the other. `name part` picks specs by a piece of their name (`Sword`), or cases by a
	piece of theirs (`Sword:ground`). --quiet shows only what fails; --slow the ten slowest cases; --one runs everything in
	one thread, in the order of Studio; --strict makes the use of an engine method that the mock lacks a failure;
	--root= takes the project files, scripts and configs of another folder (a copy, to try something).
	The exit code is 1 when something fails, or when nothing has that name.
*/
const fs = require('node:fs');
const path = require('node:path');
const { Worker, isMainThread, parentPort, workerData } = require('node:worker_threads');

const WORKERS = 4; // each has a place of its own; more would cost memory and save little
const LIMIT = 90; // seconds for one case; the slowest (FrightsA, the rules for the thread) takes half a minute when the computer is busy

//==========================================================================
// In a worker: the specs it is given, one after the other
//==========================================================================
/* Runs one spec: { name, cases: [{ name, error, trace, ms }], failed: why it did not load }. `tell` hears of every case before it runs. */
function runSpec(place, name, casePart, tell) {
	const { toText, LuaError, internalFaults, table } = require('./runtime.js');
	const { LuauError } = require('./place.js');
	const why = (e) => {
		if (e instanceof LuauError) return { error: e.message, trace: e.trace };
		return { error: e instanceof LuaError ? e.message : `fault of the runner: ${e && e.stack}`, trace: '' };
	};
	const cases = [];
	try {
		const spec = place.require(`TestService.Tests.${name}`);
		if (typeof spec !== 'function') return { name, cases: [], failed: { error: 'the spec does not return a function', trace: '' } };
		place.call(spec, table({ test(caseName, fn) { cases.push({ name: toText(caseName), fn }); return []; } }));
	} catch (e) { return { name, cases: [], failed: why(e) }; }
	const out = [];
	for (const one of cases) {
		if (casePart && !one.name.toLowerCase().includes(casePart)) continue;
		if (tell) tell({ at: one.name, before: out });
		const from = performance.now();
		const faults = internalFaults.length;
		let result = {};
		try { place.call(one.fn); } catch (e) { result = why(e); }
		// a fault of the tool itself that a pcall of the game's swallowed is a failure all the same
		if (result.error === undefined && internalFaults.length > faults) result = why(internalFaults[faults]);
		out.push({ name: one.name, ms: performance.now() - from, ...result });
	}
	return { name, cases: out };
}
function openPlace(which, { strict, root, luauNames }) {
	const { open } = require('./place.js');
	return open(which, { side: 'server', strict, root, luauNames, boxes: true }); // (rays meet what a spec builds, as in Studio)
}

if (!isMainThread) {
	const { which, casePart } = workerData;
	const place = openPlace(which, workerData);
	parentPort.on('message', (name) => {
		if (name === null) { parentPort.postMessage({ unwritten: [...place.unwritten] }); parentPort.close(); return; }
		const before = place.output.length;
		const result = runSpec(place, name, casePart, (progress) => parentPort.postMessage(progress));
		result.output = place.output.slice(before).filter((line) => line.kind === 'error').map((line) => line.text);
		parentPort.postMessage(result);
	});
	parentPort.postMessage({ ready: true });
}

//==========================================================================
// In the main thread: who does what, and the report
//==========================================================================
function specNames(root) {
	const byName = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
	return fs.readdirSync(path.join(root, 'scripts', 'Tests')).filter((n) => n.endsWith('.spec.luau')).map((n) => n.slice(0, -5)).sort(byName);
}
async function runAll(which, names, { one, strict, casePart, root }) {
	const results = new Map(), unwritten = new Map();
	const { definedNames } = require('./place.js');
	if (one) {
		const place = openPlace(which, { strict, root });
		for (const name of names) results.set(name, runSpec(place, name, casePart));
		for (const [id, n] of place.unwritten) unwritten.set(id, n);
	} else {
		// the largest first, so that no worker is left with a long one at the end
		const size = (name) => fs.statSync(path.join(root, 'scripts', 'Tests', `${name}.luau`)).size;
		const queue = names.slice().sort((a, b) => size(b) - size(a));
		const luauNames = definedNames(root);
		const work = (resolve) => { // one worker, and another in its place if it has to be stopped
			const worker = new Worker(__filename, { workerData: { which, strict, casePart, root, luauNames }, resourceLimits: { maxOldGenerationSizeMb: 250 } });
			let name = null, last = null, alarm; // the spec it is at, and what it told last
			const giveUp = (error) => {
				clearTimeout(alarm);
				worker.removeAllListeners();
				worker.on('error', () => {});
				worker.terminate();
				if (name === null) throw new Error(error);
				results.set(name, last === null ? { name, cases: [], failed: { error } } : { name, cases: [...last.before, { name: last.at, ms: 0, error: `${error} (the cases after it were not run)` }] });
				work(resolve);
			};
			const watch = () => { clearTimeout(alarm); alarm = setTimeout(giveUp, LIMIT * 1000, `not done after ${LIMIT} seconds: a loop without an end?`); };
			worker.on('message', (message) => {
				if (message.at !== undefined) { last = message; watch(); return; }
				clearTimeout(alarm);
				if (message.unwritten) { for (const [id, n] of message.unwritten) unwritten.set(id, (unwritten.get(id) || 0) + n); return; }
				if (message.name) results.set(message.name, message);
				last = null;
				name = queue.length > 0 ? queue.shift() : null;
				if (name !== null) watch();
				worker.postMessage(name);
			});
			worker.on('error', (e) => giveUp(`the worker broke off: ${e.message}`));
			worker.on('exit', resolve);
		};
		await Promise.all(Array.from({ length: Math.min(WORKERS, queue.length) }, () => new Promise(work)));
	}
	return { results: names.map((name) => results.get(name)).filter(Boolean), unwritten };
}

async function main() {
	const { ROOT } = require('./place.js');
	const words = process.argv.slice(2);
	const flags = new Set(words.filter((w) => w.startsWith('--')));
	const unknown = [...flags].find((f) => !/^--(quiet|slow|one|strict|root=.+)$/.test(f));
	if (unknown) { console.error(`what is ${unknown}?`); process.exitCode = 2; return; }
	const elsewhere = [...flags].find((f) => f.startsWith('--root='));
	const root = elsewhere ? path.resolve(elsewhere.slice(7)) : ROOT;
	const [first, ...others] = words.filter((w) => !w.startsWith('--'));
	const isPlace = ['default', 'world', 'hub'].includes(first);
	const places = isPlace ? [first] : ['default', 'world'];
	const [part = '', casePart = ''] = ((isPlace ? others[0] : first) || '').toLowerCase().split(':');
	const quiet = flags.has('--quiet');
	let bad = 0;
	for (const which of places) {
		const from = performance.now();
		const names = specNames(root).filter((name) => name.toLowerCase().includes(part));
		const { results, unwritten } = await runAll(which, names, { one: flags.has('--one'), strict: flags.has('--strict'), casePart, root });
		let passed = 0, failed = 0;
		const all = [];
		const indent = (text) => text.trimEnd().replace(/^/gm, '        ');
		for (const { name, cases, failed: load } of results) {
			if (load) {
				failed++;
				console.log(`[Tests] LOAD FAIL  ${name} — ${load.error}${load.trace ? `\n${indent(load.trace)}` : ''}`);
			}
			for (const one of cases) {
				all.push({ ...one, spec: name });
				if (one.error === undefined) {
					passed++;
					if (!quiet) console.log(`[Tests] PASS  ${name} › ${one.name}`);
				} else {
					failed++;
					console.log(`[Tests] FAIL  ${name} › ${one.name} — ${one.error}${one.trace ? `\n${indent(one.trace)}` : ''}`);
				}
			}
		}
		if (flags.has('--slow')) for (const one of all.sort((a, b) => b.ms - a.ms).slice(0, 10)) console.log(`${one.ms.toFixed(0).padStart(6)} ms  ${one.spec} › ${one.name}`);
		if (unwritten.size > 0) console.log(`[Tests] engine methods that were called and do nothing here: ${[...unwritten.keys()].join(', ')}`);
		console.log(`[Tests] ${passed} passed, ${failed} failed  (${which}: ${results.length} specs, ${((performance.now() - from) / 1000).toFixed(1)} s)`);
		if (passed + failed === 0) console.log('[Tests] no case has that name');
		bad += failed || (passed === 0 ? 1 : 0);
	}
	process.exitCode = bad > 0 ? 1 : 0;
}
if (isMainThread && require.main === module) main().catch((e) => { console.error(e); process.exitCode = 1; });

module.exports = { runSpec, specNames };
