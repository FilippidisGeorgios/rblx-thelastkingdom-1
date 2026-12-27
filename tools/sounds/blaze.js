// node tools/sounds/blaze.js     writes assets/Audio/blaze_loop.ogg
// A broad fire on the ground, seven seconds that join their own beginning: the low breath of it (deep noise that swells and
// sinks), the hiss of fat (thin noise), and the crackle (short knocks, some near, some far). Made from nothing.
const fs = require('fs'), path = require('path'), cp = require('child_process');
const R = 44100, SEC = 7, FADE = 0.8, N = Math.round(R * (SEC + FADE));
let s = 20261227; const rnd = () => ((s = (s * 48271) % 2147483647), s / 2147483647);
const x = new Float64Array(N);
let b = 0, b2 = 0, lp = 0, hp = 0, last = 0;
const swell = []; for (let i = 0; i < 40; i++) swell.push(0.55 + 0.45 * rnd());
const at = (a, t) => { const i = Math.floor(t) % a.length, j = (i + 1) % a.length, u = t - Math.floor(t), v = u * u * (3 - 2 * u); return a[i] + (a[j] - a[i]) * v; };
for (let i = 0; i < N; i++) {
  const t = i / R, w = rnd() * 2 - 1;
  b += 0.018 * (w - b); b2 += 0.03 * (b - b2); // the breath
  lp += 0.35 * (w - lp); hp = lp - last; last = lp; // the hiss
  x[i] = b2 * 9 * at(swell, t * 3.1) + hp * 0.16 * at(swell, t * 1.7 + 9) + (b - b2) * 1.6 * at(swell, t * 5.3 + 3);
}
let t = 0;
while (t < SEC + FADE) {
  t += -Math.log(1 - rnd()) / 15;
  const i0 = Math.floor(t * R), loud = Math.pow(rnd(), 3) * 0.75 + 0.05, f = 700 + 3600 * rnd(), d = 0.002 + 0.012 * rnd(), n = Math.floor(R * d * 7);
  for (let k = 0; k < n && i0 + k < N; k++) { const q = k / R; x[i0 + k] += loud * Math.exp(-q / d) * (Math.sin(2 * Math.PI * f * q) * 0.55 + (rnd() * 2 - 1) * 0.6); }
}
// the end flows into the beginning
const L = Math.round(R * SEC), F = N - L, y = new Float64Array(L);
for (let i = 0; i < L; i++) y[i] = x[i];
for (let i = 0; i < F; i++) { const k = i / F; y[i] = x[i] * Math.sqrt(k) + x[L + i] * Math.sqrt(1 - k); }
let p = 0; for (const v of y) p = Math.max(p, Math.abs(v));
const wav = Buffer.alloc(44 + L * 2); wav.write('RIFF', 0); wav.writeUInt32LE(36 + L * 2, 4); wav.write('WAVEfmt ', 8); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22);
wav.writeUInt32LE(R, 24); wav.writeUInt32LE(R * 2, 28); wav.writeUInt16LE(2, 32); wav.writeUInt16LE(16, 34); wav.write('data', 36); wav.writeUInt32LE(L * 2, 40);
for (let i = 0; i < L; i++) wav.writeInt16LE(Math.round(Math.tanh(y[i] / p * 1.6) / Math.tanh(1.6) * 0.8 * 32767), 44 + i * 2);
const out = path.join(__dirname, '..', '..', 'assets', 'Audio', 'blaze_loop'), tmp = path.join(require('os').tmpdir(), 'blaze.wav');
fs.writeFileSync(tmp, wav); cp.execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', tmp, '-c:a', 'libvorbis', '-q:a', '5', out + '.ogg']);
console.log('blaze_loop.ogg', SEC, 's');
