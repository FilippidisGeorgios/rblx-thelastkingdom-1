/*
	splat.js — the small wet sound of a blow on the dead, made from nothing: `node tools/sounds/splat.js`.

	Asked for on 2026-12-27: "a splat or something, as if blood is heard, but not strongly: weak". Nothing is seen; it lies
	under the thud of the blow. What makes a sound WET is not the knock but what the liquid does after it:

	  the slap    a very short, dull burst: a wet cloth struck, all of it under about 1.5 kHz
	  the squelch the same noise pressed through a narrow throat that opens and closes: two resonances that slide down
	  the drops   a handful of tiny bubbles closing, each a quick note that RISES as it dies (that is how water speaks),
	              thick and low, thinning out over a third of a second

	Three of them, each its own dice, so that no two blows are the same. Writes assets/Audio/Dead/dead_wet_1..3.ogg (ffmpeg).
*/
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const RATE = 44100;
const LONG = 0.7;
const n = Math.floor(RATE * LONG);

function make(seed, name) {
	const random = () => {
		seed = (seed * 1664525 + 1013904223) >>> 0;
		return seed / 4294967296;
	};
	const between = (a, b) => a + random() * (b - a);
	const out = new Float64Array(n);
	const at = 0.012; // the moment it lands

	// a resonance that can be moved while it sounds (state-variable filter)
	const throat = () => {
		let low = 0, band = 0;
		return (input, hz, q) => {
			const f = 2 * Math.sin((Math.PI * Math.min(hz, RATE / 7)) / RATE);
			low += f * band;
			const high = input - low - band / q;
			band += f * high;
			return band;
		};
	};

	const slap = throat(), one = throat(), two = throat();
	const slapHz = between(420, 560), top = between(1250, 1600), under = between(620, 760);
	const squeeze = between(0.055, 0.085); // when the throat is widest
	const flutter = between(38, 52);
	let dull = 0;
	for (let i = 0; i < n; i++) {
		const t = i / RATE - at;
		if (t < 0) continue;
		const noise = random() * 2 - 1;
		const rise = 1 - Math.exp(-t / 0.0018);
		out[i] += 1.5 * slap(noise * rise * Math.exp(-t / 0.014), slapHz, 1.1);
		// the squelch swells a moment after the slap and is torn by the flutter of the liquid
		const swell = Math.pow(t / squeeze, 1.4) * Math.exp(1.4 * (1 - t / squeeze));
		const torn = 0.55 + 0.45 * Math.sin(2 * Math.PI * flutter * t + 3 * Math.sin(2 * Math.PI * 11 * t));
		const slide = Math.exp(-t / 0.11);
		const s = noise * swell * torn * 0.42;
		out[i] += 0.8 * one(s, 300 + (under - 300) * slide, 6) + 0.42 * two(s, 700 + (top - 700) * slide, 8);
	}

	// the drops
	const drops = 9 + Math.floor(random() * 5);
	for (let k = 0; k < drops; k++) {
		const start = at + 0.02 + 0.34 * Math.pow(random(), 1.7);
		const hz = between(330, 980), up = between(0.6, 1.5), fall = between(0.008, 0.022);
		const loud = between(0.05, 0.2) * (1 - (start - at) / 0.5);
		let phase = random() * 6.28;
		for (let i = Math.floor(start * RATE); i < n; i++) {
			const t = i / RATE - start;
			if (t > fall * 7) break;
			phase += (2 * Math.PI * hz * (1 + (up * t) / (fall * 3))) / RATE;
			out[i] += loud * (1 - Math.exp(-t / 0.0012)) * Math.exp(-t / fall) * Math.sin(phase);
		}
	}

	// nothing sharp in it: thick, not crisp
	let peak = 0;
	for (let i = 0; i < n; i++) {
		dull += 0.3 * (out[i] - dull);
		out[i] = dull * Math.min(1, (n - i) / (RATE * 0.05));
		peak = Math.max(peak, Math.abs(out[i]));
	}
	const pcm = Buffer.alloc(44 + n * 2);
	pcm.write("RIFF", 0); pcm.writeUInt32LE(36 + n * 2, 4); pcm.write("WAVEfmt ", 8);
	pcm.writeUInt32LE(16, 16); pcm.writeUInt16LE(1, 20); pcm.writeUInt16LE(1, 22);
	pcm.writeUInt32LE(RATE, 24); pcm.writeUInt32LE(RATE * 2, 28); pcm.writeUInt16LE(2, 32); pcm.writeUInt16LE(16, 34);
	pcm.write("data", 36); pcm.writeUInt32LE(n * 2, 40);
	for (let i = 0; i < n; i++) pcm.writeInt16LE(Math.round((out[i] / peak) * 0.8 * 32767), 44 + i * 2);
	const dir = path.join(__dirname, "..", "..", "assets", "Audio", "Dead");
	const wav = path.join(dir, name + ".wav");
	fs.writeFileSync(wav, pcm);
	execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", path.join(dir, name + ".ogg")]);
	fs.unlinkSync(wav);
	console.log(name);
}
make(271, "dead_wet_1");
make(1618, "dead_wet_2");
make(9043, "dead_wet_3");
