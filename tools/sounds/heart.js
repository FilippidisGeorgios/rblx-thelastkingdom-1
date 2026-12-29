/*
	heart.js: your own heart, one beat of it, made from nothing: `node tools/sounds/heart.js`.

	Asked for on 2026-12-28: "the heartbeat stronger, and felt on the screen, when it is near". A loop cannot be felt on the
	screen: nobody knows when in it the beat falls. So this is ONE beat, and the game plays it, beat by beat, faster and
	louder, and moves the picture with each (Client/Controllers/DreadController).

	Heard from inside, a heart is two dull blows: the first long and low, the second a third of a second after it, shorter
	and a little higher; the blood goes on after the first as a soft rush. The lowest part (45 to 60 a second) is only felt
	on good speakers; a phone or a laptop does not have it, so each blow also carries its own overtones up to 300.

	Writes assets/Audio/Heart/heart_beat.wav (mono, 44.1 kHz).
*/
const fs = require("fs");
const path = require("path");
const RATE = 44100;
const OUT = path.join(__dirname, "..", "..", "assets", "Audio", "Heart");
let seed = 12;
const rnd = () => {
	seed = (seed * 1664525 + 1013904223) >>> 0;
	return seed / 4294967296;
};
const long = 0.62, n = Math.floor(RATE * long);
const x = new Float64Array(n);
let low = 0, mid = 0, l2 = 0;
function blow(t, at, f, decay, much) {
	const u = t - at;
	if (u < 0) return 0;
	// the note falls as the wall of the heart gives
	const ph = 2 * Math.PI * (f * u + f * 0.55 * 0.018 * (1 - Math.exp(-u / 0.018)));
	const rise = 1 - Math.exp(-u / 0.0045);
	const e = rise * Math.exp(-u / decay);
	return much * (e * Math.sin(ph) + 0.55 * rise * Math.exp(-u / (decay * 0.6)) * Math.sin(2 * ph + 0.6) + 0.4 * rise * Math.exp(-u / (decay * 0.36)) * Math.sin(3.4 * ph + 1.1) + 0.2 * rise * Math.exp(-u / (decay * 0.22)) * Math.sin(5.3 * ph));
}
for (let i = 0; i < n; i++) {
	const t = i / RATE;
	let s = blow(t, 0.006, 52, 0.075, 1) + blow(t, 0.256, 66, 0.05, 0.66);
	// (pressed a little, as through flesh: the overtones a small speaker needs)
	s = Math.tanh(s * 1.7) / 1.05;
	const noise = rnd() * 2 - 1;
	const f = 2 * Math.sin((Math.PI * 210) / RATE);
	low += f * mid;
	mid += f * (noise - low - mid / 0.9);
	const rush = Math.max(0, Math.sin(Math.PI * Math.min(1, Math.max(0, (t - 0.05) / 0.2)))) * 0.05 + Math.max(0, Math.sin(Math.PI * Math.min(1, Math.max(0, (t - 0.29) / 0.16)))) * 0.03;
	s += rush * mid;
	l2 += (s - l2) * 0.09; // nothing sharp is left of it
	x[i] = l2;
}
let top = 0;
for (const v of x) top = Math.max(top, Math.abs(v));
const data = Buffer.alloc(n * 2);
for (let i = 0; i < n; i++) data.writeInt16LE(Math.round((x[i] / top) * 0.86 * Math.min(1, (n - 1 - i) / 1200) * 32767), i * 2);
const head = Buffer.alloc(44);
head.write("RIFF", 0);
head.writeUInt32LE(36 + data.length, 4);
head.write("WAVEfmt ", 8);
head.writeUInt32LE(16, 16);
head.writeUInt16LE(1, 20);
head.writeUInt16LE(1, 22);
head.writeUInt32LE(RATE, 24);
head.writeUInt32LE(RATE * 2, 28);
head.writeUInt16LE(2, 32);
head.writeUInt16LE(16, 34);
head.write("data", 36);
head.writeUInt32LE(data.length, 40);
fs.mkdirSync(OUT, { recursive: true });
fs.writeFileSync(path.join(OUT, "heart_beat.wav"), Buffer.concat([head, data]));
console.log("heart_beat.wav", long, "s");
