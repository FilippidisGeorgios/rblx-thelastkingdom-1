'use strict';
/*
	run.js - runs one Luau file inside a place and shows what it prints.

		node tools/luau/run.js <default|world> <file.luau> [arguments...] [--client] [--boot] [--boxes] [--seconds=N]

	The arguments are the `...` of the file (as strings). --client: as a LocalScript on a player's machine. --boot: the
	scripts of the game itself are started first, as when the place opens. --boxes: rays meet the boxes of the parts.
	--seconds=N: so much game time goes by after the file has ended (for what it left running). What the file returns is
	shown too. Exit code 1 after an error.
*/
const fs = require('node:fs');
const { open, LuauError } = require('./place.js');

function main() {
	const words = process.argv.slice(2);
	const flags = words.filter((w) => w.startsWith('--')), [which, file, ...args] = words.filter((w) => !w.startsWith('--'));
	const unknown = flags.find((f) => !/^--(client|boot|boxes|seconds=[\d.]+)$/.test(f));
	if (!['default', 'hub', 'world'].includes(which) || file === undefined || unknown) {
		console.error(`${unknown ? `what is ${unknown}?\n` : ''}node tools/luau/run.js <default|world> <file.luau> [arguments...] [--client] [--boot] [--boxes] [--seconds=N]`);
		return 2;
	}
	if (!fs.existsSync(file)) { console.error(`there is no file ${file}`); return 2; }
	let bad = false;
	const place = open(which, {
		side: flags.includes('--client') ? 'client' : 'server',
		boxes: flags.includes('--boxes'),
		print(kind, text, trace) {
			if (kind === 'error') bad = true;
			(kind === 'print' ? console.log : console.error)(kind === 'print' ? text : `${kind}: ${text}${trace ? `\n${trace.trimEnd().replace(/^/gm, '    ')}` : ''}`);
		},
	});
	try {
		if (flags.includes('--boot')) place.boot();
		const results = place.runFile(file, ...args.map((a) => place.toLua(a)));
		if (results.length > 0) console.log(`-> ${place.toJS(place.world.show(results))}`);
		const seconds = flags.find((f) => f.startsWith('--seconds='));
		if (seconds) place.run(Number(seconds.slice(10)));
	} catch (e) {
		if (!(e instanceof LuauError)) throw e;
		console.error(`error: ${e.message}\n${e.trace.trimEnd().replace(/^/gm, '    ')}`);
		return 1;
	}
	if (place.unwritten.size > 0) console.error(`(engine methods that were called and do nothing here: ${[...place.unwritten.keys()].join(', ')})`);
	return bad ? 1 : 0;
}
process.exitCode = main();
