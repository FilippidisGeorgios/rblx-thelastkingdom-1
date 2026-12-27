/*
	lullaby.js — the song of the mother, made from nothing: `node tools/sounds/lullaby.js`.

	One small tune (our own, D minor, three beats to the bar, sixteen bars) and two ways of hearing it:

	  assets/Audio/lullaby_hum.ogg     a woman hums it to herself, alone in a small room; it loops with a breath at the end
	                                   (area 7: it leads the player to the house where they were born)
	  assets/Audio/lullaby_lute.ogg    a lute plays it, the hum under it from the second half on (the album, its scenes)

	A HUM is the easiest voice to make: the lips are closed, so there is hardly anything over the third partial, no vowel and no
	consonant. What makes it a person is everything that is not even: the slide from note to note, a vibrato that only comes in
	when a note is held, a breath before each phrase, a pitch that is never quite still. A LUTE string is a burst of noise in a
	loop that dulls as it goes round (Karplus and Strong).
*/
const fs = require("fs"), path = require("path"), os = require("os"), { execFileSync } = require("child_process");
const R = 44100, BEAT = 0.8;
let seed = 1207; const rnd = () => ((seed = (seed * 48271) % 2147483647), seed / 2147483647);
const hz = (m) => 440 * Math.pow(2, (m - 69) / 12);
// [note, beats]; 0 is a rest. Two halves, the second goes a little higher before it comes home.
const TUNE = [
	[64, 2], [67, 1], [69, 2], [67, 1], [64, 2], [62, 1], [60, 3],
	[62, 2], [64, 1], [65, 1], [64, 1], [62, 1], [60, 2], [59, 1], [57, 3],
	[64, 2], [67, 1], [72, 2], [71, 1], [69, 2], [67, 1], [64, 3],
	[65, 1], [64, 1], [62, 1], [60, 2], [62, 1], [59, 2], [60, 1], [57, 3],
];
const BARS = TUNE.reduce((a, n) => a + n[1], 0) / 3;
const SONG = BARS * 3 * BEAT;

