// horn.js: the Huntsman's horn (area 6), made from nothing: a cow's horn, two notes, blown far off among trees.
//   node tools/sounds/horn.js        -> assets/Audio/horn_hunt.ogg (needs ffmpeg on the PATH)
// Why made: the store has car horns, train horns and conch shells; the stand-in was Roblox's own falling scream, slowed.
// How: a lip-reed's tone is a row of harmonics that grow brighter as it is blown harder, a pitch that is reached from
// below, breath over it, and the wood answering twice and dying away.
const fs = require('fs'), path = require('path'), cp = require('child_process');
const RATE = 44100, LONG = 6.4, N = Math.floor(RATE * LONG);
let seed = 7;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647) * 2 - 1;
const smooth = x => { x = Math.min(1, Math.max(0, x)); return x * x * (3 - 2 * x); };

// [from, to (seconds), pitch (Hz), how hard]
const NOTES = [[0.05, 0.62, 155.6, 0.72], [0.66, 3.35, 207.7, 1.0]];
const dry = new Float64Array(N);
let phase = 0, breathLow = 0;
for (let i = 0; i < N; i++) {
  const t = i / RATE;
  let blow = 0, pitch = NOTES[0][2];
  for (const [a, b, hz, hard] of NOTES) {
    if (t < a) continue;
    pitch = hz * (1 - 0.055 * Math.exp(-(t - a) / 0.055));       // reached from below
    const up = smooth((t - a) / 0.11), down = 1 - smooth((t - b + 0.42) / 0.42);
    blow = hard * up * (t < b ? Math.max(0, down) : 0) * (0.9 + 0.1 * smooth((t - a - 0.5) / 1.2));
  }
  const swell = Math.min(1, Math.max(0, (t - 1.5) / 0.8));
  pitch *= 1 + swell * 0.0042 * Math.sin(2 * Math.PI * 4.7 * t) + 0.0016 * Math.sin(2 * Math.PI * 0.9 * t + 1);
  phase += 2 * Math.PI * pitch / RATE;
  let tone = 0;
  for (let k = 1; k <= 16; k++) {
    // softly blown it is almost a hum; hard, its upper harmonics come in. A horn of horn: a hollow hump near 600 Hz
    const f = k * pitch;
    const bright = Math.pow(blow + 1e-6, 0.55 + 0.32 * k);
    const body = 1 / (1 + Math.pow((f - 560) / 420, 2)) + 0.16;
    tone += bright * body * Math.pow(k, -0.62) * Math.sin(k * phase + 0.7 * k * k * 0.13);
  }
  breathLow += 0.18 * (rnd() - breathLow);
  dry[i] = tone * 0.5 + breathLow * 0.10 * blow;
}

// the wood: two late answers, each duller, and a short tail of scattered sound
const wet = new Float64Array(N);
for (const [late, much, dull] of [[0, 1, 1], [0.31, 0.30, 0.22], [0.74, 0.17, 0.12]]) {
  const shift = Math.floor(late * RATE);
  let y = 0;
  for (let i = shift; i < N; i++) { y += dull * (dry[i - shift] - y); wet[i] += much * (late ? y * 1.6 : y); }
}
for (const [ms, fb] of [[61.7, 0.62], [73.1, 0.6], [89.9, 0.57], [107.3, 0.53]]) {
  const d = Math.floor(ms * RATE / 1000), line = new Float64Array(d);
  let low = 0;
  for (let i = 0; i < N; i++) {
    const out = line[i % d];
    low += 0.25 * (out - low);
    line[i % d] = wet[i] * 0.22 + low * fb;
    wet[i] += out * 0.2;
  }
}
let peak = 0;
for (const v of wet) peak = Math.max(peak, Math.abs(v));
const pcm = Buffer.alloc(N * 2);
for (let i = 0; i < N; i++) {
  const fade = 1 - smooth((i / RATE - LONG + 0.9) / 0.9);
  pcm.writeInt16LE(Math.round(wet[i] / peak * 0.92 * fade * 32767), i * 2);
}
const out = path.resolve(__dirname, '../../assets/Audio/horn_hunt.ogg');
cp.execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-f', 's16le', '-ar', String(RATE), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', out], { input: pcm });
console.log(out, fs.statSync(out).size, 'bytes');
