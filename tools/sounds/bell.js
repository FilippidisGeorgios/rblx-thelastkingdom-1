/*
	bell.js — the bell of the passages under the graveyard (area 4), made from nothing: `node tools/sounds/bell.js`.

	A cast bell is not one note but a handful that do not quite fit each other: the hum an octave below, the strike itself, a
	minor third (the "tierce", why a church bell sounds sad), a fifth, the octave above, and a crowd of thin ones that are gone
	in a moment. Each fades at its own rate, the high ones first; each is really two, a hair apart, because no bell is
	perfectly round, and the two beat slowly against each other: the bell breathes as it dies. In front of them, the knock of
	the iron clapper. After them, stone: a long passage gives the sound back late and dull.

	It writes assets/Audio/bell_deep.wav and .ogg (ffmpeg).
*/
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const RATE = 44100;
const LONG = 7.5;
const n = Math.floor(RATE * LONG);
const PRIME = 196; // about 700 kg of bronze, half buried in the dark

// [ratio to the prime, loudness, seconds to fall to 1/e, beat in Hz]
const PARTIALS = [
	[0.502, 0.55, 3.6, 0.35],
	[1.0, 0.62, 1.9, 0.55],
	[1.194, 0.60, 1.75, 0.8],
	[1.503, 0.26, 1.0, 1.0],
	[2.006, 0.70, 1.15, 1.3],
	[2.514, 0.22, 0.62, 1.7],
	[2.662, 0.24, 0.55, 1.9],
	[3.011, 0.34, 0.5, 2.1],
	[4.166, 0.24, 0.34, 2.6],
	[5.433, 0.17, 0.22, 3.1],
	[6.796, 0.11, 0.15, 3.7],
	[8.215, 0.07, 0.1, 4.0],
];

let seed = 77;
const random = () => {
	seed = (seed * 1664525 + 1013904223) >>> 0;
	return seed / 4294967296;
};

const dry = new Float64Array(n);
for (const [ratio, loud, fall, beat] of PARTIALS) {
	const f = PRIME * ratio;
	const a = random() * Math.PI * 2, b = random() * Math.PI * 2;
	for (let i = 0; i < n; i++) {
		const t = i / RATE;
		// the note takes a moment to bloom: the low ones longest
		const bloom = 1 - Math.exp(-t / (0.0015 + 0.006 / ratio));
		dry[i] += loud * bloom * Math.exp(-t / fall)
			* (0.62 * Math.sin(2 * Math.PI * (f - beat / 2) * t + a) + 0.38 * Math.sin(2 * Math.PI * (f + beat / 2) * t + b));
	}
}
// the clapper: a short knock, iron on bronze
let low = 0;
for (let i = 0; i < RATE * 0.05; i++) {
	const t = i / RATE;
	low += 0.35 * ((random() * 2 - 1) - low);
	dry[i] += low * 1.5 * Math.exp(-t / 0.0065);
}

// the passage: a few early returns, then a dull tail (four combs and two all-passes, each comb losing its highs)
const wet = new Float64Array(n);
for (const [delay, share] of [[0.031, 0.32], [0.053, 0.25], [0.087, 0.2], [0.139, 0.14]]) {
	const d = Math.floor(delay * RATE);
	for (let i = d; i < n; i++) wet[i] += dry[i - d] * share;
}
const tail = new Float64Array(n);
for (const [ms, back] of [[73.1, 0.8], [81.7, 0.78], [91.3, 0.765], [103.9, 0.75]]) {
	const d = Math.floor((ms / 1000) * RATE);
	const line = new Float64Array(d);
	let at = 0, dull = 0;
	for (let i = 0; i < n; i++) {
		const out = line[at];
		dull += 0.16 * (out - dull);
		line[at] = dry[i] * 0.25 + dull * back;
		at = (at + 1) % d;
		tail[i] += out * 0.25;
	}
}
for (const [ms, g] of [[12.7, 0.6], [4.3, 0.6]]) {
	const d = Math.floor((ms / 1000) * RATE);
	const line = new Float64Array(d);
	let at = 0;
	for (let i = 0; i < n; i++) {
		const held = line[at];
		const input = tail[i] + held * g;
		line[at] = input;
		tail[i] = held - input * g;
		at = (at + 1) % d;
	}
}

const out = new Float64Array(n);
let peak = 0;
for (let i = 0; i < n; i++) {
	const left = Math.min(1, (n - i) / (RATE * 1.2));
	out[i] = (dry[i] * 0.72 + wet[i] * 0.5 + tail[i] * 0.95) * left;
	peak = Math.max(peak, Math.abs(out[i]));
}

const data = Buffer.alloc(44 + n * 2);
data.write("RIFF", 0); data.writeUInt32LE(36 + n * 2, 4); data.write("WAVEfmt ", 8);
data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(1, 22);
data.writeUInt32LE(RATE, 24); data.writeUInt32LE(RATE * 2, 28); data.writeUInt16LE(2, 32); data.writeUInt16LE(16, 34);
data.write("data", 36); data.writeUInt32LE(n * 2, 40);
for (let i = 0; i < n; i++) data.writeInt16LE(Math.round((out[i] / peak) * 0.89 * 32767), 44 + i * 2);

const dir = path.join(__dirname, "..", "..", "assets", "Audio");
const wav = path.join(process.argv[2] || dir, "bell_deep.wav");
fs.writeFileSync(wav, data);
execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", path.join(dir, "bell_deep.ogg")]);
fs.unlinkSync(wav);
console.log("bell_deep.ogg", LONG + " s", "peak before levelling", peak.toFixed(2));