function hum(total, start, gain, out) {
	// where the pitch wants to be, and how loud, beat by beat
	const ev = []; let t = start;
	for (const [m, b] of TUNE) { ev.push({ m, from: t, to: t + b * BEAT }); t += b * BEAT; }
	let f = hz(ev[0].m), ph = 0, amp = 0, wander = 0, k = 0, nb = 0, nl = 0;
	for (let i = Math.floor(start * R); i < Math.min(out.length, Math.floor((start + SONG + 0.6) * R)); i++) {
		const s = i / R;
		while (k < ev.length - 1 && s >= ev[k].to) k++;
		const e = ev[k], on = s >= e.from && s < e.to, inNote = s - e.from, long = e.to - e.from;
		// a phrase is four bars: at its end the voice is let go for a breath
		const bar = (s - start) / (3 * BEAT), phraseEnd = Math.ceil((bar + 1e-6) / 4) * 4 * 3 * BEAT + start;
		const breath = phraseEnd - s < 0.55;
		wander += (rnd() - 0.5) * 0.0016 - wander * 0.0006;
		const vib = Math.min(1, Math.max(0, (inNote - 0.35) / 0.6)) * 0.0085 * Math.sin(2 * Math.PI * (4.9 + 0.3 * Math.sin(s * 0.9)) * s);
		const want = hz(e.m) * (1 + vib + wander * 0.35);
		f += (want - f) * (1 - Math.exp(-1 / (R * 0.055)));
		const swell = 0.72 + 0.28 * Math.sin(Math.PI * Math.min(1, inNote / long));
		const target = on && !breath ? swell : 0;
		amp += (target - amp) * (1 - Math.exp(-1 / (R * (target > amp ? 0.09 : 0.13))));
		ph += (2 * Math.PI * f) / R;
		const v = Math.sin(ph) + 0.3 * Math.sin(2 * ph + 0.4) + 0.12 * Math.sin(3 * ph + 1.1) + 0.035 * Math.sin(4 * ph) + 0.02 * Math.sin(5 * ph + 2);
		const n = rnd() * 2 - 1; nb += 0.12 * (n - nb); nl += 0.02 * (nb - nl);
		const air = (nb - nl) * (0.1 * amp + (breath && phraseEnd - s < 0.42 && s < start + SONG - 0.3 ? 0.55 * Math.sin(Math.PI * (phraseEnd - s) / 0.42) : 0));
		out[i] += gain * (v * amp * 0.5 + air * 0.5);
	}
}
function pluck(out, at, midi, gain, bright = 0.5) {
	const f = hz(midi), N = Math.max(2, Math.round(R / f - 0.5)), buf = new Float64Array(N);
	let lp = 0; for (let i = 0; i < N; i++) { lp += bright * ((rnd() * 2 - 1) - lp); buf[i] = lp; }
	const pick = Math.max(1, Math.floor(N * 0.17)), b2 = buf.slice(); for (let i = 0; i < N; i++) buf[i] = b2[i] - 0.8 * b2[(i + pick) % N];
	const keep = Math.pow(0.001, 1 / (f * 3.2)); let j = 0, last = 0;
	for (let i = Math.floor(at * R), e = Math.min(out.length, i + R * 4); i < e; i++) { const v = buf[j]; out[i] += gain * v; const nx = keep * (0.5 * v + 0.5 * last); last = v; buf[j] = nx; j = (j + 1) % N; }
}
// a small stone or wooden room round it; `wrap`: the tail of the end lies over the beginning (a loop)
function room(x, size, wet, wrap) {
	const n = x.length, y = Float64Array.from(x);
	const combs = [1116, 1188, 1277, 1356, 1422, 1491].map((d) => ({ b: new Float64Array(Math.floor(d * size)), i: 0, l: 0 }));
	const alls = [556, 441, 341].map((d) => ({ b: new Float64Array(d), i: 0 }));
	for (let pass = wrap ? 0 : 1; pass < 2; pass++) for (let i = 0; i < n; i++) {
		let s = 0;
		for (const c of combs) { const o = c.b[c.i]; c.l = o * 0.62 + c.l * 0.38; c.b[c.i] = x[i] + c.l * 0.8; c.i = (c.i + 1) % c.b.length; s += o; }
		s /= combs.length;
		for (const a of alls) { const o = a.b[a.i], v = s + o * 0.5; a.b[a.i] = v; a.i = (a.i + 1) % a.b.length; s = o - v * 0.5; }
		if (pass === 1) y[i] = x[i] + wet * s;
	}
	return y;
}
function write(name, y, peak) {
	let p = 0; for (const v of y) p = Math.max(p, Math.abs(v));
	const L = y.length, w = Buffer.alloc(44 + L * 2);
	w.write("RIFF", 0); w.writeUInt32LE(36 + L * 2, 4); w.write("WAVEfmt ", 8); w.writeUInt32LE(16, 16); w.writeUInt16LE(1, 20); w.writeUInt16LE(1, 22); w.writeUInt32LE(R, 24); w.writeUInt32LE(R * 2, 28); w.writeUInt16LE(2, 32); w.writeUInt16LE(16, 34); w.write("data", 36); w.writeUInt32LE(L * 2, 40);
	for (let i = 0; i < L; i++) w.writeInt16LE(Math.round((y[i] / p) * peak * 32767), 44 + i * 2);
	const tmp = path.join(os.tmpdir(), name + ".wav"), out = path.join(__dirname, "..", "..", "assets", "Audio", name + ".ogg");
	fs.writeFileSync(tmp, w); execFileSync("ffmpeg", ["-v", "error", "-y", "-i", tmp, "-af", "highpass=f=90", "-c:a", "libvorbis", "-q:a", "5", out]);
	console.log(name + ".ogg", (L / R).toFixed(1) + " s");
}
{
	const x = new Float64Array(Math.floor((SONG + 3.2) * R)); // three seconds of nothing before it begins again
	hum(0, 0.25, 1, x);
	write("lullaby_hum", room(x, 1.0, 0.42, true), 0.7);
}
{
	const x = new Float64Array(Math.floor((SONG * 2 + 7) * R));
	const CH = [[45, 52, 57], [41, 53, 57], [45, 52, 60], [48, 55, 60], [43, 55, 59], [41, 53, 57], [40, 52, 56], [45, 52, 57]];
	for (let half = 0; half < 2; half++) {
		let t = 0.4 + half * SONG;
		for (const [m, b] of TUNE) { pluck(x, t + (rnd() - 0.5) * 0.014, m + (half ? 12 : 0), half ? 0.42 : 0.6, 0.42); t += b * BEAT; }
		for (let bar = 0; bar < BARS; bar++) { const c = CH[bar % 8]; for (let q = 0; q < 3; q++) { pluck(x, 0.4 + half * SONG + (bar * 3 + q) * BEAT + (rnd() - 0.5) * 0.02, c[q], q ? 0.26 : 0.4, 0.28); if (q) pluck(x, 0.4 + half * SONG + (bar * 3 + q + 0.5) * BEAT, c[q === 1 ? 2 : 1], 0.16, 0.25); } }
	}
	for (const [i, m] of [45, 52, 57, 60, 64].entries()) pluck(x, 0.4 + SONG * 2 + i * 0.09, m, 0.42, 0.35);
	hum(0, 0.4 + SONG, 0.17, x);
	write("lullaby_lute", room(x, 1.35, 0.34, false), 0.75);
}
