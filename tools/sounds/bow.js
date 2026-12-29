/*
	bow.js: a bow drawn and let go, made from nothing: `node tools/sounds/bow.js`.

	Asked for on 2026-12-28: "a small sound for the bow, when he draws it and when he lets it go". What is really heard of a bow:

	  DRAWN   the arrow's nock clicks on the string; then the stave, a dry piece of yew, bends: its fibres slip and catch,
	          slowly at first and faster as it gets hard, and every slip knocks on the wood's own few notes; under it the
	          string rubs in the glove.
	  LOOSED  the string hits its stop (a knock of the two limbs, low and very short), hums for a tenth of a second, and
	          the arrow's feathers hiss away from you, falling in pitch.

	Two of each, their own dice. Writes assets/Audio/Bow/bow_{draw,loose}_{1,2}.wav (mono, 44.1 kHz, 16 bit).
*/
const fs = require("fs");
const path = require("path");
const RATE = 44100;
const OUT = path.join(__dirname, "..", "..", "assets", "Audio", "Bow");

const dice = (seed) => () => {
	seed = (seed * 1664525 + 1013904223) >>> 0;
	return seed / 4294967296;
};

// one note of a struck thing: pushed by what it is given, dying at its own pace
function note(hz, decay) {
	const r = Math.exp(-1 / (RATE * decay));
	const a = 2 * r * Math.cos((2 * Math.PI * hz) / RATE), b = -r * r;
	const g = 1 - r;
	let y1 = 0, y2 = 0;
	return (x) => {
		const y = a * y1 + b * y2 + g * x;
		y2 = y1;
		y1 = y;
		return y;
	};
}

// a band whose middle can be moved while it sounds
function band() {
	let low = 0, mid = 0;
	return (x, hz, q) => {
		const f = 2 * Math.sin((Math.PI * Math.min(hz, RATE / 7)) / RATE);
		low += f * mid;
		const high = x - low - mid / q;
		mid += f * high;
		return mid;
	};
}

function draw(seed) {
	const rnd = dice(seed), between = (a, b) => a + (b - a) * rnd();
	const long = 0.98, n = Math.floor(RATE * long);
	const out = new Float64Array(n);
	const wood = [between(330, 370), between(560, 640), between(930, 1080), between(1500, 1750), between(2350, 2700), between(3500, 3900)];
	const notes = wood.map((hz, i) => note(hz, [0.0085, 0.0075, 0.006, 0.0045, 0.0032, 0.0022][i]));
	const share = [0.28, 0.7, 1, 0.95, 0.7, 0.42];
	const click = [note(between(1750, 2000), 0.006), note(between(3100, 3500), 0.004)];
	const rub = band(), fibre = band();
	let next = 0.16, push = 0, left = 0, wander = 0;
	for (let i = 0; i < n; i++) {
		const t = i / RATE;
		const noise = rnd() * 2 - 1;
		// the nock on the string
		const tick = (t > 0.02 && t < 0.0225 ? noise : 0) + (t > 0.062 && t < 0.0635 ? noise * 0.5 : 0);
		let s = 9 * (click[0](tick) + 0.7 * click[1](tick));
		// the stave: how hard it is bent
		const bent = Math.min(1, Math.max(0, (t - 0.12) / 0.62));
		if (t >= next && t < 0.9) {
			// a slip: a very short push, sometimes a big one
			push = (0.35 + 0.65 * rnd()) * (0.3 + 0.7 * bent) * (rnd() < 0.1 ? 2.1 : 1);
			left = Math.floor(RATE * between(0.0002, 0.0007));
			// (a creak is many small slips: some twenty a second as it begins to bend, seventy when it is hard; and it
			// comes in runs, with a breath between them)
			const every = 0.046 - 0.032 * bent;
			next = t + every * between(0.7, 1.3) + (rnd() < 0.07 ? between(0.04, 0.09) : 0);
		}
		let hit = 0;
		if (left > 0) {
			hit = push * (0.6 + 0.4 * noise);
			left--;
		}
		let w = 0;
		notes.forEach((f, k) => (w += share[k] * f(hit)));
		s += 30 * w;
		// the fibres and the glove
		wander += 0.0006 * (noise - wander);
		const hold = Math.min(1, t / 0.2) * (t > 0.78 ? Math.max(0, 1 - (t - 0.78) / 0.2) : 1);
		s += 0.11 * bent * hold * fibre(noise, 1700 + 1100 * bent, 2.2);
		s += 0.07 * hold * rub(noise, 760 + 260 * Math.sin(2 * Math.PI * 1.7 * t + 1), 1.2);
		out[i] = s;
	}
	return out;
}

function loose(seed) {
	const rnd = dice(seed), between = (a, b) => a + (b - a) * rnd();
	const long = 0.62, n = Math.floor(RATE * long);
	const out = new Float64Array(n);
	const at = 0.008;
	const f0 = between(98, 112);
	const limbs = [note(between(168, 190), 0.02), note(between(300, 345), 0.013), note(between(610, 700), 0.007)];
	const hiss = band(), slap = band(), low = band();
	const phases = Array.from({ length: 11 }, () => rnd() * 6.283);
	for (let i = 0; i < n; i++) {
		const t = i / RATE - at;
		if (t < 0) continue;
		const noise = rnd() * 2 - 1;
		// the string leaves the fingers and is stopped by the stave
		let s = 1.5 * slap(noise * Math.exp(-t / 0.0035), 1900, 0.8);
		const knock = t < 0.0016 ? 1 : 0;
		s += 9 * (0.7 * limbs[0](knock) + limbs[1](knock) + 0.9 * limbs[2](knock));
		// it hums, the high parts dying first, a little lower as it slackens
		let hum = 0;
		for (let k = 1; k <= 11; k++) {
			const bright = (k === 1 ? 0.35 : Math.pow(k, -0.45)) * (k % 3 === 0 ? 0.5 : 1);
			hum += bright * Math.exp(-t / (0.085 / (1 + 0.32 * k))) * Math.sin(2 * Math.PI * k * f0 * (t + 0.012 * Math.exp(-t / 0.03)) + phases[k - 1]);
		}
		s += 0.2 * hum * (1 - Math.exp(-t / 0.0012));
		// the arrow goes: feathers in the air
		const away = Math.exp(-t / 0.095) * (1 - Math.exp(-t / 0.012));
		s += 1.7 * away * hiss(noise, 800 + 3600 * Math.exp(-t / 0.085), 1.7);
		s += 0.5 * away * low(noise, 520, 1.1);
		out[i] = s;
	}
	return out;
}

function write(name, x, peak) {
	let top = 0;
	for (const v of x) top = Math.max(top, Math.abs(v));
	const g = peak / top;
	const fade = Math.floor(RATE * 0.03);
	const data = Buffer.alloc(x.length * 2);
	let sum = 0;
	for (let i = 0; i < x.length; i++) {
		const end = Math.min(1, (x.length - 1 - i) / fade), begin = Math.min(1, i / 60);
		const v = x[i] * g * end * begin;
		sum += v * v;
		data.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), i * 2);
	}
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
	fs.writeFileSync(path.join(OUT, name + ".wav"), Buffer.concat([head, data]));
	console.log(`${name}: ${(x.length / RATE).toFixed(2)} s, peak ${peak}, mean ${Math.sqrt(sum / x.length).toFixed(3)}`);
}

write("bow_draw_1", draw(71), 0.7);
write("bow_draw_2", draw(4242), 0.7);
write("bow_loose_1", loose(19), 0.7);
write("bow_loose_2", loose(8088), 0.7);
